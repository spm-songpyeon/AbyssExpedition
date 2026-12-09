class_name Summon
extends Node2D
## 소환수·설치물: 해골 궁수, 밴시, 지옥불 정령, 포탑.
## 강령술사 소환수는 언데드라 성기사·성직자의 신성 효과(회복·보호막·무적)를 받지 않아요.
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
var on_gone: Callable          # 사라질 때 (증강: 화염 군주 폭발)
var haste_t := 0.0             # 공격 속도 2배 남은 시간 (증강: 피의 계약)
var pierce := 0                # 투사체 관통 (증강: 해골 마법사)
var puppet := false            # 멀티: 다른 사람 소환수 그림자 (움직임은 Ghost 가 넣어 줘요)
var _to := Vector2.ZERO
var hp := 1.0
var mhp := 1.0
var body := 12.0
var label := ""
var lead: Node2D = null       # 따라다니는 주인 (없으면 플레이어). 용병 소환수는 그 용병
var free_ai := false          # 지옥불 정령: 주인을 따라다니지 않고 혼자 적을 찾아 움직여요
var undead := true
var _cmd_t := 0.0             # R 강제 이동 남은 시간
var _cmd_pos := Vector2.ZERO
var _path := PackedVector2Array()
var _repath := 0.0

var _cd := 0.5
var _t := 0.0
var _aura_cd := 0.5
var _ang := 0.0
var _flash := 0.0


func _physics_process(dt: float) -> void:
	_t += dt
	if puppet:
		position = position.lerp(_to, minf(1.0, dt * 14.0))
		queue_redraw()
		return
	_flash = maxf(0.0, _flash - dt)
	haste_t = maxf(0.0, haste_t - dt)
	if life > 0 and _t >= life:
		FX.burst(world.fx_layer, position, col, 12, 120)
		if on_gone.is_valid():
			on_gone.call()
		queue_free()
		return
	var p: Node2D = lead if lead and is_instance_valid(lead) else world.player
	if p == null:
		return
	if lead and not is_instance_valid(lead):
		queue_free()
		return
	var tgt := _pick_target()
	if free_ai:
		_free_move(dt, tgt)
	elif orbit > 0:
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
		_cd = 1.0 / (rate * (2.0 if haste_t > 0 else 1.0))
		_attack(tgt)
	if aura_r > 0:
		_aura_cd -= dt
		if _aura_cd <= 0:
			_aura_cd = 0.5
			world.dmg_tag = "pet"
			for e in world.enemies():
				if not e.dead and e.position.distance_to(position) < aura_r + e.radius:
					e.take_hit(aura_fn.call(), true, _src(), false)
			world.dmg_tag = ""
	queue_redraw()


func _src() -> Node:
	return lead if lead and is_instance_valid(lead) else world.player


## R 을 다시 누르면: 그 곳으로 강제 이동 (도착하거나 4초 지나면 다시 혼자 싸워요)
func command(to: Vector2) -> void:
	_cmd_pos = to
	_cmd_t = 4.0
	_path = PackedVector2Array()
	FX.ring(world.fx_layer, to, 30, col, 0.4)


## 지옥불 정령 혼자 움직이기: 강제 이동 중이면 그 곳으로, 아니면 보이는 적(600 안)에게 다가가요. 적이 없으면 그 자리에서 기다려요.
func _free_move(dt: float, tgt: Node2D) -> void:
	var goal := position
	if _cmd_t > 0:
		_cmd_t -= dt
		goal = _cmd_pos
		if position.distance_to(_cmd_pos) < 14:
			_cmd_t = 0.0
	elif tgt and position.distance_to(tgt.position) > rng * 0.6:
		goal = tgt.position
	if position.distance_to(goal) < 8:
		return
	var dir := (goal - position).normalized()
	if not world.dungeon.line_clear(position, goal):
		_repath -= dt
		if _repath <= 0 or _path.is_empty():
			_path = world.dungeon.path(position, goal)
			_repath = 0.5
		while _path.size() > 0 and position.distance_to(_path[0]) < 16:
			_path.remove_at(0)
		if _path.size() > 0:
			dir = (_path[0] - position).normalized()
	var nxt := position + dir * speed * dt
	if world.dungeon.walkable(nxt):
		position = nxt


func _pick_target() -> Node2D:
	# 지휘 증강: 플레이어가 평타로 친 적을 먼저
	var sk = world.player.get("skills") if world.player else null
	if sk and world.player.buff.has("cmd") and sk.cmd_target and is_instance_valid(sk.cmd_target) and not sk.cmd_target.dead and sk.cmd_target.position.distance_to(position) < rng + 260:
		return sk.cmd_target
	var best: Node2D = null
	var bd := 1e9
	for e in world.enemies():
		if e.dead:
			continue
		var d: float = e.position.distance_to(position) - (400.0 if e.marked > 0 else 0.0)
		var far := 600.0 if free_ai else rng + 260
		if d < bd and e.position.distance_to(position) < far and (not free_ai or world.dungeon.line_clear(position, e.position) or e.position.distance_to(position) < 300):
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
	var sv := _src()
	var dm: float = pr.dmg
	pr.hit_fn = func(x): return x.take_hit(dm, magic, sv, false)
	pr.max_dist = rng + 80
	pr.pierce = pierce
	if pierce == 0:
		pr.home = e
	if on_shot.is_valid():
		pr.on_hit = on_shot
	pr.tag = "pet"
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
