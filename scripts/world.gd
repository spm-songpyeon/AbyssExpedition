extends Node2D
const ObjFX = preload("res://scripts/obj_fx.gd")   # class_name 을 쓰면 PC판 뼈대가 바뀌어서 이렇게 불러요
const Height = preload("res://scripts/height.gd")   # class_name 을 쓰면 PC판 뼈대가 바뀌어서 이렇게 불러요
const Fit := preload("res://scripts/phone_fit.gd")   # 휴대폰 화면 맞춤
## 한 막(던전 한 층) 또는 마을을 만들고 돌리는 장면.

var dungeon: Dungeon
var field: Field = null
var interacts: Array = []      # G로 쓰는 것: 축복의 정수(orb)·축복의 제단(altar) {pos, kind, used}
var gate: Dictionary = {}      # 보스방 관문 (중간 보스를 잡으면 열려요)
var seal: Dictionary = {}      # 보스방 봉인: 들어가면 보스를 잡을 때까지 못 나가요 (걷기·점멸·돌진 모두)
var fog: Node2D = null
var _prop_at := PackedVector2Array()      # 소품을 놓은 자리
var _field_segs := PackedVector2Array()   # 벽 테두리 선분 (마을에서 미리 계산)
var _wall_shapes: Array[RID] = []
var act_def: Dictionary = {}
var player: Player
var in_town := false
var act_i := 0                  # 이 장면의 막 번호 (막을 깨면 Game.act는 바로 다음 막으로 바뀌어요)
var boss_ref: Enemy = null
var mid_room: Dictionary = {}  # 중간보스 방 {cx, cy, R, sq, doors}
var mid_ref: Enemy = null      # 중간 보스 (화면 위 체력바)
var cleared := false
var portal_pos := Vector2.INF   # 열린 포털 위치 (없으면 INF)
var portal_to := ""             # "act" = 마을 → 다음 막, "town" = 막 → 마을
var time := 0.0
var seen := PackedByteArray()

# 마을
var town_npc := Vector2.INF     # 대장장이 위치
var town_fire := Vector2.INF    # 모닥불 위치
var camp_fire := Vector2.INF    # 보스 앞 야영지 모닥불
# 피해 집계 (웹판 G.meter): 막마다 새로, 10초 동안 아무도 안 때리면 비워요
var dmg_tag := ""              # 지금 들어가는 피해의 출처 (Q·W·E·R·pet·bleed, 비면 기본 공격)
var meter: Dictionary = {}      # 출처 → [이름, 피해 합, 색]
var mlog: Array = []            # [시간, 피해] 최근 5초 → 초당 피해
var _mfight := -99.0
## 피해 집계 계속 켜 두기 (false = 10초 동안 아무도 안 때리면 비워요). 피해 집계 창 아래 버튼으로 바꾸고 설정 파일에 남겨요
static var meter_keep := false
static var _mk_loaded := false
var act_elites := 0             # 이번 막에 잡은 엘리트 수 (정산 줄)
var _seen_elite := false
var _camp_fx: Node2D = null
var _at_fire := false
var _want_smith := false
const SHOP_MAX := 2              # 던전 상점: 말 걸기 2번까지
const CAMP_MAX := 1              # 모닥불 쉬기: 막마다 1번 + 휘장 강화 "꺼지지 않는 불씨" 단계만큼
func camp_max() -> int:
	return CAMP_MAX + Meta.up_r("camp")


func camp_left() -> int:
	return maxi(0, camp_max() - camp_uses)


var shop_uses := 0
var camp_uses := 0
var found_shop := false          # 상점을 찾았는지 (가까이 가 봤는지)
var found_camp := false          # 보스 앞 모닥불을 찾았는지
var mid_dead := false            # 중간 보스를 잡았는지 → 찾은 곳으로 포탈 (S 상점 · B 모닥불)
const TP_CAST := 4.0             # S·B 이동: 이 시간 동안 가만히 서 있어야 해요
var _tp_t := -1.0                # 정신집중 남은 시간 (-1: 안 하는 중)
var _tp_at := Vector2.INF        # 정신집중을 시작한 자리
var _tp_to := Vector2.INF
var _tp_name := ""
var _all_clear := false          # 모든 적을 잡았는지
var camp_offer := false          # 모든 적을 잡음 → G로 보스 앞 모닥불로 갈 수 있어요
var _town_ready: Dictionary = {}  # 멀티(방장): 막 돌파 축복을 다 고른 사람
var _town_wait := -1.0           # 멀티(방장): 동료를 기다리는 남은 시간 (다 되면 모두 마을로)
var _labels: Node2D             # 글씨(상점·북문·훈련장·DPS) 그리는 층
var _shadows: Node2D           # 4막 소품 그림자
var _decor: Node2D              # 목책·울타리·모닥불 그리는 층
var _font: Font
var _leaving := false

var floor_layer: Node2D
var ent_layer: Node2D      # y 정렬 (캐릭터·몬스터)
var proj_layer: Node2D
var fx_layer: Node2D
var hud: Node
var cam: Camera2D

var _hold := 0.0
var veil_t := 0.0              # 진화 카심: 모래 장막 (내 주변 말고 어두워져요)
var ecl_t := 0.0               # 진화 네페르칸: 일식 (어두워지고 남은 시간 표시)
var flash_t := 0.0             # 진화 네페르칸: 일식 끝 섬광
var _plight: PointLight2D = null
var _cm: CanvasModulate = null
var _cm0 := Color.WHITE
var _evo_ui: CanvasLayer = null
var _evo_flash: ColorRect = null
var _evo_lbl: Label = null
var _amove := false            # A 를 눌러 공격 이동 클릭을 기다리는 중 (마우스 조작)
var _no_hold := false          # 공격 이동 클릭 뒤: 버튼을 뗄 때까지 누르고 있기 이동 안 함
var _keys_msg_t := 0.0   # 방향키 조작 중 클릭 안내 (너무 자주 안 뜨게)
var _shake := 0.0
var _rd := 0.0
static var WEB := OS.has_feature("web") or OS.has_feature("mobile")   # 휴대폰 앱도 웹판처럼 가볍게
var _seen_t := 0.0
var _enemy_list: Array = []
var corpses: Array = []   # 최근에 죽은 몬스터 [{k, pos, t}] (부활의 사제)
var mercs: Array = []          # 용병 (Merc)
var others: Dictionary = {}    # 멀티: 다른 사람 그림자 (피어 id → Ghost)
var eid: Dictionary = {}       # 멀티: 몬스터 번호 → Enemy
var _next_eid := 0
var _ready_done := false
var _portal_msg_t := 0.0
var _revive_t := 0.0
var tut: Node = null           # 튜토리얼 안내 (scripts/tutorial.gd)
var fate: Node = null          # 어비스 원정: 운명의 제단 방 (scripts/fate_room.gd)


## 캐릭터·몬스터 테두리 색: 막 바닥과 반대되는 옅은 색 [r, g, b, 진하기]
const OUTLINE := {
	"town": [0.10, 0.07, 0.04, 0.6],    # 밝은 풀밭·흙 → 진한 갈색
	"cave": [0.95, 0.88, 0.74, 0.62],    # 어두운 잿빛 → 옅은 크림
	"castle": [1.0, 0.80, 0.50, 0.6],   # 푸른 회색 판석 → 옅은 호박색
	"hell": [0.62, 0.92, 1.0, 0.6],     # 검붉은 현무암·용암 → 옅은 하늘색
	"desert": [0.70, 1.0, 0.92, 0.6],   # 붉은 보랏빛 노을 모래 → 옅은 청록
	"ice": [0.16, 0.08, 0.05, 0.65],      # 하얀 얼음 → 진한 적갈색
}


func _ready() -> void:
	meter_keep_load()
	# 새 장면은 절대 멈춘 채로 시작하지 않아요: 마을의 증강 창이 로딩 화면 뒤에서 게임을 멈춘 채로 넘어오면
	# 막에서는 아무것도 움직이지 않고 창도 안 떠서 화면이 굳어 버렸어요 (0.1.3 웹판 버그)
	get_tree().paused = false
	_no_hold = Game.touch and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)   # 휴대폰: 앞 맵에서부터 대고 있던 손가락으로 엉뚱한 곳에 걸어가지 않게
	in_town = Game.in_town
	act_i = Game.act
	var oc: Array = OUTLINE.get("town" if Game.in_town else ("castle" if Game.fate else str(DB.acts[Game.act].get("decor", "cave"))), OUTLINE.cave)
	HeroSprite.outline = Color(oc[0], oc[1], oc[2], oc[3])
	dungeon = Dungeon.new()
	if in_town:
		act_def = DB.town
		dungeon.make_town()
		Game.preload_act()   # 다음 막 맵은 마을에 있는 동안 뒤에서 만들어요
	else:
		act_def = DB.acts[Game.act]
		var seed_v: int = Game.run_seed + Game.act * 7919
		if Game.fate:   # 운명의 제단: 왕성 바닥을 쓰는 방 하나
			act_def = DB.acts[1].duplicate()
			act_def.n = "운명의 제단"
			field = Field.new()
			field.tut = true
			field.fate = true
			field.generate(1, act_def, 0, 0, 12345)
			dungeon.make_field(field, 12345)
		elif Game.tut:
			field = Field.new()
			field.tut = true
			field.generate(0, act_def, 0, 0, 12345)
			dungeon.make_field(field, 12345)
		elif str(act_def.get("decor", "")) in Game.FIELD_DECORS:
			var pre := Game.take_field(Game.act)
			if pre.is_empty():
				field = Field.new()
				field.generate(Game.act, act_def, Game.diff, Game.ep, seed_v)
			else:
				field = pre.field
				_field_segs = pre.segs
			dungeon.make_field(field, seed_v)
		else:
			dungeon.generate(seed_v, 9)
	seen.resize(dungeon.w * dungeon.h)
	if in_town:
		seen.fill(1)
	_font = load("res://fonts/Pretendard-Bold.otf")
	Sfx.play("")   # 효과음 재생기 미리 띄우기 (파일 찾기·훑기)
	if Practice.on():   # 테스트 서버: 연습 도구 창
		add_child.call_deferred(Practice.panel())
	_build_layers()
	_build_floor()
	_build_walls()
	_spawn_player()
	if not in_town:
		SheetFX.warm(Game.hero)
	spawn_mercs()
	if in_town:
		_build_town()
	elif Game.fate:
		_build_field_decor()
		_build_camp_smithy()
	elif field:
		_populate_field()
		_build_field_decor()
		_build_altars()
		if not Game.tut:
			_build_salt_altar()
		_build_hearths()
		if Game.tut:
			_tut_chest()
		else:
			_build_chests()
			if Game.mode == "abyss":
				preload("res://scripts/corpse.gd").build(self)   # 어비스 원정: 탐험가의 시체
			_build_haz()
			_build_gate()
			_build_dens()
		_build_camp_smithy()
		if not Game.tut:
			_build_shrine()   # 모닥불·상점·상자를 다 놓은 뒤 (그 근처는 피해요)
			if not field.hz.is_empty():   # 높은 단이 있는 막: 짚라인·벽 거미
				terrain = preload("res://scripts/terrain.gd").new()
				terrain.build(self)
		_n_built = interacts.size()
		_n_en = _enemy_list.size()
		for i in _n_en:   # 막 중간 저장용 번호 (죽으면 목록에서 빠져도 번호는 그대로)
			(_enemy_list[i] as Node).set_meta("si", i)
	else:
		_populate()
	_build_light()
	if not in_town and not Game.tut and not Game.fate and field != null:   # 시야 안개
		fog = preload("res://scripts/fog.gd").new()
		add_child(fog)
		fog.setup(self)
	hud = preload("res://scripts/hud.gd").new()
	hud.world = self
	add_child(hud)
	if in_town:
		hud.banner(str(act_def.n), "다음 목적지: %s" % next_name())
		if to_fate():
			log_msg("북문 포털로 들어가면 운명의 제단에서 무기를 고릅니다.", Color(1, 0.84, 0.63))
		else:
			log_msg("북문 포털로 %s에 들어가세요." % DB.acts[Game.act].n, Color(1, 0.84, 0.63))
		if Game.act == 0:
			if Game.touch:
				log_msg("조이스틱 이동 · 공격 버튼: 멈춰서 가까운 적 공격 · QWER 스킬 · 1·2 물약", Color(0.7, 0.75, 0.85))
			elif Game.ctrl == "keys":
				log_msg("방향키 이동 · Z 기본 공격 (멈춰서 가까운 적) · QWER 스킬 · 1·2 물약", Color(0.7, 0.75, 0.85))
			else:
				log_msg("클릭 이동·공격 (적을 누르면 그 적) · A+클릭 공격 이동 · Z 기본 공격 · QWER 스킬 · 1·2 물약", Color(0.7, 0.75, 0.85))
			log_msg("훈련장 짚인형으로 스킬을 시험해 볼 수 있습니다.", Color(0.85, 0.78, 0.6))
	elif Game.fate:
		fate = preload("res://scripts/fate_room.gd").new()
		fate.world = self
		add_child(fate)
		if Game.weapon == "":
			hud.banner("운명의 제단", "무기 하나를 골라 1막으로 떠나세요")
			log_msg("무기에 다가가면 스킬을 볼 수 있습니다. 한 번 고른 무기는 이번 원정이 끝날 때까지 바꿀 수 없습니다.", Color(1, 0.84, 0.63))
		else:
			log_msg("북쪽 포털로 %s에 들어가세요." % DB.acts[Game.act].n, Color(1, 0.84, 0.63))
	elif Game.tut:
		tut = preload("res://scripts/tutorial.gd").new()
		tut.world = self
		add_child(tut)
	else:
		var ep_n: String = DB.episodes[Game.ep].n
		hud.banner(str(act_def.n), "%s · %s" % [ep_n, DB.diff[Game.diff].n])
		log_msg("깊은 곳의 보스를 찾아 쓰러뜨리세요.", Color(1, 0.84, 0.63))
	if not in_town:
		Game.rerolls = Meta.up_r("reroll")   # 휘장 강화 '운명 바꾸기': 막마다 축복 새로고침 1번
	if not in_town and not Game.fate and field != null and not Game.cp.is_empty():
		_cp_restore()   # 막 중간 저장이 있으면 그 자리부터
	elif Game.cp.size() > 0:
		Game.cp = {}
	var awn := int(Meta.data.get("awn", 0))
	if in_town and awn > 0:   # 각성 규칙 전에 3-3을 완수한 사람: 한 번만 알려요
		hud.banner("각성", "각성 룬 %d개가 Lv : 1로 열렸습니다" % awn)
		log_msg("에피소드 3 어려움을 완수한 기록이 있어 각성 룬 %d개가 Lv : 1로 열렸습니다. 룬 창에서 끼울 수 있습니다." % awn, Color(1, 0.62, 0.84))
		Meta.data.awn = 0
		Meta.save()
	Meta.save_run()   # 마을·막에 들어올 때마다 자동 저장 (이어하기)
	_ready_done = true
	if Net.online:
		log_msg("멀티플레이 · %d명 · 포털은 방장이 들어가면 모두 함께 이동합니다 · Enter 채팅" % Net.roster.size(), Color(0.6, 0.85, 1))
		Net._rj_t = 1.0   # 새 장면에 왔으니 곧 적어 둬요 (끊기면 여기로 돌아오게)
	if field and not Game.tut:   # 이 막을 하는 동안 그다음 막 맵을 조금씩 미리 만들어 둬요
		Game.preload_act(Game.act if Game.fate else Game.act + 1)
	Game.loading_done()


## 어비스 원정: 아직 무기가 없으면 북문 포털은 운명의 제단으로 가요
func to_fate() -> bool:
	return in_town and Game.mode == "abyss" and Game.weapon == ""


func next_name() -> String:
	return "운명의 제단" if to_fate() else str(DB.acts[Game.act].n)


var terrain: Node2D = null   # 짚라인·벽 거미 (scripts/terrain.gd). 높은 단이 있는 막만
func _build_layers() -> void:
	floor_layer = Node2D.new()
	floor_layer.z_index = -10
	add_child(floor_layer)
	ent_layer = Node2D.new()
	ent_layer.y_sort_enabled = true
	add_child(ent_layer)
	proj_layer = Node2D.new()
	proj_layer.z_index = 10
	add_child(proj_layer)
	fx_layer = Node2D.new()
	fx_layer.z_index = 20
	add_child(fx_layer)
	_decor = Node2D.new()
	_decor.z_index = -5
	_decor.draw.connect(_draw_decor)
	add_child(_decor)
	_labels = Node2D.new()
	_labels.z_index = 15
	_labels.draw.connect(_draw_labels)
	add_child(_labels)


func _build_floor() -> void:
	if in_town:
		# 마을 바닥: 미리 구운 그림 한 장 (tools/sprite/mk_town.js → art/town/gen/town_ground.png, 맵 전체를 2배로)
		var g := Sprite2D.new()
		g.texture = DB.tex("res://art/town/gen/town_ground.png")
		g.centered = false
		g.scale = Vector2(2, 2)
		g.position = -Vector2.ONE * float(dungeon.town.m)   # 걷는 맵 밖으로도 숲이 이어져요
		g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		floor_layer.add_child(g)
		return
	if field:
		_build_field_floor()
		return
	var img := dungeon.build_floor_image(act_def)
	var spr := Sprite2D.new()
	spr.texture = ImageTexture.create_from_image(img)
	spr.centered = false
	spr.scale = Vector2(Dungeon.PIX, Dungeon.PIX)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	floor_layer.add_child(spr)


## 바닥과 맞닿은 벽만 가로로 묶어서 충돌 상자로 만들어요
func _build_walls() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	add_child(body)
	if field:
		_build_field_walls(body)
		return
	var T := Dungeon.TILE
	for y in dungeon.h:
		var x := 0
		while x < dungeon.w:
			if _edge_wall(x, y):
				var x0 := x
				while x < dungeon.w and _edge_wall(x, y):
					x += 1
				var cs := CollisionShape2D.new()
				var rs := RectangleShape2D.new()
				rs.size = Vector2((x - x0) * T, T)
				cs.shape = rs
				cs.position = Vector2(x0 * T + (x - x0) * T / 2.0, y * T + T / 2.0)
				body.add_child(cs)
			else:
				x += 1


func _edge_wall(x: int, y: int) -> bool:
	if dungeon.is_floor(Vector2i(x, y)):
		return false
	for oy in range(-1, 2):
		for ox in range(-1, 2):
			if dungeon.is_floor(Vector2i(x + ox, y + oy)):
				return true
	return false


func _build_light() -> void:
	var dark := float(act_def.get("dark", 0.85))
	var cm := CanvasModulate.new()
	var v := 1.0 - dark * 0.78
	cm.color = Color(v, v * 0.95, v * 0.92)
	add_child(cm)
	var light := PointLight2D.new()
	var gt := GradientTexture2D.new()
	gt.width = 256
	gt.height = 256
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 0.93, 0.8, 1))
	gr.set_color(1, Color(0, 0, 0, 1))
	gr.add_point(0.55, Color(0.75, 0.66, 0.55, 1))
	gt.gradient = gr
	light.texture = gt
	light.texture_scale = 3.6
	light.energy = 0.1 if in_town else 1.15     # 마을은 낮이라 플레이어 빛을 거의 끔
	_plight = light
	_cm = cm
	_cm0 = cm.color
	player.add_child(light)


func _spawn_player() -> void:
	player = Player.new()
	player.setup(self, Game.hero)
	if not Game.carry.is_empty():
		var c: Dictionary = Game.carry
		player.lv = c.lv
		player.xp = c.xp
		player.gold = c.gold
		player.pots = c.pots
		player.stones = int(c.get("stones", 0))
		player.calc()
		player.hp = player.stats.hp
		player.mp = player.stats.mp
	if in_town:
		# 마을 남쪽 입구 근처 (웹판 start: 900, 1470 → 걷는 범위 안쪽으로)
		player.position = dungeon.center_of(dungeon.nearest_floor(dungeon.cell_of(dungeon.town_at("start"))))
	elif field:
		player.position = dungeon.fpos(Vector2(field.rooms[0].cx, field.rooms[0].cy))
	else:
		player.position = dungeon.center_of(dungeon.rooms[0].get_center())
	ent_layer.add_child(player)
	player.died.connect(_on_player_died)
	player.leveled.connect(_on_level)
	cam = Camera2D.new()
	cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS   # 물리 보간과 맞춤
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 9.0
	_cam_zoom()
	player.add_child(cam)
	get_viewport().size_changed.connect(func():   # 폰을 돌리거나 창 크기가 바뀌면 다시 맞춰요
		if is_instance_valid(cam):
			_cam_zoom())


## 보스전 화면: 막 보스와 싸우는 동안 카메라가 조금 멀어지고 보스 쪽으로 살짝 움직여요 (큰 보스의 머리가 화면 밖으로 잘리지 않게).
## 휴대폰은 평소에 당겨져 있어서(small_k) 더 많이 멀어져요. 싸움이 끝나면 천천히 돌아와요
var _bz := 1.0   # 보스전 · 높은 곳 배율 (1 = 평소)
var up_n := 0.0  # 내가 서 있는 높이 (층, 천천히 따라가요)
func _cam_zoom() -> void:
	cam.zoom = Vector2.ONE * 1.15 * small_k() * _bz


func _physics_process(dt: float) -> void:
	if cam == null or player == null:
		return
	var to := Vector2.ZERO
	var z := 1.0
	var b = boss_ref
	if b != null and is_instance_valid(b) and not b.dead and b.aggro and b.position.distance_to(player.position) < 900.0:
		z = 0.87 - 0.24 * (small_k() - 1.0)
		var mid: Vector2 = b.position - Vector2(0, b.sprite.top() * b.sprite.scale.y * 0.5)
		to = ((mid - player.position) * 0.35).limit_length(110.0)
	if fate != null:   # 운명의 제단: 제단과 무기 넷이 한 화면에 들어오게
		z = fate.VIEW.x
		to = Vector2(0, fate.VIEW.y)
	if not in_town:   # 높은 곳에 올라서면 화면이 조금 멀어지고 (한 층에 4.5%), 안개도 그만큼 물러나요 (fog.gd)
		up_n = lerpf(up_n, clampf(Height.tall(dungeon, player.position) / 48.0, 0.0, 3.0), 1.0 - exp(-dt * 4.0))
		z *= 1.0 - up_n * 0.045
	var k := 1.0 - exp(-dt * 3.0)
	if cam.position != to:
		cam.position = to if cam.position.distance_to(to) < 0.05 else cam.position.lerp(to, k)
	if _bz != z:
		_bz = z if absf(_bz - z) < 0.001 else lerpf(_bz, z, k * 0.7)
		_cam_zoom()
	for e in [mid_ref, boss_ref]:
		if e != null and is_instance_valid(e) and not e.dead:
			e.sprite.veil(player.position - e.position, not player.dead, dt)


## 작은 화면(폰 가로 화면 등)이면 카메라를 더 당겨서 캐릭터가 작게 보이지 않게 해요
## 화면 높이를 '폰 기준 크기'(고해상도 배율을 나눈 값)로 재요: 560 이상이면 그대로, 360 이면 1.4배
static func small_k() -> float:
	var win := DisplayServer.window_get_size()
	var sc := maxf(1.0, DisplayServer.screen_get_scale())
	if Fit.tall:   # 휴대폰 세로 화면: 좌우가 좁아서 당기지 않아요
		return 1.0
	var h := float(win.y) / sc
	if h <= 0.0:
		return 1.0
	return clampf(1.0 + (560.0 - h) / 500.0, 1.0, 1.4)


func _populate() -> void:
	var pool: Array = act_def.get("pool", [])
	var n := dungeon.rooms.size()
	var mid := n / 2
	for i in range(1, n):
		var r := dungeon.rooms[i]
		if i == n - 1:
			boss_ref = spawn_enemy(str(act_def.boss), dungeon.center_of(r.get_center()))
			for k in 2:
				_spawn_from_pool(pool, r)
			continue
		if i == mid and act_def.has("mid"):
			spawn_enemy(str(act_def.mid), dungeon.center_of(r.get_center()))
		var count := dungeon.rng.randi_range(3, 6)
		for k in count:
			_spawn_from_pool(pool, r)
		if i % 3 == 1 and act_def.has("spawner"):
			spawn_enemy(str(act_def.spawner), dungeon.random_point_in(r, 2))


# ------------------------------------------------------------------ 웹판 열린 필드 (FIELD_DECORS 막)
## 막별 겉모습: 웹판 FTH 색 + 4차 시안 특징. 색 값은 0~255.
const FIELD_SKIN := {
	"cave": {   # 1막 잿빛 거미굴: 갈색 흙 → 회색 재, 벽에 거미줄 커튼, 재 점
		"fl0": [58, 56, 57], "fl1": [74, 71, 70], "moss": [62, 66, 54], "soil": [78, 70, 64], "has_moss": 1.0,
		"face0": [98, 93, 90], "face1": [50, 47, 49], "top": [44, 42, 44], "rim": [112, 106, 100], "cob": 13.0, "wallh": 112.0, "ceil_dark": 1.0,
		"vein": [255, 120, 40], "has_vein": 1.0, "spk": [255, 150, 70], "has_spk": 1.0,
		"has_bfl": 1.0, "bfl0": [60, 50, 70], "bfl1": [80, 66, 94], "bspk": [210, 110, 255],
		"sig_ash": 1.0, "sig_web": 1.0},
	"castle": {   # 2막 몰락한 왕성: 푸른 회색 판석, 벽돌 벽에 아치 창, 석재 윗면, 보스 방 찢어진 융단
		"fl0": [62, 65, 77], "fl1": [82, 86, 100], "moss": [74, 84, 64], "soil": [78, 64, 52], "has_moss": 0.0,
		"face0": [102, 87, 79], "face1": [53, 45, 44], "top": [40, 40, 50], "rim": [120, 112, 104], "tile": 32.0, "wallh": 112.0, "ceil_dark": 1.0,
		"sig_arch": 1.0, "acc0": [104, 28, 38], "acc1": [168, 136, 64]},
	# 3·4·5막은 땅 세 가지(0 · 1 · 2)를 섞어요 (shaders/field3.gdshader). 배열 셋 = 땅마다 값
	"hell": {   # 3막 불꽃 첨탑: 용암 바다 위에 뜬 흑요석 섬 + 무너진 용의 신전
		"rim0": [160, 122, 100], "rim1": [150, 128, 150], "rim2": [150, 128, 150], "jit": [0.18, 0.55, 0.55], "dirt_at": [0.68, 0.74, 2.0],
		"grid": 32.0, "slab": 0, "amp": 1.5, "amp2": 1.0, "last": 1, "over_k": 0.75, "lava": 1.0, "sea": 1.0, "lv_k": 0.2, "low": 0.86},
	"desert": {   # 4막 황혼 사구: 길게 휘는 모래 능선 + 층진 붉은 협곡 + 갈라진 마른 땅
		"rim0": [185, 131, 97], "rim1": [185, 131, 97], "rim2": [189, 138, 107], "jit": [1.0, 0.9, 0.9], "dirt_at": [2.0, 0.64, 0.66],
		"amp": 1.7, "amp2": 0.5, "over_k": 0.5, "cap": 6.0, "cap_c": [175, 125, 94], "drift": 1.0, "lv_k": 0.13, "low": 0.88},
	"ice": {   # 5막 얼어붙은 미궁: 얼어붙은 호수 + 얼음 덮인 돌 미궁 + 빙하 협곡 (크레바스)
		"rim0": [140, 162, 196], "rim1": [146, 170, 206], "rim2": [142, 168, 202], "jit": [0.8, 0.15, 0.6], "dirt_at": [0.58, 0.68, 0.62],
		"grid": 32.0, "slab": 1, "amp": 1.6, "amp2": 0.9, "cap": 10.0, "cap_c": [134, 158, 200], "drift": 1.0, "hole": 1.0, "lv_k": 0.1, "low": 0.8},
}
## 방 분위기 (field.rooms[].theme) → 땅 종류 값 (0~2). 딱 떨어지지 않게 해서 방 안에도 다른 땅이 조금씩 섞여요. 마지막은 통로
const FIELD_MIX := {"hell": [0.2, 0.84, 0.84, 0.55], "desert": [0.12, 1.0, 1.84, 0.62], "ice": [0.14, 1.0, 1.86, 0.98]}

## 새 타일 그림(art/field/<막>/t_*.png, tools/sprite/mk_tiles.js)으로 그리는 막. 여기에 넣으면 그 막도 새 바닥이 돼요
const FIELD_TILES := {"cave": "field2", "hell": "field3", "desert": "field3", "ice": "field3"}

## 막별 소품: 벽 밑 / 바닥 / 빛 나는 소품 (art/field/<막>/)
const FIELD_PROPS := {
	"hell": {"wall": ["brazier", "spikes", "pillar", "pillar_b", "rubble", "dragon"], "floor": ["skulls", "spikes", "brazier", "rubble", "pillar_b"],
		"glow": {"brazier": [1.0, 0.54, 0.23, 0.85], "spikes": [1.0, 0.42, 0.16, 0.22]}},
	"desert": {"wall": ["obelisk", "buried_pillar", "rocks", "deadtree", "pot", "cactus", "ribs"], "floor": ["bones", "bush", "pot", "rocks", "cactus", "ribs"],
		"glow": {}, "shadow": true},
	"ice": {"wall": ["ice_pillar", "crystal", "crystal_b", "snowrock", "deadtree", "frozen"], "floor": ["snowrock", "crystal", "crystal_b", "deadtree"],
		"glow": {"ice_pillar": [0.55, 0.88, 1.0, 0.3], "frozen": [0.55, 0.88, 1.0, 0.3], "crystal": [0.55, 0.88, 1.0, 0.5], "crystal_b": [0.55, 0.88, 1.0, 0.5], "hearth": [1.0, 0.62, 0.25, 0.9]}},
}


