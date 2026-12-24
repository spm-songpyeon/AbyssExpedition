extends Node
## 터치 도우미 (폰·태블릿): 손가락으로도 PC 처럼 쓸 수 있게 입력을 먼저 손봐요.
## 1) 같은 자리를 빠르게 두 번 톡 → 더블클릭으로 알려 줘요 (상점에서 사기·끼우기)
## 2) 목록(ScrollContainer) 위에서 손가락을 끌면 그 목록을 스크롤해요.
##    끌고 나서 손을 뗄 때는 손가락 밑 버튼이 눌리지 않게, 뗀 자리를 화면 밖으로 옮겨요.
## PC 마우스 입력은 건드리지 않아요 (손가락에서 바뀐 마우스 입력만 봐요).

const TAP2_T := 0.4       # 두 번 톡 사이 최대 시간 (초)
const TAP2_D := 40.0      # 두 번 톡 사이 최대 거리
const DRAG_START := 12.0  # 이만큼 끌어야 스크롤로 봐요 (살짝 떨린 톡은 그냥 누르기)

var _last_t := -10.0
var _last_p := Vector2.INF
var _sc: ScrollContainer = null
var _moved := 0.0
var _dragging := false
var _eat_release := false
var _finger := -1


func _input(ev: InputEvent) -> void:
	# --- 손가락 (진짜 터치 입력)
	if ev is InputEventScreenTouch:
		if ev.pressed:
			if _finger < 0:   # 첫 손가락만 봐요 (조이스틱과 다른 손가락은 상관없어요)
				_finger = ev.index
				_sc = _scroll_at(ev.position)
				_moved = 0.0
				_dragging = false
		elif ev.index == _finger:
			_finger = -1
			if _dragging:
				_eat_release = true
			_sc = null
			_dragging = false
		return
	if ev is InputEventScreenDrag:
		if ev.index != _finger or _sc == null or not is_instance_valid(_sc):
			return
		_moved += ev.relative.length()
		if not _dragging and _moved > DRAG_START:
			_dragging = true
		if _dragging:
			var k := _sc.get_global_transform().get_scale()   # 화면에 맞게 키운 창: 손가락과 같은 빠르기로
			_sc.scroll_vertical -= int(round(ev.relative.y / k.y))
			_sc.scroll_horizontal -= int(round(ev.relative.x / k.x))
		return
	# --- 손가락에서 바뀐 마우스 입력
	if ev is InputEventMouseButton and ev.device == InputEvent.DEVICE_ID_EMULATION and ev.button_index == MOUSE_BUTTON_LEFT:
		if not ev.pressed and _eat_release:   # 끌어서 스크롤한 뒤 떼기: 버튼이 눌리지 않게
			_eat_release = false
			ev.position = Vector2(-99999, -99999)
			ev.global_position = ev.position
			return
		if ev.pressed:
			var now := Time.get_ticks_msec() / 1000.0
			if now - _last_t < TAP2_T and ev.position.distance_to(_last_p) < TAP2_D:
				ev.double_click = true
				_last_t = -10.0   # 세 번째 톡은 새로 시작
			else:
				_last_t = now
				_last_p = ev.position


## 손가락 밑에 있는 목록 (보이는 것 중 가장 위에 그려진 것)
func _scroll_at(p: Vector2) -> ScrollContainer:
	var best: ScrollContainer = null
	var best_layer := -99999
	for n in get_tree().root.find_children("*", "ScrollContainer", true, false):
		var sc := n as ScrollContainer
		if sc == null or not sc.is_visible_in_tree():
			continue
		if not sc.get_global_rect().has_point(p):
			continue
		var cl := sc.get_canvas_layer_node()
		var layer := cl.layer if cl else 0
		if best == null or layer >= best_layer:   # 같은 층이면 나중(위)에 그려진 것
			best = sc
			best_layer = layer
	return best
