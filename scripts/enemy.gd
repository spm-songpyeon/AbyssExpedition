class_name Enemy
extends CharacterBody2D
const Height = preload("res://scripts/height.gd")   # class_name 을 쓰면 PC판 뼈대가 바뀌어서 이렇게 불러요
## 몬스터: 플레이어를 보면 쫓아가서 근접 공격하거나, 거리를 두고 투사체를 쏴요.

var world: Node
var key := ""
var def: Dictionary = {}
var display_name := ""
var hp := 10.0
var mhp := 10.0
var ar := 0.0
var dmg := 1.0
var spd := 100.0
var rng := 30.0
var atk_spd := 1.0
var radius := 16.0
var xp := 10.0
var gold := 1.0
var boss := ""            # "", "mid", "act"
var spawner := false
var dummy := false        # 훈련장 짚인형: 움직이지 않고, 죽지 않고, 받은 피해로 DPS를 재요
var dead := false
var _hits: Array = []     # 짚인형이 받은 피해 [시각, 피해]
var stun := 0.0
var slow := 0.0          # 둔화 남은 시간 (40%)
var slow2 := 0.0         # 세기가 다른 둔화 (끈끈이 화살비 20 / 30 / 40%): 남은 시간과 세기
var slow2_k := 0.0
var vuln := 0.0          # 받는 피해 증가 (표식·낙인)
var vuln_t := 0.0
var cmark := 0.0         # 핵심 룬 사냥꾼의 표식 (받는 피해 증가)
var cmark_t := 0.0
var mvuln := 0.0         # 받는 마법 피해 증가
var mvuln_t := 0.0
var marked := 0.0        # 저격수 표적 (지뢰·포탑이 먼저 노림)
var dis := 0             # 바드 불협 스택
var ar_down := 0.0       # 방어력 감소 (증강: 갑옷 뚫기·부식 등)
var ar_down_t := 0.0
var last_crit := false   # 방금 받은 피해가 치명타였는지 (마력 집중 증강)
var bleed_t := 0.0       # 출혈·그을림: 남은 시간과 초당 피해
var bleed_d := 0.0
var dis_t := 0.0
var _knock := Vector2.ZERO
var _bleed_acc := 0.0
var taunt_src: Node2D = null   # 도발한 쪽 (플레이어·용병)
var taunt_t := 0.0
var _tgt: Node2D = null        # 지금 노리는 쪽 (플레이어 또는 용병)
var _tgt_t := 0.0

var nid := -1                  # 멀티: 몬스터 번호 (모든 컴퓨터에서 같아요)
var proxy := false             # 멀티: 방장이 아닌 컴퓨터의 그림자 몬스터 (방장이 보내 주는 대로 움직여요)
var _net_to := Vector2.ZERO
var _pace := 1.0              # 계단·비탈에서 걸음 빠르기 (height.gd)
var _pace_t := 0.0
var _nl: NetLerp = null        # 멀티 참가자: 받은 자리를 보낸 시각과 함께 (고르게 이어 그리기)
var _prev: Dictionary = {}     # 그림자: 지난번 상태 값 (새로 걸린 상태만 방장에게 보내요)
const NET_ST := ["stun", "slow", "slow2", "vuln_t", "mvuln_t", "marked", "ar_down_t"]

## 자기 방에서 기다리는 중간보스·막 보스: "mid"·"boss" = 아직 아무도 방에 제대로 안 들어왔어요 (world._den_tick 이 정해요)
## 그동안은 어그로가 안 끌리고, 밖에서 때려도 안 맞아요 (조준·탄환·용병도 그냥 지나쳐요)
var rest := ""
var aggro := false:
	set(v):
		aggro = v and rest == ""
var asleep := false            # 렉 줄이기: 파티원 모두에게서 멀면 재워요 (안 그리고 안 생각해요). world._sleep_tick 이 정해요
var elite: Array = []   # 엘리트 접두어 id (berserk·vamp·split·iron·volatile·frost)
var calm_t := 0.0   # 야영지 모닥불: 이 시간 동안은 눈으로 보고 쫓아오지 않아요
var face := PI / 2
var _acd := 0.0
var _wind := 0.0
var _path := PackedVector2Array()
var _repath := 0.0
var _spawn_t := 3.0
var _kids: Array = []
var sprite: EnemySprite
var _bai: BossAI = null       # 보스 패턴
var jail_who: Node2D = null    # 얼음 감옥: 가둔 사람·남은 시간·터질 때 피해 기준·만든 보스
var jail_t := 0.0
var jail_d := 0.0
var jail_src: Node = null
var esh := 0.0                 # 보호막 (눈보라 무녀가 걸어 줘요)
var _rev := false              # 붕대 미라: 한 번 다시 일어났는지
var _sup_t := -1.0             # 사제 치유·무녀 보호막 간격
var _hatch := 8.0              # 거미 알: 부화까지 남은 시간
var hide_t := 0.0              # 그림자 암살자: 은신 남은 시간 (기본 공격 대상이 안 돼요)
var leader: Enemy = null       # 거미 무리 대장의 무적 부하: 대장이 죽으면 사라져요
var pack_left := -1           # 이어할 때 남은 무리 수 (world.gd _cp_restore). -1 = 새로 정해요
var from_nest := false        # 소환 건물(둥지·무덤 …)에서 나온 몬스터: 엘리트여도 휘장을 주지 않아요
var minion := false            # 대장의 부하인지 (대장이 사라지면 leader 가 비어 보여서 따로 둬요)
var _packed := false           # 무리·부하를 이미 불렀는지
var _fuse := -1.0              # 폭탄 거미: 터지기까지 남은 시간
var _aura_t := 0.0             # 불꽃·서리 망령: 주변 효과 간격
var _sp_t := 8.0               # 부활의 사제·고통의 사제: 특수 행동 간격
var _et := {}                  # 엘리트 특성 타이머
var _undy := false             # 불사의: 버티기를 썼는지
var _undy_t := 0.0             # 불사의: 남은 버티기 시간
var _link: Enemy = null        # 무적의: 지켜 주는 동료 (같은 방에서 가장 먼 몬스터)
var _siren := 0                # 울부짖는: 1 = 발견 때, 2 = 체력 낮을 때 불렀음
var _rallied := false          # 고무하는 동료 곁: 강해진 상태
var _rally_t := 0.0
var _warp_to := Vector2.INF    # 순간이동하는: 갈 자리
var _warp_t := 0.0
var _thorn := 0.0              # 가시 돋친: 돌려주는 고정 피해
var _thorn_cd := 0.0
var _chain := false            # 연타·충격: 한 번 더 들어가는 중 (되풀이 막기)
var cc_imm := 0.0              # 보스 광폭화: 군중제어 면역 남은 시간
var _cc_acc := 0.0             # 보스가 군중제어에 묶여 있던 시간 (5초면 광폭화)
var _stun_c := false


## 미믹 체력: 1막을 1로 놓고 막마다 곱해요 (사용자 지정: 2막 2배 · 3막 2.5배 · 4막 3배 · 5막 3.5배)
const MIMIC_HP := [1.0, 2.0, 2.5, 3.0, 3.5]


func setup(w: Node, k: String, ep: int, diff: int, act_i: int) -> void:
	world = w
	key = k
	def = DB.enemies[k]
	display_name = str(def.get("n", k))
	var m := DB.mob_mul(ep, diff)
	mhp = round(float(def.get("hp", 10)) * m["hp"] * (MIMIC_HP[clampi(act_i, 0, 4)] if k == "mimic" else 1.0))
	hp = mhp
	ar = float(def.get("ar", 0)) * m["ar"]
	dmg = float(def.get("dmg", 1)) * m["dmg"]
	boss = str(def.get("boss", "")) if def.has("boss") else ""
	spd = float(def.get("spd", 100)) * (DB.MOB_X if boss != "" else DB.MOB_SPD) * m["spd"]   # 에피소드·난이도 이동속도 배율 (보스 포함)
	rng = float(def.get("rng", 30))
	atk_spd = float(def.get("as", 1))
	radius = float(def.get("r", 16))
	xp = float(def.get("xp", 10))
	gold = float(def.get("g", 1))
	spawner = def.get("spd", 1) == 0 and k in ["nest", "tomb", "gate", "wormh", "ftower"]
	# 1막 보정 (웹판과 동일: 일반 몬스터 경험치 ÷1.3, 골드 ×2.5~2.8)
	if act_i == 0 and boss == "":
		gold *= 2.8 if (ep == 0 and diff == 0) else 2.5
		if not spawner:
			xp /= DB.A1_MOB
	if boss == "":   # 몹이 많아진 만큼 한 마리 보상은 깎아요 (DB.MOB_XP · MOB_G)
		xp *= DB.MOB_XP
		gold *= DB.MOB_G
	if def.has("dummy"):
		dummy = true
		mhp = float(def.get("hp", 10000))
		hp = mhp
		ar = 0.0
		dmg = 0.0
		xp = 0.0
		gold = 0.0
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 1
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = radius * 0.8 if boss != "" else minf(radius * 0.8, 14.0)   # 벽에만 부딪혀요. 길찾기 폭(28px)보다 크면 좁은 틈에 끼었어요 (맞는 범위는 radius 그대로)
	cs.shape = sh
	add_child(cs)
	sprite = EnemySprite.new()
	sprite.setup(k, def)
	add_child(sprite)
	if boss == "" and not dummy:   # 일반 몬스터만 머리 위 체력바 (보스는 화면 위)
		add_child(EnemyHpBar.new(self))
	_acd = randf_range(0.3, 1.2)


