extends Node
## 한 번의 원정(런) 상태와 입력 설정.

var hero := "glad"
var build := ""                # 이번 원정 빌드 (원정 중에는 바꿀 수 없어요)
var diff := 1
var ep := 0
var act := 0             # 다음에 들어갈 막 (막 보스를 잡으면 바로 +1, 웹판 actClear와 같음)
var run_seed := 0
var in_town := true      # 지금 장면이 마을인지 (원정은 마을에서 시작)
var mode := ""           # "" = 지금 모드, "abyss" = 어비스 원정 (scripts/abyss_mode.gd)
var fate := false        # 어비스 원정: 지금 장면이 운명의 제단 방인지 (scripts/fate_room.gd)
var weapon := ""         # 어비스 원정: 제단에서 고른 무기 (아직 안 골랐으면 "")
var badge := 0.0         # 이번 원정에서 쌓인 휘장 점수 (정산은 나중 단계에서)

# 장면을 옮길 때 이어지는 플레이어 상태
var carry: Dictionary = {}
var cp: Dictionary = {}       # 혼자 할 때 막 중간 저장 (world.gd save_cp)

# 원정 중 대장간 상태 (웹판 G.inv, G.boots, G.sup, G.skS, G.myth) — docs/town-smith-meta.md B-1, D
var inv: Array = []          # 아이템 id
var boots := ""
var sup := {"ad": 0, "ap": 0, "hp": 0}
var sk_up := [0, 0, 0, 0]    # 스킬 연마 단계 Q W E R (0~3)
var myth := ""               # 이번 원정에서 만든 신화 아이템들 (여러 개면 쉼표로: "m_a1,m_p6". 저장 파일과 맞추려고 글자 하나로)
var mercs: Array = []         # 용병 [{h, b(빌드 0/1), hpf(체력 비율), dead}] — 마을 대장간에서 고용, 최대 3명
const MERC_COST := 60
const MERC_MAX := 3
const MERC_GOLD0 := 700        # 용병 시작 골드 (용병 아이템은 용병 골드로 사요, 마법의 돌 없이)
const MERC_SHARE := 0.5        # 플레이어가 버는 골드의 50% 를 용병마다 따로 받아요 (골드 획득 증가는 빼고)
var augs: Dictionary = {}     # 스킬 증강 id → 레벨 (1~3) — docs/augments.md
var aug_pick := 0            # 아직 안 고른 증강 수 (원정 시작 1 + Lv 3·5·7·9·11·13·15)
var aug_hold: Array = []      # 지금 보여 준 증강 카드 ("나중에"로 닫았다 다시 열어도·맵을 옮겨도 같은 카드 — 공짜 다시 뽑기 막기)
const AUG_LV := [3, 5, 7, 9, 11, 13, 15]
var boons: Array = []        # 받은 축복 id (같은 것 여러 번 = 겹침) — docs/run-progression.md 3
var rerolls := 0             # 축복 새로고침 남은 수 (영구 강화 '운명 바꾸기', 막에 들어갈 때마다 채움)
var free_rr := 0             # 증강 무료 다시 뽑기 (영구 강화 '운명 개척')
var undy := false            # 불사의 각인을 이번 원정에 썼는지
var s_calls := 0             # 룬 보급로: 이번 원정에 남은 대장간 부르기 횟수 (S 키)
var stone_buys := 0          # 상점에서 산 마법의 돌 수 (원정당 3개까지)
const STONE_BUY := [600, 1000, 1500]   # 마법의 돌 사기: 1번째 600G · 2번째 1000G · 3번째 1500G
var kills := 0
# 스킬 강화 제단 (웹판 G.salt): sk = Q·W·E·R 피해, atk 평타 피해, heal 회복·보호막, mcd 이동기 재사용 대기, buff 버프 지속(초), pas 패시브 효과
var salt: Dictionary = {}
const MOVESK := {"glad": [2], "barb": [2], "gun": [1], "pal": [2]}
var run_time := 0.0
const CastT := preload("res://scripts/cast_time.gd")
const STONE_COST := [0, 0, 1, 3, 10]                  # 등급별 마법의 돌 (t2 1, t3 3, t4 10)
const MODC_G := [[250, 450, 700], [250, 450, 700], [250, 450, 700], [400, 650, 900]]
const MODC_S := [[1, 1, 2], [1, 1, 2], [1, 1, 2], [1, 2, 3]]
const POT_COST := 50
const POT_SELL := 30          # 대장간에서 물약 팔기
const STONE_SELL := 200       # 대장간에서 마법의 돌 팔기

const DMUL := [1.0, 1.2, 1.45]
const FIELD_DECORS := ["cave", "castle", "hell", "desert", "ice"]  # 웹판 열린 필드 + 막 특징(4차 시안)을 쓰는 막. 하나씩 늘려요.

