extends Node
## 한 번의 원정(런) 상태와 입력 설정.

var hero := "glad"
var build := ""                # 이번 원정 빌드 (원정 중에는 바꿀 수 없어요)
var diff := 1
var ep := 0
var act := 0             # 다음에 들어갈 막 (막 보스를 잡으면 바로 +1, 웹판 actClear와 같음)
var run_seed := 0
var in_town := true      # 지금 장면이 마을인지 (원정은 마을에서 시작)
var badge := 0.0         # 이번 원정에서 쌓인 휘장 점수 (정산은 나중 단계에서)

# 장면을 옮길 때 이어지는 플레이어 상태
var carry: Dictionary = {}

# 원정 중 대장간 상태 (웹판 G.inv, G.boots, G.sup, G.skS, G.myth) — docs/town-smith-meta.md B-1, D
var inv: Array = []          # 아이템 id
var boots := ""
var sup := {"ad": 0, "ap": 0, "hp": 0}
var sk_up := [0, 0, 0, 0]    # 스킬 연마 단계 Q W E R (0~3)
var myth := ""               # 이번 원정에서 만든 신화 아이템 (1개)
var mercs: Array = []         # 용병 [{h, b(빌드 0/1), hpf(체력 비율), dead}] — 마을 대장간에서 고용, 최대 3명
const MERC_COST := 60
const MERC_MAX := 3
var boons: Array = []        # 받은 축복 id (같은 것 여러 번 = 겹침) — docs/run-progression.md 3
var rerolls := 0             # 축복 새로고침 남은 수 (영구 강화 '운명 바꾸기', 막마다 채움 — 휘장 단계에서 연결)
const PHYS := ["glad", "trk", "sni", "barb", "gun", "pal"]   # 물리 영웅 ('영창 가속' 안 나옴)
const STONE_COST := [0, 0, 1, 3, 10]                  # 등급별 마법의 돌 (t2 1, t3 3, t4 10)
const MODC_G := [[250, 450, 700], [250, 450, 700], [250, 450, 700], [400, 650, 900]]
const MODC_S := [[1, 1, 2], [1, 1, 2], [1, 1, 2], [1, 2, 3]]
const POT_COST := 50

const DMUL := [1.0, 1.2, 1.45]
const FIELD_DECORS := ["cave", "castle"]  # 웹판 열린 필드 + 막 특징(4차 시안)을 쓰는 막. 하나씩 늘려요.

# 다음 막 맵을 마을에 있는 동안 뒤에서 미리 만들어 둬요 (들어갈 때 렉 없게)
var _pre_task := -1
var _pre_key := ""
var _pre: Dictionary = {}


func _ready() -> void:
	_setup_input()


func new_run(h: String, d: int, e: int, b: String = "") -> void:
	hero = h
	var bl: Array = DB.builds.get(h, [])
	build = b if bl.any(func(x): return x.id == b) else (str(bl[0].id) if bl.size() > 0 else "")
	diff = d
	ep = e
	act = 0
	in_town = true
	badge = 0.0
	carry = {}
	inv = []
	boots = ""
	sup = {"ad": 0, "ap": 0, "hp": 0}
	sk_up = [0, 0, 0, 0]
	myth = ""
	boons = []
	mercs = []
	rerolls = 0
	run_seed = randi()


## 마을에 들어오면 부르기: 다음 막(Game.act) 맵을 뒤에서 만들기 시작
func preload_act() -> void:
	if act >= acts_total():
		return
	var ad: Dictionary = DB.acts[act]
	if not str(ad.get("decor", "")) in FIELD_DECORS:
		return
	var key := "%d|%d|%d|%d" % [act, run_seed, diff, ep]
	if key == _pre_key:
		return
	_wait_preload()
	_pre_key = key
	_pre = {}
	_pre_task = WorkerThreadPool.add_task(_pre_build.bind(act, ad, diff, ep, run_seed + act * 7919))


func _pre_build(a: int, ad: Dictionary, d: int, e: int, s: int) -> void:
	var f := Field.new()
	f.camp_smithy = false
	f.generate(a, ad, d, e, s)
	_pre = {"field": f, "segs": f.wall_segments()}


func _wait_preload() -> void:
	if _pre_task != -1:
		WorkerThreadPool.wait_for_task_completion(_pre_task)
		_pre_task = -1


