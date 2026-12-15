extends Node2D
## 버프 아이콘 한 장 그리기 (128×128 로 그리고 32×32 로 줄여요). tools/sprite/buff_icons.gd 가 씁니다.

var key := ""
const C := Vector2(64, 64)


func _draw() -> void:
	var good: bool = Buffs.DEF[key][2]
	# 바탕: 어두운 네모 + 은은한 빛
	draw_rect(Rect2(0, 0, 128, 128), Color(0.09, 0.08, 0.11))
	var glow := Color(0.25, 0.45, 0.3, 0.55) if good else Color(0.5, 0.15, 0.13, 0.6)
	for k in 6:
		draw_circle(C, 60.0 - k * 8.0, Color(glow.r, glow.g, glow.b, glow.a * 0.18))
	call("_g_" + key)


# ---------------------------------------------------------------- 그리기 도구
func _poly(pts: Array, col: Color, edge := true) -> void:
	var pv := PackedVector2Array(pts)
	draw_colored_polygon(pv, col)
	if edge:
		var q := pv.duplicate()
		q.append(pv[0])
		draw_polyline(q, col.darkened(0.55), 5.0, true)


func _shield(col: Color) -> void:
	_poly([Vector2(64, 12), Vector2(106, 26), Vector2(101, 76), Vector2(64, 116), Vector2(27, 76), Vector2(22, 26)], col)
	_poly([Vector2(64, 24), Vector2(94, 34), Vector2(90, 72), Vector2(64, 102)], col.lightened(0.25), false)


func _star(c: Vector2, r: float, col: Color, n := 5, inner := 0.45) -> void:
	var pts := []
	for i in n * 2:
		var a := -PI / 2 + i * PI / n
		pts.append(c + Vector2.from_angle(a) * (r if i % 2 == 0 else r * inner))
	_poly(pts, col)


func _chev(x: float, y: float, s: float, col: Color) -> void:
	_poly([Vector2(x, y - s), Vector2(x + s * 0.9, y), Vector2(x, y + s), Vector2(x - s * 0.35, y + s), Vector2(x + s * 0.5, y), Vector2(x - s * 0.35, y - s)], col)


func _note(x: float, y: float, col: Color) -> void:
	draw_set_transform(Vector2(x, y), -0.35, Vector2(1.3, 1.0))
	draw_circle(Vector2.ZERO, 14, col.darkened(0.5))
	draw_circle(Vector2.ZERO, 11, col)
	draw_set_transform(Vector2.ZERO)
	draw_line(Vector2(x + 13, y - 4), Vector2(x + 13, y - 62), col.darkened(0.5), 9)
	draw_line(Vector2(x + 13, y - 4), Vector2(x + 13, y - 62), col, 5)
	_poly([Vector2(x + 11, y - 64), Vector2(x + 38, y - 44), Vector2(x + 36, y - 34), Vector2(x + 15, y - 48)], col)


func _arrow_v(x: float, y: float, up: bool, s: float, col: Color) -> void:
	var d := -1.0 if up else 1.0
	draw_line(Vector2(x, y - d * s), Vector2(x, y + d * s * 0.2), col.darkened(0.5), s * 0.42)
	draw_line(Vector2(x, y - d * s), Vector2(x, y + d * s * 0.2), col, s * 0.26)
	_poly([Vector2(x - s * 0.55, y + d * s * 0.1), Vector2(x + s * 0.55, y + d * s * 0.1), Vector2(x, y + d * s * 0.85)], col)


func _drop(c: Vector2, r: float, col: Color) -> void:
	var pts := [c + Vector2(0, -r * 1.9)]
	for i in 13:
		var a := -0.35 + i * (PI + 0.7) / 12.0
		pts.append(c + Vector2(cos(a - PI * 0.0) * r * 1.0, sin(a) * r * 1.0).rotated(0))
	# 아래 반원 + 꼭대기
	pts = [c + Vector2(0, -r * 1.9)]
	for i in 17:
		var a := -PI * 0.15 + i * (PI * 1.3) / 16.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	pts.reverse()
	_poly(pts, col)
	draw_circle(c + Vector2(-r * 0.35, -r * 0.2), r * 0.22, Color(1, 1, 1, 0.6))


