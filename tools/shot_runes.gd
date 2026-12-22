extends SceneTree
## 룬 화면 · 룬 보상 창 사진 (시험 슬롯 user://test_slot*)
## godot --path . --resolution 1280x720 --script res://tools/shot_runes.gd -- <저장 앞이름>
var t := 0.0
var step := -1
var pre := ""
var win

func _process(dt: float) -> bool:
	t += dt
	var M = root.get_node("Meta")
	var G = root.get_node("Game")
	var cs = current_scene
	match step:
		-1:
			pre = OS.get_cmdline_user_args()[0]
			M.prefix = "res://tools/_shots/test_"
			for i in 3: M.erase_slot(i)
			M.use_slot(0)
			M.data.badges = 120
			M.data.shards = 135
			M.data.cshards = 18
			M.data.runes = {"adr": 3, "focus": 2, "skin": 1, "vital": 2, "loot": 1, "xp": 3, "c_thunder": 2, "c_aegis": 1, "c_glad": 5, "c_barb": 1, "c_bard": 3, "c_pri": 2}
			M.data.req = ["adr", "focus"]
			M.data.core = "c_thunder"
			M.save()
			change_scene_to_file("res://scenes/title.tscn")
			step = 0
		0:
			if cs == null or t < 1.0: return false
			root.get_viewport().get_texture().get_image().save_png(pre + "_0_title.png")
			cs.open_runes()
			step = 1
			t = 0.0
		1:
			if t < 0.6: return false
			root.get_viewport().get_texture().get_image().save_png(pre + "_1_core.png")
			for c in cs.get_children():
				if c.has_method("_toggle_eq"):
					win = c
			win.sel = "c_glad"
			win.refresh()
			step = 10
			t = 0.0
		10:
			if t < 0.5: return false
			root.get_viewport().get_texture().get_image().save_png(pre + "_c1_glad.png")
			win.sel = "c_barb"
			win.refresh()
			step = 11
			t = 0.0
		11, 12, 13:
			if t < 0.5: return false
			root.get_viewport().get_texture().get_image().save_png(pre + "_c_%s.png" % win.sel)
			if step < 13:
				win.sel = ["c_bard", "c_pri"][step - 11]
				win.refresh()
				step += 1
				t = 0.0
				return false
			win.tab = "rune"
			win.sel = "vital"
			win.refresh()
			step = 2
			t = 0.0
		2:
			if t < 0.5: return false
			root.get_viewport().get_texture().get_image().save_png(pre + "_2_rune.png")
			win.sel = "healp"
			win.refresh()
			step = 3
			t = 0.0
		3:
			if t < 0.5: return false
			root.get_viewport().get_texture().get_image().save_png(pre + "_3_shard.png")
			G.new_run("glad", 2, 1, "")
			G.act = 4
			change_scene_to_file("res://scenes/world.tscn")
			step = 4
			t = 0.0
		4:
			if cs == null or cs.get("player") == null or t < 1.5: return false
			seed(7)
			cs._after_settle(true)
			step = 5
			t = 0.0
		5:
			if t < 0.8: return false
			root.get_viewport().get_texture().get_image().save_png(pre + "_4_reward.png")
			for i in 3: M.erase_slot(i)
			return true
	return false
