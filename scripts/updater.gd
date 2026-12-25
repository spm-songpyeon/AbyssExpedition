class_name Updater
extends Node
## PC판 자동 업데이트 화면: 켤 때 한 번 pc/manifest.json 을 읽고, 새 판이면 바뀐 묶음만 받아서 다시 켜요.
## (묶음·다시 켜기 규칙은 scripts/packs.gd)
## 끝나면 finished 를 알려요 (받을 게 없거나, 인터넷이 없거나, 실패해서 지금 판으로 계속할 때)

signal finished

const GOLD := Color(0.95, 0.76, 0.31)
static var done := false

var font: Font
var font_r: Font
static var need_exe := false   # 자동으로 못 바꾸는 판이 나왔는지 (이때만 "새 파일을 받아 주세요" 창이 떠요)
var _http: HTTPRequest
var _m := {}            # 서버 판
var _queue: Array = []  # [[묶음 이름, 조각 이름, 조각 번호]]
var _total := 0         # 받을 크기 (바이트)
var _got := 0           # 다 받은 조각 크기 합
var _cur_k := ""
var _layer: CanvasLayer
var _title: Label
var _info: Label
var _bar: ProgressBar


func _init(f: Font, fr: Font) -> void:
	font = f
	font_r = fr


func _ready() -> void:
	if done or not Packs.on() or Packs.restarting:
		_finish.call_deferred()
		return
	done = true
	for t in Packs.info().get("log", []):
		Packs._say(str(t))
	if OS.get_environment("AE_UPDATE_DIR") != "":   # 시험: 지금 판·그림·소리가 제대로 읽히는지
		Packs._say("켜짐: 판 %d · 그림=%s · 소리=%s" % [int(Packs.running().get("seq", 0)), ResourceLoader.exists("res://art/lobby_bg.jpg") and load("res://art/lobby_bg.jpg") != null, ResourceLoader.exists("res://audio/bgm/act1_boss.mp3") and load("res://audio/bgm/act1_boss.mp3") != null])
	if OS.get_environment("AE_TEST") == "1" and OS.get_environment("AE_UPDATE_URL") == "":
		_finish.call_deferred()   # 시험 실행은 인터넷으로 업데이트하지 않아요
		return
	_http = HTTPRequest.new()
	_http.timeout = 8.0
	add_child(_http)
	_http.request_completed.connect(_on_manifest, CONNECT_ONE_SHOT)
	if _http.request(Packs.url() + "manifest.json?t=%d" % Time.get_unix_time_from_system()) != OK:
		_finish.call_deferred()


func _finish() -> void:
	if is_instance_valid(_layer):
		_layer.queue_free()
	finished.emit()


func _on_manifest(res: int, code: int, _h, body: PackedByteArray) -> void:
	if res != HTTPRequest.RESULT_SUCCESS or code != 200:
		Packs._say("판 목록을 못 읽었어요 (%d/%d) → 지금 판으로" % [res, code])
		_finish()
		return
	var j = JSON.parse_string(body.get_string_from_utf8())
	if not (j is Dictionary and j.has("seq") and j.get("packs") is Dictionary):
		_finish()
		return
	_m = j
	if int(_m.seq) <= int(Packs.running().get("seq", 0)):
		Packs._say("최신 판이에요 (%d)" % int(Packs.running().get("seq", 0)))
		_finish()
		return
	if str(_m.get("core", "")) != str(Packs.exe_base().get("core", "")):
		Packs._say("뼈대가 바뀐 판이라 자동으로 못 바꿔요 → exe 새로 받기 알림")
		need_exe = true
		_finish()
		return
	if Packs.info().get("log", []).any(func(t): return str(t).ends_with("붙이기: false")):   # 받아 둔 묶음을 못 붙이는 기기: 같은 업데이트를 되풀이하지 않아요
		Packs._say("받아 둔 묶음을 못 붙여서 가진 판으로 계속해요")
		_finish()
		return
	# 바뀐 묶음만 골라요: exe 에 있거나 이미 받아 둔 묶음은 건너뛰어요
	var st := Packs.state()
	var files: Dictionary = st.get("files", {})
	for k in Packs.KINDS:
		var p: Dictionary = _m.packs.get(k, {})
		var h := str(p.get("hash", ""))
		if h == "" or h == str(Packs.exe_base().get("hash", {}).get(k, "")):
			continue
		if files.has(h) and FileAccess.file_exists(str(files[h])):
			continue
		var parts: Array = p.get("parts", [])
		for i in parts.size():
			_queue.append([k, str(parts[i]), i])
		_total += int(p.get("size", 0))
	Packs._say("새 판 %d: 받을 조각 %d개, %.1fMB" % [int(_m.seq), _queue.size(), _total / 1e6])
	_build_ui()
	DirAccess.make_dir_recursive_absolute(Packs.dir())
	_next()


func _next() -> void:
	if _queue.is_empty():
		_apply()
		return
	var q: Array = _queue[0]
	var k: String = q[0]
	var part_path := Packs.dir().path_join("dl.part")
	if int(q[2]) == 0:   # 묶음의 첫 조각: 모으는 파일을 새로
		var f := FileAccess.open(_tmp(k), FileAccess.WRITE)
		if f == null:
			_fail("파일을 쓸 수 없습니다")
			return
		f.close()
	_cur_k = k
	_http.download_file = part_path
	_http.timeout = 120.0
	_http.request_completed.connect(_on_part, CONNECT_ONE_SHOT)
	if _http.request(Packs.url() + q[1]) != OK:
		_fail("받기를 시작하지 못했습니다")


