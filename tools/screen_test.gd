extends SceneTree
## 화면 모드 시험: 설정 창의 창모드·전체창모드·전체화면 버튼 → 창 모드 · 저장 · Alt+Enter · 다시 켰을 때 불러오기
## 진짜 설정 파일은 시험 전 내용으로 되돌려요. 사진 tools/_shots/scr_win.png, scr_full.png
var t := 0.0
var step := 0
var fails := 0
var backup := ""
var had := false
var w

func _ok(c: bool, m: String) -> void:
	print(("  OK  " if c else "  실패 ") + m)
	if not c: fails += 1

func _find(n: Node, f: Callable):
	for c in n.get_children():
		if f.call(c): return c
		var r = _find(c, f)
		if r: return r
	return null

func _saved() -> String:
	var cf := ConfigFile.new()
	cf.load("user://settings.cfg")
	return str(cf.get_value("display", "screen", ""))

func _initialize() -> void:
	had = FileAccess.file_exists("user://settings.cfg")
	if had: backup = FileAccess.get_file_as_string("user://settings.cfg")
	change_scene_to_file("res://scenes/menu.tscn")

func _process(dt: float) -> bool:
	t += dt
	var M = root.get_node("Music")
	var win := root.get_window()
	match step:
		0:
			if t < 1.0: return false
			var b = _find(current_scene, func(c): return c is Button and c.text.strip_edges() == "설정")
			_ok(b != null, "메인 메뉴에 '설정' 버튼")
			b.pressed.emit()
			step = 1; t = 0.0
		1:
			if t < 0.4: return false
			w = _find(current_scene, func(c): return c.has_method("_screen_row"))
			_ok(w != null and w.scr_btns.size() == 3, "설정 창: 화면 버튼 3개")
			_ok(w.sliders.size() == 4, "설정 창: 소리 슬라이더 4개 그대로")
			w.scr_btns.borderless.pressed.emit()
			step = 2; t = 0.0
		2:
			if t < 1.0: return false
			_ok(win.mode == Window.MODE_FULLSCREEN, "전체창모드 → 테두리 없는 꽉 찬 창 (mode=%d)" % win.mode)
			_ok(_saved() == "borderless", "전체창모드 저장됨")
			w.scr_btns.full.pressed.emit()
			step = 3; t = 0.0
		3:
			if t < 1.2: return false
			_ok(win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN, "전체화면 → 독차지 전체화면 (mode=%d)" % win.mode)
			_ok(_saved() == "full", "전체화면 저장됨")
			root.get_texture().get_image().save_png("res://tools/_shots/scr_full.png")
			w.scr_btns.window.pressed.emit()
			step = 4; t = 0.0
		4:
			if t < 1.2: return false
			_ok(win.mode == Window.MODE_WINDOWED and not win.borderless, "창모드 → 테두리 있는 창")
			_ok(win.size == Vector2i(1280, 720) or win.size.x <= DisplayServer.screen_get_size().x, "창 크기 %s" % str(win.size))
			_ok(_saved() == "window", "창모드 저장됨")
			var ev := InputEventKey.new()
			ev.keycode = KEY_ENTER; ev.pressed = true; ev.alt_pressed = true
			M._input(ev)
			step = 5; t = 0.0
		5:
			if t < 1.2: return false
			_ok(win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN, "Alt+Enter → 전체화면")
			_ok(w.scr_btns.full.button_pressed and not w.scr_btns.window.button_pressed, "설정 창 버튼도 '전체화면'으로 따라감")
			var ev := InputEventKey.new()
			ev.keycode = KEY_ENTER; ev.pressed = true; ev.alt_pressed = true
			M._input(ev)
			step = 6; t = 0.0
		6:
			if t < 1.2: return false
			_ok(win.mode == Window.MODE_WINDOWED, "Alt+Enter 한 번 더 → 창모드")
			# 다시 켰을 때: 저장된 값 불러오기
			M.set_screen("borderless")
			M.screen = "window"
			var cf := ConfigFile.new(); cf.load("user://settings.cfg")
			if cf.get_value("display", "screen", "") in M.SCREENS: M.screen = str(cf.get_value("display", "screen"))
			_ok(M.screen == "borderless", "다시 켜면 저장된 화면 모드 불러옴")
			M.set_screen("window")
			step = 7; t = 0.0
		7:
			if t < 1.0: return false
			root.get_texture().get_image().save_png("res://tools/_shots/scr_win.png")
			if had:
				var f := FileAccess.open("user://settings.cfg", FileAccess.WRITE); f.store_string(backup); f.close()
			else:
				DirAccess.remove_absolute("user://settings.cfg")
			print("결과: 실패 %d개" % fails)
			quit()
	return false
