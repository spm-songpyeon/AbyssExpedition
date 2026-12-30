extends Control
## 원정 준비: 1 영웅 고르기(hero_detail.gd · 얼굴 클로즈업과 전투 장면) → 2 에피소드·난이도 고르기(pick_ep.gd · 현상수배 게시판) → 원정 출발
## 여기는 두 화면을 이어 주는 틀: 위쪽 줄(뒤로 · 단계 · 룬 · 휘장 강화), 고른 것 기억하기, 화면이 바뀌는 움직임

const Fit := preload("res://scripts/phone_fit.gd")   # 휴대폰 화면 맞춤 (세로 화면)
const UI := preload("res://scripts/pick_ui.gd")
const PickEp := preload("res://scripts/pick_ep.gd")
const ORDER := ["glad", "pal", "barb", "trk", "sni", "gun", "ele", "nec", "pri", "bard"]
const GOLD := Color(0.95, 0.76, 0.31)

var font: Font
var _hero := "glad"
var _build := ""
var _ep := 0
var _diff := 1
var _step := 0
var _s1: HeroDetail
var _s2: Control
var _bar: Control            # 위쪽 줄
var _back: Button
var _team: Label
var _steps: HBoxContainer
var _right: HBoxContainer
var _upg_btn: Button
var _rune_btn: Button
var _spell_btn: Button
var _win: Control            # 열려 있는 창 (룬 · 휘장 · 스펠)
var _busy := 0.0             # 화면이 바뀌는 동안은 눌러도 넘어가지 않게 (연달아 눌러 바로 출발하는 일 막기)
var _gone := false
var _fx: CanvasLayer         # 새 에피소드가 열리는 장면


func _ready() -> void:
	font = load("res://fonts/Pretendard-Bold.otf")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(preload("res://scripts/menu_scene.gd").new(0.62, false))   # 뒤에는 메인화면과 같은 돌바닥을 어둡게
	_remember()
	_s1 = HeroDetail.new()
	_s1.font = font
	_s1.hero = _hero
	_s1.build = _build
	_s1.on_pick = func(h: String, b: String):
		_hero = h
		_build = b
		_rune_text()
	_s1.on_next = go_step.bind(1)
	add_child(_s1)
	_s2 = PickEp.new()
	_s2.font = font
	_s2.on_pick = func(e: int, d: int):
		_ep = e
		_diff = d
	_s2.on_go = _start
	_s2.visible = false
	add_child(_s2)
	_setup()
	_make_bar()
	resized.connect(_lay)
	Fit.on(self, func(_t: bool): _lay.call_deferred())
	_refresh()
	_lay()
	_first()
	UI.slide(_bar, Vector2(0, -40), 0.05)
	if Meta.open_upg:
		Meta.open_upg = false
		open_upg()
	elif Meta.slot >= 0 and int(Meta.data.get("awn", 0)) > 0:
		get_tree().create_timer(0.9).timeout.connect(_awk_gift)


## 각성 규칙이 생기기 전에 에피소드 3 어려움을 완수한 사람: 각성 룬이 모두 열렸다고 한 번 알려요 (meta.gd awk_fix)
func _awk_gift() -> void:
	var n := int(Meta.data.get("awn", 0))
	if n <= 0 or _gone or is_instance_valid(_fx):
		return
	Meta.data.awn = 0
	Meta.save()
	_fx = load("res://scripts/cheer.gd").new()
	add_child(_fx)
	_fx.awake(Meta.awk_list(_hero, _build)[0], n, func(): pass)


## 첫 화면: 영웅 고르기부터 (abyss_pick.gd 는 에피소드 고르기부터)
func _first() -> void:
	_busy = 0.45
	_s1.enter()


## 멀티(room_pick.gd)가 동료 칸을 끼워 넣는 자리
func _setup() -> void:
	pass


## 마지막에 한 영웅·빌드와, 지금 열린 가장 높은 에피소드를 미리 골라 둬요
func _remember() -> void:
	var l := str(Meta.data.get("last", "")).split("/")
	if l.size() == 2 and l[0] in ORDER:
		_hero = l[0]
		_build = l[1]
	for i in DB.episodes.size():
		if Meta.ep_open(i):
			_ep = i
	if Meta.data.get("epClr", {}).is_empty():   # 아직 한 번도 못 깬 사람: 쉬움을 미리 골라 둬요 (보통·어려움은 직접 고르면 돼요)
		_diff = 0


