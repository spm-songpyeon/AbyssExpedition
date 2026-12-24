extends Control
## 메인 화면: 싱글플레이 · 멀티플레이 · 게임 종료
## 멀티플레이: 방 만들기 / IP로 참가 / 대기실 (영웅·빌드·준비·채팅) → 방장이 출발. 연결은 scripts/net.gd
## 웹판(아티팩트): IP 대신 방 코드 · 열린 방 목록으로 참가하고, 메인 화면에 우편함이 있어요 (Web 오토로드)

const GOLD := Color(0.95, 0.76, 0.31)
const DIM := Color(0.8, 0.75, 0.65)
const PANEL_BG := Color(0.07, 0.06, 0.05, 0.88)
const EDGE := Color(0.55, 0.45, 0.3, 0.9)
const PORT := 24680
const Fit := preload("res://scripts/phone_fit.gd")   # 휴대폰 화면 맞춤 (창 키우기 · 세로 화면)
const PatchWin = preload("res://scripts/patch_win.gd")
const IdWin = preload("res://scripts/id_win.gd")

var font: Font
var font_r: Font
var _main: Control
var _multi: Control
var _room: Control
var _status: Label


func _ready() -> void:
	font = load("res://fonts/Pretendard-Bold.otf")
	font_r = load("res://fonts/Pretendard-Regular.otf")
	if Practice.on():   # 테스트 서버: PC판 자동 업데이트를 먼저 하고, 슬롯·튜토리얼 없이 바로 영웅 고르기
		var tu := Updater.new(font, font_r)
		tu.finished.connect(func(): get_tree().change_scene_to_file.call_deferred("res://scenes/title.tscn"), CONNECT_ONE_SHOT)
		add_child(tu)
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Web.text_ev.connect(_on_web_text)
	tree_exiting.connect(func(): Web.text_close(""))   # 브라우저 글칸 모두 닫기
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
	_slots = _build_slots()
	_idw = IdWin.new()
	_idw.menu = self
	add_child(_idw)
	Meta.acct.changed.connect(_on_acct)
	# PC판 자동 업데이트(바뀐 묶음만 받기) → 끝나면 새 버전 알림·공지 (켤 때 한 번)
	var upd := Updater.new(font, font_r)
	upd.finished.connect(func(): add_child(UpdateCheck.new(font, font_r)), CONNECT_ONE_SHOT)
	add_child(upd)
	if Meta.menu_to != "":
		show_screen(Meta.menu_to)
		Meta.menu_to = ""
	else:
		show_screen("multi" if _status.text != "" and Meta.slot >= 0 else ("id" if Meta.acct.ask() else "slots"))   # 게임을 켜면 아이디 → 슬롯(원정대) 고르기부터
	if Meta.who != "":
		Meta.acct.sync()   # 다른 기기에서 한 것 가져오기


func show_screen(n: String) -> void:
	if n not in ["slots", "id"] and Meta.slot < 0:   # 슬롯을 안 골랐으면 슬롯 화면부터
		n = "slots"
	_main.visible = n == "main"
	_multi.visible = n == "multi"
	_room.visible = n == "room"
	_slots.visible = n == "slots"
	_idw.visible = n == "id"
	if n == "id":
		_idw.open()
	if n != "room":
		_lobby_shown = false
	Web.lobby_watch(n == "multi" and Net.by_code())
	if n == "multi":
		_nick_l.text = "%s(으)로 참가해요" % Meta.team_name()
		_back_refresh()
	if n == "slots":
		_arm = ""
		_fill_slots()
	if n == "main":
		_main_refresh()


## 아이디 저장: 서버와 맞춘 뒤 (다른 기기에서 한 것이 왔으면 화면도 다시)
func _on_acct() -> void:
	if not is_inside_tree() or Meta.who == "":
		_acct_line()
		return
	if Meta.acct.state != "busy" and _slots.visible and _cdlg == null and _arm == "":
		Meta.refresh()
		_fill_slots()
	elif Meta.acct.state != "busy" and _main.visible:
		Meta.refresh()
		show_screen("main")
	_acct_line()


func _acct_line() -> void:
	if _acct_l == null or not is_instance_valid(_acct_l):
		return
	var on: bool = Meta.who != ""
	_acct_l.text = "아이디 %s" % Meta.who if on else "아이디 없이 하는 중"
	_acct_b.text = "  %s  " % ("아이디 바꾸기" if on else "아이디로 들어가기")
	_acct_b.visible = Meta.acct.url != ""
	_acct_s.text = Meta.acct.state_text() if on else "이 기기에만 저장돼요"
	_acct_s.add_theme_color_override("font_color", {"ok": Color(0.6, 0.9, 0.6), "out": Color(1, 0.6, 0.5)}.get(Meta.acct.state, DIM) if on else DIM)
	_acct_m.visible = on and not _idw.movable().is_empty()


var _idw: Control
var _acct_l: Label
var _acct_s: Label
var _acct_b: Button
var _acct_m: Button


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		if _room.visible:
			Net.leave()
			show_screen("multi")
		elif _multi.visible:
			show_screen("main")
		elif _main.visible:
			show_screen("slots")
	if ev is InputEventKey and ev.pressed and ev.keycode in [KEY_ENTER, KEY_KP_ENTER] and _slots.visible and _cdlg == null and Meta.slot >= 0 and Meta.peek(Meta.slot) != null:
		show_screen("main")   # 슬롯 화면: Enter 로 최근 슬롯 시작


# ------------------------------------------------------------------ 메인
func _build_main() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(420, 0)
	box.position = Vector2(-210, -250)
	box.add_theme_constant_override("separation", 14)
	var hold := Control.new()
	hold.set_anchors_preset(Control.PRESET_FULL_RECT)
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hold)
	hold.add_child(box)
	if Game.touch:   # 휴대폰: 위쪽 원정대 이름 줄만 남기고 꽉 차게
		hold.offset_top = 56
		hold.offset_bottom = -30
		Fit.center(box, Vector2(420, 0), Vector2(420, 0))
		Fit.win(hold, box)
	var who := HBoxContainer.new()   # 왼쪽 위: 지금 원정대
	who.position = Vector2(24, 20)
	who.add_theme_constant_override("separation", 10)
	_who = _label("", 20, Color.WHITE, false)
	who.add_child(_who)
	var sw := _small_btn("슬롯 바꾸기", func(): show_screen("slots"))
	sw.add_theme_font_size_override("font_size", 13)
	who.add_child(sw)
	root.add_child(who)
	box.add_child(_label("심연의 원정대", 64, GOLD, true))
	box.add_child(_label("쿼터뷰 픽셀 로그라이크", 16, DIM, true))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	box.add_child(gap)
	var single := _big_btn("싱글플레이", "혼자 원정을 떠나요", func():
		if Meta.has_run():   # 진행 중인 원정이 있으면 이어하기
			Meta.resume()
			get_tree().change_scene_to_file("res://scenes/world.tscn")
		else:
			get_tree().change_scene_to_file("res://scenes/title.tscn"))
	_single_sub = single.get_child(0).get_child(1)
	box.add_child(single)
	var multi := _big_btn("멀티플레이", "방 코드로 친구와 함께 (최대 4명)", func(): show_screen("multi"))
	_multi_sub = multi.get_child(0).get_child(1)
	box.add_child(multi)
	var low := HBoxContainer.new()   # 작은 버튼은 한 줄로 (조작은 설정 안에)
	low.alignment = BoxContainer.ALIGNMENT_CENTER
	low.add_theme_constant_override("separation", 8)
	low.add_child(_small_btn("우편함", func(): MailWin.open(self)))   # PC판도: GitHub 우편·쿠폰
	low.add_child(_small_btn("패치노트", func(): PatchWin.open(self)))
	low.add_child(_small_btn("설정", func(): SoundWin.open(self)))
	if not Web.on:   # 브라우저에서는 끌 수 없어요
		var q := _small_btn("게임 종료", func(): Meta.acct.quit())
		q.add_theme_color_override("font_color", Color(0.9, 0.6, 0.55))
		low.add_child(q)
	for b in low.get_children():
		b.custom_minimum_size.x = 134 if Web.on else 99   # 큰 버튼과 너비 맞추기 (웹판 3개 · PC판 4개)
	box.add_child(low)
	var ver := _label("Godot 버전 · 시험판 %s" % ProjectSettings.get_setting("application/config/version", ""), 13, Color(0.7, 0.66, 0.6), false)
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


