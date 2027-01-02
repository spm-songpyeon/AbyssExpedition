class_name Field
extends RefCounted
const Height = preload("res://scripts/height.gd")   # class_name 을 쓰면 PC판 뼈대가 바뀌어서 이렇게 불러요
## 웹판 "열린 필드" 맵 (reference/web/map-code.js 이식, docs/map-generation.md 참고)
## genRooms → openShapes → openMask 순서와 수식을 그대로 옮겼어요.
## 좌표 단위는 웹판 월드 픽셀. 마스크는 8px 칸(FC), 1 = 걸을 수 있는 바닥.
## 게임 연결: world.gd 가 FIELD_DECORS 막에서 이 맵을 쓰고, 바닥은 shaders/field.gdshader 가 그려요.

## 방 한 칸의 크기 배율: 1막만 0.7 (가로·세로 30% 작게 → 걷는 거리 30% 줄이기), 다른 막은 1.0 (한 칸 1500).
## 방 안 크기(R)·구멍·통로 폭·벽 두께·벽 휘어짐도 같은 비율로 줄여요. 몹 수는 방마다 그대로라 1막은 그만큼 빽빽해져요.
## 보스·중간 보스 싸움터는 1막도 줄이지 않아요. _gen_rooms 가 막에 맞춰 정해요
const A1_S := 0.7
var S := 1.0
var OCS := 1500.0
var OHF := 750.0
const FC := 8
const FWH := 64

## 막별 색표 (웹판 FTH 그대로)
const FTH := {
	"cave": {"moss": [70, 84, 44], "soil": [92, 52, 40], "fl": [[58, 46, 40], [76, 60, 50]], "cob": 13,
		"face": [[92, 80, 74], [52, 46, 46]], "vein": [255, 120, 40], "top": [48, 40, 40], "rim": [110, 94, 82],
		"spk": [255, 150, 70], "bfl": [[60, 50, 70], [80, 66, 94]], "bspk": [210, 110, 255]},
	"castle": {"moss": [66, 78, 52], "soil": [78, 64, 52], "fl": [[78, 80, 90], [96, 98, 108]], "tile": 32,
		"face": [[110, 92, 78], [66, 56, 52]], "top": [40, 40, 46], "cobT": 1, "rim": [120, 112, 104]},
	"hell": {"fl": [[58, 36, 32], [74, 46, 38]], "lava": 1, "face": [[78, 46, 36], [44, 26, 22]],
		"vein": [255, 110, 30], "top": [52, 18, 8], "voidc": 1, "rim": [130, 76, 52]},
	"desert": {"fl": [[200, 154, 100], [216, 172, 118]], "dune": 1, "face": [[176, 126, 80], [140, 98, 60]],
		"top": [120, 80, 52], "rim": [226, 186, 134]},
	"ice": {"moss": [104, 116, 136], "soil": [214, 226, 240], "fl": [[150, 166, 188], [178, 194, 214]],
		"face": [[130, 180, 214], [50, 82, 122]], "top": [24, 32, 52], "rim": [226, 242, 255]},
}

var decor := "cave"
var th: Dictionary = {}
var rooms: Array = []        # 방: Dictionary (cx, cy, gx, gy, R, safe, camp, boss, midb, holes, doors ...)
var edges: Array = []        # [i, j, wide]
var doors: Array = []
var cell := {}               # "gx,gy" -> 방
var ops := {}                # "gx,gy|gx,gy" -> {w, c}
var bounds := Rect2()
# 마스크
var x0 := 0
var y0 := 0
var cw := 0
var ch := 0
var a := PackedByteArray()
var br: Dictionary = {}      # 보스방 {cx, cy, R, sq}
## 높이 (scripts/height.gd): 높은 단이 있는 막만. 비어 있으면 평평한 맵
var hz := PackedByteArray()  # 칸마다 땅 높이 (HU = 2px 눈금)
var hk := PackedByteArray()  # 칸마다 종류 (Height.K_*)
var ters: Array = []         # 높은 덩어리: {i0, j0, w, h (칸), st: [[시작, 폭] 칸 …], z 위 층, base 밑 층, hill 언덕 번호}. 48px 칸 기준. 위에 쌓은 것이 뒤에 와요
var _sd := 0

var _rs := 0                 # seeded() 상태
var camp_smithy := true      # 상점(수상한 상인)이 있는지
var fate := false            # 운명의 제단 방 하나 (tut 도 함께 켜서 언덕·구멍 없이 매끈하게)
var tut := false             # 튜토리얼: 방 5개를 한 줄로 (시작 → 몹·제단 → 몹·상점 → 모닥불 → 보스)


# ------------------------------------------------------------------ 웹판 난수·노이즈 (값이 같아야 모양이 같아요)
static func _u32(v: int) -> int:
	return v & 0xFFFFFFFF


static func _i32(v: int) -> int:
	v &= 0xFFFFFFFF
	return v - 0x100000000 if v >= 0x80000000 else v


static func _imul(p: int, q: int) -> int:
	return _i32(_i32(p) * _i32(q))


## fh(x,y): 정수 해시 → 0~1. JS의 |0, >>>, 실수 곱셈 반올림까지 똑같이 흉내 내요.
static func fh(x: float, y: float) -> float:
	var h: int = int(x) * 374761393 + int(y) * 668265263
	var u := _u32(h)
	var s := u - 0x100000000 if u >= 0x80000000 else u
	var h1: int = _i32(s ^ (u >> 13))
	var p: int = int(float(h1) * 1274126177.0)
	var u2 := _u32(p)
	return float(_u32(u2 ^ (u2 >> 16))) / 4294967296.0


static func fvn(x: float, y: float, s: float) -> float:
	x /= s
	y /= s
	var xi := floorf(x)
	var yi := floorf(y)
	var xf := x - xi
	var yf := y - yi
	var u := xf * xf * (3.0 - 2.0 * xf)
	var v := yf * yf * (3.0 - 2.0 * yf)
	var p := fh(xi, yi)
	var q := fh(xi + 1, yi)
	var r := fh(xi, yi + 1)
	var t := fh(xi + 1, yi + 1)
	return p + (q - p) * u + (r - p) * v + (p - q - r + t) * u * v


## 셀룰러(자갈) 무늬: [가장자리까지 거리, 셀 id, 중심 거리/크기]
static func fcob(x: float, y: float, sz: float) -> Vector3:
	var ix := floorf(x / sz)
	var iy := floorf(y / sz)
	var f1 := 1e9
	var f2 := 1e9
	var id := 0.0
	for j in range(-1, 2):
		for i in range(-1, 2):
			var cx := ix + i
			var cy := iy + j
			var px := (cx + 0.2 + fh(cx, cy) * 0.6) * sz
			var py := (cy + 0.2 + fh(cy, cx + 7) * 0.6) * sz
			var d := Vector2(x - px, y - py).length()
			if d < f1:
				f2 = f1
				f1 = d
				id = fh(cx * 3, cy * 5)
			elif d < f2:
				f2 = d
	return Vector3(f2 - f1, id, f1 / sz)


## 웹판 seeded() (mulberry32)
func _seed(s: int) -> void:
	_rs = _i32(s)


func _rnd() -> float:
	_rs = _i32(_rs + 0x6D2B79F5)
	var t := _imul(_rs ^ (_u32(_rs) >> 15), 1 | _rs)
	t = _i32(_i32(t + _imul(t ^ (_u32(t) >> 7), 61 | t)) ^ t)
	return float(_u32(t ^ (_u32(t) >> 14))) / 4294967296.0


func _rs_range(p: float, q: float) -> float:
	return p + _rnd() * (q - p)


func _ri(n: int) -> int:
	return int(_rnd() * n)


func _shuffle(arr: Array) -> Array:
	# 웹판 [...a].sort(() => rnd() - .5) 와 비슷하게 섞기 (모양에는 영향 없음)
	var out := arr.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := _ri(i + 1)
		var tmp = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


static func _k(x: int, y: int) -> String:
	return "%d,%d" % [x, y]


# ------------------------------------------------------------------ 1. 레이아웃 (genRooms)
func generate(act_i: int, act_def: Dictionary, diff: int, ep: int, seed_v: int) -> void:
	begin(act_i, act_def, diff, ep, seed_v)
	while not step(0):
		pass


# ---------------------------------------------------------------- 나눠 만들기
## 웹판은 뒤에서 따로 일하는 기능(스레드)이 없어서, 맵을 한 번에 만들면 몇 초 멈춰요.
## begin() 뒤 step(예산 마이크로초)를 화면마다 부르면 그만큼만 하고 돌아와요. 다 되면 true.
## (예산 0 = 끝까지 한 번에). 결과는 generate()와 똑같아요. 벽 선(segs)까지 만들어 둬요.
var progress := 0.0           # 0~1 (로딩 화면 막대)
var segs := PackedVector2Array()
var _ph := 0                  # 단계
var _pk := 0                   # 단계 안 위치
var _m := {}                  # 단계 사이에 넘기는 값들
const PH_END := 13
const PH_PROG := [0.0, 0.02, 0.1, 0.4, 0.44, 0.46, 0.5, 0.74, 0.79, 0.84, 0.88, 0.9, 0.95, 1.0]
signal _go                    # 6단계(높은 지형)를 쉬었다 이어 할 때
var _t6 := 0
var _b6 := 0
# 바닥 그림용 (world._build_field_floor): 여기서 미리 만들어 두면 막에 들어갈 때 안 멈춰요
var fd := PackedByteArray()      # 바닥 = 255 · 벽 = 0 · 5막 크레바스 = 128
var cd := PackedByteArray()      # 벽 앞면에서 떨어진 거리 (천장 그림자). 안 쓰는 막은 비어 있어요
var hole_k := PackedInt32Array() # 5막 크레바스 칸
var igloos: Array = []           # 5막 얼음집 [가운데(월드 px), 무너진 것인지]
var ig_k := PackedInt32Array()   # 얼음집이 선 칸: 못 지나가지만 바닥으로 그려요
const CEILS := ["cave", "castle", "ice", "desert"]   # 천장 그림자가 있는 막 (world.FIELD_SKIN 의 ceil_dark)
const CEIL_N := 14               # 벽 앞면 높이 (칸) = wallh 112 / FC 8


func begin(act_i: int, act_def: Dictionary, diff: int, ep: int, seed_v: int) -> void:
	decor = str(act_def.get("decor", "cave"))
	th = FTH.get(decor, FTH.cave)
	_sd = seed_v * 31 + act_i * 7919 + 1
	_seed(_sd)
	_gen_rooms(act_i, act_def, diff, ep)
	_open_shapes(seed_v)
	_mask_setup()
	_ph = 1
	_pk = 0
	progress = 0.02


func done() -> bool:
	return _ph >= PH_END


func step(budget_us: int) -> bool:
	var t0 := Time.get_ticks_usec()
	while _ph < PH_END:
		var fin := false
		match _ph:
			1: fin = _st_warp(t0, budget_us)
			2:
				match int(_m.get("sub", 0)):
					0: fin = _st_cells(t0, budget_us)
					1: fin = _st_round(t0, budget_us)
					2: fin = _st_tall()
					3: fin = decor == "castle" or _st_round(t0, budget_us)
				if fin and int(_m.get("sub", 0)) < 3:
					_m.sub = int(_m.get("sub", 0)) + 1
					_pk = 0
					fin = false
			3: fin = _st_flood(t0, budget_us)
			4: fin = _st_trim(t0, budget_us)
			5: fin = _st_specks(t0, budget_us)
			6: fin = _st_build(t0, budget_us)
			7: fin = _st_hsegs(t0, budget_us)
			8: fin = _st_vsegs(t0, budget_us)
			9: fin = _st_floor(t0, budget_us)
			10: fin = _st_face(t0, budget_us)
			11: fin = _st_dist1(t0, budget_us)
			12:
				fin = _st_dist2(t0, budget_us)
				if fin:
					_shop_block()
		if fin:
			_ph += 1
			_pk = 0
		progress = PH_PROG[_ph] if fin else progress
		if budget_us > 0 and Time.get_ticks_usec() - t0 > budget_us:
			return _ph >= PH_END
	_m.clear()
	return true


func _over(t0: int, b: int) -> bool:
	return b > 0 and Time.get_ticks_usec() - t0 > b


## 막에 안 어울리는 몬스터를 다른 몬스터로 (acts.json 의 swap): 거미굴의 고블린 주술사 → 거미
## 뽑는 순서(난수)와 마릿수는 그대로라서 맵 모양·하던 원정의 저장은 안 바뀌어요
static func swapped(a: Dictionary, sp: Dictionary, room: int) -> Dictionary:
	var sw: Dictionary = a.get("swap", {})
	if sw.is_empty():
		return sp
	var out := {}
	for k in sp:
		var to: Array = sw.get(k, [k])
		for q in int(sp[k]):
			var t: String = to[(room + q) % to.size()]
			out[t] = int(out.get(t, 0)) + 1
	return out


## 몹 밀도 배율: 기본 MOB_K × 에피소드(0~4)마다 +12% × 난이도 쉬움 1.0 · 보통 1.2 · 어려움 1.45
const MOB_K := 1.0   # 모든 판 몹 수 기본 배율 (1.5 → 1.0: 방마다 몹이 너무 많아서 줄였어요). 한 마리 보상은 DB.MOB_XP · MOB_G
static func density(_ai: int, diff: int, ep: int) -> float:
	return MOB_K * [1.0, 1.2, 1.45][clampi(diff, 0, 2)] * (1.0 + 0.12 * clampi(ep, 0, 4))


