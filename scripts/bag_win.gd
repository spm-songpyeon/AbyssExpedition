extends BoxContainer
## 가방 창의 아이템 부분 (어비스 원정): 위 6칸은 장착(효과를 받아요), 아래는 가방(가지고만 있어요)
## 끌어서 다른 칸에 놓으면 자리를 바꾸고, 창 밖에 놓으면 바닥에 내려놓아요. 누르면 오른쪽에 설명과 단추
## (info_win.gd 가 가방(I)을 열 때 만들어요. 아이템이 바뀌면 창을 새로 채워서, 고른 칸은 static 으로 기억해요)

const Fit := preload("res://scripts/phone_fit.gd")
const Loot := preload("res://scripts/loot.gd")
const GOLD := Color(0.95, 0.76, 0.31)
const DIM := Color(0.66, 0.62, 0.55)
const EC := 62.0             # 장착 칸 크기
const BC := 52.0             # 가방 칸 크기
const COLS := 8
static var sel := 0

var world: Node
var font: Font
var font_r: Font
var _cells: Control
var _side: VBoxContainer
var _drag := -1
var _from := Vector2.ZERO
var _m := Vector2.ZERO        # 끄는 손가락·마우스 자리
var _moved := false
var _pick := false           # '장착하기'를 누르고 바꿀 장착 칸을 고르는 중
var _arm := false            # '버리기'를 한 번 누름


func setup(w: Node, f: Font) -> void:
	world = w
	font = f
	font_r = load("res://fonts/Pretendard-Regular.otf")
	add_theme_constant_override("separation", 16)
	Fit.on(self, func(t: bool): vertical = t)
	_cells = Control.new()
	_cells.custom_minimum_size = Vector2(COLS * (BC + 5) + 4, _rect(maxi(Game.inv_cap(), Game.inv.size()) - 1).end.y + 6)
	_cells.mouse_filter = Control.MOUSE_FILTER_STOP
	_cells.z_index = 5   # 끄는 아이템이 옆 설명 위에 보이게
	_cells.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cells.draw.connect(_paint)
	_cells.gui_input.connect(_gui)
	add_child(_cells)
	_side = VBoxContainer.new()
	_side.add_theme_constant_override("separation", 6)
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Fit.msize(_side, Vector2(330, 0), Vector2(0, 196))
	add_child(_side)
	sel = clampi(sel, 0, maxi(0, Game.inv.size() - 1))
	_info()


func _process(_dt: float) -> void:
	if is_visible_in_tree():
		_cells.queue_redraw()


## 칸 자리: 0~5 장착, 그 뒤 가방
func _rect(k: int) -> Rect2:
	if k < Game.EQ_MAX:
		return Rect2(2 + k * (EC + 6), 26, EC, EC)
	var b := k - Game.EQ_MAX
	return Rect2(2 + (b % COLS) * (BC + 5), 26 + EC + 34 + (b / COLS) * (BC + 5), BC, BC)


func _at(p: Vector2) -> int:
	for k in maxi(Game.inv_cap(), Game.inv.size()):
		if _rect(k).grow(3).has_point(p):
			return k
	return -1


func _txt(p: Vector2, s: String, sz: int, c: Color, f: Font = null) -> void:
	_cells.draw_string(f if f else font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)