var _who: Label
var _single_sub: Label
var _multi_sub: Label
var _back_b: Button   # 멀티 화면 맨 위 "하던 원정에 다시 들어가기" (다시 들어갈 곳이 있을 때만)
## 메인 화면 위쪽: 지금 원정대 이름 · 슬롯 · 진행 중인 원정
func _main_refresh() -> void:
	_who.text = "%s  ·  슬롯 %d" % [Meta.team_name(), Meta.slot + 1]
	var r = Meta.run
	if r is Dictionary:
		var where := "%d막 앞 마을" % (int(r.act) + 1) if r.get("in_town", false) else "%d막" % (int(r.act) + 1)
		_single_sub.text = "진행 중인 원정 이어하기 · %s %s" % [DB.heroes[r.hero].name, where]
		_single_sub.add_theme_color_override("font_color", Color(0.55, 0.85, 1))
	else:
		_single_sub.text = "혼자 원정을 떠나요"
		_single_sub.add_theme_color_override("font_color", DIM)
	var bk := _back_text()
	_multi_sub.text = "하던 원정에 다시 들어갈 수 있어요 · " + bk if bk != "" else "방 코드로 친구와 함께 (최대 4명)"
	_multi_sub.add_theme_color_override("font_color", Color(0.55, 0.85, 1) if bk != "" else DIM)


# ------------------------------------------------------------------ 멀티: 방 만들기 / 참가
const HEROES := ["glad", "pal", "barb", "trk", "sni", "gun", "ele", "nec", "pri", "bard"]
var _nick_l: Label
var _ip: LineEdit
var _port: LineEdit
var _chat_lines: Array = []
var _chat_box: VBoxContainer = null      # 대기실 채팅 줄 (스크롤 안)
var _chat_sc: ScrollContainer = null
var _my_h := "glad"
var _my_b := ""
var _my_ready := false


## 다시 들어갈 수 있는 멀티 원정: "방 ABCD · 성직자 3막" (없으면 빈 글)
func _back_text() -> String:
	var d: Dictionary = Net.can_rejoin()
	if d.is_empty():
		return ""
	var r: Dictionary = d.run
	return "방 %s · %s %s" % [str(d.code), str(DB.heroes[r.hero].name), ("%d막 앞 마을" if r.get("in_town", false) else "%d막") % (int(r.act) + 1)]


func _back_refresh() -> void:
	var t := _back_text()
	_back_b.visible = t != ""
	_back_b.text = "하던 원정에 다시 들어가기  ·  %s" % t


func _on_back() -> void:
	var err := Net.rejoin(_my_name())
	_status.add_theme_color_override("font_color", Color(0.56, 0.89, 1) if err == "" else Color(1, 0.6, 0.5))
	_status.text = err if err != "" else "하던 원정에 다시 들어가는 중… (방에 아무도 없으면 조금 더 걸려요)"
	_back_refresh()


## 방 만들기 / IP로 참가
func _build_multi() -> Control:
	var root := _panel_root(Vector2(860, 470), "멀티플레이", Vector2(540, 0))
	var body: VBoxContainer = root.get_meta("body")
	var cf := ConfigFile.new()
	cf.load(Game.SETTINGS)
	_nick_l = _label("", 16, Color.WHITE, false)   # 원정대 이름으로 참가해요 (슬롯 화면에서 바꿔요)
	body.add_child(_nick_l)
	_back_b = _small_btn("", _on_back)
	_back_b.add_theme_color_override("font_color", Color(0.55, 0.85, 1))
	_back_b.visible = false
	body.add_child(_back_b)
	var cols := Fit.flip(16)
	body.add_child(cols)
	if Web.on:
		_build_multi_web(cols)
	else:   # PC판: 방 코드(중계 서버)가 기본, IP 직접 연결로 바꿀 수 있어요
		Net.use_ip = bool(cf.get_value("net", "use_ip", false))
		_cols_code = cols
		_build_multi_web(cols)
		_cols_ip = Fit.flip(16)
		body.add_child(_cols_ip)
		_build_multi_ip(_cols_ip, cf)
		_mode_btn = _small_btn("", _toggle_ip)
		body.add_child(_mode_btn)
		_apply_mode()
	_status = _label(Net.last_error, 14, Color(1, 0.6, 0.5), true, font_r)
	Net.last_error = ""
	body.add_child(_status)
	body.add_child(_small_btn("← 메인 화면", func(): show_screen("main")))
	Net.roster_changed.connect(_on_roster)
	Net.net_error.connect(_on_net_error)
	Net.chat_msg.connect(_on_chat)
	Web.lobby.connect(_on_lobby)
	return root


## PC판: 방 코드 ↔ IP 직접 연결 바꾸기
var _cols_code: BoxContainer
var _cols_ip: BoxContainer
var _mode_btn: Button
func _apply_mode() -> void:
	if _cols_code == null:
		return
	_cols_code.visible = not Net.use_ip
	_cols_ip.visible = Net.use_ip
	_mode_btn.text = "방 코드로 연결하기 (인터넷)" if Net.use_ip else "IP로 직접 연결하기 (같은 와이파이 · 가상 랜)"


func _toggle_ip() -> void:
	if Net.online:
		return
	Net.use_ip = not Net.use_ip
	var cf := ConfigFile.new()
	cf.load(Game.SETTINGS)
	cf.set_value("net", "use_ip", Net.use_ip)
	if not OS.has_environment("AE_TEST"):   # 시험 중엔 저장하지 않아요
		cf.save(Game.SETTINGS)
	_apply_mode()
	Web.lobby_watch(_multi != null and _multi.visible and Net.by_code())


## 방 코드: 방 만들기 / 열린 방 목록 · 방 코드로 참가 (웹판 · PC판)
var _code: LineEdit
var _lobby_box: VBoxContainer
var _lobby_sc: ScrollContainer
var _rname: LineEdit   # 방 이름 (방장)
var _rpw: LineEdit     # 비밀번호 (방장, 비우면 누구나)
var _jpw: LineEdit     # 참가할 때 넣는 비밀번호
func _build_multi_web(cols: BoxContainer) -> void:
	var host := _card(330, 330)
	cols.add_child(host)
	var hv: VBoxContainer = host.get_meta("v")
	hv.add_child(_label("방 만들기 (방장)", 20, GOLD, false))
	hv.add_child(_label("방장의 화면이 몬스터를 움직여요.\n만든 방은 '열린 방' 목록에 올라가요.", 14, DIM, false, font_r))
	hv.add_child(_label("방 이름", 15, Color.WHITE, false))
	_rname = _field(_default_room_name(), 300)
	_rname.max_length = 20
	_rname.placeholder_text = _default_room_name()
	hv.add_child(_rname)
	hv.add_child(_label("비밀번호 (비우면 누구나 들어와요)", 15, Color.WHITE, false))
	_rpw = _field("", 300)
	_rpw.max_length = 12
	_rpw.placeholder_text = "영문·숫자 (선택)"
	hv.add_child(_rpw)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hv.add_child(sp)
	hv.add_child(_small_btn("방 만들기", _on_host))
	var join := _card(490, 330)
	cols.add_child(join)
	var jv: VBoxContainer = join.get_meta("v")
	jv.add_child(_label("열린 방", 20, GOLD, false))
	# 방이 많으면 위아래로 밀어서 봐요 (마우스 휠 · 휴대폰은 손가락으로 밀기)
	_lobby_sc = ScrollContainer.new()
	_lobby_sc.custom_minimum_size = Vector2(0, 190)
	_lobby_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lobby_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_lobby_sc.scroll_deadzone = 10   # 살짝 떨린 손가락은 누르기로 봐요
	jv.add_child(_lobby_sc)
	_lobby_box = VBoxContainer.new()
	_lobby_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lobby_box.add_theme_constant_override("separation", 6)
	_lobby_sc.add_child(_lobby_box)
	_lobby_box.add_child(_label("방 목록을 불러오는 중…", 14, DIM, false, font_r))
	var cr := HBoxContainer.new()
	cr.add_theme_constant_override("separation", 6)
	cr.add_child(_label("방 코드", 15, Color.WHITE, false))
	_code = _field("", 80)
	_code.max_length = 4
	_code.placeholder_text = "ABCD"
	cr.add_child(_code)
	cr.add_child(_label("비밀번호", 15, Color.WHITE, false))
	_jpw = _field("", 110)
	_jpw.max_length = 12
	_jpw.placeholder_text = "잠긴 방만"
	cr.add_child(_jpw)
	cr.add_child(_small_btn("참가", func(): _on_join_code("", false)))   # 빈 코드 = 방 코드 칸 글자
	jv.add_child(cr)


