extends SceneTree
## 8칸 그림의 마지막 칸을 바로 앞 칸으로 덮어써요 (Gemini 표시가 그림 위에 반투명으로 겹친 경우). 인자: 그림.png
func _initialize() -> void:
	var f := OS.get_cmdline_user_args()[0]
	var im := Image.load_from_file(f)
	im.convert(Image.FORMAT_RGBA8)
	var fw := im.get_width() / 8
	var h := im.get_height()
	im.fill_rect(Rect2i(fw * 7, 0, fw, h), Color(0, 0, 0, 0))
	im.blit_rect(im, Rect2i(fw * 6, 0, fw, h), Vector2i(fw * 7, 0))
	im.save_png(f)
	print("마지막 칸을 7번째 칸으로 바꿈: ", f.get_file())
	quit()
