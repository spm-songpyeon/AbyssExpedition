extends Control
## 메인 화면: 싱글플레이 · 멀티플레이 · 게임 종료
## 멀티플레이: 방 만들기 / IP로 참가 / 대기실 (영웅·빌드·준비·채팅) → 방장이 출발. 연결은 scripts/net.gd

const GOLD := Color(0.95, 0.76, 0.31)
const DIM := Color(0.8, 0.75, 0.65)
const PANEL_BG := Color(0.07, 0.06, 0.05, 0.88)
const EDGE := Color(0.55, 0.45, 0.3, 0.9)
const PORT := 24680

var font: Font
var font_r: Font
var _main: Control
var _multi: Control
var _room: Control
var _status: Label


func _ready() -> void:
	font = load("res://fonts/Pretendard-Bold.otf")
	font_r = load("res://fonts/Pretendard-Regular.otf")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = DB.tex("res://art/lobby_bg.jpg")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_main = _build_main()
	_multi = _build_multi()
	_room = _build_room()
	show_screen("multi" if _status.text != "" else "main")


func show_screen(n: String) -> void:
	_main.visible = n == "main"
	_multi.visible = n == "multi"
	_room.visible = n == "room"


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		if _room.visible:
			Net.leave()
			show_screen("multi")
		elif _multi.visible:
			show_screen("main")


# ------------------------------------------------------------------ 메인
func _build_main() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(420, 0)
	box.position = Vector2(-210, -230)
	box.add_theme_constant_override("separation", 14)
	root.add_child(box)
	box.add_child(_label("심연의 원정대", 64, GOLD, true))
	box.add_child(_label("쿼터뷰 픽셀 로그라이크", 16, DIM, true))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	box.add_child(gap)
	box.add_child(_big_btn("싱글플레이", "혼자 원정을 떠나요", func(): get_tree().change_scene_to_file("res://scenes/title.tscn")))
	box.add_child(_big_btn("멀티플레이", "IP로 친구와 함께 (최대 4명)", func(): show_screen("multi")))
	var cb := _small_btn("조작: " + Game.ctrl_name(), Callable())
	cb.pressed.connect(func():
		Game.set_ctrl("keys" if Game.ctrl == "mouse" else "mouse")
		cb.text = "  조작: %s  " % Game.ctrl_name())
	box.add_child(cb)
	box.add_child(_big_btn("게임 종료", "", func(): get_tree().quit(), Color(0.85, 0.55, 0.5)))
	var ver := _label("Godot 버전 · 시험판", 13, Color(0.7, 0.66, 0.6), false)
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.position = Vector2(-220, -34)
	root.add_child(ver)
	return root


func _big_btn(t: String, sub: String, cb: Callable, c := Color.WHITE) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(420, 68 if sub != "" else 56)
	b.focus_mode = Control.FOCUS_NONE
	_style(b)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	b.add_child(v)
	var l := _label(t, 24, c, true)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	if sub != "":
		var s := _label(sub, 13, DIM, true, font_r)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(s)
	b.pressed.connect(cb)
	return b


# ------------------------------------------------------------------ 멀티: 방 만들기 / 참가
const HEROES := ["glad", "pal", "barb", "trk", "sni", "gun", "ele", "nec", "pri", "bard"]
var _nick: LineEdit
var _ip: LineEdit
var _port: LineEdit
var _chat_lines: Array = []
var _my_h := "glad"
var _my_b := ""
var _my_ready := false


