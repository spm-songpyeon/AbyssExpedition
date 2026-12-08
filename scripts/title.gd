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
	box.add_child(_label("Godot 버전 · 1단계 시험판", 15, Color(0.8, 0.75, 0.65)))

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
	_refresh()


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
	_ep = i
	_refresh()


func _pick_diff(i: int) -> void:
	_diff = i
	_refresh()


func _refresh() -> void:
	for h in _hero_btns:
		_hero_btns[h].button_pressed = h == _hero
	for i in _ep_btns.size():
		_ep_btns[i].button_pressed = i == _ep
	for i in _diff_btns.size():
		_diff_btns[i].button_pressed = i == _diff
	var hd: Dictionary = DB.heroes[_hero]
	var sk := ""
	for i in 4:
		sk += ("QWER"[i] + " " + str(hd.sk[i].n) + "   ")
	var note := "" if _hero == "glad" else "\n(이번 단계에서는 검투사만 웹판 스킬 그대로예요. 다른 영웅 스킬은 임시 공통 동작)"
	_info.text = "%s — %s · %s\n%s%s" % [hd.name, hd.role, hd.desc, sk, note]


func _start() -> void:
	Game.new_run(_hero, _diff, _ep)
	get_tree().change_scene_to_file("res://scenes/world.tscn")
