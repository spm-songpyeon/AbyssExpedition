extends Control
## 휴대폰 터치 조작 (Game.touch 일 때만): 왼쪽 아래 조이스틱, 오른쪽 아래 스킬 버튼, 상황 버튼(G·채팅·메뉴 …)
## 버튼은 키보드 키와 같은 신호(입력 동작)를 보내서, 게임 쪽 처리는 키보드와 똑같아요.
## 조이스틱은 방향키 동작(move_*)을 세기만큼 눌러요. 스킬은 자동 조준 (방향키 조작과 같아요).
## 화면을 그냥 톡 찍으면 그 자리로 걸어가거나 그 적을 공격해요 (마우스 클릭과 같아요).

var hud: Node
var _font: Font
var _touch: Dictionary = {}      # 손가락 번호 → 잡은 것 ("joy" 또는 버튼 이름)
var _joy_c := Vector2.ZERO       # 조이스틱 가운데 (누른 자리)
var _joy_v := Vector2.ZERO       # -1~1
var _flash: Dictionary = {}      # 버튼 → 눌린 반짝임 남은 시간
var _act := false                # 바로 앞 프레임에도 조작을 받고 있었는지 (창을 눌러 닫은 그 손가락으로 밑의 버튼까지 눌리지 않게)
var _eat := -1                   # 창을 닫느라 쓴 손가락: 뗄 때까지 걷기에도 안 써요
var _joy_p := Vector2.ZERO       # 조이스틱을 잡은 손가락 자리
var _lost := -1                  # 창이 열려서 조이스틱을 놓게 된 손가락: 창이 닫힐 때까지 그대로 대고 있으면 이어서 걸어요

const Fit := preload("res://scripts/phone_fit.gd")   # 휴대폰 화면 맞춤 (창 키우기 · 세로 화면)
const JOY_R := 78.0
## 버튼: 이름 → [입력 동작, 반지름, 하단 바 칸 번호(-1 없음), 글자]
const BTN := {
	"q": ["skill_q", 42.0, 0, "Q"], "w": ["skill_w", 42.0, 1, "W"], "e": ["skill_e", 42.0, 2, "E"], "r": ["skill_r", 46.0, 3, "R"],
	"d": ["spell_d", 32.0, 4, "D"], "f": ["spell_f", 32.0, 5, "F"],
	"p1": ["potion_hp", 28.0, 6, "1"], "p2": ["potion_mp", 28.0, 7, "2"],
	"atk": ["basic_attack", 60.0, -1, "공격"],
	"g": ["interact", 40.0, -1, "G"],
	"menu": ["pause", 24.0, -1, "Ⅱ"], "bag": ["bag", 24.0, -1, "가방"], "chat": ["", 24.0, -1, "채팅"],
	"shop": ["shop", 24.0, -1, "상점"], "map": ["", 24.0, -1, "지도"], "camp": ["camp_tp", 24.0, -1, "모닥불"],
	"tps": ["shop", 36.0, -1, "상점"], "tpb": ["camp_tp", 36.0, -1, "모닥불"],   # 포탈 이동 (큰 버튼)
}


func setup(h: Node) -> void:
	hud = h
	_font = load("res://fonts/Pretendard-Bold.otf")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 버튼 자리 (화면 크기에 맞춰). 보이지 않는 버튼은 빠져요.
func _layout() -> Dictionary:
	var s := size
	var out := {}
	# 모바일 롤처럼: 맨 오른쪽 아래에 큰 기본 공격, 스킬은 그 위·왼쪽에 부채꼴로 (아래 체력·스킬 막대와 안 겹치게)
	if Fit.tall:
		return _layout_tall(s)
	var A := Vector2(s.x - 100, s.y - 100)          # 기본 공격 (누르면 그 자리에 멈춰서 가까운 적을 쳐요)
	out.atk = A
	out.q = A + Vector2(-146, -62)
	out.w = A + Vector2(-112, -170)
	out.e = A + Vector2(-10, -176)
	out.r = A + Vector2(-250, -110)
	if Player.SPELLS_ON:
		out.d = A + Vector2(-356, -70)
		out.f = A + Vector2(-346, -160)
		# 물약: 스펠(D·F) 위쪽 (엄지가 스킬 쪽에 있을 때 바로 누르게)
		out.p1 = A + Vector2(-300, -250)
		out.p2 = A + Vector2(-210, -260)
	else:   # 스펠을 빼서 물약이 그 자리로
		out.p1 = A + Vector2(-356, -70)
		out.p2 = A + Vector2(-346, -160)
	if hud.world.g_hint() != "":   # G: 모닥불·제단·상자·포털 (PC 의 G 키)
		out.g = A + Vector2(-90, -290)
	_side(out, s)
	# 포탈 이동: G 버튼 왼쪽에 큰 버튼 두 개 (상점으로 · 보스 앞 모닥불로). 위에 두면 미니맵과 겹쳐요
	var tk: String = hud.world.tp_keys()
	if tk.contains("S "):
		out.tps = A + Vector2(-330, -290)
	if tk.contains("B "):
		out.tpb = A + Vector2(-236, -290)
	return out


