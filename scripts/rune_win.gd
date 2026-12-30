class_name RuneWin
extends UpgWin
## 룬 창 = 룬 석판 (옛날 롤 룬 페이지 · 할로우 나이트 부적 화면 참고)
## 왼쪽: 룬 목록 (핵심 · 각성 · 일반) / 가운데: 석판 (rune_slab.gd) / 오른쪽: 합계와 고른 룬 자세히
## 페이지는 영웅·빌드마다 따로 저장돼요 (meta.gd 룬 페이지). 창을 닫으면 원래 고른 영웅의 페이지로 돌아가요
## 수치는 data/runes.json · cores.json. 룬은 원정 성공 보상이나 파편으로 얻고, 일반 룬은 룬 파편으로 Lv 10까지 강화해요.
## 필요 없는 룬은 분해해서 파편으로 바꾸고, 핵심 파편 1 ↔ 룬 파편 10 으로 바꿀 수 있어요 (규칙은 meta.gd)

const Slab := preload("res://scripts/rune_slab.gd")
const PURPLE := Color(0.8, 0.7, 1)
const AWK := Color(1, 0.62, 0.84)      # 각성 룬
const TC := {"정밀": Color(1, 0.72, 0.42), "마법": Color(0.62, 0.72, 1), "지배": Color(1, 0.5, 0.5), "결의": Color(0.55, 0.9, 0.6), "영감": Color(0.55, 0.88, 0.95)}
const LINE := Color(0.45, 0.38, 0.6)
const HEROES := ["glad", "pal", "barb", "trk", "sni", "gun", "ele", "nec", "pri", "bard"]
const TABS := [["core", "핵심"], ["own", "각성"], ["rune", "일반"]]
## 석판·합계에 쓰는 짧은 이름 (없으면 룬의 u 그대로)
const SHORT := {"crit": "치명타 확률", "hunter": "엘리트·보스 피해", "feast": "처치 시 체력 회복", "healp": "아군 회복량", "buffp": "아군 버프 효과", "shieldp": "아군 보호막", "supply": "어디서나 상인", "petp": "소환수·포탑 피해"}

var hero := ""                 # 지금 보는 페이지의 영웅 · 빌드
var build := ""
var _home: Array = []          # 창을 열 때 고른 영웅 · 빌드
var _shards: Label
var _cshards: Label
var _slab: Control
var _pages: Array = []         # 페이지 줄: [가로 화면용, 세로 화면용]
var _sum: VBoxContainer
var _picker: Control           # 덧창: 다른 영웅 고르기 · 파편 변환
var _sure := ""                # 분해를 한 번 누른 룬 (한 번 더 눌러야 갈려요)


func _init(f: Font, fr: Font, h := "", b := "") -> void:
	font = f
	font_r = fr
	var k := str(Meta.data.get("rpk", "")).split("/")
	if (h == "" or b == "") and k.size() == 2:   # 멀티 대기실에서 아직 영웅을 안 골랐으면 마지막에 쓰던 페이지
		h = k[0]
		b = k[1]
	hero = h if DB.builds.has(h) else "glad"
	build = Meta.page_key(hero, b).get_slice("/", 1)
	_home = [hero, build]
	tab = "core"
	sel = ""


