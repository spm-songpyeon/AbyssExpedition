extends Control
## 원정 준비 2단계 · 에피소드와 난이도 고르기: 현상수배 게시판 (title.gd 가 띄워요)
## 왼쪽 = 에피소드 전단 다섯 장, 가운데 = 고른 에피소드의 큰 수배지(막마다 중간보스·액트보스), 오른쪽 = 난이도 도장 · 현상금 · 출발
## 그림은 tools/sprite/mk_board.js 가 만들어요 (art/menu/board·paper·seal·pin·act_*·boss_*.png)

const Fit := preload("res://scripts/phone_fit.gd")
const UI := preload("res://scripts/pick_ui.gd")
const INK := Color(0.23, 0.14, 0.065)
const RED := Color(0.62, 0.13, 0.09)
const SOFT := Color(0.47, 0.33, 0.17)
const DC := [Color(0.42, 0.75, 0.4), Color(0.95, 0.72, 0.28), Color(0.88, 0.3, 0.24)]   # 쉬움 · 보통 · 어려움 도장 색
const TURN := [-2.2, 1.8, 1.4, -1.8, -1.2]   # 전단의 기울기

var font: Font
var top := 62.0
var on_pick: Callable        # (에피소드, 난이도)
var on_go: Callable
var ep := 0
var diff := 1
var act := 0
var hold := -1               # 새로 열린 에피소드: 봉인이 깨지는 장면을 볼 때까지 잠긴 모습으로 둬요
var crew := false            # 멀티: 왼쪽 아래(세로 화면은 위쪽)를 동료·채팅 칸으로 비워 둬요
var crew_ex := 0.0           # 세로 화면에서 동료 칸이 두 줄일 때 더 비우는 높이
var crew_r := Rect2()        # 비워 둔 자리 (room_pick.gd 가 써요)
var mine := true             # 내가 고르는 사람인지 (멀티 참가자는 방장이 고르는 것을 보기만)
var open_top := -1           # 멀티: 모두가 연 가장 높은 에피소드 (-1 = 혼자, 내가 연 것만 봐요)
var wait_t := ""             # 멀티: 아직 출발할 수 없는 이유 (출발 단추에 적어요)
var _in := false             # 지금 이 화면이 떠 있는지
var _board: Control
var _posts: Array = []
var _big: Control            # 큰 수배지
var _big_bg: NinePatchRect
var _pin: TextureRect
var _t1: Label
var _t2: Label
var _frame: Control          # 그림 칸
var _map: TextureRect
var _glow: TextureRect
var _boss: TextureRect
var _mid: TextureRect
var _name: Label
var _acts: Array = []
var _who: Control
var fate := false            # 어비스 원정: 영웅 대신 "무기는 운명의 제단에서" (abyss_pick.gd)
var _seals: Array = []
var _rw_t: Label
var _rw: HFlowContainer
var _note: Label
var _go: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board = Control.new()
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_board.draw.connect(_draw_board)
	add_child(_board)
	for i in DB.episodes.size():
		var p := Poster.new()
		p.setup(i, font)
		p.pressed.connect(pick.bind(i))
		add_child(p)
		_posts.append(p)
	_make_big()
	_who = Control.new()
	_who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_who)
	for i in 3:
		var s := Seal.new()
		s.setup(str(DB.diff[i].n), DC[i], font)
		s.pressed.connect(pick_diff.bind(i))
		add_child(s)
		_seals.append(s)
	_rw_t = UI.lab("현상금 (완수 보상)", UI.fs(16), UI.GOLD, font, 5)
	add_child(_rw_t)
	_rw = HFlowContainer.new()
	_rw.add_theme_constant_override("h_separation", 7)
	_rw.add_theme_constant_override("v_separation", 7)
	_rw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rw)
	_note = UI.lab("", UI.fs(14), Color(0.93, 0.76, 0.42), font, 5)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_note)
	_go = UI.big("원정 출발", font, go)
	add_child(_go)


## 고를 수 있는 에피소드인지 (멀티는 모두가 연 곳까지)
func opened(e: int) -> bool:
	return e != hold and (e <= open_top if open_top >= 0 else Meta.ep_open(e))


