class_name InfoWin
extends Control
## 캐릭터 창(C) · 스킬 창(K). 둘 다 맨 위에 빌드 패시브를 보여 줘요.
## 스킬 창은 지금 내 능력치로 계산한 실제 피해와, 고른 스킬의 미리보기를 보여 줘요.

const Fit := preload("res://scripts/phone_fit.gd")   # 휴대폰 화면 맞춤 (창 키우기 · 세로 화면)
var world: Node
var font: Font
var mode := ""
var _box: VBoxContainer
var _pc: PanelContainer
var _sk_sc: ScrollContainer   # 스킬 창 왼쪽 목록 (길면 위아래로 밀어 봐요)
var _sk_left: VBoxContainer
var _sk_row: BoxContainer
var _pv: SkillPreview
var _pv_txt: RichTextLabel

const GOLD := Color(0.95, 0.76, 0.31)
const KEYS := ["Q", "W", "E", "R"]
const STAT_ROWS := [
	["hp", "최대 체력", "%d"], ["mp", "최대 마나", "%d"], ["ad", "공격력", "%.1f"], ["ap", "주문력", "%.1f"],
	["ar", "방어력", "%.1f"], ["as", "공격 속도", "%.2f/초"], ["cr", "치명타 확률", "%%"], ["cdm", "치명타 피해", "%%"],
	["ha", "재사용 대기시간 감소", "%%"], ["cs", "시전속도 증가", "%%"], ["ls", "생명력 흡수", "%%"], ["spd", "이동 속도", "%d"], ["rng", "사거리", "%d"],
	["rg", "체력 재생", "%.2f/초"], ["mr", "마나 재생", "%.2f/초"], ["bd", "엘리트·보스 피해", "%%"], ["th", "가시", "%%"],
]


func setup(w: Node, f: Font) -> void:
	world = w
	font = f
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.06, 0.05, 0.96)
	sb.border_color = Color(0.55, 0.45, 0.3)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(16)
	pc.add_theme_stylebox_override("panel", sb)
	cc.add_child(pc)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 8)
	Fit.msize(_box, Vector2(860, 0), Vector2(570, 0))
	pc.add_child(_box)
	_pc = pc
	_box.minimum_size_changed.connect(_fit_skill, CONNECT_DEFERRED)
	Fit.win(cc, pc)


func _unhandled_input(ev: InputEvent) -> void:
	if not visible:
		return
	if ev.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("char") or ev.is_action_pressed("skills") or ev.is_action_pressed("bag"):
		toggle("char" if ev.is_action_pressed("char") else ("skill" if ev.is_action_pressed("skills") else "bag"))
		get_viewport().set_input_as_handled()


func toggle(m: String) -> void:
	if visible and mode == m:
		close()
		return
	mode = m
	visible = true
	Net.pause(get_tree(), true)
	_fill()


func close() -> void:
	visible = false
	if _pv:
		_pv.stop()
	Net.pause(get_tree(), false)


## 창이 열린 동안 증강·축복·아이템·레벨이 바뀌면 (테스트 서버 버튼, 멀티에서 레벨업 등) 바로 다시 채워요
var _seen := ""
func _state() -> String:
	var p = world.player if world else null
	return str([Game.augs, Game.boons, Game.salt, Meta.data.get("runes"), Meta.data.get("req"), Meta.data.get("core"), Meta.data.get("own"), Meta.data.get("awl"), Meta.data.get("up"), Game.inv, Game.boots, Game.myth, Game.sup, Game.sk_up, p.lv if p else 0, p.gold if p else 0, p.stones if p else 0])


func _process(_dt: float) -> void:
	if visible and world and world.player and _state() != _seen:
		_fill()


func _fill() -> void:
	_seen = _state()
	for c in _box.get_children():
		c.queue_free()
	_pv = null
	var p: Player = world.player
	var b: Dictionary = p.bdef
	var head := HBoxContainer.new()
	_box.add_child(head)
	var t := _rt(("[b][font_size=22][color=#f2c14e]%s[/color][/font_size][/b]" + ("\n" if Fit.tall else "   ") + "%s · 빌드 %s  ·  Lv %d") % [{"char": "캐릭터", "skill": "스킬", "bag": "가방"}.get(mode, ""), "%s %s" % [DB.heroes[p.hero].name, DB.heroes[p.hero].who], b.get("n", "-"), p.lv], 14)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	for m in [["char", "캐릭터 (C)"], ["skill", "스킬 (K)"], ["bag", "가방 (I)"]]:
		var tb := Button.new()
		tb.text = str(m[1]).get_slice(" (", 0) if Game.touch else m[1]
		tb.custom_minimum_size = Vector2(Game.th(0, 90), Game.th(0))   # 휴대폰: 손가락에 맞게 크게
		tb.toggle_mode = true
		tb.button_pressed = mode == m[0]
		tb.add_theme_font_override("font", font)
		tb.pressed.connect(func():
			mode = m[0]
			_fill())
		head.add_child(tb)
	var x := Button.new()
	x.text = "닫기" if Game.touch else "닫기 (Esc)"
	x.custom_minimum_size = Vector2(Game.th(0, 90), Game.th(0))
	x.add_theme_font_override("font", font)
	x.pressed.connect(close)
	head.add_child(x)
	if mode == "bag":
		_fill_bag(p)
		return
	if mode == "skill" and not Game.mercs.is_empty() and not Net.online:   # 용병 스킬 설정으로 가는 단추
		_box.add_child(_merc_row())
	_box.add_child(_passive_box(p))
	if mode == "char":
		_fill_char(p)
	else:
		_fill_skill(p)


