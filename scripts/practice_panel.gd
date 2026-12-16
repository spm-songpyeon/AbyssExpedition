extends CanvasLayer
## 테스트 서버 연습 도구 창 (켜는 조건·무적 같은 값은 scripts/practice.gd)

var world: Node
var _panel: PanelContainer
var _box: VBoxContainer
var _toggle: Button
var _info: Label
var _mob: OptionButton
var _mob_ids: Array = []
var _elite: SpinBox
var _aug: OptionButton
var _aug_ids: Array = []
var _aug_desc: RichTextLabel   # 고른 증강 효과
var _aug_have: RichTextLabel   # 가진 증강 목록과 효과
var _have_key := ""
var _boon: OptionButton
var _boon_ids: Array = []
var font: Font
var font_r: Font
const GOLD := Color(0.95, 0.78, 0.35)


func _init() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	world = get_parent()
	font = world.hud.font
	font_r = world.hud.font_r
	_build()


func _p() -> Player:
	return world.player


func _say(s: String, c := Color(0.6, 1, 0.7)) -> void:
	world.log_msg("[테스트] " + s, c)


# ------------------------------------------------------------------ 창 만들기
func _build() -> void:
	_toggle = Button.new()
	_toggle.text = "연습 도구 (F1)"
	_toggle.position = Vector2(948, 216)   # 미니맵 아래 (왼쪽 위는 피해 미터 자리)
	_toggle.custom_minimum_size = Vector2(318, 0)
	_toggle.add_theme_color_override("font_color", Color(1, 0.6, 0.55))
	_toggle.focus_mode = Control.FOCUS_NONE
	_toggle.add_theme_font_override("font", font)
	_toggle.add_theme_font_size_override("font_size", 13)
	_toggle.pressed.connect(func(): _show(not _panel.visible))
	add_child(_toggle)

	_panel = PanelContainer.new()
	_panel.position = Vector2(948, 248)
	_panel.custom_minimum_size = Vector2(318, 368)
	_panel.size = Vector2(318, 368)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.06, 0.08, 0.92)
	sb.border_color = Color(1, 0.45, 0.4, 0.8)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(300, 356)
	_panel.add_child(sc)
	_box = VBoxContainer.new()
	_box.custom_minimum_size = Vector2(290, 0)
	_box.add_theme_constant_override("separation", 4)
	sc.add_child(_box)

	_info = _lbl("", 12, Color(0.85, 0.85, 0.8))
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_info)

	_head("이동")
	_row([["마을로", _go_town], ["중간보스로", _to_mid], ["보스로", _to_boss]])
	_row([["대장간 앞", _to_smith], ["모닥불 앞", _to_camp], ["마우스 위치로", _to_mouse]])
	var acts := []
	for a in DB.acts.size():
		acts.append(["%d막" % (a + 1), _go_act.bind(a)])
	_row(acts)

	_head("상점")
	_row([["상점 열기 (어디서나)", func(): world.hud.shop.open_shop()]])

	_head("돈·물약")
	_row([["+1,000 G", _gold.bind(1000)], ["+10,000 G", _gold.bind(10000)], ["돈 0", _gold.bind(-999999999)]])
	_row([["마법의 돌 +5", func(): _p().stones += 5; _refresh_shop(); _say("마법의 돌 +5")], ["물약 +5", func(): _p().pots[0] += 5; _p().pots[1] += 5; _refresh_shop(); _say("물약 +5")]])

	_head("레벨")
	_row([["+1", _lv_up], ["-1", _lv_set.bind(-1)], ["최대", _lv_max], ["1로", _lv_set.bind(-99)]])

	_head("증강")
	_row([["고르기 +1 (카드 창)", _aug_pick], ["전부 빼기", _aug_clear]])
	_aug = _option([])
	_fill_aug()
	_row([["이 증강 넣기 (+1 레벨)", _aug_add]], _aug)
	_aug_desc = _rich()
	_box.add_child(_aug_desc)
	_aug.item_selected.connect(func(_i: int): _aug_show())
	_aug_show()
	_box.add_child(_lbl("가진 증강", 12, Color(0.6, 0.85, 1)))
	_aug_have = _rich()
	_box.add_child(_aug_have)

	_head("축복")
	_row([["고르기 (카드 창)", func(): world.hud.show_boons("테스트", Callable())], ["전부 빼기", _boon_clear]])
	var bn := []
	for b in DB.boons:
		if not b.has("off"):
			_boon_ids.append(str(b.id))
			bn.append("%s — %s" % [b.n, b.d])
	_boon = _option(bn)
	_row([["이 축복 넣기", _boon_add]], _boon)

	_head("아이템")
	_row([["아이템·강화 전부 빼기", _items_clear]])

	_head("전투")
	_row([["무적", _tog.bind("god")], ["재사용 대기 없음", _tog.bind("nocd")], ["마나 무한", _tog.bind("infmp")]], null, true)
	_row([["체력·마나 가득", _heal], ["주변 적 모두 처치", _kill_all]])
	_row([["짚인형 놓기 (마우스)", _dummy], ["짚인형 치우기", _dummy_clear]])
	var mn := []
	var ks: Array = DB.enemies.keys()
	ks.sort_custom(func(a, b): return str(DB.enemies[a].get("n", a)) < str(DB.enemies[b].get("n", b)))
	for k in ks:
		if k == "dummy" or DB.enemies[k].has("prop"):
			continue
		_mob_ids.append(str(k))
		var e: Dictionary = DB.enemies[k]
		mn.append("%s%s" % [e.get("n", k), "  [보스]" if e.get("boss", "") != "" else ""])
	_mob = _option(mn)
	_box.add_child(_mob)
	var er := HBoxContainer.new()
	er.add_child(_lbl("정예 접두어 수", 12, Color(0.85, 0.85, 0.8)))
	_elite = SpinBox.new()
	_elite.min_value = 0
	_elite.max_value = 4
	_elite.focus_mode = Control.FOCUS_NONE
	er.add_child(_elite)
	_box.add_child(er)
	_row([["1마리 (마우스)", _spawn.bind(1)], ["5마리 (마우스)", _spawn.bind(5)]])

	_head("게임 속도")
	_row([["0.5배", _speed.bind(0.5)], ["1배", _speed.bind(1.0)], ["2배", _speed.bind(2.0)], ["3배", _speed.bind(3.0)]])

	_head("초기화")
	_row([["처음 상태로 (첫 마을)", _reset]])
	_row([["영웅·난이도 다시 고르기", _rehero]])
	_show(Practice.shown)


