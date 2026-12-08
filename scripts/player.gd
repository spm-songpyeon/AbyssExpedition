class_name Player
extends CharacterBody2D
## 플레이어 영웅: 클릭 이동, 자동 평타, QWER 스킬, D·F 주문, 레벨업

signal leveled(lv: int)
signal died

var world: Node
var hero := "glad"
var def: Dictionary = {}
var lv := 1
var xp := 0.0
var hp := 1.0
var mp := 1.0
var gold := 200
var stones := 0                            # 마법의 돌 (막 완수 +1, 스킬 연마·기도에 씀)
var stats: Dictionary = {}
var dead := false
var face := PI / 2
var cd := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]   # Q W E R D F
var pots := [2, 1]                         # 체력 물약, 마나 물약
var buff: Dictionary = {}                  # 이름 -> 남은 시간
var shield := 0.0
var nbr := ""

var target: Enemy = null
var path := PackedVector2Array()
var _atk_cd := 0.0
var _swing := 0.0          # 평타 휘두르는 중 (근접: 맞는 순간까지)
var _dash: Dictionary = {}
var sprite: HeroSprite
var dealt := 0.0

const SPELLS := [
	{"id": "heal", "n": "회복", "cd": 120.0},
	{"id": "flash", "n": "점멸", "cd": 150.0},
]


func setup(w: Node, h: String) -> void:
	world = w
	hero = h
	def = DB.heroes[h]
	var br: Array = DB.branch.get(h, [])
	nbr = str(br[0][0]) if br.size() > 0 else ""
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 1
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 12
	cs.shape = sh
	add_child(cs)
	sprite = HeroSprite.new()
	sprite.setup(h)
	sprite.nbr = nbr
	add_child(sprite)
	calc()
	hp = stats.hp
	mp = stats.mp


func calc() -> void:
	var L := lv - 1
	var s := {
		"hp": float(def.hp) + float(def.hpL) * L, "mp": float(def.mp) + float(def.mpL) * L,
		"ad": float(def.ad) + float(def.adL) * L, "ap": float(def.ap) + float(def.apL) * L,
		"ar": float(def.ar) + float(def.arL) * L, "as": float(def["as"]),
		"rng": float(def.rng), "spd": float(def.spd),
		"cr": 0.1 if hero in ["trk", "sni", "gun"] else 0.0, "cdm": 0.0,
		"mr": 1.4 + L * 0.2, "rg": 0.15 + L * 0.035,
	}
	stats = s


func is_melee() -> bool:
	return int(def.get("melee", 0)) == 1


func skill_def(i: int) -> Dictionary:
	return def.sk[i]


func skill_unlocked(i: int) -> bool:
	return lv >= int(DB.unl[i])


func skill_dmg(i: int) -> float:
	var k := skill_def(i)
	var st := str(k.get("st", "ad"))
	return float(k.get("b", 0)) + float(k.get("sc", 0)) * float(stats.get(st, 0))


# ---------------------------------------------------------------- 입력
func order_move(p: Vector2) -> void:
	if dead:
		return
	target = null
	path = world.dungeon.path(position, p)


func order_attack(e: Enemy) -> void:
	if dead:
		return
	target = e
	path = PackedVector2Array()


func _physics_process(dt: float) -> void:
	if dead:
		return
	for i in cd.size():
		cd[i] = maxf(0.0, cd[i] - dt)
	for b in buff.keys():
		buff[b] -= dt
		if buff[b] <= 0:
			buff.erase(b)
	_atk_cd -= dt
	hp = minf(stats.hp, hp + stats.rg * dt)
	mp = minf(stats.mp, mp + stats.mr * dt)

	if not _dash.is_empty():
		_dash_tick(dt)
		return

	var kv := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var moving := false
	if kv != Vector2.ZERO:
		path = PackedVector2Array()
		target = null
		velocity = kv * stats.spd
		face = kv.angle()
		moving = true
	elif target and is_instance_valid(target) and not target.dead:
		var d := position.distance_to(target.position)
		var reach: float = stats.rng + target.radius + 4
		var see: bool = world.dungeon.line_clear(position, target.position)
		if d > reach or (not is_melee() and not see):
			if path.is_empty() or path[path.size() - 1].distance_to(target.position) > 40:
				path = world.dungeon.path(position, target.position)
			moving = _follow_path()
		else:
			path = PackedVector2Array()
			velocity = Vector2.ZERO
			face = (target.position - position).angle()
			if _atk_cd <= 0 and _swing <= 0:
				_start_attack()
	else:
		target = null
		moving = _follow_path()
	if _swing > 0:
		_swing -= dt
		if _swing <= 0:
			_land_attack()
	move_and_slide()
	sprite.face = face
	sprite.moving = moving and velocity.length() > 5


