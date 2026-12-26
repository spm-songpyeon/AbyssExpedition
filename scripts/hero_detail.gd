class_name HeroDetail
extends Control
## 원정 준비 1단계 · 영웅 고르기 (title.gd 가 띄워요)
## 왼쪽: 영웅마다 다른 배경 앞의 큰 일러스트 — 고르면 전신에서 얼굴로 파고들어요
## 오른쪽: 얼굴 열 칸(고른 영웅만 색이 있어요) · 소개 · 능력표 · 빌드 두 장
## 빌드를 누르면 왼쪽이 전투 장면(battle_show.gd)으로 바뀌고, 그 아래에 패시브·Q W E R 설명이 나와요

const Fit := preload("res://scripts/phone_fit.gd")   # 휴대폰 화면 맞춤 (세로 화면)
const UI := preload("res://scripts/pick_ui.gd")
const Battle := preload("res://scripts/battle_show.gd")
const ORDER := ["glad", "pal", "barb", "trk", "sni", "gun", "ele", "nec", "pri", "bard"]
const KEYS := ["패시브", "Q", "W", "E", "R"]
## 능력표 칸 (1~5, 영웅끼리 견준 느낌): 공격력 · 방어력 · 이동 · 사거리 · 지원 · 난이도
const STAT := {"glad": [4, 4, 3, 1, 1, 2], "pal": [3, 5, 2, 1, 4, 2], "barb": [5, 4, 3, 1, 1, 3], "trk": [4, 2, 4, 4, 1, 3], "sni": [5, 1, 3, 5, 1, 4],
	"gun": [4, 2, 4, 3, 1, 3], "ele": [5, 1, 2, 3, 1, 4], "nec": [4, 2, 2, 3, 2, 3], "pri": [2, 2, 3, 3, 5, 2], "bard": [2, 2, 4, 3, 5, 4]}

var hero := "glad"
var build := ""
var font: Font
var top := 62.0              # 위쪽 줄 높이 (title.gd 가 정해요)
var on_pick: Callable        # (영웅, 빌드) 가 바뀔 때
var on_next: Callable        # 다음 화면으로
var side := 0.0              # 멀티: 왼쪽에 동료·채팅 칸이 차지하는 폭 (가로 화면)
var head := 0.0              # 멀티: 위쪽에 동료 칸이 차지하는 높이 (세로 화면)
var lock := false            # 멀티: 확정했으면 취소할 때까지 바꿀 수 없어요 (구경은 돼요)
var chat_r := Rect2()        # 멀티, 세로 화면: 채팅 단추 자리
var fight := false           # 전투 장면을 보는 중
var _slot := 1               # 0 = 패시브, 1~4 = Q W E R
var _on := false             # 이 화면이 앞에 나와 있는지
var _stage: Stage
var _low: TextureRect        # 이름 뒤 그늘
var _names: VBoxContainer
var _role: Label
var _who: Label
var _view: Button            # 전신 보기 ↔ 얼굴 보기 ↔ 전투 장면 닫기
var _next: Button
var _panel: Panel
var _faces: Array = []
var _info: VBoxContainer
var _nm: Label
var _tag: Label
var _stars: Label
var _bio: Label
var _thin: Font
var _radar: Radar
var _high: Control
var _nums: VBoxContainer
var _bhead: Label
var _builds: Array = []
var _bt_box: Panel           # 전투 장면 테두리
var _bt: TextureRect
var _bt_cap: Label
var _bt_all: Button
var _chips: Array = []
var _txt: RichTextLabel


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_stage = Stage.new()
	add_child(_stage)
	_low = UI.shade(Color(0.02, 0.012, 0.02, 0.0), Color(0.02, 0.012, 0.02, 0.94), Vector2(0, 0), Vector2(0, 0.82))
	add_child(_low)
	_high = UI.shade(Color(0.02, 0.012, 0.02, 0.72), Color(0.02, 0.012, 0.02, 0.0), Vector2(0, 0), Vector2(0, 1))   # 밝은 배경에서도 위쪽 글씨가 보이게
	add_child(_high)
	_names = VBoxContainer.new()
	_names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_names.add_theme_constant_override("separation", -4)
	add_child(_names)
	_role = UI.lab("", UI.fs(17), UI.GOLD, font, 6)
	_names.add_child(_role)
	_who = UI.lab("", 56, Color.WHITE, font, 10)
	_names.add_child(_who)
	_panel = Panel.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_make_battle()
	for h in ORDER:
		var f := Face.new()
		f.setup(h)
		f.pressed.connect(pick.bind(h))
		add_child(f)
		_faces.append(f)
	_make_info()
	_view = _small("", _swap_view)
	add_child(_view)
	_next = UI.big("에피소드 선택", font, func(): on_next.call(), true)
	add_child(_next)
	_fill(true)


func _make_info() -> void:
	_info = VBoxContainer.new()
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info.add_theme_constant_override("separation", 3)
	add_child(_info)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	_info.add_child(row)
	_nm = UI.lab("", UI.fs(22), Color.WHITE, font)
	row.add_child(_nm)
	_tag = UI.lab("", UI.fs(13), UI.DIM, font)
	_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tag.size_flags_vertical = Control.SIZE_SHRINK_END
	_tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(_tag)
	var d := UI.lab("난이도", UI.fs(13), UI.DIM, font)
	d.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(d)
	_stars = UI.lab("", UI.fs(15), UI.GOLD, font)
	_stars.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(_stars)
	_thin = load("res://fonts/Pretendard-Regular.otf")
	_bio = UI.lab("", UI.fs(14), Color(0.87, 0.83, 0.76), _thin)
	_info.add_child(_bio)
	_radar = Radar.new()
	_radar.font = font
	add_child(_radar)
	_nums = VBoxContainer.new()
	_nums.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nums.add_theme_constant_override("separation", 0)
	add_child(_nums)
	for s in ["체력", "방어력", "사거리", "이동 속도"]:
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var b := UI.box(Color(0, 0, 0, 0), Color(0.3, 0.24, 0.16, 0.8), 0, 0)
		b.border_width_bottom = 1
		p.add_theme_stylebox_override("panel", b)
		var hb := HBoxContainer.new()
		p.add_child(hb)
		var a := UI.lab(s, UI.fs(14), UI.DIM, font)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(a)
		hb.add_child(UI.lab("", UI.fs(15), UI.TXT, font))
		_nums.add_child(p)
	_bhead = UI.lab("빌드 · 누르면 전투 장면이 나옵니다", UI.fs(13), UI.DIM, font)
	add_child(_bhead)
	for i in 2:
		var c := BuildCard.new()
		c.setup(font)
		c.pressed.connect(func(): _pick_build(c.id))
		add_child(c)
		_builds.append(c)


