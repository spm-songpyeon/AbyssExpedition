class_name Dungeon
extends RefCounted
const Height = preload("res://scripts/height.gd")   # class_name 을 쓰면 PC판 뼈대가 바뀌어서 이렇게 불러요
## 방 여러 개를 복도로 이은 던전 격자를 만들어요.
## grid 값: 0 = 벽, 1 = 바닥

const TILE := 48
const PIX := 4                 # 바닥 그림 1픽셀 = 화면 4px (픽셀아트 느낌)

var w := 76
var h := 60
var grid := PackedByteArray()
var rooms: Array[Rect2i] = []
var astar := AStarGrid2D.new()
var rng := RandomNumberGenerator.new()
## 웹판 열린 필드(Field)를 쓸 때: 길찾기는 48px 칸, 걷기·벽은 8px 마스크로 정확하게
var field: Field = null
var origin := Vector2.ZERO      # Field 좌표 → 월드 좌표: p - origin


func generate(seed_v: int, n_rooms: int = 9) -> void:
	rng.seed = seed_v
	grid.resize(w * h)
	grid.fill(0)
	rooms.clear()
	var tries := 0
	while rooms.size() < n_rooms and tries < 600:
		tries += 1
		var rw := rng.randi_range(9, 15)
		var rh := rng.randi_range(8, 12)
		var r := Rect2i(rng.randi_range(2, w - rw - 2), rng.randi_range(2, h - rh - 2), rw, rh)
		var ok := true
		for o in rooms:
			if o.grow(3).intersects(r):
				ok = false
				break
		if ok:
			rooms.append(r)
	# 왼쪽 위에서 시작해 가까운 방 순서로 잇기
	rooms.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.position.x + a.position.y < b.position.x + b.position.y)
	var ordered: Array[Rect2i] = [rooms[0]]
	var left := rooms.slice(1)
	while left.size() > 0:
		var last: Rect2i = ordered[-1]
		var bi := 0
		var bd := 1e9
		for i in left.size():
			var d := Vector2(left[i].get_center()).distance_to(Vector2(last.get_center()))
			if d < bd:
				bd = d
				bi = i
		ordered.append(left[bi])
		left.remove_at(bi)
	rooms = ordered
	for r in rooms:
		_carve(r)
	for i in range(1, rooms.size()):
		_corridor(rooms[i - 1].get_center(), rooms[i].get_center())
	_build_astar()


## 마을: 원형 목책 안쪽 한 공간 + 북문 길 (웹판 TOWN: 중심 900, 걷는 반지름 652, 세로 0.92배)
## 웹판 좌표를 그대로 쓰려고 town_c - (900, 900) 만큼 옮겨서 놓아요.
var town_c := Vector2.ZERO


## 마을: 걸을 수 있는 칸과 집·소품 자리는 data/town_map.json (tools/sprite/mk_town.js 가 바닥 그림과 함께 만들어요)
var town: Dictionary = {}


func make_town() -> void:
	town = JSON.parse_string(FileAccess.get_file_as_string("res://data/town_map.json"))
	w = int(town.n)
	h = w
	grid.resize(w * h)
	rooms.clear()
	town_c = Vector2(w, h) * TILE * 0.5
	for y in h:
		var row: String = town.grid[y]
		for x in w:
			grid[y * w + x] = 1 if row[x] == "1" else 0
	rooms.append(Rect2i(cell_of(town_c) - Vector2i(3, 3), Vector2i(7, 7)))
	_build_astar()


## 마을 배치표의 자리 (이름으로)
func town_at(k: String) -> Vector2:
	return town_pos(Vector2(town[k][0], town[k][1]))


## 웹판 열린 필드로 만들기 (Field.generate 다음에 불러요)
func make_field(f: Field, seed_v: int) -> void:
	field = f
	rng.seed = seed_v
	origin = Vector2(f.x0, f.y0)
	var sub := TILE / Field.FC                 # 48px 칸 하나 = 마스크 6×6
	w = ceili(f.cw / float(sub))
	h = ceili(f.ch / float(sub))
	grid.resize(w * h)
	grid.fill(0)
	for y in h:
		for x in w:
			if f._tile_n(f.a, x, y) >= sub * sub - 4:             # 거의 다 바닥인 칸만 길찾기에 써요 (벽에 안 붙게)
				grid[y * w + x] = 1
	rooms.clear()
	for rm in f.rooms:
		var c := cell_of(fpos(Vector2(rm.cx, rm.cy)))
		rooms.append(Rect2i(c - Vector2i(6, 6), Vector2i(13, 13)))
	_drop_islands()
	_build_astar()
	if not f.hz.is_empty():   # 높은 단이 있는 맵: 얇은 가장자리(16px)를 건너뛰지 않게 촘촘히 재요
		_dot = 9.0
		_build_ledges()


