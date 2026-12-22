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


const TOWN_BLOCKS := [
	[1200, 612, 215, 120],    # 상점
	[1300, 905, 205, 125],    # 파란 지붕 집
	[470, 952, 170, 130],     # 빨간 지붕 집
	[1375, 1110, 55, 55],     # 우물
	[1225, 1262, 75, 60],     # 수레
	[1350, 1228, 60, 50],     # 장작
	[1100, 1280, 65, 60],     # 상자
	[770, 600, 60, 50],       # 통
	[900, 940, 42, 34],       # 화톳불
	[1380, 1320, 16, 24], [420, 720, 16, 24], [1450, 1200, 16, 24],   # 마을 안 나무 줄기
]


func make_town() -> void:
	w = 38
	h = 38
	grid.resize(w * h)
	grid.fill(0)
	rooms.clear()
	town_c = Vector2(w, h) * TILE * 0.5
	var walk_r := 652.0 - 20.0
	for y in h:
		for x in w:
			var p := center_of(Vector2i(x, y))
			var dx := (p.x - town_c.x) / walk_r
			var dy := (p.y - town_c.y) / (walk_r * 0.92)
			var inside := dx * dx + dy * dy <= 1.0
			if absf(p.x - town_c.x) < 50 and p.y < town_c.y and p.y > town_c.y - 670:
				inside = true   # 북문으로 나가는 길
			if inside:
				grid[y * w + x] = 1
	# 대장간 건물 자리 (웹판 blocks: x 362~754, y 392~504)
	var blocks: Array = [Rect2(town_pos(Vector2(362, 392)), Vector2(392, 112))]
	# 건물·소품 자리 (웹판 좌표 [발밑 x, 발밑 y, 반폭, 깊이]) — tools/town_tiles.gd 배치와 같아요
	for b in TOWN_BLOCKS:
		blocks.append(Rect2(town_pos(Vector2(b[0] - b[2], b[1] - b[3])), Vector2(b[2] * 2, b[3])).grow(6))
	for y in h:
		for x in w:
			for r in blocks:
				if (r as Rect2).has_point(center_of(Vector2i(x, y))):
					grid[y * w + x] = 0
	rooms.append(Rect2i(cell_of(town_c) - Vector2i(3, 3), Vector2i(7, 7)))
	_build_astar()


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
			var n := 0
			for j in sub:
				for i in sub:
					n += f.at(x * sub + i, y * sub + j)
			if n >= sub * sub - 4:             # 거의 다 바닥인 칸만 길찾기에 써요 (벽에 안 붙게)
				grid[y * w + x] = 1
	rooms.clear()
	for rm in f.rooms:
		var c := cell_of(fpos(Vector2(rm.cx, rm.cy)))
		rooms.append(Rect2i(c - Vector2i(6, 6), Vector2i(13, 13)))
	_build_astar()
	if not f.hz.is_empty():   # 높은 단이 있는 맵: 얇은 가장자리(16px)를 건너뛰지 않게 촘촘히 재요
		_dot = 9.0
		_build_ledges()


# ------------------------------------------------------------------ 높이 (규칙은 scripts/height.gd)
var _dot := TILE * 0.4      # 직선 검사 간격
var ledges: Array = []      # 뛰어내릴 수 있는 자리 [단 번호, 위쪽 자리, 아래쪽 자리, 남쪽인지]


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


## 땅 높이 px
func ground(p: Vector2) -> float:
	if field == null or field.hz.is_empty():
		return 0.0
	var k := _hi(p)
	return float(field.hz[k]) if k >= 0 else 0.0


## 이 자리가 몇 번째 단 위인지 (-1 = 단 위가 아님)
func ter_of(p: Vector2) -> int:
	if kind_at(p) != Height.K_TOP:
		return -1
	for i in field.ters.size():
		var t: Dictionary = field.ters[i]
		if Rect2(t.i0, t.j0, t.w, t.h).has_point(p / TILE):
			return i
	return -1


