extends SceneTree
## 클릭 이동 검사: 1막에서 먼 바닥으로 클릭 이동(꾹 누름 = 0.15초마다 다시 클릭)하며
## 위아래 방향이 몇 번 뒤집히는지, 길 점 수, 도착 시간을 세요.
## godot --headless --path . --script res://tools/move_test.gd
var t := 0.0
var w
var step := 0
var flips := 0
var last_sy := 0
var goal := Vector2.ZERO
var hold := 0.0
var runs := 0
var t0 := 0.0
var res: Array = []

func _initialize() -> void:
	var g = root.get_node("Game")
	g.new_run("glad", 0, 0)
	g.build = "great"
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: g.act = int(a[0])
	change_scene_to_file("res://scenes/world.tscn")

func _process(dt: float) -> bool:
	t += dt
	if w == null:
		if current_scene and current_scene.get("player") and t > 1.0:
			if current_scene.in_town:
				if t > 1.5 and t < 1.6:
					current_scene._use_portal()
				return false
			w = current_scene
			print("막: ", w.act_def.n)
			root.get_node("Game").aug_pick = 0
			paused = false
			w.hud._aug.visible = false
			for e in w.enemies():
				e.process_mode = Node.PROCESS_MODE_DISABLED
				e.collision_layer = 0
				e.visible = false
		return false
	var p = w.player
	p.hp = p.stats.hp
	if step == 0:
		# 지금 자리에서 600~900 떨어진 바닥 하나
		var d = w.dungeon
		for i in 2000:
			var c := Vector2i(randi() % d.w, randi() % d.h)
			if not d.is_floor(c):
				continue
			var q: Vector2 = d.center_of(c)
			if q.distance_to(p.position) > 500 and q.distance_to(p.position) < 1100 and not d.line_clear(p.position, q):
				goal = q
				break
		flips = 0
		last_sy = 0
		t0 = t
		hold = 0.0
		step = 1
		p.order_move(goal)
		var dg = w.dungeon
		var nf := 0
		for v in dg.grid: nf += v
		print("  길 점 %d개  내 칸 %s 바닥%s  목표 %s 바닥%s 걷기%s  격자 바닥 %d/%d  필드 %s" % [p.path.size(), dg.cell_of(p.position), dg.is_floor(dg.cell_of(p.position)), dg.cell_of(goal), dg.is_floor(dg.cell_of(goal)), dg.walkable(goal), nf, dg.grid.size(), dg.field != null])
	elif step == 1:
		hold -= dt
		if hold <= 0:   # 마우스를 꾹 누른 것처럼
			hold = 0.15
			p.order_move(goal)
		var sy := signi(int(round(p.velocity.y / 20.0)))
		if sy != 0:
			if last_sy != 0 and sy != last_sy:
				flips += 1
			last_sy = sy
		if p.position.distance_to(goal) < 20 or t - t0 > 12:
			res.append([flips, t - t0])
			print("이동 %d: 위아래 뒤집힘 %d번, %.1f초%s" % [runs + 1, flips, t - t0, "" if t - t0 <= 12 else " (도착 못 함)"])
			runs += 1
			step = 0
			if runs >= 8:
				return true
	return false
