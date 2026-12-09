extends SceneTree
## 막 안 여러 곳 스크린샷: 시작 방 / 창이 있는 벽 / 보스 방
## godot --path . --script res://tools/shot_spots.gd -- <막번호> <저장 앞이름>
var t := 0.0
var step := 0
var pre := "spot"
var w
var spots: Array = []

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var g = root.get_node("Game")
	g.new_run("glad", 1, 0)
	g.in_town = false
	g.act = int(a[0]) - 1
	pre = a[1]
	change_scene_to_file("res://scenes/world.tscn")

func _process(dt: float) -> bool:
	t += dt
	if w == null:
		if current_scene == null or current_scene.get("player") == null:
			return false
		w = current_scene
		for e in w.enemies():
			e.process_mode = Node.PROCESS_MODE_DISABLED
		var f = w.field
		spots.append(w.player.position)
		# 창이 있는 벽: 시작 방 근처 벽 밑
		var wl: Vector2 = Vector2.INF
		for k in 400:
			var r0 = f.rooms[k % f.rooms.size()]
			var p: Vector2 = w._below_wall(w.dungeon.fpos(Vector2(r0.cx, r0.cy)), r0.R)
			if p != Vector2.INF:
				var fx: float = p.x + f.x0
				if absf(fposmod(fx, 168.0) - 80.0) < 60.0:
					wl = p + Vector2(0, 60)
					break
		spots.append(wl if wl != Vector2.INF else w.player.position)
		spots.append(w.dungeon.fpos(Vector2(f.br.cx, f.br.cy)) + Vector2(0, 120))
		w.player.position = spots[0]
		t = 0.0
		return false
	if t > 2.5:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s_%d.png" % [pre, step])
		print("저장: %s_%d.png" % [pre, step])
		step += 1
		if step >= spots.size():
			return true
		w.player.position = spots[step]
		w.player.reset_physics_interpolation()
		t = 0.0
	return false
