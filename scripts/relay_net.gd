class_name RelayNet
extends Node
## PC판 멀티: Cloudflare 중계 서버(tools/relay)에 방 코드로 모여요.
## 웹판의 window.abyssNet (tools/artifact/abyss_boot.js) 과 똑같은 약속으로 주고받아서, PC판·웹판·휴대폰이 한 방에 모일 수 있어요.
## Web 오토로드가 PC판에서 이걸 만들어 window.abyssNet 대신 써요 (join · leave · send · poll · stats · lobby…).
##
## 주고받는 방식 (abyss_boot.js 와 같아요):
##   - 0.05초마다 '내 상태 한 덩어리(presence)'를 보내요. 그 안에:
##       r = 꼭 가야 하는 메시지 [번호, 받을 사람, 내용, 이어짐]  (받는 쪽이 a 로 '여기까지 받음'을 알려 주면 지워요)
##       u = 놓쳐도 되는 것 [묶음 번호, [[받을 사람, 내용]...]]  (위치·몬스터는 채널마다 가장 새 것 하나만)
##       a = 내가 사람마다 어디까지 받았는지
##   - 큰 메시지는 2600 글자씩 나눠요. 한 덩어리는 4KB 안으로.

const DEFAULT_URL := "https://abyss-relay.abyss-game.workers.dev"
const LIMIT := 3900
const CHUNK := 2600
const HARD := 7600       # 서버가 받는 한도(8000) 안. 위치 소식이 커도 꼭 가야 하는 것 하나는 늘 실어요 (전에는 자리가 없으면 계속 밀렸어요)
const STALL := 30000     # 이만큼(ms) 답이 없는 사람은 기다리지 않아요
const RTO := 900         # 답이 이만큼 안 늘면 안 받은 데부터 다시 보내요
const FLUSH_MS := 50
## 연결이 끊겨도 바로 나간 걸로 보지 않아요: 내 연결이 끊기면 KEEP 동안 스스로 다시 붙고,
## 남들도 그 사람을 KEEP 동안 기다려 줘요 (그 사이 못 받은 것은 보낼 함에 남아 있어서 이어서 받아요)
const KEEP := 25000
const RETRY := 1500
const PROTO := "n4"      # 멀티 약속이 바뀌면 올려요: 약속이 다른 판끼리는 같은 방에 안 모여요 (섞이면 서로 말을 못 알아들어요)

var url := DEFAULT_URL   # 환경 변수 AE_RELAY 로 바꿀 수 있어요 (시험용)
var ns := ""             # 방 묶음 (Net.ns(): 버전 · 테스트서버). 묶음이 다르면 같은 방 코드라도 서로 안 만나요
var _ws: WebSocketPeer = null
var _joining := false
var _joined := false
var _join_t := 0
var _q: Array = []       # Web 이 poll() 로 가져갈 일들

var _my_id := 0
var _my_name := ""
var _mine: Dictionary = {}
var _sent_at := 0
var _flush_at := 0
var _others: Dictionary = {}   # 표식 → {p: 상태, v: 번호}
var _ver := 0

var _seq := 0
var _outbox: Array = []        # [번호, 받을 사람, 내용, 이어짐]
var _unrel: Array = []
var _state: Dictionary = {}
var _uc := 0
var _last: Dictionary = {}     # 사람 → 어디까지 받았나
var _last_u: Dictionary = {}
var _ack_of: Dictionary = {}   # 사람 → 내 것을 어디까지 받았나
var _seen: Dictionary = {}
var _known: Dictionary = {}
var _part: Dictionary = {}
var _ack_at: Dictionary = {}
var _sent := 0
var _prog_at := 0
var _last_min := -1
var _dirty := false
var _is_host := false          # 내가 방장인지 (소식에 h 로 실어요: 새로 온 사람이 방장을 찾게)
var _code := ""
var _down_at := 0              # 내 연결이 끊긴 시각 (0 = 이어져 있음)
var _retry_at := 0
var _gone_at: Dictionary = {}  # 사람 → 소식이 사라진 시각
var _dropped: Dictionary = {}  # 나간 걸로 친 사람 (다시 나타나면 k 로 알려 줘요: 새 번호로 다시 들어와야 해요)
var _host_of: Dictionary = {}  # 사람 → 방장이라고 알린 값

