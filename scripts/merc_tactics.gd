extends RefCounted
## 용병 스킬 설정: 어떤 스킬을, 누구에게, 언제 쓸지 유저가 직접 정해요 (창은 merc_set_win.gd, 쓰는 곳은 merc.gd)
## 안 정한 스킬은 '알아서' (예전 방식 그대로)예요. 정한 것은 영웅·빌드·스킬마다 Meta.data.tac 에 남아서 다음 원정에도 이어져요.
## 참고: 파이널 판타지 12 갬빗(체력 몇 % · 적 몇 명), 드래곤 에이지 전술(몇 명에게 둘러싸임 · 엘리트 이상), 테일즈 오브 어라이즈 작전(미리 만든 작전 + 고쳐 쓰기)
## (class_name 을 쓰면 PC판 뼈대가 바뀌어서 preload 로 불러요. Merc 이름도 여기서는 쓰지 않아요: 서로 부르면 꼬여요)
##
## 설정 한 칸 (없거나 {} = 알아서)
##   m  "set" 직접 정함 / "off" 쓰지 않음
##   tn te tb  일반 · 엘리트 · 보스(중간보스 포함) 상대로 쓸지
##   nn  일반: 그 자리에 적이 N명 이상 모였을 때만 (0 = 상관없음)
##   eh  엘리트 체력 N% 이하일 때만      bh  보스 체력 N% 이하일 때만
##   bp  보스: 0 언제나 / 1 공격 패턴을 쓸 때만 / 2 패턴이 없는 틈에만
##   hp hw  체력 N% 이하 (hw = 누구를 살필지, 더해서 여럿: 1 나 + 2 이 용병 + 4 다른 용병. 소환수는 아군으로 세지 않아요)
##   an  그렇게 다친 아군이 N명 이상일 때만 (회복·보호막 스킬만)
##   sn sw  적 N명 이상에게 둘러싸임 (sw 0 나 · 1 이 용병)
##   mp  용병 마나가 N% 이상 남았을 때만
##   any 체력·둘러싸임을 둘 다 켰을 때: 0 둘 다 맞아야 / 1 하나만 맞아도

const Height := preload("res://scripts/height.gd")
const R_SUR := 180.0     # '둘러싸였다'고 보는 거리
const R_GROUP := 200.0   # '모였다'고 보는 거리 (노리는 적 둘레)
const R_FIGHT := 450.0   # 회복·보호막처럼 노리는 적이 없는 스킬: 이 안에서 싸우는 적을 봐요
const AIMED := ["at", "shot", "fan", "cone", "turret"]   # 적 하나를 노리고 쓰는 스킬
const HELP := {"heal": 9999.0, "save": 9999.0, "shield": 320.0, "choir": 400.0}   # 아군을 돕는 스킬과 닿는 거리 (merc.gd _try 와 같은 값)
const LIM := {"nn": [0, 10], "eh": [0, 95], "bh": [0, 95], "bp": [0, 2], "hp": [0, 95], "hw": [1, 7], "an": [1, 4], "sn": [0, 10], "sw": [0, 1], "mp": [0, 95], "any": [0, 1], "tn": [0, 1], "te": [0, 1], "tb": [0, 1]}

static var rev := 0      # 설정이 바뀔 때마다 +1 (용병이 다시 읽어요)


static func key(h: String, b: String, i: int) -> String:
	return "%s/%s/%d" % [h, b, i]


static func of(h: String, b: String, i: int) -> Dictionary:
	var t = Meta.data.get("tac", {})
	var d = t.get(key(h, b, i)) if t is Dictionary else null
	return clean(d) if d is Dictionary else {}


## 저장 파일에서 읽은 값은 소수라서 정수로 바꾸고, 이상한 값은 범위 안으로
static func clean(d: Dictionary) -> Dictionary:
	var m := str(d.get("m", ""))
	if m != "set" and m != "off":
		return {}
	var o := {"m": m}
	for k in LIM:
		o[k] = clampi(int(d.get(k, 1 if k in ["tn", "te", "tb"] else 0)), LIM[k][0], LIM[k][1])
	return o


static func put(h: String, b: String, i: int, d: Dictionary) -> void:
	if not Meta.data.get("tac") is Dictionary:
		Meta.data["tac"] = {}
	if str(d.get("m", "")) == "":
		Meta.data.tac.erase(key(h, b, i))
	else:
		Meta.data.tac[key(h, b, i)] = clean(d)
	rev += 1


## '직접 정하기'를 처음 눌렀을 때의 값: 지금까지 알아서 쓰던 기준과 같아요
static func start(kind: String) -> Dictionary:
	var d := clean({"m": "set"})
	match kind:
		"heal": d.merge({"hp": 75, "hw": 7}, true)
		"save": d.merge({"hp": 30, "hw": 7}, true)
		"pray": d.merge({"hp": 30, "hw": 2}, true)
		"guard": d.merge({"hp": 75, "hw": 2}, true)
		"evade": d.merge({"hp": 70, "hw": 2}, true)
		"selfsh": d.merge({"hp": 90, "hw": 2}, true)
	return d


