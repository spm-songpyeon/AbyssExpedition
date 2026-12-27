class_name Shop
extends Control
## 대장간 상점 창 (웹판 #shop · docs/town-smith-meta.md D-2)
## 탭: 일반 · 레어 · 전설 · 신화 (롤 상점처럼 왼쪽 아이템 칸, 오른쪽 조합식) · 유틸 · 스킬 · 용병  (칭호 탭은 그 기능을 만들 때 추가)
## 아래: 내 아이템 칸 — 누르면 판매 확인, 한 번 더 누르면 판매(재료까지 쓴 골드의 60%)

const Fit := preload("res://scripts/phone_fit.gd")   # 휴대폰 화면 맞춤 (창 키우기 · 세로 화면)
const GOLD := Color(0.95, 0.76, 0.31)
const STONE := Color(0.56, 0.89, 1)
const EDGE := Color(0.55, 0.45, 0.3, 0.9)
## 탭 옆 한 줄 설명 (처음 쓰는 사람도 탭마다 뭐가 있는지 알게)
const TAB_HELP := {
	"t1": "레어·전설 아이템의 재료입니다 · 두 번 누르면 바로 구매",
	"t2": "일반 아이템을 조합해 만듭니다",
	"t3": "재료를 하나씩 모아 만드는 강력한 아이템입니다 · 누르면 조합식 보기",
	"util": "물약 · 마법의 돌 · 장화(원정당 1개) · 능력치 강화",
	"skill": "골드와 마법의 돌로 스킬 재사용 대기시간 줄이기 (연마)",
	"merc": "용병 고용 (최대 3명, 마을에서만) · 멀티플레이에서는 쓸 수 없습니다",
}
const TABS := [["t1", "일반"], ["t2", "레어"], ["t3", "전설"], ["t4", "신화"], ["util", "유틸"], ["skill", "스킬"], ["merc", "용병"]]
const TIER_N := ["", "일반", "레어", "전설", "신화"]
const TIER_C := [Color.WHITE, Color(0.78, 0.68, 0.55), Color(0.8, 0.85, 0.92), Color(1, 0.82, 0.35), Color(1, 0.55, 0.25)]
const STAT_N := {
	"ad": ["공격력", 0], "ap": ["주문력", 0], "ar": ["방어력", 0], "hp": ["최대 체력", 0], "mp": ["최대 마나", 0],
	"cr": ["치명타 확률", 1], "cdm": ["치명타 피해", 1], "ls": ["생명력 흡수", 1], "th": ["받은 피해 반사", 1],
	"as": ["공격 속도", 1], "ha": ["재사용 대기시간 감소", 1], "mr": ["마나 재생/초", 0], "rg": ["체력 재생/초", 0],
	"cs": ["시전속도 증가", 1], "apm": ["주문력", 1], "bd": ["엘리트·보스 피해", 1],
	"pet": ["소환수 피해", 1], "ally": ["아군 회복·보호", 1],
	"ms": ["이동 속도", 1], "healp": ["회복량", 1], "shp": ["보호막량", 1], "thf": ["피해 반사(고정)", 0],
}

var world: Node
var font: Font
var font_r: Font
var tab := "t1"
var sel := ""                 # 아이템 탭에서 고른 아이템 (오른쪽 설명·구매)
var tree_id := ""             # 조합도의 기준 아이템 (조합도 안의 재료를 눌러도 그대로, 롤 상점처럼)
var _body: VBoxContainer
var _tabs: Container
var _money: Label
var _info: RichTextLabel
var _inv_row: Container
var _sell_pending := ""
var _stat_lbl: RichTextLabel   # 아래 능력치 줄 (나 또는 고른 용병)
var _sc: ScrollContainer
var _from_inv := false          # 아이템 바에서 고른 아이템이면 오른쪽에 판매 버튼
const NO_G := "골드가 부족합니다"
const STONE_ICON := "stone"   # 마법의 돌 그림 (없으면 글자만)
var _fire_pending := -1
var who := -1                 # 아이템을 누구 것으로 사나: -1 = 나, 0~ = 용병 번호 (용병은 자기 골드로, 마법의 돌 없이)


func setup(w: Node, f: Font, fr: Font) -> void:
	world = w
	font = f
	font_r = fr
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := TextureRect.new()
	bg.texture = DB.tex("res://art/town/shop_bg.jpg")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.3) if Game.in_town else Color(0.045, 0.035, 0.055, 0.97)   # 던전: 대장간 그림 대신 어둠 속의 상인
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	if not Game.in_town:
		_merchant_bg()
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.04, 0.88)
	sb.border_color = EDGE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(16)
	pc.add_theme_stylebox_override("panel", sb)
	Fit.msize(pc, Vector2(980, 600), Vector2(560, 0))
	center.add_child(pc)
	Fit.win(center, pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pc.add_child(v)
	# 제목 줄
	var top := HBoxContainer.new()
	v.add_child(top)
	top.add_child(_lbl("원정대 대장간" if Game.in_town else "수상한 상인", 24, GOLD, font, true))
	_money = _lbl("", 17, Color.WHITE, font)
	top.add_child(_money)
	var close := Button.new()
	close.text = "닫기" if Game.touch else "닫기 (Esc)"
	close.custom_minimum_size = Vector2(Game.th(0, 110), Game.th(0))   # 휴대폰: 손가락에 맞게 크게
	close.add_theme_font_override("font", font)
	close.pressed.connect(close_shop)
	top.add_child(close)
	# 탭
	_tabs = Fit.row(6)
	v.add_child(_tabs)
	# 내용 (스크롤)
	var sc := ScrollContainer.new()
	Fit.msize(sc, Vector2(0, 360 if Game.touch else 390), Vector2(0, 760))   # 휴대폰: 단추가 커진 만큼 줄여요
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_body)
	_sc = sc
	# 설명 칸
	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.custom_minimum_size = Vector2(0, 62)
	_info.add_theme_font_override("normal_font", font_r)
	_info.add_theme_font_override("bold_font", font)
	_info.add_theme_font_size_override("normal_font_size", 14)
	_info.add_theme_font_size_override("bold_font_size", 15)
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_info)
	# 능력치 줄 (사면 바로 바뀐 값이 보여요)
	_stat_lbl = RichTextLabel.new()
	_stat_lbl.bbcode_enabled = true
	_stat_lbl.fit_content = true
	_stat_lbl.scroll_active = false
	_stat_lbl.add_theme_font_override("normal_font", font_r)
	_stat_lbl.add_theme_font_override("bold_font", font)
	_stat_lbl.add_theme_font_size_override("normal_font_size", 13)
	_stat_lbl.add_theme_font_size_override("bold_font_size", 13)
	_stat_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_stat_lbl)
	# 내 아이템 칸
	_inv_row = Fit.row(6)
	v.add_child(_inv_row)