# 렉 측정기
var _m_pres := 0
var _m_bytes := 0
var _m_rew := 0
var _m_cnt: Dictionary = {}
var _m_rtt: Dictionary = {}
var _m_sent_at: Dictionary = {}
var _m_t0 := 0
var _m_out: Dictionary = {}

# 방 목록
var _lobby_on := false
var _lobby_t := 0.0
var _lobby_busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var e := OS.get_environment("AE_RELAY")
	if e != "":
		url = e.trim_suffix("/")


## 방 묶음 이름: 버전 (테스트서버면 앞에 test-)
static func make_ns() -> String:
	var v := str(ProjectSettings.get_setting("application/config/version", "0"))
	return ("test-" if Practice.on() else "") + v + "-" + PROTO


func _nsq() -> String:
	return ("?ns=" + ns.uri_encode()) if ns != "" else ""


func _ws_url() -> String:
	return url.replace("https://", "wss://").replace("http://", "ws://")


func _now() -> int:
	return Time.get_ticks_msec()


func _ev(o: Dictionary) -> void:
	_q.append(o)


func _reset() -> void:
	_sent = 0
	_prog_at = 0
	_last_min = -1
	_seq = 0
	_outbox = []
	_unrel = []
	_state = {}
	_uc = 0
	_last = {}
	_last_u = {}
	_ack_of = {}
	_seen = {}
	_known = {}
	_part = {}
	_ack_at = {}
	_others = {}
	_mine = {}
	_down_at = 0
	_gone_at = {}
	_dropped = {}
	_host_of = {}


# ------------------------------------------------------------------ 방
func join(code: String, id: int, nm: String) -> void:
	leave()
	_reset()
	_my_id = id
	_my_name = nm.left(24)
	_code = code
	var err := _open()
	if err != OK:
		_ws = null
		_ev({"t": "joinfail", "m": "게임 서버에 연결하지 못했습니다. 인터넷을 확인해 주세요."})
		return
	_joining = true
	_join_t = _now()


func _open() -> int:
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 20
	_ws.outbound_buffer_size = 1 << 20
	return _ws.connect_to_url(_ws_url() + "/room/" + _code.uri_encode() + _nsq())


## 내가 방장인지 바뀌면 불러요 (모두의 소식에 실려요)
func set_host(v: bool) -> void:
	_is_host = v
	_dirty = true


var _closing: Array = []   # 닫는 중인 연결 [연결, 시각]: 바로 버리면 마지막 소식(나가요)이 못 가서 남들이 25초를 기다렸어요
func leave() -> void:
	if _ws != null:
		if _joined and _down_at == 0:   # 일부러 나가요 (x): 남들이 기다리지 않게
			_mine["x"] = 1
			_send_mine()
		_ws.close(1000, "bye")
		_closing.append([_ws, _now()])
	_ws = null
	_joining = false
	_joined = false
	_down_at = 0
	_is_host = false


## 게임 창을 닫을 때도 일부러 나가는 것으로 알려요
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		leave()
		for i in 15:   # 창이 닫히기 전에 소식이 나갈 틈 (길어야 0.15초)
			_poll_closing()
			if _closing.is_empty():
				break
			OS.delay_msec(10)


func _poll_closing() -> void:
	for c in _closing.duplicate():
		c[0].poll()
		if c[0].get_ready_state() == WebSocketPeer.STATE_CLOSED or _now() - int(c[1]) > 3000:
			_closing.erase(c)


## 내 연결이 끊김: KEEP 동안 스스로 다시 붙어요. 그동안 남들은 그대로 있는 걸로 봐요
func _down() -> void:
	if _ws != null:
		_ws.close()
	_ws = null
	if _down_at == 0:
		_down_at = _now()
		_retry_at = _down_at + 300
		_ev({"t": "down"})
	else:
		_retry_at = _now() + RETRY


