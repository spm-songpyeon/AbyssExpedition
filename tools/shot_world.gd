extends SceneTree
## 장면 스크린샷: godot --path . --script res://tools/shot_world.gd -- <town|막번호> <저장할 png> [카메라 배율]
## 화면이 있어야 해서 --headless 없이 실행해요.

var t := 0.0
var out := "shot.png"
var zoom := 0.0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var g = root.get_node("Game")
	g.new_run("glad", 1, 0)
	if a.size() > 0 and a[0] != "town":
		g.in_town = false
		g.act = int(a[0]) - 1
	if a.size() > 1:
		out = a[1]
	if a.size() > 2:
		zoom = float(a[2])
	change_scene_to_file("res://scenes/world.tscn")


func _process(dt: float) -> bool:
	t += dt
	if zoom > 0.0 and t > 0.5 and current_scene and current_scene.get("cam"):
		current_scene.cam.zoom = Vector2(zoom, zoom)
	if t > 1.5:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(out)
		print("저장: ", out)
		return true
	return false
