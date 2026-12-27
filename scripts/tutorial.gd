extends Node
## 튜토리얼 (검투사 · 1분): 한 줄 길을 따라가며 해 보면서 배워요
## 스킬 증강 고르기 → 이동 → 거미 3마리(Q) → 축복의 제단(G) → 보물상자(G) → 필드 상점 → 거미 떼(E·R) → (다 잡으면 자동으로) 보스 앞 모닥불 → 보스(체력 1/10)
## 쓰러지지 않고(player.gd), 저장하지 않고(meta.gd), 끝나면 Game.tut_next 로 (캐릭터 선택 / 슬롯)
## 조작은 쓰는 대로 알아채요: 방향키를 누르면 방향키 조작, 땅을 클릭하면 마우스 조작으로 바꾸고 알려 줘요

const Fit := preload("res://scripts/phone_fit.gd")   # 휴대폰 화면 맞춤 (창 키우기 · 세로 화면)

var world: Node2D
var persist := true        # 끝날 때 바뀐 조작을 설정에 저장 (시험에서는 끄기)
var step := 0
var done := false
var t := 0.0               # 지금 단계에 들어온 뒤 흐른 시간
var total := 0.0
var _ctrl0 := ""
var _mobs1: Array = []
var _mobs2: Array = []
var _r1 := Vector2.ZERO
var _r2 := Vector2.ZERO
var _altar: Dictionary = {}
var _chest: Dictionary = {}
var _shop_seen := false
var _notice := ["", "", 0.0]   # 큰 알림 [제목, 설명, 남은 시간]

var _ui: CanvasLayer
var _box: PanelContainer
var _title: Label
var _text: Label
var _draw: Control
var _mark: Node2D
var _font: Font
var _font_r: Font

const N := 9
const GOLD := Color(1, 0.84, 0.42)


