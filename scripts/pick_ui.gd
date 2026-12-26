extends RefCounted
## 영웅 고르기(hero_detail.gd) · 에피소드 고르기(pick_ep.gd)가 함께 쓰는 모양과 움직임
## (class_name 을 쓰면 PC판 뼈대가 바뀌어서 preload 로 불러요)

const GOLD := Color(0.96, 0.78, 0.36)
const TXT := Color(0.92, 0.89, 0.83)
const DIM := Color(0.68, 0.64, 0.58)
const EDGE := Color(0.42, 0.33, 0.21)
const FACE := {"glad_great": Vector2(260, 114), "glad_dual": Vector2(262, 110), "barb": Vector2(234, 106), "bard": Vector2(208, 74), "ele": Vector2(276, 80), "gun_cannon": Vector2(166, 94), "gun_twin": Vector2(244, 74), "nec": Vector2(204, 82), "pal": Vector2(298, 74), "pri": Vector2(178, 102), "sni": Vector2(306, 74), "trk": Vector2(274, 126)}   # 전신 그림(높이 600)에서 얼굴 한가운데
const TINT := {"glad": "#8e2a20", "pal": "#8a7238", "barb": "#8a4420", "trk": "#3f6a30", "sni": "#6a5228", "gun": "#2f4688", "ele": "#6e2a5a", "nec": "#3c5f2c", "pri": "#8f8460", "bard": "#8a6430"}   # 카드 바탕색


static func fs(n: int) -> int:   # 휴대폰은 글씨를 조금 크게
	return n + 2 if Game.touch else n


static func box(bg: Color, border := Color(0, 0, 0, 0), bw := 0, r := 6, pad := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	s.set_content_margin_all(pad)
	return s


static func lab(s: String, sz: int, c: Color, f: Font, ol := 0) -> Label:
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


static func pic(t: Texture2D, linear := true) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if linear else CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## 옅어지는 그늘 (글씨가 그림 위에서도 읽히게)
static func shade(a: Color, b: Color, from: Vector2, to: Vector2) -> TextureRect:
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, a)
	g.gradient.set_color(1, b)
	g.fill_from = from
	g.fill_to = to
	g.width = 256    # 기본 64칸이면 크게 늘렸을 때 층이 져서 줄무늬로 보여요
	g.height = 256
	var r := TextureRect.new()
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.texture = g
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## 뒤에서 번지는 둥근 빛
static func glow(c: Color) -> TextureRect:
	var r := shade(c, Color(c, 0), Vector2(0.5, 0.5), Vector2(1, 0.5))
	(r.texture as GradientTexture2D).fill = GradientTexture2D.FILL_RADIAL
	return r


## 고르는 칸 (빌드 · 난이도 · 스킬): 고르면 테두리와 바탕이 그 색으로
static func pill(cb: Callable, c := GOLD) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	var off := box(Color(0.1, 0.085, 0.075, 0.92), EDGE, 1, 6)
	var hov := box(Color(0.15, 0.12, 0.1, 0.95), Color(c, 0.6), 1, 6)
	var on := box(Color(c.r * 0.26, c.g * 0.26, c.b * 0.26, 0.96), c, 2, 6)
	b.add_theme_stylebox_override("normal", off)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(cb)
	return b


## 다음으로 가는 큰 단추
## next = 다음 화면으로 가는 단추: 글씨는 한가운데 두고 화살표만 오른쪽 끝에 그려요
static func big(s: String, f: Font, cb: Callable, next := false) -> Button:
	var b := Button.new()
	b.text = s
	if next:
		b.draw.connect(func():
			if b.has_meta("plain"):   # 확정 취소처럼 넘어가는 단추가 아닐 때
				return
			var c := Vector2(b.size.x - 28.0, b.size.y / 2.0)
			b.draw_polyline(PackedVector2Array([c + Vector2(-5, -9), c + Vector2(4, 0), c + Vector2(-5, 9)]), Color(0.16, 0.08, 0.02), 3.5, true))
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", fs(22))
	b.add_theme_color_override("font_color", Color(0.16, 0.08, 0.02))
	b.add_theme_color_override("font_hover_color", Color(0.1, 0.05, 0.01))
	b.add_theme_color_override("font_pressed_color", Color(0.1, 0.05, 0.01))
	b.add_theme_color_override("font_disabled_color", Color(0.62, 0.58, 0.52))
	b.add_theme_stylebox_override("normal", box(Color(0.9, 0.66, 0.26), Color(1, 0.86, 0.52), 2, 7))
	b.add_theme_stylebox_override("hover", box(Color(1, 0.78, 0.36), Color(1, 0.94, 0.7), 2, 7))
	b.add_theme_stylebox_override("pressed", box(Color(0.78, 0.54, 0.18), Color(1, 0.86, 0.52), 2, 7))
	b.add_theme_stylebox_override("disabled", box(Color(0.14, 0.125, 0.115, 0.96), EDGE, 1, 7))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(cb)
	return b


## 글자 단추 (뒤로 · 바꾸기)
static func word(s: String, sz: int, c: Color, f: Font, cb: Callable) -> Button:
	var b := Button.new()
	b.text = s
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", fs(sz))
	b.add_theme_color_override("font_color", c)
	b.add_theme_color_override("font_hover_color", Color(1, 0.92, 0.7))
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.custom_minimum_size.y = 48 if Game.touch else 32
	b.pressed.connect(cb)
	return b