func _ready() -> void:
	color = Color(0.02, 0.015, 0.03, 0.94)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Meta.use_page(hero, build)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _box(Color(0.08, 0.07, 0.09, 0.98), LINE, 18))
	_put(pc, Vector2(1180, 672))
	Fit.msize(pc, Vector2(1180, 672), Vector2(694, 0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 9)
	pc.add_child(v)
	# 위: 제목 · 페이지 · 파편 · 휘장 · 닫기
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)
	top.add_child(_label("룬", 30, PURPLE, font))
	for par in [top, v]:
		var pg := HBoxContainer.new()
		pg.add_theme_constant_override("separation", 6)
		par.add_child(pg)
		_pages.append(pg)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	_shards = _chip(top, "res://art/runes/shard.png", Color(0.75, 0.85, 1))
	_cshards = _chip(top, "res://art/runes/shard.png", Color(0.95, 0.7, 1), Color(1.3, 0.7, 1.4))
	_cur = _chip(top, "res://art/icons/glyph/badge.png", GOLD)
	var cv := _btn("변환", _open_conv, Vector2(68, 40))
	cv.add_theme_font_size_override("font_size", 15)
	top.add_child(cv)
	top.move_child(cv, top.get_child_count() - 2)
	top.add_child(_btn("닫기", close, Vector2(84, 40)))
	# 가운데: 목록 / 석판 / 합계·자세히 (세로 화면은 석판 → 자세히 → 목록)
	var mid := Fit.flip(13)
	v.add_child(mid)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	mid.add_child(left)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 5)
	left.add_child(_tabs)
	var sc := ScrollContainer.new()
	Fit.msize(sc, Vector2(290, 508), Vector2(654, 290))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.set_drag_forwarding(Callable(), _can_out, _drop_out)
	left.add_child(sc)
	_grid = GridContainer.new()
	Fit.cols(_grid, 1, 2)
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	sc.add_child(_grid)
	_slab = Slab.new(self)
	mid.add_child(_slab)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 9)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(right)
	var sp2 := PanelContainer.new()
	sp2.add_theme_stylebox_override("panel", _box(Color(0.11, 0.09, 0.12), LINE, 12))
	right.add_child(sp2)
	_sum = VBoxContainer.new()
	_sum.add_theme_constant_override("separation", 2)
	sp2.add_child(_sum)
	var dp := PanelContainer.new()
	dp.add_theme_stylebox_override("panel", _box(Color(0.11, 0.09, 0.12), LINE, 14))
	dp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(dp)
	Fit.msize(dp, Vector2(290, 0), Vector2(654, 176))
	_detail = VBoxContainer.new()
	dp.add_child(_detail)
	var hint := _label("", 13, DIM, font_r)
	v.add_child(hint)
	Fit.wrap_tall(hint)
	Fit.on(self, func(t: bool):
		mid.move_child(left, 2 if t else 0)
		sp2.visible = not t
		_pages[0].visible = not t
		_pages[1].visible = t
		hint.text = ("룬을 고르고 빈 칸을 누르면 끼웁니다" if Game.touch else "룬을 고르고 빈 칸을 누르거나 끌어다 놓으면 끼웁니다") + " · 페이지는 영웅과 빌드마다 따로 저장됩니다" + ("" if t else " · 일반 룬은 룬 파편으로 강화하고, 필요 없는 룬은 분해해 파편을 얻습니다")
		if is_inside_tree() and sel != "":
			refresh())
	refresh()


func _chip(parent: Control, icon: String, c: Color, tn := Color.WHITE) -> Label:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(Color(0.14, 0.11, 0.16), c, 7))
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	p.add_child(h)
	var ic := TextureRect.new()
	ic.texture = DB.tex(icon)
	ic.custom_minimum_size = Vector2(24, 24)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.modulate = tn
	h.add_child(ic)
	var l := _label("", 16, c, font)
	h.add_child(l)
	return l


# ------------------------------------------------------------------ 룬 자료
static func kind(id: String) -> String:
	return ("own" if Meta.rune_def(id).has("hero") else "core") if Meta.is_core(id) else "rune"


func _list(t := "") -> Array:
	t = tab if t == "" else t
	return (DB.runes if t == "rune" else DB.cores).filter(func(r): return kind(str(r.id)) == t)


func _tc(r: Dictionary) -> Color:
	if r.has("hero"):
		return AWK
	return PURPLE if Meta.is_core(str(r.id)) else TC.get(str(r.t), GOLD)


func tint(id: String) -> Color:
	return _tc(Meta.rune_def(id))


## "최대 체력 +7%"
static func short_txt(id: String) -> String:
	var r := Meta.rune_def(id)
	return "%s %s%s" % [SHORT.get(id, str(r.u)), "" if r.get("act", 0) else "+", Meta._num(r, Meta.rune_lv(id))]


func _is_on(id: String) -> bool:
	return str(Meta.data.get("own" if Meta.is_awk(id) else "core", "")) == id if Meta.is_core(id) else Meta.equipped().has(id)


## 이 페이지에 끼울 수 있는 룬인지 (가지고 있고, 다른 영웅 전용이 아닌 것)
func can_in(id: String) -> bool:
	return Meta.rune_lv(id) > 0 and (not Meta.is_core(id) or Meta.core_ok(id, hero, build))


# ------------------------------------------------------------------ 끼우기 · 빼기 (석판과 단추가 불러요)
func put_in(id: String, at := -1) -> void:
	if not can_in(id) or not Meta.rune_in(id, at):
		return
	sel = id
	Meta.save()
	Sfx.play("altar" if Meta.is_core(id) else "buy", null, -8.0)
	refresh()


func take(id: String) -> void:
	if not _is_on(id):
		return
	Meta.rune_out(id)
	Meta.save()
	Sfx.play("ui_click")
	refresh()


## 석판에 낀 룬을 목록에 끌어다 놓으면 빠져요
func _can_out(_p: Vector2, d: Variant) -> bool:
	return d is Dictionary and d.has("rune") and _is_on(str(d.rune))