## 봉인이 깨진 뒤: 새 에피소드 전단과 수배지가 환해지며 다시 붙어요
func unseal() -> void:
	var e := hold
	hold = -1
	if e < 0 or not visible:
		return
	_fill()
	lay()
	UI.slap(_posts[e], 0.05, TURN[e], 1.6, "hit_wood")
	if e == ep:
		UI.slap(_big, 0.0, 0.0, 1.12)


## 멀티: 방장이 고른 것을 따라 보여 줘요
func follow(e: int, d: int) -> void:
	if e != ep:
		_to(e)
	if d != diff:
		diff = d
		UI.slap(_seals[d], 0.0, 0.0, 1.45, "hit_wood")
		_fill()


func _paper() -> NinePatchRect:
	var n := NinePatchRect.new()
	n.texture = DB.tex("res://art/menu/paper.png")
	n.patch_margin_left = 40
	n.patch_margin_right = 40
	n.patch_margin_top = 40
	n.patch_margin_bottom = 40
	n.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	n.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return n


func _make_big() -> void:
	_big = Control.new()
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_big)
	_big.draw.connect(func(): _big.draw_rect(Rect2(Vector2(9, 12), _big.size - Vector2(8, 8)), Color(0, 0, 0, 0.42)))   # 종이 그림자
	_big_bg = _paper()
	_big.add_child(_big_bg)
	_pin = UI.pic(DB.tex("res://art/menu/pin.png"), false)
	_big.add_child(_pin)
	_t1 = UI.lab("현 상 수 배", 36, INK, font)
	_t2 = UI.lab("", UI.fs(14), SOFT, font)
	_name = UI.lab("", UI.fs(20), RED, font)
	for l in [_t1, _t2, _name]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_big.add_child(l)
	_frame = Control.new()
	_frame.clip_contents = true
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big.add_child(_frame)
	_map = UI.pic(null, true)
	_map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_map.modulate = Color(0.78, 0.72, 0.64)
	_frame.add_child(_map)
	_frame.add_child(UI.shade(Color(0.05, 0.02, 0, 0), Color(0.05, 0.02, 0, 0.75), Vector2(0.5, 0.45), Vector2(0.5, 1)))
	_glow = UI.glow(Color(1, 1, 1, 0.55))
	_frame.add_child(_glow)
	_mid = UI.pic(null, false)
	_frame.add_child(_mid)
	_boss = UI.pic(null, false)
	_frame.add_child(_boss)
	var bd := Panel.new()   # 액자 테두리
	var sb := UI.box(Color(0, 0, 0, 0), Color(0.4, 0.27, 0.13), 3, 0)
	sb.draw_center = false
	bd.add_theme_stylebox_override("panel", sb)
	bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(bd)
	for i in DB.acts.size():
		var b := ActRow.new()
		b.setup(font)
		b.pressed.connect(pick_act.bind(i))
		_big.add_child(b)
		_acts.append(b)


# ---------------------------------------------------------------- 자료

static func ep_acts(e: int) -> int:   # 그 에피소드의 막 수
	return int(DB.episodes[e].acts)


static func evolved(e: int) -> bool:   # 진화한 보스가 나오는 에피소드 (boss_evo.gd level)
	return e == 2 or e == 4


static func boss_name(k: String, e: int) -> String:
	return str(DB.evo[k].n) if evolved(e) and DB.evo.has(k) else str(DB.enemies[k].n)


func _map_tex() -> Texture2D:
	var k := str(act + 1)
	if (ep == 2 and act == 3) or (ep == 4 and act == 4):   # 진화 에피소드의 마지막 막은 다른 풍경
		k += "b"
	return DB.tex("res://art/menu/act_%s.png" % k)


