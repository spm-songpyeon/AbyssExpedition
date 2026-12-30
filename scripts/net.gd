extends Node
## 멀티플레이 (최대 6명) — 오토로드 Net
## - PC판: 방 코드로 Cloudflare 중계 서버에 모여요 (RoomPeer + RelayNet) · "IP로 직접 연결"을 고르면 ENet
## - 웹판(아티팩트): 방 코드로 Claude room 에 모여요 (RoomPeer). 방 목록은 db 에 적어요 (Web 오토로드).
##   아래 @rpc 코드는 두 방식 모두 똑같이 써요.
##
## 나누는 일:
## - 내 캐릭터(이동·스킬·아이템·증강·상점)는 각자 자기 컴퓨터가 계산해요. 지금 싱글 코드를 그대로 써요.
## - 몬스터는 방장 컴퓨터만 움직여요. 다른 사람 화면의 몬스터는 방장이 보내 주는 위치를 따라가는 '그림자'예요.
##   그림자를 때리면 피해 숫자는 바로 보이고, 실제 체력 깎기는 방장에게 보내요.
## - 맵은 같은 씨앗(seed)으로 모두가 똑같이 만들어요. 처음 생기는 몬스터도 같은 순서라 번호가 같아요.
## - 다른 사람 캐릭터는 Ghost(그림자)로 보여요: 위치·방향·체력·공격 모션·소환수.
## - 스킬 효과(FX)와 투사체는 '그림만' 다른 사람에게 보내요 (피해는 위 규칙대로).

signal roster_changed
signal chat_msg(text: String)
signal net_error(text: String)

const PORT := 24680
const MAXP := 6      # 중계 서버(tools/relay/src/index.js MAX_PEERS)는 이보다 둘 많게 (다시 들어오는 중인 자리)

var online := false
var is_host := false
var me := 1
var _pet_buf: Dictionary = {}       # 방장: 소환수 그림자가 받은 피해를 잠깐 모아요 (사람 → {"번호|마법|몬스터": 피해})
var _pet_t := 0.0
var _dmg_buf: Dictionary = {}       # 참가자: 몬스터에게 준 피해를 0.1초 모아 한 번에 (몬스터 번호 → 피해)
var _dmg_t := 0.0
var my_name := "원정대장"
var roster: Dictionary = {}          # 피어 id → {n 이름, h 영웅, b 빌드, r 준비}
var opts := {"ep": 0, "diff": 0, "ph": 0}   # ph 출발 준비 단계: 0 대기실 · 1 영웅 고르기 · 2 에피소드 고르기(방장) · 3 출발
var hush := false                    # 내 화면에만 그리는 중 (남에게 보내지 않아요). mute 와 달리 '다른 사람 효과'로 치지 않아요
var _ps: Array = []                  # 내 소환수가 쏜 것 [번호, 방향, 거리, 그림, 몇 번 보냈나]. 놓칠 때를 위해 두 번씩 실어요
var _ps_n := 0                       # 지금까지 쏜 수 (받는 쪽이 이미 본 것을 거르게)
var mute := 0                        # 받은 메시지를 처리하는 중이면 다시 보내지 않아요
var _send_t := 0.0
var _snap_t := 0.0
## 상황별 보내기 간격 (중계 서버 무료 한도 아끼기): 싸우는 중 0.05초 · 움직이는 중 0.1초 · 가만히 0.2초
## 받는 쪽은 받는 간격만큼 늦춰서 그려요 (clock_in 의 gap) → 간격이 길어져도 끊겨 보이지 않아요
const GAP_FIGHT := 0.05
const GAP_MOVE := 0.1
const GAP_IDLE := 0.2
var _fight_t := 0.0           # 이 시간 동안은 싸우는 중으로 봐요
var _move_t := 0.0
var _chk_t := 0.0
var _last_pos := Vector2.INF
var _last_atk := -1
var _last_cd := 0.0
var _last_sig := ""           # 가만히 있을 때: 지난번에 보낸 내 상태 (바뀐 게 없으면 안 보내요)
var _hb_t := 0.0              # 가만히 있어도 1초마다 한 번은 보내요 (아직 있다는 신호)
## 멀티 시계 맞추기: 사람마다 (내 시계 - 그 사람 시계) 값을 모아 가장 작은 값(가장 빨리 온 것)을 기준으로 삼고,
## 들쭉날쭉한 정도(늦게 온 정도의 90%)만큼 늦춰서 그려요. 그래야 받는 간격이 고르지 않아도 고르게 보여요.
var _clk: Dictionary = {}     # 번호 → {offs: [], off, delay, n}
var host_pid := 1             # 몬스터 정보를 보내는 방장 번호 (받을 때 기록)
## 체력바 왔다갔다 막기: 내가 준 피해를 묶음 번호와 함께 보내고, 방장이 "몇 번 묶음까지 받았다"를 몬스터 정보에 실어 보내요.
## 아직 방장이 못 받은 내 피해만큼은 방장이 보낸 체력에서 빼고 보여 줘요.
var _dmg_seq := 0
var _pend: Array = []         # 참가자: [묶음 번호, {몬스터 번호: 피해}, 보낸 시각]
var dmg_acks: Dictionary = {} # 방장: 사람 번호 → 받은 묶음 번호


## 참가자: 방장이 내 피해를 seq 묶음까지 받았어요 → 그 묶음들은 이제 방장 체력에 들어가 있어요
func dmg_ack(seq: int) -> void:
	var t := now_s()
	while not _pend.is_empty() and (int(_pend[0][0]) <= seq or t - float(_pend[0][2]) > 4.0):
		_pend.pop_front()


## 방장이 아직 모르는 내 피해 (몬스터 번호 → 합계)
func pending_dmg() -> Dictionary:
	var out: Dictionary = _dmg_buf.duplicate()
	for p in _pend:
		var b: Dictionary = p[1]
		for k in b:
			out[k] = float(out.get(k, 0.0)) + float(b[k])
	return out


func now_s() -> float:
	return Time.get_ticks_msec() / 1000.0


func clock_in(peer: int, sent: float) -> void:
	var o := now_s() - sent
	var c: Dictionary = _clk.get(peer, {})
	if c.is_empty():
		c = {"offs": [], "off": o, "delay": 0.15, "n": 0}
		_clk[peer] = c
	if c.has("ls") and sent - float(c.ls) > 0.005 and sent - float(c.ls) < 0.3:   # 받는 간격 (최근 8개, 가만히 있다 보낸 긴 틈은 빼요): 천천히 보내면 그만큼 더 늦춰 그려요
		var gp: Array = c.get("gaps", [])
		gp.append(minf(0.5, sent - float(c.ls)))
		if gp.size() > 8:
			gp.pop_front()
		c.gaps = gp
	if not c.has("ls") or sent > float(c.ls):
		c.ls = sent
	var offs: Array = c.offs
	offs.append(o)
	if offs.size() > 100:
		offs.pop_front()
	c.n = int(c.n) + 1
	if o < float(c.off) or int(c.n) % 10 == 0:
		var mn: float = offs.min()
		c.off = mn
		var js: Array = offs.map(func(x): return float(x) - mn)
		js.sort()
		var p90: float = js[int((js.size() - 1) * 0.9)]
		var gp: Array = c.get("gaps", [])
		var gmax: float = gp.max() if not gp.is_empty() else 0.05
		c.delay = lerpf(float(c.delay), clampf(maxf(p90 + 0.05, gmax + 0.04), 0.08, 0.6), 0.3)


## 그 사람 것을 그릴 시각 (그 사람 시계 기준). 아직 모르면 -1
## 목표 시각(지금 - 시계 차 - 늦춤)으로 바로 건너뛰지 않고, 그리는 시계를 0.8~1.25배 빠르기로만 맞춰 가요.
## (늦춤 값이 바뀔 때마다 시각이 뒤로 튀면 캐릭터·몬스터가 앞뒤로 덜덜거려요)
func render_t(peer: int) -> float:
	var c: Dictionary = _clk.get(peer, {})
	if c.is_empty():
		return -1.0
	var now := now_s()
	var target := now - float(c.off) - float(c.delay)
	if not c.has("play"):
		c.play = target
		c.pt = now
		return target
	var el := now - float(c.pt)
	c.pt = now
	if el <= 0.0:
		return float(c.play)
	var diff := target - float(c.play)
	if absf(diff) > 0.6:   # 너무 벌어지면 (탭을 오래 안 봤을 때 등) 바로 맞춰요
		c.play = target
	else:
		c.play = float(c.play) + el * clampf(1.0 + diff * 2.0, 0.8, 1.25)
	return float(c.play)