func _default_room_name() -> String:
	return ("%s의 방" % _my_name()).left(20)


func _on_lobby(list: Array) -> void:
	if _lobby_box == null:
		return
	for c in _lobby_box.get_children():
		c.queue_free()
	if list.is_empty():
		_lobby_box.add_child(_label("열린 방이 없어요. 방을 만들거나 방 코드를 넣어 주세요.", 14, DIM, false, font_r))
		return
	for r in list:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var ep := clampi(int(r.get("ep", 0)), 0, DB.episodes.size() - 1)
		var df := clampi(int(r.get("diff", 0)), 0, DB.diff.size() - 1)
		var locked := bool(r.get("pw", false))
		var rn := str(r.get("rn", "")).strip_edges()
		if rn == "":
			rn = "%s 님의 방" % str(r.get("n", "")).left(16)
		var lk := _label("잠김" if locked else "공개", 13, Color(1, 0.72, 0.4) if locked else Color(0.6, 0.85, 0.6), false)
		lk.custom_minimum_size.x = 30
		h.add_child(lk)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var t := _label(rn, 15, Color.WHITE, false)
		t.clip_text = true
		col.add_child(t)
		var sub := _label("%s · 방장 %s · %d/%d명 · %s %s" % [str(r.get("code", "")), str(r.get("n", "")).left(16), int(r.get("c", 1)), Net.MAXP, str(DB.episodes[ep].n), str(DB.diff[df].n)], 12, DIM, false, font_r)
		sub.clip_text = true
		col.add_child(sub)
		h.add_child(col)
		var code := str(r.get("code", ""))
		var b := _small_btn("참가", func():
			if is_instance_valid(_lobby_sc) and absi(_lobby_sc.scroll_vertical - _press_scroll) > 6:
				return   # 목록을 밀다가 손을 뗀 거면 참가하지 않아요
			_on_join_code(code, locked))
		# 손가락으로 버튼 위를 밀어도 목록이 움직이게 (누른 건 버튼도 알아요)
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.button_down.connect(func(): _press_scroll = _lobby_sc.scroll_vertical if is_instance_valid(_lobby_sc) else 0)
		h.add_child(b)
		_lobby_box.add_child(h)


var _press_scroll := 0


func _on_join_code(code: String, locked: bool) -> void:
	_sync_web_fields()
	if code == "" and is_instance_valid(_code):
		code = _code.text
	var pw := _jpw.text.strip_edges() if is_instance_valid(_jpw) else ""
	if locked and pw == "":
		_status.add_theme_color_override("font_color", Color(1, 0.75, 0.5))
		_status.text = "잠긴 방이에요. 아래 '비밀번호' 칸에 넣고 다시 참가를 눌러 주세요."
		if is_instance_valid(_jpw):
			_jpw.grab_focus()
		return
	_save_net()
	Net.join_pw = pw
	var err := Net.join_room(code, _my_name())
	_status.add_theme_color_override("font_color", Color(0.56, 0.89, 1))
	_status.text = err if err != "" else "방 %s 에 들어가는 중…" % code.strip_edges().to_upper()
	_chat_lines = []


func _build_multi_ip(cols: BoxContainer, cf: ConfigFile) -> void:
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


func _on_net_error(t: String) -> void:
	_status.text = t
	_status.add_theme_color_override("font_color", Color(1, 0.6, 0.5))
	show_screen("multi")


func _on_chat(t: String) -> void:
	_chat_lines.append(t)
	if _chat_lines.size() > 60:
		_chat_lines.pop_front()
	# 채팅만 한 줄 붙여요 (대기실 전체를 다시 그리면 쓰던 메시지가 지워져요)
	if _room.visible and is_instance_valid(_chat_box):
		_chat_box.add_child(_chat_label(t))
		while _chat_box.get_child_count() > 60:
			var old := _chat_box.get_child(0)
			_chat_box.remove_child(old)
			old.queue_free()
		_chat_bottom()
	elif _room.visible:
		_refresh_room()


func _chat_label(t: String) -> Label:
	var l := _label(str(t), 13, Color(0.88, 0.85, 0.8), false, font_r)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # 긴 말은 줄바꿈 (옆으로 늘어나지 않게)
	l.custom_minimum_size.x = 350
	return l


## 채팅을 맨 아래(새 말)로
func _chat_bottom() -> void:
	if not is_instance_valid(_chat_sc):
		return
	await get_tree().process_frame
	if is_instance_valid(_chat_sc):
		_chat_sc.scroll_vertical = int(_chat_sc.get_v_scroll_bar().max_value)


func _exit_tree() -> void:
	Web.lobby_watch(false)
	for sg in [[Net.roster_changed, _on_roster], [Net.net_error, _on_net_error], [Net.chat_msg, _on_chat], [Web.lobby, _on_lobby]]:
		if sg[0].is_connected(sg[1]):
			sg[0].disconnect(sg[1])


func _save_net() -> void:
	var cf := ConfigFile.new()
	cf.load(Game.SETTINGS)
	if _ip:
		cf.set_value("net", "ip", _ip.text.strip_edges())
	if not OS.has_environment("AE_TEST"):   # 시험 중엔 저장하지 않아요
		cf.save(Game.SETTINGS)


func _my_name() -> String:
	return Meta.team_name()


func _on_host() -> void:
	_sync_web_fields()
	_save_net()
	if Net.by_code() and is_instance_valid(_rname):
		Net.room_name = _rname.text.strip_edges().left(20)
		if Net.room_name == "":
			Net.room_name = _default_room_name()
		Net.room_pw = _rpw.text.strip_edges()
	else:
		Net.room_name = ""
		Net.room_pw = ""
	var err := Net.host(_my_name())
	if err != "":
		_status.text = err
		return
	_my_ready = false
	Net.set_pick(_my_h, _my_b, false)
	_chat_lines = [("— 방을 만들었어요. 친구에게 방 코드 %s 를 알려 주세요 (열린 방 목록에도 보여요)" % Net.room_code) if Net.by_code() else ("— 방을 만들었어요. 친구에게 IP %s 를 알려 주세요" % _local_ip())]
	show_screen("room")
	_refresh_room()


func _on_join() -> void:
	_save_net()
	var err := Net.join(_ip.text.strip_edges(), int(_port.text), _my_name())
	_status.add_theme_color_override("font_color", Color(0.56, 0.89, 1))
	_status.text = err if err != "" else "연결 중… (%s:%s)" % [_ip.text.strip_edges(), _port.text]
	_chat_lines = []


