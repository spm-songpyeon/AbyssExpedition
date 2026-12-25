extends ColorRect
## 패치노트 창 (메인 화면). 왼쪽에서 날짜를 고르고, 오른쪽에서 읽어요. 짜임새는 롤 클라이언트의 패치 노트를 본떴어요
## 내용은 data/patch.json (새것이 맨 앞). 새 빌드를 올릴 때 여기에 한 칸 추가해요:
##   id 날짜(겹치면 뒤에 글자) · ver · date · t 제목 · d 소개 글 · hi 하이라이트 · sec [{n 묶음 이름, it 항목들}]
##   항목: n 이름 · s 작은 글씨 · p 영웅 초상화 · ic 아이템 id · k 표시(up·down·mod·new·fix) · why 바꾼 이유
##         ch 바뀐 점: "글" · "+글"(신규 표시) · [이름, 옛 값, 새 값]  /  ab 스킬별 칸 [{i 스킬 그림, n 제목, ch}]
## (class_name 을 쓰면 PC판 뼈대가 바뀌어서 preload 로 불러요)

const Fit := preload("res://scripts/phone_fit.gd")   # 휴대폰 화면 맞춤 (창 키우기 · 세로 화면)
const GOLD := Color(0.95, 0.76, 0.31)
const DIM := Color(0.72, 0.67, 0.58)
const TXT := Color(0.9, 0.87, 0.8)
const EDGE := Color(0.55, 0.42, 0.22)
const TAGS := {"up": ["상향", Color(0.45, 0.82, 0.5)], "down": ["하향", Color(0.95, 0.5, 0.45)], "mod": ["조정", Color(0.95, 0.76, 0.31)],
	"new": ["신규", Color(0.45, 0.75, 1.0)], "fix": ["수정", Color(0.75, 0.72, 0.68)]}
const MARK := {"up": "▲", "down": "▼", "mod": "◆", "new": "+", "fix": "◆"}
const CREAM := Color(0.96, 0.92, 0.82)
const BG := Color(0.075, 0.062, 0.055)
const PAD := 44
const FACE := {}   # 얼굴 자리가 다른 초상화만 적어요
const FILE := "res://data/patch.json"
const SETTINGS := "user://settings.cfg"

var font: Font = load("res://fonts/Pretendard-Bold.otf")
var font_r: Font = load("res://fonts/Pretendard-Regular.otf")
var list: Array = []
var _btns: Array = []
var _toc: HBoxContainer
var _sc: ScrollContainer
var _body: VBoxContainer
var _heads: Array = []   # [묶음 제목 칸, 목차 버튼]
var _jump := -1          # 목차로 막 옮긴 곳 (끝까지 내려가면 위쪽 묶음이 켜지지 않게)
var _jump_y := 0
var z := 1.0             # 글씨 배율 (휴대폰은 크게)
var it_font: FontVariation   # 제목용 기울인 글꼴


static func notes() -> Array:
	var j = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return j if j is Array else []


static func open(parent: Node) -> Control:
	var w = load("res://scripts/patch_win.gd").new()
	parent.add_child(w)
	return w


## 새 패치 뒤 처음 켰을 때 한 번만 저절로 열어요. 저장이 하나도 없는 새 플레이어에게는 안 열어요
static func auto(parent: Node) -> void:
	var l := notes()
	if l.is_empty():
		return
	var cf := ConfigFile.new()
	cf.load(SETTINGS)
	if str(cf.get_value("patch", "seen", "")) == str(l[0].id):
		return
	if not OS.has_environment("AE_TEST"):   # 시험 중엔 저장하지 않아요
		cf.set_value("patch", "seen", str(l[0].id))
		cf.save(SETTINGS)
	if range(3).any(func(i): return Meta.peek(i) != null):
		open(parent)


