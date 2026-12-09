extends SceneTree
## 메인 화면·멀티 시안 사진: godot --path . --resolution 1280x720 --script res://tools/shot_menu.gd -- <저장 앞이름>
var t := 0.0
var step := 0
var pre := "menu"

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		pre = a[0]
	change_scene_to_file("res://scenes/menu.tscn")

func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, n])
	print("저장: ", n)

func _process(dt: float) -> bool:
	t += dt
	if current_scene == null or t < 0.8:
		return false
	match step:
		0:
			_shot("1_main")
			current_scene.show_screen("multi")
		1:
			_shot("2_multi")
			current_scene.show_screen("room")
		2:
			_shot("3_room")
			return true
	step += 1
	t = 0.0
	return false