## 보상 칸 [그림, 값, 이름] (meta.gd 의 룬 보상 · game.gd 의 휘장 배율과 같은 값)
func _rewards() -> Array:
	var o: Array = [["res://art/runes/focus.png", "%d개" % (2 if diff == 2 else 1), "일반 룬"]]
	if diff >= 1:
		o.append(["res://art/runes/shard.png", "+%d" % (10 + 5 * ep + 5 * diff), "룬 파편"])
	var ch := float(Meta.CORECH[ep][diff])
	if ch > 0:
		o.append(["res://art/runes/c_harvest.png", "%d%%" % int(round(ch * 100)), "핵심 룬"])
	if ep < Meta.CSHARD.size() and float(Meta.CSHARD[ep][diff][1]) > 0:
		var cs: Array = Meta.CSHARD[ep][diff]
		o.append(["res://art/runes/c_harvest.png", "+%d" % int(cs[1]), "핵심 파편" if float(cs[0]) >= 1.0 else "파편 %d%%" % int(float(cs[0]) * 100)])
	if not fate and Meta.AP.has(ep):   # 각성 룬 강화에 쓰는 어비스 포인트 · 어려움은 각성까지
		o.append(["res://art/runes/c_xsummon.png", "+%d" % int(Meta.AP[ep][diff]), "어비스 P"])
		if diff == 2:
			o.append(["res://art/runes/c_xgreat.png", "Lv : %d" % (1 if ep == 2 else 2), "각성 룬"])
	if not fate:   # 어비스 원정은 휘장을 쓰지 않아요
		o.append(["res://art/icons/glyph/badge.png", "×%s" % String.num(Game.DMUL[diff] * (1.0 + 0.2 * ep), 2), "휘장"])
	return o


# ---------------------------------------------------------------- 고르기

func open(hero: String, build: String, e: int, d: int) -> void:
	_in = true
	visible = true
	ep = e
	diff = d
	act = ep_acts(e) - 1
	for c in _who.get_children():
		c.queue_free()
	if fate:
		_who_fate()
	else:
		_who_hero(hero, build)
	_fill()
	lay()
	_enter()


func _who_fate() -> void:
	var cry := UI.pic(DB.tex("res://art/town/altar_cry.png"))
	cry.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cry.modulate = Color(0.55, 0.8, 1.3)
	cry.size = Vector2(52, 52)
	_who.add_child(cry)
	var a := UI.lab("무기는 운명의 제단에서", UI.fs(16), UI.TXT, font, 5)
	a.position = Vector2(62, 4)
	_who.add_child(a)
	var b := UI.lab("1막 앞에서 넷 중 하나를 고릅니다", UI.fs(13), UI.DIM, font, 5)
	b.position = Vector2(62, 27)
	_who.add_child(b)


func _who_hero(hero: String, build: String) -> void:
	var hd: Dictionary = DB.heroes[hero]
	var ring := Panel.new()
	ring.add_theme_stylebox_override("panel", UI.box(Color(UI.TINT[hero]), UI.GOLD, 2, 4))
	ring.size = Vector2(52, 52)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_who.add_child(ring)
	var f := UI.pic(UI.face(hero, build))
	f.position = Vector2(2, 2)
	f.size = Vector2(48, 48)
	_who.add_child(f)
	var bn := ""
	for b in DB.builds[hero]:
		if str(b.id) == build:
			bn = str(b.n)
	var a := UI.lab("%s %s" % [hd.name, hd.who], UI.fs(16), UI.TXT, font, 5)
	a.position = Vector2(62, 4)
	_who.add_child(a)
	var b2 := UI.lab(bn, UI.fs(13), UI.DIM, font, 5)
	b2.position = Vector2(62, 27)
	_who.add_child(b2)


func move(d: int) -> void:
	pick(clampi(ep + d, 0, DB.episodes.size() - 1))


## 잠긴 에피소드도 눌러 볼 수는 있어요 (보스는 검은 그림자, 출발은 막힘)
func pick(e: int) -> void:
	if e != ep and mine:
		_to(e)


func _to(e: int) -> void:
	ep = e
	act = ep_acts(e) - 1
	Sfx.play("ui_click")
	_fill()
	lay()
	UI.slap(_big, 0.0, 0.0, 1.07)   # 새 수배지를 덧붙여요


func pick_diff(d: int) -> void:
	if not mine:
		return
	if d != diff:
		diff = d
		UI.slap(_seals[d], 0.0, 0.0, 1.45, "hit_wood")
	_fill()