## 던전 상점 창 뒤: 왼쪽에 짐수레, 오른쪽에 후드 쓴 상인 (필드에 서 있는 그림 그대로 크게)
func _merchant_bg() -> void:
	for q in [["merchant_cart", Rect2(0, 0, 172, 222), 2.0, 0.0, -96.0], ["merchant", Rect2(0, 0, 92, 106), 3.0, 1.0, -222.0]]:
		var at := AtlasTexture.new()
		at.atlas = DB.tex("res://art/town/%s.png" % q[0])
		at.region = q[1]
		var t := TextureRect.new()
		t.texture = at
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		var s: Vector2 = q[1].size * q[2]
		t.anchor_left = q[3]
		t.anchor_right = q[3]
		t.anchor_top = 1.0
		t.anchor_bottom = 1.0
		t.offset_left = q[4]
		t.offset_right = q[4] + s.x
		t.offset_top = -s.y - 24.0
		t.offset_bottom = -24.0
		add_child(t)


func _lbl(t: String, sz: int, c: Color, f: Font, expand := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func open_shop() -> void:
	_sell_pending = ""
	_armed = ""
	visible = true
	if world.merc_tip():   # 처음 하는 사람: 용병 탭부터 보여 줘요
		tab = "merc"
	Net.pause(get_tree(), true)   # 솔플: 상점을 쓰는 동안 게임이 멈춰요 (멀티는 안 멈추고, 상점 쓰는 사람만 무적)
	refresh()


func close_shop() -> void:
	if visible:
		Net.pause(get_tree(), false)
	visible = false


func _unhandled_key_input(ev: InputEvent) -> void:
	if visible and ev.is_action_pressed("pause"):
		close_shop()
		get_viewport().set_input_as_handled()


## 어비스 원정의 수상한 상인: 아이템을 팔지 않고 업그레이드만 해 줘요 (scripts/up_win.gd). 마을 대장간은 그대로
func up_only() -> bool:
	return Game.mode == "abyss" and not Game.in_town


## 어비스 원정의 마을 대장간: 아이템은 팔지 않아요 (아이템은 시체에서 줍고 상인이 올려 줘요). 내 아이템 팔기 · 물약 · 스킬 · 용병은 그대로
func no_buy() -> bool:
	return Game.mode == "abyss" and Game.in_town


## 팔기 탭: 아래 칸에서 고른 아이템의 설명과 판매 단추 (용병 것이면 내 가방으로 돌려받기도)
func _sell_tab() -> void:
	_who_row()
	var list: Array = Game.inv if who < 0 else Game.mercs[who].get("inv", [])
	if sel == "" or not sel in list:
		sel = ""
		_from_inv = false
	if sel == "":
		_body.add_child(_lbl("아래에서 팔 아이템을 누르세요." if not list.is_empty() else "가진 아이템이 없습니다.", 16, Color(0.88, 0.85, 0.78), font_r))
		_body.add_child(_lbl("대장간에서는 아이템을 팔지 않습니다. 던전에서 탐험가의 시체를 뒤져 찾고, 수상한 상인에게 업그레이드를 맡기세요.", 14, Color(0.66, 0.62, 0.55), font_r))
		return
	_body.add_child(_detail(0, 0))


## 용병 mi 의 아이템을 내 가방으로
func _take_back(id: String) -> void:
	var why := Game.can_take(id)
	if why != "":
		world.log_msg(why, Color(1, 0.5, 0.45))
		return
	var mi := who
	Game.as_merc(mi, func():
		Game.inv.erase(id)
		Game.rewear())
	if mi < world.mercs.size():
		world.mercs[mi].calc()
	Game.take(id)
	world.player.calc()
	Sfx.play("ui_click")
	world.log_msg("용병 %s에게서 %s을(를) 돌려받았습니다." % [DB.heroes[Game.mercs[mi].h].name, DB.items[id].n], GOLD)
	refresh()


## 업그레이드했을 때 올려놓는 칸에서 번쩍
func flash_up() -> void:
	var t := ColorRect.new()
	t.color = Color(1, 0.9, 0.6, 0.85)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size = Vector2(92, 92)
	add_child(t)
	t.global_position = _sc.global_position + Vector2(6, 28 + (_body.get_child(0).size.y + 8 if _body.get_child_count() > 1 else 0.0) - _sc.scroll_vertical)
	t.pivot_offset = t.size / 2.0
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel()
	tw.tween_property(t, "scale", Vector2(1.7, 1.7), 0.35).set_ease(Tween.EASE_OUT)
	tw.tween_property(t, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(t.queue_free)


# ------------------------------------------------------------------ 그리기
## 상점이 열린 동안 돈·마법의 돌·물약이 바뀌면 (멀티에서 몹을 잡거나, 테스트 서버 버튼) 화면을 다시 그려요
var _seen: Array = []
func _process(_dt: float) -> void:
	if not visible or world == null or world.player == null:
		return
	var p: Player = world.player
	if [p.gold, p.stones, p.pots[0], p.pots[1]] != _seen:
		refresh()


func refresh() -> void:
	var p: Player = world.player
	_seen = [p.gold, p.stones, p.pots[0], p.pots[1]]
	if who >= Game.mercs.size():
		who = -1
	_money.text = "%d G    마법의 돌 %d    " % [p.gold, p.stones]
	if who >= 0:
		_money.text = "%s 용병 %d G  ·  나 %d G    " % [DB.heroes[Game.mercs[who].h].name, _mgold(who), p.gold]
	for c in _tabs.get_children():
		c.queue_free()
	for q in [_tabs, _info, _inv_row]:
		q.visible = not up_only()
	if up_only():
		for c in _body.get_children():
			_body.remove_child(c)
			c.queue_free()
		_sc.custom_minimum_size.y = 470 if not Fit.tall else 860
		_who_row()
		var uw = preload("res://scripts/up_win.gd").new()
		uw.setup(self)
		_body.add_child(uw)
		_stat_line(p)
		return
	var tabs: Array = TABS
	if no_buy():
		tabs = [["sell", "팔기"]] + TABS.filter(func(q): return not str(q[0]).begins_with("t"))
		if tab.begins_with("t"):
			tab = "sell"
	elif tab == "sell":
		tab = "t1"
	for t in tabs:
		var b := Button.new()
		b.text = "  %s  " % t[1]
		b.toggle_mode = true
		b.button_pressed = tab == t[0]
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", 18 if Game.touch else 16)
		b.custom_minimum_size = Vector2(Game.th(0, 76), Game.th(0))
		if t[0] == "merc" and world.merc_tip():   # 아직 용병이 없는 처음 하는 사람: 눈에 띄게
			b.text = "  용병 !  "
			b.add_theme_color_override("font_color", Color(1, 0.62, 0.3))
			b.add_theme_color_override("font_pressed_color", Color(1, 0.62, 0.3))
		b.pressed.connect(func(): tab = t[0]; _armed = ""; _info.text = ""; refresh())
		_tabs.add_child(b)
	var help := _lbl("   " + str(TAB_HELP.get(tab, "")), 13, Color(0.78, 0.74, 0.66), font_r)
	help.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tabs.add_child(help)
	for c in _body.get_children():
		c.queue_free()
	match tab:
		"sell": _sell_tab()
		"util": _util_tab(p)
		"skill": _skill_tab(p)
		"merc": _merc_tab(p)
		_: _item_tab(p)
	_inv(p)
	_stat_line(p)


## 능력치 줄: 체력 · 마나 · 공격력 · 주문력 · 방어력 · 공격 속도 · 치명타 · 스킬 가속 · 생명력 흡수 · 이동 속도
const SHOP_STATS := [["hp", "체력", "%d"], ["mp", "마나", "%d"], ["ad", "공격력", "%.1f"], ["ap", "주문력", "%.1f"], ["ar", "방어력", "%.1f"],
	["as", "공격 속도", "%.2f"], ["cr", "치명타", "%%"], ["ha", "재사용 대기시간 감소", "%%"], ["ls", "생명력 흡수", "%%"], ["spd", "이동 속도", "%d"]]
func _stat_line(p: Player) -> void:
	var st: Dictionary = p.stats
	var who_n := "내 능력치"
	if who >= 0 and who < world.mercs.size() and is_instance_valid(world.mercs[who]):
		st = world.mercs[who].stats
		who_n = "%s 용병 능력치" % DB.heroes[Game.mercs[who].h].name
	var parts: Array = []
	for r in SHOP_STATS:
		var v := float(st.get(r[0], 0.0))
		var s: String = ("%d%%" % roundi(v * 100)) if r[2] == "%%" else (r[2] % v)
		parts.append("[color=#9c958a]%s[/color] [b]%s[/b]" % [r[1], s])
	_stat_lbl.text = "[color=#f2c14e][b]%s[/b][/color]   %s" % [who_n, "   ".join(parts)]


func _mgold(i: int) -> int:
	return int(float(Game.mercs[i].get("gold", 0.0)))


## 아이템 탭 위: 누구 아이템을 살지 고르기 (용병이 있을 때만)
func _who_row() -> void:
	if Game.mercs.is_empty() or Net.online:
		who = -1
		return
	var row := Fit.row(6)
	row.add_child(_lbl("업그레이드할 대상  " if up_only() else ("누구 아이템  " if no_buy() else "구매할 대상  "), 15, GOLD, font))
	for i in range(-1, Game.mercs.size()):
		var b := Button.new()
		b.toggle_mode = true
		b.button_pressed = who == i
		b.text = "  나 (%dG)  " % world.player.gold if i < 0 else "  용병 %s (%dG)  " % [DB.heroes[Game.mercs[i].h].name, _mgold(i)]
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", 15)
		b.custom_minimum_size.y = Game.th(0, 44)
		b.pressed.connect(func():
			who = i
			_armed = ""
			_sell_pending = ""
			refresh())
		row.add_child(b)
	if who >= 0 and not no_buy():
		row.add_child(_lbl("  용병은 자기 골드로 %s 마법의 돌이 필요 없습니다" % ("올리며" if up_only() else "구매하며"), 13, Color(0.56, 0.89, 1), font_r))
	_body.add_child(row)


## 아이템 탭 (일반 · 레어 · 전설 · 신화): 롤 상점처럼 왼쪽은 아이템 칸, 오른쪽은 고른 아이템의 조합식
## 칸을 누르면 오른쪽에 조합식이 나오고, 오른쪽 '구매' 버튼이나 칸 오른쪽 클릭으로 사요
func _item_tab(p: Player) -> void:
	_who_row()
	var t := int(tab.substr(1))
	if sel != "" and (not DB.items.has(sel)):
		sel = ""
		tree_id = ""
	var row := Fit.flip(12)
	_body.add_child(row)
	var f := func():
		row.add_child(_item_grid(t, p.gold if who < 0 else _mgold(who), p.stones if who < 0 else 99999))
		row.add_child(_detail(p.gold if who < 0 else _mgold(who), p.stones if who < 0 else 99999))
	if who >= 0:
		Game.as_merc(who, f)
	else:
		f.call()


## 왼쪽: 이 등급 아이템을 공격 · 주문력 · 방어로 묶어서 한 줄에 8칸
func _item_grid(t: int, gold: int, stones: int) -> Control:
	var v := VBoxContainer.new()
	Fit.msize(v, Vector2(540, 0), Vector2(500, 0))
	v.add_theme_constant_override("separation", 4)
	var any := false
	for cat in [["atk", "공격"], ["ap", "주문력"], ["def", "방어"]]:
		var ids: Array = []
		for id in DB.items:
			if int(DB.items[id].t) == t and str(DB.items[id].get("cat", "")) == cat[0]:
				ids.append(id)
		if ids.is_empty():
			continue
		any = true
		v.add_child(_lbl(cat[1], 14, Color(0.8, 0.74, 0.62), font))
		var grid := GridContainer.new()
		Fit.cols(grid, 8, 7)
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 4)
		for id in ids:
			grid.add_child(_item_cell(id, Game.buy_plan(id), Game.can_buy(id, gold, stones)))
		v.add_child(grid)
	if not any:
		v.add_child(_lbl("아직 %s 아이템이 없습니다." % TIER_N[t], 16, Color(0.6, 0.6, 0.6), font_r))
	return v


## 아이템 칸 (그림 + 지금 사면 드는 골드). bp = Game.buy_plan, why = 못 사는 이유
func _item_cell(id: String, bp: Dictionary, why: String) -> Button:
	var it: Dictionary = DB.items[id]
	var b := Button.new()
	b.custom_minimum_size = Vector2(63, 72)
	b.focus_mode = Control.FOCUS_NONE
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 3
	v.add_theme_constant_override("separation", 1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var tr := TextureRect.new()
	tr.texture = DB.item_icon(id)
	tr.custom_minimum_size = Vector2(46, 46)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tr)
	var pl := _lbl("%d" % int(bp.gold), 13, GOLD if why == "" else Color(0.62, 0.5, 0.45), font)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(pl)
	var n_have: int = Game.inv.count(id)
	if n_have > 0:   # 가진 개수: 그림 오른쪽 위
		var nl := _lbl("×%d" % n_have, 12, Color.WHITE, font)
		nl.position = Vector2(40, 0)
		nl.add_theme_color_override("font_outline_color", Color.BLACK)
		nl.add_theme_constant_override("outline_size", 4)
		b.add_child(nl)
	if why != "":
		tr.modulate = Color(0.6, 0.6, 0.6)
	if id == sel:
		_edge(b, GOLD)
	elif n_have > 0:
		_edge(b, Color(0.55, 0.45, 0.3))
	var info := _item_info(id, bp, why)
	b.mouse_entered.connect(func(): _info.text = info)
	b.pressed.connect(func(): _select(id))
	b.gui_input.connect(func(ev: InputEvent):   # 오른쪽 클릭 · 두 번 클릭: 바로 사요
		if ev is InputEventMouseButton and ev.pressed and (ev.button_index == MOUSE_BUTTON_RIGHT or (ev.button_index == MOUSE_BUTTON_LEFT and ev.double_click)):
			_try_buy(id))
	return b


func _select(id: String) -> void:
	sel = id
	tree_id = id
	_from_inv = false
	_sell_pending = ""
	refresh()


## 조합도 안의 칸을 누름: 조합도는 그대로 두고, 설명·구매만 그 아이템으로 (맨 위를 누르면 원래대로)
func _focus(id: String) -> void:
	sel = id
	_from_inv = false
	_sell_pending = ""
	refresh()


## 이 아이템(root)의 조합도 안에 id 가 들어 있는지
func _in_tree(root: String, id: String) -> bool:
	if root == id:
		return true
	for c in Game.recipe(root):
		if _in_tree(str(c), id):
			return true
	return false


## 오른쪽: 고른 아이템 이름·효과, 조합식(나무 모양), 이걸로 만드는 아이템, 구매 버튼
func _detail(gold: int, stones: int) -> Control:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.085, 0.07, 0.95)
	sb.border_color = EDGE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(10)
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(390, 360 if not no_buy() else 210)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	if sel == "":
		var l := _lbl("아이템을 누르면\n여기에 조합식이 보입니다.\n\n%s\n아래 내 아이템을 누르면 하위·상위 아이템이 보입니다." % ("같은 칸을 두 번 누르면 바로 구매합니다." if Game.touch else "두 번 클릭하거나 오른쪽 클릭하면 바로 구매합니다."), 15, Color(0.65, 0.62, 0.55), font_r)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.add_child(l)
		return pc
	var it: Dictionary = DB.items[sel]
	var t := int(it.t)
	# 이름 줄
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	var ic := TextureRect.new()
	ic.texture = DB.item_icon(sel)
	ic.custom_minimum_size = Vector2(52, 52)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	h.add_child(ic)
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 0)
	h.add_child(nv)
	nv.add_child(_lbl(str(it.n), 18, TIER_C[t], font))
	nv.add_child(_lbl("%s 아이템" % TIER_N[t], 13, Color(0.65, 0.62, 0.55), font_r))
	var st := _lbl(_stats_text(it.get("s", {})), 15, Color(0.6, 0.9, 0.6), font)
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(st)
	if it.has("my"):   # 신화 고유 효과
		var ml := _lbl(str(it.my), 14, Color(1, 0.76, 0.3), font_r)
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ml.custom_minimum_size = Vector2(360, 0)
		v.add_child(ml)
	# 조합식: 기준 아이템(tree_id)의 조합도. 그 안의 재료를 골랐으면 조합도는 그대로, 고른 칸만 밝게
	if tree_id == "" or not DB.items.has(tree_id) or not _in_tree(tree_id, sel):
		tree_id = sel
	if not Game.recipe(tree_id).is_empty() and not no_buy():
		var cc := CenterContainer.new()
		cc.add_child(_tree(tree_id))
		v.add_child(cc)
	var r: Dictionary = Game.recipe(sel)
	if not r.is_empty() and not no_buy():
		var cost := "조합비 %dG" % Game.price(sel)
		if Game.STONE_COST[t] > 0 and who < 0:
			cost += " · 마법의 돌 %d" % Game.STONE_COST[t]
			var all_s := int(Game.buy_plan(sel).stones)
			if all_s > int(Game.STONE_COST[t]):   # 아직 없는 중간 재료를 만드는 돌까지 (안 적으면 3개만 있으면 되는 줄 알아요)
				cost += " (없는 재료까지 모두 %d개)" % all_s
		cost += "   (전부 새로 사면 %dG)" % Game.full_cost(sel)
		v.add_child(_lbl(cost, 13, Color(0.78, 0.74, 0.66), font_r))
	# 이걸로 만들 수 있는 아이템
	var ups: Array = []
	for k in DB.items:
		if Game.recipe(k).has(sel):
			ups.append(k)
	if not ups.is_empty() and no_buy():
		var ul := _lbl("업그레이드하면: " + " · ".join(ups.map(func(q): return str(DB.items[q].n))), 14, Color(0.62, 0.8, 0.95), font_r)
		ul.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(ul)
	elif not ups.is_empty():
		v.add_child(_lbl("이걸로 만들 수 있는 아이템", 14, Color(0.8, 0.74, 0.62), font))
		var uf := HFlowContainer.new()
		uf.add_theme_constant_override("h_separation", 4)
		uf.add_theme_constant_override("v_separation", 4)
		for k in ups:
			uf.add_child(_mini_btn(k, 34, false, false))
		v.add_child(uf)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)
	# 구매
	var bp := Game.buy_plan(sel)
	var why := Game.can_buy(sel, gold, stones)
	var u: Array = bp.used
	var buy := Button.new()
	buy.text = "구매  %dG%s%s" % [int(bp.gold), "  · 돌 %d" % int(bp.stones) if int(bp.stones) > 0 and who < 0 else "", "   (가진 재료 %d개 사용)" % u.size() if u.size() > 0 else ""]
	if why != "":
		buy.text = "%s  (%s)" % [why, _need(bp, stones)]
		buy.disabled = true
	buy.custom_minimum_size = Vector2(0, 40)
	buy.add_theme_font_override("font", font)
	buy.add_theme_font_size_override("font_size", 16)
	var id := sel
	buy.pressed.connect(func(): _try_buy(id))
	if no_buy():
		buy.free()
		if who >= 0:
			var back := Button.new()
			back.text = "내 가방으로 돌려받기"
			back.custom_minimum_size = Vector2(0, maxf(38, Game.th(38)))
			back.add_theme_font_override("font", font)
			back.add_theme_font_size_override("font_size", 15)
			back.pressed.connect(func(): _take_back(id))
			v.add_child(back)
	else:
		v.add_child(buy)
	var inv: Array = Game.inv if who < 0 else Game.mercs[who].get("inv", [])
	if _from_inv and inv.has(id):   # 아이템 바에서 고른 아이템: 판매 (두 번 눌러 확인)
		var sell := Button.new()
		sell.text = ("한 번 더 누르면 판매 (+%dG)" if _sell_pending == id else "판매  +%dG") % Game.sell_value(id)
		sell.custom_minimum_size = Vector2(0, 34)
		sell.add_theme_font_override("font", font)
		sell.add_theme_font_size_override("font_size", 15)
		sell.add_theme_color_override("font_color", Color(1, 0.6, 0.5))
		sell.pressed.connect(func():
			if _sell_pending != id:
				_sell_pending = id
				refresh()
				return
			_sell_inv(id)
			_from_inv = Game.inv.has(id) if who < 0 else Game.mercs[who].get("inv", []).has(id))
		v.add_child(sell)
	return pc


