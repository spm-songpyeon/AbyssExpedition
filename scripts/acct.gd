extends Node
## 아이디 저장: 아이디마다 저장 슬롯 3칸을 서버(tools/relay/src/account.js)에 두고 어느 기기에서든 이어서 해요.
## Meta 가 만들어서 데리고 있어요 (Meta.acct). 화면은 id_win.gd.
##
## 저장은 늘 이 기기에 먼저 하고(인터넷이 없어도 돼요), 조금 뒤 서버에 올려요.
## 두 기기에서 번갈아 해도 잃거나 두 번 더하지 않게:
## - 서버 칸마다 번호(seq)가 있어요. 내가 아는 번호가 아니면 서버가 거절하고(409) 지금 저장을 돌려줘요 → 합쳐서 다시 올려요.
## - 합칠 때는 "마지막으로 서버와 같았던 내용" 뒤로 내가 바꾼 것만 얹어요 (Meta._merge3).
## - 올렸는데 답만 못 받은 경우: 저장에 "어느 기기의 몇 번째 저장까지 들어 있는지"(vv)를 적어 둬서, 이미 들어간 것을 또 더하지 않아요.

signal changed                 # 상태나 슬롯 내용이 바뀜 (화면 다시 그리기)

const GAP := 30.0              # 서버에는 적어도 이만큼(초) 띄워서 올려요
const SOON := 4.0
const RETRY := 60.0
const PW_MIN := 6
const PEND := 20

var meta = null                # 이 저장을 맡은 Meta
var url := ""                  # 서버 주소 ("" 이면 아이디를 못 써요)
var guest := false             # "아이디 없이 하기"를 골랐는지
var state := ""                # "" · busy 맞추는 중 · ok 서버에 저장됨 · net 인터넷 안 됨 · none 서버가 아직 준비 안 됨 · out 다시 들어가야 함
var synced := false            # 켠 뒤에 서버 저장을 한 번이라도 확인했는지
var copied := {}               # 이 기기의 저장(아이디 없이 하던 것) 중 아이디로 옮긴 것 {"슬롯": 아이디}
var _tok := ""
var _dev := ""                 # 이 기기 표식
var _busy := false
var _again := false
var _want := -1.0
var _last := -999.0
var _quitting := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


# ------------------------------------------------------------------ 이 기기에 적어 두는 것 (아이디 · 들어와 있다는 표)
func boot() -> void:
	if url == "":
		url = OS.get_environment("AE_RELAY")
	if url == "" and OS.has_feature("web"):
		var win = JavaScriptBridge.get_interface("window")
		url = str(win.abyssRelay) if win != null and win.abyssRelay != null else ""
	elif url == "":
		url = RelayNet.DEFAULT_URL
	var v = _me_read()
	if v is Dictionary:
		_dev = str(v.get("dev", ""))
		guest = bool(v.get("guest", false))
		copied = v.get("copied", {}) if v.get("copied") is Dictionary else {}
		_tok = str(v.get("tok", ""))
		if _tok != "" and url != "" and id_err(str(v.get("id", ""))) == "":
			meta.who = str(v.id)
	if _dev == "":
		_dev = _rnd(6)
	_hook_quit()


func _me_read() -> Variant:
	if meta._js != null and meta.prefix == "user://":
		return JSON.parse_string(str(meta._js.read("-me"))) if str(meta._js.read("-me")) != "" else null
	return meta._read(meta.prefix + "id.json")


func _me_save() -> void:
	var v := {"id": meta.who, "tok": _tok, "dev": _dev, "guest": guest, "copied": copied}
	if meta._js != null and meta.prefix == "user://":   # 웹판: 탭끼리 바로 보이는 곳에 (파일은 옛 탭이 되돌릴 수 있어요)
		meta._js.write("-me", JSON.stringify(v))
	else:
		meta._write(meta.prefix + "id.json", v)


static func _rnd(n: int) -> String:
	var s := ""
	for i in n:
		s += "%02x" % (randi() & 255)
	return s


## 켤 때 아이디 화면부터 보여 줄지 (아직 아이디도, "아이디 없이"도 안 골랐을 때)
func ask() -> bool:
	return url != "" and meta.who == "" and not guest


# ------------------------------------------------------------------ 아이디 · 비밀번호
static func id_err(id: String) -> String:
	if id.length() < 4 or id.length() > 16:
		return "아이디는 4~16자로 적어 주세요"
	for c in id:
		if not (c in "abcdefghijklmnopqrstuvwxyz0123456789_"):
			return "아이디는 영어·숫자·밑줄(_)만 쓸 수 있습니다"
	return ""


