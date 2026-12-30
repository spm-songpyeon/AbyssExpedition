extends "res://scripts/title.gd"
## 멀티 원정 준비: 방장이 대기실에서 "원정 출발"을 누르면 모두에게 떠요 (menu.gd 가 띄우고 치워요)
## 1 영웅 고르기: 모두 함께. 왼쪽에 누가 무엇을 고르는 중인지, 확정했는지 보여요
## 2 에피소드·난이도: 모두 확정하면. 방장이 고르고 나머지는 같은 화면을 함께 봐요 → 방장이 출발
## 지금 단계는 Net.opts.ph (0 대기실 · 1 영웅 · 2 에피소드 · 3 출발). 채팅은 두 화면 모두에서 돼요 (crew.gd)

const Crew := preload("res://scripts/crew.gd")
const FORCE_T := 20.0        # 방장이 확정하고 이만큼 지나도 안 고른 사람이 있으면 "기다리지 않고 진행"

var menu: Control            # 대기실 (menu.gd)
var crew: Control
var _ok := false             # 내 영웅을 확정했는지
var _ok_at := -9999          # 확정·취소를 누른 때 (그 직후에는 방장에게서 늦게 온 옛 소식을 믿지 않아요)
var _dirty := true           # 고른 것이 바뀌어서 알려야 해요
var _send := 0.0
var _all_t := 0.0
var _late := 0.0
var _out := -1.0
var _many := false           # 다섯 명부터: 세로 화면은 동료 칸을 두 줄로


func _setup() -> void:
	crew = Crew.new()
	crew.font = font
	crew.lines = menu._chat_lines
	crew.on_force = func(): Net.force_picks()
	add_child(crew)
	_s1.on_pick = func(h: String, b: String):
		_hero = h
		_build = b
		_dirty = true
		_rune_text()
	_s1.on_next = func(): confirm(not _ok)
	_s2.crew = true
	_s2.on_pick = func(e: int, d: int):   # 방장이 고르면 모두에게
		_ep = e
		_diff = d
		if Net.is_host and _s2.opened(e) and (e != int(Net.opts.ep) or d != int(Net.opts.diff)):
			Net.set_opts(e, d)
	sync()


func _remember() -> void:
	super()
	if menu._my_b != "":   # 이 방에서 이미 골라 본 영웅
		_hero = menu._my_h
		_build = menu._my_b
	if Net.is_host:   # 모두가 연 가장 높은 에피소드를 미리 골라 둬요
		_ep = Net.open_ep()
		Net.set_opts(_ep, _diff)
	else:
		_ep = int(Net.opts.ep)
		_diff = int(Net.opts.diff)


## 방 정보가 바뀔 때마다 (menu.gd 가 불러요)
func sync() -> void:
	if crew == null:   # 아직 만드는 중
		return
	var r: Dictionary = Net.roster.get(Net.me, {})
	if not r.is_empty() and Time.get_ticks_msec() - _ok_at > 1200:
		_ok = bool(r.get("r", false))
	_s2.mine = Net.is_host
	var top: int = _s2.open_top
	_s2.open_top = Net.open_ep()
	var w := ""
	for id in Net.roster:
		if not Net.roster[id].r:
			w = "%s님이 영웅을 고르는 중" % str(Net.roster[id].n)
	_s2.wait_t = w
	if _step == 1 and _s2.visible:
		# 참가자는 늘 방장을 따라가고, 방장은 덜 연 사람이 들어와 고른 에피소드가 잠겼을 때만
		if _s2.hold < 0 and (not Net.is_host or (_s2.open_top < top and _s2.ep > _s2.open_top)):
			_s2.follow(int(Net.opts.ep), int(Net.opts.diff))
		_s2._fill()
	elif not Net.is_host:
		_ep = int(Net.opts.ep)
		_diff = int(Net.opts.diff)
	_look()


func _look() -> void:
	if _many != (Net.roster.size() > 4):
		_lay()
	_s1.lock = _ok
	var left := 0
	for id in Net.roster:
		left += int(not Net.roster[id].r and id != Net.me)
	_s1.next_text("이 영웅으로 확정" if not _ok else ("확정 취소 · %d명 기다리는 중" % left if left > 0 else "확정 취소"), _ok)
	crew.fill(_step == 1, Net.is_host and _ok and _late > FORCE_T)


func confirm(v: bool) -> void:
	if _gone or v == _ok or int(Net.opts.get("ph", 0)) >= 3:
		return
	_ok = v
	_ok_at = Time.get_ticks_msec()
	_late = 0.0
	Sfx.play("buff_on" if v else "ui_click", null, -6.0)
	_tell()
	_look()


func _tell() -> void:
	_dirty = false
	_send = 0.15
	menu._my_h = _hero
	menu._my_b = _build
	Net.set_pick(_hero, _build, _ok)


func chat(t: String) -> void:
	crew.add(t)


## 위에 다른 창이 떠 있는지 (웹판: 그동안 브라우저 글칸을 치워요)
func covered() -> bool:
	return is_instance_valid(_win) or is_instance_valid(_fx) or _gone