## 방 만들기 / IP로 참가
func _build_multi() -> Control:
	var root := _panel_root(Vector2(860, 470), "멀티플레이")
	var body: VBoxContainer = root.get_meta("body")
	var cf := ConfigFile.new()
	cf.load(Game.SETTINGS)
	var nick := HBoxContainer.new()
	nick.add_theme_constant_override("separation", 10)
	nick.add_child(_label("내 이름", 16, Color.WHITE, false))
	_nick = _field(str(cf.get_value("net", "name", "원정대장")), 240)
	_nick.max_length = 12
	nick.add_child(_nick)
	body.add_child(nick)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	body.add_child(cols)
	# 왼쪽: 방 만들기
	var host := _card(410, 250)
	cols.add_child(host)
	var hv: VBoxContainer = host.get_meta("v")
	hv.add_child(_label("방 만들기 (방장)", 20, GOLD, false))
	hv.add_child(_label("내 컴퓨터가 몬스터를 돌리고, 친구가 들어와요.", 14, DIM, false, font_r))
	hv.add_child(_kv("내 IP", _local_ip()))
	hv.add_child(_kv("포트", str(Net.PORT)))
	hv.add_child(_label("같은 와이파이가 아니면 공유기 포트 열기나\n가상 랜(ZeroTier·Tailscale)이 필요해요.", 12, Color(0.75, 0.7, 0.6), false, font_r))
	hv.add_child(_small_btn("방 만들기", _on_host))
	# 오른쪽: 참가하기
	var join := _card(410, 250)
	cols.add_child(join)
	var jv: VBoxContainer = join.get_meta("v")
	jv.add_child(_label("참가하기", 20, GOLD, false))
	jv.add_child(_label("방장에게 받은 IP를 넣으세요.", 14, DIM, false, font_r))
	var ipr := HBoxContainer.new()
	ipr.add_theme_constant_override("separation", 6)
	_ip = _field(str(cf.get_value("net", "ip", "127.0.0.1")), 230)
	ipr.add_child(_ip)
	ipr.add_child(_label(":", 18, Color.WHITE, false))
	_port = _field(str(Net.PORT), 90)
	ipr.add_child(_port)
	jv.add_child(ipr)
	jv.add_child(_label("같은 컴퓨터에서 시험할 때는 127.0.0.1", 12, Color(0.7, 0.66, 0.6), false, font_r))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	jv.add_child(sp)
	jv.add_child(_small_btn("접속", _on_join))
	_status = _label(Net.last_error, 14, Color(1, 0.6, 0.5), true, font_r)
	Net.last_error = ""
	body.add_child(_status)
	body.add_child(_small_btn("← 메인 화면", func(): show_screen("main")))
	Net.roster_changed.connect(_on_roster)
	Net.net_error.connect(_on_net_error)
	Net.chat_msg.connect(_on_chat)
	return root


func _on_net_error(t: String) -> void:
	_status.text = t
	_status.add_theme_color_override("font_color", Color(1, 0.6, 0.5))
	show_screen("multi")


func _on_chat(t: String) -> void:
	_chat_lines.append(t)
	if _chat_lines.size() > 8:
		_chat_lines.pop_front()
	if _room.visible:
		_refresh_room()


func _exit_tree() -> void:
	for sg in [[Net.roster_changed, _on_roster], [Net.net_error, _on_net_error], [Net.chat_msg, _on_chat]]:
		if sg[0].is_connected(sg[1]):
			sg[0].disconnect(sg[1])


func _save_net() -> void:
	var cf := ConfigFile.new()
	cf.load(Game.SETTINGS)
	cf.set_value("net", "name", _nick.text.strip_edges())
	cf.set_value("net", "ip", _ip.text.strip_edges())
	cf.save(Game.SETTINGS)


func _my_name() -> String:
	var n := _nick.text.strip_edges()
	return n if n != "" else "원정대장"


func _on_host() -> void:
	_save_net()
	var err := Net.host(_my_name())
	if err != "":
		_status.text = err
		return
	_my_ready = false
	Net.set_pick(_my_h, _my_b, false)
	_chat_lines = ["— 방을 만들었어요. 친구에게 IP %s 를 알려 주세요" % _local_ip()]
	show_screen("room")
	_refresh_room()


func _on_join() -> void:
	_save_net()
	var err := Net.join(_ip.text.strip_edges(), int(_port.text), _my_name())
	_status.add_theme_color_override("font_color", Color(0.56, 0.89, 1))
	_status.text = err if err != "" else "연결 중… (%s:%s)" % [_ip.text.strip_edges(), _port.text]
	_chat_lines = []


func _on_roster() -> void:
	if not Net.online:
		return
	if not _room.visible:
		_status.text = ""
		show_screen("room")
		if not Net.is_host:   # 들어오자마자 내 영웅을 알려요
			_my_ready = false
			Net.set_pick(_my_h, _my_b, false)
	_refresh_room()


# ------------------------------------------------------------------ 대기실
func _build_room() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	return root


