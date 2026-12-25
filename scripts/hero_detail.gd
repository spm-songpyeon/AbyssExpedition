class_name HeroDetail
extends Control
## 영웅 자세히 보기 (캐릭터 선택에서 영웅을 누르면 전체화면으로 떠요)
## 왼쪽: 전신 일러스트 + 이름·역할·소개 · 오른쪽: 빌드 탭 · 패시브 · Q W E R (누르면 시연이 바뀜) · 스킬 시연
## 닫기: 오른쪽 위 X (또는 Esc)

const Fit := preload("res://scripts/phone_fit.gd")   # 휴대폰 화면 맞춤 (창 키우기 · 세로 화면)
const GOLD := Color(0.95, 0.76, 0.31)
const KEYS := ["Q", "W", "E", "R"]

var hero := "glad"
var font: Font
var _build := ""
var _slot := 0
var _tabs: Dictionary = {}
var _pas: RichTextLabel
var _rows: VBoxContainer
var _pv: SkillPreview
var _pv_txt: RichTextLabel
var on_go: Callable          # 원정 출발 (빌드 id 를 받아요) · 비어 있으면 버튼을 안 보여요
var go_info := ""            # 버튼 옆 글: 고른 에피소드 · 난이도
var _go_lbl: Label


static func open(parent: Node, h: String, f: Font) -> HeroDetail:
	var d := HeroDetail.new()
	d.hero = h
	d.font = f
	parent.add_child(d)
	return d


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.03, 0.035, 1.0)   # 뒤 화면이 비치지 않게
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var hd: Dictionary = DB.heroes[hero]

	# ---- 왼쪽: 전신 일러스트
	var left := VBoxContainer.new()
	left.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	left.offset_left = 30
	left.offset_right = 470
	left.offset_top = 20
	left.offset_bottom = -20
	left.add_theme_constant_override("separation", 6)
	add_child(left)
	Fit.on(left, func(t: bool):   # 세로 화면: 그림은 위에, 빌드·스킬은 아래에
		left.anchor_right = 1.0 if t else 0.0
		left.anchor_bottom = 0.0 if t else 1.0
		left.offset_right = -30.0 if t else 470.0
		left.offset_bottom = 440.0 if t else -20.0)
	var glow := Panel.new()   # 그림 뒤 은은한 빛
	var gsb := StyleBoxFlat.new()
	gsb.bg_color = Color(0.16, 0.12, 0.08, 0.55)
	gsb.set_corner_radius_all(220)
	glow.add_theme_stylebox_override("panel", gsb)
	glow.position = Vector2(40, 90)
	glow.size = Vector2(440, 440)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)
	move_child(glow, 1)
	Fit.on(glow, func(t: bool): glow.visible = not t)
	var art := TextureRect.new()
	art.texture = DB.tex("res://art/portraits/%s.png" % hero)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	Fit.msize(art, Vector2(440, 520), Vector2(300, 260))
	left.add_child(art)
	left.add_child(_label(str(hd.who), 34, GOLD))
	left.add_child(_label("%s  ·  %s" % [hd.name, hd.role], 16, Color(0.85, 0.8, 0.7)))
	var bio := _label(str(hd.bio), 15, Color(0.95, 0.86, 0.66))
	bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(bio)
	var desc := _label(str(hd.desc), 14, Color(0.75, 0.72, 0.66))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(desc)

	# ---- 오른쪽: 빌드 · 스킬 · 시연
	var right := VBoxContainer.new()
	right.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	right.offset_left = 500
	right.offset_right = -30
	right.offset_top = 22
	right.offset_bottom = -16
	right.add_theme_constant_override("separation", 8)
	add_child(right)
	_right = right
	Fit.on(right, func(t: bool):   # 세로 화면의 자리·크기는 _tall_fit
		if not t:
			right.scale = Vector2.ONE
			right.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			right.offset_left = 500
			right.offset_right = -30
			right.offset_top = 22
			right.offset_bottom = -16)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	right.add_child(tabs)
	for b in DB.builds.get(hero, []):
		var tb := Button.new()
		tb.text = "  %s · %s  " % [b.n, b.tag]
		tb.toggle_mode = true
		tb.custom_minimum_size = Vector2(0, 42)
		tb.add_theme_font_override("font", font)
		tb.add_theme_font_size_override("font_size", 17)
		tb.pressed.connect(_pick_build.bind(str(b.id)))
		_gold_pressed(tb)
		tb.add_theme_color_override("font_pressed_color", GOLD)
		tabs.add_child(tb)
		_tabs[str(b.id)] = tb
	_pas = _wrap("", 14)
	right.add_child(_pas)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 4)
	right.add_child(_rows)
	var pvbox := Fit.flip(12)
	pvbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(pvbox)
	_pv = SkillPreview.new()
	_pv.custom_minimum_size = Vector2(420, 250)
	_pv.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	pvbox.add_child(_pv)
	_pv_txt = _wrap("", 14)
	_pv_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pvbox.add_child(_pv_txt)
	# ---- 원정 출발 (오른쪽 아래): 지금 고른 빌드 탭으로 출발
	var gorow := HBoxContainer.new()
	gorow.alignment = BoxContainer.ALIGNMENT_END
	gorow.add_theme_constant_override("separation", 16)
	right.add_child(gorow)
	_go_lbl = _label("", 16, Color(0.85, 0.8, 0.7))
	_go_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gorow.add_child(_go_lbl)
	var go := Button.new()
	go.text = "원정 출발"
	go.custom_minimum_size = Vector2(240, 56)
	go.add_theme_font_override("font", font)
	go.add_theme_font_size_override("font_size", 22)
	go.pressed.connect(func():
		if _pv:
			_pv.stop()
		if on_go.is_valid():
			on_go.call(_build))
	gorow.add_child(go)
	gorow.visible = false
	gorow.name = "GoRow"

	# ---- 닫기 X (오른쪽 위, 손가락으로도 누르기 쉽게 크게)
	var x := Button.new()
	x.text = "×"
	x.custom_minimum_size = Vector2(54, 54)
	x.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	x.offset_left = -70
	x.offset_right = -14
	x.offset_top = 12
	x.offset_bottom = 66
	x.add_theme_font_override("font", font)
	x.add_theme_font_size_override("font_size", 26)
	x.pressed.connect(close)
	add_child(x)

	var bl: Array = DB.builds.get(hero, [])
	if not bl.is_empty():
		_pick_build(str(bl[0].id))