func _sword(a: float, col: Color) -> void:
	var d := Vector2.from_angle(a)
	var n := d.orthogonal()
	var tip := C + d * 52
	var base := C - d * 22
	_poly([tip, base + n * 9, base - n * 9], col)
	draw_line(base + n * 22, base - n * 22, Color(0.75, 0.55, 0.25), 9)
	draw_line(base, C - d * 46, Color(0.45, 0.3, 0.18), 9)
	draw_circle(C - d * 48, 7, Color(0.85, 0.65, 0.3))


func _eye(col: Color) -> void:
	var pts := []
	for i in 21:
		var t := i / 20.0
		pts.append(Vector2(14 + t * 100, 64 - sin(t * PI) * 32))
	for i in 21:
		var t := 1.0 - i / 20.0
		pts.append(Vector2(14 + t * 100, 64 + sin(t * PI) * 32))
	_poly(pts, Color(0.95, 0.93, 0.88))
	draw_circle(C, 22, col)
	draw_circle(C, 11, Color(0.05, 0.05, 0.08))
	draw_circle(C + Vector2(-7, -7), 5, Color(1, 1, 1, 0.8))


func _skull(col: Color) -> void:
	draw_circle(Vector2(64, 56), 38, col.darkened(0.5))
	draw_circle(Vector2(64, 56), 34, col)
	draw_rect(Rect2(44, 74, 40, 30), col)
	draw_circle(Vector2(50, 56), 10, Color(0.08, 0.05, 0.1))
	draw_circle(Vector2(78, 56), 10, Color(0.08, 0.05, 0.1))
	_poly([Vector2(64, 66), Vector2(58, 78), Vector2(70, 78)], Color(0.08, 0.05, 0.1), false)
	for x in [52, 64, 76]:
		draw_line(Vector2(x, 90), Vector2(x, 104), Color(0.08, 0.05, 0.1), 4)


func _bolt(col: Color) -> void:
	_poly([Vector2(74, 10), Vector2(34, 70), Vector2(60, 70), Vector2(48, 118), Vector2(96, 52), Vector2(68, 52), Vector2(84, 10)], col)


func _arrow_diag(o: Vector2, col: Color) -> void:
	var a := o + Vector2(-34, 34)
	var b := o + Vector2(30, -30)
	draw_line(a, b, Color(0.55, 0.4, 0.25), 7)
	_poly([b + Vector2(12, -12), b + Vector2(-14, -2), b + Vector2(2, 14)], col)
	draw_line(a, a + Vector2(-8, -12), Color(0.9, 0.9, 0.95), 6)
	draw_line(a, a + Vector2(12, 8), Color(0.9, 0.9, 0.95), 6)


func _bullet(x: float, y: float, col: Color) -> void:
	draw_rect(Rect2(x - 9, y - 10, 18, 34), col.darkened(0.2))
	draw_rect(Rect2(x - 9, y + 18, 18, 8), Color(0.6, 0.45, 0.2))
	_poly([Vector2(x - 9, y - 10), Vector2(x + 9, y - 10), Vector2(x, y - 30)], col)


func _x(col: Color, w := 12.0) -> void:
	draw_line(Vector2(24, 24), Vector2(104, 104), Color(0, 0, 0, 0.6), w + 6)
	draw_line(Vector2(104, 24), Vector2(24, 104), Color(0, 0, 0, 0.6), w + 6)
	draw_line(Vector2(24, 24), Vector2(104, 104), col, w)
	draw_line(Vector2(104, 24), Vector2(24, 104), col, w)