func _ready() -> void:
	_font = load("res://fonts/Pretendard-Bold.otf")
	_font_r = load("res://fonts/Pretendard-Regular.otf")
	_ctrl0 = Game.ctrl
	var f: Field = world.field
	var d: Dungeon = world.dungeon
	_r1 = d.fpos(Vector2(f.rooms[1].cx, f.rooms[1].cy))
	_r2 = d.fpos(Vector2(f.rooms[3].cx, f.rooms[3].cy))   # 거미 떼 방 (상점 방 다음)
	for e in world.enemies():
		if e.boss != "":
			continue
		if e.position.distance_to(_r1) < 900:
			_mobs1.append(e)
		elif e.position.distance_to(_r2) < 900:
			_mobs2.append(e)
	for a in world.interacts:
		if a.kind == "altar":
			_altar = a
		elif a.kind == "chest":
			_chest = a
	var b = world.boss_ref
	if b:   # 보스: 체력 1/10, 공격도 절반
		b.mhp *= 0.1
		b.hp = b.mhp
		b.dmg *= 0.5
	_build_ui()
	_mark = Node2D.new()
	_mark.z_index = 30
	_mark.draw.connect(_draw_mark)
	world.add_child(_mark)
	Game.aug_pick = 1   # 진짜 원정처럼 시작하자마자 스킬 증강부터
	_ui.visible = false


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 6
	add_child(_ui)
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.06, 0.05, 0.86)
	sb.border_color = Color(GOLD, 0.7)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	box.add_theme_stylebox_override("panel", sb)
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.position.y = 12
	_box = box
	box.custom_minimum_size = Vector2(560, 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(v)
	_title = _lab(22, GOLD, _font)
	v.add_child(_title)
	_text = _lab(16, Color(0.93, 0.9, 0.84), _font_r)
	v.add_child(_text)
	var skip := Button.new()
	skip.text = "  튜토리얼 건너뛰기  "
	skip.add_theme_font_override("font", _font)
	skip.add_theme_font_size_override("font_size", 14)
	skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip.position = Vector2(-212, 216)   # 미니맵 아래
	skip.focus_mode = Control.FOCUS_NONE
	skip.pressed.connect(finish.bind(true))
	_ui.add_child(skip)
	_draw = Control.new()
	_draw.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.draw.connect(_draw_notice)
	_ui.add_child(_draw)


func _lab(sz: int, c: Color, f: Font) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## 조작별 안내 글
func _hint() -> Array:
	var tc := Game.touch
	var keys := Game.ctrl == "keys"
	match step - 1:
		-1: return ["스킬 증강", "스킬을 강하게 바꾸는 카드입니다 · 하나를 누르고 확인 (레벨이 오르면 또 나옵니다)"]
		0: return ["앞으로 이동하세요", "왼쪽 조이스틱으로 움직이세요" if tc else ("방향키로 이동하세요 · 땅을 클릭해도 됩니다" if keys else "땅을 클릭해 이동하세요 · 방향키도 됩니다")]
		1: return ["거미 3마리를 처치하세요", "공격 버튼 · Q 버튼 (회전 베기)" if tc else ("Q 회전 베기 · 스킬은 가까운 적을 자동으로 노립니다" if keys else "적을 클릭하면 공격 · Q 회전 베기")]
		2: return ["축복의 제단", "가까이 가서 G 버튼 → 축복 하나 고르고 확인" if tc else "가까이 가서 G → 축복 하나 고르고 확인"]
		5: return ["거미 떼!", "E 돌진 · R 대지 분쇄 버튼으로 한꺼번에" if tc else ("E 돌진 · R 대지 분쇄 (가까운 적 쪽으로)" if keys else "E 돌진은 커서 쪽으로 · R 대지 분쇄로 한꺼번에")]
		3: return ["보물상자", "가까이 가서 G 버튼으로 열기 · 골드·물약·마법의 돌이 나옵니다 (가끔 미믹!)" if tc else "가까이 가서 G로 열기 · 골드·물약·마법의 돌이 나옵니다 (가끔 미믹!)"]
		4: return ["필드 상점 (수상한 상인)", ("가까이 가서 상점 이용하기" if tc else "가까이 가서 G") + (" 버튼으로" if tc else "로") + " 열어 보세요 · 다 보면 Esc로 닫기"]
		6: return ["보스 앞 모닥불", "G로 쉬면 체력·마나·재사용 대기시간 회복 · 한 번 찾으면 B를 누르고 4초 뒤 이동"]
		7:
			var sp: Array = world.player.SPELLS   # 내가 고른 스펠 그대로 (처음엔 회복·점멸)
			if not Player.SPELLS_ON:
				return ["보스 실케라", "바닥에 표시된 공격을 피하세요! · 1 체력 물약 · 2 마나 물약"]
			return ["보스 실케라", "바닥에 표시된 공격을 피하세요! · D %s · F %s" % [sp[0].n, sp[1].n]]
	return ["준비 끝!", ""]


func _target() -> Vector2:
	match step - 1:
		-1: return Vector2.INF
		0: return _r1
		1:
			for e in _mobs1:
				if is_instance_valid(e) and not e.dead:
					return e.position
			return _r1
		2: return _altar.get("pos", _r1)
		3: return _chest.get("pos", Vector2.INF)
		5:
			for e in _mobs2:
				if is_instance_valid(e) and not e.dead:
					return e.position
			return _r2
		4: return world.town_npc
		6: return world.camp_fire
		7:
			var b = world.boss_ref
			return b.position if b and is_instance_valid(b) else Vector2.INF
	return Vector2.INF


func _alive(arr: Array) -> bool:
	for e in arr:
		if is_instance_valid(e) and not e.dead:
			return true
	return false


func _process(dt: float) -> void:
	if done:
		return
	t += dt
	total += dt
	if step > 0:
		Game.aug_pick = 0   # 첫 증강 다음부터는 증강 창을 띄우지 않아요 (1분 안에 끝나게)
	_notice[2] = maxf(0.0, _notice[2] - dt)
	_box_y()
	var p: Player = world.player
	var hud = world.hud
	var next := false
	match step - 1:
		-1: next = Game.aug_pick <= 0 and not hud.augs_open()
		0: next = p.position.distance_to(_r1) < 520
		1: next = not _alive(_mobs1)
		2: next = (_altar.is_empty() or _altar.used) and not hud.boons_open()
		3: next = _chest.is_empty() or (_chest.used and world.chest_fx == null)
		5: next = not _alive(_mobs2)
		4:
			if hud.shop.visible:
				_shop_seen = true
			var np: Vector2 = world.town_npc
			next = not hud.shop.visible and (np == Vector2.INF or _shop_seen or world.shop_uses > 0)
		6:
			var cf: Vector2 = world.camp_fire
			next = t > 3.0 and (cf == Vector2.INF or p.position.distance_to(cf) < 260 or p.position.x > cf.x + 200)
	if next:
		step += 1
		t = 0.0
		FX.ring(world.fx_layer, p.position, 70, GOLD, 0.5)
	var h := _hint()
	_title.text = "튜토리얼 %d / %d · %s" % [mini(step + 1, N), N, h[0]]
	_text.text = h[1]
	_ui.visible = not (hud.shop.visible or hud.augs_open() or hud.boons_open())   # 창이 열리면 그 창이 설명해요
	_mark.queue_redraw()
	_draw.queue_redraw()


## 조작 알아채기: 방향키 → 방향키 조작 / 땅 클릭 → 마우스 조작
## 보스 체력바(위쪽 가운데, 아래 끝 36)가 보이면 설명창을 그 아래로 내려요
func _box_y() -> void:
	if _box == null:
		return
	var down := false
	for c in [world.mid_ref, world.boss_ref]:
		if c != null and is_instance_valid(c) and not c.dead and c.aggro:
			down = true
	_box.position.y = 46.0 if down else 12.0
	if Fit.tall:   # 세로 화면: 미니맵 아래
		_box.position.y = 290.0 if down else 262.0


func _unhandled_input(ev: InputEvent) -> void:
	if done or Game.touch:
		return
	if ev is InputEventKey and ev.pressed and not ev.echo and Game.ctrl != "keys":
		for a in ["move_left", "move_right", "move_up", "move_down"]:
			if ev.is_action_pressed(a):
				Game.ctrl = "keys"
				notice("방향키 조작으로 바뀌었습니다", "스킬은 가까운 적을 자동으로 노립니다 · 점멸은 걸어가는 쪽으로")
				return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and Game.ctrl != "mouse":
		if world.hud.mouse_on_ui():
			return
		Game.ctrl = "mouse"
		notice("마우스 조작으로 바뀌었습니다", "스킬·점멸은 커서 쪽으로 나갑니다")


func notice(a: String, b: String) -> void:
	_notice = [a, b, 2.6]


func _draw_notice() -> void:
	if _notice[2] <= 0:
		return
	var s := _draw.size
	var al := clampf(_notice[2] / 0.5, 0, 1)
	var c := Vector2(s.x / 2, s.y * 0.3)
	_draw.draw_rect(Rect2(c - Vector2(300, 40), Vector2(600, 86)), Color(0.05, 0.08, 0.12, 0.85 * al))
	_draw.draw_rect(Rect2(c - Vector2(300, 40), Vector2(600, 86)), Color(0.55, 0.85, 1, 0.8 * al), false, 2)
	_draw.draw_string(_font, c + Vector2(-300, -6), str(_notice[0]), HORIZONTAL_ALIGNMENT_CENTER, 600, 26, Color(0.7, 0.92, 1, al))
	_draw.draw_string(_font_r, c + Vector2(-300, 28), str(_notice[1]), HORIZONTAL_ALIGNMENT_CENTER, 600, 16, Color(0.9, 0.9, 0.9, al))


## 목표 표시: 목표 위에서 통통 튀는 화살표 + 멀면 플레이어 둘레에 방향 화살표
func _draw_mark() -> void:
	if done:
		return
	var tp := _target()
	if tp == Vector2.INF:
		return
	var bob := sin(total * 5.0) * 8.0
	var top := tp + Vector2(0, -110 + bob)
	_mark.draw_colored_polygon(PackedVector2Array([top + Vector2(-16, -22), top + Vector2(16, -22), top]), Color(GOLD, 0.95))
	_mark.draw_polyline(PackedVector2Array([top + Vector2(-16, -22), top + Vector2(16, -22), top, top + Vector2(-16, -22)]), Color(0.2, 0.12, 0.02), 2)
	var pp: Vector2 = world.player.position
	if pp.distance_to(tp) > 380:
		var dir := (tp - pp).normalized()
		var c := pp + Vector2(0, -30) + dir * 90.0
		var sd := dir.orthogonal()
		_mark.draw_colored_polygon(PackedVector2Array([c + dir * 18, c - dir * 8 + sd * 13, c - dir * 8 - sd * 13]), Color(GOLD, 0.85))


## 끝 (보스 처치 또는 건너뛰기) → 잠깐 "준비 끝!" → 캐릭터 선택 / 슬롯
func finish(skipped: bool) -> void:
	if done:
		return
	done = true
	step = N
	_mark.queue_redraw()
	if persist and Game.ctrl != _ctrl0:
		Game.set_ctrl(Game.ctrl)
	if skipped:
		_leave()
		return
	_title.text = "준비 끝!"
	_text.text = ""
	world.hud.banner("준비 끝!", "")
	get_tree().create_timer(2.4).timeout.connect(_leave)


func _leave() -> void:
	Game.tut = false
	Game.in_town = true
	get_tree().paused = false
	if Game.tut_next == "title" and Meta.slot >= 0:
		get_tree().change_scene_to_file("res://scenes/title.tscn")
	else:
		Meta.menu_to = "main"
		get_tree().change_scene_to_file("res://scenes/menu.tscn")