## 다시 붙는 중: 한 번에 하나씩 (5초 안에 안 열리면 새로)
func _redial() -> void:
	if _ws == null:
		if _now() - _down_at > KEEP:
			_joined = false
			_down_at = 0
			_ev({"t": "lost"})
		elif _now() >= _retry_at:
			_join_t = _now()
			if _open() != OK:
				_down()
		return
	if _ws.get_ready_state() != WebSocketPeer.STATE_OPEN and _now() - _join_t > 5000:
		_down()


func _fail(why: String) -> void:
	var was := _joining
	_joining = false
	_joined = false
	if _ws != null:
		_ws.close()
	_ws = null
	if was:
		_ev({"t": "joinfail", "m": "방이 가득 찼습니다." if why == "full" else "게임 서버에 연결하지 못했습니다 (%s). 인터넷을 확인하고 잠시 뒤에 다시 해 주세요." % why})


func _process(dt: float) -> void:
	_lobby_tick(dt)
	if not _closing.is_empty():
		_poll_closing()
	if _joined and _down_at > 0:
		_redial()
	if _ws == null:
		return
	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_CLOSED:
		if _joined:   # 들어가 있다가 끊기면: 스스로 다시 붙어요
			_down()
			return
		_fail("연결 끊김")
		return
	if st != WebSocketPeer.STATE_OPEN:
		if _joining and _now() - _join_t > 8000:
			_fail("시간 초과")
		return
	while _ws != null and _ws.get_available_packet_count() > 0:
		var txt := _ws.get_packet().get_string_from_utf8()
		var d = JSON.parse_string(txt)
		if not d is Dictionary:
			continue
		if d.has("err"):
			if _joined:   # 다시 붙는데 자리가 없음 (끊긴 내 옛 자리가 아직 남아 있을 때): 조금 뒤 다시
				_down()
				return
			_fail(str(d.err))
			return
		if d.has("hello"):
			_others.clear()   # 다시 붙었을 때: 표식이 모두 새로 와요
			for e in d.get("all", []):
				if e is Array and e.size() == 2 and e[1] is Dictionary:
					_put(str(e[0]), e[1])
			if _joined and _down_at > 0:
				_down_at = 0
				_dirty = true
				_send_mine()
				_ev({"t": "up"})
			if _joining:
				_joining = false
				_joined = true
				_dirty = true
				_flush_at = _now()
				_ev({"t": "joined", "code": ""})
			continue
		if d.has("f"):
			var f := str(d.f)
			if d.has("bye"):
				var op: Dictionary = _others.get(f, {}).get("p", {})
				if int(op.get("x", 0)) == 1 and _known.has(int(op.get("id", 0))):   # 일부러 나간다는 소식과 끊김이 한꺼번에 왔어요
					_gone_at[int(op.id)] = 1
				_others.erase(f)
			elif d.get("p") is Dictionary:
				_put(f, d.p)
	if _joined and _down_at == 0:
		var now := _now()
		if now - _flush_at >= FLUSH_MS:
			_flush_at = now
			_pump()
			_flush()
		if now - _sent_at > 1500:   # 아무 일 없어도 가끔 다시 알려요 (서버가 잠들었다 깨도 새로 온 사람이 나를 보게)
			_send_mine()


## 소식 하나 넣기. 같은 사람이 새 표식으로 다시 붙었으면 옛 표식은 버려요 (늦게 끊기는 옛 연결이 남아 있을 수 있어요)
func _put(f: String, p: Dictionary) -> void:
	var id := int(p.get("id", 0))
	if not _others.has(f):
		for k in _others.keys():
			if int(_others[k].p.get("id", 0)) == id:
				_others.erase(k)
	_ver += 1
	_others[f] = {"p": p, "v": _ver}