## 그 사람 시계로 지금 몇 시쯤인지 (가장 빨리 온 길 기준)
func their_now(peer: int) -> float:
	var c: Dictionary = _clk.get(peer, {})
	if c.is_empty():
		return -1.0
	return now_s() - float(c.off)
var last_error := ""                 # 메인 화면으로 돌아왔을 때 보여 줄 말
var use_ip := false                  # PC판: IP 직접 연결(같은 와이파이·가상 랜)을 골랐는지
var room_code := ""                  # 웹판: 지금 방 코드
var room_name := ""                  # 방장이 정한 방 이름 (방 목록·대기실 제목)
var room_pw := ""                    # 방장: 비밀번호 (비우면 누구나). 방장 컴퓨터에만 있고 방 목록에는 '잠김'만 올라가요
var join_pw := ""                    # 참가자: 넣은 비밀번호
var _lobby_t := 0.0
var _lobby_open := false
var away := {}                       # 웹판: 창이 가려진(알트탭) 사람 번호 → true
const CODE_CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

## 방장은 바뀔 수 있어요 (방 코드 방식만): 방장이 나가면 바로, 연결이 끊기면 5초, 멈춰서 소식이 없으면 8초 뒤에 남은 사람 중 번호가 가장 작은 사람이 이어받아요.
## term = 방장이 바뀐 횟수. 방장이라는 사람이 둘이면 term 이 큰 쪽(같으면 번호가 작은 쪽)이 진짜예요
const HOST_WAIT := 8000
const DROP_WAIT := 5000              # 연결이 끊긴 걸 확실히 알 때 (전에는 12초를 기다려서 다 같이 튕긴 것처럼 보였어요)
const TURN := 3000                   # 첫 번째 사람도 답이 없으면 3초 뒤 다음 사람
var host_id := 1
var term := 0
var uid := ""                        # 이 원정에서 나를 알아보는 표 (끊겼다가 새 번호로 돌아와도 나인 줄 알게)
var gone: Dictionary = {}            # 원정 도중 나간 사람: 표 → roster 한 줄 (돌아오면 그대로 받아 줘요)
var running := false                 # 이 방의 원정이 시작됐는지
var _tick_at := 0
var _host_gone_at := 0               # 방장이 방에서 사라진 걸 안 시각
var _away_at: Dictionary = {}        # 연결이 끊긴 사람 → 시각 (다시 붙기를 기다리는 중)
var _in_room := false                # 방에 들어왔는지 (방장을 찾아 인사했거나 내가 방장)
var _down_at := 0                    # 내 연결이 끊긴 시각 (0 = 이어져 있음)
var _who_at := 0
var _need_sync := false              # 방장에게 지금 상황을 물어봐야 함 (다시 들어옴·방장이 바뀜·놓친 메시지)
var _sync_at := 0
var _mis_at := 0                     # 방장이 나와 다른 장면에 있는 걸 안 시각
var _hello_at := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_gone)


# ------------------------------------------------------------------ 연결
## 방 묶음 이름: 버전 (테스트서버면 앞에 test-). 중계 서버가 묶음마다 방·방 목록을 따로 둬서,
## 테스트서버와 일반 판, 버전이 다른 판끼리는 같은 방 코드라도 절대 만나지 않아요
func ns() -> String:
	return RelayNet.make_ns()


## 방 코드로 모이는지 (웹판은 늘, PC판은 IP 직접 연결을 안 골랐으면)
func by_code() -> bool:
	return Web.on or (Web.rooms and not use_ip)


func host(nm: String) -> String:
	leave()
	if by_code():
		return _host_room(nm)
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, MAXP - 1)
	if err != OK:
		return "방을 만들 수 없습니다 (포트 %d 가 이미 쓰이는 중일 수 있습니다)" % PORT
	multiplayer.multiplayer_peer = peer
	online = true
	is_host = true
	me = 1
	my_name = nm
	opts["rn"] = room_name
	opts["ph"] = 0
	roster = {1: {"n": nm, "h": "glad", "b": "", "r": false, "e": my_ep()}}
	roster_changed.emit()
	return ""


func join(ip: String, port: int, nm: String) -> String:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		return "접속할 수 없습니다 (IP를 확인해 주세요)"
	multiplayer.multiplayer_peer = peer
	online = true
	is_host = false
	my_name = nm
	return ""


# ------------------------------------------------------------------ 웹판: 방 코드
func _host_room(nm: String) -> String:
	room_code = ""
	for i in 4:
		room_code += CODE_CHARS[randi() % CODE_CHARS.length()]
	(multiplayer as SceneMultiplayer).server_relay = false   # 모두 서로 직접 이어져요
	var p := RoomPeer.new()
	p.start(true, room_code, nm)
	multiplayer.multiplayer_peer = p
	online = true
	is_host = true
	me = 1
	_in_room = true
	my_name = nm
	uid = _new_uid()
	opts["rn"] = room_name
	opts["ph"] = 0
	roster = {1: {"n": nm, "h": "glad", "b": "", "r": false, "e": my_ep(), "u": uid}}
	_lobby_open = true
	_lobby_push()
	roster_changed.emit()
	return ""


func join_room(code: String, nm: String, back := false) -> String:
	leave()
	code = code.strip_edges().to_upper()
	if code.length() != 4:
		return "방 코드 4글자를 넣어 주세요"
	if not back and str(can_rejoin().get("code", "")) == code:   # 하던 원정의 방 코드예요 → 하던 그대로 다시 들어가요
		return rejoin(nm)
	(multiplayer as SceneMultiplayer).server_relay = false
	uid = str(_rj.uid) if back else _new_uid()
	var p := RoomPeer.new()
	if back:   # 다시 들어가기: 방장이 바뀌는 중일 수 있어서 더 기다리고, 아무도 방장이 아니면 내가 이어서 열어요
		p.wait = 45.0
		p.reopen = true
	p.start(false, code, nm)
	multiplayer.multiplayer_peer = p
	online = true
	is_host = false
	my_name = nm
	room_code = code
	_back = back
	return ""


## 방장: 방 목록(db)에 내 방을 적어요. 원정이 시작되면 목록에서 내려요
func _lobby_push() -> void:
	if not (by_code() and is_host and room_code != ""):
		return
	_lobby_t = 15.0
	if _started():
		if _lobby_open:
			_lobby_open = false
			Web.lobby_close(room_code)
		return
	_lobby_open = true
	Web.lobby_set(room_code, {"n": my_name, "rn": room_name.left(20), "pw": room_pw != "", "c": roster.size(), "ep": int(opts.get("ep", 0)), "diff": int(opts.get("diff", 0))})


## 웹판: 브라우저 창이 가려지면 그 사람 게임이 멈춰요 (브라우저 규칙). 2.5초 넘게 소식이 없으면 '자리 비움'으로 알려요.
## 방장이 오래 비워서 놓친 메시지가 생긴 참가자는 다시 맞출 수 없어서 방에서 나와요.
var _grace_until := 0
## 모두 함께 다른 맵으로 옮겨 갈 때 부르면, 맵을 만드는 동안(최대 25초) 소식이 끊겨도 '자리 비움'이라 하지 않아요
func load_grace() -> void:
	_grace_until = Time.get_ticks_msec() + 25000


