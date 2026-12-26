class_name UpgWin
extends ColorRect
## 휘장 강화 창 — 로그라이트 영구 강화 화면 방식 (Hades '밤의 거울', Rogue Legacy 2 참고)
## 왼쪽: 탭 + 강화 카드 목록 (이름 · 단계 칸 · 다음 가격) / 오른쪽: 고른 강화 자세히 (지금 → 다음 효과, [강화], [1단계 환불])
## 누르면 바로 적용, 언제든 무료 환불. 수치·가격은 data/upg.json (웹판 UPG) 그대로.

const Fit := preload("res://scripts/phone_fit.gd")   # 휴대폰 화면 맞춤 (창 키우기 · 세로 화면)
const GOLD := Color(1, 0.83, 0.42)
const GREEN := Color(0.55, 0.9, 0.55)
const DIM := Color(0.7, 0.66, 0.6)
const EDGE := Color(0.55, 0.43, 0.27)
const RED := Color(1, 0.5, 0.45)
const CATS := [["atk", "공격"], ["def", "방어"], ["skill", "스킬"], ["util", "유틸"]]

## 단계마다 늘어나는 값과 효과 글 (웹판 calc·upR 계산과 같은 숫자)
const VAL := {
	"atk": [1, "공격력 +%d%%"], "mag": [1, "주문력 +%d%%"], "atk2": [3, "공격력 +%d%%"], "mag2": [3, "주문력 +%d%%"],
	"wsmith": [0.2, "공격력 +%.1f"], "msmith": [0.2, "주문력 +%.1f"], "wsmith2": [1, "공격력 +%d"], "msmith2": [1, "주문력 +%d"],
	"hunt": [5, "엘리트·보스 피해 +%d%%"], "hunt2": [5, "엘리트·보스 피해 +%d%%"],
	"hp": [5, "최대 체력 +%d%%"], "armor": [2, "방어력 +%d"], "undying": [1, "원정당 부활 %d번 (체력 30%%)"],
	"shield": [2, "보호막 최대 체력 %d%%"],
	"fore": [1, "원정 시작 증강 +%d"], "fore5": [1, "Lv 5 증강 +%d"], "augn": [1, "증강 카드 +%d장"],
	"mana": [3, "스킬 마나 소모 -%d%%"], "cast": [3, "시전속도 증가 +%d%%"], "cast2": [3, "시전속도 증가 +%d%%"],
	"haste": [2, "재사용 대기시간 감소 +%d%%"], "haste2": [2, "재사용 대기시간 감소 +%d%%"], "fate": [1, "증강 무료 다시 뽑기 %d번"],
	"gold": [60, "시작 골드 +%d"], "gold2": [60, "시작 골드 +%d"], "ms": [2, "이동 속도 +%d%%"], "ms2": [2, "이동 속도 +%d%%"],
	"vault": [1, "시작 마법의 돌 +%d"], "pot": [1, "시작 체력 물약 +%d"], "reroll": [1, "막마다 축복 새로고침 %d번"], "camp": [1, "모닥불 쉬기 +%d번"],
	"merchant": [5, "대장간 가격 -%d%%"], "bag": [2, "어비스 원정 가방 +%d칸"],
}

var font: Font
var font_r: Font
var tab := "atk"
var sel := "atk"
var on_close: Callable
var _reset_arm := false

var _cur: Label
var _tabs: HBoxContainer
var _grid: GridContainer
var _detail: VBoxContainer
var _reset: Button


func _init(f: Font, fr: Font) -> void:
	font = f
	font_r = fr


func _ready() -> void:
	color = Color(0.02, 0.015, 0.01, 0.94)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _box(Color(0.09, 0.075, 0.065, 0.98), EDGE, 18))
	_put(pc, Vector2(1180, 660))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	pc.add_child(v)
	# 위: 제목 · 보유 휘장 · 닫기
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	v.add_child(top)
	top.add_child(_label("휘장 강화", 30, GOLD, font))
	var sub_t := "원정에서 모은 휘장으로 영구히 강화합니다 · 언제든 무료로 환불할 수 있습니다"
	var sub := _label(sub_t, 14, DIM, font_r)
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(sub)
	Fit.on(sub, func(t: bool): sub.text = "" if t else sub_t)
	var cur := PanelContainer.new()
	cur.add_theme_stylebox_override("panel", _box(Color(0.16, 0.12, 0.06), GOLD, 8))
	top.add_child(cur)
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 8)
	cur.add_child(ch)
	var ic := TextureRect.new()
	ic.texture = DB.tex("res://art/icons/glyph/badge.png")
	ic.custom_minimum_size = Vector2(26, 26)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ch.add_child(ic)
	_cur = _label("", 22, GOLD, font)
	ch.add_child(_cur)
	top.add_child(_btn("닫기", close, Vector2(100, 40)))
	# 가운데: 왼쪽 목록 / 오른쪽 자세히
	var mid := Fit.flip(16)
	v.add_child(mid)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	mid.add_child(left)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	left.add_child(_tabs)
	var sc := ScrollContainer.new()
	Fit.msize(sc, Vector2(740, 500), Vector2(572, 520))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(sc)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(_grid)
	var dp := PanelContainer.new()
	dp.add_theme_stylebox_override("panel", _box(Color(0.12, 0.1, 0.08), EDGE, 18))
	Fit.msize(dp, Vector2(380, 552), Vector2(380, 380))
	mid.add_child(dp)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 10)
	dp.add_child(_detail)
	# 아래: 모두 환불
	var bot := HBoxContainer.new()
	bot.add_theme_constant_override("separation", 10)
	v.add_child(bot)
	_reset = _btn("", func():
		if not _reset_arm:
			_reset_arm = true
			refresh()
			return
		_reset_arm = false
		Meta.data.badges = Meta.badges() + Meta.spent(_up())
		Meta.data.up = {}
		Meta.save()
		refresh(), Vector2(260, 38))
	bot.add_child(_reset)
	var hint := _label("카드를 고르고 오른쪽 [강화]를 누르세요 · ESC 닫기" if not Game.touch else "카드를 고르고 [강화]를 누르세요", 13, DIM, font_r)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bot.add_child(hint)
	refresh()


