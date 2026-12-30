extends Node
## 운명의 제단 방 (어비스 원정, 1막에 들어가기 전): 무기 넷 중 하나를 골라요
## 무기에 다가가면 오른쪽에 카드가 떠요 → 계승(빌드)을 고르고 G(또는 단추)를 두 번 눌러 들어요 → 증강 → 북쪽 포털로 1막
## world.gd 가 Game.fate 일 때 붙여요. 무기 자료는 data/weapons.json, 고르는 규칙은 abyss_mode.gd

const Abyss = preload("res://scripts/abyss_mode.gd")
const AT := [Vector2(-228, 22), Vector2(-90, 112), Vector2(90, 112), Vector2(228, 22)]   # 제단 가운데에서 잰 무기 자리
const R := 110.0             # 이만큼 다가가면 카드가 떠요
const VIEW := Vector2(0.86, -52.0)   # 카메라: 제단과 무기 넷이 한 화면에 (배율, 위로)
const DIM := Color(0.72, 0.69, 0.76)
static var just := -1        # 방금 고른 자리: 장면을 다시 연 뒤 그 앞에 세워요

var world: Node2D
var c := Vector2.ZERO         # 제단 가운데
var list: Array = []          # [{w 무기 자료, b 고른 빌드, it interacts 항목, pad, wp}]
var cur := -1
var arm := false              # 한 번 눌렀는지 (두 번 눌러야 들어요)
var _t := 0.0
var _ui: CanvasLayer
var _pn: Panel
var _go: Button
var _pic: TextureRect
var _tabs: Array = []
var font: Font
var font_r: Font


func _ready() -> void:
	font = load("res://fonts/Pretendard-Bold.otf")
	font_r = load("res://fonts/Pretendard-Regular.otf")
	var rm: Dictionary = world.field.rooms[0]
	c = world.dungeon.fpos(Vector2(rm.cx, rm.cy)) + Vector2(0, -40)
	world.interacts.append({"pos": c, "kind": "fate0", "used": true})
	world._altar_sprite(c + Vector2(0, -64), true)
	var ids := Abyss.offer()
	var mine := Abyss.main_id()
	for i in 4:
		var w: Dictionary = Abyss.weapon(ids[i])
		var col := Color.html(str(w.c))
		var got: bool = Game.weapon == str(w.id)
		var p: Vector2 = c + AT[i]
		var pad := Pad.new()
		pad.col = col
		pad.position = p
		pad.dead = Game.weapon != ""
		world.ent_layer.add_child(pad)
		var wp: Node2D = null
		if not got:   # 고른 무기는 손에 들었으니 제단에서 사라져요
			wp = Wp.new()
			wp.tex = Abyss.tex(str(w.id))
			wp.col = col
			wp.dead = pad.dead
			wp.position = p + Vector2(0, 2)
			wp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			world.ent_layer.add_child(wp)
			if not pad.dead:
				world._small_light(p, col, 0.3)
		var it := {"pos": p, "kind": "fate", "i": i, "used": pad.dead}
		world.interacts.append(it)
		list.append({"w": w, "b": str(w.b[0]), "it": it, "pad": pad, "wp": wp, "main": str(w.id) == mine})
	if Game.weapon != "":
		_open_way()
	world._bz = VIEW.x
	world.cam.position = Vector2(0, VIEW.y)
	world._cam_zoom()
	_ui = CanvasLayer.new()
	_ui.layer = 12
	add_child(_ui)
	if just >= 0:
		world.player.position = world.dungeon.near_walkable(c + AT[just] + Vector2(0, 74))
		world.player.reset_physics_interpolation()
		world.cam.reset_smoothing()
		_flash(Color.html(str(list[just].w.c)))
		just = -1
	else:   # 처음 들어오면 무기 넷이 한눈에 보이는 아래쪽에서
		world.player.position = world.dungeon.near_walkable(c + Vector2(0, 184))
		world.player.reset_physics_interpolation()
		world.cam.reset_smoothing()


## 무기를 들었으면: 북쪽에 1막으로 가는 포털
func _open_way() -> void:
	world.portal_pos = world.dungeon.near_walkable(c + Vector2(0, -310))
	world.portal_to = "act"


func hint() -> String:
	return "북쪽 포털로 1막" if Game.weapon != "" else "무기 하나를 고르세요"


func _process(dt: float) -> void:
	_t += dt
	if Game.weapon != "" or world.player == null:
		return
	var a: Dictionary = world.near_interact()
	var k: int = int(a.i) if str(a.get("kind", "")) == "fate" and world.player.position.distance_to(a.pos) < R and world.hud.free_screen() else -1
	if k == cur:
		return
	cur = k
	arm = false
	for i in 4:
		list[i].pad.on = i == k
		if list[i].wp != null:
			list[i].wp.on = i == k
	_card()