## 치명타는 기본 공격에만 터져요 (crit_ok = true 는 평타만 보내요). 비전 마법은 스킬도 터지고, 그 판정은 skills.gd hit 이 해서 show_crit 으로 알려 줘요
## fixed = 고정 피해: 방어력·표식·치명타·피해 증가를 모두 무시하고 raw 그대로 (지옥불 정령 화염 오라)
func take_hit(raw: float, magic: bool, src: Node, crit_ok: bool = false, show_crit: bool = false, fixed: bool = false) -> float:
	if dead or (_bai != null and _bai.hid > 0):
		return 0.0
	if rest != "":   # 방 밖에서 친 것
		if randf() < 0.15:
			FX.text_at(world.fx_layer, position + Vector2(0, -sprite.top() - 8), "면역", Color(0.8, 0.8, 0.8), 13)
		return 0.0
	if hang > 0.0:   # 벽에 붙은 거미를 맞히면 바로 내려와요
		_hang_go = true
	if _bai != null and _bai.evo != null:   # 진화 보스: 하늘에 떠 있음·분신 = 면역, 맹세한 기사 = 피해 -40%
		raw = _bai.evo.guard(raw)
		if raw <= 0.0:
			return 0.0
	if is_instance_valid(leader) and not leader.dead:   # 대장이 살아 있는 동안 무적
		if randf() < 0.15:
			FX.text_at(world.fx_layer, position + Vector2(0, -sprite.top() - 8), "무적", Color(0.8, 0.8, 0.8), 11)
		return 0.0
	if not elite.is_empty() and not proxy:
		raw = _elite_guard(raw, src)
		if raw <= 0.0:
			return 0.0
	if fixed:
		return _take(maxf(0.1, round(raw * 10.0) / 10.0), magic, src, false, true)
	if vuln_t > 0 or cmark_t > 0:   # 표식끼리는 더해요
		raw *= 1.0 + (vuln if vuln_t > 0 else 0.0) + (cmark if cmark_t > 0 else 0.0)
	if magic and mvuln_t > 0:
		raw *= 1.0 + mvuln
	if src is Player and src.hp < float(src.stats.hp) * 0.5:   # 핵심 룬 궁지의 분노
		raw *= 1.0 + Meta.core_v("c_rage")
	if src is Player and src.buff.has("dance"):   # 스펠 검무: 주는 피해 +20%
		raw *= 1.2
	if src is Player and src.mf:   # 신화: 주는 피해 증가 (수호기사·생명수·마력과다)
		raw *= src.mf.out_mul()
	if (src is Player or src is Merc) and src.buff.has("m_p9") and not (src is Player and src.mf and src.mf.chalice()):   # 아군이 준 신화 생명수의 성배 (내 성배와는 겹치지 않아요)
		raw *= 1.3
	if src and boss != "" and float(src.stats.get("bd", 0.0)) > 0:
		raw *= 1.0 + float(src.stats.bd)          # 엘리트·보스에게 주는 피해
	var d := raw * DB.armor_mul(maxf(0.0, ar - (ar_down if ar_down_t > 0 else 0.0)), magic)
	var crit := show_crit
	if src and crit_ok and randf() < src.stats.get("cr", 0.0):
		d *= 1.5 + src.stats.get("cdm", 0.0)
		crit = true
	last_crit = crit
	d = maxf(0.1, round(d * 10.0) / 10.0)
	return _take(d, magic, src, crit, false)


## 피해 숫자: 같은 프레임에 물리(흰색)·마법(보라색)이 함께 들어오면 물리를 위, 마법을 아래로 붙여 띄워요
var _num_fr := -1
var _num_p: FX = null
var _num_m: FX = null
func _dmg_num(txt: String, col: Color, sz: int, magic: bool) -> void:
	var fr := Engine.get_physics_frames()
	if fr != _num_fr:
		_num_fr = fr
		_num_p = null
		_num_m = null
	var f := FX.text_at(world.fx_layer, position + Vector2(0, -sprite.top() - 6), txt, col, sz)
	var gap := 16.0
	if magic:
		if _num_p and is_instance_valid(_num_p):
			f.position = _num_p.position + Vector2(0, gap)
		_num_m = f
	else:
		if _num_m and is_instance_valid(_num_m):
			f.position = _num_m.position - Vector2(0, gap)
		_num_p = f


## 죽는 소리 (멀티: 다른 사람 화면에서는 world.net_edie 가 불러요)
func cry_death() -> void:
	if boss != "":
		world.boss_fell = 2.6
		Sfx.play("boss_%s_death" % key, position)
	else:
		Sfx.mon(key, "death", position)


## 실제로 체력을 깎고 숫자를 띄워요 (fixed = 고정 피해, 주황색)
func _take(d: float, magic: bool, src: Node, crit: bool, fixed: bool) -> float:
	if esh > 0:   # 보호막이 먼저 막아요
		var ab := minf(esh, d)
		esh -= ab
		d -= ab
		if d <= 0.0:
			FX.text_at(world.fx_layer, position + Vector2(0, -sprite.top() - 6), "흡수", Color(0.75, 0.85, 1), 12)
			return 0.0
	world.meter_add(src, d if dummy else minf(d, maxf(0.0, hp)))   # 피해 집계
	if src is Player and src.buff.has("clar") and str(world.get("dmg_tag")) in ["Q", "W", "E", "R"]:   # 스펠 총명: 스킬 피해 4% 마나 흡수
		src.mp = minf(float(src.stats.mp), src.mp + d * 0.04)
	if src is Player and d > 0.0 and str(world.get("dmg_tag")) in ["", "Q", "W", "E", "R"]:   # 바바리안 피의 본능 (기본 공격·스킬 적중)
		src.barb_vamp()
	if proxy:   # 멀티 그림자: 숫자는 바로 보이고, 실제 체력은 방장이 깎아요
		Net.edmg(nid, d)
	hp -= d
	var from := position - (src as Node2D).position if src is Node2D and is_instance_valid(src) else Vector2.ZERO
	var heavy: bool = crit or (src is Player and src.heavy)   # 치명타 · 대검 3타 · 대검 R
	sprite.hit(from, heavy, src == null or str(world.get("dmg_tag")) == "bleed")
	if heavy and src is Player and src.is_melee():   # 히트스탑: 때린 사람 그림도 잠깐 멈춤
		src.sprite.hitstop(0.09 if src.heavy else 0.06)
	if from != Vector2.ZERO and not proxy and not dummy and d > 0.0:
		_hit_push(from, crit)
	if src != null:   # 피격음 (피해를 준 쪽이 없는 독·불 틱은 소리 없이): 치명타 / 큰 몹·보스 / 재질별 보통
		Sfx.hit(key, crit, boss != "" or radius >= 40.0, position)
		if boss != "" and hp > 0.0:
			Sfx.play("boss_%s_hurt" % key, position)   # 가끔만 (Sfx._gap)
	aggro = true
	var txt := ("%.1f" % d) if d < 10 else str(int(round(d)))
	if fixed:
		FX.text_at(world.fx_layer, position + Vector2(0, -sprite.top() - 6), txt, Color(1, 0.62, 0.3), 12)
	else:
		_dmg_num(txt + ("!" if crit else ""), Color(1, 0.85, 0.3) if crit else (Color(0.75, 0.6, 1) if magic else Color.WHITE), 17 if crit else 14, magic)
	if src and src.has_method("on_dealt"):
		src.on_dealt(d)
	if dummy:
		_hits.append([_now(), d])
		if hp < mhp * 0.2:
			hp = mhp
		return d
	if hp <= 0 and not proxy:
		_die(src)
	return d


## 멀티 방장: 다른 사람이 준 피해 (방어력 계산은 그 사람 컴퓨터에서 끝났어요)
func net_hit(d: float) -> void:
	if dead or rest != "":
		return
	hp -= d
	aggro = true
	sprite.hit(Vector2.ZERO, false)
	if hp <= 0:
		_die(null)


## 맞으면 움찔: 0.08초 걸음 멈춤 + 맞은 반대쪽으로 몇 픽셀 밀림. 공격 준비 동작은 안 끊어요 (계속 묶이지 않게)
## 보스·큰 몹(반지름 40 이상)은 흔들리기만 해요 (그림 흔들림은 enemy_sprite.gd 의 hurt)
var _flinch := 0.0
var _push := Vector2.ZERO
func _hit_push(dir: Vector2, crit: bool) -> void:
	if boss != "" or radius >= 40.0 or def.has("prop") or spawner:   # 소환 건물은 땅에 박혀 있어서 안 밀려요
		return
	_flinch = 0.08
	var k := clampf(18.0 / maxf(radius, 1.0), 0.5, 1.0) * (1.5 if crit else 1.0)
	_push = (_push + dir.normalized() * 6.0 * k).limit_length(14.0)