func _gen_rooms(ai: int, act: Dictionary, diff: int, ep: int) -> void:
	S = A1_S if ai == 0 else 1.0
	OCS = 1500.0 * S
	OHF = OCS / 2.0
	if fate:   # 방 하나: 가운데 제단, 왼쪽에 상인 (world._build_camp_smithy 의 shop_at)
		rooms = [_mk(Vector2i(0, 0), 760, 640, {"safe": true, "shop": true, "shop_at": Vector2(-370, -30)})]
		edges = []
		return
	if tut:
		_tut_rooms(act)
		return
	# 맵 크기: 막마다 거의 같아요 (에피소드·난이도는 넓이가 아니라 몹 밀도로 어려워져요). 1막은 방 하나하나가 30% 작아요 (S)
	var total := 18 + (1 if ai >= 2 else 0) + _ri(3) - 1   # 전체 방 수 (야영지·보스방·채움 방 포함)
	var K := 11 + _ri(3) - 1                                # 길(나무 모양) 방 수
	# 길이 곧게 뻗는 정도: 판마다 무작위 → 일자에 가까운 맵부터 이리저리 갈라지는 맵까지 (ㄱ·ㄴ·ㄹ·T 모양)
	var straight := 0.2 + _rnd() * 0.65
	var D4 := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var cells: Array[Vector2i] = [Vector2i.ZERO]
	var idx := {_k(0, 0): 0}
	var adj: Array = [[]]
	var guard := 0
	var last := 0
	var last_d: Vector2i = D4[_ri(4)]
	while cells.size() < K and guard < 2000:
		guard += 1
		var c := _ri(cells.size())
		var dd := Vector2i.ZERO
		if _rnd() < straight and not idx.has(_k(cells[last].x + last_d.x, cells[last].y + last_d.y)):
			c = last   # 방금 만든 방에서 같은 쪽으로 이어 가요
			dd = last_d
		var cc := cells[c]
		if dd == Vector2i.ZERO:
			if adj[c].size() >= 3 and _rnd() < 0.8:
				continue
			var ds: Array = []
			for d in D4:
				if not idx.has(_k(cc.x + d.x, cc.y + d.y)):
					ds.append(d)
			if ds.is_empty():
				continue
			dd = ds[_ri(ds.size())]
		var n := cells.size()
		cells.append(cc + dd)
		idx[_k(cc.x + dd.x, cc.y + dd.y)] = n
		adj.append([c])
		adj[c].append(n)
		last = n
		last_d = dd
	var leaves: Array = []
	for i in cells.size():
		if adj[i].size() == 1:
			leaves.append(i)
	var st: int = leaves[_ri(leaves.size())] if leaves.size() > 0 else 0
	var dist: Array = []
	var par: Array = []
	for i in cells.size():
		dist.append(-1)
		par.append(-1)
	dist[st] = 0
	var q: Array = [st]
	while q.size() > 0:
		var u: int = q.pop_front()
		for v in adj[u]:
			if dist[v] < 0:
				dist[v] = dist[u] + 1
				par[v] = u
				q.append(v)
	var order: Array = range(cells.size())
	order.sort_custom(func(p, r): return dist[p] > dist[r])
	var F := -1
	var camp := Vector2i.ZERO
	var boss := Vector2i.ZERO
	for c in order:
		if c == st and cells.size() > 1:
			continue
		var cc: Vector2i = cells[c]
		for d in D4:
			var n1: Vector2i = cc + d
			if idx.has(_k(n1.x, n1.y)):
				continue
			var ds: Array = []
			for e in D4:
				var n2: Vector2i = n1 + e
				if not idx.has(_k(n2.x, n2.y)) and n2 != cc:
					ds.append(e)
			if ds.is_empty():
				continue
			var ee: Vector2i = ds[_ri(ds.size())]
			F = c
			camp = n1
			boss = n1 + ee
			break
		if F >= 0:
			break
	var path: Array = []
	var u2 := F
	while u2 >= 0:
		path.push_front(u2)
		u2 = par[u2]
	var mid_c := -1
	if path.size() > 2:
		mid_c = path[path.size() / 2]
	elif path.size() > 0 and path[-1] != st:
		mid_c = path[-1]
	var maxd := maxi(1, dist[F])
	var ids: Array = [st]
	for i in cells.size():
		if i != st:
			ids.append(i)
	var map := {}
	for k in ids.size():
		map[ids[k]] = k
	rooms.clear()
	var gpos: Array = []
	for c in ids:
		var g: Vector2i = cells[c]
		var is_s: bool = c == st
		var is_m: bool = c == mid_c
		var w := 560 if is_s else (760 if is_m else roundi(_rs_range(640, 860)))
		var h := 480 if is_s else (700 if is_m else roundi(_rs_range(560, 760)))
		rooms.append({"x": roundi(g.x * OCS + _rs_range(-40, 40) - w / 2.0), "y": roundi(g.y * OCS + _rs_range(-50, 50) - h / 2.0),
			"w": w, "h": h, "safe": is_s, "midb": is_m, "dd": float(dist[c]) / maxd, "deg": adj[c].size()})
		gpos.append(g)
	rooms.append(_mk(camp, 720, 560, {"safe": true, "camp": true}))
	rooms.append(_mk(boss, 980, 900, {"boss": true}))
	gpos.append(camp)
	gpos.append(boss)
	edges.clear()
	for u in cells.size():
		for v in adj[u]:
			if u < v:
				edges.append([map[u], map[v], false])
	var ci := rooms.size() - 2
	var bi := rooms.size() - 1
	edges.append([map[F], ci, false])
	edges.append([ci, bi, false])
	# 몬스터 예산 (스냅샷에는 안 쓰지만 순서를 맞추려고 난수를 똑같이 써요)
	var pool: Array = act.get("pool", [])
	var dens := density(ai, diff, ep)
	for i in rooms.size():
		var rm: Dictionary = rooms[i]
		if rm.get("safe", false) or rm.get("boss", false):
			continue
		var sp := {}
		if rm.midb:
			sp[str(act.get("mid", ""))] = 1
			rm["sp"] = sp
			continue
		var bud: float = (5 + rm.dd * 7 + ai * 2.5) * dens
		if rm.dd > 0.45 and _rnd() < 0.55:
			var _two := _rnd() < 0.35   # 예전엔 35% 확률로 2개였어요. 난수 순서를 맞추려고 뽑기만 하고, 소환 건물은 방마다 1개만
			sp[str(act.get("spawner", ""))] = 1
			bud -= 3 * sp[str(act.get("spawner", ""))]
		if ai == 0:
			bud *= DB.A1_MOB
		var _old := _shuffle(pool).slice(0, 2 + (1 if _rnd() < 0.4 else 0))   # 예전엔 방마다 2~3종류만. 이제 막의 몹 전체에서 한 마리씩 무작위로
		var types := pool
		while bud > 0 and types.size() > 0:
			var tc: Array = types[_ri(types.size())]
			sp[str(tc[0])] = int(sp.get(str(tc[0]), 0)) + 1
			bud -= float(tc[1])
		rm["sp"] = swapped(act, sp, i)
	rooms[bi]["sp"] = {str(act.get("boss", "")): 1}
	var alt: Array = []
	for i in range(1, rooms.size()):
		var r: Dictionary = rooms[i]
		if not r.get("midb", false) and not r.get("safe", false) and not r.get("boss", false) and r.deg == 1:
			alt.append(i)
	alt = _shuffle(alt).slice(0, _ri(3))
	for i in alt:
		rooms[i]["altar"] = true
	# 상점(수상한 상인) 방: 시작·야영지·중간 보스·보스·제단 방을 뺀 방 중 하나를 무작위로 (원정마다 같은 자리)
	var shp: Array = []
	for i in range(1, rooms.size()):
		var r: Dictionary = rooms[i]
		if not r.get("midb", false) and not r.get("safe", false) and not r.get("boss", false) and not r.get("altar", false):
			shp.append(i)
	if camp_smithy and not shp.is_empty():
		rooms[shp[absi(_i32(Game.run_seed * 31 + ai * 7919 + ep * 53 + diff * 17 + 4242)) % shp.size()]]["shop"] = true   # 다른 무작위 순서는 건드리지 않게 따로 뽑아요
	# 채움 방: 격자 사각형 안 빈 칸을 전부 채우고 넓은 통로로 이어요 → 열린 필드
	var occ := {}
	for k in gpos.size():
		occ[_k(gpos[k].x, gpos[k].y)] = k
	var gx0 := 1000000
	var gx1 := -1000000
	var gy0 := 1000000
	var gy1 := -1000000
	for g in gpos:
		gx0 = mini(gx0, g.x)
		gx1 = maxi(gx1, g.x)
		gy0 = mini(gy0, g.y)
		gy1 = maxi(gy1, g.y)
	var fill: Array = []
	var fill_pos: Array = []
	var near_boss := {}
	for d in D4:
		near_boss[_k(boss.x + d.x, boss.y + d.y)] = true
	var nfill := maxi(0, total - gpos.size())
	var tries := 0
	while fill.size() < nfill and tries < 400:
		tries += 1
		# 길 옆 빈칸 (보스방 바로 옆은 빼요: 보스방은 야영지로만 들어가요)
		var cand: Array = []
		# 이어질 수 있는 방 옆에만 (중간 보스·보스방은 채움 방과 이어지지 않아서, 그 옆에만 붙으면 외딴 방이 돼요)
		var srcs: Array = fill_pos.duplicate()
		for k3 in gpos.size():
			if not rooms[k3].get("midb", false) and not rooms[k3].get("boss", false):
				srcs.append(gpos[k3])
		for g in srcs:
			for d in D4:
				var n3: Vector2i = g + d
				var kk3 := _k(n3.x, n3.y)
				if not occ.has(kk3) and not near_boss.has(kk3) and not cand.has(n3):
					cand.append(n3)
		if cand.is_empty():
			break
		var pick: Vector2i = cand[_ri(cand.size())]
		var gx: int = pick.x
		var gy: int = pick.y
		occ[_k(gx, gy)] = -1
		if true:
			var _old := _shuffle(pool).slice(0, 2)   # 예전엔 2종류만. 이제 전체에서 무작위
			var types := pool
			var bud := (3 + ai * 1.5 + _rnd() * 3) * dens
			var sp := {}
			while bud > 0 and types.size() > 0:
				var tc: Array = types[_ri(types.size())]
				sp[str(tc[0])] = int(sp.get(str(tc[0]), 0)) + 1
				bud -= float(tc[1])
			fill.append(_mk(Vector2i(gx, gy), 800, 800, {"dd": 0.5, "filler": true, "sp": swapped(act, sp, fill.size() + 100)}))
			fill_pos.append(Vector2i(gx, gy))
	var ins := rooms.size() - 2
	var nF := fill.size()
	for e in edges:
		for qq in 2:
			if e[qq] >= ins:
				e[qq] += nF
	var camp_boss := rooms.slice(ins)
	rooms = rooms.slice(0, ins) + fill + camp_boss
	var gp: Array = gpos.slice(0, ins) + fill_pos + gpos.slice(ins)
	var key := {}
	for k in gp.size():
		key[_k(gp[k].x, gp[k].y)] = k
	var has := {}
	for e in edges:
		has["%d-%d" % [mini(e[0], e[1]), maxi(e[0], e[1])]] = true
	for k in rooms.size():
		var r: Dictionary = rooms[k]
		if r.get("midb", false) or r.get("boss", false):
			continue
		var g: Vector2i = gp[k]
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			var kk := _k(g.x + d.x, g.y + d.y)
			if not key.has(kk):
				continue
			var o: int = key[kk]
			var ro: Dictionary = rooms[o]
			if ro.get("midb", false) or ro.get("boss", false):
				continue
			var hk := "%d-%d" % [mini(k, o), maxi(k, o)]
			if not has.has(hk):
				has[hk] = true
				edges.append([k, o, true])


## 튜토리얼 길: 왼쪽에서 오른쪽으로 한 줄 (시작 → 거미·제단 → 상점 → 거미 떼 → 모닥불 → 보스). 구멍 없이 곧게
func _tut_rooms(act: Dictionary) -> void:
	rooms = [
		_mk(Vector2i(0, 0), 560, 480, {"safe": true}),
		_mk(Vector2i(1, 0), 700, 600, {"altar": true, "sp": {"cspider": 3}, "tut": 1}),
		_mk(Vector2i(2, 0), 700, 600, {"shop": true, "sp": {}}),
		_mk(Vector2i(3, 0), 760, 640, {"sp": {"cspider": 6}, "tut": 2}),
		_mk(Vector2i(4, 0), 720, 560, {"safe": true, "camp": true}),
		_mk(Vector2i(5, 0), 980, 900, {"boss": true, "sp": {str(act.get("boss", "")): 1}}),
	]
	edges = [[0, 1, false], [1, 2, false], [2, 3, false], [3, 4, false], [4, 5, false]]


func _mk(g: Vector2i, w: int, h: int, o: Dictionary) -> Dictionary:
	var r := {"x": roundi(g.x * OCS - w / 2.0), "y": roundi(g.y * OCS - h / 2.0), "w": w, "h": h, "dd": 1.0, "deg": 1,
		"safe": false, "midb": false}
	r.merge(o, true)
	return r


# ------------------------------------------------------------------ 2. 모양 (openShapes)
func _open_shapes(seed_v: int) -> void:
	doors.clear()
	cell.clear()
	ops.clear()
	for rm in rooms:
		var cx: float = rm.x + rm.w / 2.0
		var cy: float = rm.y + rm.h / 2.0
		rm["gx"] = roundi(cx / OCS)
		rm["gy"] = roundi(cy / OCS)
		rm["cx"] = rm.gx * OCS
		rm["cy"] = rm.gy * OCS
		cell[_k(rm.gx, rm.gy)] = rm
		var is_b: bool = rm.get("boss", false)
		var is_m: bool = rm.get("midb", false)
		# 보스·중간 보스 싸움터는 줄이지 않아요 (예전 크기 그대로). 칸보다 조금 커도 _cell 이 원/네모 안을 먼저 바닥으로 해요
		rm["R"] = 540 if is_b else (430 if is_m else 600 * S)
		rm["sq"] = false
		if (is_b or is_m) and (decor == "castle" or decor == "ice"):
			rm["sq"] = true
			rm["R"] = 560 if is_b else 450
		rm["doors"] = []
		_seed(absi(_i32(rm.gx * 977 + rm.gy * 131)) + seed_v % 1000000)
		var holes: Array = []
		var lavas: Array = []   # 3막: 밟을 수 있는 용암 자리 (벽이 아니에요. world.gd _build_haz 가 놓아요)
		if tut:
			pass
		elif decor == "ice" and not rm.safe and not is_b and not is_m:
			var n := 3 + int(_rnd() * 3)
			for k in n:
				var hor := _rnd() < 0.5
				var L := (360 + _rnd() * 380) * S
				var Tk := (100 + _rnd() * 50) * S
				var off := (-1.0 if _rnd() < 0.5 else 1.0) * (240 + _rnd() * 260) * S
				var al := (_rnd() - 0.5) * 500 * S
				holes.append({"rect": true, "x": rm.cx + al - L / 2 if hor else rm.cx + off - Tk / 2,
					"y": rm.cy + off - Tk / 2 if hor else rm.cy + al - L / 2, "w": L if hor else Tk, "h": Tk if hor else L})
		elif not rm.safe and not is_b and not is_m and not rm.get("shop", false):
			var hl := decor == "hell"
			var n := (1 if hl else 2) + int(_rnd() * 3)
			for k in n:
				var ang := _rnd() * 6.28
				var d := (220 + _rnd() * 330) * S
				(lavas if hl else holes).append({"x": rm.cx + cos(ang) * d, "y": rm.cy + sin(ang) * d, "r": ((90.0 if hl else 60.0) + _rnd() * (130.0 if hl else 90.0)) * S})
		elif rm.safe and not rm.get("camp", false) and decor != "hell":
			var ang := _rnd() * 6.28
			holes.append({"x": rm.cx + cos(ang) * 480 * S, "y": rm.cy + sin(ang) * 480 * S, "r": 90.0 * S})
		rm["holes"] = holes
		rm["lavas"] = lavas
	_pick_terraces()
	var hl := decor == "hell"
	var ds := decor == "desert"
	for e in edges:
		var i: int = e[0]
		var j: int = e[1]
		var wide: bool = e[2]
		var ra: Dictionary = rooms[i]
		var rb: Dictionary = rooms[j]
		var ar: bool = ra.get("boss", false) or ra.midb or rb.get("boss", false) or rb.midb
		_seed(i * 131 + j * 17 + 3)
		var o := {}
		if wide:
			o["w"] = 480 + _rnd() * 260 if hl else 900 + _rnd() * 400
		elif hl:
			o["w"] = 380.0 if ar else 340 + _rnd() * 200
		elif ar:
			o["w"] = 620.0
		elif ds:
			o["w"] = 900 + _rnd() * 420
		else:
			o["w"] = 620 + _rnd() * 560
		o["c"] = 0.0 if ar else (_rnd() - 0.5) * (500.0 if hl else 300.0)
		if decor == "ice" and not ar:
			o["w"] = 620 + _rnd() * 200 if wide else 360 + _rnd() * 160
			o["c"] = (_rnd() - 0.5) * 600
		o["w"] = float(o.w) * S   # 통로 폭·치우침도 방 크기에 맞춰 줄여요
		o["c"] = float(o.c) * S
		ops[_k(ra.gx, ra.gy) + "|" + _k(rb.gx, rb.gy)] = o
		ops[_k(rb.gx, rb.gy) + "|" + _k(ra.gx, ra.gy)] = o
		for rm in [ra, rb]:
			if rm.get("boss", false) or rm.midb:
				var ot: Dictionary = rb if rm == ra else ra
				var d := {"dx": signi(ot.gx - rm.gx), "dy": signi(ot.gy - rm.gy), "locked": rm.get("boss", false)}
				rm.doors.append(d)
				doors.append(d)
	var bx0 := 1e9
	var by0 := 1e9
	var bx1 := -1e9
	var by1 := -1e9
	for rm in rooms:
		bx0 = minf(bx0, rm.cx - OHF)
		bx1 = maxf(bx1, rm.cx + OHF)
		by0 = minf(by0, rm.cy - OHF)
		by1 = maxf(by1, rm.cy + OHF)
		if rm.get("boss", false):
			br = {"cx": rm.cx, "cy": rm.cy, "R": rm.R, "sq": rm.sq, "doors": rm.doors}
	bounds = Rect2(bx0 - 300, by0 - 300, bx1 - bx0 + 600, by1 - by0 + 600)