func _drop_out(_p: Vector2, d: Variant) -> void:
	take(str(d.rune))


func tap_slot(i: int, id: String) -> void:
	Sfx.play("ui_click", null, -6.0)
	if id != "":
		sel = id
		tab = kind(id)
	elif i >= Meta.rslots():
		sel = "lock"
	elif can_in(sel) and not _is_on(sel) and Slab.fits(sel, i):
		put_in(sel, i)
		return
	else:   # 빈 칸: 끼울 수 있는 룬 목록으로
		tab = "rune" if i >= 0 else ("core" if i == -1 else "own")
		var l := _rows().filter(func(r): return can_in(str(r.id)) and not _is_on(str(r.id)))
		sel = str((_rows() if l.is_empty() else l)[0].id)
	refresh()


func drag_icon(id: String) -> Control:
	var c := Control.new()
	var ic := _icon(id, 72)
	ic.position = Vector2(-36, -36)
	ic.size = Vector2(72, 72)
	c.add_child(ic)
	return c


# ------------------------------------------------------------------ 페이지
func set_page(h: String, b: String) -> void:
	hero = h
	build = b
	Meta.use_page(h, b)
	Meta.save()
	sel = ""
	refresh()


func close() -> void:
	if is_instance_valid(_picker):
		_picker.queue_free()
		_picker = null
		return
	if [hero, build] != _home:
		Meta.use_page(_home[0], _home[1])
		Meta.save()
	super()


## 덧창 하나 띄우기 (제목 · 닫기). 안을 채울 상자를 돌려줘요
func _over(title: String) -> VBoxContainer:
	Sfx.play("ui_click")
	_sure = ""
	_picker = ColorRect.new()
	_picker.color = Color(0.02, 0.015, 0.03, 0.88)
	_picker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picker.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_picker)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picker.add_child(cc)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _box(Color(0.08, 0.07, 0.09), LINE, 18))
	cc.add_child(pc)
	Fit.win(cc, pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	pc.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var t := _label(title, 24, PURPLE, font)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	top.add_child(_btn("닫기", close, Vector2(84, 40)))
	return v


## 파편 변환: 핵심 룬 파편 1 ↔ 룬 파편 10 (되돌려도 손해가 없어서 바로 바꿔요)
func _open_conv() -> void:
	var v := _over("파편 변환")
	var bx := VBoxContainer.new()
	bx.add_theme_constant_override("separation", 12)
	v.add_child(bx)
	_conv_fill(bx)


func _conv_fill(bx: VBoxContainer) -> void:
	for c in bx.get_children():
		c.queue_free()
	var s := int(Meta.data.get("shards", 0))
	var k := int(Meta.data.get("cshards", 0))
	bx.add_child(_label("룬 파편 %d개 · 핵심 룬 파편 %d개" % [s, k], 16, Color.WHITE, font))
	for q in [["핵심 룬 파편 1  →  룬 파편 %d" % Meta.CONV, false, k], ["룬 파편 %d  →  핵심 룬 파편 1" % Meta.CONV, true, s / Meta.CONV]]:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", _box(Color(0.12, 0.1, 0.13), Color(0.95, 0.7, 1) if q[1] else Color(0.75, 0.85, 1), 12))
		bx.add_child(p)
		var w := VBoxContainer.new()
		w.add_theme_constant_override("separation", 8)
		p.add_child(w)
		w.add_child(_label(q[0], 17, GOLD, font))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		w.add_child(h)
		for n in [1, 10, q[2]]:
			var give: String = "룬 파편 %d개" % (n * Meta.CONV) if not q[1] else "핵심 파편 %d개" % n
			var b := _btn(("모두 · " if h.get_child_count() == 2 else "") + give, func():
				if Meta.shard_conv(n, q[1]):
					Sfx.play("gold", null, -4.0)
				refresh()
				_conv_fill(bx), Vector2(176, 48))
			b.add_theme_font_size_override("font_size", 15)
			b.disabled = n <= 0 or q[2] < n
			h.add_child(b)
	bx.add_child(_label("바꿨다가 되돌려도 줄어들지 않습니다", 13, DIM, font_r))


## 다른 영웅의 페이지 고르기: 영웅 10명 · 빌드 2개씩. 단추에 그 페이지의 각성 룬이나 핵심 룬 그림이 보여요
func _open_picker() -> void:
	var v := _over("룬 페이지")
	var g := GridContainer.new()
	Fit.cols(g, 5, 2)
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	for h in HEROES:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _box(Color(0.12, 0.1, 0.13), GOLD if h == hero else Color(0.3, 0.25, 0.2), 8))
		g.add_child(card)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		card.add_child(hb)
		var im := TextureRect.new()
		im.texture = DB.tex("res://art/portraits/%s.png" % h)
		im.custom_minimum_size = Vector2(62, 116)
		im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		im.clip_contents = true
		hb.add_child(im)
		var bx := VBoxContainer.new()
		bx.add_theme_constant_override("separation", 6)
		hb.add_child(bx)
		bx.add_child(_label(str(DB.heroes[h].name), 16, Color.WHITE, font))
		for x in DB.builds[h]:
			var b := _btn(str(x.n), func():
				_picker.queue_free()
				_picker = null
				Sfx.play("ui_click")
				set_page(h, str(x.id)), Vector2(140, 42))
			b.add_theme_font_size_override("font_size", 14)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			var pd := Meta.rune_page(h, str(x.id))
			var c := str(pd.get("c", "")) if str(pd.get("c", "")) != "" else str(pd.get("o", ""))
			if c != "" and Meta.rune_lv(c) > 0:
				b.icon = DB.tex("res://art/runes/%s.png" % c)
				b.add_theme_constant_override("icon_max_width", 26)
				b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			if h == hero and str(x.id) == build:
				b.add_theme_stylebox_override("normal", _box(Color(0.24, 0.18, 0.3), PURPLE))
			bx.add_child(b)


