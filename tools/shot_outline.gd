extends SceneTree
## 테두리 비교: 몬스터 무리 옆에 서서 테두리 끄고/켜고 두 장
## godot --path . --resolution 1280x720 --script res://tools/shot_outline.gd -- <막번호|town> <저장 앞이름>
var t := 0.0
var step := 0
var pre := ""
var keep := Color()
var HS

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var g = root.get_node("Game")
	g.new_run("glad", 1, 0)
	if a[0] != "town":
		g.in_town = false
		g.act = int(a[0]) - 1
	pre = a[1]
	change_scene_to_file("res://scenes/world.tscn")

func _process(dt: float) -> bool:
	t += dt
	var w = current_scene
	if w == null or w.get("player") == null: return false
	match step:
		0:
			if t < 1.0: return false
			if not w.in_town:
				var best = null
				var bn := 0
				for e in w.enemies():
					if e.boss != "": continue
					var n := 0
					for f in w.enemies():
						if f.position.distance_to(e.position) < 260: n += 1
					if n > bn: bn = n; best = e
				if best:
					w.player.position = best.position + Vector2(-150, 60)
					for e in w.enemies(): e.set_physics_process(false)
			w.player.set_physics_process(false)
			w.cam.reset_smoothing()
			step = 1; t = 0
		1:
			if t < 0.8: return false
			HS = load("res://scripts/hero_sprite.gd")
			keep = HS.outline
			HS.outline = Color(0, 0, 0, 0)
			step = 2; t = 0
		2:
			if t < 0.2: return false
			root.get_viewport().get_texture().get_image().save_png(pre + "_off.png")
			HS.outline = keep
			step = 3; t = 0
		3:
			if t < 0.2: return false
			root.get_viewport().get_texture().get_image().save_png(pre + "_on.png")
			return true
	return false