func _process(dt: float) -> void:
	super(dt)
	if _gone:
		if _out >= 0.0 and Net.is_host:   # 도장이 찍히고 어두워진 다음 함께 출발
			_out += dt
			if _out > 0.8:
				_out = -1.0
				Net.host_start()
		return
	if Fit.tall and _step == 0 and crew._btn_r != _s1.chat_r:   # 세로 화면: "전신 보기" 글이 바뀌면 옆의 채팅 단추도 따라가요
		_lay()
	var ph := int(Net.opts.get("ph", 0))
	_send -= dt
	if _dirty and _send <= 0.0:
		_tell()
	if ph >= 3:
		_depart()
		return
	var to := 1 if ph == 2 and _ok else 0
	if to != _step and _busy <= 0.0:
		_move(to)
	if not Net.is_host:
		return
	var all := Net.all_picked()
	_all_t = _all_t + dt if all else 0.0
	if ph == 1 and _all_t > 0.7:   # 모두 확정 → 게시판으로
		Net.set_phase(2)
	var was := _late > FORCE_T
	_late = _late + dt if _ok and not all else 0.0
	if was != (_late > FORCE_T):
		_look()


func _move(i: int) -> void:
	super.go_step(i)
	if Game.touch:
		crew.pop(false)
	var t := UI.tw(crew)   # 동료·채팅 칸도 새 자리로
	t.tween_property(crew, "modulate:a", 0.0, 0.15)
	t.chain().tween_callback(func():
		_look()
		_lay())
	t.chain().tween_property(crew, "modulate:a", 1.0, 0.25).set_delay(0.2)


## 위쪽 줄의 단계 글자: 1 을 누르면 영웅을 다시 골라요. 2 는 모두 확정해야 넘어가요
func go_step(i: int) -> void:
	if i == 0 and _step == 1:
		confirm(false)


func _go_back() -> void:
	if _gone:
		return
	if Net.is_host:   # 모두 함께 대기실로
		Net.set_phase(0)
	else:
		Net.leave()
		menu.show_screen("multi")


func _refresh() -> void:
	super()
	_back.text = "‹ 모두 방으로" if Net.is_host else "‹ 방 나가기"
	(_steps.get_child(2) as Button).text = "2  에피소드 · 난이도" + ("" if Net.is_host else " (방장)")


func _lay() -> void:
	if _right == null or crew == null:
		return
	var top := 112.0 if Fit.tall else 62.0
	_many = Net.roster.size() > 4
	var ex := 62.0 if Fit.tall and _many else 0.0   # 둘째 줄
	_s1.side = 0.0 if Fit.tall else 256.0
	_s1.head = 70.0 + ex if Fit.tall else 0.0
	_s2.crew_ex = ex
	super()
	_team.visible = false
	crew.size = size
	if Fit.tall:
		var b: Rect2 = _s1.chat_r if _step == 0 else Rect2(24, size.y - 82, 260, 56)
		crew.lay(Rect2(24, top + 2, size.x - 48, 60 + ex), 3 if _many else 4, b, Rect2(24, top + 70 + ex, size.x - 48, 420 - ex))
	elif _step == 0:
		crew.lay(Rect2(24, top + 10, 232, 488 - top - 10), 1, Rect2(), Rect2(272, top + 8, 520, 330))
	else:
		crew.lay(_s2.crew_r, 2, Rect2(), Rect2(28, top + 8, 520, 330))


func _open(w: Control) -> void:
	super(w)
	w.on_close = func():
		_refresh()
		_dirty = true   # 핵심 룬을 바꿨을 수 있어요


## 방장이 출발을 눌렀어요
func _start() -> void:
	if not _gone and _busy <= 0.0 and Net.is_host and Net.all_picked():
		Net.set_phase(3)


## 모두의 화면: 수배지에 "출정" 도장 → 어두워지며 출발
func _depart() -> void:
	_gone = true
	_out = 0.0
	if _s2.visible:
		_s2.stamp()
	var f := ColorRect.new()
	f.color = Color(0, 0, 0, 0)
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(f)
	var t := create_tween()
	t.tween_interval(0.42)
	t.tween_property(f, "color:a", 1.0, 0.3)


## Enter = 채팅 쓰기, Esc = 채팅 그만 → 전투 장면 닫기 → 확정 취소. 나머지 글쇠는 혼자 할 때와 같아요
func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.is_pressed() or _gone or is_instance_valid(_win) or is_instance_valid(_fx):
		return
	if crew.typing():
		if ev.is_action_pressed("ui_cancel"):
			crew.msg.release_focus()
	elif ev.is_action_pressed("ui_accept") and not ev.is_echo():
		if ev is InputEventKey and ev.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			if Web.text_ok():
				menu.web_chat_focus()
			else:
				crew.msg.grab_focus()
	elif ev.is_action_pressed("ui_cancel"):
		if _step == 1 or not _s1.back():
			confirm(false)
	else:
		super(ev)
		return
	if is_inside_tree():
		get_viewport().set_input_as_handled()