func _ready() -> void:
	color = Color(0, 0, 0, 0.72)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 20
	list = notes()
	it_font = FontVariation.new()
	it_font.base_font = font
	it_font.variation_transform = Transform2D(Vector2(1, 0.2), Vector2(0, 1), Vector2.ZERO)
	var win := Vector2(1120, 660)
	if Game.touch:   # 휴대폰: 화면을 꽉 채우고 글씨를 키워요
		z = 1.3
		win = Vector2(clampf(get_viewport_rect().size.x - 80.0, 1120.0, 1400.0), 696)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _box(BG, EDGE, 2, 4, 2))
	pc.custom_minimum_size = win
	cc.add_child(pc)
	if Game.touch:
		Fit.on(pc, func(t: bool):
			var vs := get_viewport_rect().size if is_inside_tree() else Vector2(Fit.TALL)
			pc.custom_minimum_size = Vector2(690, maxf(1200.0, vs.y - 50.0)) if t else Vector2(clampf(vs.x - 80.0, 1120.0, 1400.0), 696))
		Fit.win(cc, pc, 1.0)
	var h := Fit.flip(0)
	pc.add_child(h)
	# 왼쪽: 패치 목록
	var lp := PanelContainer.new()
	lp.add_theme_stylebox_override("panel", _box(Color(0.05, 0.042, 0.038), EDGE, 0, 0, 16))
	Fit.msize(lp, Vector2(212 * z, 0), Vector2(0, 330))
	h.add_child(lp)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 12)
	lp.add_child(lv)
	lv.add_child(_lbl("패치노트", 26, GOLD, font))
	var ls := ScrollContainer.new()
	ls.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(ls)
	var ll := VBoxContainer.new()
	ll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ll.add_theme_constant_override("separation", 6)
	ls.add_child(ll)
	for i in list.size():
		var b := _patch_btn(list[i], i)
		ll.add_child(b)
		_btns.append(b)
	var close := _btn("닫기", queue_free)
	close.custom_minimum_size = Vector2(0, 46 * z)
	lv.add_child(close)
	# 오른쪽: 목차 + 본문
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 0)
	h.add_child(rv)
	var tp := PanelContainer.new()
	tp.add_theme_stylebox_override("panel", _box(Color(0.1, 0.082, 0.07), EDGE, 0, 0, 10))
	rv.add_child(tp)
	_toc = HBoxContainer.new()
	_toc.custom_minimum_size = Vector2(0, 36 * z)
	_toc.add_theme_constant_override("separation", 6)
	tp.add_child(_toc)
	_sc = ScrollContainer.new()
	_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rv.add_child(_sc)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 0)
	_sc.add_child(_body)
	if not list.is_empty():
		show_patch(0)


func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed:
		match ev.keycode:
			KEY_ESCAPE: queue_free()
			KEY_DOWN: _sc.scroll_vertical += 60
			KEY_UP: _sc.scroll_vertical -= 60
			KEY_PAGEDOWN: _sc.scroll_vertical += 420
			KEY_PAGEUP: _sc.scroll_vertical -= 420
		get_viewport().set_input_as_handled()


## 지금 읽는 묶음을 목차에 표시
func _process(_d: float) -> void:
	var on := 0
	for i in _heads.size():
		if _heads[i][0].position.y <= _sc.scroll_vertical + 90:
			on = i
	if _jump >= 0:
		if absi(_sc.scroll_vertical - _jump_y) < 4:
			on = _jump
		else:
			_jump = -1
	for i in _heads.size():
		_heads[i][1].add_theme_color_override("font_color", GOLD if i == on else DIM)


func show_patch(n: int) -> void:
	for i in _btns.size():
		_btns[i].add_theme_stylebox_override("normal", _box(Color(0.2, 0.15, 0.08) if i == n else Color(0.09, 0.075, 0.065), GOLD if i == n else Color(0.25, 0.2, 0.14), 1, 4, 10))
	for c in _toc.get_children() + _body.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	_heads.clear()
	_jump = -1
	_sc.scroll_vertical = 0
	var p: Dictionary = list[n]
	_header(p)
	_high(p)
	for s in p.get("sec", []):
		var v := _section(str(s.n))
		var cur: VBoxContainer = null   # 그림 없는 항목들은 한 칸에 모아요
		for it in s.it:
			if it.has("p"):
				_item(_frame(v), it)
				cur = null
				continue
			if cur == null:
				cur = _frame(v)
			else:
				cur.add_child(_line(0.35) if it.has("ic") else _gap(6))
			_item(cur, it)
	_body.add_child(_gap(44))


