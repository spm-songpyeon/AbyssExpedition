extends SceneTree
## 벽 두께·천장 그림자 비교: 같은 자리에서 끄고(지금) / 켜고(시안) 두 장씩
## godot --path . --resolution 1280x720 --script res://tools/shot_wall.gd -- <막번호> <저장 앞이름> [wallh]
var t := 0.0
var step := 0
var pre := ""
var w
var mat: ShaderMaterial
var spots: Array = []
var on_h := 112.0
var on_d := 1.0

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var g = root.get_node("Game")
	g.new_run("glad", 1, 0)
	g.in_town = false
	g.act = int(a[0]) - 1
	pre = a[1]
	if OS.get_environment("SW_SEED") != "":   # 같은 맵으로 전후 비교
		g.run_seed = int(OS.get_environment("SW_SEED"))
	change_scene_to_file("res://scenes/world.tscn")

func _find_mat(n: Node) -> ShaderMaterial:
	if n is CanvasItem and n.material is ShaderMaterial and (n.material as ShaderMaterial).shader.resource_path.ends_with("field.gdshader"):
		return n.material
	for c in n.get_children():
		var m := _find_mat(c)
		if m:
			return m
	return null

func _apply(on: bool) -> void:
	mat.set_shader_parameter("wallh", on_h if on else 64.0)
	mat.set_shader_parameter("ceil_dark", on_d if on else 0.0)

func _process(dt: float) -> bool:
	t += dt
	if w == null:
		if current_scene == null or current_scene.get("player") == null:
			return false
		w = current_scene
		for e in w.enemies():
			e.process_mode = Node.PROCESS_MODE_DISABLED
		w.player.set_physics_process(false)
		mat = _find_mat(w)
		on_h = float(mat.get_shader_parameter("wallh"))
		var cd = mat.get_shader_parameter("ceil_dark")
		on_d = float(cd) if cd != null else 0.0
		var f = w.field
		if OS.get_environment("SW_HOLE") != "":   # 구멍(크레바스·용암) 가까이 세 곳
			for rm in f.rooms:
				for hh in rm.get("holes", []):
					var hc := Vector2(hh.x + hh.w / 2.0, hh.y + hh.h / 2.0) if hh.get("rect", false) else Vector2(hh.x, hh.y)
					if spots.size() < 3:
						spots.append(w.dungeon.fpos(hc) + Vector2(0, 170))
		if spots.is_empty():
			spots.append(w.player.position)
		for k in (0 if spots.size() >= 3 else 300):   # 벽 밑 두 곳 (서로 떨어진 방)
			var r0 = f.rooms[(k * 7 + 3) % f.rooms.size()]
			var p: Vector2 = w._below_wall(w.dungeon.fpos(Vector2(r0.cx, r0.cy)), r0.R)
			if p != Vector2.INF and (spots.size() < 2 or p.distance_to(spots[1]) > 900):
				spots.append(p + Vector2(0, 90))
				if spots.size() >= 3:
					break
		w.player.position = spots[0]
		w.cam.reset_smoothing()
		t = 0.0
		return false
	var s := step / 2
	if t > 1.2:
		_apply(step % 2 == 1)
		if t < 1.5:
			return false
		root.get_viewport().get_texture().get_image().save_png("%s_%d_%s.png" % [pre, s, "on" if step % 2 == 1 else "off"])
		print("자리 %d %s  FPS %d" % [s, "on" if step % 2 == 1 else "off", Engine.get_frames_per_second()])
		step += 1
		t = 0.9 if step % 2 == 1 else 0.0
		if step >= spots.size() * 2:
			return true
		if step % 2 == 0:
			w.player.position = spots[step / 2]
			w.cam.reset_smoothing()
	return false