# ------------------------------------------------------------------ 높이 (규칙은 scripts/height.gd)
var _dot := TILE * 0.4      # 직선 검사 간격
var ledges: Array = []      # 뛰어내릴 수 있는 자리 [단 번호, 위쪽 자리, 아래쪽 자리, 남쪽인지, 아래쪽 높이]
var _led: Array = []        # 단마다 따로 모은 것


func _hi(p: Vector2) -> int:
	var i := floori(p.x / Field.FC)
	var j := floori(p.y / Field.FC)
	return j * field.cw + i if i >= 0 and j >= 0 and i < field.cw and j < field.ch else -1


## 이 자리의 종류 (Height.K_*). 높이가 없는 맵은 늘 0
func kind_at(p: Vector2) -> int:
	if field == null or field.hk.is_empty():
		return 0
	var k := _hi(p)
	return field.hk[k] if k >= 0 else 0


## 계단 위인지 (마을 계단은 data/town_map.json 의 st = [왼쪽 칸, 윗 칸, 폭])
func stair_at(p: Vector2) -> bool:
	if field != null:
		return kind_at(p) == Height.K_STAIR and not field.soft
	for s in town.get("st", []):
		if p.x >= float(s[0]) * TILE and p.x < float(s[0] + s[2]) * TILE and p.y >= float(s[1]) * TILE - 8.0 and p.y < float(s[1]) * TILE + 120.0:
			return true
	return false


## 땅 높이 px
func ground(p: Vector2) -> float:
	if field == null or field.hz.is_empty():
		return 0.0
	var k := _hi(p)
	return float(field.hz[k]) * Field.HU if k >= 0 else 0.0


## 이 자리가 몇 번째 단 위인지 (-1 = 단 위가 아님)
func ter_of(p: Vector2) -> int:
	return field.hid[_hi(p)] - 1 if kind_at(p) == Height.K_TOP else -1


## 덩어리 i 위의 넉넉한 자리 하나 (몹을 놓는 자리). 없으면 INF
func top_point(i: int, r := 26.0, near := Vector2.INF, nr := 0.0) -> Vector2:
	var t: Dictionary = field.ters[i]
	for k in 60:
		var p := Vector2(rng.randf_range(t.i0, t.i0 + t.w), rng.randf_range(t.j0, t.j0 + t.h)) * TILE
		if near != Vector2.INF:
			p = near + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * nr
		if ter_of(p) == i and roomy(p, r):
			return p
	return Vector2.INF


## 둘레 r 안이 모두 같은 높이의 평평한 바닥인지 (상자·거미줄 등을 놓는 자리)
func even(p: Vector2, r: float) -> bool:
	if field == null or field.hz.is_empty() or field.soft:
		return true
	var z := ground(p)
	for q in [0.0, 0.5, 1.0]:
		for i in 12:
			var o: Vector2 = p + Vector2.from_angle(TAU * i / 12.0) * r * float(q)
			if ground(o) != z or not kind_at(o) in [Height.K_NONE, Height.K_TOP]:
				return false
	return true


## 단 위 p 에서 dir 쪽 가장자리로 뛰어내리면 닿는 자리 (못 뛰면 INF). 뒤(북)쪽으로는 못 뛰어요. 몇 층이든 바로 아래 바닥으로
func ledge(p: Vector2, dir: Vector2, r := 22.0) -> Vector2:
	var z := ground(p)
	if dir.y > 0.5 and kind_at(p + Vector2(0, r)) == Height.K_CLIFF:
		var d := r
		while d < z + 90.0:
			var q := p + Vector2(0, d)
			if kind_at(q) in [Height.K_NONE, Height.K_TOP]:
				q.y += 16.0
				return q if ground(q) < z and _land(q) else Vector2.INF
			d += 8.0
	if absf(dir.x) > 0.5:
		var sx := signf(dir.x)
		if kind_at(p + Vector2(sx * r, 0)) == Height.K_RIM:
			var d := r
			while d < 80.0 and kind_at(p + Vector2(sx * d, 0)) == Height.K_RIM:
				d += 8.0
			var lv := z - Height.LV   # 옆은 떨어지는 만큼 화면 아래로 내려가요: 가까운 층부터 맞는 바닥을 찾아요
			while lv >= 0.0:
				var q := p + Vector2(sx * (d + 18.0), z - lv)
				if ground(q) == lv and _land(q):
					return q
				lv -= Height.LV
	return Vector2.INF