## 작은 아이템 그림 버튼 (누르면 그 아이템을 골라요). own = 이미 가진 재료(금색 테두리), dim = 안 사도 되는 재료
func _mini_btn(id: String, sz: int, own: bool, dim: bool, in_tree := false) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(sz + 4, sz + 4)
	b.focus_mode = Control.FOCUS_NONE
	b.icon = DB.item_icon(id)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if own:
		_edge(b, GOLD)
	if dim:
		b.modulate = Color(1, 1, 1, 0.35)
	if in_tree and id == sel:   # 조합도에서 지금 고른 칸: 밝은 하늘색 굵은 테두리
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.16, 0.22, 0.28)
		sb.border_color = Color(0.55, 0.9, 1)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(4)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.modulate = Color.WHITE
	b.mouse_entered.connect(func(): _info.text = "[b]%s[/b]   %s" % [DB.items[id].n, _stats_text(DB.items[id].get("s", {}))])
	b.pressed.connect(func(): _focus(id) if in_tree else _select(id))
	b.gui_input.connect(func(ev: InputEvent):   # 두 번 클릭: 바로 사요
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and ev.double_click:
			_try_buy(id))
	return b


## 조합식 나무: 위에 완성 아이템, 아래에 재료 (재료의 재료도 한 층 더). 가진 재료는 금색, 그 아래는 흐리게
const TREE_SZ := [40, 34, 28]
const TREE_GAP := 12