## 세로 화면: 아래 막대가 화면 너비를 다 써서, 버튼들은 그 위로
func _layout_tall(s: Vector2) -> Dictionary:
	var A := Vector2(s.x - 92, s.y - 200)
	var out := {"atk": A, "q": A + Vector2(-146, -62), "w": A + Vector2(-112, -170), "e": A + Vector2(-10, -176), "r": A + Vector2(-250, -110),
		"p1": A + Vector2(-190, 34), "p2": A + Vector2(-262, 34)}
	if Player.SPELLS_ON:
		out.d = A + Vector2(-210, -220)
		out.f = A + Vector2(-290, -220)
	if hud.world.g_hint() != "":
		out.g = A + Vector2(-20, -300)
	_side(out, s)
	var tk: String = hud.world.tp_keys()
	if tk.contains("S "):
		out.tps = A + Vector2(-220, -300)
	if tk.contains("B "):
		out.tpb = A + Vector2(-120, -300)
	return out


## 오른쪽 세로 줄 (일시정지 · 가방 · 상점 · 지도)과 채팅
func _side(out: Dictionary, s: Vector2) -> void:
	out.menu = Vector2(s.x - 34, 230)
	out.bag = Vector2(s.x - 34, 284)
	# 상점 버튼: 마을에서, 또는 필드 던전에서는 상점(대장간) 가까이(160) 갔을 때만
	var w: Node = hud.world
	if w.in_town or (w.town_npc != Vector2.INF and w.player.position.distance_to(w.town_npc) < 160):
		out.shop = Vector2(s.x - 34, 338)
	out.map = Vector2(s.x - 34, 392)
	if Net.online:
		out.chat = Vector2(40, maxf(300.0, 90.0 + hud._frames_h + 30.0)) if not Fit.tall else Vector2(s.x - 34, 446)


## 방금 눌려서 반짝이는 버튼인가
func lit(k: String) -> bool:
	return _flash.has(k)


func active() -> bool:
	return Game.touch and visible and hud.world.player != null and not get_tree().paused and not hud.windows_open() and not hud.chat_open()


## 이 자리의 버튼 (손가락은 두꺼워서 10 만큼 넉넉히, 겹치면 가까운 쪽)
func _btn_at(p: Vector2) -> String:
	if hud.hint_r.has_area() and hud.hint_r.grow(8).has_point(p):   # 보라색 안내칸 = G 버튼
		return "g"
	var lay := _layout()
	var best := ""
	var bd := 10.0
	for k in lay:
		var d: float = p.distance_to(lay[k]) - float(BTN[k][1])
		if d < bd:
			bd = d
			best = k
	return best


## 이 자리(화면 좌표)가 터치 조작이 쓰는 곳인가 (마우스 흉내 클릭을 게임이 무시하게)
func owns(p: Vector2) -> bool:
	if not active():
		return false
	if not _touch.is_empty():
		return true
	return _joy_zone().has_point(p) or _btn_at(p) != ""


func _joy_zone() -> Rect2:
	if Fit.tall:
		return Rect2(0, size.y - 480, size.x * 0.42, 374)
	return Rect2(0, size.y * 0.42, size.x * 0.33, size.y * 0.58 - 100)