## 1 · 2 키: 계승 고르기 (물약 대신)
func _input(ev: InputEvent) -> void:
	if cur < 0 or not ev is InputEventKey or not ev.pressed or ev.echo:
		return
	var n: int = [KEY_1, KEY_2].find(ev.keycode)
	if n >= 0 and n < list[cur].w.b.size() and list[cur].w.b.size() > 1:
		_pick_build(n)
		get_viewport().set_input_as_handled()


func _pick_build(n: int) -> void:
	list[cur].b = str(list[cur].w.b[n])
	arm = false
	Sfx.play("ui_click")
	_card()


## G 또는 단추: 처음은 물어보고, 한 번 더 누르면 들어요
func take(i: int) -> void:
	if Game.weapon != "" or i != cur or world._leaving:
		return
	if not arm:
		arm = true
		Sfx.play("ui_click")
		_go_text()
		return
	var q: Dictionary = list[i]
	world._leaving = true
	Sfx.play("altar")
	world.save_mercs()
	Game.weapon = str(q.w.id)
	Game.hero = str(q.w.h)
	Game.build = q.b
	Meta.use_page(Game.hero, Game.build)   # 고른 무기의 룬 페이지로
	Game.s_calls = int(Meta.rune_v("supply"))
	Game.aug_hold = []
	Game.aug_pick = 1 + Meta.up_r("fore")
	Game.carry = {"lv": world.player.lv, "xp": world.player.xp, "gold": world.player.gold, "pots": world.player.pots, "stones": world.player.stones}
	Game.cp = {}
	if Abyss.main_id() == "":   # 처음 고른 무기가 주무기가 돼요 (다음 원정부터 첫 자리에 늘 나와요)
		Abyss.set_main(Game.weapon)
	just = i
	_pn.visible = false
	var tr := get_tree()
	var f := ColorRect.new()
	f.color = Color(Color.html(str(q.w.c)).lerp(Color.WHITE, 0.6), 0.0)
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(f)
	var tw := create_tween()
	tw.tween_property(f, "color:a", 1.0, 0.28)
	tw.tween_callback(func(): tr.reload_current_scene())


## 새 모습으로 나타날 때: 하얀 화면이 걷혀요
func _flash(col: Color) -> void:
	var f := ColorRect.new()
	f.color = col.lerp(Color.WHITE, 0.6)
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(f)
	world.aug_later = 1.3   # 새 모습을 먼저 보고 나서 증강 창
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)   # 게임이 멈춰도 하얀 화면은 꼭 걷혀요
	tw.tween_property(f, "color:a", 0.0, 0.7).set_delay(0.12)
	tw.tween_callback(f.queue_free)
	var p: Vector2 = world.player.position
	FX.ring(world.fx_layer, p, 110, col, 0.6)
	FX.burst(world.fx_layer, p + Vector2(0, -30), col, 26, 210)


# ------------------------------------------------------------------ 카드
func _lab(p: Control, s: String, sz: int, col: Color, at: Vector2, w := 0.0, f: Font = null) -> Label:
	var l := Label.new()
	l.text = s
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", f if f != null else font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.position = at
	if w > 0.0:
		l.size.x = w
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(l)
	return l


