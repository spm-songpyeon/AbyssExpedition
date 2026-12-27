extends ColorRect
## 용병 스킬 설정 창: 왼쪽에서 스킬을 고르고, 오른쪽에서 누구에게·언제 쓸지 정해요 (판정과 저장은 merc_tactics.gd)
## 여는 곳: 왼쪽 위 용병 칸의 '스킬' · 스킬 창(K)의 용병 단추 · 대장간 용병 탭
## (class_name 을 쓰면 PC판 뼈대가 바뀌어서 load 로 불러요)

const Fit := preload("res://scripts/phone_fit.gd")
const Tac := preload("res://scripts/merc_tactics.gd")
const GOLD := Color(1, 0.83, 0.42)
const DIM := Color(0.7, 0.66, 0.6)
const EDGE := Color(0.55, 0.43, 0.27)
const RED := Color(1, 0.55, 0.48)
const SKY := Color(0.56, 0.89, 1)
const TXT := Color(0.9, 0.87, 0.8)
const KEYS := ["Q", "W", "E", "R"]

var hud: Node
var world: Node
var font: Font
var font_r: Font
var who := 0                # 몇 번째 용병인지 (Game.mercs)
var sel := 0                # 고른 스킬 0~3
var _dirty := false
var _pc: PanelContainer
var _tabs: HBoxContainer
var _list: GridContainer
var _head: BoxContainer
var _sc: ScrollContainer
var _body: VBoxContainer
var _say: Label


func setup(h: Node) -> void:
	hud = h
	world = h.world
	font = h.font
	font_r = h.font_r
	color = Color(0.02, 0.015, 0.01, 0.9)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	_pc = PanelContainer.new()
	_pc.add_theme_stylebox_override("panel", _box(Color(0.09, 0.075, 0.065, 0.99), EDGE, 16))
	Fit.msize(_pc, Vector2(1180, 0), Vector2(620, 0))
	cc.add_child(_pc)
	Fit.win(cc, _pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_pc.add_child(v)
	# 위: 제목 · 용병 고르기 · 닫기
	var top := Fit.flip(12)
	v.add_child(top)
	var tr := HBoxContainer.new()
	tr.add_theme_constant_override("separation", 12)
	top.add_child(tr)
	tr.add_child(_lbl("용병 스킬 설정", 26, GOLD, font))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr.add_child(gap)
	var x2 := _btn("닫기", close, Vector2(90, Game.th(38)))
	tr.add_child(x2)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_tabs)
	var x := _btn("닫기" if Game.touch else "닫기 (Esc)", close, Vector2(110, Game.th(38)))
	top.add_child(x)
	Fit.on(x2, func(t: bool):   # 세로 화면에서는 닫기를 제목 옆에
		x2.visible = t
		gap.visible = t
		x.visible = not t)
	# 가운데: 스킬 네 개 / 고른 스킬의 설정
	var mid := Fit.flip(14)
	v.add_child(mid)
	_list = GridContainer.new()
	_list.add_theme_constant_override("h_separation", 8)
	_list.add_theme_constant_override("v_separation", 8)
	Fit.cols(_list, 1, 2)
	mid.add_child(_list)
	var dp := PanelContainer.new()
	dp.add_theme_stylebox_override("panel", _box(Color(0.12, 0.1, 0.08), EDGE, 14))
	dp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(dp)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 10)
	dp.add_child(dv)
	_head = Fit.flip(10)
	dv.add_child(_head)
	_sc = ScrollContainer.new()
	_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sc.scroll_deadzone = 10
	Fit.msize(_sc, Vector2(740, 428), Vector2(560, 640))
	dv.add_child(_sc)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 7)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sc.add_child(_body)
	var sp := PanelContainer.new()
	sp.add_theme_stylebox_override("panel", _box(Color(0.16, 0.12, 0.06), Color(0.75, 0.6, 0.3), 9))
	dv.add_child(sp)
	_say = _lbl("", 16, TXT, font)
	_say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_say.custom_minimum_size = Vector2(0, 46)
	_say.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sp.add_child(_say)


func open(i := 0) -> void:
	if Net.online or Game.mercs.is_empty():
		return
	who = clampi(i, 0, Game.mercs.size() - 1)
	sel = 0
	visible = true
	Net.pause(get_tree(), true)
	_fill()


func close() -> void:
	if not visible:
		return
	visible = false
	if _dirty:
		_dirty = false
		Meta.save()
	world._no_hold = true   # 닫기를 누른 자리로 걸어가지 않게
	if hud.free_screen():   # 대장간 위에 열었으면 대장간으로 돌아가요 (게임은 계속 멈춰 있어요)
		Net.pause(get_tree(), false)


