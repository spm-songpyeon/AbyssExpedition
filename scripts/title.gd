extends Control
## 타이틀: 영웅·에피소드·난이도를 고르고 원정 시작

var font: Font
var _hero := "glad"
var _ep := 0
var _diff := 1
var _hero_btns: Dictionary = {}
var _ep_btns: Array = []
var _diff_btns: Array = []
var _info: Label
var _build := ""
var _upg_btn: Button
var _rune_btn: Button
var _spell_btn: Button
var _bwin: Control
var _cards: Dictionary = {}
var _pv: SkillPreview
var _pv_txt: RichTextLabel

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
	add_child(box)

	var t := _label("심연의 원정대", 54, GOLD)
	box.add_child(t)
	box.add_child(_label("Godot 버전 · 시험판 %s" % ProjectSettings.get_setting("application/config/version", ""), 15, Color(0.8, 0.75, 0.65)))

	box.add_child(_label("영웅", 18, Color.WHITE))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	for h in ORDER:
		var b := Button.new()
		var hd: Dictionary = DB.heroes[h]
		b.text = str(hd.name) + ("" if DB.has_h2(h) else "\n(임시 그림)")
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
	_info.custom_minimum_size = Vector2(900, 48)
	_info.add_theme_color_override("font_color", Color(0.85, 0.82, 0.75))
	box.add_child(_info)

	box.add_child(_label("에피소드", 18, Color.WHITE))
	var er := HBoxContainer.new()
	er.add_theme_constant_override("separation", 8)
	box.add_child(er)
	for i in DB.episodes.size():
		var b := _toggle(str(DB.episodes[i].n), _pick_ep.bind(i))
		er.add_child(b)
		_ep_btns.append(b)

	box.add_child(_label("난이도", 18, Color.WHITE))
	var dr := HBoxContainer.new()
	dr.add_theme_constant_override("separation", 8)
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
	back.add_theme_font_override("font", font)
	back.add_theme_font_size_override("font_size", 16)
	back.pressed.connect(func():
		if Practice.on():
			get_tree().quit()
			return
		Meta.menu_to = "slots"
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
	add_child(_spell_btn)
	var sl := _label("슬롯 %d" % (Meta.slot + 1) if Meta.slot >= 0 else "", 14, Color(0.8, 0.75, 0.65))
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
	_info.text = "%s — %s · %s\n빌드: %s  (원정 시작을 누르면 빌드를 골라요)" % [hd.name, hd.role, hd.desc, " / ".join(bn)]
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


func _start() -> void:
	if _bwin == null:
		_open_builds()
		return
	_pv.stop()
	Game.new_run(_hero, _diff, _ep, _build)
	get_tree().change_scene_to_file("res://scenes/world.tscn")


# ---------------------------------------------------------------- 빌드 고르기 (원정 준비)
const KEYS := ["Q", "W", "E", "R"]


func _open_builds() -> void:
	var bl: Array = DB.builds.get(_hero, [])
	_build = str(bl[0].id)
	_bwin = Control.new()
	_bwin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bwin)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.025, 0.03, 0.92)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bwin.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bwin.add_child(cc)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	cc.add_child(col)
	col.add_child(_label("%s · 빌드 선택" % DB.heroes[_hero].name, 28, GOLD))
	col.add_child(_label("이번 원정 동안 바꿀 수 없어요. 스킬 옆 ▶ 를 누르면 오른쪽에서 미리 볼 수 있어요.", 14, Color(0.8, 0.76, 0.68)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	for b in bl:
		row.add_child(_build_card(b))
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 6)
	row.add_child(side)
	_pv = SkillPreview.new()
	_pv.custom_minimum_size = Vector2(380, 250)
	side.add_child(_pv)
	_pv_txt = _wrap("", 13)
	_pv_txt.custom_minimum_size = Vector2(380, 0)
	side.add_child(_pv_txt)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 14)
	col.add_child(btns)
	var back := Button.new()
	back.text = "← 이전"
	back.custom_minimum_size = Vector2(140, 48)
	back.add_theme_font_override("font", font)
	back.pressed.connect(_close_builds)
	btns.add_child(back)
	var go := Button.new()
	go.text = "원정 출발"
	go.custom_minimum_size = Vector2(240, 48)
	go.add_theme_font_override("font", font)
	go.add_theme_font_size_override("font_size", 20)
	go.pressed.connect(_start)
	btns.add_child(go)
	_pick_build(_build)
	_preview(bl[0], 0)