func _on_roster() -> void:
	if not Net.online or Net.running or Net._back:   # 하던 원정에 다시 들어가는 중이면 대기실을 열지 않아요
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
	var rn := str(Net.opts.get("rn", ""))
	var addr := (("%s · 방 코드 %s" % [rn, Net.room_code]) if rn != "" else ("방 코드 %s" % Net.room_code)) if Net.by_code() else (("%s:%d" % [_local_ip(), Net.PORT]) if Net.is_host else ("%s:%s" % [_ip.text.strip_edges(), _port.text]))
	var panel := _panel_root(Vector2(980, 590), "대기실 · %s" % addr, Vector2(540, 0))
	remove_child(panel)
	_room.add_child(panel)
	var body: VBoxContainer = panel.get_meta("body")
	var row := Fit.flip(16)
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
		var st := "방장" if id == Net.host_id else ("준비 완료" if r.r else "고르는 중")
		left.add_child(_player_slot([str(r.n) + ("  (나)" if id == Net.me else ""), str(r.h), _build_name(str(r.h), str(r.b)), st, id == Net.host_id or r.r, _meta_line(r)]))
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
		var top := Net.open_ep()
		for i in DB.episodes.size():   # 모두 기준: 누군가 아직 못 연 에피소드는 잠가요
			if i > top:
				eps.set_item_text(i, "🔒 " + str(DB.episodes[i].n))
				eps.set_item_disabled(i, true)
		right.add_child(_row2("에피소드", eps))
		var dfs := _option(DB.diff.map(func(e): return str(e.n)), int(o.diff), func(i): Net.set_opts(int(Net.opts.ep), i))
		right.add_child(_row2("난이도", dfs))
	else:
		right.add_child(_kv("에피소드", str(DB.episodes[int(o.ep)].n)))
		right.add_child(_kv("난이도", str(DB.diff[int(o.diff)].n)))
	right.add_child(_label("에피소드는 방에 있는 모두가 연 곳까지만 고를 수 있어요", 13, DIM, false, font_r))
	right.add_child(_label("내 영웅 (용병은 멀티에서 안 써요)", 18, GOLD, false))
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
	# 저장 슬롯: 이 슬롯의 휘장 강화·룬이 내 영웅에 붙고, 원정 보상도 여기에 들어가요
	var locked := _my_ready and not Net.is_host   # 준비 완료면 바꿀 수 없어요
	right.add_child(_row2("원정대", _label("%s · 슬롯 %d · 휘장 %d" % [Meta.team_name(), Meta.slot + 1, Meta.badges()], 15, Color.WHITE, false)))
	var mb := HBoxContainer.new()
	mb.add_theme_constant_override("separation", 8)
	for it in ([["룬", "rune"], ["스펠", "spell"], ["휘장 강화", "upg"]] if Player.SPELLS_ON else [["룬", "rune"], ["휘장 강화", "upg"]]):
		var kind: String = it[1]
		var b := _small_btn(str(it[0]), func(): _open_meta_win(kind))
		b.disabled = locked or Meta.slot < 0
		mb.add_child(b)
	if locked:
		mb.add_child(_label("준비 취소 후 바꿀 수 있어요", 13, DIM, false, font_r))
	right.add_child(_row2("", mb))
	var chat := _card(400, 150)
	right.add_child(chat)
	var cv: VBoxContainer = chat.get_meta("v")
	cv.add_child(_label("채팅", 15, DIM, false))
	# 정해진 높이 안에서 스크롤 (말이 많아져도 아래 버튼이 밀려나지 않게)
	_chat_sc = ScrollContainer.new()
	_chat_sc.custom_minimum_size = Vector2(376, 64 if Game.touch else 96)   # 휴대폰: 고르는 칸이 커진 만큼 줄여요
	_chat_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cv.add_child(_chat_sc)
	var vb := _chat_sc.get_v_scroll_bar()
	vb.changed.connect(func(): if is_instance_valid(_chat_sc): _chat_sc.scroll_vertical = int(vb.max_value))   # 새 말이 붙어 길이가 바뀌면 맨 아래로
	_chat_box = VBoxContainer.new()
	_chat_box.add_theme_constant_override("separation", 2)
	_chat_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_sc.add_child(_chat_box)
	for t in _chat_lines:
		_chat_box.add_child(_chat_label(t))
	_chat_bottom()
	# 대기실 채팅칸: 방 정보가 바뀌어 다시 그려도 쓰던 글·입력 상태를 이어 가요. 들어오면 바로 칠 수 있어요 (폰은 자판이 갑자기 뜨지 않게 눌러야)
	var keep_t: String = _lobby_msg.text if is_instance_valid(_lobby_msg) else ""
	var had_f: bool = is_instance_valid(_lobby_msg) and _lobby_msg.has_focus()
	var msg := _field("", 370)
	msg.placeholder_text = "메시지 입력 (Enter)"
	msg.text_submitted.connect(func(t):
		if str(t).strip_edges() != "":
			Net.say(t)
		msg.text = ""
		msg.grab_focus.call_deferred())
	cv.add_child(msg)
	_lobby_msg = msg
	if Web.text_ok():   # 웹판: 이 자리에 브라우저 글칸을 띄워요 (_process)
		msg.editable = false
		msg.placeholder_text = ""
	else:
		msg.text = keep_t
		msg.caret_column = keep_t.length()
		if had_f or (not _lobby_shown and not Game.touch):
			msg.grab_focus.call_deferred()
	_lobby_shown = true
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


var _lobby_msg: LineEdit = null
var _lobby_shown := false   # 이번에 대기실에 들어와서 채팅칸을 한 번 보여 줬는지 (처음에만 바로 입력되게)
var _meta_w: Control = null


## 웹판 대기실 채팅: 브라우저 글칸을 채팅칸 자리에 계속 띄워 둬요 (방 정보가 바뀌어도 그대로라 끊기지 않아요)
func _process(_dt: float) -> void:
	if not Web.text_ok():
		return
	# 웹판 멀티 화면 칸들: 브라우저 글칸을 그 자리에 띄워요 (휴대폰 키보드가 뜨고 한글도 돼요)
	var fs := _web_fields()
	for id in fs:
		var e: LineEdit = fs[id]
		var want_f: bool = is_instance_valid(e) and e.is_visible_in_tree() and not _covered()
		if want_f:
			if e.has_focus():   # 게임 속 칸이 입력을 붙잡고 있으면 브라우저 글칸에 글자가 안 들어가요
				e.release_focus()
			Web.text_open(id, e.get_global_rect(), get_viewport_rect().size, e.placeholder_text, false, e.text, str(e.get_meta("kind", "")), e.max_length if e.has_meta("kind") else 20)
			_web_on[id] = true
		elif _web_on.get(id, false):
			Web.text_close(id)
			_web_on[id] = false
	var want: bool = _room.visible and is_instance_valid(_lobby_msg) and _lobby_msg.is_visible_in_tree() and not (is_instance_valid(_meta_w) and _meta_w.is_visible_in_tree())
	if want:
		Web.text_open("lobby", _lobby_msg.get_global_rect(), get_viewport_rect().size, "메시지 입력 (Enter)", not _web_lobby and not Game.touch)
		_web_lobby = true
	elif _web_lobby:
		Web.text_close("lobby")
		_web_lobby = false
var _web_lobby := false
var _web_on := {}


func _web_fields() -> Dictionary:
	var o := {"rname": _rname, "rpw": _rpw, "code": _code, "jpw": _jpw}
	for k in ["idw_id", "idw_pw", "idw_pw2", "idw_rec"]:
		o[k] = _idw._f.get(k) if _idw != null else null
	o["tname"] = _name_le if is_instance_valid(_name_le) else null
	return o


