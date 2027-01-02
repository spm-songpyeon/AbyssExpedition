extends RefCounted
## 막마다 다른 언덕 모양 (field.gd _mask_terraces 가 불러요)
## 부드러운 언덕 (1막 바위 언덕 · 4막 모래 능선): 어디로든 걸어 오르는 비탈. 길을 막지 않고, 높이 때문에 공격이 안 닿는 일도 없어요
##   높이와 빛을 16px 칸(hs · hl)에 계산해 두고 셰이더가 부드럽게 이어서 그려요. 평평한 꼭대기만 단(ters)으로 적어 둬요 (짚라인 · 몹 자리)
## 화면에서 위로 솟은 만큼 꼭대기가 위로 밀려 보여요: 앞(남쪽) 비탈은 길고, 뒤(북쪽) 비탈은 짧아요

const Height = preload("res://scripts/height.gd")
const C := 16.0             # 한 칸 (게임 px)

var f: Field
var w := 0
var h := 0
var z := PackedFloat32Array()    # 높이 px
var top := PackedInt32Array()    # 꼭대기 번호 + 1
var tops: Array = []             # {room, z, id}
var ns := FastNoiseLite.new()


func _init(field: Field) -> void:
	f = field
	w = f.cw / 2
	h = f.ch / 2
	z.resize(w * h)
	top.resize(w * h)
	ns.seed = f._sd % 100000
	ns.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ns.fractal_octaves = 2