func _show(v: bool) -> void:
	Practice.shown = v
	_panel.visible = v
	_toggle.text = "테스트 서버 · 연습 도구 닫기 (F1)" if v else "테스트 서버 · 연습 도구 열기 (F1)"


func _lbl(s: String, sz: int, c: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", font_r)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	return l


func _head(s: String) -> void:
	var l := _lbl(s, 14, GOLD)
	l.add_theme_font_override("font", font)
	_box.add_child(l)


func _btn(t: String, cb: Callable, toggle := false) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font_r)
	b.add_theme_font_size_override("font_size", 12)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if toggle:
		b.toggle_mode = true
		b.button_pressed = cb.call(true)
		b.toggled.connect(func(_v: bool): b.set_pressed_no_signal(cb.call(false)))
	else:
		b.pressed.connect(cb)
	return b


func _row(items: Array, before: Control = null, toggle := false) -> void:
	if before != null and before.get_parent() == null:
		_box.add_child(before)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	for it in items:
		h.add_child(_btn(it[0], it[1], toggle))
	_box.add_child(h)


func _rich() -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.custom_minimum_size = Vector2(290, 0)
	r.add_theme_font_override("normal_font", font_r)
	r.add_theme_font_override("bold_font", font)
	r.add_theme_font_size_override("normal_font_size", 12)
	r.add_theme_font_size_override("bold_font_size", 12)
	return r


## 목록에서 고른 증강: 지금 레벨 효과 (넣으면 다음 레벨로 어떻게 바뀌는지)
func _aug_show() -> void:
	if _aug.selected < 0 or _aug.selected >= _aug_ids.size():
		_aug_desc.text = ""
		return
	var x := Game.aug_def(_aug_ids[_aug.selected])
	var lv := Game.al(str(x.id))
	var mx := Game.aug_max(x)
	var eff: String = Game.aug_text(x, maxi(1, lv), lv + 1 if lv > 0 and lv < mx else 0)
	_aug_desc.text = "[b]%s[/b]  ·  %s\n%s" % [x.n, ("지금 Lv %d / 최대 %d" % [lv, mx]) if lv > 0 else ("없음 · 최대 Lv %d" % mx), eff]
	var ex := []
	for e in Game.aug_ex(x):
		ex.append(str(Game.aug_def(str(e)).get("n", e)))
	if ex.size() > 0:
		_aug_desc.text += "\n[color=#ff9a80]같이 못 가짐: %s[/color]" % ", ".join(ex)


