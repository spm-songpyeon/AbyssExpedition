class_name Merc
extends CharacterBody2D
const Height = preload("res://scripts/height.gd")   # class_name 을 쓰면 PC판 뼈대가 바뀌어서 이렇게 불러요
## 용병: 마을 대장간 '용병' 탭에서 고용하는 AI 동료 (최대 3명). 웹판 mercNew·mercCalc·updMercs.
## 플레이어 레벨을 따라 강해지고, 고른 영웅 빌드의 Q·W·E·R 을 알아서 써요.
## 쓰러지면 다음 맵에 들어갈 때 체력 50%로 되살아나요.

var world: Node
var h := "glad"
var bi := 0                    # 용병 빌드 = 영웅 빌드 순서 (data/builds.json · data/mb.json 의 0/1)
var slot := 0                  # 몇 번째 용병인지 (따라가는 자리)
var nm := ""
var lv := 1
var stats: Dictionary = {}
var hp := 1.0
var mp := 0.0                  # 마나: 최대치·재생·스킬 비용 모두 플레이어와 같은 규칙
var shield := 0.0
var sh_layers: Array = []   # 보호막 겹 (Game.shield_tick)
var dead := false
var taunt := false             # 탱커 빌드: 주변 적이 이 용병을 먼저 노려요
var buff: Dictionary = {}
var undead := false            # 용병은 사람이라 false (강령술사 소환수만 언데드)

var face := 0.0
var target: Node2D = null
var sprite: HeroSprite
var pets: Array = []           # 소환수: 해골 궁수·밴시·지옥불 정령·포탑
var _acd := 0.5
var _cd := [1.0, 2.0, 3.0, 4.0]
const CastT := preload("res://scripts/cast_time.gd")
const Tac := preload("res://scripts/merc_tactics.gd")   # 유저가 정한 스킬 설정
var own_set := true        # false = 스킬 설정을 안 봐요 (영웅 고르기 미리 보기)
var _tac: Array = [{}, {}, {}, {}]   # 스킬마다 정한 내용 ({} = 알아서)
var _tac_rev := -1
var _tac_ok: Array = [null, null, null, null]   # [언제까지, 되는지, 노릴 적] — 0.12초마다 다시 봐요
var _tac_t := 0.0
var _hold := 0.0   # 스킬을 쓰느라 멈춰 있는 시간 (시전시간)
var _retgt := 0.0
var _path := PackedVector2Array()
var _repath := 0.0
var _stuck := 0.0
var _last := Vector2.ZERO

