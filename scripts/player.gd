class_name Player
extends CharacterBody2D
const Height = preload("res://scripts/height.gd")   # class_name 을 쓰면 PC판 뼈대가 바뀌어서 이렇게 불러요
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
const CastT := preload("res://scripts/cast_time.gd")
var _cw: Dictionary = {}   # 시전 준비 중인 스킬 {i, aim, t 남은 시간, cost}. 비어 있으면 준비 중이 아님
var _cq: Array = []        # 준비하는 동안 누른 다음 스킬 [번호, 겨눈 곳, 남은 시간]
var cd := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]   # Q W E R D F
var pots := [2, 1]                         # 체력 물약, 마나 물약
const POT_CD := 4.0
## 모닥불 쉬기: 스킬(Q W E R)·스펠·물약의 재사용 대기를 모두 없애고, 지뢰도 가득 채워요
func reset_cds() -> void:
	cd.fill(0.0)
	pot_cd.fill(0.0)
	if skills:
		skills.mine_ch = skills.mine_max()
		skills._mine_t = 0.0


var pot_cd := [0.0, 0.0]                   # 물약 재사용 대기 (체력, 마나 따로 4초)
var buff: Dictionary = {}                  # 이름 -> 남은 시간
var shield := 0.0
var sh_layers: Array = []   # 보호막 겹 (Game.shield_tick)
var nbr := ""
var bdef: Dictionary = {}          # 고른 빌드 (data/builds.json)
var cold := 0.0                    # 5막 추위 (0~100, 100이면 얼어붙어요)
## 5막 추위: 맞을 때 쌓이는 양을 정하려고, 패턴·특수 공격으로 때리는 쪽이 잠깐 켰다 꺼요
static var pat_hit := false
static var cold_force := 0.0   # 0보다 크면 이 값만큼 (출처가 사라진 엘리트 자폭 등)
var frz := 0.0                     # 얼어붙은 남은 시간 (그림)
var ice: IceBox = null
var _chit: Dictionary = {}         # 추위: 적마다 마지막으로 맞은 시각
var pois_t := 0.0                  # 독 (독침 전갈): 남은 시간·0.5초마다 피해
var pois_d := 0.0
var _pois_a := 0.0
var move_a := 0.0                  # 방향키로 마지막에 나아가던 방향 (구르기류 스킬)
var pas := ""                      # 빌드 패시브 id
var skills: Skills
var vigor_in := 0.0                # 다른 사람이 준 활력의 선율 공격 속도 (0 = 내 것)
var mf = null                      # 신화 아이템 고유 효과 (scripts/myth.gd)
var crit_n := 0                    # 잔상 회피: 확정 치명타 남은 평타 수
var gale_n := 0                    # 칼바람 쌓인 수
var gale_c := 0                    # 아직 안 쓴 칼바람: 기본 공격이 맞을 때마다 하나씩 써서 섬광 찌르기 대기 -0.5초
var charge_n := 0                  # 과충전: 스킬 쓴 수
var faith := 0                     # 신앙 스택
var res_n := 0                     # 공명 스택
var overflow_k := 0.0              # 오버플로우 공격력·주문력 증가 비율
var atk_n := 0                     # 평타 횟수 (도끼 투척·신성한 무게)
var _dash_hits := 0
var heavy := false         # 지금 때리는 것이 묵직한 한 방인가 (대검 3타·R): 몬스터가 더 하얗게 번쩍이고 멈춰요
var br_as_n := 0                 # 광란의 리듬 중첩
var axes: Array = []               # 떨어진 도끼 위치

var target: Enemy = null
var path := PackedVector2Array()
var amove := false             # 공격 이동 (A 클릭): 가다가 사거리 안에 적이 보이면 멈추고 쳐요
var atk_to: Enemy = null           # 지금 휘두르는/쏘는 기본 공격의 대상 (무빙샷이면 target 과 달라요)
var _atk_cd := 0.0
var _stab := 0.0           # 쌍검 1타: 첫 번째 검을 찌를 때까지 남은 시간 (_swing 이 이만큼 남았을 때)
var _swing := 0.0          # 평타 휘두르는 중 (근접: 맞는 순간까지)
var _dash: Dictionary = {}
var sprite: HeroSprite
var dealt := 0.0
var _calm := 0.0          # 마지막으로 맞은 뒤 지난 시간 (보호막 수련)

## 스펠 6가지 (웹판 SPL). 룬 창에서 D·F 칸에 2개를 골라요 (Meta.data.spl). 재사용 대기는 웹판의 약 2/3
const SPELL_DEF := {
	"heal": {"n": "회복", "d": "체력을 15 + 최대 체력의 10%만큼 회복", "cd": 120.0},
	"clar": {"n": "총명", "d": "10초 동안 마나 재생 +10/초, 스킬로 적을 맞히면 준 피해의 4%만큼 마나 흡수", "cd": 100.0},
	"barr": {"n": "방어막", "d": "6초 동안 최대 체력 40%만큼 보호막", "cd": 120.0},
	"dance": {"n": "검무", "d": "8초 동안 주는 피해 +20% (공격력·주문력)", "cd": 120.0},
	"ghost": {"n": "유체화", "d": "8초 동안 이동 속도 +60%", "cd": 160.0},
	"flash": {"n": "점멸", "d": "마우스 조작은 커서 쪽, 방향키 조작은 방향키 쪽으로 짧게 순간이동 (최대 230)", "cd": 150.0},
}
const SPELLS_ON := false   # 스펠(D·F)을 뺐어요. 다시 넣으려면 true
var SPELLS: Array = spell_list()


## 고른 스펠 2개 (없거나 잘못되면 회복·점멸로 채워요)
static func spell_list() -> Array:
	var ids: Array = []
	for x in Meta.data.get("spl", ["heal", "flash"]):
		if SPELL_DEF.has(str(x)) and not str(x) in ids and ids.size() < 2:
			ids.append(str(x))
	for x in ["heal", "flash"]:
		if ids.size() < 2 and not x in ids:
			ids.append(x)
	var out: Array = []
	for x in ids:
		var d: Dictionary = SPELL_DEF[x].duplicate()
		d["id"] = x
		out.append(d)
	return out


func setup(w: Node, h: String) -> void:
	world = w
	mf = preload("res://scripts/myth.gd").new(self)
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
	if is_melee():   # 근접 빌드: 사거리·기본 체력 보정 (용병은 그대로예요)
		def = def.duplicate()
		def.rng = float(def.rng) + MELEE_RNG
		def.hp = float(def.hp) + float(MELEE_HP.get(h, 0.0))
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
	sprite.setup(h, nbr)
	sprite.nbr = nbr
	if Game.mode == "abyss" and HeroSprite.ME.has(Game.weapon):   # 어비스 원정: 새 캐릭터
		sprite.setup_me(Game.in_town, Game.weapon)
	add_child(sprite)
	ice = IceBox.new()   # 얼어붙은 모습 (5막 추위)
	add_child(ice)
	calc()
	hp = stats.hp
	mp = stats.mp


## 레벨이 1 오를 때마다 늘어나는 공격 속도 (기본값에 대한 비율). 빌드에 따로 적혀 있으면 그 값 (핸드 캐논)
static func as_growth(h: String, build: String) -> float:
	for b in DB.builds.get(h, []):
		if str(b.id) == build and b.has("asL"):
			return float(b.asL)
	return float(DB.heroes[h].get("asL", 0.0))