static func pw_err(pw: String) -> String:
	if pw.length() < PW_MIN:
		return "비밀번호는 %d자 이상으로 적어 주세요" % PW_MIN
	for c in pw:
		if c.unicode_at(0) < 33 or c.unicode_at(0) > 126:
			return "비밀번호는 영어·숫자·기호만 쓸 수 있습니다 (한글 자판인지 확인해 주세요)"
	return ""


## 비밀번호 글자는 이 기기 밖으로 나가지 않아요: 섞은 값만 보내고, 서버가 한 번 더 섞어서 남겨요
static func _mix(id: String, pw: String) -> String:
	var salt := ("abyss-id:" + id).to_utf8_buffer()
	var h := pw.to_utf8_buffer()
	for i in 2000:
		var c := HashingContext.new()
		c.start(HashingContext.HASH_SHA256)
		c.update(salt)
		c.update(h)
		h = c.finish()
	return h.hex_encode()


## 들어가기("in") · 새 아이디("new") · 비밀번호 바꾸기("reset"). {err: 이유} 또는 {rec: 복구 코드}
func enter(op: String, id: String, pw: String, rec := "") -> Dictionary:
	id = id.strip_edges().to_lower()
	var e := id_err(id)
	if e == "" and op != "in":
		e = pw_err(pw)
	elif e == "" and pw == "":
		e = "비밀번호를 적어 주세요"
	if e == "" and op == "reset" and rec.strip_edges() == "":
		e = "복구 코드를 적어 주세요"
	if e != "":
		return {"err": e}
	var o := await _call(op, id, {"pw": _mix(id, pw), "rec": rec})
	if o.has("err") or not o.has("token"):
		return {"err": _why(o)}
	_tok = str(o.token)
	guest = false
	meta.use_who(id)
	_me_save()
	_hook_quit()
	for i in meta.SLOTS:
		_reconcile(i, o.slots[i])
	state = "ok"
	synced = true
	changed.emit()
	_run(false)
	return {"rec": str(o.get("rec", ""))}


func _why(o: Dictionary) -> String:
	match str(o.get("err", "")):
		"taken": return "이미 있는 아이디입니다. 다른 아이디를 적어 주세요"
		"wrong": return "아이디나 비밀번호가 맞지 않습니다"
		"rec": return "아이디나 복구 코드가 맞지 않습니다"
		"wait": return "시도 횟수를 넘었습니다. %d분 뒤에 다시 해 주세요" % maxi(1, ceili(int(o.get("s", 60)) / 60.0))
		"none": return "아이디 서버가 아직 준비 중입니다. 지금은 '아이디 없이 하기'로 해 주세요"
		"net": return "서버에 연결하지 못했습니다. 인터넷을 확인해 주세요"
	return "서버 응답이 올바르지 않습니다. 잠시 뒤 다시 시도해 주세요"


func play_guest() -> void:
	guest = true
	_me_save()
	changed.emit()


## 이 기기에서 나가기 (못 올린 저장이 있으면 먼저 올려 보고, 안 되면 이 기기에 남아 있다가 다시 들어올 때 올라가요)
func leave() -> void:
	var id: String = meta.who
	if id == "":
		return
	if any_dirty():
		await _run(false)
	var t := _tok
	_tok = ""
	guest = false
	synced = false
	state = ""
	meta.use_who("")
	_me_save()
	_hook_quit()
	changed.emit()
	if t != "":
		_call("out", id, {"token": t})