## 몸(반지름 r)이 다 들어가는 평평한 자리인지: 벽·절벽·계단에 안 걸치고, 높이가 모두 같은 바닥
func roomy(p: Vector2, r: float) -> bool:
	if not walkable(p):
		return false
	var hi := field != null and not field.hz.is_empty() and not field.soft
	var z := ground(p)
	if hi and not kind_at(p) in [Height.K_NONE, Height.K_TOP]:
		return false
	for i in 12:
		var q := p + Vector2.from_angle(TAU * i / 12.0) * r
		if not walkable(q) or (hi and (ground(q) != z or kind_at(q) == Height.K_STAIR)):
			return false
	return true


## 무엇이든 새로 생길 때 쓰는 자리: p 가 좁으면 가장 가까운 넉넉한 자리로 (바로 걸어갈 수 있는 쪽 먼저, 벽 너머는 마지막)
func settle(p: Vector2, r: float) -> Vector2:
	if roomy(p, r):
		return p
	var far := Vector2.INF
	for d in range(8, 248, 8):
		for i in 16:
			var q := p + Vector2.from_angle(TAU * i / 16.0) * d
			if not roomy(q, r):
				continue
			if line_clear(p.move_toward(q, minf(24.0, d)), q):
				return q
			if far == Vector2.INF:
				far = q
	return far if far != Vector2.INF else p


## 길찾기가 고른 뛰는 자리: 목표가 그 자리의 반대쪽이고 바로 곁에 왔으면 true (각도가 비스듬해도 뛰게)
func at_ledge(p: Vector2, goal: Vector2, up: bool) -> bool:
	for l in ledges:
		if (l[1] if up else l[2]).distance_squared_to(goal) < 16.0 and (l[2] if up else l[1]).distance_squared_to(p) < 1600.0 and line_clear(p, l[2] if up else l[1]):
			return true
	return false


func _land(q: Vector2) -> bool:
	return kind_at(q) in [Height.K_NONE, Height.K_TOP] and roomy(q, 12.0)


## 절벽 아래 p 에서 기어오르면 닿는 위쪽 자리 (거미만. 못 오르면 INF)
func climb_to(p: Vector2, dir: Vector2, r := 26.0) -> Vector2:
	if dir.y > -0.5 or kind_at(p + Vector2(0, -r)) != Height.K_CLIFF:
		return Vector2.INF
	var d := r
	while d < 600.0:
		var q := p + Vector2(0, -d)
		var k := kind_at(q)
		if k == Height.K_TOP:
			q.y -= 18.0
			return q if ground(q) > ground(p) and roomy(q, 13.0) else Vector2.INF
		if k != Height.K_CLIFF:
			return Vector2.INF
		d += 8.0
	return Vector2.INF


func _build_ledges() -> void:
	ledges.clear()
	_led.clear()
	for i in field.ters.size():
		_led.append([])
	if field.soft:   # 부드러운 언덕에는 뛰어내릴 턱이 없어요
		return
	var F := float(Field.FC)
	for i in field.ters.size():
		var t: Dictionary = field.ters[i]
		for ty in range(t.j0, t.j0 + t.h):   # 칸마다: 아래가 절벽이거나 옆이 가장자리 돌이면 뛰는 자리
			for tx in range(t.i0, t.i0 + t.w):
				var c := Vector2(tx + 0.5, ty + 0.5) * TILE
				if ter_of(c) != i:
					continue
				if kind_at(c + Vector2(0, TILE * 0.5 + 4.0)) == Height.K_CLIFF:
					_add_ledge(i, c + Vector2(0, TILE * 0.5 - 14.0), Vector2.DOWN)
				for s in [-1.0, 1.0]:
					if kind_at(c + Vector2(s * (TILE * 0.5 + 4.0), 0)) == Height.K_RIM:
						_add_ledge(i, c + Vector2(s * (TILE * 0.5 - 14.0), 0), Vector2(s, 0))


