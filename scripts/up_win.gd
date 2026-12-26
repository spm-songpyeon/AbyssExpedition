extends BoxContainer
## 수상한 상인 (어비스 원정): 아이템은 팔지 않아요. 내 아이템을 수레에 올리면 그걸로 만들 수 있는 윗등급 아이템으로 올려 줘요
## 왼쪽 = 올려놓는 칸과 내 아이템 (누르거나 끌어다 놓기), 오른쪽 = 무엇으로 올릴지 · 드는 재료와 값 · 업그레이드 단추
## shop.gd 의 refresh() 가 창 안을 새로 채울 때마다 만들어요. 올려놓은 칸과 고른 아이템은 static 으로 기억해요

const Fit := preload("res://scripts/phone_fit.gd")
const Loot := preload("res://scripts/loot.gd")
const GOLD := Color(0.95, 0.76, 0.31)
const DIM := Color(0.66, 0.62, 0.55)
const TRAY := Rect2(6, 28, 92, 92)
const C := 48.0
const COLS := 7
static var on := -1          # 올려놓은 칸 번호 (-1 = 비었음)
static var to := ""          # 고른 윗등급 아이템
static var _of := -2         # on 이 누구 칸인지 (shop.who). 대상을 바꾸면 비워요

var shop: Node
var _cells: Control
var _drag := -1
var _from := Vector2.ZERO
var _m := Vector2.ZERO
var _moved := false
var _ok := {}                # 칸 번호 → 0 못 올림 · 1 올릴 수 있지만 돈이 모자람 · 2 지금 바로 올릴 수 있음


static func ups(id: String) -> Array:
	var a: Array = []
	for k in DB.items:
		if Game.recipe(k).has(id):
			a.append(k)
	var mine := "ap" if Loot.CastT.is_ap(Game.hero, Game.build) else "atk"   # 내 무기에 맞는 것부터, 그다음 싼 것부터
	var key := func(q: String) -> int: return Game.full_cost(q) + (0 if str(DB.items[q].cat) == mine else 100000)
	a.sort_custom(func(x, y): return key.call(x) < key.call(y))
	return a


func inv() -> Array:
	return Game.inv if shop.who < 0 else Game.mercs[shop.who].get("inv", [])


func setup(s: Node) -> void:
	shop = s
	if _of != shop.who:
		_of = shop.who
		on = -1
		to = ""
	if on >= inv().size():
		on = -1
	add_theme_constant_override("separation", 20)
	Fit.on(self, func(t: bool): vertical = t)
	var n := maxi(Game.inv_cap(shop.who >= 0), inv().size())
	var look := func():
		for k in inv().size():
			var u := ups(inv()[k])
			_ok[k] = 0 if u.is_empty() else (2 if u.any(func(q): return Game.can_buy(q, gold(), stones()) == "") else 1)
	if shop.who >= 0:
		Game.as_merc(shop.who, look)
	else:
		look.call()
	_cells = Control.new()
	_cells.custom_minimum_size = Vector2(COLS * (C + 5) + 4, _rect(n - 1).end.y + 6)
	_cells.mouse_filter = Control.MOUSE_FILTER_STOP
	_cells.z_index = 5
	_cells.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cells.draw.connect(_paint.bind(n))
	_cells.gui_input.connect(_gui.bind(n))
	add_child(_cells)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(v)
	if shop.who >= 0:
		Game.as_merc(shop.who, func(): _right(v))
	else:
		_right(v)


func gold() -> int:
	return shop.world.player.gold if shop.who < 0 else shop._mgold(shop.who)


func stones() -> int:
	return shop.world.player.stones if shop.who < 0 else 99999


func _process(_dt: float) -> void:
	if is_visible_in_tree():
		_cells.queue_redraw()


func _rect(k: int) -> Rect2:
	var ab: bool = Game.mode == "abyss" and shop.who < 0
	var y := TRAY.end.y + 38.0
	if ab and k >= Game.EQ_MAX:
		var b := k - Game.EQ_MAX
		return Rect2(2 + (b % COLS) * (C + 5), y + C + 32 + (b / COLS) * (C + 5), C, C)
	return Rect2(2 + (k % COLS) * (C + 5), y + (k / COLS) * (C + 5), C, C)


