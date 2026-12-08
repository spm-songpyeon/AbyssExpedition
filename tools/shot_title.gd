extends SceneTree
var t := 0.0
func _initialize() -> void:
	change_scene_to_file("res://scenes/title.tscn")
func _process(dt: float) -> bool:
	t += dt
	if t > 1.5:
		root.get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
		return true
	return false