## 맨 위: 제목 · 겹줄 · 버전과 날짜 · 소개 글
func _header(p: Dictionary) -> void:
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.clip_contents = true
	_body.add_child(c)
	var hold := Control.new()   # 배경 그림 (칸 크기에 영향 없게 따로)
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(hold)
	var bg := TextureRect.new()
	bg.texture = DB.tex("res://art/menu/camp.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hold.add_child(bg)
	var sh := TextureRect.new()   # 아래로 갈수록 바탕색으로
	var gr := GradientTexture2D.new()
	gr.gradient = Gradient.new()
	gr.gradient.set_color(0, Color(BG, 0.4))
	gr.gradient.set_color(1, BG)
	gr.fill_to = Vector2(0, 1)
	sh.texture = gr
	sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hold.add_child(sh)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	var m := _margin(PAD, 30, 0)
	m.add_child(v)
	c.add_child(m)
	for l in [_lbl("%s 패치 노트" % p.date, 36, CREAM, it_font), _lbl(str(p.t), 19, TXT, font_r)]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var two := VBoxContainer.new()
	two.add_theme_constant_override("separation", 3)
	two.add_child(_line(0.7))
	two.add_child(_line(0.7))
	v.add_child(two)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 12)
	for a in [["게임 업데이트", GOLD], ["|", EDGE], ["버전 %s" % p.ver, DIM], ["|", EDGE], [str(p.id).left(10).replace("-", ". "), TXT]]:
		h.add_child(_lbl(a[0], 15, a[1], font_r))
	v.add_child(h)
	v.add_child(_gap(4))
	v.add_child(_quote(str(p.d), 17, TXT))


## 하이라이트: 왼쪽은 상향·하향·조정된 영웅과 아이템 얼굴 모음, 오른쪽은 이번 핵심
func _high(p: Dictionary) -> void:
	var by := {}
	for s in p.get("sec", []):
		for it in s.it:
			if (it.has("p") or it.has("ic")) and it.has("k"):
				if not by.has(it.k):
					by[it.k] = []
				by[it.k].append(it)
	var hi: Array = p.get("hi", [])
	if by.is_empty() and hi.is_empty():
		return
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 34)
	_frame(_section("패치 하이라이트")).add_child(h)
	if not by.is_empty():
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_stretch_ratio = 1.15
		v.add_theme_constant_override("separation", 10)
		h.add_child(v)
		for k in ["down", "up", "new", "mod", "fix"]:
			if not by.has(k):
				continue
			v.add_child(_lbl("%s  %s" % [MARK[k], TAGS[k][0]], 17, TAGS[k][1], font))
			v.add_child(_line(0.35))
			var f := HFlowContainer.new()
			f.add_theme_constant_override("h_separation", 8)
			f.add_theme_constant_override("v_separation", 8)
			v.add_child(f)
			for it in by[k]:
				var c := VBoxContainer.new()
				c.custom_minimum_size = Vector2(92 * z, 0)
				c.add_theme_constant_override("separation", 4)
				var im := _pic(it, 58, true)
				im.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				c.add_child(im)
				var l := _lbl(str(it.n), 13, TXT, font_r)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				c.add_child(l)
				f.add_child(c)
	if not hi.is_empty():
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 10)
		h.add_child(v)
		v.add_child(_lbl("★  이번 핵심", 17, GOLD, font))
		v.add_child(_line(0.35))
		for s in hi:
			v.add_child(_bullet(str(s)))


## 묶음 하나: 기울인 큰 제목, 목차에 버튼
func _section(n: String) -> VBoxContainer:
	var m := _margin(PAD, 28, 0)
	_body.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)
	v.add_child(_lbl(n, 27, CREAM, it_font))
	var i := _heads.size()
	var b := _btn(n.replace("패치 ", ""), func(): _go(i))
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, _box(Color(0.24, 0.18, 0.1, 0.0 if st == "normal" else 0.8), EDGE, 0, 4, 6))
	_toc.add_child(b)
	_heads.append([m, b])
	return v


