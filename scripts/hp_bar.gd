class_name EnemyHpBar
extends Node2D
## 일반 몬스터 머리 위 체력바 (중간 보스·보스는 화면 위 큰 체력바를 써요)
## 한 대라도 맞으면 보여요. 다 찬 몬스터는 화면이 어지럽지 않게 숨겨요.

const W := 40.0
const H := 5.0

var e: Enemy
var _last := -1.0


func _init(owner_e: Enemy) -> void:
	e = owner_e
	z_index = 20
	z_as_relative = false


func _process(_dt: float) -> void:
	var r := e.hp / maxf(1.0, e.mhp)
	visible = not e.dead and (r < 0.999 or not e.elite.is_empty())   # 엘리트는 늘 이름·체력바
	if visible:
		position = Vector2(0, -e.sprite.top() - 10.0 - e.sprite.lift)
		if r != _last:
			_last = r
			queue_redraw()


func _draw() -> void:
	var r := clampf(e.hp / maxf(1.0, e.mhp), 0.0, 1.0)
	var w := W * clampf(e.radius / 16.0, 0.8, 1.6)
	var x := -w / 2.0
	draw_rect(Rect2(x - 1, -1, w + 2, H + 2), Color(0, 0, 0, 0.75))
	draw_rect(Rect2(x, 0, w, H), Color(0.25, 0.06, 0.06, 0.9))
	var c := Color(0.9, 0.2, 0.18) if r > 0.3 else Color(1, 0.45, 0.2)
	draw_rect(Rect2(x, 0, w * r, H), c)
	if not e.elite.is_empty():   # 엘리트: 금테 + 이름 (접두어 색)
		draw_rect(Rect2(x - 1, -1, w + 2, H + 2), Color(0.95, 0.76, 0.31), false, 1.0)
		var f := ThemeDB.fallback_font
		draw_string_outline(f, Vector2(-80, -4), e.display_name, HORIZONTAL_ALIGNMENT_CENTER, 160, 12, 3, Color(0, 0, 0, 0.8))
		draw_string(f, Vector2(-80, -4), e.display_name, HORIZONTAL_ALIGNMENT_CENTER, 160, 12, e.elite_col())