func _txt(s: String, col: Color, sz := 96) -> void:
	var f := ThemeDB.fallback_font
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string_outline(f, Vector2(64 - w / 2, 98), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 10, Color(0, 0, 0))
	draw_string(f, Vector2(64 - w / 2, 98), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _spiral(col: Color, w := 9.0) -> void:
	var pts := []
	for i in 60:
		var t := i / 59.0
		pts.append(C + Vector2.from_angle(t * TAU * 2.2) * (6 + t * 46))
	draw_polyline(PackedVector2Array(pts), col.darkened(0.5), w + 5, true)
	draw_polyline(PackedVector2Array(pts), col, w, true)


# ---------------------------------------------------------------- 아이콘마다
func _g_inv() -> void:
	_shield(Color(0.95, 0.75, 0.25))
	_star(Vector2(64, 60), 24, Color(1, 1, 0.9))

func _g_shield() -> void:
	_shield(Color(0.55, 0.75, 0.95))

func _g_guard() -> void:
	_shield(Color(0.3, 0.5, 0.9))
	draw_rect(Rect2(57, 38, 14, 46), Color(1, 1, 1))
	draw_rect(Rect2(41, 54, 46, 14), Color(1, 1, 1))

func _g_iron() -> void:
	_shield(Color(0.62, 0.64, 0.68))
	for p in [Vector2(40, 36), Vector2(88, 36), Vector2(64, 92), Vector2(44, 72), Vector2(84, 72)]:
		draw_circle(p, 6, Color(0.35, 0.36, 0.4))

func _g_bone() -> void:
	_shield(Color(0.88, 0.85, 0.75))
	for a in [0.7, -0.7]:
		var d := Vector2.from_angle(a) * 28
		draw_line(C - d, C + d, Color(0.55, 0.5, 0.42), 10)
		for e in [C - d, C + d]:
			draw_circle(e + d.orthogonal().normalized() * 6, 7, Color(0.55, 0.5, 0.42))
			draw_circle(e - d.orthogonal().normalized() * 6, 7, Color(0.55, 0.5, 0.42))

func _g_arcsh() -> void:
	_shield(Color(0.6, 0.4, 0.95))
	_star(Vector2(64, 60), 22, Color(0.85, 0.95, 1), 4, 0.35)

func _g_haste() -> void:
	_chev(44, 64, 34, Color(1, 0.85, 0.3))
	_chev(78, 64, 34, Color(1, 0.85, 0.3))

func _g_swift() -> void:
	for y in [44, 64, 84]:
		draw_line(Vector2(12, y), Vector2(46, y), Color(0.6, 0.95, 1, 0.7), 6)
	_chev(70, 64, 36, Color(0.45, 0.9, 1))

func _g_wms() -> void:
	_chev(36, 64, 30, Color(0.7, 0.8, 1, 0.35))
	_chev(58, 64, 30, Color(0.7, 0.8, 1, 0.65))
	_chev(82, 64, 30, Color(0.8, 0.9, 1))

func _g_ghost() -> void:
	var pts := []
	for i in 13:
		var a := PI + i * PI / 12.0
		pts.append(Vector2(64, 54) + Vector2.from_angle(a) * 34)
	pts.append(Vector2(98, 108))
	for i in 5:
		pts.append(Vector2(98 - (i + 0.5) * 14, 100 if i % 2 == 0 else 110))
	pts.append(Vector2(30, 108))
	_poly(pts, Color(0.85, 0.95, 1))
	draw_circle(Vector2(52, 56), 6, Color(0.1, 0.1, 0.2))
	draw_circle(Vector2(76, 56), 6, Color(0.1, 0.1, 0.2))

func _g_vigor() -> void:
	_note(44, 96, Color(0.5, 1, 0.55))
	_arrow_v(96, 64, true, 34, Color(0.6, 1, 0.6))

func _g_res() -> void:
	for r in [44, 56]:
		draw_arc(C, r, 0, TAU, 40, Color(0.4, 0.95, 0.9, 0.5), 4)
	_note(54, 92, Color(0.45, 0.95, 0.9))

func _g_slowsong() -> void:
	_note(44, 96, Color(0.8, 0.6, 1))
	_arrow_v(96, 64, false, 34, Color(0.75, 0.55, 1))

func _g_dance() -> void:
	_sword(-PI * 0.25, Color(0.92, 0.92, 0.98))
	_sword(-PI * 0.75, Color(0.92, 0.92, 0.98))

func _g_clar() -> void:
	_drop(Vector2(64, 76), 30, Color(0.35, 0.6, 1))
	_star(Vector2(96, 30), 14, Color(0.9, 0.95, 1), 4, 0.35)

func _g_overflow() -> void:
	for i in 12:
		var d := Vector2.from_angle(i * TAU / 12.0)
		draw_line(C + d * 22, C + d * 56, Color(0.55, 0.5, 1), 6)
	draw_circle(C, 24, Color(0.65, 0.6, 1))
	draw_circle(C, 13, Color(0.95, 0.95, 1))

func _g_thirst() -> void:
	_drop(Vector2(64, 74), 32, Color(0.85, 0.12, 0.15))

func _g_frenzy() -> void:
	_poly([Vector2(64, 10), Vector2(86, 48), Vector2(80, 30), Vector2(104, 70), Vector2(92, 112), Vector2(36, 112), Vector2(24, 72), Vector2(44, 40), Vector2(44, 62)], Color(1, 0.45, 0.15))
	_poly([Vector2(64, 50), Vector2(80, 82), Vector2(74, 108), Vector2(54, 108), Vector2(48, 84)], Color(1, 0.85, 0.3), false)

func _g_br_as() -> void:
	_bolt(Color(1, 0.4, 0.25))

func _g_axe() -> void:
	draw_line(Vector2(36, 112), Vector2(78, 28), Color(0.5, 0.33, 0.18), 11)
	_poly([Vector2(70, 24), Vector2(108, 30), Vector2(112, 70), Vector2(92, 66), Vector2(80, 46)], Color(0.78, 0.8, 0.85))

func _g_gale() -> void:
	for i in 3:
		var y := 36.0 + i * 26.0
		var pts := []
		for k in 20:
			var t := k / 19.0
			pts.append(Vector2(16 + t * 84, y + sin(t * PI * 1.5) * 8))
		draw_polyline(PackedVector2Array(pts), Color(0.75, 1, 0.85), 7, true)
	draw_arc(Vector2(100, 46), 12, PI * 1.2, PI * 2.6, 12, Color(0.75, 1, 0.85), 7)

func _g_crit_next() -> void:
	_star(C, 54, Color(1, 0.75, 0.2), 8, 0.55)
	_txt("!", Color(0.7, 0.1, 0.05), 80)

func _g_extra_shot() -> void:
	_arrow_diag(Vector2(54, 74), Color(0.85, 0.88, 0.95))
	_arrow_diag(Vector2(78, 50), Color(1, 0.85, 0.4))

func _g_volley() -> void:
	for o in [Vector2(40, 82), Vector2(64, 64), Vector2(88, 46)]:
		_arrow_diag(o + Vector2(-4, 4), Color(0.9, 0.92, 1))

func _g_focus() -> void:
	draw_arc(C, 40, 0, TAU, 48, Color(1, 0.35, 0.3), 8)
	draw_arc(C, 18, 0, TAU, 32, Color(1, 0.35, 0.3), 6)
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		draw_line(C + d * 28, C + d * 58, Color(1, 0.9, 0.85), 7)
	draw_circle(C, 5, Color(1, 0.9, 0.85))

func _g_rainas() -> void:
	for x in [36, 64, 92]:
		_arrow_v(x, 54 + (x % 3) * 6, false, 30, Color(1, 0.88, 0.55))

func _g_barrage() -> void:
	for x in [40, 64, 88]:
		_bullet(x, 66 - (6 if x == 64 else 0), Color(0.95, 0.78, 0.35))

func _g_bomb() -> void:
	draw_circle(Vector2(58, 72), 36, Color(0.1, 0.1, 0.12))
	draw_circle(Vector2(58, 72), 32, Color(0.25, 0.25, 0.3))
	draw_circle(Vector2(46, 60), 8, Color(0.6, 0.6, 0.68))
	draw_rect(Rect2(76, 30, 16, 16), Color(0.4, 0.4, 0.45))
	draw_arc(Vector2(100, 30), 14, PI, PI * 1.6, 8, Color(0.75, 0.6, 0.4), 4)
	_star(Vector2(104, 16), 12, Color(1, 0.7, 0.2), 6, 0.4)

func _g_charged() -> void:
	draw_circle(C, 50, Color(0.3, 0.6, 1, 0.3))
	_bolt(Color(0.55, 0.85, 1))

func _g_cmd() -> void:
	draw_line(Vector2(36, 116), Vector2(36, 14), Color(0.55, 0.4, 0.25), 8)
	_poly([Vector2(40, 16), Vector2(108, 30), Vector2(88, 48), Vector2(108, 66), Vector2(40, 66)], Color(0.6, 0.35, 0.85))
	draw_circle(Vector2(66, 41), 10, Color(0.9, 0.88, 0.8))

func _g_whirl() -> void:
	_spiral(Color(1, 0.45, 0.35))

func _g_cloak() -> void:
	_poly([Vector2(64, 12), Vector2(104, 64), Vector2(100, 116), Vector2(28, 116), Vector2(24, 64)], Color(0.3, 0.27, 0.4))
	draw_circle(Vector2(64, 70), 26, Color(0.05, 0.04, 0.08))
	draw_circle(Vector2(54, 70), 5, Color(0.7, 0.95, 1))
	draw_circle(Vector2(74, 70), 5, Color(0.7, 0.95, 1))

func _g_stun() -> void:
	draw_arc(Vector2(64, 70), 40, 0, TAU, 40, Color(1, 0.9, 0.4, 0.4), 4)
	for i in 3:
		_star(Vector2(64, 70) + Vector2.from_angle(-PI / 2 + i * TAU / 3) * 40, 17, Color(1, 0.9, 0.3))

func _g_root() -> void:
	for i in 3:
		var c := Vector2(34 + i * 30, 64 + (i % 2) * 6 - 3)
		draw_arc(c, 18, 0, TAU, 24, Color(0.25, 0.25, 0.25), 13)
		draw_arc(c, 18, 0, TAU, 24, Color(0.6, 0.75, 0.45), 8)

func _g_silence() -> void:
	_poly([Vector2(16, 24), Vector2(112, 24), Vector2(112, 86), Vector2(56, 86), Vector2(34, 108), Vector2(38, 86), Vector2(16, 86)], Color(0.9, 0.88, 0.85))
	for x in [42, 64, 86]:
		draw_circle(Vector2(x, 55), 7, Color(0.4, 0.38, 0.42))
	_x(Color(0.95, 0.25, 0.2), 10)

func _g_confuse() -> void:
	_spiral(Color(0.7, 0.45, 0.95), 6)
	_txt("?", Color(1, 0.9, 1), 86)

func _g_blind() -> void:
	_eye(Color(0.45, 0.6, 0.9))
	draw_line(Vector2(18, 108), Vector2(110, 20), Color(0, 0, 0, 0.6), 16)
	draw_line(Vector2(18, 108), Vector2(110, 20), Color(0.95, 0.25, 0.2), 10)

func _g_curse() -> void:
	_skull(Color(0.75, 0.55, 0.95))

func _g_chill() -> void:
	for i in 3:
		var d := Vector2.from_angle(i * PI / 3.0 + PI / 2)
		draw_line(C - d * 52, C + d * 52, Color(0.2, 0.35, 0.5), 13)
		draw_line(C - d * 52, C + d * 52, Color(0.7, 0.92, 1), 8)
		for s in [-1, 1]:
			var b: Vector2 = C + d * 30 * s
			draw_line(b, b + (d * s * 14).rotated(0.8), Color(0.7, 0.92, 1), 6)
			draw_line(b, b + (d * s * 14).rotated(-0.8), Color(0.7, 0.92, 1), 6)

func _g_hazslow() -> void:
	for i in 8:
		draw_line(C, C + Vector2.from_angle(i * TAU / 8) * 58, Color(0.82, 0.82, 0.82, 0.85), 4)
	for r in [16, 32, 48]:
		var pts := []
		for i in 9:
			pts.append(C + Vector2.from_angle(i * TAU / 8) * r)
		draw_polyline(PackedVector2Array(pts), Color(0.82, 0.82, 0.82, 0.85), 4)
	_arrow_v(96, 86, false, 22, Color(0.5, 0.75, 1))
