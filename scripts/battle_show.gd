extends TextureRect
## 빌드 전투 장면 (영웅 고르기 화면): 고른 빌드가 진짜 몬스터 무리와 싸우는 작은 무대를 바로 돌려요 (영상 파일이 아니에요)
## 실제 게임의 Player·Skills·Enemy·Merc 코드를 그대로 써서 모습과 움직임이 게임과 같아요. 바닥은 막마다 찍어 둔 방 그림이에요
## 쓰는 법: play("ele", "arcane") = Q W E R 을 차례로 · only(2) = E 만 되풀이 · all() = 다시 차례로 · stop() = 멈춤 (아무것도 안 돌아요)

signal cast(i: int)          # 이 스킬이 나갈 차례가 됐어요

const ACT := {"glad": 1, "pal": 1, "barb": 4, "trk": 0, "sni": 2, "gun": 3, "ele": 3, "nec": 0, "pri": 1, "bard": 2}   # 어느 막에서 싸울지
const MOB := [["cspider", "gwar", "huntsp", "silksp", "fangsp"], ["skel", "wraithsol", "ghoul", "skel", "execu"], ["imp", "hound", "flamewar", "sparkrat", "lavabst"], ["scarab", "raider", "rdesert", "dfox", "mummy"], ["fwolf", "frostwar", "snowwea", "fwolf", "fgiant"]]
const HPK := {"glad_great": 1.0, "glad_dual": 0.5, "trk_skill": 0.22, "trk_shot": 0.22, "sni_rifle": 0.15, "sni_mag": 0.5, "pri_holy": 1.3, "pri_judge": 0.4, "nec_magic": 0.3, "nec_summon": 0.35, "barb_berserk": 0.65, "barb_axe": 0.35, "gun_cannon": 0.2, "gun_twin": 0.13, "pal_hammer": 0.5, "pal_guard": 0.9, "bard_harm": 0.9, "bard_dis": 0.4, "ele_elem": 0.4, "ele_arcane": 0.4}   # 빌드마다 몬스터 체력 (스킬에 맞고 쓰러지는 모습이 보이게)
const WAVE2 := {"trk_skill": 0.55, "trk_shot": 0.55, "barb_axe": 0.55, "pal_hammer": 0.7, "nec_summon": 0.6, "nec_magic": 0.8, "ele_arcane": 0.6, "sni_mag": 0.8, "barb_berserk": 0.9}   # 둘째 무리 체력 (궁극기에 시원하게 쓰러지게)
const ALLY := ["pri_holy", "bard_harm", "pal_guard"]   # 아군을 돕는 빌드: 용병 둘이 함께 싸워요
const PLAN := [[0.9, 0], [2.0, 1], [3.1, 2], [4.9, 3]]
const LEN := 8.0
const ONE := [3.0, 3.0, 3.2, 4.4]                     # 한 스킬만 볼 때 한 바퀴 길이
const FIRST := {"nec_summon": {1: 0, 2: 0, 3: 0}, "sni_mag": {3: 2}}   # 먼저 써 두어야 뜻이 보이는 스킬 (해골 → 회복, 포탑 → 폭격)
const VIEW := Vector2(660, 371)                       # 화면에 담는 넓이 (게임 속 거리)
const RUN := ["build", "inv", "boots", "sup", "sk_up", "myth", "augs", "boons", "mercs", "undy", "salt", "kills", "tut"]

var vp: SubViewport
var stage: Stage
var hero := ""
var build := ""
var slot := -1              # 되풀이할 스킬 (-1 = 차례로)
var _keep := {}              # 무대를 돌리는 동안 비워 둔 지난 원정 값


func _init() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp = SubViewport.new()
	vp.disable_3d = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	resized.connect(_fit)


func _ready() -> void:
	texture = vp.get_texture()


func _exit_tree() -> void:
	stop()


## 도트가 깨져 보이지 않게: 화면에 보이는 것보다 두 배 크게 그린 뒤 부드럽게 줄여요 (작은 칸에 바로 그리면 점이 들쭉날쭉 빠져요)
## 휴대폰은 화면이 촘촘해서 보이는 크기 그대로 (뜨거워지지 않게)
static var fine := 2.0
func _fit() -> void:
	var k := 1.0
	if is_inside_tree():
		k = clampf(get_viewport().get_screen_transform().get_scale().x, 1.0, 2.5)
	if not Game.touch:
		k = minf(k * fine, maxf(k, 2400.0 / maxf(1.0, size.x)))
	vp.size = Vector2i((size * k).max(Vector2(64, 36)))
	if stage:
		stage.zoom()