func pick_act(a: int) -> void:
	if a == act:
		return
	act = a
	Sfx.play("ui_click")
	_fill()
	lay()
	UI.slide(_boss, Vector2(40, 0), 0.0, 0.24)
	UI.slide(_mid, Vector2(-30, 0), 0.05, 0.24)


func go() -> void:
	if mine and wait_t == "" and opened(ep):
		on_go.call()


func _fill() -> void:
	var opn := opened(ep)
	var clr := int(Meta.data.get("epClr", {}).get(str(ep), 0))
	for i in _posts.size():
		_posts[i].look(i == ep, opened(i), crew and not Fit.tall)
	move_child(_posts[ep], _board.get_index() + _posts.size())   # 고른 전단의 금테가 옆 전단 위로. (z_index 를 쓰면 룬·스펠·강화 창까지 뚫고 나와요)
	_t2.text = "%s · %s" % [DB.episodes[ep].n, DB.episodes[ep].d]
	var ad: Dictionary = DB.acts[act]
	_map.texture = _map_tex()
	_boss.texture = DB.tex("res://art/menu/boss_%s.png" % ad.boss)
	_mid.texture = DB.tex("res://art/menu/boss_%s.png" % ad.mid)
	var sil := Color(1, 1, 1) if opn else Color(0, 0, 0)
	_boss.self_modulate = sil
	_mid.self_modulate = Color(0.86, 0.84, 0.82) if opn else sil
	_glow.visible = evolved(ep) or not opn
	_glow.modulate = Color(str(DB.evo[ad.boss].c)) if opn and DB.evo.has(ad.boss) else Color(0.7, 0.2, 0.12, 0.8)
	_name.text = boss_name(ad.boss, ep) if opn else "정체를 알 수 없음"
	for i in _acts.size():
		_acts[i].visible = i < ep_acts(ep)
		if _acts[i].visible:
			_acts[i].look(str(DB.acts[i].n), boss_name(DB.acts[i].mid, ep), boss_name(DB.acts[i].boss, ep), i == act)
	for i in 3:
		var m: Dictionary = DB.mob_mul(ep, i)
		_seals[i].look(i == diff, "적 체력 %s배\n적 피해 %s배" % [_x(m.hp), _x(m.dmg)], clr > i)
	for c in _rw.get_children():
		_rw.remove_child(c)
		c.queue_free()
	for r in _rewards():
		_rw.add_child(_chip(r))
	var last := ep + 1 >= DB.episodes.size()
	_note.text = ""
	if not mine:
		_note.text = "에피소드와 난이도는 방장이 고릅니다"
	elif open_top >= 0 and not opn and hold != ep:
		_note.text = "모두가 연 에피소드만 고를 수 있습니다"
	elif ep == 0 and clr == 0 and Meta.data.get("epClr", {}).is_empty() and diff > 0:
		_note.text = "처음이라면 쉬움을 추천합니다"
	elif opn and not last and not Meta.ep_open(ep + 1):
		_note.text = "어려움을 완수하면 %s이 열립니다" % DB.episodes[ep + 1].n if ep + 2 in [1, 3] else "어려움을 완수하면 %s가 열립니다" % DB.episodes[ep + 1].n
	_go.disabled = not opn or not mine or wait_t != ""
	_go.text = "원정 출발" if opn else ("봉인이 깨지고 있습니다" if hold == ep else "%s 어려움을 완수하면 열립니다" % DB.episodes[maxi(ep - 1, 0)].n)
	if open_top >= 0 and hold != ep:
		_go.text = wait_t if wait_t != "" else ("방장이 고르는 중" if not mine else ("원정 출발" if opn else "아직 못 연 동료가 있습니다"))
	_go.add_theme_font_size_override("font_size", UI.fs(22) if not _go.disabled else 16)
	if on_pick.is_valid():
		on_pick.call(ep, diff)


static func _x(v: float) -> String:
	return String.num(v, 2)