static func rich(sz: int, f: Font) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override("normal_font_size", fs(sz))
	r.add_theme_font_size_override("bold_font_size", fs(sz))
	r.add_theme_font_override("bold_font", f)
	return r


## 전신 그림 이름: 빌드마다 그림이 다른 영웅(검투사·건슬링거)은 영웅_빌드, 나머지는 영웅
static func full_id(h: String, b: String) -> String:
	if FACE.has("%s_%s" % [h, b]):
		return "%s_%s" % [h, b]
	return h if FACE.has(h) else {"gun": "gun_twin"}.get(h, "glad_dual")   # 빌드를 아직 모를 때


static func full(h: String, b: String) -> Texture2D:
	return DB.tex("res://art/portraits/full/%s.png" % full_id(h, b))


## 전신 그림에서 얼굴만 (전투 화면 · 대기실 · 우리 팀 창도 써요)
static var _faces := {}
static func face(h: String, b: String) -> AtlasTexture:
	if _faces.has(full_id(h, b)):
		return _faces[full_id(h, b)]
	var a := AtlasTexture.new()
	_faces[full_id(h, b)] = a
	a.atlas = full(h, b)
	a.region = Rect2(FACE[full_id(h, b)] - Vector2(75, 72), Vector2(150, 150))
	return a


## 낱말 중간에서 끊기지 않게 띄어쓰기에서만 줄을 바꿔요. 줄 길이도 고르게 (마지막 줄에 두 글자만 남지 않게)
static func wrap(s: String, f: Font, sz: int, w: float) -> String:
	var out := PackedStringArray()
	for para in s.split("\n"):
		var words := para.split(" ", false)
		var best := _lines(words, f, sz, w)
		var lo := w * 0.5
		var hi := w
		if best.size() > 1 and best.size() < 4:   # 줄 수가 늘지 않는 가장 좁은 폭
			for i in 7:
				var m := (lo + hi) / 2.0
				if _lines(words, f, sz, m).size() <= best.size():
					hi = m
				else:
					lo = m
			best = _lines(words, f, sz, minf(w, hi + w * 0.04))
		out.append("\n".join(best))
	return "\n".join(out)


static func _lines(words: PackedStringArray, f: Font, sz: int, w: float) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	for x in words:
		var t := x if cur == "" else cur + " " + x
		if cur != "" and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > w:
			out.append(cur)
			cur = x
		else:
			cur = t
	out.append(cur)
	return out


## 글이 칸(높이 h)을 넘치면 들어갈 때까지 글씨를 조금씩 줄여요
static func shrink(r: RichTextLabel, h: float, from: int) -> void:
	var n := fs(from)
	while true:
		r.add_theme_font_size_override("normal_font_size", n)
		r.add_theme_font_size_override("bold_font_size", n)
		if n <= 11 or r.get_content_height() <= h:
			return
		n -= 1


## 새 움직임 (같은 칸의 앞 움직임은 멈춰요)
static func tw(n: Control) -> Tween:
	if n.has_meta("tw"):
		var old = n.get_meta("tw")
		if old is Tween and old.is_valid():
			old.kill()
	var t := n.create_tween().set_parallel()
	n.set_meta("tw", t)
	return t


## 자리 잡기 (움직이던 중이면 멈추고 제자리)
static func put(n: Control, r: Rect2) -> void:
	n.set_meta("at", r.position)
	n.size = r.size
	if not (n.has_meta("tw") and n.get_meta("tw") is Tween and n.get_meta("tw").is_running()):
		n.position = r.position


## 미끄러지며 나타나기: from 만큼 떨어진 곳에서 제자리로
static func slide(n: Control, from: Vector2, wait := 0.0, time := 0.3) -> void:
	var to: Vector2 = n.get_meta("at", n.position)
	var t := tw(n)
	n.position = to + from
	n.modulate.a = 0.0
	# 움직이는 사이 자리가 새로 잡혀도(put) 새 자리로 가게 매번 다시 읽어요
	t.tween_method(func(k: float): n.position = n.get_meta("at", to) + from * k, 1.0, 0.0, time).set_delay(wait).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(n, "modulate:a", 1.0, time * 0.7).set_delay(wait)


## 미끄러지며 사라지기
static func off(n: Control, to: Vector2, wait := 0.0, time := 0.2) -> void:
	var t := tw(n)
	t.tween_property(n, "position", n.position + to, time).set_delay(wait).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_property(n, "modulate:a", 0.0, time).set_delay(wait)


## 종이를 판에 "탁" 붙이기 · 도장 찍기: 크게 떠 있다가 제 크기로 붙어요. turn = 붙은 뒤의 기울기
static func slap(n: Control, wait := 0.0, turn := 0.0, big_k := 1.5, snd := "") -> void:
	n.pivot_offset = n.size / 2.0
	n.position = n.get_meta("at", n.position)
	n.scale = Vector2.ONE * big_k
	n.rotation_degrees = turn + 7.0
	n.modulate.a = 0.0
	var t := tw(n)
	t.tween_property(n, "scale", Vector2.ONE, 0.17).set_delay(wait).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(n, "rotation_degrees", turn, 0.17).set_delay(wait)
	t.tween_property(n, "modulate:a", 1.0, 0.1).set_delay(wait)
	if snd != "":
		t.tween_callback(func(): Sfx.play(snd, null, -9.0)).set_delay(wait + 0.15)
