extends SceneTree
## 새 버전 알림 사진: AE_UPD_TEST='{"version":"0.0.5",...}' godot --path . --script res://tools/shot_update.gd -- <저장 경로.png>
var t := 0.0
func _initialize() -> void:
	change_scene_to_file("res://scenes/menu.tscn")
func _process(dt: float) -> bool:
	t += dt
	if t < 1.5: return false
	print("새 버전 비교: 0.0.10 > 0.0.9 = %s, 0.0.4 > 0.0.4 = %s" % [UpdateCheck.newer("0.0.10", "0.0.9"), UpdateCheck.newer("0.0.4", "0.0.4")])
	root.get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	return true
