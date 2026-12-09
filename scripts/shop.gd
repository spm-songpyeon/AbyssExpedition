class_name Shop
extends Control
## 대장간 상점 창 (웹판 #shop · docs/town-smith-meta.md D-2)
## 탭: 공격 · 주문력 · 방어 · 유틸 · 스킬 · 용병  (칭호 탭은 그 기능을 만들 때 추가)
## 아래: 내 아이템 칸 — 누르면 판매 확인, 한 번 더 누르면 판매(계열에 쓴 골드의 60%)

const GOLD := Color(0.95, 0.76, 0.31)
const STONE := Color(0.56, 0.89, 1)
const EDGE := Color(0.55, 0.45, 0.3, 0.9)
const TABS := [["atk", "공격"], ["ap", "주문력"], ["def", "방어"], ["util", "유틸"], ["skill", "스킬"], ["merc", "용병"]]
const TIER_N := ["", "기본", "강화", "전설", "신화"]
const TIER_C := [Color.WHITE, Color(0.78, 0.68, 0.55), Color(0.8, 0.85, 0.92), Color(1, 0.82, 0.35), Color(1, 0.55, 0.25)]
const STAT_N := {
	"ad": ["공격력", 0], "ap": ["주문력", 0], "ar": ["방어력", 0], "hp": ["최대 체력", 0], "mp": ["최대 마나", 0],
	"cr": ["치명타 확률", 1], "cdm": ["치명타 피해", 1], "ls": ["생명력 흡수", 1], "th": ["받은 피해 반사", 1],
	"as": ["공격 속도", 1], "ha": ["스킬 가속", 1], "mr": ["마나 재생/초", 0], "rg": ["체력 재생/초", 0],
	"cs": ["시전 속도", 1], "apm": ["주문력", 1], "bd": ["엘리트·보스 피해", 1],
	"pet": ["소환물 피해", 1], "ally": ["아군 회복·보호", 1],
}

var world: Node
var font: Font
var font_r: Font
var tab := "atk"
var _body: VBoxContainer
var _tabs: HBoxContainer
var _money: Label
var _info: RichTextLabel
var _inv_row: HBoxContainer
var _sell_pending := ""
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
	dim.color = Color(0, 0, 0, 0.3)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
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
	pc.custom_minimum_size = Vector2(980, 600)
	center.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pc.add_child(v)
	# 제목 줄
	var top := HBoxContainer.new()
	v.add_child(top)
	top.add_child(_lbl("원정대 대장간", 24, GOLD, font, true))
	_money = _lbl("", 17, Color.WHITE, font)
	top.add_child(_money)
	var close := Button.new()
	close.text = "닫기 (Esc)"
	close.add_theme_font_override("font", font)
	close.pressed.connect(close_shop)
	top.add_child(close)
	# 탭
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	v.add_child(_tabs)
	# 내용 (스크롤)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 330)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_body)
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
	# 내 아이템 칸
	_inv_row = HBoxContainer.new()
	_inv_row.add_theme_constant_override("separation", 6)
	v.add_child(_inv_row)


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
	visible = true
	refresh()


func close_shop() -> void:
	visible = false


func _unhandled_key_input(ev: InputEvent) -> void:
	if visible and ev.is_action_pressed("pause"):
		close_shop()
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ 그리기
func refresh() -> void:
	var p: Player = world.player
	if who >= Game.mercs.size():
		who = -1
	_money.text = "%d G    마법의 돌 %d    " % [p.gold, p.stones]
	if who >= 0:
		_money.text = "%s 용병 %d G  ·  나 %d G    " % [DB.heroes[Game.mercs[who].h].name, _mgold(who), p.gold]
	for c in _tabs.get_children():
		c.queue_free()
	for t in TABS:
		var b := Button.new()
		b.text = "  %s  " % t[1]
		b.toggle_mode = true
		b.button_pressed = tab == t[0]
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(func(): tab = t[0]; _info.text = ""; refresh())
		_tabs.add_child(b)
	for c in _body.get_children():
		c.queue_free()
	match tab:
		"util": _util_tab(p)
		"skill": _skill_tab(p)
		"merc": _merc_tab(p)
		_: _item_tab(p)
	_inv(p)


