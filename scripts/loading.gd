extends CanvasLayer
## 로딩 화면: 다음 막 맵을 다 만들 때까지 (Game.go_when_ready). 장면이 바뀌어도 남아 있다가
## 새 장면 준비가 끝나면(Game.loading_done) 천천히 사라져요.
## 맵은 화면마다 나눠 만들어서 이 화면은 계속 움직여요 (웹판 멀티도 연결이 끊기지 않아요).

const TIPS := [
	"G: 보물상자·제단·모닥불 쓰기",
	"멀티: 보물상자를 누가 열든 모두 같은 보상을 받습니다",
	"멀티: 축복의 제단은 한 사람이 켜도 모두 축복을 고릅니다",
	"Enter: 게임 안 채팅",
	"마법의 돌로 스킬 증강 카드를 다시 뽑을 수 있습니다",
	"체력이 낮으면 1번을 눌러 체력 물약을 쓰세요",
	"모닥불 근처에서는 체력·마나가 빠르게 회복됩니다",
	"중간보스를 쓰러뜨려야 보스방 관문이 열립니다",
]

var ready_cb: Callable = Callable()   # 맵이 다 되면 한 번 불러요
var _act := -1                       # 기다리는 막 (-1 = 기다릴 맵 없음, 장면만 바꿔요)
var _title := ""
var _t := 0.0
var _shown := 0.0                    # 막대에 보이는 값 (부드럽게 따라가요)
var _fade := -1.0                    # 사라지는 중 (남은 시간)
var _tip := 0
var _c: Control
var _font: Font


func _ready() -> void:
	layer = 200
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = load("res://fonts/Pretendard-Bold.otf")
	_c = Control.new()
	_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_STOP   # 뒤의 게임은 못 눌러요
	_c.draw.connect(_draw_c)
	add_child(_c)
	_tip = randi() % TIPS.size()


func setup(title: String, a: int) -> void:
	_title = title
	_act = a
	_fade = -1.0
	_c.modulate.a = 1.0


func finish() -> void:
	_fade = 0.35
	ready_cb = Callable()


func _process(dt: float) -> void:
	_t += dt
	if _fade >= 0.0:
		_fade -= dt
		_c.modulate.a = clampf(_fade / 0.35, 0.0, 1.0)
		if _fade <= 0.0:
			queue_free()
		return
	var p := 1.0
	if _act >= 0:
		p = Game.preload_progress()
		if Game.preload_ready(_act):
			p = 1.0
			if ready_cb.is_valid():
				var cb := ready_cb
				ready_cb = Callable()
				_shown = 1.0
				_c.queue_redraw()
				get_tree().process_frame.connect(cb, CONNECT_ONE_SHOT)   # 100% 를 한 번 보여 주고 이동
	_shown = minf(p, lerpf(_shown, p, minf(1.0, dt * 6.0)) + dt * 0.02)
	if int(_t / 4.0) != int((_t - dt) / 4.0):
		_tip = (_tip + 1) % TIPS.size()
	_c.queue_redraw()


func _draw_c() -> void:
	var s := _c.size
	_c.draw_rect(Rect2(Vector2.ZERO, s), Color(0.035, 0.03, 0.045))
	# 은은한 빛 무늬
	for i in 7:
		var r := 120.0 + i * 70.0 + sin(_t * 0.8 + i) * 12.0
		_c.draw_arc(s / 2 + Vector2(0, -40), r, 0, TAU, 64, Color(0.95, 0.75, 0.35, 0.035), 2.0)
	var cx := s.x / 2
	var cy := s.y / 2
	_txt(Vector2(cx, cy - 92), _title, 34, Color(0.97, 0.8, 0.42))
	_txt(Vector2(cx, cy - 52), "맵을 만드는 중…" if _shown < 0.999 else "들어가는 중…", 17, Color(0.82, 0.78, 0.7))
	# 돌아가는 고리
	var a0 := _t * 4.0
	_c.draw_arc(Vector2(cx, cy + 6), 22, a0, a0 + PI * 1.3, 24, Color(0.97, 0.8, 0.42), 4.0, true)
	_c.draw_arc(Vector2(cx, cy + 6), 22, -a0 * 0.7, -a0 * 0.7 + PI * 0.5, 16, Color(0.6, 0.5, 0.9, 0.8), 3.0, true)
	# 막대
	var bw := minf(520.0, s.x * 0.6)
	var br := Rect2(cx - bw / 2, cy + 52, bw, 14)
	_c.draw_rect(br.grow(2), Color(0.45, 0.36, 0.2))
	_c.draw_rect(br, Color(0.08, 0.07, 0.06))
	_c.draw_rect(Rect2(br.position, Vector2(bw * clampf(_shown, 0, 1), br.size.y)), Color(0.95, 0.72, 0.3))
	_txt(Vector2(cx, br.end.y + 24), "%d%%" % int(round(_shown * 100)), 14, Color(0.9, 0.86, 0.78))
	_txt(Vector2(cx, s.y - 48), "팁 · " + TIPS[_tip], 15, Color(0.7, 0.68, 0.62))


func _txt(p: Vector2, t: String, sz: int, col: Color) -> void:
	var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	_c.draw_string_outline(_font, p - Vector2(w / 2, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, Color(0, 0, 0, 0.8))
	_c.draw_string(_font, p - Vector2(w / 2, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