func _tsz(d: int) -> int:
	return TREE_SZ[mini(d, 2)]


func _tree_w(id: String, d: int) -> float:
	var r := Game.recipe(id)
	var own := float(_tsz(d) + 14)
	if r.is_empty():
		return own
	var s := 0.0
	for c in r:
		s += _tree_w(str(c), d + 1) * int(r[c])
	return maxf(own, s)


func _tree_y(d: int) -> float:
	var y := 0.0
	for k in d:
		y += _tsz(k) + 4 + 16 + TREE_GAP
	return y


func _tree(id: String) -> Control:
	var root := Control.new()
	var lines: Array = []
	var pool: Array = Game.inv.duplicate()
	var w := _tree_w(id, 0)
	var hb := _tree_place(root, id, 0, 0.0, w, pool, true, false, false, lines)
	root.custom_minimum_size = Vector2(w, hb)
	root.draw.connect(func():
		for l in lines:
			root.draw_polyline(l, Color(0.75, 0.62, 0.4, 0.9), 2.0))
	return root


## own = 이 재료를 이미 가졌어요 (부모가 정해 줘요: 바로 아래 재료부터 먼저 칸에서 찾아요 — Game._plan 과 같은 순서)
func _tree_place(root: Control, id: String, d: int, x: float, w: float, pool: Array, top: bool, own: bool, dim: bool, lines: Array) -> float:
	var sz := _tsz(d)
	var cx := x + w / 2.0
	var y := _tree_y(d)
	var b := _mini_btn(id, sz, own, dim, true)
	b.position = Vector2(cx - (sz + 4) / 2.0, y)
	root.add_child(b)
	var pt := "조합 %d" % Game.price(id) if top and not Game.recipe(id).is_empty() else ("보유" if own else "%d" % Game.full_cost(id))
	var pl := _lbl(pt, 12, GOLD if own else Color(0.85, 0.8, 0.7), font)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl.custom_minimum_size = Vector2(sz + 30, 0)
	pl.position = Vector2(cx - (sz + 30) / 2.0, y + sz + 4)
	root.add_child(pl)
	var bottom := y + sz + 4 + 16
	var r := Game.recipe(id)
	if r.is_empty():
		return bottom
	var kids: Array = []
	for c in r:
		for k in int(r[c]):
			kids.append(str(c))
	var owned: Array = []   # 아이마다 가졌는지: 먼저 바로 아래 재료를 칸에서 빼요
	for c in kids:
		var o: bool = not (dim or own) and c in pool
		if o:
			pool.erase(c)
		owned.append(o)
	var tot := 0.0
	for c in kids:
		tot += _tree_w(c, d + 1)
	var x0 := cx - tot / 2.0
	var pb := bottom
	var ym := pb + TREE_GAP / 2.0 - 2.0
	var yc := _tree_y(d + 1)
	for i in kids.size():
		var c: String = kids[i]
		var cw := _tree_w(c, d + 1)
		var ccx := x0 + cw / 2.0
		lines.append(PackedVector2Array([Vector2(cx, pb - 2), Vector2(cx, ym), Vector2(ccx, ym), Vector2(ccx, yc)]))
		bottom = maxf(bottom, _tree_place(root, c, d + 1, x0, cw, pool, false, owned[i], dim or own, lines))
		x0 += cw
	return bottom