func _add_ledge(i: int, a: Vector2, dir: Vector2) -> void:
	if ter_of(a) != i:   # 위에 쌓은 덩어리가 덮은 자리: 그 덩어리 차례에 넣어요
		return
	var b := ledge(a, dir)
	if b != Vector2.INF:
		ledges.append([i, a, b, dir.y > 0.5, ground(b)])
		_led[i].append(ledges[-1])


## 계단으로 도는 길보다 뛰어내리기(거미는 기어오르기)가 짧으면 그 길. 없으면 빈 배열
## 여러 층이면 한 번 뛴 다음 거기서 다시 찾아요 (path 가 이 함수를 또 불러요)
func _cut(from: Vector2, to: Vector2, climb: bool, best: float) -> PackedVector2Array:
	var tf := ter_of(from)
	var tt := ter_of(to)
	if tf == tt:
		return PackedVector2Array()
	var zf := ground(from)
	var zt := ground(to)
	var pick: Array = []
	var up := false
	var bd := best - 40.0
	if tf >= 0:
		var low: bool = tt < 0 or field.ters[tt].hill != field.ters[tf].hill
		for l in _led[tf]:
			if low or l[4] >= zt:   # 같은 언덕에서는 가려는 곳보다 더 아래로 안 뛰어요
				var d: float = from.distance_to(l[1]) + 40.0 + (l[2] as Vector2).distance_to(to)
				if d < bd and line_clear(from, l[1]):
					bd = d
					pick = [l[1], l[2]]
	if climb and zt > zf and tt >= 0:
		for l in _led[tt]:
			if l[3] and l[4] >= zf:
				var d: float = from.distance_to(l[2]) + 90.0 * (zt - l[4]) / Height.LV + (l[1] as Vector2).distance_to(to)
				if d < bd and line_clear(l[1], to):
					bd = d
					up = true
					pick = [l[2], l[1]]
	if pick.is_empty():
		return PackedVector2Array()
	var out := PackedVector2Array()
	if up:
		out = path(from, pick[0], climb)
		if out.is_empty() or out[out.size() - 1].distance_to(pick[0]) > 4.0:
			return PackedVector2Array()
		out.append(pick[1])
		out.append(to)
	else:
		out = PackedVector2Array(pick)
		out.append_array(path(pick[1], to, climb))
	return out if _plen(from, out) < best - 40.0 else PackedVector2Array()


func _plen(from: Vector2, pts: PackedVector2Array) -> float:
	var d := 0.0
	for q in pts:
		d += from.distance_to(q)
		from = q
	return d


## Field 좌표 → 월드 좌표
func fpos(p: Vector2) -> Vector2:
	return p - origin


## 방 안(중심에서 r 이내) 아무 바닥 점. 벽에서 조금 떨어진 곳만 골라요.
func random_floor_near(c: Vector2, r: float, keep_out: float = 0.0) -> Vector2:
	for k in 60:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r
		var p := c + Vector2(cos(a), sin(a) * 0.9) * d
		if d < keep_out:
			continue
		if walkable(p) and walkable(p + Vector2(28, 0)) and walkable(p - Vector2(28, 0)) and walkable(p + Vector2(0, 28)) and walkable(p - Vector2(0, 28)):
			return p
	return center_of(nearest_floor(cell_of(c)))


## 웹판 마을 좌표 → 이 격자의 위치
func town_pos(p: Vector2) -> Vector2:
	return p + town_c - Vector2(900, 900)


