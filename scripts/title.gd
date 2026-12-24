extends Control
## 타이틀: 영웅·에피소드·난이도를 고르고 원정 시작

const Fit := preload("res://scripts/phone_fit.gd")   # 휴대폰 화면 맞춤 (창 키우기 · 세로 화면)
var font: Font
var _hero := "glad"
var _ep := 0
var _diff := 1
var _hero_btns: Dictionary = {}
var _ep_btns: Array = []
var _diff_btns: Array = []
var _info: Label
var _upg_btn: Button
var _rune_btn: Button
var _spell_btn: Button

const ORDER := ["glad", "pal", "barb", "trk", "sni", "gun", "ele", "nec", "pri", "bard"]
const GOLD := Color(0.95, 0.76, 0.31)


func _ready() -> void:
	font = load("res://fonts/Pretendard-Bold.otf")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = DB.tex("res://art/lobby_bg.jpg")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(900, 0)
	box.position = Vector2(-450, -300)
	box.add_theme_constant_override("separation", 14)
	var hold := Control.new()
	hold.set_anchors_preset(Control.PRESET_FULL_RECT)
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hold)
	hold.add_child(box)
	if Game.touch:   # 휴대폰: 위쪽 단추 줄만 남기고 꽉 차게
		Fit.center(box, Vector2(900, 0), Vector2(560, 0))
		Fit.on(hold, func(t: bool): hold.offset_top = 150.0 if t else 72.0)
		Fit.win(hold, box)

	var t := _label("심연의 원정대", 54, GOLD)
	box.add_child(t)
	t.visible = not Game.touch   # 휴대폰: 제목 자리까지 고르는 칸을 크게
	box.add_child(_label("Godot 버전 · 시험판 %s" % ProjectSettings.get_setting("application/config/version", ""), 15, Color(0.8, 0.75, 0.65)))

	box.get_child(-1).visible = not Game.touch
	box.add_child(_label("영웅", 18, Color.WHITE))
	var grid := GridContainer.new()
	Fit.cols(grid, 5, 3)
	if Game.touch:
		grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	for h in ORDER:
		var b := Button.new()
		var hd: Dictionary = DB.heroes[h]
		b.text = "%s\n%s" % [hd.name, hd.who]   # 직업 이름 아래에 영웅 이름
		b.custom_minimum_size = Vector2(170, 58)
		b.toggle_mode = true
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", 16)
		var port := DB.tex("res://art/portraits/%s.png" % h)
		if port:
			var at := AtlasTexture.new()
			at.atlas = port
			at.region = Rect2(60, 0, 190, 190)
			b.icon = at
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_pick_hero.bind(h))
		grid.add_child(b)
		_hero_btns[h] = b
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Fit.msize(_info, Vector2(900, 48), Vector2(560, 48))
	_info.add_theme_color_override("font_color", Color(0.85, 0.82, 0.75))
	box.add_child(_info)

	box.add_child(_label("에피소드", 18, Color.WHITE))
	var er := Fit.row(8)
	if er is FlowContainer:
		er.alignment = FlowContainer.ALIGNMENT_CENTER
	box.add_child(er)
	for i in DB.episodes.size():
		var b := _toggle(str(DB.episodes[i].n), _pick_ep.bind(i))
		er.add_child(b)
		_ep_btns.append(b)

	box.add_child(_label("난이도", 18, Color.WHITE))
	var dr := Fit.row(8)
	if dr is FlowContainer:
		dr.alignment = FlowContainer.ALIGNMENT_CENTER
	box.add_child(dr)
	for i in DB.diff.size():
		var b := _toggle(str(DB.diff[i].n), _pick_diff.bind(i))
		dr.add_child(b)
		_diff_btns.append(b)

	var go := Button.new()
	go.text = "원정 시작"
	go.custom_minimum_size = Vector2(260, 56)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	go.add_theme_font_override("font", font)
	go.add_theme_font_size_override("font_size", 22)
	go.pressed.connect(_start)
	box.add_child(go)
	var back := Button.new()
	back.text = "  ← 메인 화면  " if not Practice.on() else "  테스트 서버 끄기  "
	back.position = Vector2(20, 20)
	back.custom_minimum_size = Vector2(0, Game.th(0))
	back.add_theme_font_override("font", font)
	back.add_theme_font_size_override("font_size", 16)
	back.pressed.connect(func():
		if Practice.on():
			get_tree().quit()
			return
		Meta.menu_to = "main"
		get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	add_child(back)
	# 휘장 강화 (오른쪽 위)
	_upg_btn = Button.new()
	_upg_btn.position = Vector2(1036, 120)   # 오른쪽 위 세로 줄: 스펠 · 룬 · 휘장 강화
	_upg_btn.custom_minimum_size = Vector2(224, 46)
	_upg_btn.icon = DB.tex("res://art/icons/glyph/badge.png")
	_upg_btn.expand_icon = true
	_upg_btn.add_theme_font_override("font", font)
	_upg_btn.add_theme_font_size_override("font_size", 16)
	_upg_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_upg_btn.add_theme_color_override("font_color", GOLD)
	_upg_btn.pressed.connect(open_upg)
	add_child(_upg_btn)
	# 룬 (휘장 강화 왼쪽)
	_rune_btn = Button.new()
	_rune_btn.position = Vector2(1036, 68)
	_rune_btn.custom_minimum_size = Vector2(224, 46)
	_rune_btn.icon = DB.tex("res://art/runes/shard.png")
	_rune_btn.expand_icon = true
	_rune_btn.add_theme_font_override("font", font)
	_rune_btn.add_theme_font_size_override("font_size", 16)
	_rune_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_rune_btn.add_theme_color_override("font_color", Color(0.85, 0.75, 1))
	_rune_btn.pressed.connect(open_runes)
	add_child(_rune_btn)
	# 스펠 (룬 왼쪽)
	_spell_btn = Button.new()
	_spell_btn.position = Vector2(1036, 16)
	_spell_btn.custom_minimum_size = Vector2(224, 46)
	_spell_btn.expand_icon = true
	_spell_btn.add_theme_font_override("font", font)
	_spell_btn.add_theme_font_size_override("font_size", 16)
	_spell_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_spell_btn.add_theme_color_override("font_color", Color(0.56, 0.89, 1))
	_spell_btn.pressed.connect(open_spells)
	_spell_btn.visible = Player.SPELLS_ON   # 스펠을 뺐어요
	add_child(_spell_btn)
	if Game.touch:   # 휴대폰: 오른쪽 위에 (가로 = 나란히 한 줄, 세로 = 두 줄)
		var bs := [_upg_btn, _rune_btn] + ([_spell_btn] if Player.SPELLS_ON else [])
		for i in bs.size():
			var b: Button = bs[i]
			b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			b.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			Fit.on(b, func(t: bool): b.position = Vector2(size.x - 244 - (0 if t else i * 234), 20 + (i * 54 if t else 0)))
	var sl := _label("%s · 슬롯 %d" % [Meta.team_name(), Meta.slot + 1] if Meta.slot >= 0 else "", 14, Color(0.8, 0.75, 0.65))
	sl.position = Vector2(24, 64)
	add_child(sl)
	_refresh()
	if Meta.open_upg:
		Meta.open_upg = false
		open_upg()


func open_spells() -> void:
	var w := SpellWin.new(font, load("res://fonts/Pretendard-Regular.otf"))
	w.on_close = _refresh
	add_child(w)


func open_runes() -> void:
	var w := RuneWin.new(font, load("res://fonts/Pretendard-Regular.otf"), _hero)
	w.on_close = _refresh
	add_child(w)


func open_upg() -> void:
	var w := UpgWin.new(font, load("res://fonts/Pretendard-Regular.otf"))
	w.on_close = _refresh
	add_child(w)


func _label(s: String, sz: int, c: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	return l


func _toggle(s: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = s
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(150, 40)
	b.add_theme_font_override("font", font)
	b.pressed.connect(cb)
	return b


func _pick_hero(h: String) -> void:
	_hero = h
	_refresh()
	_open_detail(h)   # 전체화면 자세히 보기 (오른쪽 위 X 로 닫기)


func _pick_ep(i: int) -> void:
	if Meta.ep_open(i):   # 잠긴 에피소드는 고를 수 없어요
		_ep = i
	_refresh()


func _pick_diff(i: int) -> void:
	_diff = i
	_refresh()


func _refresh() -> void:
	for h in _hero_btns:
		_hero_btns[h].button_pressed = h == _hero
	while _ep > 0 and not Meta.ep_open(_ep):
		_ep -= 1
	for i in _ep_btns.size():
		_ep_btns[i].button_pressed = i == _ep
		var op := Meta.ep_open(i)
		_ep_btns[i].disabled = not op
		_ep_btns[i].text = str(DB.episodes[i].n) if op else "🔒 " + str(DB.episodes[i].n)
		_ep_btns[i].tooltip_text = "" if op else "%s 어려움을 깨면 열려요" % DB.episodes[i - 1].n
	for i in _diff_btns.size():
		_diff_btns[i].button_pressed = i == _diff
	var hd: Dictionary = DB.heroes[_hero]
	var bn: Array = []
	for b in DB.builds.get(_hero, []):
		bn.append(str(b.n))
	_info.text = "%s %s — %s\n%s\n빌드: %s  (원정 시작을 누르면 빌드를 골라요)" % [hd.name, hd.who, hd.role, hd.bio, " / ".join(bn)]
	_info.text += "\n" + Meta.reward_hint(_ep, _diff)
	if _ep + 1 < DB.episodes.size() and not Meta.ep_open(_ep + 1):
		_info.text += "  ·  어려움을 깨면 %s 열림" % DB.episodes[_ep + 1].n
	if _upg_btn:
		_upg_btn.text = " 휘장 강화 · 보유 %d" % Meta.badges()
	if _spell_btn:   # 스펠 버튼: 지금 고른 D·F 이름과 아이콘
		var sp := Player.spell_list()
		_spell_btn.text = " 스펠 · %s / %s" % [sp[0].n, sp[1].n]
		_spell_btn.icon = DB.tex("res://art/icons/spell/%s.png" % sp[0].id)
	if _rune_btn:
		var nr := 0
		for k in Meta.data.get("runes", {}):
			nr += 1
		_rune_btn.text = " 룬 · 보유 %d" % nr
		_rune_btn.visible = Meta.slot >= 0


func _start() -> void:   # 원정 시작: 고른 영웅의 자세히 보기를 열어요 (거기서 빌드 고르고 원정 출발)
	_open_detail(_hero)


## 영웅 자세히 보기 (전체화면): 빌드 탭 · 스킬 시연 · 원정 출발
func _open_detail(h: String) -> void:
	var d := HeroDetail.open(self, h, font)
	d.go_info = "%s · %s" % [DB.episodes[_ep].n, DB.diff[_diff].n]
	d.on_go = func(build: String):
		Game.new_run(_hero, _diff, _ep, build)
		get_tree().change_scene_to_file("res://scenes/world.tscn")