func _cell(icon: Texture2D, title: String, sub: String, title_c: Color, sub_c: Color, w: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(w, 64)
	b.focus_mode = Control.FOCUS_NONE
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 6
	h.offset_top = 4
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	if icon:
		var tr := TextureRect.new()
		tr.texture = icon
		tr.custom_minimum_size = Vector2(54, 54)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(tr)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	v.add_child(_lbl(title, 15, title_c, font))
	v.add_child(_lbl(sub, 13, sub_c, font_r))
	return b


func _edge(b: Button, c: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.2, 0.16, 0.1)
	sb.border_color = c
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)


func _stats_text(st: Dictionary) -> String:
	var out: Array = []
	for k in st:
		if k == "mag":
			continue          # 탄창은 없어진 방식이라 표시 안 해요
		var nm: Array = STAT_N.get(k, [k, 0])
		var v := float(st[k])
		if int(nm[1]) == 1:
			out.append("%s +%d%%" % [nm[0], roundi(v * 100)])
		else:
			out.append("%s +%s" % [nm[0], str(v) if v != floor(v) else str(int(v))])
	return crit_txt(", ".join(out))


## 치명타는 평타에만 터지지만 비전 마법 빌드는 스킬에도 터져요 → 그 빌드에게는 글도 그렇게 보여 줘요 (상점에서는 지금 고른 사람 기준)
func crit_txt(s: String) -> String:
	var b := str(Game.build)
	if visible and who >= 0 and who < Game.mercs.size():
		b = str(Game.mercs[who].b)
	return s.replace("(기본 공격)", "(기본 공격 · 스킬)") if b == "arcane" else s


## 지금 사려면 모두 얼마나 드는지: 1200G · 마법의 돌 4개 (지금 3개)
func _need(bp: Dictionary, have: int) -> String:
	var s := "%dG" % int(bp.gold)
	if who < 0 and int(bp.stones) > 0:
		s += " · 마법의 돌 %d개" % int(bp.stones)
		if have < int(bp.stones):
			s += "(지금 %d개)" % have
	return s


func _item_info(id: String, bp: Dictionary, why: String) -> String:
	var it: Dictionary = DB.items[id]
	var t := int(it.t)
	var s := "[b]%s[/b]  [color=#%s]%s[/color]   %s" % [it.n, TIER_C[t].to_html(false), TIER_N[t], _stats_text(it.get("s", {}))]
	var r: Dictionary = Game.recipe(id)
	if not r.is_empty():
		var parts: Array = []
		for c in r:
			parts.append("%s%s" % [DB.items[c].n, " ×%d" % int(r[c]) if int(r[c]) > 1 else ""])
		s += "\n[color=#c8c0b0]조합: %s + 조합비 %dG%s  (전부 새로 사면 %dG)[/color]" % [" + ".join(parts), Game.price(id), " · 돌 %d" % Game.STONE_COST[t] if Game.STONE_COST[t] > 0 and who < 0 else "", Game.full_cost(id)]
	if why == "":
		var u: Array = bp.used
		s += "\n[color=#ffffff]%s 구매합니다 · %dG%s[/color]" % ["두 번 누르면" if Game.touch else "두 번 클릭하면", int(bp.gold), "  (가진 재료 %d개 사용)" % u.size() if u.size() > 0 else ""]
	else:
		s += "\n[color=#ff7a70]%s · %s 필요[/color]" % [why, _need(bp, world.player.stones)]
	return s