func _send_mine() -> void:
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var s := JSON.stringify(_mine)
	_ws.send_text(s)
	_sent_at = _now()
	_m_bytes += s.length()


## Web 이 보내 달라는 것 (d 는 base64 글자). ch 1 이상 + 놓쳐도 되는 것 = 그 채널의 가장 새 것 하나만
func send(to: int, rel: bool, d: String, ch: int) -> void:
	if not _joined:
		return
	if not rel and ch > 0 and d.length() < LIMIT - 600:
		_state["%d:%d" % [to, ch]] = [to, d]
		_dirty = true
	elif rel:
		var i := 0
		while true:
			var more := 1 if i + CHUNK < d.length() else 0
			_seq += 1
			_outbox.append([_seq, to, d.substr(i, CHUNK), more])
			if not more:
				break
			i += CHUNK
		if _outbox.size() > 4000:
			_outbox = _outbox.slice(_outbox.size() - 4000)
		_dirty = true
	elif d.length() < CHUNK:
		_unrel.append([to, d])
		if _unrel.size() > 24:
			_unrel.pop_front()
		_dirty = true


func _flush() -> void:
	if not _dirty:
		return
	_dirty = false
	var a := []
	for k in _last:
		a.append([k, _last[k]])
	var pr := {"id": _my_id, "n": _my_name, "q": _seq, "a": a, "f": (_outbox[0][0] if not _outbox.is_empty() else _seq + 1), "h": 1 if _is_host else 0, "k": _dropped.keys()}
	var used := JSON.stringify(pr).to_utf8_buffer().size() + 96
	var u := []
	for k in _state:   # 위치는 언제나 먼저
		u.append(_state[k])
		used += str(_state[k][1]).length() + 16
	_state = {}
	var r := []
	var now := _now()
	if not _outbox.is_empty():
		var o0: int = _outbox[0][0]
		if _sent < o0 - 1 or (_sent >= o0 and now - _prog_at > RTO):   # 되감기: 안 받은 것부터 다시
			if _sent >= o0:
				_m_rew += 1
			_sent = o0 - 1
			_prog_at = now
	for e in _outbox:
		if e[0] <= _sent:
			continue
		var l: int = str(e[2]).length() + 32
		if used + l > LIMIT and (used + l > HARD or not r.is_empty()):
			break
		r.append(e)
		used += l
	if not r.is_empty():
		_sent = r[r.size() - 1][0]
	if not _outbox.is_empty():
		_dirty = true   # 더 보낼 게 있거나, 답이 올 때까지 같은 끝을 계속 알려요
	pr["r"] = r
	if not _unrel.is_empty():   # 효과 그림: 남은 자리에 새 것부터
		var fx := []
		for i in range(_unrel.size() - 1, -1, -1):
			var l2: int = str(_unrel[i][1]).length() + 16
			if used + l2 > LIMIT:
				continue
			fx.push_front(_unrel[i])
			used += l2
		_unrel = []
		u.append_array(fx)
	if not u.is_empty():
		_uc += 1
		pr["u"] = [_uc, u]
	_m_pres += 1
	if not r.is_empty():
		_m_sent_at[r[r.size() - 1][0]] = now
	_mine.merge(pr, true)
	_send_mine()


func _deliver(pid: int, d: String) -> void:
	_ev({"t": "pkt", "f": pid, "d": d})


