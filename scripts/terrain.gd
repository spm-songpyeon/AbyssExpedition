extends Node2D
const Height = preload("res://scripts/height.gd")   # class_name 을 쓰면 PC판 뼈대가 바뀌어서 이렇게 불러요
## 높은 단에 딸린 것들: 짚라인 · 벽에 매달려 있다가 내려오는 거미. 높이 규칙 자체는 scripts/height.gd
## 자리는 모두 원정 시드로 정해서 멀티에서도 같은 자리예요

const ZIP_N := 3            # 한 맵 짚라인 수 (자리가 없으면 적어져요)
const TOP_H := 84.0         # 출발 기둥 높이
const END_H := 66.0         # 도착 기둥 높이
const HAND := 62.0          # 발밑 자리에서 손까지
const SAG := 14.0           # 줄이 가운데서 처지는 정도
const HANG_H := 84.0        # 거미가 매달려 있는 높이
const HANG_KEYS := ["cspider", "spitter", "huntsp", "silksp", "quillsp", "boltsp", "venomsp", "bombsp"]

var world: Node
var zips: Array = []        # world.interacts 안의 짚라인 {pos, to, kind "zip", ter, lock}
var _floor := Node2D.new()  # 도착 자리 표시 (바닥)
var _t := 0.0


func build(w: Node) -> void:
	world = w
	z_index = 12
	w.add_child(self)
	_floor.z_index = -5
	_floor.draw.connect(_draw_floor)
	w.add_child(_floor)
	_build_zips()
	_hang_spiders()


# ------------------------------------------------------------------ 짚라인
func _build_zips() -> void:
	var dg: Dungeon = world.dungeon
	var rng := RandomNumberGenerator.new()
	rng.seed = Game.run_seed * 41 + Game.act * 557 + 3313
	var ord := range(dg.field.ters.size())   # 높은 데서부터. 언덕 하나에 하나씩
	ord.sort_custom(func(a, b): return int(dg.field.ters[a].z) * 100 - a > int(dg.field.ters[b].z) * 100 - b)
	var done := {}
	for ti in ord:
		if zips.size() >= ZIP_N:
			return
		var t: Dictionary = dg.field.ters[ti]
		if done.has(t.hill):
			continue
		var r := Rect2(t.i0, t.j0, t.w, t.h)
		var best: Array = []
		var bd := 0.0
		for k in 160:
			var a := Vector2(rng.randf_range(r.position.x + 1.0, r.end.x - 1.0), rng.randf_range(r.position.y + 0.9, r.end.y - 0.9)) * Dungeon.TILE
			var b := a + Vector2(rng.randf_range(-450, 450), rng.randf_range(-185, 250))   # 도착 자리가 한 화면에 (위쪽 창·아래 칸에 안 가리고) 같이 보이는 거리까지만
			var d := a.distance_to(b)
			if d < 330.0 or d <= bd or dg.ter_of(a) != ti:
				continue
			if dg.near_ig(a, 130.0) or dg.near_ig(b, 160.0):
				continue
			if not _end_ok(b) or not dg.even(a, 34.0) or not Height.air_clear(dg, a, b) or dg._shut(a, b):
				continue
			if world.interacts.any(func(q): return q.pos.distance_to(a) < 130.0) or world.haz.any(func(q): return q.pos.distance_to(a) < 120.0):
				continue
			bd = d
			best = [a, b]
		if best.is_empty():
			continue
		done[t.hill] = true
		var z := {"pos": best[0], "to": best[1], "kind": "zip", "used": false, "lock": true, "ter": ti, "label": "짚라인"}
		zips.append(z)
		world.interacts.append(z)
		_pole(best[0], TOP_H, true)
		_pole(best[1], END_H, false)