# 다음 막 맵을 마을에 있는 동안 뒤에서 미리 만들어 둬요 (들어갈 때 렉 없게)
var _pre_task := -1
var _pre_key := ""
var _pre_f: Field = null       # 미리 만드는 맵 (다 되면 done())
var pre_boost := false         # 로딩 화면이 떠 있으면 크게 (한 화면에 40ms)
const PRE_BUDGET := 3000       # 평소: 한 화면에 3ms만 (게임이 끊기지 않게)
const PRE_BUDGET_WEB := 6000   # 웹판: 계산이 몇 배 느려서 마을에 있는 동안 조금 더 (포털 앞에서 덜 기다리게)
const PRE_BOOST := 40000
var busy := false              # 싸우는 중 (world 가 0.2초마다 알려 줘요): 웹판은 이때 맵 미리 만들기를 쉬어요


## 조작 방식: "mouse" = 마우스 이동 + QWER (스킬은 커서 쪽), "keys" = 방향키 + QWER (스킬은 가까운 적 자동 조준)
var ctrl := "mouse"
## 휴대폰(터치) 조작: 휴대폰·태블릿 브라우저나 모바일 기기면 켜져요. 조이스틱·스킬 버튼이 나오고 스킬은 자동 조준
var touch := false
const SETTINGS := "user://settings.cfg"


## 가벼운 모드 (설정 창 · 그래픽): 스킬 효과 그림을 줄여 렉을 덜어요
## -1 자동 (웹판 멀티면 남의 효과만 줄임) · 0 모두 보기 · 1 남의 효과 줄이기 · 2 모두 줄이기
var lite := -1
const LITE_FILE := "user://settings.cfg"


func lite_level() -> int:
	if lite >= 0:
		return lite
	return 1 if (Web.on and Net.online) else 0


func set_lite(v: int) -> void:
	lite = clampi(v, -1, 2)
	if Meta.slot < 0 and OS.has_environment("AE_TEST"):   # 시험 중엔 저장하지 않아요
		return
	var cf := ConfigFile.new()
	cf.load(LITE_FILE)
	cf.set_value("gfx", "lite", lite)
	if not OS.has_environment("AE_TEST"):   # 시험 중엔 저장하지 않아요
		cf.save(LITE_FILE)


## 번쩍임 약하게 (설정 창 · 그래픽): 맞은 몬스터가 하얗게 번쩍이는 것을 40%로
var weak_flash := false
func set_weak_flash(v: bool) -> void:
	weak_flash = v
	if OS.has_environment("AE_TEST"):   # 시험 중엔 저장하지 않아요
		return
	var cf := ConfigFile.new()
	cf.load(LITE_FILE)
	cf.set_value("gfx", "weak_flash", v)
	cf.save(LITE_FILE)


## 줄이 바뀔 때 낱말 가운데서 끊기지 않게 ("가까/운" → "가까운"). 화면에 붙는 글 칸마다 한국어 줄바꿈 규칙을 달아요
func _keep_words(n: Node) -> void:
	if (n is Label or n is RichTextLabel) and n.language == "":
		n.language = "ko@lw=phrase"


func _ready() -> void:
	var lcf := ConfigFile.new()
	if lcf.load(LITE_FILE) == OK:
		lite = int(lcf.get_value("gfx", "lite", -1))
		weak_flash = bool(lcf.get_value("gfx", "weak_flash", false))
	get_tree().node_added.connect(_keep_words)
	_setup_input()
	touch = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or _web_finger()
	var tf := Node.new()   # 터치 도우미: 두 번 톡 = 더블클릭, 손가락으로 목록 끌어 스크롤
	tf.set_script(load("res://scripts/touch_fix.gd"))
	add_child(tf)
	var nm := CanvasLayer.new()   # 멀티 렉 측정기 (멀티로 원정 중일 때만 보여요)
	nm.set_script(load("res://scripts/net_meter.gd"))
	add_child(nm)
	var pf := Node.new()   # 휴대폰: 창을 화면에 맞게 키우고, 세로로 들면 세로 화면으로
	pf.set_script(load("res://scripts/phone_fit.gd"))
	add_child(pf)
	var rot := CanvasLayer.new()   # 휴대폰을 세로로 들면 "가로로 돌리면 더 넓어요" (잠깐만)
	rot.layer = 300
	rot.set_script(load("res://scripts/rotate_hint.gd"))
	add_child(rot)
	if OS.has_feature("mobile"):   # 휴대폰 앱(APK): 뒤로 가기 · 자판이 글칸을 가리지 않게
		var mb := Node.new()
		mb.set_script(load("res://scripts/mobile.gd"))
		add_child(mb)
	var cf := ConfigFile.new()
	if cf.load(SETTINGS) == OK:
		ctrl = str(cf.get_value("play", "ctrl", "mouse"))