## 밀쳐내기 (속도, 점점 줄어요)
func knock(v: Vector2) -> void:
	if proxy:
		Net.estat(nid, {"kx": v.x, "ky": v.y})
		return
	if boss == "" and not dummy and not spawner:   # 소환 건물은 밀쳐내기에도 안 밀려요
		_knock = v


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## 짚인형: 최근 5초 동안 받은 초당 피해 (5초 넘게 안 맞으면 0)
func dps() -> float:
	var t := _now()
	_hits = _hits.filter(func(h): return t - h[0] < 5.0)
	if _hits.is_empty():
		return 0.0
	var s := 0.0
	for h in _hits:
		s += h[1]
	return s / clampf(t - float(_hits[0][0]), 1.0, 5.0)


func _die(src: Node) -> void:
	if "undying" in elite and not proxy:   # 불사의: 체력 1로 5초 버티고 죽어요
		if not _undy:
			_undy = true
			_undy_t = 5.0
			hp = 1.0
			FX.text_at(world.fx_layer, position + Vector2(0, -sprite.top() - 14), "불사", Color(0.85, 0.85, 0.85), 15)
			return
		if _undy_t > 0:
			hp = 1.0
			return
	if def.has("revive") and not _rev and not proxy:   # 붕대 미라: 한 번은 체력 50%로 다시 일어나요
		_rev = true
		hp = mhp * 0.5
		stun = 1.6
		FX.text_at(world.fx_layer, position + Vector2(0, -sprite.top() - 14), "다시 일어남", Color(0.85, 0.78, 0.63), 13)
		FX.burst(world.fx_layer, position, Color(0.85, 0.78, 0.63), 14, 120)
		return
	dead = true
	if _bai != null and _bai.evo != null:
		_bai.evo.cleanup()
	cry_death()
	if not proxy and boss == "" and elite.is_empty() and not minion and not spawner and not def.has("prop") and xp > 0:
		world.corpses.append({"k": key, "pos": position, "t": Time.get_ticks_msec() / 1000.0})   # 부활의 사제가 되살릴 수 있어요
		if world.corpses.size() > 30:
			world.corpses.pop_front()
	if def.has("deathcold") and not proxy:   # 얼음 시체: 죽을 때 주변에 추위
		FX.ring(world.fx_layer, position, 120.0, Color(0.75, 0.91, 1), 0.6)
		FX.burst(world.fx_layer, position, Color(0.75, 0.91, 1), 22, 200)
		for t in _foes():
			if t.position.distance_to(position) < 120.0 + 14.0:
				world.status_on(t, "cold", float(def.deathcold))
	if key == "iprison" and jail_t > 0 and is_instance_valid(jail_who):
		FX.text_at(world.fx_layer, jail_who.position + Vector2(0, -44), "탈출!", Color(0.75, 0.91, 1), 15)
	if not elite.is_empty() and not proxy:
		_elite_death()
	Net.mute += 1   # 죽는 그림은 각자 그려요
	FX.burst(world.fx_layer, position, sprite.col.lightened(0.2), 18, 190)
	Net.mute -= 1
	sprite.fall(get_parent())
	if Net.online and Net.is_host and nid >= 0:
		Net.edie(world, nid)
	world.on_enemy_dead(self)
	queue_free()


var _line_t := 0.0           # 곧장 갈 수 있는지 다시 볼 때까지 (0.1초마다)
var _snag_t := 0.0          # 모서리에 걸렸는지 재는 시간
var _snag_p := Vector2.INF
var _free_t := 0.0
var _free_v := Vector2.ZERO
var _line_ok := false
var air: Height.Air = null   # 뛰어내리는 중·절벽을 기어오르는 중 (scripts/height.gd)
var hang := 0.0            # 벽에 매달려 있는 높이 (0 = 땅). 가까이 가면 벽을 타고 내려와요 (terrain.gd 가 정해요)
var _hang_go := false
const CLIMB := ["cspider", "spitter", "huntsp", "silksp", "quillsp", "fangsp", "boltsp", "venomsp", "shellsp", "babysp", "leadsp", "bombsp"]   # 절벽을 기어오르는 거미
const HANG_R := 280.0
func _hang_tick(dt: float) -> void:
	velocity = Vector2.ZERO
	sprite.face = PI / 2
	if not _hang_go:
		sprite.lift = hang
		sprite.moving = false
		if aggro or (proxy and _net_to != Vector2.ZERO and _net_to.distance_to(position) > 30.0):
			_hang_go = true
		for t in _foes():
			if t.position.distance_to(position) < HANG_R and not (t.has_method("cloaked") and t.cloaked()):
				_hang_go = true
		return
	sprite.moving = true
	sprite.lift = maxf(0.0, sprite.lift - dt * 150.0)
	if sprite.lift <= 0.0:
		hang = 0.0
		aggro = true
		FX.burst(world.fx_layer, position + Vector2(0, 6), Color(0.62, 0.58, 0.53), 10, 90)


var _safe := Vector2.INF   # 벽 속 막기: 마지막으로 바닥이었던 자리 (Dungeon.keep_out)
var _off_t := 0.0          # 끼임 풀기: 바닥 밖(벽 가장자리)에 머문 시간


func _physics_process(dt: float) -> void:
	if dead:
		return
	if air != null:
		velocity = Vector2.ZERO
		air = air.tick(self, dt)
		return
	if hang > 0.0:
		_hang_tick(dt)
		return
	if not proxy and world and world.dungeon and spd > 0:
		_safe = world.dungeon.keep_out(self, _safe)
		# 끼임 풀기: 벽 가장자리(바닥 밖)에 1초 넘게 있으면 가장 가까운 바닥으로 옮겨요
		if world.dungeon.walkable(position):
			_off_t = 0.0
		else:
			_off_t += dt
			if _off_t > 1.0:
				_off_t = 0.0
				var q: Vector2 = world.dungeon.near_walkable(position)
				if q != Vector2.INF:
					position = q
					_safe = q
					reset_physics_interpolation()
	ar_down_t = maxf(0.0, ar_down_t - dt)
	if bleed_t > 0:
		bleed_t -= dt
		_bleed_acc += dt
		if _bleed_acc >= 0.5:
			_bleed_acc = 0.0
			world.dmg_tag = "bleed"
			take_hit(bleed_d * 0.5, true, world.player, false)
			world.dmg_tag = ""
			if dead:
				return
	if dummy:
		return
	if proxy:
		_proxy_tick(dt)
		return
	if rest != "":
		_rest_still()
		return
	if key == "iprison":
		_jail_tick(dt)
		return
	if def.has("prop"):   # 움직이지 않는 물건 (알·핵·분신): 알은 8초 뒤 부화
		if def.has("egg"):
			_hatch -= dt
			if _hatch <= 0:
				var c: Enemy = world.spawn_enemy(str(def.egg), position)
				if c:
					c.aggro = true
					FX.burst(world.fx_layer, position, Color(0.71, 1, 0.42), 16, 160)
				xp = 0.0
				gold = 0.0
				_die(null)
		return
	taunt_t = maxf(0.0, taunt_t - dt)
	_flinch = maxf(0.0, _flinch - dt)
	if _push.length_squared() > 0.25:   # 맞아서 밀림 (조금씩 나눠서, 벽 앞에서 멈춰요)
		var st := _push * minf(1.0, dt * 20.0)
		_push -= st
		if move_and_collide(st) != null:
			_push = Vector2.ZERO
	var p := _target(dt)
	if p == null:   # 노릴 사람이 없어요 (모두 쓰러짐)
		velocity = Vector2.ZERO
		sprite.moving = false
		return
	if _special(dt, p):
		return
	stun = maxf(0.0, stun - dt)
	slow = maxf(0.0, slow - dt)
	_slow2_tick(dt)
	vuln_t = maxf(0.0, vuln_t - dt)
	cmark_t = maxf(0.0, cmark_t - dt)
	mvuln_t = maxf(0.0, mvuln_t - dt)
	marked = maxf(0.0, marked - dt)
	dis_t = maxf(0.0, dis_t - dt)
	if dis_t <= 0:
		dis = 0
	if _knock.length() > 5:
		velocity = _knock
		move_and_slide()
		_knock *= 0.82
		if get_slide_collision_count() > 0:   # 벽에 부딪히면 더 안 밀려요 (단 끝이면 아래로 떨어져요)
			if boss == "":
				Height.step(self, world.dungeon, _knock.normalized())
			_knock = Vector2.ZERO
		return
	if p.has_method("cloaked") and p.cloaked():
		velocity = Vector2.ZERO
		sprite.moving = false
		return
	_acd -= dt
	var to_p := p.position - position
	var dist := to_p.length()
	calm_t -= dt
	if not aggro and calm_t <= 0.0 and dist < 360 and Height.sight(world.dungeon, position, p.position):
		aggro = true
	if spawner:
		_spawner_tick(dt, dist)
		return
	if boss != "":
		_boss_cc(dt)
	if aggro and (def.has("heal") or def.has("shield")):
		_support_tick(dt)
	if not aggro or stun > 0:
		velocity = Vector2.ZERO
		sprite.moving = false
		return
	if boss != "":   # 보스 패턴 (경고 장판·돌진·소환 등)
		if _bai == null:
			_bai = BossAI.new(self)
		if _bai.tick(dt, p):
			return
	# 투창병·얼음 망령: 예전엔 가까이 오면 뒷걸음질(웹판 kite)했는데, 이제 도망가지 않고 그 자리에서 맞서 싸워요
	if false and def.has("kite") and dist < 190 and _wind <= 0:
		face = to_p.angle()
		sprite.face = face
		velocity = -to_p.normalized() * spd * slow_mul()
		move_and_slide()
		sprite.moving = true
		return
	var reach := rng + radius + 14
	if _wind > 0:
		_wind -= dt
		velocity = Vector2.ZERO
		if _wind <= 0:
			_strike(p)
		return
	face = to_p.angle()
	sprite.face = face
	sprite.attacking = false
	var ranged := rng > 100
	if dist <= reach and (Height.sight(world.dungeon, position, p.position) if ranged else Height.reach(world.dungeon, position, p.position)):
		velocity = Vector2.ZERO
		sprite.moving = false
		if _acd <= 0:
			_wind = 0.32 if not ranged else 0.22
			_acd = 1.0 / maxf(0.2, atk_spd)
			sprite.attacking = true
		return
	# 쫓아가기: 바로 보이면 직선, 막혔으면 길찾기
	var dir := to_p.normalized()
	var goal := p.position
	_line_t -= dt
	if _line_t <= 0.0:
		_line_t = 0.1
		_line_ok = world.dungeon.walk_clear(position, p.position, radius * 0.8)   # 몸통이 지나갈 수 있을 때만 곧장
	if not _line_ok:
		_repath -= dt
		if _repath <= 0 or _path.is_empty():
			_path = world.dungeon.path(position, p.position, key in CLIMB, radius * 0.8)
			_repath = 0.5
		while _path.size() > 0:
			var far := position.distance_to(_path[0])
			if far >= 20.0 or (far > 6.0 and _path.size() > 1 and not world.dungeon._clear_wide(position, _path[1], 14.0)):   # 모서리를 돌기 전에는 길목을 건너뛰지 않아요
				break
			_path.remove_at(0)
		if _path.size() > 0:
			dir = (_path[0] - position).normalized()
			goal = _path[0]
	var s := spd * slow_mul()
	if _flinch <= 0.0 and s > 40.0:   # 모서리에 몸이 걸려 0.6초 동안 제자리면 잠깐 가장 트인 쪽으로 비켜서요
		_snag_t += dt
		if _snag_t >= 0.6:
			if position.distance_to(_snag_p) < 8.0:
				_free_t = 0.4
				_free_v = world.dungeon.open_way(position, dir)
			_snag_t = 0.0
			_snag_p = position
	if _free_t > 0.0:
		_free_t -= dt
		dir = _free_v
		_repath = 0.0
	if _flinch > 0.0:   # 맞아서 움찔하는 동안 걸음 멈춤
		s = 0.0
	elif Height.step(self, world.dungeon, dir, goal, key in CLIMB):
		return
	_pace_t -= dt
	if _pace_t <= 0.0:   # 계단·비탈에서는 몬스터도 걸음이 달라져요
		_pace_t = 0.1
		_pace = Height.pace(world.dungeon, position, dir)
	velocity = dir * s * _pace
	move_and_slide()
	sprite.moving = true