## 가는 테두리 칸
func _frame(to: VBoxContainer) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _box(Color(0.1, 0.083, 0.072, 0.6), Color(0.42, 0.35, 0.25, 0.75), 1, 0, 22))
	pc.mouse_filter = Control.MOUSE_FILTER_PASS
	to.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	pc.add_child(v)
	return v


func _go(i: int) -> void:
	_sc.scroll_vertical = int(_heads[i][0].position.y) + 8
	_jump = i
	_jump_y = _sc.scroll_vertical


## 항목 하나: [그림] 이름 · 표시 / “바꾼 이유” / 바뀐 점 / 스킬별 칸
func _item(v: VBoxContainer, it: Dictionary) -> void:
	var hero := it.has("p")
	if str(it.n) != "":
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 16 if hero or it.has("ic") else 10)
		v.add_child(top)
		if hero or it.has("ic"):
			top.add_child(_pic(it, 92 if hero else 48, false))
		var nm := HBoxContainer.new()
		nm.add_theme_constant_override("separation", 10)
		if hero:
			nm.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		top.add_child(nm)
		nm.add_child(_lbl(str(it.n), 25 if hero else 20, CREAM, font))
		if it.has("s"):
			nm.add_child(_mid(_lbl(str(it.s), 15, DIM, font_r)))
		if TAGS.has(it.get("k", "")):
			nm.add_child(_mid(_tag(TAGS[it.k][0], TAGS[it.k][1])))
	if it.has("why"):
		v.add_child(_quote(str(it.why), 16, Color(0.8, 0.76, 0.68)))
	for c in it.get("ch", []):
		v.add_child(_bullet(c))
	for a in it.get("ab", []):
		v.add_child(_line(0.35))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		v.add_child(h)
		if a.has("i"):
			h.add_child(_pic(a, 48, false))
		h.add_child(_lbl(str(a.n), 19, CREAM, font))
		for c in a.ch:
			v.add_child(_bullet(c))


