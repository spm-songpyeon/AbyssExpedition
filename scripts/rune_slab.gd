extends Control
## 룬 석판: 가운데 핵심 룬과 각성 룬, 둘레에 일반 룬 4칸 (옛날 롤 룬 페이지처럼 홈에 끼우는 화면). rune_win.gd 가 붙여요
## 그림(art/runes/slab_w · slab_t)에는 돌과 홈만 있고, 룬·불빛·글은 여기서 그려요
## 칸 번호: -2 = 각성, -1 = 핵심, 0~3 = 일반 (왼쪽 위 · 오른쪽 위 · 왼쪽 아래 · 오른쪽 아래)

const Fit := preload("res://scripts/phone_fit.gd")
const DIR := [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
const NONE := -9
const T_IN := 0.42          # 끼우는 움직임 길이

var win: RuneWin
var _wide: Texture2D
var _tall: Texture2D
var _glow: GradientTexture2D
var _hov := NONE
var _t := {}                # 칸 → 끼운 뒤 지난 시간
var _was: Array = []        # 지난번에 그린 칸들 (새로 낀 칸만 움직이게)


func _init(w: RuneWin) -> void:
	win = w
	_wide = DB.tex("res://art/runes/slab_w.png")
	_tall = DB.tex("res://art/runes/slab_t.png")
	_glow = GradientTexture2D.new()
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 1, 1, 0))
	_glow.gradient = g
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	Fit.on(self, func(t: bool):
		custom_minimum_size = Vector2(654, 480) if t else Vector2(531, 552)
		queue_redraw())
	mouse_exited.connect(func(): _hover(NONE))
	set_process(false)


func _mid() -> Vector2:
	return Vector2(327, 222) if Fit.tall else Vector2(265, 254)


## 그 룬이 들어가는 칸 종류인지
static func fits(id: String, i: int) -> bool:
	return (i == (-2 if Meta.is_awk(id) else -1)) if Meta.is_core(id) else i >= 0


func at(i: int) -> Vector2:
	if i < 0:
		return _mid() + (Vector2(92, 28) if Fit.tall else Vector2(84, 10)) * Vector2(-1 if i == -1 else 1, 1)
	return _mid() + DIR[i] * (Vector2(216, 134) if Fit.tall else Vector2(172, 158))


func _r(i: int) -> float:
	return (62.0 if Fit.tall else 64.0) if i < 0 else (50.0 if Fit.tall else 48.0)


func _slot_at(p: Vector2) -> int:
	for i in range(-2, 4):
		if p.distance_to(at(i)) < _r(i) * 1.12:
			return i
	return NONE


## 칸에 든 룬 id (빈 칸·잠긴 칸은 "")
func id_at(i: int) -> String:
	if i < 0:
		var c := str(Meta.data.get("core" if i == -1 else "own", ""))
		return c if Meta.rune_lv(c) > 0 else ""
	var s := Meta.sockets()
	return str(s[i]) if i < s.size() else ""


func refresh(moving := true) -> void:
	var now: Array = []
	for i in range(-2, 4):
		now.append(id_at(i))
		if moving and _was.size() == 6 and now[i + 2] != "" and now[i + 2] != _was[i + 2]:
			_t[i] = 0.0
			set_process(true)
	_was = now
	queue_redraw()


## 강화했을 때: 낀 칸이 번쩍여요
func flash(id: String) -> void:
	for i in range(-2, 4):
		if id_at(i) == id:
			_t[i] = 0.13
			set_process(true)


func _process(dt: float) -> void:
	for i in _t.keys():
		_t[i] += dt
		if _t[i] > T_IN:
			_t.erase(i)
	if _t.is_empty():
		set_process(false)
	queue_redraw()


func _hover(i: int) -> void:
	if i == _hov:
		return
	_hov = i
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if i != NONE else Control.CURSOR_ARROW
	queue_redraw()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		_hover(_slot_at(ev.position))
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var i := _slot_at(ev.position)
		if i != NONE:
			accept_event()
			if ev.button_index == MOUSE_BUTTON_RIGHT:
				if id_at(i) != "":
					win.take(id_at(i))
			else:
				win.tap_slot(i, id_at(i))


# ---- 끌어다 놓기 (PC). 목록의 룬이나 다른 칸의 룬을 칸에 놓아요
func _get_drag_data(p: Vector2) -> Variant:
	var i := _slot_at(p)
	var id := id_at(i) if i != NONE else ""
	if id == "" or Game.touch:
		return null
	set_drag_preview(win.drag_icon(id))
	return {"rune": id}


func _can_drop_data(p: Vector2, d: Variant) -> bool:
	if not (d is Dictionary and d.has("rune")):
		return false
	var i := _slot_at(p)
	_hover(i)
	return i != NONE and fits(d.rune, i) and i < Meta.rslots() and win.can_in(d.rune)


func _drop_data(p: Vector2, d: Variant) -> void:
	win.put_in(str(d.rune), _slot_at(p))


# ------------------------------------------------------------------ 그리기
func _tx(p: Vector2, s: String, z: int, c: Color, f: Font) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x
	draw_string_outline(f, p - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, 5, Color(0.05, 0.04, 0.07, 0.85))
	draw_string(f, p - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, c)


func _shine(m: Vector2, r: float, c: Color) -> void:
	draw_texture_rect(_glow, Rect2(m - Vector2(r, r), Vector2(r, r) * 2.0), false, c)


func _hex(m: Vector2, r: float, c: Color, w: float) -> void:
	var a := PackedVector2Array()
	for i in 7:
		a.append(m + Vector2.from_angle(PI / 6.0 + i * PI / 3.0) * r * 1.1547)
	draw_polyline(a, c, w)