func calc() -> void:
	var L := lv - 1
	var s := {
		"hp": float(def.hp) + float(def.hpL) * L, "mp": float(def.mp) + float(def.mpL) * L,
		"ad": float(def.ad) + float(def.adL) * L, "ap": float(def.ap) + float(def.apL) * L,
		"ar": float(def.ar) + float(def.arL) * L, "as": float(def["as"]),
		"rng": float(def.rng), "spd": float(def.spd),
		"cr": 0.0, "cdm": 0.0,
		"mr": 1.4 + L * 0.2, "rg": 0.15 + L * 0.035,
		"ls": 0.0, "th": 0.0, "thf": 0.0, "ha": 0.0, "cs": 0.0, "apm": 0.0, "mag": 0.0, "bd": 0.0, "pet": 0.0, "ally": 0.0, "ms": 0.0,
		"gm": 0.0, "khB": 0.0, "km": 0.0,
		"bas": 0.0, "skd": 0.0, "kh": 0.0, "healp": 0.0, "buffp": 0.0, "shp": 0.0, "xpm": 0.0,
	}
	if pas == "axes":   # 투척 도끼: 기본 공격이 도끼 던지기 (중거리)
		s.rng = AXE_RNG
	var asb := 0.0   # 공격 속도 보너스 (웹판 s.as)
	# 대장간 아이템 (웹판 calc: for id of P.inv)
	for id in Game.worn():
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
	var hpp := 0.0   # 최대 체력 % (축복·패시브·휘장 강화 모두 더해요)
	for b in Game.boons:
		match b:
			"atk": adp += 0.06
			"ap": app += 0.07
			"as": asb += 0.09
			"cs": s.cs += 0.09
			"cr": s.cr += 0.05
			"hp": hpp += 0.11
			"ar": s.ar += 11.0
			"ls": s.ls += 0.02
			"ha": s.ha += 0.07
			"ms": s.ms += 0.09
			"ms2":
				s.ms += 0.08
				s.bd += 0.04
			"gm": s.gm += 0.3
			"kh": s.khB += 1.0
			"km": s.km += 1.0
			"bd": s.bd += 0.08
			"mana": s.mr += 1.2   # 샘솟는 마나: 마나 재생 +1.2 (예전: 재생 2배 + 최대 마나 20%)
			"petd": s.pet += 0.2
	# 스킬 증강 (능력치 쪽) — 모두 더해요
	if Game.al("gl_p1") > 0:
		adp -= 0.2
		asb += 0.3
	if Game.al("gl_p2") > 0:
		asb -= 0.2
		adp += 0.3
	asb += Game.av("tr_as") / 100.0 + Game.av("gt_as") / 100.0
	s.rng += Game.av("sn_rng")
	if Game.al("nm_lore") > 0 and pas == "lore":
		app += (Game.av("nm_lore") - 20.0) / 100.0
	# 빌드 패시브 (능력치 쪽)
	var base_mp: float = float(def.mp) + float(def.mpL) * L
	match pas:
		"gale":
			asb += 0.2
			adp -= 0.1
		"rapid":
			s.cr += 0.15 * (1.0 + Game.sv("pas"))
			s.cdm += 0.075 * (1.0 + Game.sv("pas"))
		"range": s.cdm += 0.3 * (1.0 + Game.sv("pas"))
		"oath":
			hpp += 0.2
			s.ar += 20.0
		"lore":
			app += 0.2
	if buff.has("overflow"):
		adp += overflow_k
		app += overflow_k
	# 휘장 강화 (웹판 upR) — 모두 더해요
	adp += 0.01 * Meta.up_r("atk") + 0.03 * Meta.up_r("atk2")
	app += 0.01 * Meta.up_r("mag") + 0.03 * Meta.up_r("mag2")
	s.ad += 0.2 * Meta.up_r("wsmith") + Meta.up_r("wsmith2")
	s.ap += 0.2 * Meta.up_r("msmith") + Meta.up_r("msmith2")
	hpp += 0.05 * Meta.up_r("hp")
	s.ar += 2.0 * Meta.up_r("armor")
	s.bd += 0.05 * (Meta.up_r("hunt") + Meta.up_r("hunt2"))
	s.cs += 0.03 * (Meta.up_r("cast") + Meta.up_r("cast2"))
	s.ha += 0.02 * (Meta.up_r("haste") + Meta.up_r("haste2"))
	s.ms += 0.02 * (Meta.up_r("ms") + Meta.up_r("ms2"))
	# 장착한 일반 룬 (웹판 RUNES f) — % 효과는 모두 더해요
	for id in Meta.equipped():
		var v := Meta.rune_v(str(id))
		match str(id):
			"focus": s.bas += v
			"crit": s.cr += v
			"adr": s.ad += v
			"arcane": s.skd += v
			"haste": s.ha += v
			"apr": s.ap += v
			"hunter": s.bd += v
			"feast": s.kh += v
			"skin": s.ar += v
			"vital": hpp += v
			"healp": s.healp += v
			"buffp": s.buffp += v
			"shieldp": s.shp += v
			"loot": s.gm += v
			"xp": s.xpm += v
			"petp": s.pet += v   # 포탑은 skills.gd mag_turret 에서
	# 핵심 룬 · 성스러운 보호: 아군 대상 회복·버프·보호막
	var hv := Meta.core_v("c_holy") + Game.sv("heal")   # + 스킬 강화 제단 회복·보호막
	s.healp += hv
	s.buffp += hv
	s.shp += hv
	if mf:   # 신화: 잠깐 붙는 버프·스택
		var mo: Dictionary = mf.stat_pre(s)
		adp += float(mo.adp)
		app += float(mo.app)
		asb += float(mo.asb)
	s.hp *= 1.0 + hpp
	s.ad *= 1.0 + adp
	if pas == "lore":
		s.ap += s.ad * (0.75 if Game.al("nm_conv") > 0 else 0.5)
	if pas == "resonance":
		s.ap += s.ad * 0.5 + maxf(0.0, s.mp - base_mp) / 20.0
	s.ap *= 1.0 + app
	if mf:   # 신화: 다른 능력치로 바꾸는 효과 (추가 체력 → 공격력 등)
		mf.stat_post(s, {"hp": float(def.hp) + float(def.hpL) * L, "mp": base_mp, "ad": float(def.ad) + float(def.adL) * L,
			"ap": float(def.ap) + float(def.apL) * L, "ar": float(def.ar) + float(def.arL) * L})
	s.cs = minf(0.6, s.cs)
	# 레벨로 오르는 공격 속도: 다른 보너스와 더해요. as0 = 레벨로 오른 만큼을 뺀 값 (시전시간은 이걸로 짧아져요)
	var asx := asb + as_growth(hero, str(bdef.get("id", ""))) * L
	var asx0 := asb
	# 묵직한 한방 (속사 궁수): 추가 공격 속도(레벨 성장 포함)의 80%가 치명타 피해로 바뀌고 나머지만 공격 속도로 남아요
	if Game.al("tr_heavy") > 0:
		var turned := clampf(asx * 0.8, 0.0, 3.5)
		s.cdm += turned
		asx -= turned
		asx0 -= clampf(asx0 * 0.8, 0.0, 3.5)
	s["as0"] = s["as"] * (1.0 + asx0)
	s["as"] = s["as"] * (1.0 + asx)
	if pas == "cannon":   # 핸드 캐논: 장비·레벨로 오른 것까지 모두 더한 공격 속도에서 45% 느려요
		s["as0"] *= CANNON_AS
		s["as"] *= CANNON_AS
	if Game.al("tr_heavy") > 0:   # 초당 1.5회까지
		s["as"] = minf(1.5, s["as"])
		s["as0"] = minf(1.5, s["as0"])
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


const AXE_RNG := 260.0
const MELEE_RNG := 32.0   # 근접 영웅 사거리 +32: 몬스터가 휘두르는 거리(사거리 + 22) 밖에서 치고 빠질 수 있게
const MELEE_HP := {"glad": 25.0, "barb": 25.0}   # 검투사(대검·쌍검)·바바리안(광전사) 기본 체력 +25
func is_melee() -> bool:
	return int(def.get("melee", 0)) == 1 and pas != "axes"   # 투척 도끼 바바리안은 도끼를 던져요


func skill_def(i: int) -> Dictionary:
	return bdef.sk[i] if not bdef.is_empty() else def.sk[i]


func has_skill(id: String) -> bool:
	for k in bdef.get("sk", []):
		if k.id == id:
			return true
	return false


## 공명(바드 조화): 스택당 보호막·회복 +10% (증강 깊은 공명: 레벨마다 12 / 14 / 16%)
func res_mul() -> float:
	return 1.0 + (Game.av("bh_res") / 100.0 if Game.al("bh_res") > 0 else 0.1) * res_n if pas == "resonance" and buff.has("res") else 1.0


## 거리 비례 피해 (저격수 정밀 총열): 400~450 +15%, 451~500 +20%, 501 이상 +25%. 폭격 중에는 항상 최대 × 1.5
func range_mul(e: Node2D) -> float:
	if pas != "range":
		return 1.0
	# 증강: 정밀 탄도학 구간마다 레벨에 따라 +5 / 10 / 15%p, 근거리 저격 구간 50 앞으로, 전술 지휘 폭격 배율 1.7 (모두 더하기)
	var add := Game.av("sn_p1") / 100.0
	if buff.has("bomb"):
		return 1.0 + (0.25 + add) * 1.5
	if e == null or not is_instance_valid(e):
		return 1.0
	var dd := position.distance_to(e.position) + (50.0 if Game.al("sn_p2") > 0 else 0.0)
	var k := 0.25 if dd > 500 else (0.2 if dd > 450 else (0.15 if dd >= 400 else 0.0))
	return 1.0 + ((k + add) * (1.0 + Game.sv("pas")) if k > 0 else 0.0)


func skill_unlocked(i: int) -> bool:
	return lv >= int(DB.unl[i])


## 재사용 대기: 스킬 연마(Q·W·E 단계마다 −0.5초, R −1초) 뒤 스킬 가속(ha) 적용
## 증강: 초 단위는 먼저 빼고, 비율(강화 단계·증강·스킬 가속·폭격)은 모두 더해서 한 번에 (합연산)
func skill_cd(i: int) -> float:
	var base := float(skill_def(i).get("cd", 5)) - (1.0 if i == 3 else 0.5) * int(Game.sk_up[i]) - Game.aug_cd_sec(i)
	var pct := float(stats.get("ha", 0.0)) + Game.aug_cd_pct(i) + (0.3 if i == 0 and buff.has("bomb") else 0.0)
	if Game.is_move_sk(i):   # 스킬 강화 제단: 이동기 재사용 대기
		pct += Game.sv("mcd")
	if hero == "pri" and i < 3:   # 핵심 룬 빛의 메아리: Q·W·E
		pct += Meta.core_v("c_pri")
	if hero == "bard" and i < 3 and Game.build == "dis":   # 핵심 룬 앙코르 (불협화음은 대합창이 없어서 Q·W·E 재사용 대기, 절반만)
		pct += Meta.core_v("c_bard") * 0.5
	return maxf(0.5, base) * maxf(0.25, 1.0 - pct)


func skill_dmg(i: int) -> float:
	var k := skill_def(i)
	var st := str(k.get("st", "ad"))
	var base := float(k.get("b", 0)) + float(k.get("sc", 0)) * float(stats.get(st, 0)) + float(k.get("b2", 0)) + float(k.get("sc2", 0)) * float(stats.ad)
	return base * maxf(0.1, 1.0 + Game.aug_dmg(i) + skills_bonus(i))


## 상황에 따라 붙는 스킬 피해 증강 (합연산으로 위에 더해요)
func skills_bonus(i: int) -> float:
	var b := 0.0
	if Game.salt.has("sk"):   # 스킬 강화 제단: 이 스킬 피해
		b += float(Game.salt.sk[i])
	if i == 0 and hero == "glad":   # 핵심 룬 투기장의 함성: Q 피해
		b += Meta.core_v("c_glad")
	if i == 0 and buff.has("bomb") and Game.al("sn_rq") > 0:
		b += Game.av("sn_rq") - 1.0
	return b


# ---------------------------------------------------------------- 정신집중 (S·B 이동)
## 상점·보스 앞 모닥불로 이동하려고 가만히 서 있는 중 (시간은 world._open_tp 가 재요). 그동안 자동 공격도 쉬어요
var _dash_fell := 0
var _bf_t := 0.0     # 각성 룬 피의 광란 Lv : 2: 체력이 다시 차도 이어지는 시간
var pg_by := 0       # 멀티: 내 피해를 나눠 받는 성기사 (응징의 방패 Lv : 2)
var chan := false
var chan_why := ""   # 끊긴 까닭 (알림 글)

func chan_start() -> void:
	chan = true
	chan_why = ""
	target = null
	amove = false
	path = PackedVector2Array()
	velocity = Vector2.ZERO
	_cq = []


func chan_break(why: String) -> void:
	if chan:
		chan = false
		chan_why = why