func _build_field_floor() -> void:
	var d := field.fd   # 바닥 255 · 벽 0 (field.gd 9단계에서 미리 만들어 둬요)
	var lv: ImageTexture = null
	if not field.hz.is_empty() and not field.soft:   # 높은 단: 셰이더가 절벽·계단을 그릴 때 쓰는 그림
		# R = 종류 + 층 × 8 · G = 높이 (2px 눈금) · B = 절벽은 위에서 몇 번째 줄, 바닥은 그늘 진하기. 언덕 둘레만 채워요
		var g := PackedByteArray()
		g.resize(d.size() * 3)
		for t in field.ters:
			if int(t.base) != 0:
				continue
			for j in range(maxi(0, t.j0 * Field.TS - 30), mini(field.ch, (t.j0 + t.h + t.z) * Field.TS + 30)):
				for i in range(maxi(0, t.i0 * Field.TS - 30), mini(field.cw, (t.i0 + t.w) * Field.TS + 30)):
					var k: int = j * field.cw + i
					g[k * 3] = field.hk[k] + int(field.hz[k] * Field.HU / 48.0 + 0.01) * 8
					g[k * 3 + 1] = field.hz[k]
					g[k * 3 + 2] = field.hb[k]
		lv = ImageTexture.create_from_image(Image.create_from_data(field.cw, field.ch, false, Image.FORMAT_RGB8, g))
	# 셰이더 하나가 쓸 수 있는 그림은 브라우저·휴대폰에서 16장까지예요 (엔진이 여러 장을 먼저 써요). 그래서 같은 크기 그림은 위아래로 이어 붙여 한 장으로 넘겨요
	var none := PackedByteArray()
	none.resize(d.size())
	var a_cd: PackedByteArray = none if field.cd.is_empty() else field.cd   # 벽 앞면에서 떨어진 거리 → 벽 윗면 띠와 천장 그림자
	var a_sg := none
	var a_hm := none
	var hm := field.decor == "ice"
	if hm:   # 크레바스만 흰색 → 셰이더가 부드럽게 읽어 테두리를 매끈하게
		a_hm = none.duplicate()
		for k in field.hole_k:
			a_hm[k] = 255
	var mask := Image.create_from_data(field.cw, field.ch, false, Image.FORMAT_R8, d)
	var spr := Sprite2D.new()
	spr.texture = ImageTexture.create_from_image(mask)
	spr.centered = false
	spr.scale = Vector2(Field.FC, Field.FC)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := ShaderMaterial.new()
	var tiles: bool = field.decor in FIELD_TILES   # 새 타일 그림으로 그리는 막
	mat.shader = load("res://shaders/%s.gdshader" % FIELD_TILES.get(field.decor, "field"))
	if tiles:
		mat.set_shader_parameter("t_all", load("res://art/field/%s/t_all.png" % field.decor))
		mat.set_shader_parameter("t_noise", load("res://art/field/t_noise.png"))
	mat.set_shader_parameter("px", Vector2(field.cw, field.ch) * Field.FC)
	var pm: Texture2D = spr.texture
	if hm:   # 5막: 크레바스도 바닥으로 보고 벽 테두리를 만들어요
		var d2 := d.duplicate()
		for k in field.hole_k:
			d2[k] = 255
		pm = ImageTexture.create_from_image(Image.create_from_data(field.cw, field.ch, false, Image.FORMAT_R8, d2))
	mat.set_shader_parameter("pre", _field_pre(pm))
	mat.set_shader_parameter("map_px", Vector2(field.cw, field.ch) * Field.FC)
	mat.set_shader_parameter("origin", dungeon.origin)
	mat.set_shader_parameter("mask", spr.texture)
	if lv:
		mat.set_shader_parameter("lvl", lv)
		# 바닥 그늘만 따로: 같은 그림을 두 가지로 읽으면 서로 섞여서 새 그림으로 만들어요
		var sg := PackedByteArray()
		sg.resize(d.size())
		for t in field.ters:
			if int(t.base) == 0:
				for j in range(maxi(0, t.j0 * Field.TS - 30), mini(field.ch, (t.j0 + t.h + t.z) * Field.TS + 30)):
					for i in range(maxi(0, t.i0 * Field.TS - 30), mini(field.cw, (t.i0 + t.w) * Field.TS + 30)):
						var k: int = j * field.cw + i
						var kd: int = field.hk[k]
						if kd == Height.K_NONE or kd == Height.K_TOP:
							sg[k] = field.hb[k]
						elif kd != Height.K_STAIR:   # 절벽 쪽 칸은 옆 바닥과 같게 (테두리에 밝은 띠가 안 생기게)
							for q in [k - 1, k + 1, k - field.cw, k + field.cw]:
								if q >= 0 and q < sg.size() and field.hk[q] == Height.K_NONE:
									sg[k] = maxi(sg[k], field.hb[q])
		a_sg = sg
		mat.set_shader_parameter("has_lvl", 1.0)
	var hsz := Vector2i(field.cw / 2, field.ch / 2)
	var hills: bool = not field.hs.is_empty()   # 부드러운 언덕: 높이와 밝기
	if hills or FIELD_MIX.has(field.decor):
		var lay: PackedByteArray = field.hs + field.hl
		if not hills:
			lay.resize(hsz.x * hsz.y * 2)
		if FIELD_MIX.has(field.decor):
			lay += _zone_map(hsz) + _near_map(mask, hsz)
		mat.set_shader_parameter("soft", ImageTexture.create_from_image(Image.create_from_data(hsz.x, lay.size() / hsz.x, false, Image.FORMAT_R8, lay)))
		mat.set_shader_parameter("soft_px", Vector2(hsz) * Field.FC * 2.0)
		mat.set_shader_parameter("has_soft", 1.0 if hills else 0.0)
	mat.set_shader_parameter("aux", ImageTexture.create_from_image(Image.create_from_data(field.cw, field.ch * 3, false, Image.FORMAT_R8, a_cd + a_sg + a_hm)))
	var skin: Dictionary = FIELD_SKIN.get(field.decor, {})
	for k in skin:
		var v = skin[k]
		mat.set_shader_parameter(k, Vector3(v[0], v[1], v[2]) if v is Array else v)
	if not field.br.is_empty():
		mat.set_shader_parameter("has_boss", 1.0)
		mat.set_shader_parameter("boss", Vector3(field.br.cx, field.br.cy, field.br.R))
		mat.set_shader_parameter("boss_sq", 1.0 if field.br.sq else 0.0)
	if field.decor == "castle" and not field.br.is_empty():
		var cr := _carpet_rect()
		mat.set_shader_parameter("carpet", Vector4(cr.position.x, cr.position.y, cr.end.x, cr.end.y))
		mat.set_shader_parameter("carpet_v", 1.0 if cr.size.y > cr.size.x else 0.0)
	spr.material = mat
	floor_layer.add_child(spr)


## 땅 종류 지도 (0~254 = 0~2, 16px 칸): 방마다 정한 분위기를 통로에서 부드럽게 이어요. 언덕 둘레는 그 언덕의 땅으로 똑같이
func _zone_map(hsz: Vector2i) -> PackedByteArray:
	const C := 128.0    # 거친 칸 (px)
	var mix: Array = FIELD_MIX[field.decor]
	var g := Vector2i(hsz.x / 8 + 1, hsz.y / 8 + 1)
	var by := {}
	for rm in field.rooms:
		by[Vector2i(rm.gx, rm.gy)] = float(mix[int(rm.get("theme", 0))])
	var im := Image.create(g.x, g.y, false, Image.FORMAT_R8)
	var hall := float(mix[3])
	for y in g.y:
		for x in g.x:
			var p := Vector2(field.x0 + (x + 0.5) * C, field.y0 + (y + 0.5) * C) / field.OCS
			var q := Vector2i(roundi(p.x), roundi(p.y))
			var o := (p - Vector2(q)).abs()
			im.set_pixel(x, y, Color((by.get(q, hall) if maxf(o.x, o.y) < 0.385 else hall) * 127.0 / 255.0, 0, 0))
	for wide in [3, 0]:     # 언덕 둘레를 넉넉히 채우고 → 흐려서 서서히 섞이게 → 언덕 자리만 다시 한 땅으로
		for t in field.ters:
			var r := Rect2i(int(t.i0) * 48 / 128 - wide, int(t.j0) * 48 / 128 - wide, 0, 0)
			r.end = Vector2i((int(t.i0) + int(t.w)) * 48 / 128 + 1 + wide, (int(t.j0) + int(t.h) + int(t.z)) * 48 / 128 + 1 + wide)
			im.fill_rect(r, Color(float(field.rooms[t.room].get("theme", 0)) * 127.0 / 255.0, 0, 0))
		if wide > 0:
			im.resize(g.x / 3 + 1, g.y / 3 + 1, Image.INTERPOLATE_TRILINEAR)
			im.resize(g.x, g.y, Image.INTERPOLATE_CUBIC)
	im.resize(g.x * 8, g.y * 8, Image.INTERPOLATE_BILINEAR)
	return im.get_region(Rect2i(Vector2i.ZERO, hsz)).get_data()


## 바닥에 가까운 정도 (0~255, 16px 칸): 3막 용암 바다가 섬 둘레에서만 환하게
func _near_map(mask: Image, hsz: Vector2i) -> PackedByteArray:
	if field.decor != "hell":
		var o := PackedByteArray()
		o.resize(hsz.x * hsz.y)
		return o
	var im: Image = mask.duplicate()
	im.resize(maxi(1, field.cw / 32), maxi(1, field.ch / 32), Image.INTERPOLATE_TRILINEAR)
	im.resize(hsz.x, hsz.y, Image.INTERPOLATE_BILINEAR)
	im.convert(Image.FORMAT_R8)
	return im.get_data()


## 새 타일 바닥의 밑그림: 매끈한 벽 테두리 · 벽 높이 · 그늘을 처음 한 번만 그려 두고 계속 다시 써요
func _field_pre(mask: Texture2D) -> Texture2D:
	var full := Vector2(field.cw, field.ch) * Field.FC
	var k := 1.0 if Game.touch or Web.on or maxf(full.x, full.y) > 8192.0 else 2.0   # 휴대폰·웹은 8px, PC 는 4px 마다 한 점
	var sz := Vector2i(Vector2(field.cw, field.ch) * k)
	var a := _bake(sz, 0, full, mask)
	var b := _bake(sz, 1, full, a.get_texture())
	b.add_child(a)   # 안쪽 것이 먼저 그려져요
	floor_layer.add_child(b)
	return b.get_texture()


func _bake(sz: Vector2i, no: int, full: Vector2, src: Texture2D) -> SubViewport:
	var v := SubViewport.new()
	v.size = sz
	v.transparent_bg = true
	v.disable_3d = true
	v.world_2d = World2D.new()
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	var r := ColorRect.new()
	r.size = Vector2(sz)
	r.material = ShaderMaterial.new()
	r.material.shader = load("res://shaders/field_pre.gdshader")
	r.material.set_shader_parameter("pass_no", no)
	r.material.set_shader_parameter("px", full)
	r.material.set_shader_parameter("src", src)
	v.add_child(r)
	return v


## 2막 보스 방 융단: 보스 방 입구에서 가운데(왕좌)까지, Field 좌표
func _carpet_rect() -> Rect2:
	var b: Dictionary = field.br
	var dd: Dictionary = b.doors[0] if b.doors.size() > 0 else {"dx": 0, "dy": 1}
	var R := float(b.R)
	var W := 72.0
	if int(dd.dx) != 0:
		var x0 := float(b.cx) if dd.dx > 0 else float(b.cx) - R * 1.1
		return Rect2(x0, float(b.cy) - W / 2.0, R * 1.1, W)
	var y0 := float(b.cy) if dd.dy > 0 else float(b.cy) - R * 1.1
	return Rect2(float(b.cx) - W / 2.0, y0, W, R * 1.1)


## 벽 = 매끈하게 편 테두리 선분 하나의 모양 (계단 모서리에 안 걸려요)
func _build_field_walls(body: StaticBody2D) -> void:
	if _field_segs.is_empty():
		_field_segs = field.wall_segments()
	var sh := PhysicsServer2D.concave_polygon_shape_create()
	PhysicsServer2D.shape_set_data(sh, _field_segs)
	PhysicsServer2D.body_add_shape(body.get_rid(), sh)
	_wall_shapes.append(sh)


func _exit_tree() -> void:
	for sh in _wall_shapes:
		PhysicsServer2D.free_rid(sh)
	_wall_shapes.clear()


## 이 방에 솟은 땅들 (넓은 것부터)
func _room_tops(rm: Dictionary) -> Array:
	var out: Array = []
	for i in field.ters.size():
		if field.rooms[field.ters[i].room] == rm:
			out.append(i)
	out.sort_custom(func(p, q): return int(field.ters[p].n) > int(field.ters[q].n))
	return out


## 웹판 방별 몬스터 예산(rm.sp) 그대로 배치
func _populate_field() -> void:
	for rm in field.rooms:
		if rm.get("safe", false):
			continue
		var c := dungeon.fpos(Vector2(rm.cx, rm.cy))
		var sp: Dictionary = rm.get("sp", {})
		var mobs: Array = []
		# 일반 몹은 3~6마리씩 무리지어 서 있어요 (흩어져 있으면 하나씩 잡혀서 위험한 느낌이 안 나요)
		var pack_c := c
		var pack_n := 0
		var pack_i := 0
		var pack_t := -1   # 이 무리가 설 언덕 (-1 = 땅)
		var tops := _room_tops(rm)
		for key in sp:
			for q in int(sp[key]):
				if not rm.get("boss", false) and not rm.get("midb", false):
					if pack_n <= 0:
						pack_n = 3 + dungeon.rng.randi_range(0, 3)
						pack_c = Vector2.INF
						# 언덕이 있는 방: 첫 무리는 언덕 위, 다음은 땅, 그다음은 또 언덕 위 (마릿수는 그대로, 자리만 나눠요)
						pack_t = tops[(pack_i / 2) % tops.size()] if not tops.is_empty() and pack_i % 2 == 0 else -1
						if pack_t >= 0:
							pack_c = dungeon.top_point(pack_t, 34.0)
							pack_n = mini(pack_n, maxi(2, int(field.ters[pack_t].n) / 8))   # 좁은 꼭대기에 몰리지 않게
						if pack_c == Vector2.INF:
							pack_t = -1
							pack_c = dungeon.random_floor_near(c, float(rm.R) * 0.75)
						pack_i += 1
					pack_n -= 1
					if pack_t >= 0:
						var tp := dungeon.top_point(pack_t, 24.0, pack_c, 120.0)
						var te := spawn_enemy(key, tp if tp != Vector2.INF else pack_c)
						if te:
							mobs.append(te)
						continue
					if pack_c.distance_to(c) > float(rm.R) * 1.2:   # 바닥이 없는 방 (못 찾으면 시작 자리로 가요): 몹을 두지 않아요
						continue
					var pe := spawn_enemy(key, dungeon.random_floor_near(pack_c, 90.0))
					if pe:
						mobs.append(pe)
					continue
				if rm.get("boss", false) and key == str(act_def.boss):
					boss_ref = spawn_enemy(key, c)
				elif rm.get("midb", false):
					var mb := spawn_enemy(key, c)
					if mb and mb.boss == "mid":
						mid_ref = mb
						mid_room = rm
				else:
					var e := spawn_enemy(key, dungeon.random_floor_near(c, float(rm.R) * 0.8))
					if e and not rm.get("boss", false) and not rm.get("midb", false):
						mobs.append(e)
		# 엘리트 (웹판 spawnRoom): 방마다 확률 p로 n마리 (접두어 aff개), 나머지도 extra 확률로 접두어 1개
		# 멀티: 모든 컴퓨터가 같은 씨앗으로 골라서 같은 몬스터가 같은 엘리트가 돼요
		if Game.tut:
			continue
		var cfg := elite_cfg(true)
		var er := RandomNumberGenerator.new()
		er.seed = Game.run_seed * 7 + Game.act * 977 + int(rm.cx) * 31 + int(rm.cy) * 17 + 99
		mobs = mobs.filter(func(x): return not x.spawner)
		for i in range(mobs.size() - 1, 0, -1):
			var j := er.randi_range(0, i)
			var tmp = mobs[i]
			mobs[i] = mobs[j]
			mobs[j] = tmp
		var n: int = int(cfg.n) if er.randf() < float(cfg.p) else 0
		for e in mobs:
			if n > 0:
				e.make_elite(int(cfg.aff), er)
				n -= 1
			elif er.randf() < float(cfg.extra):
				e.make_elite(1, er)
	if boss_ref == null:
		var b: Dictionary = field.rooms[-1]
		boss_ref = spawn_enemy(str(act_def.boss), dungeon.fpos(Vector2(b.cx, b.cy)))


## 막 특징 소품 (art/field/<막>/ — tools/export_field_props.gd 로 만든 그림, 1px = 월드 2px)
## 벽 앞: 큰 거미줄·고치 / 벽 밑: 종유석·알·뼈 / 바닥: 빛나는 버섯·보라 수정·뼈 / 거미줄 가닥
func _build_field_decor() -> void:
	if field.decor == "castle":
		_build_castle_decor()
		return
	if FIELD_PROPS.has(field.decor):
		_build_props_decor(FIELD_PROPS[field.decor])
		_build_moving_props()
		return
	if field.decor != "cave":
		return
	var wall_layer := Node2D.new()
	wall_layer.z_index = -6
	add_child(wall_layer)
	var used: Array[Vector2] = []   # 벽 밑에 이미 놓은 자리 (_build_den 이 피해요)
	var rng := dungeon.rng
	for rm in field.rooms:
		var c := dungeon.fpos(Vector2(rm.cx, rm.cy))
		var R := float(rm.R)
		var boss_room: bool = rm.get("boss", false)
		# 벽 밑 (발이 바닥에 닿게, y 정렬)
		for k in rng.randi_range(4, 7):
			var p := _below_wall(c, R)
			if p != Vector2.INF:
				used.append(p)
				var n: String = ["stalag_a", "stalag_b", "stalag_a", "eggs", "bones"][rng.randi() % 5]
				_field_prop(ent_layer, n, p + Vector2(0, 6))
				if n == "eggs":
					_small_light(p + Vector2(0, -6), Color(0.7, 0.8, 0.5), 0.2)
		# 벽 앞면 (벽에 붙은 그림이라 바닥보다 위, 캐릭터보다 아래)
		for k in rng.randi_range(2, 4):
			var p := _below_wall(c, R)
			if p != Vector2.INF:
				used.append(p)
				if rng.randf() < 0.5:
					var s := _field_prop(wall_layer, "bigweb", p)
					s.offset = Vector2(-s.texture.get_width() / 2.0, -s.texture.get_height() - 12)
				else:
					_field_prop(wall_layer, "cocoon", p + Vector2(rng.randf_range(-20, 20), -10))
		# 바닥 (방 가운데는 싸움 자리라 비워요)
		if not boss_room:
			for k in rng.randi_range(2, 4):
				var p := dungeon.random_floor_near(c, R * 0.85, R * 0.35)
				var n: String = ["gshroom", "gshroom", "pcrys", "bones"][rng.randi() % 4]
				if not dungeon.even(p, 26.0):   # 계단·절벽 끝에는 안 놓아요
					continue
				_field_prop(ent_layer, n, p)
				if n == "gshroom":
					_small_light(p + Vector2(0, -10), Color(0.4, 0.85, 0.95), 0.5)
				elif n == "pcrys":
					_small_light(p + Vector2(0, -20), Color(0.7, 0.45, 1.0), 0.45)
		# 바닥을 가로지르는 거미줄 가닥
		if rng.randf() < 0.6:
			_silk(c, R)
	_build_den(wall_layer, used)


## 1막 거미굴 느낌: 벽 밑 거미 구멍(안쪽에 눈), 알·고치 무더기, 벽의 거미줄을 더 놓아요
## dungeon.rng 를 쓰면 뒤에 정해지는 것(제단·상자 자리)이 달라져서 따로 만든 무작위를 써요
func _build_den(wall_layer: Node2D, used: Array[Vector2]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = Game.run_seed * 13 + Game.act * 311 + 5
	for rm in field.rooms:
		var c := dungeon.fpos(Vector2(rm.cx, rm.cy))
		var R := float(rm.R)
		var calm: bool = rm.get("safe", false) or rm.get("camp", false) or rm.get("shop", false)
		var nest: bool = rm.get("boss", false) or rm.get("midb", false)   # 보스들의 둥지는 더 빽빽하게
		for k in rng.randi_range(6, 9) if nest else (3 if calm else rng.randi_range(4, 7)):
			var p := _below_wall(c, R, rng)
			if p == Vector2.INF or used.any(func(q): return q.distance_to(p) < 120.0):
				continue
			used.append(p)
			var roll := rng.randf()
			if roll < 0.26 and not calm:
				_field_prop(wall_layer, "burrow", p + Vector2(0, 4))
			elif roll < 0.5:
				var s := _field_prop(wall_layer, "bigweb", p)
				s.offset.y -= 1
				s.flip_h = rng.randf() < 0.5
			elif roll < 0.68:
				for q in rng.randi_range(1, 3):
					_field_prop(wall_layer, "cocoon", p + Vector2(q * 34 - 50, -6 - rng.randi() % 14))
			else:   # 벽 밑 무더기: 알 + 바닥에 누운 고치
				_field_prop(ent_layer, "eggs" if rng.randf() < 0.6 else "eggs_b", p + Vector2(0, 8))
				_small_light(p + Vector2(0, -8), Color(0.75, 0.8, 0.55), 0.14)
				if rng.randf() < 0.6 and dungeon.even(p + Vector2(76, 26), 26.0):
					_field_prop(ent_layer, "victim", p + Vector2(76, 26))


## 3·4·5막 소품: 벽 밑 (벽에 기대는 것) + 바닥 (방 가운데는 싸움 자리라 비워요) + 빛
var _fade_spr: Array = []   # 얼음집·대장간·제단·집: 내 영웅이 뒤로 돌아가면 비쳐 보여요. [그림, 가리는 네모(발밑 기준), 지금 진하기, 옆 여유, 함께 비칠 그림(제단 위 수정)]
func _fade_add(s: Sprite2D, side := -12.0, top: CanvasItem = null) -> void:
	var r := s.get_rect()
	_fade_spr.append([s, Rect2(r.position * s.scale, r.size * s.scale), 1.0, side, top])


## d = 발밑에서 본 자리: 발이 그림 뒤에 있고 허리 위까지 그림에 묻히는지
func _fade_hid(d: Vector2, q: Array) -> bool:
	var r: Rect2 = q[1]
	if q[4] != null and d.y < 0.0 and d.y > -205.0 and absf(d.x) < 58.0:   # 제단 위에 뜬 수정에 가릴 때
		return true
	return d.y < 0.0 and d.y > r.position.y + 30.0 and d.x > r.position.x - float(q[3]) and d.x < r.end.x + float(q[3])


func _fade_tick() -> void:
	for q in _fade_spr:
		if not is_instance_valid(q[0]):
			continue
		var s: Sprite2D = q[0]
		var at := s.global_position
		var hid := _fade_hid(player.position - at, q)
		if not hid and q[4] != null:   # 제단은 싸움터 가운데에 있어서, 뒤에 숨은 몬스터·용병도 보이게 (화면에 있을 때만)
			if player.position.distance_squared_to(at) < 640000.0:
				for l in [_enemy_list, mercs]:
					for e in l:
						if is_instance_valid(e) and not e.dead and _fade_hid(e.position - at, q):
							hid = true
							break
					if hid:
						break
		var a := 0.45 if hid else 1.0
		if a != q[2]:
			q[2] = a
			s.create_tween().tween_property(s, "modulate:a", a, 0.18)
			if is_instance_valid(q[4]):
				q[4].create_tween().tween_property(q[4], "modulate:a", 0.4 if hid else 1.0, 0.18)


func _build_props_decor(pr: Dictionary) -> void:
	var rng := dungeon.rng
	var glow: Dictionary = pr.get("glow", {})
	for rm in field.rooms:
		var c := dungeon.fpos(Vector2(rm.cx, rm.cy))
		var R := float(rm.R)
		var boss_room: bool = rm.get("boss", false)
		for k in rng.randi_range(3, 6):
			var p := _below_wall(c, R)
			if p != Vector2.INF:
				_prop_lit(str(pr.wall[rng.randi() % pr.wall.size()]), p + Vector2(0, 8), glow)
		if not boss_room:
			for k in rng.randi_range(1, 3):
				var n := str(pr.floor[rng.randi() % pr.floor.size()])
				var p := dungeon.random_floor_near(c, R * 0.85, R * 0.4)
				if dungeon.even(p, 30.0):   # 계단·절벽 끝에는 안 놓아요
					_prop_lit(n, p, glow)
	# 5막: 시작 방에 모닥불, 보스 방 네 귀퉁이에 얼음 기둥
	if field.decor == "ice":
		for q in field.igloos:
			var s := _field_prop(ent_layer, "igloo_b" if q[1] else "igloo", dungeon.fpos(q[0]) + Vector2(0, 34))
			s.offset.y += 7.0
			_fade_add(s)
			if not q[1]:      # 안에서 새어 나오는 불빛
				_small_light(s.position + Vector2(0, 6), Color(1.0, 0.66, 0.34), 0.55)
		var s0: Dictionary = field.rooms[0]
		var sp := dungeon.random_floor_near(dungeon.fpos(Vector2(s0.cx, s0.cy)), 160.0, 90.0)
		_prop_lit("hearth", sp, glow)
		if not field.br.is_empty():
			var bc := dungeon.fpos(Vector2(field.br.cx, field.br.cy))
			for o in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var q: Vector2 = bc + o * float(field.br.R) * Vector2(0.55, 0.45)
				if dungeon.walkable(q):
					_prop_lit("ice_pillar", q, glow)


## 3·4·5막의 움직이는 소품: 벽 횃불(4·5막), 맵 밖 용암 바다의 불기둥(3막).
## 몬스터 공격으로 헷갈리지 않게 불기둥은 걸어 다닐 수 없는 곳에만 둬요. 모든 컴퓨터에서 같은 자리
func _build_moving_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = Game.run_seed * 13 + Game.act * 977 + 53
	var d := dungeon
	var layer := Node2D.new()
	layer.z_index = -6
	add_child(layer)
	var torch: String = {"desert": "torch", "ice": "torch_ice"}.get(field.decor, "")
	var base := PackedInt32Array()     # 벽 바로 아래 바닥 칸
	var far := PackedInt32Array()      # 바닥에서 세 칸 넘게 떨어진 곳
	for y in range(5, d.h - 3):
		for x in range(4, d.w - 4):
			if d.grid[y * d.w + x] == 1:
				if torch != "" and d.grid[(y - 1) * d.w + x] == 0:
					base.append(y * d.w + x)
			elif torch == "" and (x * 7 + y * 13) % 5 == 0 and _far_from_floor(x, y):
				far.append(y * d.w + x)
	var hole := {}                     # 5막 얼음 틈
	for k in field.hole_k:
		hole[k] = true
	var put: Array[Vector2] = []
	for n in mini(600, base.size() * 3):
		if put.size() >= 44:
			break
		var k: int = base[rng.randi() % base.size()]
		var p := d.center_of(Vector2i(k % d.w, k / d.w))
		while d.walkable(p + Vector2(0, -8)) and p.y > d.center_of(Vector2i(0, k / d.w)).y - 72.0:
			p.y -= 8.0
		if not d.walkable(p) or d.kind_at(p) != 0 or d.kind_at(p + Vector2(0, -16)) != 0 or d.near_ig(p, 170.0):
			continue
		var ok := true
		for o in [-32.0, 32.0]:   # 양옆도 똑같이 곧은 벽이어야 해요
			ok = ok and d.walkable(p + Vector2(o, 8)) and not d.walkable(p + Vector2(o, -16)) and not d.walkable(p + Vector2(o, -56))
			for up in [16.0, 40.0]:
				var hp := p + Vector2(o * 0.5, -up)
				ok = ok and not hole.has(int(hp.y / Field.FC) * field.cw + int(hp.x / Field.FC))
		for q in put:
			ok = ok and q.distance_to(p) > 420.0
		for q in _prop_at:                # 다른 소품에 가려지는 자리는 빼요
			ok = ok and (absf(q.x - p.x) > 74.0 or absf(q.y - p.y) > 90.0)
		if not ok:
			continue
		put.append(p)
		var s := ObjFX.prop(torch, 1.6, rng.randf() * 2.0)
		s.position = p + Vector2(0, -34)
		layer.add_child(s)
		s.lamp = _small_light(s.position + Vector2(0, -30), Color(1.0, 0.62, 0.28) if torch == "torch" else Color(0.45, 0.78, 1.0), 0.75)
	put.clear()
	for n in mini(500, far.size() * 2):
		if put.size() >= 26:
			break
		var k: int = far[rng.randi() % far.size()]
		var p := d.center_of(Vector2i(k % d.w, k / d.w))
		var ok := true
		for q in put:
			ok = ok and q.distance_to(p) > 330.0
		if not ok:
			continue
		put.append(p)
		var s := ObjFX.prop("geyser", 1.8, rng.randf() * 9.0)
		s.gap = rng.randf_range(2.5, 6.0)
		s.position = p
		layer.add_child(s)
		s.lamp = _small_light(p + Vector2(0, -50), Color(1.0, 0.5, 0.18), 0.8)


## 둘레(위로 다섯 칸, 옆·아래로 세 칸)에 바닥이 없고, 그 너머 가까이에는 바닥이 있어서 놀 때 보이는 자리
func _far_from_floor(x: int, y: int) -> bool:
	var d := dungeon
	for j in range(maxi(0, y - 5), mini(d.h, y + 4)):
		for i in range(maxi(0, x - 3), mini(d.w, x + 4)):
			if d.grid[j * d.w + i] == 1:
				return false
	for o in [Vector2i(5, 0), Vector2i(-5, 0), Vector2i(0, -7), Vector2i(0, 5), Vector2i(4, 4), Vector2i(-4, 4)]:
		if d.is_floor(Vector2i(x, y) + o):
			return true
	return false


func _prop_lit(n: String, foot: Vector2, glow: Dictionary) -> void:
	if ObjFX.SHEET.has(n):   # 움직이는 소품 (화로)
		var a := ObjFX.prop(n, 1.6, fmod(foot.x * 0.013 + foot.y * 0.007, 3.0))
		a.position = foot
		ent_layer.add_child(a)
		var ga: Array = glow[n]
		a.lamp = _small_light(foot + Vector2(0, -78), Color(ga[0], ga[1], ga[2]), ga[3])
		return
	var s := _field_prop(ent_layer, n, foot)
	if field.decor == "desert":   # 낮은 해(왼쪽) → 오른쪽으로 길게 눕는 그림자
		if _shadows == null:
			_shadows = Node2D.new()
			_shadows.z_index = -6
			add_child(_shadows)
		var sh := Sprite2D.new()
		sh.texture = s.texture
		sh.centered = false
		sh.offset = s.offset
		sh.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sh.transform = Transform2D(Vector2(2, 0), Vector2(-3.2, 0.7), foot)
		sh.modulate = Color(0.1, 0.04, 0.12, 0.42)
		_shadows.add_child(sh)
	if glow.has(n):
		var g: Array = glow[n]
		_small_light(foot + Vector2(0, -s.texture.get_height()), Color(g[0], g[1], g[2]), g[3])


## 2막 소품: 벽 밑 기둥·석상, 촛불(따뜻한 빛), 바닥 돌무더기·뼈, 창으로 드는 달빛, 보스 방 왕좌
func _build_castle_decor() -> void:
	var rng := dungeon.rng
	for rm in field.rooms:
		var c := dungeon.fpos(Vector2(rm.cx, rm.cy))
		var R := float(rm.R)
		var boss_room: bool = rm.get("boss", false)
		for k in rng.randi_range(3, 5):
			var p := _below_wall(c, R)
			if p != Vector2.INF:
				var n: String = ["pillar", "pillar", "pillar_broken", "statue", "candle"][rng.randi() % 5]
				_field_prop(ent_layer, n, p + Vector2(0, 8))
				if n == "candle":
					_small_light(p + Vector2(0, -14), Color(1.0, 0.75, 0.4), 0.6)
		if not boss_room:
			for k in rng.randi_range(2, 4):
				var p := dungeon.random_floor_near(c, R * 0.85, R * 0.35)
				var n: String = ["rubble", "rubble", "bones", "candle"][rng.randi() % 4]
				_field_prop(ent_layer, n, p)
				if n == "candle":
					_small_light(p + Vector2(0, -14), Color(1.0, 0.75, 0.4), 0.6)
	# 보스 방: 융단 끝(방 가운데 너머)에 왕좌, 양옆 촛불
	if not field.br.is_empty():
		var b: Dictionary = field.br
		var dd: Dictionary = b.doors[0] if b.doors.size() > 0 else {"dx": 0, "dy": 1}
		var c := dungeon.fpos(Vector2(b.cx, b.cy))
		var tp := c - Vector2(dd.dx, dd.dy) * float(b.R) * 0.55
		if dungeon.walkable(tp):
			_field_prop(ent_layer, "throne", tp)
			for sx in [-70, 70]:
				var cp: Vector2 = tp + Vector2(sx, 6)
				if dungeon.walkable(cp):
					_field_prop(ent_layer, "candle", cp)
					_small_light(cp + Vector2(0, -14), Color(1.0, 0.75, 0.4), 0.7)
	_moonshafts()
	_build_ruins()


## 2막 언덕 = 건물 터: 뒤쪽 가장자리에 무너진 벽, 옆 가장자리와 귀퉁이에 부러진 기둥
## 모두 걸을 수 없는 가장자리 돌 위에 서서 길을 막지 않아요. 벽은 캐릭터 키보다 낮게 (뒤에 있어도 머리가 보이게)
func _build_ruins() -> void:
	var rng := RandomNumberGenerator.new()   # dungeon.rng 를 쓰면 제단·상자 자리가 달라져요
	rng.seed = Game.run_seed * 13 + Game.act * 977 + 41
	var T: int = Field.TS
	var src: Image = DB.tex("res://art/field/castle/rwall.png").get_image()
	src.convert(Image.FORMAT_RGBA8)
	for ti in field.ters.size():
		var t: Dictionary = field.ters[ti]
		var is_top := func(x: int, y: int) -> bool:
			var k: int = (y * T + 3) * field.cw + x * T + 3
			return k >= 0 and k < field.hid.size() and field.hid[k] == ti + 1
		var rim := func(x: int, y: int) -> bool:   # 바로 바깥이 낮은 땅인 가장자리
			return field.hk[y * field.cw + x] == Height.K_RIM
		for y in range(t.j0, t.j0 + t.h):
			var x: int = t.i0
			while x < t.i0 + t.w:
				var x1 := x
				while x1 < t.i0 + t.w and is_top.call(x1, y) and not is_top.call(x1, y - 1) and rim.call(x1 * T + 3, y * T - 1):
					x1 += 1
				if x1 - x >= 2:
					_ruin_wall(src, x, x1, y, rng)
				x = maxi(x1, x + 1)
		for x in range(t.i0, t.i0 + t.w):   # 옆 가장자리 기둥
			for y in range(t.j0, t.j0 + t.h):
				if not is_top.call(x, y):
					continue
				for q in [-1, 1]:
					var rx: int = x * T - 1 if q < 0 else x * T + T
					if is_top.call(x + q, y) or not rim.call(rx, y * T + 4):
						continue
					var last: bool = not is_top.call(x, y + 1)
					if last or ((y - int(t.j0)) % 2 == 1 and rng.randf() < 0.6):
						var foot := dungeon.fpos(Vector2(field.x0 + (rx + (0.0 if q < 0 else 1.0)) * Field.FC, field.y0 + (y * T + (4.6 if last else 3.0)) * Field.FC))
						_field_prop(ent_layer, "pillar" if rng.randf() < 0.35 else "pillar_broken", foot)


## 무너진 벽 한 줄 (칸 x0~x1, 뒤 가장자리 줄 y). 세로 줄마다 높이를 다르게 잘라요
func _ruin_wall(src: Image, x0: int, x1: int, y: int, rng: RandomNumberGenerator) -> void:
	var W := (x1 - x0) * 24
	var H := src.get_height()
	var im := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var u0 := rng.randi_range(0, 5) * 24
	var n := W / 6
	var a := rng.randf() * TAU
	var keep := rng.randf_range(0.25, 0.75)       # 가장 많이 남은 곳
	var prev := 0
	for i in n:
		var d := absf(i / float(n) - keep) * (n / 8.0)
		var hh := 34.0 - d * 11.0 + sin(i * 0.9 + a) * 5.0 + rng.randf_range(-5, 5)
		if i % 9 == int(a) + 1:
			hh -= 12.0
		var c := clampi(int(hh / 6.0) * 6, 0, 36)
		if c < 6:
			prev = 0
			continue
		im.blit_rect(src, Rect2i((u0 + i * 6) % src.get_width(), H - c, 6, c), Vector2i(i * 6, H - c))
		im.fill_rect(Rect2i(i * 6, H - c, 6, 1), Color8(171, 150, 130))        # 부서진 윗면의 빛
		im.fill_rect(Rect2i(i * 6, H - c + 1, 6, 1), Color8(138, 120, 108))
		if prev > c:      # 왼쪽이 더 높으면 그 옆면은 그늘
			im.fill_rect(Rect2i(i * 6, H - prev, 1, prev - c), Color8(29, 26, 31))
		prev = c
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(im)
	s.centered = false
	s.offset = Vector2(0, -H)
	s.scale = Vector2(2, 2)
	s.position = dungeon.fpos(Vector2(x0 * 48.0 + field.x0, y * 48.0 + field.y0 - 1.0))
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ent_layer.add_child(s)


## 아치 창(셰이더: x % 168 = 80, 벽 앞면이 다 보이는 곳) 아래 바닥으로 비스듬히 드는 달빛
func _moonshafts() -> void:
	var img := Image.create(64, 256, false, Image.FORMAT_RGBA8)
	for y in 256:
		var t := y / 256.0
		var cx := 6.0 + t * 46.0
		var hw := 5.0 + t * 7.0
		for x in 64:
			var e := clampf(1.0 - absf(x - cx) / hw, 0.0, 1.0)
			var a := e * (1.0 - t) * minf(1.0, y / 10.0)
			img.set_pixel(x, y, Color(a, a, a, 1.0))
	var tex := ImageTexture.create_from_image(img)
	var F := Field.FC
	var seen := {}
	for j in range(8, field.ch):
		for i in field.cw:
			if field.at(i, j) != 1 or field.at(i, j - 1) == 1:
				continue
			var fx := field.x0 + i * F
			var xc := floori((fx + 4) / 168.0) * 168 + 80
			if xc < fx or xc >= fx + F:
				continue
			var full := true
			for o in [-3, -2, 2, 3]:   # 양옆 벽 밑동이 나란할 때만 창이 있어요 (셰이더와 같게)
				if field.at(i + o, j) != 1:
					full = false
			for q in range(1, 9):
				for o in [-3, -2, -1, 0, 1, 2, 3]:
					if field.at(i + o, j - q) == 1:
						full = false
			if not full or seen.has(xc * 100000 + j):
				continue
			seen[xc * 100000 + j] = true
			var l := PointLight2D.new()
			l.texture = tex
			l.color = Color(0.55, 0.7, 1.0)
			l.energy = 0.7
			l.offset = Vector2(26, 128)
			l.position = dungeon.fpos(Vector2(xc, field.y0 + j * F))
			add_child(l)


func _field_prop(layer: Node2D, n: String, foot: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = DB.tex("res://art/field/%s/%s.png" % [field.decor, n])
	s.centered = false
	s.offset = Vector2(-s.texture.get_width() / 2.0, -s.texture.get_height())
	s.scale = Vector2(2, 2)
	s.position = foot
	_prop_at.append(foot)
	s.flip_h = field.decor == "cave" and int(foot.x * 0.37 + foot.y * 0.61) % 2 != 0   # 같은 그림이 나란히 있어도 덜 똑같게
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(s)
	return s


## 방 안에서 바로 위(24px 안)가 벽인 바닥 점 = 벽 밑동
func _below_wall(c: Vector2, R: float, rng: RandomNumberGenerator = null) -> Vector2:
	if rng == null:
		rng = dungeon.rng
	for k in 50:
		var a := rng.randf() * TAU
		var p := c + Vector2(cos(a), sin(a) * 0.9) * R * rng.randf_range(0.4, 1.15)
		p = p.snapped(Vector2(8, 8))
		if dungeon.walkable(p) and not dungeon.walkable(p + Vector2(0, -24)) and dungeon.walkable(p + Vector2(0, 16)) and dungeon.kind_at(p) == 0 and dungeon.kind_at(p + Vector2(0, -24)) == 0 and not dungeon.near_ig(p, 150.0):
			return p
	return Vector2.INF


func _silk(c: Vector2, R: float) -> void:
	var a := dungeon.rng.randf() * TAU
	var ends: Array = []
	for b in [a, a + PI * dungeon.rng.randf_range(0.55, 0.9)]:
		var dir := Vector2(cos(b), sin(b))
		var p := c
		while dungeon.walkable(p + dir * 16) and p.distance_to(c) < R * 1.3:
			p += dir * 16
		if dungeon.kind_at(p + dir * 24) != 0:   # 높은 단에 걸리면 안 쳐요
			return
		ends.append(p)
	if (ends[0] as Vector2).distance_to(ends[1]) < 200:
		return
	var ln := Line2D.new()
	ln.width = 2
	ln.default_color = Color(0.86, 0.84, 0.78, 0.3)
	for k in 13:
		var f := k / 12.0
		ln.add_point((ends[0] as Vector2).lerp(ends[1], f) + Vector2(0, sin(f * PI) * 14))
	ln.z_index = -7
	add_child(ln)


## 마을 「여명의 쉼터」: 세 층 언덕 마을. 배치는 data/town_map.json (tools/sprite/mk_town.js)
##   위 = 대장간·상점·북문, 가운데 = 모닥불 광장·빨간 지붕 집, 아래 = 훈련장·파란 지붕 집
func _build_town() -> void:
	var tw: Dictionary = dungeon.town
	for s in tw.sprites:      # 발밑 기준이라 캐릭터와 앞뒤가 자연스럽게 겹쳐요. s[3] = 비스듬한 집의 앞 귀퉁이가 더 내려온 만큼
		var sp := _town_sprite(s[0], Vector2(s[1], s[2]))
		sp.offset.y += float(s[3])
		if sp.texture.get_width() >= 110 and sp.texture.get_height() >= 130:   # 집·큰 나무 뒤
			_fade_add(sp)
	for r in tw.rails:        # 절벽 끝 난간
		_town_sprite("rail", Vector2(r[0], r[1])).scale = Vector2(2, 2)
	for q in tw.lamps:
		var lp := Vector2(q[0], q[1])
		var sp := _town_sprite("lamp", lp)
		_small_light(dungeon.town_pos(lp) + Vector2(sp.texture.get_width() * 0.26, -sp.texture.get_height() * 0.6), Color(1, 0.8, 0.5), 0.22)
	town_npc = dungeon.town_at("npc")
	town_fire = dungeon.town_at("fire")
	portal_pos = dungeon.town_at("portal")
	portal_to = "act"
	for d in tw.dummies:
		spawn_enemy("dummy", dungeon.town_pos(Vector2(d[0], d[1])))
	_put_obj("fire", town_fire + Vector2(0, 6), 2.0)
	# 모닥불 빛
	var fl := PointLight2D.new()
	var gt := GradientTexture2D.new()
	gt.width = 128
	gt.height = 128
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 0.6, 0.3, 1))
	gr.set_color(1, Color(0, 0, 0, 1))
	gt.gradient = gr
	fl.texture = gt
	fl.texture_scale = 3.0
	fl.energy = 0.18
	fl.position = town_fire
	add_child(fl)


