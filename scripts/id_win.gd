extends Control
## 아이디 화면: 아이디·비밀번호 → 그 아이디의 저장 슬롯 3개 중 하나 고르기 (menu.gd 의 "slots" 화면)
## 저장 코드(AE1-…)만 가지고 있는 사람은 "저장 코드 옮기기": 코드 + 받을 아이디·비밀번호 → 그 아이디의 빈 슬롯으로
## 서버와 맞추는 일은 acct.gd. 웹판은 칸마다 브라우저 글칸을 띄워요 (menu.gd _web_fields)

const GOLD := Color(0.95, 0.76, 0.31)
const DIM := Color(0.8, 0.75, 0.65)
const BAD := Color(1, 0.6, 0.5)
const GOOD := Color(0.6, 0.9, 0.6)
const GhMail = preload("res://scripts/gh_mail.gd")
const W := 460.0

var menu = null                # menu.gd (버튼·글씨 모양을 같이 써요)
var _mode := ""
var _f := {}                   # 칸 이름 → LineEdit
var _msg: Label
var _busy := false
var _btns: Array = []
var _code: TextEdit = null     # 저장 코드 칸
var _pend := ""                # 아이디로 들어간 다음 옮길 저장 코드
var _note := ""                # 슬롯 화면에 보여 줄 글


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 켤 때 · "아이디로 들어가기"를 눌렀을 때
func open(mode := "in") -> void:
	_show(mode)


func _show(mode: String, arg = null) -> void:
	var id: String = _val("idw_id")
	_mode = mode
	_f = {}
	_btns = []
	_code = null
	if mode in ["in", "code", "reset"]:
		_pend = ""
	for c in get_children():
		remove_child(c)
		c.queue_free()
	match mode:
		"in": _build_in(id)
		"new": _build_new(id)
		"reset": _build_reset(id)
		"code": _build_code(id)
		"rec": _build_rec(str(arg))
		"move": _build_move()


func _panel(title: String, h: float, w := W) -> VBoxContainer:
	var root: Control = menu._panel_root(Vector2(w + 40, h), title)
	menu.remove_child(root)
	add_child(root)
	return root.get_meta("body")


func _text(t: String, sz := 14, c := DIM) -> Label:
	var l: Label = menu._label(t, sz, c, false, menu.font_r)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = W
	return l


## 칸 하나 (kind: id 아이디 · pw 비밀번호 · newpw 새 비밀번호 · rec 복구 코드)
func _line_in(body: Control, k: String, label: String, kind: String, val := "") -> LineEdit:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.add_child(menu._label(label, 14, DIM, false, menu.font_r))
	var e: LineEdit = menu._field(val, W)
	e.custom_minimum_size.y = 38
	e.max_length = 16 if kind == "id" else (24 if kind == "rec" else 32)
	e.secret = kind in ["pw", "newpw"]
	e.set_meta("kind", kind)
	e.text_submitted.connect(func(_t): _go())
	v.add_child(e)
	body.add_child(v)
	_f[k] = e
	return e


func _say_line(body: Control) -> void:
	_msg = _text("", 14, BAD)
	_msg.custom_minimum_size.y = 20
	body.add_child(_msg)


func _say(t: String, c := BAD) -> void:
	if is_instance_valid(_msg):
		_msg.text = t
		_msg.add_theme_color_override("font_color", c)


func _btn(t: String, cb: Callable, main := false) -> Button:
	var b: Button = menu._wide_btn(t, cb, main)
	b.custom_minimum_size.x = 0
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btns.append(b)
	return b


func _row(body: Control, list: Array) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	for b in list:
		h.add_child(b)
	body.add_child(h)


func _val(k: String) -> String:
	var e = _f.get(k)
	return e.text if e != null and is_instance_valid(e) else ""


func _focus(k: String) -> void:
	if not Web.text_ok():   # 웹판은 브라우저 글칸을 눌러서 써요
		var e: LineEdit = _f[k]
		(func():
			if is_instance_valid(e) and e.is_visible_in_tree():
				e.grab_focus()).call_deferred()


func _build_in(id: String) -> void:
	var body := _panel("아이디로 시작", 400)
	body.add_child(_text("아이디마다 저장 슬롯이 3개 있습니다. 휴대폰과 컴퓨터에서 같은 기록을 이어서 할 수 있습니다."))
	_line_in(body, "idw_id", "아이디", "id", id)
	_line_in(body, "idw_pw", "비밀번호", "pw")
	_say_line(body)
	body.add_child(_btn("들어가기", _go, true))
	_row(body, [_btn("새 아이디 만들기", func(): _show("new")), _btn("아이디 없이 하기", _guest)])
	var forgot := _btn("비밀번호 찾기", func(): _show("reset"))
	var code := _btn("저장 코드 옮기기", func(): _show("code"))
	for b in [forgot, code]:
		b.add_theme_font_size_override("font_size", 13)
		b.custom_minimum_size.y = Game.th(34, 44)
	_row(body, [forgot, code])
	if Meta.guest_saves().any(func(d): return d != null):
		body.add_child(_text("지금까지 한 저장은 이 기기에 그대로 있습니다. 아이디로 들어가면 옮길 수 있습니다.", 13, GOOD))
	_focus("idw_pw" if id != "" else "idw_id")


