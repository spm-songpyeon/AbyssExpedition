class_name Merc
extends CharacterBody2D
## 용병: 마을 대장간 '용병' 탭에서 고용하는 AI 동료 (최대 3명). 웹판 mercNew·mercCalc·updMercs.
## 플레이어 레벨을 따라 강해지고, 영웅 스킬 3~4개를 알아서 써요.
## 쓰러지면 다음 맵에 들어갈 때 체력 50%로 되살아나요.

var world: Node
var h := "glad"
var bi := 0                    # 용병 빌드 (data/mb.json 의 0/1)
var slot := 0                  # 몇 번째 용병인지 (따라가는 자리)
var nm := ""
var lv := 1
var stats: Dictionary = {}
var hp := 1.0
var shield := 0.0
var sh_layers: Array = []   # 보호막 겹 (Game.shield_tick)
var dead := false
var taunt := false             # 탱커 빌드: 주변 적이 이 용병을 먼저 노려요
var buff: Dictionary = {}
var undead := false            # 용병은 사람이라 false (강령술사 소환수만 언데드)

var face := 0.0
var target: Node2D = null
var sprite: HeroSprite
var pets: Array = []           # 강령술사 소환 빌드의 해골 / 저격수 소환 빌드의 공성 전차
var _acd := 0.5
var _cd := [1.0, 2.0, 3.0, 4.0]
var _retgt := 0.0
var _path := PackedVector2Array()
var _repath := 0.0
var _stuck := 0.0
var _last := Vector2.ZERO
var _sum_t := 1.0

# 용병 스킬 (웹판 MSK 를 줄여서): [이름, 재사용, 필요 레벨, 종류, 기본 영웅 스킬 칸, 값]
# 종류: aoe(내 주변) · at(대상 위치 범위) · shot(투사체) · fan(부채꼴 투사체) · heal(아군 회복) · shield(아군 보호막)
#       guard(받는 피해 감소+회복) · haste(공속 버프) · taunt(도발+보호막) · save(아군 무적+회복)
const MSK := {
	"glad": [["회전 베기", 5, 1, "aoe", 0, 120], ["강철 의지", 14, 2, "guard", -1, 0], ["대지 분쇄", 40, 5, "aoe", 3, 200]],
	"trk": [["화살비", 7, 1, "at", 0, 110], ["구르기 사격", 8, 2, "haste", -1, 3], ["추적 올가미", 9, 3, "shot", 2, 1], ["집중 사격", 30, 5, "haste", -1, 6]],
	"sni": [["정조준 사격", 3, 1, "shot", 0, 0], ["전략 폭격", 45, 5, "at", 3, 160]],
	"pri": [["은하의 마력", 8, 1, "heal", 0, 0.25], ["마법공학 방어막", 12, 2, "shield", 1, 0.15], ["구원", 40, 3, "heal", 2, 0.4], ["부활의 기도", 90, 5, "save", 3, 0]],
	"nec": [["죽음의 숨결", 3, 1, "shot", 0, 0], ["뼈창", 6, 2, "fan", 3, 5], ["지옥불", 30, 5, "at", 3, 150]],
	"barb": [["쪼개기", 4, 1, "aoe", 0, 150], ["피의 갈증", 14, 2, "haste", -1, 5], ["회오리", 40, 5, "aoe", 3, 170]],
	"gun": [["난사", 5, 1, "fan", 0, 6], ["섬광탄", 11, 2, "at", 2, 120], ["대포 일격", 45, 5, "shot", 3, 0]],
	"pal": [["마법 망치", 7, 1, "shot", 0, 1], ["도발의 함성", 12, 2, "taunt", 1, 220], ["신성한 심판", 45, 5, "aoe", 3, 220]],
	"bard": [["활력의 선율", 12, 1, "haste", -1, 6], ["수호의 화음", 14, 2, "shield", 1, 0.12], ["음파", 6, 5, "shot", 1, 0]],
	"ele": [["화염구", 4, 1, "at", 0, 100], ["서리 고리", 10, 2, "aoe", 1, 150], ["운석", 38, 5, "at", 3, 170]],
}
const HEAL_COL := Color(0.5, 1, 0.6)


