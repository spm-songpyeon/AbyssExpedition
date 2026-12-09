class_name SpellWin
extends UpgWin
## 스펠 창 (웹판 룬 설정 1단계 '스펠'): D·F 칸에 넣을 스펠 2개를 골라요 (Meta.data.spl)
## 위: D·F 칸 (누르면 바꿀 칸 고르기) / 아래: 스펠 6개 카드 (누르면 고른 칸에 넣기, 다른 칸에 있으면 서로 바꾸기)

const BLUE := Color(0.56, 0.89, 1)

var _slot := 0                 # 지금 바꿀 칸 (0 = D, 1 = F)
var _slots: HBoxContainer
var _cards: GridContainer


func _init(f: Font, fr: Font) -> void:
	font = f
	font_r = fr


func _ready() -> void:
	color = Color(0.02, 0.015, 0.03, 0.94)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _box(Color(0.07, 0.08, 0.1, 0.98), Color(0.35, 0.55, 0.7), 22))
	pc.position = Vector2(190, 70)
	pc.custom_minimum_size = Vector2(900, 580)
	add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	pc.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	v.add_child(top)
	top.add_child(_label("스펠", 30, BLUE, font))
	var sub := _label("원정에서 D·F 키로 쓰는 주문 2개를 골라요 · 언제든 바꿀 수 있어요", 14, DIM, font_r)
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(sub)
	top.add_child(_btn("✕ 닫기", close, Vector2(100, 40)))
	v.add_child(_label("① 바꿀 칸을 누르세요", 14, DIM, font_r))
	_slots = HBoxContainer.new()
	_slots.add_theme_constant_override("separation", 14)
	v.add_child(_slots)
	v.add_child(_label("② 넣을 스펠을 누르세요", 14, DIM, font_r))
	_cards = GridContainer.new()
	_cards.columns = 3
	_cards.add_theme_constant_override("h_separation", 12)
	_cards.add_theme_constant_override("v_separation", 12)
	v.add_child(_cards)
	v.add_child(_label("ESC 닫기", 13, DIM, font_r))
	refresh()


func _picked() -> Array:
	return Player.spell_list().map(func(x): return str(x.id))


func refresh() -> void:
	var cur := _picked()
	for c in _slots.get_children():
		c.queue_free()
	for k in 2:
		var b := _scard(cur[k], "%s 칸" % ["D", "F"][k], Vector2(430, 92), k == _slot, BLUE)
		b.pressed.connect(func():
			_slot = k
			refresh())
		_slots.add_child(b)
	for c in _cards.get_children():
		c.queue_free()
	for id in Player.SPELL_DEF:
		var o: int = cur.find(id)
		var b := _scard(id, ("%s 칸 장착 중" % ["D", "F"][o]) if o >= 0 else "", Vector2(284, 132), false, GOLD if o >= 0 else EDGE)
		b.pressed.connect(func(): _pick(id))
		_cards.add_child(b)


func _pick(id: String) -> void:
	var sp := _picked()   # 누르는 순간의 칸 상태
	var o: int = sp.find(id)
	if o == _slot:
		return
	if o >= 0:
		sp[o] = sp[_slot]
	sp[_slot] = id
	Meta.data["spl"] = sp
	Meta.save()
	_slot = 1 - _slot
	refresh()


func _scard(id: String, tag: String, sz: Vector2, on: bool, edge: Color) -> Button:
	var d: Dictionary = Player.SPELL_DEF[id]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = sz
	b.add_theme_stylebox_override("normal", _box(Color(0.12, 0.17, 0.22) if on else Color(0.1, 0.09, 0.11), GOLD if on else edge))
	b.add_theme_stylebox_override("hover", _box(Color(0.15, 0.19, 0.25), GOLD))
	b.add_theme_stylebox_override("pressed", _box(Color(0.15, 0.19, 0.25), GOLD))
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12
	h.offset_right = -10
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var ic := TextureRect.new()
	ic.texture = DB.tex("res://art/icons/spell/%s.png" % id)
	ic.custom_minimum_size = Vector2(56, 56)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	if tag != "":
		v.add_child(_label(tag, 12, BLUE if tag.ends_with(" 칸") else GOLD, font_r))
	v.add_child(_label(str(d.n), 18, Color.WHITE, font))
	var ds := _label("%s · 재사용 %d초" % [d.d, int(d.cd)], 13, Color(0.8, 0.77, 0.7), font_r)
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ds.custom_minimum_size = Vector2(sz.x - 100, 0)
	ds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(ds)
	return b
