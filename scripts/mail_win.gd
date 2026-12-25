class_name MailWin
extends ColorRect
## 우편함 (PC판·웹판). 메인 화면에서 열어요.
## - GitHub 우편 (scripts/gh_mail.gd): update 브랜치의 mail.json. PC판·웹판 모두
## - 웹판(Claude 아티팩트) 우편: 아티팩트의 db
## - 받은 우편: 휘장·룬 파편·핵심 룬 파편 보상. 고른 저장 슬롯에 들어가요 (계정마다 우편 하나는 한 번만)
## - 쿠폰 코드 등록
## - 운영자(아티팩트 주인): 보내기 (전체·이름·쿠폰) / 보낸 우편 · 받은 인원 · 회수
## 실제 주고받기는 Web 오토로드 → tools/artifact/abyss_boot.js (abyssNet.mail*)

const Fit := preload("res://scripts/phone_fit.gd")   # 휴대폰 화면 맞춤 (창 키우기 · 세로 화면)
const GOLD := Color(0.95, 0.76, 0.31)
const DIM := Color(0.8, 0.75, 0.65)
const OKC := Color(0.62, 0.9, 0.66)
const BAD := Color(1, 0.6, 0.5)

var font: Font
var font_r: Font
var _slot := 0
var _slot_opt: OptionButton
var _list: VBoxContainer
var _msg: Label
var _code: LineEdit
var _all_btn: Button
var _admin: VBoxContainer
var _box: Array = []
var _wbox: Array = []   # 웹판(아티팩트) 우편
var _gbox: Array = []   # GitHub 우편
var _gh: Node
var _cs: SpinBox
var _all: Array = []
var _owner := false
var _arm := ""
# 운영자 보내기 칸
var _to: OptionButton
var _tov: LineEdit
var _tt: LineEdit
var _bd: TextEdit
var _bg: SpinBox
var _sh: SpinBox
var _exp: OptionButton


static func open(parent: Node) -> MailWin:
	var w := MailWin.new()
	parent.add_child(w)
	return w


func _ready() -> void:
	font = load("res://fonts/Pretendard-Bold.otf")
	font_r = load("res://fonts/Pretendard-Regular.otf")
	color = Color(0, 0, 0, 0.6)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.075, 0.065, 0.97)
	sb.border_color = Color(0.55, 0.42, 0.22)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(20)
	pc.add_theme_stylebox_override("panel", sb)
	Fit.msize(pc, Vector2(720, 0), Vector2(560, 0))
	cc.add_child(pc)
	Fit.win(cc, pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pc.add_child(v)
	v.add_child(_lbl("우편함", 26, GOLD, font))
	v.add_child(_lbl("보상은 고른 저장 슬롯에 들어갑니다. 우편 하나는 한 번만 받을 수 있습니다.", 13, DIM, font_r))
	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 8)
	sr.add_child(_lbl("받을 슬롯", 15, Color.WHITE, font))
	_slot_opt = OptionButton.new()
	_slot_opt.add_theme_font_override("font", font_r)
	_slot_opt.custom_minimum_size.y = Game.th(0, 44)
	if Game.touch:   # 펼친 목록도 손가락으로 누르기 좋게
		_slot_opt.get_popup().add_theme_constant_override("v_separation", 22)
	var first := -1
	for i in 3:
		var d = Meta.peek(i)
		_slot_opt.add_item(("슬롯 %d · %s · 휘장 %d" % [i + 1, Meta.slot_name(i), int(d.badges)]) if d != null else "슬롯 %d (비어 있음)" % (i + 1), i)
		_slot_opt.set_item_disabled(i, d == null)
		if d != null and (first < 0 or i == Meta.slot):
			first = i
	_slot = maxi(0, first)
	_slot_opt.select(_slot)
	_slot_opt.item_selected.connect(func(i): _slot = i)
	sr.add_child(_slot_opt)
	v.add_child(sr)
	if first < 0:
		v.add_child(_lbl("먼저 싱글플레이에서 저장 슬롯을 하나 만들어 주세요.", 13, BAD, font_r))
	var sc := ScrollContainer.new()
	Fit.msize(sc, Vector2(680, 250), Vector2(520, 420))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	sc.add_child(_list)
	_list.add_child(_lbl("우편을 불러오는 중…", 14, DIM, font_r))
	var cr := HBoxContainer.new()
	cr.add_theme_constant_override("separation", 8)
	cr.alignment = BoxContainer.ALIGNMENT_CENTER
	_all_btn = _btn("모두 받기", _claim_all)
	_all_btn.visible = false
	cr.add_child(_all_btn)
	_code = LineEdit.new()
	_code.placeholder_text = "쿠폰 코드"
	_code.max_length = 24
	_code.custom_minimum_size = Vector2(200, Game.th(36))
	_code.add_theme_font_override("font", font_r)
	_code.text_submitted.connect(func(_t): _reg_code())
	cr.add_child(_code)
	Web.text_ev.connect(_on_web_text)
	cr.add_child(_btn("코드 등록", _reg_code))
	v.add_child(cr)
	_admin = VBoxContainer.new()
	_admin.add_theme_constant_override("separation", 6)
	_admin.visible = false
	v.add_child(_admin)
	_msg = _lbl("", 14, DIM, font_r)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_msg)
	var close := _btn("닫기", queue_free)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(close)
	_gh = load("res://scripts/gh_mail.gd").new()
	add_child(_gh)
	_gh.loaded.connect(func(b): _gbox = b; _merge())
	if Web.on:
		Web.mail.connect(_on_mail)
		Web.mail_off.connect(func(_t): _merge())   # 아티팩트 밖(PC판·GitHub 웹판): GitHub 우편만
		Web.mail_msg.connect(_on_msg)
		Web.claimed.connect(_on_claimed)
		Web.mail_init()


