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
var bdef: Dictionary = {}          # 고른 빌드 (data/builds.json)
var pas := ""                      # 빌드 패시브 id
var skills: Skills
var crit_n := 0                    # 잔상 회피: 확정 치명타 남은 평타 수
var gale_n := 0                    # 칼바람 쌓인 수
var charge_n := 0                  # 과충전: 스킬 쓴 수
var faith := 0                     # 신앙 스택
var res_n := 0                     # 공명 스택
var overflow_k := 0.0              # 오버플로우 공격력·주문력 증가 비율
var atk_n := 0                     # 평타 횟수 (도끼 투척·신성한 무게)
var _dash_hits := 0
var axes: Array = []               # 떨어진 도끼 위치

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
	var bl: Array = DB.builds.get(h, [])
	bdef = {}
	for b in bl:
		if b.id == Game.build:
			bdef = b
	if bdef.is_empty() and bl.size() > 0:
		bdef = bl[0]
	nbr = str(bdef.get("id", ""))
	pas = str(bdef.get("pas", {}).get("id", ""))
	skills = Skills.new()
	skills.setup(self)
	add_child(skills)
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
		"ls": 0.0, "th": 0.0, "ha": 0.0, "cs": 0.0, "apm": 0.0, "mag": 0.0, "bd": 0.0, "pet": 0.0, "ally": 0.0, "ms": 0.0,
		"gm": 0.0, "khB": 0.0, "km": 0.0,
	}
	var asb := 0.0   # 공격 속도 보너스 (웹판 s.as)
	# 대장간 아이템 (웹판 calc: for id of P.inv)
	for id in Game.inv:
		var st: Dictionary = DB.items[id].get("s", {})
		for k in st:
			if k == "as":
				asb += float(st[k])
			else:
				s[k] = float(s.get(k, 0.0)) + float(st[k])
	# 장화 (원정당 1개)
	match Game.boots:
		"swift": s.ms += 0.12
		"mobi": s.ms += 0.08
		"zeph":
			s.ms += 0.08
			asb += 0.1
		"sorc":
			s.ms += 0.08
			s.ha += 0.08
	# 골드 스탯 강화
	s.ad += 0.6 * int(Game.sup.ad)
	s.ap += 0.8 * int(Game.sup.ap)
	s.hp += 5.0 * int(Game.sup.hp)
	# 축복 (웹판 BOONS f)
	var adp := 0.0
	var app: float = s.apm
	for b in Game.boons:
		match b:
			"atk": adp += 0.15
			"ap": app += 0.2
			"as": asb += 0.15
			"cs": s.cs += 0.12
			"cr": s.cr += 0.12
			"hp": s.hp *= 1.18
			"ar": s.ar += 20.0
			"ls": s.ls += 0.02
			"ha": s.ha += 0.12
			"ms": s.ms += 0.12
			"ms2":
				s.ms += 0.08
				s.bd += 0.08
			"gm": s.gm += 0.3
			"kh": s.khB += 1.0
			"km": s.km += 1.0
			"bd": s.bd += 0.25
			"mana":
				s.mr *= 2.0
				s.mp *= 1.2
			"petd": s.pet += 0.2
	# 빌드 패시브 (능력치 쪽)
	var base_mp: float = float(def.mp) + float(def.mpL) * L
	match pas:
		"gale":
			asb += 0.2
			adp -= 0.1
		"rapid":
			s.cr += 0.15
			s.cdm += 0.075
		"range": s.cdm += 0.3
		"oath":
			s.hp *= 1.2
			s.ar += 20.0
		"lore":
			app += 0.2
		"cannon": asb -= 0.45
	if buff.has("overflow"):
		adp += overflow_k
		app += overflow_k
	s.ad *= 1.0 + adp
	if pas == "lore":
		s.ap += s.ad * 0.5
	if pas == "resonance":
		s.ap += s.ad * 0.5 + maxf(0.0, s.mp - base_mp) / 20.0
	s.ap *= 1.0 + app
	s.cs = minf(0.6, s.cs)
	s["as"] = s["as"] * (1.0 + asb)
	s.spd = s.spd * (1.0 + s.ms)
	s.ad = round(s.ad * 10.0) / 10.0
	s.ap = round(s.ap * 10.0) / 10.0
	s.hp = round(s.hp)
	s.mp = round(s.mp)
	s.ha = minf(0.45, s.ha)
	s.cr = minf(1.0, s.cr)
	# 최대 체력·마나가 늘면 늘어난 만큼 지금 체력·마나도 채워요 (웹판과 같음)
	if not stats.is_empty():
		hp = minf(s.hp, hp + maxf(0.0, s.hp - float(stats.hp)))
		mp = minf(s.mp, mp + maxf(0.0, s.mp - float(stats.mp)))
	stats = s