func play(h: String, b: String) -> void:
	hero = h
	build = b
	slot = -1
	_run()


func only(i: int) -> void:
	slot = i
	_run()


func all() -> void:
	slot = -1
	_run()


func stop() -> void:
	if stage:
		stage.queue_free()
		stage = null
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	Sfx.quiet = 0.0
	for k in _keep:
		Game.set(k, _keep[k])
	_keep = {}


func _run() -> void:
	if _keep.is_empty():   # 지난 원정의 아이템·증강이 섞이지 않게 비워 둬요
		for k in RUN:
			_keep[k] = Game.get(k)
	Game.inv = []
	Game.boots = ""
	Game.sup = {"ad": 0, "ap": 0, "hp": 0}
	Game.sk_up = [0, 0, 0, 0]
	Game.myth = ""
	Game.augs = {}
	Game.boons = []
	Game.mercs = []
	Game.undy = true
	Game.salt = Game.salt_blank()
	Game.tut = false
	Game.build = build
	Sfx.quiet = -8.0       # 글을 읽는 화면이라 조금 작게
	if stage:
		stage.queue_free()
	stage = Stage.new()
	stage.own = self
	vp.add_child(stage)
	_fit()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS


## 지금 스킬이 얼마나 지났는지 0~1 (단추 밑의 가는 줄)
func part() -> float:
	return stage.part() if stage else 0.0


static var _grid := {}
static func grid(act: int) -> Array:
	if _grid.is_empty():
		_grid = JSON.parse_string(FileAccess.get_file_as_string("res://data/arena.json"))
	return _grid[str(act + 1)]


