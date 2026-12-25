extends CanvasLayer
## 휴대폰을 세로로 들면 잠깐 "가로로 돌리면 더 넓게 보여요" (세로로도 할 수 있어요: phone_fit.gd). 켤 때마다 한 번만

const Fit := preload("res://scripts/phone_fit.gd")
const SHOW := 4.5
var _t := -1.0          # 보여 준 시간 (-1 = 아직 안 보여 줌)

var _c: Control
var _font: Font


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = load("res://fonts/Pretendard-Bold.otf")
	_c = Control.new()
	_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_c.draw.connect(_draw_c)
	add_child(_c)


func _process(dt: float) -> void:
	var v: bool = Game.touch and Fit.tall and _t < SHOW
	if v:
		_t = maxf(0.0, _t) + minf(dt, 0.1)
		_c.queue_redraw()
	elif _t >= 0.0:   # 가로로 돌렸으면 다시 안 띄워요
		_t = SHOW
	_c.visible = v


func _draw_c() -> void:
	var s := _c.size
	var al := clampf(minf(_t / 0.3, (SHOW - _t) / 0.6), 0.0, 1.0)
	var t := "가로로 돌리면 더 넓게 보입니다"
	var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var r := Rect2(s.x / 2 - (w + 90) / 2, s.y * 0.3, w + 90, 56)   # 아래에 두면 큰 단추(다음 · 출발)를 가려요
	_c.draw_rect(r, Color(0.05, 0.04, 0.06, 0.92 * al))
	_c.draw_rect(r, Color(0.95, 0.76, 0.31, 0.8 * al), false, 2.0)
	# 휴대폰 그림이 옆으로 눕는 모양
	_c.draw_set_transform(r.position + Vector2(36, 28), sin(Time.get_ticks_msec() / 500.0) * 0.6, Vector2.ONE)
	_c.draw_rect(Rect2(-9, -16, 18, 32), Color(0.95, 0.76, 0.31, al), false, 2.5)
	_c.draw_set_transform(Vector2.ZERO)
	_c.draw_string(_font, r.position + Vector2(68, 35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.95, 0.9, 0.8, al))