## 웹판: 아이패드는 자기를 맥 컴퓨터라고 알려 주고, 태블릿·"데스크톱 사이트"로 연 폰은 리눅스 컴퓨터라고 알려 줘요
## → 이름 대신 "손가락으로 쓰는 화면인지"를 봐요 (마우스가 기본인 터치 노트북은 빼요)
func _web_finger() -> bool:
	if not OS.has_feature("web"):
		return false
	var v = JavaScriptBridge.eval("navigator.maxTouchPoints > 1 && (/Macintosh/.test(navigator.userAgent) || matchMedia('(pointer: coarse)').matches) ? 1 : 0", true)   # 참·거짓은 숫자로 넘어와서 처음부터 숫자로 받아요
	return v != null and int(v) == 1


## 휴대폰에서는 버튼을 손가락에 맞게 키워요 (PC 는 원래 크기 그대로)
func th(h: float, big := 48.0) -> float:
	return maxf(h, big) if touch else h


## 튜토리얼 (검투사, 1분짜리 길): 끝나면 tut_next 로 ("title" = 캐릭터 선택, "slots" = 슬롯 고르기)
var tut := false
var tut_next := "title"
func start_tutorial(next: String) -> void:
	new_run("glad", 0, 0, "")
	tut = true
	tut_next = next
	in_town = false
	aug_pick = 0
	carry["lv"] = 5   # 스킬 4개를 다 써 보게


func new_run(h: String, d: int, e: int, b: String = "") -> void:
	tut = false
	mode = ""
	fate = false
	weapon = ""
	hero = h
	var bl: Array = DB.builds.get(h, [])
	build = b if bl.any(func(x): return x.id == b) else (str(bl[0].id) if bl.size() > 0 else "")
	Meta.use_page(h, build)   # 이 영웅·빌드의 룬 페이지로
	diff = d
	ep = e
	act = 0
	in_town = true
	aug_hold = []
	badge = 0.0
	carry = {}
	cp = {}
	inv = []
	boots = ""
	sup = {"ad": 0, "ap": 0, "hp": 0}
	sk_up = [0, 0, 0, 0]
	myth = ""
	boons = []
	augs = {}
	aug_pick = 1
	mercs = []
	rerolls = 0
	free_rr = Meta.up_r("fate")
	undy = false
	s_calls = int(Meta.rune_v("supply"))
	stone_buys = 0
	kills = 0
	run_time = 0.0
	salt = salt_blank()
	aug_pick = 1 + Meta.up_r("fore")
	# 휘장 강화: 시작 골드·마법의 돌·체력 물약
	carry = {"lv": 1, "xp": 0.0, "gold": 200 + 60 * (Meta.up_r("gold") + Meta.up_r("gold2")),
		"stones": Meta.up_r("vault"), "pots": [2 + Meta.up_r("pot"), 1]}
	Meta.settled = false
	run_seed = randi()


## 다음 막 맵을 미리 만들기 시작 (a: 막 번호, 빼면 Game.act)
## 마을에 들어오면 그 막을, 막에 들어가면 그다음 막을 미리 만들어요 → 포털을 타면 거의 바로 들어가요.
## PC판은 뒤에서 따로(스레드), 웹판은 스레드가 없어서 화면마다 조금씩(3ms) 나눠 만들어요.
func preload_act(a: int = -1) -> void:
	if a < 0:
		a = act
	if a >= acts_total():
		return
	var ad: Dictionary = DB.acts[a]
	if not str(ad.get("decor", "")) in FIELD_DECORS:
		return
	var key := "%d|%d|%d|%d" % [a, run_seed, diff, ep]
	if key == _pre_key:
		return
	_wait_preload()
	_pre_key = key
	process_mode = Node.PROCESS_MODE_ALWAYS
	var f := Field.new()
	f.begin(a, ad, diff, ep, run_seed + a * 7919)
	_pre_f = f
	if _threads():
		_pre_task = WorkerThreadPool.add_task(func(): f.step(0))


var force_slice := false   # 시험용: PC에서도 웹처럼 나눠 만들기
func _threads() -> bool:
	return not OS.has_feature("web") and not force_slice


## 이번 화면에 맵 미리 만들기를 얼마나 할지 (마이크로초). 웹판은 게임이 느려지지 않게:
## 싸우는 중 0 · 막 안에서는 3ms · 마을 6ms · 이미 느린 기기(초당 42장 아래)는 그 1/3
func _pre_budget(dt: float) -> int:
	if pre_boost:
		return PRE_BOOST
	if not OS.has_feature("web"):
		return PRE_BUDGET
	if in_town:
		return PRE_BUDGET_WEB / (3 if dt > 0.024 else 1)
	return 0 if busy else PRE_BUDGET / (3 if dt > 0.024 else 1)


func _process(_dt: float) -> void:
	if _pre_f != null and _pre_task == -1 and not _pre_f.done():
		var b := _pre_budget(_dt)
		if b > 0:
			_pre_f.step(b)
	_ime_guard()


