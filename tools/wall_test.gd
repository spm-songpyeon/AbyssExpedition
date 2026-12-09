extends SceneTree
## 벽 시험: 1막에서 플레이어를 여러 방향으로 2초씩 밀어 보고
## (1) 벽 밖(마스크 0)으로 빠져나간 적 (2) 벽에 붙어 거의 못 움직인(걸린) 횟수를 세요.
## godot --headless --path . --script res://tools/wall_test.gd [-- 막번호]
var w
var p
var tries := 0
var escaped := 0
var deep := 0
var snag := 0
var moved := 0.0
var dir := Vector2.ZERO
var t := 0.0
var start := Vector2.ZERO
var last := Vector2.ZERO
var slow := 0

func _initialize() -> void:
	await process_frame
	var g = root.get_node("Game")
	g.new_run("glad", 1, 0)
	g.in_town = false
	var a := OS.get_cmdline_user_args()
	g.act = int(a[0]) - 1 if a.size() > 0 else 0
	w = load("res://scenes/world.tscn").instantiate()
	root.add_child(w)
	await process_frame
	p = w.player
	p.set_physics_process(false)
	w.hud.process_mode = Node.PROCESS_MODE_DISABLED
	w.hud.visible = false
	w.set_process(false)
	w.set_physics_process(false)
	w.set_process_input(false)
	w.set_process_unhandled_input(false)
	for e in w.enemies():
		e.process_mode = Node.PROCESS_MODE_DISABLED
		e.position = Vector2(-99999, -99999)
	if a.size() > 1 and a[1] == "box":
		_old_boxes()
	physics_frame.connect(_step)


## 비교용: 예전 8px 계단 상자 벽으로 바꾸기
func _old_boxes() -> void:
	var f = w.field
	for c in w.get_children():
		if c is StaticBody2D:
			var rid: RID = c.get_rid()
			PhysicsServer2D.body_clear_shapes(rid)
			for j in f.ch:
				var i := 0
				while i < f.cw:
					if _edge(f, i, j):
						var i0 := i
						while i < f.cw and _edge(f, i, j):
							i += 1
						var sh := PhysicsServer2D.rectangle_shape_create()
						PhysicsServer2D.shape_set_data(sh, Vector2((i - i0) * 4.0, 4.0))
						PhysicsServer2D.body_add_shape(rid, sh, Transform2D(0.0, Vector2(i0 * 8 + (i - i0) * 4.0, j * 8 + 4.0)))
					else:
						i += 1


func _edge(f, i: int, j: int) -> bool:
	if f.at(i, j) == 1:
		return false
	return f.at(i - 1, j) == 1 or f.at(i + 1, j) == 1 or f.at(i, j - 1) == 1 or f.at(i, j + 1) == 1

func _step() -> void:
	var dt := 1.0 / 60.0
	if t <= 0.0:
		if tries >= 300:
			print("[벽 시험] 시도 %d, 가장자리 살짝 %d, 진짜 뚫림 %d, 걸림(벽에 붙어 0.5초 이상 멈춤) %d, 평균 이동 %.0f px" % [tries, escaped - deep, deep, snag, moved / tries])
			quit()
			return
		tries += 1
		# 방 중심 근처 아무 곳에서, 아무 방향으로
		var rm = w.field.rooms[randi() % w.field.rooms.size()]
		p.position = w.dungeon.random_floor_near(w.dungeon.fpos(Vector2(rm.cx, rm.cy)), rm.R * 0.8)
		dir = Vector2.from_angle(randf() * TAU)
		t = 2.0
		start = p.position
		slow = 0
	last = p.position
	p.velocity = dir * 260.0
	p.move_and_slide()
	# 벽에 부딪혀 미끄러지는 중인데 거의 안 움직이면 '걸림'
	if p.get_slide_collision_count() > 0 and p.position.distance_to(last) < 0.3:
		slow += 1
		if slow == 30:
			var n: Vector2 = p.get_slide_collision(0).get_normal()
			# 벽에 정면(85도 이상)으로 박은 건 정상 멈춤이라 빼요
			if absf(n.dot(dir)) < 0.95:
				snag += 1
	else:
		slow = 0
	if not w.dungeon.walkable(p.position):
		escaped += 1
		var near := false
		for k in 16:
			if w.dungeon.walkable(p.position + Vector2.from_angle(k * TAU / 16) * 14):
				near = true
		if not near:
			deep += 1
			print("  깊이 빠짐: ", p.position)
		t = 0.0
		moved += p.position.distance_to(start)
		return
	t -= dt
	if t <= 0.0:
		moved += p.position.distance_to(start)
