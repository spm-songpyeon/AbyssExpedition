extends Control
## 메인 화면의 글자 메뉴 (왼쪽: 로고 · 이어하기 · 새 원정 · 함께하기, 오른쪽은 비워서 모닥불 장면이 보여요)
## 휴대폰: 줄을 크게, 세로로 들면 장면 아래에 놓아요. 뒤 장면은 scripts/menu_scene.gd
## (class_name 을 쓰면 PC판 뼈대가 바뀌어서 preload 로 불러요)

const GOLD := Color(0.96, 0.78, 0.36)
const TXT := Color(0.88, 0.85, 0.79)
const DIM := Color(0.68, 0.64, 0.58)
const BLUE := Color(0.55, 0.85, 1)
const PatchWin = preload("res://scripts/patch_win.gd")
const Abyss = preload("res://scripts/abyss_mode.gd")
const LOGO := "shader_type canvas_item; uniform float h = 100.0; varying float vy; void vertex(){ vy = VERTEX.y; } void fragment(){ float k = clamp((vy / h - 0.22) / 0.64, 0.0, 1.0); COLOR.rgb = mix(vec3(1.0, 0.93, 0.68), mix(vec3(0.95, 0.66, 0.24), vec3(0.72, 0.26, 0.1), smoothstep(0.5, 1.0, k)), smoothstep(0.1, 0.6, k)); }"

var menu: Control
var font: Font
var font_r: Font
var _side: TextureRect      # 글자가 잘 보이게 왼쪽(세로 화면은 아래쪽)을 어둡게
var _logo: Control
var _rows: VBoxContainer
var _low: HFlowContainer
var _foot: Control
var _ver: Label
var _cont: Button
var _new: Button
var _co: Button
var _ab: Button             # 어비스 원정 (관리자만 보여요)
var _name: Label
var _info: Label
var _ask: Control


func _init(m: Control) -> void:
	menu = m
	font = m.font
	font_r = m.font_r
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_side = TextureRect.new()
	_side.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.texture = GradientTexture2D.new()
	_side.texture.gradient = Gradient.new()
	_side.texture.gradient.set_color(0, Color(0.02, 0.015, 0.02, 0.88))
	_side.texture.gradient.set_color(1, Color(0.02, 0.015, 0.02, 0))
	add_child(_side)
	_logo = Control.new()
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_logo)
	_logo.add_child(_lab("심연의", 34, Color(0.86, 0.8, 0.7), font, 8))
	var back := _lab("원정대", 92, Color(0.35, 0.12, 0.06), font, 14)   # 두꺼운 테두리 + 아래로 살짝 (그림자)
	back.position = Vector2(-4, 31)
	_logo.add_child(back)
	var front := _lab("원정대", 92, Color.WHITE, font)
	front.position = Vector2(-4, 27)
	var sh := Shader.new()
	sh.code = LOGO
	front.material = ShaderMaterial.new()
	front.material.shader = sh
	front.material.set_shader_parameter("h", font.get_height(92))
	_logo.add_child(front)
	for r in [[Rect2(2, 152, 300, 2), Color(GOLD, 0.55)], [Rect2(2, 149, 8, 8), GOLD]]:
		var c := ColorRect.new()
		c.position = r[0].position
		c.size = r[0].size
		c.color = r[1]
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_logo.add_child(c)
	_rows = VBoxContainer.new()
	add_child(_rows)
	_cont = _row("이어하기", _go_on)
	_new = _row("새 원정", _go_new)
	_co = _row("함께하기", func(): menu.show_screen("multi"))
	_ab = _row("어비스 원정", _go_abyss)
	_low = HFlowContainer.new()
	add_child(_low)
	var l := [["우편함", func(): MailWin.open(menu)], ["패치노트", func(): PatchWin.open(menu)], ["설정", func(): SoundWin.open(menu)]]
	if not Web.on:   # 브라우저에서는 끌 수 없어요
		l.append(["게임 종료", func(): Meta.acct.quit()])
	for it in l:
		_low.add_child(_word(it[0], 17, DIM, it[1]))
	_foot = Control.new()
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_foot)
	var bar := ColorRect.new()
	bar.color = Color(GOLD, 0.7)
	bar.size = Vector2(3, 48)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foot.add_child(bar)
	_name = _lab("", 19, Color(0.95, 0.92, 0.86), font, 4)
	_name.position = Vector2(16, -3)
	_foot.add_child(_name)
	_info = _lab("", 14, DIM, font_r, 4)
	_info.position = Vector2(16, 26)
	_foot.add_child(_info)
	var sw := _word("슬롯 바꾸기", 14, GOLD, func(): menu.show_screen("slots"))
	sw.name = "slot"
	_foot.add_child(sw)
	_ver = _lab("", 13, Color(0.6, 0.57, 0.52), font_r, 4)
	_ver.text = str(ProjectSettings.get_setting("application/config/version", ""))
	add_child(_ver)
	resized.connect(_lay)
	visibility_changed.connect(_close_ask)
	_lay()