## 웹판: 글 입력 칸(방 코드·채팅·쿠폰 …)에서 빠져나오면 브라우저 글자 입력(IME)을 꼭 꺼요.
## 켜진 채로 남으면 키가 게임 화면 대신 숨은 입력 칸으로 가서, 한글 자판일 때는 Q·W·E·R 이 글자 조합으로 먹혀요
## (두 번째 판부터 키가 안 먹던 문제). 입력 칸이 사라지거나(장면 바뀜) 초점이 빠질 때 한 번 꺼요.
var _was_text := true   # 처음 한 번은 꺼 두게 true 로 시작
func _ime_guard() -> void:
	if not OS.has_feature("web"):
		return
	var vp := get_viewport()
	var f := vp.gui_get_focus_owner() if vp else null
	var txt := f != null and (f is LineEdit or f is TextEdit)
	if _was_text and not txt:
		DisplayServer.window_set_ime_active(false)
	_was_text = txt


func _wait_preload() -> void:
	if _pre_task != -1:
		WorkerThreadPool.wait_for_task_completion(_pre_task)
		_pre_task = -1


## 미리 만들던 맵이 다 됐나 (a 막)
func preload_ready(a: int) -> bool:
	if _pre_key != "%d|%d|%d|%d" % [a, run_seed, diff, ep] or _pre_f == null:
		return false
	if _pre_task != -1:
		return WorkerThreadPool.is_task_completed(_pre_task)
	return _pre_f.done()


func preload_progress() -> float:
	return _pre_f.progress if _pre_f != null else 0.0


## 막에 들어갈 때: 미리 만든 맵이 있으면 받아요 (아직 만드는 중이면 끝까지 만들어요). 없으면 {}
func take_field(a: int) -> Dictionary:
	if _pre_key != "%d|%d|%d|%d" % [a, run_seed, diff, ep] or _pre_f == null:
		return {}
	_wait_preload()
	var f := _pre_f
	if not f.done():
		f.step(0)
	_pre_f = null
	_pre_key = ""
	return {"field": f, "segs": f.segs}


# ------------------------------------------------------------------ 로딩 화면
var _loading: CanvasLayer = null


## 막으로 갈 때 맵이 덜 됐으면 로딩 화면을 띄우고, 다 되면 go 를 불러요 (그다음 새 장면이 다 그려지면 loading_done)
func go_when_ready(a: int, title: String, go: Callable) -> void:
	preload_act(a)
	if preload_ready(a) or not str(DB.acts[a].get("decor", "")) in FIELD_DECORS:
		show_loading(title, -1)
		get_tree().process_frame.connect(go, CONNECT_ONE_SHOT)   # 로딩 화면이 한 번 그려진 뒤 이동
		return
	show_loading(title, a)
	pre_boost = true
	_loading.ready_cb = func():
		pre_boost = false
		go.call()


func show_loading(title: String, a: int) -> void:
	if _loading == null or not is_instance_valid(_loading):
		_loading = load("res://scripts/loading.gd").new()
		get_tree().root.add_child(_loading)
	_loading.setup(title, a)


## 새 장면 준비가 끝나면 (world._ready 끝)
func loading_done() -> void:
	pre_boost = false
	busy = false
	if _loading != null and is_instance_valid(_loading):
		_loading.finish()
	_loading = null


## 아이템 칸 수: 6칸 + 돌파한 막마다 1칸, 최대 10칸
## 어비스 원정: 모두 20칸 (+ 휘장 강화 '탐험가의 배낭'). 앞의 6칸만 장착 칸이라 효과를 받고, 나머지는 가방이에요 (용병은 장착 6칸뿐)
const EQ_MAX := 6
const BAG_ALL := 20
var _for_merc := false      # as_merc 안에서 부르는 중인지
func inv_cap(merc := false) -> int:
	if mode == "abyss":
		return EQ_MAX if merc or _for_merc else BAG_ALL + 2 * Meta.up_r("bag")
	return mini(10, 6 + act)


## 효과를 받는 아이템
func worn() -> Array:
	return inv.slice(0, EQ_MAX) if mode == "abyss" else inv


## 어비스 원정: 아이템이 바뀔 때마다 신화 효과 목록도 장착한 것만으로 다시 적어요
func rewear() -> void:
	if mode != "abyss":
		return
	var ms := PackedStringArray()
	for id in worn():
		if int(DB.items[id].t) == 4 and not id in ms:
			ms.append(id)
	myth = ",".join(ms)


## 아이템을 넣을 수 있으면 "", 아니면 안 되는 이유
func can_take(id: String) -> String:
	if int(DB.items[id].t) == 4 and id in inv:
		return "이미 가진 신화 아이템입니다"
	return "아이템 칸이 가득 찼습니다" if inv.size() >= inv_cap() else ""