func _chip(r: Array) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(Color(0.075, 0.055, 0.045, 0.88), UI.EDGE, 1, 5, 5))
	p.custom_minimum_size = Vector2(67, 0)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", -1)
	p.add_child(v)
	var i := UI.pic(DB.tex(r[0]), false)
	i.custom_minimum_size = Vector2(28, 28)
	v.add_child(i)
	for l in [UI.lab(r[1], UI.fs(15), Color.WHITE, font), UI.lab(r[2], 12, UI.DIM, font)]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	return p


# ---------------------------------------------------------------- 움직임

## 게시판이 위에서 내려오고 → 전단이 한 장씩 "탁" → 큰 수배지 → 도장 셋 → 현상금과 출발 단추
func _enter() -> void:
	_board.position = Vector2(0, -size.y)
	_board.modulate.a = 1.0
	var t := UI.tw(_board)
	t.tween_property(_board, "position", Vector2.ZERO, 0.3).set_delay(0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(func(): Sfx.play("hit_wood", null, -6.0))
	t.chain().tween_property(_board, "position", Vector2(0, -9), 0.06).set_ease(Tween.EASE_OUT)
	t.chain().tween_property(_board, "position", Vector2.ZERO, 0.07).set_ease(Tween.EASE_IN)
	for i in _posts.size():
		UI.slap(_posts[i], 0.4 + i * 0.06, TURN[i], 1.6, "ui_click")
	UI.slap(_big, 0.62, 0.0, 1.25, "hit_wood")
	UI.slide(_who, Vector2(40, 0), 0.55)
	for i in 3:
		UI.slap(_seals[i], 0.76 + i * 0.07, 0.0, 1.9)
	UI.slide(_rw_t, Vector2(40, 0), 0.8)
	UI.slide(_rw, Vector2(40, 0), 0.84)
	UI.slide(_note, Vector2(40, 0), 0.88)
	UI.slide(_go, Vector2(0, 40), 0.86)


## 게시판째로 위로 걷어 올려요
func leave() -> void:
	_in = false
	for n in get_children():
		var t := UI.tw(n)
		t.tween_property(n, "position", n.position - Vector2(0, size.y + 60), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	get_tree().create_timer(0.3).timeout.connect(func():
		if not _in:
			visible = false)


## 출발: 수배지에 "출정" 도장 쾅
func stamp() -> void:
	var s := UI.pic(DB.tex("res://art/menu/seal.png"), false)
	s.modulate = Color(0.85, 0.2, 0.15)
	s.self_modulate = Color(0.95, 0.24, 0.17)
	s.size = Vector2(190, 190)
	s.position = Vector2(_big.size.x - 215, _big.size.y - 235)
	_big.add_child(s)
	var l := UI.lab("출정", 48, Color(0.2, 0.02, 0.01), font)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = s.size
	s.add_child(l)
	UI.slap(s, 0.0, -13.0, 2.4)
	get_tree().create_timer(0.15).timeout.connect(func():
		Sfx.play("blunt_smash", null, -4.0)
		var t := create_tween()   # 쿵 하고 살짝 흔들려요
		for o in [Vector2(5, 4), Vector2(-4, -2), Vector2(2, 1), Vector2.ZERO]:
			t.tween_property(self, "position", o, 0.035))


# ---------------------------------------------------------------- 자리

func lay() -> void:
	if _go == null or not visible:
		return
	var w := size.x
	var h := size.y
	_board.size = size
	_board.queue_redraw()
	if Fit.tall:   # 세로: 전단 한 줄 → 큰 수배지 → 도장·현상금 → 출발
		var pw := (w - 48 - 32) / 5.0
		var t0 := top + (72.0 + crew_ex if crew else 0.0)   # 멀티: 전단 위에 동료 칸 한 줄
		crew_r = Rect2(24, top, w - 48, 62 + crew_ex)
		for i in _posts.size():
			UI.put(_posts[i], Rect2(24 + i * (pw + 8), t0 + 4, pw, 172))
		var y := h - 318
		UI.put(_big, Rect2(24, t0 + 192, w - 48, y - 14 - (t0 + 192)))
		for i in 3:
			UI.put(_seals[i], Rect2(20 + i * 112, y, 104, 152))
		UI.put(_rw_t, Rect2(372, y - 4, w - 396, 26))
		UI.put(_rw, Rect2(372, y + 24, w - 396, 160))
		UI.put(_note, Rect2(24, y + 158, 336, 44))
		UI.put(_go, Rect2(300, h - 88, w - 324, 68))
		UI.put(_who, Rect2(24, h - 80, 260, 52))
		_who.visible = not crew   # 이 자리에 채팅 단추
	else:
		var y0 := top + 8
		var ph := minf(204.0, (h - y0 - 22 - 24) / 3.0)
		var pw := ph * 0.76
		for i in _posts.size():
			UI.put(_posts[i], Rect2(28 + (i % 2) * (pw + 16), y0 + (i / 2) * (ph + 12), pw, ph))
		var bx := 28 + pw * 2 + 16 + 30
		if crew:   # 멀티: 전단을 작게 세 장 + 두 장으로 붙이고, 그 아래에 동료와 채팅
			var lw := 342.0
			pw = (lw - 24) / 3.0
			ph = 150.0
			for i in _posts.size():
				UI.put(_posts[i], Rect2(28 + (i % 3) * (pw + 12), y0 + (i / 3) * (ph + 12), pw, ph))
			crew_r = Rect2(28, y0 + ph * 2 + 26, lw, h - 18 - (y0 + ph * 2 + 26))
			bx = 28 + lw + 26
		var rw := 298.0
		var rx := w - 24 - rw
		UI.put(_big, Rect2(bx, y0 - 4, rx - 26 - bx, h - 18 - (y0 - 4)))
		UI.put(_who, Rect2(rx, y0 + 2, rw, 52))
		for i in 3:
			UI.put(_seals[i], Rect2(rx - 4 + i * 102, y0 + 70, 100, 152))
		UI.put(_rw_t, Rect2(rx, y0 + 236, rw, 26))
		UI.put(_rw, Rect2(rx, y0 + 266, rw, 170))
		UI.put(_go, Rect2(rx, h - 22 - 60, rw, 60))
		UI.put(_note, Rect2(rx, h - 22 - 60 - 32, rw, 24))
	_lay_big()


func _lay_big() -> void:
	var s := _big.size
	_big.pivot_offset = Vector2(s.x / 2.0, 0)
	_big_bg.size = s
	_pin.size = Vector2(22, 24)
	_pin.position = Vector2(s.x / 2.0 - 11, 5)
	_t1.size = Vector2(s.x, 44)
	_t1.position = Vector2(0, 24)
	_t2.size = Vector2(s.x, 22)
	_t2.position = Vector2(0, 68)
	var n := ep_acts(ep)
	var rows := ceili(n / 2.0)
	var rh := 66.0 if Game.touch else 62.0
	var y := s.y - 20 - rows * (rh + 4)
	for i in n:
		_acts[i].position = Vector2(26 + (i % 2) * (s.x - 46) / 2.0, y + (i / 2) * (rh + 4))
		_acts[i].size = Vector2((s.x - 58) / 2.0, rh)
	_name.size = Vector2(s.x, 28)
	_name.position = Vector2(0, y - 34)
	_frame.position = Vector2(28, 96)
	_frame.size = Vector2(s.x - 56, y - 40 - 96)
	var f := _frame.size
	for c in [_map, _frame.get_child(1), _frame.get_child(-1)]:
		c.position = Vector2.ZERO
		c.size = f
	# 보스는 그림 크기 그대로(칸이 작으면 줄여요), 중간보스는 왼쪽 뒤에 조금 작게
	var bs := _boss.texture.get_size()
	bs *= minf(1.0, minf((f.y - 16) / bs.y, f.x * 0.62 / bs.x))
	var cx := f.x * 0.6
	_place(_boss, Rect2(Vector2(cx - bs.x / 2.0, f.y - bs.y - 8), bs))
	var ms := _mid.texture.get_size()
	ms *= minf(0.75, minf(f.y * 0.62 / ms.y, f.x * 0.3 / ms.x))
	_place(_mid, Rect2(Vector2(f.x * 0.17 - ms.x / 2.0, f.y - ms.y - 12), ms))
	_glow.size = Vector2.ONE * maxf(bs.x, bs.y) * 1.45
	_glow.position = Vector2(cx, f.y - bs.y * 0.5) - _glow.size / 2.0


func _place(n: Control, r: Rect2) -> void:
	UI.put(n, r)


func _draw_board() -> void:   # 널빤지 그림을 화면 가득 (옆으로는 뒤집어 이어 붙여요)
	var t := DB.tex("res://art/menu/board.png")
	var ts := t.get_size() * 2.0
	var y := 0.0
	while y < _board.size.y:
		var x := 0.0
		var i := 0
		while x < _board.size.x:
			_board.draw_texture_rect(t, Rect2(Vector2(x, y), Vector2(ts.x * (-1 if i % 2 else 1), ts.y)), false)
			x += ts.x
			i += 1
		y += ts.y
	var s := _board.size   # 가장자리 그늘과 아래 테두리
	var d := Color(0.02, 0.01, 0.0, 0.72)
	var o := Color(d, 0.0)
	_board.draw_polygon([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x, 130), Vector2(0, 130)], [d, d, o, o])
	_board.draw_polygon([Vector2(0, s.y - 130), Vector2(s.x, s.y - 130), s, Vector2(0, s.y)], [o, o, d, d])
	_board.draw_polygon([Vector2.ZERO, Vector2(170, 0), Vector2(170, s.y), Vector2(0, s.y)], [d, o, o, d])
	_board.draw_polygon([Vector2(s.x - 170, 0), Vector2(s.x, 0), s, Vector2(s.x - 170, s.y)], [o, d, d, o])
	_board.draw_rect(Rect2(0, s.y, s.x, 14), Color(0.09, 0.055, 0.03))


# ---------------------------------------------------------------- 칸 하나씩

class Poster extends Button:   # 에피소드 전단
	const UI := preload("res://scripts/pick_ui.gd")
	var e := 0
	var _bg := NinePatchRect.new()
	var _pic: TextureRect
	var _pin: TextureRect
	var _n: Label
	var _s: Label
	var _sel := false
	var _op := false
	var _slim := false   # 멀티의 작은 전단 (가로 화면)

	func setup(i: int, f: Font) -> void:
		e = i
		focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "focus"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		_bg.texture = DB.tex("res://art/menu/paper.png")
		_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		for m in ["left", "right", "top", "bottom"]:
			_bg.set("patch_margin_" + m, 40)
		_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_bg)
		_pic = UI.pic(DB.tex("res://art/menu/boss_%s.png" % DB.acts[int(DB.episodes[i].acts) - 1].boss), true)
		add_child(_pic)
		_pin = UI.pic(DB.tex("res://art/menu/pin.png"), false)
		add_child(_pin)
		_n = UI.lab(str(DB.episodes[i].n), UI.fs(15), Color(0.23, 0.14, 0.065), f)
		_s = UI.lab("", 13, Color(0.62, 0.13, 0.09), f)
		for l in [_n, _s]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			add_child(l)
		resized.connect(_lay)
		mouse_entered.connect(_tone)
		mouse_exited.connect(_tone)

	func _lay() -> void:
		pivot_offset = size / 2.0
		_bg.size = size
		_pin.size = Vector2(20, 22)
		_pin.position = Vector2(size.x / 2.0 - 10, 6)
		var s := _slim
		_n.size = Vector2(size.x, 22)
		_n.position = Vector2(0, 23 if s else 28)
		_s.size = Vector2(size.x, 20)
		_s.position = Vector2(0, size.y - (28 if s else 34))
		_pic.position = Vector2(12, 44) if s else Vector2(16, 52)
		_pic.size = Vector2(size.x - 24, size.y - 44 - 30) if s else Vector2(size.x - 32, size.y - 52 - 38)

	func look(on: bool, op: bool, slim: bool) -> void:
		_sel = on
		_op = op
		_slim = slim
		var c := int(Meta.data.get("epClr", {}).get(str(e), 0))
		_pic.self_modulate = Color.WHITE if op else Color(0, 0, 0)
		_s.text = ("잠김" if _slim else "아직 잠겨 있습니다") if not op else ("%s까지 완수" % DB.diff[c - 1].n if c > 0 else "%d막" % int(DB.episodes[e].acts))
		_tone()

	func _tone() -> void:
		var v := 1.0 if _sel else (0.92 if is_hovered() else (0.74 if _op else 0.52))
		_bg.self_modulate = Color(v, v, v)
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2(6, 8), size - Vector2(5, 5)), Color(0, 0, 0, 0.42))
		if _sel:
			for g in 5:   # 고른 전단: 얇은 금테와 번지는 빛
				draw_rect(Rect2(Vector2.ZERO, size).grow(9 - g * 2), Color(0.98, 0.72, 0.28, 0.13))
			draw_rect(Rect2(Vector2.ZERO, size).grow(-1), Color(0.98, 0.8, 0.4))