func _tmp(k: String) -> String:
	return Packs.dir().path_join(k + ".pck.part")


func _on_part(res: int, code: int, _h, _b) -> void:
	if res != HTTPRequest.RESULT_SUCCESS or code != 200:
		_fail("받다가 끊겼습니다 (%d/%d)" % [res, code])
		return
	var q: Array = _queue.pop_front()
	var k: String = q[0]
	var part_path := Packs.dir().path_join("dl.part")
	var data := FileAccess.get_file_as_bytes(part_path)
	var f := FileAccess.open(_tmp(k), FileAccess.READ_WRITE)
	if f == null:
		_fail("파일을 쓸 수 없습니다")
		return
	f.seek_end()
	f.store_buffer(data)
	f.close()
	_got += data.size()
	DirAccess.remove_absolute(part_path)
	# 묶음을 다 받았으면 지문(sha256)을 확인하고 제 이름으로 바꿔요
	if _queue.is_empty() or _queue[0][0] != k:
		var p: Dictionary = _m.packs[k]
		var sha := FileAccess.get_sha256(_tmp(k))
		if sha != str(p.get("sha", "")):
			DirAccess.remove_absolute(_tmp(k))
			_fail("받은 파일이 깨졌습니다")
			return
		var final := Packs.dir().path_join("%s-%s.pck" % [k, str(p.hash).left(12)])
		if FileAccess.file_exists(final):
			DirAccess.remove_absolute(final)
		DirAccess.rename_absolute(_tmp(k), final)
		var st := Packs.state()
		var files: Dictionary = st.get("files", {})
		files[str(p.hash)] = final
		st["files"] = files
		Packs.save_state(st)
		Packs._say("%s 묶음 받음 (%s)" % [k, str(p.hash).left(8)])
	_next()


## 다 받았어요: 새 판을 '쓸 판'으로 적고, 안 쓰는 옛 묶음은 지우고 다시 켜요
func _apply() -> void:
	var st := Packs.state()
	var files: Dictionary = st.get("files", {})
	var hash := {}
	for k in Packs.KINDS:
		hash[k] = str(_m.packs.get(k, {}).get("hash", ""))
	st["active"] = {"seq": int(_m.seq), "hash": hash, "version": str(_m.get("version", "")), "core": str(_m.get("core", ""))}
	for h in files.keys():
		if not hash.values().has(h):
			DirAccess.remove_absolute(str(files[h]))
			files.erase(h)
	st["files"] = files
	Packs.save_state(st)
	Packs._say("새 판 %d 준비 끝 → 다시 켜요" % int(_m.seq))
	if OS.has_feature("mobile"):
		_title.text = "업데이트 완료!"
		_bar.value = 100
		_info.text = "앱을 닫았다가 다시 열면 새 판으로 시작합니다."
		_info.get_parent().add_child(_btn("앱 닫기", Packs.restart))
		return
	if _title:
		_title.text = "업데이트 완료! 다시 켜는 중…"
		_bar.value = 100
	await get_tree().create_timer(0.8).timeout
	Packs.restart()


func _fail(why: String) -> void:
	Packs._say("실패: " + why)
	_queue.clear()
	if not _title:
		_finish()
		return
	_title.text = "업데이트를 받지 못했습니다"
	_info.text = why + "\n지금 판으로 계속할 수 있습니다. 다음에 켤 때 다시 받습니다."
	_info.get_parent().add_child(_btn("지금 판으로 계속", _finish))


func _btn(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = "  %s  " % t
	b.custom_minimum_size = Vector2(220, 46)
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(cb)
	return b


func _process(_dt: float) -> void:
	if _bar == null or _queue.is_empty() or _total <= 0:
		return
	var now := _got + maxi(_http.get_downloaded_bytes(), 0)
	_bar.value = clampf(100.0 * now / _total, 0, 100)
	_info.text = "%s  ·  %.1f / %.1f MB" % [{"code": "코드", "audio": "소리", "art": "그림"}.get(_cur_k, _cur_k), now / 1e6, _total / 1e6]


func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 90
	add_child(_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(dim)
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.07, 0.06, 0.98)
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(26)
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(560, 0)
	pc.position = Vector2(360, 250)
	dim.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	pc.add_child(v)
	_title = _label("새 버전 %s 받는 중…" % str(_m.get("version", "")), 26, GOLD, font)
	v.add_child(_title)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(500, 26)
	_bar.max_value = 100
	v.add_child(_bar)
	_info = _label("준비 중…", 16, Color(0.9, 0.86, 0.78), font_r)
	v.add_child(_info)
	v.add_child(_label("바뀐 부분만 받습니다. 저장(휘장·룬·진행)은 그대로입니다.", 14, Color(0.7, 0.9, 0.7), font_r))


func _label(s: String, sz: int, c: Color, f: Font) -> Label:
	var l := Label.new()
	l.text = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	return l