## 지금 가만히 서 있을 수 있는지 (방향키·조이스틱을 밀고 있거나, 기절·돌진·공중이면 못 해요)
func can_stand() -> bool:
	return not dead and air == null and _dash.is_empty() and not buff.has("stun") and Input.get_vector("move_left", "move_right", "move_up", "move_down") == Vector2.ZERO


# ---------------------------------------------------------------- 입력
func order_move(p: Vector2) -> void:
	if dead:
		return
	chan_break("움직여서")
	target = null
	amove = false
	path = world.dungeon.path(position, p)


## 공격 이동: 그곳으로 가다가 적이 사거리에 들어오면 그 적을 쳐요
func order_amove(p: Vector2) -> void:
	order_move(p)
	amove = true


## 무빙샷 대상: 지금 사거리 안, 보이는 가장 가까운 적
func _in_reach() -> Enemy:
	var best: Enemy = null
	var bd := INF
	for e in world.enemies():
		if e.dead or e.dummy or e.untargetable():
			continue
		var d := position.distance_to(e.position)
		if d > float(stats.rng) + e.radius + 4.0 or d >= bd:
			continue
		if not Height.sees(world.dungeon, position, e.position, is_melee()):
			continue
		best = e
		bd = d
	return best


## 자동 공격 대상: 사거리(+여유 60) 안, 보이는 가장 가까운 적 (마을 짚인형은 빼요)
func auto_target() -> Enemy:
	var best: Enemy = null
	var bd := INF
	for e in world.enemies():
		if e.dead or e.dummy or e.untargetable():
			continue
		var d := position.distance_to(e.position)
		if d > float(stats.rng) + e.radius + 60.0 or d >= bd:
			continue
		if not Height.sees(world.dungeon, position, e.position, is_melee()):
			continue
		best = e
		bd = d
	return best


## 기본 공격 키(Z · 휴대폰 공격 버튼): 그 자리에 멈춰서 공격해요. 대상은 자동 조준 (치던 적 → 가까운 보이는 적)
var atk_lock := 0.0   # 이 시간 동안 방향키 이동을 막아요 (누르는 즉시 멈추게)
func attack_now() -> void:
	if dead:
		return
	chan_break("공격해서")
	atk_lock = 0.45
	path = PackedVector2Array()
	velocity = Vector2.ZERO
	amove = false
	if is_instance_valid(target) and target is Enemy and not target.dead and not target.untargetable() and position.distance_to(target.position) < 720.0:
		return
	var best: Enemy = null
	var bd := 720.0
	for e in world.enemies():
		if e.dead or e.untargetable() or world.unseen(e) or (e.dummy and not world.in_town):
			continue
		var d := position.distance_to(e.position)
		if d < bd and Height.sight(world.dungeon, position, e.position):
			bd = d
			best = e
	target = best


func order_attack(e: Enemy) -> void:
	if dead:
		return
	chan_break("공격해서")
	target = e
	amove = false
	path = PackedVector2Array()


var air: Height.Air = null   # 뛰어내리는 중·짚라인 타는 중 (scripts/height.gd)
var _ledge_t := 0.0          # 방향키로 턱을 밀고 있는 시간 (스치기만 하면 안 뛰게)
var _safe := Vector2.INF   # 벽 속 막기: 마지막으로 바닥이었던 자리 (Dungeon.keep_out)
var _firm := Vector2.INF   # 끼임 풀기: 마지막으로 확실한 바닥(벽 선 안쪽)이었던 자리
var _stuck_t := 0.0        # 바닥 밖에서 움직이려는데 못 나아간 시간
var _stuck_at := Vector2.INF   # 그 시간을 재기 시작한 자리


func _physics_process(dt: float) -> void:
	if world and world.dungeon and air == null:   # 쓰러져 있어도 (멀티는 그 자리에서 일어나요)
		_safe = world.dungeon.keep_out(self, _safe)
		if world.dungeon.walkable(position):
			_firm = position
	if dead:
		if air != null:
			air = air.tick(self, dt)
		return
	if hp <= 0.0:   # 안전장치: 어떤 까닭으로든 체력이 바닥났으면 음수로 살아 있지 않게
		lose_hp(0.0)
		if dead:
			return
	Game.shield_tick(self, dt)
	if mf:
		mf.tick(dt)
	if chan:   # 정신집중 중: 맞아도 제자리를 지켜요
		_push = Vector2.ZERO
	if _push.length_squared() > 0.25:   # 맞아서 살짝 밀림 (조금씩 나눠서, 벽 앞에서 멈춰요)
		var st := _push * minf(1.0, dt * 20.0)
		_push -= st
		if move_and_collide(st) != null:
			_push = Vector2.ZERO
	if _hurt_a > 0.0:
		_hurt_a = maxf(0.0, _hurt_a - dt * 2.0)
		_hurt_fx()
	if ice:
		ice.set_t(frz)
	if pois_t > 0:
		pois_t -= dt
		_pois_a += dt
		if _pois_a >= 0.5:
			_pois_a = 0.0
			if not buff.has("inv"):
				lose_hp(pois_d)
				FX.text_at(world.fx_layer, position + Vector2(0, -30), ("%.1f" % pois_d) if pois_d < 10 else str(int(pois_d)), Color(0.61, 0.88, 0.36), 12)
				if dead:
					return
	for i in 2:
		pot_cd[i] = maxf(0.0, pot_cd[i] - dt)
	_vamp_cd = maxf(0.0, _vamp_cd - dt)
	for i in cd.size():
		if i < 4 and skills and skills.cd_frozen(i):
			continue
		cd[i] = maxf(0.0, cd[i] - dt)
	if Practice.nocd:   # 테스트 서버: 재사용 대기 없음
		for i in cd.size():
			cd[i] = 0.0
	if Practice.infmp:   # 테스트 서버: 마나 무한
		mp = float(stats.mp)
	for b in buff.keys():
		buff[b] -= dt
		if buff[b] <= 0:
			buff.erase(b)
			if b == "vigor":
				vigor_in = 0.0
			match b:
				"gale":
					gale_n = 0
					gale_c = 0
				"res": res_n = 0
				"crit_next": crit_n = 0
				"overflow": calc()   # 마력 폭주 Lv : 2 로 길어진 뒤 끝날 때
	# 떨어진 도끼 줍기 (투척 도끼)
	for i in range(axes.size() - 1, -1, -1):
		axes[i][1] -= dt
		if axes[i][1] <= 0:
			axes.remove_at(i)
		elif position.distance_to(axes[i][0]) < 40:
			axes.remove_at(i)
			buff["axe"] = 3.0
			skills.aw_axe()
			FX.text_at(world.fx_layer, position + Vector2(0, -60), "도끼 줍기", Color(0.9, 0.9, 1), 12)
	_atk_cd -= dt
	if hero == "barb":
		_bf_t = maxf(0.0, _bf_t - dt)
		if barb_low() and Meta.awk2("c_barb"):
			_bf_t = 4.0
	hp = minf(stats.hp, hp + stats.rg * dt * (0.5 if buff.has("curse") else 1.0))   # 회복 감소 (저주술사): 절반
	hp = minf(hp, hp_cap())
	mp = minf(stats.mp, mp + (stats.mr + (10.0 if buff.has("clar") else 0.0)) * skills.song_mr() * dt)   # 스펠 총명: 마나 재생 +10/초 · 조화 바드가 파티에 있으면 1.5배
	# 휘장 강화 '보호막 수련': 8초 동안 안 맞으면 최대 체력 2%씩 보호막
	_calm += dt
	var sr := Meta.up_r("shield")
	if sr > 0 and not world.in_town and _calm > 8.0:
		var cap: float = stats.hp * 0.02 * sr
		if shield < cap:
			shield = cap
			FX.ring(world.fx_layer, position, 24, Color(0.75, 0.89, 1), 0.3)

	if not _cw.is_empty() and (buff.has("stun") or air != null or not _dash.is_empty()):   # 준비하다 끊기면 스킬이 안 나가요 (마나·재사용 대기도 안 써요)
		_cw = {}
		_cq = []
		sprite.stop_skill()
	if chan and (buff.has("stun") or air != null or not _dash.is_empty()):
		chan_break("기절해서" if buff.has("stun") else "움직여서")
	if air != null:
		velocity = Vector2.ZERO
		_dash = {}
		air = air.tick(self, dt)
		face = sprite.face
		return
	if not _dash.is_empty():
		_dash_tick(dt)
		return
	if buff.has("stun"):   # 창살 함정 등: 기절하면 못 움직여요
		velocity = Vector2.ZERO
		return
	if world.hud and world.hud.shop.visible:   # 상점 이용 중 (멀티): 제자리에서 공격·이동 안 해요 (솔플은 게임이 멈춰요)
		chan_break("다른 행동을 해서")
		velocity = Vector2.ZERO
		target = null
		path = PackedVector2Array()
		return
	if not _cw.is_empty():
		_cast_tick(dt)
		return
	if not _cq.is_empty() and not sprite.leaping():   # 준비하는 동안 눌러 둔 다음 스킬
		var q := _cq
		_cq = []
		q[2] -= dt
		if q[2] > 0.0:
			cast(q[0], q[1])
			if not _cw.is_empty() or not _dash.is_empty():
				return

	if is_instance_valid(target) and target is Enemy and target.untargetable():   # 은신한 적·무적 부하: 놓쳐요
		target = null
	var kv := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if Input.is_action_pressed("basic_attack") and not (world.hud and world.hud.chat_open()):   # Z 를 누르고 있으면 계속 멈춰서 공격
		if atk_lock <= 0.05:
			attack_now()
		atk_lock = maxf(atk_lock, 0.1)
	if atk_lock > 0.0:
		atk_lock -= dt
		kv = Vector2.ZERO
	if world.hud and world.hud.chat_open():   # 채팅을 쓰는 중: 방향키는 글자 입력용
		kv = Vector2.ZERO
	if buff.has("confuse"):   # 혼란시키는 엘리트: 방향키가 반대
		kv = -kv
	if chan:
		if kv == Vector2.ZERO:   # 제자리에서 집중해요. 가까운 적을 알아서 치는 것도 쉬어요
			velocity = Vector2.ZERO
			sprite.moving = false
			_swing_out(dt)
			return
		chan_break("움직여서")
	var moving := false
	if kv != Vector2.ZERO:
		path = PackedVector2Array()
		target = null
		amove = false
		velocity = kv * move_spd() * Height.pace(world.dungeon, position, kv)
		face = kv.angle()
		move_a = kv.angle()
		moving = true
	elif target and is_instance_valid(target) and not target.dead:
		var d := position.distance_to(target.position)
		var reach: float = stats.rng + target.radius + (18 if is_melee() else 4)   # 근접: 몬스터(여유 +14)보다 조금 길게 → 다가오는 적을 먼저 한 대 때려요
		var see: bool = Height.reach(world.dungeon, position, target.position) if is_melee() else Height.sight(world.dungeon, position, target.position)
		if d > reach or not see:
			if path.is_empty() or path[path.size() - 1].distance_to(target.position) > 40:
				path = world.dungeon.path(position, target.position)
			moving = _follow_path()
		else:
			path = PackedVector2Array()
			velocity = Vector2.ZERO
			face = (target.position - position).angle()
			if _atk_cd <= 0 and _swing <= 0 and not buff.has("whirl"):
				_start_attack(target)
	else:
		target = null
		if path.is_empty():   # 자동 공격: 멈춰 있으면 사거리 안의 가까운 적을 알아서 쳐요
			target = auto_target()
			amove = false
		elif amove:   # 공격 이동 중: 사거리 안에 적이 보이면 멈추고 그 적을 쳐요
			var am := auto_target()
			if am:
				order_attack(am)
		moving = _follow_path()
	# (무빙샷은 뺐어요: 이동 중에는 공격하지 않고, 공격 키를 누르거나 멈춰 있을 때만 쳐요)
	if _swing > 0:
		_swing -= dt
		if _stab > 0.0 and _swing <= _stab:   # 두 번 찌르기의 첫 번째 검 (피해는 두 번째 검이 닿을 때 한 번에)
			_stab = 0.0
			SheetFX.stab(world.fx_layer, position + sprite.stab_tip(false), face, false)
		if _swing <= 0:
			_land_attack()
	if moving and velocity.length() > 5.0:   # 턱 끝에서 바깥쪽으로 가면 뛰어내려요
		var goal := path[0] if not path.is_empty() else Vector2.INF
		if Height.edge(self, world.dungeon, velocity.normalized(), goal) != Vector2.INF:
			_ledge_t += dt
			if (goal != Vector2.INF or _ledge_t > 0.12) and Height.step(self, world.dungeon, velocity.normalized(), goal):
				_ledge_t = 0.0
				return
		else:
			_ledge_t = 0.0
	var want := velocity.length()
	var was := position
	move_and_slide()
	if kv != Vector2.ZERO:
		_corner(dt, kv * move_spd(), was)
	_unstick(dt, want, was)
	sprite.face = face
	sprite.moving = moving and velocity.length() > 5


