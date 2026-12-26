extends RefCounted
# 스킬 칸 재사용 대기시간 효과 (PC 아래 바와 휴대폰 단추가 함께 써요)
#  · 시계 방향으로 걷히는 그늘 (리그 오브 레전드 방식)
#  · 줄어들면: 그늘이 빠르게 밀려나고, 줄어든 만큼 금빛으로 번쩍 + "-0.5초"
#  · 초기화되면: 하얗게 번쩍이고 테두리가 퍼져요
#  · 한 번 더 쓸 수 있으면: 테두리가 남은 시간만큼 줄어드는 금빛 테두리 + "한 번 더"
# 대기시간을 줄이는 곳이 여러 군데라, 줄이는 쪽이 아니라 여기서 "저절로 흐른 것보다 많이 줄었는지"를 보고 알아내요

const N := 4
const CUT_T := 0.5
const RST_T := 0.55
const NAT_T := 0.22
const TXT_T := 0.9
const GOLD := Color(1.0, 0.82, 0.36)

var last := [0.0, 0.0, 0.0, 0.0]      # 바로 앞 장면의 남은 시간
var full := [1.0, 1.0, 1.0, 1.0]      # 이번에 처음 걸린 시간 (그늘의 전체 크기)
var cut_t := [0.0, 0.0, 0.0, 0.0]
var txt_t := [0.0, 0.0, 0.0, 0.0]     # "-0.5초" 글씨가 떠 있는 시간
var cut_v := [0.0, 0.0, 0.0, 0.0]     # 줄어든 양 (잇따라 줄면 더해서 보여 줘요)
var cut_from := [0.0, 0.0, 0.0, 0.0]
var rst_t := [0.0, 0.0, 0.0, 0.0]
var nat_t := [0.0, 0.0, 0.0, 0.0]
var re_t := 0.0                       # 섬광 찌르기를 한 번 더 쓸 수 있는 남은 시간
var re_max := 3.0
var re_age := 0.0
var clock := 0.0


func tick(p: Node, dt: float) -> void:
	clock += dt
	var sk = p.skills
	for i in N:
		cut_t[i] = maxf(0.0, cut_t[i] - dt)
		txt_t[i] = maxf(0.0, txt_t[i] - dt)
		rst_t[i] = maxf(0.0, rst_t[i] - dt)
		nat_t[i] = maxf(0.0, nat_t[i] - dt)
		var v: float = p.cd[i]
		if sk and sk.cd_frozen(i):   # 지옥불 정령이 살아 있는 동안은 멈춰 있어요
			last[i] = 0.0
			continue
		var drop: float = last[i] - v
		if drop < -0.02:   # 새로 걸림
			full[i] = maxf(v, 0.1)
			cut_t[i] = 0.0
			rst_t[i] = 0.0
		elif drop > dt + 0.06 and not Practice.nocd:   # 저절로 흐른 것보다 많이 줄었어요
			if v <= 0.0:
				rst_t[i] = RST_T
				cut_t[i] = 0.0
			else:
				cut_from[i] = shown(i, last[i])
				cut_v[i] = drop - minf(dt, 0.05) + (cut_v[i] if txt_t[i] > TXT_T * 0.45 else 0.0)
				txt_t[i] = TXT_T
				cut_t[i] = CUT_T
		elif v <= 0.0 and last[i] > 0.0:
			nat_t[i] = NAT_T
		last[i] = v
	var r: float = sk.thrust_re if sk else 0.0
	if r > re_t + 0.05:
		re_max = r
		re_age = 0.0
	re_age += dt
	re_t = r


## 화면에 보여 줄 남은 시간: 줄어든 뒤 잠깐은 옛 값에서 새 값으로 미끄러져요
func shown(i: int, v: float) -> float:
	if cut_t[i] <= 0.0:
		return v
	var k := clampf((cut_t[i] - CUT_T * 0.4) / (CUT_T * 0.6), 0.0, 1.0)
	return lerpf(v, maxf(v, cut_from[i]), k * k)


func frac(i: int, v: float) -> float:
	return clampf(shown(i, v) / full[i], 0.0, 1.0)


func cut_frac(i: int) -> float:
	return clampf(cut_from[i] / full[i], 0.0, 1.0)


func cut_text(i: int) -> String:
	var s := "%.1f" % cut_v[i]
	return "-%s초" % (s.trim_suffix(".0"))


# ------------------------------------------------------------------ 네모 칸 (PC)
## 네모 안의 부채꼴: 12시에서 시계 방향으로 a0~a1 (0~1)
static func pie(r: Rect2, a0: float, a1: float) -> PackedVector2Array:
	var c := r.get_center()
	var out := PackedVector2Array([c])
	var ks := [a0]
	for q in [0.125, 0.375, 0.625, 0.875]:   # 모서리
		if q > a0 and q < a1:
			ks.append(q)
	ks.append(a1)
	for k: float in ks:
		var d := Vector2.from_angle(k * TAU - PI / 2.0)
		out.append(c + d * minf(r.size.x / 2.0 / maxf(absf(d.x), 0.0001), r.size.y / 2.0 / maxf(absf(d.y), 0.0001)))
	return out


static func _pie(cv: CanvasItem, r: Rect2, a0: float, a1: float, col: Color) -> void:
	if a1 - a0 > 0.004:
		cv.draw_colored_polygon(pie(r, a0, a1), col)


## 재사용 대기 그늘 (칸 그림 위, 글씨 아래)
func draw_shade(cv: CanvasItem, r: Rect2, i: int, v: float) -> void:
	var f := frac(i, v)
	if v > 0.0:
		_pie(cv, r, 1.0 - f, 1.0, Color(0, 0, 0, 0.66))
		if f < 0.995:   # 걷히는 가장자리
			var e := pie(r, 1.0 - f, 1.0)[1]
			cv.draw_line(r.get_center(), e, Color(1, 0.95, 0.8, 0.45), 1.0)
	if cut_t[i] > 0.0:
		_pie(cv, r, 1.0 - cut_frac(i), 1.0 - f, Color(GOLD, 0.75 * cut_t[i] / CUT_T))