func _pump() -> void:
	var alive := {}
	var now := _now()
	for lb in _others:
		var o: Dictionary = _others[lb]
		var pr: Dictionary = o.p
		var pid := int(pr.get("id", 0))
		if pid == 0 or pid == _my_id:
			continue
		if _dropped.has(pid):   # 이미 나간 걸로 친 사람: 새 번호로 다시 들어와야 해요
			if not _dropped[pid]:
				_dropped[pid] = true
				_dirty = true
			continue
		if int(pr.get("x", 0)) == 1:   # 일부러 나갔어요: 기다리지 않아요
			if _known.has(pid):
				_gone_at[pid] = 1
			continue
		if _my_id in (pr.get("k", []) as Array).map(func(z): return int(z)):   # 저쪽은 나를 이미 나간 걸로 쳤어요
			_joined = false
			_ws.close()
			_ws = null
			_ev({"t": "lost"})
			return
		alive[pid] = true
		_gone_at.erase(pid)
		if _known.has(pid) and int(pr.get("h", 0)) != int(_host_of.get(pid, 0)):   # 방장이 바뀜
			_host_of[pid] = int(pr.get("h", 0))
			_ev({"t": "host", "id": pid, "h": _host_of[pid]})
		if _seen.get(pid, -1) == o.v:
			continue
		_seen[pid] = o.v
		_m_cnt[pid] = int(_m_cnt.get(pid, 0)) + 1
		var r: Array = pr.r if pr.get("r") is Array else []
		if not _known.has(pid):
			_known[pid] = true
			_ack_at[pid] = now
			if pr.has("f") and int(pr.f) > 0:
				_last[pid] = int(pr.f) - 1
			elif not r.is_empty():
				_last[pid] = int(r[0][0]) - 1
			else:
				_last[pid] = int(pr.get("q", 0))
			_last_u[pid] = int(pr.u[0]) if pr.get("u") is Array else 0
			_host_of[pid] = int(pr.get("h", 0))
			_ev({"t": "peer", "id": pid, "on": true, "n": str(pr.get("n", "")).left(24), "h": _host_of[pid]})
		for e in r:
			if not e is Array or e.size() < 4:
				continue
			var s := int(e[0])
			if s <= int(_last[pid]):
				continue
			if s > int(_last[pid]) + 1:
				break   # 사이를 못 받았어요: 보낸 쪽이 되감아 다시 보내요
			_last[pid] = s
			_dirty = true
			var to := int(e[1])
			if to != 0 and to != _my_id:
				_part[pid] = ""
				continue
			_part[pid] = str(_part.get(pid, "")) + str(e[2])
			if int(e[3]) == 0:
				_deliver(pid, _part[pid])
				_part[pid] = ""
		if pr.has("f") and int(pr.f) > int(_last[pid]) + 1:   # 보낸 쪽이 이미 지워 버렸어요: 진짜 놓침
			_last[pid] = int(pr.f) - 1
			_part[pid] = ""
			_dirty = true
			_ev({"t": "gap", "f": pid})
		if pr.get("u") is Array and pr.u.size() >= 2 and int(pr.u[0]) != int(_last_u[pid]):
			_last_u[pid] = int(pr.u[0])
			for e in pr.u[1]:
				if e is Array and e.size() >= 2 and (int(e[0]) == 0 or int(e[0]) == _my_id):
					_deliver(pid, str(e[1]))
		for x in pr.get("a", []):
			if x is Array and x.size() >= 2 and int(x[0]) == _my_id:
				var v := int(x[1])
				if v != int(_ack_of.get(pid, -1)):
					_ack_at[pid] = now
					if _m_sent_at.has(v):
						_m_rtt[pid] = now - int(_m_sent_at[v])
				_ack_of[pid] = v
	for pid in _known.keys():
		if alive.has(pid):
			continue
		if not _gone_at.has(pid):   # 소식이 끊김: 바로 나간 걸로 보지 않고 다시 붙기를 기다려요
			_gone_at[pid] = now
			_ev({"t": "away", "id": pid})
		if _gone_at[pid] != 1:
			if now - int(_gone_at[pid]) < KEEP:
				continue
			_dropped[pid] = false
		_known.erase(pid)
		for dd in [_last, _last_u, _ack_of, _seen, _part, _ack_at, _gone_at, _host_of]:
			dd.erase(pid)
		_ev({"t": "peer", "id": pid, "on": false})
	# 모두가 받은 것은 보낼 함에서 지워요
	if _known.is_empty():
		if not _outbox.is_empty():
			_outbox = []
			_dirty = true
	else:
		var mn := 1 << 62
		var stalled := 0
		for pid in _known:
			if not _ack_of.has(pid):
				continue
			if int(_ack_of[pid]) >= _seq:
				_ack_at[pid] = now
			if int(_ack_of[pid]) < _seq and now - int(_ack_at.get(pid, 0)) > STALL:
				stalled += 1
				continue
			mn = mini(mn, int(_ack_of[pid]))
		if mn == 1 << 62 and stalled > 0:
			mn = _seq
		if mn != 1 << 62 and mn != _last_min:
			_last_min = mn
			_prog_at = now
		if mn != 1 << 62 and not _outbox.is_empty() and int(_outbox[0][0]) <= mn:
			_outbox = _outbox.filter(func(e): return int(e[0]) > mn)
			_dirty = true


