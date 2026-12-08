extends Node2D
## 한 막(던전 한 층)을 만들고 돌리는 장면.

var dungeon: Dungeon
var act_def: Dictionary = {}
var player: Player
var in_town := false
var boss_ref: Enemy = null
var cleared := false
var portal_pos := Vector2.INF
var time := 0.0
var seen := PackedByteArray()

var floor_layer: Node2D
var ent_layer: Node2D      # y 정렬 (캐릭터·몬스터)
var proj_layer: Node2D
var fx_layer: Node2D
var hud: Node
var cam: Camera2D

var _hold := 0.0
var _shake := 0.0
var _seen_t := 0.0
var _enemy_list: Array = []


func _ready() -> void:
	act_def = DB.acts[Game.act]
	dungeon = Dungeon.new()
	dungeon.generate(Game.run_seed + Game.act * 7919, 9)
	seen.resize(dungeon.w * dungeon.h)
	_build_layers()
	_build_floor()
	_build_walls()
	_spawn_player()
	_populate()
	_build_light()
	hud = preload("res://scripts/hud.gd").new()
	hud.world = self
	add_child(hud)
	var ep_n: String = DB.episodes[Game.ep].n
	hud.banner(str(act_def.n), "%s · %s" % [ep_n, DB.diff[Game.diff].n])
	log_msg("깊은 곳의 보스를 찾아 쓰러뜨리세요.", Color(1, 0.84, 0.63))
	if player.lv == 1 and Game.act == 0:
		log_msg("왼쪽 클릭으로 이동·공격, QWER 스킬, D 회복 · F 점멸, 1·2 물약", Color(0.7, 0.75, 0.85))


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


func _build_floor() -> void:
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
	light.energy = 1.15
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
		player.calc()
		player.hp = player.stats.hp
		player.mp = player.stats.mp
	player.position = dungeon.center_of(dungeon.rooms[0].get_center())
	ent_layer.add_child(player)
	player.died.connect(_on_player_died)
	player.leveled.connect(_on_level)
	cam = Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 9.0
	cam.zoom = Vector2(1.15, 1.15)
	player.add_child(cam)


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
	e.position = pos
	ent_layer.add_child(e)
	_enemy_list.append(e)
	return e


func enemies() -> Array:
	return _enemy_list


func on_enemy_dead(e: Enemy) -> void:
	_enemy_list.erase(e)
	if player.target == e:
		player.target = null
	player.gold += int(round(e.gold))
	player.gain_xp(e.xp)
	if e.gold >= 1:
		FX.text_at(fx_layer, e.position + Vector2(0, -20), "+%dG" % int(round(e.gold)), Color(1, 0.84, 0.35), 13)
	if e == boss_ref:
		cleared = true
		portal_pos = e.position
		var acts_n := int(DB.episodes[Game.ep].acts)
		if Game.act + 1 >= acts_n:
			hud.banner("원정 성공!", "%s 를 모두 정복했습니다" % DB.episodes[Game.ep].n)
		else:
			hud.banner("보스 처치", "포털이 열렸습니다 · G 또는 포털로 다음 막")
		log_msg("%s 처치!" % e.display_name, Color(1, 0.84, 0.42))


func _on_level(lv: int) -> void:
	FX.ring(fx_layer, player.position, 80, Color(0.8, 0.7, 1), 0.6)
	FX.text_at(fx_layer, player.position + Vector2(0, -70), "레벨 업! Lv %d" % lv, Color(0.8, 0.7, 1), 18)
	log_msg("레벨이 올랐습니다! (Lv %d)" % lv, Color(0.8, 0.7, 1))
	for u in range(1, 4):
		if int(DB.unl[u]) == lv:
			log_msg("새 스킬 해금: %s · %s" % ["QWER"[u], player.skill_def(u).n], Color(1, 0.84, 0.42))
			FX.text_at(fx_layer, player.position + Vector2(0, -92), "새 스킬: " + str(player.skill_def(u).n), Color(1, 0.84, 0.42), 16)