func setup(w: Node, hero: String, build_i: int, i: int) -> void:
	world = w
	h = hero
	bi = build_i
	slot = i
	nm = "용병 " + str(DB.heroes[h].name)
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = 8
	collision_mask = 1
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 11
	cs.shape = sh
	add_child(cs)
	sprite = HeroSprite.new()
	sprite.setup(h)
	sprite.scale_k = 0.92
	add_child(sprite)
	calc()
	hp = stats.hp


func bdef() -> Dictionary:
	var l: Array = DB.mb.get(h, [])
	return l[bi] if bi < l.size() else {}


## 웹판 mercCalc: 영웅 기본 능력치 + 레벨, 용병 빌드 보정
func calc() -> void:
	var H: Dictionary = DB.heroes[h]
	var f := hp / float(stats.hp) if stats.has("hp") and stats.hp > 0 else 1.0
	lv = world.player.lv if world and world.player else 1
	var L := float(lv - 1)
	var b := bdef()
	var s := {
		"hp": (float(H.hp) + float(H.hpL) * L) * float(b.get("hp", 1.0)),
		"ad": (float(H.ad) + float(H.adL) * L) * float(b.get("ad", 1.0)),
		"ap": (float(H.ap) + float(H.apL) * L) * float(b.get("ap", 1.0)),
		"ar": (float(H.ar) + float(H.get("arL", 0)) * L) * float(b.get("ar", 1.0)),
		"as": float(H["as"]) * (1.0 + float(b.get("as", 0.0))),
		"cr": (0.1 if h in ["trk", "sni"] else 0.0) + float(b.get("cr", 0.0)),
		"cdm": float(b.get("cdm", 0.0)),
		"rg": 0.15 + L * 0.035,
		"hm": float(b.get("hm", 1.0)),
		"aoe": float(b.get("aoe", 1.0)),
		"bd": 0.0,
		"thf": 0.0,
	}
	# 대장간 아이템 (용병 골드로 산 것): 용병이 쓰는 능력치만 더해요
	if slot < Game.mercs.size():
		for id in Game.mercs[slot].get("inv", []):
			var st: Dictionary = DB.items[id].get("s", {})
			for k in st:
				if k == "as":
					s["as"] = float(s["as"]) + float(H["as"]) * float(st[k])
				elif s.has(k):
					s[k] = float(s[k]) + float(st[k])
	s.hp = round(s.hp)
	stats = s
	taunt = b.has("taunt")
	hp = 0.0 if dead else s.hp * f


func melee() -> bool:
	return DB.heroes[h].get("melee", 0) == 1


func rng() -> float:
	return float(DB.heroes[h].rng)


## 다음 맵에 들어오거나 마을에 오면: 플레이어 옆으로, 쓰러졌으면 체력 frac 로 되살아나요
func revive(frac: float) -> void:
	if dead:
		dead = false
		calc()
		hp = maxf(1.0, stats.hp * frac)
		sprite.modulate = Color.WHITE
		visible = true
		FX.ring(world.fx_layer, position, 40, Color(0.6, 0.9, 0.65), 0.5)


func place_near_player() -> void:
	var a := slot * 2.1 + 0.6
	var to: Vector2 = world.player.position + Vector2(cos(a), sin(a)) * 55
	position = to if world.dungeon.walkable(to) else world.player.position
	reset_physics_interpolation()
	_path = PackedVector2Array()
	target = null


