class_name FX
extends RefCounted
## 짧은 효과: 떠오르는 숫자, 퍼지는 원, 파편
## 렉 줄이기: 효과마다 노드를 만들지 않고, 효과 층마다 FXBatch 하나가 모두 움직이고 한 번에 그려요.
## (예전처럼 FX.text_at 등으로 부르면 돼요. 돌려받은 FX 의 position 을 바꾸면 그 자리에 그려져요)

enum Kind { TEXT, RING, BURST, SLASH, LINE, BEAM }

var kind := Kind.TEXT
var life := 0.8
var t := 0.0
var col := Color.WHITE
var text := ""
var size := 15
var radius := 60.0
var parts: Array = []
var angle := 0.0
var to := Vector2.ZERO
var width := 4.0
var sq := 0.62   # 원: 위아래로 눌린 정도
var position := Vector2.ZERO
var z_index := 0

static var font: Font


static func text_at(parent: Node, p: Vector2, s: String, c: Color, sz: int = 15) -> FX:
	var f := FX.new()
	f.kind = Kind.TEXT
	f.position = p + Vector2(randf_range(-6, 6), 0)
	f.text = s
	f.col = c
	f.size = sz
	f.life = 0.85
	f.z_index = 50
	FXBatch.on(parent, f.z_index).add(f)
	return f


## range_ring: 피해 범위를 알려 주는 원이면 true → 실제 범위와 똑같이 동그랗게 (아니면 바닥에 깔린 느낌으로 눌린 모양)
static func ring(parent: Node, p: Vector2, r: float, c: Color, life_s: float = 0.35, range_ring := false) -> void:
	if Net.send_ok():   # 멀티: 다른 사람 화면에도 같은 그림
		Net.fx("ring", [p, r, c, life_s, range_ring])
	var f := FX.new()
	f.kind = Kind.RING
	f.sq = 1.0 if range_ring else 0.62
	f.position = p
	f.radius = r
	f.col = c
	f.life = life_s
	f.z_index = 5
	FXBatch.on(parent, f.z_index).add(f)


static func burst(parent: Node, p: Vector2, c: Color, n: int = 14, spd: float = 160.0) -> void:
	if Net.send_ok():   # 멀티: 다른 사람 화면에도 같은 그림
		Net.fx("burst", [p, c, n, spd])
	var f := FX.new()
	f.kind = Kind.BURST
	f.position = p
	f.col = c
	f.life = 0.5
	f.z_index = 20
	for i in n:
		var a := randf() * TAU
		f.parts.append([Vector2.ZERO, Vector2(cos(a), sin(a) * 0.6) * spd * randf_range(0.4, 1.0)])
	FXBatch.on(parent, f.z_index).add(f)


static func slash(parent: Node, p: Vector2, a: float, r: float, c: Color) -> void:
	if Net.send_ok():   # 멀티: 다른 사람 화면에도 같은 그림
		Net.fx("slash", [p, a, r, c])
	var f := FX.new()
	f.kind = Kind.SLASH
	f.position = p
	f.angle = a
	f.radius = r
	f.col = c
	f.life = 0.18
	f.z_index = 20
	FXBatch.on(parent, f.z_index).add(f)


## 번개·광선처럼 두 점을 잇는 선 (지그재그면 번개)
static func line(parent: Node, a: Vector2, b: Vector2, c: Color, w: float = 4.0, life_s: float = 0.25, zig: bool = false) -> void:
	if Net.send_ok():   # 멀티: 다른 사람 화면에도 같은 그림
		Net.fx("line", [a, b, c, w, life_s, zig])
	var f := FX.new()
	f.kind = Kind.LINE
	f.position = a
	f.to = b - a
	f.col = c
	f.width = w
	f.life = life_s
	f.z_index = 30
	if zig:
		var n := maxi(2, int(f.to.length() / 26))
		var nrm := f.to.orthogonal().normalized()
		for i in range(1, n):
			f.parts.append(f.to * (float(i) / n) + nrm * randf_range(-12, 12))
	FXBatch.on(parent, f.z_index).add(f)


## 하늘에서 내려오는 빛기둥
static func beam(parent: Node, p: Vector2, c: Color, w: float = 26.0) -> void:
	if Net.send_ok():   # 멀티: 다른 사람 화면에도 같은 그림
		Net.fx("beam", [p, c, w])
	var f := FX.new()
	f.kind = Kind.BEAM
	f.position = p
	f.col = c
	f.width = w
	f.life = 0.45
	f.z_index = 30
	FXBatch.on(parent, f.z_index).add(f)


## 한 프레임 진행. 끝났으면 false
func step(dt: float) -> bool:
	t += dt
	if kind == Kind.TEXT:
		position.y -= 38 * dt
	elif kind == Kind.BURST:
		for p in parts:
			p[0] += p[1] * dt
			p[1] *= 0.9
	return t < life


## ci 에 그려요 (FXBatch 가 불러요)
func paint(ci: CanvasItem) -> void:
	var k := t / life
	ci.draw_set_transform(position)
	match kind:
		Kind.TEXT:
			if font == null:
				font = load("res://fonts/Pretendard-Bold.otf")
			var c := col
			c.a = 1.0 - maxf(0.0, k - 0.6) / 0.4
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, size).x
			ci.draw_string_outline(font, Vector2(-w / 2, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, c.a * 0.8))
			ci.draw_string(font, Vector2(-w / 2, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
		Kind.RING:
			var c2 := col
			c2.a = (1.0 - k) * 0.8
			ci.draw_set_transform(position, 0, Vector2(1, sq))
			ci.draw_arc(Vector2.ZERO, radius * (0.55 + 0.45 * k), 0, TAU, 48, c2, 4.0 * (1.0 - k) + 1.0)
			c2.a *= 0.25
			ci.draw_circle(Vector2.ZERO, radius * (0.55 + 0.45 * k), c2)
		Kind.BURST:
			var c3 := col
			c3.a = 1.0 - k
			for p in parts:
				ci.draw_rect(Rect2(p[0] - Vector2(2, 2), Vector2(4, 4)), c3)
		Kind.SLASH:
			var c4 := col
			c4.a = 1.0 - k
			ci.draw_set_transform(position, 0, Vector2(1, 0.7))
			ci.draw_arc(Vector2.ZERO, radius, angle - 1.0, angle + 1.0, 16, c4, 6.0 * (1.0 - k) + 2.0)
		Kind.LINE:
			var c5 := col
			c5.a = 1.0 - k
			var pts := PackedVector2Array([Vector2.ZERO])
			for q in parts:
				pts.append(q)
			pts.append(to)
			ci.draw_polyline(pts, Color(c5, c5.a * 0.35), width * 2.5)
			ci.draw_polyline(pts, c5, width)
		Kind.BEAM:
			var c6 := col
			c6.a = (1.0 - k) * 0.85
			var w2 := width * (1.0 - k * 0.6)
			ci.draw_rect(Rect2(-w2 / 2, -420, w2, 420), Color(c6, c6.a * 0.5))
			ci.draw_rect(Rect2(-w2 / 5, -420, w2 * 0.4, 420), c6)
			ci.draw_set_transform(position, 0, Vector2(1, 0.6))
			ci.draw_circle(Vector2.ZERO, w2 * 1.3, Color(c6, c6.a * 0.5))
