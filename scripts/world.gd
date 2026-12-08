extends Node2D
## 한 막(던전 한 층) 또는 마을을 만들고 돌리는 장면.

var dungeon: Dungeon
var act_def: Dictionary = {}
var player: Player
var in_town := false
var act_i := 0                  # 이 장면의 막 번호 (막을 깨면 Game.act는 바로 다음 막으로 바뀌어요)
var boss_ref: Enemy = null
var cleared := false
var portal_pos := Vector2.INF   # 열린 포털 위치 (없으면 INF)
var portal_to := ""             # "act" = 마을 → 다음 막, "town" = 막 → 마을
var time := 0.0
var seen := PackedByteArray()

# 마을
var town_npc := Vector2.INF     # 대장장이 위치
var town_fire := Vector2.INF    # 모닥불 위치
var _want_smith := false
var _labels: Node2D             # 글씨(대장간·북문·훈련장·DPS) 그리는 층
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
var _shake := 0.0
var _seen_t := 0.0
var _enemy_list: Array = []


func _ready() -> void:
	in_town = Game.in_town
	act_i = Game.act
	dungeon = Dungeon.new()
	if in_town:
		act_def = DB.town
		dungeon.make_town()
	else:
		act_def = DB.acts[Game.act]
		dungeon.generate(Game.run_seed + Game.act * 7919, 9)
	seen.resize(dungeon.w * dungeon.h)
	if in_town:
		seen.fill(1)
	_font = load("res://fonts/Pretendard-Bold.otf")
	_build_layers()
	_build_floor()
	_build_walls()
	_spawn_player()
	if in_town:
		_build_town()
	else:
		_populate()
	_build_light()
	hud = preload("res://scripts/hud.gd").new()
	hud.world = self
	add_child(hud)
	if in_town:
		hud.banner(str(act_def.n), "다음 목적지: %s" % DB.acts[Game.act].n)
		log_msg("북문 포털로 %s에 들어가세요." % DB.acts[Game.act].n, Color(1, 0.84, 0.63))
		if Game.act == 0:
			log_msg("왼쪽 클릭으로 이동·공격, QWER 스킬, D 회복 · F 점멸, 1·2 물약", Color(0.7, 0.75, 0.85))
			log_msg("훈련장 짚인형으로 스킬을 시험해 볼 수 있어요.", Color(0.85, 0.78, 0.6))
	else:
		var ep_n: String = DB.episodes[Game.ep].n
		hud.banner(str(act_def.n), "%s · %s" % [ep_n, DB.diff[Game.diff].n])
		log_msg("깊은 곳의 보스를 찾아 쓰러뜨리세요.", Color(1, 0.84, 0.63))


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
		# 마을 바닥: 미리 구운 그림 한 장 (tools/town_tiles.gd → art/town/gen/town_ground.png, 웹판 좌표 0~1800 을 2배로)
		var g := Sprite2D.new()
		g.texture = DB.tex("res://art/town/gen/town_ground.png")
		g.centered = false
		g.scale = Vector2(2, 2)
		g.position = dungeon.town_pos(Vector2.ZERO)
		g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		floor_layer.add_child(g)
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
		player.position = dungeon.center_of(dungeon.nearest_floor(dungeon.cell_of(dungeon.town_pos(Vector2(900, 1080)))))
	else:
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