func _make_battle() -> void:
	_bt_box = Panel.new()
	_bt_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_bt_box.add_theme_stylebox_override("panel", UI.box(Color.BLACK, UI.GOLD, 2, 6))
	add_child(_bt_box)
	_bt = Battle.new()
	_bt.cast.connect(_on_cast)
	_bt_box.add_child(_bt)
	_bt_cap = UI.lab("", UI.fs(14), Color(1, 0.88, 0.6), font)
	_bt_cap.add_theme_stylebox_override("normal", UI.box(Color(0.04, 0.03, 0.03, 0.8), Color(0, 0, 0, 0), 0, 5, 6))
	_bt_box.add_child(_bt_cap)
	_bt_all = _small("처음부터 이어 보기", func():
		_slot = 1
		_bt.all()
		_text())
	_bt_box.add_child(_bt_all)
	for i in 5:
		var c := Chip.new()
		c.setup(i, font)
		c.pressed.connect(_pick_slot.bind(i))
		add_child(c)
		_chips.append(c)
	_txt = UI.rich(15, font)
	add_child(_txt)
	for n in _fight_nodes():
		n.visible = false


## 작은 단추
func _small(s: String, cb: Callable) -> Button:
	var b := UI.word(s, 15, UI.TXT, font, cb)
	b.custom_minimum_size.y = 46 if Game.touch else 34
	for st in [["normal", 0.75, UI.EDGE], ["hover", 0.9, UI.GOLD], ["pressed", 0.95, UI.GOLD]]:
		var x := UI.box(Color(0.06, 0.045, 0.04, st[1]), st[2], 1, 6)
		x.content_margin_left = 14
		x.content_margin_right = 14
		b.add_theme_stylebox_override(st[0], x)
	return b


func _fight_nodes() -> Array:
	return [_bt_box, _txt] + _chips


func _panel_nodes() -> Array:
	return [_info, _radar, _nums, _bhead] + _builds


func enter(wait := 0.0) -> void:
	visible = true
	_on = true
	lay()
	_panel.modulate.a = 0.0
	UI.tw(_panel).tween_property(_panel, "modulate:a", 1.0, 0.25).set_delay(wait)
	for i in _faces.size():
		UI.slide(_faces[i], Vector2(50, 0), wait + 0.03 * (i % 5) + 0.05 * (i / 5), 0.28)
	var l := _panel_nodes()
	for i in l.size():
		UI.slide(l[i], Vector2(60, 0), wait + 0.14 + i * 0.035, 0.3)
	UI.slide(_next, Vector2(0, 50), wait + 0.3, 0.28)
	UI.slide(_view, Vector2(0, 50), wait + 0.34, 0.28)
	_stage.modulate.a = 0.0
	UI.tw(_stage).tween_property(_stage, "modulate:a", 1.0, 0.35).set_delay(wait)
	if fight:   # 전투 장면을 보다가 넘어갔으면 그대로 이어서
		for n in _fight_nodes():
			UI.slide(n, Vector2(0, 40), wait + 0.2, 0.28)
		_bt.play(hero, build)
	else:
		_stage.intro(wait)
		UI.slide(_names, Vector2(-40, 0), wait + 0.25, 0.35)


func leave() -> void:
	_on = false
	_bt.stop()
	for n in [_panel, _stage]:
		UI.tw(n).tween_property(n, "modulate:a", 0.0, 0.2)
	for n in _faces + _panel_nodes():
		UI.off(n, Vector2(50, 0), 0.0, 0.17)
	for n in [_names, _next, _view] + (_fight_nodes() if fight else []):
		UI.off(n, Vector2(0, 40), 0.0, 0.16)
	get_tree().create_timer(0.3).timeout.connect(func():
		if not _on:   # 그새 다시 들어왔으면 그대로
			visible = false)


## 멀티: 큰 단추의 글. plain = 넘어가는 단추가 아니라 취소 (화살표를 빼고 어둡게)
func next_text(s: String, plain: bool) -> void:
	if _next.text == s:
		return
	_next.text = s
	_next.add_theme_font_size_override("font_size", UI.fs(22 if s.length() < 11 else 17))
	_next.self_modulate = Color(0.7, 0.68, 0.66) if plain else Color.WHITE
	if plain:
		_next.set_meta("plain", true)
	else:
		_next.remove_meta("plain")
	_next.queue_redraw()


## 방향키: 좌우 = 옆 영웅, 위아래 = 다른 줄 (dy = 한 줄은 다섯 칸)
func move(d: int, dy := 0) -> void:
	pick(ORDER[posmod(ORDER.find(hero) + d + dy * 5, ORDER.size())])


## 글쇠: 1·2 = 빌드, Q W E R = 스킬 (전투 장면을 볼 때). 썼으면 true
func key(ev: InputEvent) -> bool:
	if not ev is InputEventKey or ev.is_echo():
		return false
	var k: int = ev.physical_keycode
	if k in [KEY_1, KEY_KP_1, KEY_2, KEY_KP_2]:
		_pick_build(str(DB.builds[hero][0 if k in [KEY_1, KEY_KP_1] else 1].id))
		return true
	var i := [KEY_Q, KEY_W, KEY_E, KEY_R].find(k)
	if i >= 0:
		if not fight:
			_pick_build(build)
		_pick_slot(i + 1)
		return true
	return false