func _follow_path() -> bool:
	while path.size() > 0 and position.distance_to(path[0]) < 10:
		path.remove_at(0)
	if path.is_empty():
		velocity = Vector2.ZERO
		return false
	var dir := (path[0] - position).normalized()
	velocity = dir * stats.spd
	face = dir.angle()
	return true


# ---------------------------------------------------------------- 평타
func _attack_interval() -> float:
	var asp: float = stats["as"] * (1.25 if buff.has("frenzy") else 1.0)
	return 1.0 / maxf(0.2, asp)


func _start_attack() -> void:
	_atk_cd = _attack_interval()
	var dur := minf(0.35, _atk_cd * 0.7)
	sprite.play_attack(dur)
	_swing = dur * 0.55


func _land_attack() -> void:
	if target == null or not is_instance_valid(target) or target.dead:
		return
	var a := (target.position - position).angle()
	if is_melee():
		FX.slash(world.fx_layer, position + Vector2(cos(a), sin(a)) * 26 + Vector2(0, -14), a, 26, Color(1, 0.9, 0.7))
		target.take_hit(stats.ad, false, self)
	else:
		var magic := float(stats.ap) > float(stats.ad) and hero in ["nec", "ele", "pri", "bard"]
		var spr: String = {"trk": "arrow", "sni": "bullet", "ele": "eorb", "nec": "spore", "gun": "bullet"}.get(hero, "")
		var pr := _shoot(a, stats.ap * 0.6 + stats.ad if magic else stats.ad, magic, spr, 620.0)
		pr.max_dist = stats.rng + 120


func _shoot(a: float, dmg: float, magic: bool, spr: String, speed: float) -> Projectile:
	var pr := Projectile.new()
	pr.world = world
	pr.position = position + Vector2(cos(a), sin(a)) * 10
	pr.vel = Vector2(cos(a), sin(a)) * speed
	pr.dmg = dmg
	pr.magic = magic
	pr.spr = spr
	pr.col = Color(0.75, 0.6, 1) if magic else Color(1, 0.85, 0.5)
	world.proj_layer.add_child(pr)
	return pr


func on_dealt(d: float) -> void:
	dealt += d


# ---------------------------------------------------------------- 스킬
func cast(i: int, aim: Vector2) -> void:
	if dead or not _dash.is_empty():
		return
	if i >= 4:
		_cast_spell(i)
		return
	if not skill_unlocked(i):
		world.log_msg("%s: Lv %d에 해금됩니다." % [skill_def(i).n, DB.unl[i]], Color(0.66, 0.6, 0.53))
		return
	if cd[i] > 0:
		return
	var k := skill_def(i)
	var cost := float(k.get("mp", 0))
	if mp < cost:
		FX.text_at(world.fx_layer, position + Vector2(0, -60), "마나 부족", Color(0.56, 0.7, 1), 14)
		return
	# 마을에도 훈련장 짚인형이 있어서 웹판처럼 스킬을 쓸 수 있어요 (웹판 castRaw: S.dummyAt)
	mp -= cost
	cd[i] = float(k.get("cd", 5))
	face = (aim - position).angle()
	sprite.face = face
	sprite.play_skill(i)
	if hero == "glad":
		_glad_skill(i, aim)
	else:
		_generic_skill(i, aim)


func _enemies_in(c: Vector2, r: float) -> Array:
	var out: Array = []
	for e in world.enemies():
		if not e.dead and e.position.distance_to(c) < r + e.radius:
			out.append(e)
	return out


## 검투사: 웹판 스킬 4개를 옮긴 버전
func _glad_skill(i: int, aim: Vector2) -> void:
	match i:
		0:  # 회전 베기
			for e in _enemies_in(position, 120):
				e.take_hit(skill_dmg(0), false, self)
			FX.ring(world.fx_layer, position, 120, Color(1, 0.84, 0.63))
		1:  # 강철 의지: 받는 피해 -20%, 4초
			buff["iron"] = 4.0
			FX.ring(world.fx_layer, position, 50, Color(0.75, 0.8, 0.9), 0.5)
			FX.text_at(world.fx_layer, position + Vector2(0, -64), "강철 의지", Color(0.8, 0.85, 1), 14)
		2:  # 돌진
			var dir := (aim - position).normalized()
			_dash = {"dir": dir, "left": 230.0, "hit": [], "dmg": skill_dmg(2)}
		3:  # 대지 분쇄
			for e in _enemies_in(position, 220):
				e.take_hit(skill_dmg(3), false, self)
				e.stun = maxf(e.stun, 1.5)
			FX.ring(world.fx_layer, position, 220, Color(1, 0.6, 0.3), 0.55)
			FX.burst(world.fx_layer, position, Color(0.6, 0.45, 0.3), 30, 260)
			world.shake(8)


