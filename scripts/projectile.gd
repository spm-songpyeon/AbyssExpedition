class_name Projectile
extends Node2D
const Height = preload("res://scripts/height.gd")   # class_name 을 쓰면 PC판 뼈대가 바뀌어서 이렇게 불러요
## 화살·탄환·마법구. 벽에 닿거나 사거리를 넘으면 사라져요.

var world: Node            # World
var vel := Vector2.ZERO
var dmg := 1.0
var magic := false
var from_player := true
var shooter: Node = null   # 몬스터가 쏜 것: 쏜 몬스터 (엘리트 흡혈·냉기)
var pierce := 0
var max_dist := 600.0
var radius := 8.0
var spr := ""              # data FX 프레임 이름 (없으면 원으로)
var col := Color(1, 0.85, 0.5)
var crit_ok := false       # 평타만 켜요 (player.gd _basic_shot)
var basic := false         # 평타면 생명력 흡수
var on_hit: Callable
var hit_fn: Callable       # 있으면 피해를 이 함수가 줘요 (스킬: 치명타·표식 등을 스킬 코드가 처리)
var on_end: Callable       # 사거리 끝·벽에서 사라질 때 (위치를 넘겨요)
var home: Node2D = null    # 유도 대상
var rehome := false        # 대상이 사라지면 가까운 다른 적을 쫓아가요 (유도 화살 증강)
var turn := 6.0
var scale_k := 0.7
## 그림 크기: 이름 → [가로 폭(scale_k 0.7 일 때), 두께 배율]. 영웅 키(63)의 절반~한 배가 되게 줄였어요 (맞는 범위 radius 와는 따로예요).
## 평타 표시(basic) 대신 이름으로 정해서 멀티의 다른 사람 화면에서도 크기가 같아요
const SIZE := {"sni_basic": [35, 0.6], "trk_basic": [43, 0.6], "trk_roll": [43, 0.6], "pri_basic": [40, 0.6], "barb_axe": [52, 1.0], "barb_bigaxe": [68, 1.0], "bard_note": [46, 1.0],
	"nec_arrow": [46, 1.0], "nec_fire": [74, 1.0], "nec_breath": [62, 1.0], "nec_rot": [62, 1.0], "nec_spear": [62, 1.0], "ele_fire": [62, 1.0], "arc_missile": [56, 1.0],
	"mag_bullet": [58, 1.0], "sni_aim": [46, 1.0], "trk_pierce": [52, 1.0], "jdg_spear": [62, 1.0], "pal_throw": [68, 1.0], "glad_wave": [76, 1.0],
	"bard_sonic": [76, 1.0], "bard_chord": [76, 1.0], "bard_wave": [76, 1.0], "gun_shell": [42, 1.0]}
const FX_K := {"bullet": 0.55, "arrow": 0.88, "spore": 0.7}   # 작은 그림(fx.png)
var visual := false        # 멀티: 다른 사람이 쏜 그림 (맞히지 않아요)
var burn := false            # 몬스터 탄: 맞거나 떨어진 자리에 불길 장판 (불꽃 술사)
var slow_t := 0.0           # 몬스터 탄: 맞으면 이만큼 둔화 (보스 거미줄·모래 탄)
var debuff := ""            # 몬스터 탄: 맞으면 상태 이상 (poison 독 · curse 회복 감소 · burn 화상 · blind 실명 · cold 추위)
var debuff_v := 0.0
var hit_fx := ""           # 맞을 때 터지는 그림 (art/fx/<이름>.png) · hit_fx_r: 그 크기 (반경)
var hit_fx_r := 40.0
var pat := false           # 5막 추위: 보스 패턴·엘리트 난사 탄이면 true
var ghost := false         # 벽을 뚫고 날아가요 (밴시)
var quiet := false         # 멀티: 남에게 따로 알리지 않아요 (내 소환수: 소식에 묶어서 가요)
var tag := ""              # 피해 집계 꼬리표 (만들 때의 world.dmg_tag: Q·W·E·R, 비면 기본 공격)

var _dist := 0.0
var _hit: Array = []
var _fx: Texture2D
var _sheet: Texture2D      # 8칸 그림 이펙트 (art/fx/<spr>_proj.png 가 있으면)
var _age := 0.0
var lx := 0.0              # 그림이 시작하는 옆 자리 (무기 끝). lift 와 같이 0.18초 동안 제자리로
var lift := 16.0           # 그림을 땅에서 띄우는 높이. 영웅이 쏘면 무기 끝 높이에서 시작해 0.18초 동안 16 으로 내려와요