# ------------------------------------------------------------------ 3. 마스크 (buildField + openMask)
func _mask_setup() -> void:
	var M := 200
	x0 = floori((bounds.position.x - M) / FC) * FC
	y0 = floori((bounds.position.y - M) / FC) * FC
	cw = ceili((bounds.size.x + 2 * M) / FC)
	ch = ceili((bounds.size.y + 2 * M) / FC)
	a = PackedByteArray()
	a.resize(cw * ch)
	var ice := decor == "ice" or decor == "castle"   # 2막 성벽과 5막 미궁은 거의 곧게
	_m = {"TW": (230.0 if decor == "hell" else 120.0) * S, "WA": (60.0 if ice else 360.0) * S, "WB": (10.0 if ice else 70.0) * S}
	var arv := PackedFloat32Array()   # 보스·중간 보스 싸움터: cx, cy, R, 네모(1/0) 를 4개씩
	for r3 in rooms:
		if r3.get("boss", false) or r3.get("midb", false):
			arv.append_array([float(r3.cx), float(r3.cy), float(r3.R), 1.0 if r3.sq else 0.0])
	_m.arv = arv
	# 빠르게: 휘어짐(warp)은 4칸(32px)마다 계산해 사이를 직선 보간, 방/통로 찾기는 정수 키
	var cellv := {}
	for k in cell:
		var r2: Dictionary = cell[k]
		cellv[Vector2i(r2.gx, r2.gy)] = r2
	var opsv := {}
	for k in ops:
		var parts: PackedStringArray = (k as String).split("|")
		var pa := parts[0].split(",")
		var pb := parts[1].split(",")
		opsv[Vector4i(int(pa[0]), int(pa[1]), int(pb[0]), int(pb[1]))] = ops[k]
	_m.cellv = cellv
	_m.opsv = opsv
	var G := 4
	_m.gw = cw / G + 2
	_m.gh = ch / G + 2
	var WXg := PackedFloat32Array()
	var WYg := PackedFloat32Array()
	WXg.resize(_m.gw * _m.gh)
	WYg.resize(_m.gw * _m.gh)
	_m.WXg = WXg
	_m.WYg = WYg


## 1) 휘어짐 격자 (한 줄씩)
func _st_warp(t0: int, b: int) -> bool:
	var G := 4
	var gw: int = _m.gw
	var WA: float = _m.WA
	var WB: float = _m.WB
	var WXg: PackedFloat32Array = _m.WXg
	var WYg: PackedFloat32Array = _m.WYg
	while _pk < _m.gh:
		var gj := _pk
		var yy := y0 + gj * G * FC + FC / 2.0
		var n1 := _fvn_row(0.0, yy, 340.0, gw, G * FC)
		var n2 := _fvn_row(500.0, yy, 90.0, gw, G * FC)
		var n3 := _fvn_row(977.0, yy + 311, 340.0, gw, G * FC)
		var n4 := _fvn_row(0.0, yy + 500, 90.0, gw, G * FC)
		var k := gj * gw
		for gi in gw:
			WXg[k + gi] = (n1[gi] - 0.5) * WA + (n2[gi] - 0.5) * WB
			WYg[k + gi] = (n3[gi] - 0.5) * WA + (n4[gi] - 0.5) * WB
		_pk += 1
		if _over(t0, b):
			break
	_m.WXg = WXg
	_m.WYg = WYg
	return _pk >= _m.gh


## fvn 한 줄 (x0 + ox 부터 st 씩 n개): 격자 값은 격자가 바뀔 때만 새로 계산해요. 값은 fvn 과 똑같아요
func _fvn_row(ox: float, y: float, sz: float, n: int, st: int) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(n)
	y /= sz
	var yi := floorf(y)
	var yf := y - yi
	var v := yf * yf * (3.0 - 2.0 * yf)
	var last := INF
	var p := 0.0
	var q := 0.0
	var r := 0.0
	var t := 0.0
	for i in n:
		var x := (x0 + i * st + FC / 2.0 + ox) / sz
		var xi := floorf(x)
		if xi != last:
			if xi == last + 1.0:
				p = q
				r = t
			else:
				p = fh(xi, yi)
				r = fh(xi, yi + 1)
			q = fh(xi + 1, yi)
			t = fh(xi + 1, yi + 1)
			last = xi
		var xf := x - xi
		var u := xf * xf * (3.0 - 2.0 * xf)
		out[i] = p + (q - p) * u + (r - p) * v + (p - q - r + t) * u * v
	return out


## 2) 칸마다 바닥인지. 4×4칸 묶음이 통째로 벽이거나 바닥이면 한 번에 정하고, 가장자리만 한 칸씩 봐요 (결과는 같아요)
func _st_cells(t0: int, b: int) -> bool:
	var G := 4
	var gw: int = _m.gw
	var TW: float = _m.TW
	var WXg: PackedFloat32Array = _m.WXg
	var WYg: PackedFloat32Array = _m.WYg
	var cellv: Dictionary = _m.cellv
	var opsv: Dictionary = _m.opsv
	var arv: PackedFloat32Array = _m.arv
	var bw := (cw + G - 1) / G
	var n := bw * ((ch + G - 1) / G)
	var cnt := 0
	while _pk < n:
		var gj := _pk / bw
		var gi := _pk - gj * bw
		_pk += 1
		var v := _block(gi, gj, gw, OHF - TW, WXg, WYg, cellv, opsv, arv)
		if v != 0:
			for j in range(gj * G, mini(ch, gj * G + G)):
				for i in range(gi * G, mini(cw, gi * G + G)):
					if v == 1:
						a[j * cw + i] = 1
					else:
						_cell(i, j, G, gw, TW, WXg, WYg, cellv, opsv)
		cnt += 1
		if cnt >= 16:
			cnt = 0
			progress = 0.1 + 0.3 * float(_pk) / n
			if _over(t0, b):
				return _pk >= n
	return true


## 4×4칸 묶음: 0 모두 벽 · 1 모두 바닥 · -1 섞였을 수 있음 (한 칸씩 _cell 로)
func _block(gi: int, gj: int, gw: int, lim: float, WXg: PackedFloat32Array, WYg: PackedFloat32Array, cellv: Dictionary, opsv: Dictionary, arv: PackedFloat32Array) -> int:
	var xa := x0 + gi * 4 * FC + FC / 2.0
	var ya := y0 + gj * 4 * FC + FC / 2.0
	var xb := xa + 3 * FC
	var yb := ya + 3 * FC
	for k in range(0, arv.size(), 4):   # 싸움터에 걸치면 한 칸씩
		var l := arv[k + 2] * 1.02
		if xb >= arv[k] - l and xa <= arv[k] + l and yb >= arv[k + 1] - l and ya <= arv[k + 1] + l:
			return -1
	var k0 := gj * gw + gi
	var p := WXg[k0]
	var q := WXg[k0 + 1]
	var r := WXg[k0 + gw]
	var t := WXg[k0 + gw + 1]
	var wx0 := xa + minf(minf(p, q), minf(r, t)) - 0.01
	var wx1 := xb + maxf(maxf(p, q), maxf(r, t)) + 0.01
	p = WYg[k0]
	q = WYg[k0 + 1]
	r = WYg[k0 + gw]
	t = WYg[k0 + gw + 1]
	var wy0 := ya + minf(minf(p, q), minf(r, t)) - 0.01
	var wy1 := yb + maxf(maxf(p, q), maxf(r, t)) + 0.01
	var gx := roundi(wx0 / OCS)
	var gy := roundi(wy0 / OCS)
	var gx1 := roundi(wx1 / OCS)
	var gy1 := roundi(wy1 / OCS)
	if gx != gx1 or gy != gy1:
		for yy in range(gy, gy1 + 1):
			for xx in range(gx, gx1 + 1):
				if cellv.has(Vector2i(xx, yy)):
					return -1
		return 0
	var rm = cellv.get(Vector2i(gx, gy))
	if rm == null:
		return 0
	wx0 -= gx * OCS
	wx1 -= gx * OCS
	wy0 -= gy * OCS
	wy1 -= gy * OCS
	var sx := 0
	var sy := 0
	if wx0 > lim: sx = 1
	elif wx1 < -lim: sx = -1
	elif wx1 >= lim or wx0 <= -lim: return -1
	if wy0 > lim: sy = 1
	elif wy1 < -lim: sy = -1
	elif wy1 >= lim or wy0 <= -lim: return -1
	var mix := false
	if sx != 0:
		var v := _side_span(cellv, opsv, gx, gy, sx, 0, wy0, wy1)
		if v == 0: return 0
		mix = v < 0
	if sy != 0:
		var v := _side_span(cellv, opsv, gx, gy, 0, sy, wx0, wx1)
		if v == 0: return 0
		mix = mix or v < 0
	if mix or rm.get("boss", false) or rm.midb:
		return -1
	for hh in rm.holes:
		if hh.get("rect", false):
			if xb >= hh.x and xa <= hh.x + hh.w and yb >= hh.y and ya <= hh.y + hh.h:
				return -1
		else:
			var l: float = hh.r * 1.26
			if xb >= hh.x - l and xa <= hh.x + l and yb >= hh.y - l and ya <= hh.y + l:
				return -1
	return 1


## _sidev 를 t0~t1 구간으로: 1 모두 통로 · 0 모두 막힘 · -1 섞임
func _side_span(cellv: Dictionary, opsv: Dictionary, gx: int, gy: int, dx: int, dy: int, ta: float, tb: float) -> int:
	if not cellv.has(Vector2i(gx + dx, gy + dy)):
		return 0
	var o = opsv.get(Vector4i(gx, gy, gx + dx, gy + dy))
	if o == null:
		return 0
	var c: float = o.c
	var w: float = o.w / 2.0
	if ta > c - w and tb < c + w:
		return 1
	return 0 if tb < c - w or ta > c + w else -1


func _cell(i: int, j: int, G: int, gw: int, TW: float, WXg: PackedFloat32Array, WYg: PackedFloat32Array, cellv: Dictionary, opsv: Dictionary) -> void:
	var y := y0 + j * FC + FC / 2.0
	var gj := j / G
	var ty := float(j - gj * G) / G
	var x := x0 + i * FC + FC / 2.0
	var gi := i / G
	var tx := float(i - gi * G) / G
	var k00 := gj * gw + gi
	var dxw := lerpf(lerpf(WXg[k00], WXg[k00 + 1], tx), lerpf(WXg[k00 + gw], WXg[k00 + gw + 1], tx), ty)
	var dyw := lerpf(lerpf(WYg[k00], WYg[k00 + 1], tx), lerpf(WYg[k00 + gw], WYg[k00 + gw + 1], tx), ty)
	# 보스·중간 보스 싸움터: 칸 벽과 상관없이 원(성·얼음은 네모) 안은 늘 바닥 (방을 줄여도 싸움터는 예전 크기)
	# (빠르게: 싸움터 네모 밖은 바로 넘기고, 가장자리 근처에서만 울퉁불퉁 노이즈를 계산해요)
	var arv: PackedFloat32Array = _m.arv
	var ak := 0
	while ak < arv.size():
		var adx := absf(x - arv[ak])
		var ady := absf(y - arv[ak + 1])
		var aR: float = arv[ak + 2]
		var sq: bool = arv[ak + 3] > 0.5
		ak += 4
		var lim: float = aR if sq else aR * 1.02
		if adx > lim or ady > lim:
			continue
		if sq:
			a[j * cw + i] = 1
			return
		var ad2 := adx * adx + ady * ady
		if ad2 > lim * lim:
			continue
		if ad2 <= aR * aR * 0.9604 or sqrt(ad2) <= aR * (0.98 + 0.04 * fvn(x, y, 40)):
			a[j * cw + i] = 1
			return
	var wx := x + dxw
	var wy := y + dyw
	var gx := roundi(wx / OCS)
	var gy := roundi(wy / OCS)
	var rm = cellv.get(Vector2i(gx, gy))
	if rm == null:
		return
	var lx := wx - gx * OCS
	var ly := wy - gy * OCS
	var ok := true
	if lx > OHF - TW and not _sidev(cellv, opsv, gx, gy, 1, 0, ly):
		ok = false
	elif lx < -OHF + TW and not _sidev(cellv, opsv, gx, gy, -1, 0, ly):
		ok = false
	if ok and ly > OHF - TW and not _sidev(cellv, opsv, gx, gy, 0, 1, lx):
		ok = false
	elif ok and ly < -OHF + TW and not _sidev(cellv, opsv, gx, gy, 0, -1, lx):
		ok = false
	if ok and (rm.get("boss", false) or rm.midb):
		var d: float = maxf(absf(x - rm.cx), absf(y - rm.cy)) if rm.sq else Vector2(x - rm.cx, y - rm.cy).length()
		var rr: float = rm.R if rm.sq else rm.R * (0.98 + 0.04 * fvn(x, y, 40))
		if d > rr:
			var gap := false
			for dd in rm.doors:
				if dd.dx != 0:
					if signf(x - rm.cx) == dd.dx and absf(y - rm.cy) < 125:
						gap = true
				elif signf(y - rm.cy) == dd.dy and absf(x - rm.cx) < 125:
					gap = true
			if not gap:
				ok = false
	if ok:
		for hh in rm.holes:
			var inside := false
			if hh.get("rect", false):   # 5막 크레바스: 가운데가 넓고 양 끝이 뾰족하게, 지그재그로 갈라진 틈 (네모 안에서만)
				if x > hh.x and x < hh.x + hh.w and y > hh.y and y < hh.y + hh.h:
					var hor: bool = hh.w > hh.h
					var L: float = maxf(hh.w, hh.h)
					var s: float = x - hh.x if hor else y - hh.y
					var u := s / L * 2.0 - 1.0
					var zig := absf(fposmod(s / 190.0 + hh.x * 0.013, 1.0) * 2.0 - 1.0) * 2.0 - 1.0
					var Tk: float = minf(hh.w, hh.h)
					var v: float = (y - hh.y if hor else x - hh.x) - Tk * (0.5 + zig * 0.13)
					inside = absf(v) < Tk * 0.37 * sqrt(1.0 - u * u)
			else:
				var hd := Vector2(x - hh.x, (y - hh.y) * 1.2).length()
				if hd < hh.r * 0.75:
					inside = true
				elif hd < hh.r * 1.25:
					inside = hd < hh.r * (0.75 + 0.5 * fvn(x, y, 35))
			if inside:
				ok = false
				break
	if ok:
		a[j * cw + i] = 1


