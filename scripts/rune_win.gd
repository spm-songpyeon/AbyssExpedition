class_name RuneWin
extends UpgWin
## 룬 창 (웹판 renderRunes) — 휘장 강화 창과 같은 모양
## 위: 장착 칸 (핵심 1 + 일반 2~4, 잠긴 칸은 휘장으로 열기) / 왼쪽: 핵심·일반 탭 + 룬 카드 / 오른쪽: 고른 룬 자세히 ([장착] [해제] [파편으로 얻기])
## 수치는 data/runes.json · cores.json (웹판 RUNES · CORES) 그대로. 룬은 원정 성공 보상으로 얻어요.

const PURPLE := Color(0.8, 0.7, 1)
const TC := {"정밀": Color(1, 0.72, 0.42), "마법": Color(0.62, 0.72, 1), "지배": Color(1, 0.5, 0.5), "결의": Color(0.55, 0.9, 0.6), "영감": Color(0.55, 0.88, 0.95)}

var hero := ""                 # 지금 고른 영웅 (직업 전용 핵심 룬 표시용)
var _shards: Label
var _cshards: Label
var _slots: HBoxContainer
var _spl: HBoxContainer        # 스펠 줄: D·F 칸 + 고를 수 있는 스펠 6개
var _sp_slot := 0              # 지금 바꿀 칸 (0 = D, 1 = F)


func _init(f: Font, fr: Font, h := "") -> void:
	font = f
	font_r = fr
	hero = h
	tab = "core"
	sel = ""


func _ready() -> void:
	color = Color(0.02, 0.015, 0.03, 0.94)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _box(Color(0.08, 0.07, 0.09, 0.98), Color(0.45, 0.38, 0.6), 18))
	pc.position = Vector2(50, 24)
	pc.custom_minimum_size = Vector2(1180, 672)
	add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pc.add_child(v)
	# 위: 제목 · 파편 · 휘장 · 닫기
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	v.add_child(top)
	top.add_child(_label("스펠 · 룬", 30, PURPLE, font))
	var sub := _label("스펠 2개(D·F)를 고르고, 원정 성공 보상으로 얻은 룬을 끼워요 · 언제든 바꿀 수 있어요", 14, DIM, font_r)
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(sub)
	_shards = _chip(top, "res://art/runes/shard.png", Color(0.75, 0.85, 1))
	_cshards = _chip(top, "res://art/runes/shard.png", Color(0.95, 0.7, 1), Color(1.3, 0.7, 1.4))
	_cur = _chip(top, "res://art/icons/glyph/badge.png", GOLD)
	top.add_child(_btn("✕ 닫기", close, Vector2(100, 40)))
	# 스펠 줄
	_spl = HBoxContainer.new()
	_spl.add_theme_constant_override("separation", 8)
	v.add_child(_spl)
	# 장착 칸
	_slots = HBoxContainer.new()
	_slots.add_theme_constant_override("separation", 10)
	v.add_child(_slots)
	# 가운데: 왼쪽 목록 / 오른쪽 자세히
	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 16)
	v.add_child(mid)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	mid.add_child(left)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	left.add_child(_tabs)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(740, 340)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(sc)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(_grid)
	var dp := PanelContainer.new()
	dp.add_theme_stylebox_override("panel", _box(Color(0.11, 0.09, 0.12), Color(0.45, 0.38, 0.6), 18))
	dp.custom_minimum_size = Vector2(380, 392)
	mid.add_child(dp)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 9)
	dp.add_child(_detail)
	var hint := _label("룬은 원정 성공 때 무작위로 얻어요 · 최대 레벨 룬은 파편으로 바뀌어요 · 룬 파편 %d개 → 일반 룬, 핵심 룬 파편 %d개 → 핵심 룬 · ESC 닫기" % [Meta.SHARD_COST, Meta.CSHARD_COST], 13, DIM, font_r)
	v.add_child(hint)
	refresh()


func _chip(parent: Control, icon: String, c: Color, tint := Color.WHITE) -> Label:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(Color(0.14, 0.11, 0.16), c, 8))
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	var ic := TextureRect.new()
	ic.texture = DB.tex(icon)
	ic.custom_minimum_size = Vector2(26, 26)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.modulate = tint
	h.add_child(ic)
	var l := _label("", 18, c, font)
	h.add_child(l)
	return l


func _list() -> Array:
	return DB.cores if tab == "core" else DB.runes


func _tc(r: Dictionary) -> Color:
	return PURPLE if Meta.is_core(str(r.id)) else TC.get(str(r.t), GOLD)