## 모서리 비켜 가기: 벽은 8px 계단이라, 몸이 벽 끝에 몇 픽셀만 걸려도 정면 충돌로 완전히 멈췄어요.
## 방향키로 미는데 거의 못 나아가고, 옆으로 15px 안쪽에 뚫린 길이 있으면 그쪽으로 조금씩 비켜 줘요
func _corner(dt: float, v: Vector2, was: Vector2) -> void:
	if get_slide_collision_count() == 0 or (position - was).dot(v) > v.length_squared() * dt * 0.2:
		return
	var d := v.normalized()
	var sd := d.orthogonal()
	for k in [4.0, 8.0, 12.0, 15.0]:
		for s in [1.0, -1.0]:
			var o: Vector2 = sd * s * k
			if not test_move(global_transform, o) and not test_move(global_transform.translated(o), d * 16.0):
				move_and_collide(sd * s * minf(k, v.length() * dt))
				return


## 끼임 풀기: 벽 선 바깥(바닥이 아닌 곳)에서 움직이려는데 0.5초 동안 24px 도 못 나아가면 마지막 바닥 자리로 돌아가요
## (벽 테두리는 얇은 선이라, 빠르게 부딪히거나 돌진·밀려남으로 선을 넘으면 바깥쪽에 걸릴 수 있어요. 선을 따라 조금씩 미끄러지는 것도 끼인 걸로 봐요)
func _unstick(dt: float, _want: float, _was: Vector2) -> void:
	if _want < 5.0 or world == null or world.dungeon == null or world.dungeon.walkable(position):
		_stuck_t = 0.0
		_stuck_at = Vector2.INF
		return
	if _stuck_at == Vector2.INF or position.distance_to(_stuck_at) > 24.0:   # 잘 나아가고 있어요: 다시 재요
		_stuck_at = position
		_stuck_t = 0.0
		return
	_stuck_t += dt
	if _stuck_t > 0.5 and _firm != Vector2.INF:
		_stuck_t = 0.0
		_stuck_at = Vector2.INF
		position = _firm
		_safe = _firm
		velocity = Vector2.ZERO
		reset_physics_interpolation()
		if not path.is_empty():   # 가던 길은 새 자리에서 다시 찾아요
			path = world.dungeon.path(position, path[path.size() - 1])


func _follow_path() -> bool:
	while path.size() > 0 and position.distance_to(path[0]) < 10:
		path.remove_at(0)
	if path.is_empty():
		velocity = Vector2.ZERO
		return false
	var dir := (path[0] - position).normalized()
	velocity = dir * move_spd() * Height.pace(world.dungeon, position, dir)
	face = dir.angle()
	return true


# ---------------------------------------------------------------- 평타
## 피의 광란(바바리안 핵심 룬): 체력이 최대 70%(Lv1)~90%(Lv5)까지만 차요
func hp_cap() -> float:
	var lv := Meta.rune_lv("c_barb") if Meta.core_v("c_barb") > 0.0 else 0
	return float(stats.hp) * Meta.BARB_CAP[lv - 1] if hero == "barb" and lv > 0 else float(stats.hp)


## 각성 룬 피의 광란이 켜지는 체력인지
func barb_low() -> bool:
	return Meta.core_v("c_barb") > 0.0 and hp <= float(stats.hp) * Meta.BARB_LOW[Meta.rune_lv("c_barb") - 1]


func _attack_interval() -> float:
	var k := 1.0
	if hero == "barb" and (_bf_t > 0.0 or barb_low()): k += Meta.core_v("c_barb")   # 각성 룬 피의 광란
	if buff.has("frenzy"): k += 0.25
	if buff.has("thirst") and Game.al("br_wad") == 0: k += 0.4
	if buff.has("vigor"): k += vigor_in if vigor_in > 0.0 else (Game.av("bh_qas") / 100.0 if Game.al("bh_qas") > 0 else 0.25)
	if buff.has("m_p8"): k += 0.15   # 다른 사람의 신화 세계수의 자애
	if buff.has("axe"): k += 0.2
	if buff.has("gale"): k += 0.1 * gale_n
	if pas == "blood": k += 0.4 * blood_k() * blood_mul()
	if buff.has("br_as"): k += 0.03 * br_as_n
	if buff.has("rainas"): k += Game.av("tr_qas") / 100.0
	if (buff.has("volley") or buff.has("focus")) and Game.al("tr_rp") > 0: k += Game.av("tr_rp") / 100.0
	var asp: float = stats["as"] * k
	return 1.0 / maxf(0.2, asp)


func _start_attack(e: Enemy) -> void:
	atk_to = e
	_atk_cd = _attack_interval()
	var dur := minf(0.35, _atk_cd * 0.7)
	sprite.play_attack(dur)
	# 다른 사람 화면에도 같은 동작이 나오게, 소수 셋째 자리에 동작 번호(1~3)를 실어 보내요
	Net.anim(0, snappedf(dur, 0.01) + 0.001 * (sprite.combo + 1) if hero == "glad" else dur)
	_swing = dur * 0.55
	_stab = dur * 0.35 if hero == "glad" and Game.build == "dual" and sprite.combo == 0 and sprite.me_wep == "" and not sprite.dancing() else 0.0


## 야수의 본능 증강: 피의 사냥꾼 효과 배율
func blood_mul() -> float:
	return (Game.av("br_p1") if Game.al("br_p1") > 0 else 1.0) * (1.0 + Game.sv("pas"))   # + 스킬 강화 제단 패시브


## 이동 속도 (증강으로 잠깐 빨라지는 것 포함, 합연산)
func move_spd() -> float:
	if buff.has("root"):   # 속박하는 엘리트: 못 움직여요
		return 0.0
	var m := 0.0
	if gale_n > 0 and buff.has("gale"): m += Game.av("du_swift") / 100.0
	if buff.has("wms"): m += Game.av("du_wms") / 100.0
	if buff.has("focus"): m += Game.av("ts_rms") / 100.0
	if buff.has("barrage"): m += Game.av("gt_rmove") / 100.0
	if buff.has("swift"): m += Meta.core_v("c_swift")   # 핵심 룬 질주
	if buff.has("ghost"): m += 0.6   # 스펠 유체화
	if buff.has("m_p8"): m += 0.15   # 다른 사람의 신화 세계수의 자애
	var cm: float = 0.85 if world != null and world.has_method("cold_map") and world.cold_map() else 1.0   # 5막 추위: 이동 속도 -15%
	if buff.has("chill"): m -= 0.3   # 냉기의 엘리트에게 맞으면 둔화
	return float(stats.spd) * maxf(0.2, 1.0 + m) * (0.6 if buff.has("hazslow") else 1.0) * (0.7 if buff.has("chill") else 1.0) * cm   # 서리 망령·냉기: -30% 에 한 번 더 ×0.7 (약 51%)   # 함정 둔화 (거미줄·모래폭풍·눈보라)


## 피의 사냥꾼: 체력이 낮을수록 0 → 1 (체력 30% 이하에서 1)
func blood_k() -> float:
	return clampf((1.0 - hp / float(stats.hp)) / 0.7, 0.0, 1.0)


const CANNON_AS := 0.55    # 핸드 캐논: 마지막 공격 속도에 곱해요 (-45%)
const CANNON_BAS := 1.1    # 핸드 캐논: 기본 공격 피해 +110%

