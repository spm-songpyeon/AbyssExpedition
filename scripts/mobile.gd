extends Node
## 휴대폰 앱(APK) 도우미. game.gd 가 앱에서만 붙여요 (웹판·PC판에는 없어요)
## 1) 뒤로 가기: 게임이 꺼지는 대신 Esc 처럼 열린 창을 닫아요 (끄기는 메인 화면의 '게임 종료')
## 2) 자판이 올라와 글 쓰는 칸을 가리면, 칸이 보일 만큼 화면을 위로 올려요
## (class_name 을 쓰면 PC판 뼈대가 바뀌어서 load 로 불러요)

const GAP := 14.0          # 글칸과 자판 사이 (게임 화면 좌표)
var _up := 0.0
var fake_kb := 0.0         # 시험용: 자판 높이 (창 픽셀)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().quit_on_go_back = false
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)   # 가로로만, 어느 쪽으로 눕혀도


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()


func back() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if _up > 0.0 and (f is LineEdit or f is TextEdit):   # 자판이 올라와 있으면 글쓰기만 그만둬요
		f.release_focus()
		return
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = KEY_ESCAPE
		ev.physical_keycode = KEY_ESCAPE
		ev.pressed = down
		Input.parse_input_event(ev)


func _process(_dt: float) -> void:
	var up := _need()
	if is_equal_approx(up, _up):
		return
	_up = up
	get_tree().root.global_canvas_transform = Transform2D(0.0, Vector2(0, -up))


## 글칸이 자판에 가리지 않으려면 화면을 얼마나 올려야 하는지
func _need() -> float:
	var root := get_tree().root
	var f := root.gui_get_focus_owner()
	if not (f is LineEdit or f is TextEdit):
		return 0.0
	var kb := fake_kb if fake_kb > 0.0 else float(DisplayServer.virtual_keyboard_get_height())
	if kb <= 0.0:
		return 0.0
	var h := root.get_visible_rect().size.y
	var top := h - kb * h / maxf(1.0, float(root.size.y))   # 자판 윗변 (게임 화면 좌표)
	var r := (f as Control).get_global_rect()
	return clampf(r.end.y + GAP - top, 0.0, maxf(0.0, r.position.y - GAP))   # 칸 윗부분이 화면 밖으로 나가지는 않게