## 줍기: 장착 칸이 비어 있으면 바로 장착돼요 (앞에서부터 채워지니까)
func take(id: String) -> void:
	inv.append(id)
	rewear()


## 두 칸 바꾸기. b 가 빈 칸이면 맨 뒤로 보내요
func inv_swap(a: int, b: int) -> void:
	if a < 0 or a >= inv.size() or a == b:
		return
	if b < inv.size():
		var x = inv[a]
		inv[a] = inv[b]
		inv[b] = x
	else:
		var x = inv[a]
		inv.remove_at(a)
		inv.append(x)
	rewear()


## 추천 장착: 등급이 높은 것부터, 같은 등급이면 내 무기에 맞는 것부터
func best_wear() -> void:
	var main := "ap" if CastT.is_ap(hero, build) else "atk"
	var sc := func(id): return int(DB.items[id].t) * 1000000 + (500000 if str(DB.items[id].cat) == main else (250000 if str(DB.items[id].cat) == "def" else 0)) + full_cost(id)
	inv.sort_custom(func(x, y): return sc.call(x) > sc.call(y))
	rewear()


# ------------------------------------------------------------------ 대장간 규칙 (웹판 buy / sell / lineOf)
## 조합식: {재료 id: 개수}. 기본 아이템은 빈 사전
func recipe(id: String) -> Dictionary:
	return DB.items[id].get("r", {})


## 재료를 하나씩 풀어서 셈해요. pool 에 있는 재료는 빼서 쓰고, 없는 재료는 새로 사는 값을 더해요.
## 바로 아래 재료를 먼저 칸에서 찾고, 없는 것만 그 재료의 재료로 내려가요. 돌려주는 값: [골드, 마법의 돌]
func _plan(id: String, pool: Array, top: bool) -> Array:
	if not top and id in pool:
		pool.erase(id)
		return [0, 0]
	var g := price(id)
	var s: int = STONE_COST[int(DB.items[id].t)]
	for c in missing_parts(id, pool):
		var sub := _plan(str(c), pool, true)
		g += int(sub[0])
		s += int(sub[1])
	return [g, s]


## 조합식의 바로 아래 재료 중 칸(pool)에 있는 것은 빼서 쓰고, 없는 재료 목록을 돌려줘요
func missing_parts(id: String, pool: Array) -> Array:
	var need: Array = []
	var r := recipe(id)
	for c in r:
		for k in int(r[c]):
			if str(c) in pool:
				pool.erase(str(c))
			else:
				need.append(str(c))
	return need


## 지금 아이템 칸으로 이 아이템을 살 때: {gold, stones, left(남는 칸 목록), used(쓰는 재료)}
## 롤처럼 가진 재료는 쓰고, 없는 재료 값은 같이 내요
func buy_plan(id: String) -> Dictionary:
	var pool: Array = inv.duplicate()
	var r := _plan(id, pool, true)
	var used: Array = inv.duplicate()
	for x in pool:
		used.erase(x)
	return {"gold": int(r[0]), "stones": int(r[1]), "left": pool, "used": used}


## 재료부터 다 새로 살 때 드는 골드 합계 (판매값 기준)
func full_cost(id: String) -> int:
	return int(_plan(id, [], true)[0])


## 대장간 가격 (휘장 강화 '상인의 인맥': 아이템·물약 -5% 씩, 강화·버프는 그대로)
func price(id: String) -> int:
	return disc(int(DB.items[id].c))


func disc(c: int) -> int:
	return int(round(c * (1.0 - 0.05 * Meta.up_r("merchant"))))


func pot_cost() -> int:
	return disc(POT_COST)


## 용병 골드: 플레이어가 번 골드(골드 획득 증가 전)의 50% 를 고용한 용병마다 받아요
func merc_earn(base: float) -> void:
	for d in mercs:
		d.gold = float(d.get("gold", 0.0)) + base * MERC_SHARE


## 용병 i 의 아이템 칸으로 잠깐 바꿔서 f 를 불러요 (can_buy·buy·sell 을 그대로 써요)
func as_merc(i: int, f: Callable) -> Variant:
	var d: Dictionary = mercs[i]
	var si: Array = inv
	var sm := myth
	inv = d.get("inv", [])
	myth = str(d.get("myth", ""))
	_for_merc = true
	var r = f.call()
	_for_merc = false
	d.inv = inv
	d.myth = myth
	inv = si
	myth = sm
	return r


## 살 수 있으면 "", 아니면 안 되는 이유
## 가진 신화 아이템 id 목록
func myths() -> PackedStringArray:
	return myth.split(",", false)


func has_myth(id: String) -> bool:
	return id != "" and id in myths()