func _dash_tick(dt: float) -> void:
	var step := minf(_dash.left, 900.0 * dt)
	var dir: Vector2 = _dash.dir
	var nxt := position + dir * step
	if not world.dungeon.walkable(nxt):
		_dash = {}
		return
	velocity = dir * 900.0
	move_and_slide()
	_dash.left -= step
	for e in _enemies_in(position, 40):
		if not e in _dash.hit:
			_dash.hit.append(e)
			e.take_hit(_dash.dmg, false, self)
			e.stun = maxf(e.stun, 0.8)
	sprite.moving = true
	if _dash.left <= 0:
		_dash = {}
		velocity = Vector2.ZERO


## 다른 영웅: 다음 단계에서 웹판 스킬을 하나씩 옮길 때까지 쓰는 임시 공통 동작
func _generic_skill(i: int, aim: Vector2) -> void:
	var k := skill_def(i)
	var magic := str(k.get("st", "ad")) == "ap"
	var col := Color(0.75, 0.6, 1) if magic else Color(1, 0.85, 0.6)
	if k.has("b") or k.has("sc"):
		var dmg := skill_dmg(i)
		if is_melee():
			var r := 120.0 if i < 3 else 200.0
			for e in _enemies_in(position, r):
				e.take_hit(dmg, magic, self)
			FX.ring(world.fx_layer, position, r, col)
		elif i == 3:
			for e in _enemies_in(aim, 150):
				e.take_hit(dmg, magic, self)
			FX.ring(world.fx_layer, aim, 150, col, 0.5)
		else:
			var a := (aim - position).angle()
			var spr: String = {"ele": "fireball", "trk": "arrow", "sni": "bullet", "nec": "dorb"}.get(hero, "")
			var pr := _shoot(a, dmg, magic, spr, 700.0)
			pr.pierce = 3
			pr.max_dist = 700
			pr.radius = 12
	else:
		# 버프·회복 계열: 체력 15% 회복 + 6초간 공격 속도 증가
		hp = minf(stats.hp, hp + stats.hp * 0.15)
		buff["frenzy"] = 6.0
		FX.ring(world.fx_layer, position, 70, Color(0.5, 1, 0.6), 0.5)
		FX.text_at(world.fx_layer, position + Vector2(0, -64), str(k.n), Color(0.7, 1, 0.75), 14)


func _cast_spell(i: int) -> void:
	if cd[i] > 0:
		return
	var sp: Dictionary = SPELLS[i - 4]
	cd[i] = sp.cd
	if sp.id == "heal":
		var h: float = 15 + stats.hp * 0.1
		hp = minf(stats.hp, hp + h)
		FX.ring(world.fx_layer, position, 60, Color(0.5, 1, 0.6), 0.5)
		FX.text_at(world.fx_layer, position + Vector2(0, -60), "+%d" % int(h), Color(0.5, 1, 0.6), 15)
	elif sp.id == "flash":
		var to: Vector2 = world.get_global_mouse_position()
		var d := position.direction_to(to) * minf(230.0, position.distance_to(to))
		var dst := position + d
		while d.length() > 10 and not world.dungeon.walkable(dst):
			d *= 0.85
			dst = position + d
		FX.burst(world.fx_layer, position, Color(1, 1, 0.7), 12, 120)
		position = dst
		path = PackedVector2Array()


func drink(i: int) -> void:
	if pots[i] <= 0 or dead:
		return
	pots[i] -= 1
	if i == 0:
		hp = minf(stats.hp, hp + stats.hp * 0.4)
		FX.text_at(world.fx_layer, position + Vector2(0, -60), "체력 물약", Color(1, 0.45, 0.45), 14)
	else:
		mp = minf(stats.mp, mp + stats.mp * 0.5)
		FX.text_at(world.fx_layer, position + Vector2(0, -60), "마나 물약", Color(0.5, 0.65, 1), 14)


# ---------------------------------------------------------------- 피해·성장
func take_hit(raw: float, magic: bool, _src: Node) -> void:
	if dead:
		return
	var d := raw * DB.armor_mul(stats.ar, magic)
	if buff.has("iron"):
		d *= 0.8
	d = maxf(0.1, round(d * 10.0) / 10.0)
	if shield > 0:
		var ab := minf(shield, d)
		shield -= ab
		d -= ab
	hp -= d
	sprite.hurt = 0.15
	FX.text_at(world.fx_layer, position + Vector2(0, -50), ("%.1f" % d) if d < 10 else str(int(d)), Color(1, 0.42, 0.36), 15)
	if hp <= 0:
		hp = 0
		dead = true
		sprite.modulate = Color(0.5, 0.5, 0.5, 0.7)
		died.emit()


func gain_xp(v: float) -> void:
	if lv >= DB.lvmax:
		return
	xp += v
	while lv < DB.lvmax and xp >= float(DB.xpn[lv - 1]):
		xp -= float(DB.xpn[lv - 1])
		lv += 1
		calc()
		hp = stats.hp
		mp = stats.mp
		leveled.emit(lv)


func xp_need() -> float:
	return float(DB.xpn[mini(lv - 1, DB.xpn.size() - 1)])