# ------------------------------------------------------------------ 그리기
func refresh() -> void:
	if sel != _sure:
		_sure = ""
	if sel == "" or (sel == "lock" and Meta.rslots() >= 2 + Meta.SLOTC.size()):
		sel = str(Meta.data.get("core", ""))
		if Meta.rune_lv(sel) > 0:
			tab = kind(sel)
		else:   # 핵심 룬이 비었으면 끼울 수 있는 것부터
			sel = ""
			for t in ["core", "own"]:
				for r in _list(t):
					if sel == "" and can_in(str(r.id)):
						sel = str(r.id)
						tab = t
			if sel == "":
				tab = "core"
				sel = str(_list()[0].id)
	_shards.text = ("파편 %d" if Fit.tall else "룬 파편 %d") % int(Meta.data.get("shards", 0))
	if tab == "own" and Meta.slot != Meta.ABYSS:   # 각성 탭에서는 핵심 파편 대신 어비스 포인트
		_cshards.text = ("어비스 %d" if Fit.tall else "어비스 포인트 %d") % int(Meta.data.get("ap", 0))
	else:
		_cshards.text = ("핵심 %d" if Fit.tall else "핵심 파편 %d") % int(Meta.data.get("cshards", 0))
	_cur.text = "휘장 %d" % Meta.badges()
	# 페이지 줄: 영웅 이름 · 빌드 둘 · 다른 영웅
	var pg: HBoxContainer = _pages[1 if Fit.tall else 0]
	for c in pg.get_children():
		c.queue_free()
	var nm := _label("  " + str(DB.heroes[hero].name), 17, GOLD, font)
	pg.add_child(nm)
	for x in DB.builds[hero]:
		var b := _btn(str(x.n), func():
			Sfx.play("ui_click")
			set_page(hero, str(x.id)), Vector2(84, 44 if Game.touch else 40))
		b.add_theme_font_size_override("font_size", 15)
		if str(x.id) == build:
			b.add_theme_stylebox_override("normal", _box(Color(0.24, 0.18, 0.3), PURPLE))
		else:
			b.add_theme_color_override("font_color", DIM)
		pg.add_child(b)
	var ot := _btn("다른 영웅", _open_picker, Vector2(92, 44 if Game.touch else 40))
	ot.add_theme_font_size_override("font_size", 15)
	ot.add_theme_color_override("font_color", DIM)
	pg.add_child(ot)
	# 탭
	for c in _tabs.get_children():
		c.queue_free()
	for t in TABS:
		var l := _list(t[0])
		var have := l.filter(func(r): return Meta.rune_lv(str(r.id)) > 0).size()
		var b := _btn("%s %d/%d%s" % [t[1], have, l.size(), " !" if t[0] == "own" and not Meta.awk_wait(hero, build).is_empty() else ""], func():
			Sfx.play("ui_click")
			tab = t[0]
			sel = str(_rows()[0].id)
			refresh(), Vector2(214 if Fit.tall else 93, 40 if Game.touch else 36))
		b.add_theme_font_size_override("font_size", 16 if Fit.tall else 14)
		if tab == t[0]:
			b.add_theme_stylebox_override("normal", _box(Color(0.24, 0.18, 0.3), PURPLE))
		else:
			b.add_theme_color_override("font_color", DIM)
		_tabs.add_child(b)
	for c in _grid.get_children():
		c.queue_free()
	for r in _rows():
		_grid.add_child(_row(r))
	_slab.refresh()
	_fill_sum()
	_fill_rdetail()


