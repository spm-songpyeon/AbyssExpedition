class_name SoundWin
extends ColorRect
## 소리 설정 창: 마스터·배경음악·효과음·몬스터 소리 (0~100). 메인 메뉴와 일시정지 창에서 열어요.
## 움직이면 바로 적용되고 user://settings.cfg 에 저장돼요 (Music.set_vol).

const GOLD := Color(0.95, 0.76, 0.31)
const ROWS := [["master", "마스터 볼륨"], ["bgm", "배경음악"], ["sfx", "효과음"], ["mon", "몬스터 소리"]]

var font: Font
var font_r: Font
var sliders := {}


static func open(parent: Node) -> SoundWin:
	var w := SoundWin.new()
	parent.add_child(w)
	return w


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # 일시정지 중에도
	font = load("res://fonts/Pretendard-Bold.otf")
	font_r = load("res://fonts/Pretendard-Regular.otf")
	color = Color(0, 0, 0, 0.55)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.075, 0.065, 0.97)
	sb.border_color = Color(0.55, 0.42, 0.22)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(24)
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(480, 0)
	var cc := CenterContainer.new()   # 화면 가운데
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	cc.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	pc.add_child(v)
	var t := Label.new()
	t.text = "소리 설정"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_override("font", font)
	t.add_theme_font_size_override("font_size", 26)
	t.add_theme_color_override("font_color", GOLD)
	v.add_child(t)
	for r in ROWS:
		v.add_child(_row(str(r[0]), str(r[1])))
	var close := Button.new()
	close.text = "닫기"
	close.custom_minimum_size = Vector2(160, 42)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.focus_mode = Control.FOCUS_NONE
	close.add_theme_font_override("font", font)
	close.add_theme_font_size_override("font_size", 17)
	close.pressed.connect(queue_free)
	v.add_child(close)


func _row(key: String, name_s: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var l := Label.new()
	l.text = name_s
	l.custom_minimum_size = Vector2(120, 0)
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", 17)
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.step = 5
	s.value = Music.get_vol(key)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(220, 24)
	s.focus_mode = Control.FOCUS_NONE
	h.add_child(s)
	var n := Label.new()
	n.custom_minimum_size = Vector2(56, 0)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	n.add_theme_font_override("font", font_r)
	n.add_theme_font_size_override("font_size", 16)
	n.text = _pct(s.value)
	h.add_child(n)
	s.value_changed.connect(func(x: float):
		Music.set_vol(key, int(x))
		n.text = _pct(x))
	sliders[key] = s
	return h


func _pct(x: float) -> String:
	return "끔" if x <= 0 else "%d%%" % int(x)


## ESC: 이 창만 닫아요 (뒤의 일시정지 창은 그대로)
func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		queue_free()