## 막에 들어갈 때: 미리 만든 맵이 있으면 받아요 (아직 만드는 중이면 끝날 때까지 기다려요). 없으면 {}
func take_field(a: int) -> Dictionary:
	if _pre_key != "%d|%d|%d|%d" % [a, run_seed, diff, ep]:
		return {}
	_wait_preload()
	var r := _pre
	_pre = {}
	_pre_key = ""
	return r


## 아이템 칸 수: 6칸 + 돌파한 막마다 1칸, 최대 10칸
func inv_cap() -> int:
	return mini(10, 6 + act)


# ------------------------------------------------------------------ 대장간 규칙 (웹판 buy / sell / lineOf)
## 아이템 계열: 1단계부터 4단계까지 id 목록
func line_of(id: String) -> Array:
	var first := id
	while DB.items[first].has("f"):
		first = str(DB.items[first].f)
	var out := [first]
	var cur := first
	while true:
		var nx := ""
		for k in DB.items:
			if str(DB.items[k].get("f", "")) == cur:
				nx = k
				break
		if nx == "":
			break
		out.append(nx)
		cur = nx
	return out


## 이 계열에서 지금 가진 아이템 (없으면 "")
func owned_in_line(id: String) -> String:
	for x in line_of(id):
		if x in inv:
			return x
	return ""


func price(id: String) -> int:
	return int(DB.items[id].c)


## 살 수 있으면 "", 아니면 안 되는 이유
func can_buy(id: String, gold: int, stones: int) -> String:
	var it: Dictionary = DB.items[id]
	var t := int(it.t)
	var have := owned_in_line(id)
	if have != "" and int(DB.items[have].t) >= t:
		return "이미 가진 계열이에요"
	if t >= 2 and str(it.f) != have:
		return "이전 단계(%s)가 먼저 필요해요" % DB.items[str(it.f)].n
	if t == 1 and inv.size() >= inv_cap():
		return "아이템 칸이 가득 찼어요"
	if t == 4 and myth != "":
		return "신화 아이템은 원정당 1개예요"
	if gold < price(id):
		return "골드가 부족해요"
	if stones < STONE_COST[t]:
		return "마법의 돌이 부족해요"
	return ""


## 사기: 2단계 이상은 이전 단계 칸이 그대로 바뀌어요. [골드, 돌] 사용량을 돌려줘요.
func buy(id: String) -> Array:
	var it: Dictionary = DB.items[id]
	var t := int(it.t)
	if t >= 2:
		inv[inv.find(str(it.f))] = id
	else:
		inv.append(id)
	if t == 4:
		myth = id
	return [price(id), STONE_COST[t]]


## 팔기: 계열에서 이 단계까지 쓴 골드 합계의 60%
func sell_value(id: String) -> int:
	var tot := 0
	for x in line_of(id):
		tot += price(x)
		if x == id:
			break
	return int(tot * 0.6)


func sell(id: String) -> int:
	var v := sell_value(id)
	inv.erase(id)
	if myth == id:
		myth = ""
	return v


## 축복 카드 n장 (꺼진 것·물리 영웅의 '영창 가속' 빼고 무작위)
func boon_pool(n: int) -> Array:
	var pool: Array = DB.boons.filter(func(b): return not b.has("off") and not (b.id == "cs" and hero in PHYS))
	pool.shuffle()
	return pool.slice(0, n)


func boon_count(id: String) -> int:
	return boons.count(id)


func sup_cost(k: String) -> int:
	for u in DB.supg:
		if u.id == k:
			return int(u.c) + 50 * int(sup.get(k, 0))
	return 0


## 휘장 배율 = DMUL[난이도] × (1 + 0.2 × 에피소드)
func badge_mul() -> float:
	return DMUL[diff] * (1.0 + 0.2 * ep)


func acts_total() -> int:
	return int(DB.episodes[ep].acts)


func _setup_input() -> void:
	var keys := {
		"move_up": [KEY_UP], "move_down": [KEY_DOWN],
		"move_left": [KEY_LEFT], "move_right": [KEY_RIGHT],
		"skill_q": [KEY_Q], "skill_w": [KEY_W], "skill_e": [KEY_E], "skill_r": [KEY_R],
		"spell_d": [KEY_D], "spell_f": [KEY_F],
		"potion_hp": [KEY_1], "potion_mp": [KEY_2],
		"interact": [KEY_G], "pause": [KEY_ESCAPE], "shop": [KEY_S], "char": [KEY_C], "skills": [KEY_K],
	}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in keys[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)