# 용병 스킬: 플레이어와 같은 영웅 빌드의 Q·W·E·R (data/builds.json) 을 AI 가 알아서 써요.
# 이름·재사용·피해(기본 + 계수)는 빌드 스킬 그대로, 해금 레벨은 DB.unl. 아래 표는 '어떻게 쓰는지'만 정해요.
# k(종류): aoe(내 주변 반경 v) · at(대상 자리 반경 v) · shot(대상에게 1발) · fan(부채꼴 v발, 꿰뚫음)
#          heal(체력 낮은 아군 회복) · shield(주변 아군 보호막: 최대 체력 × v + 주문력 80%) · selfsh(나에게 보호막)
#          guard(받는 피해 감소+회복) · evade(잠깐 무적) · haste(v초 공속 버프) · taunt(도발+보호막) · save(모든 아군 무적+회복)
#          pray(나 무적+회복) · choir(아군 공속+보호막) · skel/banshee/hell/turret(소환) · rite(소환수 회복)
# x = 피해 배수 (여러 번 때리는 스킬을 한 번에) · stun/slow = 맞은 적 기절/둔화 초 · hl = 맞힌 뒤 회복 (self 나 / ally 아군)
const MAI := {
	"glad_spin": {"k": "aoe", "v": 120}, "glad_iron": {"k": "guard"}, "glad_charge": {"k": "at", "v": 130}, "glad_slam": {"k": "aoe", "v": 320},
	"dual_thrust": {"k": "at", "v": 90}, "dual_evade": {"k": "evade", "v": 0.5}, "dual_dance": {"k": "at", "v": 200}, "dual_storm": {"k": "aoe", "v": 300, "x": 4.0},
	"trk_rain": {"k": "at", "v": 150, "x": 4.0}, "trk_pierce": {"k": "fan", "v": 1}, "trk_snare": {"k": "at", "v": 140, "x": 1.8, "stun": 1.0}, "trk_focus": {"k": "haste", "v": 6},
	"trk_roll": {"k": "evade", "v": 0.5}, "trk_volley": {"k": "haste", "v": 6},
	"sni_aim": {"k": "shot"}, "sni_cloak": {"k": "evade", "v": 2.0}, "sni_mine": {"k": "at", "v": 120, "stun": 1.0}, "mag_carpet": {"k": "at", "v": 160, "x": 3.0},
	"mag_bullet": {"k": "fan", "v": 1}, "mag_mine": {"k": "at", "v": 120, "stun": 1.0}, "mag_turret": {"k": "turret"}, "sni_bomb": {"k": "at", "v": 200, "x": 4.0},
	"pri_heal": {"k": "heal"}, "pri_shield": {"k": "shield"}, "pri_save": {"k": "save"}, "pri_pray": {"k": "pray"},
	"jdg_spear": {"k": "fan", "v": 1}, "jdg_brand": {"k": "at", "v": 140, "x": 3.0}, "jdg_purge": {"k": "aoe", "v": 180}, "jdg_wrath": {"k": "aoe", "v": 260, "x": 3.0},
	"nec_breath": {"k": "shot"}, "nec_rot": {"k": "fan", "v": 1}, "nec_bone": {"k": "selfsh", "v": 0.15}, "nec_lances": {"k": "fan", "v": 7},
	"nec_skel": {"k": "skel"}, "nec_rite": {"k": "rite"}, "nec_banshee": {"k": "banshee"}, "nec_hell": {"k": "hell"},
	"barb_cleave": {"k": "aoe", "v": 170}, "barb_thirst": {"k": "haste", "v": 5}, "barb_leap": {"k": "at", "v": 140, "slow": 1.0}, "barb_whirl": {"k": "aoe", "v": 150, "x": 10.0},
	"axe_boom": {"k": "fan", "v": 1, "x": 2.0}, "axe_storm": {"k": "aoe", "v": 350, "x": 4.0},
	"gun_spray": {"k": "fan", "v": 6}, "gun_shell": {"k": "shot", "boom": 110}, "gun_recoil": {"k": "cone", "v": 235}, "gun_flash": {"k": "at", "v": 120, "stun": 0.8}, "gun_cannon": {"k": "fan", "v": 1},
	"gun_roll": {"k": "haste", "v": 3}, "gun_barrage": {"k": "aoe", "v": 300, "x": 6.0},
	"pal_throw": {"k": "shot", "stun": 0.5}, "pal_taunt_h": {"k": "taunt", "v": 280}, "pal_bash_h": {"k": "at", "v": 100, "stun": 0.8}, "pal_judge_h": {"k": "aoe", "v": 220, "x": 1.5, "hl": "self"},
	"pal_flail": {"k": "aoe", "v": 130, "stun": 1.0}, "pal_taunt_g": {"k": "taunt", "v": 154}, "pal_bash": {"k": "at", "v": 100, "stun": 0.8}, "pal_judge_g": {"k": "aoe", "v": 220, "stun": 1.5, "hl": "ally"},
	"bard_vigor": {"k": "haste", "v": 6}, "bard_chord": {"k": "shield", "v": 0.12}, "bard_slow": {"k": "haste", "v": 6}, "bard_choir": {"k": "choir"},
	"dis_tune": {"k": "aoe", "v": 260, "x": 8.0}, "dis_chord": {"k": "fan", "v": 3}, "bard_sonic": {"k": "fan", "v": 1, "slow": 1.5}, "dis_finale": {"k": "aoe", "v": 320},
	"ele_fire": {"k": "at", "v": 95}, "ele_frost": {"k": "aoe", "v": 170, "slow": 2.0}, "ele_chain": {"k": "at", "v": 150, "x": 2.0}, "ele_meteor": {"k": "at", "v": 190},
	"arc_missile": {"k": "shot"}, "arc_shield": {"k": "selfsh", "v": 0.0}, "arc_crush": {"k": "aoe", "v": 200, "x": 2.0}, "arc_overflow": {"k": "haste", "v": 10},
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
	sh.radius = 12   # 영웅과 같게 (용병만 지나가는 틈이 없게)
	cs.shape = sh
	add_child(cs)
	sprite = HeroSprite.new()
	var bl: Array = DB.builds.get(h, [])
	sprite.setup(h, str(bl[bi].id) if bi < bl.size() else "")
	sprite.scale_k = 0.92
	add_child(sprite)
	calc()
	hp = stats.hp
	mp = stats.mp


func bdef() -> Dictionary:
	var l: Array = DB.mb.get(h, [])
	return l[bi] if bi < l.size() else {}


## 웹판 mercCalc: 영웅 기본 능력치 + 레벨, 용병 빌드 보정
func calc() -> void:
	var H: Dictionary = DB.heroes[h]
	var f := hp / float(stats.hp) if stats.has("hp") and stats.hp > 0 else 1.0
	var omp := float(stats.get("mp", 0.0))
	lv = world.player.lv if world and world.player else 1
	var L := float(lv - 1)
	var b := bdef()
	var s := {
		"hp": (float(H.hp) + float(H.hpL) * L) * float(b.get("hp", 1.0)),
		"ad": (float(H.ad) + float(H.adL) * L) * float(b.get("ad", 1.0)),
		"ap": (float(H.ap) + float(H.apL) * L) * float(b.get("ap", 1.0)),
		"ar": (float(H.ar) + float(H.get("arL", 0)) * L) * float(b.get("ar", 1.0)),
		"as": float(H["as"]) * (1.0 + float(b.get("as", 0.0)) + Player.as_growth(h, str(b.get("id", ""))) * L),
		"as0": float(H["as"]) * (1.0 + float(b.get("as", 0.0))),   # 레벨로 오른 만큼을 뺀 값 (시전시간)
		"cr": (0.1 if h in ["trk", "sni"] else 0.0) + float(b.get("cr", 0.0)),
		"cdm": float(b.get("cdm", 0.0)),
		"rg": 0.15 + L * 0.035,
		"mp": float(H.mp) + float(H.mpL) * L,
		"mr": 1.4 + L * 0.2,
		"hm": float(b.get("hm", 1.0)),
		"aoe": float(b.get("aoe", 1.0)),
		"bd": 0.0,
		"thf": 0.0,
		"cs": 0.0,   # 시전속도 증가 (주문력 용병의 시전시간)
		"ls": 0.0,   # 생명력 흡수 (전에는 이 칸이 없어서 흡혈 아이템을 사도 버려졌어요)
	}
	# 대장간 아이템 (용병 골드로 산 것): 용병이 쓰는 능력치만 더해요
	if slot < Game.mercs.size():
		for id in Game.mercs[slot].get("inv", []):
			var st: Dictionary = DB.items[id].get("s", {})
			for k in st:
				if k == "as":
					s["as"] = float(s["as"]) + float(H["as"]) * float(st[k])
					s["as0"] = float(s["as0"]) + float(H["as"]) * float(st[k])
				elif s.has(k):
					s[k] = float(s[k]) + float(st[k])
	s.hp = round(s.hp)
	s.mp = round(s.mp)
	stats = s
	mp = minf(s.mp, mp + maxf(0.0, float(s.mp) - omp))   # 최대 마나가 늘면 늘어난 만큼 채워요 (플레이어와 같음)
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
		mp = maxf(mp, stats.mp * frac)
		sprite.modulate = Color.WHITE
		visible = true
		FX.ring(world.fx_layer, position, 40, Color(0.6, 0.9, 0.65), 0.5)


var air: Height.Air = null   # scripts/height.gd
func place_near_player() -> void:
	air = null
	sprite.lift = 0.0
	var a := slot * 2.1 + 0.6
	var at: Vector2 = world.player.position
	position = at
	for i in 24:   # 몸이 다 들어가고, 영웅과 같은 높이이고, 사이에 벽·절벽이 없는 자리 (용암 위도 피해요)
		var to: Vector2 = at + Vector2.from_angle(a + TAU * (i % 8) / 8.0) * [55.0, 40.0, 26.0][i / 8]
		if world.dungeon.roomy(to, 13.0) and world.dungeon.ground(to) == world.dungeon.ground(at) and world.dungeon.line_clear(at, to) and not world.in_lava(to, 6.0):
			position = to
			break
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
	if world.player and world.player.skills:   # 성기사 응징의 방패 Lv : 2
		d = world.player.skills.share(d)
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
		world.log_msg("%s이(가) 쓰러졌습니다. 부활의 성소나 다음 맵에서 되살아납니다." % nm, Color(1, 0.6, 0.5))


func heal_by(v: float) -> void:
	if dead:
		return
	hp = minf(stats.hp, hp + v)
	FX.text_at(world.fx_layer, position + Vector2(0, -58), "+%d" % int(v), HEAL_COL, 13)


func add_mana(v: float) -> void:
	if dead:
		return
	mp = minf(float(stats.mp), mp + v)
	FX.text_at(world.fx_layer, position + Vector2(0, -74), "마나 +%d" % maxi(1, roundi(v)), Color(0.5, 0.75, 1), 12)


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
	if air != null:   # 뛰어내리는 중·짚라인 타는 중
		velocity = Vector2.ZERO
		air = air.tick(self, dt)
		face = sprite.face
		queue_redraw()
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
	mp = float(stats.mp) if Practice.infmp else minf(stats.mp, mp + float(stats.mr) * p.skills.song_mr() * dt * (20.0 if world.in_town else 1.0))   # 조화 바드가 파티에 있으면 1.5배
	if p.dead:
		velocity = Vector2.ZERO
		return
	pets = pets.filter(func(x): return is_instance_valid(x))
	if position.distance_to(p.position) > 760:
		place_near_player()
	var spd := float(DB.heroes[h].spd) * (1.15 if buff.has("m_p8") else 1.0)   # 신화 세계수의 자애
	var town_idle: bool = world.in_town and world.enemies().all(func(e): return not e.dummy or e.position.distance_to(p.position) > 400)
	if town_idle:
		_follow(p, spd)
		return
	if _hold > 0.0:   # 시전 중: 제자리에서 자세를 잡아요
		_hold -= dt
		velocity = Vector2.ZERO
		sprite.moving = false
		return
	_pick_target(dt, p)
	var e := target
	_use_skills(e, p)
	if hp < stats.hp * 0.25 and e and position.distance_to(p.position) > 70:
		_go(p.position, spd)
		return
	if e:
		var reach: float = rng() + e.radius + 12
		var d := position.distance_to(e.position)
		if d > reach or not Height.sees(world.dungeon, position, e.position, rng() < 100.0):
			_go(e.position, spd)
		else:
			velocity = Vector2.ZERO
			sprite.moving = false
			face = (e.position - position).angle()
			sprite.face = face
			if _acd <= 0:
				_acd = 1.0 / (float(stats["as"]) * (1.6 if buff.has("haste") else 1.0) * (1.15 if buff.has("m_p8") else 1.0) * (1.25 if p.buff.has("vigor") and position.distance_to(p.position) < 400 else 1.0))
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
		target = _guard_of(pt, p)
		return
	var best: Node2D = null
	var bd := 1e9
	for x in world.enemies():
		if x.dead or x.untargetable() or x.position.distance_to(p.position) > 480:
			continue
		var d: float = x.position.distance_to(position) + (0.0 if Height.sees(world.dungeon, position, x.position, rng() < 100.0) else 400.0)
		if d < bd:
			bd = d
			best = x
	target = _guard_of(best, p)


## 무적의 엘리트는 때려도 소용없으니, 줄로 이어진 동료가 가까우면 그쪽부터 잡아요
func _guard_of(e: Node2D, p: Player) -> Node2D:
	if e is Enemy and "invuln" in e.elite:
		var l = e._link
		if is_instance_valid(l) and not l.dead and not l.untargetable() and l.position.distance_to(p.position) < 600.0:
			return l
	return e


func _follow(p: Player, spd: float) -> void:
	var fd := 70.0 + slot * 28.0
	var d := position.distance_to(p.position)
	if d > fd + 25:
		_go(p.position, spd * (1.25 if d > 260 else 1.0))
	elif not _leave_lava(spd):
		velocity = Vector2.ZERO
		sprite.moving = false
		_stuck = 0.0


## 용암 위에 서 있으면 밖으로 나가요 (나가는 중이면 true)
func _leave_lava(spd: float) -> bool:
	for h in world.lavas:
		if world._haz_in(h, position):
			var out: Vector2 = position - h.pos
			velocity = (out.normalized() if out.length() > 1.0 else Vector2.RIGHT) * spd
			move_and_slide()
			face = velocity.angle()
			sprite.face = face
			sprite.moving = true
			_stuck = 0.0
			return true
	return false


func _go(to: Vector2, spd: float) -> void:
	if _leave_lava(spd):
		return
	for h in world.lavas:
		if world._haz_in(h, to) and world.in_lava(position, 26.0) and position.distance_to(h.pos) < float(h.r) * 1.21 + 30.0:   # 갈 곳이 용암 위: 가장자리에서 기다려요
			velocity = Vector2.ZERO
			sprite.moving = false
			face = (to - position).angle()
			sprite.face = face
			_stuck = 0.0
			return
	var dir := (to - position).normalized()
	var goal := to
	if not world.dungeon.walk_clear(position, to, 12.0):
		_repath -= get_physics_process_delta_time()
		if _repath <= 0 or _path.is_empty():
			_path = world.dungeon.path(position, to)
			_repath = 0.5
		while _path.size() > 0 and position.distance_to(_path[0]) < 18:
			_path.remove_at(0)
		if _path.size() > 0:
			dir = (_path[0] - position).normalized()
			goal = _path[0]
	else:
		_path = PackedVector2Array()
	if Height.step(self, world.dungeon, dir, goal):
		return
	if not world.lavas.is_empty():
		dir = world.lava_steer(position, dir, to)
	# 다른 용병과 겹치지 않게 살짝 밀어요
	for o in world.mercs:
		if o != self and not o.dead and o.position.distance_to(position) < 26:
			dir += (position - o.position).normalized() * 0.5
	velocity = dir.normalized() * spd * Height.pace(world.dungeon, position, dir)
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


## 스킬 치명타는 비전 마법만 (플레이어와 같아요)
func _sk_crit() -> bool:
	return str(bdef().get("id", "")) == "arcane"


## 스킬 한 대. 비전 마법은 스킬 치명타 확률이 기본 공격보다 5% 높아요
func _sk_hit(e: Node2D, d: float, magic: bool) -> float:
	if _sk_crit() and randf() < 0.05 and is_instance_valid(e) and not e.dead:
		return e.take_hit(d * (1.5 + float(stats.get("cdm", 0.0))), magic, self, false, true)
	return _hit(e, d, magic, _sk_crit())


func _hit(e: Node2D, d: float, magic: bool, crit_ok: bool) -> float:
	if e and is_instance_valid(e) and not e.dead:
		return e.take_hit(d, magic, self, crit_ok)
	return 0.0


## 생명력 흡수: 기본 공격으로 준 피해 × (아이템 + 피의 갈증 15%). 플레이어와 같은 규칙이에요
var _ls_sum := 0.0
func _lifesteal(d: float) -> void:
	var ls := float(stats.get("ls", 0.0)) + (0.15 if buff.has("thirst") else 0.0)
	if ls <= 0.0 or d <= 0.0 or dead or hp >= float(stats.hp):
		return
	hp = minf(stats.hp, hp + d * ls)
	_ls_sum += d * ls
	if _ls_sum >= 1.0:   # 1 이상 모이면 초록 숫자로 보여 줘요
		FX.text_at(world.fx_layer, position + Vector2(14, -52), "+%d" % int(_ls_sum), HEAL_COL, 11)
		_ls_sum = fmod(_ls_sum, 1.0)


func _basic(e: Node2D) -> void:
	sprite.play_attack(0.3)
	Sfx.play(Sfx.basic(h, str(bdef().get("id", ""))), position, Sfx.MATE)
	var mage := h in Player.AP_BASIC   # 주문력 영웅: 공격력 + 주문력 30% (물리 피해, 플레이어와 같아요)
	var d: float = float(stats.ad) + (float(stats.ap) * Player.AP_BASIC_K if mage else 0.0)
	if melee():
		_lifesteal(_hit(e, d, false, true))
		if h == "pal" and str(bdef().get("id", "")) == "guard":
			_oath()
		FX.slash(world.fx_layer, e.position, face, 50, Color(1, 0.95, 0.85))
		return
	var pr := Projectile.new()
	pr.world = world
	pr.position = position
	pr.vel = (e.position - position).normalized() * 700
	pr.dmg = d
	pr.magic = false
	pr.spr = "arrow" if h in ["trk"] else ("bullet" if h in ["gun", "sni"] else "")
	pr.col = Color(0.75, 0.6, 1) if mage else Color(1, 0.85, 0.5)
	pr.max_dist = rng() + 80
	pr.home = e
	pr.hit_fn = func(x):
		var got: float = x.take_hit(d, false, self, true)
		if is_instance_valid(self):
			_lifesteal(got)
		return got
	world.proj_layer.add_child(pr)


## 수호 서약 패시브: 평타마다 나를 뺀 모든 아군의 마나·체력 (플레이어 성기사와 같은 값, 소환수 제외)
func _oath() -> void:
	var gv := Skills.oath_give(stats)
	for a in allies(99999):
		if a == self:
			continue
		if a is Player:
			a.skills.mana_ally(a, gv[0])
			a.hp = minf(a.stats.hp, a.hp + gv[1])
			FX.text_at(world.fx_layer, a.position + Vector2(0, -62), "+%d" % int(gv[1]), HEAL_COL, 14)
		else:
			a.add_mana(gv[0])
			a.heal_by(gv[1])


## 용병 빌드의 스킬 4개 (플레이어 빌드와 같아요)
func bsk() -> Array:
	var l: Array = DB.builds.get(h, [])
	return l[bi].sk if bi < l.size() else DB.heroes[h].sk


func _sk_dmg(i: int) -> float:
	var k: Dictionary = bsk()[i]
	var st := float(stats.ap) if str(k.get("st", "ad")) == "ap" else float(stats.ad)
	return (float(k.get("b", 0)) + float(k.get("sc", 0)) * st + float(k.get("b2", 0)) + float(k.get("sc2", 0)) * float(stats.ad)) * float(MAI.get(str(k.get("id", "")), {}).get("x", 1.0))


func _near_n(r: float) -> int:
	var n := 0
	for e in world.enemies():
		if not e.dead and e.position.distance_to(position) < r + e.radius and Height.area_hits(world.dungeon, position, e.position):
			n += 1
	return n


func _mai(i: int) -> Dictionary:
	return MAI.get(str(bsk()[i].get("id", "")), {})


func _cost(i: int) -> float:
	return round(float(bsk()[i].get("mp", 0)))


## 스킬 설정 다시 읽기 (창에서 바꾸면 rev 가 올라가요)
func _tac_read() -> void:
	if _tac_rev == Tac.rev:
		return
	_tac_rev = Tac.rev
	for i in 4:
		_tac[i] = Tac.of(h, str(bdef().get("id", "")), i) if own_set else {}
		_tac_ok[i] = null


## 정한 조건에 지금 맞는지 → [되는지, 노릴 적]
func _tac_now(i: int, e: Node2D) -> Array:
	var o = _tac_ok[i]
	if o == null or _tac_t >= float(o[0]) or (o[1] and o[2] != null and (not is_instance_valid(o[2]) or o[2].dead)):
		var r := Tac.check(self, _tac[i], _mai(i), e, _reach(str(_mai(i).get("k", ""))))
		o = [_tac_t + 0.12, r[0], r[1]]
		_tac_ok[i] = o
	return [o[1], o[2]]


## 적 하나를 노리는 스킬이 닿는 거리 (_try 와 같은 값)
func _reach(kind: String) -> float:
	match kind:
		"at": return maxf(rng(), 300.0) + 60.0
		"shot", "fan": return rng() + 120.0
		"cone": return 200.0
		"turret": return 380.0
	return 450.0


## 남겨 둘 마나: 곧 쓸 수 있는 궁극기(R)나 회복 스킬 몫은 다른 스킬이 다 써 버리지 않게 남겨요
func _keep(i: int, e: Node2D, p: Player) -> float:
	var kp := 0.0
	if str(_mai(i).get("k", "")) in ["heal", "save", "pray"]:   # 살리는 스킬은 언제든 써요
		return 0.0
	for j in mini(4, bsk().size()):
		if j == i or _cd[j] > 3.0 or p.lv < int(DB.unl[j]):
			continue
		if _tac[j].get("m", "") == "off":
			continue
		var a := _mai(j)
		var k := str(a.get("k", ""))
		if k in ["heal", "save"]:
			kp += _cost(j)
		elif j == 3 and i != 3:
			var use := false   # 지금 싸움에서 정말 쓸 만할 때만 모아요
			match k:
				"aoe": use = _near_n(float(a.get("v", 0)) * float(stats.aoe)) >= 2
				"at", "shot", "fan", "cone", "haste": use = e != null
				"choir": use = _fighting()
				"hell", "banshee": use = _fighting() and _pet_n(k) == 0
			if not _tac[j].is_empty():   # 직접 정한 궁극기: 조건에 맞는 동안만 아껴 둬요
				use = use and bool(_tac_now(j, e)[0])
			if use:
				kp += _cost(j)
	return kp


func _use_skills(e: Node2D, p: Player) -> void:
	var list := bsk()
	var cdm: Dictionary = bdef().get("cd", {})
	_tac_read()
	_tac_t += get_physics_process_delta_time()
	for i in mini(4, list.size()):
		var k: Dictionary = list[i]
		var ai := _mai(i)
		if ai.is_empty() or _cd[i] > 0 or p.lv < int(DB.unl[i]) or mp < _cost(i):
			continue
		var tc: Dictionary = _tac[i]
		var to := e
		if tc.is_empty():
			if mp < _cost(i) + _keep(i, e, p):
				continue
		else:   # 유저가 정한 스킬: 조건에 맞으면 마나를 아끼지 않고 써요
			if tc.m == "off":
				continue
			var ck := _tac_now(i, e)
			if not ck[0]:
				continue
			to = ck[1]
		if _try(i, k, ai, to, 1.0, tc):
			if to != null and to != e and is_instance_valid(to):   # 고른 상대를 보고 써요
				face = (to.position - position).angle()
				sprite.face = face
			mp -= _cost(i)
			if i != 0 and _sk_crit() and is_instance_valid(e) and not e.dead:   # 매직 미사일 패시브 (플레이어와 같아요)
				_try(0, list[0], _mai(0), e, 1.0 if buff.has("haste") else 0.6)
			_cd[i] = float(k.get("cd", 8)) * float(cdm.get(str(i), 1.0))
			if h == "glad":
				sprite.play_attack(0.3)
			else:
				sprite.play_skill(i)
			_hold = CastT.merc_time(self, str(k.get("id", "")))
			Sfx.skill(str(k.get("id", "")), position, Sfx.MATE)
			FX.text_at(world.fx_layer, position + Vector2(0, -78), str(k.n), Color(0.56, 0.89, 1), 12)
			return


func _fx_hit(x: Node2D, ai: Dictionary) -> void:
	if ai.has("stun"):
		x.stun = maxf(x.stun, float(ai.stun))
	if ai.has("slow"):
		x.slow = maxf(x.slow, float(ai.slow))


## 폭발탄: 맞은 적 둘레의 다른 적도
func _boom(on: Node2D, r: float, d: float, magic: bool) -> void:
	var c := on.position
	for x in world.enemies():
		if x != on and not x.dead and x.position.distance_to(c) < r + x.radius and Height.area_hits(world.dungeon, c, x.position):
			_sk_hit(x, d, magic)
	SheetFX.area(world.fx_layer, "gun_cannon_hit", c + Vector2(0, -16), r, 0.5)


## 쓸 상황이면 쓰고 true. tc = 유저가 정한 설정: 있으면 "체력 몇 % 아래" 같은 알아서 기준은 건너뛰어요 (사거리 등 꼭 필요한 것만 봐요)
func _try(i: int, k: Dictionary, ai: Dictionary, e: Node2D, mul := 1.0, tc := {}) -> bool:
	var own := not tc.is_empty()
	var kind := str(ai.k)
	var d := _sk_dmg(i) * mul
	var v := float(ai.get("v", 0))
	var magic := str(k.get("st", "ad")) == "ap" or int(k.get("magic", 0)) == 1
	var aoe_k := float(stats.aoe)
	var col := Color(0.75, 0.6, 1) if magic else Color(1, 0.75, 0.45)
	match kind:
		"aoe":
			var r := v * aoe_k
			if _near_n(r) < (2 if i == 3 and not own else 1):
				return false
			for x in world.enemies():
				if not x.dead and x.position.distance_to(position) < r + x.radius and Height.area_hits(world.dungeon, position, x.position):
					var got := _sk_hit(x, d, magic)
					if str(k.get("id", "")) == "gun_barrage":   # 탄막: 평타 효과도 (용병은 생명력 흡수)
						_lifesteal(got)
					_fx_hit(x, ai)
			FX.ring(world.fx_layer, position, r, col, 0.4)
			_after_hl(ai)
		"at":
			if e == null or position.distance_to(e.position) > maxf(rng(), 300) + 60:
				return false
			var c := e.position
			var r := v * aoe_k
			FX.beam(world.fx_layer, c, col, 18)
			for x in world.enemies():
				if not x.dead and x.position.distance_to(c) < r + x.radius and Height.area_hits(world.dungeon, c, x.position):
					_sk_hit(x, d, magic)
					_fx_hit(x, ai)
			FX.ring(world.fx_layer, c, r, col, 0.4)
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
				pr.col = col
				pr.radius = 9
				if kind == "shot":
					pr.home = e
				if ai.has("boom"):
					pr.spr = "gun_shell"
					pr.scale_k = 1.4
				pr.hit_fn = func(x):
					_fx_hit(x, ai)
					if ai.has("boom") and is_instance_valid(self):
						_boom(x, float(ai.boom) * aoe_k, d * 0.4, magic)
					return _sk_hit(x, d, magic) if is_instance_valid(self) else x.take_hit(d, magic, null, false)
				world.proj_layer.add_child(pr)
		"cone":   # 반동 사격: 앞쪽 부채꼴의 적을 밀쳐내요 (용병은 물러나지 않아요)
			if e == null or position.distance_to(e.position) > 200.0:
				return false
			var a1 := (e.position - position).angle()
			for x in world.enemies():
				var to: Vector2 = x.position - position
				if not x.dead and to.length() < v * aoe_k + x.radius and (to.length() < 40.0 or absf(angle_difference(a1, to.angle())) < deg_to_rad(38)) and Height.area_hits(world.dungeon, position, x.position):
					_sk_hit(x, d, magic)
					_fx_hit(x, ai)
					x.knock(to.normalized() * 500.0)
			for q in [70.0, 135.0, 195.0]:
				SheetFX.area(world.fx_layer, "gun_cannon_hit", position + Vector2.from_angle(a1) * q + Vector2(0, -16), 62.0 + q * 0.08, 0.5)
		"heal":   # 은하의 마력: 체력 30 + 주문력 80%
			var lo := _lowest(0.995 if own else 0.75)
			var hu: Array = Tac.hurt(self, tc, ai) if own and int(tc.hp) > 0 else []   # 살피기로 정한 아군 가운데 가장 많이 다친 쪽부터
			if not hu.is_empty():
				lo = hu[0]
			if lo == null:
				return false
			_holy_heal(lo, (30.0 + float(stats.ap) * 0.8) * float(stats.hm))
			for a in allies(9999):   # 파티 전체 마나 (플레이어 성직자와 같은 값)
				var mv: float = float(stats.mp) * Skills.PRI_MP
				if a is Player:
					a.skills.mana_ally(a, mv)
				else:
					a.add_mana(mv)
		"shield":   # 마법공학 방어막 (20 + 주문력 100%) · 수호의 화음 (최대 체력 12% + 주문력 80%)
			if not _fighting():
				return false
			for a in allies(320):
				if h == "pri" and a.get("undead"):
					continue
				_give_shield(a, ((20.0 + float(stats.ap)) if h == "pri" else float(stats.hp) * v + float(stats.ap) * 0.8) * float(stats.hm))
		"selfsh":   # 본 쉴드 (최대 체력 15% + 주문력 80%) · 매직 쉴드 (20)
			if not _fighting() or (hp > stats.hp * 0.9 and not own):
				return false
			add_shield((float(stats.hp) * v + float(stats.ap) * 0.8) if v > 0 else 20.0)
		"save":
			if not own and _lowest(0.3) == null:
				return false
			for a in allies(9999):
				a.buff["inv"] = 1.0
				_holy_heal(a, a.stats.hp)
		"pray":
			if (hp > stats.hp * 0.3 and not own) or not _fighting():
				return false
			buff["inv"] = 3.0
			heal_by(stats.hp)
		"guard":
			if not _fighting() if own else (hp > stats.hp * 0.75 or _near_n(300) == 0):
				return false
			buff["guard"] = 3.0
			heal_by(stats.hp * 0.1)
		"evade":
			if not _fighting() if own else (hp > stats.hp * 0.7 or _near_n(200) == 0):
				return false
			buff["inv"] = v
		"haste":
			if e == null:
				return false
			buff["haste"] = v
			if h == "barb":   # 피의 갈증: 공격 속도와 함께 생명력 흡수 +15%
				buff["thirst"] = v
			if h == "bard":   # 선율: 플레이어와 다른 용병도
				for a in allies(400):
					a.buff["haste" if a is Merc else "vigor"] = v
		"choir":   # 대합창: 아군 공속 + 보호막 (선율·화음 절반씩)
			if not _fighting():
				return false
			for a in allies(400):
				a.buff["haste" if a is Merc else "vigor"] = 6.0
				_give_shield(a, (float(stats.hp) * 0.12 + float(stats.ap) * 0.8) * 0.5 * float(stats.hm))
		"taunt":
			if _near_n(v) == 0:
				return false
			for x in world.enemies():
				if not x.dead and x.position.distance_to(position) < v + x.radius and Height.area_hits(world.dungeon, position, x.position):
					x.taunt_by(self, 3.0 if d > 0 else 2.0)
					if d > 0:
						_hit(x, d, true, false)
			if d > 0:
				add_shield(stats.hp * 0.15)
			else:
				buff["guard"] = 2.0
			FX.ring(world.fx_layer, position, v, Color(1, 0.6, 0.3), 0.5)
		"skel", "banshee", "hell", "turret":
			return _summon_pet(kind, e)
		"rite":   # 암흑 의식: 해골 궁수·지옥불 정령 10 + 주문력 100%, 나 20%
			var hurt := pets.filter(func(x): return is_instance_valid(x) and not x.inv and x.hp < x.mhp * 0.6)
			if hurt.is_empty() and hp > stats.hp * (0.995 if own else 0.6):
				return false
			for x in pets:
				if is_instance_valid(x) and not x.inv:
					x.heal_by(10.0 + float(stats.ap))
			heal_by(stats.hp * 0.2)
			FX.ring(world.fx_layer, position, 120, Color(0.6, 0.3, 0.8), 0.6)
	return true


## 신성한 심판: 맞힌 뒤 체력 15% 회복 (마법 망치 = 나, 수호 서약 = 다른 아군)
func _after_hl(ai: Dictionary) -> void:
	match str(ai.get("hl", "")):
		"self":
			heal_by(stats.hp * 0.15)
		"ally":
			for a in allies(320):
				if a != self:
					_holy_heal(a, a.stats.hp * 0.15)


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


## 소환: 해골 궁수(최대 2) · 밴시(40초, 1마리) · 지옥불 정령(1마리) · 포탑(10초, 1대). 세기는 용병 주문력
func _pet_n(kind: String) -> int:
	return pets.filter(func(x): return is_instance_valid(x) and x.kind == kind).size()


func _summon_pet(kind: String, e: Node2D) -> bool:
	if not _fighting() and kind != "skel":
		return false
	if _pet_n(kind) >= (2 if kind == "skel" else 1):
		return false
	if kind == "turret" and e == null:
		return false
	var s := Summon.new()
	s.world = world
	s.kind = kind
	s.lead = self
	s.position = position + Vector2(randf_range(-20, 20), 24)
	match kind:
		"skel":
			s.rng = 300
			s.col = Color(0.9, 0.85, 0.6)
			s.spr = "arrow"
			s.magic = false
			s.dmg_fn = func(): return 0.45 * float(stats.ap)
		"banshee":
			s.orbit = 70
			s.life = 40.0
			s.rng = 260
			s.rate = 1.2
			s.col = Color(0.75, 0.85, 1)
			s.dmg_fn = func(): return 0.5 * float(stats.ap)
		"hell":
			s.rng = 220
			s.col = Color(1, 0.5, 0.15)
			s.spr = "fireball"
			s.aura_r = 110.0
			s.free_ai = true
			s.speed = 170
			s.split = true
			s.aura_fixed = true
			s.aura_fn = func(): return 0.5
			s.dmg_fn = func(): return 0.6 * float(stats.ap)
		"turret":
			s.still = true
			s.life = 10.0
			s.position = position + (e.position - position).normalized() * 40
			s.rng = 380
			s.rate = 2.0
			s.col = Color(0.56, 0.89, 1)
			s.spr = "bullet"
			s.dmg_fn = func(): return 1.0 + 0.3 * float(stats.ap)
	world.ent_layer.add_child(s)
	if kind == "skel":
		s.set_hp_k(Skills.SKEL_HP, Skills.SKEL_HP0)
	elif kind == "hell":
		s.set_hp_k(Skills.HELL_HP, Skills.HELL_HP0)
	pets.append(s)
	return true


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
	Buffs.draw_row(self, Vector2(0, y - 16), Buffs.list_for(buff, shield), 14.0, f)   # 버프 아이콘