## 3) 시작 방에서 닿는 곳 찾기: 가로로 이어진 바닥 한 줄(끝에서 끝)을 한 덩어리로 다뤄요. seen 은 줄의 첫 칸에만 표시
## 2-2) 벽 다듬기: 가늘게 삐져나온 뿔과 톱니를 깎고 모서리를 둥글려요 (여기에 몸이 걸려서 자꾸 멈췄어요)
## 4×4 칸 평균을 낸 뒤 다시 펴서 반 넘게 바닥인 칸만 바닥으로 해요. 그림 기능으로 한 번에 계산해서 빨라요 (64줄씩 나눠요)
const RND_H := 64
const RND_M := 16
func _st_round(t0: int, b: int) -> bool:
	if _pk == 0:
		_m.raw = a
		_m.rnd = PackedByteArray()
	var raw: PackedByteArray = _m.raw
	var w4 := ceili(cw / 4.0) * 4
	while _pk < ch:
		var r0 := maxi(0, _pk - RND_M)
		var r1 := mini(ch, _pk + RND_H + RND_M)
		var h4 := ceili((r1 - r0) / 4.0) * 4
		var im := Image.create_from_data(cw, r1 - r0, false, Image.FORMAT_L8, raw.slice(r0 * cw, r1 * cw))
		im.adjust_bcs(255.0, 1.0, 1.0)      # 0·1 → 0·255
		im.crop(w4, h4)
		im.shrink_x2()
		im.shrink_x2()
		im.resize(w4, h4, Image.INTERPOLATE_BILINEAR)
		im.crop(cw, r1 - r0)
		im.adjust_bcs(1.0, 400.0, 1.0)      # 반 넘으면 255, 아니면 0
		im.adjust_bcs(1.5 / 255.0, 1.0, 1.0)      # 255 → 1 (소수점이 잘려 0 이 되지 않게 1.5)
		var e := mini(ch, _pk + RND_H)
		_m.rnd.append_array(im.get_data().slice((_pk - r0) * cw, (e - r0) * cw))
		_pk = e
		if _over(t0, b) and _pk < ch:
			return false
	a = _m.rnd
	_m.erase("rnd")
	_m.erase("raw")
	return true


## 2-3) 벽 세우기: 얇은 벽 덩어리는 앞면이 잘려서 벽이 바닥에 누운 것처럼 보였어요.
## 덩어리를 뒤쪽(북쪽)으로 두껍게 해서 앞면 112px 과 윗면이 늘 다 보이게 해요. 뒤쪽 길이 좁아지면 거기까지만.
## 2막은 그 전에 96px 칸에 맞춰서 곧은 성벽과 네모난 기둥으로 만들어요. 3막은 벽 대신 낭떠러지라 안 해요
const TALL := 20          # 벽 덩어리의 가장 얇은 두께 (칸) = 앞면 14 + 윗면 6
const TALL_KEEP := 16     # 뒤쪽에 꼭 남겨 두는 길 폭 (칸)
const BRICK := 12         # 2막 성벽 한 덩이 (칸)
func _st_tall() -> bool:
	if decor == "hell":
		return true
	var im := Image.create_from_data(cw, ch, false, Image.FORMAT_L8, a)
	var w := cw
	var h := ch
	var need := TALL
	var keep := TALL_KEEP
	var wide := 14            # 윗선을 맞출 때 옆으로 보는 칸
	if decor == "castle":
		w = ceili(cw / float(BRICK))
		h = ceili(ch / float(BRICK))
		need = 2
		keep = 2
		wide = 3
		im.adjust_bcs(255.0, 1.0, 1.0)
		im.crop(w * BRICK, h * BRICK)
		im.shrink_x2()
		im.shrink_x2()
		im.resize(w, h, Image.INTERPOLATE_BILINEAR)   # 덩이 가운데 값
		im.adjust_bcs(1.0, 400.0, 1.0)
		im.adjust_bcs(1.5 / 255.0, 1.0, 1.0)
	im.rotate_90(CLOCKWISE)   # 세로줄을 가로줄로 눕혀요: 한 줄이 남쪽 → 북쪽
	var t := im.get_data()
	var runs := []            # 세로줄마다 안쪽 벽 [남쪽 끝, 북쪽 끝, 그 뒤 벽, …]
	for i in w:
		var r := PackedInt32Array()
		var o := i * h
		var f := t.find(1, o)
		while f >= 0 and f < o + h:
			var s := t.find(0, f)
			var e := t.find(1, s) if s >= 0 else -1
			if e < 0 or e >= o + h:
				break
			var g := t.find(0, e)
			r.append_array([s - o, e - o, (g - o) if g >= 0 and g < o + h else h])
			f = e
		runs.append(r)
	for i in w:
		var r: PackedInt32Array = runs[i]
		for k in range(0, r.size(), 3):
			if r[k + 1] - r[k] >= need:
				continue
			var s0 := r[k]
			var lim := h
			for dir in [-1, 1]:   # 옆으로 이어진 벽의 가장 남쪽 끝에 맞춰서 윗선을 평평하게 (뿔이 안 생기게)
				var sa := r[k]
				var ea := r[k + 1]
				for n in range(1, wide + 1):
					var j: int = i + dir * n
					if j < 0 or j >= w:
						break
					var q: PackedInt32Array = runs[j]
					var hit := -1
					for m in range(0, q.size(), 3):
						if q[m] < ea and q[m + 1] > sa:
							hit = m
							break
					if hit < 0:
						break
					sa = q[hit]
					ea = q[hit + 1]
					if ea - sa >= need:
						lim = mini(lim, ea)
						break
					s0 = mini(s0, sa)
			for y in range(r[k + 1], mini(mini(s0 + need, lim), r[k + 2] - keep)):
				t[i * h + y] = 0
	im = Image.create_from_data(h, w, false, Image.FORMAT_L8, t)
	im.rotate_90(COUNTERCLOCKWISE)
	if decor == "castle":
		im.resize(w * BRICK, h * BRICK, Image.INTERPOLATE_NEAREST)
		im.crop(cw, ch)
	a = im.get_data()
	for rm in rooms:   # 보스·중간 보스 싸움터와 그 문은 줄이지 않아요
		if not (rm.get("boss", false) or rm.get("midb", false)):
			continue
		var R: float = rm.R
		if decor == "castle":   # 덩이 칸과 어긋난 조각이 모서리에 남지 않게 둘레를 벽으로 두르고, 문 앞 길을 다시 내요
			var o := R + BRICK * FC
			_box(rm.cx - o, rm.cy - o, rm.cx + o, rm.cy + o, 0)
			_box(rm.cx - R, rm.cy - R, rm.cx + R, rm.cy + R, 1)
			for dd in rm.doors:
				var c := Vector2(rm.cx + dd.dx * (R + OHF) / 2.0, rm.cy + dd.dy * (R + OHF) / 2.0)
				var v := Vector2((OHF - R) / 2.0 + FC, 125.0) if dd.dx != 0 else Vector2(125.0, (OHF - R) / 2.0 + FC)
				_box(c.x - v.x, c.y - v.y, c.x + v.x, c.y + v.y, 1)
			continue
		for j in range(maxi(0, ceili((rm.cy - R - y0) / FC)), mini(ch, floori((rm.cy + R - y0) / FC))):
			var dy: float = y0 + j * FC + FC / 2.0 - rm.cy
			var hw: float = R if rm.sq else sqrt(maxf(0.0, R * R - dy * dy))
			for i in range(maxi(0, ceili((rm.cx - hw - x0) / FC)), mini(cw, floori((rm.cx + hw - x0) / FC))):
				a[j * cw + i] = 1
	return true


## 네모 하나를 통째로 벽(0)이나 바닥(1)으로 (게임 px). 칸 가운데가 네모 안이면 넣어요
func _box(ax: float, ay: float, bx: float, by: float, v: int) -> void:
	for j in range(maxi(0, ceili((ay - y0) / FC - 0.5)), mini(ch, floori((by - y0) / FC + 0.5))):
		for i in range(maxi(0, ceili((ax - x0) / FC - 0.5)), mini(cw, floori((bx - x0) / FC + 0.5))):
			a[j * cw + i] = v


func _st_flood(t0: int, b: int) -> bool:
	if _pk == 0:
		_pk = 1
		var r0: Dictionary = rooms[0]
		var si := floori((r0.cx - x0) / float(FC))
		var sj := floori((r0.cy - y0) / float(FC))
		var s0 := sj * cw + si
		if a[s0] != 1:
			_m.flood = false
			return true
		var seen := PackedByteArray()
		seen.resize(cw * ch)
		s0 = _run0(s0)
		seen[s0] = 1
		_m.flood = true
		_m.seen = seen
		_m.stack = PackedInt32Array([s0])
	var seen2: PackedByteArray = _m.seen
	var stack: PackedInt32Array = _m.stack
	var n := cw * ch
	var cnt := 0
	while stack.size() > 0:
		var s: int = stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		var e := _run1(s)
		for o: int in [-cw, cw]:   # 위아래 줄에서 맞닿은 바닥 줄들
			var lo := s + o
			var hi := e + o
			if lo < 0 or lo >= n:
				continue
			var p := a.find(1, lo)
			while p >= 0 and p < hi:
				var rs := _run0(p) if p == lo else p
				if seen2[rs] == 0:
					seen2[rs] = 1
					stack.append(rs)
				p = _run1(p)
				if p >= hi:
					break
				p = a.find(1, p)
		cnt += 1
		if cnt >= 32:
			cnt = 0
			if _over(t0, b):
				_m.seen = seen2
				_m.stack = stack
				return false
	_m.seen = seen2
	_m.stack = stack
	return true


## 바닥 칸 k 가 든 가로줄의 첫 칸 · 끝 다음 칸
func _run0(k: int) -> int:
	return maxi(a.rfind(0, k) + 1, k - k % cw)


func _run1(k: int) -> int:
	var r := k - k % cw + cw
	var e := a.find(0, k)
	return r if e < 0 or e > r else e


## 4) 닿지 않는 조각 지우기
func _st_trim(t0: int, b: int) -> bool:
	if not _m.get("flood", false):
		return true
	var seen: PackedByteArray = _m.seen
	var n := cw * ch
	while _pk < n:
		var s := a.find(1, _pk)
		if s < 0:
			break
		var e := _run1(s)
		if seen[s] == 0:
			for k in range(s, e):
				a[k] = 0
		_pk = e
		if _over(t0, b):
			return _pk >= n
	_m.erase("seen")
	return true


## 5) 바닥 한가운데 작은 벽 부스러기 메우기 (_fill_specks 와 같아요)
func _st_specks(t0: int, b: int) -> bool:
	if _pk == 0:
		var sp := PackedByteArray()
		sp.resize(cw * ch)
		_m.sp = sp
	var seen: PackedByteArray = _m.sp
	var n := cw * ch
	while _pk < n:   # 가로로 이어진 벽 한 줄씩: 바닥에 붙은 칸에서만 시작해요
		var s := a.find(0, _pk)
		if s < 0:
			break
		var r := s - s % cw
		var e := a.find(1, s)
		if e < 0 or e > r + cw:
			e = r + cw
		_pk = e
		if s > r and seen[s] == 0:
			_speck_from(s, seen, n)
		if e < r + cw and a[e - 1] == 0 and seen[e - 1] == 0:
			_speck_from(e - 1, seen, n)
		for o: int in [-cw, cw]:
			if s + o < 0 or s + o >= n:
				continue
			var p := a.find(1, s + o)
			while p >= 0 and p < e + o:
				if a[p - o] == 0 and seen[p - o] == 0:
					_speck_from(p - o, seen, n)
				p = a.find(1, p + 1)
		if _over(t0, b):
			_m.sp = seen
			return _pk >= n
	_m.erase("sp")
	return true


func _speck_from(k0: int, seen: PackedByteArray, n: int) -> void:
	var comp := PackedInt32Array([k0])
	seen[k0] = 1
	var h := 0
	var big := false
	while h < comp.size():
		var k: int = comp[h]
		h += 1
		var ii := k % cw
		if ii == 0 or ii == cw - 1 or k < cw or k >= n - cw:
			big = true
			break
		for q in [k - 1, k + 1, k - cw, k + cw]:
			if a[q] != 0:
				continue
			if seen[q] == 2:
				big = true
			elif seen[q] == 0:
				seen[q] = 1
				comp.append(q)
		if big or comp.size() >= SPECK:
			big = true
			break
	if big:
		for k in comp:
			seen[k] = 2
	else:
		for k in comp:
			a[k] = 1


## 6) 상점 자리 + 높은 지형. 한 번에 하면 게임이 멈칫해서, 시간이 다 되면 쉬었다가 다음 화면에 이어 해요
func _st_build(t0: int, b: int) -> bool:
	_t6 = t0
	_b6 = b
	if _pk == 0:
		_pk = 1
		_build6()
	else:
		_go.emit()
	return _pk == 2


func _build6() -> void:
	await _mask_terraces()
	if decor == "desert" and not tut:   # 4막: 바위 언덕이 없는 방에는 모래 능선
		hl.resize((cw / 2) * (ch / 2))
		hl.fill(128)
		hs.resize((cw / 2) * (ch / 2))
		await load("res://scripts/hills.gd").new(self).desert()
	_themes()
	if decor == "ice" and not tut:
		await load("res://scripts/hills.gd").new(self).igloos()
	if not soft and not ters.is_empty():
		var H = load("res://scripts/hills.gd").new(self)
		await H.trim()
		await H.cast()
	if not tut and not fate and decor != "":
		await load("res://scripts/hills.gd").new(self).pockets()
	_pk = 2


## 방마다 분위기 (0~2): 언덕 모양에 맞추고, 언덕이 없는 방은 무작위로. 그림에만 쓰여요 (world.gd _zone_map)
func _themes() -> void:
	const KIND := {"hell": {"dia": 0, "cliff": 1}, "desert": {"blob": 1, "cliff": 2}, "ice": {"round": 0, "ang": 2, "cliff": 2}}
	const FIX := {"hell": 0, "desert": 1, "ice": 1}      # 보스·중간 보스 방: 신전 · 협곡 · 돌 미궁
	if not KIND.has(decor):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = _sd * 17 + 303
	for rm in rooms:
		if rm.get("boss", false) or rm.get("midb", false):
			rm["theme"] = FIX[decor]
		else:
			rm["theme"] = rng.randi_range(0, 1 if decor == "hell" else 2) if decor != "desert" else 0
	var n := 0
	for t in ters:
		if int(t.base) != 0:
			continue
		var k: int = KIND[decor].get(t.get("kind", ""), 0)
		if t.get("kind", "") == "round":      # 둥근 단: 얼어붙은 호수와 돌 미궁에 번갈아
			k = n % 2
			n += 1
		rooms[t.room]["theme"] = k