## 도착해도 되는 자리: 일반 방의 평평한 바닥. 보스·중간 보스·안전 방·상점 쪽으로는 안 보내요
func _end_ok(b: Vector2) -> bool:
	var dg: Dungeon = world.dungeon
	if dg.kind_at(b) != Height.K_NONE or not dg.even(b, 70.0) or not world._open_spot(b, 44) or world.in_locked_boss(b):
		return false
	for i in 8:
		if not dg.walkable(b + Vector2.from_angle(i * TAU / 8.0) * 56.0):
			return false
	for rm in dg.field.rooms:
		if (rm.get("boss", false) or rm.get("midb", false) or rm.get("safe", false) or rm.get("shop", false) or rm.get("camp", false)) and dg.fpos(Vector2(rm.cx, rm.cy)).distance_to(b) < float(rm.R) * 1.15:
			return false
	for f in [world.camp_fire, world.town_npc]:
		if f != Vector2.INF and f.distance_to(b) < 260.0:
			return false
	return not world.interacts.any(func(q): return q.pos.distance_to(b) < 130.0) and not world.haz.any(func(q): return q.pos.distance_to(b) < float(q.get("r", 60.0)) + 60.0)


## 기둥 (캐릭터와 앞뒤가 맞게 ent_layer 에)
func _pole(p: Vector2, h: float, start: bool) -> void:
	var n := Node2D.new()
	n.position = p + Vector2(0, -2)
	n.draw.connect(func():
		n.draw_set_transform(Vector2(0, 2), 0, Vector2(1, 0.4))
		n.draw_circle(Vector2.ZERO, 15, Color(0, 0, 0, 0.4))
		n.draw_set_transform(Vector2.ZERO)
		var dk := Color(0.17, 0.11, 0.07)
		var wd := Color(0.45, 0.31, 0.19)
		var lt := Color(0.62, 0.45, 0.28)
		for s in [-1, 1]:   # 버팀목
			n.draw_line(Vector2(s * 12, 2), Vector2(0, -26), dk, 7.0)
			n.draw_line(Vector2(s * 12, 2), Vector2(0, -26), wd, 3.0)
		n.draw_rect(Rect2(-6, -h - 6, 12, h + 8), dk)
		n.draw_rect(Rect2(-4, -h - 4, 8, h + 4), wd)
		n.draw_rect(Rect2(-4, -h - 4, 2, h + 4), lt)
		for y in [18, 24]:   # 감은 밧줄
			n.draw_rect(Rect2(-6, -h + y, 12, 4), Color(0.72, 0.6, 0.4))
		n.draw_rect(Rect2(-6, -h - 8, 12, 4), Color(0.55, 0.56, 0.6))
		if start:   # 출발: 노란 깃발
			var w := sin(_t * 3.0) * 2.0
			n.draw_colored_polygon(PackedVector2Array([Vector2(6, -h - 6), Vector2(28, -h + w), Vector2(6, -h + 8)]), Color(0.98, 0.78, 0.25))
			n.draw_polyline(PackedVector2Array([Vector2(6, -h - 6), Vector2(28, -h + w), Vector2(6, -h + 8)]), dk, 2.0))
	n.set_meta("pole", true)
	world.ent_layer.add_child(n)
	if start:
		_poles.append(n)


var _poles: Array = []


## 줄 위의 점 (k: 0 출발 ~ 1 도착)
func rope(z: Dictionary, k: float) -> Vector2:
	return (z.pos as Vector2).lerp(z.to, k) + Vector2(0, -lerpf(TOP_H, END_H, k) + sin(k * PI) * SAG)


## 타기: 나 → 곁의 용병도 차례로 따라 타요. 타는 동안은 안 맞아요
func ride(z: Dictionary) -> void:
	var p: Player = world.player
	if p.air != null or p.dead:
		return
	p.path = PackedVector2Array()
	p.target = null
	p.velocity = Vector2.ZERO
	_mount(p, z, 0.0)
	Sfx.play("swing_light", p.position)
	var i := 1
	for m in world.living_mercs():
		if m.air == null and m.position.distance_to(z.pos) < 360.0 and world.dungeon.ter_of(m.position) == z.ter:
			_mount(m, z, 0.32 * i)
			i += 1