func refresh() -> void:
	if sel == "":
		sel = str(Meta.data.get("core", "")) if str(Meta.data.get("core", "")) != "" else str(_list()[0].id)
	_shards.text = "룬 파편 %d" % int(Meta.data.get("shards", 0))
	_cshards.text = "핵심 파편 %d" % int(Meta.data.get("cshards", 0))
	_cur.text = "휘장 %d" % Meta.badges()
	_fill_spells()
	# 장착 칸
	for c in _slots.get_children():
		c.queue_free()
	_slots.add_child(_slot("핵심 룬", str(Meta.data.get("core", "")), true))
	var eq := Meta.equipped()
	for i in Meta.rslots():
		_slots.add_child(_slot("일반 룬 %d" % (i + 1), str(eq[i]) if i < eq.size() else "", false))
	var nslot := int(Meta.data.get("slots", 0))
	if nslot < Meta.SLOTC.size():
		var c: int = Meta.SLOTC[nslot]
		var b := _btn("🔒 칸 열기\n휘장 %d" % c, func():
			if Meta.badges() >= c:
				Meta.data.badges = Meta.badges() - c
				Meta.data.slots = nslot + 1
				Meta.save()
				refresh(), Vector2(150, 64))
		b.disabled = Meta.badges() < c
		b.add_theme_font_size_override("font_size", 14)
		_slots.add_child(b)
	# 탭
	for c in _tabs.get_children():
		c.queue_free()
	for t in [["core", "핵심 룬", DB.cores], ["rune", "일반 룬", DB.runes]]:
		var have := 0
		for r in t[2]:
			if Meta.rune_lv(str(r.id)) > 0:
				have += 1
		var b := _btn("%s  %d/%d" % [t[1], have, t[2].size()], func():
			tab = t[0]
			sel = str(_list()[0].id)
			refresh(), Vector2(170, 38))
		if tab == t[0]:
			b.add_theme_stylebox_override("normal", _box(Color(0.24, 0.18, 0.3), PURPLE))
		_tabs.add_child(b)
	# 카드
	for c in _grid.get_children():
		c.queue_free()
	var rows := _list().duplicate()
	rows.sort_custom(func(a, b):   # 가진 것 먼저, 그다음 원래 순서
		return (Meta.rune_lv(str(a.id)) > 0) and not (Meta.rune_lv(str(b.id)) > 0))
	for r in rows:
		_grid.add_child(_rcard(r))
	_fill_rdetail()


## 장착 칸 하나
func _slot(title: String, id: String, core: bool) -> Control:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(230 if core else 190, 64)
	var on := id != "" and sel == id
	var edge := PURPLE if core else EDGE
	b.add_theme_stylebox_override("normal", _box(Color(0.16, 0.12, 0.2) if on else Color(0.1, 0.08, 0.11), GOLD if on else edge))
	b.add_theme_stylebox_override("hover", _box(Color(0.2, 0.15, 0.24), GOLD))
	if id != "":
		b.pressed.connect(func():
			sel = id
			tab = "core" if core else "rune"
			refresh())
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	if id != "":
		h.add_child(_icon(id, 46))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	v.add_child(_label(title, 12, PURPLE if core else DIM, font_r))
	if id != "":
		var r := Meta.rune_def(id)
		v.add_child(_label("%s  Lv %d" % [r.n, Meta.rune_lv(id)], 15, Color.WHITE, font))
	else:
		v.add_child(_label("빈 칸", 15, Color(0.5, 0.46, 0.42), font))
	return b


func _icon(id: String, s: int) -> TextureRect:
	var ic := TextureRect.new()
	ic.texture = DB.tex("res://art/runes/%s.png" % id)
	ic.custom_minimum_size = Vector2(s, s)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ic


func _is_on(id: String) -> bool:
	return str(Meta.data.get("core", "")) == id if Meta.is_core(id) else Meta.equipped().has(id)


## 왼쪽 카드: 아이콘 · 이름 · 계열 · 단계 칸 · 장착 표시 (없는 룬은 흐리게)
func _rcard(r: Dictionary) -> Control:
	var id := str(r.id)
	var lv := Meta.rune_lv(id)
	var mx := Meta.r_max(id)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(362, 72)
	var on := sel == id
	var eq := _is_on(id)
	var bg := Color(0.2, 0.15, 0.24) if on else (Color(0.13, 0.11, 0.15) if lv > 0 else Color(0.08, 0.07, 0.08))
	b.add_theme_stylebox_override("normal", _box(bg, GOLD if on else (_tc(r) if eq else EDGE)))
	b.add_theme_stylebox_override("hover", _box(bg.lightened(0.08), GOLD))
	b.add_theme_stylebox_override("pressed", _box(bg, GOLD))
	b.pressed.connect(func():
		sel = id
		refresh())
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8
	h.offset_right = -10
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var ic := _icon(id, 52)
	if lv <= 0:
		ic.modulate = Color(0.35, 0.33, 0.38)
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var r1 := HBoxContainer.new()
	r1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(r1)
	var nm := _label(str(r.n), 16, Color.WHITE if lv > 0 else DIM, font)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r1.add_child(nm)
	var tag := "장착 중" if eq else (str(r.t) if lv > 0 else "미보유")
	r1.add_child(_label(tag, 13, GREEN if eq else (_tc(r) if lv > 0 else Color(0.5, 0.46, 0.42)), font))
	v.add_child(_pips(lv, mx))
	return b


