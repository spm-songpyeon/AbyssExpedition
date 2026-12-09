class_name SkillText
## 스킬 설명 글: 피해 공식, 그리고 지금 능력치로 계산한 실제 숫자


## "피해: 6 + 주문력 90%" 한 줄 (피해 없는 스킬은 빈 글). 끝에 줄바꿈 포함.
static func dmg_line(k: Dictionary, stats: Dictionary = {}) -> String:
	if not k.has("b"):
		return ""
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


static func _n(v: float) -> String:
	return str(int(v)) if absf(v - round(v)) < 0.05 else "%.1f" % v
