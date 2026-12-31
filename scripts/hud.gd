extends CanvasLayer
## 화면 UI: 체력·마나·경험치, 스킬 칸, 미니맵, 보스 체력, 기록, 알림, 일시정지·결과 창

var world: Node
var font: Font
var font_r: Font
var canvas: Control
var _logs: Array = []         # [문자열, 색, 남은 시간]
var _banner := ["", "", 0.0]
var _pause: Control
var _end: Control
var _end_title: Label
var _end_sub: Label
var _end_stats: HBoxContainer
var _end_badge: RichTextLabel
var _end_upg: Button
var _settle: Control
var _settle_box: VBoxContainer
var _settle_cb: Callable
var _portrait: Texture2D
var shop: Shop
var info: InfoWin
var _boon: Control
var _boon_box: VBoxContainer
var _boon_cb: Callable
var _boon_why := ""
var _aug: Control
var _aug_box: VBoxContainer
var _aug_cards: Array = []
var _fx: Node                  # 카드 고르기 연출 (scripts/pick_fx.gd)
var _fx_cards: Array = []
var _fx_busy := false
const AUG_TINT := Color(0.45, 0.75, 1.0)
const BOON_TINT := Color(1.0, 0.8, 0.35)
var _icons: Array = []        # 하단 8칸 아이콘 (Q W E R D F 1 2)
var touch_ui: Control          # 휴대폰 터치 조작 (Game.touch 일 때만 보여요)
var party: Control             # 우리 팀 창 (Tab, scripts/party_win.gd)
var mset: Control              # 용병 스킬 설정 창 (scripts/merc_set_win.gd)

const AwkWin := preload("res://scripts/awk_win.gd")   # 각성 창
const Fit := preload("res://scripts/phone_fit.gd")   # 휴대폰 화면 맞춤 (창 키우기 · 세로 화면)
const PANEL := Color(0.07, 0.06, 0.055, 0.88)
const EDGE := Color(0.55, 0.45, 0.3, 0.9)
const GOLD := Color(0.95, 0.76, 0.31)


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	Web.text_ev.connect(_on_web_text)
	tree_exiting.connect(func(): Web.text_close("game"))
	font = load("res://fonts/Pretendard-Bold.otf")
	font_r = load("res://fonts/Pretendard-Regular.otf")
	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_on_draw)
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # 아이콘은 매끈한 그림
	add_child(canvas)
	_mm_make()
	_portrait = DB.tex("res://art/heroes/me_face.png") if Game.mode == "abyss" and HeroSprite.ME.has(Game.weapon) else load("res://scripts/pick_ui.gd").face(Game.hero, Game.build)   # 어비스 원정의 새 캐릭터 얼굴
	_build_pause()
	_build_end()
	_build_settle()
	_build_boons()
	_build_augs()
	shop = Shop.new()
	add_child(shop)
	shop.setup(world, font, font_r)
	info = InfoWin.new()
	add_child(info)
	info.setup(world, font)
	mset = load("res://scripts/merc_set_win.gd").new()
	add_child(mset)
	mset.setup(self)
	_build_tip()
	_build_chat()
	touch_ui = load("res://scripts/touch_ui.gd").new()
	add_child(touch_ui)
	touch_ui.setup(self)
	move_child(touch_ui, canvas.get_index() + 1)   # 그림 위, 창(상점·증강 …) 아래
	party = load("res://scripts/party_win.gd").new()
	add_child(party)
	party.setup(self)
	move_child(party, touch_ui.get_index() + 1)


# ------------------------------------------------------------------ 게임 안 채팅 (멀티)
## Enter: 열기 → 쓰고 Enter: 보내기 · Esc: 닫기. 열려 있는 동안은 최근 대화가 보이고, 캐릭터는 안 움직여요.
var _chat_in: LineEdit
var chat_hist: Array = []     # 최근 대화 (Net 이 넣어요)


func _build_chat() -> void:
	_chat_in = LineEdit.new()
	_chat_in.placeholder_text = "메시지 입력 (Enter 보내기 · Esc 닫기)"
	_chat_in.max_length = 120
	_chat_in.add_theme_font_override("font", font_r)
	_chat_in.add_theme_font_size_override("font_size", 14)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.045, 0.06, 0.92)
	sb.border_color = Color(0.6, 0.8, 1, 0.8)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(6)
	_chat_in.add_theme_stylebox_override("normal", sb)
	_chat_in.add_theme_stylebox_override("focus", sb)
	_chat_in.visible = false
	_chat_in.text_submitted.connect(func(t: String):
		Net.say(t)
		close_chat())
	_chat_in.gui_input.connect(func(e: InputEvent):
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
			close_chat()
			_chat_in.accept_event())
	add_child(_chat_in)


var _web_chat := false   # 웹판: 브라우저 글칸으로 채팅 중


func chat_open() -> bool:
	return _chat_in.visible or _web_chat


## 웹판 브라우저 글칸에서 온 것: Enter 보내기 · Esc 닫기 · 폰 뒤로 가기 (채팅 닫기 → 아니면 일시정지)
func _on_web_text(k: String, id: String, v: String) -> void:
	if k == "back":
		if chat_open():
			close_chat()
		elif map_open:
			map_open = false
		else:
			toggle_pause()
		return
	if id != "game":
		return
	if k == "send":
		if v.strip_edges() != "":
			Net.say(v)
		close_chat()
	elif k == "esc":
		close_chat()


func open_chat() -> void:
	if not Net.online:
		return
	var s := canvas.size
	_chat_in.position = Vector2(14, _chat_y())
	_chat_in.size = Vector2(420, 32)
	if Web.text_ok():   # 웹판: 브라우저 글칸 (한글·띄어쓰기·전체화면·폰 자판이 제대로 돼요)
		_web_chat = true
		Web.text_open("game", Rect2(_chat_in.position, _chat_in.size), canvas.size, "메시지 입력 (Enter 보내기 · Esc 닫기)", true)
		return
	_chat_in.visible = true
	_chat_in.text = ""
	_chat_in.grab_focus()


## 입력칸 높이: 평소엔 아래 바 바로 위 (기록이 뜨던 자리), 체력바 위에 버프가 있을 때만 그 위로
func _chat_y() -> float:
	if Fit.tall:   # 세로 화면: 단추들 위
		return canvas.size.y - 680.0
	if Game.touch:   # 휴대폰: 조이스틱 위
		return canvas.size.y - 340.0
	return canvas.size.y - (186.0 if _buff_good > 0 else 136.0)


func close_chat() -> void:
	if _web_chat:
		_web_chat = false
		Web.text_close("game")
	_chat_in.text = ""
	_chat_in.release_focus()
	_chat_in.visible = false


## 채팅이 열려 있으면 최근 대화를 입력칸 위에 (닫혀 있으면 아래 기록 줄에 잠깐 떠요)
func _chat_panel() -> void:
	if not chat_open():
		return
	_chat_in.position.y = _chat_y()   # 버프가 생기거나 사라지면 따라 움직여요
	var n := mini(chat_hist.size(), 8)
	var top := _chat_in.position.y - 8 - n * 19 - 10
	_panel(Rect2(10, top, 428, n * 19 + 14))
	for i in n:
		var t: String = chat_hist[chat_hist.size() - n + i]
		_txt(Vector2(20, top + 22 + i * 19), t, 13, Color(0.75, 0.9, 1), font_r)


var show_fps := false          # F3: 초당 프레임 표시 (렉 확인용)
var _ft: Array = []


func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_F3:
		show_fps = not show_fps
	if _pick_key(ev):     # 카드 고르기: 숫자·방향키로 고르고 Enter 로 확인
		get_viewport().set_input_as_handled()
		return
	# 게임이 멈춘 동안에는 월드가 키를 못 받아요 → 일시정지 창은 여기서 Esc (휴대폰: 뒤로 가기) 로 닫아요
	if _pause.visible and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if party.input(ev):   # Tab: 우리 팀 창
		get_viewport().set_input_as_handled()
		return
	# 큰 지도: M 키 또는 미니맵 누르기 (열려 있으면 아무 데나 누르거나 M·Esc 로 닫기)
	if ev is InputEventKey and ev.pressed and not ev.echo and not chat_open():
		if ev.keycode == KEY_M and (map_open or free_screen()):
			map_open = not map_open
			get_viewport().set_input_as_handled()
		elif ev.keycode == KEY_ESCAPE and map_open:
			map_open = false
			get_viewport().set_input_as_handled()
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		if not map_open and _meter_keep_r.has_point(ev.position):   # 피해 집계: 계속 켜기 켜고 끄기
			world.meter_keep_toggle()
			get_viewport().set_input_as_handled()
			return
		if not map_open and _meter_clr_r.has_point(ev.position):   # 피해 집계: 비우기
			world.meter_reset()
			get_viewport().set_input_as_handled()
			return
		if map_open:
			map_open = false
			world._no_hold = true   # 지도를 닫으려고 누른 것이라 그 자리로 걸어가지 않아요 (손을 뗄 때까지)
			get_viewport().set_input_as_handled()
		elif free_screen() and not chat_open() and _bag_rect().has_area() and (_bag_rect().has_point(ev.position) or range(_eq_n() + 1).any(func(k): return _inv_rect(k).has_point(ev.position))):   # 어비스 원정: 가방 창
			info.toggle("bag")
			world._no_hold = true
			get_viewport().set_input_as_handled()
		elif free_screen() and not chat_open() and _mset_rect().has_point(ev.position):   # 용병 칸의 "스킬": 용병 스킬 설정
			mset.open(0)
			world._no_hold = true
			get_viewport().set_input_as_handled()
		elif Game.touch and free_screen() and not chat_open() and _frames_rect().has_point(ev.position):   # 휴대폰: 파티 칸 누르기 = 우리 팀 장비
			party.open(true)
			get_viewport().set_input_as_handled()
		elif free_screen() and not chat_open() and _mini_rect().has_point(ev.position):
			if Game.ctrl == "mouse" and not Game.touch and not world.keys_only():
				world._click(mm_world(ev.position), true)   # 스타크래프트처럼: 미니맵을 누른 곳으로 걸어가요
			else:
				map_open = true
			get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ 큰 지도 (M · 미니맵 누르기)
## 본 곳의 바닥을 그림 한 장으로 만들어 두고(0.3초마다 새로), 그 위에 나·동료·적·제단·상자·모닥불·포털·상점·보스방을 표시해요.
## 게임은 멈추지 않아요 (멀티).
var map_open := false


func _big_map() -> void:
	if not map_open:
		return
	var s := canvas.size
	var d: Dungeon = world.dungeon
	_mm_sync()
	canvas.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.55))
	var area := Rect2(s.x * 0.08, s.y * 0.1, s.x * 0.84, s.y * 0.78)
	_panel(area)
	var k := minf((area.size.x - 30) / d.w, (area.size.y - 60) / d.h)
	var o := area.position + Vector2((area.size.x - d.w * k) / 2, 40 + (area.size.y - 60 - d.h * k) / 2)
	canvas.draw_set_transform(o, 0, Vector2.ONE * k)
	_draw_walls(canvas, 2.0 / k)
	canvas.draw_set_transform(Vector2.ZERO)
	var T := float(Dungeon.TILE)
	var seen_at := func(pos: Vector2) -> bool:
		var c := d.cell_of(pos)
		return c.x >= 0 and c.y >= 0 and c.x < d.w and c.y < d.h and world.seen[c.y * d.w + c.x] == 1
	# 적 (싸우는 중인 것만)
	for e in world.enemies():
		if e.aggro and not e.dummy and seen_at.call(e.position):
			canvas.draw_circle(o + e.position / T * k, 2.5 if e.boss == "" else 6.0, Color(1, 0.35, 0.3) if e.boss == "" else Color(1, 0.6, 0.2))
	# 제단·상자·모닥불
	for it in world.interacts:
		if not seen_at.call(it.pos):
			continue
		var q: Vector2 = o + it.pos / T * k
		var kind := str(it.kind)
		if kind == "chest" and not it.used:
			canvas.draw_rect(Rect2(q - Vector2(5, 4), Vector2(10, 8)), Color(0.95, 0.75, 0.3))
			canvas.draw_rect(Rect2(q - Vector2(5, 4), Vector2(10, 8)), Color(0.3, 0.2, 0.1), false, 1.5)
		elif kind == "corpse" and not it.used:
			_grave(q, 1.8)
		elif kind == "shrine" and not it.get("lock", true):   # 부활의 성소: 초록 마름모
			canvas.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -8), q + Vector2(7, 0), q + Vector2(0, 8), q + Vector2(-7, 0)]), Color(0.45, 1, 0.6))
		elif kind == "zip":   # 짚라인: 출발 점 → 도착 화살표
			_zip_mark(q, o + it.to / T * k, 2.0)
		elif kind in ["altar", "salt", "orb"]:
			var cc := Color(1, 0.85, 0.4) if kind != "salt" else Color(0.5, 0.85, 1)
			if it.used:
				cc = Color(0.45, 0.42, 0.4)
			canvas.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -7), q + Vector2(6, 0), q + Vector2(0, 7), q + Vector2(-6, 0)]), cc)
		elif kind == "hearth":
			canvas.draw_circle(q, 4.5, Color(1, 0.55, 0.2) if it.used else Color(0.5, 0.4, 0.35))
	if world.camp_fire != Vector2.INF and seen_at.call(world.camp_fire):
		canvas.draw_circle(o + world.camp_fire / T * k, 6, Color(1, 0.55, 0.2))
		_txt_c(o + world.camp_fire / T * k + Vector2(0, -10), "모닥불", 12, Color(1, 0.75, 0.5), font_r)
	if world.town_npc != Vector2.INF and seen_at.call(world.town_npc):
		canvas.draw_rect(Rect2(o + world.town_npc / T * k - Vector2(6, 6), Vector2(12, 12)), Color(0.95, 0.76, 0.31))
		_txt_c(o + world.town_npc / T * k + Vector2(0, -10), "상점", 12, GOLD, font_r)
	if world.portal_pos != Vector2.INF:
		canvas.draw_circle(o + world.portal_pos / T * k, 7, Color(0.6, 0.9, 1))
		_txt_c(o + world.portal_pos / T * k + Vector2(0, -11), "포털", 12, Color(0.6, 0.9, 1), font_r)
	var bp: Vector2 = world.boss_mark()
	if bp != Vector2.INF:
		var q2 := o + bp / T * k
		canvas.draw_circle(q2, 9, Color(0.1, 0.02, 0.02, 0.9))
		canvas.draw_arc(q2, 9, 0, TAU, 20, Color(1, 0.35, 0.25), 2)
		_txt_c(q2 + Vector2(0, -14), "보스", 13, Color(1, 0.5, 0.4), font_r)
	# 동료·나
	for g in world.others.values():
		if is_instance_valid(g) and g.visible:
			var gq: Vector2 = o + g.position / T * k
			canvas.draw_circle(gq, 6, Color(0.05, 0.1, 0.2))
			canvas.draw_circle(gq, 4.5, Color(0.45, 0.8, 1) if not g.dead else Color(0.5, 0.5, 0.55))
			_txt_c(gq + Vector2(0, -10), str(g.nm), 12, Color(0.6, 0.85, 1), font_r)
	var pq: Vector2 = o + world.player.position / T * k
	canvas.draw_circle(pq, 7, Color(0.15, 0.1, 0.02))
	canvas.draw_circle(pq, 5, Color(1, 0.95, 0.6))
	_txt_c(Vector2(area.get_center().x, area.position.y + 26), "지도 · " + str(world.act_def.n), 18, GOLD)
	if Fit.tall:   # 좁은 화면: 두 줄로
		for i in 2:
			_txt_c(Vector2(area.get_center().x, area.end.y - 30 + i * 20), ["노랑 나 · 파랑 동료 · 금색 마름모 축복 제단", "하늘 마름모 스킬 강화 제단 · 네모 보물상자 · 주황 모닥불" + (" · 비석 시체" if Game.mode == "abyss" else "")][i], 12, Color(0.75, 0.7, 0.62), font_r)
	else:
		_txt_c(Vector2(area.get_center().x, area.end.y - 10), "노랑 나 · 파랑 동료 · 금색 마름모 축복 제단 · 하늘 마름모 스킬 강화 제단 · 네모 보물상자 · %s주황 모닥불     (M·누르기: 닫기)" % ("비석 시체 · " if Game.mode == "abyss" else ""), 12, Color(0.75, 0.7, 0.62), font_r)