func is_melee() -> bool:
	return int(def.get("melee", 0)) == 1


func skill_def(i: int) -> Dictionary:
	return bdef.sk[i] if not bdef.is_empty() else def.sk[i]


func has_skill(id: String) -> bool:
	for k in bdef.get("sk", []):
		if k.id == id:
			return true
	return false


## 공명(바드 조화): 스택당 보호막·회복 +10%
func res_mul() -> float:
	return 1.0 + 0.1 * res_n if pas == "resonance" and buff.has("res") else 1.0


## 거리 비례 피해 (저격수 정밀 총열): 400~450 +15%, 451~500 +20%, 501 이상 +25%. 폭격 중에는 항상 최대 × 1.5
func range_mul(e: Node2D) -> float:
	if pas != "range":
		return 1.0
	if buff.has("bomb"):
		return 1.0 + 0.25 * 1.5
	if e == null or not is_instance_valid(e):
		return 1.0
	var dd := position.distance_to(e.position)
	return 1.25 if dd > 500 else (1.2 if dd > 450 else (1.15 if dd >= 400 else 1.0))


func skill_unlocked(i: int) -> bool:
	return lv >= int(DB.unl[i])


## 재사용 대기: 스킬 연마(Q·W·E 단계마다 −0.5초, R −1초) 뒤 스킬 가속(ha) 적용
func skill_cd(i: int) -> float:
	var base := float(skill_def(i).get("cd", 5)) - (1.0 if i == 3 else 0.5) * int(Game.sk_up[i])
	var m := 0.7 if i == 0 and buff.has("bomb") else 1.0
	return maxf(0.5, base) * m * (1.0 - float(stats.get("ha", 0.0)))


func skill_dmg(i: int) -> float:
	var k := skill_def(i)
	var st := str(k.get("st", "ad"))
	return float(k.get("b", 0)) + float(k.get("sc", 0)) * float(stats.get(st, 0)) + float(k.get("b2", 0)) + float(k.get("sc2", 0)) * float(stats.ad)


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
		if i < 4 and skills and skills.cd_frozen(i):
			continue
		cd[i] = maxf(0.0, cd[i] - dt)
	for b in buff.keys():
		buff[b] -= dt
		if buff[b] <= 0:
			buff.erase(b)
			match b:
				"gale": gale_n = 0
				"res": res_n = 0
				"crit_next": crit_n = 0
	# 떨어진 도끼 줍기 (투척 도끼)
	for i in range(axes.size() - 1, -1, -1):
		axes[i][1] -= dt
		if axes[i][1] <= 0:
			axes.remove_at(i)
		elif position.distance_to(axes[i][0]) < 40:
			axes.remove_at(i)
			buff["axe"] = 3.0
			FX.text_at(world.fx_layer, position + Vector2(0, -60), "도끼 줍기", Color(0.9, 0.9, 1), 12)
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
			if _atk_cd <= 0 and _swing <= 0 and not buff.has("whirl"):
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
	var k := 1.0
	if buff.has("frenzy"): k += 0.25
	if buff.has("thirst"): k += 0.4
	if buff.has("vigor"): k += 0.25
	if buff.has("axe"): k += 0.2
	if buff.has("gale"): k += 0.1 * gale_n
	if pas == "blood": k += 0.4 * blood_k()
	var asp: float = stats["as"] * k
	return 1.0 / maxf(0.2, asp)