# ---------------------------------------------------------------- 피해·회복
func take_hit(raw: float, magic: bool, src: Node) -> void:
	# 엘리트 특성: 충격의 범위 피해·연타하는 추가 타격(_chain)으로 맞은 건 다시 특성을 부르지 않아요 (끝없이 반복되면 게임이 멈춰요)
	if src is Enemy and not src.elite.is_empty() and not src.dead and not dead and not src._chain:
		src.elite_hit.call_deferred(self, raw)
	if dead or buff.has("inv"):
		return
	var d := raw * DB.armor_mul(float(stats.ar), magic)
	if buff.has("guard"):
		d *= 0.5
	d = maxf(0.1, round(d * 10.0) / 10.0)
	if shield > 0:
		var ab := minf(shield, d)
		shield -= ab
		d -= ab
	hp -= d
	if float(stats.get("thf", 0.0)) > 0 and src is Enemy and not src.dead and src.position.distance_to(position) < 220:   # 고정 피해 반사
		src.take_hit(float(stats.thf), false, null, false, false, true)
	sprite.hurt = 0.15
	FX.text_at(world.fx_layer, position + Vector2(0, -46), ("%.1f" % d) if d < 10 else str(int(d)), Color(1, 0.6, 0.5), 13)
	if hp <= 0:
		hp = 0
		dead = true
		shield = 0
		sh_layers.clear()
		target = null
		sprite.modulate = Color(0.5, 0.5, 0.5, 0.6)
		world.log_msg("%s이(가) 쓰러졌습니다. 다음 맵에서 되살아나요." % nm, Color(1, 0.6, 0.5))


func heal_by(v: float) -> void:
	if dead:
		return
	hp = minf(stats.hp, hp + v)
	FX.text_at(world.fx_layer, position + Vector2(0, -58), "+%d" % int(v), HEAL_COL, 13)


func add_shield(v: float) -> void:
	if dead:
		return
	shield += v
	FX.ring(world.fx_layer, position, 36, Color(0.7, 0.85, 1), 0.4)


# ---------------------------------------------------------------- AI
var _safe := Vector2.INF   # 벽 속 막기: 마지막으로 바닥이었던 자리 (Dungeon.keep_out)


func _physics_process(dt: float) -> void:
	if world == null or world.player == null:
		return
	if world.dungeon:
		_safe = world.dungeon.keep_out(self, _safe)
	if not dead:
		Game.shield_tick(self, dt)
	var p: Player = world.player
	if lv != p.lv:
		calc()
	queue_redraw()
	if dead:
		velocity = Vector2.ZERO
		return
	for k in buff.keys():
		buff[k] -= dt
		if buff[k] <= 0:
			buff.erase(k)
	for i in _cd.size():
		_cd[i] -= dt
	_acd -= dt
	hp = minf(stats.hp, hp + float(stats.rg) * dt * (20.0 if world.in_town else 1.0))
	if p.dead:
		velocity = Vector2.ZERO
		return
	pets = pets.filter(func(x): return is_instance_valid(x))
	if position.distance_to(p.position) > 760:
		place_near_player()
	var spd := float(DB.heroes[h].spd)
	var town_idle: bool = world.in_town and world.enemies().all(func(e): return not e.dummy or e.position.distance_to(p.position) > 400)
	if town_idle:
		_follow(p, spd)
		return
	_pick_target(dt, p)
	var e := target
	_summon_tick(dt, e)
	_use_skills(e, p)
	if hp < stats.hp * 0.25 and e and position.distance_to(p.position) > 70:
		_go(p.position, spd)
		return
	if e:
		var reach: float = rng() + e.radius + 12
		var d := position.distance_to(e.position)
		if d > reach or not world.dungeon.line_clear(position, e.position):
			_go(e.position, spd)
		else:
			velocity = Vector2.ZERO
			sprite.moving = false
			face = (e.position - position).angle()
			sprite.face = face
			if _acd <= 0:
				_acd = 1.0 / (float(stats["as"]) * (1.6 if buff.has("haste") else 1.0) * (1.25 if p.buff.has("vigor") and position.distance_to(p.position) < 400 else 1.0))
				_basic(e)
	else:
		_follow(p, spd)


func _pick_target(dt: float, p: Player) -> void:
	if target and (not is_instance_valid(target) or target.dead or (target is Enemy and target.untargetable()) or target.position.distance_to(p.position) > 620):
		target = null
	_retgt -= dt
	if target and _retgt > 0:
		return
	_retgt = 0.6
	var pt = p.target
	if pt and is_instance_valid(pt) and not pt.dead and pt.position.distance_to(position) < 600:
		target = pt
		return
	var best: Node2D = null
	var bd := 1e9
	for x in world.enemies():
		if x.dead or x.untargetable() or x.position.distance_to(p.position) > 480:
			continue
		var d: float = x.position.distance_to(position) + (0.0 if world.dungeon.line_clear(position, x.position) else 400.0)
		if d < bd:
			bd = d
			best = x
	target = best