## 세로 화면: 빌드·스킬 칸을 그림 아래에 두고, 자리가 남는 만큼 글씨까지 키워요
var _right: Control
func _tall_fit() -> void:
	var w := size.x - 60.0
	var h := size.y - 456.0 - 16.0
	var k := clampf(h / maxf(1.0, _right.get_combined_minimum_size().y), 0.8, 1.35)
	_right.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_right.position = Vector2(30, 456)
	_right.size = Vector2(w, h) / k
	_right.scale = Vector2(k, k)


func _process(_dt: float) -> void:
	if Fit.tall:
		_tall_fit()
	var gr := find_child("GoRow", true, false)
	if gr and gr.visible != on_go.is_valid():
		gr.visible = on_go.is_valid()
	if _go_lbl and _go_lbl.text != _go_text():
		_go_lbl.text = _go_text()


func _go_text() -> String:
	var b := _bdef(_build)
	return "%s  ·  %s 빌드" % [go_info, b.get("n", "")] if go_info != "" else ""


func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func close() -> void:
	if _pv:
		_pv.stop()
	queue_free()


func _bdef(id: String) -> Dictionary:
	for b in DB.builds.get(hero, []):
		if str(b.id) == id:
			return b
	return {}


func _pick_build(id: String) -> void:
	_build = id
	for k in _tabs:
		_tabs[k].button_pressed = k == id
	var b := _bdef(id)
	var pi := "res://art/icons/skill/%s_%s_p.png" % [hero, id]
	_pas.text = "[color=#cfc6b4]%s[/color]\n%s[b][color=#f2c14e]패시브 · %s[/color][/b]  %s" % [b.d, "[img=26]%s[/img] " % pi if ResourceLoader.exists(pi) else "", b.pas.n, b.pas.d]
	for c in _rows.get_children():
		c.queue_free()
	for i in 4:
		_rows.add_child(_skill_row(b, i))
	_show(0)


func _skill_row(b: Dictionary, i: int) -> Control:
	var k: Dictionary = b.sk[i]
	var btn := Button.new()   # 줄 전체가 버튼: 누르면 그 스킬 시연
	btn.toggle_mode = true
	btn.custom_minimum_size = Vector2(0, 46)
	btn.set_meta("slot", i)   # 몇 번째 스킬 줄인지 (이름은 빌드를 바꿀 때 겹칠 수 있어서)
	btn.pressed.connect(_show.bind(i))
	_gold_pressed(btn)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8
	h.offset_right = -8
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(h)
	var ic := TextureRect.new()
	ic.texture = _icon(i)
	ic.custom_minimum_size = Vector2(38, 38)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var t := _wrap("[b][color=#f2c14e]%s[/color]  %s[/b]   [color=#9c958a]재사용 %s초 · 마나 %s[/color]" % [KEYS[i], k.n, SkillText._n(float(k.cd)), SkillText._n(float(k.mp))], 15)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(t)
	var play := _label("▶ 시연", 13, Color(0.7, 0.9, 0.7))
	play.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	play.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(play)
	return btn


func _show(i: int) -> void:
	_slot = i
	var b := _bdef(_build)
	if b.is_empty():
		return
	for c in _rows.get_children():
		if c is Button and not c.is_queued_for_deletion():
			c.button_pressed = int(c.get_meta("slot", -1)) == i
	var k: Dictionary = b.sk[i]
	_pv.show_skill(hero, _build, i)
	_pv_txt.text = "[b][font_size=18][color=#f2c14e]%s %s[/color][/font_size][/b]\n\n%s\n\n[color=#9c958a]%s재사용 %s초 · 마나 %s[/color]" % [KEYS[i], k.n, k.d, SkillText.dmg_line(k), SkillText._n(float(k.cd)), SkillText._n(float(k.mp))]


## 고른 탭·스킬 줄: 금색 테두리로 눈에 띄게
func _gold_pressed(b: Button) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.12, 0.07, 0.95)
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	b.add_theme_stylebox_override("pressed", sb)
	b.add_theme_stylebox_override("hover_pressed", sb)


func _icon(i: int) -> Texture2D:
	var k: String = ["q", "w", "e", "r"][i]
	var a := "res://art/icons/skill/%s_%s_%s.png" % [hero, _build, k]
	var b := "res://art/icons/skill/%s_%s.png" % [hero, k]
	return DB.tex(a) if ResourceLoader.exists(a) else DB.tex(b)


func _label(s: String, sz: int, c: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	return l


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