func _carve(r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			grid[y * w + x] = 1


func _corridor(a: Vector2i, b: Vector2i) -> void:
	var horiz_first := rng.randf() < 0.5
	var c := Vector2i(b.x, a.y) if horiz_first else Vector2i(a.x, b.y)
	_line(a, c)
	_line(c, b)


func _line(a: Vector2i, b: Vector2i) -> void:
	var p := a
	var step := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
	while true:
		for oy in range(-1, 2):
			for ox in range(-1, 2):
				var q := p + Vector2i(ox, oy)
				if q.x > 0 and q.y > 0 and q.x < w - 1 and q.y < h - 1:
					grid[q.y * w + q.x] = 1
		if p == b:
			break
		p += step


## 가장 큰 덩어리와 안 이어진 외딴 칸은 길찾기에서 빼요 (비스듬한 언덕 가장자리의 구석 칸: 여기서 길을 찾으면 끊긴 길이 나와 맴돌았어요)
func _drop_islands() -> void:
	var lab := PackedInt32Array()
	lab.resize(w * h)
	var all: Array = []
	for k0 in w * h:
		if grid[k0] == 0 or lab[k0] != 0:
			continue
		var q := PackedInt32Array([k0])
		lab[k0] = all.size() + 1
		var n := 0
		while n < q.size():
			var k := q[n]
			n += 1
			var x := k % w
			for o in [1, -1, w, -w]:
				var g: int = k + o
				if g < 0 or g >= grid.size() or (o == 1 and x == w - 1) or (o == -1 and x == 0) or grid[g] == 0 or lab[g] != 0:
					continue
				lab[g] = all.size() + 1
				q.append(g)
		all.append(q)
	var big := 0
	for i in all.size():
		if all[i].size() > all[big].size():
			big = i
	for i in all.size():
		if i != big and all[i].size() <= 16:
			for k in all[i]:
				grid[k] = 0


## p 둘레 여덟 방향 가운데 가장 넓게 트인 쪽 (비슷하면 want 에 가까운 쪽)
func open_way(p: Vector2, want: Vector2) -> Vector2:
	var best := want
	var bs := -INF
	for i in 8:
		var v := Vector2.from_angle(i * PI / 4.0)
		var s := v.dot(want) * 0.6
		for d in [8.0, 16.0, 24.0, 34.0, 46.0]:
			var q: Vector2 = p + v * d
			if not walkable(q):
				break
			s += 1.0
			for e in [8.0, -8.0, 15.0, -15.0]:
				if walkable(q + v.orthogonal() * e):
					s += 0.5
		if s > bs:
			bs = s
			best = v
	return best


## 길찾기 칸이 아닌 구석에서 빠져나오는 길: 8px 칸으로 넓혀 가며 가장 가까운 길찾기 칸을 찾아요. 없으면 빈 배열
## 몸(32px)이 들어가는 칸만 밟아요 (구석에 걸친 처음 몇 칸은 빼고)
func _escape(from: Vector2) -> PackedVector2Array:
	var F := float(Field.FC)
	var cw := field.cw
	var m := field.a
	var end := m.size() - 3 * cw
	var k0 := floori(from.y / F) * cw + floori(from.x / F)
	var out := PackedVector2Array()
	if k0 < 3 * cw or k0 >= end or m[k0] != 1:
		return out
	out = _escape_wide(from, k0, m, cw, end)
	if not out.is_empty():
		return out
	var prev := {k0: -1}
	var fit := {}       # 몸이 들어가는 칸
	var q := PackedInt32Array([k0])
	var n := 0
	while n < q.size() and n < 2400:
		var k := q[n]
		n += 1
		var c := cell_of(Vector2(k % cw, k / cw) * F)
		if fit.has(k) and is_floor(c) and not astar.is_point_solid(c):
			while k >= 0:
				out.append(Vector2(k % cw, k / cw) * F if fit.has(k) else Vector2(k % cw + 0.5, k / cw + 0.5) * F)
				k = prev[k]
			out.reverse()
			return _smooth(from, out, 15.0)
		for o in [1, -1, cw, -cw]:
			var g: int = k + o
			if prev.has(g) or g < 3 * cw or g >= end or m[g] != 1:
				continue
			if m[g - 2] == 1 and m[g + 1] == 1 and m[g - 2 * cw] == 1 and m[g + cw] == 1 and m[g - 2 * cw - 2] == 1 and m[g - 2 * cw + 1] == 1 and m[g + cw - 2] == 1 and m[g + cw + 1] == 1:
				fit[g] = true
			elif fit.has(k):
				continue
			prev[g] = k
			q.append(g)
	return out


## 몸(32px)이 넉넉히 들어가는 칸까지 먼저 가고, 거기서부터는 그런 칸만 밟아 빠져나가요
## (좁은 길에서 벽에 붙은 칸을 따라가면 튀어나온 귀퉁이에 걸려서 멈췄어요). 없으면 빈 배열
func _escape_wide(from: Vector2, k0: int, m: PackedByteArray, cw: int, end: int) -> PackedVector2Array:
	var F := float(Field.FC)
	var out := PackedVector2Array()
	var prev := {k0: -1}
	var q := PackedInt32Array([k0])
	var n := 0
	while n < q.size() and n < 200 and not _fits(m, q[n], cw):
		for o in [1, -1, cw, -cw]:
			var g: int = q[n] + o
			if not prev.has(g) and g >= 3 * cw and g < end and m[g] == 1:
				prev[g] = q[n]
				q.append(g)
		n += 1
	if n >= q.size() or n >= 200:
		return out
	var s := q[n]
	prev = {s: -1}
	q = PackedInt32Array([s])
	n = 0
	while n < q.size() and n < 2400:
		var k := q[n]
		n += 1
		var c := cell_of(Vector2(k % cw, k / cw) * F)
		if is_floor(c) and not astar.is_point_solid(c):
			while k >= 0:
				out.append(Vector2(k % cw, k / cw) * F)
				k = prev[k]
			out.reverse()
			return _smooth(from, out, 15.0)
		for o in [1, -1, cw, -cw]:
			var g: int = k + o
			if not prev.has(g) and g >= 3 * cw and g < end and m[g] == 1 and _fits(m, g, cw):
				prev[g] = k
				q.append(g)
	return out


## 칸 g 의 왼쪽 위 모서리를 가운데로 한 4×4칸이 모두 바닥인지
func _fits(m: PackedByteArray, g: int, cw: int) -> bool:
	for y in [-2 * cw, -cw, 0, cw]:
		if m[g + y - 2] != 1 or m[g + y - 1] != 1 or m[g + y] != 1 or m[g + y + 1] != 1:
			return false
	return true


func _build_astar() -> void:
	astar.region = Rect2i(0, 0, w, h)
	astar.cell_size = Vector2(TILE, TILE)
	astar.offset = Vector2(TILE / 2.0, TILE / 2.0)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in h:
		for x in w:
			if grid[y * w + x] == 0:
				astar.set_point_solid(Vector2i(x, y), true)


func is_floor(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < w and c.y < h and grid[c.y * w + c.x] == 1


func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / TILE), floori(p.y / TILE))