func _t(p: Vector2, s: String, sz: int, c: Color, bold := false) -> void:
	_cells.draw_string(shop.font if bold else shop.font_r, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)


func _paint(n: int) -> void:
	var a := inv()
	var tt := Time.get_ticks_msec() / 1000.0
	_t(Vector2(2, 17), "올려놓는 칸", 16, GOLD, true)
	var hot := _drag >= 0 and _moved and TRAY.grow(10).has_point(_m)
	_cells.draw_rect(TRAY, Color(0.17, 0.13, 0.09))
	if on >= 0:
		var id := str(a[on])
		var c: Color = Loot.GLOW[int(DB.items[id].t)]
		_cells.draw_rect(TRAY.grow(4), Color(c, 0.12 + 0.06 * sin(tt * 3.0)))
		_cells.draw_texture_rect(DB.item_icon(id), TRAY.grow(-8), false)
		_cells.draw_rect(TRAY, c, false, 3.0)
		_t(Vector2(TRAY.end.x + 14, 52), str(DB.items[id].n), 18, shop.TIER_C[int(DB.items[id].t)], true)
		_t(Vector2(TRAY.end.x + 14, 74), "%s 아이템" % shop.TIER_N[int(DB.items[id].t)], 13, DIM)
		var st: String = shop._stats_text(DB.items[id].get("s", {}))
		_cells.draw_multiline_string(shop.font_r, Vector2(TRAY.end.x + 14, 96), st, HORIZONTAL_ALIGNMENT_LEFT, _cells.size.x - TRAY.end.x - 18, 13, 2, Color(0.88, 0.85, 0.78))
	else:
		for q in 4:   # 빈 칸: 모서리만 깜빡
			var p := TRAY.position + Vector2(TRAY.size.x * (q % 2), TRAY.size.y * (q / 2))
			var d := Vector2(1 if q % 2 == 0 else -1, 1 if q < 2 else -1) * 20.0
			var c2 := Color(GOLD, 0.55 + 0.35 * sin(tt * 3.0))
			_cells.draw_line(p, p + Vector2(d.x, 0), c2, 3.0)
			_cells.draw_line(p, p + Vector2(0, d.y), c2, 3.0)
		_t(Vector2(TRAY.end.x + 14, 66), "아래 아이템을 누르거나", 14, Color(0.88, 0.85, 0.78))
		_t(Vector2(TRAY.end.x + 14, 88), "이 칸으로 끌어다 놓으세요", 14, Color(0.88, 0.85, 0.78))
	if hot:
		_cells.draw_rect(TRAY, Color(1, 1, 1, 0.16))
	var ab: bool = Game.mode == "abyss" and shop.who < 0
	_t(Vector2(2, _rect(0).position.y - 9), "장착" if ab else "용병 아이템", 15, GOLD if ab else Color(0.56, 0.89, 1), true)
	if ab:
		_t(Vector2(2, _rect(Game.EQ_MAX).position.y - 9), "가방", 15, Color(0.9, 0.85, 0.75), true)
	for k in n:
		var r := _rect(k)
		_cells.draw_rect(r, Color(0.13, 0.11, 0.09))
		if k >= a.size():
			_cells.draw_rect(r, Color(0.34, 0.3, 0.26), false, 1.0)
			continue
		var id := str(a[k])
		var s := int(_ok.get(k, 0))
		_cells.draw_texture_rect(DB.item_icon(id), r.grow(-3), false, Color(1, 1, 1, 0.3) if s == 0 or k == on or (k == _drag and _moved) else Color.WHITE)
		_cells.draw_rect(r, Color(Loot.GLOW[int(DB.items[id].t)], 0.35 if s == 0 else 1.0), false, 2.0)
		if s == 2:   # 지금 바로 올릴 수 있어요: 초록 화살표
			var p := r.position + Vector2(C - 10, 11)
			_cells.draw_circle(p, 9, Color(0.05, 0.1, 0.05, 0.9))
			_cells.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -6), p + Vector2(6, 1), p + Vector2(-6, 1)]), Color(0.5, 1, 0.45))
			_cells.draw_rect(Rect2(p + Vector2(-2, 1), Vector2(4, 5)), Color(0.5, 1, 0.45))
		if k == on:
			_cells.draw_rect(r.grow(2), Color.WHITE, false, 2.0)
	if _drag >= 0 and _moved and _drag < a.size():
		var id := str(a[_drag])
		var r := Rect2(_m - Vector2(26, 26), Vector2(52, 52))
		_cells.draw_rect(r.grow(2), Color(0.07, 0.055, 0.06, 0.92))
		_cells.draw_texture_rect(DB.item_icon(id), r, false)
		_cells.draw_rect(r.grow(2), Loot.GLOW[int(DB.items[id].t)], false, 2.0)