func _rest() -> void:
	if _over(_t6, _b6):
		await _go


## 상점(수상한 상인) 자리: 방 가운데에서 본 수레와 상인 발밑
const CART_AT := Vector2(52, -58)
const MERCHANT_AT := Vector2(-52, -30)
## 수레와 상인은 지나갈 수 없어요. 바닥 그림을 다 만든 뒤에 막아서, 벽으로 그려지지는 않아요
func _shop_block() -> void:
	for rm in rooms:
		if not (camp_smithy and rm.get("shop", false)):
			continue
		var o := Vector2(rm.cx - x0, rm.cy - y0)
		for r: Rect2 in [Rect2(o + CART_AT + Vector2(-56, -44), Vector2(120, 44)), Rect2(o + MERCHANT_AT + Vector2(-16, -14), Vector2(32, 16))]:
			var p := Vector2i((r.position / FC).round())
			var q := Vector2i((r.end / FC).round())
			for j in range(p.y, q.y):
				for i in range(p.x, q.x):
					a[j * cw + i] = 0
			var c := [Vector2(p) * FC, Vector2(q.x, p.y) * FC, Vector2(q) * FC, Vector2(p.x, q.y) * FC]
			for k in 4:
				segs.append(c[k])
				segs.append(c[(k + 1) % 4])


# ------------------------------------------------------------------ 높은 지형 (1~5막)
## 두 가지예요. 높이는 모두 층 수로 적어요 (땅 = 0)
##   절벽 지대: 방 북쪽 벽을 등지고 넓게 솟은 땅. 앞은 들쭉날쭉한 절벽 + 계단. 넓으면 위에 언덕이 하나 더 얹혀요
##   언덕: 네모 덩어리 여러 개를 쌓은 것. 한 층씩 계단식이거나, 한 번에 2~4층을 올라가거나, 섞은 것
const CLIFF_WANT := [3, 2, 2, 1]   # 한 맵에 만들고 싶은 절벽 지대의 높이. 자리가 없으면 한 층씩 낮춰요
const TER_WANT := [[4, 0], [3, 0], [2, 1], [1, 1]]   # 언덕 [높이, 가장 작은 크기 (0 작음 · 1 중간 · 2 큼)]
const CLIFF_D := 12          # 절벽 지대의 가장 깊은 깊이 (칸)
const TS := 6                # 48px 칸 하나 = 마스크 6칸. 이 칸에 딱 맞춰서 길찾기가 헷갈리지 않아요
const HU := 2.0              # hz 한 눈금 = 2px (바이트 하나로 10층까지)
var hb := PackedByteArray()  # 그림용: 절벽 = 위에서 몇 번째 줄 · 바닥 = 그늘 진하기 (0~255)
var hid := PackedByteArray() # 위 바닥 칸이 몇 번째 덩어리(ters)인지 + 1
# 부드러운 언덕 (1막·4막, scripts/hills.gd): 어디로든 걸어 오르는 비탈. 걷기·시야·공격은 평지와 같아요
const SOFT := ["cave"]     # 언덕이 모두 부드러운 막. 4막은 모래 능선(부드러움)과 층진 바위 언덕(계단)이 방마다 섞여요
var soft := false
var hl := PackedByteArray()  # 16px 칸 밝기 (128 = 평지)
var hs := PackedByteArray()  # 16px 칸 높이 (2px 눈금)


