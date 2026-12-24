extends Node
## 웹판(아티팩트) 다리 — 오토로드 Web
## 브라우저의 window.abyssNet (tools/artifact/abyss_boot.js) 과 이야기해요.
## - 멀티: RoomPeer 가 send / 받은 메시지를 써요 (IP 대신 Claude room)
## - 방 목록: db 의 lobby 문서
## - 우편함: db 의 mail · mailr
## PC판: 멀티(방 코드 · 방 목록)는 RelayNet 으로 Cloudflare 중계 서버에 모여요 (rooms = true). 우편함 등은 안 해요 (on = false).

signal lobby(list: Array)               # [{code, n 방장 이름, c 인원, s 시작됨, ep, diff, t}]
signal mail(d: Dictionary)              # {box:[...], owner, all:[...]}
signal mail_off(text: String)
signal mail_msg(ok: bool, text: String, sent: bool)
signal claimed(got: Array)              # [{id, b 휘장, sh 룬 파편}]
signal text_ev(k: String, id: String, v: String)   # 브라우저 글칸: send(Enter) · esc · back(폰 뒤로 가기)

var on := false                          # 웹판인지 (window.abyssNet 이 있는지)
var rooms := false                       # 방 코드 멀티를 쓸 수 있는지 (웹판 또는 PC판 중계 서버)
var is_ready := false
var has_db := false
var is_owner := false
var _net = null                          # window.abyssNet
var peer = null                          # 지금 쓰는 RoomPeer (없으면 null)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.has_feature("web"):
		_net = RelayNet.new()   # PC판: 중계 서버
		_net.ns = RelayNet.make_ns()
		add_child(_net)
		rooms = true
		is_ready = true
		return
	var win = JavaScriptBridge.get_interface("window")
	if win == null:
		return
	_net = win.abyssNet
	on = _net != null
	rooms = on
	if on and _net.setNs != null:   # 중계 서버 방 묶음 (버전 · 테스트서버)
		_net.setNs(RelayNet.make_ns())
	_txt = win.abyssText


## 매 프레임: 브라우저에 쌓인 일을 가져와 나눠 줘요
func _process(_dt: float) -> void:
	if rooms:
		pump()
	if _txt != null:
		var s = _txt.poll()
		if s != null and str(s) != "":
			var list = JSON.parse_string(str(s))
			if list is Array:
				for e in list:
					if e is Dictionary:
						text_ev.emit(str(e.get("k", "")), str(e.get("id", "")), str(e.get("v", "")))


# ------------------------------------------------------------------ 글칸 (채팅)
var _txt = null                          # window.abyssText


## 브라우저 글칸 쓸 수 있나 (웹판)
func text_ok() -> bool:
	return _txt != null


## 게임 화면의 r 자리(화면 크기 vp 기준)에 글칸을 띄워요. 이미 열려 있으면 자리만 옮겨요
## kind: "id" 아이디 · "pw" 비밀번호(가려서 보여요) · "newpw" 새 비밀번호 · "rec" 복구 코드. 브라우저가 비밀번호를 기억해 줄 수 있어요
## val 을 주면 그 글자로 채워 두고 Enter 로 지우지 않아요 (바뀔 때마다 change 소식)
func text_open(id: String, r: Rect2, vp: Vector2, ph: String, focus: bool, val = null, kind := "", maxl := 20) -> void:
	if _txt == null:
		return
	if val == null:
		_txt.open(id, r.position.x / vp.x, r.position.y / vp.y, r.size.x / vp.x, r.size.y / vp.y, ph, focus)
	else:
		_txt.open(id, r.position.x / vp.x, r.position.y / vp.y, r.size.x / vp.x, r.size.y / vp.y, ph, focus, str(val), kind, maxl)


## 브라우저 글칸에 지금 적힌 글자 (없으면 null)
func text_get(id: String):
	if _txt == null:
		return null
	return _txt.get(id)


func text_close(id: String) -> void:
	if _txt != null:
		_txt.close(id)


func pump() -> void:
	var s = _net.poll()
	if s is Array:   # PC판 중계 서버는 바로 목록을 줘요
		if s.is_empty():
			return
	elif s == null or str(s) == "":
		return
	var list = s if s is Array else JSON.parse_string(str(s))
	if not list is Array:
		return
	for e in list:
		if not e is Dictionary:
			continue
		match str(e.get("t", "")):
			"ready":
				is_ready = true
				has_db = bool(e.get("db", false))
				is_owner = bool(e.get("owner", false))
			"pkt", "peer", "joined", "joinfail", "gap", "down", "up", "lost", "host", "away":
				if peer != null:
					peer.feed(e)
			"lobby":
				var out: Array = []
				var now := float(e.get("now", 0))
				for r in e.get("list", []):
					if r is Dictionary and now - float(r.get("t", 0)) < 40000.0 and not bool(r.get("s", false)):
						out.append(r)
				lobby.emit(out)
			"mail":
				mail.emit(e)
			"mailoff":
				mail_off.emit(str(e.get("m", "")))
			"mailmsg":
				mail_msg.emit(bool(e.get("ok", false)), str(e.get("m", "")), bool(e.get("sent", false)))
			"claimed":
				claimed.emit(e.get("got", []))


# ------------------------------------------------------------------ 멀티
func join(code: String, id: int, nm: String) -> void:
	if rooms:
		_net.join(code, id, nm)


func leave() -> void:
	if rooms:
		_net.leave()


## 내가 방장인지 (바뀔 때마다): 새로 들어오는 사람이 방장을 찾게
func set_host(v: bool) -> void:
	if on:
		if _net.setHost != null:
			_net.setHost(v)
	elif rooms:
		_net.set_host(v)


## ch: 1 이상이면 "가장 새 것만 중요한 상태" (위치·몬스터) — 브라우저 쪽이 채널마다 최신 하나만 먼저 실어요
func send(to: int, reliable: bool, data: PackedByteArray, ch := 0) -> void:
	if rooms:
		_net.send(to, reliable, Marshalls.raw_to_base64(data), ch)


# ------------------------------------------------------------------ 방 목록
func lobby_watch(v: bool) -> void:
	if on:
		_net.lobbyWatch(v)
	elif rooms:
		_net.lobby_watch(v)


func lobby_set(code: String, info: Dictionary) -> void:
	if on:
		_net.lobbySet(code, JSON.stringify(info))
	elif rooms:
		_net.lobby_set(code, JSON.stringify(info))


func lobby_close(code: String) -> void:
	if on:
		_net.lobbyClose(code)
	elif rooms:
		_net.lobby_close(code)


# ------------------------------------------------------------------ 우편함
func mail_init() -> void:
	if on:
		_net.mailInit()


func mail_claim(ids: Array, slot: int) -> void:
	if on:
		_net.mailClaim(JSON.stringify(ids), slot)


func mail_code(t: String) -> void:
	if on:
		_net.mailCode(t)


func mail_send(d: Dictionary) -> void:
	if on:
		_net.mailSend(JSON.stringify(d))


func mail_delete(id: String) -> void:
	if on:
		_net.mailDelete(id)


## 렉 측정기용 통신 수치 (브라우저가 1초마다 셈). 웹판이 아니면 빈 것
func stats() -> Dictionary:
	if not rooms or _net == null:
		return {}
	var s = _net.stats()
	var d = s if s is Dictionary else JSON.parse_string(str(s))
	return d if d is Dictionary else {}