## 웹판: 쿠폰 칸 자리에 브라우저 글칸을 띄워요 (휴대폰 자판이 올라오게)
var _web_code := false
func _process(_dt: float) -> void:
	if not Web.text_ok() or not is_instance_valid(_code):
		return
	if _code.has_focus():
		_code.release_focus()
	Web.text_open("coupon", _code.get_global_rect(), get_viewport_rect().size, _code.placeholder_text, false, _code.text, "coupon", _code.max_length)
	_web_code = true


func _on_web_text(k: String, id: String, v: String) -> void:
	if id != "coupon":
		return
	if k == "change" or k == "send":
		_code.text = v.left(_code.max_length)
	if k == "send":
		_reg_code()
	elif k == "esc":
		queue_free()


## 쿠폰 칸 비우기 (브라우저 글칸은 닫으면 비워지고, 다음 프레임에 빈 칸으로 다시 떠요)
func _code_clear() -> void:
	_code.text = ""
	if _web_code:
		Web.text_close("coupon")


func _exit_tree() -> void:
	if _web_code:
		Web.text_close("coupon")
	if Web.text_ev.is_connected(_on_web_text):
		Web.text_ev.disconnect(_on_web_text)
	for sg in [[Web.mail, _on_mail], [Web.mail_msg, _on_msg], [Web.claimed, _on_claimed]]:
		if sg[0].is_connected(sg[1]):
			sg[0].disconnect(sg[1])
	for c in Web.mail_off.get_connections():
		Web.mail_off.disconnect(c.callable)


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		queue_free()


# ------------------------------------------------------------------ 받은 우편
func _on_mail(d: Dictionary) -> void:
	_wbox = d.get("box", [])
	_all = d.get("all", [])
	var was := _owner
	_owner = bool(d.get("owner", false))
	_merge()
	if _owner and not was:
		_build_admin()
	if _owner:
		_draw_sent()


## 웹판 우편 + GitHub 우편을 합쳐서 새로 그려요 (최근 것이 위)
func _merge() -> void:
	_box = _wbox + _gbox
	_box.sort_custom(func(x, y): return float(x.get("t", 0)) > float(y.get("t", 0)))
	if _gh.ready_ or not _wbox.is_empty():
		_draw_list()


func _clear() -> void:
	for c in _list.get_children():
		c.queue_free()


func _draw_list() -> void:
	_clear()
	var ready := 0
	for m in _box:
		var got = m.get("got")
		if got == null:
			ready += 1
		var card := _card()
		var cv: VBoxContainer = card.get_meta("v")
		var hr := HBoxContainer.new()
		var t := _lbl(str(m.title), 16, GOLD if got == null else DIM, font)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hr.add_child(t)
		hr.add_child(_lbl("%s · %s" % [_date(float(m.t)), _left(float(m.exp))], 12, DIM, font_r))
		cv.add_child(hr)
		if str(m.body) != "":
			var b := _lbl(str(m.body), 13, Color.WHITE, font_r)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.custom_minimum_size = Vector2(620, 0)
			cv.add_child(b)
		var rr := HBoxContainer.new()
		var rw := _lbl("보상: " + _rew(int(m.b), int(m.sh), int(m.get("cs", 0))), 14, OKC, font)
		rw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rr.add_child(rw)
		if got != null:
			rr.add_child(_lbl("슬롯 %d에서 받음" % (int(got.get("s", 0)) + 1), 13, DIM, font_r))
		else:
			var id := str(m.id)
			rr.add_child(_btn("받기", func(): _claim([id])))
		cv.add_child(rr)
		_list.add_child(card)
	if _box.is_empty():
		_list.add_child(_lbl("받은 우편이 없습니다.", 14, DIM, font_r))
	_all_btn.visible = ready > 1
	_all_btn.text = "  모두 받기 (%d)  " % ready