func _lab(s: String, sz: int, c: Color, f: Font, ol := 0) -> Label:
	var l := Label.new()
	l.text = s
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	if ol > 0:
		l.add_theme_constant_override("outline_size", ol)
		l.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.02, 0.9))
	return l


## 글자만 있는 단추 (가리키면 금색). 휴대폰에서는 누르는 자리가 커요
func _word(s: String, sz: int, c: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = s
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", sz + (4 if Game.touch else 0))
	b.add_theme_color_override("font_color", c)
	b.add_theme_color_override("font_hover_color", Color(1, 0.92, 0.7))
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.02, 0.9))
	b.add_theme_constant_override("outline_size", 4)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var e := StyleBoxEmpty.new()
		e.content_margin_left = 0
		e.content_margin_right = 0
		b.add_theme_stylebox_override(st, e)
	b.custom_minimum_size.y = 54 if Game.touch else 34
	b.pressed.connect(cb)
	return b


## 큰 줄: 왼쪽 금색 막대 + 옆으로 옅어지는 불빛 (맨 위 줄은 늘, 나머지는 가리킬 때만)
func _row(s: String, cb: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	var t := _lab(s, 26, TXT, font, 5)
	t.name = "t"
	b.add_child(t)
	var u := _lab("", 15, DIM, font_r, 4)
	u.name = "u"
	b.add_child(u)
	b.draw.connect(func():
		var on := b.is_hovered() or b.button_pressed
		var top: bool = b.get_meta("top", false)
		if not on and not top:
			return
		var c := Color(0.85, 0.5, 0.18, 0.5) if on else Color(0.75, 0.42, 0.14, 0.4)
		var w := b.size.x
		b.draw_polygon([Vector2.ZERO, Vector2(w, 0), Vector2(w, b.size.y), Vector2(0, b.size.y)], [c, Color(c, 0), Color(c, 0), c])
		b.draw_rect(Rect2(0, 0, 4, b.size.y), GOLD))
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.mouse_entered.connect(b.queue_redraw)
	b.mouse_exited.connect(b.queue_redraw)
	_rows.add_child(b)
	return b


## 줄 하나 꾸미기: top = 강조, side = 작은 설명을 옆에
func _set_row(b: Button, h: float, sz: int, sub: String, sub_c: Color, top: bool) -> void:
	b.custom_minimum_size = Vector2(0, h)
	b.set_meta("top", top)
	var t: Label = b.get_node("t")
	var u: Label = b.get_node("u")
	t.add_theme_font_size_override("font_size", sz)
	t.add_theme_color_override("font_color", Color(1, 0.94, 0.8) if top else TXT)
	u.text = sub
	u.add_theme_color_override("font_color", sub_c)
	u.add_theme_font_size_override("font_size", 17 if Game.touch else 15)
	t.reset_size()
	u.reset_size()
	if top and sub != "":   # 두 줄
		var all := t.size.y + u.size.y - 3
		t.position = Vector2(20, (h - all) / 2.0 - 2)
		u.position = Vector2(22, t.position.y + t.size.y - 3)
	else:
		t.position = Vector2(20, (h - t.size.y) / 2.0)
		u.position = Vector2(t.size.x + 34, (h - u.size.y) / 2.0 + 3)
	b.queue_redraw()


func _run_text() -> String:
	var r: Dictionary = Meta.run
	var a := int(r.act)
	var where := ("%d막 앞 마을" % (a + 1)) if r.get("in_town", false) else str(DB.acts[a].n) if a < DB.acts.size() else "%d막" % (a + 1)
	return "%s %s  ·  %s  ·  %s" % [DB.heroes[r.hero].name, DB.heroes[r.hero].who, where, DB.diff[int(r.diff)].n]


func refresh() -> void:
	_close_ask()
	_name.text = Meta.team_name()
	var ep := 0
	while ep + 1 < DB.episodes.size() and Meta.ep_open(ep + 1):
		ep += 1
	_info.text = "휘장 %s  ·  %s까지 열림  ·  슬롯 %d" % [_num(Meta.badges()), str(DB.episodes[ep].n), Meta.slot + 1]
	_lay()


func _num(n: int) -> String:
	var s := str(n)
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ",")
		i -= 3
	return s