func _watch_away() -> void:
	var p := multiplayer.multiplayer_peer as RoomPeer
	if p == null:
		return
	var now := Time.get_ticks_msec()
	if _tick_at > 0 and now - _tick_at > 1500:   # 내 게임이 얼어 있었어요 (맵 만들기·가려진 창): 못 들은 것이지 남이 사라진 게 아니에요
		for id in p.last_from:
			p.last_from[id] = now
		for id in _away_at:
			_away_at[id] = now
		_who_at = now + 3000
	_tick_at = now
	_conn_evs(p, now)
	if not online or _down_at > 0:
		return
	if not p.gaps.is_empty():   # 너무 오래 끊겨서 놓친 메시지가 있어요 → 방장에게 지금 상황을 통째로 받아요
		p.gaps.clear()
		if not is_host and _started():
			_need_sync = true
	_watch_host(p, now)
	if not online or not _started():
		return
	_sync_tick(now)
	for id in roster:
		if id == me or not p.last_from.has(id) or _away_at.has(id):
			continue
		var on: bool = now - int(p.last_from[id]) > 2500
		if bool(away.get(id, false)) == on:
			continue
		if on and now < _grace_until:   # 막 이동 중: 맵을 만드는 몇 초 동안은 '자리 비움'이라 하지 않아요
			continue
		away[id] = on
		var nm := str(roster[id].get("n", "누군가"))
		if on:
			_chat_local(("— 방장 %s 님이 잠시 자리를 비웠습니다 (8초 안에 돌아오지 않으면 다른 사람이 방장을 이어받습니다)" if id == host_id else "— %s 님이 잠시 자리를 비웠습니다") % nm)
		else:
			_chat_local("— %s 님이 돌아왔습니다" % nm)


func leave() -> void:
	if online:
		rj_save()   # 나갔다가 다시 들어올 수 있게
	away.clear()
	_away_at.clear()
	gone = {}
	running = false
	_in_room = false
	term = 0
	_tick_at = 0
	_host_gone_at = 0
	_down_at = 0
	_mis_at = 0
	_hello_at = 0
	_need_sync = false
	_back = false
	_dmg_buf.clear()
	_pend.clear()
	dmg_acks.clear()
	_show_wait("")
	_note("")
	if Web.rooms and is_host and room_code != "" and _lobby_open:
		Web.lobby_close(room_code)
	_lobby_open = false
	room_code = ""
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	(multiplayer as SceneMultiplayer).server_relay = true
	online = false
	is_host = false
	me = 1
	roster = {}
	host_id = 1
	host_pid = 1
	set_multiplayer_authority(1)


func _on_connected() -> void:
	if room_code != "":   # 방 코드: 방장 번호가 1이 아닐 수 있어서 _on_peer_connected 에서 인사해요
		return
	me = multiplayer.get_unique_id()
	_hello.rpc_id(1, my_name, my_ep(), join_pw, "")


## 웹판: 방에 못 들어갔으면 그 까닭
func _fail_msg() -> String:
	var p := multiplayer.multiplayer_peer as RoomPeer
	return p.fail_msg if p else ""


func _on_failed() -> void:
	var fm := _fail_msg()
	var in_w := get_tree().current_scene != null and get_tree().current_scene.has_method("net_pstate")
	var nm := my_name
	leave()
	if in_w and Time.get_ticks_msec() < _retry_until:   # 아직 인터넷이 안 돌아왔어요 → 1분 동안 3초마다 다시 해 봐요
		_show_wait("인터넷이 돌아오기를 기다리는 중…\n1분 안에 돌아오면 저절로 다시 들어갑니다")
		get_tree().create_timer(3.0).timeout.connect(func():
			if online or _retry_until == 0 or world() == null:
				return
			if rejoin(nm) != "":
				_to_menu("인터넷 연결이 끊겨서 방에서 나왔습니다.")
			else:
				_show_wait("방에 다시 들어가는 중…"))
		return
	if in_w:   # 원정 중에 끊겨서 다시 들어가려다 못 들어갔어요
		_to_menu("방에 다시 들어가지 못했습니다. 인터넷이 돌아오면 '하던 원정에 다시 들어가기'를 눌러 주세요.")
	elif fm != "":
		net_error.emit(fm)
	elif by_code():
		net_error.emit("방을 찾지 못했습니다. 방 코드가 맞는지, 방장이 아직 방에 있는지 확인해 주세요.")
	else:
		net_error.emit("접속에 실패했습니다. IP·포트와 방장의 방화벽을 확인해 주세요.")


func _on_server_gone() -> void:
	var fm := _fail_msg()
	leave()
	last_error = fm if fm != "" else "방장과 연결이 끊겼습니다."
	net_error.emit(last_error)
	var tr := get_tree()
	tr.paused = false
	if tr.current_scene and tr.current_scene.scene_file_path != "res://scenes/menu.tscn":
		tr.change_scene_to_file("res://scenes/menu.tscn")


func _on_peer_connected(id: int) -> void:
	var p := multiplayer.multiplayer_peer as RoomPeer
	if p == null or _in_room or id != p.host_id:
		return
	_in_room = true
	me = multiplayer.get_unique_id()
	_set_host(id)
	_hello_at = Time.get_ticks_msec()
	_hello.rpc_id.call_deferred(id, my_name, my_ep(), join_pw, uid)   # 다른 사람들까지 다 이어진 다음에


func _on_peer_disconnected(id: int) -> void:
	var nm := str(roster.get(id, {}).get("n", "누군가"))
	var known := roster.has(id)
	_away_at.erase(id)
	if is_host:
		_to_gone(id)
		_push_roster()
	elif room_code != "" and id == host_id and _host_gone_at == 0:
		_host_gone_at = Time.get_ticks_msec()
	if known:
		_chat_local("— %s님이 방에서 나갔습니다" % nm)
	var w := world()
	if w:
		w.net_peer_left(id)
		w._town_check()   # 축복을 고르던 사람이 나갔으면 더 기다리지 않아요


@rpc("any_peer", "reliable")
func _hello(nm: String, e: int, pw: String, u: String) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if running and _let_back(id, nm, u):
		return
	if room_pw != "" and pw != room_pw:
		_kick.rpc_id(id, "비밀번호가 틀렸습니다.")
		return
	if _started() or int(opts.get("ph", 0)) >= 3:
		_kick.rpc_id(id, "이미 원정이 시작된 방입니다.")
		return
	if roster.size() >= MAXP:
		_kick.rpc_id(id, "방이 꽉 찼습니다 (최대 %d명)." % MAXP)
		return
	roster[id] = {"n": nm, "h": "glad", "b": "", "r": false, "e": e, "u": u}
	_chat_all("— %s님이 방에 들어왔습니다" % nm)
	_fit_ep()
	_push_roster()


@rpc("authority", "reliable")
func _kick(why: String) -> void:
	var in_w := world() != null
	var was_back := _back
	leave()
	if was_back:   # 그 방이 이미 다른 원정을 하고 있어요 → 다시 들어갈 곳이 없어요
		rj_clear()
		why = "하던 원정이 이미 끝났습니다."
	if in_w:
		_to_menu(why)
	else:
		net_error.emit(why)


func _started() -> bool:
	return running


func _push_roster() -> void:
	_roster.rpc(roster, opts, term, gone)
	roster_changed.emit()
	_lobby_push()


@rpc("authority", "reliable")
func _roster(r: Dictionary, o: Dictionary, t: int, g: Dictionary) -> void:
	roster = r
	opts = o
	term = t
	gone = g
	_hello_at = 0
	roster_changed.emit()


## 내 영웅·빌드·준비 상태 바꾸기
var _last_pick: Array = []   # 마지막으로 알린 [영웅, 빌드, 준비] (방장이 바뀌면 새 방장에게 다시 알려요)
func set_pick(h: String, b: String, ready: bool) -> void:
	_last_pick = [h, b, ready]
	if b != "":   # 아직 영웅을 안 골랐으면 그대로
		Meta.use_page(h, b)   # 고른 영웅의 룬 페이지로 (대기실에 보이는 핵심 룬도 그 페이지 것)
	if is_host:
		roster[me] = {"n": my_name, "h": h, "b": b, "r": ready, "e": my_ep(), "k": my_core(), "s": Meta.slot, "u": uid}
		_fit_ep()
		_push_roster()
	else:
		_pick.rpc_id(host_id, h, b, ready, my_ep(), my_core(), Meta.slot)


