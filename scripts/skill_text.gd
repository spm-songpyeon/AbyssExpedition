class_name SkillText
## 스킬 설명 글: 피해 공식, 그리고 지금 능력치로 계산한 실제 숫자


## "피해: 6 + 주문력 90%" 한 줄 (피해 없는 스킬은 빈 글). 끝에 줄바꿈 포함.
static func dmg_line(k: Dictionary, stats: Dictionary = {}) -> String:
	if not k.has("b"):
		return more_line(str(k.get("id", "")), stats)
	var st := "주문력" if str(k.st) == "ap" else "공격력"
	var s := "피해: %s + %s %d%%" % [_n(float(k.b)), st, int(round(float(k.sc) * 100))]
	if k.has("b2"):
		s += " + %s + 공격력 %d%%" % [_n(float(k.b2)), int(round(float(k.sc2) * 100))]
	if not stats.is_empty():
		var v := float(k.b) + float(k.sc) * float(stats.get(str(k.st), 0)) + float(k.get("b2", 0)) + float(k.get("sc2", 0)) * float(stats.ad)
		s += "  →  [color=#ffd27a]%s[/color]" % _n(v)
		if k.has("hits"):
			s += " × %d번" % int(k.hits)
	return s + "\n"


## 피해 줄이 없는 스킬(소환·회복·보호막)의 지금 실제 숫자: [이름, 기본, 주문력 배율, 최대 체력 배율, 최대 마나 배율, 더해지는 능력치, 증강(%)]
const MORE := {
	"nec_skel": [["화살 1발", 0.0, 0.45, 0.0, 0.0, "pet", "ns_pow"], ["해골 체력", Skills.SKEL_HP0, 0.0, Skills.SKEL_HP, 0.0, "", ""]],
	"nec_rite": [["소환수 회복", 10.0, 1.0, 0.0, 0.0, "", ""], ["내 체력", 0.0, 0.0, 0.2, 0.0, "healp", ""]],
	"nec_banshee": [["공격 1번", 0.0, 0.5, 0.0, 0.0, "pet", "ns_pow"]],
	"nec_hell": [["공격 1번", 0.0, 0.6, 0.0, 0.0, "pet", "ns_pow"], ["정령 체력", Skills.HELL_HP0, 0.0, Skills.HELL_HP, 0.0, "", ""]],
	"nec_bone": [["보호막", 0.0, 0.8, 0.15, 0.0, "", "nm_bsh"], ["깨질 때 피해", 2.0, 0.4, 0.0, 0.0, "", ""]],
	"pri_heal": [["체력", 30.0, 0.8, 0.0, 0.0, "healp", ""], ["마나", 0.0, 0.0, 0.0, Skills.PRI_MP, "", "ph_qmp"]],
	"pri_shield": [["보호막", 20.0, 1.0, 0.0, 0.0, "shp", "ph_wsh"]],
	"bard_chord": [["내 보호막", 0.0, 0.8, 0.12, 0.0, "shp", "bh_wsh"]],
}

static func more_line(id: String, stats: Dictionary) -> String:
	if stats.is_empty() or not MORE.has(id):
		return ""
	var out := PackedStringArray()
	for m in MORE[id]:
		var v: float = m[1] + m[2] * float(stats.ap) + m[3] * float(stats.hp) + m[4] * float(stats.mp)
		var up: float = float(stats.get(m[5], 0.0)) if m[5] != "" else 0.0
		var au: float = Game.av(m[6]) / 100.0 if m[6] != "" and Game.al(m[6]) > 0 else 0.0
		v *= (1.0 + up + au) if m[5] == "pet" else (1.0 + up) * (1.0 + au)
		out.append("%s [color=#ffd27a]%s[/color]" % [m[0], _n(v)])
	return "지금: " + " · ".join(out) + "\n"


static func _n(v: float) -> String:
	return str(int(round(v))) if absf(v - round(v)) < 0.05 else "%.1f" % v