## say = 구매 대신 적을 글 (업그레이드). 샀으면 true
func _try_buy(id: String, say := "") -> bool:
	var p: Player = world.player
	if who >= 0:   # 용병 아이템: 용병 골드로, 마법의 돌 없이
		var i := who
		var why2: String = Game.as_merc(i, func(): return Game.can_buy(id, _mgold(i), 99999))
		if why2 != "":
			world.log_msg(why2, Color(1, 0.5, 0.45))
			return false
		var c2: Array = Game.as_merc(i, func(): return Game.buy(id))
		Sfx.play("buy")
		Game.mercs[i].gold = float(Game.mercs[i].get("gold", 0.0)) - int(c2[0])
		if i < world.mercs.size():
			world.mercs[i].calc()
		world.log_msg("용병 %s: %s" % [DB.heroes[Game.mercs[i].h].name, say if say != "" else "%s 구매!" % DB.items[id].n], Color(0.56, 0.89, 1))
		refresh()
		_cheer(id, DB.heroes[Game.mercs[i].h].name)
		return true
	var why: String = Game.can_buy(id, p.gold, p.stones)
	if why != "":
		world.log_msg(why, Color(1, 0.5, 0.45))
		return false
	var cost: Array = Game.buy(id)
	Sfx.play("buy")
	p.gold -= int(cost[0])
	p.stones -= int(cost[1])
	p.calc()
	world.log_msg(say if say != "" else "%s 구매!" % DB.items[id].n, GOLD)
	refresh()
	_cheer(id)
	return true


## 신화 아이템을 사면 축하 장면 (scripts/cheer.gd). 멀티면 동료에게도 알려 줘요
func _cheer(id: String, merc := "") -> void:
	if int(DB.items[id].t) != 4:
		return
	var fx: CanvasLayer = load("res://scripts/cheer.gd").new()
	world.add_child(fx)
	fx.myth(id, merc)
	if merc == "":
		Net.wev("myth", [id])


## 유틸 · 스킬 · 용병 칸. PC: 마우스를 올리면 설명, 누르면 바로 사요.
## 휴대폰: 올려 볼 수가 없어서 처음 톡은 설명만, 같은 칸을 한 번 더 톡 하면 사요 (이어서 톡 하면 계속 사요)
## why = 지금 못 사는 이유 (없으면 "")
var _armed := ""
func _on_buy(b: Button, key: String, info: Callable, why: String, act: Callable, word := "구매합니다") -> void:
	var tell := func():
		var t: String = info.call()
		if Game.touch:
			t = ("[color=#ff7a70]%s[/color]   " % why if why != "" else "[color=#8ce6ff]한 번 더 누르면 %s[/color]   " % word) + t
		_info.text = t
	b.mouse_entered.connect(tell)
	if Game.touch and _armed == key:   # 지금 고른 칸: 조합도와 같은 하늘색 테두리
		_edge(b, Color(0.55, 0.9, 1))
		tell.call()
	b.pressed.connect(func():
		if Game.touch and _armed != key:
			_armed = key
			refresh()
		else:
			act.call())


## 유틸 탭: 물약, 장화(원정당 1개), 스탯 강화
func _util_tab(p: Player) -> void:
	var r1 := Fit.row(6)
	for i in 2:
		var nm := "체력 물약" if i == 0 else "마나 물약"
		var b := _cell(load("res://art/icons/util/%s.png" % ["pot_hp", "pot_mp"][i]), nm, "%dG · 가진 수 %d" % [Game.POT_COST, p.pots[i]], Color.WHITE, Color.WHITE if p.gold >= Game.POT_COST else Color(1, 0.5, 0.45), 228)
		_on_buy(b, "pot%d" % i, func(): return "[b]%s[/b]   %s" % [nm, "최대 체력 40% 회복 (1 키)" if i == 0 else "최대 마나 50% 회복 (2 키)"], "" if p.gold >= Game.POT_COST else NO_G, func():
			if p.gold >= Game.POT_COST:
				p.gold -= Game.POT_COST
				p.pots[i] += 1
				refresh())
		r1.add_child(b)
	# 마법의 돌 사기: 원정당 3개 (600 → 1000 → 1500G)
	var left := Game.STONE_BUY.size() - Game.stone_buys
	var sp: int = Game.STONE_BUY[Game.stone_buys] if left > 0 else 0
	var sic: Texture2D = load("res://art/icons/util/%s.png" % STONE_ICON) if ResourceLoader.exists("res://art/icons/util/%s.png" % STONE_ICON) else null
	var sb := _cell(sic, "마법의 돌", ("%dG · 남은 %d개" % [sp, left]) if left > 0 else "이번 원정에서 모두 구매했습니다", Color.WHITE, Color.WHITE if left > 0 and p.gold >= sp else Color(1, 0.5, 0.45), 228)
	if left <= 0:
		sb.modulate = Color(0.6, 0.6, 0.6)
	_on_buy(sb, "stone", func(): return "[b]마법의 돌 사기[/b]   원정마다 3개까지 (600G → 1000G → 1500G)", "이번 원정에서 모두 구매했습니다" if left <= 0 else ("" if p.gold >= sp else NO_G), func():
		if Game.stone_buys >= Game.STONE_BUY.size() or p.gold < int(Game.STONE_BUY[Game.stone_buys]):
			return
		p.gold -= int(Game.STONE_BUY[Game.stone_buys])
		Game.stone_buys += 1
		p.stones += 1
		world.log_msg("마법의 돌 구매 (%d / %d)" % [Game.stone_buys, Game.STONE_BUY.size()], STONE)
		refresh())
	r1.add_child(sb)
	_body.add_child(_lbl("물약 · 마법의 돌", 15, GOLD, font))
	_body.add_child(r1)
	# 판매: 물약 30G, 마법의 돌 200G
	_body.add_child(_lbl("판매", 15, GOLD, font))
	var rs := Fit.row(6)
	for i in 3:
		var nm: String = ["체력 물약", "마나 물약", "마법의 돌"][i]
		var have: int = p.pots[i] if i < 2 else p.stones
		var price: int = Game.POT_SELL if i < 2 else Game.STONE_SELL
		var ic: Texture2D = load("res://art/icons/util/%s.png" % ["pot_hp", "pot_mp", STONE_ICON][i]) if i < 2 or ResourceLoader.exists("res://art/icons/util/%s.png" % STONE_ICON) else null
		var b := _cell(ic, nm + " 팔기", "+%dG · 가진 수 %d" % [price, have], Color.WHITE, Color(0.6, 1, 0.6) if have > 0 else Color(0.6, 0.55, 0.5), 228)
		if have <= 0:
			b.modulate = Color(0.6, 0.6, 0.6)
		_on_buy(b, "sell%d" % i, func(): return "[b]%s 팔기[/b]   1개를 %dG에 팝니다" % [nm, price], "" if have > 0 else "가진 것이 없습니다", func():
			if i < 2:
				if p.pots[i] <= 0:
					return
				p.pots[i] -= 1
			else:
				if p.stones <= 0:
					return
				p.stones -= 1
			p.gold += price
			Sfx.play("buy")
			world.log_msg("%s 판매 +%dG" % [nm, price], GOLD)
			refresh(), "판매합니다")
		rs.add_child(b)
	_body.add_child(rs)
	_body.add_child(_lbl("장화 (원정당 1개)", 15, GOLD, font))
	var r2 := Fit.row(6)
	for bt in DB.boots:
		var id := str(bt.id)
		var own := Game.boots == id
		var ok := Game.boots == "" and p.gold >= int(bt.c)
		var b := _cell(load("res://art/icons/boots/%s.png" % id), str(bt.n), "보유" if own else "%dG" % int(bt.c), Color.WHITE, GOLD if own else (Color.WHITE if ok else Color(1, 0.5, 0.45)), 228)
		if own:
			_edge(b, GOLD)
		elif Game.boots != "":
			b.modulate = Color(0.55, 0.55, 0.55)
		_on_buy(b, "boots_" + id, func(): return "[b]%s[/b]   %s%s" % [bt.n, bt.d, "" if Game.boots == "" or own or Game.touch else "\n[color=#ff7a70]장화는 원정당 1개입니다[/color]"], "장착 중" if Game.boots == id else ("장화는 원정당 1개입니다" if Game.boots != "" else ("" if p.gold >= int(bt.c) else NO_G)), func():
			if Game.boots == "" and p.gold >= int(bt.c):
				p.gold -= int(bt.c)
				Game.boots = id
				p.calc()
				refresh())
		r2.add_child(b)
	_body.add_child(r2)
	_body.add_child(_lbl("능력치 강화 (살 때마다 가격 +50G)", 15, GOLD, font))
	var r3 := Fit.row(6)
	for u in DB.supg:
		var k := str(u.id)
		var c: int = Game.sup_cost(k)
		var b := _cell(load("res://art/icons/stat/%s.png" % k), "%s  Lv %d" % [u.n, int(Game.sup[k])], "%dG" % c, Color.WHITE, Color.WHITE if p.gold >= c else Color(1, 0.5, 0.45), 228)
		_on_buy(b, "sup_" + k, func(): return "[b]%s[/b]   %s (지금 %d단계)" % [u.n, u.d, int(Game.sup[k])], "" if p.gold >= c else NO_G, func():
			var cc: int = Game.sup_cost(k)
			if p.gold >= cc:
				p.gold -= cc
				Game.sup[k] = int(Game.sup[k]) + 1
				p.calc()
				refresh())
		r3.add_child(b)
	_body.add_child(r3)


