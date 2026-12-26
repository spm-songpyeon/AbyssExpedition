extends RefCounted
const Height = preload("res://scripts/height.gd")   # class_name 을 쓰면 PC판 뼈대가 바뀌어서 이렇게 불러요
## 높이(Z) 규칙을 모두 모아 둔 곳. 높이가 필요한 것은 여기 함수만 써요 (단·턱·짚라인·벽 거미·날아가는 것…)
##
## 땅 높이: Field.hz (8px 칸마다 0 · 48 · 96 …). 높은 단 = 48, 계단은 그 사이를 이어요
## 몸 높이: 땅 높이 + 떠 있는 높이(sprite.lift). 뛰어내리기·짚라인·벽 타기는 lift 를 움직여요
## 좌표: position 은 "화면에 보이는 자리"예요. 실제 땅 위 자리는 y 에 높이를 더한 값 (flat())
## 막히는 규칙
##   걷기: 절벽은 벽과 같아요 (계단으로 오르내리고, 가장자리에서 뛰어내려요)
##   눈·탄환: 한 층(48) 차이는 서로 닿고, 두 층부터는 위에서도 아래에서도 안 닿아요 (SHOT)
##   범위 공격: 터진 자리에서 두 층 넘게 차이 나면 안 닿아요 (area_hits)
##   근접: 높이 차이가 MELEE 넘으면 안 닿아요

const LV := 48.0      # 한 단 높이 (화면 px)
const MELEE := 30.0   # 근접 공격이 닿는 높이 차이
const SHOT := 60.0    # 탄환·시야가 넘어가는 높이 차이

## Field.hk 칸 종류
const K_NONE := 0
const K_TOP := 1      # 단 위
const K_CLIFF := 2    # 남쪽 절벽 면
const K_STAIR := 3    # 계단
const K_RIM := 4      # 옆·뒤 가장자리 돌
const K_CHEEK := 5    # 계단 옆 돌


## 이 맵에 높이가 있는지 (미리보기 연습장·마을·높이 없는 막은 없음)
static func on(dg) -> bool:
	return dg is Dungeon and dg.field != null and not dg.field.hz.is_empty() and not dg.field.soft   # 부드러운 언덕은 평지와 같은 규칙


static func ground(dg, p: Vector2) -> float:
	return dg.ground(p) if on(dg) else 0.0


## 캐릭터의 지금 높이 (땅 + 떠 있는 높이)
static func z_of(n: Node2D, dg) -> float:
	var s = n.get("sprite")
	return ground(dg, n.position) + (float(s.lift) if s != null else 0.0)


## 실제 땅 위 자리 (화면 자리 → 높이를 편 자리)
static func flat(dg, p: Vector2) -> Vector2:
	return p + Vector2(0, ground(dg, p))


## 보이는지·쏠 수 있는지
static func sight(dg, a: Vector2, b: Vector2) -> bool:
	if not on(dg):
		return dg.line_clear(a, b)
	return absf(dg.ground(a) - dg.ground(b)) <= SHOT and air_clear(dg, a, b)


## 두 자리 사이 하늘이 트였는지 (높이 차이는 안 따져요: 짚라인 줄)
static func air_clear(dg, a: Vector2, b: Vector2) -> bool:
	var top := maxf(dg.ground(a), dg.ground(b)) + SHOT
	var n := int(a.distance_to(b) / (Dungeon.TILE * 0.4)) + 1
	for i in n + 1:
		if not _open(dg, a.lerp(b, float(i) / n), top):
			return false
	return true


static func _open(dg, p: Vector2, top: float) -> bool:
	if dg.kind_at(p) == K_NONE:
		return dg.walkable(p)
	return dg.ground(p) <= top


## 높이 z 에서 쏜 탄환이 이 자리를 지나갈 수 있는지
static func shot_ok(dg, p: Vector2, z: float) -> bool:
	return _open(dg, p, z + SHOT) if on(dg) else dg.walkable(p)


## 높이 z 에서 쏜 탄환에 이 자리에 선 것이 맞는지
static func shot_hits(dg, p: Vector2, z: float) -> bool:
	return not on(dg) or absf(dg.ground(p) - z) <= SHOT


## 자리 c 에서 터진 범위 공격이 p 에 닿는 높이인지 (절벽 면에서 터지면 위아래 모두)
static func area_hits(dg, c: Vector2, p: Vector2) -> bool:
	if not on(dg) or dg.kind_at(c) in [K_CLIFF, K_RIM, K_CHEEK]:
		return true
	return absf(dg.ground(p) - dg.ground(c)) <= SHOT


## 근접 공격이 닿는 높이인지
static func reach(dg, a: Vector2, b: Vector2) -> bool:
	return not on(dg) or absf(dg.ground(a) - dg.ground(b)) <= MELEE


## 노릴 수 있는 적인지: 원거리는 보이면, 근접은 걸어가서 바로 닿으면
static func sees(dg, a: Vector2, b: Vector2, melee: bool) -> bool:
	return dg.line_clear(a, b) if melee else sight(dg, a, b)