var _name_le = null            # 원정대 이름 칸 (이름 창이 열려 있을 때)
var _name_ok := Callable()     # 이름 창의 확인


## 패치노트·공지 같은 창이 위에 떠 있는지 (브라우저 글칸은 늘 맨 위에 그려져서, 그동안은 치워 둬요)
func _covered() -> bool:
	for i in range(_idw.get_index() + 1, get_child_count()):
		var c := get_child(i)
		if c is Control and c.is_visible_in_tree():
			return true
		if c is UpdateCheck and c.get_children().any(func(x): return (x is Control or x is CanvasLayer) and x.visible):
			return true
	return false


## 웹판: 버튼을 누른 순간 브라우저 글칸 글자를 바로 가져와요 (치자마자 눌러도 빠지지 않게)
func _sync_web_fields() -> void:
	if not Web.text_ok():
		return
	var fs := _web_fields()
	for id in fs:
		var e = fs[id]
		if e != null and is_instance_valid(e):
			var v = Web.text_get(id)
			if v != null:
				(e as LineEdit).text = str(v).left((e as LineEdit).max_length)


func _on_web_text(k: String, id: String, v: String) -> void:
	var f = _web_fields().get(id)
	if f != null and is_instance_valid(f) and (k == "change" or k == "send"):
		(f as LineEdit).text = v.left((f as LineEdit).max_length)
		if k == "send" and id in ["code", "jpw"] and _code.text.strip_edges().length() == 4:
			_on_join_code(_code.text, false)   # 방 코드·비밀번호 칸에서 Enter 면 바로 참가
		if k == "send" and id.begins_with("idw_"):
			_idw._go()
		if k == "send" and id == "tname":
			_name_ok.call()
	if id == "lobby" and k == "send" and v.strip_edges() != "":
		Net.say(v)


## 대기실: 룬·스펠·휘장 강화 창 (싱글 영웅 고르기 화면과 같은 창). 닫으면 바뀐 핵심 룬을 모두에게 알려요
func _open_meta_win(kind: String) -> void:
	if Meta.slot < 0:
		return
	var w: Control
	match kind:
		"rune": w = RuneWin.new(font, font_r, _my_h)
		"spell": w = SpellWin.new(font, font_r)
		_: w = UpgWin.new(font, font_r)
	w.on_close = func():
		Net.set_pick(_my_h, _my_b, _my_ready)
		_refresh_room()
	add_child(w)
	_meta_w = w


## 원정대 칸 아랫줄: 슬롯 · 핵심 룬
func _meta_line(r: Dictionary) -> String:
	var s := int(r.get("s", -1))
	if s < 0:
		return "저장 슬롯 없음 (강화·보상 없음)"
	var k := str(r.get("k", ""))
	var kn := str(Meta.rune_def(k).get("n", "")) if k != "" else ""
	return "슬롯 %d · 핵심 룬 %s" % [s + 1, kn if kn != "" else "없음"]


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
	ob.custom_minimum_size = Vector2(220, Game.th(34, 42))
	if Game.touch:   # 펼친 목록도 손가락으로 누르기 좋게
		ob.get_popup().add_theme_constant_override("v_separation", 22)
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
		h.add_child(_label("빈 자리 — 방 코드를 알려 주면 들어와요" if Net.by_code() else "빈 자리 — IP를 알려 주면 들어와요", 15, Color(0.55, 0.52, 0.48), false, font_r))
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
	if pl.size() > 5 and str(pl[5]) != "":
		nv.add_child(_label(str(pl[5]), 12, Color(0.75, 0.7, 0.95), false, font_r))
	h.add_child(_label(str(pl[3]), 15, Color(0.5, 0.95, 0.6) if pl[4] else Color(0.95, 0.8, 0.45), false))
	return c


