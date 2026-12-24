extends Node
## 멀티플레이 (최대 4명) — 오토로드 Net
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
const MAXP := 4

var online := false
var is_host := false
var me := 1
var _pet_buf: Dictionary = {}       # 방장: 소환수 그림자가 받은 피해를 잠깐 모아요 (사람 → {"번호|마법|몬스터": 피해})
var _pet_t := 0.0
var _dmg_buf: Dictionary = {}       # 참가자: 몬스터에게 준 피해를 0.1초 모아 한 번에 (몬스터 번호 → 피해)
var _dmg_t := 0.0
var my_name := "원정대장"
var roster: Dictionary = {}          # 피어 id → {n 이름, h 영웅, b 빌드, r 준비}
var opts := {"ep": 0, "diff": 0}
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
		return "방을 만들 수 없어요 (포트 %d 가 이미 쓰이는 중일 수 있어요)" % PORT
	multiplayer.multiplayer_peer = peer
	online = true
	is_host = true
	me = 1
	my_name = nm
	opts["rn"] = room_name
	roster = {1: {"n": nm, "h": "glad", "b": "", "r": false, "e": my_ep()}}
	roster_changed.emit()
	return ""


func join(ip: String, port: int, nm: String) -> String:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		return "접속할 수 없어요 (IP를 확인해 주세요)"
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
	my_name = nm
	opts["rn"] = room_name
	roster = {1: {"n": nm, "h": "glad", "b": "", "r": false, "e": my_ep()}}
	_lobby_open = true
	_lobby_push()
	roster_changed.emit()
	return ""


func join_room(code: String, nm: String) -> String:
	leave()
	code = code.strip_edges().to_upper()
	if code.length() != 4:
		return "방 코드 4글자를 넣어 주세요"
	(multiplayer as SceneMultiplayer).server_relay = false
	var p := RoomPeer.new()
	p.start(false, code, nm)
	multiplayer.multiplayer_peer = p
	online = true
	is_host = false
	my_name = nm
	room_code = code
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
	if not p.gaps.is_empty():
		var from_host: bool = p.gaps.has(1)
		p.gaps.clear()
		if from_host and not is_host:
			_on_server_gone()
			last_error = "창을 오래 가려 두는 동안 방장이 보낸 내용을 놓쳐서 방에서 나왔어요. (게임 창이 보이게 두어야 계속 이어져요)"
			net_error.emit(last_error)
			return
	if not _started():
		return
	var now := Time.get_ticks_msec()
	for id in roster:
		if id == me or not p.last_from.has(id):
			continue
		var on: bool = now - int(p.last_from[id]) > 2500
		if bool(away.get(id, false)) == on:
			continue
		if on and now < _grace_until:   # 막 이동 중: 맵을 만드는 몇 초 동안은 '자리 비움'이라 하지 않아요
			continue
		away[id] = on
		var nm := str(roster[id].get("n", "누군가"))
		if on:
			_chat_local(("— 방장 %s 님이 잠시 자리를 비웠어요 (창이 가려져 있으면 몬스터가 멈춰요)" if id == 1 else "— %s 님이 잠시 자리를 비웠어요") % nm)
		else:
			_chat_local("— %s 님이 돌아왔어요" % nm)


func leave() -> void:
	away.clear()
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


func _on_connected() -> void:
	me = multiplayer.get_unique_id()
	_hello.rpc_id(1, my_name, my_ep(), join_pw)


## 웹판: 방에 못 들어갔으면 그 까닭
func _fail_msg() -> String:
	var p := multiplayer.multiplayer_peer as RoomPeer
	return p.fail_msg if p else ""


func _on_failed() -> void:
	var fm := _fail_msg()
	leave()
	if fm != "":
		net_error.emit(fm)
	elif by_code():
		net_error.emit("방을 찾지 못했어요. 방 코드가 맞는지, 방장이 아직 방에 있는지 확인해 주세요.")
	else:
		net_error.emit("접속에 실패했어요. IP·포트와 방장의 방화벽을 확인해 주세요.")


func _on_server_gone() -> void:
	var fm := _fail_msg()
	leave()
	last_error = fm if fm != "" else "방장과 연결이 끊겼어요."
	net_error.emit(last_error)
	var tr := get_tree()
	tr.paused = false
	if tr.current_scene and tr.current_scene.scene_file_path != "res://scenes/menu.tscn":
		tr.change_scene_to_file("res://scenes/menu.tscn")


func _on_peer_connected(_id: int) -> void:
	pass


func _on_peer_disconnected(id: int) -> void:
	var nm := str(roster.get(id, {}).get("n", "누군가"))
	if is_host:
		roster.erase(id)
		_push_roster()
	_chat_local("— %s님이 방에서 나갔습니다" % nm)
	var w := world()
	if w:
		w.net_peer_left(id)


@rpc("any_peer", "reliable")
func _hello(nm: String, e: int, pw: String) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if room_pw != "" and pw != room_pw:
		_kick.rpc_id(id, "비밀번호가 틀렸어요.")
		return
	if _started():
		_kick.rpc_id(id, "이미 원정이 시작된 방이에요.")
		return
	if roster.size() >= MAXP:
		_kick.rpc_id(id, "방이 꽉 찼어요 (최대 %d명)." % MAXP)
		return
	roster[id] = {"n": nm, "h": "glad", "b": "", "r": false, "e": e}
	_chat_all("— %s님이 방에 들어왔습니다" % nm)
	_fit_ep()
	_push_roster()