func can_buy(id: String, gold: int, stones: int) -> String:
	var t := int(DB.items[id].t)
	var bp := buy_plan(id)
	if (bp.left as Array).size() + 1 > inv_cap():
		return "아이템 칸이 가득 찼습니다"
	if t == 4 and (has_myth(id) or (mode == "abyss" and id in inv)):   # 신화는 여러 개 살 수 있어요 (같은 것은 효과가 겹치지 않아서 1개만)
		return "이미 가진 신화 아이템입니다"
	if gold < int(bp.gold):
		return "골드가 부족합니다"
	if stones < int(bp.stones):
		return "마법의 돌이 부족합니다"
	return ""


## 사기: 가진 재료는 칸에서 빠지고 새 아이템이 들어가요. [골드, 돌] 사용량을 돌려줘요.
func buy(id: String) -> Array:
	var bp := buy_plan(id)
	var at := 999
	for u in bp.used:   # 어비스 원정: 재료가 있던 칸에 새 아이템이 들어가요 (장착한 재료로 만들면 그대로 장착)
		at = mini(at, inv.find(u))
	inv.clear()
	inv.append_array(bp.left)
	if mode == "abyss" and at < inv.size():
		inv.insert(at, id)
	else:
		inv.append(id)
	if int(DB.items[id].t) == 4 and not has_myth(id):
		var ms := myths()
		ms.append(id)
		myth = ",".join(ms)
	if mode == "abyss" and inv.rfind(id) >= EQ_MAX:   # 가방에 들어갔는데 장착한 것보다 등급이 높으면 가장 낮은 것과 바꿔 장착
		var lo := 0
		for k in EQ_MAX:
			if [int(DB.items[inv[k]].t), full_cost(inv[k])] < [int(DB.items[inv[lo]].t), full_cost(inv[lo])]:
				lo = k
		if int(DB.items[inv[lo]].t) < int(DB.items[id].t):
			inv_swap(inv.rfind(id), lo)
	rewear()
	return [int(bp.gold), int(bp.stones)]


## 팔기: 재료까지 합친 값의 60%
func sell_value(id: String) -> int:
	return int(full_cost(id) * 0.6)


func sell(id: String) -> int:
	var v := sell_value(id)
	if mode == "abyss" and id in inv:   # 같은 것이 여러 개면 가방에 있는 것부터
		inv.remove_at(inv.rfind(id))
	else:
		inv.erase(id)
	if has_myth(id) and not id in inv:   # 같은 것이 칸에 더 없으면 신화 목록에서 빼요
		var ms := myths()
		ms.remove_at(ms.find(id))
		myth = ",".join(ms)
	rewear()
	return v


## 축복 카드 n장 (꺼진 것·공격력 영웅의 '영창 가속' 빼고 무작위)
func boon_pool(n: int) -> Array:
	var pool: Array = DB.boons.filter(func(b): return not b.has("off") and not (b.id == "cs" and not CastT.is_ap(hero, build)) \
		and not (b.id == "petd" and not (hero == "nec" and build == "summon")))   # 군단의 맹약(소환물 피해): 강령술사 소환 빌드만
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
		"attack_move": [KEY_A],   # 마우스 조작: A 누르고 클릭 = 공격 이동
		"basic_attack": [KEY_Z],   # 기본 공격: 누르면 그 자리에 멈춰서 가까운 적을 쳐요 (누르고 있으면 계속)
		"interact": [KEY_G], "pause": [KEY_ESCAPE], "shop": [KEY_S], "camp_tp": [KEY_B], "char": [KEY_C], "skills": [KEY_K], "bag": [KEY_I],
	}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in keys[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)


# ------------------------------------------------------------------ 스킬 증강 (docs/augments.md, 웹판 offerAug)
## 멀티에서는 안 나오는 증강: 성직자 수호의 유성이 멀티에서는 적에게 안 떨어지고 동료 보호막이 돼서, 유성 피해 증강은 쓸모가 없어요
const SOLO_AUGS := ["ph_big"]


## 이 영웅·빌드에서 나올 수 있는 증강
func aug_list() -> Array:
	var out: Array = []
	for x in DB.augs.get(hero, []):
		if x.has("off"):
			continue
		if Net.online and str(x.id) in SOLO_AUGS:
			continue
		var br = x.get("br", null)
		if br == null or (br is Array and build in br) or (br is String and (br == "" or br == build)):
			out.append(x)
	return out


func aug_def(id: String) -> Dictionary:
	for x in DB.augs.get(hero, []):
		if x.id == id:
			return x
	return {}


## 증강 레벨 (없으면 0)
func al(id: String) -> int:
	return int(augs.get(id, 0))


func aug_max(x: Dictionary) -> int:
	return 3 if x.has("v") else 1


## 증강 숫자: 지금 레벨의 값에서 i 번째 숫자 ("15%" → 15, "-1초" → 1, "×1.25" → 1.25). 없으면 0
func av(id: String, i := 0) -> float:
	var lv := al(id)
	if lv <= 0:
		return 0.0
	var x := aug_def(id)
	if not x.has("v"):
		return 0.0
	return _nums(str(x.v[lv - 1]), i)