func _bag_items(v: VBoxContainer) -> void:
	var shop = world.hud.shop
	# 아이템
	v.add_child(_rt("[b][color=#f2c14e]아이템[/color][/b]  [color=#9c958a]%d / %d칸[/color]" % [Game.inv.size(), Game.inv_cap()], 16))
	var g := GridContainer.new()
	Fit.cols(g, 2, 1)
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 6)
	v.add_child(g)
	for id in Game.inv:
		var it: Dictionary = DB.items[id]
		var h := HBoxContainer.new()
		h.custom_minimum_size = Vector2(410, 0)
		h.add_theme_constant_override("separation", 8)
		var ic := TextureRect.new()
		ic.texture = DB.item_icon(id)
		ic.custom_minimum_size = Vector2(40, 40)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(ic)
		var tx := "[b]%s[/b]%s\n[color=#cfc6b4]%s[/color]" % [it.n, "  [color=#f2c14e]신화[/color]" if Game.has_myth(id) else "", shop._stats_text(it.get("s", {}))]
		if it.has("my"):
			tx += "\n[color=#f2c14e]%s[/color]" % it.my
		var r := _rt(tx, 13)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(r)
		g.add_child(h)
	if Game.inv.is_empty():
		v.add_child(_rt("[color=#9c958a]아직 아이템이 없습니다[/color]", 13))
	if Game.boots != "":
		for bt in DB.boots:
			if str(bt.id) == Game.boots:
				v.add_child(_rt("[color=#9c958a]장화[/color]  [b]%s[/b]  [color=#cfc6b4]%s[/color]" % [bt.n, bt.d], 13))


## 가방 (I): 가진 아이템 · 장화 · 증강 · 축복을 한눈에
func _fill_bag(p: Player) -> void:
	var sc := ScrollContainer.new()
	Fit.msize(sc, Vector2(0, 520), Vector2(0, 860))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	sc.add_child(v)
	if Game.mode == "abyss":
		var bw = preload("res://scripts/bag_win.gd").new()
		bw.setup(world, font)
		_box.add_child(bw)
		_box.move_child(bw, sc.get_index())
		Fit.msize(sc, Vector2(0, 230), Vector2(0, 330))
	else:
		_bag_items(v)
		v.add_child(HSeparator.new())
	# 증강
	v.add_child(_rt("[b][color=#8cd9ff]증강[/color][/b]  [color=#9c958a]%d개[/color]" % Game.augs.size(), 16))
	var al := ""
	for id in Game.augs:
		var x := Game.aug_def(id)
		if x.is_empty():
			continue
		var sl = Game.aug_slot(x)
		var where: String = KEYS[sl] if sl is int and sl >= 0 and sl < 4 else "패시브"
		var lv := Game.al(id)
		al += "[color=#8cd9ff]◆ %s%s[/color] [color=#9c958a](%s)[/color]  [color=#cfc6b4]%s[/color]\n" % [x.n, (" Lv %d" % lv) if Game.aug_max(x) > 1 else "", where, Game.aug_text(x, lv)]
	v.add_child(_rt(al.strip_edges() if al != "" else "[color=#9c958a]아직 증강이 없습니다[/color]", 13))
	v.add_child(HSeparator.new())
	# 축복 (같은 축복은 ×n)
	v.add_child(_rt("[b][color=#d8b4ff]축복[/color][/b]  [color=#9c958a]%d개[/color]" % Game.boons.size(), 16))
	var seen := {}
	var order: Array = []
	for id in Game.boons:
		if not seen.has(id):
			order.append(id)
		seen[id] = int(seen.get(id, 0)) + 1
	var bl := ""
	for id in order:
		var bd: Dictionary = {}
		for x in DB.boons:
			if str(x.id) == str(id):
				bd = x
				break
		if bd.is_empty():
			continue
		bl += "[color=#d8b4ff]◆ %s[/color]%s  [color=#cfc6b4]%s[/color]\n" % [bd.n, (" ×%d" % seen[id]) if int(seen[id]) > 1 else "", bd.d]
	v.add_child(_rt(bl.strip_edges() if bl != "" else "[color=#9c958a]아직 축복이 없습니다[/color]", 13))