func center_of(c: Vector2i) -> Vector2:
	return Vector2(c) * TILE + Vector2(TILE, TILE) * 0.5


## 5막 얼음집 가까이인지 (소품·짚라인 기둥이 겹치지 않게)
func near_ig(p: Vector2, d: float) -> bool:
	return field != null and field.igloos.any(func(q): return fpos(q[0]).distance_to(p) < d)


func walkable(p: Vector2) -> bool:
	if field:
		return field.at(floori(p.x / Field.FC), floori(p.y / Field.FC)) == 1
	return is_floor(cell_of(p))


## 벽 속 막기: 필드 벽은 얇은 테두리 선이라, 빠르게 부딪히거나 테두리 바깥 바닥 칸에 서면 벽 속으로 들어갈 수 있어요.
## 움직이는 것(플레이어·몬스터·용병·소환수)이 매 프레임 처음에 불러요: 중심이 벽 칸이면 마지막 바닥 자리로 되돌리고,
## 바닥이면 그 자리를 새 안전 자리로 돌려줘요.
## 벽 속 막기용 너그러운 판정: 필드 벽 선은 매끈하게 다듬어서 마스크와 한 칸쯤 어긋나요.
## 바로 옆(8px) 칸에 바닥이 있으면 바닥으로 쳐요 — 안 그러면 벽에 붙은 자리에서 계속 되돌려져 끼어요.
func walkable_loose(p: Vector2) -> bool:
	if walkable(p):
		return true
	if not field:
		return false
	var s := float(Field.FC) * 1.5
	for o in [Vector2(s, 0), Vector2(-s, 0), Vector2(0, s), Vector2(0, -s), Vector2(s, s), Vector2(-s, s), Vector2(s, -s), Vector2(-s, -s)]:
		if walkable(p + o):
			return true
	return false


func keep_out(b: Node2D, safe: Vector2) -> Vector2:
	if walkable_loose(b.position):
		return b.position
	if safe == Vector2.INF:   # 처음부터 벽 속에서 태어났어요 (둥지 새끼 등): 가장 가까운 바닥으로
		safe = near_walkable(b.position)
	if safe != Vector2.INF:
		b.position = safe
		if b is CharacterBody2D:
			b.velocity = Vector2.ZERO
		b.reset_physics_interpolation()
	return safe