static func ss(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## 방 둘레 네모 (칸)
func _box(c: Vector2, rx: float, ry: float) -> Rect2i:
	var a := Vector2i(int((c.x - rx - f.x0) / C), int((c.y - ry - f.y0) / C)).clamp(Vector2i(1, 1), Vector2i(w - 2, h - 2))
	var b := Vector2i(int((c.x + rx - f.x0) / C) + 1, int((c.y + ry - f.y0) / C) + 1).clamp(Vector2i(1, 1), Vector2i(w - 2, h - 2))
	return Rect2i(a, b - a)


## 벽에서 떨어진 거리 (px, 네모 안에서만)
func _wall_dist(b: Rect2i) -> PackedFloat32Array:
	var W := b.size.x
	var H := b.size.y
	var o := PackedFloat32Array()
	o.resize(W * H)
	var a := f.a
	var cw := f.cw
	var hk := f.hk             # 4막: 층진 바위 언덕이 선 자리에는 모래 능선이 못 올라가요
	var flat := hk.is_empty() or f.soft
	for y in H:
		var k := (b.position.y + y) * 2 * cw + b.position.x * 2
		for x in W:
			o[y * W + x] = 999.0 if a[k] == 1 and a[k + cw + 1] == 1 and (flat or (hk[k] == 0 and hk[k + cw + 1] == 0)) else 0.0
			k += 2
	for y in H:
		for x in W:
			var k := y * W + x
			var v := o[k]
			if v <= 0.0:
				continue
			if x > 0: v = minf(v, o[k - 1] + 16.0)
			if y > 0:
				v = minf(v, o[k - W] + 16.0)
				if x > 0: v = minf(v, o[k - W - 1] + 22.6)
				if x < W - 1: v = minf(v, o[k - W + 1] + 22.6)
			o[k] = v
	for y in range(H - 1, -1, -1):
		for x in range(W - 1, -1, -1):
			var k := y * W + x
			var v := o[k]
			if v <= 0.0:
				continue
			if x < W - 1: v = minf(v, o[k + 1] + 16.0)
			if y < H - 1:
				v = minf(v, o[k + W] + 16.0)
				if x < W - 1: v = minf(v, o[k + W + 1] + 22.6)
				if x > 0: v = minf(v, o[k + W - 1] + 22.6)
			o[k] = v
	return o


## 둥근 언덕 하나. q = 밑에서 꼭대기까지 좁아지는 정도 (1 = 뾰족)
func _mound(b: Rect2i, wd: PackedFloat32Array, c: Vector2, rx: float, ry: float, Z: float, q: float, room: int, wob: Vector2) -> void:
	var id := tops.size() + 1
	var W := b.size.x
	var ws := Z / ry
	var A := q * q - ws * ws          # > 0 이어야 뒤쪽이 안 접혀요
	var r := _box(c, rx * 1.2, ry * 1.2 + Z).intersection(b)
	var n := 0
	for y in range(r.position.y, r.end.y):
		var py := f.y0 + (y + 0.5) * C - c.y
		for x in range(r.position.x, r.end.x):
			var d := wd[(y - b.position.y) * W + x - b.position.x]
			if d <= 0.0:
				continue
			var u := (f.x0 + (x + 0.5) * C - c.x) / rx
			var v := py / ry
			var l := u * u + v * v
			if l > 0.0001:   # 둥글지만 찌그러진 테두리
				var s := 1.0 / sqrt(l)
				var cs := u * s
				var sn := v * s
				var k := 1.0 + wob.x * cs * (4.0 * cs * cs - 3.0) + wob.y * sn * (4.0 * sn * sn - 3.0) + (wob.x + wob.y) * 0.6 * cs * sn
				u /= k
				v /= k
			var cc := 1.0 - u * u - v * v
			var t := 1.0
			if cc <= 0.0:
				if v >= 0.0 or true:
					continue
			var B := v * ws + q
			var D := B * B - A * cc
			t = cc / (B + sqrt(D)) if D > 0.0 and B > 0.0 else 1.0
			t = minf(t / 0.92, 1.0)
			var g := t * t * (3.0 - 2.0 * t) * ss(0.0, 76.0, d)
			var k2 := y * w + x
			z[k2] += Z * g
			if t >= 1.0 and d >= 76.0:
				top[k2] = id
				n += 1
	tops.append({"room": room, "z": Z, "n": n})


## 1막 거미굴: 방마다 크게 부푼 바위 언덕 하나 (위에 한 겹 더 얹히기도) + 작은 둔덕 두셋
func cave() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = f._sd * 13 + 911
	for ri in f.rooms.size():
		var rm: Dictionary = f.rooms[ri]
		if rm.get("safe", false) or rm.get("boss", false) or rm.get("midb", false) or rm.get("shop", false):
			continue
		await f._rest()
		var c := Vector2(rm.cx, rm.cy)
		var b := _box(c, float(rm.R) * 1.25, float(rm.R) * 1.25)
		var wd := _wall_dist(b)
		await f._rest()
		var used: Array = []
		for k in 3 + rng.randi_range(0, 1):
			var best := Vector2.INF
			var bd := 0.0
			for i in 14:   # 넓게 트인 자리를 골라요
				var p := c + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * float(rm.R) * (0.45 if k == 0 else 0.95)
				var x := int((p.x - f.x0) / C) - b.position.x
				var y := int((p.y - f.y0) / C) - b.position.y
				if x < 0 or y < 0 or x >= b.size.x or y >= b.size.y:
					continue
				var d := wd[y * b.size.x + x]
				if used.any(func(q): return q[0].distance_to(p) < q[1] + (70.0 if k == 0 else 110.0)):
					continue
				if d > bd:
					bd = d
					best = p
			if best == Vector2.INF or bd < (90.0 if k == 0 else 64.0):
				continue
			var wob := Vector2(rng.randf_range(-0.09, 0.09), rng.randf_range(-0.09, 0.09))
			if k == 0:
				var rx := clampf(bd * 1.6, 180.0, 330.0) * rng.randf_range(0.92, 1.08)
				var ry := rx * rng.randf_range(0.7, 0.82)
				var Z := clampf(rx * 0.36, 66.0, 120.0)
				_mound(b, wd, best, rx, ry, Z, 0.6, ri, wob)
				if rx > 240.0:   # 꼭대기에 한 겹 더
					var o := best + Vector2(rng.randf_range(-0.12, 0.12) * rx, -Z * 0.75 + rng.randf_range(-0.05, 0.06) * ry)
					_mound(b, wd, o, rx * 0.36, ry * 0.36, Z * 0.36, 0.62, ri, wob * -1.0)
				used.append([best, rx])
			else:
				var rx := clampf(bd * 1.5, 90.0, 180.0)
				_mound(b, wd, best, rx, rx * 0.74, rx * 0.32, 0.64, ri, wob)
				used.append([best, rx])
		await f._rest()
		_light(b)
	await _finish()


## 4막 황혼 사구: 방과 통로를 가로질러 길게 휘는 모래 능선. 위쪽·왼쪽은 완만하고, 아래쪽·오른쪽은 가파르게 떨어져요
func desert() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = f._sd * 13 + 911
	for t in f.ters:
		f.rooms[t.room]["rock"] = true      # 바위 언덕이 선 방
	var ok := func(r): return not r.get("safe", false) and not r.get("boss", false) and not r.get("midb", false) and not r.get("shop", false) and not r.has("rock")
	var pairs: Array = []
	for i in f.rooms.size():
		for j in range(i + 1, f.rooms.size()):
			var a: Dictionary = f.rooms[i]
			var b: Dictionary = f.rooms[j]
			var dx := absf(float(a.cx) - float(b.cx))
			var dy := absf(float(a.cy) - float(b.cy))
			if (dx < 10.0) != (dy < 10.0) and dx + dy < 1900.0 and ok.call(a) and ok.call(b):
				pairs.append([i, j, dy < 10.0])
	for i in range(pairs.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = pairs[i]
		pairs[i] = pairs[j]
		pairs[j] = t
	var had := {}
	var n := 0
	for q in pairs:   # 이웃한 두 방을 잇는 긴 능선
		if n >= 6 or (had.has(q[0]) and had.has(q[1])):
			continue
		n += 1
		had[q[0]] = true
		had[q[1]] = true
		var a: Dictionary = f.rooms[q[0]]
		var b: Dictionary = f.rooms[q[1]]
		var ca := Vector2(a.cx, a.cy)
		var cb := Vector2(b.cx, b.cy)
		await _ridge(minf(ca.x, cb.x) if q[2] else minf(ca.y, cb.y), maxf(ca.x, cb.x) if q[2] else maxf(ca.y, cb.y), ca.y if q[2] else ca.x, q[2], rng, q[0] if rng.randf() < 0.5 else q[1], 380.0)
	for i in f.rooms.size():   # 남은 방에는 방 안을 가로지르는 짧은 능선
		var rm: Dictionary = f.rooms[i]
		if ok.call(rm):
			var hor := rng.randf() < 0.65
			var c := Vector2(rm.cx, rm.cy)
			var o := (300.0 if rng.randf() < 0.5 else -300.0) if had.has(i) else 0.0   # 큰 능선이 지나는 방에는 비켜서 하나 더
			await _ridge((c.x if hor else c.y) - 160.0, (c.x if hor else c.y) + 160.0, (c.y if hor else c.x) + o, hor, rng, i, 260.0)
	await _finish()


## 능선 하나: s0~s1 (가로면 x, 세로면 y) 를 따라가는 구불구불한 줄. end = 양 끝이 낮아지는 길이
func _ridge(s0: float, s1: float, mid: float, hor: bool, rng: RandomNumberGenerator, room: int, end: float) -> void:
	await f._rest()
	s0 -= end * 0.8
	s1 += end * 0.8
	var Z := rng.randf_range(84.0, 118.0) if end > 300.0 else rng.randf_range(58.0, 84.0)
	var a1 := rng.randf_range(60.0, 105.0) * (1.0 if end > 300.0 else 0.6)
	var a2 := rng.randf_range(18.0, 40.0)
	var p1 := rng.randf() * TAU
	var p2 := rng.randf() * TAU
	var k1 := TAU / rng.randf_range(820.0, 1150.0)
	var k2 := TAU / rng.randf_range(330.0, 460.0)
	var up := Z * 2.5       # 완만한 쪽 폭
	var dn := Z * 1.25 + (44.0 if hor else 16.0)   # 가파른 쪽 폭
	var half := a1 + a2 + maxf(up, dn) + 20.0
	var c := Vector2((s0 + s1) / 2.0, mid) if hor else Vector2(mid, (s0 + s1) / 2.0)
	var b := _box(c, (s1 - s0) / 2.0 if hor else half, half if hor else (s1 - s0) / 2.0)
	var wd := _wall_dist(b)
	await f._rest()
	var id := tops.size() + 1
	var n := 0
	var hot := rng.randf_range(0.35, 0.65) * (s1 - s0) + s0    # 가장 높은 곳: 짚라인과 몹 자리
	for y in b.size.y:
		var gy := f.y0 + (b.position.y + y + 0.5) * C
		for x in b.size.x:
			var d := wd[y * b.size.x + x]
			if d <= 0.0:
				continue
			var gx := f.x0 + (b.position.x + x + 0.5) * C
			var s := gx if hor else gy
			var line := mid + a1 * sin(s * k1 + p1) + a2 * sin(s * k2 + p2)
			var e := (gy if hor else gx) - line      # < 0 완만한 쪽 · > 0 가파른 쪽
			var t := -e / up if e < 0.0 else e / dn
			if t >= 1.0:
				continue
			var tall := sqrt(ss(s0, s0 + end, s) * (1.0 - ss(s1 - end, s1, s))) * (0.86 + 0.14 * sin(s * k2 * 0.7 + p1)) * ss(0.0, 110.0, d)
			var v := Z * tall * (pow(1.0 - t, 1.7) if e < 0.0 else pow(1.0 - t, 1.45))
			var k := (b.position.y + y) * w + b.position.x + x
			if v > z[k]:
				z[k] = v
				if e < 6.0 and e > -72.0 and absf(s - hot) < 210.0 and tall > 0.7:
					top[k] = id
					n += 1
	tops.append({"room": room, "z": Z, "n": n})
	await f._rest()
	_light(b)


# ------------------------------------------------------------------ 깎아지른 언덕 (2막 건물 터 · 3막 마름모 · 5막 둥근 얼음 단)
const T := 6     # 48px 칸 = 마스크 6칸

var ph := 0.0    # "blob" 이 찌그러진 방향

## 모양 안쪽인지 (u, v = 가운데에서 반지름의 몇 배)
func _in(kind: String, u: float, v: float) -> bool:
	match kind:
		"dia":
			return absf(u) + absf(v) <= 1.0
		"ang":     # 깎아지른 빙하: 모난 여섯 모
			return absf(v) <= 0.92 and absf(u + v * 0.12) + absf(v) * 0.5 <= 1.0
		"blob":    # 층진 바위: 물결치는 둥근 모양
			var an := atan2(v, u)
			return u * u + v * v <= pow(0.86 + 0.09 * sin(an * 3.0 + ph) + 0.05 * sin(an * 5.0 + ph * 2.3), 2.0)
	return u * u + v * v <= 1.0


## 모양 안쪽 칸들. kind "dia" 마름모 · "round" 둥근 단 · "ang" 모난 빙하 · "blob" 층진 바위. c = 가운데(칸), r = 반지름(칸), ys = 앞을 반듯하게 자른 줄 (계단 자리)
## 돌려주는 것: [꽉 찬 48px 칸들, 비스듬한 테두리의 8px 칸들]
func _shape(kind: String, c: Vector2, r: Vector2, ys: int) -> Array:
	var full := {}
	var extra := {}
	for ty in range(floori(c.y - r.y), ys):
		for tx in range(floori(c.x - r.x), ceili(c.x + r.x)):
			var cells: Array = []
			for j in T:
				for i in T:
					if _in(kind, (tx + (i + 0.5) / T - c.x) / r.x, (ty + (j + 0.5) / T - c.y) / r.y):
						cells.append(Vector2i(tx * T + i, ty * T + j))
			if cells.size() == T * T:
				full[Vector2i(tx, ty)] = true
			else:
				for q in cells:
					extra[q] = true
	return [full, extra]


## 앞줄을 자를 자리: 가장 아래이면서 폭이 need 칸 넘게 남는 줄
func _cut_row(kind: String, c: Vector2, r: Vector2, need: float) -> int:
	for ys in range(floori(c.y + r.y), ceili(c.y), -1):
		var dy := (ys - c.y) / r.y
		var hw := 0.0
		while hw < 1.0 and _in(kind, hw, dy) and _in(kind, -hw, dy):
			hw += 0.02
		hw *= r.x
		if hw * 2.0 >= need:
			return ys
	return ceili(c.y) + 1


## 단 하나 세우기 (lv 층). 두 층이 넘으면 반쯤은 위에 작은 단을 하나 더 얹어요. 길이 끊기면 되돌리고 다른 자리로
func put(kind: String, rs: Array, lv: int, big: int, rng: RandomNumberGenerator, hills: Array) -> bool:
	for attempt in (big + 1) * 2:
		var sz := big - attempt / 2
		var r := Vector2([4.5, 5.5, 7.0][sz] + rng.randi_range(0, 1), [3.0, 3.5, 4.5][sz] + rng.randi_range(0, 1) * 0.5)
		if kind == "round" or kind == "ang":
			r *= Vector2(0.86, 0.94)
		elif kind == "blob":
			r *= Vector2(1.0, 1.08)
		ph = rng.randf() * TAU
		var dz0 := lv
		if lv >= 2 and sz > 0 and rng.randf() < 0.65:
			dz0 = lv - 1
		var sw := 3 if sz > 0 else 2
		var W := ceili(r.x * 2.0)
		var H := ceili(r.y * 2.0)
		var spots: Array = []
		for ri in rs.size():
			var m: Dictionary = rs[ri]
			if m.has("used") or m.sum[-1] < (W + 4) * (H + dz0 + 4):
				continue
			var sum: PackedInt32Array = m.sum      # f._all_free 와 같은 셈을 줄 단위로 (자리마다 부르면 느려요)
			var n1: int = m.n + 1
			var need := (W + 4) * (H + dz0 + 4)
			var dn := (H + dz0 + 4) * n1
			for y in int(m.n) - H - dz0 - 4:
				var k: int = y * n1
				for x in int(m.n) - W - 3:
					if sum[k + dn + W + 4] - sum[k + W + 4] - sum[k + dn] + sum[k] == need:
						spots.append([ri, m.x + x + 2, m.y + y + 2])
					k += 1
		for k in mini(5, spots.size()):
			await f._rest()
			var s: Array = spots[rng.randi() % spots.size()]
			var m: Dictionary = rs[s[0]]
			var c := Vector2(s[1] + r.x, s[2] + r.y)
			var ys := _cut_row(kind, c, r, sw + 1.6)
			var sh := _shape(kind, c, r, ys)
			if sh[0].size() < 8:
				continue
			var i0 := roundi(c.x - sw / 2.0)
			var keep: Array = [f.a.duplicate(), f.hk.duplicate(), f.hz.duplicate(), f.hb.duplicate(), f.hid.duplicate()]
			f._carve_mass(sh[0], sh[1], [[i0, sw, ys]], {"base": 0, "top": dz0, "dz": dz0}, hills.size(), int(m.room))
			if not f._linked(keep[0], f.ters[-1], dz0) or not f._flat_at(m.c * T, 8):
				f.a = keep[0]
				f.hk = keep[1]
				f.hz = keep[2]
				f.hb = keep[3]
				f.hid = keep[4]
				f.ters.pop_back()
				continue
			m["used"] = true
			if dz0 < lv:
				_crown(kind, c, r, ys, sh[0], dz0, lv, hills.size(), int(m.room), m)
			hills.append(lv)
			return true
	return false


## 큰 단 위에 얹는 작은 단: 절벽과 앞마당까지 모두 아래 단 위에 들어갈 때만
func _crown(kind: String, c: Vector2, r: Vector2, ys: int, low: Dictionary, z0: int, z1: int, hill: int, room: int, m: Dictionary) -> void:
	for k in [0.62, 0.54, 0.46]:
		var r2 := r * float(k)
		var c2 := Vector2(roundf(c.x * 2.0) / 2.0, c.y - r.y * 0.98 + r2.y + 1.0)
		var y2 := _cut_row(kind, c2, r2, 3.4)
		if y2 + (z1 - z0) + 1 > ys:
			continue
		var sh := _shape(kind, c2, r2, y2)
		if sh[0].size() < 3:
			continue
		var ok := true
		for t: Vector2i in sh[0]:
			for q in z1 - z0 + 1:
				if not low.has(t + Vector2i(0, q)):
					ok = false
		if not ok:
			continue
		var i0 := roundi(c2.x - 1.0)
		for q in range(y2, y2 + (z1 - z0) + 1):   # 계단이 내려오는 자리
			for i in range(-1, 3):
				if not low.has(Vector2i(i0 + i, q)):
					ok = false
		if not ok:
			continue
		var keep: Array = [f.a.duplicate(), f.hk.duplicate(), f.hz.duplicate(), f.hb.duplicate(), f.hid.duplicate()]
		f._carve_mass(sh[0], sh[1], [[i0, 2, y2]], {"base": z0, "top": z1, "dz": z1 - z0}, hill, room)
		if f._flat_at(m.c * T, 8):
			return
		f.a = keep[0]
		f.hk = keep[1]
		f.hz = keep[2]
		f.hb = keep[3]
		f.hid = keep[4]
		f.ters.pop_back()


## 남은 칸이 두 칸 폭으로 모두 이어져 있는지 (2×2 덩어리끼리 이어 봐요)
func _one(top: Dictionary) -> bool:
	var sq := {}
	for t: Vector2i in top:
		if top.has(t + Vector2i(1, 0)) and top.has(t + Vector2i(0, 1)) and top.has(t + Vector2i(1, 1)):
			sq[t] = true
	if sq.is_empty():
		return false
	var q: Array = [sq.keys()[0]]
	var seen := {q[0]: true}
	var cov := {}
	while not q.is_empty():
		var t: Vector2i = q.pop_back()
		for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			cov[t + o] = true
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if sq.has(t + o) and not seen.has(t + o):
				seen[t + o] = true
				q.append(t + o)
	return cov.size() >= top.size()


## 2막 건물 터: 네모 바닥에서 ㄱ·ㄷ·T자로 방이 떨어져 나가고 귀퉁이가 무너진 모양. up = 위에 얹힌 덩어리(없으면 빈 네모), st = 계단 [칸, 폭]
func ruin(top: Dictionary, o: Vector2i, w0: int, h0: int, st: Array, up: Rect2i, rng: RandomNumberGenerator) -> void:
	var cut := func(r: Rect2i) -> bool:   # 이 네모를 떼어 내도 되면 떼어 내요
		if r.size.x < 1 or r.size.y < 1 or (up.has_area() and r.grow(1).intersects(up)):
			return false
		if r.end.y >= h0 and st.any(func(s): return int(s[0]) - 1 < r.end.x and int(s[0]) + int(s[1]) + 1 > r.position.x):
			return false
		var left := top.duplicate()
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				left.erase(o + Vector2i(x, y))
		if not _one(left):      # 두 동강이 나거나 한 칸짜리 다리만 남으면 안 돼요
			return false
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				top.erase(o + Vector2i(x, y))
		return true
	if w0 >= 6 and h0 >= 3:
		var a := maxi(2, w0 / 3)
		var b := maxi(1, h0 / 2)
		var ways: Array = [
			[Rect2i(w0 - a, 0, a, b)], [Rect2i(0, 0, a, b)],                              # ㄱ자 (뒤 한쪽 방이 무너짐)
			[Rect2i(0, h0 - b, a, b)], [Rect2i(w0 - a, h0 - b, a, b)],                    # ㄴ자 (앞 한쪽 방이 무너짐)
			[Rect2i(0, h0 - 1 - b / 3, a - 1, 1 + b / 3), Rect2i(w0 - a + 1, h0 - 1 - b / 3, a - 1, 1 + b / 3)],   # T자 (가운데 현관이 튀어나옴)
			[Rect2i((w0 - a) / 2, 0, a, b)],                                              # 뒤쪽 안마당
		]
		if st.size() > 1:     # ㄷ자: 두 계단 사이가 비어 있는 앞마당
			var l := int(st[0][0]) + int(st[0][1]) + 1
			var r := int(st[1][0]) - 1
			if r - l >= 2:
				ways.append([Rect2i(l, h0 - b, r - l, b)])
				ways.append([Rect2i(l, h0 - b, r - l, b)])
		for k in range(ways.size() - 1, 0, -1):
			var q := rng.randi_range(0, k)
			var tmp = ways[k]
			ways[k] = ways[q]
			ways[q] = tmp
		var done := 0
		for wy in ways:
			var hit := false
			for r in wy:
				if cut.call(r):
					hit = true
			if hit:
				done += 1
			if done >= (2 if w0 >= 10 and h0 >= 5 else 1):
				break
	for c in [Vector2i(0, 0), Vector2i(w0 - 1, 0), Vector2i(0, h0 - 1), Vector2i(w0 - 1, h0 - 1)]:   # 무너진 귀퉁이
		if w0 > 4 and h0 > 3 and rng.randf() < 0.4 and top.has(o + c):
			cut.call(Rect2i(c, Vector2i.ONE))


## 단 위 구석 가운데 몸(32px)이 지나갈 수 없는 틈으로만 이어진 자리는 막아요 (순간이동으로 들어가 갇히지 않게. 그림은 그대로)
func trim() -> void:
	var cw := f.cw
	for ti in f.ters.size():
		await f._rest()
		var t: Dictionary = f.ters[ti]
		var i0 := maxi(3, int(t.i0) * T - 30)
		var j0 := maxi(3, int(t.j0) * T - 30)
		var W := mini(f.cw - 3, (int(t.i0) + int(t.w)) * T + 30) - i0
		var H := mini(f.ch - 3, (int(t.j0) + int(t.h) + int(t.z)) * T + 30) - j0
		var cell := PackedInt32Array()       # 이 단의 위 칸
		var ok := PackedByteArray()          # 몸이 들어가는 칸
		ok.resize(W * H)
		for y in H:
			var k := (j0 + y) * cw + i0
			for x in W:
				if int(f.hid[k]) == ti + 1 and f.a[k] == 1:
					cell.append(y * W + x)
					if f.a[k - 2] == 1 and f.a[k + 1] == 1 and f.a[k - 2 * cw] == 1 and f.a[k + cw] == 1 and f.a[k - 2 * cw - 2] == 1 and f.a[k - 2 * cw + 1] == 1 and f.a[k + cw - 2] == 1 and f.a[k + cw + 1] == 1:
						ok[y * W + x] = 1
				k += 1
		var best := PackedInt32Array()
		for s in cell:
			if ok[s] != 1:
				continue
			var q := PackedInt32Array([s])
			ok[s] = 2
			var h0 := 0
			while h0 < q.size():
				var k := q[h0]
				h0 += 1
				for o in [1, -1, W, -W]:
					var n: int = k + o
					if n >= 0 and n < ok.size() and ok[n] == 1:
						ok[n] = 2
						q.append(n)
			if q.size() > best.size():
				best = q
		if best.is_empty():
			continue
		var near := PackedByteArray()
		near.resize(W * H)
		for k in best:
			for y in range(-2, 2):
				for x in range(-2, 2):
					near[clampi(k + y * W + x, 0, near.size() - 1)] = 1
		for k in cell:
			if near[k] == 0:
				f.a[(j0 + k / W) * cw + i0 + k % W] = 0


# ------------------------------------------------------------------ 갇히는 구석 없애기
## 몸은 들어가는데 걸어서는 못 나오는 자리(단 옆벽과 얼음 틈 사이 같은 곳)를 찾아, 몸(32px)이 지나갈 폭으로 이어 줘요. 이을 수 없으면 막아요
## (언덕에서 뛰어내리거나 순간이동으로 들어가면 갇혀서 죽었어요)
## 줄마다 바닥이 이어진 구간 [시작, 끝)만 다뤄서, 맵 전체를 봐도 가벼워요
func pockets() -> void:
	var ig := {}
	for k in f.ig_k:
		ig[k] = true
	var keep: Array[Rect2i] = []   # 보스방·중간 보스방 벽은 안 뚫어요
	for rm in f.rooms:
		if rm.get("boss", false) or rm.get("midb", false):
			var r := int((float(rm.R) + 150.0) / Field.FC)
			keep.append(Rect2i(int((rm.cx - f.x0) / Field.FC) - r, int((rm.cy - f.y0) / Field.FC) - r, r * 2, r * 2))
	for turn in 5:   # 첫 번은 좁은 자리를 넓히기만, 그다음은 남은 자리를 잇기, 마지막은 막기
		var flo: Array = []
		for j in f.ch:
			flo.append(_runs(j))
			if j % 128 == 0:
				await f._rest()
		var pass4: Array = []      # 몸이 지나가는 칸 (둘레 4×4칸이 모두 바닥)
		for j in f.ch:
			pass4.append(_narrow(flo, j - 2, j + 1, 2) if j > 2 and j < f.ch - 2 else PackedInt32Array())
			if j % 128 == 0:
				await f._rest()
		var main := _main_runs(pass4)
		await f._rest()
		var lost := {}             # 몸은 들어가는데(3×3칸) 큰길의 4×4칸에 안 덮이는 칸
		for j in range(3, f.ch - 3):
			var st := _narrow(flo, j - 1, j + 1, 1)
			for i in range(0, st.size(), 2):
				var x := st[i]
				while x < st[i + 1]:
					var to := x
					for jj in range(j - 1, j + 3):
						var r: PackedInt32Array = main[jj]
						for q in range(0, r.size(), 2):
							if r[q] - 2 <= x and r[q + 1] + 1 > x:
								to = maxi(to, r[q + 1] + 1)
					if to == x:
						lost[j * f.cw + x] = true
						x += 1
					else:
						x = to
			if j % 64 == 0:
				await f._rest()
		if lost.is_empty():
			return
		if turn == 0:
			for k in lost:
				_wide(k, ig, keep)
			continue
		var hit := false
		while not lost.is_empty():
			var g := PackedInt32Array([lost.keys()[0]])
			lost.erase(g[0])
			var n := 0
			while n < g.size():
				for o in [1, -1, f.cw, -f.cw]:
					if lost.has(g[n] + o):
						lost.erase(g[n] + o)
						g.append(g[n] + o)
				n += 1
			hit = _open(g, main, ig, keep, turn == 4) or hit
			await f._rest()
		if not hit:
			return


func _runs(j: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var r := j * f.cw
	var k := f.a.find(1, r)
	while k >= 0 and k < r + f.cw:
		var e := f.a.find(0, k)
		if e < 0 or e > r + f.cw:
			e = r + f.cw
		out.append(k - r)
		out.append(e - r)
		k = f.a.find(1, e) if e < r + f.cw else -1
	return out


## j0~j1 줄이 모두 바닥인 구간을 왼쪽 l칸, 오른쪽 1칸 줄인 것
func _narrow(flo: Array, j0: int, j1: int, l: int) -> PackedInt32Array:
	var c: PackedInt32Array = flo[j0]
	for j in range(j0 + 1, j1 + 1):
		var d: PackedInt32Array = flo[j]
		var o := PackedInt32Array()
		var p := 0
		var q := 0
		while p < c.size() and q < d.size():
			var s := maxi(c[p], d[q])
			var e := mini(c[p + 1], d[q + 1])
			if e > s:
				o.append(s)
				o.append(e)
			if c[p + 1] < d[q + 1]:
				p += 2
			else:
				q += 2
		c = o
	var out := PackedInt32Array()
	for i in range(0, c.size(), 2):
		if c[i + 1] - 1 > c[i] + l:
			out.append(c[i] + l)
			out.append(c[i + 1] - 1)
	return out


## 시작 방에서 걸어서 닿는 구간만 남겨요. 단 위는 따로 떨어져 있어도 그대로 둬요 (trim 이 이미 봤어요)
func _main_runs(rows: Array) -> Array:
	var at := PackedInt32Array()     # 줄마다 첫 구간 번호
	var n := 0
	for r in rows:
		at.append(n)
		n += r.size() / 2
	var on := PackedByteArray()
	on.resize(n)
	var st: Array[Vector2i] = []
	var s := Vector2i(int((f.rooms[0].cx - f.x0) / Field.FC), int((f.rooms[0].cy - f.y0) / Field.FC))
	for j in rows.size():
		var r: PackedInt32Array = rows[j]
		for i in range(0, r.size(), 2):
			if (j == s.y and r[i] <= s.x and r[i + 1] > s.x) or (not f.hid.is_empty() and int(f.hid[j * f.cw + r[i]]) > 0):
				on[at[j] + i / 2] = 1
				st.append(Vector2i(i, j))
	while not st.is_empty():
		var v: Vector2i = st.pop_back()
		var a0: int = rows[v.y][v.x]
		var a1: int = rows[v.y][v.x + 1]
		for j in [v.y - 1, v.y + 1]:
			if j < 0 or j >= rows.size():
				continue
			var r: PackedInt32Array = rows[j]
			for i in range(0, r.size(), 2):
				if r[i] < a1 and r[i + 1] > a0 and on[at[j] + i / 2] == 0:
					on[at[j] + i / 2] = 1
					st.append(Vector2i(i, j))
	var out: Array = []
	for j in rows.size():
		var r: PackedInt32Array = rows[j]
		var o := PackedInt32Array()
		for i in range(0, r.size(), 2):
			if on[at[j] + i / 2] == 1:
				o.append(r[i])
				o.append(r[i + 1])
		out.append(o)
	return out


## 못 나오는 자리 g 를 큰길과 이어요. 못 이으면 막아요. 바꿨으면 true
func _open(g: PackedInt32Array, main: Array, ig: Dictionary, keep: Array[Rect2i], last: bool) -> bool:
	var cw := f.cw
	var from := {}
	var best := {}
	var todo: Array = [PackedInt32Array()]   # 값(새로 깎는 칸이 적은 길일수록 작아요)마다 볼 칸
	for k in g:
		for o in [0, 1, cw, cw + 1]:   # 이 자리를 품는 4×4칸
			if not best.has(k + o):
				var c := _cost(k + o, ig, keep)
				best[k + o] = c
				from[k + o] = -1
				if c >= 0:
					while todo.size() <= c:
						todo.append(PackedInt32Array())
					todo[c].append(k + o)
	var end := -1
	var v := 0
	var n := 0
	while v < todo.size() and end < 0 and n < 4000 and not last:
		var i0 := 0
		while i0 < todo[v].size() and end < 0:
			var k: int = todo[v][i0]
			i0 += 1
			n += 1
			if best[k] != v:
				continue
			var r: PackedInt32Array = main[k / cw]
			for i in range(0, r.size(), 2):
				if r[i] <= k % cw and r[i + 1] > k % cw:
					end = k
			for o in [1, -1, cw, -cw]:
				var c := _cost(k + o, ig, keep)
				if c >= 0 and (not best.has(k + o) or best[k + o] > v + 1 + c):
					best[k + o] = v + 1 + c
					from[k + o] = k
					while todo.size() <= v + 1 + c:
						todo.append(PackedInt32Array())
					todo[v + 1 + c].append(k + o)
		v += 1
	if end < 0:   # 이을 수 없어요: 이 자리와 이어진 바닥을 큰길에 닿기 전까지 모두 막아요
		var fill := PackedInt32Array(g)
		var seen := {}
		for k in g:
			seen[k] = true
		var i := 0
		while i < fill.size() and i < 600:
			var k := fill[i]
			i += 1
			f.a[k] = 0
			for o in [1, -1, cw, -cw]:
				var t: int = k + o
				if f.a[t] == 1 and not seen.has(t) and not _on_main(t, main):
					seen[t] = true
					fill.append(t)
		return true
	while end >= 0:
		for y in range(-2, 2):
			for x in range(-2, 2):
				f.a[end + y * cw + x] = 1
		end = from[end]
	return true


## 큰길의 4×4칸에 덮이는 칸인지
func _on_main(t: int, main: Array) -> bool:
	var x := t % f.cw
	for jj in range(t / f.cw - 1, t / f.cw + 3):
		var r: PackedInt32Array = main[jj]
		for i in range(0, r.size(), 2):
			if r[i] - 2 <= x and r[i + 1] + 1 > x:
				return true
	return false


## 3×3칸만 비어 있는 자리 k 를 4×4칸으로 넓혀요 (가장 적게 깎는 쪽으로)
func _wide(k: int, ig: Dictionary, keep: Array[Rect2i]) -> void:
	var b := -1
	var bc := 999
	for o in [0, 1, f.cw, f.cw + 1]:
		var c := _cost(k + o, ig, keep)
		if c >= 0 and c < bc:
			bc = c
			b = k + o
	if b >= 0 and bc > 0:
		for y in range(-2, 2):
			for x in range(-2, 2):
				f.a[b + y * f.cw + x] = 1


## 이 칸 둘레 4×4칸을 바닥으로 만드는 값 (새로 깎는 칸이 많을수록 커요). 깎으면 안 되는 곳(절벽·계단·얼음집·보스방 벽)은 -1
func _cost(k: int, ig: Dictionary, keep: Array[Rect2i]) -> int:
	var c := Vector2i(k % f.cw, k / f.cw)
	if c.x < 5 or c.y < 5 or c.x >= f.cw - 5 or c.y >= f.ch - 5:
		return -1
	for r in keep:
		if r.has_point(c):
			return -1
	var n := 0
	for y in range(-2, 2):
		for x in range(-2, 2):
			var t := k + y * f.cw + x
			if f.a[t] != 1:
				if ig.has(t) or (not f.hk.is_empty() and f.hk[t] != Height.K_NONE):
					return -1
				n += 1
	return n * n   # 틈을 가로질러 자르기보다 가장자리를 얇게 깎는 쪽으로


# ------------------------------------------------------------------ 언덕이 땅에 드리우는 그림자
## 빛은 왼쪽 위에서 비쳐요. 화면이 아니라 실제 땅 자리(높이만큼 아래)에서 재서, 높은 언덕일수록 오른쪽 아래로 길게 떨어져요
## 그림만 바뀌어요 (hb = 그늘 진하기). 맵을 만들 때 한 번만 재 두니까 게임 중에는 무겁지 않아요
const FALL := 5.4            # 옆으로 한 칸(8px) 갈 때마다 낮아지는 빛의 높이 (px). 작을수록 그림자가 길어요
func cast() -> void:
	var cw := f.cw
	var ca := f.a
	var hk := f.hk
	var hz := f.hz
	var zall := 1                         # 이웃한 다른 언덕이 더 높을 수도 있어서, 칸은 가장 높은 언덕에 맞춰 넉넉히 잡아요
	for u in f.ters:
		zall = maxi(zall, int(u.z))
	for t in f.ters:
		if int(t.base) != 0:
			continue
		await f._rest()
		var zm := 1
		for u in f.ters:
			if u.hill == t.hill:
				zm = maxi(zm, int(u.z))
		var i0 := maxi(2, int(t.i0) * T - 6)
		var j0 := maxi(2, int(t.j0) * T - 4)
		var W := mini(cw - 2, (int(t.i0) + int(t.w)) * T + 28) - i0
		var H := mini(f.ch - 2, (int(t.j0) + int(t.h) + int(t.z)) * T + 28) - j0
		var F := H + zall * 6 + 1
		var top_h := PackedFloat32Array()     # 땅 자리마다 솟은 높이
		top_h.resize(W * F)
		for y in H:
			var k := (j0 + y) * cw + i0
			for x in W:
				var kd := hk[k]
				if kd == Height.K_TOP or kd == Height.K_RIM or kd == Height.K_STAIR:
					var v := hz[k] * Field.HU
					var q := (y + int(v / Field.FC)) * W + x
					if v > top_h[q]:
						top_h[q] = v
				k += 1
		await f._rest()
		var fall := FALL * maxf(1.0, zm / 3.0)
		var lit := PackedFloat32Array()       # 이 자리로 내려오는 그늘의 높이
		lit.resize(W * F)
		for y in range(1, F):
			var k := y * W
			for x in range(1, W):
				var q := k + x
				var p := q - 1 - W       # 빛은 옆으로 두 칸에 아래로 한 칸: 왼쪽 칸과 왼쪽 위 칸을 반씩 (테두리에 톱니가 안 생기게)
				lit[q] = maxf(0.0, (maxf(top_h[p], lit[p]) + maxf(top_h[q - 1], lit[q - 1])) * 0.5 - fall)
		for y in H:
			var k := (j0 + y) * cw + i0
			for x in W:
				var kd := hk[k]
				if ca[k] == 1 and (kd == Height.K_NONE or kd == Height.K_TOP):
					var v := hz[k] * Field.HU
					var d := lit[(y + int(v / Field.FC)) * W + x] - v
					if d > 0.0:
						f.hb[k] = maxi(f.hb[k], int(255.0 * SHADE * minf(1.0, d / 14.0)))
				k += 1


const SHADE := 0.5           # 그림자 진하기


# ------------------------------------------------------------------ 5막 얼음집
## 둥근 얼음 단 위와 방 안 눈밭에 얼음집을 세워요. 둘레로 걸어 다닐 자리(단 위 48px, 눈밭 88px)가 남는 곳만
func igloos() -> void:
	f.igloos = []
	f.ig_k = PackedInt32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = f._sd * 29 + 517
	var mids: Array = f.rooms.map(func(r): return Vector2(r.cx, r.cy))
	for ti in f.ters.size():     # 단 위: 가장 뒤쪽 자리
		var t: Dictionary = f.ters[ti]
		if int(t.n) < 20:
			continue
		await f._rest()
		var best := Vector2.INF
		for ty in range(t.j0 * 2, (t.j0 + t.h) * 2):
			var row: Array = []
			for tx in range(t.i0 * 2, (t.i0 + t.w) * 2):
				var p := Vector2(f.x0 + tx * 24.0, f.y0 + ty * 24.0)
				if _ig_ok(p, 48.0, ti + 1, mids):
					row.append(p)
			if not row.is_empty():
				best = row[rng.randi() % row.size()]
				break
		if best != Vector2.INF:
			_ig_put(best, rng.randf() < 0.4)
	for rm in f.rooms:           # 눈밭
		if rm.get("safe", false) or rm.get("boss", false) or rm.get("midb", false) or rm.get("shop", false):
			continue
		await f._rest()
		if rng.randf() < 0.3:
			continue
		for i in 24:
			var a := rng.randf() * TAU
			var p := (Vector2(rm.cx, rm.cy) + Vector2(cos(a), sin(a)) * float(rm.R) * rng.randf_range(0.4, 0.9)).snapped(Vector2(8, 8))
			if _ig_ok(p, 88.0, 0, mids):
				_ig_put(p, rng.randf() < 0.45)
				break


## 얼음집 가운데가 p 여도 되는지. m = 둘레에 비워 둘 폭, id = 서야 하는 단 (0 = 땅)
func _ig_ok(p: Vector2, m: float, id: int, mids: Array) -> bool:
	for c in mids:       # 방 가운데는 제단 · 성소 자리
		if absf(c.x - p.x) < 178.0 and absf(c.y - p.y) < 136.0:
			return false
	for q in f.igloos:
		if (q[0] as Vector2).distance_to(p) < 420.0:
			return false
	if id > 0:   # 단 위: 등이 뒤쪽 가장자리에 닿아도 돼요 (앞과 옆으로만 다녀요)
		for j in range(-34, 95, 8):
			for i in range(-132, 133, 8):
				if j < -6 and i * i / 8100.0 + j * j / 1156.0 > 1.0:
					continue
				var c := Vector2i(int((p.x + i - f.x0) / Field.FC), int((p.y + j - f.y0) / Field.FC))
				if f.at(c.x, c.y) != 1 or f.hk[c.y * f.cw + c.x] != Height.K_TOP or int(f.hid[c.y * f.cw + c.x]) != id:
					return false
		return true
	var i0 := int((p.x - 92.0 - m - f.x0) / Field.FC)
	var i1 := int((p.x + 92.0 + m - f.x0) / Field.FC)
	var j0 := int((p.y - 36.0 - m - f.y0) / Field.FC)
	var j1 := int((p.y + 44.0 + m - f.y0) / Field.FC)
	if i0 < 0 or j0 < 0 or i1 >= f.cw or j1 >= f.ch:
		return false
	for j in range(j0, j1 + 1, 2):
		for i in range(i0, i1 + 1, 2):
			var k := j * f.cw + i
			if f.a[k] != 1:
				return false
			if not f.hk.is_empty() and (f.hk[k] != (Height.K_TOP if id > 0 else Height.K_NONE) or int(f.hid[k]) != id):
				return false
	return true


func _ig_put(p: Vector2, broken: bool) -> void:
	f.igloos.append([p, broken])
	for j in range(int((p.y - 36.0 - f.y0) / Field.FC), int((p.y + 44.0 - f.y0) / Field.FC) + 1):
		for i in range(int((p.x - 92.0 - f.x0) / Field.FC), int((p.x + 92.0 - f.x0) / Field.FC) + 1):
			var d := Vector2(f.x0 + (i + 0.5) * Field.FC, f.y0 + (j + 0.5) * Field.FC) - p
			if (d.x * d.x / 8100.0 + d.y * d.y / 1156.0) <= 1.0 or (absf(d.x + (24.0 if broken else 0.0)) < 28.0 and d.y > 0.0 and d.y < 40.0):
				f.a[j * f.cw + i] = 0
				f.ig_k.append(j * f.cw + i)


## 빛과 그늘: 왼쪽 위에서 비쳐요. 16px 칸마다 밝기 하나 (128 = 평지 그대로)
func _light(b: Rect2i) -> void:
	var sand := f.decor == "desert"
	for y in range(b.position.y, b.end.y):
		for x in range(b.position.x, b.end.x):
			var k := y * w + x
			var v := z[k]
			var gx := z[k + 1] - z[k - 1]
			var gy := z[k + w] - z[k - w]
			var L := 1.0
			if gx != 0.0 or gy != 0.0:
				var n := ns.get_noise_2d(x * 7.0, y * 7.0)
				var s := (gx * 0.75 + gy * (1.05 if gy < 0.0 else 0.8)) / 32.0
				if sand:   # 모래: 가파른 쪽도 까맣지 않게, 비탈이 완만할수록 천천히 어두워져요
					L += s * 0.66 / (1.0 + absf(s) * 0.66) if s < 0.0 else minf(s * 0.8, 0.3)
				else:
					L += clampf(s * (0.9 + n * 0.3), -0.58, 0.44)
			elif v == 0.0 and z[k - 1 - w] == 0.0 and z[maxi(0, k - 3 - w * 3)] == 0.0:
				continue
			# 드리운 그림자: 빛 쪽으로 거슬러 올라가며 더 높은 데가 있는지
			var sh := 0.0
			var q := k
			for i in range(1, 13):
				q -= (w + 1) if i % 2 == 0 else (w if i % 4 == 1 else 1)
				if q < 0:
					break
				var dz := z[q] - v - i * 6.5
				if dz > sh:
					sh = dz
			L *= 1.0 - (minf(0.3, sh / 70.0) if sand else minf(0.5, sh / 40.0))
			f.hl[k] = clampi(int(L * 128.0), 20, 255)


func _finish() -> void:
	var W := f.cw
	for y in h:
		if y % 40 == 0:
			await f._rest()
		for k in range(y * w, y * w + w):
			if z[k] > 0.0:
				f.hs[k] = mini(255, int(z[k] / Field.HU + 0.5))
	if not f.soft:   # 계단 언덕과 섞인 막: 능선은 그림뿐이에요 (걷기 · 시야 · 공격은 평지)
		return
	# 꼭대기: 짚라인 기둥과 몹 무리가 서는 자리
	var box := {}
	for y in h:
		for x in w:
			var id := top[y * w + x]
			if id == 0:
				continue
			box[id] = (box[id] as Rect2i).merge(Rect2i(x, y, 1, 1)) if box.has(id) else Rect2i(x, y, 1, 1)
	var no := {}
	for id in box:
		var t: Dictionary = tops[id - 1]
		if int(t.n) < 24:
			continue
		var r: Rect2i = box[id]
		var i0 := r.position.x * 2 / Field.TS
		var j0 := r.position.y * 2 / Field.TS
		no[id] = f.ters.size() + 1
		f.ters.append({"i0": i0, "j0": j0, "w": (r.end.x * 2 + Field.TS - 1) / Field.TS - i0, "h": (r.end.y * 2 + Field.TS - 1) / Field.TS - j0, "st": [], "z": maxi(1, int(t.z / 48.0 + 0.5)), "base": 0, "hill": f.ters.size(), "room": t.room, "n": int(t.n) / 9 + 1})
	for y in h:
		for x in w:
			var id: int = no.get(top[y * w + x], 0) if top[y * w + x] > 0 else 0
			if id == 0:
				continue
			for k in [y * 2 * W + x * 2, y * 2 * W + x * 2 + 1, (y * 2 + 1) * W + x * 2, (y * 2 + 1) * W + x * 2 + 1]:
				if f.a[k] == 1:
					f.hk[k] = Height.K_TOP
					f.hid[k] = id
					f.hz[k] = f.hs[y * w + x]