## 방에서 기다리는 동안: 제자리에 서 있고, 밖에서 건 밀치기·기절·출혈 등은 남지 않아요
func _rest_still() -> void:
	velocity = Vector2.ZERO
	_knock = Vector2.ZERO
	_push = Vector2.ZERO
	_wind = 0.0
	bleed_t = 0.0
	taunt_t = 0.0
	for k in ["stun", "slow", "slow2", "slow2_k", "vuln_t", "cmark_t", "mvuln_t", "marked", "ar_down_t"]:
		set(k, 0.0)
	sprite.moving = false
	sprite.attacking = false


## 방 안에 싸울 사람이 없어졌어요: 제자리로 돌아가 다시 기다려요 (체력은 그대로). 연막·하늘·돌진 중이면 끝난 뒤에
func go_rest(k: String, at: Vector2) -> bool:
	if _bai != null and (_bai.hid > 0 or _bai.dash_t > 0 or _bai.whirl > 0 or _bai.busy > 0 or (_bai.evo != null and _bai.evo.fly > 0)):
		return false
	rest = k
	aggro = false
	_tgt = null
	position = at
	reset_physics_interpolation()
	_rest_still()
	return true


## 멀티 그림자: 방장이 보낸 위치로 부드럽게, 새로 건 상태는 방장에게 보내요
func _proxy_tick(dt: float) -> void:
	var st := {}
	for k in NET_ST:
		var v: float = get(k)
		if v > float(_prev.get(k, 0.0)) + 0.05:
			st[k] = v
	if st.has("slow2"): st["slow2_k"] = slow2_k
	if st.has("vuln_t"): st["vuln"] = vuln
	if st.has("mvuln_t"): st["mvuln"] = mvuln
	if st.has("ar_down_t"): st["ar_down"] = ar_down
	if not st.is_empty():
		Net.estat(nid, st)
	stun = maxf(0.0, stun - dt)
	slow = maxf(0.0, slow - dt)
	_slow2_tick(dt)
	vuln_t = maxf(0.0, vuln_t - dt)
	cmark_t = maxf(0.0, cmark_t - dt)
	mvuln_t = maxf(0.0, mvuln_t - dt)
	marked = maxf(0.0, marked - dt)
	dis_t = maxf(0.0, dis_t - dt)
	if dis_t <= 0:
		dis = 0
	for k in NET_ST:
		_prev[k] = get(k)
	if _nl != null and not _nl.empty():
		var rt := Net.render_t(Net.host_pid)
		var to := _nl.sample(rt) if rt >= 0 else _net_to
		position = to if position.distance_to(to) > NetLerp.TELEPORT else position.lerp(to, minf(1.0, dt * 25.0))
	elif _net_to != Vector2.ZERO:
		position = position.lerp(_net_to, minf(1.0, dt * 12.0))


## 멀티: 방장이 바뀌어서 이제 내 컴퓨터가 이 몬스터를 움직여요 (그림자 → 진짜)
func take_over() -> void:
	_wake_net()
	proxy = false
	if world.dungeon.walkable(position):
		_safe = position
	else:
		var q: Vector2 = world.dungeon.near_walkable(position)
		_safe = q if q != Vector2.INF else position
	if key in ["iprison", "elqc", "fcrys"]:   # 보스 기술로 생긴 것(얼음 감옥·분신·핵)은 기술과 함께 끝나요
		jail_t = 0.0
		xp = 0.0
		gold = 0.0
		_die(null)
		return
	if boss != "" and hp < mhp:   # 이미 싸우던 보스: 한 번만 하는 기술(부하 부르기·각성)을 또 하지 않게
		_bai = BossAI.new(self)
		_bai._sum = hp < mhp * 0.5
		if _bai.evo != null:
			_bai.evo._said = true
			_bai.evo.awk = hp < mhp * 0.5
			_bai.evo.awk2 = hp < mhp * 0.2
	if hp <= 0.0:   # 옛 방장이 "죽었다"고 알려 주기 전에 나갔어요
		_die(null)


## 멀티: 방장이 아니게 됐어요 (진짜 → 그림자)
func to_proxy() -> void:
	_wake_net()
	proxy = true
	velocity = Vector2.ZERO
	_wind = 0.0
	_knock = Vector2.ZERO
	_push = Vector2.ZERO
	for k in NET_ST:
		_prev[k] = get(k)
	if _bai != null:
		if _bai.evo != null:
			_bai.evo._q.clear()
			for n in [_bai.evo._fx, _bai.evo._aura]:
				if is_instance_valid(n):
					n.queue_free()
		_bai = null


func _wake_net() -> void:
	_nl = null
	_net_to = Vector2.ZERO
	_prev = {}
	asleep = false
	visible = true
	sprite.lift = hang
	sprite.attacking = false
	sprite.set_process(true)
	set_physics_process(true)
	reset_physics_interpolation()


## 멀티 방장: 다른 사람이 건 상태 (큰 값만 받아요)
func net_status(st: Dictionary, who: Node2D) -> void:
	for k in st:
		match k:
			"kx", "ky":
				pass
			"taunt":
				if who:
					taunt_by(who, float(st[k]))
			_:
				set(k, maxf(float(get(k)), float(st[k])))
	if st.has("kx"):
		knock(Vector2(st.kx, st.ky))
	aggro = true


## 도발: t초 동안 who 만 노려요
func taunt_by(who: Node2D, t: float) -> void:
	if proxy:
		Net.estat(nid, {"taunt": t})
		return
	taunt_src = who
	taunt_t = maxf(taunt_t, t)
	aggro = true