## 내 핵심 룬 id (대기실에서 서로 보여 줘요)
## 명단에 보이는 내 핵심 룬과 각성 룬 ("c_thunder+c_glad")
func my_core() -> String:
	return "%s+%s" % [Meta.data.get("core", ""), Meta.data.get("own", "")] if Meta.slot >= 0 else ""


@rpc("any_peer", "reliable")
func _pick(h: String, b: String, ready: bool, e: int, k: String, s: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if is_host and roster.has(id):
		roster[id] = {"n": roster[id].n, "h": h, "b": b, "r": ready, "e": e, "k": k.left(24), "s": s, "u": str(roster[id].get("u", ""))}
		_fit_ep()
		_push_roster()


## 에피소드 제한 (모두 기준): 방에 있는 모든 사람이 연 에피소드까지만 고를 수 있어요.
## 각자 연 에피소드 = 지금 저장 슬롯에서 이어서 열린 가장 높은 에피소드 (앞 에피소드를 어려움으로 깨야 열려요)
func my_ep() -> int:
	var e := 0
	while e + 1 < DB.episodes.size() and Meta.ep_open(e + 1):
		e += 1
	return e


## 모두가 연 가장 높은 에피소드
func open_ep() -> int:
	var m := DB.episodes.size() - 1
	for id in roster:
		m = mini(m, clampi(int(roster[id].get("e", 0)), 0, DB.episodes.size() - 1))
	return m


## 방장: 고른 에피소드가 누군가에게 잠겨 있으면 모두 연 곳까지 내려요
func _fit_ep() -> void:
	var m := open_ep()
	if int(opts.get("ep", 0)) > m:
		opts["ep"] = m
		if int(opts.get("ph", 0)) == 2:
			_chat_all("— 아직 열지 않은 사람이 있어서 %s로 바꿨습니다" % DB.episodes[m].n)


func set_opts(ep: int, diff: int) -> void:
	if is_host:
		opts["ep"] = mini(ep, open_ep())
		opts["diff"] = diff
		_push_roster()


## 방장: 출발 준비 단계 바꾸기. 영웅 고르기를 새로 시작하면 모두의 확정을 풀어요
func set_phase(p: int) -> void:
	if not is_host:
		return
	opts["ph"] = p
	if p <= 1:
		for id in roster:
			roster[id].r = false
	_push_roster()


## 방장까지 모두 영웅을 확정했는지
func all_picked() -> bool:
	for id in roster:
		if not roster[id].r:
			return false
	return roster.size() >= 1


## 방장: 자리를 비운 사람을 기다리지 않고, 지금 고르고 있던 영웅으로 확정해요
func force_picks() -> void:
	if not is_host:
		return
	for id in roster:
		if not roster[id].r:
			roster[id].r = true
			_chat_all("— %s님은 고르던 영웅으로 확정했습니다" % str(roster[id].n))
	_push_roster()


func all_ready() -> bool:
	for id in roster:
		if id != host_id and not roster[id].r:
			return false
	return roster.size() >= 1


# ------------------------------------------------------------------ 채팅
func say(t: String) -> void:
	if t.strip_edges() == "":
		return
	_chat.rpc("%s: %s" % [my_name, t.strip_edges()])
	_chat_local("%s: %s" % [my_name, t.strip_edges()])
	var w := world()
	if w:   # 내 머리 위 말풍선
		w.chat_bubble(me, t.strip_edges())


func _chat_all(t: String) -> void:
	_chat.rpc(t)
	_chat_local(t)


@rpc("any_peer", "reliable")
func _chat(t: String) -> void:
	_chat_local(t)
	var w := world()
	var i := t.find(": ")
	if w and i > 0:   # 말한 사람 머리 위 말풍선
		w.chat_bubble(multiplayer.get_remote_sender_id(), t.substr(i + 2))


func _chat_local(t: String) -> void:
	chat_msg.emit(t)
	var w := world()
	if w:
		w.log_msg(t, Color(0.75, 0.9, 1))
		w.hud.chat_hist.append(t)
		if w.hud.chat_hist.size() > 40:
			w.hud.chat_hist.pop_front()


# ------------------------------------------------------------------ 원정 시작
@rpc("authority", "reliable")
func _start(seed_v: int, o: Dictionary) -> void:
	_begin(seed_v, o)


func _begin(seed_v: int, o: Dictionary) -> void:
	load_grace()
	running = true
	opts["ph"] = 0
	gone = {}
	Game.set_meta("net_dead", false)
	Game.set_meta("net_clr", [false, false, 0])
	var mine: Dictionary = roster.get(me, {"h": "glad", "b": ""})
	Game.new_run(str(mine.h), int(o.diff), int(o.ep), str(mine.b))
	Game.run_seed = seed_v
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/world.tscn")


## 방장: 씨앗을 정해서 모두에게 보내고 나도 출발
func host_start() -> void:
	if not is_host:
		return
	var s := randi() % 2000000000 + 1
	opts["ep"] = mini(int(opts.get("ep", 0)), open_ep())
	_start.rpc(s, opts)
	_begin(s, opts)


# ------------------------------------------------------------------ 게임 안
func world() -> Node:
	var cs := get_tree().current_scene
	if cs and cs.has_method("net_pstate"):
		return cs
	return null


func send_ok() -> bool:
	return online and mute == 0 and not hush


## 내 소환수가 쏨: 다음 내 소식에 함께 실어요 (한 발 5바이트. 전에는 쏠 때와 맞을 때 약 200바이트씩 따로 보냈어요)
func pshot(no: int, a: float, dist: float, si: int) -> void:
	if not send_ok():
		return
	_ps_n = (_ps_n + 1) & 0xFFFF
	_ps.append([no, a, dist, maxi(0, si), 0])
	if _ps.size() > 40:
		_ps.pop_front()


func _ps_pack() -> PackedByteArray:
	var b := PackedByteArray()
	if _ps.is_empty():
		return b
	b.resize(2 + _ps.size() * 5)
	b.encode_u16(0, _ps_n)   # 맨 뒤 것의 번호
	var o := 2
	for q in _ps:
		b.encode_u16(o, q[0])
		b.encode_u8(o + 2, int(fposmod(q[1], TAU) / TAU * 256.0) & 255)
		b.encode_u8(o + 3, clampi(roundi(q[2] / 4.0), 0, 255))
		b.encode_u8(o + 4, q[3])
		o += 5
	return b


func _ps_sent() -> void:
	for q in _ps:
		q[4] += 1
	_ps = _ps.filter(func(q): return q[4] < 2)


## 장면 열쇠: 같은 장면(같은 마을·같은 막)끼리만 메시지를 적용해요
func scene_key(w: Node) -> String:
	return ("t%d" if w.in_town else "a%d") % w.act_i


func _physics_process(dt: float) -> void:
	if not online:
		return
	if room_code != "":
		_watch_away()
		if not online or _down_at > 0:   # 끊긴 동안은 보내지 않아요
			return
		_rj_t -= dt
		if _rj_t <= 0.0:
			_rj_t = 10.0
			rj_save()
	if room_code != "" and is_host:   # 웹판: 방 목록에 '아직 있어요' 알리기
		_lobby_t -= dt
		if _lobby_t <= 0 or (_lobby_open and _started()):
			_lobby_push()
	var w := world()
	if w == null or w.player == null:
		return
	_dmg_t -= dt
	if _dmg_t <= 0 and not _dmg_buf.is_empty():
		_dmg_t = 0.1
		_dmg_flush()
	_pet_t -= dt
	if _pet_t <= 0 and not _pet_buf.is_empty():
		_pet_t = 0.1
		_pet_flush()
	var gap := _gap(w, dt)
	_send_t = minf(_send_t - dt, gap)   # 더 바빠지면 바로 보내요
	_hb_t -= dt
	if _send_t <= 0:
		_send_t = gap
		var st: Array = w.net_my_state()
		var sig := _sig(st) if gap >= GAP_IDLE else ""
		st.append(_ps_pack())
		if gap < GAP_IDLE or sig != _last_sig or _hb_t <= 0.0 or not _ps.is_empty():   # 가만히: 바뀐 게 있거나(상점에서 산 아이템 등) 1초 지났을 때만
			_last_sig = sig
			_hb_t = 1.0
			_pstate.rpc(scene_key(w), st)
			_ps_sent()
	if is_host and not w.in_town:
		var sg := GAP_FIGHT if _fight_t > 0.0 else GAP_IDLE   # 몬스터: 싸움이 없으면 천천히
		_snap_t = minf(_snap_t - dt, sg)
		if _snap_t <= 0:
			_snap_t = sg
			_esnap.rpc(scene_key(w), w.net_enemy_snap())


## 내 상태에서 보낸 시각을 빼고 반올림한 글 (바뀌었는지 비교용)
func _sig(st: Array) -> String:
	var bf: Array = []   # 버프는 종류만 (남은 시간은 계속 줄어서 빼요)
	for q in st[12]:
		bf.append([q[0], q[2]])
	return var_to_str([roundi(st[0]), roundi(st[1]), snappedf(st[2], 0.1), st[3], roundi(st[4]), st[5], st[6], st[7], st[8], roundi(st[9]), st[10], st[11] > 0.0, bf, roundi(st[14]), st[15], st[18] >= 0.0])   # [18] 정신집중: 시작·끝을 바로 알려요


## 지금 보낼 간격: 싸우는 중(내가 치거나 스킬을 썼거나, 어그로 끈 몬스터가 가까이·방장은 어디든) · 움직이는 중 · 가만히
func _gap(w: Node, dt: float) -> float:
	var p = w.player
	_fight_t -= dt
	_move_t -= dt
	if _last_pos != Vector2.INF and p.position.distance_squared_to(_last_pos) > 0.25:
		_move_t = 0.4
	_last_pos = p.position
	var cds := 0.0
	for c in p.cd:
		cds += float(c)
	if int(p.atk_n) != _last_atk or cds > _last_cd + 0.1:   # 평타·스킬
		_fight_t = 1.5
	_last_atk = int(p.atk_n)
	_last_cd = cds
	_chk_t -= dt
	if _chk_t <= 0.0 and not w.in_town:   # 어그로 몬스터 확인은 0.25초마다
		_chk_t = 0.25
		for e in w.enemies():
			if not e.dead and e.aggro and (is_host or e.position.distance_squared_to(p.position) < 1100.0 * 1100.0):
				_fight_t = maxf(_fight_t, 1.0)
				break
	if _fight_t > 0.0:
		return GAP_FIGHT
	return GAP_MOVE if _move_t > 0.0 else GAP_IDLE


@rpc("any_peer", "unreliable_ordered", "call_remote", 1)   # 채널 1: 내 상태 (최신 것만)
func _pstate(key: String, d: Array) -> void:
	var w := world()
	var from := multiplayer.get_remote_sender_id()
	if w and scene_key(w) == key:
		if from == host_id:
			_mis_at = 0
		w.net_pstate(from, d)
	elif w:
		if from == host_id and _mis_at == 0:   # 방장은 다른 맵에 있어요 (오래 그러면 따라가요: _sync_tick)
			_mis_at = Time.get_ticks_msec()
		w.net_peer_away(from)


@rpc("any_peer", "unreliable_ordered", "call_remote", 2)   # 채널 2: 몬스터 위치 (최신 것만)
func _esnap(key: String, d: PackedFloat32Array) -> void:
	if multiplayer.get_remote_sender_id() != host_id:   # 방장이 막 바뀌는 순간엔 이게 먼저 올 수 있어요 → 조용히 버려요
		return
	var w := world()
	if w and scene_key(w) == key:
		host_pid = multiplayer.get_remote_sender_id()
		w.net_esnap(d)


## 공격·스킬 모션
func anim(kind: int, v: float) -> void:
	if send_ok() and world():
		_anim.rpc(scene_key(world()), kind, v)


@rpc("any_peer", "unreliable")   # 모션은 놓쳐도 괜찮아요 (믿을 수 있는 줄을 막지 않게)
func _anim(key: String, kind: int, v: float) -> void:
	var w := world()
	if w and scene_key(w) == key:
		w.net_anim(multiplayer.get_remote_sender_id(), kind, v)


## 효과 그림 (FX.ring 등) — 피해 숫자(text_at)는 보내지 않아요
func fx(fn: String, args: Array) -> void:
	var w := world()
	if send_ok() and w:
		_fx.rpc(scene_key(w), fn, args)


@rpc("any_peer", "unreliable")
func _fx(key: String, fn: String, args: Array) -> void:
	var w := world()
	if w == null or scene_key(w) != key:
		return
	mute += 1
	var L: Node = w.fx_layer
	match fn:
		"ring": FX.ring(L, args[0], args[1], args[2], args[3], bool(args[4]) if args.size() > 4 else false)
		"burst": FX.burst(L, args[0], args[1], args[2], args[3])
		"slash": FX.slash(L, args[0], args[1], args[2], args[3])
		"line": FX.line(L, args[0], args[1], args[2], args[3], args[4], args[5])
		"beam": FX.beam(L, args[0], args[1], args[2])
		"sheetfly": SheetFX.fly(L, args[0], args[1], args[2], args[3], args[4], float(args[5]) if args.size() > 5 else 0.0)
		"sheetrun": SheetFX.run(L, args[0], args[1], args[2], args[3], args[4], args[5])
		"sheet": SheetFX.play(L, args[0], args[1], args[2], args[3], args[4], args[5], args[6], args[7], args[8], args[9])
	mute -= 1


## 투사체 그림
func proj(p: Projectile) -> void:
	var w := world()
	if send_ok() and w:
		_proj.rpc(scene_key(w), [p.position, p.vel, p.spr, p.col, p.radius, p.scale_k, p.max_dist, p.from_player, p.dmg if not p.from_player else 0.0, p.magic, p.slow_t, p.debuff, p.debuff_v, p.shooter.nid if p.shooter is Enemy else -1, p.lift, p.lx])


@rpc("any_peer", "unreliable")
func _proj(key: String, a: Array) -> void:
	var w := world()
	if w == null or scene_key(w) != key:
		return
	mute += 1
	var pr := Projectile.new()
	pr.world = w
	pr.visual = true
	pr.position = a[0]
	pr.vel = a[1]
	pr.spr = a[2]
	pr.col = a[3]
	pr.radius = a[4]
	pr.scale_k = a[5]
	pr.max_dist = a[6]
	pr.from_player = a[7]
	pr.dmg = 0.0
	if a.size() > 13:   # 몬스터 탄: 내 캐릭터에 맞는지는 내 화면에서
		pr.dmg = float(a[8])
		pr.magic = bool(a[9])
		pr.slow_t = float(a[10])
		pr.debuff = str(a[11])
		pr.debuff_v = float(a[12])
		pr.shooter = w.eid.get(int(a[13]))
	if a.size() > 15:   # 총구·지팡이 끝에서 나가게
		pr.lift = float(a[14])
		pr.lx = float(a[15])
	w.proj_layer.add_child(pr)
	mute -= 1


## 장판 그림 (따라다니는 대상: 나 = "p", 몬스터 = 번호)
func zone(z: Zone) -> void:
	var w := world()
	if not send_ok() or w == null or not is_instance_valid(z):
		return
	var fw := ""
	if z.follow == w.player:
		fw = "p"
	elif z.follow is Enemy:
		fw = "e%d" % z.follow.nid
	_zone.rpc(scene_key(w), [z.position, z.r, z.life - z._t, z.col, fw])


@rpc("any_peer", "unreliable")
func _zone(key: String, a: Array) -> void:
	var w := world()
	if w == null or scene_key(w) != key:
		return
	var z := Zone.new()
	z.world = w
	z.visual = true
	z.position = a[0]
	z.r = a[1]
	z.life = a[2]
	z.col = a[3]
	var fw: String = a[4]
	if fw == "p":
		z.follow = w.others.get(multiplayer.get_remote_sender_id())
	elif fw.begins_with("e"):
		z.follow = w.eid.get(int(fw.substr(1)))
	w.fx_layer.add_child(z)


## 그림자 몬스터를 때림 → 방장에게 피해 보내기
## (한 대마다 보내면 광역기에 메시지가 쏟아져 렉이 생겨요 → 0.1초 모아 한 번에)
func edmg(nid: int, d: float) -> void:
	if online and not is_host:
		_dmg_buf[nid] = float(_dmg_buf.get(nid, 0.0)) + d


func _dmg_flush() -> void:
	var a := PackedFloat32Array()
	for k in _dmg_buf:
		a.append(float(k))
		a.append(float(_dmg_buf[k]))
	_dmg_seq += 1
	_pend.append([_dmg_seq, _dmg_buf.duplicate(), now_s()])
	_dmg_buf.clear()
	_edmgs.rpc_id(host_id, a, _dmg_seq)


@rpc("any_peer", "reliable")
func _edmgs(a: PackedFloat32Array, seq: int = 0) -> void:
	var w := world()
	if w == null or not is_host:
		return
	var from := multiplayer.get_remote_sender_id()
	dmg_acks[from] = maxi(int(dmg_acks.get(from, 0)), seq)
	var i := 0
	while i + 1 < a.size():
		w.net_edmg(int(a[i]), a[i + 1], from)
		i += 2


## 그림자 몬스터에 건 상태 (기절·둔화·표식·도발 …) → 방장에게
func estat(nid: int, st: Dictionary) -> void:
	if online and not is_host:
		_estat.rpc_id(host_id, nid, st)


@rpc("any_peer", "reliable")
func _estat(nid: int, st: Dictionary) -> void:
	var w := world()
	if w and is_host:
		w.net_estat(nid, st, multiplayer.get_remote_sender_id())


## 방장: 몬스터가 죽음 / 새로 생김
func edie(w: Node, nid: int) -> void:
	if online and is_host:
		_edie.rpc(scene_key(w), nid)


@rpc("authority", "reliable")
func _edie(key: String, nid: int) -> void:
	var w := world()
	if w and scene_key(w) == key:
		mute += 1
		w.net_edie(nid)
		mute -= 1


func espawn(w: Node, e: Enemy) -> void:
	if online and is_host and is_instance_valid(e):
		_espawn.rpc(scene_key(w), e.nid, e.key, e.position, e.xp, e.gold, e.elite, e.from_nest, int(e.get_meta("pn", -1)), e.minion)


@rpc("authority", "reliable")
func _espawn(key: String, nid: int, k: String, pos: Vector2, xp: float, gold: float, el: Array, nest := false, up := -1, mn := false) -> void:
	var w := world()
	if w and scene_key(w) == key:
		w.net_espawn(nid, k, pos, xp, gold, el, nest, up, mn)


## 방장의 몬스터가 다른 사람 캐릭터를 때림 → 그 사람에게
func hurt(peer: int, raw: float, magic: bool, src_nid: int) -> void:
	if online:
		_hurt.rpc_id(peer, raw, magic, src_nid)


@rpc("authority", "reliable")
func _hurt(raw: float, magic: bool, src_nid: int) -> void:
	var w := world()
	if w:
		w.net_hurt(raw, magic, src_nid)


## 방장: 다른 사람 소환수 그림자가 맞음 → 0.1초씩 모아서 주인에게 한 번에 보내요 (렉 줄이기)
func pet_hurt(peer: int, sid: int, raw: float, magic: bool, src_nid: int) -> void:
	if not online:
		return
	if not _pet_buf.has(peer):
		_pet_buf[peer] = {}
	var b: Dictionary = _pet_buf[peer]
	var k := "%d|%d|%d" % [sid, int(magic), src_nid]
	b[k] = float(b.get(k, 0.0)) + raw


func _pet_flush() -> void:
	for peer in _pet_buf:
		var list: Array = []
		for k in _pet_buf[peer]:
			var p: PackedStringArray = str(k).split("|")
			list.append([int(p[0]), p[1] == "1", int(p[2]), float(_pet_buf[peer][k])])
		if peer in multiplayer.get_peers():
			_pet_hurt.rpc_id(peer, list)
	_pet_buf.clear()


@rpc("authority", "reliable")
func _pet_hurt(list: Array) -> void:
	var w := world()
	if w:
		w.net_pet_hurt(list)


## 다른 사람에게 회복·보호막 (성직자·성기사·바드)
func help(peer: int, kind: String, v: float) -> void:
	if online:
		_help.rpc_id(peer, kind, v)


@rpc("any_peer", "reliable")
func _help(kind: String, v: float) -> void:
	var w := world()
	if w:
		w.net_help(kind, v, multiplayer.get_remote_sender_id())


## 방장이 포털에 들어감 → 모두 함께 이동
func portal(w: Node) -> void:
	if online and is_host:
		load_grace()
		_portal.rpc(scene_key(w))


@rpc("authority", "reliable")
func _portal(key: String) -> void:
	load_grace()
	var w := world()
	if w and scene_key(w) == key:
		w.net_portal()


## 일시정지: 멀티에서는 게임을 멈추지 않아요 (다른 사람은 계속 움직여요)
func pause(tree: SceneTree, v: bool) -> void:
	tree.paused = v and not online


## 장면 안 사건 (모닥불·상자·경고 장판·상태 이상·얼음 감옥 …): peer 0 이면 모두에게, 아니면 그 사람에게만
## 받는 쪽은 world.net_wev(kind, args, 보낸 사람) — 받아서 처리하는 동안은 다시 보내지 않아요 (mute)
func wev(kind: String, args: Array, peer := 0) -> void:
	var w := world()
	if not send_ok() or w == null:
		return
	if peer == 0:
		_wev.rpc(scene_key(w), kind, args)
	elif peer != me:
		_wev.rpc_id(peer, scene_key(w), kind, args)


@rpc("any_peer", "reliable")
func _wev(key: String, kind: String, args: Array) -> void:
	var w := world()
	if w and scene_key(w) == key:
		mute += 1
		w.net_wev(kind, args, multiplayer.get_remote_sender_id())
		mute -= 1


# ------------------------------------------------------------------ 방장 이어받기
func _new_uid() -> String:
	return Crypto.new().generate_random_bytes(8).hex_encode()


func _set_host(id: int) -> void:
	host_id = id
	host_pid = id
	is_host = id == me
	_host_gone_at = 0
	set_multiplayer_authority(id)   # @rpc("authority") 는 방장이 보낸 것만 받아요
	if room_code != "":
		Web.set_host(is_host)
	if not is_host:
		_lobby_open = false


## 원정 도중 나간 사람은 자리를 남겨 둬요 (돌아올 수 있게). 대기실에서 나간 사람은 그냥 빼요
func _to_gone(id: int) -> void:
	if not roster.has(id):
		return
	var r: Dictionary = roster[id]
	roster.erase(id)
	if running and str(r.get("u", "")) != "":
		gone[str(r.u)] = r


## 연결 소식: 내가 끊김 · 다시 붙음 · 못 붙음 · 다른 사람이 끊김
func _conn_evs(p: RoomPeer, now: int) -> void:
	var evs: Array = p.evs.duplicate()
	p.evs.clear()
	for e in evs:
		match str(e[0]):
			"down":
				rj_save()
				_down_at = now
				if world():
					get_tree().paused = true
			"up":
				_down_at = 0
				_show_wait("")
				for id in p.last_from:
					p.last_from[id] = now
				_away_at.clear()
				_who_at = now + 1000
				if world():
					get_tree().paused = false
					world().player.buff["inv"] = 3.0   # 끊긴 사이 몰려온 몬스터에게 바로 쓰러지지 않게
					_need_sync = not is_host
				_chat_local("— 다시 연결됐습니다")
			"lost":
				_lost()
				return
			"away":
				var id := int(e[1])
				if roster.has(id) and not _away_at.has(id):
					_away_at[id] = now
					_chat_local("— %s님의 연결이 끊겼습니다. 다시 들어오기를 기다립니다" % str(roster[id].get("n", "누군가")))
					if world():
						world().net_peer_away(id)   # 끊긴 사람은 몬스터가 못 때려요
	for id in _away_at.keys():
		if int(p.last_from.get(id, 0)) > int(_away_at[id]):
			_away_at.erase(id)
			_chat_local("— %s님이 다시 연결됐습니다" % str(roster.get(id, {}).get("n", "누군가")))
	if _down_at > 0:
		if world():
			get_tree().paused = true
		_show_wait("연결이 끊겼습니다. 다시 연결하는 중… (%d초)" % maxi(0, 25 - (now - _down_at) / 1000))
	if _hello_at > 0 and now - _hello_at > 15000:   # 인사했는데 방장이 답이 없어요
		_hello_at = 0
		_on_failed()


## 이어받을 차례 (0 = 내가 첫 번째). 지금 이어져 있고 소식이 있는 사람만 세요
func _my_turn(p: RoomPeer, now: int) -> int:
	var ids: Array = roster.keys()
	ids.sort()
	var here := multiplayer.get_peers()
	var n := 0
	for id in ids:
		if id == me:
			return n
		if id == host_id or not id in here or _away_at.has(id):
			continue
		if running and now > _grace_until and now - int(p.last_from.get(id, 0)) > 5000:
			continue
		n += 1
	return -1   # 아직 원정대에 못 들어간 사람은 이어받지 않아요


func _watch_host(p: RoomPeer, now: int) -> void:
	if not _in_room:   # 아직 들어가는 중
		if _back and p.host_id == p._id and p._status == MultiplayerPeer.CONNECTION_CONNECTED:
			_reopen()   # 다시 들어갔는데 방에 방장이 없어요 → 내가 이어서 열어요
		return
	if now >= _who_at:   # 방장이라는 사람이 내가 아는 방장과 다르면 서로 확인해요
		_who_at = now + 3000
		for id in p._hosts:
			if bool(p._hosts[id]) and id != host_id:
				if is_host:
					_newhost.rpc_id(id, term, roster, opts, gone)
				else:
					_who.rpc_id(id)
	if is_host:
		return
	var quiet := 0   # 방장 소식이 끊긴 시간
	if not host_id in multiplayer.get_peers():
		if _host_gone_at == 0:
			_host_gone_at = now
		quiet = HOST_WAIT + now - _host_gone_at
	else:
		if _away_at.has(host_id):
			quiet = HOST_WAIT - DROP_WAIT + now - int(_away_at[host_id])
		if running and now > _grace_until and p.last_from.has(host_id):
			quiet = maxi(quiet, now - int(p.last_from[host_id]))
	if running and world() and quiet >= HOST_WAIT - DROP_WAIT + 400:   # 남은 사람은 튕긴 게 아니에요: 곧 이어진다고 크게 알려요
		_note("%s님(방장)의 연결이 끊겼습니다\n원정은 그대로입니다 · %d초 뒤 다른 사람이 이어받습니다" % [str(roster.get(host_id, {}).get("n", "방장")), maxi(1, ceili((HOST_WAIT - quiet) / 1000.0))])
	else:
		_note("")
	if quiet < HOST_WAIT:
		return
	var turn := _my_turn(p, now)
	if turn >= 0 and quiet >= HOST_WAIT + TURN * turn:
		_become_host()


func _become_host() -> void:
	term += 1
	_set_host(me)
	var here := multiplayer.get_peers()
	for id in roster.keys():
		if id != me and not id in here:
			_to_gone(id)
	if room_pw == "":
		room_pw = join_pw
	room_name = str(opts.get("rn", room_name))
	dmg_acks = {}
	_dmg_buf.clear()   # 내 화면 체력에는 이미 빠져 있어요
	_pend.clear()
	_need_sync = false
	if not running and roster.has(me) and not _last_pick.is_empty():
		roster[me].h = _last_pick[0]
		roster[me].b = _last_pick[1]
	_newhost.rpc(term, roster, opts, gone)
	var w := world()
	if w:
		w.net_host_now()
	_chat_all("— 이제 %s님이 방장입니다" % my_name)
	_host_banner("내가 방장입니다")
	_push_roster()


## 새 방장이에요 (보낸 사람이 방장)
@rpc("any_peer", "reliable")
func _newhost(t: int, r: Dictionary, o: Dictionary, g: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if id == host_id:
		term = maxi(term, t)
		return
	if t < term or (t == term and id > host_id):   # 내가 아는 방장이 더 새 방장이에요
		if is_host:
			_newhost.rpc_id(id, term, roster, opts, gone)
		return
	var was := is_host
	term = t
	roster = r
	opts = o
	gone = g
	_set_host(id)
	if _hello_at > 0 and not r.has(me):   # 받아 주기 전에 방장이 바뀌었어요 → 새 방장에게 다시 인사
		_hello_at = Time.get_ticks_msec()
		_hello.rpc_id(id, my_name, my_ep(), join_pw, uid)
	for q in _pend:   # 옛 방장이 못 받은 내 피해는 새 방장에게
		for k in q[1]:
			_dmg_buf[k] = float(_dmg_buf.get(k, 0.0)) + float(q[1][k])
	_pend.clear()
	var w := world()
	if w:
		if was:
			w.net_not_host()
		w.net_again()
	_need_sync = running
	_sync_at = Time.get_ticks_msec() + 1000
	_host_banner("이제 %s님이 방장입니다" % str(r.get(id, {}).get("n", "다른 사람")))
	if not running and r.has(me) and not _last_pick.is_empty():
		_pick.rpc_id(id, _last_pick[0], _last_pick[1], false if was else _last_pick[2], my_ep(), my_core(), Meta.slot)
	roster_changed.emit()


@rpc("any_peer", "reliable")
func _who() -> void:
	if is_host:
		_newhost.rpc_id(multiplayer.get_remote_sender_id(), term, roster, opts, gone)


# ------------------------------------------------------------------ 지금 상황 맞추기
## 다시 들어왔거나, 방장이 바뀌었거나, 놓친 게 있으면 방장에게 물어봐요 (받을 때까지 2초마다)
func _sync_tick(now: int) -> void:
	if is_host:
		_need_sync = false
		return
	var w := world()
	if w == null or w._leaving or not w._ready_done:
		_mis_at = 0
		return
	if _mis_at > 0 and now - _mis_at > 8000:   # 방장과 8초 넘게 다른 맵에 있어요
		_mis_at = 0
		_need_sync = true
	if _need_sync and now >= _sync_at:
		_sync_at = now + 2000
		_ask.rpc_id(host_id)


@rpc("any_peer", "reliable")
func _ask() -> void:
	var w := world()
	if is_host and w and w._ready_done and not w._leaving:
		_sync.rpc_id(multiplayer.get_remote_sender_id(), w.net_world())


@rpc("authority", "reliable")
func _sync(d: Dictionary) -> void:
	var w := world()
	if w == null or w._leaving or not w._ready_done or not _need_sync:
		return
	if scene_key(w) == str(d.key):
		_need_sync = false
		mute += 1
		w.net_sync(d, _fresh)
		mute -= 1
		_fresh = false
		return
	# 방장이 있는 맵으로 따라가요 (도착하면 다시 물어봐요)
	w.net_follow(int(d.act), bool(d.town))


# ------------------------------------------------------------------ 하던 원정에 다시 들어가기
## 원정하는 동안 10초마다 내 상태를 따로 적어 둬요 (혼자 하는 원정 저장과는 다른 파일이에요).
## 게임이 꺼지거나 연결이 끊겨도 같은 방에 하던 그대로 돌아와요. 원정이 끝나면 지워요
const RJ_LIFE := 3 * 3600
var _rj: Dictionary = {}
var _rj_t := 10.0
var _back := false       # 다시 들어가는 중
var _fresh := false      # 방금 다시 들어와서 동료 곁으로 옮겨야 함


func _rj_path() -> String:
	return OS.get_environment("AE_REJOIN") if OS.has_environment("AE_TEST") else "user://rejoin.dat"   # 시험할 때는 정해 준 곳에만


func rj_save() -> void:
	var w := world()
	var path := _rj_path()
	if path == "" or room_code == "" or not running or Meta.settled or w == null or w.player == null or not w._ready_done or w._leaving:
		return
	if w.cleared and Game.act >= Game.acts_total():   # 마지막 보스를 잡은 뒤: 그 전에 적어 둔 것을 남겨요 (정산을 못 받고 꺼졌을 때)
		return
	var g: Dictionary = gone.duplicate(true)
	for id in roster:
		if id != me and str(roster[id].get("u", "")) != "":
			g[str(roster[id].u)] = roster[id]
	var d := {"v": 1, "code": room_code, "uid": uid, "t": Time.get_unix_time_from_system(), "ns": ns(), "slot": Meta.slot, "who": Meta.who,
		"run": w.net_run(), "mine": roster.get(me, {}), "gone": g, "opts": opts, "term": term, "pw": room_pw if room_pw != "" else join_pw,
		"dead": w.player.dead, "clr": w.cleared, "rdy": w._town_ready.has(me)}
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_var(d)
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path))