func _lay() -> void:
	if _rows == null:
		return
	var tall := size.y > size.x * 1.1
	var tch := Game.touch
	var x := 56.0 if not tall else 46.0
	var has: bool = Meta.slot >= 0 and Meta.has_run()
	var bk: String = menu._back_text()
	_cont.visible = has
	if has:
		_set_row(_cont, 100 if tch else 84, 38 if tch else 34, _run_text(), Color(0.95, 0.8, 0.55), true)
	var h1 := 100.0 if tch else 84.0
	var h2 := 68.0 if tch else 48.0
	if has:
		_set_row(_new, h2, 30 if tch else 26, "", DIM, false)
	else:
		_set_row(_new, h1, 38 if tch else 34, "영웅을 골라 혼자 떠나기", Color(0.95, 0.8, 0.55), true)
	_set_row(_co, h2, 30 if tch else 26, "하던 방에 다시 참가 가능 · " + bk if bk != "" else "최대 %d명" % Net.MAXP, BLUE if bk != "" else DIM, false)
	_ab.visible = Abyss.can() and Meta.slot >= 0
	if _ab.visible:
		var ar = Abyss.saved_run()
		_set_row(_ab, h2, 30 if tch else 26, "하던 원정 있음" if ar is Dictionary else "관리자 전용 · 시험 중", Color(0.62, 0.8, 1), false)
	_rows.add_theme_constant_override("separation", 4 if tch else 2)
	_rows.size = Vector2(size.x - x * 2 if tall else 470.0, 0)
	_low.size = Vector2(_rows.size.x, 0)
	_low.add_theme_constant_override("h_separation", 44 if tch else 28)
	var rh := (h1 + h2 * ((2 if has else 1) + (1 if _ab.visible else 0))) + 8
	if tall:   # 세로: 로고는 위, 메뉴는 아래
		_logo.scale = Vector2.ONE * 1.1
		_logo.position = Vector2(x + 14, 60)
		_rows.position = Vector2(x, size.y - 250 - 64 - rh)
		_side.position = Vector2(0, size.y * 0.42)
		_side.size = Vector2(size.x, size.y * 0.58)
		_side.texture.fill_from = Vector2(0, 0.45)
		_side.texture.fill_to = Vector2(0, 0)
	else:
		var k := 0.8 if tch else 1.0
		_logo.scale = Vector2.ONE * k
		_logo.position = Vector2(x + 18, 34 if tch else 62)
		_rows.position = Vector2(x, _logo.position.y + (158 + (26 if tch else 32)) * k)
		_side.position = Vector2.ZERO
		_side.size = Vector2(minf(size.x * 0.52, 720.0), size.y)
		_side.texture.fill_from = Vector2(0.25, 0)
		_side.texture.fill_to = Vector2(1, 0)
	_low.position = Vector2(x + 20, _rows.position.y + rh + (6 if tch else 18))
	_foot.position = Vector2(x, size.y - (150 if tall else (92 if tch else 86)))
	_info.reset_size()
	var sw: Button = _foot.get_node("slot")
	sw.reset_size()
	sw.position = Vector2(_info.position.x + _info.size.x + 18, _info.position.y + (_info.size.y - sw.size.y) / 2.0)
	_ver.reset_size()
	_ver.position = size - _ver.size - Vector2(24, 18)


