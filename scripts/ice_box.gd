class_name IceBox
extends Node2D
## 얼어붙은 모습 (웹판 P.frz): 캐릭터에 반투명 얼음 상자를 씌워요. 플레이어와 멀티 그림자(Ghost)가 같이 써요.
## t 가 0보다 크면 보여요 (주인이 매 프레임 t 를 넣어 줘요).

var t := 0.0


func _ready() -> void:
	z_index = 2


func set_t(v: float) -> void:
	if (v > 0.0) != (t > 0.0) or v > 0.0:
		queue_redraw()
	t = v


func _draw() -> void:
	if t <= 0.0:
		return
	var r := Rect2(-17, -46, 34, 50)
	draw_rect(r, Color(0.67, 0.88, 1, 0.45))
	draw_rect(r, Color(0.9, 0.97, 1, 0.9), false, 2.0)
	draw_line(Vector2(-11, -40), Vector2(-11, -6), Color(1, 1, 1, 0.5), 3.0)   # 반짝이는 결
	draw_line(Vector2(6, -42), Vector2(12, -30), Color(1, 1, 1, 0.35), 2.0)
