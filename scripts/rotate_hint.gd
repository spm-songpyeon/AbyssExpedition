extends CanvasLayer
## 휴대폰을 세로로 들고 있으면 "가로로 돌려 주세요" (게임은 가로 화면용이에요)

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


func _process(_dt: float) -> void:
	var v := Game.touch and _c.size.y > _c.size.x
	_c.mouse_filter = Control.MOUSE_FILTER_STOP if v else Control.MOUSE_FILTER_IGNORE
	_c.visible = v
	if v:
		_c.queue_redraw()


func _draw_c() -> void:
	var s := _c.size
	_c.draw_rect(Rect2(Vector2.ZERO, s), Color(0.03, 0.025, 0.04, 0.96))
	var c := s / 2
	var a := sin(Time.get_ticks_msec() / 500.0) * 0.6
	# 휴대폰 그림이 옆으로 눕는 모양
	_c.draw_set_transform(c + Vector2(0, -60), a, Vector2.ONE)
	_c.draw_rect(Rect2(-34, -60, 68, 120), Color(0.95, 0.76, 0.31), false, 5.0)
	_c.draw_circle(Vector2(0, 46), 5, Color(0.95, 0.76, 0.31))
	_c.draw_set_transform(Vector2.ZERO)
	for i in 2:
		var t: String = ["휴대폰을 가로로 돌려 주세요", "이 게임은 가로 화면에서 해요"][i]
		var sz: int = [34, 20][i]
		var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		_c.draw_string(_font, Vector2(c.x - w / 2, c.y + 70 + i * 44), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0.95, 0.9, 0.8) if i == 0 else Color(0.7, 0.66, 0.6))