func _mgold(i: int) -> int:
	return int(float(Game.mercs[i].get("gold", 0.0)))


## 아이템 탭 위: 누구 아이템을 살지 고르기 (용병이 있을 때만)
func _who_row() -> void:
	if Game.mercs.is_empty() or Net.online:
		who = -1
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(_lbl("누구 것을 살까요?  ", 15, GOLD, font))
	for i in range(-1, Game.mercs.size()):
		var b := Button.new()
		b.toggle_mode = true
		b.button_pressed = who == i
		b.text = "  나 (%dG)  " % world.player.gold if i < 0 else "  용병 %s (%dG)  " % [DB.heroes[Game.mercs[i].h].name, _mgold(i)]
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(func():
			who = i
			_sell_pending = ""
			refresh())
		row.add_child(b)
	if who >= 0:
		row.add_child(_lbl("  용병은 자기 골드로 사고, 마법의 돌은 안 들어요", 13, Color(0.56, 0.89, 1), font_r))
	_body.add_child(row)


## 공격·주문력·방어 탭: 1단계 아이템마다 한 줄 (기본 → 강화 → 전설 → 신화)
func _item_tab(p: Player) -> void:
	_who_row()
	if who >= 0:
		Game.as_merc(who, func(): _item_rows(_mgold(who), 99999))
	else:
		_item_rows(p.gold, p.stones)


func _item_rows(gold: int, stones: int) -> void:
	for id in DB.items:
		var it: Dictionary = DB.items[id]
		if int(it.t) != 1 or str(it.get("cat", "")) != tab:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var line: Array = Game.line_of(id)
		var have := Game.owned_in_line(id)
		var have_t := int(DB.items[have].t) if have != "" else 0
		for x in line:
			var xt := int(DB.items[x].t)
			var state := ""
			var why: String = Game.can_buy(x, gold, stones)
			if x == have:
				state = "own"
			elif xt < have_t:
				state = "done"
			elif why == "":
				state = "buy"
			elif xt == have_t + 1:
				state = "next"
			else:
				state = "lock"
			row.add_child(_item_cell(x, state, why))
		_body.add_child(row)


func _item_cell(id: String, state: String, why: String) -> Button:
	var it: Dictionary = DB.items[id]
	var t := int(it.t)
	var sub := "%dG" % Game.price(id)
	if Game.STONE_COST[t] > 0 and who < 0:
		sub += " · 마법의 돌 %d" % Game.STONE_COST[t]
	var tag: String = {"own": "보유", "done": "✓ 완료", "buy": sub, "next": sub, "lock": sub}[state]
	var tag_c: Color = {"own": GOLD, "done": Color(0.55, 0.75, 0.55), "buy": Color.WHITE, "next": Color(1, 0.5, 0.45), "lock": Color(0.5, 0.5, 0.5)}[state]
	var b := _cell(load("res://art/icons/item/%s.png" % id), str(it.n), tag, TIER_C[t], tag_c, 228)
	if state in ["lock", "done"]:
		b.modulate = Color(0.55, 0.55, 0.55)
	if state == "own":
		_edge(b, GOLD)
	b.mouse_entered.connect(func(): _info.text = _item_info(id, state, why))
	b.pressed.connect(func(): _try_buy(id))
	return b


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
	return ", ".join(out)


func _item_info(id: String, state: String, why: String) -> String:
	var it: Dictionary = DB.items[id]
	var t := int(it.t)
	var s := "[b]%s[/b]  [color=#%s]%s[/color]   %s" % [it.n, TIER_C[t].to_html(false), TIER_N[t], _stats_text(it.get("s", {}))]
	if it.has("my"):
		s += "\n[color=#ff9a50]신화 효과: %s[/color]" % it.my
	match state:
		"own": s += "\n[color=#f2c14e]가지고 있어요. 아래 칸을 누르면 팔 수 있어요.[/color]"
		"done": s += "\n[color=#8fbf8f]이미 더 높은 단계를 가지고 있어요.[/color]"
		"buy": s += "\n[color=#ffffff]누르면 사요%s[/color]" % (" (이전 단계 칸이 이걸로 바뀌어요)" if t >= 2 else "")
		_: s += "\n[color=#ff7a70]%s[/color]" % why
	return s


