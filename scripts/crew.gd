extends Control
## 멀티 고르기 화면에 붙는 칸 (room_pick.gd 가 띄워요): 누가 어떤 영웅을 고르는 중인지 + 채팅
## 컴퓨터: 동료 칸 아래에 채팅이 늘 펼쳐져 있어요. 휴대폰: "채팅" 단추를 누르면 화면 위쪽에 열려요 (자판이 아래를 가리니까)

const UI := preload("res://scripts/pick_ui.gd")
const DONE := Color(0.5, 0.88, 0.55)
const WAIT := Color(0.95, 0.8, 0.45)

var font: Font
var thin: Font
var lines: Array = []        # 채팅 줄 (대기실과 같은 줄을 함께 써요)
var on_force: Callable       # 방장: 기다리지 않고 진행
var msg: LineEdit
var _head: Label
var _cards: Array = []
var _force: Button
var _chat: Panel
var _sc: ScrollContainer
var _box: VBoxContainer
var _btn: Button             # 휴대폰: 채팅 단추
var _last: Label             # 휴대폰: 방금 온 말
var _last_t := 0.0
var _new := 0                # 안 읽은 말
var _pop := false            # 휴대폰: 채팅을 열었는지
var _r := Rect2()
var _cols := 1
var _btn_r := Rect2()
var _pop_r := Rect2()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	thin = load("res://fonts/Pretendard-Regular.otf")
	_head = UI.lab("", UI.fs(13), Color(0.86, 0.8, 0.7), font, 5)
	add_child(_head)
	for i in Net.MAXP:
		var c := Card.new()
		c.setup(font)
		add_child(c)
		_cards.append(c)
	_force = UI.word("기다리지 않고 진행", 13, WAIT, font, func(): on_force.call())
	for st in [["normal", 0.8, UI.EDGE], ["hover", 0.95, UI.GOLD], ["pressed", 0.95, UI.GOLD]]:
		_force.add_theme_stylebox_override(st[0], UI.box(Color(0.06, 0.045, 0.04, st[1]), st[2], 1, 6))
	_force.visible = false
	add_child(_force)
	_last = UI.lab("", UI.fs(13), Color(0.92, 0.9, 0.86), thin, 5)
	_last.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_last.visible = false
	add_child(_last)
	_btn = UI.word("채팅", 15, UI.TXT, font, func(): pop(not _pop))
	for st in [["normal", 0.85, UI.EDGE], ["hover", 0.95, UI.GOLD], ["pressed", 0.95, UI.GOLD]]:
		_btn.add_theme_stylebox_override(st[0], UI.box(Color(0.06, 0.045, 0.04, st[1]), st[2], 1, 6))
	_btn.visible = Game.touch
	add_child(_btn)
	_make_chat()


func _make_chat() -> void:
	_chat = Panel.new()
	_chat.add_theme_stylebox_override("panel", UI.box(Color(0.045, 0.034, 0.036, 0.96 if Game.touch else 0.8), UI.EDGE, 1, 6))
	_chat.visible = not Game.touch
	add_child(_chat)
	_sc = ScrollContainer.new()
	_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_chat.add_child(_sc)
	var vb := _sc.get_v_scroll_bar()
	vb.changed.connect(func(): _sc.scroll_vertical = int(vb.max_value))   # 새 말이 붙으면 맨 아래로
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 2)
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sc.add_child(_box)
	msg = LineEdit.new()
	msg.placeholder_text = "메시지 입력 (Enter)"
	msg.max_length = 80
	msg.keep_editing_on_text_submit = true
	msg.add_theme_font_override("font", thin)
	msg.add_theme_font_size_override("font_size", UI.fs(14))
	msg.text_submitted.connect(_send)
	_chat.add_child(msg)
	if Web.text_ok():   # 웹판: 이 자리에 브라우저 글칸을 띄워요 (menu.gd _process)
		msg.editable = false
		msg.placeholder_text = ""
	for t in lines:
		_line(str(t))


func _send(t: String) -> void:
	msg.text = ""
	if t.strip_edges() == "":   # 빈칸에서 Enter = 채팅 그만
		msg.release_focus()
	else:
		Net.say(t)


func _line(t: String) -> void:
	var l := UI.lab(t, UI.fs(13), Color(0.72, 0.68, 0.6) if t.begins_with("—") else Color(0.92, 0.89, 0.84), thin)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 100
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_child(l)
	while _box.get_child_count() > 60:
		var o := _box.get_child(0)
		_box.remove_child(o)
		o.queue_free()


## 새 말이 왔어요
func add(t: String) -> void:
	_line(t)
	if Game.touch and not _pop:
		_last.text = t
		_last_t = 5.0
		if not t.begins_with(Net.my_name + ": "):
			_new += 1
			_btn.text = "채팅 · %d" % _new