func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch and not ev.pressed:
		if ev.index == _eat:
			_eat = -1
			hud.world._no_hold = false
		if ev.index == _lost:
			_lost = -1
	if ev is InputEventScreenDrag and ev.index == _lost:
		_joy_p = ev.position
	if not active() or not _act:
		if not _touch.is_empty():
			_release_all()
		if active() and ev is InputEventScreenTouch and ev.pressed:   # 지도·보물상자를 눌러서 막 닫은 손가락
			_eat = ev.index
			hud.world._no_hold = true
		return
	if ev is InputEventScreenTouch:
		var p: Vector2 = ev.position
		if ev.pressed:
			var b := _btn_at(p)
			if b != "":
				_touch[ev.index] = b
				_press(b)
				get_viewport().set_input_as_handled()
				return
			if _joy_zone().has_point(p) and not _touch.values().has("joy"):
				_touch[ev.index] = "joy"
				_joy_c = _joy_home()   # 조이스틱은 늘 같은 자리 (손가락을 따라 움직이지 않아요)
				_joy_to(p)
				get_viewport().set_input_as_handled()
		else:
			var k = _touch.get(ev.index)
			if k != null:
				_touch.erase(ev.index)
				if k == "joy":
					_joy_v = Vector2.ZERO
					_apply_joy()
				elif k == "atk":
					_hold_atk(false)
				get_viewport().set_input_as_handled()
	elif ev is InputEventScreenDrag:
		# 맵을 옮기기 전부터 대고 있던 손가락이 조이스틱 자리에서 움직이면: 이어서 조이스틱으로
		if not _touch.has(ev.index) and hud.world._no_hold and not _touch.values().has("joy") and _joy_zone().has_point(ev.position):
			_touch[ev.index] = "joy"
			_joy_c = _joy_home()
		if _touch.get(ev.index) == "joy":
			_joy_to(ev.position)
			get_viewport().set_input_as_handled()


## 조이스틱 자리 (고정)
func _joy_home() -> Vector2:
	if Fit.tall:
		return Vector2(150, size.y - 250)
	return Vector2(200, size.y - 210)   # 화면 왼쪽 끝에서 조금 띄워요 (왼쪽으로 밀 때 손가락이 화면 밖으로 안 나가게)


## 손가락 자리 → 방향. 가운데에서 조금만 벗어나도 늘 최고 속도로 걸어요 (점점 느려지지 않게)
func _joy_to(p: Vector2) -> void:
	_joy_p = p
	var d: Vector2 = p - _joy_c
	if d.length() < JOY_R * 0.18:
		_joy_v = Vector2.ZERO
	else:
		_joy_v = d.normalized()   # 세기는 늘 1
	_apply_joy()


func _apply_joy() -> void:
	var v := _joy_v.limit_length(1.0)
	_set_axis("move_left", maxf(0.0, -v.x))
	_set_axis("move_right", maxf(0.0, v.x))
	_set_axis("move_up", maxf(0.0, -v.y))
	_set_axis("move_down", maxf(0.0, v.y))


func _set_axis(a: String, s: float) -> void:
	if s > 0.0:
		Input.action_press(a, s)
	else:
		Input.action_release(a)


func _release_all() -> void:
	for i in _touch:
		if _touch[i] == "joy":
			_lost = i
		elif _touch[i] == "atk":
			_hold_atk(false)
	_touch.clear()
	_joy_v = Vector2.ZERO
	_apply_joy()


## 맵을 옮기면 이 버튼들도 새로 만들어져요: 눌러 둔 신호를 놓고 가요 (안 그러면 새 맵에서 저절로 걸어가요)
func _exit_tree() -> void:
	_release_all()


## 공격 버튼: 손가락을 대고 있는 동안 계속 눌린 것으로 (PC 의 Z 키와 같아요)
func _hold_atk(on: bool) -> void:
	var a := InputEventAction.new()
	a.action = "basic_attack"
	a.pressed = on
	Input.parse_input_event(a)


## 버튼 누름: 키보드와 같은 입력 동작을 한 번 보내요
func _press(k: String) -> void:
	_flash[k] = 0.18
	if k == "chat":
		hud.open_chat()
		return
	if k == "map":
		hud.map_open = true
		return
	if k == "atk":
		_hold_atk(true)
		return
	var a := InputEventAction.new()
	a.action = str(BTN[k][0])
	a.pressed = true
	Input.parse_input_event(a)
	var b := InputEventAction.new()
	b.action = a.action
	b.pressed = false
	Input.parse_input_event(b)


func _process(dt: float) -> void:
	visible = Game.touch
	var a := active()
	if not a and not _touch.is_empty():   # 손가락을 댄 채 창이 열림
		_release_all()
	if a and not _act and _lost >= 0:   # 창이 닫혔는데 조이스틱 손가락이 그대로: 이어서 걸어요
		_touch[_lost] = "joy"
		_lost = -1
		_joy_c = _joy_home()
		_joy_to(_joy_p)
	_act = a
	for k in _flash.keys():
		_flash[k] -= dt
		if _flash[k] <= 0:
			_flash.erase(k)
	queue_redraw()


