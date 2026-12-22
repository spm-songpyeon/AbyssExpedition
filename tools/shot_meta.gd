extends SceneTree
## 휘장·슬롯 화면 스냅샷 (user://test_ 저장 사용)
var t := 0.0
var step := -1
var out := ""

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]

func snap(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s/meta_%s.png" % [out, n])

func _process(dt: float) -> bool:
	t += dt
	var M = root.get_node("Meta")
	match step:
		-1:
			M.prefix = "res://tools/_shots/test_"
			for i in 3: M.erase_slot(i)
			M.use_slot(0)
			M.data.badges = 342
			M.data.up = {"atk": 3, "hp": 5, "armor": 1, "gold": 2, "fore": 1, "wsmith": 4}
			M.data.runs = 7; M.data.wins = 2; M.data.best = 3
			M.save()
			root.get_node("Game").new_run("pal", 1, 0, "")
			root.get_node("Game").act = 1
			M.save_run()
			M.use_slot(1)
			M.data.badges = 58; M.data.runs = 2; M.data.best = 1
			M.save()
			M.menu_to = "slots"
			change_scene_to_file("res://scenes/menu.tscn")
			step = 0; t = 0
		0:
			if t > 1.2:
				snap("1_slots")
				M.use_slot(0)
				M.data.badges = 342
				M.open_upg = true
				change_scene_to_file("res://scenes/title.tscn")
				step = 1; t = 0
		1:
			if t > 1.2:
				snap("2_upg")
				var w = current_scene.get_children().filter(func(c): return c.has_method("buy"))[0]
				w.tab = "skill"; w.sel = "augn"
				w.buy("fate")
				w.refresh()
				step = 2; t = 0
		2:
			if t > 0.6:
				snap("3_upg_skill")
				current_scene.get_children().filter(func(c): return c.has_method("buy"))[0].close()
				step = 3; t = 0
		3:
			if t > 0.6:
				snap("4_title")
				root.get_node("Game").new_run("glad", 1, 0, "")
				change_scene_to_file("res://scenes/world.tscn")
				step = 4; t = 0
		4:
			if t > 2.0:
				var G = root.get_node("Game")
				G.act = 2; G.kills = 87; G.run_time = 1234.0; G.badge = 38.0
				current_scene.player.lv = 9
				current_scene.in_town = false
				current_scene.run_end(false)
				step = 5; t = 0
		5:
			if t > 0.8:
				snap("5_result")
				for i in 3: M.erase_slot(i)
				return true
	return false