# ------------------------------------------------------------------ 도우미
## tall_sz: 휴대폰 세로 화면에서의 크기 (비우면 그대로)
func _panel_root(sz: Vector2, title: String, tall_sz := Vector2.ZERO) -> Control:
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
	p.offset_left = -sz.x / 2
	p.offset_right = sz.x / 2
	p.offset_top = -sz.y / 2
	p.offset_bottom = sz.y / 2
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH   # 내용이 정한 크기보다 커지면 위아래로 고르게 (아래로만 밀려 화면을 넘지 않게)
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	var hold := Control.new()   # 휴대폰에서 창만 키우는 칸 (root 는 그대로라, 이 위에 뜨는 이름 창이 두 번 커지지 않아요)
	hold.set_anchors_preset(Control.PRESET_FULL_RECT)
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hold)
	hold.add_child(p)
	root.set_meta("panel", p)
	if Game.touch:
		Fit.center(p, sz, tall_sz if tall_sz != Vector2.ZERO else sz)
		Fit.win(hold, p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(_label(title, 26, GOLD, false))
	if tall_sz != Vector2.ZERO:
		Fit.wrap_tall(v.get_child(0))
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


# ------------------------------------------------------------------ 싱글: 저장 슬롯 3칸
var _slots: Control
var _slot_row: BoxContainer
var _slot_msg: Label
var _slot_back: Button     # 슬롯을 고른 뒤에만 (처음엔 슬롯부터 골라야 해요)
var _arm := ""          # 두 번 눌러야 하는 버튼 ("del0", "quit1" …)


func _build_slots() -> Control:
	var root := _panel_root(Vector2(1160, 520), "저장 슬롯", Vector2(600, 0))
	var body: VBoxContainer = root.get_meta("body")
	var hd := Fit.row(10)   # 제목 줄 오른쪽: 지금 아이디
	var tl := body.get_child(0) as Label
	body.remove_child(tl)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hd.add_child(tl)
	_acct_s = _label("", 13, DIM, false, font_r)
	_acct_l = _label("", 17, Color.WHITE, false)
	_acct_m = _small_btn("이 기기의 저장 옮기기", func():
		show_screen("id")
		_idw.open("move"))
	_acct_b = _small_btn("", _on_acct_btn)
	for x in [_acct_s, _acct_l, _acct_m, _acct_b]:
		x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if x is Button:
			x.add_theme_font_size_override("font_size", 14)
			x.custom_minimum_size.y = 34
		hd.add_child(x)
	body.add_child(hd)
	body.add_child(_label("슬롯마다 휘장·휘장 강화·원정 기록이 따로 저장돼요. 원정 중에는 마을·막에 들어갈 때마다 자동 저장돼요.", 14, DIM, false, font_r))
	Fit.wrap_tall(body.get_child(-1))
	_slot_row = Fit.flip(14)
	body.add_child(_slot_row)
	_slot_msg = _label("", 15, GOLD, false)
	body.add_child(_slot_msg)
	if not Meta.keeps():
		_slot_msg.text = "⚠ 이 브라우저 창은 저장이 남지 않아요. 비공개(시크릿) 창이면 일반 창으로 열어 주세요"
	_slot_back = _small_btn("← 메인 화면", func(): show_screen("main"))
	_slot_back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	body.add_child(_slot_back)
	return root


## 아이디 바꾸기 / 아이디로 들어가기
func _on_acct_btn() -> void:
	if Meta.who == "":
		show_screen("id")
		return
	_acct_b.disabled = true
	await Meta.acct.leave()
	_acct_b.disabled = false
	show_screen("id")


func _fill_slots() -> void:
	_slot_back.visible = Meta.slot >= 0
	_acct_line()
	for c in _slot_row.get_children():
		c.queue_free()
	for i in Meta.SLOTS:
		_slot_row.add_child(_slot_card(i))


func _slot_card(i: int) -> Control:
	var d = Meta.peek(i)
	var p := _card(366, 360)
	Fit.msize(p, Vector2(366, 360), Vector2(366, 0))   # 세로 화면: 아래로 쌓으니 빈 곳 없이 낮게
	var v: VBoxContainer = p.get_meta("v")
	if i == Meta.slot and d != null:
		var sb: StyleBoxFlat = p.get_theme_stylebox("panel").duplicate()
		sb.border_color = GOLD
		sb.set_border_width_all(2)
		p.add_theme_stylebox_override("panel", sb)
	var top := HBoxContainer.new()
	v.add_child(top)
	var t := _label("슬롯 %d" % (i + 1), 22, GOLD, false)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	if i == Meta.slot and d != null:
		var rc := Label.new()
		rc.text = "최근 사용"
		rc.add_theme_font_override("font", font)
		rc.add_theme_font_size_override("font_size", 12)
		rc.add_theme_color_override("font_color", Color(0.12, 0.09, 0.05))
		var rb := PanelContainer.new()
		var rs := StyleBoxFlat.new()
		rs.bg_color = GOLD
		rs.set_corner_radius_all(3)
		rs.content_margin_left = 6
		rs.content_margin_right = 6
		rb.add_theme_stylebox_override("panel", rs)
		rb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rb.add_child(rc)
		top.add_child(rb)
		var sp := Control.new()
		sp.custom_minimum_size = Vector2(8, 0)
		top.add_child(sp)
	if d == null:
		top.add_child(_label("비어 있음", 15, DIM, false, font_r))
		var g := Control.new()
		g.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(g)
		v.add_child(_label("새 기록을 시작해요", 15, DIM, true, font_r))
		v.add_child(_wide_btn("새로 시작", func(): _name_dlg(i, true), true))
		var im := _small_btn("저장 코드로 불러오기", func(): _code_dlg(i, false))
		im.add_theme_font_size_override("font_size", 13)
		im.custom_minimum_size = Vector2(Game.th(0, 200), Game.th(30, 44))
		v.add_child(im)
		return p
	var nm := HBoxContainer.new()
	nm.add_theme_constant_override("separation", 8)
	var nl := _label(Meta.slot_name(i), 26, Color.WHITE, false)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.clip_text = true
	nm.add_child(nl)
	var rn := _small_btn("이름 바꾸기", func(): _name_dlg(i, false))
	rn.add_theme_font_size_override("font_size", 12)
	rn.custom_minimum_size = Vector2(0, Game.th(28, 40))
	rn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nm.add_child(rn)
	v.add_child(nm)
	var bd := HBoxContainer.new()
	bd.add_theme_constant_override("separation", 6)
	var ic := TextureRect.new()
	ic.texture = DB.tex("res://art/icons/glyph/badge.png")
	ic.custom_minimum_size = Vector2(24, 24)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bd.add_child(ic)
	bd.add_child(_label("휘장 %d" % int(d.badges), 20, Color.WHITE, false))
	top.add_child(bd)
	var n_up := 0
	for k in d.up:
		n_up += int(d.up[k])
	v.add_child(_kv("휘장 강화", "%d단계" % n_up))
	v.add_child(_kv("원정", "%d번 · 성공 %d번" % [int(d.runs), int(d.wins)]))
	v.add_child(_kv("최고 기록", "%d막 돌파" % int(d.best)))
	if int(d.get("ts", 0)) > 0:
		var dt := Time.get_datetime_dict_from_unix_time(int(d.ts) + int(Time.get_time_zone_from_system().bias) * 60)
		v.add_child(_kv("마지막", "%d.%02d.%02d %02d:%02d" % [dt.year, dt.month, dt.day, dt.hour, dt.minute]))
	var g2 := Control.new()
	g2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(g2)
	var r = d.get("run")
	if r is Dictionary:
		var hn: String = DB.heroes[r.hero].name
		var bn := ""
		for b in DB.builds.get(r.hero, []):
			if b.id == r.build:
				bn = " · " + str(b.n)
		var where := "%d막 앞 마을" % (int(r.act) + 1) if r.in_town else "%d막" % (int(r.act) + 1)
		var box := _card(340, 0)
		var bv: VBoxContainer = box.get_meta("v")
		bv.add_theme_constant_override("separation", 2)
		bv.add_child(_label("진행 중인 원정", 13, Color(0.55, 0.85, 1), false, font_r))
		bv.add_child(_label("%s%s · Lv %d" % [hn, bn, int(r.carry.get("lv", 1))], 16, Color.WHITE, false))
		bv.add_child(_label("%s %s · %s" % [DB.episodes[int(r.ep)].n, DB.diff[int(r.diff)].n, where], 14, DIM, false, font_r))
		v.add_child(box)
		v.add_child(_wide_btn("이 원정대로 시작", func(): _enter(i), true))
		var key := "quit%d" % i
		var q := _wide_btn("정말 포기할까요? (한 번 더)" if _arm == key else "원정 포기 (휘장 정산)", func():
			if _arm != key:
				_arm = key
				_fill_slots()
				return
			_arm = ""
			Meta.use_slot(i)
			Meta.resume()
			var res := Meta.settle(false)
			_slot_msg.text = "슬롯 %d: 원정을 포기했어요 · 휘장 +%d (보유 %d)" % [i + 1, int(res.got), int(res.total)]
			_fill_slots())
		q.add_theme_color_override("font_color", Color(1, 0.6, 0.5))
		v.add_child(q)
	else:
		v.add_child(_wide_btn("이 원정대로 시작", func(): _enter(i), true))
	var cr := HBoxContainer.new()
	cr.add_theme_constant_override("separation", 6)
	for it in [["저장 코드 복사", true], ["코드로 덮어쓰기", false]]:
		var cb := _small_btn(it[0], func(): _code_dlg(i, it[1]))
		cb.add_theme_font_size_override("font_size", 13)
		cb.custom_minimum_size = Vector2(0, Game.th(30, 42))
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cr.add_child(cb)
	v.add_child(cr)
	var dk := "del%d" % i
	var del := _small_btn("정말 지울까요? 되돌릴 수 없어요" if _arm == dk else "슬롯 지우기", func():
		if _arm != dk:
			_arm = dk
			_fill_slots()
			return
		_arm = ""
		Meta.erase_slot(i)
		_slot_msg.text = "슬롯 %d을 지웠어요" % (i + 1)
		_fill_slots())
	del.add_theme_color_override("font_color", Color(1, 0.55, 0.45) if _arm == dk else Color(0.7, 0.62, 0.55))
	del.add_theme_font_size_override("font_size", 13)
	del.custom_minimum_size = Vector2(Game.th(0, 160), Game.th(30, 42))
	v.add_child(del)
	return p


## 슬롯 고르기 → 메인 화면 (싱글·멀티·우편함은 이 슬롯으로)
func _enter(i: int) -> void:
	if Meta.who != "" and Meta.acct.state == "busy" and not Meta.acct.synced:   # 켜자마자 눌렀으면: 다른 기기에서 한 것부터 (길어도 3초)
		_slot_msg.text = "서버 저장을 확인하는 중…"
		var t0 := Time.get_ticks_msec()
		while Meta.acct.state == "busy" and Time.get_ticks_msec() - t0 < 3000:
			await get_tree().process_frame
		if not is_inside_tree():
			return
		_slot_msg.text = ""
		if Meta.peek(i) == null:   # 다른 기기에서 지운 칸
			_fill_slots()
			return
	Meta.use_slot(i)
	show_screen("main")


## 원정대 이름 정하기 (새 슬롯) / 바꾸기
func _name_dlg(i: int, is_new: bool) -> void:
	if _cdlg:
		_cdlg.queue_free()
	_cdlg = Control.new()
	_cdlg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cdlg.mouse_filter = Control.MOUSE_FILTER_STOP
	_slots.add_child(_cdlg)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cdlg.add_child(dim)
	var root := _panel_root(Vector2(520, 250), "슬롯 %d · %s" % [i + 1, "새 원정대" if is_new else "원정대 이름 바꾸기"])
	remove_child(root)
	_cdlg.add_child(root)
	var psb: StyleBoxFlat = root.get_meta("panel").get_theme_stylebox("panel").duplicate()
	psb.bg_color = Color(0.09, 0.075, 0.06)
	root.get_meta("panel").add_theme_stylebox_override("panel", psb)
	var body: VBoxContainer = root.get_meta("body")
	body.add_child(_label("원정대장의 이름을 정해 주세요 (한글 %d자, 영어 %d자까지). 멀티플레이에서도 이 이름으로 보여요." % [Meta.NAME_KO, Meta.NAME_MAX], 14, DIM, false, font_r))
	body.get_child(-1).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var le := _field(Meta.slot_name(i) if not is_new else Meta.old_name(), 470)
	le.max_length = Meta.NAME_MAX
	le.set_meta("kind", "name")   # 웹판: 이 자리에 브라우저 글칸을 띄워요 (휴대폰 자판이 올라오게)
	body.add_child(le)
	_name_le = le
	var msg := _label("", 14, Color(1, 0.6, 0.5), false, font_r)
	body.add_child(msg)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	var ok := func(_t = ""):
		_sync_web_fields()
		var n := le.text.strip_edges()
		if n == "":
			msg.text = "이름을 적어 주세요"
			return
		if Meta.name_long(n):
			msg.text = "이름이 너무 길어요 (한글 %d자, 영어 %d자까지)" % [Meta.NAME_KO, Meta.NAME_MAX]
			return
		_cdlg.queue_free()
		_cdlg = null
		if not is_new:
			Meta.set_slot_name(i, n)
			_fill_slots()
			return
		var first := true   # 기록이 하나도 없으면 처음 하는 사람: 튜토리얼부터 (끝나면 캐릭터 선택)
		for k in Meta.SLOTS:
			if Meta.peek(k) != null or Meta.guest_saves()[k] != null:
				first = false
		Meta.use_slot(i)
		Meta.set_slot_name(i, n)
		if first:
			Game.start_tutorial("title")
			get_tree().change_scene_to_file("res://scenes/world.tscn")
		else:
			show_screen("main")
	le.text_submitted.connect(ok)
	_name_ok = ok
	var go := _small_btn("시작하기" if is_new else "바꾸기", ok)
	go.add_theme_color_override("font_color", GOLD)
	row.add_child(go)
	row.add_child(_small_btn("취소", func():
		_cdlg.queue_free()
		_cdlg = null))
	if not Web.text_ok():   # 웹판은 브라우저 글칸을 눌러서 써요
		le.grab_focus.call_deferred()
		le.select_all.call_deferred()


func _wide_btn(t: String, cb: Callable, main := false) -> Button:
	var b := _small_btn(t, cb)
	b.size_flags_horizontal = Control.SIZE_FILL
	b.custom_minimum_size = Vector2(340, 44)
	if main:
		b.add_theme_color_override("font_color", GOLD)
	return b


# ------------------------------------------------------------------ 저장 코드 창 (exe ↔ 웹 옮기기)
var _cdlg: Control = null


func _code_dlg(i: int, out: bool) -> void:
	if _cdlg:
		_cdlg.queue_free()
	_cdlg = Control.new()
	_cdlg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cdlg.mouse_filter = Control.MOUSE_FILTER_STOP
	_slots.add_child(_cdlg)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cdlg.add_child(dim)
	var root := _panel_root(Vector2(820, 400), "슬롯 %d · %s" % [i + 1, "저장 코드 복사" if out else "저장 코드 불러오기"], Vector2(600, 0))
	remove_child(root)
	_cdlg.add_child(root)
	var psb: StyleBoxFlat = root.get_meta("panel").get_theme_stylebox("panel").duplicate()
	psb.bg_color = Color(0.09, 0.075, 0.06)
	root.get_meta("panel").add_theme_stylebox_override("panel", psb)
	var body: VBoxContainer = root.get_meta("body")
	body.add_child(_label("이 코드를 복사해서 다른 곳(exe ↔ 웹판)의 저장 슬롯 화면에서 '저장 코드로 불러오기'에 붙여 넣으면 이 슬롯이 그대로 옮겨져요." if out
		else "다른 곳에서 복사한 저장 코드를 아래 칸에 붙여 넣어 주세요. 불러오면 이 슬롯의 기록은 코드 내용으로 바뀌어요.", 14, DIM, false, font_r))
	body.get_child(-1).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var te := TextEdit.new()
	Fit.msize(te, Vector2(780, 170), Vector2(560, 200))
	te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	te.add_theme_font_size_override("font_size", 13)
	te.add_theme_font_override("font", font_r)
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.04, 0.035, 0.03)
	tsb.border_color = EDGE
	tsb.set_border_width_all(1)
	tsb.set_content_margin_all(8)
	te.add_theme_stylebox_override("normal", tsb)
	te.add_theme_stylebox_override("read_only", tsb)
	te.add_theme_stylebox_override("focus", tsb)
	body.add_child(te)
	var msg := _label("", 15, GOLD, false)
	body.add_child(msg)
	var row := Fit.row(10)
	body.add_child(row)
	if out:
		te.text = Meta.export_code(i)
		te.editable = false
		row.add_child(_small_btn("복사하기", func():
			te.select_all()
			_clip_set(te.text)
			msg.text = "복사했어요." if OS.has_feature("web") or OS.has_feature("mobile") else "복사했어요. 안 되면 칸을 눌러 Ctrl+A, Ctrl+C 로 복사해 주세요."))
	else:
		te.placeholder_text = "여기를 누르면 붙여넣기 창이 열려요 (AE1- 로 시작하는 저장 코드)" if OS.has_feature("web") else "AE1- 로 시작하는 저장 코드를 여기에 붙여 넣어요"
		if not OS.has_feature("web"):
			row.add_child(_small_btn("클립보드에서 붙여넣기", func(): te.text = DisplayServer.clipboard_get()))
		else:
			row.add_child(_big(_small_btn("붙여넣기", func(): _web_paste(te, msg))))
			web_paste_tap(te, msg, "붙여 넣었어요. '이 슬롯에 불러오기'를 눌러 주세요.")
		var armed := [false]
		var go := _small_btn("이 슬롯에 불러오기", func(): pass)
		go.add_theme_color_override("font_color", GOLD)
		go.pressed.connect(func():
			if Meta.peek(i) != null and not armed[0]:
				armed[0] = true
				go.text = "지금 기록을 덮어써요. 한 번 더 누르면 불러와요"
				return
			var err := Meta.import_code(i, te.text)
			if err != "":
				msg.text = err
				armed[0] = false
				go.text = "이 슬롯에 불러오기"
				return
			_cdlg.queue_free()
			_cdlg = null
			_slot_msg.text = "슬롯 %d에 저장 코드를 불러왔어요" % (i + 1)
			_fill_slots())
		row.add_child(go)
		if not OS.has_feature("web"):
			te.grab_focus.call_deferred()
	row.add_child(_small_btn("닫기", func():
		_cdlg.queue_free()
		_cdlg = null))