## 창을 화면 한가운데에 (휴대폰은 화면에 맞게 키우고, 세로 화면에서는 좁게)
func _put(pc: Control, sz: Vector2) -> void:
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	cc.add_child(pc)
	Fit.msize(pc, sz, Vector2(600, 0))
	Fit.win(cc, pc)


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


func close() -> void:
	queue_free()
	if on_close.is_valid():
		on_close.call()


func _up() -> Dictionary:
	if not Meta.data.has("up"):
		Meta.data.up = {}
	return Meta.data.up


## 1단계 올리기: 휘장을 바로 써요
func buy(id: String) -> void:
	var u := Meta.upg_def(id)
	var up := _up()
	if Meta.can_up(u, up, Meta.badges()) != "":
		return
	var lv := int(up.get(id, 0))
	Meta.data.badges = Meta.badges() - int(u.c[lv])
	up[id] = lv + 1
	Meta.save()
	Sfx.play("buy")
	refresh()


## 1단계 환불: 쓴 휘장을 모두 돌려받아요 (II 강화가 막히면 그것도 같이 환불)
func refund(id: String) -> void:
	var up := _up()
	var lv := int(up.get(id, 0))
	if lv <= 0:
		return
	var u := Meta.upg_def(id)
	Meta.data.badges = Meta.badges() + int(u.c[lv - 1])
	up[id] = lv - 1
	if up[id] <= 0:
		up.erase(id)
	for x in DB.upg:
		if str(x.get("req", "")) == id and int(up.get(x.id, 0)) > 0:
			for k in int(up[x.id]):
				Meta.data.badges = Meta.badges() + int(x.c[k])
			up.erase(x.id)
	Meta.save()
	refresh()


func effect(id: String, lv: int) -> String:
	if not VAL.has(id) or lv <= 0:
		return "없음"
	var a: Array = VAL[id]
	var n = a[0] * lv
	if a[1].contains("%.1f"):
		return a[1] % float(n)
	return a[1] % int(round(n))


func refresh() -> void:
	var up := _up()
	_cur.text = "휘장 %d" % Meta.badges()
	for c in _tabs.get_children():
		c.queue_free()
	for c in CATS:
		var n := 0
		var m := 0
		for u in Meta.upgs():
			if u.cat == c[0]:
				n += int(up.get(u.id, 0))
				m += u.c.size()
		var b := _btn("%s  %d/%d" % [c[1], n, m], func():
			tab = c[0]
			for u in Meta.upgs():
				if u.cat == tab:
					sel = u.id
					break
			refresh(), Vector2(180, 40))
		Fit.msize(b, Vector2(180, 40), Vector2(136, 44))
		if tab == c[0]:
			b.add_theme_color_override("font_color", GOLD)
			b.add_theme_stylebox_override("normal", _box(Color(0.22, 0.16, 0.08), GOLD))
			b.add_theme_stylebox_override("hover", _box(Color(0.22, 0.16, 0.08), GOLD))
		_tabs.add_child(b)
	for c in _grid.get_children():
		c.queue_free()
	for u in Meta.upgs():
		if u.cat == tab:
			_grid.add_child(_card(u, int(up.get(u.id, 0))))
	_fill_detail()
	var sp := Meta.spent(up)
	_reset.text = ("한 번 더 누르면 모두 환불" if _reset_arm else "모두 환불 (휘장 +%d)" % sp)
	_reset.add_theme_color_override("font_color", RED if _reset_arm else Color.WHITE)
	_reset.disabled = sp <= 0