## 마을 「여명의 쉼터」: 대장간, 모닥불, 북문 포털, 훈련장 짚인형 3개 (웹판 buildTown 배치)
func _build_town() -> void:
	var sm := Sprite2D.new()
	sm.texture = DB.tex("res://art/town/smithy_town.png")
	sm.centered = false
	sm.offset = Vector2(-264, -285)
	sm.position = dungeon.town_pos(Vector2(560, 500))
	sm.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ent_layer.add_child(sm)
	# 건물·소품 (제미나이 그림, art/town/gen) — 발밑 기준이라 캐릭터와 앞뒤가 자연스럽게 겹쳐요
	for s in [["shop", 1200, 612], ["house_blue", 1300, 905], ["house_red", 470, 952], ["well", 1375, 1110],
			["cart", 1225, 1262], ["logs", 1350, 1228], ["crates", 1100, 1280], ["barrels", 770, 600], ["board", 1035, 668],
			["planter", 1150, 995], ["planter", 700, 1085], ["planter", 560, 1015]]:
		_town_sprite(s[0], Vector2(s[1], s[2]))
	for lp in [Vector2(840, 470), Vector2(960, 780), Vector2(840, 1130), Vector2(960, 1370), Vector2(1110, 650), Vector2(700, 650)]:
		var sp := _town_sprite("lamp", lp)
		_small_light(dungeon.town_pos(lp) + Vector2(sp.texture.get_width() * 0.26, -sp.texture.get_height() * 0.6), Color(1, 0.8, 0.5), 0.22)
	town_npc = dungeon.town_pos(Vector2(560, 560))
	town_fire = dungeon.town_pos(Vector2(900, 918))
	portal_pos = dungeon.town_pos(Vector2(900, 300))
	portal_to = "act"
	for d in [Vector2(540, 1220), Vector2(650, 1210), Vector2(600, 1290)]:
		spawn_enemy("dummy", dungeon.town_pos(d))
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


func _small_light(p: Vector2, c: Color, energy: float) -> void:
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
	# 웹판 rewardKill: 보스가 아니면 rewNorm 보정, 경험치는 XPM(0.605) 곱
	var rn := 1.0 if e.boss != "" else _rew_norm()
	var g := int(round(e.gold * rn))
	player.gold += g
	player.gain_xp(e.xp * DB.XPM * rn)
	if g >= 1:
		FX.text_at(fx_layer, e.position + Vector2(0, -20), "+%dG" % g, Color(1, 0.84, 0.35), 13)
	if e == boss_ref:
		_act_clear()
		log_msg("%s 처치!" % e.display_name, Color(1, 0.84, 0.42))


# ------------------------------------------------------------------ 막 완수 (웹판 actClear)
func _act_clear() -> void:
	if cleared:
		return
	cleared = true
	var last := Game.act + 1 >= Game.acts_total()
	Game.act += 1
	Game.badge += 10
	hud.banner(_act_short() + " 돌파!", "")
	get_tree().create_timer(1.6).timeout.connect(_settle.bind(last))


func _act_short() -> String:
	return str(act_def.n).split(" · ")[0]


## 정산 창: 완수 보상금, 생존 보상금(체력 50% 이상), 마법의 돌 +1
## (엘리트·칭호 줄은 그 기능이 생기면 추가. 혼자 할 때 보상 배율은 1)
func _settle(last: bool) -> void:
	if player.dead:
		return
	var rows: Array = [["완수 보상금", int(act_def.get("reward", 0))]]
	if player.hp >= player.stats.hp * 0.5:
		rows.append(["생존 보상금 (체력 50% 이상)", 80])
	var tot := 0
	for r in rows:
		tot += int(r[1])
	player.gold += tot
	player.stones += 1
	var parts := str(act_def.n).split(" · ")
	var sub: String = parts[1] if parts.size() > 1 else ""
	hud.show_settle(_act_short() + " 임무 완수!", sub, rows, tot, int(floor(Game.badge * Game.badge_mul())), _after_settle.bind(last))
	if not last:
		log_msg("막 돌파 보상: 아이템 칸이 1칸 늘었습니다! (%d칸)" % Game.inv_cap(), Color(0.95, 0.76, 0.31))


func _after_settle(last: bool) -> void:
	if last:
		Game.badge += 20
		hud.show_end("원정 성공!", "%s 정복 · Lv %d · 휘장 %d개" % [DB.episodes[Game.ep].n, player.lv, int(floor(Game.badge * Game.badge_mul()))])
		return
	portal_pos = dungeon.center_of(dungeon.rooms[-1].get_center())
	portal_to = "town"
	log_msg("포털이 열렸습니다. 마을로 돌아가 정비하세요.", Color(1, 0.89, 0.64))