## 둘레 r 안이 모두 같은 높이의 평평한 바닥인지 (상자·거미줄 등을 놓는 자리)
func even(p: Vector2, r: float) -> bool:
	if field == null or field.hz.is_empty():
		return true
	var z := ground(p)
	for q in [0.0, 0.5, 1.0]:
		for i in 12:
			var o: Vector2 = p + Vector2.from_angle(TAU * i / 12.0) * r * float(q)
			if ground(o) != z or not kind_at(o) in [Height.K_NONE, Height.K_TOP]:
				return false
	return true


## 단 위 p 에서 dir 쪽 가장자리로 뛰어내리면 닿는 자리 (못 뛰면 INF). 뒤(북)쪽으로는 못 뛰어요
func ledge(p: Vector2, dir: Vector2, r := 22.0) -> Vector2:
	if dir.y > 0.5 and kind_at(p + Vector2(0, r)) == Height.K_CLIFF:
		var d := r
		while d < 130.0:
			var q := p + Vector2(0, d)
			if kind_at(q) == Height.K_NONE:
				q.y += 16.0
				return q if _land(q) else Vector2.INF
			d += 8.0
	if absf(dir.x) > 0.5:
		var sx := signf(dir.x)
		if kind_at(p + Vector2(sx * r, 0)) == Height.K_RIM:
			var d := r
			while d < 80.0:
				if kind_at(p + Vector2(sx * d, 0)) == Height.K_NONE:
					var q := p + Vector2(sx * (d + 18.0), Height.LV)   # 옆은 한 단만큼 화면 아래로 떨어져요
					return q if _land(q) else Vector2.INF
				d += 8.0
	return Vector2.INF


## 몸(반지름 r)이 다 들어가는 평평한 자리인지: 벽·절벽·계단에 안 걸치고, 높이가 모두 같은 바닥
func roomy(p: Vector2, r: float) -> bool:
	if not walkable(p):
		return false
	var hi := field != null and not field.hz.is_empty()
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
	for o in [Vector2.ZERO, Vector2(14, 0), Vector2(-14, 0), Vector2(0, 12), Vector2(0, -6)]:
		if not walkable(q + o) or kind_at(q + o) != Height.K_NONE:
			return false
	return true


## 절벽 아래 p 에서 기어오르면 닿는 단 위 자리 (거미만. 못 오르면 INF)
func climb_to(p: Vector2, dir: Vector2, r := 26.0) -> Vector2:
	if dir.y > -0.5 or kind_at(p + Vector2(0, -r)) != Height.K_CLIFF:
		return Vector2.INF
	var d := r
	while d < 130.0:
		var q := p + Vector2(0, -d)
		if kind_at(q) == Height.K_TOP:
			q.y -= 18.0
			return q if walkable(q) and walkable(q + Vector2(14, 0)) and walkable(q - Vector2(14, 0)) else Vector2.INF
		d += 8.0
	return Vector2.INF


func _build_ledges() -> void:
	ledges.clear()
	var F := float(Field.FC)
	for i in field.ters.size():
		var t: Dictionary = field.ters[i]
		for tx in range(t.i0, t.i0 + t.w):
			var y: float = (t.j0 + t.h) * TILE - F * 0.5
			while y > t.j0 * TILE and kind_at(Vector2((tx + 0.5) * TILE, y)) != Height.K_TOP:
				y -= F
			_add_ledge(i, Vector2((tx + 0.5) * TILE, y + F * 0.5 - 14.0), Vector2.DOWN)
		for ty in range(t.j0, t.j0 + t.h):
			for s in [-1.0, 1.0]:
				var x: float = t.i0 * TILE + F * 0.5 if s < 0 else (t.i0 + t.w) * TILE - F * 0.5
				while x > t.i0 * TILE and x < (t.i0 + t.w) * TILE and kind_at(Vector2(x, (ty + 0.5) * TILE)) != Height.K_TOP:
					x -= s * F
				_add_ledge(i, Vector2(x + s * (F * 0.5 - 14.0), (ty + 0.5) * TILE), Vector2(s, 0))