func _input(ev: InputEvent) -> void:
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ 지금 고른 것
func _h() -> String:
	return str(Game.mercs[who].h)


func _bid() -> String:
	return str(DB.mb[_h()][int(Game.mercs[who].b)].id)


func _sk(i: int) -> Dictionary:
	return DB.builds[_h()][int(Game.mercs[who].b)].sk[i]


func _ai(i: int) -> Dictionary:
	return Merc.MAI.get(str(_sk(i).get("id", "")), {})


func _d(i: int) -> Dictionary:
	return Tac.of(_h(), _bid(), i)


func _edit(ch: Dictionary) -> void:
	var d := _d(sel)
	if d.is_empty() or d.m == "off":
		d = Tac.start(str(_ai(sel).get("k", "")))
	d.merge(ch, true)
	_put(d)


func _put(d: Dictionary) -> void:
	Tac.put(_h(), _bid(), sel, d)
	_dirty = true
	Sfx.play("ui_click")
	_fill()


func _icon(i: int) -> Texture2D:
	var a := "res://art/icons/skill/%s_%s_%s.png" % [_h(), _bid(), "qwer"[i]]
	if not ResourceLoader.exists(a):
		a = "res://art/icons/skill/%s_%s.png" % [_h(), "qwer"[i]]
	return DB.tex(a) if ResourceLoader.exists(a) else null


# ------------------------------------------------------------------ 채우기
func _fill() -> void:
	for box in [_tabs, _list, _head, _body]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	for i in Game.mercs.size():
		var m: Dictionary = Game.mercs[i]
		var b := _btn("%s · %s" % [DB.heroes[m.h].name, DB.mb[m.h][int(m.b)].n], func():
			who = i
			sel = 0
			_fill(), Vector2(0, Game.th(38)))
		_on(b, i == who)
		if Fit.tall:
			b.add_theme_font_size_override("font_size", 14)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.clip_text = true
		_tabs.add_child(b)
	for i in 4:
		_list.add_child(_card(i))
	_detail()
	for c in _body.find_children("*", "Control", true, false):   # 단추 위에서 손가락으로 밀어도 목록이 움직이게
		if c.mouse_filter == Control.MOUSE_FILTER_STOP and not c is LineEdit:
			c.mouse_filter = Control.MOUSE_FILTER_PASS


## 왼쪽 스킬 한 칸: 아이콘 · 이름 · 지금 설정 · 세부 설정
func _card(i: int) -> Control:
	var d := _d(i)
	var on := i == sel
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	Fit.msize(b, Vector2(366, 126), Vector2(286, 134))
	var bg := Color(0.22, 0.17, 0.1) if on else Color(0.12, 0.1, 0.08)
	b.add_theme_stylebox_override("normal", _box(bg, GOLD if on else EDGE))
	b.add_theme_stylebox_override("hover", _box(bg.lightened(0.06), GOLD))
	b.add_theme_stylebox_override("pressed", _box(bg, GOLD))
	b.pressed.connect(func():
		sel = i
		_sc.scroll_vertical = 0
		_fill())
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	h.add_child(_pic(_icon(i), 52))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 6)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(r)
	r.add_child(_lbl(KEYS[i], 17, GOLD, font))
	var n := _lbl(str(_sk(i).n), 17, Color.WHITE, font)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.clip_text = true
	r.add_child(n)
	var tag: Array = ["알아서", DIM] if d.is_empty() else (["쓰지 않음", RED] if d.m == "off" else ["직접 정함", SKY])
	r.add_child(_lbl(tag[0], 13, tag[1], font))
	var s := _lbl(Tac.say(d) if not d.is_empty() else Tac.auto_txt(_ai(i), i), 13, TXT if not d.is_empty() else DIM, font_r)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.max_lines_visible = 3
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(0, 54)
	v.add_child(s)
	var go := _lbl("설정 중" if on else "세부 설정", 14, GOLD if on else Color(0.85, 0.72, 0.5), font)
	go.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(go)
	return b