## 저장 코드 옮기기: 코드 + 받을 아이디. 남의 아이디에 마음대로 넣지 못하게 비밀번호도 받아요
func _build_code(id: String) -> void:
	var body := _panel("저장 코드 옮기기", 520)
	body.add_child(_text("가지고 있는 저장 코드(AE1-…)를 붙여 넣고 받을 아이디를 적어 주세요. 그 아이디의 빈 슬롯에 들어갑니다."))
	_code = TextEdit.new()
	_code.custom_minimum_size = Vector2(W, 62)
	_code.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_code.placeholder_text = "여기를 누르면 붙여넣기 창이 열립니다 (AE1- 로 시작하는 저장 코드)" if OS.has_feature("web") else "AE1- 로 시작하는 저장 코드"
	_code.add_theme_font_size_override("font_size", 13)
	_code.add_theme_font_override("font", menu.font_r)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.035, 0.03)
	sb.border_color = Color(0.4, 0.33, 0.24)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(8)
	for k in ["normal", "focus"]:
		_code.add_theme_stylebox_override(k, sb)
	body.add_child(_code)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var info: Label = menu._label("", 14, GOOD, false, menu.font_r)
	var pb: Button = menu._small_btn("붙여넣기", func():
		if OS.has_feature("web"):
			menu._web_paste(_code, _msg, "")
		else:
			_code.text = DisplayServer.clipboard_get())
	if OS.has_feature("web"):
		menu._big(pb)
		menu.web_paste_tap.call_deferred(_code, info, "")
	h.add_child(pb)
	h.add_child(info)
	body.add_child(h)
	var look := func():
		var t := _code.text.strip_edges()
		var v: Dictionary = Meta.unpack(t) if t != "" else {}
		info.text = "" if t == "" else ("코드가 맞지 않습니다" if v.has("err") else _code_line(v))
		info.add_theme_color_override("font_color", BAD if v.has("err") else GOOD)
		if t != "" and not v.has("err"):
			_say("")
	_code.text_changed.connect(look)
	_code.text_set.connect(look)
	_line_in(body, "idw_id", "받을 아이디", "id", id)
	_line_in(body, "idw_pw", "비밀번호", "pw")
	_say_line(body)
	body.add_child(_btn("이 아이디로 옮기기", _go, true))
	_row(body, [_btn("새 아이디 만들어 옮기기", func():
		if _take_code():
			_show("new")), _btn("← 뒤로", func(): _show("in"))])


func _code_line(v: Dictionary) -> String:
	return "%s · 휘장 %d" % [str(v.m.get("name", "원정대장")), int(v.m.get("badges", 0))]


## 칸에 있는 저장 코드를 확인하고 들고 있기
func _take_code() -> bool:
	var v: Dictionary = Meta.unpack(_code.text.strip_edges())
	if v.has("err"):
		_say(v.err)
		return false
	_pend = _code.text.strip_edges()
	return true


## 들고 있던 저장 코드를 지금 아이디의 빈 슬롯에 넣기
func _put_code() -> void:
	if _pend == "":
		return
	var free := _free()
	if free.is_empty():
		_note = "빈 슬롯이 없어서 저장 코드를 못 옮겼습니다. 슬롯의 '코드로 덮어쓰기'를 써 주세요"
	else:
		var err := Meta.import_code(free[0], _pend)
		_note = err if err != "" else "저장 코드를 슬롯 %d에 옮겼습니다" % (free[0] + 1)
		Meta.acct.sync()
	_pend = ""


func _build_new(id: String) -> void:
	var body := _panel("새 아이디 만들기", 430)
	if _pend != "":
		body.add_child(_text("만들고 나면 저장 코드(%s)가 이 아이디로 들어옵니다" % _code_line(Meta.unpack(_pend)), 14, GOOD))
	_line_in(body, "idw_id", "아이디 (영어·숫자 4~16자)", "id", id)
	_line_in(body, "idw_pw", "비밀번호 (6자 이상)", "newpw")
	_line_in(body, "idw_pw2", "비밀번호 한 번 더", "newpw")
	body.add_child(_text("다른 사이트에서 쓰는 비밀번호는 쓰지 마세요.", 13))
	_say_line(body)
	body.add_child(_btn("만들기", _go, true))
	body.add_child(_btn("← 뒤로", func(): _show("in")))
	_focus("idw_id")