## 언덕을 세울 방 고르기: 일반 방만. 동굴(1막)은 방이 좁아서 고른 방의 바위 구멍을 비워요 (다른 막은 구멍·용암을 그대로 두고 빈자리에)
func _pick_terraces() -> void:
	if tut or decor == "":
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = _sd * 7 + 4801
	var c: Array = rooms.filter(func(r): return not r.get("safe", false) and not r.get("boss", false) and not r.get("midb", false) and not r.get("shop", false) and not r.get("altar", false) and not r.get("camp", false))
	for i in range(c.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = c[i]
		c[i] = c[j]
		c[j] = tmp
	for i in mini(CLIFF_WANT.size() + TER_WANT.size() + (0 if decor == "cave" else 3), c.size()):
		c[i]["ter"] = true
		if decor == "cave":
			c[i]["holes"] = []


## 막마다 세우는 언덕: 모양 (scripts/hills.gd), 가장 높은 층, 크기 (0 작음 · 1 중간 · 2 큼). 없는 막(2막)은 건물 터
const SHAPES := {
	"hell": [["dia", 3, 2], ["dia", 3, 1], ["dia", 2, 2], ["dia", 2, 1], ["dia", 1, 1], ["dia", 1, 0]],
	"desert": [["blob", 3, 2], ["blob", 2, 1], ["blob", 2, 2], ["blob", 1, 1]],
	"ice": [["round", 3, 2], ["ang", 3, 1], ["ang", 2, 2], ["round", 2, 1], ["ang", 1, 1], ["round", 1, 0]],
}
var _tk := ""       # 지금 새기는 언덕의 모양 (ters[].kind)
var _no_fit: Array = []
var _bad := {}   # 절벽 지대로 안 되는 자리 (다시 안 해 봐요)


func _mask_terraces() -> void:
	ters.clear()
	soft = decor in SOFT and not tut
	if soft:
		hz.resize(cw * ch)
		hk.resize(cw * ch)
		hb.resize(cw * ch)
		hid.resize(cw * ch)
		hl.resize((cw / 2) * (ch / 2))
		hl.fill(128)
		hs.resize((cw / 2) * (ch / 2))
		var H = load("res://scripts/hills.gd").new(self)
		await H.call(decor)
		return
	_no_fit.clear()
	_bad.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = _sd * 13 + 911
	var rs: Array = []
	for i in rooms.size():
		if rooms[i].get("ter", false):
			await _rest()
			var m := _free_map(rooms[i])
			m["room"] = i
			rs.append(m)
	if rs.is_empty():
		return
	var hills: Array = []
	_tk = "cliff"
	for want in ([2, 1] if decor == "desert" else CLIFF_WANT):   # 높은 것부터: 들어가는 방 가운데 넓은 데로
		for lv in range(want, 0, -1):
			if await _put_cliff(rs, lv, rng, hills):
				break
	if SHAPES.has(decor):
		var H = load("res://scripts/hills.gd").new(self)
		for want in SHAPES[decor]:
			_tk = want[0]
			for lv in range(want[1], 0, -1):
				if await H.put(want[0], rs, lv, want[2], rng, hills):
					break
	_tk = "ruin"
	for want in (TER_WANT + [[2, 2], [1, 2]] if not SHAPES.has(decor) else []):
		for lv in range(want[0], 0, -1):
			await _rest()
			if _put_hill(rs, lv, rng, hills, want[1]):
				break
	if ters.is_empty():
		return
	for t in ters:
		await _rest()
		_shade(t)


## 방 둘레의 빈 칸 지도 (누적 합: 네모 안이 모두 빈 칸인지 한 번에 알아요)
func _free_map(rm: Dictionary) -> Dictionary:
	var F := float(FC * TS)
	var c := Vector2(rm.cx - x0, rm.cy - y0) / F
	var rr := int(OHF / F) + 1
	var n := rr * 2 + 1
	var full := PackedByteArray()
	full.resize(n * n)
	for y in n:
		for x in n:
			full[y * n + x] = 1 if _tile_full(int(c.x) - rr + x, int(c.y) - rr + y) else 0
	return _sum_map({"c": c, "x": int(c.x) - rr, "y": int(c.y) - rr, "n": n, "full": full})


func _sum_map(m: Dictionary) -> Dictionary:
	var n: int = m.n
	var full: PackedByteArray = m.full
	var sum := PackedInt32Array()
	sum.resize((n + 1) * (n + 1))
	for y in n:
		var row := 0
		for x in n:
			row += full[y * n + x]
			sum[(y + 1) * (n + 1) + x + 1] = sum[y * (n + 1) + x + 1] + row
	m["sum"] = sum
	return m


func _all_free(m: Dictionary, x: int, y: int, w: int, h: int) -> bool:
	var n: int = m.n
	x -= m.x
	y -= m.y
	if x < 0 or y < 0 or x + w > n or y + h > n:
		return false
	var s: PackedInt32Array = m.sum
	return s[(y + h) * (n + 1) + x + w] - s[y * (n + 1) + x + w] - s[(y + h) * (n + 1) + x] + s[y * (n + 1) + x] == w * h


func _tile_any(tx: int, ty: int) -> bool:   # 바닥이 조금이라도 있는 칸인지
	return _tile_n(a, tx, ty) > 0


func _tile_full(tx: int, ty: int) -> bool:
	return _tile_n(a, tx, ty) == TS * TS


## 48px 칸 안의 바닥 칸 수 (0~36)
func _tile_n(mask: PackedByteArray, tx: int, ty: int) -> int:
	if tx < 0 or ty < 0 or (tx + 1) * TS > cw or (ty + 1) * TS > ch:
		return 0
	var n := 0
	var k := ty * TS * cw + tx * TS
	for j in TS:
		n += mask.slice(k, k + TS).count(1)
		k += cw
	return n


## 높이 lv 층짜리 언덕의 덩어리들 (밑에서 위로). 자리는 맨 밑 덩어리 왼쪽 위 기준 칸
func _hill_plan(lv: int, rng: RandomNumberGenerator, size: int) -> Array:
	# 층마다 몇 층 높이로 올릴지: [1,1,1] = 계단식, [3] = 높은 대
	var steps: Array = []
	var left := lv
	while left > 0:
		var d := 1
		if left >= 2 and rng.randf() < (0.2 if decor == "castle" else 0.45):   # 2막은 한 층씩 계단처럼 쌓인 건물
			d = rng.randi_range(2, mini(left, 4))
		steps.append(d)
		left -= d
	# 맨 위 덩어리부터 크기를 정하고, 아래 덩어리는 그 둘레에 걸을 자리를 더해요
	var w: int = [rng.randi_range(5, 6), rng.randi_range(7, 8), rng.randi_range(9, 12)][size]
	var old := decor == "castle"
	if old and size == 2:
		w += 1
	var h: int = [3, 4, rng.randi_range(5, 7)][size]
	var slim := size == 0
	var out: Array = [{"x": 0, "y": 0, "w": w, "h": h, "dz": steps[steps.size() - 1]}]
	for k in range(steps.size() - 2, -1, -1):
		var up: Dictionary = out[0]
		var g := 2 if size < 2 else 3   # 옆으로 걸을 자리
		var gl := 0
		var gr := g
		match rng.randi_range(0, 2):
			1:
				gl = g
				gr = 0
			2:
				gr = 0 if slim else g
				gl = g
		var nw: int = up.w + gl + gr
		var nh: int = up.h + int(up.dz) + rng.randi_range(2, 3) + mini(size, 1)   # 윗덩어리 + 그 절벽 + 앞마당
		for b in out:
			b.x += gl
		out.push_front({"x": 0, "y": 0, "w": nw, "h": nh, "dz": steps[k]})
	var base := 0
	for i in out.size():
		var b: Dictionary = out[i]
		b["base"] = base
		base += int(b.dz)
		b["top"] = base
		# 계단: 넓으면 두 개
		var sw := 2 if b.w < 8 else 3
		if old and b.w >= 7 and (b.w < 10 or rng.randf() < 0.5):   # 2막: 가운데 넓은 돌계단
			var s3: int = clampi(b.w / 2, 3, 6)
			b["st"] = [[(b.w - s3) / 2, s3]]
		elif b.w >= 9:
			var s2 := 2 if b.w < 12 or old else 3
			b["st"] = [[1, s2], [b.w - 1 - s2, s2]]
		else:
			b["st"] = [[rng.randi_range(1, b.w - sw - 1), sw]]
	return out


## 언덕 하나 세우기. 둘레에 두 칸(96px)씩 빈 바닥이 남는 자리만 → 길을 막는 일이 없어요
## size0 = 가장 작아도 되는 크기. base·hill 을 주면 절벽 지대 위(base 층)에 얹어요
func _put_hill(rs: Array, lv: int, rng: RandomNumberGenerator, hills: Array, size0 := 0, base := 0, hill := -1) -> bool:
	for attempt in (3 - size0) * 2:
		var plan := _hill_plan(lv, rng, 2 - attempt / 2)
		var b0: Dictionary = plan[0]
		var w: int = b0.w
		var h: int = b0.h
		var full_h: int = h + int(b0.dz)
		if hill < 0 and _no_fit.any(func(f): return w >= f.x and full_h >= f.y):   # 이보다 작은 것도 못 들어갔어요
			continue
		var fits := false
		var spots: Array = []
		for ri in rs.size():
			var m: Dictionary = rs[ri]
			if m.has("used") or m.sum[-1] < (w + 4) * (full_h + 5):
				continue
			for ty in range(m.y + 2, m.y + m.n - full_h - 2):
				for tx in range(m.x + 2, m.x + m.n - w - 1):
					if _all_free(m, tx - 2, ty - 2, w + 4, full_h + 5):
						fits = true
						if _mid_ok(plan, m.c - Vector2(tx, ty)):
							spots.append([ri, tx, ty])
		if spots.is_empty():
			if not fits and hill < 0:
				_no_fit.append(Vector2i(w, full_h))
			continue
		var s: Array = spots[rng.randi() % spots.size()]
		rs[s[0]]["used"] = true
		var cut := rng.randi_range(0, 5) if plan.size() == 1 else 9
		for i in plan.size():
			plan[i].base += base
			plan[i].top += base
			if decor == "castle":
				plan[i]["up"] = Rect2i(plan[i + 1].x - plan[i].x, plan[i + 1].y - plan[i].y, plan[i + 1].w, plan[i + 1].h + int(plan[i + 1].dz) + 1) if i + 1 < plan.size() else Rect2i()
			_carve_block(s[1], s[2], plan[i], cut, rng, hills.size() if hill < 0 else hill, int(rs[s[0]].room))
		if hill < 0:
			hills.append(lv)
		return true
	return false


## 방 한가운데(제단·성소가 놓이는 자리)가 절벽·계단·가장자리에 걸리지 않는지. q = 언덕 왼쪽 위에서 잰 칸
func _mid_ok(plan: Array, q: Vector2) -> bool:
	for b in plan:
		var ix: float = q.x - b.x
		var iy: float = q.y - b.y
		if ix > -1.6 and ix < b.w + 1.6 and iy > -1.6 and iy < b.h + b.dz + 2.0 and not (ix > 1.2 and ix < b.w - 1.2 and iy > 1.2 and iy < b.h - 1.2):
			return false
	return true


func _hset(i: int, j: int, kind: int, z: int, walk: int) -> void:
	var k := j * cw + i
	a[k] = walk
	hk[k] = kind
	hz[k] = int(z / HU)
	hb[k] = 0


## 덩어리 하나: 위 + 옆·뒤 가장자리 돌 + 남쪽 절벽(층 수 × 48px) + 계단
func _carve_block(hx: int, hy: int, b: Dictionary, cut: int, rng: RandomNumberGenerator, hill: int, room: int) -> void:
	var tx: int = hx + b.x
	var ty: int = hy + b.y
	var w: int = b.w
	var h: int = b.h
	var top := {}
	for q in h:
		for p in w:
			top[Vector2i(tx + p, ty + q)] = true
	# 한 층짜리는 반쯤 한 귀퉁이를 잘라 네모 티를 없애요
	var cw2 := rng.randi_range(1, 2)
	var st: Array = b.st
	if decor == "castle":
		_ruin().ruin(top, Vector2i(tx, ty), w, h, st, b.up, rng)
	elif cut < 4 and h > 3 and w > 5:
		var col0 := 0 if cut % 2 == 0 else w - cw2
		if cut < 2 or not st.any(func(q): return q[0] - 1 < col0 + cw2 and q[0] + q[1] + 1 > col0):   # 계단이 있는 쪽은 안 잘라요
			for p in cw2:
				top.erase(Vector2i(tx + col0 + p, ty + (0 if cut < 2 else h - 1)))
	_carve_mass(top, {}, st.map(func(q): return [tx + int(q[0]), int(q[1]), ty + h]), b, hill, room)


var _rn: RefCounted = null
func _ruin() -> RefCounted:
	if _rn == null:
		_rn = load("res://scripts/hills.gd").new(self)
	return _rn


## 솟은 땅 하나 새기기. top = 위 칸들(48px), extra = 벽 틈의 작은 칸들(8px), st = 계단 [시작 칸, 폭, 절벽이 시작하는 줄]
func _carve_mass(top: Dictionary, extra: Dictionary, st: Array, b: Dictionary, hill: int, room: int) -> void:
	if hz.is_empty():
		hz.resize(cw * ch)
		hk.resize(cw * ch)
		hb.resize(cw * ch)
		hid.resize(cw * ch)
	var Z0 := int(Height.LV) * int(b.base)
	var Z := int(Height.LV) * int(b.top)
	var rows: int = TS * int(b.dz)
	# 모서리 깎기 (48px 칸마다 3칸까지는 길찾기에 바닥으로 남아요). 벽에 붙은 쪽은 안 깎아요
	var body := {}
	var box := Rect2i(top.keys()[0], Vector2i.ONE)
	for t: Vector2i in top:
		box = box.expand(t).expand(t + Vector2i.ONE)
		var L := _drop_at(top, extra, t, Vector2i(-1, 0))
		var R := _drop_at(top, extra, t, Vector2i(1, 0))
		var U := _drop_at(top, extra, t, Vector2i(0, -1))
		var D := _drop_at(top, extra, t, Vector2i(0, 1))
		for j in TS:
			for i in TS:
				var r2: int = TS - 1 - i
				var d2: int = TS - 1 - j
				if (L and U and i + j < 2) or (R and U and r2 + j < 2) or (L and D and i + d2 < 2) or (R and D and r2 + d2 < 2):
					continue
				body[Vector2i(t.x * TS + i, t.y * TS + j)] = Height.K_TOP
	for c in extra:
		body[c] = Height.K_TOP
	# 몸통 = 위 + 옆·뒤 가장자리 두 칸 (바닥 쪽만. 벽은 그대로 둬요)
	for c: Vector2i in body.keys():
		# 옆 칸이 방금 놓은 가장자리 돌이면 아직 끝이 아니에요 (안 가리면 뒤쪽 돌이 한 칸 걸러 빠져 점선처럼 보여요)
		if body.get(c + Vector2i(1, 0), 0) == Height.K_TOP and body.get(c + Vector2i(-1, 0), 0) == Height.K_TOP and body.get(c + Vector2i(0, -1), 0) == Height.K_TOP:
			continue
		for o in [Vector2i(-1, 0), Vector2i(-2, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, -1), Vector2i(0, -2), Vector2i(-1, -1), Vector2i(1, -1)]:
			var q: Vector2i = c + o
			if not body.has(q) and at(q.x, q.y) == 1:
				body[q] = Height.K_RIM
	var id := ters.size() + 1
	var edge: Array = []   # 그늘을 드리우는 칸
	for c: Vector2i in body:
		_hset(c.x, c.y, body[c], Z, 1 if body[c] == Height.K_TOP else 0)
		hid[c.y * cw + c.x] = id if body[c] == Height.K_TOP else 0
		if body[c] == Height.K_RIM:
			edge.append(c)
	for c: Vector2i in body:   # 남쪽 절벽
		if body.has(c + Vector2i(0, 1)):
			continue
		for q in range(1, rows + 1):
			var c2 := c + Vector2i(0, q)
			if body.has(c2) or (a[c2.y * cw + c2.x] == 0 and hk[c2.y * cw + c2.x] == 0):
				break
			_hset(c2.x, c2.y, Height.K_CLIFF, Z, 0)
			hb[c2.y * cw + c2.x] = q - 1
			hid[c2.y * cw + c2.x] = 0
			edge.append(c2)
	# 계단: 절벽 높이 + 앞으로 24px
	for s in st:
		var i0: int = int(s[0]) * TS
		var n: int = int(s[1]) * TS
		var j0: int = int(s[2]) * TS
		var L2 := rows + 3
		for q in L2:
			var z := Z0 + int(round((Z - Z0) * (1.0 - (q + 0.5) / L2)))
			for i in range(-1, n + 1):
				if i < 0 or i >= n:
					if q >= rows:   # 앞으로 나온 자락은 옆이 트여 있어요 (절벽에 붙어 걷다가 걸리지 않게)
						continue
					_hset(i0 + i, j0 + q, Height.K_CHEEK, z, 0)
				else:
					_hset(i0 + i, j0 + q, Height.K_STAIR, z, 1)
				hid[(j0 + q) * cw + i0 + i] = 0
				if q == L2 - 1:
					edge.append(Vector2i(i0 + i, j0 + q))
	ters.append({"i0": box.position.x, "j0": box.position.y, "w": box.size.x, "h": box.size.y, "st": st, "z": int(b.top), "base": int(b.base), "hill": hill, "room": room, "n": top.size(), "edge": edge, "kind": _tk})


## 칸 t 의 o 쪽이 낮은 바닥인지 (벽이나 같은 땅이면 false)
func _drop_at(top: Dictionary, extra: Dictionary, t: Vector2i, o: Vector2i) -> bool:
	if top.has(t + o):
		return false
	var c := t * TS + Vector2i(TS / 2, TS / 2) + o * (TS / 2 + (0 if o.x + o.y < 0 else -1) + (1 if o.x + o.y > 0 else 0))
	return at(c.x, c.y) == 1 and not extra.has(c)


# ------------------------------------------------------------------ 절벽 지대
## 북쪽 벽을 등지고 솟은 넓은 땅. 앞줄(front)을 4~7칸마다 1~2칸씩 어긋나게 해서 진짜 절벽처럼 들쭉날쭉해요
## 새긴 다음 길이 하나라도 끊기면 되돌리고 다른 자리를 찾아요
func _put_cliff(rs: Array, lv: int, rng: RandomNumberGenerator, hills: Array) -> bool:
	for jag in [2, 1]:
		var cand: Array = []
		for ri in rs.size():
			if not rs[ri].has("used"):
				await _rest()
				_cliff_runs(rs[ri], ri, lv, jag, rng, cand)
		cand.sort_custom(func(p, q): return p[0] > q[0])
		var tried := 0
		var last := {}
		for c in cand:
			if tried >= 16:
				break
			if int(last.get(c[1], 0)) >= 4:   # 방 하나에서 네 번까지
				continue
			last[c[1]] = int(last.get(c[1], 0)) + 1
			tried += 1
			await _rest()
			if _try_cliff(rs[c[1]], c[2], c[3], c[4], lv, jag, rng, hills):
				rs[c[1]]["used"] = true
				hills.append(lv)
				return true
			_bad[[c[1], c[2], c[3], c[4]]] = true
	return false


## 앞줄로 쓸 수 있는 가로줄 찾기: 위로는 12칸 안에 벽이 있고, 아래로는 절벽 + 싸울 자리(3칸)가 있는 칸이 10칸 넘게 이어진 곳
func _cliff_runs(m: Dictionary, ri: int, lv: int, jag: int, rng: RandomNumberGenerator, cand: Array) -> void:
	var n: int = m.n
	var full: PackedByteArray = m.full
	var up := PackedByteArray()
	var dn := PackedByteArray()
	up.resize(n * n)
	dn.resize(n * n)
	for y in n:
		for x in n:
			if full[y * n + x]:
				up[y * n + x] = 99 if y == 0 else mini(99, up[(y - 1) * n + x] + 1)
	for y in range(n - 1, -1, -1):
		for x in n:
			if full[y * n + x]:
				dn[y * n + x] = 1 if y == n - 1 else dn[(y + 1) * n + x] + 1
	for y in range(3, n - lv - 4):
		var x := 1
		while x < n - 1:
			var x1 := x
			var area := 0
			while x1 < n - 1 and up[y * n + x1] >= 2 and up[y * n + x1] <= CLIFF_D and dn[y * n + x1] >= lv + jag + 4:
				area += up[y * n + x1]
				x1 += 1
			var len := x1 - x
			if len >= 10 and area >= 40:
				var w := mini(len, rng.randi_range(16, 24))
				var off := 0 if rng.randf() < 0.5 else len - w   # 한쪽 끝은 벽에 붙여요
				# 그대로 · 왼쪽이나 오른쪽을 3칸 비운 것 · 둘 다 비운 것 (옆에 통로가 있으면 지나갈 길을 남겨요)
				for v in [[0, 0], [3, 0], [0, 3], [3, 3]]:
					var w2: int = w - v[0] - v[1]
					var c := [area * w2 / float(w) * rng.randf_range(0.7, 1.3), ri, m.x + x + off + v[0], w2, m.y + y]
					if w2 >= 9 and not _bad.has([c[1], c[2], c[3], c[4]]):
						cand.append(c)
			x = maxi(x1, x + 1)


func _try_cliff(m: Dictionary, tx: int, w: int, fy: int, lv: int, jag: int, rng: RandomNumberGenerator, hills: Array) -> bool:
	# 앞줄 나누기
	var front := PackedInt32Array()
	var segs2: Array = []
	var off := rng.randi_range(0, jag)
	while front.size() < w:
		var l := rng.randi_range(4, 7)
		if w - front.size() - l < 4:
			l = w - front.size()
		segs2.append([front.size(), l, off])
		for i in l:
			front.append(fy + off)
		var o2 := off
		while o2 == off:
			o2 = rng.randi_range(0, jag)
		off = o2
	# 옆이 곧 벽이면 벽까지 붙여요 (절벽과 벽 사이에 좁은 막다른 틈이 안 남게)
	for side in [-1, 1]:
		var e := 0
		for k in range(1, 5):
			var x: int = tx - k if side < 0 else tx + w - 1 + k
			var open := false
			for y in range(fy - CLIFF_D, fy + jag + 1):
				if _tile_any(x, y):
					open = true
					break
			if not open:
				e = k - 1
				break
			if k == 4:
				e = 0
		for k in e:
			if side < 0:
				front.insert(0, front[0])
				tx -= 1
				for s in segs2:
					s[0] += 1
			else:
				front.append(front[-1])
			w += 1
	# 위 칸: 앞줄에서 위로 이어진 바닥 (기둥 뒤까지). 12칸 넘게 뚫려 있으면 통로라서 안 돼요
	var top := {}
	var fr: Array = []
	for i in w:
		var t := Vector2i(tx + i, front[i])
		if _tile_full(t.x, t.y):
			top[t] = true
			fr.append(t)
	while not fr.is_empty():
		var t: Vector2i = fr.pop_back()
		for o in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var q: Vector2i = t + o
			var i := q.x - tx
			if i < 0 or i >= w or q.y > front[i] or top.has(q) or not _tile_full(q.x, q.y):
				continue
			if q.y < fy - CLIFF_D - 1 or q.y <= m.y:
				return false
			top[q] = true
			fr.append(q)
	if top.size() < 36:
		return false
	# 계단: 앞줄이 곧은 토막 가운데에. 넓으면 멀리 떨어진 두 곳
	var ok: Array = segs2.filter(func(s): return s[1] >= 4)
	var st: Array = []
	var picks: Array = [ok[rng.randi() % ok.size()]] if w < 14 or ok.size() < 2 else [ok[0], ok[-1]]
	for s in picks:
		var sw: int = clampi(int(s[1]) - 2, 2, 3)
		st.append([tx + int(s[0]) + rng.randi_range(1, int(s[1]) - sw - 1), sw, fy + int(s[2]) + 1])
	if not _pre_linked(top, st, lv):
		return false
	# 벽에 걸친 칸의 남은 바닥도 같이 올려요 (낮은 틈이 안 남게)
	var extra := {}
	var ef: Array = []
	for t: Vector2i in top:
		for o in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var q: Vector2i = t + o
			if top.has(q) or q.x < tx or q.x >= tx + w or q.y > front[q.x - tx]:
				continue
			for k in TS:
				var c: Vector2i = t * TS + (Vector2i(-1 if o.x < 0 else TS, k) if o.x != 0 else Vector2i(k, -1 if o.y < 0 else TS))
				if at(c.x, c.y) == 1 and not extra.has(c):
					extra[c] = true
					ef.append(c)
	while not ef.is_empty():
		var c: Vector2i = ef.pop_back()
		for o in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var q: Vector2i = c + o
			var t := Vector2i(floori(q.x / float(TS)), floori(q.y / float(TS)))
			if extra.has(q) or top.has(t) or at(q.x, q.y) != 1 or t.x < tx or t.x >= tx + w or t.y > front[t.x - tx]:
				continue
			if t.y < fy - CLIFF_D - 1 or t.y <= m.y:
				return false
			extra[q] = true
			ef.append(q)
	if decor != "castle":
		for i in w - 1:
			var d := front[i + 1] - front[i]
			if d == 0 or not top.has(Vector2i(tx + i, front[i])) or not top.has(Vector2i(tx + i + 1, front[i + 1])):
				continue
			var n := absi(d) * TS      # 튀어나온 쪽 옆에 붙는 세모
			var x0 := tx + i if d > 0 else tx + i + 1
			var yb := (mini(front[i], front[i + 1]) + 1) * TS
			if st.any(func(s): return x0 >= int(s[0]) - 1 and x0 <= int(s[0]) + int(s[1])):
				continue
			for j in n:
				for k in mini(TS, n - j):
					var c := Vector2i((x0 + 1) * TS - 1 - k if d > 0 else x0 * TS + k, yb + j)
					if at(c.x, c.y) == 1:
						extra[c] = true
	var keep: Array = [a.duplicate(), hk.duplicate(), hz.duplicate(), hb.duplicate(), hid.duplicate()]
	_carve_mass(top, extra, st, {"base": 0, "top": lv, "dz": lv}, hills.size(), int(m.room))
	var t2: Dictionary = ters[-1]
	if not _linked(keep[0], t2, lv) or not _flat_at(m.c * TS, 8):
		a = keep[0]
		hk = keep[1]
		hz = keep[2]
		hb = keep[3]
		hid = keep[4]
		ters.pop_back()
		return false
	# 넓은 절벽 위에는 언덕을 하나 더
	if top.size() >= 70 and rng.randf() < 0.7:
		var n: int = m.n
		var full := PackedByteArray()
		full.resize(n * n)
		for t: Vector2i in top:
			full[(t.y - m.y) * n + t.x - m.x] = 1
		var m2 := _sum_map({"c": m.c, "x": m.x, "y": m.y, "n": n, "full": full, "room": m.room})
		for l2 in range(mini(2, 4 - lv), 0, -1):
			if _put_hill([m2], l2, rng, hills, 0, lv, hills.size()):
				break
	return true


## 새기기 전에 이어져 있던 칸들이 새긴 뒤에도 서로 이어져 있는지 (둘레 5칸까지)
func _linked(old: PackedByteArray, t: Dictionary, lv: int) -> bool:
	var X0: int = maxi(0, t.i0 - 5)
	var Y0: int = maxi(0, t.j0 - 5)
	var W: int = mini(cw / TS, t.i0 + t.w + 5) - X0
	var H: int = mini(ch / TS, t.j0 + t.h + lv + 6) - Y0
	return _same_parts(_label(_walk(old, X0, Y0, W, H), W, H), _label(_walk(a, X0, Y0, W, H), W, H))


## 새기기 전에 칸으로만 미리 보기: 솟은 땅·가장자리·절벽을 뺀 나머지 바닥이 서로 이어져 있는지
func _pre_linked(top: Dictionary, st: Array, lv: int) -> bool:
	var box := Rect2i(top.keys()[0], Vector2i.ONE)
	for t: Vector2i in top:
		box = box.expand(t).expand(t + Vector2i.ONE)
	var X0: int = maxi(0, box.position.x - 5)
	var Y0: int = maxi(0, box.position.y - 5)
	var W: int = mini(cw / TS, box.end.x + 5) - X0
	var H: int = mini(ch / TS, box.end.y + lv + 6) - Y0
	var w0 := _walk(a, X0, Y0, W, H)
	var w1 := w0.duplicate()
	for t: Vector2i in top:
		for o in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]:
			if not top.has(t + o):
				w1[(t.y + o.y - Y0) * W + t.x + o.x - X0] = 0
		if not top.has(t + Vector2i(0, 1)):
			var stair: bool = st.any(func(s): return t.x >= s[0] and t.x < s[0] + s[1] and t.y == s[2] - 1)
			for q in range(1, lv + 1):
				if not stair:
					w1[(t.y + q - Y0) * W + t.x - X0] = 0
	return _same_parts(_label(w0, W, H), _label(w1, W, H))


