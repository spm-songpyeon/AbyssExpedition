extends SceneTree
## 축복 시험: 1막에서 (1) 축복의 제단 (2) 축복 고르기 창 (3) 중간 보스 처치 → 축복의 정수·관문 열림 화면을 찍어요.
## godot --path . --script res://tools/shot_boons.gd -- <저장 앞이름>
var t := 0.0
var step := 0
var w
var pre := "boons"
var mid

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		pre = a[0]
	var g = root.get_node("Game")
	g.new_run("glad", 1, 0)
	g.in_town = false
	change_scene_to_file("res://scenes/world.tscn")

func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, n])
	print("저장: %s_%s.png" % [pre, n])

func _process(dt: float) -> bool:
	t += dt
	if w == null:
		if current_scene == null or current_scene.get("player") == null or current_scene.hud == null:
			return false
		w = current_scene
		for e in w.enemies():
			if e.boss == "":
				e.process_mode = Node.PROCESS_MODE_DISABLED
			if e.boss == "mid":
				mid = e
		var alt: Array = w.interacts.filter(func(x): return x.kind == "altar")
		if alt.is_empty():
			# 이 지도에 제단이 없으면 시작 방에 하나 놓아서 찍어요
			var p: Vector2 = w.player.position + Vector2(220, 0)
			w.interacts.append({"pos": p, "kind": "altar", "used": false, "t0": -99.0})
			w._altar_sprite(p, false)
			alt = [w.interacts[-1]]
		w.player.position = alt[0].pos + Vector2(-80, 60)
		w.player.reset_physics_interpolation()
		print("관문: ", not w.gate.is_empty(), "  제단 수: ", alt.size())
		t = 0.0
		return false
	match step:
		0:
			if t > 2.0:
				_shot("altar")
				w._use_interact(w.near_interact())
				step = 1
				t = 0.0
		1:
			if t > 0.6:
				_shot("pick")
				w.hud.pick_boon(root.get_node("Game").boon_pool(1)[0].id)
				w.player.position = mid.position + Vector2(-120, 0)
				w.player.reset_physics_interpolation()
				step = 2
				t = 0.0
		2:
			if t > 1.0:
				mid.take_hit(1e9, false, null, false)
				step = 3
				t = 0.0
		3:
			if t > 1.2:
				_shot("gate")
				step = 4
				t = 0.0
		4:
			if t > 3.5:
				_shot("orb")
				print("G 안내: ", w.g_hint(), "  휘장: ", root.get_node("Game").badge, "  축복: ", root.get_node("Game").boons)
				return true
	return false