@rpc("authority", "reliable")
func _kick(why: String) -> void:
	leave()
	net_error.emit(why)


func _started() -> bool:
	return get_tree().current_scene != null and get_tree().current_scene.scene_file_path == "res://scenes/world.tscn"


func _push_roster() -> void:
	_roster.rpc(roster, opts)
	roster_changed.emit()
	_lobby_push()


@rpc("authority", "reliable")
func _roster(r: Dictionary, o: Dictionary) -> void:
	roster = r
	opts = o
	roster_changed.emit()


## 내 영웅·빌드·준비 상태 바꾸기
func set_pick(h: String, b: String, ready: bool) -> void:
	if is_host:
		roster[1] = {"n": my_name, "h": h, "b": b, "r": ready, "e": my_ep(), "k": my_core(), "s": Meta.slot}
		_fit_ep()
		_push_roster()
	else:
		_pick.rpc_id(1, h, b, ready, my_ep(), my_core(), Meta.slot)


## 내 핵심 룬 id (대기실에서 서로 보여 줘요)
func my_core() -> String:
	return str(Meta.data.get("core", "")) if Meta.slot >= 0 else ""


@rpc("any_peer", "reliable")
func _pick(h: String, b: String, ready: bool, e: int, k: String, s: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if is_host and roster.has(id):
		roster[id] = {"n": roster[id].n, "h": h, "b": b, "r": ready, "e": e, "k": k.left(24), "s": s}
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
		_chat_all("— 아직 열지 않은 사람이 있어서 %s로 바꿨어요" % DB.episodes[m].n)


func set_opts(ep: int, diff: int) -> void:
	if is_host:
		opts = {"ep": mini(ep, open_ep()), "diff": diff, "rn": room_name}
		_push_roster()


func all_ready() -> bool:
	for id in roster:
		if id != 1 and not roster[id].r:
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
	return online and mute == 0


## 장면 열쇠: 같은 장면(같은 마을·같은 막)끼리만 메시지를 적용해요
func scene_key(w: Node) -> String:
	return ("t%d" if w.in_town else "a%d") % w.act_i


func _physics_process(dt: float) -> void:
	if not online:
		return
	if room_code != "":
		_watch_away()
		if not online:
			return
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
		if gap < GAP_IDLE or sig != _last_sig or _hb_t <= 0.0:   # 가만히: 바뀐 게 있거나(상점에서 산 아이템 등) 1초 지났을 때만
			_last_sig = sig
			_hb_t = 1.0
			_pstate.rpc(scene_key(w), st)
	if is_host and not w.in_town:
		var sg := GAP_FIGHT if _fight_t > 0.0 else GAP_IDLE   # 몬스터: 싸움이 없으면 천천히
		_snap_t = minf(_snap_t - dt, sg)
		if _snap_t <= 0:
			_snap_t = sg
			_esnap.rpc(scene_key(w), w.net_enemy_snap())


## 내 상태에서 보낸 시각을 빼고 반올림한 글 (바뀌었는지 비교용)
func _sig(st: Array) -> String:
	var pets: Array = []
	for q in st[10]:
		pets.append([q[0], roundi(q[1]), roundi(q[2]), roundi(q[6])])
	var bf: Array = []   # 버프는 종류만 (남은 시간은 계속 줄어서 빼요)
	for q in st[12]:
		bf.append([q[0], q[2]])
	return var_to_str([roundi(st[0]), roundi(st[1]), snappedf(st[2], 0.1), st[3], roundi(st[4]), st[5], st[6], st[7], st[8], roundi(st[9]), pets, st[11] > 0.0, bf, roundi(st[14]), st[15]])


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
	if w and scene_key(w) == key:
		w.net_pstate(multiplayer.get_remote_sender_id(), d)
	elif w:
		w.net_peer_away(multiplayer.get_remote_sender_id())


@rpc("authority", "unreliable_ordered", "call_remote", 2)   # 채널 2: 몬스터 위치 (최신 것만)
func _esnap(key: String, d: PackedFloat32Array) -> void:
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
		"ring": FX.ring(L, args[0], args[1], args[2], args[3])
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
		_proj.rpc(scene_key(w), [p.position, p.vel, p.spr, p.col, p.radius, p.scale_k, p.max_dist, p.from_player, p.dmg if not p.from_player else 0.0, p.magic, p.slow_t, p.debuff, p.debuff_v, p.shooter.nid if p.shooter is Enemy else -1])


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
	_edmgs.rpc_id(1, a, _dmg_seq)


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
		_estat.rpc_id(1, nid, st)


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
		_espawn.rpc(scene_key(w), e.nid, e.key, e.position, e.xp, e.gold, e.elite, e.from_nest)


@rpc("authority", "reliable")
func _espawn(key: String, nid: int, k: String, pos: Vector2, xp: float, gold: float, el: Array, nest := false) -> void:
	var w := world()
	if w and scene_key(w) == key:
		w.net_espawn(nid, k, pos, xp, gold, el, nest)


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