## 가진 증강 목록 (바뀔 때만 다시 써요)
func _aug_list_show() -> void:
	var key := str(Game.augs)
	if key == _have_key:
		return
	_have_key = key
	var lines := []
	for id in Game.augs:
		var x := Game.aug_def(str(id))
		if x.is_empty():
			continue
		var lv := Game.al(str(id))
		lines.append("[b][%s] %s Lv %d[/b] — %s" % [world.hud.SLOT_TAG.get(Game.aug_slot(x), "?"), x.n, lv, Game.aug_text(x, lv)])
	_aug_have.text = "\n".join(lines) if lines.size() > 0 else "(없음)"
	# 가진 증강과 부딪치는 증강은 목록에서 고를 수 없게 (회색)
	for i in _aug_ids.size():
		var ax := Game.aug_def(_aug_ids[i])
		var bl := Game.al(_aug_ids[i]) == 0 and Game.aug_blocked(ax)
		_aug.set_item_disabled(i, bl)
		_aug.set_item_text(i, ("[%s] %s" % [world.hud.SLOT_TAG.get(Game.aug_slot(ax), "?"), ax.n]) + ("  (같이 못 가짐)" if bl else ""))
	_aug_show()


func _option(items: Array) -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	o.add_theme_font_override("font", font_r)
	o.add_theme_font_size_override("font_size", 12)
	o.fit_to_longest_item = false
	o.custom_minimum_size = Vector2(290, 0)
	for s in items:
		o.add_item(s)
	return o


func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_F1:
		_show(not _panel.visible)
		get_viewport().set_input_as_handled()


func _process(_dt: float) -> void:
	var p := _p()
	if p == null or not _panel.visible:
		return
	_aug_list_show()
	var where := "마을" if world.in_town else str(DB.acts[world.act_i].n)
	_info.text = "%s · %s · %s · Lv %d · %d G · 증강 %d · 축복 %d · 아이템 %d · 속도 %.1f배" % [
		DB.heroes[Game.hero].name, DB.diff[Game.diff].n, where, p.lv, p.gold, Game.augs.size(), Game.boons.size(), Game.inv.size(), Engine.time_scale]


# ------------------------------------------------------------------ 이동
func _leave_save() -> void:
	var p := _p()
	world.save_mercs()
	Game.carry = {"lv": p.lv, "xp": p.xp, "gold": p.gold, "pots": p.pots, "stones": p.stones}


## 순간이동: 들어가 있던 방 봉인(보스전 잠김)을 풀고 옮겨요
func _tp(q: Vector2) -> void:
	if world.has_method("_unseal"):
		world._unseal()
	world._teleport(q)


func _go_town() -> void:
	_leave_save()
	Game.in_town = true
	Game.show_loading("마을로 가는 중", -1)
	var tr := get_tree()
	tr.paused = false
	tr.process_frame.connect(func(): tr.reload_current_scene(), CONNECT_ONE_SHOT)


func _go_act(a: int) -> void:
	_leave_save()
	Game.act = a
	Game.in_town = false
	var tr := get_tree()
	tr.paused = false
	Game.go_when_ready(a, str(DB.acts[a].n), func(): tr.reload_current_scene())


func _field_only() -> bool:
	if world.in_town or world.field == null:
		_say("필드(막)에서만 돼요. 위의 '1막' 같은 버튼으로 먼저 들어가세요.", Color(1, 0.6, 0.45))
		return false
	return true


## 방 안쪽 (가운데에서 from 쪽으로 r 만큼) 걸을 수 있는 곳
func _inside(c: Vector2, from: Vector2, r: float) -> Vector2:
	var d := (from - c)
	var q := c + (d.normalized() if d.length() > 1 else Vector2.DOWN) * r
	var dg = world.dungeon
	if not dg.walkable(q):
		q = dg.center_of(dg.nearest_floor(dg.cell_of(q)))
	return q