## 번쩍임과 테두리 (칸 테두리를 그린 다음)
func draw_over(cv: CanvasItem, r: Rect2, i: int) -> void:
	if cut_t[i] > 0.0:
		cv.draw_rect(r, Color(GOLD, cut_t[i] / CUT_T), false, 2.0)
	if nat_t[i] > 0.0:
		var k: float = nat_t[i] / NAT_T
		cv.draw_rect(r, Color(1, 1, 1, 0.28 * k))
		cv.draw_rect(r, Color(1, 0.97, 0.85, k), false, 2.0)
	if rst_t[i] > 0.0:
		var k: float = rst_t[i] / RST_T
		var o := 1.0 - k
		cv.draw_rect(r, Color(1, 1, 1, 0.75 * maxf(0.0, k * 2.0 - 1.0)))
		cv.draw_rect(r.grow(2.0 + 12.0 * sqrt(o)), Color(GOLD, k), false, 1.0 + 2.5 * k)
		cv.draw_rect(r, Color(1, 0.95, 0.7, k), false, 2.0)
	if i == 0 and re_t > 0.0:
		_recast_box(cv, r)


## 한 번 더: 남은 시간만큼 줄어드는 테두리 (위 가운데에서 시계 방향)
func _recast_box(cv: CanvasItem, r: Rect2) -> void:
	var late := re_t < 0.9
	var col := GOLD.lerp(Color(1, 0.42, 0.2), 0.75) if late else GOLD
	var pulse := 0.5 + 0.5 * sin(clock * (16.0 if late else 7.0))
	var g := r.grow(2.5)
	for n in 3:   # 바깥으로 번지는 빛
		cv.draw_rect(g.grow(1.5 + n * 2.0), Color(col, (0.34 - n * 0.1) * (0.45 + 0.55 * pulse)), false, 2.0)
	cv.draw_rect(g, Color(0.08, 0.06, 0.03, 0.9), false, 4.0)
	var f := clampf(re_t / re_max, 0.0, 1.0)
	var pts := edge(g, 1.0 - f, 1.0)
	if pts.size() >= 2:
		cv.draw_polyline(pts, col, 3.0)
		cv.draw_rect(Rect2(pts[0] - Vector2(2.5, 2.5), Vector2(5, 5)), Color(1, 1, 0.9))   # 줄어드는 끝의 불똥
	var pop := clampf(1.0 - re_age / 0.25, 0.0, 1.0)
	if pop > 0.0:
		cv.draw_rect(r, Color(1, 0.95, 0.75, 0.6 * pop))


## 네모 둘레의 점들: 위 가운데(0)에서 시계 방향으로 한 바퀴(1)
static func edge(r: Rect2, a0: float, a1: float) -> PackedVector2Array:
	var w := r.size.x
	var h := r.size.y
	var per := 2.0 * (w + h)
	var at := func(k: float) -> Vector2:
		var d := k * per
		if d < w / 2.0: return r.position + Vector2(w / 2.0 + d, 0)
		d -= w / 2.0
		if d < h: return r.position + Vector2(w, d)
		d -= h
		if d < w: return r.position + Vector2(w - d, h)
		d -= w
		if d < h: return r.position + Vector2(0, h - d)
		return r.position + Vector2(minf(d - h, w / 2.0), 0)
	var out := PackedVector2Array([at.call(a0)])
	for q: float in [w / 2.0, w / 2.0 + h, w * 1.5 + h, w * 1.5 + 2.0 * h]:
		if q / per > a0 and q / per < a1:
			out.append(at.call(q / per))
	out.append(at.call(a1))
	return out


# ------------------------------------------------------------------ 동그란 단추 (휴대폰)
func draw_round(cv: CanvasItem, c: Vector2, r: float, i: int) -> void:
	if cut_t[i] > 0.0:
		var f := frac(i, last[i])
		var a0 := -PI / 2.0 + TAU * f
		var a1 := -PI / 2.0 + TAU * cut_frac(i)
		if a1 - a0 > 0.02:
			cv.draw_arc(c, r - 3, a0, a1, 24, Color(1, 0.97, 0.8, cut_t[i] / CUT_T), 7.0, true)
	if nat_t[i] > 0.0:
		cv.draw_circle(c, r, Color(1, 1, 1, 0.28 * nat_t[i] / NAT_T))
	if rst_t[i] > 0.0:
		var k: float = rst_t[i] / RST_T
		cv.draw_circle(c, r, Color(1, 1, 1, 0.75 * maxf(0.0, k * 2.0 - 1.0)))
		cv.draw_arc(c, r + 3.0 + 14.0 * sqrt(1.0 - k), 0, TAU, 40, Color(GOLD, k), 1.0 + 3.0 * k, true)
	if i == 0 and re_t > 0.0:
		var late := re_t < 0.9
		var col := GOLD.lerp(Color(1, 0.42, 0.2), 0.75) if late else GOLD
		var pulse := 0.5 + 0.5 * sin(clock * (16.0 if late else 7.0))
		cv.draw_arc(c, r + 8.0, 0, TAU, 40, Color(col, 0.12 + 0.22 * pulse), 7.0, true)
		cv.draw_arc(c, r + 3.0, 0, TAU, 40, Color(0.08, 0.06, 0.03, 0.9), 6.0, true)
		cv.draw_arc(c, r + 3.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(re_t / re_max, 0.0, 1.0), 40, col, 4.0, true)