## 누구를 노릴지: 도발 > 가까운 탱커 용병(260 안) > 플레이어와 용병 중 가까운 쪽 (용병은 40 손해)
func _target(dt: float) -> Node2D:
	var pl: Node2D = world.player
	if taunt_t > 0 and is_instance_valid(taunt_src) and not taunt_src.dead:
		return taunt_src
	if _tgt_t - dt > 0 and is_instance_valid(_tgt) and not _tgt.dead:   # 고른 지 얼마 안 됐으면 목록을 모으지 않아요
		_tgt_t -= dt
		return _tgt
	var ms: Array = []
	var mm = world.get("mercs")
	if mm != null:
		ms.append_array(mm)
	var others: Array = world.others.values() if world.get("others") != null else []
	var pets: Array = world.pet_targets() if world.has_method("pet_targets") else []
	if ms.is_empty() and others.is_empty() and pets.is_empty():
		return null if pl.dead else pl
	_tgt_t -= dt
	if _tgt_t > 0 and is_instance_valid(_tgt) and not _tgt.dead:
		return _tgt
	_tgt_t = 0.5
	var best: Node2D = null if pl.dead else pl
	var bd := 1e9 if pl.dead else position.distance_to(pl.position)
	for o in others:   # 멀티: 다른 사람도 똑같이 노려요
		if is_instance_valid(o) and o.visible and not o.dead and position.distance_to(o.position) < bd:
			bd = position.distance_to(o.position)
			best = o
	for m in ms:
		if m.dead:
			continue
		var d: float = position.distance_to(m.position)
		if m.taunt and d < 260:
			d -= 1000.0
		else:
			d += 40.0
		if d < bd:
			bd = d
			best = m
	for s in pets:   # 소환수 (해골 궁수·지옥불 정령): 용병처럼 40 손해를 두고 가까우면 노려요
		var d: float = position.distance_to(s.position) + 40.0
		if d < bd:
			bd = d
			best = s
	_tgt = best
	return best


func _strike(p: Node2D) -> void:
	sprite.attacking = false
	if p.dead or def.has("noatk"):   # 치유 몹: 공격하지 않아요
		return
	var ranged := rng > 100
	if ranged and def.has("beam"):   # 태양 사제: 경고 띠 뒤 광선
		var z := EZone.new()
		z.pat = false   # 평타
		z.world = world
		z.src = self
		z.kind = "line"
		z.position = position
		z.a = (p.position - position).angle()
		z.len = rng + 90.0
		z.w = 36.0
		z.delay = 0.75
		z.dmg = dmg * 1.2
		z.col = Color.html("#ffd86b")
		world.fx_layer.add_child(z)
	elif ranged and def.has("lava"):   # 용암 술사: 선 자리에 경고 뒤 불 장판 (3초)
		var z := EZone.new()
		z.pat = false   # 평타
		z.world = world
		z.src = self
		z.position = p.position
		z.r = 60.0
		z.delay = 0.7
		z.dmg = dmg
		z.dur = 3.0
		z.tick = 0.5
		z.tick_mul = 0.35
		z.col = Color.html("#ff7a2a")
		world.fx_layer.add_child(z)
	elif ranged:
		var sh: Dictionary = def.get("shot", {})
		var ns := int(sh.get("n", 1))   # 산개 원거리: 부채꼴로 여러 발
		for si in ns:
			var off := float(si) - (ns - 1) / 2.0
			if absf(off) > 0.01:
				_shot((p.position - position).normalized().rotated(deg_to_rad(float(sh.get("fan", 15))) * off), sh)
		var pr := Projectile.new()
		pr.world = world
		pr.from_player = false
		pr.position = position
		pr.vel = (p.position - position).normalized() * float(sh.get("spd", 330))
		pr.debuff = str(sh.get("debuff", ""))
		pr.debuff_v = float(sh.get("dv", 0.0)) * (dmg if str(sh.get("debuff", "")) in ["poison", "burn"] else 1.0)
		pr.dmg = dmg
		pr.magic = key in ["gsham", "priest", "cultist", "sunpr", "fshaman"]
		pr.max_dist = rng + 80
		pr.col = Color.html(str(sh.col)) if sh.has("col") else sprite.col2
		pr.radius = 6
		pr.shooter = self
		pr.slow_t = 1.5 if float(sh.get("slow", 0)) > 0 else 0.0   # 독침 거미·얼음 망령: 맞으면 둔화
		pr.burn = sh.has("burn")                                   # 불꽃 술사: 떨어진 자리에 불길
		world.proj_layer.add_child(pr)
	elif position.distance_to(p.position) <= rng + radius + 22 and Height.reach(world.dungeon, position, p.position):
		p.take_hit(dmg, false, self)
		if def.has("stealth"):   # 그림자 암살자: 친 뒤 숨어요
			hide_t = float(def.stealth)
			FX.burst(world.fx_layer, position, Color(0.2, 0.15, 0.25), 10, 90)
		if def.has("poison"):   # 독침 전갈: 3초 동안 독 (다른 사람 그림자면 그 사람에게)
			world.status_on(p, "poison", dmg * 0.12)

## 공격 대상으로 고를 수 없는지: 은신 중이거나, 대장이 살아 있는 무적 부하 (부하는 우리를 때리지만 우리는 안 때려요)
func untargetable() -> bool:
	return hide_t > 0 or hang > 0.0 or guarded() or (_bai != null and _bai.evo != null and _bai.evo.untargetable())


## 대장이 살아 있는 무적 부하와 방에서 기다리는 보스: 우리 투사체·스킬이 그냥 지나가요 (대장 앞을 막지 못해요)
func guarded() -> bool:
	return rest != "" or minion and is_instance_valid(leader) and not leader.dead


## 이 몬스터가 해칠 수 있는 쪽: 플레이어 · 용병 · 다른 사람 그림자
## 재우기·깨우기: 자는 동안은 안 보이고, 생각·움직임도 멈춰요 (멀티 그림자 몹은 안 보이게만)
func set_asleep(v: bool) -> void:
	if asleep == v:
		return
	asleep = v
	visible = not v
	sprite.set_process(not v)
	if not proxy:
		set_physics_process(not v)
		if not v:
			velocity = Vector2.ZERO
			reset_physics_interpolation()


func _foes() -> Array:
	var ts: Array = [world.player]
	var ms = world.get("mercs")
	if ms != null:
		ts.append_array(ms)
	var os = world.get("others")
	if os != null:
		ts.append_array(os.values())
	return ts.filter(func(t): return t != null and is_instance_valid(t) and not t.dead)


## 막 전용 몹의 특수 동작. true 를 돌려주면 이번 프레임은 여기서 끝나요
func _special(dt: float, p: Node2D) -> bool:
	if hide_t > 0:   # 은신: 거의 안 보여요
		hide_t -= dt
		sprite.modulate.a = 0.12 if hide_t > 0 else 1.0
	if _rallied:   # 고무하는 동료 곁을 벗어나면 원래대로
		_rally_t -= dt
		if _rally_t <= 0:
			_rallied = false
			dmg /= 1.2
			spd /= 1.2
			atk_spd /= 1.2
	if not elite.is_empty():
		if _elite_tick(dt, p):
			return true
	if minion:   # 무적 부하: 대장이 죽으면 사라지고, 대장 곁을 지켜요
		if not is_instance_valid(leader) or leader.dead:
			FX.burst(world.fx_layer, position, Color(0.6, 0.55, 0.5), 10, 100)
			xp = 0.0
			gold = 0.0
			_die(null)
			return true
		if position.distance_to(leader.position) > 170.0:
			var to_l := leader.position - position
			face = to_l.angle()
			sprite.face = face
			velocity = to_l.normalized() * spd
			move_and_slide()
			sprite.moving = true
			return true
	if not _packed and (def.has("pack") or def.has("minions")):   # 새끼 거미 무리 · 대장의 부하
		_packed = true
		var pk: Array = def.get("pack", [0, 0])
		var n: int = int(def.minions) if def.has("minions") else randi_range(int(pk[0]), int(pk[1])) - 1
		if pack_left >= 0:
			n = pack_left
		for i in n:
			var c: Enemy = world.spawn_enemy(str(def.get("minion_k", key)), position + Vector2.from_angle(i * TAU / maxf(1, n)) * (radius + 26.0))
			if c == null:
				continue
			c._packed = true
			c.set_meta("pn", nid)   # 멀티: 어느 몬스터가 불렀는지
			if has_meta("si"):
				c.set_meta("pk", get_meta("si"))   # 어느 무리인지 (이어하기에서 남은 수를 세요)
			c.aggro = aggro
			c.calm_t = calm_t
			if def.has("minions"):
				c.leader = self
				c.minion = true
				c.xp = 0.0
				c.gold = 0.0
	if stun > 0:
		return false
	if def.has("bomb"):   # 폭탄 거미: 붙으면 0.5초 깜빡인 뒤 터져요
		if _fuse < 0 and aggro and position.distance_to(p.position) <= rng + radius + 18:
			_fuse = float(def.bomb.t)
		if _fuse >= 0:
			_fuse -= dt
			velocity = Vector2.ZERO
			sprite.moving = false
			sprite.blink = fmod(_fuse, 0.16) < 0.08
			if _fuse <= 0:
				var br := float(def.bomb.r)
				FX.burst(world.fx_layer, position, Color(1, 0.6, 0.25), 30, 260)
				FX.ring(world.fx_layer, position, br, Color(1, 0.75, 0.4), 0.4)
				world.shake(5.0)
				for t in _foes():
					if t.position.distance_to(position) < br + 14.0 and Height.area_hits(world.dungeon, position, t.position):
						Player.pat_hit = true   # 자폭
						t.take_hit(dmg, true, self)
						Player.pat_hit = false
				_die(null)   # 터져도 경험치·골드는 들어와요
			return true
	if not aggro:
		return false
	if def.has("aura"):   # 불꽃 망령: 주변 도트 피해 · 서리 망령: 주변 둔화 (0.5초마다)
		_aura_t -= dt
		if _aura_t <= 0:
			_aura_t = 0.5
			var au: Dictionary = def.aura
			for t in _foes():
				if t.position.distance_to(position) > float(au.r) + 14.0 or not Height.area_hits(world.dungeon, position, t.position):
					continue
				if str(au.k) == "burn":
					t.take_hit(dmg * float(au.v) * 0.5, true, self)
				else:
					world.status_on(t, "chill", 0.6)
	if def.has("raise") or def.has("pain"):
		_sp_t -= dt
		if _sp_t <= 0:
			_sp_t = 8.0 if (_raise() if def.has("raise") else _pain(p)) else 1.0
	return false