func _follow(p: Player, spd: float) -> void:
	var fd := 70.0 + slot * 28.0
	var d := position.distance_to(p.position)
	if d > fd + 25:
		_go(p.position, spd * (1.25 if d > 260 else 1.0))
	else:
		velocity = Vector2.ZERO
		sprite.moving = false
		_stuck = 0.0


func _go(to: Vector2, spd: float) -> void:
	var dir := (to - position).normalized()
	if not world.dungeon.line_clear(position, to):
		_repath -= get_physics_process_delta_time()
		if _repath <= 0 or _path.is_empty():
			_path = world.dungeon.path(position, to)
			_repath = 0.5
		while _path.size() > 0 and position.distance_to(_path[0]) < 18:
			_path.remove_at(0)
		if _path.size() > 0:
			dir = (_path[0] - position).normalized()
	else:
		_path = PackedVector2Array()
	# 다른 용병과 겹치지 않게 살짝 밀어요
	for o in world.mercs:
		if o != self and not o.dead and o.position.distance_to(position) < 26:
			dir += (position - o.position).normalized() * 0.5
	velocity = dir.normalized() * spd
	move_and_slide()
	face = velocity.angle()
	sprite.face = face
	sprite.moving = true
	# 1.3초 넘게 제자리면 플레이어 옆으로 옮겨요 (웹판과 같음)
	if position.distance_to(_last) > 16:
		_last = position
		_stuck = 0.0
	else:
		_stuck += get_physics_process_delta_time()
		if _stuck > 1.3:
			_stuck = 0.0
			place_near_player()


func _hit(e: Node2D, d: float, magic: bool, crit_ok := true) -> void:
	if e and is_instance_valid(e) and not e.dead:
		e.take_hit(d, magic, self, crit_ok)


func _basic(e: Node2D) -> void:
	sprite.play_attack(0.3)
	var magic := h in ["pri", "nec", "bard", "ele"]
	var d: float = (float(stats.ap) * 0.9 + 1.0) if magic else float(stats.ad)
	if melee():
		_hit(e, d, magic)
		FX.slash(world.fx_layer, e.position, face, 50, Color(1, 0.95, 0.85))
		return
	var pr := Projectile.new()
	pr.world = world
	pr.position = position
	pr.vel = (e.position - position).normalized() * 700
	pr.dmg = d
	pr.magic = magic
	pr.spr = "arrow" if h in ["trk"] else ("bullet" if h in ["gun", "sni"] else "")
	pr.col = Color(0.75, 0.6, 1) if magic else Color(1, 0.85, 0.5)
	pr.max_dist = rng() + 80
	pr.home = e
	pr.hit_fn = func(x): return x.take_hit(d, magic, self)
	world.proj_layer.add_child(pr)


func _sk_dmg(i: int) -> float:
	if i < 0:
		return 0.0
	var k: Dictionary = DB.heroes[h].sk[i]
	var st := float(stats.ap) if str(k.get("st", "ad")) == "ap" else float(stats.ad)
	return float(k.get("b", 0)) + float(k.get("sc", 0)) * st


func _near_n(r: float) -> int:
	var n := 0
	for e in world.enemies():
		if not e.dead and e.position.distance_to(position) < r + e.radius:
			n += 1
	return n


func _use_skills(e: Node2D, p: Player) -> void:
	var list: Array = MSK.get(h, [])
	var cdm: Dictionary = bdef().get("cd", {})
	for i in list.size():
		var s: Array = list[i]
		if _cd[i] > 0 or p.lv < int(s[2]):
			continue
		if _try(s, e, p):
			_cd[i] = float(s[1]) * float(cdm.get(str(i), 1.0))
			sprite.play_attack(0.3)
			FX.text_at(world.fx_layer, position + Vector2(0, -78), str(s[0]), Color(0.56, 0.89, 1), 12)
			return


