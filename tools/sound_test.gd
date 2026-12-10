extends SceneTree
## 소리 설정 시험: 메인 메뉴·일시정지 창에서 열기 · 슬라이더 → 버스 볼륨 · 0이면 끔 · 저장 · ESC는 이 창만 닫기
## 진짜 설정 파일(user://settings.cfg)은 시험 전 내용으로 되돌려 놓아요. 사진 tools/_shots/snd_menu.png, snd_pause.png
var t := 0.0
var step := 0
var fails := 0
var backup := ""
var had := false

func _ok(c: bool, m: String) -> void:
	print(("  OK  " if c else "  실패 ") + m)
	if not c: fails += 1

func _win(n: Node):
	for c in n.get_children():
		if c.has_method("_pct"): return c
		var w = _win(c)
		if w: return w
	return null

func _btn(n: Node, txt: String):
	for c in n.get_children():
		if c is Button and c.text.strip_edges() == txt: return c
		var b = _btn(c, txt)
		if b: return b
	return null

func _initialize() -> void:
	had = FileAccess.file_exists("user://settings.cfg")
	if had: backup = FileAccess.get_file_as_string("user://settings.cfg")
	change_scene_to_file("res://scenes/menu.tscn")

func _restore() -> void:
	if had:
		var f := FileAccess.open("user://settings.cfg", FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	else:
		DirAccess.remove_absolute("user://settings.cfg")

func _process(dt: float) -> bool:
	t += dt
	var M = root.get_node("Music")
	var G = root.get_node("Game")
	var cs = current_scene
	match step:
		0:
			if t < 1.0: return false
			for b in ["BGM", "SFX", "Monster"]:
				_ok(AudioServer.get_bus_index(b) > 0, "소리 통로 %s 있음" % b)
			var b = _btn(cs, "소리 설정")
			_ok(b != null, "메인 메뉴에 '소리 설정' 버튼")
			b.pressed.emit()
			step = 1; t = 0.0
		1:
			if t < 0.4: return false
			var w = _win(cs)
			_ok(w != null and w.sliders.size() == 4, "소리 설정 창: 슬라이더 4개")
			w.sliders.bgm.value = 50
			w.sliders.mon.value = 0
			var i := AudioServer.get_bus_index("BGM")
			_ok(absf(AudioServer.get_bus_volume_db(i) - linear_to_db(0.5)) < 0.1, "배경음악 50%% → %.1f dB" % AudioServer.get_bus_volume_db(i))
			_ok(AudioServer.is_bus_mute(AudioServer.get_bus_index("Monster")), "몬스터 소리 0 → 꺼짐")
			var cf := ConfigFile.new()
			cf.load("user://settings.cfg")
			_ok(int(cf.get_value("sound", "bgm", -1)) == 50 and int(cf.get_value("sound", "mon", -1)) == 0, "설정 파일에 저장 (배경음악 50, 몬스터 0)")
			w.sliders.master.value = 70
			root.get_viewport().get_texture().get_image().save_png("res://tools/_shots/snd_menu.png")
			step = 2; t = 0.0
		2:
			if t < 0.3: return false
			# 다시 시작한 것처럼: 저장값 다시 읽기
			M.vol = M.VOL_DEF.duplicate()
			M._ready()
			_ok(M.get_vol("bgm") == 50 and M.get_vol("master") == 70 and M.get_vol("mon") == 0, "다시 켜도 값 유지 (마스터 70 · 배경음악 50 · 몬스터 0)")
			_win(cs).queue_free()
			root.get_node("Meta").slot = -1
			G.new_run("glad", 0, 0, "")
			G.act = 0
			G.in_town = false
			change_scene_to_file("res://scenes/world.tscn")
			step = 3; t = 0.0
		3:
			if cs == null or cs.get("player") == null or t < 2.5: return false
			if cs.hud.augs_open(): cs.hud.pick_aug(str(cs.hud._aug_cards[0].id))
			cs.hud.toggle_pause()
			step = 4; t = 0.0
		4:
			if t < 0.3: return false
			var b = _btn(cs.hud, "소리 설정")
			_ok(b != null, "일시정지 창에 '소리 설정' 버튼")
			b.pressed.emit()
			step = 5; t = 0.0
		5:
			if t < 0.4: return false
			_ok(_win(cs.hud) != null, "일시정지 중에 소리 설정 창 열림")
			root.get_viewport().get_texture().get_image().save_png("res://tools/_shots/snd_pause.png")
			var ev := InputEventKey.new()
			ev.keycode = KEY_ESCAPE
			ev.pressed = true
			root.push_input(ev)
			step = 6; t = 0.0
		6:
			if t < 0.4: return false
			_ok(_win(cs.hud) == null, "ESC: 소리 설정 창 닫힘")
			_ok(paused, "ESC: 일시정지 창은 그대로")
			_restore()
			print("결과: 실패 %d개" % fails)
			return true
	return false