func rj_clear() -> void:
	_rj = {}
	var path := _rj_path()
	if path != "" and FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## 다시 들어갈 수 있는 원정 (없으면 빈 사전). 같은 판·같은 아이디·같은 슬롯, 3시간 안
func can_rejoin() -> Dictionary:
	var path := _rj_path()
	if path == "" or not by_code() or not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	var d = f.get_var() if f and f.get_length() > 8 else null
	if not d is Dictionary or int(d.get("v", 0)) != 1 or str(d.get("ns", "")) != ns():
		return {}
	if int(d.get("slot", -1)) != Meta.slot or str(d.get("who", "")) != Meta.who or Time.get_unix_time_from_system() - float(d.get("t", 0)) > RJ_LIFE:
		return {}
	return d


func rejoin(nm: String) -> String:
	leave()
	_rj = can_rejoin()
	if _rj.is_empty():
		return "다시 들어갈 원정이 없습니다"
	join_pw = str(_rj.get("pw", ""))
	return join_room(str(_rj.code), nm, true)


var _retry_until := 0    # 이때까지는 저절로 다시 들어가 봐요
## 다시 붙기를 25초 동안 못 했어요: 원정 화면이면 새로 들어가기를 해 보고, 그것도 안 되면 메인 화면으로 (거기서 다시 누를 수 있어요)
func _lost() -> void:
	var w := world()
	if w == null or not running:
		_on_server_gone()
		last_error = "인터넷 연결이 끊겨서 방에서 나왔습니다."
		net_error.emit(last_error)
		return
	_retry_until = Time.get_ticks_msec() + 60000
	w._leaving = true   # 이 화면은 이제 멈춘 채로 두고, 다시 들어가면 새로 만들어요 (혼자 하는 원정으로 저장되지 않게)
	_down_at = 0
	get_tree().paused = true
	var nm := my_name
	if rejoin(nm) != "":
		_to_menu("인터넷 연결이 끊겨서 방에서 나왔습니다.")
		return
	_show_wait("방에 다시 들어가는 중…")