func _draw() -> void:
	if not active():
		return
	var p: Player = hud.world.player
	# 조이스틱: 누르지 않으면 흐릿한 자리 표시
	var jc := _joy_home()
	var on := _touch.values().has("joy")
	draw_circle(jc, JOY_R, Color(0, 0, 0, 0.28 if on else 0.16))
	draw_arc(jc, JOY_R, 0, TAU, 48, Color(1, 1, 1, 0.35 if on else 0.18), 2.5, true)
	draw_circle(jc + _joy_v * JOY_R, 32, Color(1, 0.92, 0.75, 0.55 if on else 0.25))
	if not on:
		_txt(jc + Vector2(0, JOY_R + 22), "이동", 13, Color(1, 1, 1, 0.35))
	# 버튼
	var lay := _layout()
	for k in lay:
		var c: Vector2 = lay[k]
		var r: float = BTN[k][1]
		var slot: int = BTN[k][2]
		var lit: bool = _flash.has(k)
		draw_circle(c, r, Color(0.08, 0.07, 0.06, 0.72) if not lit else Color(0.4, 0.33, 0.18, 0.85))
		var ready_ := true
		if slot >= 0:
			var ic: Texture2D = hud._icons[slot] if slot < hud._icons.size() else null
			if ic:
				var w := r * 1.25
				draw_texture_rect(ic, Rect2(c - Vector2(w, w) / 2, Vector2(w, w)), false)
			# 재사용 대기: 어둡게 덮고 남은 초
			if slot < 6:
				var cdv: float = p.cd[slot]
				var mx := 1.0
				if slot < 4:
					mx = hud.cdfx.full[slot]
					if not p.skill_unlocked(slot):
						draw_circle(c, r, Color(0, 0, 0, 0.6))
						_txt(c + Vector2(0, 5), "Lv%d" % int(DB.unl[slot]), 13, Color(0.8, 0.75, 0.7))
						ready_ = false
				else:
					mx = float(p.SPELLS[slot - 4].cd)
				if cdv > 0.05 and ready_:
					var fr: float = hud.cdfx.frac(slot, cdv) if slot < 4 else clampf(cdv / maxf(0.1, mx), 0, 1)
					draw_circle(c, r, Color(0, 0, 0, 0.45))
					draw_arc(c, r - 3, -PI / 2, -PI / 2 + TAU * fr, 32, Color(0.95, 0.8, 0.4, 0.9), 4.0, true)
					_txt(c + Vector2(0, 6), str(ceili(cdv)), 18, Color.WHITE)
					ready_ = false
			else:
				var n: int = p.pots[slot - 6]
				_txt(c + Vector2(r * 0.55, r * 0.75), "×%d" % n, 12, Color(1, 0.9, 0.8))
				if n <= 0:
					draw_circle(c, r, Color(0, 0, 0, 0.55))
			if ready_ and slot < 4:
				_txt(c + Vector2(-r * 0.62, -r * 0.5), str(BTN[k][3]), 12, Color(1, 0.9, 0.6))
		else:
			_txt(c + Vector2(0, (9 if r > 50 else 6) if r > 30 else 5), str(BTN[k][3]), (26 if r > 50 else 20) if r > 30 else 12, Color(1, 0.92, 0.75))
		draw_arc(c, r, 0, TAU, 40, Color(0.95, 0.76, 0.31, 0.95 if lit else (0.75 if ready_ else 0.35)), 2.5, true)
		if slot >= 0 and slot < 4:   # 줄어듦 · 초기화 · 한 번 더
			var fx = hud.cdfx
			fx.draw_round(self, c, r, slot)
			if slot == 0 and fx.re_t > 0.0:
				_txt(c + Vector2(0, r + 24), "한 번 더 · 무료", 13, fx.GOLD)
			if fx.txt_t[slot] > 0.0:
				var up: float = 1.0 - fx.txt_t[slot] / fx.TXT_T
				_txt(c + Vector2(0, -r - 10.0 - 16.0 * sqrt(up)), fx.cut_text(slot), 16, Color(fx.GOLD, minf(1.0, 3.0 * (1.0 - up))))
	# 포탈 버튼 설명
	for k in ["tps", "tpb"]:
		if lay.has(k):
			if not (Fit.tall and hud.world.tp_prog() >= 0.0):   # 세로 화면: 정신집중 게이지가 이 글자 자리까지 와요
				_txt(lay[k] + Vector2(0, -BTN[k][1] - 10), "포털 이동", 13, Color(0.6, 0.85, 1))
	# G 버튼 설명
	if lay.has("g"):
		_txt(lay.g + Vector2(0, -BTN.g[1] - 10), hud.world.g_hint(), 13, Color(0.92, 0.88, 1))


func _txt(p: Vector2, t: String, sz: int, col: Color) -> void:
	var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string_outline(_font, p - Vector2(w / 2, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, Color(0, 0, 0, 0.75))
	draw_string(_font, p - Vector2(w / 2, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