## 뒤로: 전투 장면을 보고 있으면 그것부터 닫아요
func back() -> bool:
	if fight:
		_set_fight(false)
		return true
	return false


func pick(h: String) -> void:
	if lock and h != hero:
		return
	if h == hero:
		if fight:
			_set_fight(false)
		return
	hero = h
	build = ""
	Sfx.play("ui_click")
	if fight:
		_set_fight(false, false)
	_fill(true)


func _bdef() -> Dictionary:
	for b in DB.builds.get(hero, []):
		if str(b.id) == build:
			return b
	return {}


## 고른 영웅으로 채우기 (fresh = 영웅이 바뀜 → 전신에서 얼굴로 다시 파고들어요)
func _fill(fresh := false) -> void:
	var bl: Array = DB.builds.get(hero, [])
	if _bdef().is_empty():
		build = str(bl[0].id)
	var hd: Dictionary = DB.heroes[hero]
	for f in _faces:
		f.on = f.h == hero
	_role.text = str(hd.name)
	_who.text = str(hd.who)
	_nm.text = str(hd.name)
	_tag.text = str(hd.role)
	_stars.text = "★".repeat(STAT[hero][5]) + "☆".repeat(5 - STAT[hero][5])
	_radar.to = STAT[hero].slice(0, 5)
	for i in 2:
		_builds[i].fill(hero, bl[i])
	_fill_build(fresh)


func _fill_build(fresh := false) -> void:
	for c in _builds:
		c.set_on(c.id == build)
	_stage.show_hero(hero, build, fresh and is_inside_tree() and _on)
	var b := _bdef()
	var hd: Dictionary = DB.heroes[hero]
	var melee: bool = int(hd.get("melee", 0)) == 1 and str(b.pas.get("id", "")) != "axes"   # Player.is_melee 와 같게
	var v := [float(hd.hp) + (float(Player.MELEE_HP.get(hero, 0.0)) if melee else 0.0), float(hd.ar), float(hd.rng) + (Player.MELEE_RNG if melee else 0.0), float(hd.spd)]
	for i in 4:
		_nums.get_child(i).get_child(0).get_child(1).text = SkillText._n(v[i])
	_bt_cap.text = "%s · %s" % [DB.heroes[hero].name, b.n]
	for i in 5:
		_chips[i].fill(str(b.pas.n) if i == 0 else str(b.sk[i - 1].n), _icon(i))
	_text()
	_view_text()
	if on_pick.is_valid():
		on_pick.call(hero, build)
	if _on and fresh:
		UI.slide(_names, Vector2(-40, 0), 0.05, 0.35)
		for n in [_info, _radar, _nums]:
			UI.slide(n, Vector2(24, 0), 0.0, 0.22)
	lay()
	lay.call_deferred()   # 글자 칸 크기가 새 글에 맞춰진 다음 한 번 더


func _pick_build(id: String) -> void:
	var same := id == build
	if lock and not same:
		return
	build = id
	Sfx.play("ui_click")
	_slot = 1
	if not same:
		_fill_build()
	if fight:
		if not same:
			_bt.play(hero, build)
			_text()
	else:
		_set_fight(true)


## 스킬 단추: 그 스킬만 되풀이. 패시브는 설명만 바꿔요 (장면은 그대로)
func _pick_slot(i: int) -> void:
	Sfx.play("ui_click")
	_slot = i
	if i > 0:
		_bt.only(i - 1)
	_text()


func _on_cast(i: int) -> void:   # 지금 나오는 스킬이 저절로 켜져요 (패시브를 읽는 중이면 두고)
	if _slot != 0 and _slot != i + 1:
		_slot = i + 1
		_text()


func _set_fight(v: bool, move_cam := true) -> void:
	fight = v
	_stage.dim = v
	if v:
		lay()
		for n in _fight_nodes():
			n.visible = true
			UI.slide(n, Vector2(0, 46), 0.0, 0.26)
		UI.off(_names, Vector2(0, 30), 0.0, 0.15)
		_bt.play(hero, build)
		_text()
	else:
		_bt.stop()
		for n in _fight_nodes():
			UI.off(n, Vector2(0, 40), 0.0, 0.15)
		get_tree().create_timer(0.17).timeout.connect(func():
			if not fight:
				for n in _fight_nodes():
					n.visible = false)
		if move_cam:
			UI.slide(_names, Vector2(0, 30), 0.1, 0.25)
	_view_text()
	if Fit.tall:
		for n in [_info, _radar, _nums]:   # 세로 화면은 이 자리에 스킬 설명이 들어와요
			n.visible = not v


func _swap_view() -> void:
	if fight:
		_set_fight(false)
	else:
		_stage.near = not _stage.near
		_view_text()


func _view_text() -> void:
	_view.text = "‹  일러스트 보기" if fight else ("전신 보기" if _stage.near else "얼굴 보기")
	_view.size = Vector2.ZERO
	lay.call_deferred()


func _icon(i: int) -> Texture2D:
	var a := "res://art/icons/skill/%s_%s_%s.png" % [hero, build, "pqwer"[i]]
	if ResourceLoader.exists(a):
		return DB.tex(a)
	a = "res://art/icons/skill/%s_%s.png" % [hero, "pqwer"[i]]
	return DB.tex(a) if ResourceLoader.exists(a) else null


func _text() -> void:
	for i in 5:
		_chips[i].set_on(i == _slot)
	var b := _bdef()
	if _slot == 0:
		_txt.text = "[b][color=#f2c14e]패시브 · %s[/color][/b]   [color=#9c958a]항상 적용[/color]\n%s" % [b.pas.n, _body(str(b.pas.d))]
	else:
		var k: Dictionary = b.sk[_slot - 1]
		var dm := SkillText.dmg_line(k)
		_txt.text = "[b][color=#f2c14e]%s · %s[/color][/b]   [color=#9c958a]재사용 대기시간 %s초 · 마나 %s%s[/color]\n%s" % [KEYS[_slot], k.n, SkillText._n(float(k.cd)), SkillText._n(float(k.mp)), " · " + dm.strip_edges().trim_suffix(" ·") if dm != "" else "", _body(str(k.d))]
	_bt_all.visible = _bt.slot >= 0
	_fit_text.call_deferred()