func path(from: Vector2, to: Vector2, climb := false, half := 14.0) -> PackedVector2Array:
	half = maxf(half, 14.0)
	# 닫힌 관문(bars) 바로 옆은 길찾기에서 막힌 칸이에요. 거기 서 있거나 거기를 누르면 같은 쪽의 가까운 열린 칸에서 길을 찾아요
	if walkable(to) and _clear_wide(from, to, half) and not _shut(from, to):   # 앞이 트여 있으면 바로 걸어가요 (칸 단위 길찾기는 좁은 틈을 막힌 길로 봐서, 용병만 지나가고 영웅은 못 지나갔어요)
		return PackedVector2Array([to])
	var a := cell_of(from)
	var b := cell_of(to)
	if not is_floor(a) or astar.is_point_solid(a):
		a = _near_cell(from, a)
		if field and not _clear_wide(from, center_of(a), 14.0):   # 곧장 못 가는 구석: 빠져나오는 길부터
			var o := _escape(from)
			if o.size() > 0:
				o.append_array(path(o[o.size() - 1], to, climb, half))
				return o
	if not is_floor(b) or astar.is_point_solid(b):
		b = _near_cell(to, b)
	var pts := astar.get_point_path(a, b, true)
	if pts.size() > 0 and walkable(to) and (bars.is_empty() or cell_of(pts[pts.size() - 1]) == b):   # 닫힌 관문 너머를 누르면 관문 앞까지만 가요
		pts[pts.size() - 1] = to
	var out := _smooth(from, pts, half)
	if not ledges.is_empty() and (kind_at(from) == Height.K_TOP or (climb and kind_at(to) == Height.K_TOP)):
		var c := _cut(from, to, climb, _plen(from, out) if not out.is_empty() else INF)
		if not c.is_empty():
			return c
	return out


## 길 곧게 펴기: 칸 가운데를 하나하나 밟지 않고, 벽에 안 막히는 가장 먼 점으로 바로 가요.
## (서 있는 칸 가운데로 되돌아가는 점도 빠져서, 꾹 눌러 이동할 때 위아래로 흔들리지 않아요)
func _smooth(from: Vector2, pts: PackedVector2Array, half := 14.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var cur := from
	var i := 0
	var n := pts.size()
	while i < n:
		var j := i
		while j + 1 < n and _clear_wide(cur, pts[j + 1], half):
			j += 1
		out.append(pts[j])
		cur = pts[j]
		i = j + 1
	return out


## 닫힌 관문이 사이에 있는지. bars = 닫힌 관문의 창살 자리 (world._build_gate 가 넣고, 열리면 비워요)
var bars: Array[Rect2] = []
func _shut(a: Vector2, b: Vector2) -> bool:
	for r0 in bars:
		var r := r0.grow(8.0)   # 창살에 몸이 닿은 자리(약 12)는 밖으로 쳐요
		if r.has_point(a) or r.has_point(b):
			return true
		# 네모를 지나는 선은 두 대각선 중 하나를 꼭 지나요
		if Geometry2D.segment_intersects_segment(a, b, r.position, r.end) != null or Geometry2D.segment_intersects_segment(a, b, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y)) != null:
			return true
	return false


## 몸통 폭(양옆 half)까지 벽에 안 걸리는지
func _clear_wide(a: Vector2, b: Vector2, half := 14.0) -> bool:
	if not line_clear(a, b):
		return false
	var nrm := (b - a).orthogonal().normalized() * half
	return line_clear(a + nrm, b + nrm) and line_clear(a - nrm, b - nrm)


## 곧장 걸어갈 수 있는지 (몸 반지름 r). 가는 선만 보면 계단 귀퉁이에 몸이 걸려요
## 이미 벽에 붙어 있을 때는 첫 걸음을 빼고 봐요 (벽에서 떨어지는 쪽은 바로 걸어요)
func walk_clear(a: Vector2, b: Vector2, r: float) -> bool:
	if not line_clear(a, b):
		return false
	var d := b - a
	var l := d.length()
	if l < r * 2.0:
		return true
	return _clear_wide(a + d * (r / l), b - d * (r / l), r + 1.0)


## 이 자리에서 가장 가까운 바닥 점 (빙 둘러 넓혀 가며 찾아요). 400px 안에 없으면 INF
func near_walkable(p: Vector2) -> Vector2:
	if walkable(p):
		return p
	for r in range(16, 416, 16):
		for i in 24:
			var q := p + Vector2.from_angle(TAU * i / 24.0) * r
			if walkable(q) and walkable(q + Vector2(10, 0)) and walkable(q - Vector2(10, 0)) and walkable(q + Vector2(0, 10)) and walkable(q - Vector2(0, 10)):
				return q
	return Vector2.INF