## 목록 순서: 이 영웅이 끼울 수 있는 것 → 다른 영웅 전용으로 가진 것 → 없는 것
func _rows() -> Array:
	var rank := func(r) -> int:
		var id := str(r.id)
		if r.has("hero") and Meta._fits(r, hero, build):
			return 0
		if str(r.get("hero", "")) == hero:   # 같은 영웅의 다른 빌드 룬은 바로 아래
			return 1
		return (1 if can_in(id) else 2) if Meta.rune_lv(id) > 0 else 3
	var o: Array = []
	for k in 4:
		o += _list().filter(func(r): return rank.call(r) == k)
	return o


func _icon(id: String, s: int) -> TextureRect:
	var ic := TextureRect.new()
	ic.texture = DB.tex("res://art/runes/%s.png" % id)
	ic.custom_minimum_size = Vector2(s, s)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ic


func _mini(lv: int, mx: int) -> Control:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 3)
	for i in mx:
		var c := ColorRect.new()
		c.custom_minimum_size = Vector2(12, 6)
		c.color = GOLD if i < lv else Color(0.28, 0.23, 0.17)
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(c)
	return h


## 목록 한 줄: 계열 색 띠 · 그림 · 이름 · 효과 · 단계. 두 번 누르거나 석판에 끌어다 놓으면 끼워요
func _row(r: Dictionary) -> Control:
	var id := str(r.id)
	var lv := Meta.rune_lv(id)
	var on := _is_on(id)
	var c := _tc(r)
	var ok := can_in(id)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	Fit.msize(b, Vector2(276, 52), Vector2(320, 58))
	var bg := Color(0.2, 0.15, 0.24) if sel == id else (Color(0.13, 0.11, 0.15) if lv > 0 else Color(0.085, 0.075, 0.09))
	for st in [["normal", bg, GOLD if sel == id else (c if on else Color(0.3, 0.25, 0.2))], ["hover", bg.lightened(0.08), GOLD], ["pressed", bg, GOLD]]:
		b.add_theme_stylebox_override(st[0], _box(st[1], st[2]))
	b.pressed.connect(func():
		Sfx.play("ui_click", null, -6.0)
		sel = id
		refresh())
	b.gui_input.connect(func(ev):   # 두 번 누르기 = 끼우기 · 빼기
		if ev is InputEventMouseButton and ev.double_click and ev.button_index == MOUSE_BUTTON_LEFT and not Game.touch and ok:
			b.accept_event()
			if on:
				take(id)
			else:
				put_in(id))
	b.set_drag_forwarding(func(_p):
		if not ok or Game.touch:
			return null
		b.set_drag_preview(drag_icon(id))
		return {"rune": id}, _can_out, _drop_out)
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 2
	h.offset_top = 2
	h.offset_bottom = -2
	h.offset_right = -9
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(4, 0)
	bar.color = Color(c, 1.0 if lv > 0 else 0.3)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(bar)
	var ic := _icon(id, 40)
	if lv <= 0:
		ic.modulate = Color(0.4, 0.38, 0.44)
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var r1 := HBoxContainer.new()
	r1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(r1)
	var nm := _label(str(r.n), 15, Color.WHITE if lv > 0 else DIM, font)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r1.add_child(nm)
	if on:
		r1.add_child(_label("장착", 12, GREEN, font))
	if lv > 0 and Meta.is_awk(id):
		r1.add_child(_label(Meta.lv_txt(id, " "), 13, AWK, font))
	elif lv > 0 and not Meta.is_core(id):
		r1.add_child(_label("Lv %d" % lv, 12, GOLD if lv >= Meta.r_max(id) else Color(0.8, 0.74, 0.62), font))
	elif lv > 0 and not on:
		r1.add_child(_mini(lv, Meta.r_max(id)))
	elif lv <= 0 and _can_wake(id):
		r1.add_child(_label("각성 가능", 12, GREEN, font))
	elif lv <= 0:
		r1.add_child(_label("미보유", 12, Color(0.5, 0.46, 0.42), font_r))
	var who := Meta.rune_who(r) if r.has("hero") else str(r.t)
	var sub := short_txt(id) if lv > 0 and not Meta.is_core(id) else (who if Meta.is_core(id) else str(SHORT.get(id, r.u)))
	var s := _label(sub, 12, c if ok else Color(0.52, 0.48, 0.45), font_r)
	s.clip_text = true
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(s)
	return b