func _box(bg: Color, bd: Color, w := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.set_border_width_all(w)
	s.set_corner_radius_all(4)
	return s


func _btn(p: Control, s: String, sz: int, r: Rect2, col: Color, on: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = s
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", sz)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color.WHITE if on else (DIM if k == "font_color" else Color.WHITE))
	b.add_theme_stylebox_override("normal", _box(Color(col, 0.24) if on else Color(0.1, 0.09, 0.13), col if on else Color(0.3, 0.28, 0.34)))
	b.add_theme_stylebox_override("hover", _box(Color(col, 0.36), col))
	b.add_theme_stylebox_override("pressed", _box(Color(col, 0.5), col))
	b.position = r.position
	b.size = r.size
	b.pressed.connect(cb)
	p.add_child(b)
	return b


func _card() -> void:
	if _pn != null:
		_pn.queue_free()
		_pn = null
	if cur < 0:
		return
	var q: Dictionary = list[cur]
	var w: Dictionary = q.w
	var col := Color.html(str(w.c))
	var vs: Vector2 = get_viewport().get_visible_rect().size
	_pn = Panel.new()
	_pn.add_theme_stylebox_override("panel", _box(Color(0.055, 0.05, 0.075, 0.95), Color(col, 0.85), 2))
	_pn.size = Vector2(372, 480)
	var k := minf(1.0, (vs.y - 24.0) / _pn.size.y)
	_pn.scale = Vector2.ONE * k
	_pn.position = Vector2(vs.x - (_pn.size.x + 16.0) * k, clampf((vs.y - _pn.size.y * k) * 0.42, 12.0, 120.0))
	if vs.y > vs.x * 1.1:   # 세로 화면: 가운데 위
		_pn.position = Vector2((vs.x - _pn.size.x * k) / 2.0, 96.0)
	_ui.add_child(_pn)
	_lab(_pn, str(w.n), 27, col, Vector2(20, 10))
	if q.main:
		var tag := _lab(_pn, "★ 내 주무기", 14, Color(1, 0.86, 0.5), Vector2(232, 20), 120)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var im := TextureRect.new()
	im.texture = load("res://art/menu/bt_%s_%s.webp" % [w.h, q.b])
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.position = Vector2(20, 54)
	im.size = Vector2(332, 188)
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pn.add_child(im)
	var n: int = w.b.size()
	for i in n:
		var id := str(w.b[i])
		var nm := Abyss.build_name(str(w.h), id)
		_btn(_pn, nm if n == 1 or Game.touch else "%d  %s" % [i + 1, nm], 15, Rect2(20 + i * 168.0, 252, 164 if n > 1 else 332, 36), col, id == q.b, _pick_build.bind(i) if n > 1 else Callable(self, "_noop"))
	for x in DB.builds[str(w.h)]:
		if str(x.id) != q.b:
			continue
		for i in 4:
			var o := Vector2(20 + (i % 2) * 168.0, 300 + (i / 2) * 58.0)
			var f := "res://art/icons/skill/%s_%s_%s.png" % [w.h, q.b, "qwer"[i]]
			if not ResourceLoader.exists(f):
				f = "res://art/icons/skill/%s_%s.png" % [w.h, "qwer"[i]]
			var ic := TextureRect.new()
			ic.texture = load(f)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.position = o
			ic.size = Vector2(46, 46)
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_pn.add_child(ic)
			_lab(_pn, "QWER"[i], 12, col, o + Vector2(53, 2))
			_lab(_pn, str(x.sk[i].n), 14, Color(0.93, 0.91, 0.88), o + Vector2(53, 19))
	_go = _btn(_pn, "", 17, Rect2(20, 424, 332, 44), col, true, func(): take(cur))
	_go_text()


func _noop() -> void:
	pass


func _go_text() -> void:
	if _go == null or not is_instance_valid(_go):
		return
	var g := "" if Game.touch else "[G]  "
	_go.text = g + ("한 번 더 누르면 이 무기로 떠납니다" if arm else "이 무기를 든다")


# ------------------------------------------------------------------ 그림
## 제단에 떠 있는 무기: 다가가면 커지고 뒤에서 빛이 돌아요
class Wp extends Node2D:
	var tex: Texture2D
	var col := Color.WHITE
	var on := false
	var dead := false
	var t := 0.0
	var k := 1.0

	func _process(dt: float) -> void:
		t += dt
		k = lerpf(k, 1.28 if on else 1.0, 1.0 - exp(-dt * 10.0))
		queue_redraw()

	func _draw() -> void:
		var s := 77.0 * k
		var y := -58.0 + (0.0 if dead else sin(t * 1.6 + position.x) * 5.0)
		if not dead:
			for i in 9:
				draw_circle(Vector2(0, y), s * (0.62 - i * 0.06), Color(col, 0.045 if on else 0.022))
		if on:
			for i in 12:
				var a := TAU * i / 12.0 + t * 0.2
				draw_colored_polygon(PackedVector2Array([Vector2(0, y), Vector2(0, y) + Vector2.from_angle(a) * s * 0.85, Vector2(0, y) + Vector2.from_angle(a + 0.12) * s * 0.85]), Color(col, 0.13))
		draw_texture_rect(tex, Rect2(-s * 0.5, y - s * 0.5, s, s), false, Color(0.34, 0.33, 0.4) if dead else (Color(1.9, 1.85, 1.95) if on else Color(1.35, 1.3, 1.45)))


## 무기 아래 돌 받침
class Pad extends Node2D:
	var col := Color.WHITE
	var on := false
	var dead := false
	var t := 0.0

	func _process(dt: float) -> void:
		t += dt
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2(0, 14), 0, Vector2(1, 0.42))
		draw_circle(Vector2.ZERO, 46, Color(0.10, 0.09, 0.13, 0.85))
		draw_arc(Vector2.ZERO, 46, 0, TAU, 40, Color(0.36, 0.32, 0.38), 5.0)
		if dead:
			return
		draw_arc(Vector2.ZERO, 40, 0, TAU, 40, Color(col, 0.95 if on else 0.55), 2.5)
		for i in 6:
			draw_circle(Vector2.from_angle(TAU * i / 6.0 + t * 0.4) * 40.0, 3.2, Color(col, 0.9))
		for i in 7:
			draw_circle(Vector2.ZERO, 38.0 - i * 5.0, Color(col, 0.07 if on else 0.035))
		draw_set_transform(Vector2.ZERO)
		for i in 9:   # 피어오르는 빛
			var f := fposmod(t * 0.35 + i * 0.37, 1.0)
			draw_rect(Rect2(sin(i * 5.1) * 30.0, 8.0 - f * 95.0, 2.5, 2.5), Color(col, (1.0 - f) * (0.9 if on else 0.5)))