class ActRow extends Button:   # 막 한 줄: 막 이름 · 중간보스 · 액트보스
	const UI := preload("res://scripts/pick_ui.gd")
	var _r: RichTextLabel
	var _sel := false

	func setup(f: Font) -> void:
		focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "focus"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		_r = UI.rich(14, f)
		_r.add_theme_font_size_override("bold_font_size", UI.fs(15))
		_r.add_theme_constant_override("line_separation", -1)
		_r.autowrap_mode = TextServer.AUTOWRAP_OFF
		_r.position = Vector2(12, 3)
		add_child(_r)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		resized.connect(func(): _r.size = size - Vector2(14, 4))

	func look(n: String, mid: String, boss: String, on: bool) -> void:
		_sel = on
		_r.text = "[b][color=#3a2410]%s[/color][/b]\n[color=#7a5830]중간보스[/color] [color=#3a2410]%s[/color]\n[color=#7a5830]액트보스[/color] [color=#8e1c12]%s[/color]" % [n, mid, boss]
		queue_redraw()

	func _draw() -> void:
		if _sel or is_hovered():
			draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.97, 0.84, 0.62 if _sel else 0.3))
		draw_rect(Rect2(0, 0, 4, size.y), Color(0.62, 0.13, 0.09) if _sel else Color(0.55, 0.42, 0.24, 0.7))