## 방 정보가 바뀔 때마다 대기실을 다시 그려요
func _refresh_room() -> void:
	for c in _room.get_children():
		c.queue_free()
	var addr := ("%s:%d" % [_local_ip(), Net.PORT]) if Net.is_host else ("%s:%s" % [_ip.text.strip_edges(), _port.text])
	var panel := _panel_root(Vector2(980, 590), "대기실 · %s" % addr)
	remove_child(panel)
	_room.add_child(panel)
	var body: VBoxContainer = panel.get_meta("body")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	body.add_child(row)
	# 왼쪽: 원정대 4칸
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	row.add_child(left)
	left.add_child(_label("원정대 (%d/%d)" % [Net.roster.size(), Net.MAXP], 18, GOLD, false))
	var ids: Array = Net.roster.keys()
	ids.sort()
	for id in ids:
		var r: Dictionary = Net.roster[id]
		var st := "방장" if id == 1 else ("준비 완료" if r.r else "고르는 중")
		left.add_child(_player_slot([str(r.n) + ("  (나)" if id == Net.me else ""), str(r.h), _build_name(str(r.h), str(r.b)), st, id == 1 or r.r]))
	for k in Net.MAXP - ids.size():
		left.add_child(_player_slot(["", "", "", "", false]))
	# 오른쪽: 원정 설정, 내 영웅, 채팅
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	row.add_child(right)
	right.add_child(_label("원정 설정" + ("" if Net.is_host else " (방장이 정해요)"), 18, GOLD, false))
	var o: Dictionary = Net.opts
	if Net.is_host:
		var eps := _option(DB.episodes.map(func(e): return str(e.n)), int(o.ep), func(i): Net.set_opts(i, int(Net.opts.diff)))
		right.add_child(_row2("에피소드", eps))
		var dfs := _option(DB.diff.map(func(e): return str(e.n)), int(o.diff), func(i): Net.set_opts(int(Net.opts.ep), i))
		right.add_child(_row2("난이도", dfs))
	else:
		right.add_child(_kv("에피소드", str(DB.episodes[int(o.ep)].n)))
		right.add_child(_kv("난이도", str(DB.diff[int(o.diff)].n)))
	right.add_child(_kv("용병", "멀티에서는 사용 안 함"))
	right.add_child(_label("내 영웅", 18, GOLD, false))
	var hs := _option(HEROES.map(func(h): return str(DB.heroes[h].name)), HEROES.find(_my_h), func(i):
		_my_h = HEROES[i]
		_my_b = ""
		_my_ready = false
		Net.set_pick(_my_h, _my_b, false))
	right.add_child(_row2("영웅", hs))
	var bl: Array = DB.builds.get(_my_h, [])
	if _my_b == "" and bl.size() > 0:
		_my_b = str(bl[0].id)
	var bi := 0
	for i in bl.size():
		if str(bl[i].id) == _my_b:
			bi = i
	var bs := _option(bl.map(func(b): return str(b.n)), bi, func(i):
		_my_b = str(bl[i].id)
		Net.set_pick(_my_h, _my_b, _my_ready))
	right.add_child(_row2("빌드", bs))
	var chat := _card(400, 190)
	right.add_child(chat)
	var cv: VBoxContainer = chat.get_meta("v")
	cv.add_child(_label("채팅", 15, DIM, false))
	for t in _chat_lines:
		cv.add_child(_label(str(t), 13, Color(0.88, 0.85, 0.8), false, font_r))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cv.add_child(sp)
	var msg := _field("", 370)
	msg.placeholder_text = "메시지 입력 (Enter)"
	msg.text_submitted.connect(func(t):
		Net.say(t)
		msg.text = "")
	cv.add_child(msg)
	# 아래 버튼
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(btns)
	btns.add_child(_small_btn("← 나가기", func():
		Net.leave()
		show_screen("multi")))
	if Net.is_host:
		var go := _small_btn("원정 출발" + ("" if Net.all_ready() else " (모두 준비되면)"), func():
			if Net.all_ready():
				Net.host_start())
		go.disabled = not Net.all_ready()
		btns.add_child(go)
	else:
		btns.add_child(_small_btn("준비 취소" if _my_ready else "준비 완료", func():
			_my_ready = not _my_ready
			Net.set_pick(_my_h, _my_b, _my_ready)))