var _rd := 0.0
static var WEB := OS.has_feature("web") or OS.has_feature("mobile")   # 휴대폰 앱도 웹판처럼 가볍게


var cdfx := preload("res://scripts/cd_fx.gd").new()   # 재사용 대기시간 효과 (휴대폰 단추도 같이 써요)


func _process(dt: float) -> void:
	if world and world.player:
		cdfx.tick(world.player, dt)
	_ft.append(dt)
	if _ft.size() > 120:
		_ft.pop_front()
	for l in _logs:
		l[2] -= dt
	_logs = _logs.filter(func(l): return l[2] > 0)
	_banner[2] = maxf(0.0, _banner[2] - dt)
	_tip_tick()
	_pick_tick(dt)
	_rd += dt
	if not WEB or _rd >= 0.03:   # 웹판은 초당 30번만 다시 그려요 (글자·칸 그리기가 무거워요)
		_rd = 0.0
		canvas.queue_redraw()


func log_msg(s: String, c: Color) -> void:
	if _logs.size() > 0 and _logs[-1][0] == s:
		_logs[-1][2] = 9.0
		return
	_logs.append([s, c, 9.0])
	if _logs.size() > 7:
		_logs.pop_front()


func banner(title: String, sub: String) -> void:
	_banner = [title, sub, 3.2]


## 창이 열려 있거나 마우스가 아래 바·미니맵 위에 있으면 true (마우스 클릭을 막을 때)
func blocking() -> bool:
	return windows_open() or mouse_on_ui()


## 게임을 덮는 창이 열려 있는지 (키 입력도 막아요)
func windows_open() -> bool:
	return map_open or (party.on and Game.touch) or _pause.visible or _end.visible or _settle.visible or shop.visible or _boon.visible or _aug.visible or info.visible or mset.visible


## 마우스가 아래 바·미니맵 위에 있는지 (클릭만 막고, 스킬 키는 그대로 써져요)
func mouse_on_ui() -> bool:
	var m := canvas.get_local_mouse_position()
	return _bar_rect().has_point(m) or _mini_rect().has_point(m)


func _bar_rect() -> Rect2:
	var s := canvas.size
	var bw := 1072 if Player.SPELLS_ON else 948   # 스펠 칸 2개(124)만큼 좁게
	if Fit.tall:   # 세로 화면: 스킬·물약 칸은 빼요 (손가락 버튼에 있어요)
		bw = 572
	return Rect2(s.x / 2 - bw / 2, s.y - 96, bw, 88)   # 오른쪽 끝: 장비 칸


func _mini_rect() -> Rect2:
	var s := canvas.size
	return Rect2(s.x - 214, 58, 200, 150)


# ------------------------------------------------------------------ 그리기
func _txt(p: Vector2, s: String, sz: int, c: Color, f: Font = null, outline := true) -> void:
	var k := sz if f == null or f == font else sz + 1000
	if not _tq.has(k):
		_tq[k] = []
	_tq[k].append([p, s, c, outline])


## 글씨는 모아 뒀다가 같은 크기끼리 한꺼번에 그려요: 테두리와 글자를 번갈아 그리면 그래픽 카드에 보내는 횟수가 몇 배로 늘어요
var _tq := {}   # 글씨 크기(가는 글씨는 +1000) → [[자리, 글, 색, 테두리], ...]
func _txt_flush() -> void:
	for k: int in _tq:
		var l: Array = _tq[k]
		if l.is_empty():
			continue
		var ff := font_r if k >= 1000 else font
		var sz := k % 1000
		for t in l:
			if t[3]:
				canvas.draw_string_outline(ff, t[0], t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, Color(0, 0, 0, 0.75 * t[2].a))
		for t in l:
			canvas.draw_string(ff, t[0], t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, sz, t[2])
		l.clear()


func _txt_c(p: Vector2, s: String, sz: int, c: Color, f: Font = null) -> void:
	var ff := f if f else font
	var w := ff.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	_txt(Vector2(p.x - w / 2, p.y), s, sz, c, ff)


func _panel(r: Rect2) -> void:
	canvas.draw_rect(r, PANEL)
	canvas.draw_rect(r, EDGE, false, 1.5)


func _bar(r: Rect2, v: float, col: Color, label: String) -> void:
	canvas.draw_rect(r, Color(0, 0, 0, 0.6))
	canvas.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y)), col)
	canvas.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y * 0.4)), Color(1, 1, 1, 0.12))
	if label != "":
		_txt_c(Vector2(r.get_center().x, r.position.y + r.size.y - 3), label, 12, Color.WHITE)