## 휴대폰 손가락으로 누르기 쉽게 큰 단추
func _big(b: Button) -> Button:
	b.custom_minimum_size = Vector2(200, 46)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", GOLD)
	return b


## 웹판은 iframe 안이라 막힐 수 있어서 옛 방식(execCommand)도 같이 써요
func _clip_set(t: String) -> void:
	DisplayServer.clipboard_set(t)
	if OS.has_feature("web"):
		DisplayServer.window_set_ime_active(false)
		JavaScriptBridge.eval(_COPY_JS % JSON.stringify(t), true)


## 웹판(휴대폰 포함) 붙여넣기: 진짜 글칸이 있는 창을 바로 띄워요 (게임 속 칸은 그림이라 길게 눌러도 붙여넣기 메뉴가 안 떠요).
##  · 창 안의 큰 '붙여넣기' 단추: 브라우저 클립보드를 읽어요 (진짜 단추를 눌러야 허락돼요)
##  · 칸을 길게 눌러 붙여 넣으면 확인을 누르지 않아도 바로 들어가요
##  · 자판이 올라와도 가려지지 않게 창과 단추는 화면 위쪽에
const _PASTE_JS := """(function(){window.__abyssPaste=null;var fin=false;
var o=document.createElement('div');o.style.cssText='position:fixed;inset:0;z-index:99999;background:rgba(0,0,0,.75);display:flex;align-items:flex-start;justify-content:center;padding-top:10px;box-sizing:border-box';
var p=document.createElement('div');p.style.cssText='background:#1a1510;border:2px solid #8c7350;border-radius:8px;padding:12px;width:min(600px,94vw);box-sizing:border-box;font:15px sans-serif;color:#eee';
var r=document.createElement('div');r.style.cssText='display:flex;gap:8px;margin-bottom:8px;align-items:center';
var t=document.createElement('textarea');t.placeholder='여기를 길게 눌러 붙여넣기 (AE1- 로 시작하는 저장 코드)';t.style.cssText='width:100%;height:min(120px,26vh);box-sizing:border-box;background:#0a0908;color:#eee;border:2px solid #f2c24f;border-radius:6px;padding:8px;font-size:16px;-webkit-user-select:text;user-select:text';
var m=document.createElement('div');m.style.cssText='margin-top:6px;color:#ccc;font-size:14px';m.textContent='노란 붙여넣기 단추를 누르거나, 칸을 길게 눌러 붙여 넣으세요. 붙여 넣으면 바로 들어가요.';
function bt(n,f,big){var b=document.createElement('button');b.type='button';b.textContent=n;b.style.cssText='height:46px;font-size:16px;border-radius:6px;border:1px solid #8c7350;'+(big?'flex:1;background:#f2c24f;color:#1a1510;font-weight:bold':'padding:0 14px;background:#2a2219;color:#f2c24f');b.onclick=f;r.appendChild(b);}
function end(v){if(fin)return;fin=true;window.__abyssPaste=v;o.remove();var c=document.querySelector('canvas');if(c)c.focus();}
function look(){var v=t.value.trim();if(v.indexOf('AE1-')>=0&&v.length>60)setTimeout(function(){end(t.value);},120);}
function read(say){try{navigator.clipboard.readText().then(function(v){if(v&&v.indexOf('AE1-')>=0)end(v);else if(say)m.textContent=v?'복사한 글이 저장 코드(AE1-…)가 아니에요. 저장 코드를 다시 복사해 주세요.':'복사한 글이 없어요. 저장 코드를 먼저 복사해 주세요.';}).catch(function(){if(say){m.textContent='브라우저가 막았어요. 위 칸을 길게 눌러 붙여넣기를 골라 주세요.';t.focus();}});}catch(e){if(say){m.textContent='위 칸을 길게 눌러 붙여넣기를 골라 주세요.';t.focus();}}}
bt('붙여넣기',function(){read(true);},true);bt('확인',function(){end(t.value);});bt('취소',function(){end('');});
['pointerdown','pointerup','mousedown','mouseup','touchstart','touchend','touchmove','click','wheel','keydown','keyup','keypress','contextmenu'].forEach(function(n){o.addEventListener(n,function(e){e.stopPropagation();});});
t.addEventListener('input',look);t.addEventListener('paste',function(){setTimeout(look,30);});
p.appendChild(r);p.appendChild(t);p.appendChild(m);o.appendChild(p);document.body.appendChild(o);
if(!('ontouchstart' in window))setTimeout(function(){t.focus();},50);read(false);})()"""