## 쓸 상황이면 쓰고 true
func _try(s: Array, e: Node2D, p: Player) -> bool:
	var kind := str(s[3])
	var d := _sk_dmg(int(s[4]))
	var v: float = float(s[5])
	var magic := str(DB.heroes[h].sk[maxi(0, int(s[4]))].get("st", "ad")) == "ap"
	var aoe_k := float(stats.aoe)
	match kind:
		"aoe":
			var r := v * aoe_k
			if _near_n(r) < (2 if int(s[2]) >= 5 else 1):
				return false
			for x in world.enemies():
				if not x.dead and x.position.distance_to(position) < r + x.radius:
					_hit(x, d, magic, false)
					if h == "ele":
						x.slow = maxf(x.slow, 2.0 if bdef().has("frz") or bi == 1 else 1.5)
						if bi == 1:
							x.stun = maxf(x.stun, 2.0)   # 빙결 빌드: 2초 얼어붙음
			FX.ring(world.fx_layer, position, r, Color(1, 0.9, 0.7), 0.4)
		"at":
			if e == null or position.distance_to(e.position) > maxf(rng(), 300) + 60:
				return false
			var c := e.position
			var r := v * aoe_k
			FX.beam(world.fx_layer, c, Color(1, 0.7, 0.4), 18)
			for x in world.enemies():
				if not x.dead and x.position.distance_to(c) < r + x.radius:
					_hit(x, d, magic, false)
					if h == "gun":
						x.stun = maxf(x.stun, 1.0)
			FX.ring(world.fx_layer, c, r, Color(1, 0.7, 0.4), 0.4)
		"shot", "fan":
			if e == null or position.distance_to(e.position) > rng() + 120:
				return false
			var n := int(v) if kind == "fan" else 1
			var a0 := (e.position - position).angle()
			for j in n:
				var a := a0 + (deg_to_rad(-25.0 + 50.0 * j / maxf(1, n - 1)) if n > 1 else 0.0)
				var pr := Projectile.new()
				pr.world = world
				pr.position = position
				pr.vel = Vector2.from_angle(a) * 800
				pr.dmg = d
				pr.magic = magic
				pr.max_dist = rng() + 160
				pr.pierce = 99 if kind == "fan" else 0
				pr.col = Color(0.56, 0.89, 1)
				pr.radius = 9
				var stun := v if kind == "shot" else 0.0
				pr.hit_fn = func(x):
					if stun > 0:
						x.stun = maxf(x.stun, stun)
					return x.take_hit(d, magic, self, false)
				world.proj_layer.add_child(pr)
		"heal":
			var lo := _lowest(0.75 if v < 0.3 else 0.4)
			if lo == null:
				return false
			_holy_heal(lo, (lo.stats.hp * v + float(stats.ap) * 0.8) * float(stats.hm))
		"shield":
			if not _fighting():
				return false
			for a in allies(320):
				if h == "pri" and a.get("undead"):
					continue
				_give_shield(a, (float(stats.hp) * v + float(stats.ap) * 0.8) * float(stats.hm))
		"save":
			var lo := _lowest(0.3)
			if lo == null:
				return false
			for a in allies(9999):
				a.buff["inv"] = 1.5
				_holy_heal(a, a.stats.hp)
		"guard":
			if hp > stats.hp * 0.75 or _near_n(300) == 0:
				return false
			buff["guard"] = 3.0
			heal_by(stats.hp * 0.1)
		"haste":
			if e == null:
				return false
			buff["haste"] = v
			if h == "bard":   # 활력의 선율: 플레이어와 다른 용병도
				for a in allies(400):
					a.buff["haste" if a is Merc else "vigor"] = v
		"taunt":
			if _near_n(v) == 0:
				return false
			for x in world.enemies():
				if not x.dead and x.position.distance_to(position) < v + x.radius:
					x.taunt_by(self, 3.0)
					_hit(x, d, true, false)
			add_shield(stats.hp * 0.15)
			FX.ring(world.fx_layer, position, v, Color(1, 0.6, 0.3), 0.5)
	return true