var z0 := 0.0              # 쏜 자리의 땅 높이 (한 단 차이는 넘어가요. scripts/height.gd)


func _ready() -> void:
	if world and world.dungeon:
		z0 = Height.ground(world.dungeon, position)
	if tag == "" and world:
		tag = world.dmg_tag
	if not visual and not quiet and Net.send_ok():
		Net.proj(self)
	if spr != "":
		_fx = DB.tex("res://art/heroes/fx.png")
		_sheet = DB.tex("res://art/fx/%s_proj.png" % spr)


func _physics_process(dt: float) -> void:
	if rehome and (home == null or not is_instance_valid(home) or home.get("dead")):
		home = null
		var bd := 300.0
		for e in world.enemies():
			if not e.dead and not e.guarded() and not e in _hit and e.position.distance_to(position) < bd:
				bd = e.position.distance_to(position)
				home = e
	if home != null and is_instance_valid(home) and not home.get("dead"):
		var want := (home.position - position).angle()
		var cur := vel.angle()
		vel = Vector2.from_angle(rotate_toward(cur, want, turn * dt)) * vel.length()
	_age += dt
	var step := vel * dt
	position += step
	_dist += step.length()
	if visual:
		if _dist > max_dist or (not ghost and not Height.shot_ok(world.dungeon, position, z0)):
			if hit_fx != "" and _dist > max_dist:   # 다른 사람 소환수가 쏜 것: 맞은 자리의 그림은 여기서 (따로 받지 않아요)
				Net.mute += 1
				SheetFX.area(world.fx_layer, hit_fx, position + Vector2(0, -24), hit_fx_r, 0.4, false, 0.9, 0)
				Net.mute -= 1
			queue_free()
			return
		# 방장 몬스터가 쏜 탄: 내 화면에서 내 캐릭터에 닿으면 맞아요
		var me: Node = world.player
		if not from_player and dmg > 0 and me and not me.dead and position.distance_to(me.position) < 14 + radius and Height.shot_hits(world.dungeon, me.position, z0):
			me.take_hit(dmg, magic, shooter if is_instance_valid(shooter) else null)
			if slow_t > 0:
				world.status_on(me, "slow", slow_t)
			if debuff != "":
				world.status_on(me, debuff, debuff_v)
			queue_free()
			return
		queue_redraw()
		return
	if _dist > max_dist or (not ghost and not Height.shot_ok(world.dungeon, position, z0)):
		_burn()
		if on_end.is_valid():
			on_end.call(position)
		queue_free()
		return
	if from_player:
		var on: Array = []   # 지금 닿은 적들
		for e in world.enemies():
			if e in _hit or e.dead or e.guarded():   # 무적 부하는 지나가요
				continue
			if position.distance_to(e.position) < e.radius + radius and (ghost or Height.shot_hits(world.dungeon, e.position, z0)):
				on.append(e)
		if on.size() > 1:   # 붙어 있는 여럿에 한꺼번에 닿았으면 날아가는 줄에 가장 가까운(=겨눈) 적부터. 전에는 목록에서 먼저인 옆의 적이 맞았어요
			var line := vel.normalized()
			on.sort_custom(func(a, b): return absf(line.cross(a.position - position)) < absf(line.cross(b.position - position)))
			if home != null and home in on:
				on.erase(home)
				on.push_front(home)
		for e in on:
			if e.dead:
				continue
			if not e.dead:
				_hit.append(e)
				var t0: String = world.dmg_tag
				world.dmg_tag = tag
				var got: float = hit_fn.call(e) if hit_fn.is_valid() else e.take_hit(dmg, magic, world.player, crit_ok)
				world.dmg_tag = t0
				if basic and world.player:
					world.player.lifesteal(got)
				if on_hit.is_valid():
					on_hit.call(e)
				if hit_fx != "":
					Net.hush = quiet
					SheetFX.area(world.fx_layer, hit_fx, e.position + Vector2(0, -24), hit_fx_r, 0.4, false, 0.9, 0)
					Net.hush = false
				if pierce <= 0:
					queue_free()
					return
				pierce -= 1
	else:
		var ts: Array = [world.player]
		var ms = world.get("mercs")
		if ms != null:
			ts.append_array(ms)
		# 다른 사람 그림자는 넣지 않아요: 그 사람 화면에 간 같은 탄이 그 사람을 판정해요
		if world.has_method("pet_targets"):   # 소환수 (해골 궁수·지옥불 정령)
			ts.append_array(world.pet_targets())
		for p in ts:
			if p and is_instance_valid(p) and not p.dead and position.distance_to(p.position) < 14 + radius and Height.shot_hits(world.dungeon, p.position, z0):
				Player.pat_hit = pat
				p.take_hit(dmg, magic, shooter if is_instance_valid(shooter) else null)
				Player.pat_hit = false
				if slow_t > 0:
					world.status_on(p, "slow", slow_t)
				if debuff != "":
					world.status_on(p, debuff, debuff_v)
				_burn()
				queue_free()
				return