func typing() -> bool:
	return msg.has_focus()


func pop(v: bool) -> void:
	_pop = v
	_chat.visible = v
	_new = 0
	_last_t = 0.0
	_btn.text = "채팅 닫기" if v else "채팅"
	_place()
	if v and not Web.text_ok():
		msg.grab_focus()
	elif not v:
		msg.release_focus()


## r = 동료 칸(과 컴퓨터의 채팅) 자리, cols = 한 줄에 몇 명, b = 휴대폰 채팅 단추, p = 휴대폰에서 채팅이 열리는 자리
func lay(r: Rect2, cols: int, b := Rect2(), p := Rect2()) -> void:
	_r = r
	_cols = cols
	_btn_r = b
	_pop_r = p
	_place()


func _place() -> void:
	if _r.size.x < 10.0:
		return
	var y := _r.position.y
	_head.visible = _cols < 3 and _head.text != ""
	if _head.visible:
		_head.position = Vector2(_r.position.x + 2, y)
		_head.size = Vector2(_r.size.x, 20)
		y += 24.0
	var w := (_r.size.x - 8.0 * (_cols - 1)) / _cols
	var h := 56.0 if Game.touch else 50.0
	var g := 6.0
	if _cols < 3 and _cards[4].visible:   # 다섯 명부터는 칸을 낮게 (아래 채팅 자리를 남겨요)
		h = 46.0 if Game.touch else 42.0
		g = 4.0
	var n := 0
	for c in _cards:
		if c.visible:
			c.position = Vector2(_r.position.x + (n % _cols) * (w + 8.0), y + (n / _cols) * (h + g))
			c.size = Vector2(w, h)
			n += 1
	y += ceili(n / float(_cols)) * (h + g)
	if _force.visible:
		if _cols > 2:   # 세로 화면: 채팅 단추 위
			_force.position = _btn_r.position - Vector2(0, 54)
			_force.size = Vector2(_btn_r.size.x, 46)
		else:
			_force.position = Vector2(_r.position.x, y)
			_force.size = Vector2(_r.size.x, _force.custom_minimum_size.y)
			y += _force.size.y + 6.0
	if Game.touch:
		_btn.position = _btn_r.position if _cols > 2 else Vector2(_r.position.x, y)
		_btn.size = _btn_r.size if _cols > 2 else Vector2(_r.size.x, 46)
		if _cols > 2:   # 단추 위 한 줄 (단추가 오른쪽에 있으면 오른쪽 끝에 맞춰요)
			var rt := _btn.position.x > _r.get_center().x
			_last.size = Vector2(_r.size.x * 0.62, 20)
			_last.position = Vector2(_r.end.x - _last.size.x if rt else _r.position.x + 4.0, _btn.position.y - (78.0 if _force.visible else 24.0))
			_last.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rt else HORIZONTAL_ALIGNMENT_LEFT
		else:
			_last.position = _btn.position + Vector2(4, _btn.size.y + 2)
			_last.size = Vector2(_r.size.x, 20)
		_chat.position = _pop_r.position
		_chat.size = _pop_r.size
	else:
		_chat.position = Vector2(_r.position.x, y + 2.0)
		_chat.size = Vector2(_r.size.x, maxf(90.0, _r.end.y - y - 2.0))
	var mh := 46.0 if Game.touch else 32.0
	var s := _chat.size
	if Game.touch:   # 자판이 아래를 가리니까 쓰는 칸을 위에
		msg.position = Vector2(8, 8)
		_sc.position = Vector2(12, mh + 14)
	else:
		msg.position = Vector2(6, s.y - mh - 6)
		_sc.position = Vector2(10, 6)
	msg.size = Vector2(s.x - msg.position.x * 2.0, mh)
	_sc.size = Vector2(s.x - _sc.position.x - 6.0, s.y - mh - 20.0)


## 방 정보로 다시 채우기. board = 에피소드 고르는 화면인지
func fill(board: bool, force: bool) -> void:
	var ids: Array = Net.roster.keys()
	ids.sort()
	var ok := 0
	for i in _cards.size():
		var c: Card = _cards[i]
		c.visible = i < ids.size()
		if c.visible:
			var r: Dictionary = Net.roster[ids[i]]
			c.look(r, ids[i] == Net.me, ids[i] == Net.host_id, bool(r.get("r", false)))
			ok += int(bool(r.get("r", false)))
	if board:
		_head.text = "에피소드를 고르고 출발하세요" if Net.is_host else "방장이 에피소드를 고릅니다"
	else:
		_head.text = "영웅을 고르세요 · %d/%d명 확정" % [ok, ids.size()]
	_force.visible = force
	_place()