## 평타 피해 보너스 합 (합연산): 평타 증강 강화, 핸드 캐논, 피의 힘, 분노, 사냥 본능
func basic_bonus() -> float:
	var b := Game.aug_basic() + float(stats.get("bas", 0.0)) + Game.sv("atk")   # 룬 집중 공격
	if pas == "cannon":
		b += Game.av("gc_heavy") / 100.0 if Game.al("gc_heavy") > 0 else CANNON_BAS
	if buff.has("thirst") and Game.al("br_wad") > 0:
		b += Game.av("br_wad") / 100.0
	if Game.al("br_pad") > 0:
		b += Game.av("br_pad") / 100.0 * clampf(1.0 - hp / float(stats.hp), 0.0, 1.0)
	if (buff.has("volley") or buff.has("focus")) and Game.al("tr_rp") > 0:
		b += Game.av("tr_rp", 2) / 100.0
	return b


const AP_BASIC := ["pri", "nec", "bard", "ele"]   # 기본 공격에 주문력도 조금 실리는 영웅
const AP_BASIC_K := 0.3

## 기본 공격이 어떤 피해인지 한 줄 (스킬 창 K)
func basic_text() -> String:
	var b := 1.0 + basic_bonus()   # 패시브·증강·룬으로 오른 것까지
	var ad := float(stats.ad)
	var ap := float(stats.ap)
	var v := ad * b
	var t := "공격력 %d%%" % roundi(b * 100.0)
	if pas == "weight":
		v = (ap * 0.6 + ad) * b
		t += " + 주문력 %d%%" % roundi(b * 60.0)
	elif hero in AP_BASIC:
		v += ap * AP_BASIC_K
		t += " + 주문력 %d%%" % int(AP_BASIC_K * 100.0)
	t += "의 마법 피해" if pas == "weight" else "의 물리 피해"
	if pas == "overcharge":   # 과충전: 기본 공격마다 붙는 마법 피해
		var ok := Game.av("sm_atk") / 100.0 if Game.al("sm_atk") > 0 else 0.5
		v += ap * ok
		t += " + 주문력 %d%%의 마법 피해" % roundi(ok * 100.0)
	var n := ""
	if pas == "twin":
		var tk := Game.av("gt_hit") / 100.0 if Game.al("gt_hit") > 0 else 0.6
		v *= tk
		n = " × 2발"
		t = "%d%%씩 2발, %s" % [roundi(tk * 100.0), t]
	return "%s  →  [color=#ffd27a]%s[/color]%s · 1초에 %.2f번 · 사거리 %d" % [t, SkillText._n(v), n, 1.0 / _attack_interval(), int(stats.rng)]

## 평타 소리 (audio/ 아래 파일 이름) — 영웅·빌드별
func basic_sfx() -> String:
	return Sfx.basic(hero, Game.build)


func _land_attack() -> void:
	if atk_to == null or not is_instance_valid(atk_to) or atk_to.dead:
		return
	Sfx.play(basic_sfx(), position)
	if buff.has("blind"):   # 실명 (눈부심 사제): 기본 공격이 빗나가요
		FX.text_at(world.fx_layer, atk_to.position + Vector2(0, -40), "빗나감", Color(0.8, 0.8, 0.7), 12)
		return
	var a := (atk_to.position - position).angle()
	atk_n += 1
	var dmg: float = stats.ad
	if (buff.has("volley") or buff.has("focus")) and Game.al("tr_rp") > 0:
		dmg += Game.av("tr_rp", 1)
	var crit_ok := true
	var shown := false
	var sure := false
	if crit_n > 0:   # 잔상 회피 뒤 확정 치명타
		crit_n -= 1
		if crit_n <= 0:
			buff.erase("crit_next")
		sure = true
	if buff.has("cloak") and Game.al("sn_wcrit") > 0:   # 암살: 은폐 중 첫 공격 확정 치명타
		buff.erase("cloak")
		sure = true
	var elf: bool = mf != null and mf.sure_crit()   # 신화 요정왕의 대검
	if sure or elf:
		dmg *= 1.5 + float(stats.cdm) + (0.4 if elf else 0.0)
		crit_ok = false
		shown = true
	dmg *= 1.0 + basic_bonus()
	if buff.has("volley"):
		dmg += float(stats.ad) * 0.35
	if is_melee():
		var magic := pas == "weight"
		if magic:
			dmg = (float(stats.ap) * 0.6 + float(stats.ad)) * (1.0 + basic_bonus())
		var cone := ("glad_great_basic_cone" if Game.build == "great" else "glad_dual_basic") if hero == "glad" else ("pal_swing" if hero == "pal" else "")
		var far := position.distance_to(atk_to.position)   # 휘두르는 그림이 맞는 자리까지 닿게
		if sprite.me_wep != "":
			pass   # 새 캐릭터: 휘두른 자국이 자세 그림과 한 벌이에요 (hero_sprite.gd _draw_arc)
		elif cone != "" and SheetFX.has(cone):
			# 대검: 1·2타는 위에서 아래로, 3타는 아래에서 위로 (왼쪽을 볼 때는 그림이 뒤집혀서 반대로)
			# 몸과 얼굴을 덮지 않게 손 앞에서 시작해요. 대검 3타(올려 베기)는 칼끝이 있는 위쪽으로 조금 더
			var at := position + Vector2(cos(a), sin(a)) * (clampf(far - 40.0, 40.0, 68.0) + (8.0 if hero == "glad" else 0.0)) + Vector2(0, -20)
			if hero == "glad" and Game.build != "great" and sprite.combo <= 0:   # 두 번째 검 (첫 번째 검은 _start_attack 이 정한 때에 먼저 나와요)
				SheetFX.stab(world.fx_layer, position + sprite.stab_tip(true), a, true)
			elif hero == "glad" and Game.build != "great":
				SheetFX.dual(world.fx_layer, clampi(sprite.combo, 0, 2), at, a)
			else:
				var great := hero == "glad"
				var up := great and (sprite.combo == 2) != (cos(a) < 0.0)
				if great and SheetFX.sweep(world.fx_layer, position + Vector2(0, 16) + Vector2.from_angle(a) * 8.0, a, sprite.combo):
					pass   # 대검: 칼끝이 지나간 길을 그대로 따라가는 전용 그림
				else:
					SheetFX.play(world.fx_layer, cone, at - Vector2(0, 12.0 if great and sprite.combo == 2 else 0.0), 106.0 if great else 96.0, 0.25, a, -1.0 if up else 1.0, 0.95)
		elif hero == "barb" and SheetFX.axe(world.fx_layer, position + Vector2(0, 16) + Vector2.from_angle(a) * 8.0, a, sprite.combo):
			pass   # 도끼날이 지나간 길 (전에는 내려찍어도 가로줄이 나왔어요)
		else:
			FX.slash(world.fx_layer, position + Vector2(cos(a), sin(a)) * clampf(far - 62.0, 26.0, 46.0) + Vector2(0, -14), a, 36, Color(1, 0.9, 0.7))
		var tg: Enemy = atk_to
		heavy = hero == "glad" and Game.build == "great" and sprite.combo == 2
		lifesteal(tg.take_hit(dmg, magic, self, crit_ok, shown))
		heavy = false
		if hero == "pal" and SheetFX.has("pal_basic_hit"):   # 성기사 평타: 빛 별 터짐
			SheetFX.area(world.fx_layer, "pal_basic_hit", tg.position + Vector2(0, -24), 26, 0.35, false, 0.9, 0)
		if buff.has("slowsong"):
			tg.slow = maxf(tg.slow, 1.5 if Game.al("bh_eslow") > 0 else 1.0)
		skills.on_basic_hit(tg, dmg, a)
		if pas == "weight" and atk_n % (2 if Game.al("pm_w2") > 0 else 3) == 0:
			var c := tg.position
			var wd := (1 + 0.4 * float(stats.ap)) * (1.0 + Game.av("pm_wd") / 100.0)
			for e in skills._in(c, 80):
				e.take_hit(wd, true, self, false)
			skills.aw_weight()
			if SheetFX.has("pal_weight"):   # 신성한 무게: 빛 고리 터짐
				SheetFX.area(world.fx_layer, "pal_weight", c + Vector2(0, -10), 80, 0.4)
			else:
				FX.ring(world.fx_layer, c, 80, Color(1, 0.95, 0.6), 0.35)
	else:
		var magic := false   # 기본 공격은 모두 물리 피해예요 (마법 망치 성기사만 패시브로 마법 피해)
		var spr: String = {"trk": "arrow", "sni": "bullet", "ele": "eorb", "nec": "spore", "gun": "bullet", "barb": "axe"}.get(hero, "")
		if hero == "barb" and SheetFX.has("barb_axe_proj"):   # 투척 도끼: 도는 손도끼 그림
			spr = "barb_axe"
		if hero == "bard" and SheetFX.has("bard_note_proj"):   # 바드 평타: 날아가는 음표
			spr = "bard_note"
		if hero in ["trk", "sni", "pri"] and SheetFX.has(hero + "_basic_proj"):   # 그림 이펙트가 있으면 그걸로
			spr = hero + "_basic"
		if hero in AP_BASIC:   # 주문력 영웅: 공격력 + 주문력 30%
			dmg += float(stats.ap) * AP_BASIC_K
		dmg *= range_mul(atk_to)
		var shots := 1
		var extra_k := 0.6
		if buff.has("extra_shot"):
			buff.erase("extra_shot")
			shots = 3 if Game.al("gt_rshot") > 0 else 2
			if Game.al("tr_wd") > 0:
				extra_k = Game.av("tr_wd") / 100.0
		for n in shots:
			var d2 := dmg if n == 0 else dmg * extra_k
			var spr2 := "trk_roll" if n > 0 and hero == "trk" and SheetFX.has("trk_roll_proj") else spr
			if pas == "twin":
				var tk := Game.av("gt_hit") / 100.0 if Game.al("gt_hit") > 0 else 0.6
				for t in 2:
					_basic_shot(a + (t - 0.5) * 0.06, d2 * tk, magic, spr, crit_ok, shown)
			else:
				_basic_shot(a + n * 0.08, d2, magic, spr2, crit_ok, shown)
		if hero == "gun" and atk_n % 5 == 0:   # 핵심 룬 총잡이의 리듬: 5번째마다 추가 탄환 (60%)
			for n in int(Meta.core_v("c_gun")):
				get_tree().create_timer(0.05 * (n + 1)).timeout.connect(func():
					if not dead and is_instance_valid(atk_to) and not atk_to.dead:
						_basic_shot((atk_to.position - position).angle(), dmg * 0.6, magic, spr, crit_ok, shown))
		if pas == "axes" and (skills.aw_big or atk_n % (3 if Game.al("ba_wrist") > 0 else 4) == 0):   # 도끼 사냥꾼: 4번째마다 꿰뚫는 큰 도끼 (도끼 되받기 Lv : 2 는 바로)
			skills.aw_big = false
			_throw_axe(a)
		# 다발 사격: 집중 사격 중 화살 추가
		if buff.has("volley") and Game.al("tr_rm") > 0:
			for n in int(Game.av("tr_rm", 0)):
				_basic_shot(a + (n + 1) * 0.1 * (1 if n % 2 == 0 else -1), dmg * Game.av("tr_rm", 1) / 100.0, magic, spr, crit_ok, false)