## 무대: Player·Enemy·Merc 가 바라는 world 함수만 갖췄어요
class Stage extends Node2D:
	var own: TextureRect
	var id := ""
	var act := 0
	var player: Player
	var dungeon: Floor
	var ent_layer := Node2D.new()
	var proj_layer := Node2D.new()
	var fx_layer := Node2D.new()
	var act_def: Dictionary = {}
	var hud := NoHud.new()        # 채팅 중인 척 → 방향키·Z 가 무대의 영웅을 움직이지 않아요
	var mercs: Array = []
	var others := {}
	var corpses: Array = []
	var lavas: Array = []
	var in_town := false
	var dmg_tag := ""
	var boss_fell := 0.0
	var _list: Array = []
	var _t := 0.0
	var _n := 0
	var _w2 := false
	var _tick := 0
	var _shake := 0.0
	var _cast0 := 0.0
	var _cast1 := 1.0
	var _hp := 10.0
	var _plan: Array = []
	var _len := 8.0
	var _dark := ColorRect.new()
	var cam := Camera2D.new()

	func _ready() -> void:
		id = "%s_%s" % [own.hero, own.build]
		act = ACT[own.hero]
		dungeon = Floor.new()
		dungeon.g = own.grid(act)
		var bg := Sprite2D.new()
		bg.texture = load("res://art/menu/arena_%d.webp" % (act + 1))
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		bg.scale = Vector2.ONE * 553.85 / bg.texture.get_height()   # 게임 속 높이 554 를 담아 찍었어요
		bg.modulate = Color(1.3, 1.3, 1.3) if act == 0 else Color(1.12, 1.12, 1.12)
		add_child(bg)
		ent_layer.y_sort_enabled = true
		for n in [ent_layer, proj_layer, fx_layer]:
			add_child(n)
		player = Player.new()
		player.setup(self, own.hero)
		player.lv = 10
		player.calc()
		player.hp = player.stats.hp
		player.mp = player.stats.mp
		player.position = dungeon.settle(Vector2(-130, 10))
		player.face = 0.0
		ent_layer.add_child(player)
		player.sprite.face = 0.0
		if id in ALLY:
			for i in 2:
				var m := Merc.new()
				m.own_set = false   # 미리 보기에서는 유저가 정한 스킬 설정을 쓰지 않아요
				m.setup(self, ["glad", "trk"][i], i, i)
				m.position = dungeon.settle(player.position + Vector2(60 - 110 * i, 60 - 120 * i))
				ent_layer.add_child(m)
				mercs.append(m)
				m.hp = m.stats.hp * 0.55
		_hp = (6.0 + maxf(float(player.stats.ad), float(player.stats.ap)) * 1.7) * float(HPK.get(id, 1.0))
		if own.slot < 0:
			_plan = PLAN
			_len = LEN
		else:
			_len = ONE[own.slot]
			var f: Dictionary = FIRST.get(id, {})
			if f.has(own.slot):
				_plan = [[0.2, f[own.slot]], [1.3, own.slot]]
				_len += 1.0
			else:
				_plan = [[0.5, own.slot]]
		wave(12 if own.slot < 0 else 10, -1.0, 1.0, 190.0, _hp)
		add_child(cam)
		cam.make_current()
		zoom()
		_dark.color = Color.BLACK
		_dark.size = Vector2(1400, 900)
		_dark.position = -_dark.size / 2.0
		_dark.z_index = 4000
		add_child(_dark)
		own.cast.emit(own.slot if own.slot >= 0 else 0)

	func zoom() -> void:
		var s := Vector2(own.vp.size) / VIEW
		cam.zoom = Vector2.ONE * maxf(s.x, s.y)

	func part() -> float:
		return clampf((_t - _cast0) / maxf(0.1, _cast1 - _cast0), 0.0, 1.0)

	func alive() -> Array:
		return _list.filter(func(e): return is_instance_valid(e) and not e.dead)

	func near() -> Array:
		var l := alive()
		l.sort_custom(func(a, b): return a.position.distance_to(player.position) < b.position.distance_to(player.position))
		return l

	func mid() -> Vector2:   # 가까운 적 무리의 가운데 = 스킬을 겨누는 곳
		var l := near().slice(0, 5)
		if l.is_empty():
			return player.position + Vector2(150, 0)
		var c := Vector2.ZERO
		for e in l:
			c += e.position
		return c / l.size()

	func wave(n: int, a0: float, a1: float, r0: float, hp: float) -> void:
		for i in n:
			var big := i % 6 == 5
			var e := Enemy.new()
			e.setup(self, MOB[act][4 if big else i % 4], 0, 1, act)
			e.position = dungeon.settle(player.position + Vector2.from_angle(lerpf(a0, a1, (i + 0.5) / n)) * (r0 + 70.0 * (i % 3)))
			e.hp = hp * (2.2 if big else 1.0)
			e.mhp = e.hp
			e.xp = 0.0
			e.dmg = minf(e.dmg, 6.0)
			e._packed = true
			e.aggro = true
			ent_layer.add_child(e)
			_list.append(e)

	func _physics_process(dt: float) -> void:
		_t += dt
		_tick += 1
		if _t >= _len:
			own._run.call_deferred()
			set_physics_process(false)
			return
		_dark.color.a = maxf(1.0 - _t / 0.25, (_t - _len + 0.2) / 0.2)
		player.hp = player.stats.hp
		player.mp = player.stats.mp
		for m in mercs:
			m.hp = maxf(m.hp, m.stats.hp * 0.35)
		if _n < _plan.size() and _t >= _plan[_n][0]:
			var i: int = _plan[_n][1]
			_n += 1
			for j in 4:
				player.cd[j] = 0.0
			if i > 0 and alive().size() < 5:   # 보여 줄 적이 모자라지 않게
				wave(6, -0.9, 0.9, 170.0, _hp)
			player.cast(i, mid())
			_cast0 = _t
			_cast1 = _plan[_n][0] if _n < _plan.size() else _len
			own.cast.emit(own.slot if own.slot >= 0 else i)   # 한 스킬만 볼 때는 앞에 깔아 두는 스킬이 나가도 설명은 그대로
		elif _tick % 18 == 0 and (player.target == null or not is_instance_valid(player.target) or player.target.dead):
			var l := near()
			if not l.is_empty():
				player.order_attack(l[0])
		if not _w2 and own.slot < 0 and _t > 4.1:
			_w2 = true
			wave(14, -2.6, 2.6, 210.0, _hp * float(WAVE2.get(id, 1.1)))
		_shake = maxf(0.0, _shake - dt * 24.0)
		var lim := (Vector2(984, 553) - VIEW) / 2.0 - Vector2(6, 6)
		cam.position = cam.position.lerp((player.position * 0.6 + Vector2(40, 0)).clamp(-lim, lim), minf(1.0, dt * 4.0))
		cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * minf(_shake, 5.0)

	func enemies() -> Array:
		return _list

	func pet_targets() -> Array:
		return get_tree().get_nodes_in_group("pets").filter(func(s): return is_instance_valid(s) and not s.dead and not s.is_queued_for_deletion() and s.world == self)

	func on_enemy_dead(e) -> void:
		_list.erase(e)
		if player.target == e:
			player.target = null

	func shake(v: float) -> void:
		_shake = maxf(_shake, v)

	func can_land(p: Vector2) -> bool:
		return dungeon.walkable(p)

	func in_locked_boss(_p: Vector2) -> bool:
		return false

	func in_lava(_p: Vector2, _m := 0.0) -> bool:
		return false

	func lava_steer(_p: Vector2, dir: Vector2, _to: Vector2) -> Vector2:
		return dir

	func _haz_in(_h, _p: Vector2) -> bool:
		return false

	func unseen(_e) -> bool:
		return false

	func room_of(_p: Vector2) -> int:
		return 0

	func cold_map() -> bool:
		return false

	func meter_add(_src, _d) -> void:
		pass

	func status_on(_o, _k: String, _v: float) -> void:
		pass

	func log_msg(_s: String, _c := Color.WHITE) -> void:
		pass

	func spawn_enemy(_k: String, _p: Vector2):
		return null