func _fill_sum() -> void:
	for c in _sum.get_children():
		c.queue_free()
	_sum.add_child(_label("일반 룬 합계", 15, GOLD, font))   # 핵심·각성 룬 효과로 잘못 보이지 않게 일반 룬만
	var rows: Array = []
	for id in Meta.equipped():
		var r := Meta.rune_def(id)
		rows.append([str(SHORT.get(id, r.u)), ("" if r.get("act", 0) else "+") + Meta._num(r, Meta.rune_lv(id)), _tc(r)])
	if rows.is_empty():
		_sum.add_child(_label("낀 일반 룬이 없습니다", 14, DIM, font_r))
	for q in rows:
		var h := HBoxContainer.new()
		_sum.add_child(h)
		var l := _label(q[0], 14, Color(0.86, 0.83, 0.8), font_r)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(_label(q[1], 14, q[2], font))


## 다음 레벨에서 달라지는 숫자만: "10% → 15%"
func _next(id: String, lv: int) -> String:
	var r := Meta.rune_def(id)
	var s := "%s → %s" % [Meta._num(r, lv), Meta._num(r, lv + 1)]
	var sep := " · " if Fit.tall else "\n"
	match id:
		"c_glad": s = "추가 사용 %d번 → %d번%s피해 %s" % [Meta.GLAD_N[lv - 1], Meta.GLAD_N[lv], sep, s]
		"c_barb": s = "체력 상한 %d%% → %d%%%s발동 체력 %d%% → %d%%%s공격 속도 %s" % [roundi(Meta.BARB_CAP[lv - 1] * 100), roundi(Meta.BARB_CAP[lv] * 100), sep, roundi(Meta.BARB_LOW[lv - 1] * 100), roundi(Meta.BARB_LOW[lv] * 100), sep, s]
	return s