func _build_name(h: String, b: String) -> String:
	for x in DB.builds.get(h, []):
		if str(x.id) == b:
			return str(x.n)
	var bl: Array = DB.builds.get(h, [])
	return str(bl[0].n) if bl.size() > 0 else "-"


func _option(items: Array, sel: int, cb: Callable) -> OptionButton:
	var ob := OptionButton.new()
	for it in items:
		ob.add_item(str(it))
	ob.select(clampi(sel, 0, items.size() - 1))
	ob.custom_minimum_size = Vector2(220, 34)
	ob.add_theme_font_override("font", font_r)
	ob.add_theme_font_size_override("font_size", 15)
	ob.focus_mode = Control.FOCUS_NONE
	ob.item_selected.connect(cb)
	return ob


func _row2(k: String, c: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var a := _label(k, 15, DIM, false, font_r)
	a.custom_minimum_size = Vector2(80, 0)
	h.add_child(a)
	h.add_child(c)
	return h


func _player_slot(pl: Array) -> Control:
	var c := _card(500, 74)
	var v: VBoxContainer = c.get_meta("v")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	if str(pl[0]) == "":
		h.add_child(_label("빈 자리 — IP를 알려 주면 들어와요", 15, Color(0.55, 0.52, 0.48), false, font_r))
		return c
	var port := DB.tex("res://art/portraits/%s.png" % pl[1])
	var tr := TextureRect.new()
	if port:
		var at := AtlasTexture.new()
		at.atlas = port
		at.region = Rect2(60, 0, 190, 190)
		tr.texture = at
	tr.custom_minimum_size = Vector2(52, 52)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(tr)
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 0)
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(nv)
	nv.add_child(_label(str(pl[0]), 17, Color.WHITE, false))
	nv.add_child(_label("%s · %s" % [DB.heroes[pl[1]].name, pl[2]], 13, DIM, false, font_r))
	h.add_child(_label(str(pl[3]), 15, Color(0.5, 0.95, 0.6) if pl[4] else Color(0.95, 0.8, 0.45), false))
	return c


# ------------------------------------------------------------------ 도우미
func _panel_root(sz: Vector2, title: String) -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_BG
	sb.border_color = EDGE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(20)
	p.add_theme_stylebox_override("panel", sb)
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.custom_minimum_size = sz
	p.position = -sz / 2
	root.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(_label(title, 26, GOLD, false))
	root.set_meta("body", v)
	return root


func _card(w: float, h: float) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.11, 0.09, 0.9)
	sb.border_color = Color(0.4, 0.33, 0.24)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(w, h)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	p.set_meta("v", v)
	return p


func _kv(k: String, val: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var a := _label(k, 15, DIM, false, font_r)
	a.custom_minimum_size = Vector2(80, 0)
	h.add_child(a)
	h.add_child(_label(val, 15, Color.WHITE, false))
	return h


func _field(t: String, w: float) -> LineEdit:
	var e := LineEdit.new()
	e.text = t
	e.custom_minimum_size = Vector2(w, 34)
	e.add_theme_font_override("font", font_r)
	e.add_theme_font_size_override("font_size", 15)
	return e


func _small_btn(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = "  %s  " % t
	b.custom_minimum_size = Vector2(0, 40)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 16)
	_style(b)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


func _style(b: Button) -> void:
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = {"normal": Color(0.12, 0.1, 0.08, 0.9), "hover": Color(0.24, 0.18, 0.1, 0.95), "pressed": Color(0.32, 0.24, 0.12), "disabled": Color(0.1, 0.1, 0.1, 0.7)}[st]
		sb.border_color = GOLD if st == "hover" else EDGE
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(5)
		sb.set_content_margin_all(8)
		b.add_theme_stylebox_override(st, sb)


func _label(s: String, sz: int, c: Color, center: bool, f: Font = null) -> Label:
	var l := Label.new()
	l.text = s
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", f if f else font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6 if sz >= 20 else 3)
	return l


## 같은 공유기 안에서 보이는 내 IP (192.168… 같은 것)
func _local_ip() -> String:
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172."):
			return a
	return "127.0.0.1"