func _to_mid() -> void:
	if not _field_only():
		return
	if world.mid_room.is_empty() or world.mid_ref == null or not is_instance_valid(world.mid_ref) or world.mid_ref.dead:
		_say("이 막에는 살아 있는 중간보스가 없어요.", Color(1, 0.6, 0.45))
		return
	var m: Dictionary = world.mid_room
	var c: Vector2 = world.dungeon.fpos(Vector2(m.cx, m.cy))
	_tp(_inside(c, _p().position, float(m.R) * 0.6))
	_say("중간보스 방으로 이동")


func _to_boss() -> void:
	if not _field_only():
		return
	if world.field.br.is_empty() or world.boss_ref == null or not is_instance_valid(world.boss_ref) or world.boss_ref.dead:
		_say("이 막에는 살아 있는 보스가 없어요.", Color(1, 0.6, 0.45))
		return
	# 관문을 조용히 열어요 (카메라 연출 없이)
	var g: Dictionary = world.gate
	if not g.is_empty() and not g.open:
		g.open = true
		if is_instance_valid(g.body):
			(g.body as Node).queue_free()
		for q in g.cells:
			world.dungeon.astar.set_point_solid(q, false)
	var b: Dictionary = world.field.br
	var c: Vector2 = world.dungeon.fpos(Vector2(b.cx, b.cy))
	var from: Vector2 = g.pos if not g.is_empty() else _p().position
	_tp(_inside(c, from, float(b.R) * 0.6))
	_say("보스 방으로 이동 (관문 열림)")


func _to_smith() -> void:
	if world.town_npc == Vector2.INF:
		_say("이 맵에는 대장간이 없어요.", Color(1, 0.6, 0.45))
		return
	_tp(world.town_npc + Vector2(0, 70))


func _to_camp() -> void:
	if world.camp_fire == Vector2.INF:
		_say("이 맵에는 모닥불이 없어요.", Color(1, 0.6, 0.45))
		return
	_tp(world.camp_fire + Vector2(0, 80))


func _to_mouse() -> void:
	var q: Vector2 = _p().get_global_mouse_position()
	var dg = world.dungeon
	if not dg.walkable(q):
		q = dg.center_of(dg.nearest_floor(dg.cell_of(q)))
	_tp(q)


# ------------------------------------------------------------------ 돈·레벨
func _gold(n: int) -> void:
	_p().gold = maxi(0, _p().gold + n)
	_say("골드 %d" % _p().gold)
	_refresh_shop()


func _refresh_shop() -> void:
	if world.hud.shop.visible:
		world.hud.shop.refresh()


func _lv_up() -> void:
	var p := _p()
	if p.lv >= DB.lvmax:
		_say("이미 최대 레벨이에요.")
		return
	p.xp = p.xp_need()
	p.gain_xp(0.001)
	_say("레벨 %d" % p.lv)


func _lv_max() -> void:
	var p := _p()
	while p.lv < DB.lvmax:
		p.xp = p.xp_need()
		p.gain_xp(0.001)
	_say("레벨 %d (최대)" % p.lv)


## d = -1: 한 단계 내리기, -99: 1로 (내린 레벨의 증강은 그대로 남아요)
func _lv_set(d: int) -> void:
	var p := _p()
	p.lv = maxi(1, p.lv + d) if d > -99 else 1
	p.xp = 0.0
	p.calc()
	p.hp = minf(p.hp, p.stats.hp)
	p.mp = minf(p.mp, p.stats.mp)
	_say("레벨 %d" % p.lv)


# ------------------------------------------------------------------ 증강·축복·아이템
func _fill_aug() -> void:
	_aug.clear()
	_aug_ids = []
	for x in Game.aug_list():
		_aug_ids.append(str(x.id))
		var slot = Game.aug_slot(x)
		_aug.add_item("[%s] %s" % [world.hud.SLOT_TAG.get(slot, "?"), x.n])


func _aug_pick() -> void:
	Game.aug_pick += 1
	Game.aug_hold = []
	world.hud.show_augs()


func _aug_add() -> void:
	if _aug.selected < 0:
		return
	var id: String = _aug_ids[_aug.selected]
	var x := Game.aug_def(id)
	if Game.al(id) == 0 and Game.aug_blocked(x):
		_say("%s 은(는) 가진 증강과 같이 가질 수 없어요 (서로 반대 효과)" % x.n, Color(1, 0.6, 0.45))
		return
	if Game.al(id) >= Game.aug_max(x):
		_say("%s 은(는) 이미 최대 레벨이에요." % x.n)
		return
	Game.augs[id] = Game.al(id) + 1
	_p().calc()
	_say("증강 %s Lv %d" % [x.n, Game.al(id)])