## 스킬 탭: 스킬 연마 (Q·W·E 단계마다 재사용 대기 −0.5초, R −1초, 최대 3단계)
func _skill_tab(p: Player) -> void:
	var br := ""
	for b in DB.branch.get(Game.hero, []):
		if str(b[0]) == p.nbr:
			br = str(b[1]) if b.size() > 1 else p.nbr
	if br != "":
		_body.add_child(_lbl("빌드: %s — 원정 중에는 바꿀 수 없습니다" % br, 14, Color(0.8, 0.75, 0.65), font_r))
	var row := Fit.row(6)
	var keys := ["Q", "W", "E", "R"]
	for i in 4:
		var lvl := int(Game.sk_up[i])
		var k: Dictionary = p.skill_def(i)
		var mx := lvl >= 3
		var g: int = 0 if mx else Game.MODC_G[i][lvl]
		var s: int = 0 if mx else Game.MODC_S[i][lvl]
		var ok: bool = not mx and p.gold >= g and p.stones >= s
		var sub := "최대 단계" if mx else "%dG · 마법의 돌 %d" % [g, s]
		var b := _cell(world.hud._icons[i] if world.hud._icons.size() > i else null, "%s %s  %d/3" % [keys[i], k.n, lvl], sub, Color.WHITE, GOLD if mx else (Color.WHITE if ok else Color(1, 0.5, 0.45)), 228)
		var red := "1초" if i == 3 else "0.5초"
		_on_buy(b, "sk%d" % i, func(): return "[b]%s 연마[/b]   단계마다 재사용 대기시간 -%s (지금 %.1f초)" % [k.n, red, p.skill_cd(i)], "최대 단계입니다" if mx else ("" if ok else "골드나 마법의 돌이 부족합니다"), func():
			var l2 := int(Game.sk_up[i])
			if l2 >= 3:
				return
			var gg: int = Game.MODC_G[i][l2]
			var ss: int = Game.MODC_S[i][l2]
			if p.gold >= gg and p.stones >= ss:
				p.gold -= gg
				p.stones -= ss
				Game.sk_up[i] = l2 + 1
				refresh()
			else:
				world.log_msg("골드나 마법의 돌이 부족합니다", Color(1, 0.5, 0.45)), "연마합니다")
		row.add_child(b)
	_body.add_child(row)


## 내 아이템 칸 (n / 칸 수). 누르면 판매 확인 → 한 번 더 누르면 판매
func _inv(p: Player) -> void:
	for c in _inv_row.get_children():
		c.queue_free()
	var mi := who
	var inv: Array = Game.inv if mi < 0 else Game.mercs[mi].get("inv", [])
	_inv_row.add_child(_lbl(("내 아이템 %d/%d" if mi < 0 else "용병 아이템 %d/%d") % [inv.size(), Game.inv_cap(mi >= 0)], 14, GOLD if mi < 0 else Color(0.56, 0.89, 1), font))
	var cap := Game.inv_cap(mi >= 0)
	var ab := Game.mode == "abyss" and mi < 0   # 어비스 원정: 앞 6칸은 장착, 나머지는 가방
	_inv_row.add_theme_constant_override("separation", 3 if ab else 6)
	var cs := (58 if not ab else (43 if cap <= 20 else 1000 / cap - 4))
	for k in maxi(cap, inv.size()) if ab else cap:
		if ab and k == Game.EQ_MAX:
			_inv_row.add_child(_lbl(" 가방", 13, Color(0.76, 0.72, 0.64), font))
		var b := Button.new()
		b.custom_minimum_size = Vector2(cs, cs)
		if ab and k < Game.EQ_MAX:
			_edge(b, Color(0.62, 0.5, 0.28))
		b.focus_mode = Control.FOCUS_NONE
		if k < inv.size():
			var id: String = inv[k]
			b.icon = DB.item_icon(id)
			b.expand_icon = true
			if sel == id and _from_inv:
				_edge(b, GOLD)
			b.mouse_entered.connect(func(): _info.text = "[b]%s[/b]   %s\n[color=#c8b896]누르면 하위·상위 아이템을 보여 줍니다 (판매는 오른쪽 판매 버튼)[/color]" % [DB.items[id].n, _stats_text(DB.items[id].get("s", {}))])
			b.pressed.connect(func(): _pick_inv(id))
		_inv_row.add_child(b)


