class_name SkillPreview
extends SubViewportContainer
## 스킬 미리보기: 작은 연습장에서 짚인형 5개 앞에 선 영웅이 고른 스킬을 3.5초마다 씁니다.
## 실제 게임의 Player·Skills 코드를 그대로 써서 보이는 모습이 게임과 같아요.
## 쓰는 법: var pv := SkillPreview.new(); add_child(pv); pv.show_skill("ele", "arcane", 0)

var vp: SubViewport
var stage: PreviewStage


func _init() -> void:
	stretch = true
	custom_minimum_size = Vector2(420, 260)
	vp = SubViewport.new()
	vp.size = Vector2i(420, 260)
	vp.transparent_bg = false
	vp.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(vp)


func show_skill(hero: String, build: String, i: int) -> void:
	if stage:
		stage.queue_free()
	stage = PreviewStage.new()
	stage.hero = hero
	stage.build = build
	stage.slot = i
	vp.add_child(stage)


func stop() -> void:
	if stage:
		stage.queue_free()
		stage = null


## 연습장: Player 가 바라는 world 함수만 갖춘 작은 무대
class PreviewStage extends Node2D:
	var hero := "glad"
	var build := ""
	var slot := 0
	var player: Player
	var dungeon := FakeDungeon.new()
	var ent_layer := Node2D.new()
	var proj_layer := Node2D.new()
	var fx_layer := Node2D.new()
	var act_def: Dictionary = {}
	var _list: Array = []
	var _t := 0.0
	var _home := Vector2.ZERO
	var _keep_build := ""
	var cam := Camera2D.new()
	var dmg_tag := ""   # 실제 월드와 같은 이름 (피해 집계는 미리보기에서 안 해요)
	var hud = null      # 미리보기엔 화면 UI(상점·채팅)가 없어요

	func meter_add(_src, _d) -> void:
		pass

	func can_land(p: Vector2) -> bool:   # 순간이동·돌진 도착 자리 (연습장 안이면 어디든)
		return dungeon.walkable(p)

	func in_locked_boss(_p: Vector2) -> bool:   # 연습장에는 보스방이 없어요 (없으면 돌진·구르기 시연이 오류로 멈춰요)
		return false

	func _ready() -> void:
		_keep_build = Game.build
		Game.build = build
		ent_layer.y_sort_enabled = true
		add_child(ent_layer)
		add_child(proj_layer)
		add_child(fx_layer)
		player = Player.new()
		player.setup(self, hero)
		player.set_physics_process(true)
		player.lv = 9
		player.calc()
		player.hp = player.stats.hp
		player.mp = player.stats.mp
		_home = Vector2(-90, 10)
		player.position = _home
		ent_layer.add_child(player)
		Game.build = _keep_build
		for k in 5:
			var e := Enemy.new()
			e.setup(self, "dummy", 0, 1, 0)
			e.position = Vector2(30 + 30 * (k % 2), -60 + 30 * k)
			ent_layer.add_child(e)
			_list.append(e)
		cam.position = Vector2(-10, -10)
		cam.zoom = Vector2(0.62, 0.62)
		add_child(cam)
		cam.make_current()
		_t = 2.6

	func _physics_process(dt: float) -> void:
		_t += dt
		player.hp = player.stats.hp
		if _t >= 3.5:
			_t = 0.0
			for c in fx_layer.get_children():
				if c is Zone:
					c.queue_free()
			player.position = _home
			player.reset_physics_interpolation()
			player.cd[slot] = 0
			player.mp = player.stats.mp
			player.target = null
			player.cast(slot, Vector2(45, 0))
		elif _t > 2.0 and player.target == null:
			player.order_attack(_list[2])   # 쉬는 동안은 기본 공격
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(-600, -400, 1200, 800), Color(0.16, 0.15, 0.17))
		for x in range(-600, 600, 48):
			draw_line(Vector2(x, -400), Vector2(x, 400), Color(1, 1, 1, 0.03))
		for y in range(-400, 400, 48):
			draw_line(Vector2(-600, y), Vector2(600, y), Color(1, 1, 1, 0.03))

	func enemies() -> Array:
		return _list

	func log_msg(_s: String, _c := Color.WHITE) -> void:
		pass

	func shake(_v: float) -> void:
		pass

	func on_enemy_dead(e) -> void:
		_list.erase(e)

	func spawn_enemy(_k: String, _p: Vector2):
		return null


## 어디든 걸을 수 있는 바닥
class FakeDungeon extends RefCounted:
	func walkable(_p: Vector2) -> bool:
		return absf(_p.x) < 560 and absf(_p.y) < 360

	func line_clear(_a: Vector2, _b: Vector2) -> bool:
		return true

	func walk_clear(_a: Vector2, _b: Vector2, _r: float) -> bool:   # 해골·지옥불 정령이 걸을 때 물어봐요
		return true

	func keep_out(b: Node2D, _safe: Vector2) -> Vector2:   # 벽이 없으니 늘 그 자리 그대로
		return b.position

	func path(_a: Vector2, b: Vector2) -> PackedVector2Array:
		return PackedVector2Array([b])