func _nums(s: String, i: int) -> float:
	var re := RegEx.new()
	re.compile("[0-9]+([.][0-9]+)?")
	var ms := re.search_all(s)
	return float(ms[i].get_string()) if i < ms.size() else 0.0


## 증강이 붙는 스킬 칸 (0~3, 평타 "atk", 패시브 "pas"). 마법 탄환 빌드의 지뢰는 W 칸
func aug_slot(x: Dictionary):
	var s = x.s
	if s is String:
		return s
	if x.get("sk", "") == "mine" and build == "mag":
		return 1
	return int(s)


## 레벨을 채운 설명 (lv = 0 이면 1레벨, to > 0 이면 "a → b")
func aug_text(x: Dictionary, lv: int, to := 0) -> String:
	var d := str(x.d)
	if not x.has("v"):
		return d
	var v: Array = x.v
	var s: String = str(v[maxi(0, lv - 1)]) if to <= 0 else "%s → %s" % [v[maxi(0, lv - 1)], v[to - 1]]
	# {u} = 부호를 뗀 값 ("+10%" → "10%"): "~가 {u} 증가합니다" 처럼 문장에 쓸 때
	var u := s.replace("+", "").replace("-", "").replace("×", "")
	return d.replace("{v}", "[color=#ffd36a]%s[/color]" % s).replace("{u}", "[color=#ffd36a]%s[/color]" % u)


## 카드 n장: 강화할 수 있는 증강이 있으면 1장 이상 강화 카드, Lv5 이상인데 R 증강이 없으면 R 증강 먼저 (웹판 규칙)
func aug_cards(plv: int, n := -1) -> Array:
	if n < 0:
		n = mini(5, 3 + Meta.up_r("augn"))   # 휘장 강화 '증강 통찰': 카드 +1장씩
	var pool: Array = []
	for x in aug_list():
		var slot = aug_slot(x)
		if slot is int and plv < int(DB.unl[slot]):
			continue
		var lv := al(x.id)
		if lv >= aug_max(x):
			continue
		if lv == 0 and aug_blocked(x):   # 같이 못 가지는 증강을 이미 가졌어요
			continue
		pool.append(x)
	pool.shuffle()
	var cards: Array = []
	var has_r := augs.keys().any(func(id): return aug_slot(aug_def(id)) is int and aug_slot(aug_def(id)) == 3)
	if plv >= 5 and not has_r:
		for x in pool:
			if aug_slot(x) is int and aug_slot(x) == 3 and al(x.id) == 0:
				cards.append(x)
				break
	for x in pool:
		if cards.size() < n and al(x.id) > 0 and not x in cards:
			cards.append(x)
			break
	for x in pool:
		if cards.size() < n and not x in cards:
			cards.append(x)
	cards.shuffle()
	return cards


## 같이 못 가지는 증강 (ex) id 목록
func aug_ex(x: Dictionary) -> Array:
	if not x.has("ex"):
		return []
	return x.ex if x.ex is Array else [str(x.ex)]


## 이 증강과 부딪치는 증강을 이미 가졌는지 (서로 반대 방향: 공격력↔공격 속도 같은)
func aug_blocked(x: Dictionary) -> bool:
	for e in aug_ex(x):
		if al(str(e)) > 0:
			return true
	for id in augs:   # 반대쪽에만 ex 가 적혀 있어도 막아요
		if str(x.id) in aug_ex(aug_def(str(id))):
			return true
	return false



func aug_take(id: String) -> void:
	augs[id] = al(id) + 1
	aug_pick = maxi(0, aug_pick - 1)


## 이 칸에 붙은 증강들의 강화 단계 합 (레벨 2 = 1, 레벨 3 = 2)
func aug_ups(slot) -> int:
	var n := 0
	for id in augs:
		var s = aug_slot(aug_def(id))
		if typeof(s) == typeof(slot) and s == slot:
			n += int(augs[id]) - 1
	return n


# 스킬 피해·재사용에 더하는 증강 (합연산: 모두 더한 뒤 한 번에 곱해요)
const AUG_DMG := {"gl_qd": 0, "du_qd": 0, "ts_wd": 1, "tr_ed": 2, "pj_qd": 0, "nm_qd": 0, "bd_wd": 1, "gn_qd": 0, "gc_ap": 3}
const AUG_DMG_FIX := {"gl_rf": -0.4, "gl_rs": 0.5, "pj_big": 0.2, "ee_huge": 0.25}
const AUG_CD_SEC := {"gl_wcd": 1, "sn_qcool": 0, "sn_wcd": 1, "tr_wcd": 1, "du_ecd": 2, "ns_wcd": 1, "ph_rcd": 3, "ea_qcd": 0}
const AUG_CD_FIX := {"gl_rf": [3, 0.5], "gl_rs": [3, -0.4], "du_rshort": [3, 0.35], "ph_ecd": [2, "10"], "du_rlong": [3, "-10"]}