func _basic_shot(a: float, dmg: float, magic: bool, spr: String, crit_ok: bool, shown: bool) -> void:
	var pr := _shoot(a, dmg, magic, spr, 620.0)
	pr.max_dist = stats.rng + 120
	pr.basic = true
	if spr.ends_with("_basic") or spr in ["trk_roll", "barb_axe", "bard_note"]:
		pr.hit_fx = spr + "_hit"
		pr.hit_fx_r = 30.0
	elif hero == "nec" and SheetFX.has("nec_basic_hit"):   # 강령술사 평타: 보라 폭발
		pr.hit_fx = "nec_basic_hit"
		pr.hit_fx_r = 28.0
	pr.crit_ok = crit_ok
	if Game.al("tr_home") > 0:
		pr.home = atk_to
		pr.rehome = true
		pr.turn = 3.0
	var pierce_k := Game.av("tr_pierce") / 100.0
	if Game.al("tr_pierce") > 0:
		pr.pierce = 99
	var n_hit := [0]
	pr.hit_fn = func(e):
		var dd := dmg if n_hit[0] == 0 else dmg * pierce_k
		n_hit[0] += 1
		return e.take_hit(dd, magic, self, crit_ok and not shown, shown)
	var ex := pas == "cannon"
	var ex_r := 95.0 if Game.al("gc_boom") > 0 else 70.0
	var oc := pas == "overcharge"
	var oc_k := Game.av("sm_atk") / 100.0 if Game.al("sm_atk") > 0 else 0.5
	var boom := oc and buff.has("charged")
	var boom_r := Game.av("sm_big") if Game.al("sm_big") > 0 else 90.0
	if boom:
		buff.erase("charged")
	var rx := buff.has("volley") and Game.al("tr_rx") > 0
	var slows := buff.has("slowsong")
	var ang := a
	pr.on_hit = func(e):
		skills.on_basic_hit(e, dmg, ang)
		if slows and is_instance_valid(e):
			e.slow = maxf(e.slow, 1.5 if Game.al("bh_eslow") > 0 else 1.0)
		if ex:
			for x in skills._in(e.position, ex_r):
				if x != e:
					x.take_hit(dmg * 0.35, false, self, false)
			if SheetFX.has("gun_cannon_hit"):   # 핸드 캐논: 맞은 자리 폭발
				SheetFX.area(world.fx_layer, "gun_cannon_hit", e.position + Vector2(0, -16), ex_r, 0.4)
			else:
				FX.ring(world.fx_layer, e.position, ex_r, Color(1, 0.7, 0.3), 0.25)
		if rx:   # 폭발 화살: 가까울수록 40~80%
			for x in skills._in(e.position, 70):
				if x != e:
					var k := lerpf(0.8, 0.4, clampf(x.position.distance_to(e.position) / 70.0, 0, 1))
					x.take_hit(dmg * k, false, self, false)
			FX.ring(world.fx_layer, e.position, 60, Color(1, 0.6, 0.3), 0.25)
		if oc and is_instance_valid(e) and not e.dead:
			e.take_hit(float(stats.ap) * oc_k, true, self, false)
		if boom:
			var bk := 1.0 + (Game.av("sn_rp") / 100.0 if buff.has("bomb") else 0.0)   # 전술 지휘: 전략 폭격 중 과충전 폭발 피해 +
			for x in skills._in(e.position, boom_r):
				x.take_hit((4 + 0.8 * float(stats.ap)) * bk, true, self, false)
			if SheetFX.has("sni_overcharge_hit"):
				SheetFX.area(world.fx_layer, "sni_overcharge_hit", e.position, boom_r, 0.45)
			else:
				FX.ring(world.fx_layer, e.position, boom_r, Color(0.5, 0.85, 1), 0.4)


## 도끼 사냥꾼: 꿰뚫는 도끼를 던지고, 끝난 자리에 도끼가 떨어져요 (주우면 공속 +20%)
func _throw_axe(a: float) -> void:
	var pr := _shoot(a, (2 + float(stats.ad)) * (1.0 + Game.av("ba_heavy") / 100.0), false, "barb_bigaxe" if SheetFX.has("barb_bigaxe_proj") else "axe", 700.0)
	pr.max_dist = 400
	pr.pierce = 99
	pr.radius = 14
	pr.crit_ok = false
	pr.col = Color(0.85, 0.85, 0.9)
	pr.on_hit = func(e): e.slow = maxf(e.slow, 1.0)
	pr.on_end = func(at: Vector2): axes.append([at, 6.0])
	if SheetFX.has("barb_axe_hit"):
		pr.hit_fx = "barb_axe_hit"
		pr.hit_fx_r = 40.0


## 무기 끝 (투사체가 나가는 곳): [앞으로 거리, 땅에서 높이] — 활·총구·지팡이 끝·손끝
const MUZZLE := {"trk": [26.0, 30.0], "sni": [56.0, 30.0], "gun": [30.0, 28.0], "pri": [18.0, 52.0], "nec": [18.0, 52.0],
	"ele": [24.0, 34.0], "bard": [20.0, 30.0], "pal": [20.0, 34.0], "barb": [20.0, 30.0]}
## 자세 그림에서 잰 무기 끝 (8방향, 몸 자리 기준). 그림만 여기서 시작하고 맞는 자리는 그대로예요 (도구: nh_tips.gd)
const TIPS := {
	"sni": [[44, -24], [35, -6], [0, -12], [-35, -6], [-44, -24], [-38, -37], [4, -60], [37, -37]],
	"gun": [[36, -24], [33, -7], [-8, -7], [-33, -7], [-36, -24], [-31, -37], [7, -62], [30, -36]],
	"gun_cannon": [[30, -13], [21, -12], [14, -13], [-21, -12], [-31, -13], [-26, -20], [-18, -30], [25, -21]],
	"pri": [[52, -20], [48, 0], [-15, 2], [-48, 0], [-52, -20], [-45, -34], [10, -58], [45, -34]],
	"nec": [[54, -13], [42, 4], [2, 2], [-42, 4], [-54, -13], [-48, -36], [-3, -60], [48, -36]],
	"ele": [[32, -26], [32, -20], [0, -20], [-32, -20], [-32, -26], [-33, -28], [0, -44], [33, -28]],
	# 어비스 원정 새 캐릭터 (me_ + 무기)
	"me_staff": [[66, -15], [36, 9], [-24, 13], [-54, 5], [-66, -20], [-49, -50], [29, -71], [54, -45]],
	"me_skull": [[58, -13], [34, 6], [-33, 17], [-58, -2], [-57, -21], [-41, -47], [29, -64], [59, -35]],
	"me_ele": [[63, -15], [34, 8], [-23, 12], [-51, 4], [-63, -20], [-47, -48], [28, -68], [51, -44]],
	"me_sniper": [[51, -17], [30, 2], [14, 21], [-30, 2], [-51, -17], [-40, -40], [8, -69], [40, -40]],
	"me_sniper_sk": [[45, -9], [39, 7], [6, 19], [-39, 7], [-45, -9], [-47, -27], [29, -56], [47, -27]],   # 정조준·마법 탄환: 낮게 버티고 겨눈 총구
	"me_cannon": [[40, -14], [18, 0], [-12, 8], [-18, 0], [-40, -14], [-36, -33], [-24, -48], [36, -33]],
	"me_twin": [[41, -18], [28, -4], [0, 15], [-28, -4], [-41, -18], [-28, -37], [0, -50], [28, -37]],
	"me_bow": [[26, -21], [22, -11], [-1, 1], [-22, -11], [-26, -21], [-21, -32], [0, -51], [21, -32]]}
func _shoot(a: float, dmg: float, magic: bool, spr: String, speed: float) -> Projectile:
	var pr := Projectile.new()
	pr.world = world
	var mz: Array = MUZZLE.get(hero, [10.0, 16.0])
	pr.position = position + Vector2(cos(a), sin(a)) * float(mz[0])
	pr.lift = float(mz[1])
	var tp: Array = TIPS.get(hero + "_" + Game.build, TIPS.get(hero, []))
	if sprite.me_wep != "":
		tp = TIPS.get("me_" + sprite.me_wep, tp)
		if sprite._sk_key != "":   # 스킬 겨눔 자세가 따로 있는 무기
			tp = TIPS.get("me_%s_sk" % sprite.me_wep, tp)
	if not tp.is_empty():
		var ta := a if absf(angle_difference(a, face)) > PI / 3.0 else face   # 여러 발을 퍼뜨려 쏴도 모두 총구 한곳에서
		var v: Array = tp[posmod(int(round(ta / (PI / 4.0))), 8)]
		pr.lx = float(v[0]) - cos(a) * float(mz[0])
		pr.lift = sin(a) * float(mz[0]) - float(v[1])
	pr.vel = Vector2(cos(a), sin(a)) * speed
	pr.dmg = dmg
	pr.magic = magic
	pr.spr = spr
	pr.col = Color(0.75, 0.6, 1) if magic else Color(1, 0.85, 0.5)
	world.proj_layer.add_child(pr)
	return pr


func on_dealt(d: float) -> void:
	dealt += d