func _town_sprite(n: String, foot: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = DB.tex("res://art/town/gen/%s.png" % n)
	s.centered = false
	s.offset = Vector2(-s.texture.get_width() / 2.0, -s.texture.get_height())
	s.position = dungeon.town_pos(foot)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ent_layer.add_child(s)
	return s


func _small_light(p: Vector2, c: Color, energy: float) -> PointLight2D:
	var l := PointLight2D.new()
	var gt := GradientTexture2D.new()
	gt.width = 64
	gt.height = 64
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	var gr := Gradient.new()
	gr.set_color(0, c)
	gr.set_color(1, Color(0, 0, 0, 1))
	gt.gradient = gr
	l.texture = gt
	l.texture_scale = 2.5
	l.energy = energy
	l.position = p
	add_child(l)
	return l


func _spawn_from_pool(pool: Array, r: Rect2i) -> void:
	if pool.is_empty():
		return
	# pool 항목 = [몬스터, 비용]: 비용이 낮을수록 자주 나와요
	var total := 0.0
	for p in pool:
		total += 1.0 / float(p[1])
	var x := dungeon.rng.randf() * total
	var pick: String = str(pool[0][0])
	for p in pool:
		x -= 1.0 / float(p[1])
		if x <= 0:
			pick = str(p[0])
			break
	spawn_enemy(pick, dungeon.random_point_in(r, 1))


func spawn_enemy(k: String, pos: Vector2) -> Enemy:
	if not DB.enemies.has(k):
		return null
	var e := Enemy.new()
	e.setup(self, k, Game.ep, Game.diff, Game.act)
	e.position = dungeon.settle(pos, e.radius * 0.8 + 3.0) if field and e.boss == "" and k != "iprison" else pos   # 벽·절벽 사이에 끼어 나오지 않게
	if e.boss == "mid":
		mid_ref = e
	# 멀티: 막 안의 몬스터는 번호를 붙이고, 방장이 아니면 그림자로 (마을 짚인형은 각자)
	if Net.online and not in_town:
		e.nid = _next_eid
		_next_eid += 1
		eid[e.nid] = e
		e.proxy = not Net.is_host
		if Net.is_host and _ready_done:
			Net.espawn.call_deferred(self, e)
	ent_layer.add_child(e)
	_enemy_list.append(e)
	return e


func enemies() -> Array:
	return _enemy_list


# ------------------------------------------------------------------ 렉 줄이기: 멀리 있는 몹 재우기
## 맵 전체 몹을 매 프레임 그리고 생각시키면 몹이 많을수록 크게 느려져요 (478마리 판: 15 → 60프레임).
## 0.2초마다: 파티원(나·용병·다른 사람) 누구에게서든 화면 + 여유 안에 있으면 깨우고, 아니면 재워요.
## 이미 싸우던 몹(aggro)은 조금 더 멀어도 따라오고, 보스는 늘 깨어 있어요.
var _sleep_t := 0.0


func _sleep_tick(dt: float) -> void:
	_sleep_t -= dt
	if _sleep_t > 0.0:
		return
	_sleep_t = 0.2
	var vs: Vector2 = get_viewport().get_visible_rect().size / (cam.zoom if cam else Vector2.ONE)
	var wake: float = maxf(1100.0, vs.length() * 0.5 + 450.0)   # 화면 가장자리보다 450 더 바깥까지
	var chase: float = wake + 700.0
	var ps: Array[Vector2] = []
	if player:
		ps.append(player.position)
	for m in mercs:
		if is_instance_valid(m) and not m.dead:
			ps.append(m.position)
	for o in others.values():
		if is_instance_valid(o):
			ps.append(o.position)
	var w2 := wake * wake
	var c2 := chase * chase
	var fight := false
	for e in _enemy_list:
		if not is_instance_valid(e) or e.dead:
			continue
		if e.boss != "":
			e.set_asleep(false)
			fight = fight or e.aggro
			continue
		var d2 := INF
		for q in ps:
			d2 = minf(d2, e.position.distance_squared_to(q))
		e.set_asleep(not (d2 < w2 or (e.aggro and d2 < c2)))
		fight = fight or (e.aggro and d2 < w2)
	Game.busy = fight and not in_town


## 엘리트의 마법의 돌 7%. 멀티: 원정 씨앗 + 막 + 몬스터 번호로 정해서 모든 사람이 똑같이 받아요
## (전에는 각자 따로 뽑아서 같은 엘리트를 잡아도 개수가 달랐어요)
func _elite_stone(e: Enemy) -> bool:
	if not Net.online:
		return randf() < 0.07
	var r := RandomNumberGenerator.new()
	r.seed = hash("stone %d %d %d" % [Game.run_seed, Game.act, e.nid])
	return r.randf() < 0.07


func on_enemy_dead(e: Enemy) -> void:
	_enemy_list.erase(e)
	eid.erase(e.nid)
	Game.kills += 1
	if player.target == e:
		player.target = null
	# 웹판 rewardKill: 보스가 아니면 rewNorm 보정, 경험치는 XPM(0.605) 곱
	var rn := 1.0 if e.boss != "" else _rew_norm()
	var g := int(round(e.gold * rn * (1.0 + float(player.stats.gm))))
	if player.stats.khB > 0:
		player.hp = minf(player.stats.hp, player.hp + player.stats.khB * (10.0 + player.stats.hp * 0.1))
	if float(player.stats.kh) > 0:   # 룬 포식자: 처치 시 최대 체력 %
		player.hp = minf(player.stats.hp, player.hp + player.stats.hp * player.stats.kh)
	_core_burst(e)
	player.skills.aw_dead(e)   # 각성 룬 Lv : 2 (표식·불협 옮기기)
	if player.stats.km > 0:
		player.mp = minf(player.stats.mp, player.mp + player.stats.km * (10.0 + player.stats.mp * 0.1))
	player.gold += g
	if g > 0:
		Sfx.play("gold")
	_auto_last = minf(_auto_last, time - AUTO_T + 1.0)   # 몹을 잡으면 1초 안에 저장 (잡은 몹은 이어해도 다시 안 나와요)
	Game.merc_earn(e.gold * rn)   # 용병: 골드 획득 증가 전 골드의 50%
	player.gain_xp(e.xp * DB.XPM * rn)
	if g >= 1:
		FX.text_at(fx_layer, e.position + Vector2(0, -20), "+%dG" % g, Color(1, 0.84, 0.35), 13)
	if not e.elite.is_empty():   # 엘리트: 휘장 +0.3, 정산 줄, 마법의 돌 7% (소환 건물에서 나온 엘리트는 휘장 없음)
		act_elites += 1
		if not e.from_nest:
			Game.badge += 0.3
		log_msg("엘리트 %s을(를) 처치했습니다. +%dG" % [e.display_name, g], Color(1, 0.85, 0.42))
		FX.ring(fx_layer, e.position, e.radius + 30, Color(0.95, 0.76, 0.31), 0.5)
		if _elite_stone(e):
			player.stones += 1
			FX.text_at(fx_layer, e.position + Vector2(0, -40), "마법의 돌 +1", Color(0.56, 0.89, 1), 14)
			log_msg("엘리트가 마법의 돌을 떨어뜨렸습니다. %s+1" % ("모두 " if Net.online else ""), Color(0.56, 0.89, 1))
	if e.boss == "mid":
		_mid_down(e)
	if e == boss_ref and tut:
		tut.finish(false)
	elif e == boss_ref:
		_act_clear()
		log_msg("%s 처치!" % e.display_name, Color(1, 0.84, 0.42))


# ------------------------------------------------------------------ 막 완수 (웹판 actClear)
func _act_clear() -> void:
	if cleared:
		return
	cleared = true
	_aorb_pos = boss_ref.position if is_instance_valid(boss_ref) else player.position   # 막 돌파 축복의 정수가 떨어질 자리
	var last := Game.act + 1 >= Game.acts_total()
	Game.act += 1
	Game.badge += 10
	if last and (Net.online or not player.dead):
		Meta.mark_clear()
	# 축하 장면 (scripts/cheer.gd): 이름을 읽을 때까지 기다렸다가 정산. 그동안은 남은 몬스터에게 맞지 않아요
	player.buff["inv"] = maxf(float(player.buff.get("inv", 0.0)), 3.4)
	var bk := str(act_def.get("boss", ""))
	var bn: String = boss_ref.display_name if is_instance_valid(boss_ref) else str(act_def.n)
	var fx: CanvasLayer = load("res://scripts/cheer.gd").new()
	add_child(fx)
	boss_fell = maxf(boss_fell, 3.4)   # 그동안 증강 창이 겹쳐 열리지 않게
	hud._banner[2] = 0.0   # 떠 있던 알림과 겹치지 않게
	fx.boss(self, bn, "토벌 완료 · " + ("%s 완수!" % DB.episodes[Game.ep].n if last else _act_short() + " 돌파!"), _aorb_pos, Color(str(DB.evo[bk].c)) if DB.evo.has(bk) else Color(1, 0.8, 0.36))
	get_tree().create_timer(2.9).timeout.connect(_settle.bind(last))


# ------------------------------------------------------------------ 축복의 정수 · 축복의 제단 · 보스방 관문
const GATEMSG := ["{b}의 둥지로 이어진 거미줄이 걷혔습니다", "{b}의 옥좌로 향하는 성문이 열렸습니다",
	"{b}이(가) 기다리는 첨탑 정상으로 가는 길이 열렸습니다", "{b}의 왕릉으로 가는 봉인이 풀렸습니다", "{b}의 얼음 성채로 가는 길이 열렸습니다"]

## 중간 보스 처치 (웹판 rewardKill의 boss==='mid'): 관문 열림, 휘장 +4, 축복의 정수, 마법의 돌, 10% 물약
func _mid_down(e: Enemy) -> void:
	Game.badge += 4
	mid_dead = true
	_tp_hint()
	interacts.append({"pos": e.position, "kind": "orb", "used": false, "t0": time})
	log_msg("%s이(가) 축복의 정수를 떨어뜨렸습니다. 다가가서 G를 누르세요." % e.display_name, Color(0.8, 0.7, 1))
	player.stones += 1
	FX.text_at(fx_layer, e.position + Vector2(0, -40), "마법의 돌 +1", Color(0.56, 0.89, 1), 14)
	if randf() < 0.1:
		var k := 0 if randf() < 0.6 else 1
		player.pots[k] += 1
		log_msg("%s을 주웠습니다." % ["체력 물약", "마나 물약"][k], Color(1, 0.6, 0.6))
	_open_gate()
	save_cp("중간보스")


## 보스방 앞 관문 (field 막에서 중간 보스가 있을 때만). 문 = 보스방 가장자리의 문 방향 260px 폭
## 1막 보스방 관문: 문을 두껍게 막은 거미줄 (한 번만 그려요. 관문이 열리면 body 와 함께 사라져요)
func _web_gate(c: Vector2, size: Vector2) -> Node2D:
	var n := Node2D.new()
	n.z_index = -6
	var vert := size.y > size.x
	var L := size.y if vert else size.x
	var m := int(L / 46.0)   # 거미줄을 겹겹이
	for i in m:
		var s := _field_prop(n, "web", c + (Vector2(sin(i * 2.4) * 10.0, (i + 0.5) * L / m - L / 2.0) if vert else Vector2((i + 0.5) * L / m - L / 2.0, sin(i * 2.4) * 8.0 - 14.0)))
		s.centered = true
		s.offset = Vector2.ZERO
		s.scale = (Vector2(1.0, 1.7) if vert else Vector2(1.7, 1.5)) * (1.0 + 0.15 * sin(i * 5.1))
		s.flip_h = i % 2 == 1
		s.flip_v = i % 3 == 1
		s.modulate.a = 0.85
	return n


func _build_gate() -> void:
	if field == null or field.br.is_empty() or not act_def.has("mid"):
		return
	var b: Dictionary = field.br
	if b.doors.is_empty():
		return
	var dd: Dictionary = b.doors[0]
	var dir := Vector2(dd.dx, dd.dy)
	var c := dungeon.fpos(Vector2(b.cx, b.cy)) + dir * (float(b.R) + 30.0)
	var size := Vector2(28, 300) if dd.dx != 0 else Vector2(300, 28)
	var body := StaticBody2D.new()
	body.collision_layer = 1
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = size
	cs.shape = rs
	body.add_child(cs)
	body.position = c
	add_child(body)
	gate = {"pos": c, "size": size, "body": body, "open": false, "cells": []}
	if field.decor == "cave":
		var wg := _web_gate(c, size)
		wg.position = -body.position
		body.add_child(wg)
	# 길찾기에서도 막기
	var r := Rect2(c - size / 2, size).grow(30)
	var c0 := dungeon.cell_of(r.position)
	var c1 := dungeon.cell_of(r.end)
	for y in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			var q := Vector2i(x, y)
			if dungeon.is_floor(q):
				dungeon.astar.set_point_solid(q, true)
				gate.cells.append(q)
	dungeon.bars = [Rect2(c - size / 2, size)]


## 피해 집계에 더하기 (내 피해는 스킬별, 용병은 용병별)
func meter_add(src: Node, d: float) -> void:
	if d <= 0.0:
		return
	var k := "atk"
	var nm := "기본 공격"
	var col := Color(1, 0.84, 0.4)
	if src == null:
		k = "th"; nm = "피해 반사"; col = Color(0.75, 0.72, 0.68)
	elif src is Merc:
		k = "m%d" % src.get_instance_id(); nm = str(DB.heroes[src.h].name) + " (용병)"; col = Color(0.56, 0.89, 1)
	elif src is Player and src != player:
		return
	elif dmg_tag in ["Q", "W", "E", "R"]:
		var i := "QWER".find(dmg_tag)
		k = dmg_tag; nm = dmg_tag + " " + str(player.skill_def(i).get("n", ""))
		col = [Color(0.55, 0.8, 1), Color(0.6, 1, 0.6), Color(1, 0.7, 0.4), Color(1, 0.5, 0.8)][i]
	elif dmg_tag == "pet":
		k = "pet"; nm = "소환수"; col = Color(0.75, 0.6, 1)
	elif dmg_tag == "bleed":
		k = "bleed"; nm = "출혈"; col = Color(1, 0.4, 0.35)
	if not meter.has(k):
		meter[k] = [nm, 0.0, col]
	meter[k][1] += d
	if not k.begins_with("m"):
		mlog.append([time, d])
	_mfight = time


## 피해 집계 정리: 5초 지난 기록 버리기, 10초 쉬면 비우기
func _meter_tick() -> void:
	if not meter_keep and not meter.is_empty() and time - _mfight > 10.0:
		meter.clear()
		mlog.clear()
	while not mlog.is_empty() and time - float(mlog[0][0]) > 5.0:
		mlog.pop_front()


## 피해 집계 계속 켜 두기 켜고 끄기 (설정 파일에 남겨요)
func meter_keep_toggle() -> void:
	meter_keep = not meter_keep
	_mfight = time
	if OS.get_environment("AE_TEST") == "1":   # 시험 실행은 설정 파일을 건드리지 않아요
		return
	var cf := ConfigFile.new()
	cf.load(Meta.LAST)
	cf.set_value("ui", "meter_keep", meter_keep)
	if not OS.has_environment("AE_TEST"):   # 시험 중엔 저장하지 않아요
		cf.save(Meta.LAST)


static func meter_keep_load() -> void:
	if _mk_loaded:
		return
	_mk_loaded = true
	var cf := ConfigFile.new()
	if cf.load(Meta.LAST) == OK:
		meter_keep = bool(cf.get_value("ui", "meter_keep", false))


func meter_reset() -> void:
	meter.clear()
	mlog.clear()


func meter_dps() -> float:
	var s := 0.0
	for x in mlog:
		s += float(x[1])
	return s / 5.0


## 미니맵 보스 표시 자리: 관문이 열렸고 보스가 살아 있을 때만 (없으면 INF)
func boss_mark() -> Vector2:
	if gate.is_empty() or not gate.open or field == null:
		return Vector2.INF
	if boss_ref == null or not is_instance_valid(boss_ref) or boss_ref.dead:
		return Vector2.INF
	return dungeon.fpos(Vector2(field.br.cx, field.br.cy))


## 상점(수상한 상인): 랜덤으로 고른 상점(shop) 방에 후드 쓴 상인과 짐수레 — 처음부터 쓸 수 있어요 (그림: tools/sprite/mk_merchant.js)
## 보스방 앞 야영지(camp)에는 모닥불만 남아요
var _merchant: Sprite2D = null
var _merch_t := 0.0
var _merch_hi := false   # 첫 인사를 했는지
const MERCH_HI := ["거기 자네… 좋은 물건 있는데, 보고 가겠나?", "쉿… 비싼 건 아니야. 자네한테만 특별히.", "이 깊은 데까지 살아서 왔다고? 흐흐, 손님이구먼.", "출처는 묻지 말고… 물건만 보라고."]
const MERCH_BYE := "오늘 장사는 끝이야. 살아서 또 보자고."
func _build_camp_smithy() -> void:
	for rm in field.rooms:
		if not rm.get("shop", false):
			continue
		var c := dungeon.fpos(Vector2(rm.cx, rm.cy) + rm.get("shop_at", Vector2.ZERO))
		for q in [["merchant_cart", c + Field.CART_AT, Vector2(-92, -192), 1, Vector2(66, 20)], ["merchant", c + Field.MERCHANT_AT, Vector2(-50, -103), 9, Vector2(30, 9)]]:
			var sh := Node2D.new()   # 발밑 그림자
			sh.position = q[1]
			sh.z_index = -1
			sh.draw.connect(func() -> void:
				sh.draw_set_transform(Vector2(2, -4), 0, Vector2(1, q[4].y / q[4].x))
				sh.draw_circle(Vector2.ZERO, q[4].x, Color(0, 0, 0, 0.34)))
			ent_layer.add_child(sh)
			var sm := Sprite2D.new()
			sm.texture = DB.tex("res://art/town/%s.png" % q[0])
			sm.hframes = q[3]
			sm.centered = false
			sm.offset = q[2]
			sm.position = q[1]
			sm.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ent_layer.add_child(sm)
			_fade_add(sm)
			_merchant = sm
		_small_light(c + Field.CART_AT + Vector2(20, -140), Color(1, 0.75, 0.45), 0.4)   # 수레에 매단 등불
		town_npc = _merchant.position + Vector2(0, 36)
	for rm in field.rooms:
		if not rm.get("camp", false):
			continue
		# 모닥불: 야영지
		camp_fire = dungeon.fpos(Vector2(rm.cx, rm.cy + 150))
		_camp_fx = Node2D.new()
		_camp_fx.position = camp_fire
		_camp_fx.z_index = -1
		_camp_fx.draw.connect(_draw_camp_fire)
		ent_layer.add_child(_camp_fx)
		_put_obj("fire", camp_fire + Vector2(0, 6), 2.0)
		_small_light(camp_fire + Vector2(0, -10), Color(1, 0.6, 0.3), 0.45)
		return


## 상인: 숨 쉬는 그림 8장 + 가끔 눈 깜빡. 처음 다가가면 말을 걸어요
func _merchant_tick(dt: float) -> void:
	if _merchant == null:
		return
	_merch_t += dt
	var k := int(_merch_t / 0.17)
	_merchant.frame = 8 if k % 27 == 26 else k % 8
	if not _merch_hi and player.position.distance_to(town_npc) < 260.0:
		_merch_hi = true
		_bubbles[_merchant] = [MERCH_BYE if shop_uses >= SHOP_MAX else MERCH_HI[absi(Game.run_seed + Game.act) % MERCH_HI.size()], 5.0]


## 마을 대장간: 가까이 가면 저절로 열려요. 닫고 나서는 한 번 멀어졌다가 다시 와야 또 열려요
## (던전 상점은 이용 횟수가 있어서 저절로 열지 않아요)
const SMITH_IN := 95.0
const SMITH_OUT := 170.0
var _smith_near := false
func _smith_auto() -> void:
	if not in_town or town_npc == Vector2.INF or _leaving or player.dead:
		return
	var d := player.position.distance_to(town_npc)
	if d > SMITH_OUT:
		_smith_near = false
	elif d < SMITH_IN and not _smith_near and hud.free_screen() and not hud.chat_open():
		_smith_near = true
		player.path = PackedVector2Array()
		_smith_open()


## 상점 열기: 던전 상점(상인)은 2번까지 (마을은 제한 없음)
func _smith_open() -> void:
	if not in_town:
		if shop_uses >= SHOP_MAX:
			log_msg("이 상점은 더 이용할 수 없습니다 (%d번 모두 사용)" % SHOP_MAX, Color(0.66, 0.6, 0.53))
			return
		_tp_stop("다른 행동을 해서")
		shop_uses += 1
		autosave()
		log_msg("상점 이용 %d / %d번" % [shop_uses, SHOP_MAX], Color(1, 0.85, 0.45))
	elif player.position.distance_to(town_npc) < SMITH_OUT:
		_smith_near = true   # 단추·S 로 열었어도, 닫자마자 저절로 또 열리지 않게
	hud.shop.open_shop()


## 모닥불 쓰기 (G): 체력·마나 가득 + 스킬 쿨타임 초기화 (용병도 똑같이)
func _use_camp() -> void:
	if camp_left() <= 0:
		log_msg("모닥불이 다 탔습니다 (%d번 모두 사용)" % camp_max(), Color(0.66, 0.6, 0.53))
		return
	camp_uses += 1
	player.hp = player.stats.hp
	player.mp = player.stats.mp
	player.reset_cds()
	for m in mercs:
		if is_instance_valid(m) and not m.dead:
			m.hp = float(m.stats.hp)
			m.mp = float(m.stats.mp)
			m._cd.fill(0.0)
	Sfx.play("altar")
	FX.ring(fx_layer, camp_fire, FIRE_R, Color(1, 0.7, 0.4), 0.6)
	FX.burst(fx_layer, camp_fire, Color(1, 0.7, 0.4), 24, 200)
	log_msg("모닥불: 체력·마나가 가득 차고 스킬 재사용 대기시간이 초기화됐습니다 (남은 횟수 %d)" % camp_left(), Color(1, 0.75, 0.45))
	save_cp("모닥불")


## 지도에 그려지는 곳인지 (한 번 본 곳) — 지도에 상점·모닥불이 보이면 S·B로도 갈 수 있게
func _on_map(pos: Vector2) -> bool:
	var d := dungeon
	if d == null or seen.is_empty():
		return false
	var c := d.cell_of(pos)
	return c.x >= 0 and c.y >= 0 and c.x < d.w and c.y < d.h and seen[c.y * d.w + c.x] == 1


## 던전 규칙: 상점·모닥불 찾기, 포탈 여는 중, 모든 적을 잡으면 모닥불 앞으로
func _dungeon_tick(dt: float) -> void:
	if _tp_t >= 0 and (player == null or player.dead):   # 쓰러지면 끊겨요 (일어난 뒤에 이어지지 않게)
		_tp_stop()
	if in_town or player == null or player.dead:
		return
	_merchant_tick(dt)
	if not found_shop and town_npc != Vector2.INF and (player.position.distance_to(town_npc) < 450 or _on_map(town_npc)):
		found_shop = true
		_tp_hint()
	if not found_camp and camp_fire != Vector2.INF and (player.position.distance_to(camp_fire) < 450 or _on_map(camp_fire)):
		found_camp = true
		_tp_hint()
	_tp_tick(dt)
	if not _all_clear and camp_fire != Vector2.INF and time > 3.0:
		var left := 0
		for e in _enemy_list:
			if not e.dead and not e.dummy and e != boss_ref and e.boss != "act" and not e.minion and not e.def.has("prop"):
				left += 1
		if left == 0:
			_all_clear = true
			found_camp = true
			if player.position.distance_to(camp_fire) > 450:
				camp_offer = true
				hud.banner("모든 적을 물리쳤습니다", "G를 누르고 %d초 동안 가만히 있으면 보스 앞 모닥불로 이동합니다" % int(TP_CAST))
				log_msg("모든 적을 물리쳤습니다. 보스 앞 모닥불로 이동하시겠습니까? (G)", Color(1, 0.85, 0.45))
	if camp_offer and camp_fire != Vector2.INF and player.position.distance_to(camp_fire) < 450:
		camp_offer = false


## 이 자리가 들어 있는 방 번호 (field.rooms), 방 밖(통로)이나 방이 없는 곳이면 -1
func room_of(pos: Vector2) -> int:
	if field == null or dungeon == null:
		return -1
	for i in field.rooms.size():
		var rm: Dictionary = field.rooms[i]
		if not rm.has("cx"):
			continue
		if pos.distance_to(dungeon.fpos(Vector2(rm.cx, rm.cy))) <= float(rm.get("R", 600)):
			return i
	return -1


## 지금 쓸 수 있는 포탈 키 안내 (화면 왼쪽 위 목표 밑에 계속 보여요)
func tp_keys() -> String:
	if in_town or cleared or not mid_dead or boss_shut():
		return ""
	var out: Array = []
	if found_shop and town_npc != Vector2.INF:
		out.append("S 상점으로")
	if found_camp and camp_fire != Vector2.INF:
		out.append("B 보스 앞 모닥불로")
	return "  ·  ".join(out)


## 포탈 키 안내 (중간 보스를 잡고, 그곳을 찾았을 때)
func _tp_hint() -> void:
	if not mid_dead:
		return
	if found_shop:
		log_msg("%s 누르고 %d초 동안 가만히 있으면 상점으로 이동합니다" % ["상점 버튼을" if Game.touch else "S를", int(TP_CAST)], Color(0.6, 0.85, 1))
	if found_camp:
		log_msg("%s 누르고 %d초 동안 가만히 있으면 보스 앞 모닥불로 이동합니다" % ["모닥불 버튼을" if Game.touch else "B를", int(TP_CAST)], Color(0.6, 0.85, 1))


## 보스·중간보스와 싸우는 중이라 방을 나갈 수 없는지: 방이 닫혔거나, 깨어난 보스의 방 안에 서 있을 때
## (멀티에서 쓰러졌다 일어나면 문이 다시 닫히기 전까지 방 가장자리에 서 있을 수 있어요)
func boss_shut() -> bool:
	if not seal.is_empty():
		return true
	for k in _den:
		var d: Dictionary = _den[k]
		if is_instance_valid(d.e) and not d.e.dead and d.e.rest == "":
			var v: Vector2 = player.position - d.c
			if (maxf(absf(v.x), absf(v.y)) if d.sq else v.length()) <= d.R:
				return true
	return false


## 상점·보스 앞 모닥불로 이동 (S·B·휴대폰 버튼, 모든 적을 잡은 뒤의 G): TP_CAST 초 동안 가만히 서서 집중해야 이동해요.
## 움직이거나 공격·스킬을 쓰거나, 기절·보스전이면 끊겨요. 맞는 것만으로는 안 끊겨요. 물약은 써도 돼요
func _open_tp(to: Vector2, nm: String) -> void:
	if _tp_t >= 0 and _tp_name == nm:   # 같은 버튼을 또 눌러도 처음부터 다시 재지 않아요
		return
	if boss_shut():
		log_msg("보스와 싸우는 동안에는 이동할 수 없습니다", Color(1, 0.6, 0.45))
		return
	if not player.can_stand():
		log_msg("가만히 서 있을 때만 이동할 수 있습니다", Color(1, 0.6, 0.45))
		return
	_tp_t = TP_CAST
	_tp_at = player.position
	_tp_to = to
	_tp_name = nm
	player.chan_start()
	FX.burst(fx_layer, player.position, Color(0.6, 0.85, 1), 20, 140)


## 정신집중이 얼마나 찼는지 (0~1). 안 하는 중이면 -1. 머리 위·화면 아래 게이지와 멀티 동료가 봐요
func tp_prog() -> float:
	return -1.0 if _tp_t < 0 else clampf(1.0 - _tp_t / TP_CAST, 0.0, 1.0)


func _tp_stop(why := "") -> void:
	if _tp_t < 0:
		return
	_tp_t = -1.0
	if player == null:
		return
	player.chan = false
	if why != "":
		FX.text_at(fx_layer, player.position + Vector2(0, -92), "취소", Color(1, 0.55, 0.45), 15)
		log_msg("%s 이동이 취소되었습니다" % why, Color(1, 0.6, 0.45))


func _tp_tick(dt: float) -> void:
	if _tp_t < 0:
		return
	if boss_shut():
		_tp_stop("보스와 싸움이 시작되어")
	elif not player.chan:
		_tp_stop(player.chan_why)
	elif player.position.distance_to(_tp_at) > 12.0:
		_tp_stop("밀려나서")
	elif player._cw.is_empty():   # 준비하던 스킬이 나간 뒤부터 재요
		var was := _tp_t
		_tp_t -= dt
		if int(was * 2.0) != int(_tp_t * 2.0):
			FX.ring(fx_layer, player.position, 26.0 + 26.0 * tp_prog(), Color(0.6, 0.85, 1), 0.45)
		if _tp_t <= 0:
			_tp_t = -1.0
			player.chan = false
			_teleport(_tp_to)
			log_msg("%s로 이동했습니다" % ("상점으" if _tp_name == "상점" else _tp_name), Color(0.6, 0.85, 1))


## 순간이동 (용병도 함께)
func _teleport(to: Vector2) -> void:
	player.position = to
	player.velocity = Vector2.ZERO
	player.path = PackedVector2Array()
	player.target = null
	for i in mercs.size():
		var m = mercs[i]
		if is_instance_valid(m) and not m.dead:
			m.position = to + Vector2.from_angle(i * 1.7) * 60.0
	FX.burst(fx_layer, to, Color(0.6, 0.85, 1), 26, 200)
	FX.ring(fx_layer, to, 60, Color(0.6, 0.85, 1), 0.5)


## 야영지 모닥불: 쉬는 범위와 돌 테두리만 여기서 그려요. 장작과 불꽃은 그림 (ObjFX "fire")
func _draw_camp_fire() -> void:
	var c := _camp_fx
	c.draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.5))
	c.draw_circle(Vector2.ZERO, FIRE_R, Color(1, 0.6, 0.25, 0.06 + 0.03 * sin(time * 2.0)))
	c.draw_circle(Vector2.ZERO, 46, Color(0, 0, 0, 0.35))
	c.draw_set_transform(Vector2.ZERO)