func _same_parts(la: PackedInt32Array, lb: PackedInt32Array) -> bool:
	var m := {}
	for k in la.size():
		if la[k] > 0 and lb[k] > 0:
			if m.get(la[k], lb[k]) != lb[k]:
				return false
			m[la[k]] = lb[k]
	return true


## 길찾기 칸인지 (dungeon.make_field 와 같은 기준). 1 = 걸을 수 있음
func _walk(mask: PackedByteArray, X0: int, Y0: int, W: int, H: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(W * H)
	for y in H:
		for x in W:
			out[y * W + x] = 1 if _tile_n(mask, X0 + x, Y0 + y) >= TS * TS - 4 else 0
	return out


## 이어진 덩어리마다 번호 매기기
func _label(walk: PackedByteArray, W: int, H: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(W * H)
	for k in W * H:
		out[k] = -1 if walk[k] else 0
	var id := 0
	for k0 in W * H:
		if out[k0] != -1:
			continue
		id += 1
		out[k0] = id
		var fr := PackedInt32Array([k0])
		while not fr.is_empty():
			var k := fr[-1]
			fr.remove_at(fr.size() - 1)
			var x := k % W
			if x > 0 and out[k - 1] == -1:
				out[k - 1] = id
				fr.append(k - 1)
			if x < W - 1 and out[k + 1] == -1:
				out[k + 1] = id
				fr.append(k + 1)
			if k >= W and out[k - W] == -1:
				out[k - W] = id
				fr.append(k - W)
			if k < W * (H - 1) and out[k + W] == -1:
				out[k + W] = id
				fr.append(k + W)
	return out


## 이 칸 둘레 r 칸이 모두 같은 높이의 바닥인지 (방 가운데 = 제단·성소 자리)
func _flat_at(c: Vector2, r: int) -> bool:
	var i0 := int(c.x)
	var j0 := int(c.y)
	var k0 := j0 * cw + i0
	for j in range(-r, r + 1, 2):
		for i in range(-r, r + 1, 2):
			var k := (j0 + j) * cw + i0 + i
			if k < 0 or k >= hk.size() or hz[k] != hz[k0] or not hk[k] in [Height.K_NONE, Height.K_TOP]:
				return false
	return true


## 그늘 칠하기 (그림용): 절벽 밑과 오른쪽 바닥. 높을수록 길게
func _shade(t: Dictionary) -> void:
	var dz: int = int(t.z) - int(t.base)
	for c: Vector2i in t.edge:
		var k := c.y * cw + c.x
		var kd := hk[k]
		if kd == Height.K_NONE or kd == Height.K_TOP:   # 위에 쌓은 덩어리가 덮은 칸
			continue
		if a[k + cw] == 1 and hk[k + cw] != Height.K_STAIR:   # 절벽·계단 밑
			var stair: bool = kd == Height.K_STAIR
			var n := 3 if stair else 2 + dz * 2
			for q in n:
				_dim(c.x, c.y + 1 + q, (0.2 if stair else 0.58) * (1.0 - q / float(n)), t.z)
		if kd != Height.K_STAIR and a[k + 1] == 1 and hk[k + 1] != Height.K_STAIR:   # 오른쪽으로 지는 그림자
			var n := 2 + dz * 3
			for q in n:
				_dim(c.x + 1 + q, c.y + 2, 0.44 * (1.0 - q / float(n)), t.z)
		if kd != Height.K_STAIR and a[k - 1] == 1:   # 왼쪽 틈
			_dim(c.x - 1, c.y, 0.2, t.z)
	t.erase("edge")


func _dim(i: int, j: int, v: float, z: int) -> void:
	if i < 0 or j < 0 or i >= cw or j >= ch:
		return
	var k := j * cw + i
	if a[k] == 1 and hk[k] != Height.K_STAIR and hz[k] * HU < z * Height.LV:
		hb[k] = maxi(hb[k], int(v * 255.0))


## 7·8) 벽 선 (wall_segments 와 같아요). 위아래 줄이 똑같은 곳은 32칸씩 건너뛰어요
func _st_hsegs(t0: int, b: int) -> bool:
	if _pk == 0:
		segs = PackedVector2Array()
		_pk = 1
	while _pk < ch:
		_seg_row(a, _pk, cw)
		_pk += 1
		if _over(t0, b):
			break
	return _pk >= ch


## 세로 선: 줄마다 바닥↔벽이 바뀌는 자리만 찾아 위아래로 이어요. 순서는 예전과 같게 (왼쪽 → 오른쪽, 위 → 아래)
func _st_vsegs(t0: int, b: int) -> bool:
	if _pk == 0:
		var on := PackedInt32Array()
		on.resize(cw)
		on.fill(-1)
		_m.v0 = on              # 그 세로줄에서 이어지는 선이 시작한 줄
		_m.v1 = on.duplicate()  # 마지막으로 이어진 줄
		_m.vk = PackedInt64Array()
		_pk = 1
	var v0: PackedInt32Array = _m.v0
	var v1: PackedInt32Array = _m.v1
	var vk: PackedInt64Array = _m.vk
	while _pk <= ch:
		var j := _pk - 1
		var r := j * cw
		var i := r
		var v := a[r]
		while true:
			i = a.find(1 - v, i)
			if i < 0 or i >= r + cw:
				break
			v = 1 - v
			var x := i - r
			if v1[x] != j - 1 or v0[x] < 0:
				if v0[x] >= 0:
					vk.append((x << 40) | (v0[x] << 20) | (v1[x] + 1))
				v0[x] = j
			v1[x] = j
		_pk += 1
		if _over(t0, b):
			break
	_m.v0 = v0
	_m.v1 = v1
	_m.vk = vk
	if _pk <= ch:
		return false
	for x in cw:
		if v0[x] >= 0:
			vk.append((x << 40) | (v0[x] << 20) | (v1[x] + 1))
	vk.sort()
	for q in vk:
		var x := float((q >> 40) * FC)
		segs.append(Vector2(x, float(((q >> 20) & 0xFFFFF) * FC)))
		segs.append(Vector2(x, float((q & 0xFFFFF) * FC)))
	for q in ["v0", "v1", "vk"]:
		_m.erase(q)
	return true


func _seg_row(m: PackedByteArray, j: int, w: int) -> void:
	var r0 := (j - 1) * w
	var r1 := j * w
	var y := float(j * FC)
	var run := -1
	var i := 0
	while i <= w:
		if run < 0 and i < w:
			var n := mini(32, w - i)
			if m.slice(r0 + i, r0 + i + n) == m.slice(r1 + i, r1 + i + n):
				i += n
				continue
		for i2 in range(i, mini(i + 32, w + 1)):
			var e := i2 < w and m[r0 + i2] != m[r1 + i2]
			if e and run < 0:
				run = i2
			elif not e and run >= 0:
				segs.append(Vector2(float(run * FC), y))
				segs.append(Vector2(float(i2 * FC), y))
				run = -1
		i += 32


# ------------------------------------------------------------------ 바닥 그림용 (9~12단계)
## 9) 바닥 마스크 fd + 거리 바탕 cd (바닥 0 · 벽 255). 같은 칸이 이어진 만큼 한 번에 붙여 넣어요
func _st_floor(t0: int, b: int) -> bool:
	if _pk == 0:
		var m := a.duplicate()
		for t in ters:   # 높은 단: 절벽·가장자리도 바닥으로 두고 (키 큰 벽이 안 그려지게) 그 위에 셰이더가 절벽·계단을 그려요
			if int(t.base) != 0:
				continue
			for j in range(maxi(0, t.j0 * TS - 30), mini(ch, (t.j0 + t.h + t.z) * TS + 30)):   # 마름모·둥근 단은 꼭짓점이 네모 밖으로 나와요
				for i in range(maxi(0, t.i0 * TS - 30), mini(cw, (t.i0 + t.w) * TS + 30)):
					if hk[j * cw + i] != 0:
						m[j * cw + i] = 1
		for k in ig_k:
			m[k] = 1
		hole_k = _holes_of(m) if decor == "ice" else PackedInt32Array()
		for k in hole_k:
			m[k] = 1
		_m.m = m
		fd = PackedByteArray()
		cd = PackedByteArray()
		var full := PackedByteArray()
		full.resize(cw)
		_m.no = full.duplicate()
		full.fill(255)
		_m.full = full
		_pk = 1
		return false
	var m: PackedByteArray = _m.m
	var full: PackedByteArray = _m.full
	var no: PackedByteArray = _m.no
	var ceil_on := decor in CEILS
	while _pk <= ch:
		var k := (_pk - 1) * cw
		var ke := k + cw
		while k < ke:
			var v := m[k]
			var e := m.find(1 - v, k)
			if e < 0 or e > ke:
				e = ke
			fd.append_array((full if v else no).slice(0, e - k))
			if ceil_on:
				cd.append_array((no if v else full).slice(0, e - k))
			k = e
		_pk += 1
		if _over(t0, b):
			break
	if _pk <= ch:
		return false
	for k in hole_k:
		fd[k] = 128
	if not ceil_on:
		_ph = PH_END - 1   # 천장 그림자가 없는 막은 여기까지
	return true


## 5막 크레바스: 방 안 구멍(rm.holes) 자리의 벽 칸들
func _holes_of(m: PackedByteArray) -> PackedInt32Array:
	var out := PackedInt32Array()
	var on := {}
	for rm in rooms:
		for hh in rm.get("holes", []):
			var r0: Rect2
			if hh.get("rect", false):
				r0 = Rect2(hh.x, hh.y, hh.w, hh.h)
			else:
				r0 = Rect2(hh.x - hh.r * 1.3, hh.y - hh.r * 1.1, hh.r * 2.6, hh.r * 2.2)
			for j in range(maxi(0, floori((r0.position.y - y0) / FC)), mini(ch, ceili((r0.end.y - y0) / FC) + 1)):
				for i in range(maxi(0, floori((r0.position.x - x0) / FC)), mini(cw, ceili((r0.end.x - x0) / FC) + 1)):
					var k := j * cw + i
					if m[k] != 0 or on.has(k):
						continue
					var x := x0 + i * FC + FC / 2.0
					var y := y0 + j * FC + FC / 2.0
					var inside := false
					if hh.get("rect", false):
						inside = r0.has_point(Vector2(x, y))
					else:
						inside = Vector2(x - hh.x, (y - hh.y) * 1.2).length() < hh.r * 1.25
					if inside:
						on[k] = true
						out.append(k)
	return out


## 10) 바닥 위 CEIL_N 칸(보이는 벽 앞면)은 거리 0
func _st_face(t0: int, b: int) -> bool:
	var m: PackedByteArray = _m.m
	if _pk == 0:
		_pk = 1
	while _pk < ch:
		var r := _pk * cw
		var s := m.find(1, r)
		while s >= 0 and s < r + cw:
			var e := m.find(0, s)
			if e < 0 or e > r + cw:
				e = r + cw
			var z := m.find(0, s - cw)   # 바로 위가 벽인 칸
			while z >= 0 and z < e - cw:
				for q in mini(CEIL_N, _pk):
					cd[z - q * cw] = 0
				z = m.find(0, z + 1)
			s = m.find(1, e)
		_pk += 1
		if _over(t0, b):
			break
	return _pk >= ch


## 11·12) 가장 가까운 앞면까지의 거리 (가로세로 10, 대각 14, 최대 255). 모두 0이거나 모두 먼 16칸은 건너뛰어요
func _st_dist1(t0: int, b: int) -> bool:
	while _pk < ch:
		var r := _pk * cw
		var re := r + cw
		var k := r
		while k < re:
			var e := mini(k + 16, re)
			var c := cd.slice(k, e)
			if c.count(0) == e - k:
				k = e
				continue
			if c.count(255) == e - k and (k == r or cd[k - 1] == 255):
				if _pk == 0:
					k = e
					continue
				var lo := maxi(k - 1, r) - cw
				var hi := mini(e + 1, re) - cw
				if cd.slice(lo, hi).count(255) == hi - lo:
					k = e
					continue
			while k < e:
				var v := cd[k]
				if v != 0:
					if k > r: v = mini(v, cd[k - 1] + 10)
					if _pk > 0:
						v = mini(v, cd[k - cw] + 10)
						if k > r: v = mini(v, cd[k - cw - 1] + 14)
						if k < re - 1: v = mini(v, cd[k - cw + 1] + 14)
					cd[k] = v
				k += 1
		_pk += 1
		if _over(t0, b):
			break
	return _pk >= ch


func _st_dist2(t0: int, b: int) -> bool:
	while _pk < ch:
		var j := ch - 1 - _pk
		var r := j * cw
		var re := r + cw
		var k := re - 1
		while k >= r:
			var s := maxi(k - 15, r)   # s ~ k
			var c := cd.slice(s, k + 1)
			if c.count(0) == k + 1 - s:
				k = s - 1
				continue
			if c.count(255) == k + 1 - s and (k == re - 1 or cd[k + 1] == 255):
				if j == ch - 1:
					k = s - 1
					continue
				var lo := maxi(s - 1, r) + cw
				var hi := mini(k + 2, re) + cw
				if cd.slice(lo, hi).count(255) == hi - lo:
					k = s - 1
					continue
			while k >= s:
				var v := cd[k]
				if v != 0:
					if k < re - 1: v = mini(v, cd[k + 1] + 10)
					if j < ch - 1:
						v = mini(v, cd[k + cw] + 10)
						if k < re - 1: v = mini(v, cd[k + cw + 1] + 14)
						if k > r: v = mini(v, cd[k + cw - 1] + 14)
					cd[k] = v
				k -= 1
		_pk += 1
		if _over(t0, b):
			break
	return _pk >= ch


func _side(gx: int, gy: int, dx: int, dy: int, t: float) -> bool:
	if not cell.has(_k(gx + dx, gy + dy)):
		return false
	var o = ops.get(_k(gx, gy) + "|" + _k(gx + dx, gy + dy))
	if o == null:
		return false
	return absf(t - o.c) < o.w / 2.0


func _sidev(cellv: Dictionary, opsv: Dictionary, gx: int, gy: int, dx: int, dy: int, t: float) -> bool:
	if not cellv.has(Vector2i(gx + dx, gy + dy)):
		return false
	var o = opsv.get(Vector4i(gx, gy, gx + dx, gy + dy))
	if o == null:
		return false
	return absf(t - o.c) < o.w / 2.0


## 벽 테두리를 매끈한 선분으로: [a, b, a, b, ...] (마스크 좌표 × FC = 월드 px, 스레드에서 불러도 돼요)
## 8px 계단 모서리를 그대로 쓰면 둥근 몸이 걸려요. 윤곽을 따라 eps칸까지 깎아 비스듬한 선으로 펴요.
## 바닥 한가운데 아주 작은 벽 부스러기(SPECK 칸 미만) 를 바닥으로 메워요.
## 너무 작아서 벽 선(wall_segments)이 안 생기는데 벽 속 막기는 벽으로 봐서, 밟으면 되돌려져 끼었어요.
const SPECK := 40
func _fill_specks() -> void:
	var seen := PackedByteArray()
	seen.resize(cw * ch)
	var n := cw * ch
	for k0 in n:
		if a[k0] == 1 or seen[k0] != 0:
			continue
		var i0 := k0 % cw
		# 바닥에 붙은 벽 칸에서만 시작 (벽 속 깊은 곳은 건너뛰어요)
		if not ((i0 > 0 and a[k0 - 1] == 1) or (i0 < cw - 1 and a[k0 + 1] == 1) or (k0 >= cw and a[k0 - cw] == 1) or (k0 + cw < n and a[k0 + cw] == 1)):
			continue
		var comp := PackedInt32Array([k0])
		seen[k0] = 1
		var h := 0
		var big := false
		while h < comp.size():
			var k: int = comp[h]
			h += 1
			var ii := k % cw
			if ii == 0 or ii == cw - 1 or k < cw or k >= n - cw:
				big = true   # 맵 가장자리에 닿음 = 바깥 벽
				break
			for q in [k - 1, k + 1, k - cw, k + cw]:
				if a[q] != 0:
					continue
				if seen[q] == 2:   # 이미 큰 벽으로 판정된 곳과 이어짐
					big = true
				elif seen[q] == 0:
					seen[q] = 1
					comp.append(q)
			if big or comp.size() >= SPECK:
				big = true
				break
		if big:
			for k in comp:
				seen[k] = 2   # 큰 벽 (다음에 여기 닿는 조각도 큰 벽)
		else:
			for k in comp:
				a[k] = 1


## 벽 선: 바닥·벽 경계 칸 변을 그대로 이어 붙여요 (보이는 벽 = 부딪히는 벽).
## 예전엔 BitMap.opaque_to_polygons 로 다듬었는데, 맵 바깥 벽 안쪽 테두리와 바깥 벽에 가늘게 이어진 바위의 테두리를
## 돌려주지 않아서, 그 벽 속으로 걸어 들어가 끼었어요. eps 는 예전 호출과 맞추려고 남겨 둬요 (안 써요).
func wall_segments(_eps: float = 1.6) -> PackedVector2Array:
	if done() and not segs.is_empty():   # 나눠 만들기·generate 가 이미 만들어 뒀어요
		return segs
	var out := PackedVector2Array()
	var F := float(FC)
	# 가로 변: j 줄 위쪽 변 (j-1 줄과 j 줄 사이)
	for j in range(1, ch):
		var r0 := (j - 1) * cw
		var r1 := j * cw
		var run := -1
		for i in cw + 1:
			var e := i < cw and a[r0 + i] != a[r1 + i]
			if e and run < 0:
				run = i
			elif not e and run >= 0:
				out.append(Vector2(run * F, j * F))
				out.append(Vector2(i * F, j * F))
				run = -1
	# 세로 변: i 칸 왼쪽 변 (i-1 칸과 i 칸 사이)
	for i in range(1, cw):
		var run := -1
		for j in ch + 1:
			var e := j < ch and a[j * cw + i - 1] != a[j * cw + i]
			if e and run < 0:
				run = j
			elif not e and run >= 0:
				out.append(Vector2(i * F, run * F))
				out.append(Vector2(i * F, j * F))
				run = -1
	return out


func at(i: int, j: int) -> int:
	if i < 0 or j < 0 or i >= cw or j >= ch:
		return 0
	return a[j * cw + i]


# ------------------------------------------------------------------ 4. 픽셀 색 (fChunk 한 점)
func color_at(x: int, y: int) -> Color:
	var i := floori(float(x - x0) / FC)
	var j := floori(float(y - y0) / FC)
	var r := 0.0
	var g := 0.0
	var b := 0.0
	if at(i, j) == 1:
		var t := fvn(x, y, 46)
		var in_b := false
		if th.has("bfl") and not br.is_empty():
			if br.sq:
				in_b = maxf(absf(x - br.cx), absf(y - br.cy)) < br.R
			else:
				in_b = Vector2(x - br.cx, y - br.cy).length() < br.R * (0.9 + 0.1 * fvn(x, y, 50))
		var fl: Array = th.bfl if in_b else th.fl
		r = fl[0][0] + (fl[1][0] - fl[0][0]) * t
		g = fl[0][1] + (fl[1][1] - fl[0][1]) * t
		b = fl[0][2] + (fl[1][2] - fl[0][2]) * t
		if th.has("tile"):
			var tx := floorf(x / 32.0)
			var ty := floorf(y / 32.0)
			if fh(tx + 31, ty * 7 + 5) < 0.025 or (fvn(x, y, 260) < 0.18 and fh(tx, ty + 9) < 0.35):
				var nn := fh(x >> 2, y >> 2)
				r = 70 + nn * 14
				g = 60 + nn * 10
				b = 50 + nn * 8
		if th.has("moss"):
			var mn := fvn(x + 3000, y, 150) + (fvn(x, y, 40) - 0.5) * 0.35
			if mn > 0.6:
				var p := minf(0.75, (mn - 0.6) * 4)
				r += (th.moss[0] - r) * p
				g += (th.moss[1] - g) * p
				b += (th.moss[2] - b) * p
			var sn := fvn(x, y + 4000, 190)
			if sn < 0.24:
				var p := minf(0.5, (0.24 - sn) * 4)
				r += (th.soil[0] - r) * p
				g += (th.soil[1] - g) * p
				b += (th.soil[2] - b) * p
		var hn := fh(x >> 2, y >> 2)
		if hn < 0.06:
			r *= 0.8; g *= 0.8; b *= 0.8
		elif hn > 0.97:
			r *= 1.15; g *= 1.15; b *= 1.15
		if th.has("tile"):
			var tx := posmod(x, 32)
			var ty := posmod(y, 32)
			if tx < 2 or ty < 2:
				r *= 0.8; g *= 0.8; b *= 0.83
			else:
				var tt := (fh(floorf(x / 32.0), floorf(y / 32.0)) * 0.22 - 0.11) * 0.45
				r *= 1 + tt; g *= 1 + tt; b *= 1 + tt
		var lava := th.has("lava")
		var cr := absf(fvn(x, y, 60.0 if th.has("tile") else (58.0 if lava else 34.0)) - 0.5)
		if lava and fvn(x + 311, y, 140) < 0.42:
			cr += 1
		if th.has("dune"):
			cr += 1
		if not lava and fvn(x + 77, y, 160) < (0.75 if th.has("tile") else 0.55):
			cr += 1
		if cr < 0.018:
			if lava:
				var p := 1 - cr / 0.018
				r = r + (255 - r) * p
				g = g + (110 - g) * p * 0.9
				b = b * (1 - p) + 30 * p
			else:
				r *= 0.55; g *= 0.55; b *= 0.55
		if th.has("dune"):
			var w := sin(y * 0.09 + fvn(x, y, 80) * 9)
			if w > 0.85:
				r *= 1.07; g *= 1.07; b *= 1.05
			elif w < -0.8:
				r *= 0.9; g *= 0.9; b *= 0.9
		if th.has("spk") and fh(x >> 1, y >> 1) < 0.004:
			var sp: Array = th.bspk if in_b else th.spk
			r = sp[0]; g = sp[1]; b = sp[2]
		var sh := 0.0
		for k in range(1, 4):
			if at(i, j - k) == 0:
				sh = (4 - k) / 3.0
				break
		if sh == 0.0 and (at(i - 1, j) == 0 or at(i + 1, j) == 0):
			sh = 0.35
		var f := 1 - 0.42 * sh
		r *= f; g *= f; b *= f
	else:
		var k := 0
		for q in range(1, FWH / FC + 1):
			if at(i, j + q) == 1:
				k = (y0 + (j + q) * FC) - y
				break
		var face: Array = th.face
		var rim: Array = th.rim
		if k > 0 and k <= FWH:
			var tile := th.has("tile")
			var kk := float(k) / FWH
			var rh := 10 if tile else 9
			var row := floori(y / float(rh))
			var off := (posmod(row, 2)) * (11 if tile else 7)
			var bw := 22 if tile else 15
			var bx := fposmod(x + off + fh(row, 3) * 6, bw)
			var by := posmod(y, rh)
			var st := fh(floorf((x + off) / float(bw)), row)
			var t := 0.25 + kk * 0.6
			r = face[0][0] + (face[1][0] - face[0][0]) * t
			g = face[0][1] + (face[1][1] - face[0][1]) * t
			b = face[0][2] + (face[1][2] - face[0][2]) * t
			var v := 0.85 + st * 0.3
			r *= v; g *= v; b *= v
			if th.has("cob"):
				var cb := fcob(x, y, th.cob)
				r = face[0][0] + (face[1][0] - face[0][0]) * t
				g = face[0][1] + (face[1][1] - face[0][1]) * t
				b = face[0][2] + (face[1][2] - face[0][2]) * t
				var v2 := 0.75 + cb.y * 0.5 - cb.z * 0.25
				r *= v2; g *= v2; b *= v2
				if cb.x < 2.2:
					r *= 0.35; g *= 0.35; b *= 0.35
				if th.has("vein") and cb.y > (0.97 if not th.has("lava") else 0.86):
					r += (th.vein[0] - r) * 0.75
					g += (th.vein[1] - g) * 0.75
					b += (th.vein[2] - b) * 0.75
			elif bx < 2 or by < 2:
				r *= 0.55; g *= 0.55; b *= 0.55
			if th.has("vein") and th.has("lava") and absf(fvn(x, y, 26) - 0.5) < 0.03 and fh(x >> 3, y >> 3) < 0.6:
				r += (th.vein[0] - r) * 0.95
				g += (th.vein[1] - g) * 0.95
				b += (th.vein[2] - b) * 0.95
			if k > FWH - 4:
				r = rim[0]; g = rim[1]; b = rim[2]
			if k < 5:
				r *= 0.7; g *= 0.7; b *= 0.7
		elif not th.has("voidc"):
			var n := fvn(x, y, 46)
			var fl: Array = th.fl
			r = (fl[0][0] + (fl[1][0] - fl[0][0]) * n) * 0.78
			g = (fl[0][1] + (fl[1][1] - fl[0][1]) * n) * 0.78
			b = (fl[0][2] + (fl[1][2] - fl[0][2]) * n) * 0.78
			if th.has("moss"):
				var mn := fvn(x + 3000, y, 110) + (fvn(x, y, 30) - 0.5) * 0.4
				if mn > 0.55:
					var p := minf(0.85, (mn - 0.55) * 4)
					r += (th.moss[0] * 0.8 - r) * p
					g += (th.moss[1] * 0.8 - g) * p
					b += (th.moss[2] * 0.8 - b) * p
			if th.has("dune"):
				var w := sin(x * 0.016 + y * 0.03 + fvn(x, y, 140) * 7)
				r = th.top[0] * 1.62 + w * 16
				g = th.top[1] * 1.75 + w * 12
				b = th.top[2] * 1.7 + w * 9
			var bump := 0.5 if th.has("dune") else fvn(x, y, 22)
			if bump > 0.7:
				r *= 1.18; g *= 1.18; b *= 1.15
			elif bump < 0.25:
				r *= 0.72; g *= 0.72; b *= 0.74
			if th.has("cob"):
				if fcob(x, y, th.cob * 2.2).x < 2:
					r *= 0.6; g *= 0.6; b *= 0.6
			if at(i - 1, j) == 1 or at(i + 1, j) == 1 or at(i, j - 1) == 1:
				r = rim[0] * 0.85; g = rim[1] * 0.85; b = rim[2] * 0.85
		else:
			var c := fvn(x, y, 160)
			r = th.top[0] + c * 90
			g = th.top[1] + c * 34
			b = th.top[2] + c * 8
			if fh(x >> 2, y >> 2) < 0.003:
				r = 255; g = 170; b = 80
	return Color8(clampi(int(r), 0, 255), clampi(int(g), 0, 255), clampi(int(b), 0, 255))


## 월드 영역을 2px 픽셀로 칠한 그림 (웹판 fChunk와 같은 해상도)
func render(rect: Rect2i) -> Image:
	var w := rect.size.x / 2
	var h := rect.size.y / 2
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGB8)
	for py in h:
		for px in w:
			img.set_pixel(px, py, color_at(rect.position.x + px * 2, rect.position.y + py * 2))
	img.resize(w * 2, h * 2, Image.INTERPOLATE_NEAREST)
	return img


## 전체 지도 (마스크 1칸 = 1픽셀)
func overview() -> Image:
	var img := Image.create_empty(cw, ch, false, Image.FORMAT_RGB8)
	var fl: Array = th.fl
	var c_floor := Color8(fl[1][0], fl[1][1], fl[1][2])
	var c_wall := Color8(th.top[0], th.top[1], th.top[2])
	for j in ch:
		for i in cw:
			img.set_pixel(i, j, c_floor if a[j * cw + i] == 1 else c_wall)
	for rm in rooms:
		var c := Color.WHITE
		if rm.get("boss", false):
			c = Color(1, 0.3, 0.3)
		elif rm.get("camp", false):
			c = Color(1, 0.85, 0.3)
		elif rm.midb:
			c = Color(1, 0.6, 0.2)
		elif rm.safe:
			c = Color(0.4, 1, 0.5)
		elif rm.get("filler", false):
			continue
		var ci := floori((rm.cx - x0) / float(FC))
		var cj := floori((rm.cy - y0) / float(FC))
		for oy in range(-6, 7):
			for ox in range(-6, 7):
				if ox * ox + oy * oy <= 36:
					var pi := ci + ox
					var pj := cj + oy
					if pi >= 0 and pj >= 0 and pi < cw and pj < ch:
						img.set_pixel(pi, pj, c)
	return img