func _start_attack() -> void:
	_atk_cd = _attack_interval()
	var dur := minf(0.35, _atk_cd * 0.7)
	sprite.play_attack(dur)
	_swing = dur * 0.55


## 피의 사냥꾼: 체력이 낮을수록 0 → 1 (체력 30% 이하에서 1)
func blood_k() -> float:
	return clampf((1.0 - hp / float(stats.hp)) / 0.7, 0.0, 1.0)


func _land_attack() -> void:
	if target == null or not is_instance_valid(target) or target.dead:
		return
	var a := (target.position - position).angle()
	atk_n += 1
	var dmg: float = stats.ad
	var crit_ok := true
	var shown := false
	if crit_n > 0:   # 잔상 회피 뒤 확정 치명타
		crit_n -= 1
		if crit_n <= 0:
			buff.erase("crit_next")
		dmg *= 1.5 + float(stats.cdm)
		crit_ok = false
		shown = true
	if pas == "cannon":
		dmg *= 2.3
	if buff.has("volley"):
		dmg += float(stats.ad) * 0.35
	if is_melee():
		var magic := pas == "weight"
		if magic:
			dmg = float(stats.ap) * 0.6 + float(stats.ad)
		FX.slash(world.fx_layer, position + Vector2(cos(a), sin(a)) * 26 + Vector2(0, -14), a, 26, Color(1, 0.9, 0.7))
		lifesteal(target.take_hit(dmg, magic, self, crit_ok, shown))
		if buff.has("slowsong"):
			target.slow = maxf(target.slow, 1.0)
		if pas == "weight" and atk_n % 3 == 0:
			var c := target.position
			for e in skills._in(c, 80):
				e.take_hit(1 + 0.4 * float(stats.ap), true, self, false)
			FX.ring(world.fx_layer, c, 80, Color(1, 0.95, 0.6), 0.35)
		if pas == "axes" and atk_n % 4 == 0:
			_throw_axe(a)
	else:
		var magic := float(stats.ap) > float(stats.ad) and hero in ["nec", "ele", "pri", "bard"]
		var spr: String = {"trk": "arrow", "sni": "bullet", "ele": "eorb", "nec": "spore", "gun": "bullet"}.get(hero, "")
		if magic:
			dmg = float(stats.ap) * 0.6 + dmg
		dmg *= range_mul(target)
		var shots := 1
		if buff.has("extra_shot"):
			buff.erase("extra_shot")
			shots = 2
		for n in shots:
			var d2 := dmg if n == 0 else dmg * 0.6
			if pas == "twin":
				for t in 2:
					_basic_shot(a + (t - 0.5) * 0.06, d2 * 0.6, magic, spr, crit_ok, shown)
			else:
				_basic_shot(a + n * 0.08, d2, magic, spr, crit_ok, shown)


func _basic_shot(a: float, dmg: float, magic: bool, spr: String, crit_ok: bool, shown: bool) -> void:
	var pr := _shoot(a, dmg, magic, spr, 620.0)
	pr.max_dist = stats.rng + 120
	pr.basic = true
	pr.crit_ok = crit_ok
	if shown:
		pr.hit_fn = func(e): return e.take_hit(dmg, magic, self, false, true)
	var ex := pas == "cannon"
	var oc := pas == "overcharge"
	var boom := oc and buff.has("charged")
	if boom:
		buff.erase("charged")
	var slows := buff.has("slowsong")
	if ex or oc or slows:
		pr.on_hit = func(e):
			if slows:
				e.slow = maxf(e.slow, 1.0)
			if ex:
				for x in skills._in(e.position, 70):
					if x != e:
						x.take_hit(dmg * 0.35, false, self, false)
				FX.ring(world.fx_layer, e.position, 70, Color(1, 0.7, 0.3), 0.25)
			if oc and is_instance_valid(e) and not e.dead:
				e.take_hit(float(stats.ap) * 0.5, true, self, false)
			if boom:
				for x in skills._in(e.position, 90):
					x.take_hit(4 + 0.8 * float(stats.ap), true, self, false)
				FX.ring(world.fx_layer, e.position, 90, Color(0.5, 0.85, 1), 0.4)