class Seal extends Button:   # 난이도 밀랍 도장
	const UI := preload("res://scripts/pick_ui.gd")
	var _c := Color.WHITE
	var _sel := false
	var _done := false
	var _n: Label
	var _s: Label
	var _ok: Label

	func setup(n: String, c: Color, f: Font) -> void:
		_c = c
		focus_mode = Control.FOCUS_NONE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		for st in ["normal", "hover", "pressed", "focus"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		_n = UI.lab(n, 19, Color(1, 0.96, 0.86), f, 7)
		_n.add_theme_color_override("font_outline_color", Color(c.r * 0.22, c.g * 0.18, c.b * 0.14, 0.95))
		_s = UI.lab("", UI.fs(13), UI.TXT, f, 5)
		_ok = UI.lab("완수", 13, Color(0.6, 0.9, 0.55), f, 5)
		for l in [_n, _s, _ok]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.add_theme_constant_override("line_spacing", 0)
			add_child(l)
		resized.connect(_lay)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _lay() -> void:
		_n.size = Vector2(size.x, 92)
		_n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_s.position = Vector2(0, 94)
		_s.size = Vector2(size.x, 36)
		_ok.position = Vector2(0, 131)
		_ok.size = Vector2(size.x, 20)

	func look(on: bool, s: String, done: bool) -> void:
		_sel = on
		_s.text = s
		_s.modulate.a = 1.0 if on else 0.7
		_ok.visible = done
		_n.modulate.a = 1.0 if on else 0.8
		queue_redraw()

	func _draw() -> void:
		var r := Rect2((size.x - 92) / 2.0, 0, 92, 92)
		draw_circle(r.get_center() + Vector2(3, 5), 41, Color(0, 0, 0, 0.35))
		if _sel:
			draw_circle(r.get_center(), 47, Color(1, 0.93, 0.7, 0.95))
		var v := 1.25 if _sel else (1.0 if is_hovered() else 0.74)
		draw_texture_rect(DB.tex("res://art/menu/seal.png"), r, false, Color(_c.r * v, _c.g * v, _c.b * v))
