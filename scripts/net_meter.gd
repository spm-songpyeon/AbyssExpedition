extends CanvasLayer
## 멀티 렉 측정기: 멀티로 원정 중이면 화면 왼쪽 위(지역 이름 아래)에 작게 떠요. 누르면 접었다 펴요.
## 렉이 생기면 이 화면을 찍어 보내 주세요. 어디가 막히는지 알 수 있어요.
##   프레임 = 내 화면 초당 그림 수 (낮으면 내 기기가 버거움)
##   올림 = 내가 1초에 보낸 소식 수와 양 · 밀림 = 아직 모두가 못 받은 꼭-가야-할 메시지 · 되감기 = 처음부터 다시 보낸 횟수
##   (사람별) 받음 = 그 사람 소식이 1초에 몇 번 왔는지 · 왕복 = 내 메시지가 갔다가 '받았어요'가 돌아오기까지
##            흔들림 = 도착 간격이 들쭉날쭉한 정도 (그만큼 늦춰 그려요) · 밀림 = 그 사람이 아직 못 받은 내 메시지

var _box: PanelContainer
var _lbl: RichTextLabel
var _t := 0.0
var _small := false
var _drag := false          # 끌어서 옮기는 중
var _moved := false         # 누른 뒤 움직였는지 (안 움직였으면 접기·펴기)
var _grab := Vector2.ZERO
static var _pos := Vector2.INF   # 사용자가 옮긴 자리 (이번 실행 동안 기억)


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_box = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.55)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(5)
	_box.add_theme_stylebox_override("panel", sb)
	_box.position = Vector2(12, 90)
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	# 누르고 끌면 옮겨요 · 그냥 누르면 접었다 펴요 (손가락도 똑같이)
	_box.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			var wd = Net.world() if Net.online else null   # 끄는 동안 캐릭터가 따라 걷지 않게
			if wd != null and "_no_hold" in wd:
				wd._no_hold = ev.pressed
			if ev.pressed:
				_drag = true
				_moved = false
				_grab = ev.global_position - _box.position
			else:
				_drag = false
				if not _moved:
					_small = not _small
					_t = 0.0
			_box.accept_event()
		elif ev is InputEventMouseMotion and _drag:
			var np: Vector2 = ev.global_position - _grab
			if np.distance_to(_box.position) > 4.0 or _moved:
				_moved = true
				var vs := _box.get_viewport_rect().size
				_pos = np.clamp(Vector2.ZERO, vs - _box.size)
				_box.position = _pos
			_box.accept_event())
	add_child(_box)
	_lbl = RichTextLabel.new()
	_lbl.bbcode_enabled = true
	_lbl.fit_content = true
	_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_lbl.scroll_active = false
	_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl.add_theme_font_size_override("normal_font_size", 11)
	_box.add_child(_lbl)
	_box.visible = false


func _process(dt: float) -> void:
	var w = Net.world() if Net.online else null
	_box.visible = w != null and not (w.get("hud") != null and w.hud.party.on)   # 우리 팀 창을 볼 때는 비켜 줘요
	if not _box.visible:
		return
	if _pos != Vector2.INF:   # 사용자가 옮겨 둔 자리
		_box.position = _pos
	else:
		_box.position = Vector2(12, 118.0 if (w.has_method("tp_keys") and w.tp_keys() != "" and not Game.touch) else 90.0)   # 포탈 키 안내 줄 밑으로
		var fh: float = w.hud._frames_h if w.get("hud") != null else 0.0
		if fh > 0.0:   # 파티 칸(이름·체력, 휴대폰은 누르는 곳)을 가리지 않게 그 옆으로 · 세로 화면은 그 아래로
			var vz := _box.get_viewport_rect().size
			_box.position = Vector2(12, 98.0 + fh) if vz.y > vz.x else Vector2(284, 90)
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.5
	_lbl.text = _text()
	_box.reset_size()


static func _c(v: float, ok: float, bad: float, s: String) -> String:   # 좋음 흰색 · 애매 노랑 · 나쁨 빨강 (큰 값이 나쁜 것)
	var col := "#e8e8e8" if v <= ok else ("#ffd25a" if v <= bad else "#ff6a5a")
	return "[color=%s]%s[/color]" % [col, s]


func _text() -> String:
	var fps := Engine.get_frames_per_second()
	var s := "[b]통신[/b] 프레임 " + _c(60.0 - fps, 15, 30, str(int(fps)))
	var st: Dictionary = Web.stats()
	if not st.is_empty():
		s += " · 올림 %s/초 %.1fKB/s" % [_c(20.0 - float(st.get("up", 0)), 6, 12, str(int(st.get("up", 0)))), float(st.get("kb", 0))]
		s += " · 밀림 " + _c(float(st.get("ob", 0)), 30, 150, str(int(st.get("ob", 0))))
		s += " · 되감기 " + _c(float(st.get("rew", 0)), 0, 2, str(int(st.get("rew", 0))))
		if int(st.get("fail", 0)) > 0:
			s += " · [color=#ff6a5a]실패 %d[/color]" % int(st.get("fail", 0))
	s += " · 효과 " + ["모두 보기", "남의 것 줄임", "모두 줄임"][Game.lite_level()]
	if _small:
		return s + "  [color=#9c958a](눌러서 펼치기)[/color]"
	var peers: Dictionary = st.get("peers", {})
	for pid in Net.roster:
		if int(pid) == Net.me:
			continue
		var nm := str(Net.roster[pid].get("n", "동료"))
		var parts: Array = []
		var p: Dictionary = peers.get(str(pid), {})
		if not p.is_empty():
			parts.append("받음 " + _c(20.0 - float(p.get("hz", 0)), 6, 12, "%d/초" % int(p.get("hz", 0))))
			parts.append("왕복 " + _c(float(p.get("rtt", 0)), 400, 1000, "%dms" % int(p.get("rtt", 0))))
			parts.append("밀림 " + _c(float(p.get("behind", 0)), 30, 150, str(int(p.get("behind", 0)))))
		elif not st.is_empty():
			parts.append("[color=#ff6a5a]연결 안 됨[/color]")
		var c: Dictionary = Net._clk.get(int(pid), {})
		if not c.is_empty():
			parts.append("흔들림 " + _c(float(c.delay) * 1000.0, 200, 400, "%dms" % int(float(c.delay) * 1000.0)))
		s += "\n%s: %s" % [nm, " · ".join(parts)]
	return s
