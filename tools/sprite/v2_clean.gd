extends SceneTree
## 새 SD 시트에 남은 밝은 하늘색 배경 조각 지우기 (망토·머리카락 틈). 하늘색 옷이 있는 영웅에게는 쓰지 마세요
## godot --headless --path . -s tools/sprite/v2_clean.gd -- <영웅 id> [mark] [eyes]   (eyes: 파란 눈이 있는 영웅, 눈 높이는 건드리지 않아요 · mark: 지우지 않고 분홍색으로 표시한 그림만 tools/_shots 에 저장)

func _bg(c: Color) -> bool:
	return c.a > 0.5 and c.g > 0.42 and c.b > 0.42 and c.g - c.r > 0.2 and c.b - c.r > 0.2 and absf(c.g - c.b) < 0.16

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var p := "res://art/heroes/%s_v2.png" % a[0]
	var im := Image.load_from_file(ProjectSettings.globalize_path(p))
	im.convert(Image.FORMAT_RGBA8)
	var mark := "mark" in a
	var eyes := "eyes" in a
	var ch := im.get_height() / 16   # 걷기 8줄 + 대기 8줄
	var n := 0
	for y in im.get_height():
		var fy := float(y % ch) / ch
		if eyes and fy > 0.26 and fy < 0.385:
			continue
		for x in im.get_width():
			if _bg(im.get_pixel(x, y)):
				n += 1
				im.set_pixel(x, y, Color(1, 0, 1) if mark else Color(0, 0, 0, 0))
	print("%s: 하늘색 조각 %d픽셀 %s" % [a[0], n, "표시" if mark else "지움"])
	if mark:
		im.save_png("res://tools/_shots/%s_mark.png" % a[0])
	else:
		im.save_png(p)
	quit()