## 스킬 설명 줄바꿈 (칸 폭에 맞춰 낱말에서만)
func _body(s: String) -> String:
	var out := PackedStringArray()
	for p in s.split("\n"):
		out.append("\n".join(UI._lines(p.split(" ", false), _thin, UI.fs(15), maxf(200.0, _txt.size.x - 8.0))))
	return "\n".join(out)


func _fit_text() -> void:
	UI.shrink(_txt, _txt.get_meta("room", 200.0), 15)


func _process(dt: float) -> void:
	if not visible:
		return
	if fight:
		for i in range(1, 5):
			_chips[i].bar(_bt.part() if i == _slot else 0.0)


## 자리 잡기 (창 크기가 바뀌거나 휴대폰을 돌릴 때)
func lay() -> void:
	if _next == null or size.x < 10.0:
		return
	if Fit.tall:
		_lay_tall()
	else:
		_lay_wide()
	_bt.position = Vector2(2, 2)
	_bt.size = _bt_box.size - Vector2(4, 4)
	_bt_cap.position = Vector2(12, 12)
	_bt_cap.size = Vector2.ZERO
	_bt_all.size = _bt_all.get_combined_minimum_size()
	_bt_all.position = Vector2(_bt_box.size.x - _bt_all.size.x - 12, 12)
	_fit_text.call_deferred()


func _wrap_bio(w: float) -> void:
	_bio.text = UI.wrap(str(DB.heroes[hero].bio), _thin, UI.fs(14), w)


func _lay_wide() -> void:
	var w := size.x
	var h := size.y
	var pw := clampf(w * 0.319, 408.0, 520.0)     # 오른쪽 판
	var lw := w - pw
	var pad := 14.0
	var iw := pw - pad * 2
	var x0 := lw + pad
	UI.put(_stage, Rect2(0, 0, lw, h))
	_stage.off = side * 0.42
	_stage.lay()
	UI.put(_low, Rect2(0, h * 0.54, lw, h * 0.46))
	UI.put(_high, Rect2(0, 0, lw, top + 30))
	var bx := UI.box(Color(0.045, 0.032, 0.038, 0.97), Color(0.3, 0.23, 0.14), 0, 0)
	bx.border_width_left = 1
	_panel.add_theme_stylebox_override("panel", bx)
	UI.put(_panel, Rect2(lw, 0, pw, h))
	# 얼굴 열 칸
	var g := 5.0
	var fw := (iw - g * 4) / 5.0
	var fh := clampf(fw * 0.95, 60.0, (h - top) * 0.13)
	for i in 10:
		UI.put(_faces[i], Rect2(x0 + (i % 5) * (fw + g), top + (i / 5) * (fh + g), fw, fh))
	var y := top + fh * 2 + g + 12
	# 소개
	_wrap_bio(iw)
	UI.put(_info, Rect2(x0, y, iw, 0))
	y += _info.get_combined_minimum_size().y + 8
	# 빌드 두 장은 아래에서부터, 남는 자리에 능력표
	var bh := maxf(clampf(h * 0.13, 94.0, 128.0), maxf(_builds[0].need(iw), _builds[1].need(iw)))
	var by := h - 14 - bh * 2 - 8
	for i in 2:
		UI.put(_builds[i], Rect2(x0, by + i * (bh + 8), iw, bh))
	var hh := _bhead.get_combined_minimum_size().y
	UI.put(_bhead, Rect2(x0, by - hh - 5, iw, hh))
	var room := by - hh - 12 - y
	var rh := minf(room, h * 0.29)
	var rw := minf(iw * 0.54, rh * 1.28)
	UI.put(_radar, Rect2(x0, y + (room - rh) / 2.0, rw, rh))
	UI.put(_nums, Rect2(x0 + rw + 12, y + (room - rh) / 2.0 + rh * 0.08, iw - rw - 12, rh * 0.84))
	# 왼쪽
	var bw := 250.0
	var bb := 58.0
	UI.put(_next, Rect2((lw - bw) / 2.0, h - bb - 12, bw, bb))
	_view.size = _view.get_combined_minimum_size()
	UI.put(_view, Rect2(26, h - 12 - bb / 2.0 - _view.size.y / 2.0, _view.size.x, _view.size.y))
	_names.size = _names.get_combined_minimum_size()
	UI.put(_names, Rect2(34, h - 88 - _names.size.y, _names.size.x, _names.size.y))
	# 전투 장면: 16:9, 그 아래에 단추 다섯 칸과 설명
	var ch := 54.0
	var th := 74.0 if not Game.touch else 88.0
	var room_h := h - top - (bb + 24) - ch - th - 20
	var vw := minf(lw - 48 - maxf(0.0, side - 8.0), room_h * 16.0 / 9.0)
	var vh := vw * 9.0 / 16.0
	UI.put(_bt_box, Rect2((lw - vw) / 2.0 if side <= 0.0 else side + 16.0 + (lw - 40.0 - side - vw) / 2.0, top + (room_h - vh) / 2.0, vw, vh))
	var cy := top + room_h + 8
	var cw := (lw - 48 - 4 * 7.0) / 5.0
	for i in 5:
		UI.put(_chips[i], Rect2(24 + i * (cw + 7), cy, cw, ch))
	_txt.set_meta("room", th)
	UI.put(_txt, Rect2(26, cy + ch + 8, lw - 52, th))