func _claim_all() -> void:
	var ids: Array = []
	for m in _box:
		if m.get("got") == null:
			ids.append(str(m.id))
	_claim(ids)


var _asking := false


## 받기: GitHub 우편은 여기서 바로, 웹판 우편은 아티팩트에 물어봐요
func _claim(ids: Array) -> void:
	if Meta.peek(_slot) == null:
		_say(false, "고른 슬롯이 비어 있습니다.")
		return
	var gids := ids.filter(func(i): return str(i).begins_with("gh:"))
	var wids := ids.filter(func(i): return not str(i).begins_with("gh:"))
	if not gids.is_empty():
		if Meta.who != "":   # 아이디 하나에 한 번만: 다른 기기에서 벌써 받았는지 서버부터 확인해요
			if _asking:
				return
			_asking = true
			_say(true, "서버에서 확인하는 중…")
			await Meta.acct.sync()
			_asking = false
			if not is_inside_tree():
				return
			if Meta.acct.state != "ok":
				_say(false, "아이디로 할 때는 서버에 연결돼야 우편을 받을 수 있습니다. 잠시 뒤 다시 눌러 주세요.")
				return
		var got: Array = _gh.claim(gids, _slot, Meta.slot_name(_slot))
		_on_claimed(got)
		if got.is_empty():
			_say(false, "다른 기기에서 이미 받은 우편입니다." if gids.all(func(i): return _gh._got_of(str(i).trim_prefix("gh:")) != null)
				else "이 우편은 다른 원정대 전용입니다. 위의 '받을 슬롯'을 확인해 주세요.")
		elif Meta.who != "":
			Meta.acct.sync()   # 받은 기록을 바로 올려요
		_gbox = _gh.box()
		_merge()
	if not wids.is_empty():
		Web.mail_claim(wids, _slot)


## 쿠폰 코드: GitHub 쿠폰을 먼저 보고, 없으면 웹판(아티팩트) 쿠폰
func _reg_code() -> void:
	var wv = Web.text_get("coupon") if _web_code else null   # 치자마자 눌러도 빠지지 않게
	if wv != null:
		_code.text = str(wv).left(_code.max_length)
	var t := _code.text.strip_edges()
	if t == "":
		return
	var who := Meta.slot_name(_slot)   # 이름 전용 쿠폰: 받을 슬롯의 원정대 이름으로 확인해요
	if _gh.used(t, who):
		_say(false, "이미 사용한 쿠폰입니다.")
	elif _gh.locked(t, who):
		_say(false, "정해진 원정대만 쓸 수 있는 쿠폰입니다. 위의 '받을 슬롯'을 확인해 주세요.")
	elif _gh.code(t, who):
		_on_msg(true, "쿠폰이 등록됐습니다. 우편을 확인하세요.", false)
		_gbox = _gh.box()
		_merge()
	elif Web.on:
		Web.mail_code(t)
	else:
		_say(false, "올바르지 않거나 기한이 지난 쿠폰 코드입니다." if _gh.ready_ else "우편을 불러오는 중입니다. 잠시 뒤 다시 눌러 주세요.")


func _on_claimed(got: Array) -> void:
	if got.is_empty():
		_say(false, "받을 수 있는 우편이 없습니다.")
		return
	var b := 0
	var sh := 0
	var cs := 0
	for g in got:
		b += int(g.b)
		sh += int(g.sh)
		cs += int(g.get("cs", 0))
	if Meta.peek(_slot) == null:
		_say(false, "고른 슬롯이 비어 있습니다.")
		return
	Meta.add_reward(_slot, b, sh, cs)
	_slot_opt.set_item_text(_slot, "슬롯 %d · %s · 휘장 %d" % [_slot + 1, Meta.slot_name(_slot), int(Meta.peek(_slot).badges)])
	_say(true, "우편 %d통을 받았습니다: %s (슬롯 %d)" % [got.size(), _rew(b, sh, cs), _slot + 1])


func _on_msg(ok: bool, t: String, sent: bool) -> void:
	_say(ok, t)
	if ok:
		_code_clear()
	if sent and _tt:
		_tt.text = ""
		_bd.text = ""
		_tov.text = ""


func _say(ok: bool, t: String) -> void:
	_msg.text = t
	_msg.add_theme_color_override("font_color", OKC if ok else BAD)