## 고른 룬 자세히. 가로 화면은 위에서 아래로, 세로 화면은 글 옆에 단추
func _fill_rdetail() -> void:
	for c in _detail.get_children():
		c.queue_free()
	var tall: bool = Fit.tall
	var bx: BoxContainer = HBoxContainer.new() if tall else VBoxContainer.new()
	bx.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bx.add_theme_constant_override("separation", 14 if tall else 8)
	_detail.add_child(bx)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4 if tall else 7)
	bx.add_child(v)
	var act := VBoxContainer.new()
	act.alignment = BoxContainer.ALIGNMENT_CENTER
	act.add_theme_constant_override("separation", 6)
	bx.add_child(act)
	var bsz := Vector2(192, 46) if tall else Vector2(0, 44)
	if sel == "lock":
		var c: int = Meta.SLOTC[Meta.rslots() - 2]
		v.add_child(_label("잠긴 칸", 22, GOLD, font))
		v.add_child(_wrap("휘장 %d개로 일반 룬 칸을 하나 더 엽니다. 연 칸은 모든 페이지에서 쓸 수 있습니다." % c, 15, Color.WHITE))
		if Meta.badges() < c:
			v.add_child(_wrap("휘장이 %d개 더 필요합니다" % (c - Meta.badges()), 13, RED))
		_act_btn(act, "휘장 %d로 열기" % c, _open_slot, bsz, Meta.badges() >= c)
		return
	var r := Meta.rune_def(sel)
	if r.is_empty():
		return
	var core := Meta.is_core(sel)
	var awk := Meta.is_awk(sel)
	var lv := Meta.rune_lv(sel)
	var mx := Meta.r_max(sel)
	var hh := HBoxContainer.new()
	hh.add_theme_constant_override("separation", 10)
	v.add_child(hh)
	var ic := _icon(sel, 50 if tall else 62)
	if lv <= 0:
		ic.modulate = Color(0.4, 0.38, 0.44)
	hh.add_child(ic)
	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", 2)
	hh.add_child(tv)
	var what := Meta.rune_who(r) if r.has("hero") else str(r.t)
	tv.add_child(_label(("각성 룬 · " if r.has("hero") else ("핵심 룬 · " if core else "일반 룬 · ")) + what, 13, _tc(r), font))
	var nl := HBoxContainer.new()
	nl.add_theme_constant_override("separation", 10)
	tv.add_child(nl)
	nl.add_child(_label(str(r.n) + (" +%d" % (lv - 1) if awk and lv > 1 else ""), 21, GOLD, font))
	if awk:   # 각성 룬: Lv 와 강화 칸 다섯
		var al := HBoxContainer.new()
		al.add_theme_constant_override("separation", 8)
		(nl if tall else v).add_child(al)
		al.add_child(_label("Lv : %d" % maxi(1, Meta.awk_lv(sel)), 17 if tall else 21, AWK if lv > 0 else DIM, font))
		if lv > 0:
			var pp := _mini(lv - 1, 5) if tall else _pips(lv - 1, 5)
			pp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			for q in pp.get_children():
				q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if not tall:   # "+1" 은 이름 옆에 있어요
				pp.get_child(pp.get_child_count() - 1).queue_free()
			al.add_child(pp)
	elif tall:
		nl.add_child(_mini(lv, mx) if core else _label("Lv %d/%d" % [lv, mx], 14, DIM, font))
	else:
		v.add_child(_pips(lv, mx))
	var txt := Meta.awk_txt(sel, maxi(1, lv)) if awk else Meta.rune_txt(sel, maxi(1, lv))
	v.add_child(_wrap(("" if lv > 0 or awk else "Lv 1  ") + txt, 14 if awk else 15, Color.WHITE if lv > 0 else DIM))
	if awk:   # Lv : 2 에서 열리는 효과
		var two := Meta.awk_lv(sel) >= 2
		v.add_child(_wrap("Lv : 2  " + str(r.two), 14, AWK if two else Color(0.62, 0.5, 0.58)))
	if lv > 0 and lv < mx and not (awk and lv - 1 >= int(Meta.AWK_CAP[Meta.awk_lv(sel)])):
		var nx := "다음 강화" if awk else "다음 레벨"
		v.add_child(_wrap(nx + ("\n" if not Fit.tall and sel in ["c_glad", "c_barb"] else "  ") + _next(sel, lv), 14, GREEN))
	if awk and Meta.slot != Meta.ABYSS:
		if lv <= 0 and not _can_wake(sel):
			v.add_child(_wrap("이 빌드로 에피소드 3 어려움을 완수하면 얻습니다", 13, DIM))
		elif lv > 0 and Meta.awk_lv(sel) == 1:
			v.add_child(_wrap("에피소드 5 어려움을 완수하면 Lv : 2가 됩니다" + (" (강화 +5까지)" if lv - 1 >= int(Meta.AWK_CAP[1]) else ""), 13, DIM))
	if lv > 0:
		if core and not can_in(sel):   # 다른 영웅·빌드 전용
			var h := str(r.hero)
			_act_btn(act, "%s 페이지로" % (DB.heroes[h].name if not r.has("build") else Meta.rune_who(r).trim_prefix(str(DB.heroes[h].name) + " ").trim_suffix(" 전용")), func():
				var keep := sel
				set_page(h, str(r.get("build", DB.builds[h][0].id)))
				sel = keep
				tab = "own"
				refresh(), bsz)
			_grind_btn(act, v, bsz)
			return
		var on := _is_on(sel)
		var full := not core and not on and not Meta.sockets().has("")
		if full:
			act.add_child(_wrap("칸이 가득 찼습니다. 다른 룬을 빼거나 잠긴 칸을 여세요", 13, RED, tall))
		var swap := core and Meta.rune_lv(str(Meta.data.get("own" if r.has("hero") else "core", ""))) > 0
		_act_btn(act, "빼기" if on else ("바꿔 끼우기" if swap else "끼우기"), (take if on else put_in).bind(sel), bsz, not full, not on)
		var uc := Meta.up_cost(sel)
		if uc > 0:
			var miss := uc - int(Meta.data.get("ap" if awk else "shards", 0))
			if miss > 0:
				v.add_child(_wrap(("강화하려면 어비스 포인트가 %d점 더 필요합니다" if awk else "강화하려면 룬 파편이 %d개 더 필요합니다") % miss, 13, DIM))
			_act_btn(act, ("강화 · 어비스 포인트 %d" if awk else "강화 · 파편 %d") % uc, _lv_up.bind(sel), bsz, miss <= 0)
		_grind_btn(act, v, bsz)
	elif awk:   # 각성 룬은 파편으로 못 얻어요. 완수하고 아직 안 골랐으면 여기서 골라요
		if _can_wake(sel):
			_act_btn(act, "이 룬으로 각성", _wake.bind(sel), bsz)
	else:
		var have := int(Meta.data.get("cshards" if core else "shards", 0))
		var cost: int = Meta.CSHARD_COST if core else Meta.SHARD_COST
		if have < cost:
			act.add_child(_wrap("파편이 %d개 더 필요합니다%s" % [cost - have, "" if tall or not core else ". 핵심 룬 파편은 에피소드 2부터 완수할 때 얻거나, 룬 파편 10개로 1개를 바꿀 수 있습니다"], 13, RED if not core else DIM, tall))
		_act_btn(act, ("핵심 파편 %d개로 얻기" if core else "파편 %d개로 얻기") % cost, _buy_shard.bind(sel), bsz, have >= cost)