## 스킬 피해 보너스 합 (강화 단계마다 +20% + 피해 증강)
func aug_dmg(slot: int) -> float:
	var b := 0.2 * aug_ups(slot)
	for id in AUG_DMG:
		if al(id) > 0 and aug_slot(aug_def(id)) is int and aug_slot(aug_def(id)) == slot:
			b += av(id) / 100.0
	for id in AUG_DMG_FIX:
		if al(id) > 0 and aug_slot(aug_def(id)) is int and aug_slot(aug_def(id)) == slot:
			b += float(AUG_DMG_FIX[id])
	return b


## 재사용 대기 줄이는 비율 합 (강화 단계마다 8% + 비율 증강)
func aug_cd_pct(slot: int) -> float:
	var b := 0.08 * aug_ups(slot)
	for id in AUG_CD_FIX:
		var f: Array = AUG_CD_FIX[id]
		if al(id) > 0 and int(f[0]) == slot and not f[1] is String:
			b += float(f[1])
	return b


## 재사용 대기에서 빼는 초 (음수면 늘어나요)
func aug_cd_sec(slot: int) -> float:
	var s := 0.0
	for id in AUG_CD_SEC:
		if al(id) > 0 and aug_slot(aug_def(id)) is int and aug_slot(aug_def(id)) == slot:
			s += av(id)
	for id in AUG_CD_FIX:
		var f: Array = AUG_CD_FIX[id]
		if al(id) > 0 and int(f[0]) == slot and f[1] is String:
			s += float(f[1])
	return s


## 평타 피해 보너스 합 (평타 증강 강화 단계마다 +15%)
func aug_basic() -> float:
	return 0.15 * aug_ups("atk")


## 조작 방식 바꾸기 (설정 파일에 저장)
func set_ctrl(m: String) -> void:
	ctrl = m
	var cf := ConfigFile.new()
	cf.load(SETTINGS)
	cf.set_value("play", "ctrl", m)
	if not OS.has_environment("AE_TEST"):   # 시험 중엔 저장하지 않아요
		cf.save(SETTINGS)


func ctrl_name() -> String:
	return "방향키 + QWER (자동 조준)" if ctrl == "keys" else "마우스 + QWER (커서 조준)"


func salt_blank() -> Dictionary:
	return {"sk": [0.0, 0.0, 0.0, 0.0], "atk": 0.0, "heal": 0.0, "mcd": 0.0, "buff": 0.0, "pas": 0.0}


func sv(k: String) -> float:
	return float(salt.get(k, 0.0))


## 이동기인지 (스킬 강화 제단 '이동기 재사용 대기')
func is_move_sk(i: int) -> bool:
	return i in MOVESK.get(hero, []) or (hero == "trk" and build == "shot" and i == 1)


# ------------------------------------------------------------------ 보호막 (모든 보호막 공통)
## 시간이 지나도 줄지 않고 그대로 있다가, 지속시간이 끝나면 한 번에 사라져요. 따로 적혀 있지 않으면 7초 (사용자 지정, 2026-12-25)
## 보호막마다 한 겹(layer = [남은 양, 남은 시간]). 맞으면 먼저 끝나는 겹부터 깎여요.
const SH_DUR := 7.0

func shield_add(n: Node, v: float, dur: float = SH_DUR) -> void:
	if v <= 0.0:
		return
	shield_tick(n, 0.0)
	if n.get("mf") != null:   # 신화 수호기사의 칠흑갑옷: 보호막을 받으면
		n.mf.on_shielded()
	n.sh_layers.append([v, dur])
	n.shield += v


## 매 틱: shield 값이 직접 늘었으면 7초짜리 새 겹, 줄었으면(맞음) 먼저 끝나는 겹부터 깎고, 시간이 다 된 겹은 지워요
func shield_tick(n: Node, dt: float) -> void:
	var L: Array = n.sh_layers
	var sum := 0.0
	for l in L:
		sum += l[0]
	if n.shield > sum + 0.01:
		var v: float = n.shield - sum
		L.append([v, SH_DUR])
	elif n.shield < sum - 0.01:
		var cut: float = sum - n.shield
		L.sort_custom(func(a, b): return a[1] < b[1])
		for l in L:
			var c := minf(l[0], cut)
			l[0] -= c
			cut -= c
			if cut <= 0.0:
				break
	var tot := 0.0
	for i in range(L.size() - 1, -1, -1):
		var l: Array = L[i]
		l[1] -= dt
		if l[1] <= 0.0 or l[0] <= 0.01:
			L.remove_at(i)
		else:
			tot += l[0]
	n.shield = tot