func _on_player_died() -> void:
	hud.show_end("쓰러졌습니다", "Lv %d · %s · %d초" % [player.lv, act_def.n, int(time)])


func log_msg(s: String, c: Color = Color.WHITE) -> void:
	if hud:
		hud.log_msg(s, c)


func shake(v: float) -> void:
	_shake = maxf(_shake, v)


func _process(dt: float) -> void:
	if not player.dead:
		time += dt
	if _shake > 0:
		_shake = maxf(0.0, _shake - dt * 30)
		cam.offset = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
	else:
		cam.offset = Vector2.ZERO
	# 왼쪽 버튼을 누르고 있으면 계속 그쪽으로 이동
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not hud.blocking():
		_hold -= dt
		if _hold <= 0:
			_hold = 0.15
			_click(get_global_mouse_position(), false)
	_seen_t -= dt
	if _seen_t <= 0:
		_seen_t = 0.2
		_reveal()
	if cleared and portal_pos != Vector2.INF and player.position.distance_to(portal_pos) < 40:
		_next_act()
	queue_redraw()


func _reveal() -> void:
	var c := dungeon.cell_of(player.position)
	for oy in range(-7, 8):
		for ox in range(-9, 10):
			var q := c + Vector2i(ox, oy)
			if q.x >= 0 and q.y >= 0 and q.x < dungeon.w and q.y < dungeon.h:
				seen[q.y * dungeon.w + q.x] = 1


func _draw() -> void:
	if cleared and portal_pos != Vector2.INF:
		var t := time
		draw_set_transform(portal_pos, 0, Vector2(1, 0.5))
		var col := Color.html(str(act_def.get("portal", "#ff9a4a")))
		for i in 4:
			var r := 34.0 - i * 7 + sin(t * 4 + i) * 2
			draw_arc(Vector2.ZERO, r, 0, TAU, 40, Color(col, 0.9 - i * 0.18), 3)
		draw_circle(Vector2.ZERO, 18, Color(col, 0.35))
		draw_set_transform(Vector2.ZERO)


func _unhandled_input(ev: InputEvent) -> void:
	if hud.blocking():
		return
	if ev is InputEventMouseButton and ev.pressed and (ev.button_index == MOUSE_BUTTON_LEFT or ev.button_index == MOUSE_BUTTON_RIGHT):
		_hold = 0.2
		_click(get_global_mouse_position(), true)
	var aim := get_global_mouse_position()
	for i in 4:
		if ev.is_action_pressed(["skill_q", "skill_w", "skill_e", "skill_r"][i]):
			player.cast(i, aim)
	if ev.is_action_pressed("spell_d"):
		player.cast(4, aim)
	if ev.is_action_pressed("spell_f"):
		player.cast(5, aim)
	if ev.is_action_pressed("potion_hp"):
		player.drink(0)
	if ev.is_action_pressed("potion_mp"):
		player.drink(1)
	if ev.is_action_pressed("interact") and cleared and player.position.distance_to(portal_pos) < 160:
		_next_act()
	if ev.is_action_pressed("pause"):
		hud.toggle_pause()


func _click(p: Vector2, fresh: bool) -> void:
	var best: Enemy = null
	var bd := 1e9
	for e in _enemy_list:
		if e.dead:
			continue
		var c: Vector2 = e.position + Vector2(0, -e.radius * 0.6)
		var d := c.distance_to(p)
		if d < e.radius + 16 and d < bd:
			bd = d
			best = e
	if best:
		if fresh or player.target != best:
			player.order_attack(best)
	elif player.target == null or fresh:
		player.order_move(p)


func _next_act() -> void:
	var acts_n := int(DB.episodes[Game.ep].acts)
	if Game.act + 1 >= acts_n:
		hud.show_end("원정 성공!", "Lv %d · %d초" % [player.lv, int(time)])
		portal_pos = Vector2.INF
		return
	Game.carry = {"lv": player.lv, "xp": player.xp, "gold": player.gold, "pots": player.pots}
	Game.act += 1
	get_tree().reload_current_scene()