func _detail() -> void:
	var d := _d(sel)
	var k := _sk(sel)
	var ai := _ai(sel)
	var mode := "" if d.is_empty() else str(d.m)
	# 머리: 아이콘 · 이름 · 알아서 / 직접 정하기 / 쓰지 않기
	var a := HBoxContainer.new()
	a.add_theme_constant_override("separation", 10)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_head.add_child(a)
	a.add_child(_pic(_icon(sel), 46))
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 0)
	a.add_child(av)
	av.add_child(_lbl("%s  %s" % [KEYS[sel], k.n], 20, GOLD, font))
	var cd := float(k.get("cd", 8)) * float(DB.mb[_h()][int(Game.mercs[who].b)].get("cd", {}).get(str(sel), 1.0))
	var lock: bool = world.player != null and world.player.lv < int(DB.unl[sel])
	av.add_child(_lbl("재사용 %s초 · 마나 %d%s" % [SkillText._n(cd), int(k.get("mp", 0)), "  ·  Lv %d에 해금" % int(DB.unl[sel]) if lock else ""], 13, RED if lock else DIM, font_r))
	var ms := HBoxContainer.new()
	ms.add_theme_constant_override("separation", 6)
	_head.add_child(ms)
	for q in [["", "알아서"], ["set", "직접 정하기"], ["off", "쓰지 않기"]]:
		var b := _btn(q[1], func():
			if mode == q[0]:
				return
			_put({} if q[0] == "" else (Tac.start(str(ai.get("k", ""))) if q[0] == "set" else {"m": "off"})), Vector2(112, Game.th(38)))
		_on(b, mode == q[0])
		ms.add_child(b)
	_say.text = Tac.say(d) if mode != "" else Tac.auto_txt(ai, sel)
	_say.add_theme_color_override("font_color", RED if mode == "off" or (mode == "set" and d.tn + d.te + d.tb == 0) else (SKY if mode == "set" else TXT))
	if mode != "set":
		var t := "[알아서]는 용병이 스스로 판단해서 씁니다. 지금 기준은 아래와 같습니다.\n쓸 때를 직접 고르려면 [직접 정하기]를 누르세요." if mode == "" else "용병이 이 스킬을 쓰지 않습니다. 마나는 다른 스킬에 쓰입니다."
		var l := _lbl(t, 15, DIM, font_r)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body.add_child(l)
		return
	# 빠른 설정
	var qr := Fit.row(6)
	_body.add_child(qr)
	qr.add_child(_lbl("빠른 설정", 14, DIM, font_r))
	for q in Tac.quick(ai):
		var b := _btn(q[0], func():
			var n := Tac.clean({"m": "set"})
			n.merge(q[1], true)
			_put(n), Vector2(0, Game.th(30, 42)))
		b.add_theme_font_size_override("font_size", 14)
		qr.add_child(b)
	if Tac.helps(ai):   # 회복·보호막은 누가 다쳤는지가 먼저
		_when(d, ai)
		_whom(d, ai)
	else:
		_whom(d, ai)
		_when(d, ai)


## 누구를 상대할 때
func _whom(d: Dictionary, ai: Dictionary) -> void:
	_body.add_child(_lbl("누구를 상대할 때 쓸까요?", 16, GOLD, font))
	var fr := Fit.flip(8)
	_body.add_child(fr)
	var c0 := _foe(fr, "일반 몬스터", "tn", d)
	_num(c0, "모였을 때만", "nn", d, 3, 1, "명 이상", d.tn == 1)
	var c1 := _foe(fr, "엘리트", "te", d)
	_num(c1, "체력이 낮을 때만", "eh", d, 50, 5, "% 이하", d.te == 1)
	var c2 := _foe(fr, "보스 · 중간보스", "tb", d)
	c2.add_child(_chk("공격 패턴을 쓸 때만", d.bp == 1, func(): _edit({"bp": 0 if d.bp == 1 else 1}), 15, d.tb == 1))
	c2.add_child(_chk("패턴이 없는 틈에만", d.bp == 2, func(): _edit({"bp": 0 if d.bp == 2 else 2}), 15, d.tb == 1))
	_num(c2, "체력이 낮을 때만", "bh", d, 50, 5, "% 이하", d.tb == 1)
	if ai.has("stun"):
		_body.add_child(_lbl("기절을 거는 스킬입니다. 보스가 공격 패턴을 준비할 때 맞히면 패턴이 끊깁니다.", 13, Color(0.7, 0.9, 0.65), font_r))