const PasInfo := preload("res://scripts/passive_info.gd")
## 패시브 칸: 아이콘 + 이름 + 설명 + 지금 상태(쌓인 스택 등)
func _passive_box(p: Player) -> Control:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.12, 0.06, 0.9)
	sb.border_color = Color(0.7, 0.55, 0.25)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	pc.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	pc.add_child(h)
	var ic := TextureRect.new()
	ic.texture = PasInfo.icon(p.hero, str(p.bdef.get("id", "")))
	ic.custom_minimum_size = Vector2(44, 44)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(ic)
	var r := _rt(passive_text(p, false), 14)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(r)
	return pc


## 패시브 설명: 이름 · 설명 · 지금 적용되는 값 (· 패시브 증강). 아래 바 패시브 칸 설명도 이걸 써요
func passive_text(p: Player, with_aug := true) -> String:
	var pas: Dictionary = p.bdef.get("pas", {})
	var now: String = PasInfo.state(p).now
	return "[b][color=#f2c14e]%s[/color][/b]  [color=#9c958a]패시브 · 항상 적용됩니다[/color]\n[color=#cfc6b4]%s[/color]" % [pas.get("n", "-"), pas.get("d", "")] + ("\n[color=#9fd27a]지금: %s[/color]" % now if now != "" else "") + (_aug_lines("pas") if with_aug else "")


func _fill_char(p: Player) -> void:
	var g := GridContainer.new()
	Fit.cols(g, 4, 2)
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 4)
	_box.add_child(g)
	for r in STAT_ROWS:
		var v := float(p.stats.get(r[0], 0.0)) * (p.skills.song_mr() if r[0] == "mr" else 1.0)   # 조화 바드가 있으면 마나 재생 1.5배
		var s: String = ("%d%%" % int(round(v * 100))) if r[2] == "%%" else (r[2] % v)
		var cell := _rt("[color=#9c958a]%s[/color]  [b]%s[/b]" % [world.hud.shop.crit_txt(r[1]), s], 15)
		cell.custom_minimum_size = Vector2(196, 0)
		g.add_child(cell)
	var extra: Array = []
	if p.shield > 0:
		extra.append("보호막 %d" % int(p.shield))
	if not Game.boons.is_empty():
		extra.append("축복 %d개" % Game.boons.size())
	if not Game.inv.is_empty():
		extra.append("아이템 %d개" % Game.inv.size())
	if not extra.is_empty():
		_box.add_child(_rt("[color=#9c958a]%s[/color]" % " · ".join(extra), 13))


## 스킬 창 위쪽: 나 / 용병마다 스킬 설정
func _merc_row() -> Control:
	var r := Fit.row(6)
	var me := Button.new()
	me.text = "내 스킬"
	me.toggle_mode = true
	me.button_pressed = true
	me.disabled = true
	me.add_theme_font_override("font", font)
	me.add_theme_color_override("font_disabled_color", GOLD)
	r.add_child(me)
	for i in Game.mercs.size():
		var m: Dictionary = Game.mercs[i]
		var b := Button.new()
		b.text = "용병 %s 스킬 설정" % DB.heroes[m.h].name
		b.custom_minimum_size = Vector2(0, Game.th(0))
		b.add_theme_font_override("font", font)
		b.pressed.connect(func():
			close()
			world.hud.mset.open(i))
		r.add_child(b)
	return r