## 바바리안 공통 패시브 "피의 본능": 스킬·기본 공격이 적중하면 체력 10 + 최대 체력 3% 회복 (0.3초에 한 번 — 범위 공격으로 여러 명을 맞혀도 한 번)
## 증강: 피의 굶주림(br_vamp) 3% → 4·5·6%, 광기의 피(br_vamp2) 체력 50% 이하일 때 회복량 ×1.3·1.6·2
const VAMP_CD := 0.3
var _vamp_cd := 0.0
func barb_vamp() -> void:
	if hero != "barb" or dead or _vamp_cd > 0.0 or skills == null:
		return
	_vamp_cd = VAMP_CD
	if hp < float(stats.hp):
		skills.heal(vamp_amt())


## 피의 본능 한 번에 회복하는 양
func vamp_amt() -> float:
	var pct := Game.av("br_vamp") / 100.0 if Game.al("br_vamp") > 0 else 0.03
	var v := 10.0 + float(stats.hp) * pct
	if Game.al("br_vamp2") > 0 and hp <= float(stats.hp) * 0.5:
		v *= Game.av("br_vamp2")
	return v


## 생명력 흡수: 평타로 준 피해 × ls (웹판: src 'atk'일 때만)
func lifesteal(d: float) -> void:
	var ls := float(stats.get("ls", 0.0)) + (0.15 if buff.has("thirst") else 0.0) + (0.1 * blood_k() * blood_mul() if pas == "blood" else 0.0)
	if ls > 0 and d > 0 and not dead:
		hp = minf(stats.hp, hp + d * ls)


# ---------------------------------------------------------------- 스킬
func cast(i: int, aim: Vector2) -> void:
	if dead or not _dash.is_empty() or air != null or buff.has("stun"):
		return
	if buff.has("silence"):   # 침묵시키는 엘리트: 스킬·스펠 못 써요
		world.log_msg("침묵: 스킬을 쓸 수 없습니다", Color(0.7, 0.7, 0.85))
		return
	if i >= 4:
		if SPELLS_ON:
			_cast_spell(i, aim)
		return
	if not skill_unlocked(i):
		world.log_msg("%s: Lv %d에 해금됩니다." % [skill_def(i).n, DB.unl[i]], Color(0.66, 0.6, 0.53))
		return
	if skills.redirect(i, aim):
		return
	if cd[i] > 0:
		return
	var k := skill_def(i)
	var cost: float = round(float(k.get("mp", 0)) * (1.0 - 0.03 * Meta.up_r("mana")))   # 휘장 강화 '마나 절약'
	if buff.has("overflow") and Game.al("ea_rmis") > 0 and str(k.get("id", "")) == "arc_missile":
		cost = 0.0   # 넘치는 마나 증강
	if skills and skills.thrust_re > 0.0 and str(k.get("id", "")) == "dual_thrust":
		cost = 0.0   # 쌍검 섬광 찌르기: 한 번 더 쓰는 찌르기는 마나 없이 (재사용 대기가 다시 돈 첫 찌르기만 마나를 써요)
	if i == 0 and skills.sni_free:   # 저격 본능 Lv : 2
		cost = 0.0
	if mp < cost:
		FX.text_at(world.fx_layer, position + Vector2(0, -60), "마나 부족", Color(0.56, 0.7, 1), 14)
		return
	chan_break("스킬을 써서")
	if not _cw.is_empty() or sprite.leaping():   # 다른 스킬을 준비하는 중이거나 도약해서 떠 있는 중: 끝나면 바로 이어서 써요
		_cq = [i, aim, 0.5]
		return
	# 마을에도 훈련장 짚인형이 있어서 웹판처럼 스킬을 쓸 수 있어요 (웹판 castRaw: S.dummyAt)
	var kid := str(k.get("id", ""))
	var ct := CastT.time(self, kid)
	if kid == "trk_pierce" and buff.has("focus"):   # 집중 사격 중에는 모으지 않고 바로 쏴요
		ct = 0.0
	if i == 0 and skills.sni_free:
		ct = 0.0
	aim = skills.aim_at(kid, aim)
	face = (aim - position).angle()
	sprite.face = face
	sprite.play_skill(i, false, ct)
	Net.anim(1, i + ct * 0.1)   # 소수 자리 = 시전시간 (다른 사람 화면도 같은 박자로)
	if ct > 0.0 and CastT.T.has(kid):
		_cw = {"i": i, "aim": aim, "t": ct, "cost": cost}
		velocity = Vector2.ZERO
		sprite.moving = false
		if kid in ["sni_aim", "mag_bullet"]:
			skills._charge(Vector2.from_angle(face), ct)
		return
	_release(i, aim, cost)


## 서 있는 동안에도 휘두르던 평타는 그대로 맞아요
func _swing_out(dt: float) -> void:
	if _swing > 0.0:
		_swing -= dt
		if _swing <= 0.0:
			_land_attack()


## 시전 준비: 제자리에서 자세를 잡다가 시간이 되면 스킬이 나가요. 이동 명령은 남아 있어서 끝나면 이어서 걸어요
func _cast_tick(dt: float) -> void:
	velocity = Vector2.ZERO
	sprite.moving = false
	_swing_out(dt)
	_cw.t -= dt
	if _cw.t > 0.0:
		return
	var c := _cw
	_cw = {}
	_release(c.i, c.aim, c.cost)


## 스킬이 실제로 나가는 순간: 마나와 재사용 대기도 이때부터
func _release(i: int, aim: Vector2, cost: float) -> void:
	var k := skill_def(i)
	mp = maxf(0.0, mp - cost)
	cd[i] = skill_cd(i)
	if i == 0:
		skills.sni_free = false   # 이번 Q 가 또 초기화되면 아래에서 다시 켜져요
	face = (aim - position).angle()
	sprite.face = face
	world.dmg_tag = "QWER"[i] if i < 4 else ""
	var b0 := buff.duplicate()
	if mf:
		mf.before_cast(i)
	skills.casting = true
	skills.cast(i, aim)
	skills.casting = false
	var sid := str(k.get("id", ""))
	Sfx.skill(sid, position, 0.0, sprite.slam if sid == "glad_slam" else -1.0)
	world.dmg_tag = ""
	if mf:
		mf.on_cast(i, cost, aim)
	if Game.sv("buff") > 0.0:   # 스킬 강화 제단: 이 스킬로 새로 걸리거나 늘어난 버프 지속 +초
		for bk in buff.keys():
			if bk != "inv" and bk != "stealth" and float(buff[bk]) > float(b0.get(bk, 0.0)) + 0.05:
				buff[bk] = float(buff[bk]) + Game.sv("buff")


func _enemies_in(c: Vector2, r: float) -> Array:
	var out: Array = []
	for e in world.enemies():
		if not e.dead and e.position.distance_to(c) < r + e.radius and Height.area_hits(world.dungeon, c, e.position):
			out.append(e)
	return out


## 돌진: Skills.dash 가 넣은 정보대로 움직이며 경로의 적에게 피해
func _dash_tick(dt: float) -> void:
	var spd: float = _dash.get("spd", 900.0)
	var step := minf(_dash.left, spd * dt)
	var dir: Vector2 = _dash.dir
	var nxt := position + dir * step
	if not world.dungeon.walkable(nxt) or world.in_locked_boss(nxt):
		_end_dash()
		Height.step(self, world.dungeon, dir)   # 단 끝까지 돌진하면 뛰어내려요
		return
	velocity = dir * spd
	move_and_slide()
	if get_slide_collision_count() > 0:   # 벽 테두리에 부딪히면 돌진 끝
		_end_dash()
		Height.step(self, world.dungeon, dir)
		return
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
	_dash_fell = _dash.hit.filter(skills._fell).size()   # 돌진으로 쓰러뜨린 적 (각성 룬 투기장의 함성)
	var f: Callable = _dash.get("end", Callable())
	_dash = {}
	velocity = Vector2.ZERO
	if f.is_valid():
		f.call()


func _cast_spell(i: int, aim: Vector2) -> void:
	if cd[i] > 0:
		return
	var sp: Dictionary = SPELLS[i - 4]
	cd[i] = sp.cd
	if sp.id == "heal":
		var h: float = 15 + stats.hp * 0.1
		hp = minf(stats.hp, hp + h)
		FX.ring(world.fx_layer, position, 60, Color(0.5, 1, 0.6), 0.5)
		FX.text_at(world.fx_layer, position + Vector2(0, -60), "+%d" % int(h), Color(0.5, 1, 0.6), 15)
	elif sp.id == "clar":
		buff["clar"] = 10.0
		FX.ring(world.fx_layer, position, 60, Color(0.5, 0.7, 1), 0.5)
		FX.text_at(world.fx_layer, position + Vector2(0, -60), "총명", Color(0.6, 0.75, 1), 15)
	elif sp.id == "barr":
		Game.shield_add(self, float(stats.hp) * 0.4, 6.0)
		FX.ring(world.fx_layer, position, 60, Color(0.75, 0.85, 1), 0.5)
		FX.text_at(world.fx_layer, position + Vector2(0, -60), "방어막", Color(0.75, 0.85, 1), 15)
	elif sp.id == "dance":
		buff["dance"] = 8.0
		FX.ring(world.fx_layer, position, 60, Color(1, 0.6, 0.4), 0.5)
		FX.text_at(world.fx_layer, position + Vector2(0, -60), "검무", Color(1, 0.65, 0.45), 15)
	elif sp.id == "ghost":
		buff["ghost"] = 8.0
		FX.ring(world.fx_layer, position, 60, Color(0.7, 1, 0.9), 0.5)
		FX.text_at(world.fx_layer, position + Vector2(0, -60), "유체화", Color(0.7, 1, 0.9), 15)
	elif sp.id == "flash":
		# 마우스 조작: 커서 쪽 / 방향키 조작: 방향키 쪽 (world 가 정해서 넘겨줘요)
		var d := position.direction_to(aim) * minf(230.0, position.distance_to(aim))
		var dst := position + d
		while d.length() > 10 and not world.can_land(dst):   # 벽 속·닫힌 보스방 안팎으로는 못 가요
			d *= 0.85
			dst = position + d
		FX.burst(world.fx_layer, position, Color(1, 1, 0.7), 12, 120)
		position = dst
		reset_physics_interpolation()   # 순간이동은 보간 없이 바로
		path = PackedVector2Array()


## 화면에 보여 줄 버프 목록 (HUD·멀티로 보내기)
func buff_list() -> Array:
	return Buffs.list_for(buff, shield, {"res": res_n, "gale": gale_n, "br_as": br_as_n, "crit_next": crit_n})