## 그림: 영웅 얼굴(p) · 아이템(ic) · 스킬(i). round_ 이면 동그랗게
func _pic(it: Dictionary, sz: float, round_: bool) -> Control:
	var im := TextureRect.new()
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_SCALE
	im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	im.custom_minimum_size = Vector2(sz, sz) * z
	im.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := Rect2(0, 0, 1, 1)   # 보여 줄 곳 (그림 전체를 1로)
	if it.has("p"):
		im.texture = DB.tex("res://art/portraits/%s.png" % it.p)
		var f: Array = FACE.get(it.p, [0.45, 0.02, 0.62])   # [얼굴 가운데 x, 위 y, 너비] (너비 기준)
		var asp := float(im.texture.get_width()) / im.texture.get_height()
		r = Rect2(clampf(f[0] - f[2] / 2.0, 0.0, 1.0 - f[2]), f[1] * asp, f[2], f[2] * asp)
	elif it.has("ic"):
		im.texture = DB.item_icon(str(it.ic)) if DB.items.has(str(it.ic)) else null
	else:
		im.texture = DB.tex("res://art/icons/skill/%s.png" % it.i)
	var mt := ShaderMaterial.new()
	mt.shader = _shader()
	mt.set_shader_parameter("r", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	mt.set_shader_parameter("circle", round_)
	mt.set_shader_parameter("edge", EDGE)
	mt.set_shader_parameter("px", 1.0 / (sz * z))
	im.material = mt
	return im


static var _sh: Shader
static func _shader() -> Shader:
	if _sh == null:
		_sh = Shader.new()
		_sh.code = """shader_type canvas_item;
uniform vec4 r = vec4(0.0, 0.0, 1.0, 1.0);
uniform bool circle = false;
uniform vec4 edge : source_color;
uniform float px = 0.02;
void fragment() {
	vec4 t = texture(TEXTURE, r.xy + UV * r.zw);
	vec3 c = mix(vec3(0.05, 0.042, 0.038), t.rgb, t.a);
	vec2 q = abs(UV - 0.5);
	float d = circle ? length(UV - 0.5) : max(q.x, q.y);
	c = mix(c, edge.rgb, smoothstep(0.5 - px * 2.5, 0.5 - px * 1.5, d));
	COLOR = vec4(c, circle ? 1.0 - smoothstep(0.5 - px, 0.5, d) : 1.0);
}"""
	return _sh


## “이유” 글
func _quote(s: String, sz: int, c: Color) -> RichTextLabel:
	var r := _rich(sz, c)
	r.text = _keep("[color=#8c7a58][b]“[/b][/color] %s [color=#8c7a58][b]”[/b][/color]" % s)
	r.add_theme_constant_override("line_separation", 5)
	return r


## 바뀐 점 한 줄:  • 이름: 옛 값 ⇒ 새 값
func _bullet(c) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var dot := _lbl("•", 16, DIM, font)
	dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(dot)
	var r := _rich(16, TXT)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if c is Array:
		r.text = "[b]%s[/b]: [color=#a59b89]%s[/color] ⇒ [color=#ffe2a0][b]%s[/b][/color]" % [c[0], c[1], c[2]]
	elif str(c).begins_with("+"):
		r.text = "[bgcolor=#3c8f4a][color=#ffffff] 신규 [/color][/bgcolor]  " + str(c).substr(1)
	else:
		r.text = str(c)
	r.text = _keep(r.text)
	h.add_child(r)
	return h


## 한글 낱말 가운데서 줄이 바뀌지 않게, 붙어 있는 한글 사이에 안 보이는 이음표(U+2060)를 넣어요
static var _re: RegEx
static func _keep(s: String) -> String:
	if _re == null:
		_re = RegEx.create_from_string("([가-힣])(?=[가-힣.,)!?])")
	return _re.sub(s, "$1" + char(0x2060), true)


func _rich(sz: int, c: Color) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", font_r)
	r.add_theme_font_override("bold_font", font)
	r.add_theme_font_size_override("normal_font_size", int(sz * z))
	r.add_theme_font_size_override("bold_font_size", int(sz * z))
	r.add_theme_color_override("default_color", c)
	return r


func _tag(s: String, c: Color) -> Control:
	var t := PanelContainer.new()
	var sb := _box(Color(c, 0.16), Color(c, 0.7), 1, 3, 0)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	t.add_theme_stylebox_override("panel", sb)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_child(_lbl(s, 13, c, font))
	return t


func _mid(c: Control) -> Control:
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


func _line(a: float) -> ColorRect:
	var ln := ColorRect.new()
	ln.color = Color(EDGE, a)
	ln.custom_minimum_size = Vector2(0, 1)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ln


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _margin(x: int, top: int, bottom: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", x)
	m.add_theme_constant_override("margin_right", x)
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_bottom", bottom)
	m.mouse_filter = Control.MOUSE_FILTER_PASS
	return m


func _patch_btn(p: Dictionary, i: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 60 * z)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("hover", _box(Color(0.24, 0.18, 0.1), GOLD, 1, 4, 10))
	b.add_theme_stylebox_override("pressed", _box(Color(0.3, 0.22, 0.12), GOLD, 1, 4, 10))
	b.pressed.connect(func(): show_patch(i))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 1)
	b.add_child(v)
	v.add_child(_lbl(str(p.t), 16, Color(1, 0.97, 0.9), font))
	v.add_child(_lbl("%s · %s" % [p.date, p.ver], 13, DIM, font_r))
	return b


func _box(bg: Color, bd: Color, w: int, r: int, m: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bd
	sb.set_border_width_all(w)
	sb.set_corner_radius_all(r)
	sb.set_content_margin_all(m)
	return sb


func _lbl(s: String, sz: int, c: Color, f: Font) -> Label:
	var l := Label.new()
	l.text = s
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", int(sz * z))
	l.add_theme_color_override("font_color", c)
	return l


func _btn(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = "  %s  " % t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", int(16 * z))
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, _box({"normal": Color(0.12, 0.1, 0.08), "hover": Color(0.24, 0.18, 0.1), "pressed": Color(0.32, 0.24, 0.12)}[st], GOLD if st == "hover" else EDGE, 1, 4, 6))
	b.pressed.connect(cb)
	return b