func _lock(m: Vector2, c: Color) -> void:
	draw_arc(m + Vector2(0, -7), 8.0, PI, TAU, 12, c, 3.5)
	draw_rect(Rect2(m + Vector2(-13, -7), Vector2(26, 21)), c)
	draw_rect(Rect2(m + Vector2(-2, 0), Vector2(4, 8)), Color(0.1, 0.08, 0.1))


func _draw() -> void:
	var tx := _tall if Fit.tall else _wide
	draw_texture_rect(tx, Rect2(Vector2.ZERO, tx.get_size() * 3.0), false)
	var n := Meta.rslots()
	# 이어진 선: 양쪽 칸이 다 끼워져 있으면 빛나요 (왼쪽 두 칸은 핵심 룬, 오른쪽 두 칸은 각성 룬과 이어져요)
	if id_at(-1) != "" and id_at(-2) != "":
		var dx := Vector2(_r(-1) * 1.04, 0)
		draw_line(at(-1) + dx, at(-2) - dx, Color(0.88, 0.65, 1, 0.8), 3.0)
	for i in 4:
		var id := id_at(i)
		if id == "":
			continue
		var c: Color = win.tint(id)
		var k := clampf(float(_t.get(i, T_IN)) / T_IN, 0.0, 1.0)
		var hub := -1 if i % 2 == 0 else -2
		var u: Vector2 = (at(i) - at(hub)).normalized()
		var a: Vector2 = at(i) - u * _r(i) * 1.16
		draw_line(a, a.lerp(at(hub) + u * _r(hub) * 1.12, k), Color(c, 0.8 if id_at(hub) != "" else 0.35), 3.0)
		_shine(at(i), _r(i) * 2.1, Color(c, 0.32 * k))
	for i in [-1, -2]:
		if id_at(i) != "":
			_shine(at(i), _r(i) * 2.0, Color(win.tint(id_at(i)).lerp(Color(0.6, 0.3, 0.9), 0.4), 0.4 * clampf(float(_t.get(i, T_IN)) / T_IN, 0.0, 1.0)))
	for i in range(-2, 4):
		_draw_slot(i, id_at(i), n)


func _draw_slot(i: int, id: String, n: int) -> void:
	var m := at(i)
	var r := _r(i)
	var below := m.y + r * 1.1547 + (22 if i >= 0 else 26)
	if _hov == i:
		_hex(m, r, Color(1, 1, 1, 0.45), 2.0)
	if i >= n:   # 잠긴 칸: 다음에 열 칸만 가격을 보여 줘요
		var nx := i == n
		_lock(m, Color(0.62, 0.54, 0.4) if nx else Color(0.36, 0.32, 0.3))
		if nx:
			_tx(Vector2(m.x, below), "휘장 %d" % Meta.SLOTC[n - 2], 15, UpgWin.GOLD, win.font)
		if win.sel == "lock" and nx:
			_hex(m, r, UpgWin.GOLD, 3.0)
		return
	if id == "":
		var want: bool = win.can_in(win.sel) and not win._is_on(win.sel) and fits(win.sel, i)   # 고른 룬이 들어갈 수 있는 빈 칸
		_hex(m, r, Color(UpgWin.GOLD, 0.75) if want else Color(1, 1, 1, 0.12), 2.0)
		_tx(m + Vector2(0, 6), "여기에 끼우기" if want else "빈 칸", 14, UpgWin.GOLD if want else Color(0.58, 0.53, 0.6), win.font)
		if i < 0:
			_tx(Vector2(m.x, below), "핵심 룬" if i == -1 else "각성 룬", 15, Color(RuneWin.PURPLE if i == -1 else RuneWin.AWK, 0.7), win.font)
		return
	var c: Color = win.tint(id)
	var t: float = _t.get(i, T_IN)
	var k := clampf(t / 0.16, 0.0, 1.0)   # 위에서 내려와 홈에 박혀요
	var s := (r * 1.66 if i < 0 else r * 1.55) * lerpf(1.75, 1.0, k * k)
	_hex(m, r, UpgWin.GOLD if win.sel == id else c, 3.0)
	draw_texture_rect(DB.tex("res://art/runes/%s.png" % id), Rect2(m - Vector2(s, s) / 2.0 + Vector2(0, -26.0 * (1.0 - k)), Vector2(s, s)), false, Color(1, 1, 1, 0.35 + 0.65 * k))
	if t < T_IN and t > 0.14:   # 박히는 순간 번쩍 + 퍼지는 테
		var f := (t - 0.14) / (T_IN - 0.14)
		_shine(m, r * 1.5, Color(1, 1, 1, 0.65 * (1.0 - f)))
		_hex(m, r * (1.0 + 0.45 * f), Color(c, 1.0 - f), 3.0)
	var d := Meta.rune_def(id)
	_tx(Vector2(m.x, below), str(d.n), 17 if i < 0 else 15, Color.WHITE, win.font)
	if i < 0:
		var mx := Meta.r_max(id)
		var have := Meta.rune_lv(id)
		if i == -2:   # 각성 룬: Lv 는 아이콘 아래, 막대는 강화 +1~+5
			mx -= 1
			have -= 1
			_tx(m + Vector2(0, r * 0.95), "Lv : %d" % Meta.awk_lv(id), 15, RuneWin.AWK, win.font)
		for q in mx:
			draw_rect(Rect2(m.x - (mx * 17 - 3) / 2.0 + q * 17, below + 10, 14, 6), UpgWin.GOLD if q < have else Color(0.28, 0.22, 0.16))
	else:
		_tx(Vector2(m.x, below + 18), RuneWin.short_txt(id), 13, c, win.font_r)
		_tx(m + Vector2(0, r * 0.98), "Lv %d" % Meta.rune_lv(id), 12, UpgWin.GOLD, win.font)
