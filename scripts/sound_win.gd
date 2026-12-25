class_name SoundWin
extends ColorRect
## 설정 창: 화면 모드(창모드·전체화면·전체창모드) + 소리 (마스터·배경음악·효과음·몬스터 소리, 0~100). 메인 메뉴와 일시정지 창에서 열어요.
## 움직이면 바로 적용되고 user://settings.cfg 에 저장돼요 (Music.set_vol).

const Fit := preload("res://scripts/phone_fit.gd")   # 휴대폰 화면 맞춤 (창 키우기 · 세로 화면)
const GOLD := Color(0.95, 0.76, 0.31)
const ROWS := [["master", "마스터 볼륨"], ["bgm", "배경음악"], ["sfx", "효과음"], ["mon", "몬스터 소리"]]

var font: Font
var font_r: Font
var sliders := {}
var scr_btns := {}
const LITE_ROWS := [[-1, "자동"], [0, "모두 보기"], [1, "남의 것 줄이기"], [2, "모두 줄이기"]]
const LITE_TIPS := [
	"자동: 웹판으로 여럿이 할 때만 다른 사람 스킬 효과를 줄입니다. 혼자 할 때는 모두 보여 줍니다.",
	"모두 보기: 모든 스킬 효과를 보여 줍니다.",
	"남의 것 줄이기: 내 스킬 효과는 보이고, 다른 사람 스킬 효과 그림은 그리지 않습니다.",
	"모두 줄이기: 스킬 효과 그림을 그리지 않습니다 (가장 가볍습니다). 몬스터·보스 경고 표시는 그대로입니다.",
]
var _lite_tip: Label
const SCREEN_ROWS := [["window", "창모드"], ["borderless", "전체창모드"], ["full", "전체화면"]]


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
	Fit.win(cc, pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	pc.add_child(v)
	var t := Label.new()
	t.text = "설정"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_override("font", font)
	t.add_theme_font_size_override("font_size", 26)
	t.add_theme_color_override("font_color", GOLD)
	v.add_child(t)
	if not OS.has_feature("mobile"):   # 휴대폰 앱은 늘 꽉 찬 화면이라 고를 게 없어요
		v.add_child(_head("화면"))
		v.add_child(_screen_row())
	v.add_child(_head("조작"))
	v.add_child(_ctrl_row())
	if not Game.touch:
		var kt := Label.new()
		kt.text = "Tab 우리 팀 장비 · M 지도 · C 캐릭터 · Enter 채팅(멀티)"
		kt.add_theme_font_override("font", font_r)
		kt.add_theme_font_size_override("font_size", 13)
		kt.add_theme_color_override("font_color", Color(0.7, 0.66, 0.6))
		v.add_child(kt)
	v.add_child(_head("그래픽 · 스킬 효과 (화면이 끊기면 줄여 보세요)"))
	v.add_child(_lite_row())
	_lite_tip = Label.new()
	_lite_tip.add_theme_font_override("font", font_r)
	_lite_tip.add_theme_font_size_override("font_size", 13)
	_lite_tip.add_theme_color_override("font_color", Color(0.7, 0.66, 0.6))
	_lite_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lite_tip.custom_minimum_size = Vector2(430, 0)
	v.add_child(_lite_tip)
	_lite_tip.text = LITE_TIPS[Game.lite + 1]
	v.add_child(_flash_row())
	v.add_child(_head("소리"))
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


func _head(s: String) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Color(0.75, 0.62, 0.4))
	return l


## 화면 모드: 세 버튼 중 하나만 켜져요 (누르면 바로 바뀌고 저장)
func _screen_row() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var grp := ButtonGroup.new()
	for r in SCREEN_ROWS:
		var key := str(r[0])
		var b := Button.new()
		b.text = str(r[1])
		b.toggle_mode = true
		b.button_group = grp
		b.button_pressed = Music.screen == key
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 38)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", 16)
		b.add_theme_color_override("font_pressed_color", GOLD)
		b.add_theme_color_override("font_hover_pressed_color", GOLD)
		b.pressed.connect(func(): Music.set_screen(key))
		scr_btns[key] = b
		h.add_child(b)
	return h


## 조작: 방향키 / 마우스 (누르면 바로 저장)
func _ctrl_row() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var grp := ButtonGroup.new()
	for r in [["keys", "방향키 + QWER\n(자동 조준)"], ["mouse", "마우스 + QWER\n(커서 조준)"]]:
		var key := str(r[0])
		var b := Button.new()
		b.text = str(r[1])
		b.toggle_mode = true
		b.button_group = grp
		b.button_pressed = Game.ctrl == key
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 52)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_color_override("font_pressed_color", GOLD)
		b.add_theme_color_override("font_hover_pressed_color", GOLD)
		b.pressed.connect(func(): Game.set_ctrl(key))
		h.add_child(b)
	return h


## 가벼운 모드: 네 버튼 중 하나 (누르면 바로 적용·저장)
func _lite_row() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var grp := ButtonGroup.new()
	for r in LITE_ROWS:
		var lv := int(r[0])
		var b := Button.new()
		b.text = str(r[1])
		b.toggle_mode = true
		b.button_group = grp
		b.button_pressed = Game.lite == lv
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 38)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_color_override("font_pressed_color", GOLD)
		b.add_theme_color_override("font_hover_pressed_color", GOLD)
		b.pressed.connect(func():
			Game.set_lite(lv)
			_lite_tip.text = LITE_TIPS[lv + 1])
		h.add_child(b)
	return h


## 번쩍임 약하게: 맞은 몬스터가 하얗게 번쩍이는 것을 줄여요 (눈이 부시거나 어지러운 사람용)
func _flash_row() -> Control:
	var b := CheckButton.new()
	b.text = "번쩍임 약하게 (몬스터가 맞을 때 하얀 빛)"
	b.button_pressed = Game.weak_flash
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 15)
	b.toggled.connect(func(on: bool): Game.set_weak_flash(on))
	return b


## Alt+Enter 등으로 밖에서 바뀌어도 버튼이 따라가게
func _process(_dt: float) -> void:
	for k in scr_btns:
		if scr_btns[k].button_pressed != (Music.screen == k):
			scr_btns[k].set_pressed_no_signal(Music.screen == k)


func _pct(x: float) -> String:
	return "끔" if x <= 0 else "%d%%" % int(x)


## ESC: 이 창만 닫아요 (뒤의 일시정지 창은 그대로)
func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		queue_free()