## 세로 화면: 일러스트(전투 장면) → 얼굴 두 줄 → 소개·능력표(전투를 볼 때는 스킬 설명) → 빌드 두 장 → 다음
func _lay_tall() -> void:
	var w := size.x
	var h := size.y
	var x0 := 24.0
	var iw := w - 48
	var g := 7.0
	var fw := (iw - g * 4) / 5.0
	var fh := 82.0
	var bb := 72.0
	UI.put(_next, Rect2(x0, h - bb - 20, iw, bb))
	UI.put(_high, Rect2(0, 0, w, top + 20))
	var bw := (iw - 10) / 2.0
	var bh := maxf(118.0, maxf(_builds[0].need(bw), _builds[1].need(bw)))
	var by := h - bb - 34 - bh
	for i in 2:
		UI.put(_builds[i], Rect2(x0 + i * (bw + 10), by, bw, bh))
	var hh := _bhead.get_combined_minimum_size().y
	UI.put(_bhead, Rect2(x0, by - hh - 5, iw, hh))
	_wrap_bio(iw)
	var ih := _info.get_combined_minimum_size().y
	var rh := 178.0
	var mid := ih + 8 + rh          # 소개 + 능력표
	var my := by - hh - 12 - mid
	var fy := my - 14 - fh * 2 - g
	for i in 10:
		UI.put(_faces[i], Rect2(x0 + (i % 5) * (fw + g), fy + (i / 5) * (fh + g), fw, fh))
	UI.put(_info, Rect2(x0, my, iw, 0))
	UI.put(_radar, Rect2(x0 + 10, my + ih + 8, rh * 1.4, rh))
	UI.put(_nums, Rect2(x0 + rh * 1.4 + 40, my + ih + 18, iw - rh * 1.4 - 40, rh - 20))
	var ah := fy - 12                 # 일러스트 높이 (위쪽 줄 뒤까지)
	UI.put(_stage, Rect2(0, 0, w, ah))
	_stage.lay()
	UI.put(_low, Rect2(0, ah * 0.6, w, ah * 0.4 + 1))
	_panel.add_theme_stylebox_override("panel", UI.box(Color(0.045, 0.032, 0.038, 1.0)))
	UI.put(_panel, Rect2(0, ah, w, h - ah))
	_names.size = _names.get_combined_minimum_size()
	UI.put(_names, Rect2(28, ah - 14 - _names.size.y, _names.size.x, _names.size.y))
	_view.size = _view.get_combined_minimum_size()
	UI.put(_view, Rect2(w - 24 - _view.size.x, ah - 14 - _view.size.y, _view.size.x, _view.size.y))
	chat_r = Rect2(w - 24 - _view.size.x - 138, ah - 14 - _view.size.y, 128, _view.size.y)
	# 전투 장면
	var t0 := top + head
	var vh := minf(ah - t0 - 66, iw * 9.0 / 16.0)
	var vw := minf(iw, vh * 1.9)
	UI.put(_bt_box, Rect2((w - vw) / 2.0, t0 + (ah - t0 - 66 - vh) / 2.0, vw, vh))
	var cw := (iw - 4 * 6.0) / 5.0
	for i in 5:
		UI.put(_chips[i], Rect2(x0 + i * (cw + 6), my, cw, 84))
		_chips[i].tall = true
	_txt.set_meta("room", mid - 96)
	UI.put(_txt, Rect2(x0 + 2, my + 96, iw - 4, mid - 96))
	for n in [_info, _radar, _nums]:
		n.visible = not fight


## 왼쪽 무대: 영웅마다 다른 배경 + 떠다니는 알갱이 + 큰 일러스트. zoom 0 = 전신, 1 = 얼굴
class Stage extends Control:
	const UI := preload("res://scripts/pick_ui.gd")
	## 떠다니는 것: 색 · 위로(-)/아래로(+) · 옆으로 · 크기 · 잎처럼 뒤집힘
	const DUST := {"glad": [Color8(255, 170, 80), -26, 14, 2.6, 0], "pal": [Color8(255, 226, 150), -14, 5, 2.4, 0], "barb": [Color8(255, 255, 255), 52, -26, 3.0, 0],
		"trk": [Color8(190, 226, 120), 34, 24, 4.0, 1], "sni": [Color8(120, 230, 255), -20, 8, 2.4, 0], "gun": [Color8(240, 196, 140), 6, 60, 2.0, 0],
		"ele": [Color8(224, 160, 255), -22, 8, 3.0, 0], "nec": [Color8(170, 240, 150), -18, 12, 3.4, 0], "pri": [Color8(255, 246, 214), -12, 8, 2.6, 0], "bard": [Color8(255, 196, 220), 30, -22, 4.0, 1]}
	## 일러스트를 키울 때 생기는 옅은 격자무늬를 없애는 부드러운 확대 (Catmull-Rom). 줄일 때는 보통 방식
	const SMOOTH := "shader_type canvas_item;varying vec4 mc;void vertex(){mc=COLOR;}
void fragment(){vec2 ts=1.0/TEXTURE_PIXEL_SIZE;vec2 d=fwidth(UV*ts);
if(max(d.x,d.y)>0.98){COLOR=texture(TEXTURE,UV)*mc;}else{
vec2 p=UV*ts;vec2 c=floor(p-0.5)+0.5;vec2 f=p-c;
vec2 w0=f*(-0.5+f*(1.0-0.5*f));vec2 w1=1.0+f*f*(-2.5+1.5*f);vec2 w2=f*(0.5+f*(2.0-1.5*f));vec2 w3=f*f*(-0.5+0.5*f);
vec2 w12=w1+w2;vec2 a=(c-1.0)/ts;vec2 b=(c+w2/w12)/ts;vec2 e=(c+2.0)/ts;
vec4 r=textureLod(TEXTURE,vec2(b.x,a.y),0.0)*w12.x*w0.y+textureLod(TEXTURE,vec2(a.x,b.y),0.0)*w0.x*w12.y+textureLod(TEXTURE,b,0.0)*w12.x*w12.y+textureLod(TEXTURE,vec2(e.x,b.y),0.0)*w3.x*w12.y+textureLod(TEXTURE,vec2(b.x,e.y),0.0)*w12.x*w3.y;
float s=w12.x*w0.y+w0.x*w12.y+w12.x*w12.y+w3.x*w12.y+w12.x*w3.y;COLOR=clamp(r/s,0.0,1.0)*mc;}}"
	## 흐린 배경(250×192)을 크게 늘리기: 아주 부드러운 확대 (B-spline) + 층이 안 지게 아주 약한 알갱이
	const SOFT := "shader_type canvas_item;varying vec4 mc;void vertex(){mc=COLOR;}