func _paint() -> void:
	var n := Game.inv.size()
	var cap := maxi(Game.inv_cap(), n)
	var m := _m
	var over := _at(m) if _drag >= 0 and _moved else -1
	var tt := Time.get_ticks_msec() / 1000.0
	_txt(Vector2(2, 16), "장착 %d/%d" % [mini(n, Game.EQ_MAX), Game.EQ_MAX], 16, GOLD)
	_txt(Vector2(92, 16), "바꿀 칸을 누르세요" if _pick else "이 칸의 아이템만 효과를 받습니다", 13, Color(0.7, 1, 0.65) if _pick else DIM, font_r)
	var by := _rect(Game.EQ_MAX).position.y - 10
	_txt(Vector2(2, by), "가방 %d/%d" % [maxi(0, n - Game.EQ_MAX), Game.inv_cap() - Game.EQ_MAX], 16, Color(0.9, 0.85, 0.75))
	_txt(Vector2(92, by), "가지고만 있습니다. 조합 재료로는 쓸 수 있습니다", 13, DIM, font_r)
	for k in cap:
		var r := _rect(k)
		var eq := k < Game.EQ_MAX
		_cells.draw_rect(r, Color(0.15, 0.12, 0.09) if eq else Color(0.1, 0.09, 0.08))
		var ec := Color(0.62, 0.5, 0.28) if eq else Color(0.34, 0.3, 0.26)
		if k < n:
			var id := str(Game.inv[k])
			_cells.draw_texture_rect(DB.item_icon(id), r.grow(-4), false, Color(1, 1, 1, 0.25) if k == _drag and _moved else Color.WHITE)
			ec = Loot.GLOW[int(DB.items[id].t)]
			if not eq:
				ec = ec.darkened(0.25)
		_cells.draw_rect(r, ec, false, 2.0 if k < n else 1.0)
		if _pick and eq:
			_cells.draw_rect(r.grow(2), Color(0.6, 1, 0.55, 0.55 + 0.4 * sin(tt * 6.0)), false, 3.0)
		if k == sel and k < n:
			_cells.draw_rect(r.grow(2), Color.WHITE, false, 2.0)
		if k == over and k != _drag:
			_cells.draw_rect(r, Color(1, 1, 1, 0.18))
	if _drag >= 0 and _moved and _drag < n:
		var id := str(Game.inv[_drag])
		var r := Rect2(m - Vector2(26, 26), Vector2(52, 52))
		_cells.draw_rect(r.grow(2), Color(0.07, 0.055, 0.06, 0.92))
		_cells.draw_texture_rect(DB.item_icon(id), r, false)
		_cells.draw_rect(r.grow(2), Loot.GLOW[int(DB.items[id].t)], false, 2.0)
		if _out(m):
			var s := "놓으면 바닥에 내려놓습니다"
			var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			_cells.draw_string_outline(font, m + Vector2(-w / 2.0, 46), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color(0, 0, 0, 0.85))
			_txt(m + Vector2(-w / 2.0, 46), s, 14, Color(1, 0.7, 0.55))


## 창 밖인지
func _out(m: Vector2) -> bool:
	var g := _cells.get_global_transform() * m
	return not (world.hud.info._pc as Control).get_global_rect().has_point(g)


func _gui(ev: InputEvent) -> void:
	if ev is InputEventMouse:
		_m = ev.position
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		var k := _at(ev.position)
		if ev.pressed:
			if _pick and k >= 0 and k < Game.EQ_MAX:
				_pick = false
				_swap(sel, k)
				return
			_pick = false
			_drag = k if k >= 0 and k < Game.inv.size() else -1
			_from = ev.position
			_moved = false
			if _drag >= 0:
				sel = _drag
				_arm = false
				_info()
		elif _drag >= 0:
			var d := _drag
			_drag = -1
			if not _moved:
				if ev.double_click and d >= Game.EQ_MAX:
					_pick = true
				return
			if k >= 0 and k != d:
				_swap(d, k)
			elif k < 0 and _out(ev.position):
				world.loot_drop(d)
		_cells.accept_event()
	elif ev is InputEventMouseMotion and _drag >= 0 and ev.position.distance_to(_from) > 9.0:
		_moved = true


func _swap(a: int, b: int) -> void:
	if b >= Game.inv.size() and a >= Game.inv.size() - 1:
		return
	Game.inv_swap(a, b)
	sel = mini(b, Game.inv.size() - 1)
	Sfx.play("ui_click")
	world.player.calc()   # 창은 아이템이 바뀐 걸 보고 스스로 새로 채워요 (info_win._state)