## 빠른 설정: [이름, 바꾸는 값]
static func quick(ai: Dictionary) -> Array:
	if helps(ai):   # 회복·보호막: 아군(나·이 용병·다른 용병)을 살펴요
		return [["아군이 다쳤을 때", {"hp": 70, "hw": 7}], ["아군이 위급할 때", {"hp": 35, "hw": 7}], ["여럿이 다쳤을 때", {"hp": 80, "hw": 7, "an": 2}],
			["내가 다쳤을 때", {"hp": 60, "hw": 1}], ["보스전에서만", {"tn": 0, "te": 0, "tb": 1, "hp": 75, "hw": 7}]]
	var out := [["강한 적에게만", {"tn": 0, "te": 1, "tb": 1}], ["보스에게만", {"tn": 0, "te": 0, "tb": 1}]]
	if ai.has("stun"):
		out.append(["보스 패턴 끊기", {"tn": 0, "te": 0, "tb": 1, "bp": 1}])
	out.append(["적이 몰렸을 때", {"sn": 3, "sw": 1}])
	out.append(["내가 위급할 때", {"hp": 40, "hw": 1}])
	return out


static func helps(ai: Dictionary) -> bool:
	return HELP.has(str(ai.get("k", "")))


# ------------------------------------------------------------------ 글
## '알아서'일 때 어떻게 쓰는지 (merc.gd _try 와 같은 기준)
static func auto_txt(ai: Dictionary, i: int) -> String:
	match str(ai.get("k", "")):
		"aoe": return "용병 주변에 적이 2명 이상이면 바로 시전합니다." if i == 3 else "용병 주변에 적이 1명이라도 있으면 바로 시전합니다."
		"at", "shot", "fan", "cone": return "노리는 적이 사거리에 들어오면 바로 시전합니다."
		"heal": return "아군 중 누구든 체력이 75% 아래로 내려가면 시전합니다."
		"shield", "choir": return "싸움이 시작되면 바로 시전합니다."
		"selfsh": return "싸우는 중에 용병의 체력이 90% 아래면 시전합니다."
		"save": return "아군 중 누구든 체력이 30% 아래로 내려가면 시전합니다."
		"pray": return "싸우는 중에 용병의 체력이 30% 아래면 시전합니다."
		"guard": return "주변에 적이 있고 용병의 체력이 75% 아래면 시전합니다."
		"evade": return "가까이에 적이 있고 용병의 체력이 70% 아래면 시전합니다."
		"haste": return "적을 노리기 시작하면 바로 시전합니다."
		"taunt": return "주변에 적이 1명이라도 있으면 바로 시전합니다."
		"skel": return "해골이 2마리보다 적으면 바로 시전합니다."
		"banshee", "hell", "turret": return "싸움이 시작되고 소환한 것이 없으면 바로 시전합니다."
		"rite": return "소환수나 용병의 체력이 60% 아래로 내려가면 시전합니다."
	return ""


static func all_foes(d: Dictionary) -> bool:
	return d.tn == 1 and d.te == 1 and d.tb == 1 and d.nn == 0 and d.eh == 0 and d.bh == 0 and d.bp == 0


## 정한 내용을 한 문장으로
static func say(d: Dictionary) -> String:
	if d.is_empty():
		return "용병이 알아서 시전합니다."
	if d.m == "off":
		return "이 스킬은 쓰지 않습니다."
	if d.tn + d.te + d.tb == 0:
		return "상대를 하나도 고르지 않아서 쓰지 않습니다."
	var a := ""
	if not all_foes(d):
		var l: Array = []
		if d.tn == 1:
			l.append("일반 몬스터" + ("(%d명 이상 모였을 때)" % d.nn if d.nn > 0 else ""))
		if d.te == 1:
			l.append("엘리트" + ("(체력 %d%% 이하)" % d.eh if d.eh > 0 else ""))
		if d.tb == 1:
			var s: Array = []
			if d.bp > 0:
				s.append("공격 패턴을 쓸 때" if d.bp == 1 else "패턴이 없는 틈에")
			if d.bh > 0:
				s.append("체력 %d%% 이하" % d.bh)
			l.append("보스" + ("(%s)" % ", ".join(s) if not s.is_empty() else ""))
		a = " · ".join(l) + "를 상대할 때"
	var c: Array = []   # 모두 '이면 · 이고 · 이거나' 가 붙는 말로 끝나요
	if d.hp > 0:
		var w: String = ["", "내", "용병의", "나 또는 이 용병의", "다른 용병의", "나 또는 다른 용병의", "용병 누구든", "아군 누구든"][d.hw]
		if d.an > 1:
			w = "%s %d명 이상의" % [["", "나", "용병", "나와 이 용병 가운데", "다른 용병", "나와 다른 용병 가운데", "용병", "아군"][d.hw], d.an]
		c.append("%s 체력이 %d%% 이하" % [w, d.hp])
	if d.sn > 0:
		c.append("%s 적 %d명 이상에게 둘러싸" % [["내가", "용병이"][d.sw], d.sn])
	var b := ("이거나 " if d.any == 1 else "이고 ").join(c)
	if d.mp > 0:
		b = "용병 마나가 %d%% 이상%s" % [d.mp, "이고 " + b if b != "" else ""]
	if a == "" and b == "":
		return "쓸 수 있을 때마다 바로 시전합니다."
	return a + (", " if a != "" and b != "" else "") + (b + "이면" if b != "" else "") + " 시전합니다."