## 도끼 사냥꾼: 꿰뚫는 도끼를 던지고, 끝난 자리에 도끼가 떨어져요 (주우면 공속 +20%)
func _throw_axe(a: float) -> void:
	var pr := _shoot(a, 2 + float(stats.ad), false, "", 700.0)
	pr.max_dist = 400
	pr.pierce = 99
	pr.radius = 14
	pr.crit_ok = false
	pr.col = Color(0.85, 0.85, 0.9)
	pr.on_hit = func(e): e.slow = maxf(e.slow, 1.0)
	pr.on_end = func(at: Vector2): axes.append([at, 6.0])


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


## 생명력 흡수: 평타로 준 피해 × ls (웹판: src 'atk'일 때만)
func lifesteal(d: float) -> void:
	var ls := float(stats.get("ls", 0.0)) + (0.15 if buff.has("thirst") else 0.0) + (0.1 * blood_k() if pas == "blood" else 0.0)
	if ls > 0 and d > 0 and not dead:
		hp = minf(stats.hp, hp + d * ls)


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
	if skills.redirect(i, aim):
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
	cd[i] = skill_cd(i)
	face = (aim - position).angle()
	sprite.face = face
	sprite.play_skill(i)
	skills.cast(i, aim)


func _enemies_in(c: Vector2, r: float) -> Array:
	var out: Array = []
	for e in world.enemies():
		if not e.dead and e.position.distance_to(c) < r + e.radius:
			out.append(e)
	return out


## 돌진: Skills.dash 가 넣은 정보대로 움직이며 경로의 적에게 피해
func _dash_tick(dt: float) -> void:
	var spd: float = _dash.get("spd", 900.0)
	var step := minf(_dash.left, spd * dt)
	var dir: Vector2 = _dash.dir
	var nxt := position + dir * step
	if not world.dungeon.walkable(nxt):
		_end_dash()
		return
	velocity = dir * spd
	move_and_slide()
	_dash.left -= step
	if float(_dash.dmg) > 0:
		for e in skills._in(position, 40):
			if not e in _dash.hit:
				_dash.hit.append(e)
				skills.hit(e, _dash.dmg, _dash.magic)
				if float(_dash.stun) > 0:
					e.stun = maxf(e.stun, _dash.stun)
	sprite.moving = true
	if _dash.left <= 0:
		_end_dash()


func _end_dash() -> void:
	_dash_hits = _dash.hit.size()
	var f: Callable = _dash.get("end", Callable())
	_dash = {}
	velocity = Vector2.ZERO
	if f.is_valid():
		f.call()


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
		reset_physics_interpolation()   # 순간이동은 보간 없이 바로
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
func take_hit(raw: float, magic: bool, src: Node) -> void:
	if dead or buff.has("inv") or (not _dash.is_empty() and _dash.get("inv", false)):
		return
	var ar: float = stats.ar
	if pas == "grit":   # 투지: 주변 적 1명마다 방어력 +2 (최대 +10)
		ar += 2.0 * mini(5, skills._in(position, 200).size())
	var d := raw * DB.armor_mul(ar, magic)
	if buff.has("iron"):
		d *= 0.8
	if buff.has("guard"):
		d *= 0.7
	if buff.has("arcsh"):
		mp = minf(stats.mp, mp + 2.0)
	d = maxf(0.1, round(d * 10.0) / 10.0)
	if shield > 0:
		var ab := minf(shield, d)
		shield -= ab
		d -= ab
		if skills.bone_left > 0:
			skills.bone_left = maxf(0.0, skills.bone_left - ab)
			if skills.bone_left <= 0 and buff.has("bone"):
				buff.erase("bone")   # 본 쉴드가 깨지면 뼛조각이 주변에 피해
				for e in skills._in(position, 130):
					e.take_hit(2 + 0.4 * float(stats.ap), true, self, false)
				FX.burst(world.fx_layer, position, Color(0.92, 0.9, 0.8), 20, 220)
	hp -= d
	var th := float(stats.get("th", 0.0))
	if th > 0 and src is Enemy and not src.dead and src.position.distance_to(position) < 220:
		src.take_hit(d * th, false, null, false)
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