func _close_builds() -> void:
	_pv.stop()
	_bwin.queue_free()
	_bwin = null
	_cards = {}


func _build_card(b: Dictionary) -> Control:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(360, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	var head := Button.new()
	head.text = "%s  ·  %s" % [b.n, b.tag]
	head.toggle_mode = true
	head.custom_minimum_size = Vector2(0, 40)
	head.add_theme_font_override("font", font)
	head.add_theme_font_size_override("font_size", 18)
	head.pressed.connect(_pick_build.bind(str(b.id)))
	v.add_child(head)
	v.add_child(_wrap("[color=#cfc6b4]%s[/color]" % b.d, 13))
	v.add_child(_wrap("[b][color=#f2c14e]패시브 · %s[/color][/b]\n%s" % [b.pas.n, b.pas.d], 13))
	for i in 4:
		var k: Dictionary = b.sk[i]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		var ic := TextureRect.new()
		ic.texture = _icon(str(b.id), i)
		ic.custom_minimum_size = Vector2(34, 34)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(ic)
		var t := _wrap("[b]%s %s[/b]  [color=#9c958a]재사용 %s · 마나 %s[/color]" % [KEYS[i], k.n, SkillText._n(float(k.cd)), SkillText._n(float(k.mp))], 13)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)
		var pb := Button.new()
		pb.text = "▶"
		pb.custom_minimum_size = Vector2(34, 30)
		pb.pressed.connect(_preview.bind(b, i))
		h.add_child(pb)
		v.add_child(h)
	_cards[str(b.id)] = [pc, head]
	return pc


func _wrap(bb: String, sz: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.add_theme_font_size_override("normal_font_size", sz)
	r.add_theme_font_size_override("bold_font_size", sz)
	r.add_theme_font_override("bold_font", font)
	r.text = bb
	return r


func _icon(build: String, i: int) -> Texture2D:
	var k: String = ["q", "w", "e", "r"][i]
	var a := "res://art/icons/skill/%s_%s_%s.png" % [_hero, build, k]
	var b := "res://art/icons/skill/%s_%s.png" % [_hero, k]
	return DB.tex(a) if ResourceLoader.exists(a) else DB.tex(b)


func _pick_build(id: String) -> void:
	_build = id
	for k in _cards:
		var on: bool = k == id
		_cards[k][1].button_pressed = on
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.11, 0.09, 0.07, 0.95) if on else Color(0.07, 0.065, 0.06, 0.9)
		sb.border_color = GOLD if on else Color(0.3, 0.27, 0.22)
		sb.set_border_width_all(2 if on else 1)
		sb.set_corner_radius_all(8)
		sb.set_content_margin_all(12)
		_cards[k][0].add_theme_stylebox_override("panel", sb)


func _preview(b: Dictionary, i: int) -> void:
	_pick_build(str(b.id))
	var k: Dictionary = b.sk[i]
	_pv.show_skill(_hero, str(b.id), i)
	_pv_txt.text = "[b][color=#f2c14e]%s · %s %s[/color][/b]\n%s\n[color=#9c958a]%s재사용 %s초 · 마나 %s[/color]" % [b.n, KEYS[i], k.n, k.d, SkillText.dmg_line(k), SkillText._n(float(k.cd)), SkillText._n(float(k.mp))]