func _make_bar() -> void:
	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)
	_back = UI.word("", 17, Color(0.84, 0.79, 0.7), font, _go_back)
	_bar.add_child(_back)
	_team = UI.lab("%s · 슬롯 %d" % [Meta.team_name(), Meta.slot + 1] if Meta.slot >= 0 else "", 14, UI.DIM, font, 4)
	_bar.add_child(_team)
	_steps = HBoxContainer.new()
	_steps.add_theme_constant_override("separation", 12)
	_bar.add_child(_steps)
	for i in 2:
		if i == 1:
			var ln := ColorRect.new()
			ln.color = UI.EDGE
			ln.custom_minimum_size = Vector2(44, 2)
			ln.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_steps.add_child(ln)
		_steps.add_child(UI.word(["1  영웅", "2  에피소드 · 난이도"][i], 17, UI.DIM, font, go_step.bind(i)))
	_right = HBoxContainer.new()
	_right.add_theme_constant_override("separation", 8)
	_bar.add_child(_right)
	_spell_btn = _chip("", Color(0.56, 0.89, 1), open_spells)
	_spell_btn.visible = Player.SPELLS_ON   # 스펠을 뺐어요
	_rune_btn = _chip("res://art/runes/shard.png", Color(0.85, 0.75, 1), open_runes)
	_upg_btn = _chip("res://art/icons/glyph/badge.png", GOLD, open_upg)


func _chip(icon: String, c: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 48 if Game.touch else 36)
	if icon != "":
		b.icon = DB.tex(icon)
	b.add_theme_constant_override("icon_max_width", 22)
	b.add_theme_constant_override("h_separation", 7)
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", UI.fs(15))
	b.add_theme_color_override("font_color", c)
	b.add_theme_color_override("font_hover_color", c.lightened(0.4))
	for st in [["normal", 0.09, UI.EDGE], ["hover", 0.15, Color(c, 0.8)], ["pressed", 0.06, c]]:
		var s := UI.box(Color(st[1], st[1] * 0.85, st[1] * 0.75, 0.92), st[2], 1, 6)
		s.content_margin_left = 12
		s.content_margin_right = 12
		b.add_theme_stylebox_override(st[0], s)
	b.pressed.connect(cb)
	_right.add_child(b)
	return b


func _lay() -> void:
	if _right == null:
		return
	var w := size.x
	var top := 112.0 if Fit.tall else 62.0
	_bar.size = Vector2(w, top)
	_bar.set_meta("at", Vector2.ZERO)
	var rs := _right.get_combined_minimum_size()
	_right.size = rs
	_right.position = Vector2(w - 24 - rs.x, 10 if Fit.tall else (top - rs.y) / 2.0)
	_back.size = _back.get_combined_minimum_size()
	_back.position = Vector2(24, _right.position.y + (rs.y - _back.size.y) / 2.0)
	var ss := _steps.get_combined_minimum_size()
	_steps.size = ss
	_steps.position = Vector2((w - ss.x) / 2.0, 62 if Fit.tall else (top - ss.y) / 2.0)
	_team.size = _team.get_combined_minimum_size()
	_team.position = Vector2(_back.position.x + _back.size.x + 16, _back.position.y + (_back.size.y - _team.size.y) / 2.0 + 1)
	_team.visible = _team.position.x + _team.size.x < (_right if Fit.tall else _steps).position.x - 12
	for p in [_s1, _s2]:
		p.top = top
		p.size = size
		p.position = Vector2.ZERO
		p.lay()


func _refresh() -> void:
	_back.text = ("‹ 테스트 서버 끄기" if Practice.on() else "‹ 메인 화면") if _step == 0 else "‹ 영웅 다시 고르기"
	for i in 2:
		var b: Button = _steps.get_child(i * 2)
		b.add_theme_color_override("font_color", GOLD if i == _step else UI.DIM)
	_upg_btn.text = "휘장 강화 · %d" % Meta.badges()
	_rune_btn.visible = Meta.slot >= 0
	_rune_text()
	if Player.SPELLS_ON:   # 스펠 버튼: 지금 고른 D·F 이름과 아이콘
		var sp := Player.spell_list()
		_spell_btn.text = "스펠 · %s / %s" % [sp[0].n, sp[1].n]
		_spell_btn.icon = DB.tex("res://art/icons/spell/%s.png" % sp[0].id)
	_lay.call_deferred()