class NoHud extends RefCounted:
	var shop := {"visible": false}

	func chat_open() -> bool:
		return true


## 무대 바닥: 방 그림에서 걸을 수 있는 칸 (24px, data/arena.json)
class Floor extends RefCounted:
	var g: Array = []

	func walkable(p: Vector2) -> bool:
		var x := roundi(p.x / 24.0) + 20
		var y := roundi(p.y / 24.0) + 11
		return x > 1 and y > 1 and x < 39 and y < 21 and g[y][x] == "1"

	func settle(p: Vector2) -> Vector2:   # 가장 가까운 바닥
		if walkable(p):
			return p
		for r in range(12, 500, 12):
			for a in 16:
				var q := p + Vector2.from_angle(a * TAU / 16.0 + PI) * r
				if walkable(q):
					return q
		return Vector2.ZERO

	func near_walkable(p: Vector2) -> Vector2:
		return settle(p)

	func roomy(p: Vector2, _r: float) -> bool:
		return walkable(p)

	func ground(_p: Vector2) -> float:
		return 0.0

	func kind_at(_p: Vector2) -> int:
		return 0

	func line_clear(a: Vector2, b: Vector2) -> bool:
		var n := maxi(1, int(a.distance_to(b) / 12.0))
		for i in n + 1:
			if not walkable(a.lerp(b, float(i) / n)):
				return false
		return true

	func walk_clear(a: Vector2, b: Vector2, _r: float) -> bool:
		return line_clear(a, b)

	func _clear_wide(a: Vector2, b: Vector2, _h := 14.0) -> bool:
		return line_clear(a, b)

	func open_way(p: Vector2, want: Vector2) -> Vector2:
		for a in [0.0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4]:
			if walkable(p + want.rotated(a) * 30.0):
				return want.rotated(a)
		return want

	func keep_out(b: Node2D, safe: Vector2) -> Vector2:
		if walkable(b.position):
			return b.position
		if safe != Vector2.INF:
			b.position = safe
			return safe
		b.position = settle(b.position)
		return b.position

	func path(a: Vector2, b: Vector2, _climb := false, _half := 14.0) -> PackedVector2Array:
		if line_clear(a, b):
			return PackedVector2Array([b])
		for s in [60.0, -60.0, 120.0, -120.0, 180.0, -180.0]:   # 막혔으면 옆으로 한 번 돌아가요
			var m: Vector2 = (a + b) / 2.0 + (b - a).orthogonal().normalized() * s
			if walkable(m) and line_clear(a, m) and line_clear(m, b):
				return PackedVector2Array([m, b])
		return PackedVector2Array([b])