func _fighting() -> bool:
	return _near_n(400) > 0


## 아군 = 플레이어 + 살아 있는 용병 (반경 r 안)
func allies(r: float) -> Array:
	var out: Array = []
	var p: Player = world.player
	if not p.dead and p.position.distance_to(position) <= r:
		out.append(p)
	for m in world.mercs:
		if not m.dead and m.position.distance_to(position) <= r:
			out.append(m)
	return out


func _lowest(below: float) -> Node2D:
	var best: Node2D = null
	var bf := below
	for a in allies(9999):
		var f: float = a.hp / float(a.stats.hp)
		if f < bf:
			bf = f
			best = a
	return best


func _give_shield(a: Node2D, v: float) -> void:
	if a is Player:
		a.shield += v
		FX.ring(world.fx_layer, a.position, 40, Color(0.7, 0.85, 1), 0.4)
	else:
		a.add_shield(v)


func _holy_heal(a: Node2D, v: float) -> void:
	if a is Player:
		a.hp = minf(a.stats.hp, a.hp + v)
		FX.text_at(world.fx_layer, a.position + Vector2(0, -62), "+%d" % int(v), HEAL_COL, 14)
	else:
		a.heal_by(v)
	FX.ring(world.fx_layer, a.position, 34, Color(1, 0.95, 0.6), 0.4)


## 강령술사 소환 빌드: 해골 궁수 2마리 / 저격수 소환 빌드: 적이 있으면 공성 전차
func _summon_tick(dt: float, e: Node2D) -> void:
	var sum := str(bdef().get("sum", ""))
	if sum == "":
		return
	_sum_t -= dt
	if _sum_t > 0:
		return
	if sum == "skel" and pets.size() < 2:
		var s := Summon.new()
		s.world = world
		s.kind = "skel"
		s.lead = self
		s.position = position + Vector2(randf_range(-20, 20), 24)
		s.rng = 300
		s.col = Color(0.9, 0.85, 0.6)
		s.spr = "arrow"
		s.dmg_fn = func(): return 1.0 + 0.45 * float(stats.ap)
		world.ent_layer.add_child(s)
		s.set_hp_k(Skills.SKEL_HP)
		pets.append(s)
		_sum_t = 8.0 if pets.size() > 1 else 1.0
	elif sum == "tank" and e and pets.is_empty():
		var s := Summon.new()
		s.world = world
		s.kind = "turret"
		s.still = true
		s.lead = self
		s.life = 10.0
		s.position = position + (e.position - position).normalized() * 40
		s.rng = 380
		s.rate = 1.2
		s.col = Color(0.56, 0.89, 1)
		s.spr = "bullet"
		s.dmg_fn = func(): return 2.0 + 0.5 * float(stats.ap)
		world.ent_layer.add_child(s)
		pets.append(s)
		_sum_t = 12.0
		FX.text_at(world.fx_layer, position + Vector2(0, -60), "공성 전차", Color(0.56, 0.89, 1), 12)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.5))
	draw_circle(Vector2(0, 2), 14, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	if dead:
		return
	if buff.has("guard"):
		draw_circle(Vector2(0, -20), 22, Color(0.75, 0.9, 1, 0.2))
	var w := 38.0
	var y := -64.0
	draw_rect(Rect2(-w / 2, y, w, 4), Color(0, 0, 0, 0.65))
	draw_rect(Rect2(-w / 2, y, w * clampf(hp / float(stats.hp), 0, 1), 4), Color(0.37, 0.83, 0.54))
	if shield > 0:
		draw_rect(Rect2(-w / 2, y + 4, w * minf(1.0, shield / float(stats.hp)), 2), Color(0.75, 0.9, 1))
	var f := ThemeDB.fallback_font
	draw_string(f, Vector2(-w, y - 4), str(DB.heroes[h].name), HORIZONTAL_ALIGNMENT_CENTER, w * 2, 10, Color(0.56, 0.89, 1))