## 맵에 놓는 움직이는 물건 그림 (캐릭터와 앞뒤가 맞게 ent_layer 에)
func _put_obj(what: String, p: Vector2, k: float) -> ObjFX:
	var o := ObjFX.make(what, k)
	o.position = p
	ent_layer.add_child(o)
	return o


## 포털·축복의 정수 그림을 지금 상태에 맞춰요 (열림·닫힘·먹음)
var _portal_fx: ObjFX = null
var _orb_fx := {}   # 정수 (interacts 번호) → 그림
func _obj_tick() -> void:
	var on := portal_pos != Vector2.INF
	if on and _portal_fx == null:
		_portal_fx = _put_obj("portal", portal_pos, 1.7)
	if _portal_fx != null:
		_portal_fx.visible = on
		if on:
			_portal_fx.position = portal_pos + Vector2(0, 8)
			_portal_fx.tint(_portal_color())
	for i in interacts.size():
		var it: Dictionary = interacts[i]
		if it.kind != "orb":
			continue
		if it.used:
			if _orb_fx.has(i):
				_orb_fx[i].queue_free()
				_orb_fx.erase(i)
			continue
		if not _orb_fx.has(i):
			_orb_fx[i] = _put_obj("orb", it.pos, 1.4)
		var up := clampf((time - float(it.t0)) / 0.6, 0.0, 1.0)   # 떨어지며 나타나요
		var o: ObjFX = _orb_fx[i]
		o.position = it.pos + Vector2(0, 6)
		o.scale = Vector2.ONE * (0.4 + 0.6 * up)
		o.modulate.a = up


## 상점 이용 중 (멀티): 상점을 쓰는 사람만 무적. 몬스터 어그로는 그대로 두고, 다른 사람은 자유롭게 움직여요
## (솔플은 상점을 여는 동안 게임 전체가 멈춰서 여기까지 오지 않아요)
func _shop_guard() -> void:
	if player and not player.dead and hud.shop.visible:
		player.buff["inv"] = maxf(float(player.buff.get("inv", 0.0)), 0.3)


## 야영지 모닥불 곁: 체력·마나 가득, 무적, 주변 몬스터 어그로 풀기 (용병도 회복)
const FIRE_R := 120.0
func _camp_tick() -> void:
	if in_town and town_fire != Vector2.INF and player != null and not player.dead and player.position.distance_to(town_fire) < FIRE_R:   # 마을 모닥불: 곁에 있으면 체력·마나 가득 (제한 없음)
		player.hp = player.stats.hp
		player.mp = player.stats.mp
		for m in mercs:
			if is_instance_valid(m) and not m.dead:
				m.hp = float(m.stats.hp)
				m.mp = float(m.stats.mp)
	if camp_fire == Vector2.INF or player == null or player.dead:
		return
	_camp_fx.queue_redraw()
	var near := player.position.distance_to(camp_fire) < FIRE_R
	if near:
		player.buff["inv"] = maxf(float(player.buff.get("inv", 0.0)), 0.3)
		for e in enemies():
			if e.boss == "" and not e.dummy and e.position.distance_to(camp_fire) < 900:
				e.aggro = false
				e.calm_t = 2.0
				e.velocity = Vector2.ZERO
		if not _at_fire:
			log_msg("모닥불 곁에서는 무적이고 몬스터가 쫓아오지 않습니다. %s 체력·마나가 가득 차고 재사용 대기시간이 초기화됩니다 (남은 횟수 %d)" % ["모닥불 쉬기를 누르면" if Game.touch else "G를 누르면", camp_left()], Color(1, 0.75, 0.45))
			FX.ring(fx_layer, player.position, 60, Color(1, 0.7, 0.4), 0.5)
	_at_fire = near


func _open_gate() -> void:
	if gate.is_empty() or gate.open:
		return
	gate.open = true
	(gate.body as Node).queue_free()
	for q in gate.cells:
		dungeon.astar.set_point_solid(q, false)
	dungeon.bars.clear()
	var bn := str(DB.enemies[str(act_def.boss)].n)
	var m: String = GATEMSG[act_i % GATEMSG.size()].replace("{b}", bn)
	log_msg(m, Color(1, 0.85, 0.42))
	shake(8)
	# 카메라가 보스방을 3.4초 비춰요 (그동안 게임은 멈춰요)
	var to := dungeon.fpos(Vector2(field.br.cx, field.br.cy)) - player.position
	var lamp: PointLight2D = null
	Net.pause(get_tree(), true)
	if fog != null:   # 아직 안 가 본 보스 방이 새까맣지 않게, 비추는 동안만 안개를 걷어요
		fog.process_mode = Node.PROCESS_MODE_ALWAYS
		var at := player.position + to
		var ft := create_tween()
		ft.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		ft.tween_method(func(r: float): fog.peek = Vector3(at.x, at.y, r), 1.0, float(field.br.R) * 1.35, 0.5).set_trans(Tween.TRANS_SINE)
		lamp = _small_light(at, Color(1.0, 0.94, 0.86), 1.3)
		lamp.texture_scale *= 4.0
	cam.process_mode = Node.PROCESS_MODE_ALWAYS   # 멈춘 동안에도 카메라는 움직여요
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(cam, "offset", to + Vector2(0, -130), 0.7).set_trans(Tween.TRANS_SINE)   # 보스가 글자에 가리지 않게 조금 위를 비춰요
	tw.tween_callback(func(): hud.banner("길이 열렸습니다", m))
	tw.tween_interval(2.0)
	tw.tween_property(cam, "offset", Vector2.ZERO, 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		cam.process_mode = Node.PROCESS_MODE_INHERIT
		if fog != null:
			fog.peek = Vector3.ZERO
			fog.process_mode = Node.PROCESS_MODE_INHERIT
		if lamp:
			lamp.queue_free()
		Net.pause(get_tree(), false))


## 축복의 제단: 막다른 방(field.rooms의 altar)에 놓아요
func _build_altars() -> void:
	if field == null:
		return
	for rm in field.rooms:
		if rm.get("altar", false):
			var p := dungeon.fpos(Vector2(rm.cx, rm.cy))
			interacts.append({"pos": p, "kind": "altar", "used": false, "t0": -99.0})
			_altar_sprite(p, false)


## 제단 그림: 돌 받침 + 위에 떠서 천천히 오르내리는 수정 (축복 = 금빛, 스킬 강화 = 파란색)
func _altar_sprite(p: Vector2, blue: bool) -> void:
	var base := Sprite2D.new()
	base.texture = DB.tex("res://art/town/altar_base.png")
	base.scale = Vector2(0.85, 0.85)
	base.offset = Vector2(0, -81)
	base.position = p + Vector2(0, 60)
	ent_layer.add_child(base)
	var cry := Sprite2D.new()
	cry.texture = DB.tex("res://art/town/altar_cry.png")
	cry.scale = Vector2(0.85, 0.85)
	cry.position = p + Vector2(0, -95)
	cry.z_index = 1
	if blue:
		cry.modulate = Color(0.55, 0.8, 1.3)
	ent_layer.add_child(cry)
	_fade_add(base, 20.0, cry)   # 반쯤 걸쳐도 비치게 옆으로 여유를 줘요
	var tw := cry.create_tween().set_loops()
	tw.tween_property(cry, "position:y", p.y - 105, 1.3).set_trans(Tween.TRANS_SINE)
	tw.tween_property(cry, "position:y", p.y - 95, 1.3).set_trans(Tween.TRANS_SINE)
	interacts[-1]["cry"] = cry
	interacts[-1]["label"] = "스킬 강화 제단" if blue else "축복의 제단"
	var col := Color(0.5, 0.75, 1) if blue else Color(1, 0.82, 0.55)
	_small_light(p + Vector2(0, -90), col, 0.45)
	_small_light(p + Vector2(0, 10), col, 0.25)


## G로 할 수 있는 가장 가까운 것 (90px 안)
func near_interact() -> Dictionary:
	var best: Dictionary = {}
	var bd := 110.0
	for a in interacts:
		if a.used or a.get("spent", false) or a.get("lock", false):   # 다 탄 모닥불·잠긴 모닥불은 못 켜요
			continue
		var d: float = player.position.distance_to(a.pos)
		if d < bd:
			bd = d
			best = a
	for a in loots:   # 바닥에 놓인 아이템 (어비스 원정)
		var d: float = player.position.distance_to(a.pos)
		if d < bd:
			bd = d
			best = a
	return best


## 던전 상점(수상한 상인) 가까이인지: G·이용하기 버튼·S 로 열 수 있어요
const SHOP_R := 160.0
func _near_shop() -> bool:
	return not in_town and town_npc != Vector2.INF and player != null and not player.dead and player.position.distance_to(town_npc) < SHOP_R


func g_hint() -> String:
	var a := near_interact()
	if a.is_empty():   # G 를 눌렀을 때와 같은 순서 (휴대폰 G 버튼도 이 글이 있을 때만 보여요)
		if player != null and camp_fire != Vector2.INF and player.position.distance_to(camp_fire) < FIRE_R:
			if camp_left() <= 0:
				return "모닥불이 다 탔습니다"
			return "모닥불 쉬기 (체력·마나·재사용 대기시간 회복, %d번 남음)" % camp_left()
		if _near_shop() and shop_uses < SHOP_MAX and not hud.shop.visible:
			return ("상점 이용하기 (%d번 남음)" if Game.mode == "" else "아이템 업그레이드 (%d번 남음)") % (SHOP_MAX - shop_uses)
		if player != null and portal_pos != Vector2.INF and player.position.distance_to(portal_pos) < 160:
			return "포털로 들어가기"
		if camp_offer:
			return "보스 앞 모닥불로 이동하시겠습니까?" if _tp_t < 0 else ""
		if Game.aug_pick > 0 and not Game.tut and player != null and not player.dead:   # '나중에'로 닫은 증강 창 다시 열기
			return "스킬 증강 고르기"
		if _near_shop() and shop_uses >= SHOP_MAX:
			return "이 상점은 더 이용할 수 없습니다"
		return ""
	match str(a.kind):
		"orb": return "축복의 정수 흡수"
		"chest": return "보물상자 열기"
		"corpse", "loot": return a.node.hint()
		"salt": return "스킬 강화 제단 활성화"
		"hearth": return "모닥불 피우기"
		"shrine": return "부활의 성소 (쓰러진 동료 되살리기)"
		"zip": return "짚라인 타기"
		"fate": return "한 번 더 눌러 확정" if fate != null and fate.arm else "이 무기를 든다"
	return "축복의 제단 활성화"


func _use_interact(a: Dictionary) -> void:
	if a.kind == "chest":
		_open_chest(a)
		return
	if a.kind == "corpse" or a.kind == "loot":
		a.node.use()
		return
	if a.kind == "salt":
		_use_salt(a)
		return
	if a.kind == "hearth":
		_light_hearth(a)
		return
	if a.kind == "shrine":
		_use_shrine()
		return
	if a.kind == "zip":
		terrain.ride(a)
		return
	if a.kind == "fate":
		if fate != null:
			fate.take(int(a.i))
		return
	if a.kind == "orb" and a.get("act", false):   # 막 돌파 정수: 나만 (다른 사람에게 안 퍼져요)
		_use_act_orb(a)
		return
	_use_altar(a, false)


## 축복의 제단·축복의 정수: 멀티에서는 한 사람이 쓰면 모두 함께 켜지고, 각자 자기 축복을 골라요
func _use_altar(a: Dictionary, remote: bool) -> void:
	if a.used:
		return
	a.used = true
	if not remote:
		Net.wev("alt", [interacts.find(a), str(a.kind)])
	else:
		log_msg("동료가 %s을(를) 활성화했습니다. 축복을 하나 고르세요" % ("축복의 정수" if a.kind == "orb" else "축복의 제단"), Color(1, 0.85, 0.45))
	Sfx.play("bless")
	FX.ring(fx_layer, a.pos, 70, Color(0.8, 0.7, 1), 0.5)
	if a.has("cry"):
		(a.cry as Sprite2D).modulate = Color(0.35, 0.35, 0.4)
	if not player.dead:
		hud.show_boons("중간보스의 축복" if a.kind == "orb" else "축복의 제단", Callable())
	autosave()


func _act_short() -> String:
	return str(act_def.n).split(" · ")[0]


## 정산 창: 완수 보상금, 생존 보상금(체력 50% 이상), 마법의 돌 +1
## (엘리트·칭호 줄은 그 기능이 생기면 추가. 혼자 할 때 보상 배율은 1)
func _settle(last: bool) -> void:
	if player.dead and not Net.online:
		return
	var rows: Array = [["완수 보상금", int(act_def.get("reward", 0))]]
	if player.hp >= player.stats.hp * 0.5:
		rows.append(["생존 보상금 (체력 50% 이상)", 80])
	if act_elites > 0:
		rows.append(["엘리트 처치 %d마리" % act_elites, int(round(act_elites * 25 * elite_norm()))])
	var tot := 0
	for r in rows:
		tot += int(r[1])
	player.gold += tot
	Game.merc_earn(tot)
	player.stones += 1
	var parts := str(act_def.n).split(" · ")
	var sub: String = parts[1] if parts.size() > 1 else ""
	if not last:   # 마지막 막이 아니면: 정산 창 없이 바로 축복 → 다 고르면 마을로 (포털도 열어 둬요)
		log_msg("%s 임무 완수! 보상 %dG · 마법의 돌 +1" % [_act_short(), tot], Color(1, 0.89, 0.64))
		if Game.mode == "":
			log_msg("막 돌파 보상: 아이템 칸이 1칸 늘었습니다! (%d칸)" % Game.inv_cap(), Color(0.95, 0.76, 0.31))
		_drop_act_orb()   # 축복 창 대신 축복의 정수: G로 먹으면 축복을 골라요. 모두 고르면 5초 뒤 마을로
		return
	hud.show_settle(_act_short() + " 임무 완수!", sub, rows, tot, int(floor(Game.badge * Game.badge_mul())), _after_settle.bind(last))   # 새 에피소드가 열린 것은 다음 원정의 에피소드 고르기에서 보여 줘요 (title.gd _new_ep)
	if not last and Game.mode == "":
		log_msg("막 돌파 보상: 아이템 칸이 1칸 늘었습니다! (%d칸)" % Game.inv_cap(), Color(0.95, 0.76, 0.31))


func _after_settle(last: bool) -> void:
	if last:
		var got := Meta.offer_runes()   # 원정 성공 룬 보상 (웹판 offerRunes)
		var fin := func():
			Game.badge += 20
			run_end(true)
		if got.is_empty():
			fin.call()
		else:
			hud.show_runes(got, func():   # 각성이 있으면 이어서 각성 창
				if hud.AwkWin.has():
					hud.AwkWin.open(hud, fin)
				else:
					fin.call())
		return
	hud.show_boons("막을 돌파한 보상", _open_town_portal)


## 막 돌파 축복의 정수: 막 보스가 죽은 자리에 떨어져요. 사람마다 자기 것을 G로 먹어요 (용병은 없음)
var _aorb_pos := Vector2.INF
func _drop_act_orb() -> void:
	var p := _aorb_pos if _aorb_pos != Vector2.INF else player.position
	if not dungeon.walkable(p):
		p = dungeon.near_walkable(p)
	interacts.append({"pos": p, "kind": "orb", "act": true, "used": false, "t0": time})
	hud.banner("축복의 정수", "막 보스가 축복의 정수를 떨어뜨렸습니다 (G)")
	log_msg("막 보스가 축복의 정수를 떨어뜨렸습니다. 다가가서 G를 누르면 축복을 고를 수 있습니다.", Color(0.8, 0.7, 1))
	if Net.online:
		log_msg("모두 축복을 고르면 5초 뒤 다 함께 마을로 이동합니다", Color(0.6, 0.85, 1))


func _use_act_orb(a: Dictionary) -> void:
	a.used = true
	Sfx.play("bless")
	FX.burst(fx_layer, a.pos, Color(0.8, 0.6, 1), 24, 200)
	hud.show_boons("막을 돌파한 보상", _boons_done)
	if Net.online:   # 멀티는 안 멈춰서 고르는 동안 무적
		_chest_pick = true


## 5초 뒤 마을로 (모두 다 골랐을 때)
var _town_soon := false
func _town_in_5() -> void:
	if _town_soon or _leaving:
		return
	_town_soon = true
	hud.banner("마을로 이동", "5초 뒤 마을로 이동합니다")
	log_msg("모두 축복을 골랐습니다. 5초 뒤 마을로 이동합니다.", Color(0.6, 0.85, 1))
	if not Net.online or Net.is_host:
		get_tree().create_timer(5.0, false).timeout.connect(_go_town)


## 막 돌파 축복을 다 고름 → 혼자면 5초 뒤 마을로. 멀티면 방장이 모두 고를 때까지 기다렸다가 5초 뒤 다 함께
func _boons_done() -> void:
	if not Net.online:
		_save_next_town()
		_town_in_5()
		return
	_town_ready[Net.me] = true
	if Net.is_host:
		log_msg("동료들이 축복을 다 고르면 마을로 이동합니다", Color(0.6, 0.85, 1))
		_town_check()
	else:
		Net.wev("tready", [])   # 모두에게: 방장이 바뀌어도 새 방장이 알게
		log_msg("모두 축복을 고르면 마을로 이동합니다", Color(0.6, 0.85, 1))


func _town_check() -> void:
	if not Net.is_host or not _town_ready.has(Net.me) or _leaving:
		return
	for pid in others.keys():
		if not _town_ready.has(pid):
			return
	Net.wev("tgo", [])   # 모두에게 "5초 뒤 이동" 안내
	_town_in_5()


func _go_town() -> void:
	if _leaving or (Net.online and not Net.is_host):
		return
	_town_wait = -1.0
	portal_to = "town"
	_use_portal()


func _open_town_portal() -> void:
	portal_pos = dungeon.fpos(Vector2(field.rooms[-1].cx, field.rooms[-1].cy)) if field else dungeon.center_of(dungeon.rooms[-1].get_center())
	portal_to = "town"
	log_msg("포털이 열렸습니다. 마을로 돌아가 정비하세요.", Color(1, 0.89, 0.64))


## 엘리트 등장 설정: 난이도 (5번째 에피소드는 한 단계 위). kid 는 둥지 새끼용 (난이도 그대로)
func elite_cfg(room: bool) -> Dictionary:
	var i := mini(3, Game.diff + (1 if room and Game.ep == 4 else 0))
	return DB.elite[i]


func elite_norm() -> float:
	var c := elite_cfg(true)
	return minf(1.0, 0.6 / (float(c.n) * float(c.p)))


func on_elite_made() -> void:
	if _seen_elite:
		return
	_seen_elite = true
	if not Game.get_meta("seen_elite", false):
		Game.set_meta("seen_elite", true)
		log_msg.call_deferred("엘리트 몬스터 등장! 접두어마다 특수 능력이 있고, 처치하면 마법의 돌이 자주 나옵니다.", Color(1, 0.85, 0.42))


## 폭발하는 엘리트: 1초 경고 뒤 폭발 (플레이어·용병)
func elite_blast(p: Vector2, r: float, d: float) -> void:
	FX.ring(fx_layer, p, r, Color(1, 0.7, 0.28), 1.0)
	get_tree().create_timer(1.0, false).timeout.connect(func():
		FX.burst(fx_layer, p, Color(1, 0.7, 0.28), 30, 280)
		FX.ring(fx_layer, p, r, Color(1, 0.82, 0.48), 0.4)
		shake(6.0)
		var ts: Array = [player]
		ts.append_array(mercs)
		for t in ts:
			if is_instance_valid(t) and not t.dead and t.position.distance_to(p) < r + 14:
				Player.cold_force = 7.0   # 5막 추위: 엘리트 자폭
				t.take_hit(d, true, null)
				Player.cold_force = 0.0)


func _rew_norm() -> float:
	var b := 6.0 + (1.0 if Game.act >= 2 else 0.0)
	return minf(1.0, b / minf(15.0, b + Game.diff + Game.ep))


func _on_level(lv: int) -> void:
	for m in mercs:   # 용병도 같이 레벨이 올라요: 마나 가득 (플레이어와 같음)
		if is_instance_valid(m) and not m.dead:
			m.calc()
			m.mp = float(m.stats.mp)
	if lv in Game.AUG_LV:
		Game.aug_pick += 1
		if lv == 5 and Meta.up_r("fore5") > 0:   # 휘장 강화 '깨달음'
			Game.aug_pick += 1
		aug_later = 0.0
		log_msg("스킬 증강을 고를 수 있습니다 (주변에 적이 없으면 열립니다 · G)", Color(0.55, 0.85, 1))
	Sfx.play("level_up")
	FX.ring(fx_layer, player.position, 80, Color(0.8, 0.7, 1), 0.6)
	FX.text_at(fx_layer, player.position + Vector2(0, -70), "레벨 업! Lv %d" % lv, Color(0.8, 0.7, 1), 18)
	log_msg("레벨이 올랐습니다! (Lv %d)" % lv, Color(0.8, 0.7, 1))
	for u in range(1, 4):
		if int(DB.unl[u]) == lv:
			log_msg("새 스킬 해금: %s · %s" % ["QWER"[u], player.skill_def(u).n], Color(1, 0.84, 0.42))
			FX.text_at(fx_layer, player.position + Vector2(0, -92), "새 스킬: " + str(player.skill_def(u).n), Color(1, 0.84, 0.42), 16)


## 고를 증강이 남아 있으면, 340 안에 적이 없고 다른 창이 없을 때 저절로 열어요 (나중에를 누르면 20초 쉼)
var aug_later := 0.0
var _aug_t := 0.0
var boss_fell := 0.0         # 보스가 쓰러지는 모습을 다 볼 때까지 증강 창을 미뤄요 (enemy.gd cry_death 가 정해요)


func _net_tick(dt: float) -> void:
	_portal_msg_t -= dt
	if _town_wait > 0:
		_town_wait -= dt
		if _town_wait <= 0:
			_go_town()
	if _revive_t > 0:
		_revive_t -= dt
		if _revive_t <= 0 and player.dead:
			player.dead = false
			player.hp = player.stats.hp * 0.5
			player.sprite.modulate = Color.WHITE
			player.buff["inv"] = 2.0
			FX.ring(fx_layer, player.position, 70, Color(1, 0.95, 0.6), 0.6)
			log_msg("다시 일어났습니다!", Color(0.6, 1, 0.7))


# ------------------------------------------------------------------ 멀티플레이 (scripts/net.gd 가 부르는 것)
## 내 상태: [x, y, 방향, 움직임, 체력, 최대 체력, 쓰러짐, 은신, 레벨, 보호막, 소환수들]
func net_my_state() -> Array:
	var pets: Array = []
	for n in ent_layer.get_children():
		if n is Summon and not n.puppet and not n.dead and (n.lead == null or n.lead == player) and not n.is_queued_for_deletion():
			pets.append(n)
	var p := player
	return [p.position.x, p.position.y, p.face, p.velocity.length() > 5, p.hp, float(p.stats.hp), p.dead, p.buff.has("cloak"), p.lv, p.shield, Summon.pack(pets), p.frz, Buffs.pack(p.buff_list()), Net.now_s(), p.mp, float(p.stats.mp), p.sprite.lift, p.air != null and p.air.zip and p.air.t >= 0.0, tp_prog()]


func net_pstate(peer: int, d: Array) -> void:
	var g: Ghost = others.get(peer)
	if g == null:
		var info: Dictionary = Net.roster.get(peer, {})
		g = Ghost.new()
		g.setup(self, peer, str(info.get("h", "glad")), str(info.get("n", "동료")), str(info.get("b", "")))
		g.position = Vector2(d[0], d[1])
		ent_layer.add_child(g)
		others[peer] = g
	g.apply(d)


## 그 사람이 다른 장면(마을·다른 막)에 있어요 → 그림자를 치워요
func net_peer_away(peer: int) -> void:
	net_peer_left(peer)


func net_peer_left(peer: int) -> void:
	var g: Ghost = others.get(peer)
	if g:
		g.queue_free()
		others.erase(peer)


func net_anim(peer: int, kind: int, v: float) -> void:
	var g: Ghost = others.get(peer)
	if g:
		g.play(kind, v)


## 방장 → 몬스터 [번호, x, y, 체력, 방향, 상태] 반복
## 몬스터 상태 보내기 (방장, 20번/초): 바뀐 몬스터만 + 안 바뀐 몬스터는 돌아가며 조금씩 (놓친 것 바로잡기).
## 한 번에 최대 SNAP_MAX 마리 (웹판 room 은 한 사람 4KB 까지라 작게 보내요)
const SNAP_MAX := 48
const SNAP_SPIN := 6
var _snap_last := {}                  # nid → 마지막으로 보낸 [x, y, hp, face, fl]
var _snap_i := 0
## 몬스터 표시: 1 움직임 · 2 공격 · 4 안 보임(연막) · 8 방에서 기다림 · 16 되살아나기·버티기를 이미 씀 · 32 무리를 이미 부름
## (16·32 는 방장이 바뀌었을 때 새 방장이 또 하지 않게)
func _net_fl(e: Enemy) -> int:
	return (1 if e.sprite.moving else 0) | (2 if e.sprite.attacking else 0) | (4 if not e.visible and not e.asleep else 0) | (8 if e.rest != "" else 0) | (e.sprite.pose_i() << 6) | (16 if e._rev or e._undy else 0) | (32 if e._packed else 0)


func _net_fl_in(e: Enemy, fl: int) -> void:
	e.sprite.moving = fl & 1 != 0
	e.sprite.attacking = fl & 2 != 0
	e.sprite.pose_net(fl >> 6)   # 보스 기술 자세
	if e.rest != "" and fl & 8 == 0:   # 방장 화면에서 싸움이 시작됐어요
		e.rest = ""
	elif e.rest == "" and fl & 8 != 0 and seal.is_empty():   # 제자리로 돌아가 다시 기다려요
		for k in _den:
			if _den[k].e == e:
				e.aggro = false
				e.rest = k
	if fl & 16 != 0:
		e._rev = true
		e._undy = true
	if fl & 32 != 0:
		e._packed = true