## 부활의 사제: 근처(300)에서 20초 안에 죽은 동료 하나를 체력 50%로 되살려요
func _raise() -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	for i in range(world.corpses.size() - 1, -1, -1):
		var c: Dictionary = world.corpses[i]
		if now - float(c.t) > 20.0 or c.pos.distance_to(position) > 300.0 or not DB.enemies.has(str(c.k)) or DB.enemies[str(c.k)].has("raise"):
			continue
		world.corpses.remove_at(i)
		var e: Enemy = world.spawn_enemy(str(c.k), c.pos)
		if e == null:
			return false
		e.hp = e.mhp * 0.5
		e.aggro = true
		e._rev = true
		e._packed = true
		e.xp = 0.0     # 되살아난 몹: 경험치·골드 없음
		e.gold = 0.0
		FX.burst(world.fx_layer, c.pos, Color(0.6, 1, 0.75), 18, 150)
		FX.text_at(world.fx_layer, c.pos + Vector2(0, -50), "부활", Color(0.6, 1, 0.75), 13)
		return true
	return false


## 고통의 사제: 가까운 동료 하나를 희생시켜, 노리는 쪽 자리에 경고 뒤 큰 공격 (공격력 ×3)
func _pain(p: Node2D) -> bool:
	var best: Enemy = null
	var bd := 300.0
	for o in world.enemies():
		if o == self or o.dead or o.boss != "" or o.spawner or o.dummy or o.def.has("prop") or o.def.has("pain") or o.minion:
			continue
		var d: float = o.position.distance_to(position)
		if d < bd:
			bd = d
			best = o
	if best == null:
		return false
	FX.burst(world.fx_layer, best.position, Color(0.75, 0.2, 0.3), 20, 180)
	FX.text_at(world.fx_layer, best.position + Vector2(0, -50), "희생", Color(0.9, 0.3, 0.35), 13)
	best.xp = 0.0
	best.gold = 0.0
	best._rev = true
	best.hp = 0.0
	best._die(null)
	var z := EZone.new()
	z.world = world
	z.src = self
	z.position = p.position
	z.r = 80.0
	z.delay = 0.9
	z.dmg = dmg * 3.0
	z.col = Color.html("#c23a4a")
	world.fx_layer.add_child(z)
	return true


## 산개 원거리의 옆 탄 (가운데 탄과 같은 설정, 방향만 달라요)
func _shot(dir: Vector2, sh: Dictionary) -> void:
	var pr := Projectile.new()
	pr.world = world
	pr.from_player = false
	pr.position = position
	pr.vel = dir * float(sh.get("spd", 330))
	pr.dmg = dmg
	pr.max_dist = rng + 80
	pr.col = Color.html(str(sh.col)) if sh.has("col") else sprite.col2
	pr.radius = 6
	pr.shooter = self
	pr.debuff = str(sh.get("debuff", ""))
	pr.debuff_v = float(sh.get("dv", 0.0)) * (dmg if str(sh.get("debuff", "")) in ["poison", "burn"] else 1.0)
	world.proj_layer.add_child(pr)


func _spawner_tick(dt: float, dist: float) -> void:
	sprite.moving = false
	_kids = _kids.filter(func(k): return is_instance_valid(k) and not k.dead)
	if not aggro or dist > 520:
		return
	_spawn_t -= dt
	if _spawn_t <= 0 and _kids.size() < 4:
		_spawn_t = 5.5
		var kid_k := "cspider"
		var pool: Array = world.act_def.get("pool", [])
		if pool.size() > 0:
			kid_k = str(pool[0][0])
		var e: Enemy = world.spawn_enemy(kid_k, position + Vector2(randf_range(-40, 40), radius + 24))
		if e:
			e.aggro = true
			e.from_nest = true
			e.xp *= 0.35
			e.gold *= 0.35
			if randf() < float(world.elite_cfg(false).kid):
				e.make_elite(1)
			_kids.append(e)


## 방어력 감소 (t초)
# ---------------------------------------------------------------- 엘리트 (웹판 makeElite)
## 접두어 na개. 체력 ×1.7~2.8(막), 공격력 ×1.3, 방어력 +5, 크기 ×1.25, 경험치·골드 증가.
## 강철의 접두어는 1막에서 나오지 않아요 (모든 에피소드·난이도)
## rng 를 주면 그걸로 골라요 (멀티: 모든 컴퓨터에서 같은 결과)
func make_elite(na: int, rng: RandomNumberGenerator = null) -> void:
	if not elite.is_empty() or boss != "" or spawner or dummy:
		return
	var pool: Array = DB.affix.keys()
	pool.sort()
	for i in range(pool.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i) if rng else randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	apply_elite(pool.slice(0, na))


## 정해진 접두어로 엘리트 만들기 (멀티: 방장이 보낸 목록)
func apply_elite(list: Array) -> void:
	if not elite.is_empty() or list.is_empty():
		return
	elite = list.duplicate()
	mhp = round(mhp * 2.0)   # 엘리트 체력: 모든 막에서 일반 몹의 2배
	hp = mhp
	dmg *= 1.3
	ar += 5.0
	radius = round(radius * 1.25)
	sprite.scale *= 1.25
	if Game.act == 0 and not spawner:
		xp *= DB.A1_MOB
	var en: float = world.elite_norm()
	xp *= 1.0 + 2.0 * en
	gold *= 1.0 + 3.0 * en
	_thorn = dmg / 1.3 * 0.5   # 가시 돋친: 일반 몹 공격력의 50% 고정 피해
	if "berserk" in elite:   # 빠른
		atk_spd *= 1.3
		spd *= 1.4
	if "iron" in elite:   # 단단한
		ar += 40.0
		spd *= 0.85
	if "sharp" in elite:   # 예리한
		dmg *= 1.4
	if "giant" in elite:   # 거대한
		mhp = round(mhp * 1.5)
		hp = mhp
		sprite.scale *= 1.15
	if "long" in elite:   # 멀리 닿는
		rng = rng * 1.5 if rng > 100 else rng + 40.0
	var ns: Array = elite.map(func(k): return str(DB.affix[k].n))
	display_name = " ".join(ns) + " " + display_name
	world.on_elite_made()


## 엘리트 색 (첫 접두어)
func elite_col() -> Color:
	return Color(str(DB.affix[elite[0]].col)) if not elite.is_empty() else Color.WHITE