## 오른쪽 자세히
func _fill_rdetail() -> void:
	for c in _detail.get_children():
		c.queue_free()
	var r := Meta.rune_def(sel)
	if r.is_empty():
		return
	var core := Meta.is_core(sel)
	var lv := Meta.rune_lv(sel)
	var mx := Meta.r_max(sel)
	var hh := HBoxContainer.new()
	hh.add_theme_constant_override("separation", 12)
	_detail.add_child(hh)
	var ic := _icon(sel, 72)
	if lv <= 0:
		ic.modulate = Color(0.4, 0.38, 0.44)
	hh.add_child(ic)
	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	hh.add_child(tv)
	tv.add_child(_label(("핵심 룬 · " if core else "일반 룬 · ") + str(r.t), 13, _tc(r), font))
	tv.add_child(_label(str(r.n), 24, GOLD, font))
	_detail.add_child(_pips(lv, mx))
	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 1)
	line.color = Color(0.4, 0.34, 0.45)
	_detail.add_child(line)
	_detail.add_child(_label("지금" if lv > 0 else "Lv 1 효과", 13, DIM, font_r))
	_detail.add_child(_wrap(Meta.rune_txt(sel, maxi(1, lv)), 17, Color.WHITE if lv > 0 else DIM))
	if lv > 0 and lv < mx:
		_detail.add_child(_label("다음 레벨 (같은 룬을 또 얻으면)", 13, DIM, font_r))
		_detail.add_child(_wrap(Meta.rune_txt(sel, lv + 1), 17, GREEN))
	if r.has("hero") and hero != "" and str(r.hero) != hero:
		_detail.add_child(_wrap("⚠ %s 전용 룬이에요. 지금 고른 영웅(%s)에게는 효과가 없어요." % [DB.heroes[str(r.hero)].name, DB.heroes[hero].name], 13, Color(1, 0.75, 0.45)))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_child(gap)
	if lv > 0:
		var on := _is_on(sel)
		var full := not core and not on and Meta.equipped().size() >= Meta.rslots()
		var b := _btn("해제" if on else ("칸이 가득 찼어요" if full else ("장착 (지금 핵심 룬과 바꾸기)" if core and str(Meta.data.get("core", "")) != "" else "장착")), _toggle_eq.bind(sel), Vector2(340, 52))
		b.add_theme_font_size_override("font_size", 19)
		b.disabled = full
		if not on and not full:
			b.add_theme_stylebox_override("normal", _box(Color(0.32, 0.22, 0.45), PURPLE))
			b.add_theme_stylebox_override("hover", _box(Color(0.4, 0.28, 0.55), GOLD))
		_detail.add_child(b)
		if full:
			_detail.add_child(_label("다른 일반 룬을 먼저 해제하거나 칸을 여세요", 13, RED, font_r))
	elif core:
		var cs := int(Meta.data.get("cshards", 0))
		var cb := _btn("핵심 룬 파편 %d개로 얻기" % Meta.CSHARD_COST, _buy_shard.bind(sel), Vector2(340, 52))
		cb.add_theme_font_size_override("font_size", 19)
		cb.disabled = cs < Meta.CSHARD_COST
		_detail.add_child(cb)
		if cs < Meta.CSHARD_COST:
			_detail.add_child(_wrap("핵심 룬 파편이 %d개 더 필요해요. 에피소드 2부터 원정을 성공하면 모여요 (에피소드 2 어려움은 1%%, 에피소드 3부터는 핵심 룬 자체도 확률로 나와요)." % (Meta.CSHARD_COST - cs), 13, DIM))
	else:
		var sh := int(Meta.data.get("shards", 0))
		var b := _btn("파편 %d개로 얻기" % Meta.SHARD_COST, _buy_shard.bind(sel), Vector2(340, 52))
		b.add_theme_font_size_override("font_size", 19)
		b.disabled = sh < Meta.SHARD_COST
		_detail.add_child(b)
		if sh < Meta.SHARD_COST:
			_detail.add_child(_label("파편이 %d개 더 필요해요" % (Meta.SHARD_COST - sh), 13, RED, font_r))