## 어떤 상황일 때
func _when(d: Dictionary, ai: Dictionary) -> void:
	var help := Tac.helps(ai)
	var wt := HBoxContainer.new()
	wt.add_theme_constant_override("separation", 6)
	_body.add_child(wt)
	var wl := _lbl("누가 다쳤을 때 쓸까요?" if help else "언제 쓸까요?", 16, GOLD, font)
	wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wt.add_child(wl)
	if d.hp > 0 and d.sn > 0:
		_seg(wt, ["둘 다 맞을 때", "하나만 맞아도"], d.any, "any")
	else:
		wt.add_child(_lbl("켜지 않으면 따지지 않습니다", 13, DIM, font_r))
	if help:
		var nt := _lbl({"heal": "그중 체력이 가장 낮은 한 명을 회복시킵니다.", "save": "아군 모두를 회복시킵니다."}.get(str(ai.k), "가까운 아군 모두에게 보호막을 줍니다.") + " 소환수는 아군으로 세지 않고, 회복이나 보호막도 받지 않습니다.", 13, Color(0.7, 0.9, 0.65), font_r)
		nt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body.add_child(nt)
	_cond("아군 체력" if help else "체력", "hp", d, 50, 5, "% 이하일 때", ["나", "이 용병", "다른 용병"], "hw")
	var n := Tac.who_n(d, Game.mercs.size())
	if d.hp > 0 and n == 0:
		_body.add_child(_lbl("지금은 다른 용병이 없어서 이 조건이 맞지 않습니다.", 13, RED, font_r))
	if help and d.hp > 0:
		_cond("다친 아군 수", "an", d, 2, 1, "명 이상일 때" + (" (지금 원정대에서는 %d명)" % n if d.an > n and n > 0 else ""), [], "")
	_cond("둘러싸임", "sn", d, 3, 1, "명 이상일 때", ["나", "이 용병"], "sw")
	_cond("용병 마나", "mp", d, 30, 5, "% 이상일 때", [], "")


# ------------------------------------------------------------------ 부품
## 상대 카드. 돌려주는 상자에 그 아래 조건을 넣어요
func _foe(row: Container, t: String, key: String, d: Dictionary) -> VBoxContainer:
	var on: bool = d[key] == 1
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(Color(0.17, 0.13, 0.08) if on else Color(0.1, 0.09, 0.08), Color(0.75, 0.6, 0.3) if on else Color(0.3, 0.26, 0.2), 8))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_stretch_ratio = 1.0
	row.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)
	v.add_child(_chk(t, on, func(): _edit({key: 0 if on else 1}), 17, true, font))
	return v


## 켜고 끄는 조건 + 숫자 (상대 카드 안): 켜면 숫자 칸이 아래에 나와요
func _num(v: VBoxContainer, t: String, key: String, d: Dictionary, def: int, st: int, unit: String, en: bool) -> void:
	var on: bool = d[key] > 0
	v.add_child(_chk(t, on, func(): _edit({key: 0 if on else def}), 15, en))
	if on:
		var h := _step(d[key], key, st, unit)
		h.modulate.a = 1.0 if en else 0.4
		v.add_child(h)


## '언제' 한 줄: 켜기 · 누구 · 숫자
func _cond(t: String, key: String, d: Dictionary, def: int, st: int, unit: String, whos: Array, wk: String) -> void:
	var low := 1 if key == "an" else 0      # 이 값이면 꺼진 것
	var on: bool = d[key] > low
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(Color(0.17, 0.13, 0.08) if on else Color(0.1, 0.09, 0.08), Color(0.75, 0.6, 0.3) if on else Color(0.3, 0.26, 0.2), 4))
	_body.add_child(p)
	var r := Fit.row(10)
	p.add_child(r)
	var c := _chk(t, on, func(): _edit({key: low if on else def}), 16, true, font)
	c.custom_minimum_size.x = 130
	r.add_child(c)
	if not on:
		r.add_child(_lbl({"hp": "체력이 정한 만큼 내려갔을 때만 시전합니다", "sn": "적이 정한 수만큼 가까이 붙었을 때만 시전합니다", "mp": "용병의 마나가 넉넉할 때만 시전합니다", "an": "한 명만 다쳐도 시전합니다"}[key], 14, DIM, font_r))
		return
	if not whos.is_empty():
		var sg := HBoxContainer.new()
		sg.add_theme_constant_override("separation", 4)
		r.add_child(sg)
		if wk == "hw":
			_many(sg, whos, d.hw)
		else:
			_seg(sg, whos, d[wk], wk)
	r.add_child(_step(d[key], key, st, unit))


func _seg(box: Container, names: Array, cur: int, key: String) -> void:
	for i in names.size():
		var b := _btn(names[i], func(): _edit({key: i}), Vector2(56, Game.th(30, 42)))
		b.add_theme_font_size_override("font_size", 14)
		_on(b, cur == i)
		box.add_child(b)