func _draw() -> void:
	var ly := lerpf(lift, 16.0, clampf(_age / 0.18, 0.0, 1.0))
	var ox := lerpf(lx, 0.0, clampf(_age / 0.18, 0.0, 1.0))
	draw_set_transform(Vector2(ox, -ly), vel.angle(), Vector2.ONE)   # 땅 위치는 그대로, 그림만 띄워요
	if not from_player:   # 적 투사체: 어두운 받침 + 붉은 테두리 (밝은 바닥·눈 위에서도 잘 보이게)
		var br := maxf((maxf(radius, 7.0) + 5.0) * 0.8, radius + 2.0)   # 맞는 범위보다 작아지지는 않게
		draw_circle(Vector2.ZERO, br + 2.5, Color(0, 0, 0, 0.45))
		draw_circle(Vector2.ZERO, br, Color(0.08, 0.03, 0.05, 0.55))
		draw_arc(Vector2.ZERO, br, 0, TAU, 20, Color(1, 0.32, 0.25, 0.95), 2.0, true)
		draw_line(Vector2(-br - 2.0, 0), Vector2(-br - 11.0, 0), Color(1, 0.32, 0.25, 0.5), 2.5)   # 날아오는 방향 꼬리
	if _sheet:   # 그림 이펙트: 3~8번째 칸을 반복 (앞 두 칸은 작아서)
		var sz: Array = SIZE.get(spr, [62, 1.0])
		SheetFX.draw_loop(self, _sheet, _age, 14.0, float(sz[0]) * scale_k / 0.7, 2, float(sz[1]))
	elif spr == "axe":   # 던진 도끼: 빙글빙글 도는 손도끼 (큰 도끼는 radius 가 커요)
		var k := maxf(radius, 6.0) / 6.0
		draw_set_transform(Vector2(ox, -ly), _age * 22.0, Vector2(k, k))
		draw_line(Vector2(-9, 0), Vector2(9, 0), Color(0.15, 0.08, 0.04), 4.5)
		draw_line(Vector2(-9, 0), Vector2(9, 0), Color(0.55, 0.33, 0.16), 2.5)
		var head := PackedVector2Array([Vector2(4, -2), Vector2(12, -9), Vector2(15, 0), Vector2(12, 9), Vector2(4, 2)])
		draw_colored_polygon(head, Color(0.78, 0.8, 0.86))
		draw_polyline(head + PackedVector2Array([head[0]]), Color(0.2, 0.2, 0.25), 1.2)
		draw_line(Vector2(12, -8), Vector2(14.5, 0), Color(1, 1, 1, 0.9), 1.5)
	elif _fx and DB.fx_frames.has(spr):
		var f: Array = DB.fx_frames[spr]
		var k := scale_k * float(FX_K.get(spr, 1.0))
		draw_texture_rect_region(_fx, Rect2(-f[2] * k / 2, -f[3] * k / 2, f[2] * k, f[3] * k), Rect2(f[0], f[1], f[2], f[3]))
	else:
		draw_circle(Vector2.ZERO, radius, Color(col, 0.35))
		draw_circle(Vector2.ZERO, radius * (0.7 if not from_player else 0.55), col)


## 불꽃 술사 탄: 떨어진 자리에 2.5초 불길 (0.5초마다 탄 피해의 20%)
func _burn() -> void:
	if not burn or from_player or visual:
		return
	burn = false
	var z := EZone.new()
	z.world = world
	z.src = shooter if is_instance_valid(shooter) else null
	z.position = position
	z.r = 55.0
	z.delay = 0.05
	z.dmg = dmg * 0.2
	z.dur = 2.5
	z.tick = 0.5
	z.tick_mul = 1.0
	z.col = Color.html("#ff7a2a")
	world.fx_layer.add_child(z)