func _try_buy(id: String) -> void:
	var p: Player = world.player
	if who >= 0:   # 용병 아이템: 용병 골드로, 마법의 돌 없이
		var i := who
		var why2: String = Game.as_merc(i, func(): return Game.can_buy(id, _mgold(i), 99999))
		if why2 != "":
			world.log_msg(why2, Color(1, 0.5, 0.45))
			return
		var c2: Array = Game.as_merc(i, func(): return Game.buy(id))
		Game.mercs[i].gold = float(Game.mercs[i].get("gold", 0.0)) - int(c2[0])
		if i < world.mercs.size():
			world.mercs[i].calc()
		world.log_msg("용병 %s: %s 구매!" % [DB.heroes[Game.mercs[i].h].name, DB.items[id].n], Color(0.56, 0.89, 1))
		refresh()
		return
	var why: String = Game.can_buy(id, p.gold, p.stones)
	if why != "":
		world.log_msg(why, Color(1, 0.5, 0.45))
		return
	var cost: Array = Game.buy(id)
	p.gold -= int(cost[0])
	p.stones -= int(cost[1])
	p.calc()
	world.log_msg("%s 구매!" % DB.items[id].n, GOLD)
	refresh()


## 유틸 탭: 물약, 장화(원정당 1개), 스탯 강화
func _util_tab(p: Player) -> void:
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 6)
	for i in 2:
		var nm := "체력 물약" if i == 0 else "마나 물약"
		var b := _cell(load("res://art/icons/util/%s.png" % ["pot_hp", "pot_mp"][i]), nm, "%dG · 가진 수 %d" % [Game.POT_COST, p.pots[i]], Color.WHITE, Color.WHITE if p.gold >= Game.POT_COST else Color(1, 0.5, 0.45), 228)
		b.mouse_entered.connect(func(): _info.text = "[b]%s[/b]   %s" % [nm, "최대 체력 40% 회복 (1 키)" if i == 0 else "최대 마나 50% 회복 (2 키)"])
		b.pressed.connect(func():
			if p.gold >= Game.POT_COST:
				p.gold -= Game.POT_COST
				p.pots[i] += 1
				refresh())
		r1.add_child(b)
	_body.add_child(_lbl("물약", 15, GOLD, font))
	_body.add_child(r1)
	# 판매: 물약 30G, 마법의 돌 200G
	_body.add_child(_lbl("판매", 15, GOLD, font))
	var rs := HBoxContainer.new()
	rs.add_theme_constant_override("separation", 6)
	for i in 3:
		var nm: String = ["체력 물약", "마나 물약", "마법의 돌"][i]
		var have: int = p.pots[i] if i < 2 else p.stones
		var price: int = Game.POT_SELL if i < 2 else Game.STONE_SELL
		var ic: Texture2D = load("res://art/icons/util/%s.png" % ["pot_hp", "pot_mp", STONE_ICON][i]) if i < 2 or ResourceLoader.exists("res://art/icons/util/%s.png" % STONE_ICON) else null
		var b := _cell(ic, nm + " 팔기", "+%dG · 가진 수 %d" % [price, have], Color.WHITE, Color(0.6, 1, 0.6) if have > 0 else Color(0.6, 0.55, 0.5), 228)
		if have <= 0:
			b.modulate = Color(0.6, 0.6, 0.6)
		b.mouse_entered.connect(func(): _info.text = "[b]%s 팔기[/b]   1개를 %dG에 팝니다" % [nm, price])
		b.pressed.connect(func():
			if i < 2:
				if p.pots[i] <= 0:
					return
				p.pots[i] -= 1
			else:
				if p.stones <= 0:
					return
				p.stones -= 1
			p.gold += price
			world.log_msg("%s 판매 +%dG" % [nm, price], GOLD)
			refresh())
		rs.add_child(b)
	_body.add_child(rs)
	_body.add_child(_lbl("장화 (원정당 1개)", 15, GOLD, font))
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 6)
	for bt in DB.boots:
		var id := str(bt.id)
		var own := Game.boots == id
		var ok := Game.boots == "" and p.gold >= int(bt.c)
		var b := _cell(load("res://art/icons/boots/%s.png" % id), str(bt.n), "보유" if own else "%dG" % int(bt.c), Color.WHITE, GOLD if own else (Color.WHITE if ok else Color(1, 0.5, 0.45)), 228)
		if own:
			_edge(b, GOLD)
		elif Game.boots != "":
			b.modulate = Color(0.55, 0.55, 0.55)
		b.mouse_entered.connect(func(): _info.text = "[b]%s[/b]   %s%s" % [bt.n, bt.d, "" if Game.boots == "" or own else "\n[color=#ff7a70]장화는 원정당 1개예요[/color]"])
		b.pressed.connect(func():
			if Game.boots == "" and p.gold >= int(bt.c):
				p.gold -= int(bt.c)
				Game.boots = id
				p.calc()
				refresh())
		r2.add_child(b)
	_body.add_child(r2)
	_body.add_child(_lbl("스탯 강화 (살 때마다 50G씩 비싸져요)", 15, GOLD, font))
	var r3 := HBoxContainer.new()
	r3.add_theme_constant_override("separation", 6)
	for u in DB.supg:
		var k := str(u.id)
		var c: int = Game.sup_cost(k)
		var b := _cell(load("res://art/icons/stat/%s.png" % k), "%s  Lv %d" % [u.n, int(Game.sup[k])], "%dG" % c, Color.WHITE, Color.WHITE if p.gold >= c else Color(1, 0.5, 0.45), 228)
		b.mouse_entered.connect(func(): _info.text = "[b]%s[/b]   %s (지금 %d단계)" % [u.n, u.d, int(Game.sup[k])])
		b.pressed.connect(func():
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
		_body.add_child(_lbl("빌드: %s — 원정 중에는 바꿀 수 없어요" % br, 14, Color(0.8, 0.75, 0.65), font_r))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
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
		b.mouse_entered.connect(func(): _info.text = "[b]%s 연마[/b]   단계마다 재사용 대기 −%s (지금 %.1f초)" % [k.n, red, p.skill_cd(i)])
		b.pressed.connect(func():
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
				world.log_msg("골드나 마법의 돌이 부족해요", Color(1, 0.5, 0.45)))
		row.add_child(b)
	_body.add_child(row)


## 내 아이템 칸 (n / 칸 수). 누르면 판매 확인 → 한 번 더 누르면 판매
func _inv(p: Player) -> void:
	for c in _inv_row.get_children():
		c.queue_free()
	var mi := who
	var inv: Array = Game.inv if mi < 0 else Game.mercs[mi].get("inv", [])
	_inv_row.add_child(_lbl(("내 아이템 %d/%d" if mi < 0 else "용병 아이템 %d/%d") % [inv.size(), Game.inv_cap()], 14, GOLD if mi < 0 else Color(0.56, 0.89, 1), font))
	for k in Game.inv_cap():
		var b := Button.new()
		b.custom_minimum_size = Vector2(58, 58)
		b.focus_mode = Control.FOCUS_NONE
		if k < inv.size():
			var id: String = inv[k]
			b.icon = load("res://art/icons/item/%s.png" % id)
			b.expand_icon = true
			if _sell_pending == id:
				_edge(b, Color(1, 0.45, 0.35))
			b.mouse_entered.connect(func(): _info.text = "[b]%s[/b]   %s\n[color=#ffb070]누르면 판매 (+%dG)[/color]" % [DB.items[id].n, _stats_text(DB.items[id].get("s", {})), Game.sell_value(id)])
			b.pressed.connect(func():
				if _sell_pending != id:
					_sell_pending = id
					_info.text = "[color=#ff8a70][b]%s[/b]을(를) %dG에 팔까요? 한 번 더 누르면 팔아요.[/color]" % [DB.items[id].n, Game.sell_value(id)]
					_inv(p)
					return
				_sell_pending = ""
				if mi >= 0:   # 용병 아이템 판매: 골드는 용병에게
					var mv: int = Game.as_merc(mi, func(): return Game.sell(id))
					Game.mercs[mi].gold = float(Game.mercs[mi].get("gold", 0.0)) + mv
					if mi < world.mercs.size():
						world.mercs[mi].calc()
					world.log_msg("용병 %s 판매 +%dG" % [DB.items[id].n, mv], Color(0.56, 0.89, 1))
					refresh()
					return
				var v: int = Game.sell(id)
				p.gold += v
				p.calc()
				world.log_msg("%s 판매 +%dG" % [DB.items[id].n, v], GOLD)
				refresh())
		_inv_row.add_child(b)


## 용병 탭: 최대 3명, 한 명에 60G. 마을에서만 고용 (웹판 mercHire). 영웅마다 용병 빌드 2가지.
func _merc_tab(p: Player) -> void:
	if Net.online:
		_body.add_child(_lbl("멀티플레이에서는 용병을 쓰지 않아요. 친구와 함께 싸우세요!", 15, GOLD, font))
		return
	var n: int = Game.mercs.size()
	_body.add_child(_lbl("내 용병 (%d/%d)   쓰러지면 다음 맵에서 체력 50%%로 되살아나요" % [n, Game.MERC_MAX], 15, GOLD, font))
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 6)
	if n == 0:
		r1.add_child(_lbl("아직 용병이 없어요. 아래에서 고용하세요.", 14, Color(0.7, 0.66, 0.6), font_r))
	for i in n:
		var d: Dictionary = Game.mercs[i]
		var bd: Dictionary = DB.mb[d.h][int(d.b)]
		var m: Merc = world.mercs[i] if i < world.mercs.size() else null
		var st := "쓰러짐" if m and m.dead else ("체력 %d/%d" % [int(m.hp), int(m.stats.hp)] if m else "")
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
	var can: bool = world.in_town and n < Game.MERC_MAX and p.gold >= Game.MERC_COST
	_body.add_child(_lbl("고용하기  %dG  (용병은 %dG를 들고 와서, 공격·주문력·방어 탭에서 자기 아이템을 사요)%s" % [Game.MERC_COST, Game.MERC_GOLD0, "" if world.in_town else "   (마을에서만 고용할 수 있어요)"], 15, GOLD, font))
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	for h in DB.heroes.keys():
		for bi in DB.mb.get(h, []).size():
			var bd: Dictionary = DB.mb[h][bi]
			var b := _cell(_hero_icon(h), "%s · %s" % [DB.heroes[h].name, bd.n], "%dG" % Game.MERC_COST, Color.WHITE, Color.WHITE if can else Color(1, 0.5, 0.45), 228)
			if not can:
				b.modulate = Color(0.7, 0.7, 0.7)
			b.mouse_entered.connect(func(): _info.text = "[b]%s 용병 · %s[/b]   %s" % [DB.heroes[h].name, bd.n, bd.d])
			b.pressed.connect(func():
				if world.in_town and Game.mercs.size() < Game.MERC_MAX and p.gold >= Game.MERC_COST:
					p.gold -= Game.MERC_COST
					Game.mercs.append({"h": h, "b": bi, "hpf": 1.0, "dead": false, "gold": float(Game.MERC_GOLD0), "inv": [], "myth": ""})
					var m: Merc = world.add_merc_node(Game.mercs.size() - 1)
					FX.burst(world.fx_layer, m.position, Color(0.56, 0.89, 1), 20, 180)
					world.log_msg("%s 용병을 고용했습니다." % DB.heroes[h].name, Color(0.56, 0.89, 1))
					refresh())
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