# ------------------------------------------------------------------ 오르내리는 느낌 (계단 · 비탈). 영웅 · 용병 · 소환수 · 몬스터가 모두 같아요
const UP := 0.72        # 계단을 오를 때 걸음 빠르기 (한 층이 0.4초뿐이라 이만큼은 늦춰야 느껴져요)
const DOWN := 0.86      # 계단을 내려갈 때
const CLIMB := 0.82     # 비탈을 오를 때 (계단보다 길어서 조금만)
const RUN := 1.1        # 비탈을 달려 내려갈 때
const STEP_H := 4.5     # 계단에서 몸이 들썩이는 높이 (px)
const STEP_L := 32.0    # 계단 몇 px 마다 한 번 (디딤판 두 칸)
const DUST := {"cave": Color(0.55, 0.52, 0.48), "castle": Color(0.6, 0.6, 0.64), "hell": Color(0.52, 0.44, 0.46), "desert": Color(0.86, 0.64, 0.44), "ice": Color(0.9, 0.95, 1.0)}


## 부드러운 언덕(1막 바위 언덕 · 4막 모래 능선)의 높이 px. 그림과 걸음에만 써요 (막히는 규칙은 평지)
static func swell(dg, p: Vector2) -> float:
	if not dg is Dungeon or dg.field == null or dg.field.hs.is_empty():
		return 0.0
	var f: Field = dg.field
	var w: int = f.cw / 2
	var x := p.x / 16.0 - 0.5
	var y := p.y / 16.0 - 0.5
	var i := floori(x)
	var j := floori(y)
	if i < 0 or j < 0 or i >= w - 1 or j >= f.ch / 2 - 1:
		return 0.0
	var k := j * w + i
	return lerpf(lerpf(f.hs[k], f.hs[k + 1], x - i), lerpf(f.hs[k + w], f.hs[k + w + 1], x - i), y - j) * Field.HU


## 서 있는 자리의 높이 px (계단 언덕 · 부드러운 언덕 모두)
static func tall(dg, p: Vector2) -> float:
	return maxf(ground(dg, p), swell(dg, p))


static func stair(dg, p: Vector2) -> bool:
	return dg is Dungeon and dg.stair_at(p)


## dir 쪽으로 걸을 때 빠르기 (1 = 평지)
static func pace(dg, p: Vector2, dir: Vector2) -> float:
	if dir == Vector2.ZERO or not dg is Dungeon:
		return 1.0
	var d := dir.normalized()
	if dg.stair_at(p):   # 계단은 모두 남쪽을 봐요: 위로 가면 오르는 것
		return lerpf(DOWN, UP, clampf(0.5 - d.y * 0.5, 0.0, 1.0))
	if dg.field == null or dg.field.hs.is_empty():
		return 1.0
	var g := (swell(dg, p + d * 20.0) - swell(dg, p - d * 20.0)) / 40.0
	return clampf(1.0 - g * 0.36, CLIMB, RUN) if absf(g) > 0.06 else 1.0


## 걸음마다 몸이 뜨는 높이 px (서 있는 자리로만 정해서, 멀티에서도 모두 같게 보여요)
static func step_bob(dg, p: Vector2) -> float:
	if not dg is Dungeon:
		return 0.0
	if dg.stair_at(p):
		return absf(sin(PI * p.y / STEP_L)) * STEP_H
	var h := swell(dg, p)
	if h < 4.0:
		return 0.0
	var g := Vector2(swell(dg, p + Vector2(12, 0)) - swell(dg, p - Vector2(12, 0)), swell(dg, p + Vector2(0, 12)) - swell(dg, p - Vector2(0, 12))).length() / 24.0
	return absf(sin(PI * h / 16.0)) * minf(3.0, g * 4.0)


## 영웅 그림이 매 걸음 불러요: 계단·비탈에서 몸이 들썩이고, 디딜 때 발밑에 먼지가 조금 나요
static func tread(s: Node2D, n: Node2D, dg) -> void:
	var b := 0.0
	if s.moving and n.get("air") == null:
		b = step_bob(dg, n.position)
	if s.bob == b:
		return
	var up: bool = b > s.bob
	if up and not s.bob_up and n.is_visible_in_tree():   # 막 디딘 순간
		var f := FX.new()
		f.kind = FX.Kind.BURST
		f.position = n.position + Vector2(0, 15)
		f.col = DUST.get(dg.field.decor if dg is Dungeon and dg.field != null else "", Color(0.68, 0.62, 0.5)) * Color(1, 1, 1, 0.8)
		f.life = 0.38
		for i in 3:
			f.parts.append([Vector2(randf_range(-7, 7), 0), Vector2(randf_range(-46, 46), randf_range(-26, 4))])
		FXBatch.on(n.world.fx_layer, 0).add(f)
	s.bob_up = up
	s.bob = move_toward(s.bob, b, 1.6)


