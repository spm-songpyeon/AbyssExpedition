extends Control
## 메인 화면: 싱글플레이 · 게임 종료 (멀티플레이는 빼기로 했어요)

const GOLD := Color(0.95, 0.76, 0.31)
const DIM := Color(0.8, 0.75, 0.65)
const EDGE := Color(0.55, 0.45, 0.3, 0.9)

var font: Font
var font_r: Font
var _main: Control


func _ready() -> void:
	font = load("res://fonts/Pretendard-Bold.otf")
	font_r = load("res://fonts/Pretendard-Regular.otf")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = DB.tex("res://art/lobby_bg.jpg")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_main = _build_main()


# ------------------------------------------------------------------ 메인
func _build_main() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(420, 0)
	box.position = Vector2(-210, -170)
	box.add_theme_constant_override("separation", 14)
	root.add_child(box)
	box.add_child(_label("심연의 원정대", 64, GOLD, true))
	box.add_child(_label("쿼터뷰 픽셀 로그라이크", 16, DIM, true))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	box.add_child(gap)
	box.add_child(_big_btn("싱글플레이", "혼자 원정을 떠나요", func(): get_tree().change_scene_to_file("res://scenes/title.tscn")))
	box.add_child(_big_btn("게임 종료", "", func(): get_tree().quit(), Color(0.85, 0.55, 0.5)))
	var ver := _label("Godot 버전 · 시험판", 13, Color(0.7, 0.66, 0.6), false)
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.position = Vector2(-220, -34)
	root.add_child(ver)
	return root


func _big_btn(t: String, sub: String, cb: Callable, c := Color.WHITE) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(420, 68 if sub != "" else 56)
	b.focus_mode = Control.FOCUS_NONE
	_style(b)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	b.add_child(v)
	var l := _label(t, 24, c, true)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	if sub != "":
		var s := _label(sub, 13, DIM, true, font_r)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(s)
	b.pressed.connect(cb)
	return b


# ------------------------------------------------------------------ 도우미
func _style(b: Button) -> void:
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = {"normal": Color(0.12, 0.1, 0.08, 0.9), "hover": Color(0.24, 0.18, 0.1, 0.95), "pressed": Color(0.32, 0.24, 0.12), "disabled": Color(0.1, 0.1, 0.1, 0.7)}[st]
		sb.border_color = GOLD if st == "hover" else EDGE
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(5)
		sb.set_content_margin_all(8)
		b.add_theme_stylebox_override(st, sb)


func _label(s: String, sz: int, c: Color, center: bool, f: Font = null) -> Label:
	var l := Label.new()
	l.text = s
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", f if f else font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6 if sz >= 20 else 3)
	return l

