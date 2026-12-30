class_name Buffs
extends RefCounted
## 버프·디버프 표시용 이름·설명·아이콘 순서 (아이콘 그림: art/ui/buffs.png, tools/sprite/buff_icons.gd 로 만들어요)
## 키 → [이름, 설명, 좋은 것?]. ORDER 순서가 아이콘 시트 칸 순서예요 (8칸씩 줄).

const ORDER := [
	"inv", "shield", "guard", "iron", "bone", "arcsh", "haste", "swift",
	"wms", "ghost", "vigor", "res", "slowsong", "dance", "clar", "overflow",
	"thirst", "frenzy", "br_as", "axe", "gale", "crit_next", "extra_shot", "volley",
	"focus", "rainas", "barrage", "bomb", "charged", "cmd", "whirl", "cloak",
	"stun", "root", "silence", "confuse", "blind", "curse", "chill", "hazslow",
	"m_p8", "m_p9", "pguard",
]

const DEF := {
	"inv": ["무적", "피해를 받지 않습니다", true],
	"shield": ["보호막", "보호막이 먼저 피해를 받습니다", true],
	"guard": ["수호", "받는 피해가 줄어듭니다", true],
	"iron": ["강철 의지", "받는 피해 20% 감소", true],
	"bone": ["본 쉴드", "뼈 방패가 피해를 막습니다", true],
	"arcsh": ["매직 쉴드", "보호막이 피해를 막고, 맞을 때마다 마나를 회복합니다", true],
	"haste": ["가속", "공격 속도가 빨라집니다", true],
	"swift": ["질주", "이동 속도 증가 (핵심 룬)", true],
	"wms": ["잔상 질주", "이동 속도 증가", true],
	"ghost": ["유체화", "이동 속도 +60%", true],
	"vigor": ["활력의 선율", "공격 속도·시전속도 증가", true],
	"res": ["공명", "중첩당 보호막·회복량 증가", true],
	"slowsong": ["느림의 선율", "피해를 줄 때 적을 둔화", true],
	"dance": ["검무", "주는 피해 +20%", true],
	"clar": ["총명", "마나 재생 +10/초, 스킬 피해 일부 마나 흡수", true],
	"overflow": ["오버플로우", "공격력·주문력 증가", true],
	"thirst": ["피의 갈증", "공격 속도·생명력 흡수 증가", true],
	"frenzy": ["광란", "공격 속도 +25%", true],
	"br_as": ["광포", "중첩당 공격 속도 +3%", true],
	"axe": ["도끼 줍기", "공격 속도 +20%", true],
	"gale": ["칼바람", "중첩당 공격 속도 +10% · 기본 공격이 적중하면 섬광 찌르기 대기시간 -0.5초", true],
	"crit_next": ["잔상", "다음 기본 공격이 치명타", true],
	"extra_shot": ["추가 화살", "다음 기본 공격에 화살 1발 추가", true],
	"volley": ["집중 사격", "기본 공격에 추가타", true],
	"focus": ["집중 사격", "관통 사격 재사용 대기시간 감소", true],
	"rainas": ["화살비", "화살비 안에서 공격 속도 증가", true],
	"barrage": ["탄막", "주변 적 모두에게 계속 사격", true],
	"bomb": ["전략 폭격", "주변 적에게 폭격", true],
	"charged": ["과충전", "다음 기본 공격이 마법 폭발", true],
	"cmd": ["지휘", "소환수가 내가 친 적을 노립니다", true],
	"whirl": ["회오리", "주변에 계속 피해", true],
	"cloak": ["은신", "적이 나를 알아채지 못합니다", true],
	"m_p8": ["세계수의 자애", "이동 속도·공격 속도 +15%", true],
	"m_p9": ["생명수", "주는 피해 +30%", true],
	"pguard": ["응징의 방패", "받는 피해의 20%를 성기사가 대신 받습니다", true],
	"stun": ["기절", "움직일 수 없습니다", false],
	"root": ["속박", "움직일 수 없습니다 (공격·스킬은 가능)", false],
	"silence": ["침묵", "스킬·스펠을 쓸 수 없습니다", false],
	"confuse": ["혼란", "방향키가 반대로 움직입니다", false],
	"blind": ["실명", "기본 공격 피해 0", false],
	"curse": ["저주", "받는 회복 절반", false],
	"chill": ["냉기", "이동 속도 감소", false],
	"hazslow": ["둔화", "함정 위: 이동 속도 감소", false],
}

