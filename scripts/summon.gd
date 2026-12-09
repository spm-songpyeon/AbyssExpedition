class_name Summon
extends Node2D
## 소환수·설치물: 해골 궁수, 밴시, 지옥불 정령, 포탑.
## 적은 소환수를 노리지 않아요(플레이어만 노림). 그래서 소환수는 시간이 다 되거나 맵을 떠날 때 사라져요.

var world: Node
var kind := "skel"
var life := -1.0               # -1 = 계속
var rng := 300.0
var rate := 1.0                # 초당 공격
var dmg_fn: Callable           # 공격 피해 (부를 때마다 지금 주문력으로 계산)
var magic := true
var spr := ""                  # 투사체 그림 (없으면 원)
var col := Color(0.8, 0.9, 1)
var speed := 230.0
var still := false             # 포탑: 움직이지 않음
var orbit := 0.0               # 밴시: 플레이어 둘레를 돌아요 (반지름)
var aura_r := 0.0              # 지옥불 정령: 주변 지속 피해
var aura_fn: Callable
var on_shot: Callable          # 공격할 때 추가 효과 (적을 넘겨요)
var hp := 1.0
var mhp := 1.0
var body := 12.0
var label := ""

var _cd := 0.5
var _t := 0.0
var _aura_cd := 0.5
var _ang := 0.0
var _flash := 0.0


func _physics_process(dt: float) -> void:
	_t += dt
	_flash = maxf(0.0, _flash - dt)
	if life > 0 and _t >= life:
		FX.burst(world.fx_layer, position, col, 12, 120)
		queue_free()
		return
	var p: Node2D = world.player
	if p == null:
		return
	var tgt := _pick_target()
	if orbit > 0:
		_ang += dt * 1.6
		position = position.lerp(p.position + Vector2(cos(_ang), sin(_ang) * 0.7) * orbit, minf(1.0, dt * 6.0))
	elif not still:
		var goal: Vector2 = p.position + Vector2(-40, 30).rotated(float(get_index()) * 1.3)
		if tgt and position.distance_to(tgt.position) > rng * 0.9:
			goal = tgt.position
		if position.distance_to(p.position) > 520:
			position = p.position + Vector2(randf_range(-30, 30), 30)   # 너무 멀어지면 옆으로 불러와요
		elif position.distance_to(goal) > 20:
			var nxt := position + (goal - position).normalized() * speed * dt
			if world.dungeon.walkable(nxt):
				position = nxt
	_cd -= dt
	if tgt and _cd <= 0 and position.distance_to(tgt.position) <= rng:
		_cd = 1.0 / rate
		_attack(tgt)
	if aura_r > 0:
		_aura_cd -= dt
		if _aura_cd <= 0:
			_aura_cd = 0.5
			for e in world.enemies():
				if not e.dead and e.position.distance_to(position) < aura_r + e.radius:
					e.take_hit(aura_fn.call(), true, world.player, false)
	queue_redraw()


func _pick_target() -> Node2D:
	var best: Node2D = null
	var bd := 1e9
	for e in world.enemies():
		if e.dead:
			continue
		var d: float = e.position.distance_to(position) - (400.0 if e.marked > 0 else 0.0)
		if d < bd and e.position.distance_to(position) < rng + 260:
			bd = d
			best = e
	return best


func _attack(e: Node2D) -> void:
	_flash = 0.15
	var pr := Projectile.new()
	pr.world = world
	pr.position = position
	pr.vel = (e.position - position).normalized() * 600
	pr.dmg = dmg_fn.call()
	pr.magic = magic
	pr.spr = spr
	pr.col = col
	pr.crit_ok = false
	pr.max_dist = rng + 80
	pr.home = e
	if on_shot.is_valid():
		pr.on_hit = on_shot
	world.proj_layer.add_child(pr)


func _draw() -> void:
	var a := 1.0 if life < 0 else clampf((life - _t) * 2.0, 0.3, 1.0)
	var bob := sin(_t * 4.0) * 3.0
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.5))
	draw_circle(Vector2(0, 4), body * 0.9, Color(0, 0, 0, 0.3 * a))
	draw_set_transform(Vector2.ZERO)
	var c := col.lightened(0.4) if _flash > 0 else col
	match kind:
		"turret":
			draw_rect(Rect2(-12, -14, 24, 14), Color(0.3, 0.3, 0.36, a))
			draw_circle(Vector2(0, -20), 9, Color(c, a))
			draw_line(Vector2(0, -20), Vector2(16, -24), Color(0.2, 0.2, 0.25, a), 4)
		"banshee":
			var pts := PackedVector2Array([Vector2(-11, -8 + bob), Vector2(0, -34 + bob), Vector2(11, -8 + bob), Vector2(6, 4 + bob), Vector2(0, -2 + bob), Vector2(-6, 4 + bob)])
			draw_colored_polygon(pts, Color(c, 0.75 * a))
			draw_circle(Vector2(-3, -24 + bob), 2, Color(0.1, 0, 0.2, a))
			draw_circle(Vector2(3, -24 + bob), 2, Color(0.1, 0, 0.2, a))
		"hell":
			draw_circle(Vector2(0, -22 + bob), 14, Color(1, 0.45, 0.1, 0.5 * a))
			draw_circle(Vector2(0, -22 + bob), 9, Color(1, 0.8, 0.3, a))
			if aura_r > 0:
				draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.62))
				draw_arc(Vector2.ZERO, aura_r, 0, TAU, 40, Color(1, 0.4, 0.1, 0.35 * a), 2)
		_:
			draw_rect(Rect2(-5, -26, 10, 18), Color(0.85, 0.83, 0.75, a))
			draw_circle(Vector2(0, -31), 6, Color(0.92, 0.9, 0.82, a))
			draw_circle(Vector2(-2, -32), 1.5, Color(c, a))
			draw_circle(Vector2(2, -32), 1.5, Color(c, a))
			draw_line(Vector2(6, -28), Vector2(9, -12), Color(0.5, 0.35, 0.2, a), 2)