func _wrap(s: String, sz: int, c: Color) -> Label:
	var l := _label(s, sz, c, font_r if sz < 16 else font)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(340, 0)
	return l


func _toggle_eq(id: String) -> void:
	if Meta.is_core(id):
		Meta.data.core = "" if str(Meta.data.get("core", "")) == id else id
	else:
		var req: Array = Meta.equipped()
		if req.has(id):
			req.erase(id)
		elif req.size() < Meta.rslots():
			req.append(id)
		Meta.data.req = req
	Meta.save()
	refresh()


## 웹판 data-rsh: 파편 100개로 미보유 일반 룬 Lv1, 빈 칸 있으면 바로 장착
func _buy_shard(id: String) -> void:
	if Meta.rune_lv(id) > 0:
		return
	if Meta.is_core(id):   # 핵심 룬 파편으로 핵심 룬 Lv1, 핵심 칸이 비어 있으면 바로 장착
		if int(Meta.data.get("cshards", 0)) < Meta.CSHARD_COST:
			return
		Meta.data.cshards = int(Meta.data.cshards) - Meta.CSHARD_COST
		var rc: Dictionary = Meta.data.get("runes", {})
		rc[id] = 1
		Meta.data.runes = rc
		if str(Meta.data.get("core", "")) == "":
			Meta.data.core = id
		Meta.save()
		refresh()
		return
	if int(Meta.data.get("shards", 0)) < Meta.SHARD_COST:
		return
	Meta.data.shards = int(Meta.data.shards) - Meta.SHARD_COST
	var rs: Dictionary = Meta.data.get("runes", {})
	rs[id] = 1
	Meta.data.runes = rs
	var req: Array = Meta.equipped()
	if not req.has(id) and req.size() < Meta.rslots():
		req.append(id)
	Meta.data.req = req
	Meta.save()
	refresh()


# ---------------------------------------------------------------- 스펠 (웹판 룬 설정 1단계 '스펠')
## D·F 칸을 눌러 바꿀 칸을 고르고, 오른쪽 스펠을 누르면 그 칸에 들어가요 (이미 다른 칸에 있으면 서로 바꿔요)
func _fill_spells() -> void:
	for c in _spl.get_children():
		c.queue_free()
	var cur: Array = Player.spell_list().map(func(x): return str(x.id))
	var lb := _label("스펠", 16, Color(0.56, 0.89, 1), font)
	lb.custom_minimum_size = Vector2(52, 0)
	lb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_spl.add_child(lb)
	for k in 2:
		var id: String = cur[k]
		var b := _sp_btn(id, "%s 칸" % ["D", "F"][k], Vector2(150, 56), k == _sp_slot, Color(0.56, 0.89, 1))
		b.pressed.connect(func():
			_sp_slot = k
			refresh())
		_spl.add_child(b)
	var sep := _label("→", 18, DIM, font)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_spl.add_child(sep)
	for id in Player.SPELL_DEF:
		var o: int = cur.find(id)
		var b := _sp_btn(id, ("%s 장착 중" % ["D", "F"][o]) if o >= 0 else "", Vector2(112, 56), false, GOLD if o >= 0 else EDGE)
		b.tooltip_text = "%s — %s · 재사용 %d초" % [Player.SPELL_DEF[id].n, Player.SPELL_DEF[id].d, int(Player.SPELL_DEF[id].cd)]
		b.pressed.connect(func():
			var sp: Array = Player.spell_list().map(func(x): return str(x.id))   # 누르는 순간의 칸 상태
			var o2: int = sp.find(id)
			var kk := _sp_slot
			if o2 == kk:
				return
			if o2 >= 0:
				sp[o2] = sp[kk]
			sp[kk] = id
			Meta.data["spl"] = sp
			Meta.save()
			_sp_slot = 1 - kk
			refresh())
		_spl.add_child(b)


func _sp_btn(id: String, sub: String, sz: Vector2, on: bool, edge: Color) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = sz
	b.add_theme_stylebox_override("normal", _box(Color(0.12, 0.17, 0.22) if on else Color(0.1, 0.08, 0.11), GOLD if on else edge))
	b.add_theme_stylebox_override("hover", _box(Color(0.16, 0.2, 0.26), GOLD))
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 6
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var ic := TextureRect.new()
	ic.texture = DB.tex("res://art/icons/spell/%s.png" % id)
	ic.custom_minimum_size = Vector2(40, 40)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	if sub != "":
		v.add_child(_label(sub, 11, Color(0.56, 0.89, 1) if sub.ends_with("칸") else GOLD, font_r))
	v.add_child(_label(str(Player.SPELL_DEF[id].n), 15, Color.WHITE, font))
	return b