const CELL := 32
static var _tex: Texture2D = null


static func tex() -> Texture2D:
	if _tex == null and ResourceLoader.exists("res://art/ui/buffs.png"):
		_tex = load("res://art/ui/buffs.png")
	return _tex


static func region(key: String) -> Rect2:
	var i := ORDER.find("guard" if key == "pguard" else key)   # 수호와 같은 그림
	if i < 0:
		return Rect2()
	return Rect2((i % 8) * CELL, (i / 8) * CELL, CELL, CELL)


## 한 캐릭터의 버프 목록: [[키, 남은 초(-1 = 시간 없음), 스택(0 = 없음)], ...] (좋은 것 먼저)
## who: Player / Merc / Ghost 처럼 buff 사전이 있는 것. extra: 스택 같은 덧붙일 정보 {키: 스택}
static func list_for(buff: Dictionary, shield: float = 0.0, stacks: Dictionary = {}) -> Array:
	var good: Array = []
	var bad: Array = []
	for k in buff:
		var key := str(k)
		if not DEF.has(key):
			continue
		var t := float(buff[k])
		var e := [key, -1.0 if t >= 90.0 else t, int(stacks.get(key, 0))]
		if DEF[key][2]:
			good.append(e)
		else:
			bad.append(e)
	if shield > 0.5 and not buff.has("bone") and not buff.has("arcsh"):
		good.append(["shield", -1.0, int(shield)])
	return bad + good   # 나쁜 것을 앞(왼쪽)에 두어 눈에 잘 띄게


## 멀티로 보낼 짧은 목록: [[아이콘 번호, 남은 초 ×10], ...] 최대 10개
static func pack(lst: Array) -> Array:
	var out: Array = []
	for e in lst:
		if out.size() >= 10:
			break
		out.append([ORDER.find(str(e[0])), int(round(float(e[1]) * 10.0)), int(e[2])])
	return out


static func unpack(a: Array) -> Array:
	var out: Array = []
	for q in a:
		if q is Array and q.size() >= 3 and int(q[0]) >= 0 and int(q[0]) < ORDER.size():
			out.append([ORDER[int(q[0])], float(q[1]) / 10.0, int(q[2])])
	return out


## 캐릭터 머리 위 작은 아이콘 줄 (ci: 그릴 CanvasItem, 가운데 아래 기준 at)
static func draw_row(ci: CanvasItem, at: Vector2, lst: Array, sz: float = 18.0, font: Font = null) -> void:
	var t := tex()
	if t == null or lst.is_empty():
		return
	var n := mini(lst.size(), 8)
	var gap := 2.0
	var x0 := at.x - (n * sz + (n - 1) * gap) / 2.0
	for i in n:
		var e: Array = lst[i]
		var r := Rect2(x0 + i * (sz + gap), at.y - sz, sz, sz)
		var good: bool = DEF[str(e[0])][2]
		ci.draw_rect(r.grow(1), Color(0.35, 0.8, 0.45) if good else Color(0.9, 0.3, 0.25))
		ci.draw_texture_rect_region(t, r, region(str(e[0])))
		var left := float(e[1])
		if left >= 0.0 and left < 3.0:   # 곧 끝나요: 깜빡임 대신 어둡게 덮어 남은 양 보여 주기
			ci.draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * (1.0 - left / 3.0))), Color(0, 0, 0, 0.45))
		if font and int(e[2]) > 1 and str(e[0]) != "shield":
			ci.draw_string_outline(font, r.position + Vector2(r.size.x - 7, r.size.y), str(e[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0, 0, 0))
			ci.draw_string(font, r.position + Vector2(r.size.x - 7, r.size.y), str(e[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