## 엘리트가 때렸을 때 (플레이어·용병이 피해를 받은 뒤)
func elite_hit(p: Node, d: float) -> void:
	if dead or _chain:
		return
	if "vamp" in elite:   # 흡혈의: 최대 체력 4% 고정 회복
		var h := minf(mhp - hp, mhp * 0.04)
		if h > 0:
			hp += h
			FX.text_at(world.fx_layer, position + Vector2(0, -sprite.top() - 8), "+%s" % (("%.1f" % h) if h < 10 else str(int(h))), Color(1, 0.42, 0.6), 12)
	if "multi" in elite:   # 연타하는: 0.2초 뒤 60% 한 번 더
		get_tree().create_timer(0.2, false).timeout.connect(func():
			if is_instance_valid(self) and not dead and is_instance_valid(p) and not p.dead:
				_chain = true
				p.take_hit(dmg * 0.6, false, self)
				_chain = false)
	if "shock" in elite:   # 충격의: 맞은 자리 주변(70)도 함께
		_chain = true
		FX.ring(world.fx_layer, p.position, 70, Color(1, 0.9, 0.35), 0.3)
		for t in _foes():
			if t != p and t.position.distance_to(p.position) < 70.0 + 14.0 and Height.area_hits(world.dungeon, p.position, t.position):
				t.take_hit(dmg, false, self)
		_chain = false
	if "thief" in elite and randf() < 0.05 and (p is Player or p in world.mercs or p is Summon):   # 도둑질하는: 용병·소환수를 때려도 플레이어 골드를 뺏어요 (잡아도 안 돌아와요)
		var n := mini(randi_range(1, 10), int(world.player.gold))
		if n > 0:
			world.player.gold -= n
			FX.text_at(world.fx_layer, (p as Node2D).position + Vector2(0, -70), "-%dG 강탈" % n, Color(1, 0.84, 0.35), 13)
	if not (p is Player):
		return
	var pl: Player = p
	var top := pl.position + Vector2(0, -70)
	if "smash" in elite and randf() < 0.2:
		world.status_on(pl, "stun", 1.0)
		pl.chill(2.0)   # 5막 추위: 디버프가 걸리면 평타 5 + 2 = 7
		FX.text_at(world.fx_layer, top, "기절", Color(1, 0.8, 0.4), 13)
	if "blind" in elite and randf() < 0.1:
		world.status_on(pl, "blind", 2.0)
		pl.chill(2.0)
	if "drain" in elite:
		var v := minf(pl.mp, 5.0 + float(pl.stats.mp) * 0.03)
		if v > 0:
			pl.mp -= v
			FX.text_at(world.fx_layer, top + Vector2(0, 14), "-%d MP" % int(v), Color(0.42, 0.66, 1), 12)
	if "silence" in elite and randf() < 0.1:
		pl.buff["silence"] = maxf(float(pl.buff.get("silence", 0.0)), 2.0)
		FX.text_at(world.fx_layer, top, "침묵", Color(0.7, 0.7, 0.85), 13)
		pl.chill(2.0)
	if "confuse" in elite and randf() < 0.1:
		pl.buff["confuse"] = maxf(float(pl.buff.get("confuse", 0.0)), 3.0)
		FX.text_at(world.fx_layer, top, "혼란", Color(1, 0.6, 1), 13)
		pl.chill(2.0)
	if "knock" in elite and randf() < 0.25 and not pl.buff.has("inv"):   # 밀쳐내는: 뒤로 120 (벽 앞에서 멈춰요)
		var dir := (pl.position - position).normalized()
		var to := pl.position
		for i in 12:
			var q := pl.position + dir * 10.0 * (i + 1)
			if not world.dungeon.walkable(q):
				break
			to = q
		pl.position = to
		pl.path = PackedVector2Array()
		pl.chill(2.0)
		FX.burst(world.fx_layer, to, Color(0.82, 0.7, 0.56), 10, 120)


## 엘리트가 피해를 받을 때: 무적·막음·원거리/근거리 방어·가시. 줄어든 피해를 돌려줘요 (0 이면 막힘)
func _elite_guard(raw: float, src: Node) -> float:
	var top := position + Vector2(0, -sprite.top() - 8)
	if "invuln" in elite and is_instance_valid(_link) and not _link.dead:
		if randf() < 0.2:
			FX.text_at(world.fx_layer, top, "무적", Color(1, 1, 1), 12)
		return 0.0
	if "parry" in elite and randf() < 0.2:
		FX.text_at(world.fx_layer, top, "막음", Color(0.85, 0.85, 0.95), 13)
		return 0.0
	if src is Node2D and is_instance_valid(src):
		var far: bool = (src as Node2D).position.distance_to(position) > 120.0
		if ("rdef" in elite and far) or ("mdef" in elite and not far):
			raw *= 0.5
		if "thorn" in elite and str(world.get("dmg_tag")) == "" and _thorn_cd <= 0 and not src.dead:   # 기본 공격에만
			_thorn_cd = 0.15
			if src is Player:
				if not src.buff.has("inv"):
					src.lose_hp(_thorn)
					FX.text_at(world.fx_layer, src.position + Vector2(0, -50), ("%.1f" % _thorn) if _thorn < 10 else str(int(_thorn)), Color(0.7, 0.85, 0.45), 13)
			elif src.has_method("take_hit") and not (src is Enemy):
				src.take_hit(_thorn, true, self)
	return raw


## 엘리트 특성: 매 프레임. true 를 돌려주면 이번 프레임은 여기서 끝나요
func _elite_tick(dt: float, p: Node2D) -> bool:
	if _undy_t > 0:   # 불사의: 버티는 중
		_undy_t -= dt
		sprite.blink = fmod(_undy_t, 0.3) < 0.15
		if _undy_t <= 0:
			_undy_t = 0.0
			hp = 0.0
			_die(null)
			return true
	_thorn_cd -= dt
	if "immune" in elite:   # 면역의: 상태 이상 풀기
		stun = 0.0
		slow = 0.0
		slow2 = 0.0
		_knock = Vector2.ZERO
		taunt_t = 0.0
		bleed_t = 0.0
	if "regen" in elite and hp < mhp:
		hp = minf(mhp, hp + mhp * 0.03 * dt)
	# 무적의: 같은 방 안에서 가장 멀리 있는 동료와 줄로 이어져요 (그 동료를 잡아야 무적이 풀려요).
	# 한 번 고른 동료는 죽을 때까지 그대로. 무적의 동료끼리는 서로 못 지켜요. 방이 없는 곳에서는 600 안에서 가장 먼 동료
	if "invuln" in elite and _every("link", 0.3, dt, 0.0) and not (is_instance_valid(_link) and not _link.dead):
		_link = null
		var my_room: int = world.room_of(position)
		var bd := -1.0
		for o in world.enemies():
			if o == self or o.dead or o.dummy or o.spawner or o.minion or o.def.has("prop") or "invuln" in o.elite or o.boss != "":
				continue
			var d2: float = o.position.distance_to(position)
			if my_room >= 0:
				if world.room_of(o.position) != my_room:
					continue
			elif d2 > 600.0:
				continue
			if d2 > bd:
				bd = d2
				_link = o
	var dist := position.distance_to(p.position)
	if "stealth" in elite and aggro and dist > rng + radius + 60.0:   # 숨은: 사거리 밖에선 안 보여요
		hide_t = maxf(hide_t, 0.15)
	if not aggro:
		return false
	if "siren" in elite:
		if _siren & 1 == 0:
			_siren |= 1
			_call_help()
		elif _siren & 2 == 0 and hp < mhp * 0.3:
			_siren |= 2
			_call_help()
	if "spray" in elite and _every("spray", 3.0, dt, 1.5):   # 난사하는: 무작위 방향 6발 (공격력 50%)
		for i in 6:
			var pr := Projectile.new()
			pr.world = world
			pr.from_player = false
			pr.position = position
			pr.vel = Vector2.from_angle(randf() * TAU) * 300.0
			pr.dmg = dmg * 0.5
			pr.pat = true
			pr.max_dist = 420.0
			pr.col = elite_col()
			pr.radius = 6
			pr.shooter = self
			world.proj_layer.add_child(pr)
	if ("burn" in elite or "frost" in elite) and _every("aura", 0.5, dt, 0.0):   # 불타는·냉기의: 주변 90
		for t in _foes():
			if t.position.distance_to(position) > 90.0 + 14.0 or not Height.area_hits(world.dungeon, position, t.position):
				continue
			if "burn" in elite:
				t.take_hit(dmg / 1.3 * 0.25 * 0.5, true, self)
			else:
				world.status_on(t, "chill", 0.6)
	if "rally" in elite and _every("rally", 0.5, dt, 0.0):   # 고무하는: 주변 300 동료 +20%
		for o in world.enemies():
			if o != self and not o.dead and o.boss == "" and not o.dummy and o.position.distance_to(position) < 300.0:
				o.rally()
	if "shield" in elite and _every("shield", 8.0, dt, 0.0):
		esh = maxf(esh, mhp * 0.25)
		FX.ring(world.fx_layer, position, radius + 14, Color(0.75, 0.85, 1), 0.4)
	if "root" in elite and _every("root", 10.0, dt, 4.0):   # 속박하는: 0.6초 경고 뒤 주변 200 묶기
		var z := EZone.new()
		z.world = world
		z.src = self
		z.position = position
		z.r = 200.0
		z.delay = 0.6
		z.col = Color(0.55, 0.85, 0.55)
		var me := self
		z.on_fire = func(zz):
			if not is_instance_valid(me):   # 경고 사이에 죽어서 사라졌으면 묶지 않아요
				return
			for t in me._foes():
				if t.position.distance_to(zz.position) < 200.0 + 14.0:
					me.world.status_on(t, "root", 1.2)
					if t is Player:
						t.chill(7.0)   # 5막 추위: 엘리트 특수 공격
		world.fx_layer.add_child(z)
	if "trap" in elite and _every("trap", 8.0, dt, 3.0):
		_trap(p)
	if "warp" in elite:   # 순간이동하는: 처음 보자마자, 그 뒤 8초마다
		if _warp_to != Vector2.INF:
			_warp_t -= dt
			if _warp_t <= 0:
				FX.burst(world.fx_layer, position, Color(0.75, 0.45, 1), 14, 140)
				position = _warp_to
				_warp_to = Vector2.INF
				FX.burst(world.fx_layer, position, Color(0.75, 0.45, 1), 18, 160)
		elif _every("warp", 8.0, dt, 0.0) and dist > 120.0:
			var dest := p.position - (p.position - position).normalized() * (radius + 30.0)
			if world.dungeon.walkable(dest):
				_warp_to = dest
				_warp_t = 0.5
				FX.ring(world.fx_layer, dest, radius + 10, Color(0.75, 0.45, 1), 0.5)
	return false