func net_enemy_snap() -> PackedFloat32Array:
	var a := PackedFloat32Array([Net.now_s(), Net.dmg_acks.size()])   # 맨 앞: 보낸 시각, 피해 받은 번호들 [번호 위·아래 16비트, 묶음]
	for pid in Net.dmg_acks:
		a.append_array([int(pid) >> 16, int(pid) & 0xFFFF, Net.dmg_acks[pid]])
	var still: Array = []
	var n := 0
	for e in _enemy_list:
		if e.dead or e.nid < 0:
			continue
		var fl := _net_fl(e)
		var cur := [roundf(e.position.x), roundf(e.position.y), snappedf(e.hp, 0.1), snappedf(e.face, 0.05), fl]
		if _snap_last.get(e.nid) == cur:
			still.append(e)
			continue
		if n >= SNAP_MAX:
			continue
		_snap_last[e.nid] = cur
		a.append_array([e.nid, e.position.x, e.position.y, e.hp, e.face, fl])
		n += 1
	for k in mini(SNAP_SPIN, still.size()):   # 가만히 있는 몬스터도 가끔 다시 보내요
		if n >= SNAP_MAX:
			break
		_snap_i = (_snap_i + 1) % still.size()
		var e = still[_snap_i]
		var fl := _net_fl(e)
		a.append_array([e.nid, e.position.x, e.position.y, e.hp, e.face, fl])
		n += 1
	return a


func net_esnap(d: PackedFloat32Array) -> void:
	if d.is_empty():
		return
	var st := d[0]   # 보낸 시각
	Net.clock_in(Net.host_pid, st)
	var i := 2
	for _k in int(d[1]):
		if (int(d[i]) << 16 | int(d[i + 1])) == Net.me:
			Net.dmg_ack(int(d[i + 2]))
		i += 3
	var pend := Net.pending_dmg()   # 방장이 아직 못 받은 내 피해 → 체력에서 빼고 보여 줘요
	while i + 5 < d.size():
		var e: Enemy = eid.get(int(d[i]))
		if e and not e.dead:
			e._net_to = Vector2(d[i + 1], d[i + 2])
			if e._nl == null:
				e._nl = NetLerp.new()
			e._nl.push(st, e._net_to)
			e.hp = d[i + 3] - float(pend.get(e.nid, 0.0))
			e.face = d[i + 4]
			e.sprite.face = e.face
			var fl := int(d[i + 5])
			_net_fl_in(e, fl)
			e.visible = fl & 4 == 0   # 카심 연막: 숨으면 다른 사람 화면에서도 안 보여요
			if e.hp < e.mhp:
				e.aggro = true
		elif e == null and not _net_dead.has(int(d[i])):   # 나에게 없는 몬스터: 3초 넘게 그러면 방장에게 다시 물어봐요
			var u := int(d[i])
			if not _net_unk.has(u):
				_net_unk[u] = time
			elif time - float(_net_unk[u]) > 3.0:
				_net_unk.clear()
				Net._need_sync = true
		i += 6


func net_edmg(nid: int, d: float, _peer: int) -> void:
	var e: Enemy = eid.get(nid)
	if e:
		e.net_hit(d)


func net_estat(nid: int, st: Dictionary, peer: int) -> void:
	var e: Enemy = eid.get(nid)
	if e and not e.dead:
		e.net_status(st, others.get(peer))


var _net_dead := {}   # 죽었다고 들은 몬스터 번호 (늦게 온 위치 소식은 무시)
var _net_unk := {}    # 위치 소식은 오는데 나에게 없는 몬스터 번호 → 처음 안 시각
func net_edie(nid: int) -> void:
	_net_dead[nid] = true
	var e: Enemy = eid.get(nid)
	if e == null or e.dead:
		return
	e.dead = true
	e.cry_death()
	FX.burst(fx_layer, e.position, e.sprite.col.lightened(0.2), 18, 190)
	e.sprite.fall(e.get_parent())
	on_enemy_dead(e)
	e.queue_free()


func net_espawn(nid: int, k: String, pos: Vector2, xp: float, gold: float, el: Array = [], nest := false, up := -1, mn := false) -> void:
	if eid.has(nid) and is_instance_valid(eid[nid]):   # 이미 있어요
		return
	_next_eid = nid   # 방장 번호 그대로 붙여요 (내 번호가 어긋나 있으면 살아 있는 다른 몬스터 자리를 지울 수 있었어요)
	var e := spawn_enemy(k, pos)
	if e == null:
		return
	e.from_nest = nest
	if not el.is_empty():   # 방장 쪽에서 엘리트가 된 몬스터 (둥지 새끼 등)
		e.apply_elite(el)
	eid.erase(e.nid)
	e.nid = nid
	eid[nid] = e
	e.xp = xp
	e.gold = gold
	e.aggro = true
	if up >= 0:   # 무리·부하: 누가 불렀는지 (방장이 바뀌면 이어서 써요)
		e.set_meta("pn", up)
		e._packed = true
		e.minion = mn
		var par: Enemy = eid.get(up)
		if par != null and is_instance_valid(par):
			par._packed = true
			if mn:
				e.leader = par
			if par.has_meta("si"):
				e.set_meta("pk", par.get_meta("si"))


# ------------------------------------------------------------------ 방장 이어받기 · 다시 들어오기 (scripts/net.gd 가 부르는 것)
## 내가 방장이 됐어요: 그림자 몬스터를 모두 내가 움직여요
func net_host_now() -> void:
	var top := maxi(_next_eid, _n_en)
	for e in _enemy_list:
		top = maxi(top, e.nid)
	_next_eid = top + 1000   # 옛 방장이 마지막에 만든 번호와 겹치지 않게
	_snap_last = {}
	if not in_town:
		for e in _enemy_list.duplicate():
			if is_instance_valid(e) and not e.dead:
				e.take_over()
	if _town_soon and not _leaving:
		get_tree().create_timer(3.0, false).timeout.connect(_go_town)
	else:
		_town_check()


## 방장이 아니게 됐어요
func net_not_host() -> void:
	if in_town:
		return
	for e in _enemy_list:
		if is_instance_valid(e) and not e.dead:
			e.to_proxy()


## 방장이 바뀌었어요: 새 방장이 모를 수 있는 내 소식을 다시 알려요
func net_again() -> void:
	if _town_ready.has(Net.me):
		Net.wev("tready", [])


## 방장: 지금 이 장면의 상황 전부
func net_world() -> Dictionary:
	var d := {"key": Net.scene_key(self), "act": act_i, "town": in_town}
	if in_town:
		return d
	var en := PackedFloat32Array()   # 살아 있는 몬스터 [번호, x, y, 체력, 표시] 반복
	var ex: Array = []               # 맵을 만들 때는 없던 몬스터 (둥지·보스가 부른 것, 미믹)
	for e in _enemy_list:
		if e.dead or e.nid < 0:
			continue
		en.append_array([e.nid, e.position.x, e.position.y, e.hp, _net_fl(e)])
		if e.nid >= _n_en:
			ex.append([e.nid, e.key, e.position, e.xp, e.gold, e.elite, e.from_nest, int(e.get_meta("pn", -1)), e.minion])
	var used: Array = []
	for i in mini(_n_built, interacts.size()):
		var a: Dictionary = interacts[i]
		if (a.used or a.get("spent", false)) and str(a.kind) != "hearth":
			used.append(i)
	d.merge({"en": en, "ex": ex, "used": used, "hs": hearths.map(func(h): return [h.used, h.get("spent", false), float(h.get("t", 0.0))]),
		"mid": mid_dead, "clr": cleared, "seal": str(seal.get("kind", "")), "pos": player.position, "up": not player.dead, "tr": _town_ready.keys()})
	return d


## 방장이 알려 준 상황에 내 화면을 맞춰요. fresh = 방금 다시 들어온 사람
func net_sync(d: Dictionary, fresh: bool) -> void:
	if fresh:
		hud.banner("다시 들어왔습니다", "하던 원정을 이어 갑니다")
	if in_town:
		return
	var en: PackedFloat32Array = d.en
	var live := {}
	for i in range(0, en.size(), 5):
		live[int(en[i])] = i
	if bool(d.mid) and not mid_dead and mid_ref != null and is_instance_valid(mid_ref):   # 없는 동안 중간보스가 쓰러졌어요: 정수·돌은 나도 받아요
		var m := mid_ref
		_net_drop(m)
		_mid_down(m)
	for e in _enemy_list.duplicate():
		if e.nid >= 0 and not live.has(e.nid):
			_net_drop(e)
	for q in d.ex:
		net_espawn(int(q[0]), str(q[1]), q[2], float(q[3]), float(q[4]), q[5], bool(q[6]), int(q[7]), bool(q[8]))
	for nid in live:
		var e: Enemy = eid.get(nid)
		if e == null or e.dead:
			continue
		var i: int = live[nid]
		e.position = Vector2(en[i + 1], en[i + 2])
		e._nl = null
		e._net_to = e.position
		e.reset_physics_interpolation()
		e.hp = en[i + 3]
		_net_fl_in(e, int(en[i + 4]))
	_net_unk.clear()
	for i in d.used:
		if int(i) < mini(_n_built, interacts.size()) and not interacts[int(i)].used:
			_mark_used(interacts[int(i)])
	for i in mini(hearths.size(), d.hs.size()):
		hearths[i].used = bool(d.hs[i][0])
		hearths[i]["spent"] = bool(d.hs[i][1])
		hearths[i]["t"] = float(d.hs[i][2])
	for pid in d.tr:
		_town_ready[pid] = true
	var clr: Array = Game.get_meta("net_clr", [false, false, 0])
	if bool(d.clr) and not cleared:   # 막 보스를 잡은 뒤예요
		if fresh and bool(clr[0]) and int(clr[2]) == act_i + 1:   # 보상은 나가기 전에 받았어요
			cleared = true
			Game.act += 1
			_aorb_pos = d.pos
			if bool(clr[1]):
				_town_ready[Net.me] = true
				Net.wev.call_deferred("tready", [])
			else:
				_drop_act_orb()
		else:
			_act_clear()
			_aorb_pos = d.pos
	if fresh:
		if bool(d.up):   # 동료 곁에서 다시 시작
			var to := dungeon.near_walkable(d.pos + Vector2(40, 30))
			player.position = to if to != Vector2.INF else d.pos
			player.path = PackedVector2Array()
			player.reset_physics_interpolation()
		if bool(Game.get_meta("net_dead", false)) and not bool(d.clr):   # 쓰러진 채로 나갔으면 쓰러진 채로
			player.hp = 0.0
			player.dead = true
			player.sprite.modulate = Color(0.5, 0.5, 0.5, 0.7)
			_on_player_died()
	player.buff["inv"] = maxf(float(player.buff.get("inv", 0.0)), 3.0)
	if str(d.seal) != "" and seal.is_empty():
		_seal_close(str(d.seal), false)


## 몬스터를 소리·보상 없이 치워요 (이미 다른 사람 화면에서 죽은 것)
func _net_drop(e: Enemy) -> void:
	e.dead = true
	_net_dead[e.nid] = true
	_enemy_list.erase(e)
	eid.erase(e.nid)
	if player.target == e:
		player.target = null
	e.queue_free()


## 방장이 다른 맵에 있어요 → 따라가요
func net_follow(a: int, town: bool) -> void:
	if _leaving:
		return
	_leaving = true
	Net.load_grace()
	if hud.augs_open():
		hud._aug.visible = false
	get_tree().paused = false
	_carry_now()
	Game.cp = {}
	Game.act = a
	Game.in_town = town
	var tr := get_tree()
	if town:
		Game.show_loading("동료가 있는 마을로 가는 중", -1)
		tr.process_frame.connect(func(): tr.reload_current_scene(), CONNECT_ONE_SHOT)
	else:
		Game.go_when_ready(a, str(DB.acts[a].n), func(): tr.reload_current_scene())


## 다시 들어올 때 쓸 내 원정 상태 (Net.rj_save)
func net_run() -> Dictionary:
	var r := Meta.pack_run()
	r["carry"] = {"lv": player.lv, "xp": player.xp, "gold": player.gold, "pots": player.pots.duplicate(), "stones": player.stones}
	r["cp"] = {} if in_town or cleared or field == null else make_cp()
	return r


func net_hurt(raw: float, magic: bool, src_nid: int) -> void:
	if player.dead:
		return
	# 근접 공격: 방장 화면의 내 그림자는 조금 늦은 자리라, 내 화면에서 그 몬스터에게서 이미 멀리 벗어났으면 피한 걸로
	var e: Enemy = eid.get(src_nid)
	if e and not magic and is_instance_valid(e) and player.position.distance_to(e.position) > e.rng + e.radius + 22.0 + 110.0:
		FX.text_at(fx_layer, player.position + Vector2(0, -62), "회피", Color(0.8, 0.85, 0.9), 13)
		return
	player.take_hit(raw, magic, eid.get(src_nid))


## 방장 컴퓨터의 몬스터가 내 소환수 그림자를 때렸어요 → 진짜 소환수가 맞아요. list: [[번호, 마법, 몬스터 번호, 피해]...]
func net_pet_hurt(list: Array) -> void:
	for h in list:
		for s in ent_layer.get_children():
			if s is Summon and s.no == int(h[0]) and not s.puppet and not s.dead:
				s.take_hit(float(h[3]), bool(h[1]), eid.get(int(h[2])))
				break


func net_help(kind: String, v: float, peer: int) -> void:
	if player.dead:
		return
	var who: String = str(Net.roster.get(peer, {}).get("n", "동료"))
	if kind == "heal":
		player.hp = minf(player.stats.hp, player.hp + v)
		FX.text_at(fx_layer, player.position + Vector2(0, -62), "+%d" % int(v), Color(0.5, 1, 0.6), 14)
	elif kind == "mana":   # 성직자 은하의 마력: 파티 전체 마나
		player.mp = minf(player.stats.mp, player.mp + v)
		FX.text_at(fx_layer, player.position + Vector2(0, -78), "마나 +%d (%s)" % [maxi(1, roundi(v)), who], Color(0.5, 0.75, 1), 13)
	elif kind == "pgshare":   # 응징의 방패 Lv : 2: 동료가 받을 피해를 나눠 받아요
		if player.buff.has("guard"):
			player.share_hit(clampf(v, 0.0, 9999.0))
	elif kind.begins_with("b:"):   # 다른 사람이 나에게 준 버프 "b:이름:세기"
		var q := kind.split(":")
		var k := str(q[1])
		if not k in ["inv", "vigor", "m_p8", "m_p9", "pguard"]:
			return
		if k == "pguard":
			player.pg_by = peer
		if not player.buff.has(k):   # 이어지는 동안은 글씨를 다시 안 띄워요
			FX.text_at(fx_layer, player.position + Vector2(0, -78), "%s (%s)" % [Buffs.DEF[k][0], who], Color(1, 0.88, 0.5), 13)
		player.buff[k] = maxf(float(player.buff.get(k, 0.0)), clampf(v, 0.0, 20.0))
		if k == "vigor":
			player.vigor_in = clampf(float(q[2]) if q.size() > 2 else 0.0, 0.0, 1.5)
	else:
		player.shield += v
		FX.text_at(fx_layer, player.position + Vector2(0, -62), "보호막 %d (%s)" % [int(v), who], Color(0.7, 0.85, 1), 13)


func net_portal() -> void:
	if portal_to == "":
		portal_to = "act" if in_town else "town"
	_use_portal(true)


func _aug_check(dt: float) -> void:
	aug_later -= dt
	_aug_t -= dt
	boss_fell -= dt
	if boss_fell > 0.0 or _leaving or Game.aug_pick <= 0 or aug_later > 0 or _aug_t > 0 or player.dead or not hud.free_screen():   # 포털로 떠나는 중에는 증강 창을 안 띄워요
		return
	_aug_t = 0.4
	for e in _enemy_list:
		if not e.dead and e.position.distance_to(player.position) < 340:
			return
	hud.show_augs()


func _on_player_died() -> void:
	Sfx.play("player_down")
	if Net.online:   # 멀티: 저절로 일어나지 않아요. 동료가 부활의 성소를 쓰면 되살아나요 (모두 쓰러지면 끝)
		_all_dead_t = 0.0
		log_msg("쓰러졌습니다 — 동료가 부활의 성소에서 되살려 줄 때까지 기다리세요", Color(1, 0.5, 0.45))
		return
	run_end(false)


## 핵심 룬 시체 폭발: 보스가 아닌 적을 처치하면 그 자리가 폭발 (재사용 = 값 초)
var _burst_t := -99.0
func _core_burst(e: Enemy) -> void:
	var bv := Meta.core_v("c_burst")
	var now := Time.get_ticks_msec() / 1000.0
	if bv <= 0.0 or e.boss != "" or now < _burst_t or player.dead:
		return
	_burst_t = now + bv
	var c := e.position
	var dmg := (2.0 + 0.5 * (float(player.stats.ad) + float(player.stats.ap))) * 2.0
	for o in player.skills._in(c, 100):
		o.take_hit(dmg, true, player, false)
	FX.ring(fx_layer, c, 100, Color(0.9, 0.85, 1), 0.35)
	FX.burst(fx_layer, c, Color(0.8, 0.7, 1), 12)


## 원정 끝: 휘장 정산 후 결과 창 (웹판 runEnd)
func run_end(win: bool, gave_up := false) -> void:
	var r := Meta.settle(win)
	if Net.online:
		Net.rj_clear()   # 원정이 끝났으니 다시 들어갈 곳이 없어요
	var hn: String = DB.heroes[Game.hero].name if Game.mode == "" else Meta.team_name()
	var sub := ""
	if win:
		sub = "%s의 원정대가 %s의 모든 막을 돌파했습니다." % [hn, DB.episodes[Game.ep].n]
	elif gave_up:
		sub = "%s에서 원정을 포기했습니다." % ("마을" if in_town else str(act_def.n))
	else:
		sub = "%s에서 쓰러졌습니다." % ("마을" if in_town else str(act_def.n))
	hud.show_result(win, sub, int(r.got), int(r.total))


## 보스방·중간보스 방 봉인 ------------------------------------------------
## 방 안쪽 85%까지 들어오면 닫히고, 그 보스가 죽으면 열려요.
## 닫힐 때 모두 방 안으로 옮겨요: 내 용병·소환수, 멀티면 다른 사람도 (Net.wev "seal").
## 닫힌 동안 플레이어가 방 밖(반지름 R)으로 나가면 방 안으로 되돌려요. 점멸·순간이동은 in_seal 로 도착점을 미리 막아요.
## 순간이동(점멸·이동기)으로 내려앉을 수 있는 자리: 바닥 + 봉인된 방 안 + 닫힌 보스방 안이 아님
func can_land(p: Vector2) -> bool:
	return dungeon.walkable(p) and in_seal(p) and not in_locked_boss(p)


## 관문이 아직 닫혀 있는데 보스방 안쪽인 자리
func in_locked_boss(p: Vector2) -> bool:
	if gate.is_empty() or gate.open or field == null or field.br.is_empty():
		return false
	var b: Dictionary = field.br
	var v: Vector2 = p - dungeon.fpos(Vector2(b.cx, b.cy))
	var lim: float = float(b.R) + 20.0
	return maxf(absf(v.x), absf(v.y)) <= lim if b.sq else v.length() <= lim


func in_seal(p: Vector2) -> bool:
	if seal.is_empty():
		return true
	var v: Vector2 = p - seal.c
	var lim: float = seal.R * 0.97
	return maxf(absf(v.x), absf(v.y)) <= lim if seal.sq else v.length() <= lim


## 봉인할 방들: [종류, 방, 보스]
func _seal_rooms() -> Array:
	var r: Array = []
	if not field.br.is_empty():
		r.append(["boss", field.br, boss_ref])
	if not mid_room.is_empty():
		r.append(["mid", mid_room, mid_ref])
	return r


func _seal_tick() -> void:
	if field == null or player == null:
		return
	if not seal.is_empty():
		var sb = seal.get("who")
		var alive: bool = sb != null and is_instance_valid(sb) and not sb.dead
		if not alive or player.dead:
			_unseal()
			return
		if not in_seal(player.position):
			var v: Vector2 = player.position - seal.c
			var lim: float = seal.R * 0.95
			var q: Vector2 = seal.c + (Vector2(clampf(v.x, -lim, lim), clampf(v.y, -lim, lim)) if seal.sq else v.limit_length(lim))
			while not dungeon.walkable(q) and q.distance_to(seal.c) > 20:
				q = q.move_toward(seal.c, 16)
			player.position = q
			player.reset_physics_interpolation()
			player._dash = {}
			player.path = PackedVector2Array()
		return
	if player.dead:
		return
	if in_locked_boss(player.position):
		_kick_from_boss()
		return
	for q in _seal_rooms():
		var who = q[2]
		if who == null or not is_instance_valid(who) or who.dead:
			continue
		if q[0] == "boss" and not gate.is_empty() and not gate.open:   # 관문이 닫혀 있으면 보스전 시작 안 해요
			continue
		var b: Dictionary = q[1]
		var c := dungeon.fpos(Vector2(b.cx, b.cy))
		seal = {"c": c, "R": float(b.R), "sq": bool(b.sq)}
		if in_seal(player.position) and player.position.distance_to(c) <= float(b.R) * DEN_IN:
			_seal_close(str(q[0]), true)
			return
		seal = {}


## 보스는 자기 방에서만 싸워요 ------------------------------------------
## 방에 제대로 들어가기 전(가운데에서 반지름 85% 밖)에는 보스가 어그로도 안 끌리고 맞지도 않아요 (Enemy.rest)
## 들어가면 방이 닫히면서 싸움 시작. 멀티에서 방 안에 산 사람이 1.5초 동안 없으면 보스는 제자리로 돌아가 다시 기다려요
const DEN_IN := 0.85
var _den := {}   # "mid"·"boss" → {e 보스, c 방 가운데, R, sq, at 보스 자리, out 방이 빈 시간, said 안내했는지}
func _build_dens() -> void:
	for q in _seal_rooms():
		var e = q[2]
		if e == null or not is_instance_valid(e) or e.boss == "":
			continue
		var b: Dictionary = q[1]
		_den[q[0]] = {"e": e, "c": dungeon.fpos(Vector2(b.cx, b.cy)), "R": float(b.R), "sq": bool(b.sq), "at": e.position, "out": 0.0, "said": false}
		e.aggro = false
		e.rest = q[0]


func _den_wake(k: String) -> void:
	if _den.has(k) and is_instance_valid(_den[k].e):
		_den[k].e.rest = ""
		if _den[k].e.sprite._pose.has("kneel"):   # 무릎 꿇고 있던 왕이 일어나는 동안 (자세는 enemy_sprite._calm)
			if _den[k].e._bai == null:
				_den[k].e._bai = BossAI.new(_den[k].e)
			_den[k].e._bai.busy = 0.9
			_den[k].e.sprite._calm = 0.9
		_den[k].out = 0.0


func _den_tick(dt: float) -> void:
	if _den.is_empty() or player == null:
		return
	var ps: Array[Vector2] = []
	if not player.dead:
		ps.append(player.position)
	for o in others.values():
		if is_instance_valid(o) and o.visible and not o.dead:
			ps.append(o.position)
	for k in _den:
		var d: Dictionary = _den[k]
		var e = d.e
		if not is_instance_valid(e) or e.dead:
			continue
		var near := INF       # 가운데에서 가장 가까운 사람
		var inside := false   # 방 안에 산 사람이 있는지
		for p in ps:
			var v: Vector2 = p - d.c
			near = minf(near, v.length())
			if (maxf(absf(v.x), absf(v.y)) if d.sq else v.length()) <= d.R:
				inside = true
		var shut: bool = k == "boss" and not gate.is_empty() and not gate.open   # 관문이 아직 닫힌 보스방
		if e.rest != "":
			if near <= d.R * DEN_IN and not shut:
				_den_wake(k)
			elif not d.said and not shut and not player.dead and player.position.distance_to(d.c) < d.R + 160.0:
				d.said = true
				log_msg("방 안으로 들어가면 %s 싸움이 시작됩니다. 밖에서는 공격이 통하지 않습니다." % ("중간보스와" if k == "mid" else "보스와"), Color(1, 0.8, 0.5))
		elif not e.proxy:
			d.out = 0.0 if inside else d.out + dt
			if d.out > 1.5 and e.go_rest(k, d.at):
				d.out = 0.0


## 관문이 닫힌 보스방 안에 들어가 버렸으면 (벽 틈·순간이동 등) 관문 바깥으로 내보내요
func _kick_from_boss() -> void:
	var q: Vector2 = gate.pos + (gate.pos - dungeon.fpos(Vector2(field.br.cx, field.br.cy))).normalized() * 60.0
	if not dungeon.walkable(q):
		q = dungeon.center_of(dungeon.nearest_floor(dungeon.cell_of(q)))
	player.position = q
	player.reset_physics_interpolation()
	player._dash = {}
	player.path = PackedVector2Array()
	player.target = null
	log_msg("보스방 관문이 아직 닫혀 있습니다. 중간보스를 먼저 쓰러뜨려야 합니다.", Color(1, 0.6, 0.45))


## 봉인 닫기. mine = 내가 들어가서 닫힘 (다른 사람에게 알려요). 아니면 다른 사람이 들어가서 나를 데려가요
func _seal_close(kind: String, mine: bool) -> void:
	var q: Array = []
	for x in _seal_rooms():
		if x[0] == kind:
			q = x
	if q.is_empty() or q[2] == null or not is_instance_valid(q[2]) or q[2].dead:
		return
	var b: Dictionary = q[1]
	var c := dungeon.fpos(Vector2(b.cx, b.cy))
	_unseal()
	_den_wake(kind)
	seal = {"c": c, "R": float(b.R), "sq": bool(b.sq), "who": q[2], "kind": kind}
	Sfx.play("boss_%s_intro" % q[2].key)   # 보스방 문이 닫히는 순간
	if mine:
		Net.wev("seal", [kind])
	elif not player.dead:   # 다른 사람이 들어감 → 나도 방 안으로
		player.position = _seal_spot(c, b, 0)
		player.reset_physics_interpolation()
		player._dash = {}
		player.path = PackedVector2Array()
	# 전체 이동: 내 용병·소환수도 방 안으로
	var k := 1
	for m in mercs:
		if is_instance_valid(m) and not m.dead and not in_seal(m.position):
			m.position = _seal_spot(c, b, k)
			m.reset_physics_interpolation()
			m._path = PackedVector2Array()
			k += 1
	for s in ent_layer.get_children():
		if s is Summon and not s.puppet and not s.still and not in_seal(s.position):
			s.position = _seal_spot(c, b, k)
			s._path = PackedVector2Array()
			k += 1
	# 문 자리에 붉은 결계
	var fx := Node2D.new()
	ent_layer.add_child(fx)
	for dd in b.doors:
		var dir := Vector2(dd.dx, dd.dy)
		var bar := ColorRect.new()
		var sz := Vector2(22, 300) if dir.x != 0 else Vector2(300, 22)
		bar.size = sz
		bar.position = c + dir * float(b.R) - sz / 2
		bar.color = Color(1, 0.25, 0.2, 0.55)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fx.add_child(bar)
		var tw := bar.create_tween().set_loops()
		tw.tween_property(bar, "modulate:a", 0.35, 0.6)
		tw.tween_property(bar, "modulate:a", 1.0, 0.6)
	seal.fx = fx
	FX.ring(fx_layer, player.position, 90, Color(1, 0.3, 0.25), 0.6)
	if kind == "mid":
		log_msg("중간보스 방이 닫혔습니다! 중간보스를 쓰러뜨려야 나갈 수 있습니다.", Color(1, 0.55, 0.45))
	else:
		log_msg("보스방이 닫혔습니다! 보스를 쓰러뜨려야 나갈 수 있습니다.", Color(1, 0.55, 0.45))


## 방 안쪽 자리 (입구 쪽에서 조금 안으로, 번호마다 옆으로 벌려요)
func _seal_spot(c: Vector2, b: Dictionary, i: int) -> Vector2:
	var din := Vector2.DOWN
	if b.doors.size() > 0:
		din = Vector2(b.doors[0].dx, b.doors[0].dy)
	var side := din.orthogonal() * float((i + 1) / 2 * (1 if i % 2 == 1 else -1)) * 46.0
	var p := c + din * float(b.R) * 0.55 + side
	while not dungeon.walkable(p) and p.distance_to(c) > 20:
		p = p.move_toward(c, 16)
	return p


func _unseal() -> void:
	if seal.has("fx") and is_instance_valid(seal.fx):
		seal.fx.queue_free()
	seal = {}


func log_msg(s: String, c: Color = Color.WHITE) -> void:
	if hud:
		hud.log_msg(s, c)


func shake(v: float) -> void:
	_shake = maxf(_shake, v)


## 진화 보스 화면 효과: 모래 장막(빛이 좁아짐) · 일식(어두워짐 + 남은 시간) · 섬광
func _evo_screen(dt: float) -> void:
	if veil_t <= 0 and ecl_t <= 0 and flash_t <= 0 and _evo_ui == null:
		return
	veil_t = maxf(0.0, veil_t - dt)
	ecl_t = maxf(0.0, ecl_t - dt)
	flash_t = maxf(0.0, flash_t - dt)
	if _evo_ui == null:
		_evo_ui = CanvasLayer.new()
		_evo_ui.layer = 5
		add_child(_evo_ui)
		_evo_flash = ColorRect.new()
		_evo_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_evo_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
		_evo_ui.add_child(_evo_flash)
		_evo_lbl = Label.new()
		_evo_lbl.add_theme_font_override("font", hud.font)
		_evo_lbl.add_theme_font_size_override("font_size", 22)
		_evo_lbl.add_theme_color_override("font_color", Color(1, 0.89, 0.48))
		_evo_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		_evo_lbl.add_theme_constant_override("outline_size", 6)
		_evo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_evo_lbl.position = Vector2(0, 120)
		_evo_lbl.size = Vector2(1280, 40)
		_evo_ui.add_child(_evo_lbl)
	if flash_t > 0:
		_evo_flash.color = Color(1, 0.96, 0.82, minf(1.0, flash_t * 1.6))
	elif ecl_t > 0:
		_evo_flash.color = Color(0.016, 0.008, 0.04, minf(0.82, (4.0 - ecl_t) * 0.4 + 0.2))
	else:
		_evo_flash.color = Color(0, 0, 0, 0)
	_evo_lbl.text = ("일식 — 석관 뒤에 숨으세요! %d" % ceili(ecl_t)) if ecl_t > 0 else ""
	if _plight:   # 모래 장막: 내 빛이 좁아지고 바깥이 어두워져요
		_plight.texture_scale = lerpf(_plight.texture_scale, 1.5 if veil_t > 0 else 3.6, minf(1.0, dt * 3.0))
	if _cm:
		_cm.color = _cm.color.lerp(_cm0 * (0.45 if veil_t > 0 else 1.0), minf(1.0, dt * 3.0))
	if veil_t <= 0 and ecl_t <= 0 and flash_t <= 0 and _plight and absf(_plight.texture_scale - 3.6) < 0.01:
		_evo_ui.queue_free()
		_evo_ui = null


var _cam_at := Vector2.INF
var _cam_snap := 0   # 앞으로 몇 프레임 동안 카메라를 바로 붙일지
func _process(dt: float) -> void:
	if player.position.distance_to(_cam_at) > 500.0:   # 순간이동·이어하기: 카메라가 새까만 곳을 가로질러 날아오지 않게 바로 옮겨요
		_cam_snap = 6
	_cam_at = player.position
	if _cam_snap > 0:
		_cam_snap -= 1
		cam.reset_smoothing()
	_evo_screen(dt)
	_sleep_tick(dt)
	if chest_fx != null and is_instance_valid(chest_fx) and not player.dead:   # 상자 열기 연출을 보는 동안 무적
		player.buff["inv"] = maxf(float(player.buff.get("inv", 0.0)), 0.5)
	if not player.dead:
		time += dt
		if not hud._end.visible:
			Game.run_time += dt
	_aug_check(dt)
	_shrine_tick(dt)
	_cp_tick()
	_chest_pick_tick()
	_net_tick(dt)
	_camp_tick()
	_obj_tick()
	_shop_guard()
	_dungeon_tick(dt)
	_meter_tick()
	_haz_tick(dt)
	_cold_tick(dt)
	_jail_pin(dt)
	_seal_tick()
	_den_tick(dt)
	if _shake > 0:
		_shake = maxf(0.0, _shake - dt * 30)
		cam.offset = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
	else:
		cam.offset = Vector2.ZERO
	# 왼쪽 버튼을 누르고 있으면 계속 그쪽으로 이동
	_keys_msg_t -= dt
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not hud.blocking() and not hud.touch_ui.owns(_ptr) and not keys_only() and not _no_hold:
		_hold -= dt
		if _hold <= 0:
			_hold = 0.15
			_click(_ptr_world(), false)
	_seen_t -= dt
	if _seen_t <= 0:
		_seen_t = 0.2
		_reveal()
		_fade_tick()
	# 짐수레에 막혀 90까지 못 다가가도, 걸음을 멈춘 자리가 상점 거리 안이면 열어요
	if _want_smith and town_npc != Vector2.INF and player.position.distance_to(town_npc) < (SHOP_R if player.path.is_empty() else 90.0):
		_want_smith = false
		_smith_near = true
		player.path = PackedVector2Array()
		_smith_open()
	_smith_auto()
	_rd += dt
	if not WEB or _rd >= 0.03:   # 웹판은 초당 30번이면 충분해요 (이름표·바닥 빛)
		_rd = 0.0
		queue_redraw()
		_labels.queue_redraw()
	if in_town:
		_decor.queue_redraw()