func _mount(n: Node2D, z: Dictionary, wait: float) -> void:
	var a: Vector2 = z.pos + Vector2(0, 4)
	var walk := Height.Air.new(n.position, a, clampf(n.position.distance_to(a) / 420.0, 0.05, 0.7))
	var to: Vector2 = z.to
	if n is Merc:   # 용병은 내 옆에 내려요 (겹치지 않게)
		to += Vector2.from_angle(n.slot * 2.1 + 0.6) * 30.0
	var zip := Height.Air.new(a, to, (z.pos as Vector2).distance_to(z.to) / 460.0)
	zip.t = -wait
	zip.zip = true
	zip.l0 = TOP_H - HAND
	zip.l1 = END_H - HAND
	zip.sag = SAG
	zip.dust = true
	walk.next = zip
	n.air = walk
	n.buff["inv"] = maxf(float(n.buff.get("inv", 0.0)), walk.dur + wait + zip.dur + 0.3)


func _process(dt: float) -> void:
	_t += dt
	var p: Player = world.player
	if p == null:
		return
	var tr: int = world.dungeon.ter_of(p.position)
	for z in zips:   # 같은 단 위에 올라와 있을 때만 탈 수 있어요
		z.lock = z.ter != tr or p.air != null or p.position.distance_to(z.pos) > 84.0
	for n in _poles:
		if n.position.distance_to(p.position) < 900.0:
			n.queue_redraw()
	queue_redraw()
	_floor.queue_redraw()


func _near(z: Dictionary) -> float:   # 0 멀리 ~ 1 출발 기둥 곁
	return clampf(1.0 - (world.player.position.distance_to(z.pos) - 120.0) / 260.0, 0.0, 1.0)


func _draw() -> void:
	for z in zips:
		var mid: Vector2 = (z.pos + z.to) * 0.5
		if mid.distance_to(world.player.position) > 1300.0:
			continue
		var pts := PackedVector2Array()
		for i in 25:
			pts.append(rope(z, i / 24.0))
		draw_polyline(pts, Color(0.1, 0.07, 0.05, 0.9), 5.0)
		draw_polyline(pts, Color(0.74, 0.62, 0.42), 2.0)
		var nr := _near(z)
		var n := maxi(3, int((z.pos as Vector2).distance_to(z.to) / 90.0))
		for i in n:   # 가는 방향 화살표가 줄을 따라 흘러가요
			var k := fposmod((i + _t * 0.7) / n, 1.0)
			var q := rope(z, k)
			var d := (rope(z, minf(1.0, k + 0.02)) - rope(z, maxf(0.0, k - 0.02))).normalized()
			var o := d.orthogonal()
			var al := (0.45 + 0.55 * nr) * minf(1.0, minf(k, 1.0 - k) * 8.0)
			var tri := PackedVector2Array([q + d * 9.0, q - d * 5.0 + o * 7.0, q - d * 1.0, q - d * 5.0 - o * 7.0])
			draw_colored_polygon(tri, Color(1.0, 0.82, 0.3, al))
	for u in [world.player] + world.mercs + world.others.values():
		if is_instance_valid(u) and _riding(u):
			_draw_pulley(u)


func _riding(u: Node2D) -> bool:
	var a = u.get("air")
	return (a != null and a.zip and a.t >= 0.0) or u.get("zipping") == true


func _draw_pulley(u: Node2D) -> void:
	var h: Vector2 = u.position + Vector2(0, -HAND - float(u.sprite.lift))
	draw_line(h, h + Vector2(-7, 16), Color(0.16, 0.12, 0.1), 3.0)
	draw_line(h, h + Vector2(7, 16), Color(0.16, 0.12, 0.1), 3.0)
	draw_line(h + Vector2(-9, 16), h + Vector2(9, 16), Color(0.5, 0.36, 0.22), 4.0)
	draw_circle(h, 6.0, Color(0.14, 0.13, 0.15))
	draw_circle(h, 4.0, Color(0.62, 0.64, 0.7))
	draw_circle(h, 1.5, Color(0.2, 0.2, 0.24))