# ------------------------------------------------------------------ 운영자: 보내기 · 회수
func _build_admin() -> void:
	_admin.visible = true
	_admin.add_child(_lbl("운영자 · 우편 보내기", 18, GOLD, font))
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 8)
	_to = OptionButton.new()
	_to.add_theme_font_override("font", font_r)
	for t in ["전체 플레이어", "이름·이메일 아이디로", "쿠폰 코드로"]:
		_to.add_item(t)
	r1.add_child(_to)
	_tov = LineEdit.new()
	_tov.placeholder_text = "이름 또는 쿠폰 코드"
	_tov.custom_minimum_size = Vector2(240, 34)
	_tov.max_length = 40
	_tov.visible = false
	_tov.add_theme_font_override("font", font_r)
	r1.add_child(_tov)
	_to.item_selected.connect(func(i):
		_tov.visible = i > 0
		_tov.placeholder_text = "쿠폰 코드 (예: ABYSS-THANKS)" if i == 2 else "이름 또는 이메일 @ 앞부분")
	_exp = OptionButton.new()
	_exp.add_theme_font_override("font", font_r)
	for t in ["보관 7일", "보관 14일", "보관 30일", "무기한"]:
		_exp.add_item(t)
	_exp.select(2)
	r1.add_child(_exp)
	_admin.add_child(r1)
	_tt = LineEdit.new()
	_tt.placeholder_text = "제목"
	_tt.max_length = 60
	_tt.add_theme_font_override("font", font_r)
	_admin.add_child(_tt)
	_bd = TextEdit.new()
	_bd.placeholder_text = "내용 (선택)"
	_bd.custom_minimum_size = Vector2(0, 52)
	_bd.add_theme_font_override("font", font_r)
	_admin.add_child(_bd)
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 8)
	r2.add_child(_lbl("휘장", 14, Color.WHITE, font))
	_bg = _spin()
	r2.add_child(_bg)
	r2.add_child(_lbl("룬 파편", 14, Color.WHITE, font))
	_sh = _spin()
	r2.add_child(_sh)
	r2.add_child(_lbl("핵심 룬 파편", 14, Color.WHITE, font))
	_cs = _spin()
	r2.add_child(_cs)
	r2.add_child(_btn("보내기", _send))
	_admin.add_child(r2)
	var sent := VBoxContainer.new()
	sent.name = "Sent"
	sent.add_theme_constant_override("separation", 4)
	_admin.add_child(sent)


func _send() -> void:
	var to: String = ["*", "nm", "code"][_to.selected]
	Web.mail_send({"title": _tt.text, "body": _bd.text, "b": int(_bg.value), "sh": int(_sh.value), "cs": int(_cs.value),
		"days": [7, 14, 30, 0][_exp.selected], "to": to, "v": _tov.text})


func _draw_sent() -> void:
	var sent: VBoxContainer = _admin.get_node_or_null("Sent")
	if sent == null:
		return
	for c in sent.get_children():
		c.queue_free()
	if _all.is_empty():
		return
	sent.add_child(_lbl("보낸 우편", 15, GOLD, font))
	for m in _all.slice(0, 6):
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var t := _lbl("%s · %s · %s · %s · 받은 사람 %d명" % [str(m.title), str(m.to), _rew(int(m.b), int(m.sh), int(m.get("cs", 0))), _left(float(m.exp)), int(m.got)], 13, Color.WHITE, font_r)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.clip_text = true
		h.add_child(t)
		var id := str(m.id)
		h.add_child(_btn("정말 회수?" if _arm == id else "회수", func():
			if _arm != id:
				_arm = id
				_draw_sent()
				return
			_arm = ""
			Web.mail_delete(id)))
		sent.add_child(h)


# ------------------------------------------------------------------ 도구
func _rew(b: int, sh: int, cs := 0) -> String:
	var r: Array = []
	if b > 0:
		r.append("휘장 %d" % b)
	if sh > 0:
		r.append("룬 파편 %d" % sh)
	if cs > 0:
		r.append("핵심 룬 파편 %d" % cs)
	return " · ".join(r) if not r.is_empty() else "보상 없음"


func _date(ms: float) -> String:
	if ms <= 0:
		return ""
	var d := Time.get_datetime_dict_from_unix_time(int(ms / 1000.0) + _tz())
	return "%d.%d.%d" % [d.year, d.month, d.day]


func _tz() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60


func _left(exp_ms: float) -> String:
	if exp_ms <= 0:
		return "무기한"
	var ms := exp_ms - Time.get_unix_time_from_system() * 1000.0
	if ms <= 0:
		return "만료"
	if ms >= 864e5:
		return "D-%d" % ceili(ms / 864e5)
	return "%d시간 남음" % maxi(1, ceili(ms / 36e5))


func _lbl(s: String, sz: int, c: Color, f: Font) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	return l


func _btn(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = "  %s  " % t
	b.custom_minimum_size = Vector2(Game.th(0, 100), Game.th(36))
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(cb)
	return b


func _spin() -> SpinBox:
	var s := SpinBox.new()
	s.min_value = 0
	s.max_value = 100000
	s.step = 1
	s.custom_minimum_size = Vector2(100, 34)
	return s


func _card() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.11, 0.09, 0.9)
	sb.border_color = Color(0.4, 0.33, 0.24)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	p.set_meta("v", v)
	return p