func _rew_norm() -> float:
	var b := 6.0 + (1.0 if Game.act >= 2 else 0.0)
	return minf(1.0, b / minf(15.0, b + Game.diff + Game.ep))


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
	if portal_pos != Vector2.INF and player.position.distance_to(portal_pos) < 40:
		_use_portal()
	if _want_smith and town_npc != Vector2.INF and player.position.distance_to(town_npc) < 90:
		_want_smith = false
		player.path = PackedVector2Array()
		log_msg("대장장이: \"상점은 곧 문을 열 거요. 조금만 기다려 주시오.\"", Color(1, 0.75, 0.45))
	queue_redraw()
	_labels.queue_redraw()
	if in_town:
		_decor.queue_redraw()


func _reveal() -> void:
	var c := dungeon.cell_of(player.position)
	for oy in range(-7, 8):
		for ox in range(-9, 10):
			var q := c + Vector2i(ox, oy)
			if q.x >= 0 and q.y >= 0 and q.x < dungeon.w and q.y < dungeon.h:
				seen[q.y * dungeon.w + q.x] = 1


func _portal_color() -> Color:
	if portal_to == "act":
		return Color.html(str(DB.acts[Game.act].get("portal", "#ff9a4a")))
	if portal_to == "town":
		return Color(1, 0.89, 0.64)
	return Color.html(str(act_def.get("portal", "#ff9a4a")))


func _draw() -> void:
	if portal_pos != Vector2.INF:
		var t := time
		draw_set_transform(portal_pos, 0, Vector2(1, 0.5))
		var col := _portal_color()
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
	if ev.is_action_pressed("interact") and portal_pos != Vector2.INF and player.position.distance_to(portal_pos) < 160:
		_use_portal()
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
		return
	if fresh and in_town and town_npc != Vector2.INF and p.distance_to(town_npc + Vector2(0, -40)) < 70:
		_want_smith = true
		player.order_move(town_npc)
		return
	if player.target == null or fresh:
		player.order_move(p)


## 포털 타기: 마을 → 다음 막, 막 → 마을 (플레이어 상태는 Game.carry로 넘겨요)
func _use_portal() -> void:
	if _leaving or portal_to == "":
		return
	_leaving = true
	Game.carry = {"lv": player.lv, "xp": player.xp, "gold": player.gold, "pots": player.pots, "stones": player.stones}
	Game.in_town = portal_to == "town"
	get_tree().reload_current_scene()


# ------------------------------------------------------------------ 마을 그리기
func _draw_decor() -> void:
	if not in_town:
		return
	# 목책·훈련장 울타리·화톳불 돌 테두리는 바닥 그림(town_ground.png)에 구워져 있어요. 여기선 불꽃만 움직여요.
	var f := town_fire
	for i in 6:
		var k := time * 6.0 + i * 1.7
		var r := 14.0 + sin(k) * 4.0
		_decor.draw_circle(f + Vector2(sin(k * 0.7) * 8, -10 - i * 4), r * (1.0 - i * 0.12), Color(1, 0.45 + i * 0.08, 0.15, 0.55))


func _draw_labels() -> void:
	if in_town:
		_label(town_npc + Vector2(0, -150), "대장간", Color(0.95, 0.76, 0.31))
		_label(dungeon.town_pos(Vector2(600, 1320)) + Vector2(0, 30), "훈련장 — 짚인형으로 DPS 측정", Color(0.91, 0.86, 0.75), 13)
		for e in _enemy_list:
			if e.dummy and e.dps() > 0:
				_label(e.position + Vector2(0, -62), "DPS %d" % int(e.dps()), Color(1, 0.84, 0.4), 13)
	if portal_pos != Vector2.INF:
		var t := "마을로"
		if portal_to == "act":
			t = "북문 → " + str(DB.acts[Game.act].n)
		_label(portal_pos + Vector2(0, -44), t, _portal_color().lightened(0.3))


func _label(p: Vector2, s: String, c: Color, sz: int = 15) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	_labels.draw_string_outline(_font, Vector2(p.x - w / 2, p.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, Color(0, 0, 0, 0.7))
	_labels.draw_string(_font, Vector2(p.x - w / 2, p.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)