# ------------------------------------------------------------------ 누르면
func _go_on() -> void:
	Meta.resume()
	get_tree().change_scene_to_file("res://scenes/world.tscn")


func _go_new() -> void:
	if not Meta.has_run():
		get_tree().change_scene_to_file("res://scenes/title.tscn")
		return
	_open_ask()


## 어비스 원정: 하던 원정이 있으면 이어할지 물어봐요
func _go_abyss() -> void:
	var r = Abyss.saved_run()
	if not r is Dictionary:
		get_tree().change_scene_to_file("res://scenes/abyss.tscn")
		return
	_ask_win([["하던 어비스 원정이 있습니다", 24, GOLD, font], [Abyss.run_text(r), 17, TXT, font], ["새로 떠나면 이 원정은 사라집니다.", 16, DIM, font_r]],
		["새로 떠나기", func(): get_tree().change_scene_to_file("res://scenes/abyss.tscn")],
		["이어하기", func():
			Meta.abyss_on()
			Meta.resume()
			get_tree().change_scene_to_file("res://scenes/world.tscn")], 0)


## 진행 중인 원정이 있는데 새로 떠나려 할 때: 먼저 물어봐요
func _open_ask() -> void:
	_ask_win([["진행 중인 원정이 있습니다", 24, GOLD, font], [_run_text(), 17, TXT, font], ["새로 떠나면 이 원정은 여기서 끝나고, 모은 휘장은 정산하여 지급합니다.", 16, DIM, font_r]],
		["그대로 두기", _close_ask],
		["끝내고 새로 떠나기", func():
			Meta.resume()
			Meta.settle(false)
			get_tree().change_scene_to_file("res://scenes/title.tscn")], 1)


## 물어보는 창: 글 줄들 + 단추 둘 [글자, 할 일]. red = 붉은 글씨로 할 단추 번호
func _ask_win(lines: Array, b1: Array, b2: Array, red: int) -> void:
	_close_ask()
	_ask = ColorRect.new()
	_ask.color = Color(0, 0, 0, 0.66)
	_ask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_ask)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ask.add_child(cc)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.075, 0.06, 0.98)
	sb.border_color = Color(0.55, 0.45, 0.3, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(26)
	p.add_theme_stylebox_override("panel", sb)
	cc.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	for l in lines:
		var lb := _lab(l[0], l[1], l[2], l[3])
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.custom_minimum_size.x = 520
		v.add_child(lb)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var no: Button = menu._small_btn(b1[0], b1[1])
	var yes: Button = menu._small_btn(b2[0], b2[1])
	[no, yes][red].add_theme_color_override("font_color", Color(1, 0.6, 0.5))
	for b in [no, yes]:
		b.custom_minimum_size = Vector2(200, 60 if Game.touch else 46)
		row.add_child(b)


func _close_ask() -> void:
	if _ask != null and is_instance_valid(_ask):
		_ask.queue_free()
	_ask = null


## 물어보는 창이 떠 있으면 닫고 true (Esc)
func esc() -> bool:
	var on := _ask != null
	_close_ask()
	return on