# ------------------------------------------------------------------ 움직임
## 걷기 전에 불러요. 가려는 쪽이 턱이면 뛰어내리고(true), 거미(climb)는 절벽을 기어올라요
## goal: 지금 향하는 자리. 같은 단 위에서 움직이는 거면 뛰지 않아요 (INF = 방향키처럼 자리가 없음)
static func step(n: Node2D, dg, dir: Vector2, goal := Vector2.INF, climb := false) -> bool:
	if not on(dg) or dir == Vector2.ZERO:
		return false
	var k: int = dg.kind_at(n.position)
	if climb and (k == K_NONE or k == K_TOP) and goal != Vector2.INF and dg.kind_at(goal) == K_TOP and dg.ground(goal) > dg.ground(n.position):
		var u: Vector2 = goal if dg.at_ledge(n.position, goal, true) else dg.climb_to(n.position, dir, _size(n) + 8.0)
		if u != Vector2.INF:
			var a := Air.new(n.position, u, 0.55 * maxf(1.0, (dg.ground(u) - dg.ground(n.position)) / LV * 0.8))
			a.face = -PI / 2
			n.air = a
			return true
	elif k == K_TOP:
		var l := edge(n, dg, dir, goal)
		if l != Vector2.INF:
			hop(n, l)
			return true
	return false


## 지금 dir 쪽으로 뛰어내릴 수 있으면 닿는 자리, 아니면 INF
static func edge(n: Node2D, dg, dir: Vector2, goal := Vector2.INF) -> Vector2:
	if not on(dg) or dg.kind_at(n.position) != K_TOP:
		return Vector2.INF
	if goal != Vector2.INF and dg.at_ledge(n.position, goal, false):   # 길찾기가 고른 뛰는 자리: 방향과 상관없이 (높은 데서 옆으로 뛰면 화면에서는 거의 아래쪽이에요)
		return goal
	if goal != Vector2.INF and (dg.ter_of(goal) == dg.ter_of(n.position) or dg.ground(goal) > dg.ground(n.position)):
		return Vector2.INF   # 같은 단이나 더 높은 데로 가는 중이면 안 뛰어요
	return dg.ledge(n.position, dir, _size(n))


static func _size(n: Node2D) -> float:
	var r = n.get("radius")
	return maxf(22.0, float(r if r != null else 0.0) + 8.0)


static func hop(n: Node2D, to: Vector2) -> void:
	var a := Air.new(n.position, to, clampf(n.position.distance_to(to) / 260.0, 0.24, 0.42) + maxf(0.0, n.position.distance_to(to) - 110.0) / 900.0)
	a.arc = 26.0
	a.dust = true
	n.air = a


## 땅에서 떨어져 움직이는 동안 (뛰어내리기 · 짚라인 · 벽 타기)
class Air extends RefCounted:
	var a: Vector2
	var b: Vector2
	var t := 0.0
	var dur := 0.3
	var arc := 0.0       # 가운데에서 솟는 높이
	var l0 := 0.0        # 시작·끝에 떠 있는 높이
	var l1 := 0.0
	var sag := 0.0       # 가운데에서 처지는 높이 (짚라인 줄)
	var face := INF
	var dust := false
	var zip := false     # 짚라인을 타는 중 (terrain.gd 가 도르래를 그려요)
	var next: Air = null
	var _at := Vector2.INF
	var _za := -1.0      # 떠난 자리의 땅 높이 (그림자가 아래 바닥에 떨어지게)

	func _init(from: Vector2, to: Vector2, d: float) -> void:
		a = from
		b = to
		dur = d

	func k() -> float:
		return clampf(t / dur, 0.0, 1.0)

	## 한 프레임 움직이고, 다음에 쓸 Air 를 돌려줘요 (끝났으면 null)
	func tick(n: Node2D, dt: float) -> Air:
		var s = n.get("sprite")
		if _at != Vector2.INF and n.position.distance_to(_at) > 60.0:   # 순간이동·봉인 등으로 다른 곳에 옮겨졌어요: 그 자리에서 끝
			if s != null:
				s.lift = 0.0
				s.drop = 0.0
			return null
		if _za < 0.0:
			_za = Height.ground(n.world.dungeon, a) - Height.ground(n.world.dungeon, b)
		t += dt
		var q := k()
		if t >= 0.0:   # t 가 음수면 차례를 기다리는 중
			n.position = a.lerp(b, q)
		if s != null:
			s.lift = (lerpf(l0, l1, q) + sin(q * PI) * (arc - sag)) if t >= 0.0 else 0.0
			if t >= 0.0:
				s.face = face if face != INF else (b - a).angle()
			s.moving = not zip and t >= 0.0
			s.drop = _za * (1.0 - q) if t >= 0.0 and _za > 0.0 and n.world.dungeon.kind_at(n.position) != Height.K_TOP else 0.0
		_at = n.position
		if q < 1.0:
			return self
		if s != null:
			s.lift = 0.0
			s.drop = 0.0
		if dust and n.get("world") != null:
			FX.burst(n.world.fx_layer, b + Vector2(0, 8), Color(0.62, 0.58, 0.53), 8, 70)
		n.reset_physics_interpolation()
		return next