func _btn(s: String, f: Callable, c := Color.WHITE) -> Button:
	var b := Button.new()
	b.text = s
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, Game.th(36))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", c)
	b.pressed.connect(f)
	return b


## 고른 아이템을 용병 i 에게 (용병은 6칸 모두 장착)
func _give(i: int) -> void:
	if sel >= Game.inv.size():
		return
	var id := str(Game.inv[sel])
	var why: String = Game.as_merc(i, func(): return Game.can_take(id))
	if why != "":
		world.log_msg("용병 %s: %s" % [DB.heroes[Game.mercs[i].h].name, why], Color(1, 0.7, 0.54))
		return
	Game.inv.remove_at(sel)
	Game.rewear()
	Game.as_merc(i, func(): Game.take(id))
	sel = clampi(sel, 0, maxi(0, Game.inv.size() - 1))
	if i < world.mercs.size():
		world.mercs[i].calc()
	Sfx.play("ui_click")
	world.log_msg("%s을(를) 용병 %s에게 주었습니다." % [DB.items[id].n, DB.heroes[Game.mercs[i].h].name], Color(0.56, 0.89, 1))
	world.player.calc()


## 오른쪽: 고른 아이템 설명과 단추
func _info() -> void:
	for c in _side.get_children():
		c.queue_free()
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", font_r)
	r.add_theme_font_override("bold_font", font)
	for k in ["normal_font_size", "bold_font_size"]:
		r.add_theme_font_size_override(k, 14)
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side.add_child(r)
	if sel >= Game.inv.size():
		r.text = "[color=#9c958a]아직 아이템이 없습니다. 던전에서 탐험가의 시체를 뒤져 보세요.[/color]"
		return
	var id := str(Game.inv[sel])
	var q: Dictionary = DB.items[id]
	var t := int(q.t)
	var eq := sel < Game.EQ_MAX
	var s := "[b][font_size=18][color=#%s]%s[/color][/font_size][/b]  [color=#9c958a]%s 아이템[/color]\n" % [(world.hud.shop.TIER_C[t] as Color).to_html(false), q.n, world.hud.shop.TIER_N[t]]
	s += "[color=#8fe39a]장착 중[/color]\n" if eq else "[color=#c8b48a]가방 (효과 없음)[/color]\n"
	s += "[color=#e6ddcb]%s[/color]" % world.hud.shop._stats_text(q.get("s", {}))
	if q.has("my"):
		s += "\n[color=#f2c14e]%s[/color]" % q.my
	var up: String = Loot.makes(id)
	if up != "":
		s += "\n[color=#9ecbf0]재료로 쓰는 곳: %s[/color]" % up
	s += "\n[color=#9c958a]상점 판매가 %dG[/color]" % Game.sell_value(id)
	r.text = s
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_side.add_child(row)
	if not eq:
		row.add_child(_btn("장착하기", func():
			_pick = true
			_arm = false))
	var d := _btn("한 번 더 누르면 버립니다" if _arm else "버리기", func():
		if _arm:
			_arm = false
			world.loot_drop(sel)
		else:
			_arm = true
			_info(), Color(1, 0.62, 0.52))
	row.add_child(d)
	if not Net.online and not Game.mercs.is_empty():   # 용병에게 건네주기 (새 모드에서는 용병도 아이템을 사지 못해요)
		var mr := HBoxContainer.new()
		mr.add_theme_constant_override("separation", 6)
		_side.add_child(mr)
		for i in Game.mercs.size():
			mr.add_child(_btn("%s에게 주기" % DB.heroes[Game.mercs[i].h].name, func(): _give(i), Color(0.56, 0.89, 1)))
	if Game.inv.size() > Game.EQ_MAX:
		_side.add_child(_btn("추천 장착 (등급이 높은 것부터)", func():
			Game.best_wear()
			sel = 0
			world.player.calc()
			Sfx.play("ui_click")))