func _process(dt: float) -> void:
	if _last_t > 0.0:
		_last_t -= dt
	_last.visible = _last_t > 0.0 and not _pop
	_last.modulate.a = clampf(_last_t, 0.0, 1.0)


## 동료 한 명: 얼굴 · 이름 · 영웅과 빌드 · 고르는 중 / 확정
class Card extends Panel:
	const UI := preload("res://scripts/pick_ui.gd")
	var _bg: StyleBoxFlat
	var _tint: Panel
	var _face: TextureRect
	var _nm: Label
	var _st: Label
	var _hr: Label
	var _boss: Label
	var _id := ""
	var _ok := false
	var _host := false

	func setup(f: Font) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bg = UI.box(Color(0.06, 0.045, 0.04, 0.88), UI.EDGE, 1, 6)
		add_theme_stylebox_override("panel", _bg)
		_tint = Panel.new()
		_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_tint)
		_face = UI.pic(null)
		add_child(_face)
		_nm = UI.lab("", UI.fs(14), Color.WHITE, f)
		_st = UI.lab("", UI.fs(12), Color.WHITE, f)
		_hr = UI.lab("", UI.fs(12), UI.DIM, f)
		_boss = UI.lab("방장", UI.fs(12), UI.GOLD, f)
		for l in [_nm, _st, _hr, _boss]:
			add_child(l)
		_nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_hr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		resized.connect(_lay)

	func look(r: Dictionary, me: bool, host: bool, ok: bool) -> void:
		var h := str(r.get("h", "glad"))
		var b := str(r.get("b", ""))
		var bn := ""
		for x in DB.builds.get(h, []):
			if str(x.id) == b or (b == "" and bn == ""):
				bn = str(x.n)
		_nm.text = str(r.get("n", "")) + (" (나)" if me else "")
		_st.text = "확정" if ok else "고르는 중"
		_st.add_theme_color_override("font_color", Color(0.5, 0.88, 0.55) if ok else Color(0.95, 0.8, 0.45))
		_hr.text = "%s · %s" % [DB.heroes[h].name, bn]
		_host = host
		_bg.border_color = Color(0.42, 0.7, 0.44) if ok else (Color(0.72, 0.58, 0.34) if me else UI.EDGE)
		_bg.set_border_width_all(2 if ok or me else 1)
		var id := UI.full_id(h, b)
		if id != _id:   # 영웅을 바꾸면 얼굴이 톡 바뀌어요
			_id = id
			_face.texture = UI.face(h, b)
			_tint.add_theme_stylebox_override("panel", UI.box(Color(UI.TINT[h]), Color(0, 0, 0, 0), 0, 4))
			if is_inside_tree():
				_face.modulate = Color(1.7, 1.7, 1.7, 0.4)
				create_tween().tween_property(_face, "modulate", Color.WHITE, 0.25)
		if ok and not _ok and is_inside_tree():
			Sfx.play("hit_wood", null, -8.0)
			modulate = Color(1.5, 1.6, 1.4)
			create_tween().tween_property(self, "modulate", Color.WHITE, 0.4)
		_ok = ok
		_lay()

	func _lay() -> void:
		var h := size.y
		var f := h - 8.0
		for n in [_tint, _face]:
			n.position = Vector2(4, 4)
			n.size = Vector2(f, f)
		var x := f + 12.0
		var w := size.x - x - 8.0
		var y1 := h * 0.5 - _nm.get_minimum_size().y + 1.0
		var y2 := h * 0.5 + 1.0
		_nm.position = Vector2(x, y1)
		_hr.position = Vector2(x, y2)
		var slim := size.x < 200.0   # 좁은 칸: 아랫줄에 고르는 중이면 "고르는 중", 확정이면 영웅 이름
		var sw := _st.get_minimum_size().x
		var bw := _boss.get_minimum_size().x if _host and not slim else 0.0
		_hr.visible = not slim or _ok
		_st.visible = not slim or not _ok
		_boss.visible = _host and not slim   # 좁은 칸은 이름을 금색으로
		_nm.add_theme_color_override("font_color", UI.GOLD if slim and _host else Color.WHITE)
		_nm.size = Vector2(w if slim else w - sw - 8.0, 0)
		_hr.size = Vector2(w - bw - (6.0 if bw > 0.0 else 0.0), 0)
		_st.size = Vector2.ZERO
		_st.position = Vector2(x, y2) if slim else Vector2(size.x - 8.0 - sw, y1 + 2.0)
		_boss.position = Vector2(size.x - 8.0 - bw, y2)