## Web 이 매 프레임 가져가요
func poll() -> Array:
	if _joined and _down_at == 0:
		_pump()
	var out := _q
	_q = []
	return out


## 렉 측정기 (1초마다 새로 셈)
func stats() -> Dictionary:
	var now := _now()
	var dt := (now - _m_t0) / 1000.0
	if dt >= 1.0 or _m_out.is_empty():
		var peers := {}
		for pid in _known:
			peers[str(pid)] = {"hz": roundi(int(_m_cnt.get(pid, 0)) / maxf(dt, 0.001)), "rtt": int(_m_rtt.get(pid, 0)), "behind": maxi(0, _seq - int(_ack_of.get(pid, 0)))}
		_m_out = {"up": roundi(_m_pres / maxf(dt, 0.001)), "fail": 0, "kb": snappedf(_m_bytes / maxf(dt, 0.001) / 1024.0, 0.1), "rew": _m_rew, "ob": _outbox.size(), "peers": peers}
		_m_pres = 0
		_m_bytes = 0
		_m_rew = 0
		_m_cnt = {}
		_m_t0 = now
		for k in _m_sent_at.keys():
			if int(k) <= _seq - 3000:
				_m_sent_at.erase(k)
	return _m_out


# ------------------------------------------------------------------ 방 목록 (중계 서버 /lobby)
func lobby_watch(on: bool) -> void:
	_lobby_on = on
	_lobby_t = 0.0


func _lobby_tick(dt: float) -> void:
	if not _lobby_on or _lobby_busy:
		return
	_lobby_t -= dt
	if _lobby_t > 0.0:
		return
	_lobby_t = 4.0
	_lobby_busy = true
	_http("GET", "/lobby" + _nsq(), "", func(ok: bool, body: String):
		_lobby_busy = false
		var o = JSON.parse_string(body) if ok else null
		if o is Dictionary and o.get("list") is Array:
			_ev({"t": "lobby", "list": o.list, "now": float(o.get("now", Time.get_unix_time_from_system() * 1000.0))})
		else:
			_ev({"t": "lobby", "list": [], "err": 1, "now": Time.get_unix_time_from_system() * 1000.0}))


func lobby_set(code: String, json: String) -> void:
	_http("POST", "/lobby/" + code.uri_encode() + _nsq(), json, Callable())


func lobby_close(code: String) -> void:
	_http("DELETE", "/lobby/" + code.uri_encode() + _nsq(), "", Callable())


func _http(method: String, path: String, body: String, done: Callable) -> void:
	var h := HTTPRequest.new()
	h.timeout = 8.0
	add_child(h)
	h.request_completed.connect(func(res: int, code: int, _hd, b: PackedByteArray):
		if done.is_valid():
			done.call(res == HTTPRequest.RESULT_SUCCESS and code == 200, b.get_string_from_utf8())
		h.queue_free())
	var m := HTTPClient.METHOD_GET
	if method == "POST":
		m = HTTPClient.METHOD_POST
	elif method == "DELETE":
		m = HTTPClient.METHOD_DELETE
	var err := h.request(url + path, ["Content-Type: application/json"], m, body)
	if err != OK:
		if done.is_valid():
			done.call(false, "")
		h.queue_free()