void fragment(){vec2 ts=1.0/TEXTURE_PIXEL_SIZE;vec2 p=UV*ts-0.5;vec2 f=fract(p);p-=f;
vec2 w0=(1.0-f)*(1.0-f)*(1.0-f)/6.0;vec2 w1=(4.0-6.0*f*f+3.0*f*f*f)/6.0;vec2 w3=f*f*f/6.0;vec2 w2=1.0-w0-w1-w3;
vec2 g0=w0+w1;vec2 g1=w2+w3;vec2 h0=(p-0.5+w1/g0)/ts;vec2 h1=(p+1.5+w3/g1)/ts;
vec4 c=(texture(TEXTURE,h0)*g0.x+texture(TEXTURE,vec2(h1.x,h0.y))*g1.x)*g0.y+(texture(TEXTURE,vec2(h0.x,h1.y))*g0.x+texture(TEXTURE,h1)*g1.x)*g1.y;
float n=fract(sin(dot(FRAGCOORD.xy,vec2(12.9898,78.233)))*43758.5453)-0.5;COLOR=vec4(c.rgb+n/200.0,1.0)*mc;}"
	var hero := ""
	var off := 0.0           # 멀티: 왼쪽 동료 칸만큼 그림을 오른쪽으로
	var near := true          # 얼굴을 보는지 (전신 보기 단추)
	var dim := false:         # 전투 장면을 볼 때는 뒤에서 어둡게
		set(v):
			dim = v
			_wake()
	var _id := ""
	var _zoom := 0.0
	var _hold := 0.0          # 전신을 잠깐 보여 주는 시간
	var _dim := 0.0
	var _t := 0.0
	var _bg: TextureRect
	var _bg2: TextureRect     # 바뀌기 전 배경 (겹쳐서 스르륵)
	var _art: TextureRect
	var _dust: Control
	var _p: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		_bg2 = _pic()
		_bg = _pic()
		var soft := Shader.new()
		soft.code = SOFT
		for b in [_bg, _bg2]:
			b.material = ShaderMaterial.new()
			b.material.shader = soft
		_art = _pic()
		_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var sh := Shader.new()
		sh.code = SMOOTH
		_art.material = ShaderMaterial.new()
		_art.material.shader = sh
		_dust = Control.new()
		_dust.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dust.draw.connect(_draw_dust)
		add_child(_dust)
		for i in (18 if Game.touch else 34):
			_p.append([Vector2(randf(), randf()), 0.5 + randf() * 1.1, randf() * 6.0, randf() * 9.0])

	func _pic() -> TextureRect:
		var r := UI.pic(null)
		r.stretch_mode = TextureRect.STRETCH_SCALE
		add_child(r)
		return r

	func lay() -> void:
		_dust.size = size
		_place()

	func intro(wait: float) -> void:
		_zoom = 0.0
		_hold = wait + 0.45
		_place()

	func show_hero(h: String, b: String, fresh: bool) -> void:
		var id := UI.full_id(h, b)
		if id == _id:
			return
		_id = id
		if h != hero:
			hero = h
			_bg2.texture = _bg.texture
			_bg.texture = load("res://art/menu/scn_%s.png" % h)
			if fresh:
				_bg.modulate.a = 0.0
				UI.tw(_bg).tween_property(_bg, "modulate:a", 1.0, 0.35)
				intro(0.0)
		_art.texture = load("res://art/portraits/big/%s.webp" % id)   # 큰 그림이라 고른 영웅 것만 들고 있어요
		if fresh:
			_art.modulate.a = 0.0
			UI.tw(_art).tween_property(_art, "modulate:a", 1.0, 0.25)
		_place()

	func _wake() -> void:
		set_process(true)

	func _process(dt: float) -> void:
		if not is_visible_in_tree():
			return
		_t += dt
		_hold = maxf(0.0, _hold - dt)
		var to := 1.0 if near and _hold <= 0.0 else 0.0
		_zoom = move_toward(lerpf(_zoom, to, 1.0 - exp(-4.2 * dt)), to, dt * 0.04)
		_dim = move_toward(_dim, 1.0 if dim else 0.0, dt * 4.0)
		var v := lerpf(1.0, 0.32, _dim)
		self_modulate = Color.WHITE
		_art.self_modulate = Color(v, v, v)
		_bg.self_modulate = Color(v, v, v)
		_dust.visible = _dim < 0.5
		_place()
		if _dust.visible:
			var q: Array = DUST[hero]
			for p in _p:
				p[3] += dt
				p[0].y = fposmod(p[0].y + q[1] * p[1] * dt / maxf(1.0, size.y), 1.0)
				p[0].x = fposmod(p[0].x + (q[2] + sin(p[3] * 1.3 + p[2]) * 14.0) * p[1] * dt / maxf(1.0, size.x), 1.0)
			_dust.queue_redraw()

	func _place() -> void:
		if _art.texture == null or size.x < 10.0:
			return
		var s := size
		var sway := Vector2(-sin(_t / 3.1) * 4.0, sin(_t / 1.5) * 2.4)
		# 배경: 칸을 덮고, 얼굴로 갈 때 함께 조금 다가가요
		var bk := maxf(s.x / 500.0, s.y / 384.0) * lerpf(1.06, 1.26, _zoom)
		var bs := Vector2(500, 384) * bk
		for b in [_bg, _bg2]:
			b.size = bs
			b.position = (s - bs) / 2.0 + Vector2(sin(_t / 3.1) * 5.0, cos(_t / 3.7) * 3.0)
		# 일러스트: 전신(칸 안에 다 들어오게) → 얼굴(칸 가운데 위쪽)
		var a := Vector2(_art.texture.get_size())
		var u := a.y / 600.0                          # FACE 는 높이 600 그림에서 잰 자리
		var k0 := minf(s.y * 0.89 / a.y, s.x * 0.92 / a.x)
		var p0 := Vector2(s.x / 2.0 - a.x * k0 / 2.0, s.y * 0.98 - a.y * k0)
		var k1 := maxf(s.y * 2.64 / a.y, s.x * 1.5 / a.y)
		var p1: Vector2 = Vector2(s.x * 0.493, s.y * 0.47) - UI.FACE[_id] * u * k1
		_art.size = a * lerpf(k0, k1, _zoom)
		_art.position = p0.lerp(p1, _zoom) + sway + Vector2(off, 0)

	func _draw_dust() -> void:
		var q: Array = DUST[hero]
		for p in _p:
			var c: Color = Color(q[0], 0.35 + 0.45 * absf(sin(p[3] + p[2])))
			var at: Vector2 = p[0] * _dust.size
			var r: float = q[3] * p[1]
			if q[4]:
				_dust.draw_set_transform(at, p[3] * 1.1 + p[2], Vector2(1.8, 0.35 + 0.6 * absf(sin(p[3] * 1.7))))
				_dust.draw_circle(Vector2.ZERO, r, c)
			else:
				_dust.draw_set_transform(Vector2.ZERO)
				_dust.draw_circle(at, r * 1.9, Color(c, c.a * 0.22), true, -1.0, true)
				_dust.draw_circle(at, r * 0.75, c, true, -1.0, true)