func _to_menu(why: String) -> void:
	_retry_until = 0
	_show_wait("")
	last_error = why
	net_error.emit(why)
	var tr := get_tree()
	tr.paused = false
	if tr.current_scene and tr.current_scene.scene_file_path != "res://scenes/menu.tscn":
		tr.change_scene_to_file("res://scenes/menu.tscn")


## 방장: 이 원정에 있던 사람이면 받아 줘요
func _let_back(id: int, nm: String, u: String) -> bool:
	if u == "":
		return false
	var r: Dictionary = gone.get(u, {})
	for old in roster.keys():
		if old != me and str(roster[old].get("u", "")) == u:   # 옛 번호가 아직 남아 있어요
			r = roster[old]
			roster.erase(old)
			if world():
				world().net_peer_left(old)
	if r.is_empty():
		return false
	gone.erase(u)
	r = r.duplicate()
	r.n = nm
	roster[id] = r
	_push_roster()
	_chat_all("— %s님이 다시 들어왔습니다" % nm)
	var w := world()
	var here: bool = w != null and not w._leaving
	_welcome.rpc_id(id, Game.run_seed, opts, w.act_i if here else Game.act, w.in_town if here else Game.in_town)
	return true


## 다시 들어온 사람: 적어 둔 내 상태를 꺼내서 방장이 있는 맵으로
@rpc("authority", "reliable")
func _welcome(seed_v: int, o: Dictionary, a: int, town: bool) -> void:
	if not _back or _rj.is_empty():
		return
	_back = false
	opts = o
	_need_sync = true
	_fresh = true
	_resume(a, town, false)
	Game.run_seed = seed_v