## 왼쪽 카드: 이름 · 단계 칸 · 다음 가격 (살 수 있으면 금색, 잠김·부족은 흐리게)
func _card(u: Dictionary, lv: int) -> Control:
	var mx: int = u.c.size()
	var why := Meta.can_up(u, _up(), Meta.badges())
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	Fit.msize(b, Vector2(362, 76), Vector2(278, 76))
	var on: bool = sel == u.id
	var edge := GOLD if on else (Color(0.75, 0.6, 0.3) if lv >= mx else EDGE)
	var bg := Color(0.22, 0.17, 0.1) if on else (Color(0.15, 0.12, 0.07) if lv >= mx else Color(0.12, 0.1, 0.08))
	b.add_theme_stylebox_override("normal", _box(bg, edge))
	b.add_theme_stylebox_override("hover", _box(bg.lightened(0.08), GOLD))
	b.add_theme_stylebox_override("pressed", _box(bg, GOLD))
	b.pressed.connect(func():
		sel = u.id
		refresh())
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 12
	v.offset_right = -12
	v.offset_top = 8
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var r1 := HBoxContainer.new()
	r1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(r1)
	var locked := why != "" and why != "휘장 부족" and lv < mx
	var nm := _label(("(잠김) " if locked else "") + str(u.n), 17, (DIM if locked else (GOLD if lv >= mx else Color.WHITE)), font)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r1.add_child(nm)
	var cost := "최대" if lv >= mx else "휘장 %d" % int(u.c[lv])
	r1.add_child(_label(cost, 15, GOLD if lv >= mx else (GREEN if why == "" else (RED if why == "휘장 부족" else DIM)), font))
	v.add_child(_pips(lv, mx))
	return b


## 단계 칸: 채운 칸 금색 / 빈 칸 어두운 색
func _pips(lv: int, mx: int) -> Control:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 4)
	var w := 26 if mx <= 6 else 18
	if Fit.tall:
		w = 20 if mx <= 6 else 14
	for i in mx:
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(w, 10)
		r.color = GOLD if i < lv else Color(0.28, 0.23, 0.17)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(r)
	h.add_child(_label("  %d/%d" % [lv, mx], 12, DIM, font_r))
	return h


## 오른쪽 자세히: 이름 · 설명 · 지금 → 다음 · 가격 · [강화] [1단계 환불]
func _fill_detail() -> void:
	for c in _detail.get_children():
		c.queue_free()
	var u := Meta.upg_def(sel)
	if u.is_empty():
		return
	var lv := int(_up().get(sel, 0))
	var mx: int = u.c.size()
	var why := Meta.can_up(u, _up(), Meta.badges())
	_detail.add_child(_label(str(u.n), 26, GOLD, font))
	_detail.add_child(_pips(lv, mx))
	var d := _label(str(u.d), 15, Color(0.88, 0.85, 0.78), font_r)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(340, 0)
	_detail.add_child(d)
	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 1)
	line.color = Color(0.4, 0.32, 0.22)
	_detail.add_child(line)
	_detail.add_child(_label("지금", 13, DIM, font_r))
	_detail.add_child(_label(effect(sel, lv), 19, Color.WHITE, font))
	if lv < mx:
		_detail.add_child(_label("다음 단계", 13, DIM, font_r))
		_detail.add_child(_label(effect(sel, lv + 1), 19, GREEN, font))
	if u.has("req"):
		var r := Meta.upg_def(str(u.req))
		var ok: bool = int(_up().get(u.req, 0)) >= r.c.size()
		_detail.add_child(_label(("✓ " if ok else "× ") + "%s 최대 단계 필요" % r.n, 14, GREEN if ok else RED, font_r))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_child(gap)
	var bt := "최대 단계" if lv >= mx else ("강화 · 휘장 %d" % int(u.c[lv]))
	var b := _btn(bt, buy.bind(sel), Vector2(340, 54))
	b.add_theme_font_size_override("font_size", 20)
	b.disabled = why != ""
	if why == "":
		b.add_theme_stylebox_override("normal", _box(Color(0.45, 0.33, 0.12), GOLD))
		b.add_theme_stylebox_override("hover", _box(Color(0.55, 0.4, 0.15), GOLD))
	_detail.add_child(b)
	if why != "" and lv < mx:
		_detail.add_child(_label(why if why != "휘장 부족" else "휘장이 %d개 더 필요합니다" % (int(u.c[lv]) - Meta.badges()), 14, RED, font_r))
	var rb := _btn("1단계 환불" + ("  (휘장 +%d)" % int(u.c[lv - 1]) if lv > 0 else ""), refund.bind(sel), Vector2(340, 40))
	rb.disabled = lv <= 0
	_detail.add_child(rb)


func _box(bg: Color, edge: Color, m := 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = edge
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(5)
	sb.set_content_margin_all(m)
	return sb


func _btn(t: String, cb: Callable, sz := Vector2(110, 40)) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = sz
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_stylebox_override("normal", _box(Color(0.13, 0.11, 0.09), EDGE))
	b.add_theme_stylebox_override("hover", _box(Color(0.2, 0.16, 0.11), GOLD))
	b.add_theme_stylebox_override("pressed", _box(Color(0.25, 0.19, 0.1), GOLD))
	b.add_theme_stylebox_override("disabled", _box(Color(0.1, 0.09, 0.08), Color(0.3, 0.26, 0.2)))
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.46, 0.4))
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


func _label(s: String, sz: int, c: Color, f: Font) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