## 여럿을 함께 고르는 단추 (누구 체력을 살필지). 마지막 하나는 꺼지지 않아요
func _many(box: Container, names: Array, cur: int) -> void:
	for i in names.size():
		var on := cur & (1 << i) != 0
		var b := _btn(names[i], func(): _edit({"hw": cur ^ (1 << i) if cur != 1 << i else cur}), Vector2(56, Game.th(30, 42)))
		b.add_theme_font_size_override("font_size", 14)
		_on(b, on)
		box.add_child(b)


## 숫자 칸: − / 직접 적기 / +
func _step(val: int, key: String, st: int, unit: String) -> HBoxContainer:
	var hi: int = Tac.LIM[key][1]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	var sz := Vector2(Game.th(30, 42), Game.th(30, 42))
	var put := func(n: int): _edit({key: clampi(n, (2 if key == "an" else 1) if st == 1 else 5, hi)})
	h.add_child(_btn("-", func(): put.call(val - st), sz))
	var e := LineEdit.new()
	e.text = str(val)
	e.max_length = 2
	e.alignment = HORIZONTAL_ALIGNMENT_CENTER
	e.custom_minimum_size = Vector2(48, sz.y)
	e.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	e.select_all_on_focus = true
	e.context_menu_enabled = false
	e.add_theme_constant_override("minimum_character_width", 1)
	e.add_theme_font_override("font", font)
	e.add_theme_font_size_override("font_size", 16)
	e.add_theme_stylebox_override("normal", _box(Color(0.05, 0.045, 0.04), EDGE, 3))
	e.add_theme_stylebox_override("focus", _box(Color(0.05, 0.045, 0.04), GOLD, 3))
	var done := func():
		if e.is_inside_tree() and e.text != str(val):
			put.call(int(e.text) if e.text.is_valid_int() else val)
	e.text_submitted.connect(func(_t): done.call_deferred())
	e.focus_exited.connect(func(): done.call_deferred())
	h.add_child(e)
	h.add_child(_btn("+", func(): put.call(val + st), sz))
	var l := _lbl(unit, 15, TXT, font_r)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return h


## 네모 칸에 체크하는 단추
func _chk(t: String, on: bool, cb: Callable, sz := 15, en := true, f: Font = null) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.disabled = not en
	b.custom_minimum_size = Vector2(0, Game.th(26, 42))
	b.add_theme_font_override("font", f if f else font_r)
	b.add_theme_font_size_override("font_size", sz)
	for s in ["normal", "hover", "pressed", "disabled"]:
		var e := StyleBoxEmpty.new()
		e.content_margin_left = 29
		b.add_theme_stylebox_override(s, e)
	b.add_theme_color_override("font_color", Color.WHITE if on else Color(0.8, 0.76, 0.68))
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.42, 0.37))
	b.draw.connect(func():
		var r := Rect2(2, b.size.y / 2.0 - 9.0, 18, 18)
		b.draw_rect(r, Color(0.05, 0.045, 0.04))
		b.draw_rect(r, (GOLD if on else EDGE) if en else Color(0.3, 0.26, 0.2), false, 2.0)
		if on:
			b.draw_polyline(PackedVector2Array([r.position + Vector2(4, 9), r.position + Vector2(8, 13), r.position + Vector2(15, 4)]), GOLD if en else Color(0.45, 0.42, 0.37), 3.0))
	b.pressed.connect(cb)
	return b


func _pic(t: Texture2D, sz: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.custom_minimum_size = Vector2(sz, sz)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _box(bg: Color, edge: Color, m := 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = edge
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(5)
	sb.set_content_margin_all(m)
	return sb


func _on(b: Button, on: bool) -> void:
	if not on:
		return
	b.add_theme_color_override("font_color", GOLD)
	for s in ["normal", "hover"]:
		b.add_theme_stylebox_override(s, _box(Color(0.28, 0.2, 0.09), GOLD, 6))


func _btn(t: String, cb: Callable, sz := Vector2(110, 40)) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = sz
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_stylebox_override("normal", _box(Color(0.13, 0.11, 0.09), EDGE, 6))
	b.add_theme_stylebox_override("hover", _box(Color(0.2, 0.16, 0.11), GOLD, 6))
	b.add_theme_stylebox_override("pressed", _box(Color(0.25, 0.19, 0.1), GOLD, 6))
	b.pressed.connect(cb)
	return b


func _lbl(s: String, sz: int, c: Color, f: Font) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l