func _aug_clear() -> void:
	Game.augs = {}
	Game.aug_pick = 0
	Game.aug_hold = []
	_p().calc()
	_say("증강을 모두 뺐어요")


func _boon_add() -> void:
	if _boon.selected < 0:
		return
	var id: String = _boon_ids[_boon.selected]
	Game.boons.append(id)
	if id == "pot":
		_p().pots[0] += 2
		_p().pots[1] += 2
	_p().calc()
	_say("축복 %s (보유 %d)" % [_boon.get_item_text(_boon.selected).get_slice(" — ", 0), Game.boon_count(id)])


func _boon_clear() -> void:
	Game.boons = []
	_p().calc()
	_say("축복을 모두 뺐어요")


func _items_clear() -> void:
	Game.inv = []
	Game.boots = ""
	Game.myth = ""
	Game.sup = {"ad": 0, "ap": 0, "hp": 0}
	Game.sk_up = [0, 0, 0, 0]
	_p().calc()
	_refresh_shop()
	_say("아이템·보조 강화·스킬 연마를 모두 뺐어요")


# ------------------------------------------------------------------ 전투
## 켜고 끄기: first = 처음 그릴 때 지금 값만 알려 줘요
func _tog(first: bool, k: String) -> bool:
	if not first:
		match k:
			"god": Practice.god = not Practice.god
			"nocd": Practice.nocd = not Practice.nocd
			"infmp": Practice.infmp = not Practice.infmp
		_say("%s %s" % [{"god": "무적", "nocd": "재사용 대기 없음", "infmp": "마나 무한"}[k], "켬" if _val(k) else "끔"])
	return _val(k)


func _val(k: String) -> bool:
	match k:
		"god": return Practice.god
		"nocd": return Practice.nocd
	return Practice.infmp


func _heal() -> void:
	var p := _p()
	p.hp = p.stats.hp
	p.mp = p.stats.mp
	for i in p.cd.size():
		p.cd[i] = 0.0
	_say("체력·마나 가득, 재사용 대기 초기화")


func _kill_all() -> void:
	var p := _p()
	var n := 0
	for e in world.enemies().duplicate():
		if not is_instance_valid(e) or e.dead or e.dummy or e.proxy:
			continue
		if e.position.distance_to(p.position) > 2200:   # 화면 넉넉히
			continue
		e._take(e.hp + 1e7, false, p, false, true)
		if is_instance_valid(e) and not e.dead:   # 불사의 정예: 한 번 더
			e._take(e.hp + 1e7, false, p, false, true)
		n += 1
	_say("주변 적 %d마리 처치" % n)


func _dummy() -> void:
	world.spawn_enemy("dummy", _p().get_global_mouse_position())


func _dummy_clear() -> void:
	for e in world.enemies().duplicate():
		if is_instance_valid(e) and e.dummy:
			world.enemies().erase(e)
			e.queue_free()


func _spawn(n: int) -> void:
	if _mob.selected < 0:
		return
	var k: String = _mob_ids[_mob.selected]
	var at: Vector2 = _p().get_global_mouse_position()
	for i in n:
		var q := at + (Vector2.from_angle(i * 2.4) * 50.0 * sqrt(i) if i > 0 else Vector2.ZERO)
		var e: Enemy = world.spawn_enemy(k, q)
		if e and int(_elite.value) > 0:
			e.make_elite(int(_elite.value))
	_say("%s %d마리 소환" % [DB.enemies[k].get("n", k), n])


func _speed(v: float) -> void:
	Engine.time_scale = v
	_say("게임 속도 %.1f배" % v)


# ------------------------------------------------------------------ 초기화
func _reset() -> void:
	Engine.time_scale = 1.0
	Practice.god = false
	Practice.nocd = false
	Practice.infmp = false
	Game.new_run(Game.hero, Game.diff, Game.ep, Game.build)
	var tr := get_tree()
	tr.paused = false
	Game.show_loading("처음 상태로 돌아가는 중", -1)
	tr.process_frame.connect(func(): tr.reload_current_scene(), CONNECT_ONE_SHOT)


func _rehero() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/title.tscn")