## 길찾기 칸이 아닌 좁은 자리(벽 옆·단 귀퉁이)에서: 벽 너머가 아니라, 바로 걸어갈 수 있는 가장 가까운 칸
func _near_cell(p: Vector2, c: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bd := INF
	for oy in range(-2, 3):
		for ox in range(-2, 3):
			var q := c + Vector2i(ox, oy)
			if is_floor(q) and not astar.is_point_solid(q):
				var d := p.distance_squared_to(center_of(q))
				if d < bd and line_clear(p, center_of(q)) and not _shut(p, center_of(q)):
					bd = d
					best = q
	return best if best.x >= 0 else nearest_floor(c)


func nearest_floor(c: Vector2i) -> Vector2i:
	for r in range(0, 12):
		for oy in range(-r, r + 1):
			for ox in range(-r, r + 1):
				var q := c + Vector2i(ox, oy)
				if is_floor(q):
					return q
	return rooms[0].get_center()


## 두 점 사이가 벽에 막혔는지 (시야·직선 이동 확인)
func line_clear(a: Vector2, b: Vector2) -> bool:
	var d := a.distance_to(b)
	var n := int(d / _dot) + 1
	if field:   # 길찾기가 아주 많이 불러서 함수 호출 없이 바로 읽어요 (walkable 과 같은 판정)
		var m := field.a
		var cw := field.cw
		var ch := field.ch
		var st := (b - a) / (n * float(Field.FC))
		var q := a / float(Field.FC)
		for i in n + 1:
			var x := floori(q.x)
			var y := floori(q.y)
			if x < 0 or y < 0 or x >= cw or y >= ch or m[y * cw + x] != 1:
				return false
			q += st
		return true
	for i in n + 1:
		if not walkable(a.lerp(b, float(i) / n)):
			return false
	return true


func random_point_in(r: Rect2i, margin: int = 1) -> Vector2:
	var c := Vector2i(rng.randi_range(r.position.x + margin, r.end.x - 1 - margin),
		rng.randi_range(r.position.y + margin, r.end.y - 1 - margin))
	return center_of(c) + Vector2(rng.randf_range(-12, 12), rng.randf_range(-12, 12))


## 바닥 그림 (작은 해상도로 그린 뒤 PIX 배 키움)
func build_floor_image(act_def: Dictionary) -> Image:
	var cs := TILE / PIX   # 타일 하나 = 12픽셀
	var img := Image.create_empty(w * cs, h * cs, false, Image.FORMAT_RGBA8)
	var fl: Array = act_def.get("floor", ["#3a322d", "#463c35"])
	var f0 := Color.html(str(fl[0]))
	var f1 := Color.html(str(fl[1]))
	var wall := Color.html(str(act_def.get("wall", "#141010")))
	var face := f0.darkened(0.45)
	var noise := FastNoiseLite.new()
	noise.seed = rng.seed
	noise.frequency = 0.035
	var crack := FastNoiseLite.new()
	crack.seed = rng.seed + 7
	crack.noise_type = FastNoiseLite.TYPE_CELLULAR
	crack.frequency = 0.06
	crack.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	for py in img.get_height():
		for px in img.get_width():
			var c := Vector2i(px / cs, py / cs)
			var col: Color
			if is_floor(c):
				var n := (noise.get_noise_2d(px, py) + 1.0) * 0.5
				col = f0.lerp(f1, n)
				var k := crack.get_noise_2d(px, py)
				if k > -0.06 and k < 0.0:
					col = col.darkened(0.35)
				var j := float(((px * 73856093) ^ (py * 19349663)) & 255) / 255.0
				if j > 0.985:
					col = col.lightened(0.18)
				elif j < 0.04:
					col = col.darkened(0.12)
			else:
				# 바닥 바로 위쪽 벽은 앞면(쿼터뷰 높이감)
				var below := Vector2i(c.x, (py + cs) / cs)
				var below2 := Vector2i(c.x, (py + cs * 2) / cs)
				if is_floor(below) and (py % cs) >= cs / 3:
					col = face.lerp(wall, float(py % cs) / cs * 0.4)
					if py % 4 == 0:
						col = col.darkened(0.25)
				elif is_floor(below) or is_floor(below2):
					col = wall.lightened(0.06)
				else:
					col = wall
			img.set_pixel(px, py, col)
	return img