func _on_draw() -> void:
	var p: Player = world.player
	if p == null:
		return
	_mm_back.visible = _mm_on   # 미니맵을 그린 때만 바탕을 보여요
	_mm_on = false
	var s := canvas.size
	if show_fps:
		var worst := 0.0
		var sum := 0.0
		for x in _ft:
			worst = maxf(worst, x)
			sum += x
		var avg := sum / maxf(1, _ft.size())
		_txt(Vector2(s.x / 2 - 150, 24), "초당 %d프레임 · 평균 %.1fms · 최악 %.1fms" % [Engine.get_frames_per_second(), avg * 1000.0, worst * 1000.0], 16, Color(0.6, 1, 0.6))
	# 왼쪽 위: 막 정보
	_panel(Rect2(14, 12, 240, 70))
	_txt(Vector2(26, 32), "%s · %s" % [DB.episodes[Game.ep].n, DB.diff[Game.diff].n], 12, Color(0.8, 0.75, 0.65), font_r)
	_txt(Vector2(26, 56), str(world.act_def.n), 19, GOLD)
	var hint := "깊은 곳의 보스를 찾으세요"
	if world.in_town:
		hint = "북문 포털로 " + str(world.next_name()).split(" · ")[0]
	elif world.fate != null:
		hint = world.fate.hint()
	elif world.cleared:
		hint = "포털을 타고 마을로" if world.portal_pos != Vector2.INF else "임무 완수!"
	_txt(Vector2(26, 74), hint, 12, Color(0.7, 0.68, 0.62), font_r)
	var tk: String = world.tp_keys()
	if tk != "" and not Game.touch:   # 포탈 키 안내 (휴대폰은 오른쪽 버튼으로)
		var kw := font_r.get_string_size("포털  " + tk, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 24
		_panel(Rect2(14, 86, maxf(240.0, kw), 26))
		_txt(Vector2(26, 104), "포털", 13, Color(0.6, 0.85, 1), font_r)
		_txt(Vector2(62, 104), tk, 13, Color(0.92, 0.9, 0.85), font_r)
	# 오른쪽 위: 마법의 돌·골드·시간
	var tt := int(Game.run_time)   # 원정 전체 시간 (막을 옮겨도 이어져요)
	_pill(Vector2(s.x - 358, 14), "마법의 돌 %d" % p.stones, Color(0.56, 0.89, 1), 136)
	_pill(Vector2(s.x - 214, 14), "%d G" % p.gold, GOLD)
	_pill(Vector2(s.x - 110, 14), "%d:%02d" % [tt / 60, tt % 60], Color.WHITE)
	_minimap()
	_boss_bar()
	_merc_frames()
	_meter()
	_bottom_bar(p)
	_chat_panel()
	# G로 할 수 있는 일 (웹판 updGAct)
	var gh: String = world.g_hint()
	if Fit.tall and world.tp_prog() >= 0.0:   # 세로 휴대폰: 정신집중 게이지가 이 자리를 써요 (G 버튼은 그대로)
		gh = ""
	hint_r = Rect2()
	if gh != "" and Game.touch:   # 휴대폰: 이 칸을 눌러도 돼요 (touch_ui.gd 가 hint_r 를 봐요)
		var hw := font.get_string_size(gh, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 56
		var hy := s.y - 160.0 - (48.0 if _buff_bad + _buff_good > 0 else 0.0)   # 버프 줄이 있으면 그 위
		if Fit.tall:
			hy = s.y - 632.0
		hint_r = Rect2(s.x / 2 - hw / 2, hy, hw, 52)
		var lit: bool = touch_ui.lit("g")
		canvas.draw_rect(hint_r, Color(0.36, 0.26, 0.55, 0.97) if lit else Color(0.2, 0.14, 0.32, 0.94))
		canvas.draw_rect(hint_r, Color(0.85, 0.75, 1, 0.75 + 0.25 * sin(world.time * 4.0)), false, 2.5)
		_txt_c(hint_r.get_center() + Vector2(0, 8), gh, 21, Color(0.97, 0.94, 1))
	elif gh != "":
		var tw := font.get_string_size("G  " + gh, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 28
		var gr := Rect2(s.x / 2 - tw / 2, s.y - (140.0 if _buff_bad == 0 else 190.0), tw, 34)   # 디버프 줄이 있으면 그 위
		canvas.draw_rect(gr, Color(0.1, 0.08, 0.14, 0.9))
		canvas.draw_rect(gr, Color(0.8, 0.7, 1, 0.9), false, 1.5)
		_txt(gr.position + Vector2(14, 23), "G", 16, GOLD)
		_txt(gr.position + Vector2(36, 23), gh, 16, Color(0.92, 0.88, 1))
	_tp_bar(s)
	# 기록
	var y := s.y - (160.0 if _buff_good > 0 else 112.0)   # 체력바 위에 버프가 있으면 그 위로
	if Fit.tall:
		y = s.y - 410.0
	elif Game.touch:   # 휴대폰: 조이스틱·물약 버튼 위로
		y = s.y - 312.0
	for i in range(_logs.size() - 1 if not chat_open() else -1, -1, -1):   # 채팅 창이 열리면 기록 대신 대화
		var l: Array = _logs[i]
		var c: Color = l[1]
		c.a = clampf(l[2] / 1.5, 0, 1)
		_txt(Vector2(18, y), l[0], 13, c, font_r)
		y -= 19
	# 알림
	if _banner[2] > 0:
		var a := clampf(_banner[2] / 0.6, 0, 1) * clampf((3.2 - _banner[2]) / 0.3, 0, 1)
		var bs := 46
		if Fit.tall:   # 좁은 화면: 넘치지 않게
			bs = mini(46, int(46.0 * (s.x - 40.0) / maxf(1.0, font.get_string_size(_banner[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x)))
		var by := s.y * 0.36 - bs - 6.0   # 밝은 바닥에서도 읽히게 뒤에 어두운 띠 (양쪽 끝은 옅게)
		var bh := bs + (56.0 if str(_banner[1]) != "" else 24.0)
		var bw := minf(s.x * 0.46, 480.0)
		for sd: float in [-1.0, 1.0]:
			canvas.draw_polygon(PackedVector2Array([Vector2(s.x / 2, by), Vector2(s.x / 2 + sd * bw, by), Vector2(s.x / 2 + sd * bw, by + bh), Vector2(s.x / 2, by + bh)]), PackedColorArray([Color(0, 0, 0, 0.55 * a), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.55 * a)]))
		_txt_c(Vector2(s.x / 2, s.y * 0.36), _banner[0], bs, Color(GOLD, a))
		_txt_c(Vector2(s.x / 2, s.y * 0.36 + 34), _banner[1], 16, Color(0.9, 0.85, 0.75, a), font_r)
	_txt_flush()
	_big_map()   # 큰 지도는 글씨까지 다 덮어요
	_txt_flush()


var hint_r := Rect2()   # 휴대폰: 지금 보이는 안내칸 자리 (없으면 빈 칸)


func _pill(pos: Vector2, s: String, c: Color, w := 96.0) -> void:
	var r := Rect2(pos, Vector2(w, 32))
	canvas.draw_rect(r, PANEL)
	canvas.draw_rect(r, EDGE, false, 1.0)
	_txt_c(Vector2(r.get_center().x, pos.y + 22), s, 15, c)


var _mm_tex: ImageTexture = null
var _mm_back: Control = null   # 미니맵 바탕 (canvas 뒤에 깔려요: 표시들이 이 위에 그려져요)
var _mm_clip: Control = null   # 이 안에서만 지도가 보여요
var _mm_node: Node2D = null    # 지도 (바닥 그림 + 벽 선). 새로 본 곳이 생길 때만 다시 그리고, 평소엔 자리만 옮겨요
var _mm_on := false


func _mm_make() -> void:
	_mm_back = Control.new()
	_mm_back.show_behind_parent = true
	_mm_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mm_back.visible = false
	_mm_back.draw.connect(func():
		var q := Rect2(Vector2.ZERO, _mm_back.size)
		_mm_back.draw_rect(q, Color(0.045, 0.04, 0.045, 0.86))
		_mm_back.draw_rect(q, EDGE, false, 1.5))
	canvas.add_child(_mm_back)
	_mm_clip = Control.new()
	_mm_clip.clip_contents = true
	_mm_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mm_back.add_child(_mm_clip)
	_mm_node = Node2D.new()
	_mm_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mm_node.draw.connect(func(): _draw_walls(_mm_node, 1.5 / MM_K))
	_mm_clip.add_child(_mm_node)


## 새로 본 곳이 있으면 지도 그림을 새로 고쳐요 (0.25초마다)
func _mm_sync() -> void:
	if world.mm_img == null:
		world.mm_build()
	_mm_t -= get_process_delta_time()
	if world.mm_dirty and (_mm_tex == null or _mm_t <= 0):
		_mm_t = 0.25
		world.mm_dirty = false
		if _mm_tex == null:
			_mm_tex = ImageTexture.create_from_image(world.mm_img)
		else:
			_mm_tex.update(world.mm_img)
		_mm_node.queue_redraw()


## 지도 한 장: 본 바닥 + 벽 선 (칸 단위로 그려요. w = 선 굵기, 칸 단위)
func _draw_walls(c: CanvasItem, w: float) -> void:
	if _mm_tex == null:
		return
	c.draw_texture_rect(_mm_tex, Rect2(Vector2.ZERO, Vector2(world.dungeon.w, world.dungeon.h)), false)
	if world.mm_lines.size() >= 2:
		c.draw_multiline(world.mm_lines, world.MM_WALL, w)


var _mm_t := 0.0
var _mm_o := Vector2.ZERO    # 미니맵 그림 왼쪽 위 (화면)
var _mm_k := 1.0             # 한 칸 = 몇 픽셀
var _mm_c0 := Vector2.ZERO   # 보여 주는 첫 칸


## 지도에 짚라인: 노란 선 + 출발 점 + 도착 화살표
func _zip_mark(a: Vector2, b: Vector2, w: float) -> void:
	var c := Color(1, 0.82, 0.3)
	var d := (b - a).normalized()
	var s := 3.0 + w
	canvas.draw_line(a, b - d * s, Color(0.1, 0.06, 0.02, 0.8), w + 1.5)
	canvas.draw_line(a, b - d * s, c, w)
	canvas.draw_circle(a, w + 1.0, c)
	canvas.draw_colored_polygon(PackedVector2Array([b, b - d * s * 1.6 + d.orthogonal() * s, b - d * s * 1.6 - d.orthogonal() * s]), c)


## 월드 위치 → 미니맵 위치
func _mm(p: Vector2) -> Vector2:
	return _mm_o + (p / Dungeon.TILE - _mm_c0) * _mm_k


const MM_K := 3.0              # 미니맵: 한 칸 = 3픽셀 (내 둘레 약 63×47칸)
var _mm_in_r := Rect2()        # 미니맵 안쪽 (표시를 이 안에만 그려요)


## 미니맵 안에 들어오는 자리인가
func _mm_ok(q: Vector2) -> bool:
	return _mm_in_r.grow(-2).has_point(q)


## 미니맵 밖이면 가장자리로 붙여요 (보스·포털 방향 표시)
func _mm_edge(q: Vector2) -> Vector2:
	var b := _mm_in_r.grow(-6)
	return Vector2(clampf(q.x, b.position.x, b.end.x), clampf(q.y, b.position.y, b.end.y))


## 미니맵 위치 → 월드 위치
func mm_world(q: Vector2) -> Vector2:
	return ((q - _mm_o) / _mm_k + _mm_c0) * Dungeon.TILE


## 미니맵 (스타크래프트처럼): 맵 전체 모양 · 가 본 곳은 밝게 · 지금 화면 범위 흰 네모 · 본 곳의 몹(빨강)·엘리트(주황)·보스
## 누르면 그곳으로 걸어가요 (방향키 조작·휴대폰은 큰 지도가 열려요)
func _minimap() -> void:
	var r := _mini_rect()
	var d: Dungeon = world.dungeon
	_mm_sync()
	# 디아블로·POE 처럼: 내 캐릭터가 늘 가운데, 둘레만 크게 (전체는 M 큰 지도)
	var inner := r.grow(-5)
	_mm_in_r = inner
	_mm_k = MM_K
	_mm_c0 = world.player.position / Dungeon.TILE - inner.size / (2.0 * _mm_k)
	_mm_o = inner.position
	_mm_on = true
	_mm_back.position = r.position
	_mm_back.size = r.size
	_mm_clip.position = inner.position - r.position
	_mm_clip.size = inner.size
	_mm_node.position = -_mm_c0 * _mm_k
	_mm_node.scale = Vector2.ONE * _mm_k
	var seen_at := func(pos: Vector2) -> bool:
		var c := d.cell_of(pos)
		return c.x >= 0 and c.y >= 0 and c.x < d.w and c.y < d.h and world.seen[c.y * d.w + c.x] == 1
	# 몹: 가 본 곳에 있는 것만 (안 가 본 곳은 모양만 보여요)
	for e in world.enemies():
		if e.dead or e.dummy or not e.visible or not seen_at.call(e.position):
			continue
		var q := _mm(e.position)
		if not _mm_ok(q):
			continue
		if e.boss != "":
			canvas.draw_circle(q, 3.6, Color(0.1, 0.02, 0.02))
			canvas.draw_circle(q, 2.8, Color(1, 0.55, 0.15))
		elif not e.elite.is_empty():
			canvas.draw_rect(Rect2(q - Vector2(1.8, 1.8), Vector2(3.6, 3.6)), Color(1, 0.72, 0.2))
		else:
			canvas.draw_rect(Rect2(q - Vector2(1.2, 1.2), Vector2(2.4, 2.4)), Color(1, 0.25, 0.22))
	if world.portal_pos != Vector2.INF:
		canvas.draw_circle(_mm_edge(_mm(world.portal_pos)), 3, Color(0.6, 0.9, 1))
	if world.camp_fire != Vector2.INF and seen_at.call(world.camp_fire) and _mm_ok(_mm(world.camp_fire)):
		canvas.draw_circle(_mm(world.camp_fire), 2.6, Color(1, 0.55, 0.2))
	if world.town_npc != Vector2.INF and seen_at.call(world.town_npc) and _mm_ok(_mm(world.town_npc)):
		canvas.draw_rect(Rect2(_mm(world.town_npc) - Vector2(2.5, 2.5), Vector2(5, 5)), GOLD)
	# 중간 보스를 잡아 길이 열리면: 보스방 자리에 깜빡이는 보스 표시 (보스를 잡을 때까지)
	var bp: Vector2 = world.boss_mark()
	if bp != Vector2.INF:
		var q := _mm_edge(_mm(bp))
		var a := 0.55 + 0.45 * sin(world.time * 5.0)
		canvas.draw_circle(q, 7.0, Color(1, 0.25, 0.2, 0.25 * a))
		canvas.draw_circle(q, 4.5, Color(0.1, 0.02, 0.02, 0.9))
		canvas.draw_arc(q, 4.5, 0, TAU, 16, Color(1, 0.35, 0.25, a), 1.5)
		canvas.draw_line(q + Vector2(-2.2, -2.2), q + Vector2(2.2, 2.2), Color(1, 0.85, 0.7, a), 1.4)
		canvas.draw_line(q + Vector2(2.2, -2.2), q + Vector2(-2.2, 2.2), Color(1, 0.85, 0.7, a), 1.4)
	if world.terrain:   # 짚라인 (출발 기둥을 본 뒤): 어디서 어디로 가는지 선과 화살표로
		for z in world.terrain.zips:
			if seen_at.call(z.pos) and _mm_ok(_mm(z.pos)) and _mm_ok(_mm(z.to)):
				_zip_mark(_mm(z.pos), _mm(z.to), 1.2)
	# 제단·보물상자 (본 곳만, 아직 안 쓴 것만): 축복 = 금색 마름모 · 스킬 강화 = 파란 마름모 · 상자 = 노란 네모
	for it in world.interacts:
		if it.used or it.get("lock", false) or not str(it.kind) in ["altar", "salt", "chest", "shrine", "corpse"] or not seen_at.call(it.pos):
			continue
		var q2: Vector2 = _mm(it.pos)
		if not _mm_ok(q2):
			continue
		if str(it.kind) == "chest":
			canvas.draw_rect(Rect2(q2 - Vector2(2.5, 2), Vector2(5, 4)), Color(0.95, 0.75, 0.3))
		elif str(it.kind) == "corpse":
			_grave(q2, 1.0)
		else:
			var cc := Color(1, 0.85, 0.4) if str(it.kind) == "altar" else (Color(0.45, 1, 0.6) if str(it.kind) == "shrine" else Color(0.5, 0.85, 1))
			canvas.draw_colored_polygon(PackedVector2Array([q2 + Vector2(0, -3.5), q2 + Vector2(3, 0), q2 + Vector2(0, 3.5), q2 + Vector2(-3, 0)]), cc)
	# 지금 화면에 보이는 범위: 흰 네모 (미니맵 밖으로 나가는 부분은 잘라요)
	var vp := world.get_viewport()
	var view: Rect2 = vp.get_canvas_transform().affine_inverse() * Rect2(Vector2.ZERO, vp.get_visible_rect().size)
	var vr := Rect2(_mm(view.position), view.size / Dungeon.TILE * _mm_k).intersection(inner)
	if vr.size.x > 1 and vr.size.y > 1:
		canvas.draw_rect(vr, Color(1, 1, 1, 0.28), false, 1.0)
	# 파티원 (멀티): 초록 점 + 테두리
	for g in world.others.values():
		if is_instance_valid(g) and g.visible:
			var gq: Vector2 = _mm_edge(_mm(g.position))
			canvas.draw_circle(gq, 3.4, Color(0.05, 0.15, 0.05))
			canvas.draw_circle(gq, 2.6, Color(0.4, 1, 0.45) if not g.dead else Color(0.5, 0.5, 0.55))
	var pc := _mm(world.player.position)
	canvas.draw_circle(pc, 3.6, Color(0, 0, 0, 0.8))
	canvas.draw_circle(pc, 2.8, Color(1, 1, 1))


## 피해 집계 표 (웹판 #meter): 용병 목록 아래. 출처마다 막대·이름·피해·비율, 위에 최근 5초 초당 피해
var _meter_keep_r := Rect2()   # 피해 집계: 계속 켜기 버튼
var _meter_clr_r := Rect2()    # 피해 집계: 초기화 버튼


func _meter() -> void:
	var m: Dictionary = world.meter
	_meter_keep_r = Rect2()
	_meter_clr_r = Rect2()
	if m.is_empty():
		return
	var rows: Array = m.values()
	rows.sort_custom(func(a, b): return a[1] > b[1])
	var tot := 0.0
	for r in rows:
		tot += r[1]
	var y: float = _frames_y() + (_frames_h + 8.0 if _frames_h > 0 else 0.0)   # 파티원·용병 창 아래
	if Fit.tall:   # 세로 화면: 보스 체력바 아래
		y = maxf(y, 284.0)
	var h := 30 + rows.size() * 20 + 28
	_panel(Rect2(14, y, 240, h))
	_txt(Vector2(24, y + 19), "피해 집계", 13, GOLD)
	var ds := "%s DPS" % _fmt(world.meter_dps())
	var dw := font.get_string_size(ds, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	_txt(Vector2(244 - dw, y + 19), ds, 13, Color.WHITE)
	var ry: float = y + 26
	for r in rows:
		var f: float = r[1] / maxf(1.0, tot)
		var c: Color = r[2]
		canvas.draw_rect(Rect2(20, ry, 228 * f, 17), Color(c.r, c.g, c.b, 0.22))
		_txt(Vector2(25, ry + 13), str(r[0]), 12, c, font_r)
		var vs := "%s · %d%%" % [_fmt(r[1]), int(round(f * 100))]
		var vw := font_r.get_string_size(vs, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_txt(Vector2(244 - vw, ry + 13), vs, 12, Color(0.75, 0.72, 0.68), font_r)
		ry += 20
	# 아래 버튼: 계속 켜기 (끄면 10초 동안 안 때리면 사라져요) · 초기화
	var keep: bool = world.meter_keep
	_meter_keep_r = Rect2(20, ry + 3, 150, 22)
	_meter_clr_r = Rect2(176, ry + 3, 72, 22)
	canvas.draw_rect(_meter_keep_r, Color(0.35, 0.28, 0.12, 0.85) if keep else Color(0.12, 0.11, 0.1, 0.85))
	canvas.draw_rect(_meter_keep_r, Color(GOLD.r, GOLD.g, GOLD.b, 0.9 if keep else 0.45), false, 1.0)
	_txt(_meter_keep_r.position + Vector2(8, 16), ("계속 켜 둠: 켬" if keep else "계속 켜 둠: 끔 (10초)"), 12, GOLD if keep else Color(0.8, 0.76, 0.7))
	canvas.draw_rect(_meter_clr_r, Color(0.12, 0.11, 0.1, 0.85))
	canvas.draw_rect(_meter_clr_r, Color(GOLD.r, GOLD.g, GOLD.b, 0.45), false, 1.0)
	_txt(_meter_clr_r.position + Vector2(16, 16), "초기화", 12, Color(0.8, 0.76, 0.7))


func _fmt(v: float) -> String:
	if v >= 10000:
		return "%.1f만" % (v / 10000.0)
	return str(int(round(v)))


## 왼쪽 위 막 정보 아래: 용병 목록 (웹판 renderMercF) — 이름 · 체력바 · 숫자, 쓰러지면 부활 안내
var _frames_h := 0.0   # 왼쪽 위 파티원·용병 창 높이 (피해 집계가 그 아래로)


## 파티원·용병 창이 시작하는 높이: 포탈 키 안내 줄(S 상점으로 · B 모닥불로)이 떠 있으면 그 아래로
func _frames_y() -> float:
	return 118.0 if not Game.touch and world.tp_keys() != "" else 90.0


func _merc_frames() -> void:
	var ms: Array = world.mercs.filter(func(m): return is_instance_valid(m))
	var gs: Array = world.others.values().filter(func(g): return is_instance_valid(g))
	_frames_h = 0.0
	if ms.is_empty() and gs.is_empty():
		return
	var y := _frames_y()
	var gh := 44 if gs.size() < 4 else 36   # 동료가 넷부터는 줄을 좁게 (아래 피해 집계 자리를 남겨요)
	_frames_h = 10.0 + gs.size() * gh + ms.size() * 44
	_panel(Rect2(14, y, 240, _frames_h))
	if Game.touch:   # 휴대폰: 파티 칸을 누르면 우리 팀 장비 창 (PC 는 Tab)
		var tb := Rect2(254, y, 22, minf(_frames_h, 54.0))
		canvas.draw_rect(tb, PANEL)
		canvas.draw_rect(tb, EDGE, false, 1.5)
		_txt_c(Vector2(tb.get_center().x, tb.get_center().y - 3), "장", 12, GOLD)
		_txt_c(Vector2(tb.get_center().x, tb.get_center().y + 12), "비", 12, GOLD)
	if not ms.is_empty():   # 용병 스킬 설정
		var sb := _mset_rect()
		var hot: bool = not Game.touch and sb.has_point(canvas.get_local_mouse_position())
		canvas.draw_rect(sb, Color(0.2, 0.15, 0.08, 0.95) if hot else PANEL)
		canvas.draw_rect(sb, GOLD if hot else EDGE, false, 1.5)
		_txt_c(Vector2(sb.get_center().x, sb.get_center().y - 3), "스", 12, GOLD)
		_txt_c(Vector2(sb.get_center().x, sb.get_center().y + 12), "킬", 12, GOLD)
	# 파티원: 이름·레벨, 체력(보호막)·마나
	for g in gs:
		var top := y + 8
		var away: bool = not g.visible
		var nc := Color(0.6, 0.85, 1) if not (g.dead or away) else Color(0.55, 0.5, 0.5)
		_txt(Vector2(24, top + 12), str(g.nm).substr(0, 6), 13, nc)
		_txt(Vector2(24, top + 30), "Lv %d" % int(g.lv), 11, Color(0.75, 0.7, 0.6), font_r)
		var r := Rect2(92, top + 1, 152, 14)
		var mr := Rect2(92, top + 18, 152, 9)
		if away:
			canvas.draw_rect(r, Color(0, 0, 0, 0.6))
			_txt(Vector2(98, top + 12), "다른 곳에 있습니다", 11, Color(0.7, 0.66, 0.6), font_r)
		elif g.dead:
			canvas.draw_rect(r, Color(0, 0, 0, 0.6))
			_txt(Vector2(98, top + 12), "쓰러짐", 11, Color(0.85, 0.55, 0.55), font_r)
		else:
			var mx: float = maxf(1.0, float(g.stats.hp))
			_bar(r, g.hp / mx, Color(0.85, 0.28, 0.23), "")
			_shield_over(r, g.hp, g.shield, mx)
			_hp_label(r, g.hp, g.shield, mx)
			_bar(mr, g.mp / maxf(1.0, g.mmp), Color(0.27, 0.5, 0.95), "")
			_txt_c(Vector2(mr.get_center().x, mr.end.y - 0.5), "%d / %d" % [int(g.mp), int(g.mmp)], 9, Color(0.9, 0.95, 1), font_r)
		y += gh
	for m in ms:
		var top := y + 8
		_txt(Vector2(24, top + 12), str(DB.heroes[m.h].name), 13, Color(0.56, 0.89, 1) if not m.dead else Color(0.55, 0.5, 0.5))
		var r := Rect2(92, top + 1, 152, 14)
		if m.dead:
			canvas.draw_rect(r, Color(0, 0, 0, 0.6))
			_txt(Vector2(98, top + 12), "성소·다음 맵에서 부활", 11, Color(0.75, 0.6, 0.6), font_r)
		else:
			var mx: float = float(m.stats.hp)
			_bar(r, m.hp / mx, Color(0.3, 0.72, 0.42), "")
			_shield_over(r, m.hp, m.shield, mx)
			_hp_label(r, m.hp, m.shield, mx)
			var mr := Rect2(92, top + 18, 152, 9)   # 마나 (파티원 줄과 같은 모양)
			_bar(mr, m.mp / maxf(1.0, float(m.stats.mp)), Color(0.27, 0.5, 0.95), "")
			_txt_c(Vector2(mr.get_center().x, mr.end.y - 0.5), "%d / %d" % [int(m.mp), int(m.stats.mp)], 9, Color(0.9, 0.95, 1), font_r)
		y += 44


## 용병 칸 오른쪽의 "스킬" 자리 (휴대폰은 "장비" 옆). 용병이 없으면 빈 칸
func _mset_rect() -> Rect2:
	if _frames_h <= 0.0 or world.mercs.is_empty() or Net.online:
		return Rect2()
	return Rect2(282 if Game.touch else 254, _frames_y(), 34 if Game.touch else 24, minf(_frames_h, 54.0))


## 파티 칸 자리 (휴대폰에서 누르는 곳). 동료·용병이 없으면 빈 칸
func _frames_rect() -> Rect2:
	return Rect2(8, 84, 274, _frames_h + 12.0) if _frames_h > 0.0 else Rect2()


## 체력바 위 보호막: 체력 끝에서 이어 붙이고, 넘치면 오른쪽 끝부터 덮어요 (하늘색)
func _shield_over(r: Rect2, hp: float, sh: float, mx: float) -> void:
	if sh <= 0.0 or mx <= 0.0:
		return
	var w := r.size.x
	var sw := w * minf(1.0, sh / mx)
	var x0 := minf(w * clampf(hp / mx, 0, 1), w - sw)
	canvas.draw_rect(Rect2(r.position + Vector2(x0, 0), Vector2(sw, r.size.y)), Color(0.78, 0.92, 1, 0.75))
	canvas.draw_rect(Rect2(r.position + Vector2(x0, 0), Vector2(sw, r.size.y)), Color(1, 1, 1, 0.9), false, 1)


## 체력 숫자 + 보호막 숫자 (예: 74 / 74  +20)
func _hp_label(r: Rect2, hp: float, sh: float, mx: float) -> void:
	var s := "%d / %d" % [int(ceil(hp)), int(mx)]
	if sh >= 1.0:
		s += "  +%d" % int(sh)
	_txt_c(Vector2(r.get_center().x, r.position.y + r.size.y - 3), s, 12, Color(0.85, 0.95, 1) if sh >= 1.0 else Color.WHITE)


## 화면 위 큰 체력바: 싸우는 중인 중간 보스, 없으면 막 보스
func _boss_bar() -> void:
	var b: Enemy = null
	for c in [world.mid_ref, world.boss_ref]:
		if c != null and is_instance_valid(c) and not c.dead and c.aggro:
			b = c
			break
	if b == null:
		return
	var s := canvas.size
	var r := Rect2(s.x / 2 - 260, 254.0 if Fit.tall else 20.0, 520, 16)   # 세로 화면: 미니맵 아래
	_txt_c(Vector2(s.x / 2, r.position.y - 4), ("중간보스 · " if b.boss == "mid" else "") + b.display_name, 15, Color(1, 0.75, 0.55))
	_bar(r, b.hp / b.mhp, Color(0.75, 0.18, 0.15), "%d / %d" % [int(ceil(b.hp)), int(b.mhp)])
	canvas.draw_rect(r, EDGE, false, 1)


## 내 버프·디버프: 좋은 것은 체력바 위, 나쁜 것(디버프)은 주문(D·F) 칸 위
var _buff_good := 0
var _buff_bad := 0   # 아이콘 · 남은 초 · 스택. 마우스를 올리면 설명
var _buff_rects: Array = []   # [칸, 버프 하나]
func _buff_bar(p: Player, r: Rect2) -> void:
	_buff_rects.clear()
	var t := Buffs.tex()
	if t == null:
		return
	var lst: Array = p.buff_list()
	if p.mf and Game.myth != "":   # 신화 효과: 신화 아이템 그림으로 ["myth", 남은 초, 스택, 이름, 설명, 신화 id]
		for m in p.mf.show_list():
			lst.append(["myth", float(m[2]), int(m[3]), str(m[0]), str(m[1]), str(m[4])])
	var sz := 28.0
	var ng := 0   # 좋은 것: 체력바 위
	var nb := 0   # 나쁜 것(디버프): 주문(D·F) 칸 위
	_buff_good = 0
	_buff_bad = 0
	for i in lst.size():
		var e: Array = lst[i]
		var key := str(e[0])
		var good: bool = true if key == "myth" else Buffs.DEF[key][2]
		var br: Rect2
		if good:
			if ng >= 7:
				continue
			br = Rect2(r.position.x + 92 + ng * (sz + 5), r.position.y - sz - 18, sz, sz)
			ng += 1
		else:
			if nb >= 10:
				continue
			br = Rect2((r.position.x + 332.0 if Fit.tall else _slot_rect(4).position.x) + nb * (sz + 5), r.position.y - sz - 18, sz, sz)
			nb += 1
		_buff_good = ng
		_buff_bad = nb
		if key == "myth":   # 신화: 주황 테두리 + 신화 아이템 그림
			canvas.draw_rect(br.grow(1.5), Color(1, 0.55, 0.15))
			var mt: Texture2D = DB.item_icon(str(e[5]))
			if mt:
				canvas.draw_texture_rect(mt, br, false)
		else:
			canvas.draw_rect(br.grow(1.5), Color(0.35, 0.8, 0.45) if good else Color(0.95, 0.3, 0.25))
			canvas.draw_texture_rect_region(t, br, Buffs.region(key))
		var left := float(e[1])
		if left >= 0.0:
			_txt_c(br.position + Vector2(sz / 2, sz + 13), ("%.1f" % left) if left < 10.0 else str(int(left)), 11, Color(0.95, 0.92, 0.85), font_r)
		if key == "shield":
			_txt_c(br.position + Vector2(sz / 2, sz + 13), str(int(e[2])), 11, Color(0.75, 0.9, 1), font_r)
		elif int(e[2]) > 1:
			_txt(br.position + Vector2(sz - 9, sz - 1), str(int(e[2])), 13, Color.WHITE)
		_buff_rects.append([br, e])


## 상점·보스 앞 모닥불로 이동하는 정신집중 게이지 (화면 아래 가운데, G 안내 칸 위). 머리 위 게이지는 world._draw_tp
func _tp_bar(s: Vector2) -> void:
	var v: float = world.tp_prog()
	if v < 0.0:
		return
	var w := minf(360.0, s.x - 40.0)
	var y := s.y - (152.0 if _buff_bad == 0 else 202.0)
	if Fit.tall:   # 캐릭터 발밑과 포털 버튼 사이
		y = s.y - 554.0
	elif Game.touch:
		y = s.y - 168.0 - (48.0 if _buff_bad + _buff_good > 0 else 0.0)
	var r := Rect2(s.x / 2 - w / 2, y - 62.0, w, 62)
	canvas.draw_rect(r, Color(0.05, 0.07, 0.11, 0.93))
	canvas.draw_rect(r, Color(0.5, 0.78, 1, 0.9), false, 1.5)
	_txt(r.position + Vector2(12, 20), "%s로 이동 중" % ("상점으" if world._tp_name == "상점" else world._tp_name), 15, Color(0.82, 0.93, 1))
	var left := "%.1f초" % maxf(0.0, world._tp_t)
	_txt(Vector2(r.end.x - 12 - font.get_string_size(left, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x, r.position.y + 20), left, 15, GOLD)
	var br := Rect2(r.position + Vector2(12, 27), Vector2(w - 24, 13))
	_bar(br, v, Color(0.36, 0.68, 1), "")
	canvas.draw_rect(br, Color(0.62, 0.85, 1, 0.8), false, 1.0)
	_txt_c(Vector2(s.x / 2, r.end.y - 7), "움직이거나 공격하면 취소됩니다", 12, Color(0.72, 0.76, 0.82), font_r)


func _bottom_bar(p: Player) -> void:
	var r := _bar_rect()
	_panel(r)
	# 초상화
	var pr := Rect2(r.position + Vector2(10, 8), Vector2(72, 72))
	canvas.draw_rect(pr, Color(0.15, 0.12, 0.1))
	if _portrait:
		canvas.draw_texture_rect(_portrait, pr, false)
	else:
		_txt_c(pr.get_center() + Vector2(0, 8), str(p.def.name).substr(0, 1), 30, GOLD)
	canvas.draw_rect(pr, EDGE, false, 1.5)
	_txt(pr.position + Vector2(4, 70), "Lv %d" % p.lv, 13, GOLD)
	# 막대
	var bx := r.position.x + 92
	var hr := Rect2(bx, r.position.y + 12, 190, 18)
	_bar(hr, p.hp / p.stats.hp, Color(0.85, 0.28, 0.23), "")
	_shield_over(hr, p.hp, p.shield, float(p.stats.hp))
	_hp_label(hr, p.hp, p.shield, float(p.stats.hp))
	_bar(Rect2(bx, r.position.y + 36, 190, 18), p.mp / p.stats.mp, Color(0.29, 0.55, 1), "%d / %d" % [int(p.mp), int(p.stats.mp)])
	_bar(Rect2(bx, r.position.y + 60, 190, 8), p.xp / p.xp_need() if p.lv < DB.lvmax else 1.0, Color(0.72, 0.55, 1), "")
	_buff_bar(p, r)
	if world.cold_map():   # 5막 추위 게이지 (아래 바 바로 위)
		var cc: float = p.cold
		_bar(Rect2(r.end.x - 200, r.position.y - 22, 190, 16), cc / 100.0, Color(0.55, 0.82, 1).lerp(Color(0.9, 0.97, 1), cc / 100.0), "추움 %d" % int(cc))
	# 스킬 칸
	var keys := ["Q", "W", "E", "R", "D", "F", "1", "2"]
	if _icons.is_empty():
		_load_icons(p)
	_pas_slot(p)
	for i in 8:
		if Fit.tall or (not Player.SPELLS_ON and (i == 4 or i == 5)):
			continue
		var cr := _slot_rect(i)
		canvas.draw_rect(cr, Color(0.13, 0.11, 0.1))
		var nm := ""
		var cdv := 0.0
		var cdmax := 1.0
		var locked := false
		var extra := ""
		if i < 4:
			var k: Dictionary = p.skill_def(i)
			nm = str(k.n)
			cdv = p.cd[i]
			cdmax = float(k.get("cd", 1))
			locked = not p.skill_unlocked(i)
			if p.skills and p.skills.cd_frozen(i):   # 지옥불 정령이 살아 있음: R = 이동 명령
				cdv = 0.0
				extra = "이동"
			if locked:
				extra = "Lv%d" % int(DB.unl[i])
			elif i == 0 and cdfx.re_t > 0.0:   # 한 번 더 찌르기는 마나 없이
				extra = "무료"
				nm = "한 번 더"
			elif p.mp < float(k.get("mp", 0)):
				canvas.draw_rect(cr, Color(0.1, 0.2, 0.6, 0.35))
		elif i < 6:
			nm = p.SPELLS[i - 4].n
			cdv = p.cd[i]
			cdmax = p.SPELLS[i - 4].cd
		else:
			nm = "체력 물약" if i == 6 else "마나 물약"
			extra = "×%d" % p.pots[i - 6]
			cdv = p.pot_cd[i - 6]
			cdmax = p.POT_CD
		var ic: Texture2D = _icons[i]
		if ic:
			var dim: bool = locked or (i >= 6 and p.pots[i - 6] <= 0)
			canvas.draw_texture_rect(ic, Rect2(cr.position + Vector2(5, 3), Vector2(46, 46)), false, Color(0.35, 0.35, 0.35) if dim else Color.WHITE)
		else:
			var col := Color(0.85, 0.7, 0.45) if i < 4 else (Color(0.5, 0.9, 0.6) if i < 6 else Color(0.9, 0.5, 0.5))
			canvas.draw_rect(Rect2(cr.position + Vector2(4, 4), Vector2(48, 36)), Color(col, 0.22 if not locked else 0.06))
		if i < 4:
			cdfx.draw_shade(canvas, cr, i, cdv)
		elif cdv > 0.0:
			cdfx._pie(canvas, cr, 1.0 - minf(1.0, cdv / cdmax), 1.0, Color(0, 0, 0, 0.66))
		var dk := 0.45 if cdv > cdmax * 0.12 else 1.0   # 재사용 대기 그늘에 덮인 글씨
		_txt(cr.position + Vector2(6, 18), keys[i], 14, (Color.WHITE if not locked else Color(0.5, 0.5, 0.5)).darkened(1.0 - dk))
		if extra != "":
			_txt(cr.position + Vector2(52 - font.get_string_size(extra, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x, 18), extra, 12, GOLD.darkened(1.0 - dk))
		_txt_c(cr.position + Vector2(28, 61), _short(nm), 10, GOLD if nm == "한 번 더" else (Color(0.85, 0.82, 0.75) if not locked else Color(0.45, 0.45, 0.45)), font_r)
		if cdv > 0:
			var hot: bool = i < 4 and cdfx.cut_t[i] > 0.0   # 방금 줄어든 숫자는 금빛으로 커졌다 돌아와요
			_txt_c(cr.get_center() + Vector2(0, 2), str(int(ceil(cdv))), 19 if hot else 16, cdfx.GOLD if hot else Color.WHITE)
		canvas.draw_rect(cr, EDGE if not locked else Color(0.3, 0.3, 0.3), false, 1)
		if i < 4:
			cdfx.draw_over(canvas, cr, i)
			if cdfx.txt_t[i] > 0.0:
				var up: float = 1.0 - cdfx.txt_t[i] / cdfx.TXT_T
				_txt_c(cr.position + Vector2(28, -6.0 - 16.0 * sqrt(up)), cdfx.cut_text(i), 14, Color(cdfx.GOLD, minf(1.0, 3.0 * (1.0 - up))))
	_inv_slots()


## 장비 칸 (웹판 하단 #inv): 스킬 칸 오른쪽, 2줄 × 6칸. 아이템 칸 수만큼 + 마지막은 장화
const INV_COLS := 6
var inv_new := [-1, 0]       # 방금 주운 아이템 칸과 그때 시각: 잠깐 금빛으로 반짝여요
func _inv_rect(k: int) -> Rect2:
	var r := _bar_rect()
	var x0 := r.position.x + 92 + 206 + (1 if Fit.tall else (9 if Player.SPELLS_ON else 7)) * 62 + 4
	return Rect2(x0 + (k % INV_COLS) * 33, r.position.y + 12 + (k / INV_COLS) * 33, 30, 30)


## 어비스 원정: 윗줄은 장착 6칸, 아랫줄은 장화와 가방 단추 (누르면 가방 창)
func _eq_n() -> int:
	return Game.EQ_MAX if Game.mode == "abyss" else Game.inv_cap()


func _bag_rect() -> Rect2:
	if Game.mode != "abyss":
		return Rect2()
	var a := _inv_rect(INV_COLS + 1)
	return Rect2(a.position, Vector2(_inv_rect(INV_COLS * 2 - 1).end.x - a.position.x, 30))


func _inv_slots() -> void:
	var cap := _eq_n()
	for k in cap + 1:
		var cr := _inv_rect(k)
		canvas.draw_rect(cr, Color(0.13, 0.11, 0.1))
		var tex: Texture2D = null
		var gold := false
		if k < cap and k < Game.inv.size():
			var id: String = Game.inv[k]
			tex = DB.item_icon(id)
			gold = Game.has_myth(id)
		elif k == cap and Game.boots != "":
			tex = DB.tex("res://art/icons/boots/%s.png" % Game.boots)
		if tex:
			canvas.draw_texture_rect(tex, cr.grow(-1), false)
		elif k == cap:
			_txt_c(cr.get_center() + Vector2(0, 5), "장화", 9, Color(0.45, 0.42, 0.38), font_r)
		canvas.draw_rect(cr, GOLD if gold else (Color(0.42, 0.36, 0.3) if k == cap else EDGE), false, 1)
		if k == int(inv_new[0]) and k < Game.inv.size():
			var el := (Time.get_ticks_msec() - int(inv_new[1])) / 3000.0
			if el < 1.0:
				canvas.draw_rect(cr.grow(2), Color(1, 0.88, 0.45, (1.0 - el) * (0.6 + 0.4 * sin(el * 28.0))), false, 2.5)
	var bg := _bag_rect()
	if bg.has_area():
		var hot := bg.has_point(canvas.get_local_mouse_position()) and not Game.touch
		var nb := maxi(0, Game.inv.size() - cap)
		var mb := Game.inv_cap() - cap
		var el2 := (Time.get_ticks_msec() - int(inv_new[1])) / 3000.0 if int(inv_new[0]) >= cap else 1.0
		canvas.draw_rect(bg, Color(0.24, 0.19, 0.14) if hot else Color(0.16, 0.13, 0.11))
		_txt_c(bg.get_center() + Vector2(0, 5), "가방 %d/%d%s" % [nb, mb, "" if Game.touch else "  (I)"], 13, Color(1, 0.6, 0.5) if nb >= mb else Color(0.9, 0.85, 0.75), font_r)
		canvas.draw_rect(bg, GOLD if hot else EDGE, false, 1)
		if el2 < 1.0:
			canvas.draw_rect(bg.grow(2), Color(1, 0.88, 0.45, (1.0 - el2) * (0.6 + 0.4 * sin(el2 * 28.0))), false, 2.5)


## 지도의 시체 표시: 작은 비석
func _grave(q: Vector2, k: float) -> void:
	var b := PackedVector2Array([Vector2(-2.6, 3), Vector2(-2.6, -1.2), Vector2(-1.4, -3.2), Vector2(1.4, -3.2), Vector2(2.6, -1.2), Vector2(2.6, 3)])
	for i in b.size():
		b[i] = q + b[i] * k
	canvas.draw_colored_polygon(b, Color(0.8, 0.78, 0.86))
	b.append(b[0])
	canvas.draw_polyline(b, Color(0.12, 0.1, 0.14), 1.0)


## 아래 스킬 칸 자리 (Q W E R D F 1 2)
func _slot_rect(i: int) -> Rect2:
	var r := _bar_rect()
	if not Player.SPELLS_ON and i >= 4:   # 스펠 칸(D·F)을 빼서 물약이 그 자리로 와요
		i = maxi(4, i - 2)
	return Rect2(r.position.x + 92 + 206 + (i + 1) * 62, r.position.y + 12, 56, 64)   # 맨 앞 칸은 패시브


# ------------------------------------------------------------------ 패시브 칸 (롤처럼 Q 왼쪽에, 스킬보다 조금 작게)
## 어두움 = 지금은 효과 없음 · 금빛 = 최대로 쌓였거나 다음 한 번이 특별함 · 아래 점 = 쌓인 수 · 아래 글 = 지금 적용되는 값
const PasInfo := preload("res://scripts/passive_info.gd")
const PAS_I := 50            # 설명 창에서 쓰는 칸 번호
var _pas_icon: Texture2D = null
var _pas_st: Dictionary = {}
var _pas_ms := -1000
var _pas_pop := 0.0          # 막 금빛이 된 순간 번쩍 (1 → 0)
func _pas_rect() -> Rect2:
	var r := _bar_rect()
	return Rect2(r.position.x + 92 + 206, r.position.y + 12, 56, 64)


func _pas_slot(p: Player) -> void:
	if p.skills == null or not p.bdef.has("pas"):
		return
	var ms := Time.get_ticks_msec()
	if ms - _pas_ms >= 100 or _pas_st.is_empty():   # 1초에 10번만 계산해요
		var was: bool = _pas_st.get("hot", false)
		_pas_ms = ms
		_pas_st = PasInfo.state(p)
		if _pas_st.hot and not was:
			_pas_pop = 1.0
	var s := _pas_st
	var cr := _pas_rect()
	canvas.draw_rect(cr, Color(0.13, 0.11, 0.1))
	var ir := Rect2(cr.position + Vector2(8, 4), Vector2(40, 40))
	if s.hot:   # 준비됨: 금빛이 숨 쉬듯
		var a := 0.35 + 0.25 * sin(ms / 160.0)
		canvas.draw_rect(ir.grow(4), Color(1, 0.82, 0.35, a * 0.5))
		canvas.draw_rect(ir.grow(2.5), Color(1, 0.82, 0.35, a + 0.35))
	if _pas_icon:
		canvas.draw_texture_rect(_pas_icon, ir, false, Color.WHITE if s.on else Color(0.42, 0.42, 0.42))
	else:
		canvas.draw_rect(ir, Color(0.6, 0.57, 0.5, 0.35))
		_txt_c(ir.get_center() + Vector2(0, 6), "P", 18, Color(0.95, 0.9, 0.8))
	if _pas_pop > 0.0:
		canvas.draw_rect(ir, Color(1, 1, 0.85, _pas_pop * 0.8))
		_pas_pop = maxf(0.0, _pas_pop - 0.08)
	canvas.draw_rect(ir, GOLD if s.hot else (EDGE if s.on else Color(0.3, 0.3, 0.3)), false, 1)
	if s.max > 0:   # 쌓인 수: 작은 점
		var w := minf(7.0, (48.0 - (s.max - 1) * 2.0) / s.max)
		var x0: float = cr.get_center().x - (s.max * w + (s.max - 1) * 2.0) / 2.0
		for i in int(s.max):
			canvas.draw_rect(Rect2(x0 + i * (w + 2.0), cr.position.y + 49, w, 3), GOLD if i < s.n else Color(0.32, 0.3, 0.27))
	if s.left >= 0.0:   # 남은 시간: 아이콘 아래 끝의 줄
		canvas.draw_rect(Rect2(ir.position.x, ir.end.y - 3, ir.size.x * clampf(s.left, 0.0, 1.0), 3), Color(0.55, 0.9, 1))
	_txt_c(cr.position + Vector2(28, 61), str(s.s), 10, Color(1, 0.86, 0.45) if s.hot else (Color(0.72, 0.9, 0.62) if s.on else Color(0.5, 0.48, 0.45)), font_r)
	canvas.draw_rect(cr, Color(EDGE, 0.55), false, 1)


# ------------------------------------------------------------------ 스킬 칸 마우스 설명 (K 창 기본 정보, 미리보기 없이)
var _tip: PanelContainer
var _tip_txt: RichTextLabel
var _tip_i := -1

func _build_tip() -> void:
	_tip = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.06, 0.06, 0.95)
	sb.border_color = EDGE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	_tip.add_theme_stylebox_override("panel", sb)
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.visible = false
	_tip_txt = RichTextLabel.new()
	_tip_txt.bbcode_enabled = true
	_tip_txt.fit_content = true
	_tip_txt.scroll_active = false
	_tip_txt.custom_minimum_size = Vector2(380, 0)
	_tip_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_txt.add_theme_font_override("normal_font", font_r)
	_tip_txt.add_theme_font_override("bold_font", font)
	_tip_txt.add_theme_font_size_override("normal_font_size", 13)
	_tip_txt.add_theme_font_size_override("bold_font_size", 14)
	_tip.add_child(_tip_txt)
	add_child(_tip)


func _tip_tick() -> void:
	var p: Player = world.player
	var m := canvas.get_local_mouse_position()
	var hit := -1
	var pt: Array = party.tip()
	if not pt.is_empty():   # 우리 팀 창의 아이템 설명
		_tip_i = -1
		if _tip_txt.text != pt[1] or not _tip.visible:
			_tip_txt.text = pt[1]
			_tip.reset_size()
		var pr: Rect2 = pt[0]
		var pz := _tip.get_combined_minimum_size()
		var py := pr.end.y + 10.0
		if py + pz.y > canvas.size.y - 8.0:   # 아래가 좁으면 위로
			py = maxf(8.0, pr.position.y - pz.y - 10.0)
		_tip.position = Vector2(clampf(pr.get_center().x - pz.x / 2.0, 8.0, canvas.size.x - pz.x - 8.0), py)
		_tip.visible = true
		return
	if p != null and free_screen():
		for i in 8:
			if Fit.tall or (not Player.SPELLS_ON and (i == 4 or i == 5)):
				continue
			if _slot_rect(i).has_point(m):
				hit = i
				break
		if _pas_rect().has_point(m) and p.skills != null and p.bdef.has("pas"):
			hit = PAS_I
		for k in _eq_n() + 1:
			if _inv_rect(k).has_point(m) and ((k < _eq_n() and k < Game.inv.size()) or (k == _eq_n() and Game.boots != "")):
				hit = 100 + k
				break
	if p != null and free_screen() and hit < 0:
		for k in _buff_rects.size():
			if (_buff_rects[k][0] as Rect2).has_point(m):
				hit = 200 + k
				break
	if hit < 0:
		_tip.visible = false
		_tip_i = -1
		return
	if hit != _tip_i or Engine.get_process_frames() % 15 == 0:
		_tip_i = hit
		_tip_txt.text = _tip_text(p, hit)
		_tip.reset_size()
	var sr: Rect2 = _buff_rects[hit - 200][0] if hit >= 200 else (_pas_rect() if hit == PAS_I else (_slot_rect(hit) if hit < 100 else _inv_rect(hit - 100)))
	var ts := _tip.get_combined_minimum_size()
	var x := clampf(sr.get_center().x - ts.x / 2.0, 8.0, canvas.size.x - ts.x - 8.0)
	_tip.position = Vector2(x, sr.position.y - ts.y - 14)
	_tip.visible = true


func _tip_text(p: Player, i: int) -> String:
	if i == PAS_I:
		return info.passive_text(p)
	if i >= 200:   # 버프
		if i - 200 >= _buff_rects.size():
			return ""
		var e: Array = _buff_rects[i - 200][1]
		var d: Array = [str(e[3]), str(e[4]), true] if str(e[0]) == "myth" else Buffs.DEF[str(e[0])]
		var extra := ""
		if float(e[1]) >= 0.0:
			extra += "  [color=#9c958a]%.1f초[/color]" % float(e[1])
		if int(e[2]) > 1:
			extra += "  [color=#f2c14e]%s %d[/color]" % ["양" if str(e[0]) == "shield" else "중첩", int(e[2])]
		return "[b][color=%s]%s[/color][/b]%s
[color=#cfc6b4]%s[/color]" % [("#ffa64a" if str(e[0]) == "myth" else "#8fe39a") if d[2] else "#ff7a6e", d[0], extra, d[1]]
	if i >= 100:   # 장비 칸
		var k := i - 100
		if k == _eq_n():
			for bt in DB.boots:
				if str(bt.id) == Game.boots:
					return "[b]%s[/b]  [color=#9c958a]장화[/color]\n[color=#cfc6b4]%s[/color]" % [bt.n, bt.d]
			return ""
		var id: String = Game.inv[k]
		var it: Dictionary = DB.items[id]
		var t := "[b]%s[/b]%s\n[color=#cfc6b4]%s[/color]" % [it.n, "  [color=#f2c14e]신화[/color]" if Game.has_myth(id) else "", shop._stats_text(it.get("s", {}))]
		if it.has("my"):
			t += "\n[color=#f2c14e]%s[/color]" % it.my
		return t + "\n[color=#9c958a]대장간에서 %dG에 팔 수 있습니다[/color]" % Game.sell_value(id)
	if i < 4:
		return info.skill_text(p, i)
	if i < 6:
		var sp: Dictionary = p.SPELLS[i - 4]
		var d: String = ("체력을 15 + 최대 체력 10%%(%d) 회복합니다." % int(15 + float(p.stats.hp) * 0.1)) if sp.id == "heal" else str(sp.d)
		return "[b]%s %s[/b]\n[color=#cfc6b4]%s[/color]\n[color=#9c958a]재사용 %d초[/color]" % [["D", "F"][i - 4], sp.n, d, int(sp.cd)]
	var nm := "체력 물약" if i == 6 else "마나 물약"
	var e := "최대 체력 40% 회복" if i == 6 else "최대 마나 50% 회복"
	return "[b]%d %s[/b]  [color=#f2c14e]×%d[/color]\n[color=#cfc6b4]%s[/color]\n[color=#9c958a]대장간에서 %dG에 사고, %dG에 팔 수 있습니다[/color]" % [i - 5, nm, p.pots[i - 6], e, Game.POT_COST, Game.POT_SELL]


## 하단 칸 아이콘 (docs/icons.md 규칙: 빌드 전용 아이콘이 있으면 그것, 없으면 영웅 기본)
func _load_icons(p: Player) -> void:
	_icons = []
	_pas_icon = PasInfo.icon(p.hero, str(p.bdef.get("id", "")))
	_pas_st = {}
	for k in ["q", "w", "e", "r"]:
		var a := "res://art/icons/skill/%s_%s_%s.png" % [Game.hero, p.nbr, k]
		var b := "res://art/icons/skill/%s_%s.png" % [Game.hero, k]
		_icons.append(load(a) if p.nbr != "" and ResourceLoader.exists(a) else (load(b) if ResourceLoader.exists(b) else null))
	for sp in p.SPELLS:
		var f := "res://art/icons/spell/%s.png" % sp.id
		_icons.append(load(f) if ResourceLoader.exists(f) else null)
	_icons.append(load("res://art/icons/util/pot_hp.png"))
	_icons.append(load("res://art/icons/util/pot_mp.png"))


func _short(s: String) -> String:
	return s if s.length() <= 6 else s.substr(0, 6)


# ------------------------------------------------------------------ 창
func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(220, 44)
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 18)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


func _overlay() -> Control:
	var o := ColorRect.new()
	o.color = Color(0, 0, 0, 0.6)
	o.set_anchors_preset(Control.PRESET_FULL_RECT)
	o.visible = false
	add_child(o)
	return o


## 화면 전체 칸에 창을 넣어요 (휴대폰은 화면에 맞게 키워요)
func _hold(parent: Control, pc: Control, w: float) -> void:
	var h := Control.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(h)
	h.add_child(pc)
	if Game.touch:
		Fit.center(pc, Vector2(w, 0), Vector2(w, 0))
		Fit.win(h, pc)


func _build_pause() -> void:
	_pause = _overlay()
	# 화면 한가운데: 안에 든 버튼 폭이 바뀌어도 늘 가운데에 와요
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(cc)
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.075, 0.065, 0.94)
	sb.border_color = EDGE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(24)
	pc.add_theme_stylebox_override("panel", sb)
	cc.add_child(pc)
	Fit.win(cc, pc)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(300, 0)
	v.add_theme_constant_override("separation", 12)
	pc.add_child(v)
	var l := Label.new()
	l.text = "일시정지"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", 30)
	v.add_child(l)
	v.add_child(_btn("계속하기", toggle_pause))
	v.add_child(_btn("설정 (조작·화면·소리)", func(): SoundWin.open(self)))
	if Net.online:
		v.add_child(_btn("방 나가기", _to_title))
	elif Game.tut:
		v.add_child(_btn("튜토리얼 건너뛰기", func():
			toggle_pause()
			world.tut.finish(true)))
	else:
		v.add_child(_btn("저장하고 나가기", _to_title))
		var gv := _btn("원정 포기", Callable())
		gv.add_theme_color_override("font_color", Color(1, 0.6, 0.5))
		gv.pressed.connect(func():
			if gv.text == "원정 포기":
				gv.text = "한 번 더 누르면 포기합니다"
				return
			gv.text = "원정 포기"
			world.run_end(false, true))
		v.add_child(gv)


func _build_end() -> void:
	_end = _overlay()
	_end.process_mode = Node.PROCESS_MODE_ALWAYS
	_end.color = Color(0, 0, 0, 0.72)
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.075, 0.065, 0.97)
	sb.border_color = EDGE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(26)
	pc.add_theme_stylebox_override("panel", sb)
	pc.set_anchors_preset(Control.PRESET_CENTER)
	pc.custom_minimum_size = Vector2(560, 0)
	pc.position = Vector2(-280, -200)
	_hold(_end, pc, 560)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	pc.add_child(v)
	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_override("font", font)
	_end_title.add_theme_font_size_override("font_size", 38)
	_end_title.add_theme_color_override("font_color", GOLD)
	v.add_child(_end_title)
	_end_sub = Label.new()
	_end_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_sub.add_theme_font_override("font", font_r)
	_end_sub.add_theme_color_override("font_color", Color(0.85, 0.82, 0.75))
	v.add_child(_end_sub)
	_end_stats = HBoxContainer.new()
	_end_stats.alignment = BoxContainer.ALIGNMENT_CENTER
	_end_stats.add_theme_constant_override("separation", 10)
	v.add_child(_end_stats)
	_end_badge = RichTextLabel.new()
	_end_badge.bbcode_enabled = true
	_end_badge.fit_content = true
	_end_badge.scroll_active = false
	_end_badge.add_theme_font_override("normal_font", font_r)
	_end_badge.add_theme_font_override("bold_font", font)
	_end_badge.add_theme_font_size_override("normal_font_size", 19)
	_end_badge.add_theme_font_size_override("bold_font_size", 22)
	v.add_child(_end_badge)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	_end_upg = _btn("휘장 강화하러 가기", func():
		get_tree().paused = false
		if Game.mode == "abyss":   # 어비스 원정: 같은 에피소드·난이도로 마을에서 다시 시작해요
			preload("res://scripts/abyss_mode.gd").start(Game.ep, Game.diff)
			get_tree().change_scene_to_file("res://scenes/world.tscn")
			return
		Meta.open_upg = true
		get_tree().change_scene_to_file("res://scenes/title.tscn"))
	row.add_child(_end_upg)
	row.add_child(_btn("메인 화면으로", _to_title))


## 원정 결과 (웹판 runEnd): 성공·실패, 돌파한 막·레벨·처치·시간, 받은 휘장
func show_result(win: bool, sub: String, got: int, total: int) -> void:
	_end_title.text = "원정 성공" if win else "원정 실패"
	_end_title.add_theme_color_override("font_color", GOLD if win else Color(0.89, 0.31, 0.18))
	_end_sub.text = sub
	for ch in _end_stats.get_children():
		ch.queue_free()
	var t := int(Game.run_time)
	for kv in [["%d / %d" % [Game.act, Game.acts_total()], "돌파한 막"], ["Lv %d" % world.player.lv, "레벨"],
			["%d" % Game.kills, "처치"], ["%d:%02d" % [t / 60, t % 60], "시간"]]:
		var c := VBoxContainer.new()
		c.custom_minimum_size = Vector2(118, 0)
		var a := Label.new()
		a.text = kv[0]
		a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		a.add_theme_font_override("font", font)
		a.add_theme_font_size_override("font_size", 24)
		c.add_child(a)
		var b := Label.new()
		b.text = kv[1]
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_override("font", font_r)
		b.add_theme_font_size_override("font_size", 13)
		b.add_theme_color_override("font_color", Color(0.7, 0.66, 0.6))
		c.add_child(b)
		_end_stats.add_child(c)
	var where := "" if Meta.slot >= 0 else "  (저장 슬롯 없음)"
	_end_badge.text = "[center]원정 휘장 [b][color=#ffd36a]+%d[/color][/b]   (보유 %d)%s[/center]" % [got, total, where]
	_end_upg.visible = Meta.slot >= 0 and not Net.online
	if Game.mode == "abyss":
		_end_badge.text = ""
		_end_upg.text = "마을로 돌아가기"
		_end_upg.visible = true
	_end.visible = true
	_pause.visible = false
	Net.pause(get_tree(), true)


## 막 완수 정산 창 (웹판 actClear의 settle)
func _build_settle() -> void:
	_settle = _overlay()
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.075, 0.065, 0.97)
	sb.border_color = EDGE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(22)
	pc.add_theme_stylebox_override("panel", sb)
	pc.set_anchors_preset(Control.PRESET_CENTER)
	pc.custom_minimum_size = Vector2(400, 0)
	pc.position = Vector2(-200, -170)
	_hold(_settle, pc, 400)
	_settle_box = VBoxContainer.new()
	_settle_box.add_theme_constant_override("separation", 8)
	pc.add_child(_settle_box)


func _settle_row(a: String, b: String, c: Color, big := false) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = a
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_override("font", font if big else font_r)
	l.add_theme_font_size_override("font_size", 17 if big else 15)
	h.add_child(l)
	var r := Label.new()
	r.text = b
	r.add_theme_font_override("font", font)
	r.add_theme_font_size_override("font_size", 17 if big else 15)
	r.add_theme_color_override("font_color", c)
	h.add_child(r)
	_settle_box.add_child(h)


func show_settle(title: String, sub: String, rows: Array, tot: int, badges: int, cb: Callable) -> void:
	for ch in _settle_box.get_children():
		ch.queue_free()
	var t := Label.new()
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_override("font", font)
	t.add_theme_font_size_override("font_size", 30)
	t.add_theme_color_override("font_color", GOLD)
	_settle_box.add_child(t)
	var s := Label.new()
	s.text = sub
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.add_theme_color_override("font_color", Color(0.8, 0.75, 0.65))
	_settle_box.add_child(s)
	_settle_box.add_child(HSeparator.new())
	for r in rows:
		_settle_row(str(r[0]), "+%dG" % int(r[1]), GOLD)
	_settle_row("마법의 돌", "+1", Color(0.56, 0.89, 1))
	_settle_box.add_child(HSeparator.new())
	_settle_row("합계", "+%dG" % tot, GOLD, true)
	var bl := Label.new()
	bl.text = "원정 휘장 %d개 확보 중" % badges
	bl.visible = Game.mode == ""
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bl.add_theme_color_override("font_color", Color(0.75, 0.7, 0.6))
	_settle_box.add_child(bl)
	var b := _btn("계속", settle_continue)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_settle_box.add_child(b)
	_settle_cb = cb
	_settle.visible = true
	Net.pause(get_tree(), true)


func settle_open() -> bool:
	return _settle.visible


func settle_continue() -> void:
	if not _settle.visible:
		return
	_settle.visible = false
	Net.pause(get_tree(), false)
	if _settle_cb.is_valid():
		_settle_cb.call()


# ------------------------------------------------------------------ 축복 선택 (웹판 offerBoons)
func _build_boons() -> void:
	_boon = _overlay()
	_boon.process_mode = Node.PROCESS_MODE_ALWAYS
	_boon.gui_input.connect(_fx_skip_input)
	var bg := TextureRect.new()
	bg.texture = DB.tex("res://art/town/altar_bg.jpg")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.55, 0.52, 0.5)
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_boon.add_child(bg)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_boon.add_child(cc)
	_boon_box = VBoxContainer.new()
	_boon_box.add_theme_constant_override("separation", 14)
	cc.add_child(_boon_box)
	Fit.win(cc, _boon_box)


## 카드 3장(칭호 '축복받은 자'면 4장 — 칭호 단계에서 연결). 고르면 게임이 다시 움직이고 cb 실행
## cards: 이어할 때 고르던 카드 그대로 (비우면 새로 뽑아요)
func show_boons(why: String, cb: Callable, cards: Array = []) -> void:
	_boon_cb = cb
	_boon_why = why
	_fill_boons(cards if not cards.is_empty() else Game.boon_pool(3))
	_boon.visible = true
	Net.pause(get_tree(), true)


func boons_open() -> bool:
	return _boon.visible and not _rune_mode


func runes_open() -> bool:
	return _boon.visible and _rune_mode


func close_runes() -> void:
	if not runes_open():
		return
	_boon.visible = false
	_rune_mode = false
	Net.pause(get_tree(), false)
	if _rune_cb.is_valid():
		_rune_cb.call()


var _boon_cur: Array = []   # 지금 축복 창 카드 (다른 창 연출에 가려지면 다시 보여 줘요)
func _fill_boons(cards: Array) -> void:
	_boon_cur = cards
	_fx_cards = []
	for ch in _boon_box.get_children():
		ch.queue_free()
	var t := Label.new()
	t.text = "축복 선택"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_override("font", font)
	t.add_theme_font_size_override("font_size", 32)
	t.add_theme_color_override("font_color", Color(0.8, 0.7, 1))
	_boon_box.add_child(t)
	var sub := Label.new()
	sub.text = "%s — 하나를 고르고 확인을 누르세요. 이번 원정 동안 유지됩니다." % _boon_why
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", font_r)
	sub.add_theme_color_override("font_color", Color(0.85, 0.8, 0.75))
	Fit.wrap_tall(sub, 420)
	_boon_box.add_child(sub)
	var row := Fit.flip(14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_boon_box.add_child(row)
	for b in cards:
		var btn := Button.new()
		Fit.msize(btn, Vector2(220, 150), Vector2(420, 130))
		btn.focus_mode = Control.FOCUS_NONE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.12, 0.09, 0.16, 0.97)
		sb.border_color = Color(0.7, 0.58, 0.95)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		btn.add_theme_stylebox_override("normal", sb)
		var sh := sb.duplicate()
		sh.bg_color = Color(0.2, 0.15, 0.28, 0.98)
		sh.border_color = GOLD
		btn.add_theme_stylebox_override("hover", sh)
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 12
		v.offset_right = -12
		v.offset_top = 14
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_theme_constant_override("separation", 8)
		btn.add_child(v)
		var n := Label.new()
		n.text = str(b.n)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.add_theme_font_override("font", font)
		n.add_theme_font_size_override("font_size", 20)
		n.add_theme_color_override("font_color", GOLD)
		v.add_child(n)
		var d := Label.new()
		d.text = shop.crit_txt(str(b.d))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		d.add_theme_font_override("font", font_r)
		d.add_theme_font_size_override("font_size", 15)
		v.add_child(d)
		var have: int = Game.boon_count(str(b.id))
		if have > 0:
			var h := Label.new()
			h.text = "보유 %d" % have
			h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			h.add_theme_font_override("font", font_r)
			h.add_theme_font_size_override("font_size", 13)
			h.add_theme_color_override("font_color", Color(0.75, 0.7, 0.9))
			v.add_child(h)
		for c in v.get_children():
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.pressed.connect(_pick_card.bind("boon", btn, str(b.n), _fx_pick.bind(btn, "boon", str(b.id), str(b.n))))
		row.add_child(_fx_slot(btn, BOON_TINT))
	_pick_open("boon", _boon_box, _fx_cards)
	if Game.rerolls > 0:
		var rr := _btn("새로고침 (%d)" % Game.rerolls, func():
			if _pick_wait("boon"):
				return
			Game.rerolls -= 1
			_fill_boons(Game.boon_pool(3))
			world.autosave())
		rr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_boon_box.add_child(rr)
	_fx_switch(_boon_box, func(): _fill_boons(cards))
	_fx_begin(BOON_TINT)


## 원정 성공 룬 보상 창 (웹판 offerRunes 화면) — 축복 창 자리를 같이 써요
const RUNE_TC := {"정밀": Color(1, 0.72, 0.42), "마법": Color(0.62, 0.72, 1), "지배": Color(1, 0.5, 0.5), "결의": Color(0.55, 0.9, 0.6), "영감": Color(0.55, 0.88, 0.95)}
const CORE_C := Color(0.8, 0.7, 1)

var _rune_mode := false
var _rune_cb: Callable

func show_runes(got: Array, cb: Callable) -> void:
	_rune_mode = true
	_rune_cb = cb
	for ch in _boon_box.get_children():
		ch.queue_free()
	var t := Label.new()
	t.text = "룬 획득"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_override("font", font)
	t.add_theme_font_size_override("font_size", 32)
	t.add_theme_color_override("font_color", CORE_C)
	_boon_box.add_child(t)
	var ep: Dictionary = DB.episodes[clampi(Game.ep, 0, DB.episodes.size() - 1)]
	var sub := Label.new()
	sub.text = "%s · %s 완수 보상" % [ep.get("n", ""), DB.diff[Game.diff].n]
	var ch := float(Meta.CORECH[clampi(Game.ep, 0, 4)][Game.diff])
	if ch > 0:
		sub.text += " · 핵심 룬 확률 %d%%" % int(round(ch * 100))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", font_r)
	sub.add_theme_color_override("font_color", Color(0.85, 0.8, 0.75))
	Fit.wrap_tall(sub, 420)
	_boon_box.add_child(sub)
	var row := Fit.flip(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_boon_box.add_child(row)
	for g in got:
		var id := str(g.id)
		var r := Meta.rune_def(id)
		var core: bool = g.core
		var col: Color = CORE_C if core else RUNE_TC.get(str(r.t), GOLD)
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(250, 300)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.12, 0.09, 0.16, 0.97) if core else Color(0.1, 0.08, 0.07, 0.97)
		sb.border_color = col
		sb.set_border_width_all(3 if core else 2)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 14
		sb.content_margin_bottom = 14
		card.add_theme_stylebox_override("panel", sb)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		card.add_child(v)
		var k := Label.new()
		k.text = ("각성 룬 · " + Meta.rune_who(r) if r.has("hero") else "핵심 룬") if core else "일반 룬 · %s" % r.t
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k.add_theme_font_override("font", font)
		k.add_theme_font_size_override("font_size", 14)
		k.add_theme_color_override("font_color", col)
		v.add_child(k)
		var ic := TextureRect.new()
		ic.texture = DB.tex("res://art/runes/%s.png" % id)
		ic.custom_minimum_size = Vector2(80, 80)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		v.add_child(ic)
		var n := Label.new()
		n.text = str(r.n)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.add_theme_font_override("font", font)
		n.add_theme_font_size_override("font_size", 22)
		n.add_theme_color_override("font_color", GOLD)
		v.add_child(n)
		var lv := Label.new()
		var sh := int(g.sh)
		if sh > 0:
			lv.text = "이미 최대 Lv %d → 룬 파편 +%d" % [int(g.lv), sh]
		elif int(g.from) == 0:
			lv.text = "새 룬! Lv 1"
		else:
			lv.text = "Lv %d → Lv %d" % [int(g.from), int(g.lv)]
		lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lv.add_theme_font_override("font", font)
		lv.add_theme_font_size_override("font_size", 15)
		lv.add_theme_color_override("font_color", Color(0.7, 0.95, 0.7) if sh == 0 else Color(0.8, 0.75, 0.95))
		v.add_child(lv)
		var d := Label.new()
		d.text = Meta.rune_txt(id, int(g.lv))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(220, 0)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		d.add_theme_font_override("font", font_r)
		d.add_theme_font_size_override("font_size", 14)
		d.add_theme_color_override("font_color", Color(0.88, 0.84, 0.78))
		v.add_child(d)
		row.add_child(card)
		log_msg(("%s은(는) 이미 최대입니다. 룬 파편 +%d" % [r.n, sh]) if sh > 0 else ("룬 획득: %s Lv %d" % [r.n, int(g.lv)]), CORE_C)
	if Game.diff >= 1:
		var sp := Label.new()
		sp.text = "%s 완수 보너스: 룬 파편 +%d  (보유 %d)" % [DB.diff[Game.diff].n, 10 + 5 * Game.ep + 5 * Game.diff, int(Meta.data.get("shards", 0))]
		sp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sp.add_theme_font_override("font", font_r)
		sp.add_theme_color_override("font_color", CORE_C)
		Fit.wrap_tall(sp, 420)
		_boon_box.add_child(sp)
	if Meta.last_cshards > 0:
		var cl := Label.new()
		cl.text = "핵심 룬 파편 +%d  (보유 %d · %d개면 핵심 룬 하나를 얻습니다)" % [Meta.last_cshards, int(Meta.data.get("cshards", 0)), Meta.CSHARD_COST]
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.add_theme_font_override("font", font)
		cl.add_theme_color_override("font_color", Color(0.95, 0.7, 1))
		Fit.wrap_tall(cl, 420)
		_boon_box.add_child(cl)
	if int(Meta.last_awk.get("ap", 0)) > 0:
		var al := Label.new()
		al.text = "어비스 포인트 +%d  (보유 %d · 룬 창에서 각성 룬을 강화합니다)" % [int(Meta.last_awk.ap), int(Meta.data.get("ap", 0))]
		al.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		al.add_theme_font_override("font", font)
		al.add_theme_color_override("font_color", AwkWin.PINK)
		Fit.wrap_tall(al, 420)
		_boon_box.add_child(al)
	var ok := _btn("확인", func():
		if not _pick_wait("rune"):
			close_runes())
	_pk["rune"] = {"t": PICK_LOCK, "ok": ok, "btn": ok, "act": close_runes, "cards": []}   # Enter 로도 닫혀요
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.custom_minimum_size = Vector2(200, 46)
	_boon_box.add_child(ok)
	_boon.visible = true
	Net.pause(get_tree(), true)


func pick_boon(id: String) -> void:
	if not _boon.visible or _rune_mode:
		return
	Game.boons.append(id)
	if id == "pot":
		world.player.pots[0] += 2
		world.player.pots[1] += 2
	world.player.calc()
	_boon.visible = false
	Net.pause(get_tree(), false)
	for b in DB.boons:
		if b.id == id:
			log_msg("축복: %s — %s" % [b.n, b.d], Color(0.8, 0.7, 1))
	world.autosave()
	if _boon_cb.is_valid():
		_boon_cb.call()


func toggle_pause() -> void:
	if _end.visible or _settle.visible or _boon.visible:
		return
	if _aug.visible:
		close_augs()
		return
	_pause.visible = not _pause.visible
	Net.pause(get_tree(), _pause.visible)


func _to_title() -> void:
	get_tree().paused = false
	if Net.online:   # 멀티: 방에서 나가 메인 화면으로
		Net.leave()
		get_tree().change_scene_to_file("res://scenes/menu.tscn")
		return
	if world:
		world.autosave()   # 하던 맵 그대로 저장하고 나가요
	Meta.menu_to = "main"
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


# ------------------------------------------------------------------ 스킬 증강 고르기 (웹판 offerAug)
func _build_augs() -> void:
	_aug = _overlay()
	_aug.process_mode = Node.PROCESS_MODE_ALWAYS
	_aug.color = Color(0.02, 0.02, 0.05, 0.78)
	_aug.gui_input.connect(_fx_skip_input)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_aug.add_child(cc)
	_aug_box = VBoxContainer.new()
	_aug_box.add_theme_constant_override("separation", 14)
	cc.add_child(_aug_box)
	Fit.win(cc, _aug_box)


## 다른 창이 열려 있지 않은지 (증강 창을 저절로 열어도 되는지)
func free_screen() -> bool:
	return not (_pause.visible or _end.visible or _settle.visible or shop.visible or _boon.visible or _aug.visible or info.visible or mset.visible)


func augs_open() -> bool:
	return _aug.visible


func show_augs() -> void:
	if Game.aug_pick <= 0:
		return
	# 닫았다 다시 열면 같은 카드 (다시 뽑기는 버튼으로만: 마법의 돌·무료 횟수)
	if Game.aug_hold.is_empty():
		Game.aug_hold = Game.aug_cards(world.player.lv)
	_aug_cards = Game.aug_hold
	if _aug_cards.is_empty():   # 더 고를 증강이 없어요
		Game.aug_pick = 0
		return
	_fill_augs()
	_aug.visible = true
	Net.pause(get_tree(), true)


func close_augs() -> void:
	_aug.visible = false
	Net.pause(get_tree(), false)
	world.aug_later = 20.0


const SLOT_TAG := {0: "Q", 1: "W", 2: "E", 3: "R", "atk": "기본", "pas": "패시브"}


func _fill_augs() -> void:
	_fx_cards = []
	for ch in _aug_box.get_children():
		ch.queue_free()
	var t := Label.new()
	t.text = "스킬 증강"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_override("font", font)
	t.add_theme_font_size_override("font_size", 32)
	t.add_theme_color_override("font_color", Color(0.55, 0.85, 1))
	_aug_box.add_child(t)
	var sub := Label.new()
	sub.text = "하나를 고르고 확인을 누르세요. 이미 가진 증강을 고르면 강화됩니다 (스킬 피해 +20%%, 재사용 대기시간 -8%%).%s" % ("  ·  남은 선택 %d" % Game.aug_pick if Game.aug_pick > 1 else "")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", font_r)
	sub.add_theme_color_override("font_color", Color(0.8, 0.82, 0.88))
	Fit.wrap_tall(sub, 420)
	_aug_box.add_child(sub)
	var row := Fit.flip(14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_aug_box.add_child(row)
	for x in _aug_cards:
		var lv := Game.al(str(x.id))
		var up := lv > 0
		var btn := Button.new()
		Fit.msize(btn, Vector2([250, 250, 250, 250, 236, 200][mini(5, _aug_cards.size())], 190), Vector2(420, 150))   # 세로 화면: 옆으로 긴 카드를 아래로 쌓아요
		btn.focus_mode = Control.FOCUS_NONE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.1, 0.16, 0.97)
		sb.border_color = GOLD if up else Color(0.45, 0.7, 0.95)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		btn.add_theme_stylebox_override("normal", sb)
		var sh := sb.duplicate()
		sh.bg_color = Color(0.12, 0.17, 0.26, 0.98)
		sh.border_color = GOLD
		btn.add_theme_stylebox_override("hover", sh)
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 12
		v.offset_right = -12
		v.offset_top = 10
		v.add_theme_constant_override("separation", 6)
		btn.add_child(v)
		var slot = Game.aug_slot(x)
		var tag := Label.new()
		var sname := ""
		if slot is int:
			sname = " · " + str(world.player.skill_def(slot).n)
		tag.text = "[%s%s]" % [SLOT_TAG.get(slot, "?"), sname]
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.add_theme_font_override("font", font_r)
		tag.add_theme_font_size_override("font_size", 13)
		tag.add_theme_color_override("font_color", Color(0.6, 0.75, 0.9))
		v.add_child(tag)
		var n := Label.new()
		n.text = str(x.n)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.add_theme_font_override("font", font)
		n.add_theme_font_size_override("font_size", 20)
		n.add_theme_color_override("font_color", GOLD)
		v.add_child(n)
		var d := RichTextLabel.new()
		d.bbcode_enabled = true
		d.fit_content = true
		d.scroll_active = false
		d.add_theme_font_override("normal_font", font_r)
		d.add_theme_font_size_override("normal_font_size", 14)
		d.text = "[center]%s[/center]" % Game.aug_text(x, lv, lv + 1 if up else 0)
		v.add_child(d)
		var h := Label.new()
		h.text = ("강화  Lv %d → %d" % [lv, lv + 1]) if up else ("새 증강" + ("  (최대 Lv 3)" if Game.aug_max(x) > 1 else ""))
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_theme_font_override("font", font_r)
		h.add_theme_font_size_override("font_size", 13)
		h.add_theme_color_override("font_color", GOLD if up else Color(0.6, 0.85, 0.7))
		v.add_child(h)
		for c in v.get_children():
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.pressed.connect(_pick_card.bind("aug", btn, str(x.n), _fx_pick.bind(btn, "aug", str(x.id), str(x.n))))
		row.add_child(_fx_slot(btn, AUG_TINT))
	_pick_open("aug", _aug_box, _fx_cards)
	var bar := Fit.flip(14)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_aug_box.add_child(bar)
	var free := Game.free_rr > 0   # 휘장 강화 '운명 개척': 원정마다 1번 무료
	var rr := _btn("다시 뽑기 · 무료 (%d)" % Game.free_rr if free else "다시 뽑기 (마법의 돌 1 · 보유 %d)" % world.player.stones, func():
		if _pick_wait("aug"):
			return
		if Game.free_rr > 0:
			Game.free_rr -= 1
		elif world.player.stones >= 1:
			world.player.stones -= 1
		else:
			return
		_aug_cards = Game.aug_cards(world.player.lv)
		Game.aug_hold = _aug_cards
		_fill_augs()
		world.autosave())
	rr.custom_minimum_size = Vector2(320, 44)
	rr.disabled = not free and world.player.stones < 1
	bar.add_child(rr)
	bar.add_child(_btn("나중에 (%s로 다시 열기)" % ("G 버튼으" if Game.touch else "G"), func():
		if not _pick_wait("aug"):
			close_augs()))
	_fx_switch(bar, _fill_augs)
	_fx_begin(AUG_TINT)


## ---- 잘못 눌러서 골라지지 않게 (증강 · 축복 · 강화 제단 · 룬 보상)
## ① 창이 뜨고 카드가 다 나타날 때까지(PICK_LOCK 초) 아무것도 안 눌려요: 이동하려고 누르던 클릭이 카드에 닿아도 괜찮게
## ② 카드를 누르면 선택만 돼요 (다른 카드를 누르면 바뀌어요)  ③ 아래 확인 버튼을 눌러야 받아요
const PICK_LOCK := 0.7
var _pk := {}   # 창("aug" · "boon" · "salt" · "rune") → {t 남은 잠금 시간, ok 확인 버튼, btn 고른 카드, act 받을 때 할 일}


func _pick_tick(dt: float) -> void:
	for k in _pk:
		if _pk[k].t > 0.0:
			_pk[k].t -= minf(dt, 0.1)   # 창이 뜨며 잠깐 끊겨도 잠금이 한꺼번에 풀리지 않게


func _pick_wait(kind: String) -> bool:
	return _pk.has(kind) and _pk[kind].t > 0.0


## 카드 줄 아래에 확인 버튼을 붙이고 잠금을 시작해요
func _pick_open(kind: String, box: Container, cards: Array) -> void:
	var ok := _btn("카드를 고르세요" + ("" if Game.touch else "   (%s 누르고 Enter)" % ("1" if cards.size() == 1 else "1~%d" % cards.size())), _pick_ok.bind(kind))
	ok.disabled = true
	ok.focus_mode = Control.FOCUS_NONE
	ok.custom_minimum_size = Vector2(360, 54)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = {"normal": Color(0.42, 0.31, 0.1), "hover": Color(0.55, 0.41, 0.14), "pressed": Color(0.3, 0.22, 0.08), "disabled": Color(0.06, 0.06, 0.07, 0.85)}[st]
		sb.border_color = GOLD if st != "disabled" else Color(0.4, 0.38, 0.34)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		ok.add_theme_stylebox_override(st, sb)
	box.add_child(ok)
	_pk[kind] = {"t": PICK_LOCK, "ok": ok, "btn": null, "act": Callable(), "cards": cards.duplicate()}


## 키보드로 카드 고르기: 숫자(1·2·3)나 방향키로 고르고 Enter·스페이스로 확인해요. 마우스와 똑같이 창이 뜬 직후에는 안 눌려요
func _pick_key(ev: InputEvent) -> bool:
	if not (ev is InputEventKey and ev.pressed) or _pk.is_empty() or map_open or _pause.visible or chat_open():
		return false
	var kind := ""
	for k in _pk:   # 증강 창과 축복 창이 함께 떠 있으면 위에 보이는 쪽
		if is_instance_valid(_pk[k].ok) and _pk[k].ok.is_visible_in_tree() and (kind == "" or (k == "aug") == (_aug.get_index() > _boon.get_index())):
			kind = k
	if kind == "":
		return false
	var s: Dictionary = _pk[kind]
	var cards: Array = s.cards.filter(func(c): return is_instance_valid(c))
	var key: int = ev.keycode
	var to := -1
	if key >= KEY_1 and key < KEY_1 + cards.size():
		to = key - KEY_1
	elif key >= KEY_KP_1 and key < KEY_KP_1 + cards.size():
		to = key - KEY_KP_1
	elif key in [KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN] and not cards.is_empty():
		var step := 1 if key in [KEY_RIGHT, KEY_DOWN] else -1
		var at := cards.find(s.btn)
		to = (0 if step > 0 else cards.size() - 1) if at < 0 else posmod(at + step, cards.size())
	elif not key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		return false
	if ev.echo:   # 누르고 있던 키 (이동하던 방향키)는 무시해요
		return true
	if to >= 0:
		cards[to].pressed.emit()
	elif _fx_busy:
		_fx.skip()
	else:
		_pick_ok(kind)
	return true


## 카드 누름: 선택만 (고른 카드는 금색 굵은 테두리, 나머지는 어둡게)
func _pick_card(kind: String, btn: Button, title: String, act: Callable) -> void:
	if _pick_wait(kind):
		return
	if _fx_busy:   # 고른 뒤 연출 중에 또 누르면 연출 건너뛰기
		_fx.skip()
		return
	var s: Dictionary = _pk[kind]
	if s.btn == btn:
		return
	if s.btn != null and is_instance_valid(s.btn):
		for st in ["normal", "hover"]:
			s.btn.add_theme_stylebox_override(st, s.btn.get_meta("pk_" + st))
	s.btn = btn
	s.act = act
	for st in ["normal", "hover"]:
		var sb: StyleBoxFlat = btn.get_theme_stylebox(st)
		btn.set_meta("pk_" + st, sb)
		sb = sb.duplicate()
		sb.bg_color = sb.bg_color.lightened(0.12)
		sb.border_color = GOLD
		sb.set_border_width_all(5)
		btn.add_theme_stylebox_override(st, sb)
	if kind != "salt":
		for c in _fx_now:
			if is_instance_valid(c) and (_aug_box if kind == "aug" else _boon_box).is_ancestor_of(c):
				c.modulate = Color.WHITE if c == btn else Color(0.6, 0.6, 0.6)
	s.ok.text = "확인 · %s%s" % [title, "" if Game.touch else "   (Enter)"]
	s.ok.disabled = false


func _pick_ok(kind: String) -> void:
	var s: Dictionary = _pk[kind]
	if _pick_wait(kind) or s.btn == null or not is_instance_valid(s.btn):
		return
	s.ok.disabled = true
	s.act.call()


## ---- 카드 고르기 연출 연결 (고르기 전 intro · 고를 때 hover · 고른 뒤 outro/after)
## 카드를 크기 고정 칸에 넣어요: 상자(HBox)가 카드 위치를 다시 잡지 않아서 연출이 카드를 마음대로 움직일 수 있어요
func _fx_slot(btn: Button, tint: Color) -> Control:
	var h := Control.new()
	Fit.on(btn, func(_t: bool): h.custom_minimum_size = btn.custom_minimum_size)   # 카드가 뜬 채로 휴대폰을 돌려도 맞게
	h.size_flags_horizontal = Control.SIZE_SHRINK_CENTER   # 아래로 쌓을 때도 가운데에
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.size = btn.custom_minimum_size
	h.add_child(btn)
	btn.mouse_entered.connect(func(): if _fx: _fx.hover(btn, true, tint))
	btn.mouse_exited.connect(func(): if _fx: _fx.hover(btn, false, tint))
	_fx_cards.append(btn)
	return h


func _fx_begin(tint: Color) -> void:
	var cards := _fx_cards.filter(func(c): return is_instance_valid(c) and c.is_inside_tree())
	_fx_cards = []
	_fx_busy = false
	if _fx == null or _fx.get_meta("style", -1) != PickFx.cur:
		if _fx:
			_fx.queue_free()
		_fx = PickFx.make()
		_fx.set_meta("style", PickFx.cur)
		add_child(_fx)
	_fx_now = cards
	_fx.intro(cards, tint)


var _fx_now: Array = []


## 비교용: 연출 파일이 2개 이상이면 창 아래에 "연출: ○○" 버튼 (누르면 다음 연출로 다시 보여 줘요)
func _fx_switch(box: Container, refill: Callable) -> void:
	if PickFx.available().size() < 2:
		return
	var b := _btn(PickFx.label(), func():
		PickFx.next()
		refill.call())
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(b)


func _fx_pick(btn: Button, kind: String, id: String, title: String) -> void:
	if _fx_busy:
		_fx.skip()
		return
	_fx_busy = true
	var tint := AUG_TINT if kind == "aug" else BOON_TINT
	# 고르지 않은 카드는 같은 창의 것만 (멀티: 증강 창과 축복 창이 함께 열려 있을 수 있어요)
	var box: Node = _aug_box if kind == "aug" else _boon_box
	var others := _fx_now.filter(func(c): return c != btn and is_instance_valid(c) and box.is_ancestor_of(c))
	var target: Vector2 = world.player.get_global_transform_with_canvas().origin if world and world.player else get_viewport().get_visible_rect().get_center()
	_fx.outro(btn, others, tint, target, func():
		_fx_busy = false
		if kind == "aug":
			pick_aug(id)
		else:
			pick_boon(id)
		# 다른 창이 아직 열려 있으면 그 카드 연출이 끊겼을 수 있어서 다시 보여 줘요
		if kind == "aug" and boons_open() and not _boon_cur.is_empty():
			_fill_boons(_boon_cur)
		elif kind == "boon" and _aug.visible:
			_fill_augs()
		if _fx and world and world.player:
			_fx.after(world.player, tint, title))


## 연출 도중 빈 곳을 누르면 건너뛰기
func _fx_skip_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and _fx and _fx_busy:
		_fx.skip()


func pick_aug(id: String) -> void:
	if not _aug.visible:
		return
	var up := Game.al(id) > 0
	Game.aug_take(id)
	world.player.calc()
	var x := Game.aug_def(id)
	log_msg("증강 %s: %s%s" % ["강화" if up else "획득", x.n, " (Lv %d)" % Game.al(id) if Game.aug_max(x) > 1 else ""], Color(0.55, 0.85, 1))
	Game.aug_hold = []   # 골랐으니 다음 카드는 새로 뽑아요
	if Game.aug_pick > 0:
		_aug_cards = Game.aug_cards(world.player.lv)
		Game.aug_hold = _aug_cards
		if not _aug_cards.is_empty():
			_fill_augs()
			world.autosave()
			return
		Game.aug_pick = 0
	_aug.visible = false
	Net.pause(get_tree(), false)
	world.autosave()


# ------------------------------------------------------------------ 스킬 강화 제단 창 (웹판 offerSkAlt)
## 카드 하나(받기) + 마법의 돌 1개로 다시 뽑기. 축복 창 자리를 빌려 써요 (_rune_mode 와 같은 방식)
func show_salt(title: String, desc: String, stones: int, ok: Callable, reroll: Callable) -> void:
	_rune_mode = true
	_rune_cb = Callable()
	for ch in _boon_box.get_children():
		ch.queue_free()
	var t := Label.new()
	t.text = "스킬 강화 제단"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_override("font", font)
	t.add_theme_font_size_override("font_size", 32)
	t.add_theme_color_override("font_color", Color(0.56, 0.89, 1))
	_boon_box.add_child(t)
	var sub := Label.new()
	sub.text = "막마다 한 번, 무작위 강화 효과 하나를 얻습니다 (나에게만 적용).\n카드를 누르고 확인을 누르세요. 마음에 들지 않으면 마법의 돌로 다시 뽑을 수 있습니다."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", font_r)
	sub.add_theme_color_override("font_color", Color(0.85, 0.8, 0.75))
	Fit.wrap_tall(sub, 420)
	_boon_box.add_child(sub)
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(300, 130)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.focus_mode = Control.FOCUS_NONE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.11, 0.17, 0.97)
	sb.border_color = Color(0.45, 0.75, 1)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	btn.add_theme_stylebox_override("normal", sb)
	var sh := sb.duplicate()
	sh.bg_color = Color(0.1, 0.16, 0.25, 0.98)
	sh.border_color = GOLD
	btn.add_theme_stylebox_override("hover", sh)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 10)
	btn.add_child(v)
	for x in [[title, font_r, 14, Color(0.6, 0.8, 0.95)], [desc, font, 20, GOLD], ["눌러서 선택", font_r, 13, Color(0.7, 0.68, 0.62)]]:
		var l := Label.new()
		l.text = x[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_override("font", x[1])
		l.add_theme_font_size_override("font_size", x[2])
		l.add_theme_color_override("font_color", x[3])
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	btn.pressed.connect(_pick_card.bind("salt", btn, desc, func():
		_close_salt()
		ok.call()))
	_boon_box.add_child(btn)
	_pick_open("salt", _boon_box, [btn])
	var rr := _btn("다시 뽑기 · 마법의 돌 1 (보유 %d)" % stones, func():
		if _pick_wait("salt"):
			return
		_close_salt()
		reroll.call())
	rr.custom_minimum_size = Vector2(320, 44)
	rr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rr.disabled = stones < 1
	_boon_box.add_child(rr)
	_boon.visible = true
	Net.pause(get_tree(), true)


func _close_salt() -> void:
	_boon.visible = false
	_rune_mode = false
	Net.pause(get_tree(), false)


func salt_open() -> bool:
	return _boon.visible and _rune_mode and _rune_cb.is_null()