## 얼굴 한 칸: 안 고르면 흑백, 올려 두거나 고르면 색이 돌아와요
class Face extends Button:
	const UI := preload("res://scripts/pick_ui.gd")
	const GRAY := "shader_type canvas_item;uniform float k=0.0;varying vec4 mc;void vertex(){mc=COLOR;}void fragment(){vec4 c=texture(TEXTURE,UV);float g=dot(c.rgb,vec3(.3,.59,.11));COLOR=vec4(mix(vec3(g)*.62,c.rgb,k),c.a)*mc;}"
	static var _sh: Shader
	var h := ""
	var on := false:
		set(v):
			on = v
			queue_redraw()
	var _k := 0.0
	var _tint: Panel
	var _im: TextureRect
	var _edge: StyleBoxFlat

	func setup(id: String) -> void:
		h = id
		focus_mode = Control.FOCUS_NONE
		clip_contents = true
		tooltip_text = "%s · %s" % [DB.heroes[h].name, DB.heroes[h].who]
		for st in ["normal", "hover", "pressed", "focus"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		if _sh == null:
			_sh = Shader.new()
			_sh.code = GRAY
		_tint = Panel.new()
		_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_tint)
		_im = UI.pic(null)
		_im.stretch_mode = TextureRect.STRETCH_SCALE
		_im.material = ShaderMaterial.new()
		_im.material.shader = _sh
		var id0 := UI.full_id(h, str(DB.builds[h][0].id))
		_im.texture = DB.tex("res://art/portraits/full/%s.png" % id0)
		add_child(_im)
		_im.set_meta("face", UI.FACE[id0])
		_edge = UI.box(Color(0, 0, 0, 0), UI.EDGE, 1, 4)
		_edge.draw_center = false
		var ov := Control.new()
		ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ov.set_anchors_preset(Control.PRESET_FULL_RECT)
		ov.draw.connect(func(): ov.draw_style_box(_edge, Rect2(Vector2.ZERO, ov.size)))
		add_child(ov)
		_edge.changed.connect(ov.queue_redraw)
		resized.connect(_put)
		_look()

	func _put() -> void:
		var k := size.y / 150.0 * 1.08        # 얼굴 둘레 약 140px 이 칸 높이
		_im.size = Vector2(_im.texture.get_size()) * k
		_im.position = size * Vector2(0.5, 0.5) - _im.get_meta("face") * k

	func _look() -> void:
		_im.material.set_shader_parameter("k", _k)
		var c := Color(UI.TINT[h])
		var g := c.get_luminance() * 0.5
		_tint.add_theme_stylebox_override("panel", UI.box(Color(g, g, g).lerp(c, _k), Color(0, 0, 0, 0), 0, 4))
		_edge.border_color = UI.EDGE.lerp(UI.GOLD, _k)
		_edge.set_border_width_all(3 if on else 1)

	func _process(dt: float) -> void:
		var to := 1.0 if on else (0.6 if is_hovered() and not Game.touch else 0.0)
		if _k != to or (_edge.border_width_left == 3) != on:
			_k = move_toward(_k, to, dt * 6.0)
			_look()


## 다섯 모 능력표 (영웅이 바뀌면 부드럽게 옮겨 가요)
class Radar extends Control:
	const NAMES := ["공격력", "방어력", "이동", "사거리", "지원"]
	var font: Font
	var to: Array = [3, 3, 3, 3, 3]
	var _v := [0.0, 0.0, 0.0, 0.0, 0.0]

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(dt: float) -> void:
		var go := false
		for i in 5:
			var n := lerpf(_v[i], float(to[i]), 1.0 - exp(-11.0 * dt))
			if absf(n - _v[i]) > 0.002:
				_v[i] = n
				go = true
		if go:
			queue_redraw()

	func _draw() -> void:
		var fs := 15 if Game.touch else 13
		var r := minf((size.y - fs * 2.6) / 1.81, (size.x - fs * 6.2) / 1.9)
		if r < 12.0:
			return
		var c := Vector2(size.x / 2.0, fs * 1.4 + r)
		var pt := func(i: int, k: float) -> Vector2: return c + Vector2.from_angle(-PI / 2 + i * TAU / 5.0) * r * k
		for ring in [0.25, 0.5, 0.75, 1.0]:
			var q := PackedVector2Array()
			for i in 6:
				q.append(pt.call(i % 5, ring))
			draw_polyline(q, Color(0.36, 0.28, 0.17, 0.9), 1.0, true)
		for i in 5:
			draw_line(c, pt.call(i, 1.0), Color(0.27, 0.21, 0.13), 1.0, true)
		var s := PackedVector2Array()
		for i in 5:
			s.append(pt.call(i, maxf(0.04, _v[i] / 5.0)))
		draw_colored_polygon(s, Color(0.96, 0.78, 0.36, 0.38))
		s.append(s[0])
		draw_polyline(s, Color(1, 0.84, 0.48), 2.0, true)
		for i in 5:
			var tw := font.get_string_size(NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var p: Vector2 = pt.call(i, 1.0)
			var at := [Vector2(-tw / 2, -6), Vector2(5, 3), Vector2(-tw * 0.4, fs + 3), Vector2(-tw * 0.6, fs + 3), Vector2(-tw - 5, 3)]
			draw_string(font, p + at[i], NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.85, 0.8, 0.72))