## 방에 아무도 없어요: 내가 방장이 되어 적어 둔 데서 이어서 열어요. 다른 사람도 '다시 들어가기'로 들어와요
func _reopen() -> void:
	var p := multiplayer.multiplayer_peer as RoomPeer
	_in_room = true
	me = p._id
	opts = _rj.opts
	term = int(_rj.get("term", 0)) + 1
	gone = _rj.gone
	roster = {me: _rj.mine}
	room_pw = join_pw
	room_name = str(opts.get("rn", ""))
	_back = false
	_set_host(me)
	_resume(int(_rj.run.act), bool(_rj.run.in_town), true)


func _resume(a: int, town: bool, own: bool) -> void:
	_retry_until = 0
	running = true
	load_grace()
	_show_wait("")
	var run: Dictionary = _rj.run
	Meta.apply_run(run)
	Game.tut = false
	Game.act = a
	Game.in_town = town
	Game.set_meta("net_dead", bool(_rj.get("dead", false)))
	Game.set_meta("net_clr", [bool(_rj.get("clr", false)), bool(_rj.get("rdy", false)), int(run.act)])
	if own and bool(_rj.get("clr", false)):   # 막 보스까지 잡았어요 → 다음 막 앞 마을
		Game.in_town = true
	if Game.in_town or int(run.cp.get("act", -1)) != a:
		Game.cp = {}
	elif not own:
		Game.cp["n_en"] = -1   # 몬스터는 방장에게 받아서 맞춰요
	get_tree().paused = false
	Game.show_loading("원정에 다시 들어가는 중", -1)
	get_tree().process_frame.connect(func(): get_tree().change_scene_to_file("res://scenes/world.tscn"), CONNECT_ONE_SHOT)