## 웹판: 게임 속 코드 칸을 눌러도 붙여넣기 창이 뜨게 (휴대폰에서 단추를 찾지 않아도 되게)
func web_paste_tap(te: TextEdit, msg: Label, done: String) -> void:
	if not OS.has_feature("web"):
		return
	te.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed and te.text == "":
			te.accept_event()
			_web_paste(te, msg, done))


func _web_paste(te: TextEdit, msg: Label, done := "붙여 넣었어요. '이 슬롯에 불러오기'를 눌러 주세요.") -> void:
	te.release_focus()
	DisplayServer.window_set_ime_active(false)
	JavaScriptBridge.eval(_PASTE_JS, true)
	msg.text = ""
	for k in 600:   # 최대 2분 기다려요
		await get_tree().create_timer(0.2).timeout
		if not is_instance_valid(te):
			return
		var v = JavaScriptBridge.eval("window.__abyssPaste", true)
		if v is String:
			JavaScriptBridge.eval("window.__abyssPaste=null", true)
			if v.strip_edges() != "":
				te.text = v
				msg.text = done
			return


## 웹판 복사: 코드가 선택된 칸을 띄우고 바로 복사해요. 막힌 브라우저(휴대폰·iframe)는 그 칸을 길게 눌러 복사하면 돼요
const _COPY_JS := """(function(v){var o=document.createElement('div');o.style.cssText='position:fixed;inset:0;z-index:99999;background:rgba(0,0,0,.75);display:flex;align-items:flex-start;padding-top:10px;box-sizing:border-box;justify-content:center';
['pointerdown','pointerup','mousedown','mouseup','touchstart','touchend','touchmove','click','wheel','keydown','keyup','keypress','contextmenu'].forEach(function(n){o.addEventListener(n,function(e){e.stopPropagation();});});
var p=document.createElement('div');p.style.cssText='background:#1a1510;border:2px solid #8c7350;border-radius:8px;padding:12px;width:min(600px,94vw);box-sizing:border-box;font:15px sans-serif;color:#eee';
var h=document.createElement('div');h.style.cssText='color:#f2c24f;font-size:18px;margin-bottom:8px';h.textContent='저장 코드 복사';
var m=document.createElement('div');m.style.cssText='margin-bottom:8px;color:#ccc';
var t=document.createElement('textarea');t.readOnly=true;t.value=v;t.style.cssText='width:100%%;height:min(140px,30vh);box-sizing:border-box;background:#0a0908;color:#eee;border:1px solid #8c7350;font-size:14px;-webkit-user-select:text;user-select:text';
var w=document.createElement('div');w.style.cssText='display:flex;gap:8px;margin:0 0 8px';
var g=document.createElement('button');g.textContent='복사하기';g.style.cssText='flex:1;height:46px;font-size:16px;font-weight:bold;background:#f2c24f;color:#1a1510;border:1px solid #8c7350;border-radius:6px';
g.onclick=function(){t.focus();t.select();t.setSelectionRange(0,v.length);var k=false;try{k=document.execCommand('copy');}catch(e){}if(navigator.clipboard&&navigator.clipboard.writeText)navigator.clipboard.writeText(v).then(function(){say(true);}).catch(function(){say(k);});else say(k);};
var b=document.createElement('button');b.textContent='닫기';b.style.cssText='padding:0 18px;height:46px;font-size:16px;background:#2a2219;color:#f2c24f;border:1px solid #8c7350;border-radius:6px';w.appendChild(g);w.appendChild(b);
b.onclick=function(){o.remove();var c=document.querySelector('canvas');if(c)c.focus();};
p.appendChild(h);p.appendChild(w);p.appendChild(m);p.appendChild(t);o.appendChild(p);document.body.appendChild(o);
t.focus();t.select();t.setSelectionRange(0,v.length);var ok=false;try{ok=document.execCommand('copy');}catch(e){}
function say(k){m.textContent=k?'복사됐어요. 다른 곳의 저장 슬롯 화면에서 붙여 넣으세요.':'자동 복사가 막혔어요. 아래 칸을 길게 눌러 전체 선택 → 복사 해 주세요.';}
say(ok);if(navigator.clipboard&&navigator.clipboard.writeText){navigator.clipboard.writeText(v).then(function(){say(true);}).catch(function(){});}
})(%s)"""