func _add_ledge(i: int, a: Vector2, dir: Vector2) -> void:
	var b := ledge(a, dir)
	if b != Vector2.INF:
		ledges.append([i, a, b, dir.y > 0.5])


## 계단으로 도는 길보다 뛰어내리기(거미는 기어오르기)가 짧으면 그 길. 없으면 빈 배열
func _cut(from: Vector2, to: Vector2, climb: bool, best: float) -> PackedVector2Array:
	var tf := ter_of(from)
	var tt := ter_of(to)
	if tf == tt or (tf < 0 and not climb):
		return PackedVector2Array()
	var pick: Array = []
	var bd := best - 40.0
	for l in ledges:
		if tf >= 0 and l[0] == tf:
			var d: float = from.distance_to(l[1]) + 40.0 + (l[2] as Vector2).distance_to(to)
			if d < bd and line_clear(from, l[1]):
				bd = d
				pick = [l[1], l[2]]
		elif tf < 0 and l[0] == tt and l[3]:
			var d: float = from.distance_to(l[2]) + 90.0 + (l[1] as Vector2).distance_to(to)
			if d < bd and line_clear(l[1], to):
				bd = d
				pick = [l[2], l[1]]
	if pick.is_empty():
		return PackedVector2Array()
	var out := PackedVector2Array()
	if tf < 0:
		out = path(from, pick[0])
		out.append(pick[1])
		out.append(to)
	else:
		out = PackedVector2Array(pick)
		out.append_array(path(pick[1], to))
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


func path(from: Vector2, to: Vector2, climb := false) -> PackedVector2Array:
	if walkable(to) and _clear_wide(from, to) and not _shut(from, to):   # 앞이 트여 있으면 바로 걸어가요 (칸 단위 길찾기는 좁은 틈을 막힌 길로 봐서, 용병만 지나가고 영웅은 못 지나갔어요)
		return PackedVector2Array([to])
	var a := cell_of(from)
	var b := cell_of(to)
	if not is_floor(a):
		a = _near_cell(from, a)
	if not is_floor(b):
		b = _near_cell(to, b)
	var pts := astar.get_point_path(a, b, true)
	if pts.size() > 0:
		pts[pts.size() - 1] = to if walkable(to) else pts[pts.size() - 1]
	var out := _smooth(from, pts)
	if not ledges.is_empty() and (kind_at(from) == Height.K_TOP or (climb and kind_at(to) == Height.K_TOP)):
		var c := _cut(from, to, climb, _plen(from, out) if not out.is_empty() else INF)
		if not c.is_empty():
			return c
	return out


## 길 곧게 펴기: 칸 가운데를 하나하나 밟지 않고, 벽에 안 막히는 가장 먼 점으로 바로 가요.
## (서 있는 칸 가운데로 되돌아가는 점도 빠져서, 꾹 눌러 이동할 때 위아래로 흔들리지 않아요)
func _smooth(from: Vector2, pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var cur := from
	var i := 0
	var n := pts.size()
	while i < n:
		var j := i
		while j + 1 < n and _clear_wide(cur, pts[j + 1]):
			j += 1
		out.append(pts[j])
		cur = pts[j]
		i = j + 1
	return out


## 바닥인데 막아 둔 칸(닫힌 관문·봉인)이 사이에 있는지
func _shut(a: Vector2, b: Vector2) -> bool:
	var n := int(a.distance_to(b) / (TILE * 0.4)) + 1
	for i in n + 1:
		var c := cell_of(a.lerp(b, float(i) / n))
		if is_floor(c) and astar.is_point_solid(c):
			return true
	return false


## 몸통 폭(양옆 14)까지 벽에 안 걸리는지
func _clear_wide(a: Vector2, b: Vector2) -> bool:
	if not line_clear(a, b):
		return false
	var nrm := (b - a).orthogonal().normalized() * 14.0
	return line_clear(a + nrm, b + nrm) and line_clear(a - nrm, b - nrm)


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
				if d < bd and line_clear(p, center_of(q)):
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