func _gui(ev: InputEvent, n: int) -> void:
	if ev is InputEventMouse:
		_m = ev.position
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_drag = -1
			_moved = false
			_from = ev.position
			for k in mini(n, inv().size()):
				if _rect(k).grow(2).has_point(ev.position):
					_drag = k
			if on >= 0 and TRAY.has_point(ev.position):   # 올려놓은 것을 누르면 다시 내려요
				put(-1)
		elif _drag >= 0:
			var d := _drag
			_drag = -1
			if ev.position.distance_to(_from) < 14.0:   # 손이 조금 떨려도 제자리에서 떼면 누른 것
				_moved = false
			if not _moved or TRAY.grow(10).has_point(ev.position):
				put(-1 if d == on and not _moved else d)
		_cells.accept_event()
	elif ev is InputEventMouseMotion and _drag >= 0 and ev.position.distance_to(_from) > 9.0:
		_moved = true


## k 번 아이템을 올려놓기 (-1 = 내리기)
func put(k: int) -> void:
	on = k
	to = ""
	if k >= 0:   # 지금 살 수 있는 것 → 없으면 가장 싼 것을 미리 골라 둬요
		var pick := func():
			var u := ups(inv()[k])
			for q in u:
				if to == "" and Game.can_buy(q, gold(), stones()) == "":
					to = q
			if to == "" and not u.is_empty():
				to = u[0]
		if shop.who >= 0:
			Game.as_merc(shop.who, pick)
		else:
			pick.call()
	Sfx.play("ui_click")
	shop.refresh()


