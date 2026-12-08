class_name FX
extends Node2D
## 짧은 효과: 떠오르는 숫자, 퍼지는 원, 파편

enum Kind { TEXT, RING, BURST, SLASH }

var kind := Kind.TEXT
var life := 0.8
var t := 0.0
var col := Color.WHITE
var text := ""
var size := 15
var radius := 60.0
var parts: Array = []
var angle := 0.0

static var font: Font


static func text_at(parent: Node, p: Vector2, s: String, c: Color, sz: int = 15) -> void:
	var f := FX.new()
	f.kind = Kind.TEXT
	f.position = p + Vector2(randf_range(-6, 6), 0)
	f.text = s
	f.col = c
	f.size = sz
	f.life = 0.85
	f.z_index = 50
	parent.add_child(f)


static func ring(parent: Node, p: Vector2, r: float, c: Color, life_s: float = 0.35) -> void:
	var f := FX.new()
	f.kind = Kind.RING
	f.position = p
	f.radius = r
	f.col = c
	f.life = life_s
	f.z_index = 5
	parent.add_child(f)


static func burst(parent: Node, p: Vector2, c: Color, n: int = 14, spd: float = 160.0) -> void:
	var f := FX.new()
	f.kind = Kind.BURST
	f.position = p
	f.col = c
	f.life = 0.5
	f.z_index = 20
	for i in n:
		var a := randf() * TAU
		f.parts.append([Vector2.ZERO, Vector2(cos(a), sin(a) * 0.6) * spd * randf_range(0.4, 1.0)])
	parent.add_child(f)


static func slash(parent: Node, p: Vector2, a: float, r: float, c: Color) -> void:
	var f := FX.new()
	f.kind = Kind.SLASH
	f.position = p
	f.angle = a
	f.radius = r
	f.col = c
	f.life = 0.18
	f.z_index = 20
	parent.add_child(f)


func _process(dt: float) -> void:
	t += dt
	if kind == Kind.TEXT:
		position.y -= 38 * dt
	elif kind == Kind.BURST:
		for p in parts:
			p[0] += p[1] * dt
			p[1] *= 0.9
	if t >= life:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var k := t / life
	match kind:
		Kind.TEXT:
			if font == null:
				font = load("res://fonts/Pretendard-Bold.otf")
			var c := col
			c.a = 1.0 - maxf(0.0, k - 0.6) / 0.4
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, size).x
			draw_string_outline(font, Vector2(-w / 2, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, c.a * 0.8))
			draw_string(font, Vector2(-w / 2, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
		Kind.RING:
			var c2 := col
			c2.a = (1.0 - k) * 0.8
			draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.62))
			draw_arc(Vector2.ZERO, radius * (0.55 + 0.45 * k), 0, TAU, 48, c2, 4.0 * (1.0 - k) + 1.0)
			c2.a *= 0.25
			draw_circle(Vector2.ZERO, radius * (0.55 + 0.45 * k), c2)
		Kind.BURST:
			var c3 := col
			c3.a = 1.0 - k
			for p in parts:
				draw_rect(Rect2(p[0] - Vector2(2, 2), Vector2(4, 4)), c3)
		Kind.SLASH:
			var c4 := col
			c4.a = 1.0 - k
			draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.7))
			draw_arc(Vector2.ZERO, radius, angle - 1.0, angle + 1.0, 16, c4, 6.0 * (1.0 - k) + 2.0)