func _build_reset(id: String) -> void:
	var body := _panel("비밀번호 바꾸기", 470)
	body.add_child(_text("아이디를 만들 때 적어 둔 복구 코드가 있어야 합니다. 비밀번호를 바꾸면 다른 기기에서는 다시 로그인해야 합니다."))
	_line_in(body, "idw_id", "아이디", "id", id)
	_line_in(body, "idw_rec", "복구 코드", "rec")
	_line_in(body, "idw_pw", "새 비밀번호 (6자 이상)", "newpw")
	_line_in(body, "idw_pw2", "새 비밀번호 한 번 더", "newpw")
	_say_line(body)
	body.add_child(_btn("바꾸고 들어가기", _go, true))
	body.add_child(_btn("← 뒤로", func(): _show("in")))
	_focus("idw_id")


func _build_rec(rec: String) -> void:
	var body := _panel("복구 코드를 적어 두세요", 330)
	body.add_child(_text("비밀번호를 잊으면 이 코드로만 다시 들어올 수 있습니다. 지금 한 번만 보여 줍니다. 사진을 찍거나 적어 두세요."))
	var box: PanelContainer = menu._card(W, 0)
	var l: Label = menu._label(rec, 28, GOLD, true)
	box.get_meta("v").add_child(l)
	body.add_child(box)
	_say_line(body)
	body.add_child(_btn("코드 복사", func():
		menu._clip_set("심연의 원정대 · 아이디 %s · 복구 코드 %s" % [Meta.who, rec])
		_say("복사했습니다. 메모장이나 나에게 보내는 톡에 붙여 넣어 두세요", GOOD)))
	body.add_child(_btn("확인했습니다", _after, true))


## 이 기기에서 아이디 없이 하던 저장 옮기기
func _build_move() -> void:
	var g := movable()
	var body := _panel("이 기기의 저장 옮기기", 300)
	body.add_child(_text("아이디 없이 하던 저장이 있습니다. '%s' 아이디로 옮기시겠습니까? 이 기기에 있는 원래 저장도 그대로 남습니다." % Meta.who))
	for i in g:
		var d = Meta.guest_saves()[i]
		body.add_child(menu._label("슬롯 %d · %s · 휘장 %d" % [i + 1, str(d.get("name", "원정대장")), int(d.badges)], 17, Color.WHITE, false))
	_say_line(body)
	var free := _free()
	if free.size() < g.size():
		_say("빈 슬롯이 %d개라서 앞에서부터 %d개만 옮깁니다" % [free.size(), free.size()], DIM)
	body.add_child(_btn("옮기기", func():
		var mails := GhMail.device_got()
		for n in mini(g.size(), free.size()):
			Meta.copy_guest(g[n], free[n], mails)
			Meta.acct.copied[str(g[n])] = Meta.who
		Meta.acct._me_save()
		Meta.acct.sync()
		_done(), true))
	body.add_child(_btn("나중에", _done))


func _free() -> Array:
	return range(Meta.SLOTS).filter(func(i): return Meta.peek(i) == null)


## 아직 아이디로 안 옮긴 이 기기의 저장 칸들 (옮길 빈 슬롯이 없으면 빈 목록)
func movable() -> Array:
	if Meta.who == "" or _free().is_empty():
		return []
	var s: Array = Meta.guest_saves()
	return range(Meta.SLOTS).filter(func(i): return s[i] != null and not Meta.acct.copied.has(str(i)))


func _go() -> void:
	if _busy:
		return
	menu._sync_web_fields()
	var id := _val("idw_id").strip_edges().to_lower()
	var pw := _val("idw_pw")
	if _mode in ["new", "reset"] and pw != _val("idw_pw2"):
		_say("두 비밀번호가 서로 다릅니다")
		return
	if _mode == "code" and not _take_code():
		return
	_busy = true
	for b in _btns:
		b.disabled = true
	_say("서버에 물어보는 중…", DIM)
	var r: Dictionary = await Meta.acct.enter("in" if _mode == "code" else _mode, id, pw, _val("idw_rec"))
	_busy = false
	if not is_inside_tree():
		return
	for b in _btns:
		if is_instance_valid(b):
			b.disabled = false
	if r.has("err"):
		_say(r.err)
		return
	if str(r.get("rec", "")) != "":
		_show("rec", r.rec)
	else:
		_after()


func _after() -> void:
	_put_code()
	if movable().is_empty():
		_done()
	else:
		_show("move")


func _guest() -> void:
	if _busy:
		return
	Meta.acct.play_guest()
	_done()


func _done() -> void:
	_f = {}
	menu.show_screen("slots")
	if _note != "":
		menu._slot_msg.text = _note
		_note = ""