# ------------------------------------------------------------------ "다시 연결하는 중" 안내
var _wait_l: CanvasLayer = null
## 화면 위쪽에 잠깐 띄우는 안내 (게임은 계속돼요). 빈 글이면 지워요
var _note_l: CanvasLayer = null
func _note(t: String) -> void:
	if t == "":
		if _note_l != null:
			_note_l.queue_free()
			_note_l = null
		return
	if _note_l == null:
		_note_l = CanvasLayer.new()
		_note_l.layer = 110
		add_child(_note_l)
		var box := PanelContainer.new()
		box.name = "B"
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.05, 0.08, 0.88)
		sb.border_color = Color(1, 0.75, 0.35, 0.9)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		sb.set_content_margin_all(14)
		box.add_theme_stylebox_override("panel", sb)
		box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		box.grow_horizontal = Control.GROW_DIRECTION_BOTH
		box.offset_top = 150
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_note_l.add_child(box)
		var l := Label.new()
		l.name = "L"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_override("font", load("res://fonts/Pretendard-Bold.otf"))
		l.add_theme_font_size_override("font_size", 20)
		l.add_theme_color_override("font_color", Color(1, 0.92, 0.72))
		box.add_child(l)
	(_note_l.get_node("B/L") as Label).text = t


## 방장이 바뀌었다고 화면 가운데에 크게 (원정 중에만)
func _host_banner(t: String) -> void:
	_note("")
	var w := world()
	if running and w and w.hud:
		w.hud.banner(t, "원정은 그대로 이어집니다")


func _show_wait(t: String) -> void:
	if t == "":
		if _wait_l != null:
			_wait_l.queue_free()
			_wait_l = null
		return
	if _wait_l == null:
		_wait_l = CanvasLayer.new()
		_wait_l.layer = 120
		add_child(_wait_l)
		var bg := ColorRect.new()
		bg.color = Color(0.02, 0.02, 0.05, 0.6)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		_wait_l.add_child(bg)
		var l := Label.new()
		l.name = "L"
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_override("font", load("res://fonts/Pretendard-Bold.otf"))
		l.add_theme_font_size_override("font_size", 26)
		l.add_theme_color_override("font_color", Color(1, 0.9, 0.65))
		_wait_l.add_child(l)
	(_wait_l.get_node("L") as Label).text = t