## 아이템 바에서 고르기 (롤처럼): 그 아이템 등급 탭으로 가서 오른쪽에 조합식(하위)과 이걸로 만드는 아이템(상위)을 보여 줘요
func _pick_inv(id: String) -> void:
	var t := int(DB.items[id].t)
	if no_buy():
		tab = "sell"
	elif t >= 1 and t <= 3:
		tab = "t%d" % t
	elif not tab.begins_with("t"):
		tab = "t1"
	sel = id
	tree_id = id
	_from_inv = true
	_sell_pending = ""
	refresh()


## 가진 아이템 1개 판매 (나 또는 지금 고른 용병)
func _sell_inv(id: String) -> void:
	var p: Player = world.player
	var mi := who
	_sell_pending = ""
	if mi >= 0:   # 용병 아이템 판매: 골드는 용병에게
		var mv: int = Game.as_merc(mi, func(): return Game.sell(id))
		Game.mercs[mi].gold = float(Game.mercs[mi].get("gold", 0.0)) + mv
		if mi < world.mercs.size():
			world.mercs[mi].calc()
		world.log_msg("용병 %s 판매 +%dG" % [DB.items[id].n, mv], Color(0.56, 0.89, 1))
	else:
		var v: int = Game.sell(id)
		p.gold += v
		p.calc()
		world.log_msg("%s 판매 +%dG" % [DB.items[id].n, v], GOLD)
	refresh()


## 용병 탭: 최대 3명, 한 명에 60G. 마을에서만 고용 (웹판 mercHire). 영웅마다 용병 빌드 2가지.
func _merc_tab(p: Player) -> void:
	if Net.online:
		_body.add_child(_lbl("멀티플레이에서는 용병을 쓰지 않습니다. 친구와 함께 싸우세요.", 15, GOLD, font))
		return
	var n: int = Game.mercs.size()
	_body.add_child(_lbl("내 용병 (%d/%d)   쓰러지면 다음 맵에서 체력 50%%로 되살아납니다" % [n, Game.MERC_MAX], 15, GOLD, font))
	var r1 := Fit.row(6)
	if n == 0:
		r1.add_child(_lbl("아직 용병이 없습니다. 아래에서 고용하세요.", 14, Color(0.7, 0.66, 0.6), font_r))
	else:
		var sb := Button.new()
		sb.text = "스킬 설정"
		sb.custom_minimum_size = Vector2(110, Game.th(40))
		sb.add_theme_font_override("font", font)
		sb.mouse_entered.connect(func(): _info.text = "[b]스킬 설정[/b]   용병이 어떤 스킬을, 누구에게, 언제 쓸지 직접 정합니다.")
		sb.pressed.connect(func(): world.hud.mset.open(0))
		r1.add_child(sb)
	for i in n:
		var d: Dictionary = Game.mercs[i]
		var bd: Dictionary = DB.mb[d.h][int(d.b)]
		var m: Merc = world.mercs[i] if i < world.mercs.size() else null
		var st := "쓰러짐" if m and m.dead else ("체력 %d/%d · 마나 %d" % [int(m.hp), int(m.stats.hp), int(m.stats.mp)] if m else "")
		st += "  ·  %dG · 아이템 %d" % [_mgold(i), d.get("inv", []).size()]
		var conf := _fire_pending == i
		var b := _cell(_hero_icon(str(d.h)), "%s · %s" % [DB.heroes[d.h].name, bd.n], "한 번 더 누르면 해고" if conf else st + "   (누르면 해고)", Color(0.56, 0.89, 1), Color(1, 0.5, 0.45) if conf else Color.WHITE, 300)
		b.mouse_entered.connect(func(): _info.text = "[b]%s 용병 · %s[/b]   %s" % [DB.heroes[d.h].name, bd.n, bd.d])
		b.pressed.connect(func():
			if _fire_pending != i:
				_fire_pending = i
			else:
				_fire_pending = -1
				_fire(i)
			refresh())
		r1.add_child(b)
	_body.add_child(r1)
	var can: bool = (world.in_town or Game.tut or Practice.on()) and n < Game.MERC_MAX and p.gold >= Game.MERC_COST
	_body.add_child(_lbl("고용하기  %dG  (%dG를 들고 옵니다 · 아이템 탭에서 용병 것도 살 수 있습니다)%s" % [Game.MERC_COST, Game.MERC_GOLD0, "" if world.in_town else ("   (튜토리얼에서만 필드 고용 가능)" if Game.tut else "   (마을에서만 고용할 수 있습니다)")], 15, GOLD, font))
	var g := GridContainer.new()
	Fit.cols(g, 4, 2)
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	for h in DB.heroes.keys():
		for bi in DB.mb.get(h, []).size():
			var bd: Dictionary = DB.mb[h][bi]
			var b := _cell(_hero_icon(h), "%s · %s" % [DB.heroes[h].name, bd.n], "%dG" % Game.MERC_COST, Color.WHITE, Color.WHITE if can else Color(1, 0.5, 0.45), 228)
			if not can:
				b.modulate = Color(0.7, 0.7, 0.7)
			var why := "용병은 %d명까지 고용할 수 있습니다" % Game.MERC_MAX if n >= Game.MERC_MAX else ("" if can else (NO_G if p.gold < Game.MERC_COST else "용병은 마을에서만 고용할 수 있습니다"))
			_on_buy(b, "merc_%s%d" % [h, bi], func(): return "[b]%s 용병 · %s[/b]   %s" % [DB.heroes[h].name, bd.n, bd.d], why, func():
				if (world.in_town or Game.tut or Practice.on()) and Game.mercs.size() < Game.MERC_MAX and p.gold >= Game.MERC_COST:
					p.gold -= Game.MERC_COST
					Game.mercs.append({"h": h, "b": bi, "hpf": 1.0, "dead": false, "gold": float(Game.MERC_GOLD0), "inv": [], "myth": ""})
					var m: Merc = world.add_merc_node(Game.mercs.size() - 1)
					FX.burst(world.fx_layer, m.position, Color(0.56, 0.89, 1), 20, 180)
					world.log_msg("%s 용병을 고용했습니다." % DB.heroes[h].name, Color(0.56, 0.89, 1))
					refresh(), "고용합니다")
			g.add_child(b)
	_body.add_child(g)


func _fire(i: int) -> void:
	if i >= Game.mercs.size():
		return
	who = -1
	world.log_msg("%s 용병을 해고했습니다." % DB.heroes[Game.mercs[i].h].name, Color(0.8, 0.7, 0.6))
	Game.mercs.remove_at(i)
	if i < world.mercs.size():
		var m: Merc = world.mercs[i]
		for pt in m.pets:
			if is_instance_valid(pt):
				pt.queue_free()
		m.queue_free()
		world.mercs.remove_at(i)
	for k in world.mercs.size():
		world.mercs[k].slot = k


func _hero_icon(h: String) -> Texture2D:
	var a := "res://art/icons/skill/%s_q.png" % h
	return DB.tex(a) if ResourceLoader.exists(a) else null