# ------------------------------------------------------------------ 서버와 이야기하기
func _call(op: String, id: String, body: Dictionary) -> Dictionary:
	if url == "":
		return {"err": "net"}
	var h := HTTPRequest.new()
	h.timeout = 12.0
	add_child(h)
	if h.request(url + "/id/%s/%s" % [op, id], ["Content-Type: text/plain"], HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		h.queue_free()
		return {"err": "net"}
	var r: Array = await h.request_completed
	h.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS:
		return {"err": "net"}
	var txt: String = (r[3] as PackedByteArray).get_string_from_utf8()
	var o = JSON.parse_string(txt) if txt.begins_with("{") else null
	if not (o is Dictionary):
		return {"err": "none" if int(r[1]) == 404 else "odd"}
	return meta._fix(o)


func _fail(o: Dictionary) -> void:
	var e := str(o.get("err", ""))
	state = e if e in ["net", "none", "out"] else "net"
	if e != "out":
		_want = _now() + RETRY


# ------------------------------------------------------------------ 맞추기
## 마지막으로 서버와 같았던 내용: seq 서버 번호, m 저장, rh 원정 표식, vv 기기별 번호, pend 올렸는데 답을 못 받은 것
func _rec(i: int) -> Dictionary:
	var v = null
	if meta._js != null and meta.prefix == "user://":
		var s := str(meta._js.read(_rkey(i)))
		v = JSON.parse_string(s) if s != "" else null
		if v is Dictionary:
			v = meta._fix(v)
	else:
		v = meta._read(meta.prefix + "id_%s_slot%d_sync.json" % [meta.who, i])
	return v if v is Dictionary and v.has("seq") else _rec0(0)


func _rec0(seq: int) -> Dictionary:
	return {"seq": seq, "m": null, "rh": "", "vv": {}, "pend": []}


func _rec_set(i: int, v: Dictionary) -> void:
	if meta._js != null and meta.prefix == "user://":
		meta._js.write(_rkey(i), JSON.stringify(v))
	else:
		meta._write(meta.prefix + "id_%s_slot%d_sync.json" % [meta.who, i], v)


func _rkey(i: int) -> String:
	return "-%s-%d-sync" % [meta.who, i]


## 저장 시각·번호를 뺀 내용
func _sig(m: Variant) -> String:
	if not (m is Dictionary):
		return ""
	var d: Dictionary = m.duplicate()
	d.erase("rev")
	d.erase("ts")
	return JSON.stringify(d)


func _rh(r: Variant) -> String:
	return JSON.stringify(r).md5_text() if r is Dictionary else ""


func _dirty(l: Dictionary, s: Dictionary) -> bool:
	return _sig(l.m) != _sig(s.m) or (l.m != null and _rh(l.r) != str(s.rh))


func any_dirty() -> bool:
	if meta.who == "":
		return false
	for i in meta.SLOTS:
		if _dirty(meta._load(i), _rec(i)):
			return true
	return false


## 저장할 때마다 Meta 가 불러요: 조금 뒤에 모아서 올려요
func touch() -> void:
	if meta.who != "" and _tok != "" and _want < 0.0:
		_want = _now() + maxf(SOON, _last + GAP - _now())


func _process(_dt: float) -> void:
	if _want >= 0.0 and _now() >= _want and not _busy:
		_want = -1.0
		_run(state in ["net", "none"])


## 서버 저장을 읽어 와서 맞추기 (켤 때 · 슬롯 화면을 열 때)
func sync() -> void:
	await _run(true)


func _run(get_first: bool) -> void:
	if meta.who == "" or _tok == "" or url == "":
		return
	if _busy:
		_again = true
		while _busy:
			await get_tree().process_frame
		return
	_busy = true
	var id: String = meta.who
	_last = _now()
	_want = -1.0
	state = "busy"
	changed.emit()
	var ok := true
	if get_first:
		var o := await _call("get", id, {"token": _tok, "seqs": range(meta.SLOTS).map(func(i): return int(_rec(i).seq))})
		if id != meta.who:
			_busy = false
			return
		if o.has("err") or not (o.get("slots") is Array):
			_fail(o)
			ok = false
		else:
			for i in meta.SLOTS:
				if not o.slots[i].has("same"):
					_reconcile(i, o.slots[i])
			synced = true
	if ok:
		for i in meta.SLOTS:
			if not await _push(i, id):
				ok = false
				break
	if id == meta.who and ok:
		state = "ok"
	_busy = false
	changed.emit()
	if _again:   # 올리는 사이에 또 저장했으면 조금 뒤에 다시
		_again = false
		touch()


## 바뀐 칸 하나를 서버에 올려요. 다른 기기가 먼저 올렸으면 합쳐서 다시
func _push(i: int, id: String) -> bool:
	for n in 4:
		var l: Dictionary = meta._load(i)
		var s := _rec(i)
		if not _dirty(l, s):
			return true
		var d = null
		var vv := {}
		if l.m != null:
			if _born(l.m) == _born(s.m):
				vv = s.vv.duplicate()
			vv[_dev] = int(l.m.get("rev", 0))
			d = meta.pack(l.m, l.r, {"vv": vv})
			s.pend.append({"rev": vv[_dev], "m": l.m, "rh": _rh(l.r)})
			s.pend = s.pend.slice(-PEND)
			_rec_set(i, s)
		var o := await _call("put", id, {"token": _tok, "slot": i, "base": int(s.seq), "d": d})
		if id != meta.who:
			return false
		if not o.has("err"):
			_rec_set(i, {"seq": int(o.seq), "m": l.m, "rh": _rh(l.r), "vv": vv, "pend": []})
			return true
		if str(o.err) != "old" or not (o.get("cur") is Dictionary):
			_fail(o)
			return false
		_reconcile(i, o.cur)
	return false


func _born(m: Variant) -> String:
	return str(m.get("born", "")) if m is Dictionary else ""


## 서버 칸 sv {seq, ts, d} 를 이 기기 저장과 맞춰요 (서버 번호가 내가 아는 것과 다를 때만 불러요)
func _reconcile(i: int, sv: Dictionary) -> void:
	var l: Dictionary = meta._load(i)
	var s := _rec(i)
	var seq := int(sv.get("seq", 0))
	if seq < int(s.seq):   # 서버가 예전으로 돌아갔어요 (비워졌을 때 등): 이 기기 저장을 지키고 다시 올려요
		_rec_set(i, _rec0(seq))
		if sv.get("d") == null or l.m != null:
			return
		s = _rec0(seq)
	var o := {"m": null, "r": null, "vv": {}}
	if sv.get("d") != null:
		o = meta.unpack(str(sv.d))
		if o.has("err"):   # 못 읽는 저장: 건드리지 않아요
			push_warning("서버 저장 %d을 읽지 못했습니다: %s" % [i + 1, o.err])
			return
	var now_s := {"seq": seq, "m": o.m, "rh": _rh(o.r), "vv": o.vv, "pend": []}
	if not _dirty(l, s) or l.m == null:   # 이 기기에서는 안 바뀌었어요 → 서버 것 그대로
		_rec_set(i, now_s)
		if o.m == null and l.m != null:
			meta._write(meta._path(i) + ".gone", l.m)
		meta.put_server(i, o.m, o.r)
		return
	if o.m == null:   # 다른 기기에서 지웠지만 여기서 더 했어요 → 잃지 않게 이 기기 것을 다시 올려요
		_rec_set(i, _rec0(seq))
		return
	if _born(l.m) != _born(o.m):   # 같은 칸에 서로 다른 기록: 나중에 한 것을 쓰고, 다른 하나는 이 기기에 남겨 둬요
		var mine: bool = int(l.m.get("ts", 0)) >= int(o.m.get("ts", 0))
		meta._write(meta._path(i) + ".other", o.m if mine else l.m)
		if mine:
			_rec_set(i, _rec0(seq))
		else:
			_rec_set(i, now_s)
			meta.put_server(i, o.m, o.r)
		return
	# 기준: 서버 저장에 이 기기의 몇 번째 저장까지 들어 있는지 보고 고르기
	var base: Dictionary = s
	var known: bool = _born(s.m) == _born(l.m)
	var got := int(o.vv.get(_dev, -1))
	if got >= 0 and got != int(s.vv.get(_dev, -1)):
		known = false
		for p in s.pend:
			if int(p.rev) == got:
				base = p
				known = true
	for q in [base.m, l.m, o.m]:   # 옛 각성 룬 숫자와 새 숫자가 섞이지 않게 모두 새 규칙으로 바꾼 다음 합쳐요
		if q is Dictionary:
			meta.awk_fix(q)
	var m: Dictionary = meta._merge3(base.m, l.m, o.m) if known else meta._merge_max(l.m, o.m)
	m.ts = maxi(int(l.m.get("ts", 0)), int(o.m.get("ts", 0)))
	var r0: String = str(base.rh) if known else ""
	var mine_r: bool = _rh(l.r) != r0
	var their_r: bool = _rh(o.r) != r0
	var r = l.r if mine_r and (not their_r or int(l.m.get("ts", 0)) >= int(o.m.get("ts", 0))) else o.r
	_rec_set(i, now_s)
	meta.put_server(i, m, r)


# ------------------------------------------------------------------ 끌 때: 못 올린 저장을 올리고 꺼요
func _hook_quit() -> void:
	if is_inside_tree() and not OS.has_feature("web") and not OS.has_environment("AE_TEST"):
		get_tree().auto_accept_quit = meta.who == ""


func _notification(what: int) -> void:
	if meta == null or meta.who == "":
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not OS.has_feature("web"):
		quit.call_deferred()   # 게임(world.gd)이 마지막 저장을 한 다음에
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_flush.call_deferred()


func _flush() -> void:
	if _want >= 0.0 and not _busy and state != "out":
		_run(false)


## 길어도 2.5초. 두 번 누르면 바로 꺼요
func quit() -> void:
	if _quitting or meta.who == "" or not any_dirty() or state == "out":
		get_tree().quit()
		return
	_quitting = true
	get_tree().create_timer(2.5, true, false, true).timeout.connect(func(): get_tree().quit())
	await _run(false)
	get_tree().quit()


# ------------------------------------------------------------------ 화면에 보여 줄 글
func state_text() -> String:
	match state:
		"busy": return "서버와 맞추는 중…"
		"ok": return "서버에 저장됐습니다"
		"net": return "인터넷이 안 됩니다. 이 기기에 저장하고 있다가 연결되면 올립니다"
		"none": return "아이디 서버가 아직 준비 중입니다. 이 기기에 저장하고 있습니다"
		"out": return "다른 곳에서 비밀번호를 바꿨거나 오랫동안 쓰지 않았습니다. 다시 로그인해 주세요"
	return ""
