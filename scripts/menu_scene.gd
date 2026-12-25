extends Control
## 메인화면 뒤의 장면: 모닥불 앞에 모인 원정대 (진짜 게임 그림이에요)
## 앞자리 = 지금 하는(또는 마지막에 한) 영웅, 나머지 자리 = 용병들. 아이디·슬롯·멀티·영웅 고르기 화면 뒤에도 어둡게 깔아요
## 배경 그림은 막마다 바꿀 수 있어요: art/menu/camp_<막 번호>.png 가 있으면 그것을, 없으면 camp.png 를 써요
## (class_name 을 쓰면 PC판 뼈대가 바뀌어서 preload 로 불러요)

const HeroS := preload("res://scripts/hero_sprite.gd")
const ObjFX := preload("res://scripts/obj_fx.gd")
const FIRE := Vector2(380, 150)      # 배경 그림에서 모닥불 자리 (tools/sprite/mk_camp.js)
const SEAT := [[Vector2(-92, 12), 0.35], [Vector2(90, 0), PI - 0.35], [Vector2(-60, -56), 0.9], [Vector2(64, -60), 2.2]]
const FILL := [["pri", "holy"], ["ele", "elem"], ["pal", "hammer"], ["glad", "great"]]   # 용병이 없을 때 앉힐 영웅

var _bg: Texture2D
var _stage: Node2D          # 모닥불 자리가 (0, 0)
var _glow: TextureRect
var _vig: TextureRect
var _spark: Control
var _dim: ColorRect
var _t := 0.0
var _who_key := ""
var _pal: Array = []        # 불티 [가로, 빠르기, 처음 시각, 흔들림, 크기, 진하기]


## dim = 얼마나 어둡게, people = 모닥불과 영웅도 보일지 (글자가 그대로 얹히는 화면에서는 바닥만)
func _init(dim := 0.0, people := true) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stage = Node2D.new()
	_stage.y_sort_enabled = true
	_stage.visible = people
	add_child(_stage)
	_glow = _radial(Color(1, 0.55, 0.2, 0.34), Color(1, 0.4, 0.1, 0), 0.0)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_vig = _radial(Color(0, 0, 0, 0), Color(0.012, 0.01, 0.018, 0.97), 0.24)
	_spark = Control.new()
	_spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spark.draw.connect(_draw_spark)
	_spark.visible = people
	add_child(_spark)
	_dim = ColorRect.new()
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	shade(dim)
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for i in 30:
		_pal.append([r.randf_range(-60, 60), r.randf_range(0.16, 0.34), r.randf(), r.randf() * TAU, 2 + r.randi() % 3, r.randf_range(0.4, 0.95)])
	resized.connect(_lay)


func _ready() -> void:
	refresh()
	_lay()


## 얼마나 어둡게 덮을지 (0 = 그대로)
func shade(a: float) -> void:
	_dim.color = Color(0.015, 0.012, 0.02, a)


func _radial(a: Color, b: Color, from: float) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, b)
	g.set_offset(0, from)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	var q := TextureRect.new()
	q.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	q.stretch_mode = TextureRect.STRETCH_SCALE
	q.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	q.texture = t
	add_child(q)
	return q


## 지금 슬롯에 맞춰 앉힐 영웅과 배경을 골라요 (바뀐 것이 없으면 그대로)
func refresh() -> void:
	var r = Meta.run if Meta.slot >= 0 else null
	var act := 0
	var team: Array = []
	if r is Dictionary:
		act = int(r.get("act", 0))
		team.append([str(r.hero), str(r.get("build", ""))])
		for m in r.get("mercs", []):
			team.append([str(m.get("h", "")), _bid(str(m.get("h", "")), int(m.get("b", 0)))])
	elif Meta.slot >= 0 and str(Meta.data.get("last", "")).contains("/"):
		team.append(Array(str(Meta.data.last).split("/")))
	team = team.filter(func(x): return DB.heroes.has(x[0]))
	for f in ([["glad", "great"]] + FILL):
		if team.size() >= SEAT.size():
			break
		if not team.any(func(x): return x[0] == f[0]):
			team.append(f)
	team = team.slice(0, SEAT.size())
	var p := "res://art/menu/camp_%d.png" % (act + 1)
	_bg = DB.tex(p if ResourceLoader.exists(p) else "res://art/menu/camp.png")
	queue_redraw()
	var key := str(team)
	if key == _who_key:
		return
	_who_key = key
	for c in _stage.get_children():
		c.queue_free()
	_stage.add_child(ObjFX.make("fire", 2.0))
	for i in team.size():
		var n := Node2D.new()   # 발밑 자리에 두어야 앞뒤가 맞아요
		n.position = SEAT[i][0]
		var h := HeroS.new()
		h.setup(team[i][0], team[i][1])
		h.face = SEAT[i][1]
		h._t = i * 0.37   # 숨 쉬는 때가 모두 같지 않게
		n.add_child(h)
		_stage.add_child(n)


func _bid(h: String, i: int) -> String:
	var l: Array = DB.builds.get(h, [])
	return str(l[clampi(i, 0, l.size() - 1)].id) if not l.is_empty() else ""


func _at() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.39) if size.y > size.x * 1.1 else Vector2(size.x * 0.677, size.y * 0.565)


func _lay() -> void:
	var f := _at()
	_stage.position = f
	var tall := size.y > size.x * 1.1
	_stage.scale = Vector2.ONE * (2.3 if tall else maxf(2.1, size.y / 720.0 * 2.1))
	_glow.size = Vector2(980, 720)
	_glow.position = f - _glow.size / 2.0 + Vector2(0, 20)
	_vig.size = Vector2(maxf(1760, maxf(f.x, size.x - f.x) * 2.0 + 8), maxf(1300 if not tall else 1560, maxf(f.y, size.y - f.y) * 2.0 + 8))   # 화면을 다 덮게
	_vig.position = f - _vig.size / 2.0
	_spark.position = f
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.012, 0.01, 0.018))
	if _bg == null:
		return
	var f := _at()
	var b := Vector2(_bg.get_size())
	var k := maxf(3.0, maxf(maxf(f.x / FIRE.x, (size.x - f.x) / (b.x - FIRE.x)), maxf(f.y / FIRE.y, (size.y - f.y) / (b.y - FIRE.y))))
	draw_texture_rect(_bg, Rect2(f - FIRE * k, b * k), false)


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_t += dt
	_glow.modulate.a = 0.86 + 0.1 * sin(_t * 5.3) + 0.06 * sin(_t * 12.7)   # 불빛이 일렁여요
	_spark.queue_redraw()


func _draw_spark() -> void:
	for p in _pal:
		var u := fposmod(_t * float(p[1]) + float(p[2]), 1.0)
		var s := float(p[4]) * (1.0 - u * 0.4)
		var x: float = p[0] * (0.35 + u * 1.7) + sin(_t * 1.7 + p[3]) * 12.0 * u
		_spark.draw_rect(Rect2(Vector2(x, -46.0 - u * 380.0).snapped(Vector2(2, 2)), Vector2(s, s)), Color(1, 0.72 - u * 0.3, 0.28, p[5] * (1.0 - u) * minf(1.0, u * 8.0)))