## 도착 자리: 늘 옅은 고리, 출발 기둥 가까이 가면 밝게 + 아래 화살표
func _draw_floor() -> void:
	for z in zips:
		var b: Vector2 = z.to
		if b.distance_to(world.player.position) > 1100.0:
			continue
		var nr := _near(z)
		var c := Color(1.0, 0.82, 0.3, 0.3 + 0.6 * nr)
		_floor.draw_set_transform(b, 0, Vector2(1, 0.5))
		var r := 34.0 + sin(_t * 4.0) * 3.0 * nr
		_floor.draw_circle(Vector2.ZERO, r, Color(c, c.a * 0.22))
		_floor.draw_arc(Vector2.ZERO, r, 0, TAU, 32, c, 3.0)
		_floor.draw_set_transform(Vector2.ZERO)


## 가까이 가면 도착 자리에 이름표 (world._draw_labels 가 불러요)
func labels() -> Array:
	var out: Array = []
	for z in zips:
		if _near(z) > 0.35 and world.dungeon.ter_of(world.player.position) == z.ter:
			out.append(z.to + Vector2(0, -END_H - 18.0 + sin(_t * 4.0) * 3.0))
	return out


# ------------------------------------------------------------------ 벽에 매달린 거미
## 몹 수는 그대로: 방마다 원래 있던 거미 1~3마리를 벽 위로 옮겨요. 가까이 가면 내려와서 싸워요 (enemy.gd _hang_tick)
func _hang_spiders() -> void:
	var dg: Dungeon = world.dungeon
	var rng := RandomNumberGenerator.new()
	rng.seed = Game.run_seed * 43 + Game.act * 619 + 91
	var used := {}
	for rm in dg.field.rooms:
		if rm.get("safe", false) or rm.get("boss", false) or rm.get("midb", false) or rm.get("shop", false) or rm.get("camp", false):
			continue
		var c := dg.fpos(Vector2(rm.cx, rm.cy))
		var left := rng.randi_range(1, 3)
		var at: Array = []
		for e in world.enemies():
			if left <= 0:
				break
			if used.has(e) or not e.key in HANG_KEYS or e.minion or e.position.distance_to(c) > float(rm.R) * 1.2:
				continue
			var q := _wall_foot(c, float(rm.R), rng, at)
			if q == Vector2.INF:
				break
			used[e] = true
			at.append(q)
			e.position = q
			e.hang = HANG_H
			e.sprite.lift = HANG_H
			left -= 1


## 키 큰 벽 바로 밑 바닥
func _wall_foot(c: Vector2, R: float, rng: RandomNumberGenerator, at: Array) -> Vector2:
	var dg: Dungeon = world.dungeon
	for t in 60:
		var a := rng.randf_range(PI * 1.05, PI * 1.95)   # 방 위쪽 벽
		var p := c + Vector2(cos(a), sin(a)) * R * 0.5
		while dg.walkable(p) and p.distance_to(c) < R * 1.5:
			p.y -= 8.0
		p.y += 28.0
		if dg.kind_at(p) != 0 or not dg.roomy(p, 18.0) or not dg.walkable(p + Vector2(0, 30)) or at.any(func(q): return q.distance_to(p) < 90.0):
			continue
		var ok := true
		for x in [-20.0, 0.0, 20.0]:   # 위로 벽 앞면이 다 보이는 자리
			for y in range(38, 134, 12):
				if dg.walkable(p + Vector2(x, -y)) or dg.kind_at(p + Vector2(x, -y)) != 0:
					ok = false
			if not dg.walkable(p + Vector2(x, 10)):
				ok = false
		if ok and not world.interacts.any(func(q): return q.pos.distance_to(p) < 120.0):
			return p
	return Vector2.INF
