extends Node
## GitHub 우편함 (PC판·웹판 모두): update 브랜치의 mail.json 을 읽어서 우편·쿠폰을 보여 줘요.
## mail.json 예:
##   {"mail": [
##     {"id": "w1", "title": "오픈 기념", "body": "고마워요!", "b": 30, "sh": 20, "cs": 5, "at": "2026-12-18", "exp": "2027-01-31"},
##     {"id": "c1", "title": "쿠폰 보상", "b": 50, "code": "<쿠폰 코드의 sha256 (hash_code)>"}
##   ]}
## - b 휘장, sh 룬 파편, cs 핵심 룬 파편. at(보이기 시작하는 날)·exp(마지막 날)은 없어도 돼요.
## - code 가 있으면 쿠폰: 그 코드를 등록한 사람에게만 보여요. 공개 저장소라 코드 글자 대신 해시만 적어요.
## - 받은 기록은 이 컴퓨터(브라우저)에 저장돼요: 우편 하나는 한 기기에서 한 번만.

signal loaded(box: Array)

const URL := "https://raw.githubusercontent.com/spm-songpyeon/AbyssExpedition/update/mail.json"
const SAVE := "user://mail_gh.cfg"

var items: Array = []
var ready_ := false
var _cf := ConfigFile.new()


func _ready() -> void:
	_cf.load(SAVE)
	var test := OS.get_environment("AE_MAIL_TEST")   # 시험용: 인터넷 대신 이 글을 mail.json 으로 써요
	if test != "":
		_got.call_deferred(test)
		return
	var h := HTTPRequest.new()
	h.timeout = 8.0
	add_child(h)
	h.request_completed.connect(func(res: int, code: int, _hd, body: PackedByteArray):
		if res == HTTPRequest.RESULT_SUCCESS and code == 200:
			_got(body.get_string_from_utf8())
		else:
			_got(""))
	if h.request(URL + "?t=%d" % int(Time.get_unix_time_from_system())) != OK:
		_got.call_deferred("")


static func hash_code(t: String) -> String:
	return ("abyss-mail:" + t.strip_edges().to_upper()).sha256_text()


func _got(txt: String) -> void:
	items = []
	var j = JSON.parse_string(txt) if txt != "" else null
	if typeof(j) == TYPE_DICTIONARY and typeof(j.get("mail")) == TYPE_ARRAY:
		for m in j.mail:
			if typeof(m) == TYPE_DICTIONARY and str(m.get("id", "")) != "":
				items.append(m)
	ready_ = true
	loaded.emit(box())


static func _day_ms(s: String) -> float:
	if s.strip_edges() == "":
		return 0.0
	return float(Time.get_unix_time_from_datetime_string(s.strip_edges())) * 1000.0


func _live(m: Dictionary) -> bool:
	var today := Time.get_date_string_from_system()
	var at := str(m.get("at", ""))
	var ex := str(m.get("exp", ""))
	if at != "" and today < at:
		return false
	if ex != "" and today > ex:
		return false
	return true


func codes() -> Array:
	return _cf.get_value("codes", "list") if _cf.has_section_key("codes", "list") else []


func _mine(m: Dictionary) -> bool:
	if not _live(m):
		return false
	var ch := str(m.get("code", ""))
	return ch == "" or codes().has(ch)


func _got_of(id: String):
	return _cf.get_value("got", id) if _cf.has_section_key("got", id) else null


## 우편함 창에 보여 줄 목록 (웹판 우편과 같은 모양, id 앞에 "gh:")
func box() -> Array:
	var out: Array = []
	for m in items:
		if not _mine(m):
			continue
		var id := str(m.id)
		var g = _got_of(id)
		if g != null and str(m.get("code", "")) != "":   # 받은 쿠폰은 목록에서 숨겨요
			continue
		out.append({"id": "gh:" + id, "title": str(m.get("title", "운영자 우편")).substr(0, 60), "body": str(m.get("body", "")).substr(0, 400),
			"b": maxi(0, int(m.get("b", 0))), "sh": maxi(0, int(m.get("sh", 0))), "cs": maxi(0, int(m.get("cs", 0))),
			"t": _day_ms(str(m.get("at", ""))), "exp": _day_ms(str(m.get("exp", ""))) + (86399000.0 if str(m.get("exp", "")) != "" else 0.0),
			"got": ({"s": int(g)} if g != null else null), "gh": true})
	return out


## 받기: 받을 수 있는 것만 기록하고 보상 목록을 돌려줘요 [{id, b, sh, cs}]
func claim(ids: Array, slot: int) -> Array:
	var got: Array = []
	for gid in ids:
		var id := str(gid).trim_prefix("gh:")
		for m in items:
			if str(m.id) == id and _mine(m) and _got_of(id) == null:
				_cf.set_value("got", id, slot)
				got.append({"id": "gh:" + id, "b": maxi(0, int(m.get("b", 0))), "sh": maxi(0, int(m.get("sh", 0))), "cs": maxi(0, int(m.get("cs", 0)))})
				break
	if not got.is_empty():
		_save()
	return got


## 이 기기에서 이미 받은 쿠폰 코드인지
func used(t: String) -> bool:
	var h := hash_code(t)
	for m in items:
		if str(m.get("code", "")) == h and _got_of(str(m.id)) != null:
			return true
	return false


## 쿠폰 코드 등록: 맞는 쿠폰이 있으면 true
func code(t: String) -> bool:
	var h := hash_code(t)
	for m in items:
		if str(m.get("code", "")) == h and _live(m):
			var c := codes()
			if not c.has(h):
				c.append(h)
				_cf.set_value("codes", "list", c)
				_save()
			return true
	return false


func _save() -> void:
	if OS.get_environment("AE_TEST") != "":   # 시험 중에는 기록을 남기지 않아요
		return
	_cf.save(SAVE)