## 분해 단추: 두 번 눌러야 갈려요 (되돌릴 수 없어서)
func _grind_btn(act: Control, v: Control, bsz: Vector2) -> void:
	var n := Meta.grind_val(sel)
	var kd := "핵심 파편" if Meta.is_core(sel) else "파편"
	if n <= 0 or not Meta.can_grind():   # 각성 룬은 분해할 수 없어요
		return
	var sure := _sure == sel
	if sure:
		var pg := 0
		for p in Meta.data.get("rpg", {}).values():
			if sel in [str(p.get("c", "")), str(p.get("o", ""))] or (p.get("r", []) as Array).has(sel):
				pg += 1
		v.add_child(_wrap("분해하면 되돌릴 수 없습니다." + (" 끼워 둔 페이지 %d곳에서 빠집니다." % pg if pg > 0 else ""), 13, RED))
	_act_btn(act, ("정말 분해 · %s +%d" if sure else "분해 · %s +%d") % [kd, n], _grind.bind(sel), bsz, true, false)
	if sure:
		var b: Button = act.get_child(act.get_child_count() - 1)
		b.add_theme_stylebox_override("normal", _box(Color(0.35, 0.1, 0.1), RED))
		b.add_theme_stylebox_override("hover", _box(Color(0.45, 0.13, 0.12), GOLD))


## 원정을 완수하고 아직 고르지 않은 각성이 있는지 (지금 보는 페이지의 룬)
func _can_wake(id: String) -> bool:
	return Meta.is_awk(id) and Meta.rune_lv(id) <= 0 and Meta._fits(Meta.rune_def(id), hero, build) and not Meta.awk_wait(hero, build).is_empty()


func _wake(id: String) -> void:
	if Meta.awk_pick(id, hero, build):
		Sfx.play("bless", null, -4.0)
		_slab.flash(id)
	refresh()


func _lv_up(id: String) -> void:
	if Meta.rune_up(id):
		Sfx.play("altar", null, -8.0)
		_slab.flash(id)
	_sure = ""
	refresh()


func _grind(id: String) -> void:
	if _sure != id:
		_sure = id
		Sfx.play("ui_click")
	else:
		_sure = ""
		if Meta.rune_grind(id) > 0:
			Sfx.play("hit_stone", null, -4.0)
	refresh()


func _act_btn(par: Control, t: String, cb: Callable, sz: Vector2, ok := true, hot := true) -> void:
	var b := _btn(t, cb, sz)
	b.add_theme_font_size_override("font_size", 15 if Fit.tall else 16)
	b.disabled = not ok
	if ok and hot:
		b.add_theme_stylebox_override("normal", _box(Color(0.32, 0.22, 0.45), PURPLE))
		b.add_theme_stylebox_override("hover", _box(Color(0.4, 0.28, 0.55), GOLD))
	par.add_child(b)


func _wrap(s: String, sz: int, c: Color, narrow := false) -> Label:
	var l := _label(s, sz, c, font_r if sz < 15 else font)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(176 if narrow else (420 if Fit.tall else 250), 0)
	return l


func _open_slot() -> void:
	var n := int(Meta.data.get("slots", 0))
	if n >= Meta.SLOTC.size() or Meta.badges() < Meta.SLOTC[n]:
		return
	Meta.data.badges = Meta.badges() - Meta.SLOTC[n]
	Meta.data.slots = n + 1
	Meta.save()
	Sfx.play("chest_open", null, -6.0)
	sel = ""
	refresh()


## 파편으로 미보유 룬 Lv1 얻기 (일반 100 · 핵심 130). 빈 칸이 있으면 바로 끼워요
func _buy_shard(id: String) -> void:
	var core := Meta.is_core(id)
	var k := "cshards" if core else "shards"
	var cost: int = Meta.CSHARD_COST if core else Meta.SHARD_COST
	if Meta.rune_lv(id) > 0 or int(Meta.data.get(k, 0)) < cost:
		return
	Meta.data[k] = int(Meta.data[k]) - cost
	var rs: Dictionary = Meta.data.get("runes", {})
	rs[id] = 1
	Meta.data.runes = rs
	Meta._rune_auto(id)
	Meta.save()
	Sfx.play("bless", null, -6.0)
	refresh()