## 빌드 한 장: 전투 그림 · 이름 · 갈래 · 한 줄 소개
class BuildCard extends Button:
	const UI := preload("res://scripts/pick_ui.gd")
	const TW := 124.0
	var id := ""
	var _im: TextureRect
	var _v: VBoxContainer
	var _n: Label
	var _t: Label
	var _d: Label
	var _say := ""

	func setup(f: Font) -> void:
		toggle_mode = true
		focus_mode = Control.FOCUS_NONE
		var a := UI.pill(func(): pass)
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			add_theme_stylebox_override(st, a.get_theme_stylebox(st))
		a.free()
		_im = UI.pic(null)
		_im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_im.clip_contents = true
		add_child(_im)
		var pl := Control.new()   # 재생 표시
		pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pl.set_anchors_preset(Control.PRESET_FULL_RECT)
		pl.draw.connect(func():
			var c := pl.size / 2.0
			pl.draw_circle(c, 15, Color(0, 0, 0, 0.55))
			pl.draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -8), c + Vector2(9, 0), c + Vector2(-5, 8)]), Color(1, 1, 1, 0.95)))
		_im.add_child(pl)
		_v = VBoxContainer.new()
		_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_v.alignment = BoxContainer.ALIGNMENT_CENTER
		_v.add_theme_constant_override("separation", 1)
		add_child(_v)
		_n = UI.lab("", UI.fs(17), Color(1, 0.89, 0.63), f)
		_t = UI.lab("", UI.fs(12), UI.DIM, f)
		_d = UI.lab("", UI.fs(13), Color(0.85, 0.8, 0.73), load("res://fonts/Pretendard-Regular.otf"))
		_v.minimum_size_changed.connect(_put, CONNECT_DEFERRED)
		for l in [_n, _t, _d]:
			_v.add_child(l)
		resized.connect(_put)

	func fill(h: String, b: Dictionary) -> void:
		id = str(b.id)
		_im.texture = load("res://art/menu/bt_%s_%s.webp" % [h, id])
		_n.text = str(b.n)
		_t.text = str(b.tag)
		_say = str(b.d)
		_put()

	func set_on(v: bool) -> void:
		set_pressed_no_signal(v)
		_im.self_modulate = Color.WHITE if v else Color(0.55, 0.55, 0.58)

	func _pw() -> float:   # 좁은 카드(세로 화면)는 그림을 위에
		return 0.0 if size.x < 340.0 else TW

	func need(w: float) -> float:
		var tw := w - 20.0 if w < 340.0 else w - TW - 26.0
		_d.text = UI.wrap(_say, _d.get_theme_font("font"), _d.get_theme_font_size("font_size"), tw)
		var h := _d.get_combined_minimum_size().y
		h += _n.get_combined_minimum_size().y + _t.get_combined_minimum_size().y + 16
		return h + (74.0 if w < 340.0 else 0.0)

	func _put() -> void:
		if _pw() > 0.0:
			_im.position = Vector2(7, 7)
			_im.size = Vector2(TW, size.y - 14)
			_v.position = Vector2(TW + 17, 4)
			_v.size = Vector2(size.x - TW - 26, size.y - 8)
		else:
			_im.position = Vector2(7, 7)
			_im.size = Vector2(size.x - 14, 72)
			_v.position = Vector2(10, 82)
			_v.size = Vector2(size.x - 20, size.y - 86)


## 전투 장면 아래의 스킬 단추
class Chip extends Button:
	const UI := preload("res://scripts/pick_ui.gd")
	var tall := false:          # 세로 화면: 아이콘 아래에 이름
		set(v):
			tall = v
			_put()
	var _ic: TextureRect
	var _n: Label
	var _k: Label
	var _bar: ColorRect

	func setup(i: int, f: Font) -> void:
		toggle_mode = true
		focus_mode = Control.FOCUS_NONE
		clip_contents = true
		var a := UI.pill(func(): pass)
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			add_theme_stylebox_override(st, a.get_theme_stylebox(st))
		a.free()
		_ic = UI.pic(null)
		add_child(_ic)
		_k = UI.lab(["", "Q", "W", "E", "R"][i], UI.fs(13), UI.GOLD, f, 6)
		add_child(_k)
		_n = UI.lab("", UI.fs(13), UI.TXT, f)
		_n.autowrap_mode = TextServer.AUTOWRAP_WORD
		_n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_n.add_theme_constant_override("line_spacing", -1)
		add_child(_n)
		_bar = ColorRect.new()
		_bar.color = UI.GOLD
		_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_bar)
		resized.connect(_put)

	func fill(n: String, ic: Texture2D) -> void:
		_n.text = n
		_ic.texture = ic
		_put.call_deferred()

	func set_on(v: bool) -> void:
		set_pressed_no_signal(v)

	func bar(k: float) -> void:
		_bar.size = Vector2(size.x * k, 3)
		_bar.position = Vector2(0, size.y - 3)

	func _put() -> void:
		if tall:
			_ic.size = Vector2(38, 38)
			_ic.position = Vector2(size.x / 2 - 19, 5)
			_n.position = Vector2(3, 43)
			_n.size = Vector2(size.x - 6, size.y - 45)
			_n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			_ic.size = Vector2(38, 38)
			_ic.position = Vector2(8, (size.y - 38) / 2)
			_n.position = Vector2(53, 2)
			_n.size = Vector2(size.x - 57, size.y - 4)
			_n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_k.position = _ic.position + Vector2(-3, 20)
