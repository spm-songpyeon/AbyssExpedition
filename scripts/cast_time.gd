extends RefCounted
## 시전시간: 스킬을 누르고 실제로 나갈 때까지 (초). 그동안 제자리에서 자세를 잡아요.
## 공격력 영웅은 공격 속도로, 주문력 영웅은 시전속도 증가로 짧아져요: 시전시간 ÷ (1 + 보너스)
## 구르기·은폐·방어 버프처럼 급할 때 쓰는 스킬은 바로 나가요 (여기에 없으면 0초).
## class_name 을 쓰면 PC판 뼈대가 바뀌어서 preload 로만 써요.

const T := {
	# 검투사 (대지 분쇄는 뛰어올랐다가 내려찍는 INNER)
	"glad_spin": 0.15, "glad_charge": 0.12, "dual_thrust": 0.1, "dual_dance": 0.12, "dual_storm": 0.25,
	# 추적자
	"trk_rain": 0.25, "trk_pierce": 0.2, "trk_snare": 0.2,
	# 저격수
	"sni_aim": 0.25, "sni_mine": 0.15, "mag_carpet": 0.4, "mag_bullet": 0.25, "mag_mine": 0.15, "mag_turret": 0.2, "sni_bomb": 0.4,
	# 성직자
	"pri_heal": 0.25, "pri_shield": 0.2, "pri_save": 0.2, "jdg_spear": 0.2, "jdg_brand": 0.25, "jdg_purge": 0.2, "jdg_wrath": 0.45,
	# 강령술사
	"nec_breath": 0.2, "nec_rot": 0.2, "nec_lances": 0.35, "nec_skel": 0.3, "nec_rite": 0.3, "nec_banshee": 0.45, "nec_hell": 0.5,
	# 바바리안
	"barb_cleave": 0.18, "barb_leap": 0.12, "barb_whirl": 0.2, "axe_boom": 0.18, "axe_storm": 0.25,
	# 건슬링거
	"gun_spray": 0.15, "gun_shell": 0.2, "gun_recoil": 0.1, "gun_flash": 0.18, "gun_cannon": 0.45, "gun_barrage": 0.25,
	# 성기사
	"pal_throw": 0.2, "pal_taunt_h": 0.2, "pal_bash_h": 0.12, "pal_judge_h": 0.4, "pal_flail": 0.2, "pal_bash": 0.12, "pal_judge_g": 0.4,
	# 바드
	"bard_vigor": 0.2, "bard_chord": 0.2, "bard_slow": 0.2, "bard_choir": 0.4, "dis_tune": 0.2, "dis_chord": 0.2, "bard_sonic": 0.2,
	# 원소술사
	"ele_fire": 0.2, "ele_frost": 0.2, "ele_chain": 0.2, "ele_meteor": 0.35, "arc_missile": 0.15, "arc_crush": 0.2,
}
## 이미 스킬 안에 준비 시간이 있던 것: 이 시간도 똑같이 짧아져요 (그동안 움직일 수 있는 것은 전과 같아요)
const INNER := {"glad_slam": 0.45, "dis_finale": 1.5}
const CS_MAX := 0.6

## 주문력 영웅·빌드인가 (시전속도 증가로 짧아져요). 나머지는 공격력 영웅 (공격 속도)
static func is_ap(hero: String, build: String) -> bool:
	return hero in ["pri", "nec", "bard", "ele", "pal"] or (hero == "sni" and build == "mag")


static func base(id: String) -> float:
	return float(T.get(id, INNER.get(id, 0.0)))


## 시전시간을 나누는 수 (1 이상). 공격력 영웅: 늘어난 공격 속도만큼 / 주문력 영웅: 시전속도 증가만큼 (최대 60%)
static func speed(p: Node) -> float:
	if is_ap(p.hero, p.nbr):
		return 1.0 + minf(CS_MAX, float(p.stats.get("cs", 0.0)) + (0.2 if p.buff.has("vigor") else 0.0))
	var r: float = 1.0 / p._attack_interval() / float(p.def["as"]) * float(p.stats.get("as0", p.stats["as"])) / float(p.stats["as"])   # 레벨로 오른 공격 속도는 빼고
	if p.pas == "cannon":   # 핸드 캐논은 빌드 자체가 느려서, 그 느린 만큼은 빼고 늘어난 것만 봐요
		r /= float(p.CANNON_AS)
	return maxf(1.0, r)


static func time(p: Node, id: String) -> float:
	var b := base(id)
	if b <= 0.0:
		return 0.0
	if id == "glad_slam":   # 증강: 선딜레이 감소
		b *= 1.0 - Game.av("gl_rw") / 100.0
	return b / speed(p)


## 스킬 설명에 붙는 글 (없으면 "즉시")
static func text(p: Node, id: String) -> String:
	var b := base(id)
	if b <= 0.0:
		return "시전 즉시"
	var t := time(p, id)
	return "시전 %.2f초" % t if absf(b - t) < 0.005 else "시전 %.2f초 (기본 %.2f)" % [t, b]


## 용병: 스킬을 쓰면 이만큼 자세를 잡아요 (그동안 안 움직이고 평타도 안 쳐요)
static func merc_time(m: Node, id: String) -> float:
	var s := 1.0
	if is_ap(m.h, str(m.bdef().get("id", ""))):
		s = 1.0 + minf(CS_MAX, float(m.stats.get("cs", 0.0)) + (0.2 if m.buff.has("haste") else 0.0))
	else:
		s = maxf(1.0, float(m.stats.get("as0", m.stats["as"])) * (1.6 if m.buff.has("haste") else 1.0) / float(DB.heroes[m.h]["as"]))
	return base(id) / s