func _fill_skill(p: Player) -> void:
	var row := Fit.flip(14)
	_box.add_child(row)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	left.custom_minimum_size = Vector2(430, 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sk_sc = ScrollContainer.new()
	_sk_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sk_sc.scroll_deadzone = 10
	_sk_sc.custom_minimum_size = Vector2(446, 240)
	_sk_sc.add_child(left)
	row.add_child(_sk_sc)
	_sk_left = left
	_sk_row = row
	left.minimum_size_changed.connect(_fit_skill, CONNECT_DEFERRED)
	for i in 4:
		var k := p.skill_def(i)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var ic := TextureRect.new()
		ic.texture = world.hud._icons[i] if i < world.hud._icons.size() else null
		ic.custom_minimum_size = Vector2(40, 40)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(ic)
		var r := _rt(skill_text(p, i), 13)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(r)
		var pb := Button.new()
		pb.text = "▶"
		pb.custom_minimum_size = Vector2(34, 30)
		pb.pressed.connect(_preview.bind(i))
		h.add_child(pb)
		left.add_child(h)
	left.add_child(_rt("[b]기본 공격[/b]  " + p.basic_text(), 13))
	var other := _aug_lines("atk") + _aug_lines("pas")
	if other != "" or Game.aug_pick > 0:
		left.add_child(_rt("[b]기본 공격·패시브 증강[/b]" + (other if other != "" else "
[color=#7d776c]없음[/color]") + ("
[color=#8cd9ff]고를 수 있는 증강 %d개 — G[/color]" % Game.aug_pick if Game.aug_pick > 0 else ""), 13))
	var side := VBoxContainer.new()
	row.add_child(side)
	_pv = SkillPreview.new()
	_pv.custom_minimum_size = Vector2(400, 250)
	side.add_child(_pv)
	_pv_txt = _rt("", 13)
	_pv_txt.custom_minimum_size = Vector2(400, 0)
	side.add_child(_pv_txt)
	for c in left.find_children("*", "RichTextLabel", true, false):   # 글 위에서 손가락으로 밀어도 움직이게
		c.mouse_filter = Control.MOUSE_FILTER_PASS
	_preview(0)
	_fit_skill.call_deferred()


## 스킬 목록 높이: 글이 다 들어가면 딱 맞게, 증강이 많아 화면을 넘으면 화면에 맞추고 밀어 보게 해요
func _fit_skill() -> void:
	if mode != "skill" or not is_instance_valid(_sk_sc) or _sk_sc.is_queued_for_deletion():
		return
	var rest: float = _pc.get_combined_minimum_size().y - (_sk_sc.custom_minimum_size.y if _sk_row.vertical else _sk_row.get_combined_minimum_size().y)
	var k := clampf(size.x * 0.97 / maxf(_pc.size.x, 100.0), 1.0, 1.7) if Game.touch and size.y > size.x else 1.0   # 세로 휴대폰은 창을 키워서 보여 줘요
	var want: float = minf(_sk_left.get_combined_minimum_size().y, maxf(200.0, size.y * 0.97 / k - rest))
	if absf(want - _sk_sc.custom_minimum_size.y) > 0.5:
		_sk_sc.custom_minimum_size.y = want


## 스킬 한 칸 설명 (K 창과 아래 스킬 칸 마우스 설명이 같이 써요)
func skill_text(p: Player, i: int) -> String:
	var k := p.skill_def(i)
	var lock := "" if p.skill_unlocked(i) else "  [color=#d27a7a](Lv %d에 해금)[/color]" % int(DB.unl[i])
	var up := int(Game.sk_up[i])
	var txt := "[b]%s %s[/b]%s%s\n[color=#cfc6b4]%s[/color]\n%s[color=#9c958a]재사용 %.1f초 · 마나 %s · %s[/color]" % [KEYS[i], k.n, ("  [color=#9fd27a]연마 %d[/color]" % up) if up > 0 else "", lock, k.d, SkillText.dmg_line(k, p.stats), p.skill_cd(i), SkillText._n(float(k.mp)), p.CastT.text(p, str(k.get("id", "")))]
	if Game.aug_dmg(i) != 0.0:
		txt += "  [color=#8cd9ff](증강 피해 %+d%%)[/color]" % int(round(Game.aug_dmg(i) * 100))
	return txt + _aug_lines(i)


func _preview(i: int) -> void:
	var p: Player = world.player
	_pv.show_skill(p.hero, p.nbr, i)
	_pv_txt.text = "[b][color=#f2c14e]미리보기 · %s %s[/color][/b]\n[color=#9c958a]연습장 짚인형 5개 · Lv 9 기준[/color]" % [KEYS[i], p.skill_def(i).n]


func _rt(bb: String, sz: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.add_theme_font_size_override("normal_font_size", sz)
	r.add_theme_font_size_override("bold_font_size", sz)
	r.add_theme_font_override("bold_font", font)
	r.text = bb
	return r


## 이 칸에 붙은 증강: 이름 Lv · 지금 효과
func _aug_lines(slot) -> String:
	var out := ""
	for id in Game.augs:
		var x := Game.aug_def(id)
		var sl = Game.aug_slot(x)
		if typeof(sl) != typeof(slot) or sl != slot:
			continue
		var lv := Game.al(id)
		out += "
[color=#8cd9ff]◆ %s%s[/color] [color=#b8b2a6]%s[/color]" % [x.n, (" Lv %d" % lv) if Game.aug_max(x) > 1 else "", Game.aug_text(x, lv)]
	return out