## 룬 단추: 지금 고른 영웅·빌드의 페이지에 낀 핵심 룬을 보여 줘요 (영웅을 바꾸면 저절로 바뀌어요)
func _rune_text() -> void:
	if _rune_btn == null:   # 아직 만드는 중 (영웅 화면이 먼저 불러요)
		return
	var pg := Meta.rune_page(_hero, _build)
	var l := [str(pg.get("c", "")), str(pg.get("o", ""))].filter(func(x): return x != "" and Meta.rune_lv(x) > 0)   # 핵심 · 각성
	var ok := not l.is_empty()
	var c: String = l[0] if ok else ""
	_rune_btn.text = "룬 · %s%s" % [str(Meta.rune_def(c).n) if ok else "핵심 빈 칸", " 외 1" if l.size() > 1 else ""]
	_rune_btn.icon = DB.tex("res://art/runes/%s.png" % (c if ok else "shard"))
	_lay.call_deferred()


## 화면 넘기기: 앞 화면이 빠지고 나서 다음 화면이 들어와요
func go_step(i: int) -> void:
	if i == _step or _busy > 0.0 or _gone:
		return
	_step = i
	_busy = 0.75 if i == 1 else 0.5
	_refresh()
	if i == 1:
		_s1.leave()
		var e := int(Meta.data.get("epNew", 0))   # 지난 원정에서 새로 연 에피소드: 전단이 잠긴 채로 있다가 봉인이 깨져요 (한 번만)
		_s2.hold = e if e > 0 and e < DB.episodes.size() and Meta.ep_open(e) else -1
		if _s2.hold > 0:
			_ep = e
			get_tree().create_timer(1.15).timeout.connect(_new_ep)
		_s2.open(_hero, _build, _ep, _diff)
	else:
		_s2.leave()
		_s1.enter(0.16)


## 게시판이 자리를 잡으면: 봉인이 깨지고 새 에피소드가 드러나요 → 끝나면 전단이 환해지며 다시 붙어요
func _new_ep() -> void:
	if _step != 1 or _gone or _s2.hold < 0 or is_instance_valid(_fx):
		return
	Meta.data["epNew"] = 0
	Meta.save()
	_fx = load("res://scripts/cheer.gd").new()
	add_child(_fx)
	_fx.episode(_s2.hold, _s2.unseal)


func _go_back() -> void:
	if _gone:
		return
	if _step == 1:
		go_step(0)
		return
	if Practice.on():
		get_tree().quit()
		return
	_gone = true
	Meta.menu_to = "main"
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


func _process(dt: float) -> void:
	_busy = maxf(0.0, _busy - dt)


## 키보드: 방향키 = 고르기, Enter = 다음·출발, Esc = 뒤로
func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.is_pressed() or _gone or is_instance_valid(_win) or is_instance_valid(_fx):
		return
	var s: Control = _s1 if _step == 0 else _s2
	var d := 0
	if _step == 0 and _s1.key(ev):   # 1·2 = 빌드, Q W E R = 스킬 보기
		pass
	elif ev.is_action_pressed("ui_cancel"):
		if _step == 1 or not _s1.back():
			_go_back()
	elif ev.is_action_pressed("ui_accept") and not ev.is_echo():
		if _step == 0:
			go_step(1)
		elif _busy <= 0.0:
			_s2.go()
	elif _step == 0 and (ev.is_action_pressed("ui_down") or ev.is_action_pressed("ui_up")):   # 얼굴이 두 줄이라 위아래 = 다른 줄
		_s1.move(0, 1)
	elif ev.is_action_pressed("ui_right") or ev.is_action_pressed("ui_down"):
		d = 1
	elif ev.is_action_pressed("ui_left") or ev.is_action_pressed("ui_up"):
		d = -1
	else:
		return
	if d != 0:
		s.move(d)
	if is_inside_tree():
		get_viewport().set_input_as_handled()


func open_spells() -> void:
	_open(SpellWin.new(font, load("res://fonts/Pretendard-Regular.otf")))


func open_runes() -> void:
	_open(RuneWin.new(font, load("res://fonts/Pretendard-Regular.otf"), _hero, _build))


func open_upg() -> void:
	_open(UpgWin.new(font, load("res://fonts/Pretendard-Regular.otf")))


func _open(w: Control) -> void:
	w.on_close = _refresh
	_win = w
	add_child(w)


## 원정 출발: 도장이 찍힌 뒤 어두워지며 넘어가요
func _start() -> void:
	if _gone or _busy > 0.0 or not Meta.ep_open(_ep):
		return
	_gone = true
	_s2.stamp()
	var f := ColorRect.new()
	f.color = Color(0, 0, 0, 0)
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(f)
	var t := create_tween()
	t.tween_interval(0.42)
	t.tween_property(f, "color:a", 1.0, 0.3)
	t.tween_callback(func():
		_depart()
		get_tree().change_scene_to_file("res://scenes/world.tscn"))


func _depart() -> void:
	Game.new_run(_hero, _diff, _ep, _build)