func _lbl(s: String, sz: int, c: Color, bold := false) -> Label:
	var l: Label = shop._lbl(s, sz, c, shop.font if bold else shop.font_r)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _icon(id: String, sz: int, edge: Color, dim := false) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(sz, sz)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.11, 0.09)
	sb.border_color = edge
	sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	var t := TextureRect.new()
	t.texture = DB.item_icon(id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	t.modulate.a = 0.4 if dim else 1.0
	p.add_child(t)
	return p


## 오른쪽 (용병 것이면 as_merc 안에서 불러요 → Game.inv 가 그 용병 칸)
func _right(v: VBoxContainer) -> void:
	if on < 0:
		var some: bool = _ok.values().any(func(q): return q > 0)
		var now: bool = _ok.values().any(func(q): return q == 2)
		v.add_child(_lbl("업그레이드", 18, GOLD, true))
		v.add_child(_lbl("상인은 아이템을 팔지 않습니다. 가진 아이템을 올려놓으면 윗등급 아이템으로 바꿔 줍니다.", 15, Color(0.88, 0.85, 0.78)))
		v.add_child(_lbl("모자란 재료는 골드로 채웁니다. 가진 재료가 있으면 먼저 쓰여 값이 싸집니다.", 14, DIM))
		if some and not now:
			v.add_child(_lbl("지금은 골드나 마법의 돌이 모자랍니다. 올려놓으면 필요한 값을 볼 수 있습니다.", 14, Color(1, 0.7, 0.54)))
		elif some:
			v.add_child(_lbl("초록 화살표가 붙은 아이템은 지금 바로 업그레이드할 수 있습니다.", 14, Color(0.6, 0.95, 0.55)))
		else:
			v.add_child(_lbl("올릴 수 있는 아이템이 없습니다. 탐험가의 시체를 뒤져 아이템을 찾아 보세요.", 14, Color(1, 0.7, 0.54)))
		return
	var id := str(Game.inv[on])
	var u := ups(id)
	if u.is_empty():
		v.add_child(_lbl("업그레이드", 18, GOLD, true))
		v.add_child(_lbl("%s은(는) 더 올릴 수 없는 아이템입니다." % DB.items[id].n, 15, Color(1, 0.7, 0.54)))
		return
	if not to in u:
		to = u[0]
	v.add_child(_lbl("무엇으로 올릴까요?", 16, GOLD, true))
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 5)
	f.add_theme_constant_override("v_separation", 5)
	v.add_child(f)
	for k in u:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(56, 56)
		b.icon = DB.item_icon(k)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.tooltip_text = str(DB.items[k].n)
		shop._edge(b, Color.WHITE if k == to else Color(Loot.GLOW[int(DB.items[k].t)], 0.8))
		if Game.can_buy(k, gold(), stones()) != "" and k != to:
			b.modulate = Color(1, 1, 1, 0.5)
		var kk: String = k
		b.pressed.connect(func():
			to = kk
			shop.refresh())
		f.add_child(b)
	v.add_child(HSeparator.new())
	# 고른 아이템
	var q: Dictionary = DB.items[to]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	h.add_child(_icon(to, 60, Loot.GLOW[int(q.t)]))
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 1)
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(nv)
	nv.add_child(_lbl("%s   (%s)" % [q.n, shop.TIER_N[int(q.t)]], 18, shop.TIER_C[int(q.t)], true))
	nv.add_child(_lbl(shop._stats_text(q.get("s", {})), 15, Color(0.6, 0.92, 0.6)))
	if q.has("my"):
		v.add_child(_lbl(str(q.my), 14, Color(1, 0.76, 0.3)))
	# 재료: 가진 것과 골드로 채우는 것
	var bp := Game.buy_plan(to)
	v.add_child(_lbl("들어가는 재료", 14, Color(0.8, 0.74, 0.62), true))
	var mf := HFlowContainer.new()
	mf.add_theme_constant_override("h_separation", 12)
	mf.add_theme_constant_override("v_separation", 6)
	v.add_child(mf)
	var used: Array = (bp.used as Array).duplicate()
	var r: Dictionary = Game.recipe(to)
	for m in r:
		for z in int(r[m]):
			var own: bool = str(m) in used
			if own:
				used.erase(str(m))
			var cell := HBoxContainer.new()
			cell.add_theme_constant_override("separation", 5)
			cell.add_child(_icon(str(m), 36, Color(0.5, 0.95, 0.45) if own else Color(0.4, 0.36, 0.3), not own))
			var l: Label = shop._lbl("%s\n%s" % [DB.items[m].n, "가지고 있음" if own else "골드로 채움"], 12, Color(0.75, 0.95, 0.7) if own else DIM, shop.font_r)
			cell.add_child(l)
			mf.add_child(cell)
	for m in used:   # 재료의 재료로 쓰이는 것
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 5)
		cell.add_child(_icon(str(m), 36, Color(0.5, 0.95, 0.45)))
		cell.add_child(shop._lbl("%s\n값에서 빠짐" % DB.items[m].n, 12, Color(0.75, 0.95, 0.7), shop.font_r))
		mf.add_child(cell)
	var why := Game.can_buy(to, gold(), stones())
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, maxf(46, Game.th(46)))
	b.add_theme_font_override("font", shop.font)
	b.add_theme_font_size_override("font_size", 17)
	var cost: String = shop._need(bp, stones())
	b.text = "업그레이드   %s" % cost if why == "" else "%s   (%s)" % [why, cost]
	b.disabled = why != ""
	b.pressed.connect(_go)
	v.add_child(b)


## 올리기: 새 아이템이 재료가 있던 칸에 들어가고, 이어서 또 올릴 수 있게 그 아이템을 올려 둬요
func _go() -> void:
	var id := to
	var was := str(inv()[on])
	if not shop._try_buy(id, "%s → %s" % [DB.items[was].n, DB.items[id].n]):
		return
	FX_flash()
	put(inv().rfind(id))


func FX_flash() -> void:
	shop.flash_up()