# ------------------------------------------------------------------ 판정
static func rank(x: Node2D) -> int:
	if str(x.get("boss")) != "":
		return 2
	var el = x.get("elite")
	return 1 if el is Array and not el.is_empty() else 0


## 보스가 공격 패턴을 쓰는 중인지: 경고 장판이 깔리고 터질 때까지·돌진·칼날 폭풍 (평타는 아니에요)
static func acting(x: Node2D) -> bool:
	var b = x.get("_bai")
	return b != null and b.acting()


static func near_n(m: Node2D, at: Vector2, r: float) -> int:
	var n := 0
	for x in m.world.enemies():
		if not x.dead and x.position.distance_to(at) < r + x.radius and Height.area_hits(m.world.dungeon, at, x.position):
			n += 1
	return n


## 정한 체력보다 낮은 아군 (많이 다친 순서). 아군 = 나와 용병들이고, 소환수는 넣지 않아요
static func hurt(m: Node2D, d: Dictionary, ai: Dictionary) -> Array:
	var l: Array = []
	for a in m.allies(HELP.get(str(ai.get("k", "")), 9999.0)):
		var f := 100.0 * float(a.hp) / maxf(1.0, float(a.stats.hp))
		if d.hw & (1 if a == m.world.player else (2 if a == m else 4)) and f <= d.hp:
			l.append([f, a])
	l.sort_custom(func(x, y): return x[0] < y[0])
	return l.map(func(x): return x[1])


## 살피기로 한 아군이 이 원정에 모두 몇 명인지 (쓰러진 용병도 세요)
static func who_n(d: Dictionary, mercs: int) -> int:
	return (1 if d.hw & 1 else 0) + (1 if d.hw & 2 else 0) + (maxi(0, mercs - 1) if d.hw & 4 else 0)


## 이 적에게 써도 되는지 (모인 수는 마지막에 따로)
static func foe_ok(m: Node2D, d: Dictionary, x: Node2D) -> bool:
	var f := 100.0 * float(x.hp) / maxf(1.0, float(x.mhp))
	match rank(x):
		2: return d.tb == 1 and (d.bh == 0 or f <= d.bh) and (d.bp == 0 or acting(x) == (d.bp == 1))
		1: return d.te == 1 and (d.eh == 0 or f <= d.eh)
	return d.tn == 1 and (d.nn == 0 or near_n(m, x.position, R_GROUP) >= d.nn)


## 지금 써도 되는지 → [되는지, 노릴 적]. reach = 적을 노리는 스킬의 사거리
static func check(m: Node2D, d: Dictionary, ai: Dictionary, e: Node2D, reach: float) -> Array:
	var no := [false, null]
	var p = m.world.player
	if d.mp > 0 and 100.0 * m.mp / maxf(1.0, float(m.stats.mp)) < d.mp:
		return no
	# 상황: 체력 · 둘러싸임
	var c: Array = []
	if d.hp > 0:
		var need := clampi(d.an if helps(ai) else 1, 1, maxi(1, who_n(d, m.world.mercs.size())))   # 아군이 정한 수보다 적은 원정에서는 모두 다쳤을 때
		c.append(hurt(m, d, ai).size() >= need)
	if d.sn > 0:
		c.append(near_n(m, p.position if d.sw == 0 else m.position, R_SUR) >= d.sn)
	if not c.is_empty() and not (c.has(true) if d.any == 1 else not c.has(false)):
		return no
	# 상대
	var aimed: bool = str(ai.get("k", "")) in AIMED
	if e != null and foe_ok(m, d, e) and (not aimed or m.position.distance_to(e.position) <= reach):
		return [true, e]
	if not aimed and all_foes(d):
		return [true, e]
	if d.tn + d.te + d.tb == 0:
		return no
	var l: Array = []
	for x in m.world.enemies():   # 지금 노리는 적이 아니면, 싸우고 있는 다른 적 가운데 고른 상대를 찾아요
		if x == e or x.dead or not x.aggro or x.untargetable():
			continue
		var g: float = m.position.distance_to(x.position)
		if g > (reach if aimed else R_FIGHT) or not [d.tn, d.te, d.tb][rank(x)] == 1:
			continue
		if aimed and not Height.sees(m.world.dungeon, m.position, x.position, reach < 100.0):
			continue
		l.append([g, x])
	l.sort_custom(func(a, b): return a[0] < b[0])
	for k in mini(6, l.size()):   # 모인 수를 세는 일이 많아지지 않게 가까운 여섯까지만
		if foe_ok(m, d, l[k][1]):
			return [true, l[k][1]]
	return no