func _reveal() -> void:
	_reveal_at(player.position)
	for g in others.values():   # 멀티: 파티원이 본 곳도 함께 지도에 밝혀요
		if is_instance_valid(g) and g.visible:
			_reveal_at(g.position)


## 화면에 보이는 만큼 지도에 밝혀요 (가로 ±12칸, 세로 ±9칸)
func _reveal_at(pos: Vector2) -> void:
	var c := dungeon.cell_of(pos)
	for oy in range(-9, 10):
		for ox in range(-12, 13):
			if fog != null and ox * ox + oy * oy > 110:   # 안개가 있는 막: 눈에 보인 만큼만 (반지름 10.5칸)
				continue
			var q := c + Vector2i(ox, oy)
			if q.x >= 0 and q.y >= 0 and q.x < dungeon.w and q.y < dungeon.h:
				var i := q.y * dungeon.w + q.x
				if seen[i] == 0:
					seen[i] = 1
					if mm_img:
						if dungeon.grid[i] == 1:
							mm_img.set_pixel(q.x, q.y, MM_SEEN)
						for by in [q.y - 1, q.y]:   # 이 칸이 끼는 네 묶음: 넷 다 봤으면 벽 선을 그어요
							for bx in [q.x - 1, q.x]:
								_mm_line(bx, by)
						mm_dirty = true


## 미니맵 (디아블로 2 처럼): 가 본 곳의 벽을 밝은 선으로, 바닥은 어둡게 깔아요. 안 가 본 곳은 비워 둬요
const MM_SEEN := Color(0.30, 0.265, 0.225, 1)
const MM_WALL := Color(0.96, 0.82, 0.52, 1)
var mm_img: Image = null
var mm_lines := PackedVector2Array()   # 벽 선 (칸 단위, 두 점씩). 새로 본 곳이 생기면 뒤에 붙어요
var mm_dirty := false


func mm_build() -> void:
	var d := dungeon
	mm_img = Image.create(d.w, d.h, false, Image.FORMAT_RGBA8)
	mm_lines = PackedVector2Array()
	for y in d.h:
		for x in d.w:
			var i := y * d.w + x
			if d.grid[i] == 1 and seen[i] == 1:
				mm_img.set_pixel(x, y, MM_SEEN)
	for y in d.h - 1:
		for x in d.w - 1:
			_mm_line(x, y)
	mm_dirty = true


## 이웃한 네 칸 (x,y)~(x+1,y+1) 사이를 지나는 벽 선. 네 칸 가운데를 잇는 방식이라 계단 모양이 비스듬한 선으로 펴져요
func _mm_line(x: int, y: int) -> void:
	var d := dungeon
	if x < 0 or y < 0 or x + 1 >= d.w or y + 1 >= d.h:
		return
	var i := y * d.w + x
	if seen[i] == 0 or seen[i + 1] == 0 or seen[i + d.w] == 0 or seen[i + d.w + 1] == 0:
		return
	var a := d.grid[i] == 1
	var b := d.grid[i + 1] == 1
	var c := d.grid[i + d.w] == 1
	var e := d.grid[i + d.w + 1] == 1
	if a == b and b == c and c == e:
		return
	var up := Vector2(x + 1.0, y + 0.5)
	var dn := Vector2(x + 1.0, y + 1.5)
	var lf := Vector2(x + 0.5, y + 1.0)
	var rt := Vector2(x + 1.5, y + 1.0)
	if a != b and c != e and a != c:   # 바닥이 대각선으로만 맞닿음: 선 두 개
		mm_lines.append_array([lf, dn, up, rt] if a else [lf, up, dn, rt])
		return
	var p: Array = []
	if a != b: p.append(up)
	if c != e: p.append(dn)
	if a != c: p.append(lf)
	if b != e: p.append(rt)
	if p.size() == 2:
		mm_lines.append_array(p)


func _portal_color() -> Color:
	if to_fate():
		return Color(0.55, 0.8, 1.0)
	if portal_to == "act":
		return Color.html(str(DB.acts[Game.act].get("portal", "#ff9a4a")))
	if portal_to == "town":
		return Color(1, 0.89, 0.64)
	return Color.html(str(act_def.get("portal", "#ff9a4a")))


func _draw() -> void:
	# 축복의 정수: 그림자와 바닥 빛만 (구슬은 _obj_tick 의 그림)
	for it in interacts:
		if it.kind != "orb" or it.used:
			continue
		draw_set_transform(it.pos + Vector2(0, 6), 0, Vector2(1, 0.45))
		draw_circle(Vector2.ZERO, 34, Color(0.6, 0.35, 1.0, 0.10 + 0.04 * sin(time * 2.6)))
		draw_circle(Vector2.ZERO, 18, Color(0, 0, 0, 0.3))
		draw_set_transform(Vector2.ZERO)
	# 보스방 관문: 창살 (1막은 _web_gate 의 거미줄)
	if not gate.is_empty() and not gate.open and field.decor != "cave":
		var r := Rect2(gate.pos - gate.size / 2, gate.size)
		var vert: bool = gate.size.y > gate.size.x
		var c0: Color = {"hell": Color(0.46, 0.36, 0.33), "desert": Color(0.6, 0.42, 0.31), "ice": Color(0.44, 0.56, 0.72)}.get(field.decor, Color(0.42, 0.4, 0.43))
		var ink := Color(0.05, 0.04, 0.06)
		var x0 := roundf(gate.pos.x) if vert else r.position.x
		var y0 := r.position.y if vert else roundf(r.get_center().y) + 8.0
		var n := maxi(3, roundi((r.size.y if vert else r.size.x) / (27.0 if vert else 20.0)))
		if vert:
			draw_rect(Rect2(x0 - 16, y0, 32, r.size.y + 6), Color(0, 0, 0, 0.35))
		else:
			draw_rect(Rect2(x0, y0 - 8, r.size.x, 18), Color(0, 0, 0, 0.35))
			for q in [18.0, 44.0]:      # 가로대
				draw_rect(Rect2(x0, y0 - q - 5, r.size.x, 10), ink)
				draw_rect(Rect2(x0, y0 - q - 3, r.size.x, 6), c0 * 0.8)
				draw_rect(Rect2(x0, y0 - q - 3, r.size.x, 2), c0 * 1.35)
		for k in n + 1:                 # 끝이 뾰족한 쇠말뚝
			var b := Vector2(x0, y0 + r.size.y * k / n) if vert else Vector2(x0 + r.size.x * k / n, y0)
			if vert:      # 옆문: 두 줄로 엇갈려 세워요
				b.x += 9.0 if k % 2 == 0 else -9.0
			b = (b / 2.0).round() * 2.0
			draw_colored_polygon(PackedVector2Array([b + Vector2(-6, 2), b + Vector2(-6, -56), b + Vector2(0, -70), b + Vector2(6, -56), b + Vector2(6, 2)]), ink)
			draw_colored_polygon(PackedVector2Array([b + Vector2(-4, 0), b + Vector2(-4, -55), b + Vector2(0, -65), b + Vector2(4, -55), b + Vector2(4, 0)]), c0)
			draw_rect(Rect2(b + Vector2(-4, -55), Vector2(2, 55)), c0 * 1.5)
			draw_rect(Rect2(b + Vector2(2, -55), Vector2(2, 55)), c0 * 0.6)
			draw_rect(Rect2(b + Vector2(-6, -50), Vector2(12, 4)), ink)
	if portal_pos != Vector2.INF:   # 포털 발밑 빛 (문은 _obj_tick 의 그림)
		var col := _portal_color()
		draw_set_transform(portal_pos + Vector2(0, 8), 0, Vector2(1, 0.42))
		draw_circle(Vector2.ZERO, 62, Color(col, 0.10 + 0.03 * sin(time * 3.0)))
		draw_circle(Vector2.ZERO, 42, Color(col, 0.16))
		draw_set_transform(Vector2.ZERO)


## 누른 자리 (화면 좌표): 마우스든 손가락이든 마지막으로 받은 자리. 휴대폰은 커서가 없어서 이걸 써요
var _ptr := Vector2.ZERO
func _ptr_world() -> Vector2:
	return get_global_mouse_position() if not Game.touch else get_canvas_transform().affine_inverse() * _ptr


func _input(ev: InputEvent) -> void:
	if ev is InputEventMouse or ev is InputEventScreenTouch or ev is InputEventScreenDrag:
		_ptr = ev.position
	if ev is InputEventMouseButton and not ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:   # 어디서 떼든 (지도를 닫고 미니맵 위에서 떼도)
		_no_hold = false


func _unhandled_input(ev: InputEvent) -> void:
	if Net.online and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode in [KEY_ENTER, KEY_KP_ENTER] and not hud.chat_open():
		hud.open_chat()   # 게임 안 채팅
		get_viewport().set_input_as_handled()
		return
	if hud.chat_open():
		return
	if hud.windows_open():
		return
	if ev is InputEventMouseButton and hud.mouse_on_ui():   # 아래 바 위 클릭은 무시 (키 입력은 그대로)
		return
	if ev is InputEventMouseButton and hud.touch_ui.owns(ev.position):   # 휴대폰: 조이스틱·버튼을 누른 손가락 (마우스 흉내 클릭은 무시)
		return
	if ev is InputEventMouseButton and not ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		_no_hold = false
	if ev.is_action_pressed("attack_move") and Game.ctrl == "mouse" and not Game.touch:   # A: 다음 왼쪽 클릭은 공격 이동
		_amove_set(true)
	if ev is InputEventMouseButton and ev.pressed and _amove:
		_amove_set(false)
		if ev.button_index == MOUSE_BUTTON_LEFT:
			_no_hold = true
			_attack_click(_ptr_world())
			return
	if ev is InputEventMouseButton and ev.pressed and (ev.button_index == MOUSE_BUTTON_LEFT or ev.button_index == MOUSE_BUTTON_RIGHT):
		if keys_only():   # 방향키 조작: 마우스 클릭으로는 움직이지 않아요
			if _keys_msg_t <= 0:
				_keys_msg_t = 6.0
				log_msg("방향키 조작 중이라 클릭 이동은 꺼져 있습니다 (Esc → 조작에서 마우스로 바꿀 수 있습니다)", Color(0.66, 0.6, 0.53))
		else:
			_hold = 0.2
			_click(_ptr_world(), true)
	var mouse_aim := Game.ctrl == "mouse" and not Game.touch   # 휴대폰은 늘 자동 조준
	var aim := get_global_mouse_position() if mouse_aim else auto_aim()
	for i in 4:
		if ev.is_action_pressed(["skill_q", "skill_w", "skill_e", "skill_r"][i]):
			var ai := aim
			# 피해 없는 구르기류는 자동 조준 없이: 방향키면 나아가던 방향, 마우스면 마우스 방향
			if not mouse_aim and str(player.skill_def(i).get("id", "")) in NOAIM:
				ai = player.position + Vector2.from_angle(player.move_a) * 300.0
			player.cast(i, ai)
	# 방향키 조작: 스펠(점멸 등)은 방향키로 나아가는 방향으로 / 마우스 조작: 커서 쪽
	var sp_aim := aim if mouse_aim else player.position + Vector2.from_angle(player.move_a) * 230.0
	if ev.is_action_pressed("spell_d"):
		player.cast(4, sp_aim)
	if ev.is_action_pressed("spell_f"):
		player.cast(5, sp_aim)
	if ev.is_action_pressed("basic_attack"):
		player.attack_now()
	if ev.is_action_pressed("potion_hp"):
		player.drink(0)
	if ev.is_action_pressed("potion_mp"):
		player.drink(1)
	if ev.is_action_pressed("interact"):
		var a := near_interact()
		if _tp_t >= 0 and g_hint() != "":
			_tp_stop("다른 행동을 해서")
		if camp_fire != Vector2.INF and player.position.distance_to(camp_fire) < FIRE_R and a.is_empty():
			_use_camp()
		elif not a.is_empty():
			_use_interact(a)
		elif _near_shop() and shop_uses < SHOP_MAX and not hud.shop.visible:
			player.path = PackedVector2Array()
			_smith_open()
		elif portal_pos != Vector2.INF and player.position.distance_to(portal_pos) < 160:
			if merc_tip() and not _merc_said:   # 처음 하는 사람이 혼자 떠나려 하면 한 번만 알려 줘요
				_merc_said = true
				hud.banner("용병 없이 떠납니까?", "대장간에서 %dG에 고용할 수 있습니다 · %s 한 번 더 누르면 혼자 떠납니다" % [Game.MERC_COST, "단추를" if Game.touch else "G를"])
			else:
				_use_portal()
		elif camp_offer:
			_open_tp(camp_fire + Vector2(0, 70), "보스 앞 모닥불")
		elif Game.aug_pick > 0:
			hud.show_augs()
		elif _near_shop():
			_smith_open()   # 다 썼다는 안내
	if ev.is_action_pressed("camp_tp") and not in_town:
		if mid_dead and found_camp:
			_open_tp(camp_fire + Vector2(0, 70), "보스 앞 모닥불")
		else:
			log_msg("보스 앞 모닥불을 아직 찾지 못했습니다. 한 번 찾으면 B로 바로 갈 수 있습니다" if mid_dead else "중간보스를 잡고 보스 앞 모닥불을 찾으면 B로 이동할 수 있습니다", Color(0.66, 0.6, 0.53))
	if ev.is_action_pressed("shop"):
		if in_town or (town_npc != Vector2.INF and player.position.distance_to(town_npc) < SHOP_R):
			_smith_open()
		elif mid_dead and found_shop and town_npc != Vector2.INF:
			_open_tp(town_npc + Vector2(0, 70), "상점")
		elif Game.s_calls > 0:   # 룬 보급로: 어디서나 대장간 부르기
			Game.s_calls -= 1
			log_msg("보급로: 상인을 불렀습니다 (남은 횟수 %d)" % Game.s_calls, Color(0.8, 0.7, 1))
			hud.shop.open_shop()
		else:
			log_msg("이 막의 상인을 아직 찾지 못했습니다. 한 번 찾으면 S로 바로 갈 수 있습니다" if mid_dead else "상점을 열려면 수상한 상인에게 가까이 가야 합니다", Color(0.66, 0.6, 0.53))
	if ev.is_action_pressed("char"):
		hud.info.toggle("char")
	if ev.is_action_pressed("skills"):
		hud.info.toggle("skill")
	if ev.is_action_pressed("bag"):
		hud.info.toggle("bag")
	if ev.is_action_pressed("pause"):
		hud.toggle_pause()


## 공격 이동 기다리기 켜고 끄기 (켜져 있으면 마우스 커서가 십자 모양)
func _amove_set(v: bool) -> void:
	_amove = v
	Input.set_default_cursor_shape(Input.CURSOR_CROSS if v else Input.CURSOR_ARROW)


## A 클릭 (공격 이동): ① 찍은 곳 근처(250) 적 중 찍은 곳에서 가장 가까운 적 ② 없으면 내 사거리 근처(+300) 가장 가까운 적
## ③ 그래도 없으면 찍은 곳으로 걸어가다가 사거리에 적이 들어오면 멈추고 쳐요
const AMOVE_R := 250.0
func _attack_click(p: Vector2) -> void:
	var near_p: Enemy = null
	var near_me: Enemy = null
	var bp := INF
	var bm := INF
	var me := float(player.stats.rng) + 300.0
	for e in _enemy_list:
		if e.dead or e.untargetable() or unseen(e):
			continue
		var dp: float = e.position.distance_to(p)
		if dp < AMOVE_R + e.radius and dp < bp:
			bp = dp
			near_p = e
		var dm: float = e.position.distance_to(player.position)
		if dm < me + e.radius and dm < bm and Height.sees(dungeon, player.position, e.position, player.is_melee()):
			bm = dm
			near_me = e
	FX.ring(fx_layer, p, 34, Color(1, 0.35, 0.3), 0.3)
	var t: Enemy = near_p if near_p else near_me
	if t:
		player.order_attack(t)
		return
	if player.buff.has("confuse"):
		p = player.position * 2.0 - p
	player.order_amove(p)


const NOAIM := ["trk_roll", "gun_roll", "dual_evade"]   # 피해 없는 구르기류


## 방향키 조작의 자동 조준 (웹판 autoAim): 공격 중인 적 → 720 안 가장 가까운 적 → 바라보는 방향 220
func auto_aim() -> Vector2:
	var t = player.target
	if t != null and is_instance_valid(t) and not t.dead and not unseen(t) and t.position.distance_to(player.position) < 720:
		return t.position
	var best: Enemy = null
	var bd := 720.0
	for e in _enemy_list:
		if not e.dead and not e.untargetable() and not unseen(e) and e.position.distance_to(player.position) < bd:
			bd = e.position.distance_to(player.position)
			best = e
	if best:
		return best.position
	return player.position + Vector2.from_angle(player.face) * 220


## 안개 속에 있어서 내 화면에 안 보이는 적 (scripts/fog.gd 가 투명하게 만들어요)
func unseen(e: Node2D) -> bool:
	return fog != null and e.modulate.a < 0.02


## 방향키 조작이면 마우스 클릭 이동·공격을 안 받아요 (휴대폰·튜토리얼은 빼고: 튜토리얼은 클릭하면 마우스 조작으로 바뀌어요)
func keys_only() -> bool:
	return Game.ctrl == "keys" and not Game.touch and not Game.tut


func _click(p: Vector2, fresh: bool) -> void:
	if fresh:
		_want_smith = false   # 상인을 눌렀다가 다른 곳을 누르면 그만둬요 (나중에 저절로 열려 이용 횟수가 깎이지 않게)
	var best: Enemy = null
	var bd := 1e9
	for e in _enemy_list:
		if e.dead or e.untargetable() or unseen(e):   # 은신·무적 부하, 안개 속 적은 클릭해도 공격하지 않아요
			continue
		var c: Vector2 = e.position + Vector2(0, -e.radius * 0.6)
		var d := c.distance_to(p)
		if d < e.radius + 16 and d < bd:
			bd = d
			best = e
	if best:
		if fresh or player.target != best:
			player.order_attack(best)
		return
	if fresh and town_npc != Vector2.INF and p.distance_to(town_npc + Vector2(0, -40)) < 70:
		_want_smith = true
		player.order_move(town_npc)
		return
	if player.buff.has("confuse"):   # 혼란시키는 엘리트: 클릭한 곳의 반대쪽으로 가요
		p = player.position * 2.0 - p
	if player.target == null or fresh:
		player.order_move(p)


## 포털 타기: 마을 → 다음 막, 막 → 마을 (플레이어 상태는 Game.carry로 넘겨요)
func _use_portal(forced := false) -> void:
	if _leaving or portal_to == "":
		return
	if Net.online and not Net.is_host and not forced:
		if _portal_msg_t <= 0:
			_portal_msg_t = 4.0
			log_msg("방장이 포털에 들어가면 모두 함께 이동합니다", Color(0.6, 0.85, 1))
		return
	if Net.online and Net.is_host:
		Net.portal(self)
	_leaving = true
	Sfx.play("portal")
	if hud.augs_open():   # 열려 있던 증강 창은 닫고 (게임이 멈춘 채로 다음 장면에 가지 않게)
		hud._aug.visible = false
	get_tree().paused = false
	save_mercs()
	Game.carry = {"lv": player.lv, "xp": player.xp, "gold": player.gold, "pots": player.pots, "stones": player.stones}
	Game.cp = {}   # 다음 맵으로: 막 중간 저장은 지워요
	var altar := to_fate()
	Game.fate = altar
	Game.in_town = portal_to == "town"
	var tr := get_tree()
	if altar:
		Game.show_loading("운명의 제단으로 가는 중", -1)
		tr.process_frame.connect(func(): tr.reload_current_scene(), CONNECT_ONE_SHOT)
	elif Game.in_town:
		Game.show_loading("마을로 돌아가는 중", -1)
		tr.process_frame.connect(func(): tr.reload_current_scene(), CONNECT_ONE_SHOT)
	else:   # 막으로: 맵이 덜 됐으면 로딩 화면에서 마저 만들고 들어가요
		Game.go_when_ready(Game.act, str(DB.acts[Game.act].n), func(): tr.reload_current_scene())


# ------------------------------------------------------------------ 마을 그리기
func _draw_decor() -> void:
	pass   # 목책·훈련장 울타리·화톳불 돌 테두리는 바닥 그림(town_ground.png)에 구워져 있고, 불꽃은 ObjFX "fire" 그림이에요


## 채팅 말풍선: 말한 사람 머리 위에 5초 (peer: 내 번호면 내 캐릭터)
var _bubbles: Dictionary = {}   # 노드 → [글, 남은 시간]
func chat_bubble(peer: int, t: String) -> void:
	var n: Node2D = player if peer == Net.me else others.get(peer)
	if n == null or not is_instance_valid(n):
		return
	_bubbles[n] = [t.substr(0, 40) + ("…" if t.length() > 40 else ""), 5.0]


func _draw_bubbles() -> void:
	var dt := get_process_delta_time()
	for n in _bubbles.keys():
		var b: Array = _bubbles[n]
		b[1] -= dt
		if b[1] <= 0 or not is_instance_valid(n):
			_bubbles.erase(n)
			continue
		_bubble((n as Node2D).position + Vector2(0, -132), b[0], clampf(b[1] / 0.4, 0, 1))


func _bubble(p: Vector2, s: String, a: float, sz := 14) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + 20
	var r := Rect2(p.x - w / 2, p.y - 26, w, 28)
	_labels.draw_rect(r, Color(0.98, 0.96, 0.9, 0.93 * a))
	_labels.draw_rect(r, Color(0.2, 0.17, 0.12, a), false, 1.5)
	_labels.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 7, p.y + 2), Vector2(p.x + 7, p.y + 2), Vector2(p.x, p.y + 10)]), Color(0.98, 0.96, 0.9, 0.93 * a))
	_labels.draw_string(_font, Vector2(r.position.x + 10, p.y - 7), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0.12, 0.1, 0.08, a))


## 머리 위 정신집중 게이지 (나, 그리고 멀티의 동료)
func _draw_tp() -> void:
	if tp_prog() >= 0.0:
		_tp_head(player.position + Vector2(0, -94), tp_prog())
	for g in others.values():
		if is_instance_valid(g) and g.visible and not g.dead and g.tp >= 0.0:
			_tp_head(g.position + Vector2(0, -116), g.tp)


func _tp_head(c: Vector2, v: float) -> void:
	var r := Rect2(c.x - 32, c.y, 64, 9)
	_labels.draw_rect(r.grow(2), Color(0.03, 0.05, 0.09, 0.9))
	_labels.draw_rect(Rect2(r.position, Vector2(r.size.x * v, r.size.y)), Color(0.42, 0.74, 1))
	_labels.draw_rect(Rect2(r.position, Vector2(r.size.x * v, 3)), Color(0.8, 0.94, 1))
	_labels.draw_rect(r.grow(2), Color(0.62, 0.85, 1, 0.9), false, 1.0)


func _draw_labels() -> void:
	_draw_bubbles()
	_draw_tp()
	if not in_town and town_npc != Vector2.INF:
		if not _bubbles.has(_merchant):   # 말하는 동안에는 말풍선 자리
			_label(town_npc + Vector2(0, -152), "수상한 상인", Color(0.95, 0.76, 0.31))
	if not in_town and camp_fire != Vector2.INF:
		_label(camp_fire + Vector2(0, -70), "모닥불", Color(1, 0.72, 0.42), 13)
	if not in_town and Practice.on():   # 테스트 서버: 필드에 놓은 짚인형도 DPS 표시
		for e in _enemy_list:
			if e.dummy and e.dps() > 0:
				_label(e.position + Vector2(0, -62), "DPS %d" % int(e.dps()), Color(1, 0.84, 0.4), 13)
	if in_town:
		if merc_tip():
			_bubble(town_npc + Vector2(-60, -236), "혼자 가면 위험하네. 용병을 데려가게! (%dG)" % Game.MERC_COST, 1.0, 15)
		else:
			_label(town_npc + Vector2(-60, -222), "대장간", Color(0.95, 0.76, 0.31))
		_label(dungeon.town_at("sign"), "훈련장 — 짚인형으로 초당 피해 측정", Color(0.91, 0.86, 0.75), 13)
		for e in _enemy_list:
			if e.dummy and e.dps() > 0:
				_label(e.position + Vector2(0, -62), "DPS %d" % int(e.dps()), Color(1, 0.84, 0.4), 13)
	for a in interacts:
		if a.has("label") and not a.used:
			_label(a.pos + Vector2(0, -54 if a.kind == "chest" else (-108 if a.kind == "zip" else (-78 if a.kind == "corpse" else -32))), a.label, Color(0.98, 0.94, 0.85), 14)
	if terrain:   # 짚라인 곁에 가면 도착 자리도 알려 줘요
		for q in terrain.labels():
			_label(q, "여기로 도착 ▼", Color(1, 0.84, 0.35), 15)
	# 바드 불협화음: 적 머리 위에 쌓인 불협 스택
	if player and player.pas == "discord":
		for e in _enemy_list:
			if is_instance_valid(e) and not e.dead and e.dis > 0:
				_label(e.position + Vector2(0, -e.radius * 2.0 - 46.0), "♪%d" % e.dis, Color(0.85, 0.62, 1), 14)
	elif Game.build == "shot" and Meta.awk2("c_xshot"):   # 급소 꿰뚫기 Lv : 2: 박힌 화살 수
		for e in _enemy_list:
			if is_instance_valid(e) and not e.dead and int(e.get_meta("aw_ar", 0)) > 0:
				_label(e.position + Vector2(0, -e.radius * 2.0 - 46.0), "화살 %d" % int(e.get_meta("aw_ar")), Color(0.75, 1, 0.65), 13)
	if portal_pos != Vector2.INF:
		var t := "마을로"
		if portal_to == "act":
			t = ("북문 → " if in_town else "") + next_name()
		if not Game.touch and player != null and player.position.distance_to(portal_pos) < 160:   # 저절로 들어가지 않아요. G 를 눌러야 해요
			t += "  (G)"
		_label(portal_pos + Vector2(0, -124), t, _portal_color().lightened(0.3))