## 타이머: t 초마다 true (처음은 first 초 뒤)
func _every(k: String, t: float, dt: float, first: float) -> bool:
	var v: float = float(_et.get(k, first)) - dt
	if v <= 0:
		_et[k] = t
		return true
	_et[k] = v
	return false


## 고무하는 엘리트 곁: 공격력·공격 속도·이동 속도 +20% (곁을 떠나면 원래대로)
func rally() -> void:
	_rally_t = 0.7
	if not _rallied:
		_rallied = true
		dmg *= 1.2
		spd *= 1.2
		atk_spd *= 1.2


## 울부짖는: 다른 방(300~1400)의 가까운 몹 3마리를 불러요
func _call_help() -> void:
	var cs: Array = []
	for o in world.enemies():
		if o == self or o.dead or o.aggro or o.boss != "" or o.dummy or o.spawner or o.def.has("prop") or o.minion:
			continue
		var d: float = o.position.distance_to(position)
		if d > 300.0 and d < 1400.0:
			cs.append([d, o])
	cs.sort_custom(func(x, y): return x[0] < y[0])
	for i in mini(3, cs.size()):
		var o: Enemy = cs[i][1]
		o.aggro = true
		o.calm_t = 0.0
	FX.ring(world.fx_layer, position, 160, Color(1, 0.42, 0.54), 0.7)
	FX.text_at(world.fx_layer, position + Vector2(0, -sprite.top() - 14), "울부짖음! (%d마리)" % mini(3, cs.size()), Color(1, 0.42, 0.54), 14)


## 덫을 놓는: 노리는 쪽 근처에 막별 함정
func _trap(p: Node2D) -> void:
	var z := EZone.new()
	z.world = world
	z.src = self
	z.position = p.position + Vector2.from_angle(randf() * TAU) * randf_range(30.0, 110.0)
	z.r = 60.0
	z.delay = 0.9
	match Game.act:
		0:   # 거미줄: 4초 동안 밟으면 둔화
			z.dmg = 0.0
			z.slow = true
			z.dur = 4.0
			z.col = Color(0.9, 0.9, 0.85)
		1:   # 뼈 가시: 한 번 큰 피해
			z.dmg = dmg * 1.2
			z.col = Color(0.85, 0.8, 0.7)
		2:   # 불 장판: 3초
			z.dmg = dmg * 0.6
			z.dur = 3.0
			z.tick_mul = 0.35
			z.col = Color(1, 0.48, 0.16)
		3:   # 모래 늪: 4초 둔화
			z.dmg = 0.0
			z.slow = true
			z.dur = 4.0
			z.col = Color(0.85, 0.7, 0.4)
		_:   # 얼음 덫: 1초 기절
			z.dmg = dmg * 0.5
			z.stun_t = 1.0
			z.col = Color(0.62, 0.9, 1)
	world.fx_layer.add_child(z)


## 엘리트가 죽을 때: 분열하는 = 작은 분신 3마리, 폭발하는 = 1초 뒤 반경 120 폭발
func _elite_death() -> void:
	if "split" in elite:
		for j in 3:
			var c: Enemy = world.spawn_enemy(key, position + Vector2(randf_range(-30, 30), randf_range(-30, 30)))
			if c:
				c.mhp = round(c.mhp * 0.4)
				c.hp = c.mhp
				c.radius = maxf(10.0, round(c.radius * 0.75))
				c.sprite.scale *= 0.75
				c.aggro = true
				c.xp *= 0.3
				c.gold *= 0.3
	if "volatile" in elite:
		world.elite_blast(position, 120.0, dmg / 1.3 * 1.5)


## 세기가 정해진 둔화: k 만큼(0.2 = 20%) t초 동안 느리게 (겹치면 더 센 쪽)
func slow_by(k: float, t: float) -> void:
	slow2_k = maxf(slow2_k if slow2 > 0 else 0.0, k)
	slow2 = maxf(slow2, t)


## 둔화까지 넣은 걸음 배율: 일반 둔화(40%)와 세기가 정해진 둔화 중 센 쪽
func slow_mul() -> float:
	return 1.0 - maxf(0.4 if slow > 0 else 0.0, slow2_k if slow2 > 0 else 0.0)


func _slow2_tick(dt: float) -> void:
	slow2 = maxf(0.0, slow2 - dt)
	if slow2 <= 0.0:
		slow2_k = 0.0


func shred(v: float, t: float) -> void:
	ar_down = maxf(ar_down if ar_down_t > 0 else 0.0, v)
	ar_down_t = maxf(ar_down_t, t)


## 출혈·그을림: total 피해를 t초에 걸쳐 (겹치면 더 센 쪽)
func bleed(total: float, t: float) -> void:
	var per := total / t
	if bleed_t <= 0 or per >= bleed_d:
		bleed_d = per
	bleed_t = maxf(bleed_t, t)


## 얼음 감옥 (엘퀴네스): 가둔 사람을 붙잡아 두고, 4초가 지나면 터져서 큰 피해
func _jail_tick(dt: float) -> void:
	jail_t -= dt
	var v := jail_who
	if is_instance_valid(v) and v is Ghost:   # 다른 사람을 가뒀으면: 처음 한 번 그 사람에게 알려요 (그쪽에서 붙잡아요)
		if not has_meta("jail_sent"):
			set_meta("jail_sent", true)
			Net.wev("jail", [nid, jail_t], v.peer)
	elif is_instance_valid(v) and not v.dead:
		v.position = position
		v.velocity = Vector2.ZERO
		if v is Player:
			v.path = PackedVector2Array()
			if v.target == null:
				v.target = self
	if jail_t <= 0:
		if is_instance_valid(v) and not v.dead:
			v.take_hit(jail_d * 2.5, false, jail_src if is_instance_valid(jail_src) else null)
			world.status_on(v, "cold", 40.0)   # 얼음 감옥이 터지면 추위 +40
		FX.ring(world.fx_layer, position, 80, Color(0.88, 0.96, 1), 0.4)
		world.shake(8.0)
		_die(null)


## 사제: 4초마다 가까운(260) 다친 동료 치유 / 무녀: 5초마다 가까운(280) 동료에게 보호막 (체력 비율이 낮은 쪽부터)
func _support_tick(dt: float) -> void:
	var cfg: Dictionary = def.get("heal", def.get("shield", {}))
	if _sup_t < 0:
		_sup_t = float(cfg.every)
	_sup_t -= dt
	if _sup_t > 0:
		return
	_sup_t = float(cfg.every)
	var heal := def.has("heal")
	var best: Enemy = null
	for o in world.enemies():
		if o == self or o.dead or o.def.has("prop") or o.position.distance_to(position) > float(cfg.r):
			continue
		if heal and o.hp >= o.mhp:
			continue
		if not heal and o.esh > 0:
			continue
		if best == null or o.hp / o.mhp < best.hp / best.mhp:
			best = o
	if best == null:
		return
	var m: float = DB.mob_mul(Game.ep, Game.diff)["hp"]
	if heal:
		var h := minf(best.mhp - best.hp, float(cfg.amt) * m)
		best.hp += h
		sprite.pose("atk", 0.5)
		FX.text_at(world.fx_layer, best.position + Vector2(0, -best.sprite.top() - 8), "+%s" % (("%.1f" % h) if h < 10 else str(int(h))), Color(0.49, 1, 0.6), 12)
		FX.ring(world.fx_layer, best.position, best.radius + 10, Color(0.49, 1, 0.6), 0.5)
	else:
		best.esh = float(cfg.amt) * m
		FX.ring(world.fx_layer, best.position, best.radius + 12, Color(0.75, 0.85, 1), 0.5)


## 보스: 기절하면 준비 중이던 패턴이 끊기고, 5초 넘게 묶이면 광폭화 (10초 동안 군중제어 면역)
func _boss_cc(dt: float) -> void:
	if cc_imm > 0:
		cc_imm -= dt
		stun = 0.0
		slow = 0.0
		slow2 = 0.0
		return
	if stun > 0 or slow > 0 or slow2 > 0:
		_cc_acc += dt
		if _cc_acc >= 5.0:
			_cc_acc = 0.0
			cc_imm = 10.0
			stun = 0.0
			slow = 0.0
			slow2 = 0.0
			FX.text_at(world.fx_layer, position + Vector2(0, -sprite.top() - 30), "광폭화! (군중제어 면역)", Color(1, 0.35, 0.29), 20)
			FX.ring(world.fx_layer, position, radius + 60, Color(1, 0.35, 0.29), 0.6)
			world.shake(8.0)
			world.log_msg("%s이(가) 광폭화했습니다! 10초 동안 군중제어에 면역입니다" % display_name, Color(1, 0.54, 0.48))
			return
	else:
		_cc_acc = maxf(0.0, _cc_acc - dt * 0.5)
	if stun > 0 and not _stun_c:
		_stun_c = true
		_wind = 0.0
		if _bai != null and _bai.interrupt():
			FX.text_at(world.fx_layer, position + Vector2(0, -sprite.top() - 30), "패턴 차단!", Color(1, 0.88, 0.54), 18)
			FX.ring(world.fx_layer, position, radius + 30, Color(1, 0.88, 0.54), 0.4)
	elif stun <= 0:
		_stun_c = false