func drink(i: int) -> void:
	if pots[i] <= 0 or dead or pot_cd[i] > 0.0:
		return
	pots[i] -= 1
	pot_cd[i] = POT_CD
	Sfx.play("potion")
	if i == 0:
		hp = minf(stats.hp, hp + stats.hp * 0.4)
		FX.text_at(world.fx_layer, position + Vector2(0, -60), "체력 물약", Color(1, 0.45, 0.45), 14)
	else:
		mp = minf(stats.mp, mp + stats.mp * 0.5)
		FX.text_at(world.fx_layer, position + Vector2(0, -60), "마나 물약", Color(0.5, 0.65, 1), 14)


# ---------------------------------------------------------------- 피해·성장
## 5막 추위가 쌓이는 양
## 기본 공격: 일반 2 · 엘리트 5 · 중간보스·액트보스 10
## 특수 공격·패턴: 엘리트 7 · 중간보스·액트보스 15 (일반 몹은 그대로 2)
func _cold_amt(src: Node) -> float:
	if cold_force > 0.0:
		return cold_force
	if src is Enemy:
		if src.boss != "":
			return 15.0 if pat_hit else 10.0
		if not src.elite.is_empty():
			return 7.0 if pat_hit else 5.0
	return 2.0


## 5막 추위를 피해 없이 더해요 (엘리트 속박·기절 같은 디버프가 걸릴 때)
func chill(v: float) -> void:
	if dead or buff.has("inv") or Practice.god:
		return
	if world.has_method("cold_map") and world.cold_map():
		cold += v


func take_hit(raw: float, magic: bool, src: Node) -> void:
	if Practice.god:   # 테스트 서버: 무적
		return
	if dead or buff.has("inv") or (not _dash.is_empty() and _dash.get("inv", false)):
		return
	_calm = 0.0   # 보호막 수련: 보호막이 막아 줘도 맞은 걸로 쳐요 (8초 동안 안 맞아야 다시 차요)
	if world.has_method("cold_map") and world.cold_map():   # 5막: 맞으면 추위 (같은 적은 0.5초에 한 번). 양은 _cold_amt
		var ck := src.get_instance_id() if src != null else 0
		var now := Time.get_ticks_msec() / 1000.0
		if now - float(_chit.get(ck, -9.0)) >= 0.5:
			_chit[ck] = now
			cold += _cold_amt(src)
	var ar: float = stats.ar
	if pas == "grit":   # 투지: 주변 적 1명마다 방어력 +2 (최대 +10)
		ar += 2.0 * mini(5, skills._in(position, 200).size())
	var d := raw * DB.armor_mul(ar, magic)
	if buff.has("iron"):
		d *= 0.65 if Game.al("gl_wdr") > 0 else 0.8
	if buff.has("guard"):
		skills._aw_n += 1   # 각성 룬 응징의 방패
		d *= 1.0 - (Game.av("pl_wdr") / 100.0 if Game.al("pl_wdr") > 0 else 0.3)
	# 가시 방어막: 방어막이 남아 있으면 때린 적에게 마법 피해
	if shield > 0 and Game.al("ph_wthorn") > 0 and src is Enemy and not src.dead:
		src.take_hit(float(stats.ap) * Game.av("ph_wthorn") / 100.0, true, self, false)
	if buff.has("arcsh"):
		mp = minf(stats.mp, mp + 2.0)
	if buff.has("pguard") and Net.online:   # 성기사가 20%를 대신 받아요
		Net.help(pg_by, "pgshare", d * 0.2)
		d *= 0.8
	d = maxf(0.1, round(d * 10.0) / 10.0)
	if shield > 0:
		var ab := minf(shield, d)
		shield -= ab
		d -= ab
		if skills.bone_left > 0:
			skills.bone_left = maxf(0.0, skills.bone_left - ab)
			if skills.bone_left <= 0 and buff.has("bone"):
				buff.erase("bone")   # 본 쉴드가 깨지면 뼛조각이 주변에 피해
				if is_instance_valid(skills.bone_fx):
					skills.bone_fx.queue_free()
				SheetFX.area(world.fx_layer, "nec_bone_break", position, 130.0, 0.5, true, 0.9)
				for e in skills._in(position, 130):
					e.take_hit(2 + 0.4 * float(stats.ap), true, self, false)
					if Game.al("nm_bjail") > 0:
						e.stun = maxf(e.stun, 0.8)
				FX.burst(world.fx_layer, position, Color(0.92, 0.9, 0.8), 20, 220)
	hp -= d
	if mf:   # 신화: 맞으면 회복·끈기, 쓰러질 피해 버티기
		mf.on_hurt(d)
	if d > 0 and src is Enemy and not src.elite.is_empty() and not src.dead:   # 엘리트 접두어: 흡혈·냉기
		src.elite_hit(self, d)
	var th := float(stats.get("th", 0.0))
	if th > 0 and src is Enemy and not src.dead and src.position.distance_to(position) < 220:
		src.take_hit(d * th, false, null, false)
	var thf := float(stats.get("thf", 0.0))   # 고정 피해 반사 (징 박힌 방패): 맞을 때마다 방어력 무시 고정 피해
	if thf > 0 and src is Enemy and not src.dead and src.position.distance_to(position) < 220:
		src.take_hit(thf, false, null, false, false, true)
	sprite.hurt = 0.15
	if d > 0.0:   # 타격감: 맞은 반대쪽으로 몇 픽셀 밀림 (경직은 없어요) + 화면 가장자리 붉게
		if src is Node2D and is_instance_valid(src):
			_push = (_push + (position - (src as Node2D).position).normalized() * 5.0).limit_length(10.0)
		_hurt_a = maxf(_hurt_a, clampf(d / float(stats.hp) * 4.0, 0.18, 0.5))
		_hurt_fx()
	Sfx.play("player_hurt", position)
	FX.text_at(world.fx_layer, position + Vector2(0, -50), ("%.1f" % d) if d < 10 else str(int(d)), Color(1, 0.42, 0.36), 15)
	if hp <= 0:
		_fall()


## 응징의 방패 Lv : 2: 아군 대신 받는 피해 (그 아군의 방어력으로 이미 줄었어요. 내 수호 감소와 보호막은 적용돼요)
func share_hit(v: float) -> void:
	if dead or buff.has("inv") or Practice.god:
		return
	_calm = 0.0
	skills._aw_n += 1   # 대신 받을 때도 방패의 피해가 커져요
	if buff.has("guard"):
		v *= 1.0 - (Game.av("pl_wdr") / 100.0 if Game.al("pl_wdr") > 0 else 0.3)
	var ab := minf(shield, v)
	shield -= ab
	v -= ab
	if v > 0.0:
		FX.text_at(world.fx_layer, position + Vector2(18, -44), ("%.1f" % v) if v < 10 else str(int(v)), Color(1, 0.75, 0.45), 12)
		lose_hp(v)


## 방어력·보호막을 무시하고 체력만 깎는 피해 (가시 돋친 적·독·용암·창살). hp 를 바깥에서 직접 빼지 말고 이걸 써요:
## 직접 빼면 0 밑으로 내려가도 쓰러지지 않고 음수로 살아 있었어요
func lose_hp(v: float) -> void:
	if dead or Practice.god:
		return
	hp -= v
	if hp <= 0:
		if mf:   # 신화: 쓰러질 피해 버티기
			mf.on_hurt(v)
		if hp <= 0:
			_fall()


## 체력이 0 이하: 불사의 각인이 있으면 버티고, 아니면 쓰러져요
func _fall() -> void:
	if dead:
		return
	if Game.tut:   # 튜토리얼: 쓰러지지 않아요
		hp = 1.0
		return
	if Meta.up_r("undying") > 0 and not Game.undy:   # 휘장 강화 '불사의 각인': 원정당 1번
		Game.undy = true
		hp = maxf(1.0, stats.hp * 0.3)
		buff["inv"] = 2.0
		FX.ring(world.fx_layer, position, 80, Color(1, 0.85, 0.42), 0.8)
		FX.burst(world.fx_layer, position, Color(1, 0.85, 0.42), 40, 260)
		world.log_msg("불사의 각인: 쓰러지기 직전에 되살아났습니다", Color(1, 0.85, 0.42))
		return
	hp = 0
	dead = true
	_cw = {}
	_cq = []
	sprite.modulate = Color(0.5, 0.5, 0.5, 0.7)
	died.emit()


## 맞을 때 화면 가장자리 붉은 번쩍임 (가운데는 투명)
var _push := Vector2.ZERO
var _hurt_a := 0.0
var _hurt_rect: TextureRect
func _hurt_fx() -> void:
	if _hurt_rect == null or not is_instance_valid(_hurt_rect):
		var cl := CanvasLayer.new()
		cl.layer = 5
		add_child(cl)
		var g := Gradient.new()
		g.set_offset(0, 0.55)
		g.set_color(0, Color(0.85, 0.05, 0.05, 0.0))
		g.set_offset(1, 1.0)
		g.set_color(1, Color(0.85, 0.05, 0.05, 0.85))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 1.0)
		gt.width = 128
		gt.height = 128
		_hurt_rect = TextureRect.new()
		_hurt_rect.texture = gt
		_hurt_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_hurt_rect.stretch_mode = TextureRect.STRETCH_SCALE
		_hurt_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_hurt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cl.add_child(_hurt_rect)
	_hurt_rect.modulate.a = _hurt_a
	_hurt_rect.visible = _hurt_a > 0.01


func cloaked() -> bool:
	return buff.has("cloak")


func gain_xp(v: float) -> void:
	if lv >= DB.lvmax:
		return
	xp += v * (1.0 + float(stats.get("xpm", 0.0)))   # 룬 학자
	while lv < DB.lvmax and xp >= float(DB.xpn[lv - 1]):
		xp -= float(DB.xpn[lv - 1])
		lv += 1
		calc()
		hp = stats.hp
		mp = stats.mp
		leveled.emit(lv)


func xp_need() -> float:
	return float(DB.xpn[mini(lv - 1, DB.xpn.size() - 1)])


## 독침 전갈에게 맞으면: 3초 동안 0.5초마다 d 피해
func poison(d: float) -> void:
	pois_t = 3.0
	pois_d = maxf(0.01, d)