func _label(p: Vector2, s: String, c: Color, sz: int = 15) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	_labels.draw_string_outline(_font, Vector2(p.x - w / 2, p.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, Color(0, 0, 0, 0.7))
	_labels.draw_string(_font, Vector2(p.x - w / 2, p.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)


# ------------------------------------------------------------------ 용병
## 처음 하는 사람에게 용병을 알려 줄 때인지: 마을에 혼자 있고, 용병이 없고, 살 돈이 있고, 아직 한 번도 완수하지 못했을 때
var _merc_said := false
func merc_tip() -> bool:
	return in_town and not Net.online and not Game.tut and Game.mercs.is_empty() and int(Meta.data.get("wins", 0)) == 0 \
		and player != null and player.gold >= Game.MERC_COST


## 장면에 들어올 때: Game.mercs 대로 용병을 세워요. 쓰러진 용병은 체력 50%로 (마을에서는 가득) 되살아나요.
func spawn_mercs() -> void:
	for m in mercs:
		m.queue_free()
	mercs.clear()
	if Net.online:   # 멀티에서는 용병을 쓰지 않아요
		return
	for i in Game.mercs.size():
		add_merc_node(i)


func add_merc_node(i: int) -> Merc:
	var d: Dictionary = Game.mercs[i]
	var m := Merc.new()
	m.setup(self, str(d.h), int(d.b), i)
	if in_town:
		m.hp = m.stats.hp
	elif bool(d.get("dead", false)):
		m.dead = true
		m.revive(0.5)
		log_msg("쓰러졌던 %s이(가) 체력 50%%로 되살아났습니다." % m.nm, Color(0.62, 0.9, 0.66))
	else:
		m.hp = maxf(1.0, m.stats.hp * float(d.get("hpf", 1.0)))
	ent_layer.add_child(m)
	m.place_near_player()
	mercs.append(m)
	return m


## 장면을 떠날 때: 용병 체력을 Game 에 적어 둬요
func save_mercs() -> void:
	for i in mini(mercs.size(), Game.mercs.size()):
		var m: Merc = mercs[i]
		Game.mercs[i].hpf = m.hp / float(m.stats.hp) if not m.dead else 0.0
		Game.mercs[i].mpf = m.mp / maxf(1.0, float(m.stats.mp))
		Game.mercs[i].dead = m.dead


func living_mercs() -> Array:
	return mercs.filter(func(m): return is_instance_valid(m) and not m.dead)


# ------------------------------------------------------------------ 보물상자 · 스킬 강화 제단 (웹판 placeChests · offerSkAlt)
## 보물상자: 쉬움 2, 보통 3~4, 어려움 5~6개. 일반 방에만 (시작·보스·야영지·중간 보스·안전 방 제외)
## 열면 1.7초 흔들리다가: 미믹 50% · 골드 100~200G 36% · 마법의 돌 10% · 축복 3% · 스킬 증강 1%
func _build_chests() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = Game.run_seed * 131 + Game.act * 7919 + Game.ep * 101 + Game.diff * 17 + 4242
	var n := 2
	if Game.diff == 1:
		n = 3 + (1 if rng.randf() < 0.5 else 0)
	elif Game.diff >= 2:
		n = 5 + (1 if rng.randf() < 0.5 else 0)
	var cand: Array = []
	for i in field.rooms.size():
		var rm: Dictionary = field.rooms[i]
		if i == 0 or rm.get("boss", false) or rm.get("camp", false) or rm.get("midb", false) or rm.get("safe", false) or rm.get("filler", false) or rm.get("shop", false):
			continue
		cand.append(rm)
	var placed: Array = []
	var tries := 0
	while placed.size() < n and tries < 600 and not cand.is_empty():
		tries += 1
		var rm: Dictionary = cand[rng.randi() % cand.size()]
		var rr := 40.0 + rng.randf() * minf(float(rm.w), float(rm.h)) * 0.32
		var p := dungeon.fpos(Vector2(rm.cx, rm.cy) + Vector2.from_angle(rng.randf() * TAU) * rr)
		var roll := rng.randf()
		var g := 70 + rng.randi() % 51   # 상자 골드 70~120G
		if not _open_spot(p, 34):
			continue
		if placed.any(func(q): return q.distance_to(p) < 260):
			continue
		if interacts.any(func(q): return q.pos.distance_to(p) < 130):
			continue
		placed.append(p)
		_make_chest(p, roll, g)


func _make_chest(p: Vector2, roll: float, g: int) -> Dictionary:
	var nd := Node2D.new()
	nd.position = p
	nd.process_mode = Node.PROCESS_MODE_ALWAYS
	ent_layer.add_child(nd)
	var a := {"pos": p, "kind": "chest", "used": false, "roll": roll, "g": g, "st": 0, "t0": 0, "node": nd, "label": "보물상자"}
	nd.draw.connect(_draw_chest.bind(a))
	interacts.append(a)
	return a


## 튜토리얼: 축복의 제단 옆에 보물상자 1개 (미믹 없이 골드)
func _tut_chest() -> void:
	for a in interacts.duplicate():
		if a.kind != "altar":
			continue
		for o in [Vector2(190, 30), Vector2(-190, 30), Vector2(0, 170), Vector2(150, 140), Vector2(-150, 140)]:
			var p: Vector2 = a.pos + o
			if _open_spot(p, 34):
				_make_chest(p, 0.2, 100)
				return


func _open_spot(p: Vector2, r: float) -> bool:
	if in_lava(p, r):
		return false
	for o in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		if not dungeon.is_floor(dungeon.cell_of(p + o)):
			return false
	return dungeon.even(p, r + 10.0)


static func chest_res(roll: float) -> Array:
	if roll < 0.01: return ["aug", 1, "스킬 증강"]
	if roll < 0.04: return ["boon", 3, "축복"]
	if roll < 0.10: return ["stone", 6, "마법의 돌"]
	if roll < 0.30: return ["gold", 20, "골드"]
	if roll < 0.40: return ["hpot", 10, "체력 물약 1개"]
	if roll < 0.50: return ["mpot", 10, "마나 물약 1개"]
	return ["mimic", 50, "미믹"]


var chest_fx: CanvasLayer = null   # 상자 열기 연출 (열려 있는 동안)


## 멀티: 누가 열든 파티원 모두가 같은 열기 연출을 보고, 보는 동안 무적이며, 보상도 각자 똑같이 받아요
## (상자 결과는 같은 씨앗으로 정해져서 모두 같아요. 미믹은 방장 한 명만 만들어요)
func _open_chest(a: Dictionary, remote := false) -> void:
	a.used = true
	if not remote:
		Net.wev("chest", [interacts.find(a)])
	a.st = 1
	Sfx.play("chest_open")
	a.t0 = Time.get_ticks_msec()
	(a.node as Node2D).queue_redraw()
	player.buff["inv"] = maxf(float(player.buff.get("inv", 0.0)), 1.0)
	log_msg("동료가 보물상자를 엽니다…" if remote else "보물상자를 엽니다…", Color(1, 0.85, 0.45))
	if chest_fx != null and is_instance_valid(chest_fx):   # 이미 다른 상자 연출을 보는 중: 연출 없이 1.7초 뒤 결과만
		get_tree().create_timer(1.7, true).timeout.connect(func(): _chest_resolve(a))
		return
	# 멀티도 멈춰요: 누가 열든 모두에게 "chest"가 가서 다 같이 멈추고 같은 연출을 봐요 (보상도 같아요)
	var frz := true
	get_tree().paused = true
	# 열기 연출 (scripts/chest_reveal.gd): 끝나거나 건너뛰면 보상을 줘요
	var r := chest_res(float(a.roll))
	chest_fx = load("res://scripts/chest_reveal.gd").new()
	add_child(chest_fx)
	chest_fx.play(str(r[0]), int(r[1]), str(r[2]), int(a.get("g", 0)), func():
		chest_fx = null
		if frz:
			get_tree().paused = false
		_chest_resolve(a))


## 멀티: 상자에서 증강·축복이 나오면 고르는 동안 무적 (창이 닫히면 끝)
var _chest_pick := false
func _chest_pick_on(what: String) -> void:
	if not Net.online:
		return
	_chest_pick = true
	hud.banner("%s 획득!" % what, "%s을(를) 고르는 동안 무적입니다" % what)
	log_msg("보물상자에서 %s이(가) 나왔습니다. 고르는 동안 무적입니다." % what, Color(1, 0.85, 0.45))


func _chest_pick_tick() -> void:
	if not _chest_pick:
		return
	if hud.augs_open() or hud.boons_open():
		player.buff["inv"] = maxf(float(player.buff.get("inv", 0.0)), 0.5)
	else:
		_chest_pick = false


func _chest_resolve(a: Dictionary) -> void:
	var r := chest_res(float(a.roll))
	var k: String = r[0]
	var pos: Vector2 = a.pos
	player.buff["inv"] = maxf(float(player.buff.get("inv", 0.0)), 1.0)
	if k == "mimic":
		a.st = 3
		Sfx.play("mon_mimic_attack")
		shake(8.0)
		FX.text_at(fx_layer, pos + Vector2(0, -50), "므엑~!", Color(1, 0.42, 0.29), 26)
		FX.burst(fx_layer, pos, Color(0.79, 0.64, 0.29), 30, 240)
		hud.banner("미믹이다!", "보물상자가 미믹으로 변했습니다")
		log_msg("보물상자가 미믹이었습니다! 므엑~!", Color(1, 0.7, 0.54))
		if not Net.online or Net.is_host:   # 멀티: 몬스터는 방장만 만들어요 (방장이 모두에게 보내요)
			var e := spawn_enemy("mimic", pos)
			if e:
				e.aggro = true
	else:
		a.st = 2
		var nm: String = r[2] if k != "gold" else "골드 %dG" % int(a.g)
		if Net.online:   # 혼자일 때는 열기 연출이 같은 말을 보여 줬어요
			hud.banner("축하합니다!", "%d%% 확률로 %s에 당첨됐습니다!" % [r[1], nm])
		log_msg("축하합니다! %d%% 확률로 %s에 당첨됐습니다!" % [r[1], nm], Color(1, 0.85, 0.42))
		FX.ring(fx_layer, pos, 90, Color(1, 0.85, 0.42), 0.6)
		FX.burst(fx_layer, pos + Vector2(0, -20), Color(1, 0.85, 0.42), 30, 260)
		match k:
			"gold":
				player.gold += int(a.g)
				Game.merc_earn(float(a.g))
			"stone":
				player.stones += 1
			"hpot":
				player.pots[0] += 1
			"mpot":
				player.pots[1] += 1
			"aug":
				Game.aug_pick += 1
				hud.show_augs()
				_chest_pick_on("증강")
			"boon":
				if not player.dead:
					hud.show_boons("보물상자", Callable())
					_chest_pick_on("축복")
	(a.node as Node2D).queue_redraw()
	autosave()


## 상자 그림 (웹판 drawChest): 열리는 동안 흔들리고(미믹이면 더 세게) 뚜껑이 열려요
func _draw_chest(a: Dictionary) -> void:
	var c: Node2D = a.node
	if int(a.st) == 3:
		return
	var el := 0.0
	if int(a.st) == 1:
		el = minf(1.0, (Time.get_ticks_msec() - int(a.t0)) / 1700.0)
		c.queue_redraw()
	elif int(a.st) == 2:
		el = 1.0
	var mim: bool = int(a.st) == 1 and chest_res(float(a.roll))[0] == "mimic"
	var tt := Time.get_ticks_msec() / 1000.0
	var sh := 0.0
	if int(a.st) == 1:
		sh = sin(tt * (50.0 if mim else 30.0)) * ((3.0 + el * 4.0) if mim else 1.5) * (1.0 - el * 0.3)
	c.draw_set_transform(Vector2(sh, 0))
	c.draw_set_transform(Vector2(sh, 4), 0, Vector2(1, 0.4))
	c.draw_circle(Vector2.ZERO, 30, Color(0, 0, 0, 0.35))
	c.draw_set_transform(Vector2.ZERO)
	# 0 닫힘 · 1~11 덜컹 · 12~25 열림 · 26 빈 상자. 미믹은 덜컹거리기만 해요
	var fi := 0
	if int(a.st) == 2:
		fi = 26
	elif int(a.st) == 1:
		fi = int(el * 22.0) % 12 if mim else mini(25, int(el * 26.0))
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ObjFX.frame(c, DB.tex("res://art/obj/chest.png"), "chest", fi, Vector2(sh, 4), 2.2, Color(1, 1, 1) if int(a.st) != 2 else Color(0.72, 0.7, 0.7))
	if int(a.st) == 0:   # 반짝임
		var k := 0.5 + 0.5 * sin(tt * 3.0)
		c.draw_circle(Vector2(17, -40), 2.0 + k * 1.5, Color(1, 0.95, 0.7, 0.6 * k))


## 스킬 강화 제단: 막마다 하나 (일반 방 하나, 축복 제단 방 제외). 무작위 강화 하나, 마법의 돌 1개로 다시 뽑기
func _build_salt_altar() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = Game.run_seed * 31 + Game.act * 977 + Game.ep * 53 + 12345
	var cand: Array = []
	for i in field.rooms.size():
		var rm: Dictionary = field.rooms[i]
		if i == 0 or rm.get("boss", false) or rm.get("camp", false) or rm.get("midb", false) or rm.get("safe", false) or rm.get("altar", false) or rm.get("filler", false) or rm.get("shop", false):
			continue
		cand.append(rm)
	if cand.is_empty():
		return
	var rm: Dictionary = cand[rng.randi() % cand.size()]
	var p := dungeon.fpos(Vector2(rm.cx, rm.cy))
	interacts.append({"pos": p, "kind": "salt", "used": false, "t0": -99.0})
	_altar_sprite(p, true)


# ------------------------------------------------------------------ 부활의 성소
## 쓰러진 용병이나 동료(멀티)가 있으면 맵 어딘가(정해진 방 하나)에 나타나요.
## G(휴대폰은 G 버튼)로 쓰면 쓰러진 용병·동료가 모두 체력 50%로 되살아나 성소 옆에 서요. 몇 번이든 쓸 수 있어요
## 자리는 원정 시드로 정해서 멀티에서도 모두 같은 자리예요 (지도에는 직접 본 뒤에만 표시)
var shrine: Dictionary = {}
var _shrine_node: Node2D = null
var _all_dead_t := 0.0


func _build_shrine() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = Game.run_seed * 37 + Game.act * 1031 + Game.ep * 59 + 777
	var start := dungeon.fpos(Vector2(field.rooms[0].cx, field.rooms[0].cy))
	var cand: Array = []
	for i in field.rooms.size():
		var rm: Dictionary = field.rooms[i]
		if i == 0 or rm.get("boss", false) or rm.get("camp", false) or rm.get("midb", false) or rm.get("safe", false) or rm.get("altar", false) or rm.get("filler", false) or rm.get("shop", false):
			continue
		var c := dungeon.fpos(Vector2(rm.cx, rm.cy))
		var clash := false
		for a in interacts:   # 제단·모닥불·상자 근처면 빼요
			if a.pos.distance_to(c) < 300.0:
				clash = true
		for f in [camp_fire, town_npc]:   # 보스 앞 모닥불·상점 근처도 빼요
			if f != Vector2.INF and f.distance_to(c) < 500.0:
				clash = true
		if clash:
			continue
		# 방 가운데부터, 안 되면 가운데 근처 바닥 몇 군데를 봐요
		var tries: Array = [c]
		for k in 8:
			tries.append(dungeon.random_floor_near(c, 220.0))
		for q in tries:
			if _shrine_ok(q, start):
				cand.append(q)
				break
	if cand.is_empty():
		return
	var p: Vector2 = cand[rng.randi() % cand.size()]
	_shrine_node = Node2D.new()
	_shrine_node.position = p + Vector2(0, 60)
	_shrine_node.visible = false
	ent_layer.add_child(_shrine_node)
	var base := Sprite2D.new()
	base.texture = DB.tex("res://art/town/altar_base.png")
	base.scale = Vector2(0.85, 0.85)
	base.offset = Vector2(0, -81)
	base.modulate = Color(0.85, 1.0, 0.9)
	_shrine_node.add_child(base)
	var cry := Sprite2D.new()
	cry.texture = DB.tex("res://art/town/altar_cry.png")
	cry.scale = Vector2(0.85, 0.85)
	cry.position = Vector2(0, -155)
	cry.modulate = Color(0.7, 1.4, 0.8)
	_shrine_node.add_child(cry)
	_fade_add(base, 20.0, cry)
	var tw := cry.create_tween().set_loops()
	tw.tween_property(cry, "position:y", -165.0, 1.3).set_trans(Tween.TRANS_SINE)
	tw.tween_property(cry, "position:y", -155.0, 1.3).set_trans(Tween.TRANS_SINE)
	shrine = {"pos": p, "kind": "shrine", "used": false, "lock": true, "t0": -99.0}
	interacts.append(shrine)


## 성소를 놓아도 되는 자리: 제단·모닥불·상자·상점 근처가 아니고, 둘레 90까지 모두 바닥(벽에 안 끼게), 시작 자리에서 걸어갈 수 있고(벽 너머 X), 보스방·봉인 방 안이 아님
func _shrine_ok(q: Vector2, start: Vector2) -> bool:
	if not dungeon.walkable(q) or in_locked_boss(q) or in_lava(q, 110.0):
		return false
	for a in interacts:   # 제단·모닥불·상자에서 300 넘게
		if a.pos.distance_to(q) < 300.0:
			return false
	for f in [camp_fire, town_npc]:   # 보스 앞 모닥불·상점에서 500 넘게
		if f != Vector2.INF and f.distance_to(q) < 500.0:
			return false
	for rr in [45.0, 90.0]:
		for k in 8:
			if not dungeon.walkable(q + Vector2.from_angle(k * TAU / 8.0) * rr):
				return false
	if not dungeon.walkable(q + Vector2(0, 80)):   # 되살아난 사람이 서는 자리
		return false
	var a := dungeon.cell_of(start)
	var b := dungeon.cell_of(q)
	if not dungeon.is_floor(a):
		a = dungeon.nearest_floor(a)
	return dungeon.astar.get_id_path(a, b, false).size() > 0


## 쓰러진 사람이 있는지: 내 용병, 멀티면 나와 다른 사람
func _someone_down() -> bool:
	if Net.online and player.dead:
		return true
	for m in mercs:
		if is_instance_valid(m) and m.dead:
			return true
	if Net.online:
		for g in others.values():
			if is_instance_valid(g) and g.dead:
				return true
	return false


func _shrine_tick(dt: float) -> void:
	if shrine.is_empty() or in_town or player == null:
		return
	var need := _someone_down()
	if need and shrine.lock:
		shrine.lock = false
		shrine["label"] = "부활의 성소"
		_shrine_node.visible = true
		log_msg("어딘가에 부활의 성소가 나타났습니다! (G로 쓰러진 동료 되살리기)", Color(0.6, 1, 0.7))
		hud.banner("부활의 성소", "어딘가에 부활의 성소가 나타났습니다!")
	elif not need and not shrine.lock:
		shrine.lock = true
		shrine.erase("label")
		_shrine_node.visible = false
	# 멀티: 모두 쓰러지면 되살려 줄 사람이 없어서 원정이 끝나요 (3초 기다려요)
	if Net.online and player.dead and _all_dead_t >= 0.0:
		var alive := false
		for g in others.values():
			if is_instance_valid(g) and not g.dead:
				alive = true
		if alive or not Net._away_at.is_empty():   # 연결이 끊긴 동료가 돌아올 수도 있어요
			_all_dead_t = 0.0
		else:
			_all_dead_t += dt
			if _all_dead_t > 3.0:
				_all_dead_t = -1.0
				run_end(false)


## 성소 쓰기: 내 쓰러진 용병, 그리고 (멀티) 쓰러진 나를 되살려요. 내가 쓰면 다른 사람에게도 알려요 (Net.wev "rez")
func _use_shrine(remote := false) -> void:
	if shrine.is_empty():
		return
	var p: Vector2 = shrine.pos
	if not remote:
		Net.wev("rez", [])
		log_msg("부활의 성소: 쓰러진 동료가 되살아납니다!", Color(0.6, 1, 0.7))
	Sfx.play("bless")
	FX.ring(fx_layer, p, 120, Color(0.6, 1, 0.7), 0.7)
	var n := 0
	for m in mercs:
		if is_instance_valid(m) and m.dead:
			m.revive(0.5)
			var a := n * 2.1 + 0.6
			var to := p + Vector2(cos(a), sin(a)) * 70.0
			m.position = to if dungeon.walkable(to) else p
			m.reset_physics_interpolation()
			n += 1
	if player.dead:
		player.dead = false
		player.hp = player.stats.hp * 0.5
		player.sprite.modulate = Color.WHITE
		player.buff["inv"] = 2.0
		var to2 := p + Vector2(0, 80)
		player.position = to2 if dungeon.walkable(to2) else p
		player.path = PackedVector2Array()
		player.reset_physics_interpolation()
		_all_dead_t = 0.0
		FX.ring(fx_layer, player.position, 70, Color(1, 0.95, 0.6), 0.6)
		log_msg("동료가 부활의 성소에서 되살려 주었습니다!", Color(0.6, 1, 0.7))


# ------------------------------------------------------------------ 혼자 할 때 막 중간 저장 (이어하기)
## 하던 맵 그대로 이어서 해요. 저장하는 때: 제단·상자·정수·모닥불·상점을 쓸 때마다, 축복·증강을 고를 때, 몹을 잡고 1초 안에, 그 밖에는 8초마다, 메인 화면으로 나가거나 창을 닫을 때.
## 보스와 싸우는 중이면 자리는 보스방에 들어가기 직전으로 저장해요 (보스는 처음부터 다시)
## 맵은 원정 시드로 똑같이 다시 만들고, 잡은 몹·쓴 제단·연 상자·찾은 곳 등을 되돌려 놓아요 (Game.cp)
var _n_en := 0             # 맵을 만들 때 놓인 몹 수
var _n_built := 0          # 맵을 만들 때 놓인 interacts 수 (그 뒤에 생기는 축복의 정수는 따로 저장)
var _shop_was_open := false


const AUTO_T := 8.0
var _auto_last := 0.0
var _pack_gone := {}       # 대장이 죽은 채로 이어한 무리
var _cp_pos := Vector2.INF   # 살아 있는 보스의 방 밖에 마지막으로 있던 자리


func save_cp(why: String) -> void:
	if autosave():
		log_msg("저장했습니다 (%s)" % why, Color(0.6, 0.75, 0.6))


## 조용히 저장 (혼자 할 때만). 저장했으면 true
func autosave() -> bool:
	_auto_last = time
	if Meta.slot < 0 or not snapshot():
		return false
	Meta.save_run()
	return true


## 지금 상태를 Game.cp(막) · Game.carry(마을)에 담아요. 담을 수 없는 때면 false
func snapshot() -> bool:
	if Net.online or Game.tut or not _ready_done or _leaving or cleared or player == null or player.dead:
		return false
	if in_town or Game.fate:
		_carry_now()
		Game.cp = {}
	else:
		Game.cp = make_cp()
	return true


func _carry_now() -> void:
	save_mercs()
	Game.carry = {"lv": player.lv, "xp": player.xp, "gold": player.gold, "pots": player.pots.duplicate(), "stones": player.stones}


## 막을 깨고 축복까지 골랐으면: 다음 막 앞 마을에 있는 것으로 저장 (5초 기다리는 사이에 꺼도 보스를 다시 안 잡게)
func _save_next_town() -> void:
	if Net.online or Game.tut or Meta.slot < 0 or player == null or player.dead or in_town:
		return
	_carry_now()
	Game.cp = {}
	Game.in_town = true
	Meta.save_run()
	Game.in_town = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if is_inside_tree() and _ready_done:
			autosave()


func make_cp() -> Dictionary:
	save_mercs()
	var alive := {}
	var packs := {}   # 무리 대장 번호 → 살아 있는 새끼 수 (새끼만 잡고 나갔다 와도 다시 안 나오게)
	for e in _enemy_list:
		if not is_instance_valid(e):
			continue
		if e.has_meta("si"):
			if not e.dead:
				alive[int(e.get_meta("si"))] = true
			if e._packed and (e.def.has("pack") or e.def.has("minions")):
				packs[int(e.get_meta("si"))] = int(packs.get(int(e.get_meta("si")), 0))
		elif e.has_meta("pk") and not e.dead:
			packs[int(e.get_meta("pk"))] = int(packs.get(int(e.get_meta("pk")), 0)) + 1
	var pk: Array = []
	for i in _pack_gone:
		if not packs.has(i):
			packs[i] = 0
	for i in packs:
		pk.append([i, packs[i]])
	var dead_i: Array = []
	for i in _n_en:
		if not alive.has(i):
			dead_i.append(i)
	var used: Array = []
	var srolls: Array = []
	for i in mini(_n_built, interacts.size()):
		var a: Dictionary = interacts[i]
		if (a.used or a.get("spent", false)) and int(a.get("st", 0)) != 1:   # 여는 중인 상자는 아직 보상을 안 줬으니 안 연 것으로
			used.append(i)
		if a.has("roll") and str(a.kind) == "salt":   # 제단에 나온 강화 (나갔다 와도 같은 것)
			srolls.append([i, a.roll])
	var orbs: Array = []
	for i in range(_n_built, interacts.size()):
		var a: Dictionary = interacts[i]
		if str(a.kind) == "orb" and not a.used and not a.get("act", false):
			orbs.append([a.pos.x, a.pos.y])
	var pend := {}
	if hud != null and hud.boons_open() and not hud._boon_cur.is_empty():   # 축복을 고르던 중: 같은 카드로 다시 보여 줘요
		pend = {"why": hud._boon_why, "ids": hud._boon_cur.map(func(b): return str(b.id))}
	var at := player.position if _cp_pos == Vector2.INF else _cp_pos
	return {"act": Game.act, "x": at.x, "y": at.y, "boon": pend, "sr": srolls, "el": act_elites, "n_b": _n_built, "pk": pk,
		"hp": player.hp / float(player.stats.hp), "mp": player.mp / float(player.stats.mp),
		"lv": player.lv, "xp": player.xp, "gold": player.gold, "pots": player.pots.duplicate(), "stones": player.stones,
		"dead": dead_i, "n_en": _n_en, "used": used, "orbs": orbs, "loot": loots.map(func(q): return [q.node.id, q.pos.x, q.pos.y, q.lid]),
		"mid": mid_dead, "fc": found_camp, "fs": found_shop, "cu": camp_uses, "su": shop_uses, "clr": _all_clear,
		"seen": [dungeon.w, seen.size(), Marshalls.raw_to_base64(seen.compress(FileAccess.COMPRESSION_DEFLATE))]}


## 맵을 다 만든 뒤 불러요: 저장된 게 이 막 것이면 되돌려요
func _cp_restore() -> void:
	var c: Dictionary = Game.cp
	if c.is_empty() or in_town or int(c.get("act", -1)) != Game.act:
		Game.cp = {}
		return
	if int(c.get("n_en", -1)) == _n_en and _n_en == _enemy_list.size():   # 몹 수가 다르면 (맵 규칙이 바뀌었으면) 몹은 그대로 둬요
		for i in c.get("dead", []):
			var e: Enemy = _enemy_list[int(i)]
			if is_instance_valid(e) and not e.dead:
				e.dead = true
				e.visible = false
				e.process_mode = Node.PROCESS_MODE_DISABLED
				e.collision_layer = 0
				e.collision_mask = 0
		for q in c.get("pk", []):   # 새끼 거미 무리: 남은 수만큼만
			var e: Enemy = _enemy_list[int(q[0])]
			if not e.dead:
				e.pack_left = int(q[1])
				continue
			_pack_gone[int(q[0])] = true
			for i in int(q[1]):   # 대장은 잡았고 새끼만 남은 무리
				var k := spawn_enemy(str(e.def.get("minion_k", e.key)), e.position + Vector2.from_angle(i * TAU / int(q[1])) * (e.radius + 26.0))
				if k:
					k._packed = true
					k.set_meta("pk", int(q[0]))
					if e.def.has("minions"):
						k.minion = true
						k.xp = 0.0
						k.gold = 0.0
	act_elites = int(c.get("el", 0))
	for q in c.get("sr", []):
		if int(q[0]) < interacts.size() and str(interacts[int(q[0])].kind) == "salt":
			interacts[int(q[0])]["roll"] = q[1]
	for i in c.get("used", []):
		var ii := int(i)
		if ii >= interacts.size():
			continue
		_mark_used(interacts[ii])
	for o in c.get("orbs", []):
		interacts.append({"pos": Vector2(float(o[0]), float(o[1])), "kind": "orb", "used": false, "t0": time})
	for q in c.get("loot", []):
		if DB.items.has(str(q[0])):
			loot_put(str(q[0]), Vector2(float(q[1]), float(q[2])), Vector2(float(q[1]), float(q[2])), str(q[3]))
	mid_dead = bool(c.get("mid", false))
	found_camp = bool(c.get("fc", false))
	found_shop = bool(c.get("fs", false))
	camp_uses = int(c.get("cu", 0))
	shop_uses = int(c.get("su", 0))
	_all_clear = bool(c.get("clr", false))
	if mid_dead and not gate.is_empty() and not gate.open:   # 관문은 연출 없이 열어 둬요
		gate.open = true
		(gate.body as Node).queue_free()
		for q in gate.cells:
			dungeon.astar.set_point_solid(q, false)
		dungeon.bars.clear()
	player.lv = int(c.lv)
	player.xp = float(c.xp)
	player.gold = c.gold
	player.pots = c.pots.duplicate()
	player.stones = int(c.get("stones", 0))
	player.calc()
	player.hp = maxf(1.0, player.stats.hp * float(c.get("hp", 1.0)))
	player.mp = player.stats.mp * float(c.get("mp", 1.0))
	for i in mini(mercs.size(), Game.mercs.size()):   # 용병 마나도 나갈 때 그대로
		mercs[i].calc()
		mercs[i].mp = float(mercs[i].stats.mp) * clampf(float(Game.mercs[i].get("mpf", 1.0)), 0.0, 1.0)
	var to := dungeon.settle(Vector2(float(c.x), float(c.y)), 18.0)   # 언덕 모양이 바뀐 판이면 벽 속일 수 있어서 가까운 빈 자리로
	if dungeon.walkable(to):
		player.position = to
		player.reset_physics_interpolation()
		for m in mercs:
			m.place_near_player()
	var sv: Array = c.get("seen", [])   # 밝혀 둔 지도도 그대로 (맵 크기가 바뀐 판이면 새로 밝혀요)
	if sv.size() == 3 and int(sv[0]) == dungeon.w and int(sv[1]) == seen.size():
		var b := Marshalls.base64_to_raw(str(sv[2])).decompress(seen.size(), FileAccess.COMPRESSION_DEFLATE)
		if b.size() == seen.size():
			seen = b
			if fog != null:
				fog.remember(b)
	_tp_hint()
	player.buff["inv"] = 2.0   # 몬스터 옆에서 이어질 수 있어서 처음 2초는 무적
	log_msg("저장한 곳부터 이어서 합니다.", Color(0.6, 1, 0.7))
	var pb: Dictionary = c.get("boon", {})
	if not pb.is_empty():
		var cards: Array = DB.boons.filter(func(b): return str(b.id) in pb.ids)
		if not cards.is_empty():
			hud.show_boons.call_deferred(str(pb.why), Callable(), cards)


## 이미 쓴 상자·제단·모닥불로 표시 (보상·연출 없이)
func _mark_used(a: Dictionary) -> void:
	match str(a.kind):
		"chest":
			a.used = true
			a.st = 2
			(a.node as Node2D).queue_redraw()
		"corpse":
			a.node.empty()
		"hearth":
			a.spent = true
		"shrine":   # 부활의 성소는 몇 번이든 쓸 수 있어요
			pass
		_:
			a.used = true
			if a.has("cry") and is_instance_valid(a.cry):
				(a.cry as Node2D).modulate = Color(0.45, 0.42, 0.4)


func _cp_tick() -> void:
	if hud == null or player == null or Net.online:
		return
	if not in_town and field != null:
		var fight := not seal.is_empty()
		for q in _seal_rooms():
			if q[2] != null and is_instance_valid(q[2]) and not q[2].dead and player.position.distance_to(dungeon.fpos(Vector2(q[1].cx, q[1].cy))) < float(q[1].R) * (1.45 if q[1].sq else 1.05):
				fight = true
		if not fight and player.air == null:   # 짚라인·뛰어내리는 중에는 땅 위 마지막 자리로
			_cp_pos = player.position
	if time - _auto_last > AUTO_T:
		autosave()
	var so: bool = hud.shop.visible
	if _shop_was_open and not so and not in_town:
		save_cp("상점")
	_shop_was_open = so


const BUFFH := ["glad", "barb", "pal", "bard", "sni", "trk", "gun", "pri"]
const HEALH := ["pri", "pal", "bard", "nec"]

func salt_roll() -> Dictionary:
	var t := ["sk", "atk"]
	var eq: Array = Meta.equipped()
	var core := str(Meta.data.get("core", ""))
	var has_r := func(id: String) -> bool: return id in eq or core == id or str(Meta.data.get("own", "")) == id
	if Game.hero in BUFFH or has_r.call("buffp") or has_r.call("c_holy") or has_r.call("c_bard"):
		t.append("buff")
	if Game.hero in HEALH or has_r.call("healp") or has_r.call("shieldp") or has_r.call("c_holy") or has_r.call("feast") or has_r.call("vital"):
		t.append("heal")
	if [0, 1, 2, 3].any(func(i): return Game.is_move_sk(i)):
		t.append("mcd")
	if player.pas in ["blood", "range", "rapid"]:
		t.append("pas")
	var k: String = t[randi() % t.size()]
	var pc := (3 + randi() % 13) / 100.0
	if k == "buff":
		return {"k": k, "v": (3 + randi() % 13) / 10.0}
	if k == "sk":
		var at := [0, 1, 2, 3].filter(func(i):
			var d: Dictionary = player.skill_def(i)
			return float(d.get("b", 0)) > 0 or float(d.get("sc", 0)) > 0)
		return {"k": k, "i": at[randi() % at.size()] if not at.is_empty() else 0, "v": pc}
	return {"k": k, "v": pc}


func salt_txt(r: Dictionary) -> Array:
	var p2 := func(x: float) -> String: return "%d%%" % int(round(x * 100))
	match str(r.k):
		"sk":
			var i := int(r.i)
			return ["공격 스킬 피해 증가", "%s %s 피해 +%s" % ["QWER"[i], player.skill_def(i).get("n", ""), p2.call(r.v)]]
		"buff": return ["버프 지속시간 증가", "버프 스킬 지속시간 +%.1f초" % float(r.v)]
		"heal": return ["회복량·보호막 증가", "회복량·보호막 +" + p2.call(r.v)]
		"mcd": return ["이동기 재사용 대기시간 감소", "이동 스킬 재사용 대기시간 -" + p2.call(r.v)]
		"pas": return ["패시브 효율 증가", "패시브 효과 +" + p2.call(r.v)]
	return ["기본 공격 피해 증가", "기본 공격 피해 +" + p2.call(r.v)]


func _use_salt(a: Dictionary, remote := false) -> void:
	if not a.has("roll"):
		a["roll"] = salt_roll()
		autosave()
	var tx := salt_txt(a.roll)
	hud.show_salt(tx[0], tx[1], player.stones, func():
		var r: Dictionary = a.roll
		if Game.salt.is_empty():
			Game.salt = Game.salt_blank()
		if str(r.k) == "sk":
			Game.salt.sk[int(r.i)] = float(Game.salt.sk[int(r.i)]) + float(r.v)
		else:
			Game.salt[r.k] = float(Game.salt.get(r.k, 0.0)) + float(r.v)
		a.used = true
		a.erase("roll")
		if not remote:
			Net.wev("salt", [interacts.find(a)])
		player.calc()
		log_msg("스킬 강화 제단: " + tx[1], Color(0.56, 0.89, 1))
		Sfx.play("altar")
		FX.ring(fx_layer, a.pos, 70, Color(0.56, 0.89, 1), 0.5)
		FX.burst(fx_layer, a.pos + Vector2(0, -30), Color(0.56, 0.89, 1), 26, 260)
		autosave()
		if a.has("cry"):
			(a.cry as Sprite2D).modulate = Color(0.35, 0.35, 0.4),
	func():
		if player.stones < 1:
			return
		player.stones -= 1
		a["roll"] = salt_roll()
		autosave()
		_use_salt(a, remote))


# ------------------------------------------------------------------ 함정 (웹판 buildHaz · hazTick)
## 막마다 기본 함정 1종: 1막 거미줄(둔화) · 2막 창살 함정(1.2초 기절 + 최대 체력 40%, 8초 뒤 다시 장전)
## 3막 용암(0.5초마다 최대 체력 10%) · 4막 모래폭풍 · 5막 눈보라 (돌아다니며 0.5초마다 2.5% + 둔화)
## 5번째 에피소드는 기본 함정 2번 + 다른 함정 1종. 방마다 35%는 함정 없음.
var haz: Array = []
var lavas: Array = []   # haz 가운데 용암만 (용병 길 비키기·물건 자리 고르기)
var _haz_fx: Node2D = null
const HAZ_BASE := {"cave": "web", "castle": "trap", "hell": "lava", "desert": "storm", "ice": "bliz"}

func _build_haz() -> void:
	var base: String = HAZ_BASE.get(str(act_def.get("decor", "")), "")
	if base == "":
		return
	var kinds := [base]
	if Game.ep == 4:
		var others := ["web", "trap", "lava", "storm"].filter(func(k): return k != base)
		kinds = [base, base, others[(Game.act * 7) % others.size()]]
	if base == "lava":   # 3막: 예전에 벽처럼 막던 큰 용암 자리 → 길을 막지 않는 크기의 밟는 용암
		for ri in range(1, field.rooms.size()):
			var rm: Dictionary = field.rooms[ri]
			var rng := RandomNumberGenerator.new()
			rng.seed = absi(int(rm.cx) * 17 + int(rm.cy) * 5) + Game.run_seed + 31
			for lv in rm.get("lavas", []):
				_put_lava(rng, dungeon.fpos(Vector2(rm.cx, rm.cy)), dungeon.fpos(Vector2(lv.x, lv.y)), clampf(float(lv.r) * 0.6, 70.0, 130.0))
	for kind in kinds:
		for ri in field.rooms.size():
			var rm: Dictionary = field.rooms[ri]
			if ri == 0 or rm.get("safe", false) or rm.get("boss", false) or rm.get("midb", false) or rm.get("camp", false) or rm.get("shop", false):
				continue
			var rng := RandomNumberGenerator.new()
			rng.seed = absi(int(rm.cx) * 13 + int(rm.cy) * 7 + Game.act * 101) + Game.run_seed + 7 + kind.length() * 991 + haz.size() * 31
			if rng.randf() < 0.35:
				continue
			var c := dungeon.fpos(Vector2(rm.cx, rm.cy))
			var spot := func(min_d: float) -> Vector2:
				for t in 30:
					var p: Vector2 = c + Vector2.from_angle(rng.randf() * TAU) * (min_d + rng.randf() * (560.0 - min_d))
					if _open_spot(p, 40) and dungeon.even(p, 110.0) and not interacts.any(func(q): return q.pos.distance_to(p) < 120) and (camp_fire == Vector2.INF or camp_fire.distance_to(p) > 300):
						return p
				return Vector2.INF
			match kind:
				"web":
					var n := 1 + int(rng.randf() * 1.8)
					for j in n:
						var p: Vector2 = spot.call(200.0)
						if p != Vector2.INF:
							haz.append({"k": kind, "pos": p, "r": 75.0 + rng.randf() * 40.0, "a": rng.randf() * 6.0})
				"lava":
					var n := 1 + int(rng.randf() * 1.6)
					for j in n:
						_put_lava(rng, c, spot.call(200.0), 70.0 + rng.randf() * 50.0)
				"trap":
					var n := 1 + int(rng.randf() * 2.0)
					for j in n:
						var p: Vector2 = spot.call(180.0)
						if p != Vector2.INF:
							haz.append({"k": "bars", "pos": p, "r": 44.0, "arm": true, "ft": -99.0})
				_:
					if rng.randf() < 0.6:
						var p: Vector2 = spot.call(150.0)
						if p != Vector2.INF:
							haz.append({"k": kind, "pos": p, "home": p, "r": 150.0 if kind == "bliz" else 160.0, "ph": rng.randf() * TAU})
	if haz.is_empty():
		return
	_haz_fx = Node2D.new()
	_haz_fx.z_index = -5
	_haz_fx.draw.connect(_draw_haz)
	add_child(_haz_fx)


## 용암 놓기: 둘레 80px 이 모두 바닥이고 다른 용암·물건과 떨어진 자리만. 그래서 용암이 길을 막는 일이 없어요 (늘 옆으로 돌아갈 수 있어요)
## p0 자리가 안 되면 조금 줄여 보고, 그래도 안 되면 같은 방의 다른 자리를 찾아요
func _put_lava(rng: RandomNumberGenerator, c: Vector2, p0: Vector2, r: float) -> void:
	for t in 24:
		var p := p0 if t < 2 and p0 != Vector2.INF else c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(200.0, 600.0)
		var rr := r if t % 2 == 0 else 70.0
		if _lava_ok(p, rr):
			var h := {"k": "lava", "pos": p, "r": rr, "a": rng.randf() * 6.0}
			haz.append(h)
			lavas.append(h)
			var m := MeshInstance2D.new()
			var q := QuadMesh.new()
			q.size = Vector2(rr * 2.5 + 80.0, rr * 2.1 + 80.0)
			m.mesh = q
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://shaders/lava_pool.gdshader")
			mat.set_shader_parameter("r", rr)
			mat.set_shader_parameter("a", h.a)
			m.material = mat
			m.position = p
			m.z_index = -5
			add_child(m)
			return


func _lava_ok(p: Vector2, r: float) -> bool:
	for o in lavas:
		if o.pos.distance_to(p) < float(o.r) + r + 120.0:
			return false
	if interacts.any(func(q): return q.pos.distance_to(p) < r + 80.0) or (camp_fire != Vector2.INF and camp_fire.distance_to(p) < r + 230.0):
		return false
	for k in [0.0, 0.5, 1.0]:
		for i in 16:
			if not dungeon.is_floor(dungeon.cell_of(p + Vector2.from_angle(TAU * i / 16.0) * (r * 1.15 + 80.0) * k)):
				return false
	return dungeon.even(p, r * 1.2 + 20.0)


## 용암 테두리 반지름 (울퉁불퉁한 모양). shaders/lava_pool.gdshader 의 edge() 와 같은 식이에요
func lava_edge(h: Dictionary, q: Vector2) -> float:
	var t := q.angle()
	var a: float = h.a
	return float(h.r) * (1.0 + 0.09 * sin(2.0 * t + a) + 0.07 * sin(3.0 * t + 2.3 * a) + 0.05 * sin(5.0 * t + 1.7 * a))


## 이 자리가 용암 위인지 (m = 여유)
func in_lava(p: Vector2, m := 0.0) -> bool:
	for h in lavas:
		var q := Vector2(p.x - h.pos.x, (p.y - h.pos.y) * 1.2)
		if absf(q.x) < 200.0 and q.length() < lava_edge(h, q) + m:
			return true
	return false


## 용병이 용암을 피해 걷는 방향: 안에 있으면 가장 가까운 밖으로, 앞에 있으면 가까운 쪽 옆으로 돌아가요
func lava_steer(p: Vector2, dir: Vector2, to: Vector2) -> Vector2:
	for h in lavas:
		var v: Vector2 = h.pos - p
		var R: float = float(h.r) * 1.21 + 16.0
		var L := v.length()
		if L > R + 260.0 or L < 1.0 or _haz_in(h, to):
			continue
		if L < R:   # 안쪽이거나 바로 옆: 밖으로 밀면서 돌아요
			if dir.dot(v) <= 0.0:
				continue
			var side := v.orthogonal().normalized()
			if side.dot(dir) < 0.0:
				side = -side
			return (side - v / L * (1.0 - L / R) * 3.0).normalized()
		var along := v.dot(dir)
		if along <= 0.0 or along - R > p.distance_to(to) or absf(v.cross(dir)) >= R:
			continue
		var ang := asin(clampf(R / L, 0.0, 1.0))   # 테두리에 닿는 방향 둘 중 덜 꺾는 쪽
		var d1 := (v / L).rotated(ang)
		var d2 := (v / L).rotated(-ang)
		return d1 if d1.dot(dir) >= d2.dot(dir) else d2
	return dir


## 함정 안인지 (웹판 hazIn: 세로는 조금 납작)
func _haz_in(h: Dictionary, p: Vector2) -> bool:
	var d: Vector2 = p - h.pos
	if h.k == "lava":
		var q := Vector2(d.x, d.y * 1.2)
		return q.length() < lava_edge(h, q)
	return Vector2(d.x, d.y * 1.2).length() < float(h.r)


func _haz_tick(dt: float) -> void:
	if haz.is_empty() or player == null:
		return
	_haz_fx.queue_redraw()
	for h in haz:
		if h.k == "storm" or h.k == "bliz":   # 천천히 돌아다녀요
			h.pos = h.home + Vector2(cos(time * 0.33 + h.ph) * 200.0, sin(time * 0.26 + h.ph * 1.3) * 150.0)
		if h.k == "bars":
			if not h.arm and time - float(h.ft) > 8.0:
				h.arm = true
			if h.arm and not player.dead and player.position.distance_to(h.pos) < float(h.r):
				h.arm = false
				h.ft = time
				player.buff["stun"] = 1.2
				player.path = PackedVector2Array()
				if not player.buff.has("inv"):
					var v: float = float(player.stats.hp) * 0.4
					player.lose_hp(v)
					FX.text_at(fx_layer, player.position + Vector2(0, -30), str(int(round(v))), Color(1, 0.54, 0.48), 14)
				FX.text_at(fx_layer, player.position + Vector2(0, -52), "창살 함정!", Color(1, 0.82, 0.48), 15)
				shake(4.0)
			continue
		var ts: Array = [player]
		ts.append_array(mercs)
		for o in ts:
			if not is_instance_valid(o) or o.dead or not _haz_in(h, o.position):
				continue
			if h.k != "lava" and o == player:
				player.buff["hazslow"] = 0.15
			if h.k == "bliz" and o == player:   # 눈보라 안: 추위 +5/초
				player.cold += 5.0 * dt
			if h.k == "lava" or h.k == "storm" or h.k == "bliz":
				var hz: float = float(o.get_meta("hzT", 0.0)) - dt
				if hz <= 0.0:
					hz = 0.5
					var pc := 0.1 if h.k == "lava" else 0.025
					if o == player:
						if not player.buff.has("inv"):
							var v: float = float(player.stats.hp) * pc
							player.lose_hp(v)
							FX.text_at(fx_layer, player.position + Vector2(0, -30), str(int(round(v))), Color(1, 0.48, 0.23) if h.k == "lava" else Color(0.88, 0.82, 0.63), 12)
					else:
						o.take_hit(float(o.stats.hp) * pc, true, null)
				o.set_meta("hzT", hz)


## 함정 그림
func _draw_haz() -> void:
	var c := _haz_fx
	for h in haz:
		var p: Vector2 = h.pos
		var r: float = h.r
		match str(h.k):
			"web":
				c.draw_set_transform(p, 0, Vector2(1, 0.8))
				c.draw_circle(Vector2.ZERO, r, Color(0.86, 0.86, 0.9, 0.06))
				for i in 8:
					var a: float = h.a + i * 0.785
					c.draw_line(Vector2.ZERO, Vector2.from_angle(a) * r, Color(0.9, 0.9, 0.94, 0.45), 1.5)
				for k in range(1, 5):
					var pts := PackedVector2Array()
					for i in 9:
						pts.append(Vector2.from_angle(h.a + i * 0.785) * r * k / 4.3)
					c.draw_polyline(pts, Color(0.9, 0.9, 0.94, 0.45), 1.5)
			"bars":
				c.draw_set_transform(p)
				c.draw_rect(Rect2(-r, -r * 0.7, r * 2, r * 1.4), Color(0.12, 0.1, 0.1, 0.65))
				c.draw_rect(Rect2(-r, -r * 0.7, r * 2, r * 1.4), Color(0.45, 0.4, 0.36, 0.8), false, 2.0)
				for i in 5:
					var x: float = -r + (i + 0.5) * r * 2 / 5.0
					if h.arm:
						c.draw_circle(Vector2(x, 0), 3.5, Color(0.6, 0.56, 0.5))
					else:   # 튀어나온 창살
						c.draw_line(Vector2(x, r * 0.4), Vector2(x, -r * 0.9), Color(0.75, 0.72, 0.68), 3.0)
			"storm", "bliz":
				c.draw_set_transform(p, 0, Vector2(1, 0.83))
				var col := Color(0.88, 0.76, 0.5) if h.k == "storm" else Color(0.88, 0.95, 1)
				c.draw_circle(Vector2.ZERO, r, Color(col.r, col.g, col.b, 0.12))
				for i in 3:
					var a := time * (1.6 + i * 0.4) + i * 2.1
					c.draw_arc(Vector2.ZERO, r * (0.45 + i * 0.2), a, a + 2.4, 18, Color(col.r, col.g, col.b, 0.45), 3.0)
		c.draw_set_transform(Vector2.ZERO)


# ------------------------------------------------------------------ 5막 추위 · 모닥불 (웹판 buildHearths · coldTick)
## 추위: 1초에 1씩 차오르고, 맞으면 +10 (같은 적은 0.5초에 한 번), 눈보라 안에서 +5/초.
## 100이 되면 0.7초 얼어붙어요 (기절). 켜진 모닥불 200 안에서는 1초에 25씩 내려가요.
## 모닥불: 시작 방 + 무작위 방 4곳 + 보스 방 양쪽 2곳. 꺼진 불 앞에서 G로 피워요.
## 한 번 켜면 30초(보스 방은 15초) 동안 타고 꺼져요. 모닥불 하나는 한 번만 켤 수 있어요 (spent).
## 진화 엘퀴네스의 '마지막 불씨'(ember)만 여러 번 켤 수 있어요.
## 5막에서는 이동 속도 15% 감소.
const HEARTH_R := 200.0
const HEARTH_T := 30.0
const HEARTH_T_BOSS := 15.0
var hearths: Array = []      # interacts 안의 모닥불 (kind "hearth", used = 켜졌는지)
var _hearth_fx: Node2D = null

func cold_map() -> bool:
	return not in_town and bool(act_def.get("cold", false))


func _build_hearths() -> void:
	if not cold_map():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = Game.run_seed + Game.act * 31 + 5
	var rs: Array = field.rooms.filter(func(r): return not r.get("boss", false) and not r.get("midb", false) and not r.get("camp", false) and not r.get("shop", false))
	if rs.is_empty():
		return
	var rest: Array = rs.slice(1)
	for i in range(rest.size() - 1, 0, -1):   # 섞기 (원정마다 같은 자리)
		var j := rng.randi_range(0, i)
		var tmp = rest[i]
		rest[i] = rest[j]
		rest[j] = tmp
	var pick: Array = [rs[0]] + rest.slice(0, 4)
	var spots: Array = []
	for rm in pick:
		var p := dungeon.fpos(Vector2(float(rm.cx) + (140.0 if rm == rs[0] else 0.0), rm.cy))
		if not dungeon.walkable(p):
			p = dungeon.fpos(Vector2(rm.cx, rm.cy))
		spots.append(p)
	var br = field.br
	var nb := spots.size()
	if br != null and not br.is_empty():
		for sx in [-1.0, 1.0]:
			spots.append(dungeon.fpos(Vector2(float(br.cx) + sx * float(br.R) * 0.55, float(br.cy) + float(br.R) * 0.25)))
	for i in spots.size():
		var p: Vector2 = spots[i]
		var h := {"kind": "hearth", "pos": p, "used": false, "spent": false, "t": 0.0, "boss": i >= nb}
		interacts.append(h)
		hearths.append(h)
	_hearth_fx = Node2D.new()
	_hearth_fx.z_index = -1
	_hearth_fx.draw.connect(_draw_hearths)
	ent_layer.add_child(_hearth_fx)


func _light_hearth(h: Dictionary) -> void:
	h.used = true
	h["t"] = HEARTH_T_BOSS if (h.get("boss", false) or h.get("ember", false)) else HEARTH_T
	if not h.get("ember", false):
		h["spent"] = true   # 한 번만 켤 수 있어요
	Net.wev("hlit", [hearths.find(h)])
	autosave()
	FX.burst(fx_layer, h.pos + Vector2(0, -10), Color(1, 0.7, 0.28), 30, 220)
	FX.ring(fx_layer, h.pos, HEARTH_R, Color(1, 0.81, 0.54), 0.6)
	log_msg("모닥불을 피웠습니다. %d초 동안 곁에 있으면 추위가 가십니다. (다시 켤 수 없습니다)" % int(h.t) if not h.get("ember", false) else "마지막 불씨를 피웠습니다! (%d초)" % int(h.t), Color(1, 0.81, 0.42))


## 엘퀴네스 체력 50%: 모든 모닥불이 꺼져요 (다시 피울 수 있어요)
func hearths_out() -> void:
	Net.wev("hout", [])
	for h in hearths:
		if h.used:
			h.used = false
			FX.burst(fx_layer, h.pos + Vector2(0, -10), Color(0.75, 0.91, 1), 16, 160)


func warm_at(p: Vector2) -> bool:
	for h in hearths:
		if h.used and p.distance_to(h.pos) < HEARTH_R:
			return true
	return camp_fire != Vector2.INF and p.distance_to(camp_fire) < HEARTH_R


func _cold_tick(dt: float) -> void:
	if player == null:
		return
	player.frz = maxf(0.0, player.frz - dt)
	if not cold_map() or player.dead:
		player.cold = 0.0
		return
	if _hearth_fx:
		_hearth_fx.queue_redraw()
	for h in hearths:   # 켜진 모닥불: 시간이 다 되면 꺼져요
		if h.used:
			h.t = float(h.get("t", 0.0)) - dt
			if h.t <= 0.0:
				h.used = false
				FX.burst(fx_layer, h.pos + Vector2(0, -10), Color(0.6, 0.6, 0.65), 14, 120)
				if player.position.distance_to(h.pos) < HEARTH_R * 1.5:
					log_msg("모닥불이 다 타서 꺼졌습니다.", Color(0.7, 0.75, 0.85))
	player.cold = maxf(0.0, player.cold + (-25.0 if warm_at(player.position) else 1.0) * dt)
	if player.cold >= 100.0:
		player.cold = 0.0
		player.buff["stun"] = maxf(float(player.buff.get("stun", 0.0)), 0.7)
		player.frz = 0.7
		player.path = PackedVector2Array()
		FX.text_at(fx_layer, player.position + Vector2(0, -56), "추위에 얼어붙음!", Color(0.75, 0.91, 1), 18)
		FX.ring(fx_layer, player.position, 46, Color(0.85, 0.95, 1), 0.5)


## 모닥불 그림: 돌 테두리 + 푸른 표시 고리 / 켜지면 불꽃과 따뜻한 빛 (200)
func _draw_hearths() -> void:
	var c := _hearth_fx
	for h in hearths:
		var p: Vector2 = h.pos
		c.draw_set_transform(p, 0, Vector2(1, 0.5))
		if h.used:
			c.draw_circle(Vector2.ZERO, HEARTH_R, Color(1, 0.59, 0.24, 0.08))
			var mx: float = HEARTH_T_BOSS if (h.get("boss", false) or h.get("ember", false)) else HEARTH_T
			c.draw_arc(Vector2.ZERO, 62, -PI / 2, -PI / 2 + TAU * clampf(float(h.get("t", 0.0)) / mx, 0.0, 1.0), 40, Color(1, 0.75, 0.35, 0.7), 4.0)   # 남은 시간
		elif h.get("lock", false):
			c.draw_arc(Vector2.ZERO, 62, 0, TAU, 40, Color(0.6, 0.85, 1, 0.5), 2.0)
		elif not h.get("spent", false):
			c.draw_arc(Vector2.ZERO, 62, 0, TAU, 40, Color(0.55, 0.86, 1, 0.25 + sin(time * 2.0) * 0.1), 3.0)
		c.draw_circle(Vector2.ZERO, 40, Color(0, 0, 0, 0.3))
		for k in 10:
			var a := k * 0.628
			c.draw_circle(Vector2(cos(a), sin(a)) * 44, 9, Color(0.48, 0.52, 0.58) if k % 2 else Color(0.37, 0.41, 0.47))
		c.draw_set_transform(p)
		var burnt: bool = h.get("spent", false) and not h.used   # 다 탄 장작: 검게
		c.draw_line(Vector2(-16, 2), Vector2(16, -4), Color(0.12, 0.11, 0.11) if burnt else Color(0.35, 0.23, 0.13), 6)
		c.draw_line(Vector2(-16, -4), Vector2(16, 2), Color(0.1, 0.1, 0.1) if burnt else Color(0.3, 0.2, 0.12), 6)
		if h.used:
			for i in 6:
				var k2 := time * 6.0 + i * 1.7 + p.x
				var r := 12.0 + sin(k2) * 4.0
				c.draw_circle(Vector2(sin(k2 * 0.7) * 7, -8 - i * 5), r * (1.0 - i * 0.13), Color(1, 0.45 + i * 0.08, 0.15, 0.6))
	c.draw_set_transform(Vector2.ZERO)


# ------------------------------------------------------------------ 바닥 아이템 (어비스 원정, scripts/loot.gd)
## interacts 와 따로 둬요: 멀티에서 interacts 는 번호로 서로 맞춰서, 사람마다 다른 때 끼어들면 안 돼요
var loots: Array = []
var _loot_done := {}         # 이미 누가 가져간 이름표 (늦게 온 소식이 다시 만들지 않게)


func loot_put(id: String, at: Vector2, from: Vector2, lid: String) -> void:
	if _loot_done.has(lid) or loots.any(func(q): return str(q.lid) == lid):
		return
	loots.append(preload("res://scripts/loot.gd").make(self, id, at, from, lid))


## 놓을 자리: p 둘레에서 벽이 없고 다른 아이템과 겹치지 않는 곳
func loot_spot(p: Vector2) -> Vector2:
	for r in [0.0, 66.0, 96.0, 128.0]:
		for k in (1 if r == 0.0 else 8):
			var q: Vector2 = p + Vector2.from_angle(k * TAU / 8.0 + 0.6) * r * Vector2(1, 0.8)
			if _open_spot(q, 16) and not loots.any(func(z): return absf(z.pos.x - q.x) < 88.0 and absf(z.pos.y - q.y) < 44.0):
				return q
	return dungeon.settle(p, 14.0)


## 가방에서 버리기. 못 버리면 false
func loot_drop(k: int) -> bool:
	if Game.mode != "abyss" or k < 0 or k >= Game.inv.size() or player.dead or Game.fate:
		return false
	if in_town and not Net.online:
		log_msg("마을 바닥에는 놓지 않습니다. 대장간에서 팔 수 있습니다.", Color(1, 0.7, 0.54))
		return false
	var id := str(Game.inv[k])
	Game.inv.remove_at(k)
	Game.rewear()
	player.calc()
	var at := loot_spot(player.position + Vector2.from_angle(player.move_a) * 72.0)
	var lid := "%d_%d" % [Net.me, Time.get_ticks_usec()]
	loot_put(id, at, player.position + Vector2(0, -20), lid)
	Net.wev("lput", [id, at, player.position + Vector2(0, -20), lid, true])
	Sfx.play("ui_click")
	log_msg("%s을(를) 내려놓았습니다. 이 막을 떠나면 사라집니다." % DB.items[id].n, Color(0.85, 0.8, 0.7))
	autosave()
	return true


## 누가 주웠는지 정하는 컴퓨터: 방장. 방장이 다른 곳에 있으면 여기 있는 사람 중 번호가 가장 작은 사람
func loot_judge() -> int:
	if Net.is_host or not Net.online:
		return Net.me
	var m := Net.me
	for id in others:
		if is_instance_valid(others[id]) and others[id].visible:
			if int(id) == Net.host_id:
				return Net.host_id
			m = mini(m, int(id))
	return m


func loot_grant(lid: String, peer: int, id: String) -> void:
	if _loot_done.has(lid):   # 이미 다른 사람이 가져감
		Net.wev("lgot", [lid, 0, id], peer)
		return
	for q in loots:
		if str(q.lid) == lid:
			id = str(q.node.id)
	Net.wev("lgot", [lid, peer, id])
	loot_end(lid, peer, id)


func loot_end(lid: String, peer: int, id: String) -> void:
	_loot_done[lid] = true
	for q in loots.duplicate():
		if str(q.lid) == lid:
			loots.erase(q)
			q.used = true
			(q.node as Node).queue_free()
			FX.burst(fx_layer, q.pos + Vector2(0, -16), preload("res://scripts/loot.gd").GLOW[int(DB.items[id].t)], 8, 110)
	if peer == Net.me:
		if Game.can_take(id) == "":
			loot_take(id)
		else:   # 그새 칸이 찼으면 다시 내려놓아요
			var at := loot_spot(player.position + Vector2(0, 40))
			var l2 := "%d_%d" % [Net.me, Time.get_ticks_usec()]
			loot_put(id, at, player.position, l2)
			Net.wev("lput", [id, at, player.position, l2, false])
	elif peer != 0:
		log_msg("%s님이 %s을(를) 주웠습니다." % [str(Net.roster.get(peer, {}).get("n", "동료")), DB.items[id].n], Color(0.6, 0.85, 1))


## 내 가방에 넣기: 소리·칸 반짝임·카드
func loot_take(id: String) -> void:
	Game.take(id)
	player.calc()
	Sfx.play("buy")
	var on: bool = Game.inv.size() <= Game.EQ_MAX
	hud.inv_new = [Game.inv.size() - 1, Time.get_ticks_msec()]
	var k = preload("res://scripts/loot.gd").Card.new()
	k.id = id
	k.shop = hud.shop
	k.note = "장착했습니다" if on else "가방에 넣었습니다" + ("" if Game.touch else "  (가방 I)")
	add_child(k)
	autosave()


## 나중에 들어온 동료에게 바닥 아이템을 알려 줘요
func loot_sync(peer: int) -> void:
	if loot_judge() == Net.me:
		for q in loots:
			Net.wev("lput", [q.node.id, q.pos, q.pos, q.lid, false], peer)


# ------------------------------------------------------------------ 멀티: 장면 안 사건 (Net.wev)
## hlit 모닥불 켜짐 · hout 모닥불 모두 꺼짐 · chest 상자 열림 · ez 보스 경고 장판(그림)
## st 상태 이상 (방장 몬스터가 내 캐릭터에게: slow·stun·poison·cold) · jail 얼음 감옥에 갇힘
func net_wev(kind: String, a: Array, peer: int) -> void:
	match kind:
		"hlit":
			var i := int(a[0])
			if i >= 0 and i < hearths.size() and not hearths[i].used:
				_light_hearth(hearths[i])
		"hout":
			hearths_out()
		"chest":
			var i := int(a[0])
			if i >= 0 and i < interacts.size() and interacts[i].kind == "chest" and not interacts[i].used:
				_open_chest(interacts[i], true)
		"ez":
			EZone.from_net(self, a)
		"rez":   # 동료가 부활의 성소를 씀 → 쓰러진 나·내 용병이 되살아나요
			_use_shrine(true)
		"alt":   # 동료가 축복의 제단·정수를 씀 → 나도
			var i := int(a[0])
			if i >= 0 and i < interacts.size() and str(interacts[i].kind) == str(a[1]):
				_use_altar(interacts[i], true)
		"salt":   # 동료가 스킬 강화 제단을 씀 → 나도 내 강화를 하나 골라요
			var i := int(a[0])
			if i >= 0 and i < interacts.size() and str(interacts[i].kind) == "salt" and not interacts[i].used:
				log_msg("동료가 스킬 강화 제단을 활성화했습니다. 강화 효과를 하나 받습니다", Color(0.56, 0.89, 1))
				_use_salt(interacts[i], true)
		"cdig":   # 동료가 시체를 뒤짐 (어비스 원정)
			var i := int(a[0])
			if i >= 0 and i < interacts.size() and str(interacts[i].kind) == "corpse" and not interacts[i].used:
				interacts[i].node.drop = {"t": int(a[1]), "id": str(a[2]), "g": int(a[3])}
				interacts[i].node.dig()
		"lput":   # 동료가 아이템을 내려놓음
			if DB.items.has(str(a[0])):
				loot_put(str(a[0]), a[1], a[2], str(a[3]))
				if bool(a[4]):
					log_msg("%s님이 %s을(를) 내려놓았습니다." % [str(Net.roster.get(peer, {}).get("n", "동료")), DB.items[str(a[0])].n], Color(0.6, 0.85, 1))
		"lask":   # 동료가 바닥 아이템을 주우려 함 → 내가 판정 (받는 동안에는 답을 못 보내서 한 박자 뒤에: Net.mute)
			if DB.items.has(str(a[1])):
				loot_grant.call_deferred(str(a[0]), peer, str(a[1]))
		"lgot":   # 판정: 누가 주웠는지
			loot_end.call_deferred(str(a[0]), int(a[1]), str(a[2]))
		"st":
			status_on(player, str(a[0]), float(a[1]))
		"bag":   # 우리 팀 창: 동료의 아이템·장화·골드
			hud.party.got(peer, a)
		"bagq":  # 동료가 팀 창을 보고 있어요 → 내 가방을 알려 줘요
			hud.party.send.call_deferred(peer)
		"myth":   # 동료가 신화 아이템을 완성함 → 모두에게 자랑
			if DB.items.has(str(a[0])):
				var who := str(Net.roster.get(peer, {}).get("n", "동료"))
				var fx: CanvasLayer = load("res://scripts/cheer.gd").new()
				add_child(fx)
				fx.news(str(a[0]), who)
				log_msg("%s님이 신화 아이템 %s을(를) 완성했습니다!" % [who, DB.items[str(a[0])].n], Color(1, 0.55, 0.25))
				if others.has(peer) and is_instance_valid(others[peer]):
					FX.burst(fx_layer, others[peer].position, Color(1, 0.55, 0.25), 30, 260)
		"tready":   # 동료가 막 돌파 축복을 다 고름 (방장이 받아요)
			_town_ready[peer] = true
			_town_check()
		"tgo":   # 방장: 모두 골랐어요 → 5초 뒤 이동 (이동은 방장 포털이 다 함께)
			_town_in_5()
		"seal":   # 다른 사람이 보스·중간보스 방에 들어가 닫힘 → 나도 데려가요
			if seal.is_empty():
				_seal_close(str(a[0]), false)
		"jail":
			var e: Enemy = eid.get(int(a[0]))
			if e and not e.dead:
				e.jail_who = player
				e.jail_t = float(a[1])
				log_msg("얼음 감옥에 갇혔습니다! 감옥을 부수세요", Color(0.62, 0.9, 1))


## 상태 이상 걸기: 내 캐릭터면 바로, 다른 사람 그림자(Ghost)면 그 사람에게 보내요
func status_on(o: Node, kind: String, v: float) -> void:
	if o is Ghost:
		Net.wev("st", [kind, v], o.peer)
		return
	if o != player or player.dead:
		return
	match kind:
		"slow":
			player.buff["hazslow"] = maxf(float(player.buff.get("hazslow", 0.0)), v)
		"root":   # 속박하는 엘리트: v초 동안 못 움직여요 (공격·스킬은 돼요)
			if not player.buff.has("inv"):
				player.buff["root"] = maxf(float(player.buff.get("root", 0.0)), v)
				FX.text_at(fx_layer, player.position + Vector2(0, -70), "속박", Color(0.6, 0.9, 0.6), 13)
		"chill":   # 서리 망령 주변: 이동 속도 -30%
			player.buff["chill"] = maxf(float(player.buff.get("chill", 0.0)), v)
		"stun":
			if not player.buff.has("inv"):
				player.buff["stun"] = maxf(float(player.buff.get("stun", 0.0)), v)
		"poison":
			player.poison(v)
		"cold":
			if cold_map():
				player.cold += v
		"burn":   # 화상: 3초 동안 0.5초마다 피해 (독과 같은 방식)
			player.poison(v)
		"curse":   # 회복 감소: v초 동안 받는 회복 절반
			player.buff["curse"] = maxf(float(player.buff.get("curse", 0.0)), v)
			FX.text_at(fx_layer, player.position + Vector2(0, -70), "회복 감소", Color(0.7, 0.5, 0.9), 13)
		"blind":   # 실명: v초 동안 기본 공격 피해 0
			player.buff["blind"] = maxf(float(player.buff.get("blind", 0.0)), v)
			FX.text_at(fx_layer, player.position + Vector2(0, -70), "실명", Color(0.95, 0.9, 0.6), 13)


## 얼음 감옥 (다른 사람 컴퓨터의 그림자 감옥): 갇힌 동안 내 캐릭터를 감옥 자리에 붙잡아 둬요
func _jail_pin(dt: float) -> void:
	if not Net.online or Net.is_host or player == null:
		return
	for e in _enemy_list:
		if e.key == "iprison" and e.jail_who == player and not e.dead:
			e.jail_t -= dt
			if e.jail_t > 0 and not player.dead:
				player.position = e.position
				player.velocity = Vector2.ZERO
				player.path = PackedVector2Array()
				if player.target == null:
					player.target = e


## 적이 노릴 수 있는 소환수 (해골 궁수·지옥불 정령 — 밴시·포탑은 무적이라 빠져요)
## 몬스터와 탄환이 저마다 물어보므로 한 프레임에 한 번만 모아요. 돌려받은 목록은 고치지 마세요
var _pt_f := -1
var _pt: Array = []
func pet_targets() -> Array:
	var f := Engine.get_physics_frames()
	if f == _pt_f:
		return _pt.filter(func(s): return is_instance_valid(s) and not s.dead) if not _pt.is_empty() else _pt
	_pt_f = f
	_pt = get_tree().get_nodes_in_group("pets").filter(func(s): return is_instance_valid(s) and not s.dead and not s.is_queued_for_deletion())
	return _pt
