extends Control
## 우리 팀 창: 탭 키를 누르고 있는 동안 모두의 아이템·장화·골드를 보여 줘요 (떼면 닫혀요. 게임은 안 멈춰요)
## 휴대폰: 왼쪽 위 파티 칸을 눌러 열고, 아이템을 누르면 설명, 다른 곳을 누르면 닫혀요
## 남의 가방은 그 사람 컴퓨터가 알려 줘요 (Net.wev "bag"): 아이템이 바뀔 때 · 새로 만났을 때 · 내가 창을 열고 있는 동안(1초마다 물어봐요)
## (class_name 을 쓰면 PC판 뼈대가 바뀌어서 load 로 불러요)

const Fit := preload("res://scripts/phone_fit.gd")
const TIER_C := [Color(0.5, 0.47, 0.42), Color(0.62, 0.55, 0.46), Color(0.55, 0.72, 0.95), Color(1, 0.82, 0.35), Color(1, 0.5, 0.22)]
const GOLD := Color(0.95, 0.76, 0.31)
const DIM := Color(0.62, 0.58, 0.52)
const SLOTS := 10            # 아이템 칸은 최대 10칸 (막을 깰 때마다 1칸씩 열려요)

static var bags: Dictionary = {}   # 사람 번호 → [아이템, 장화, 신화, 골드, 레벨, 칸 수] (맵을 옮겨도 남아 있게 static)
static var bags_run := 0           # 어느 원정의 것인지 (새 원정이면 비워요)

var hud: Node
var world: Node
var on := false
var _sig := ""               # 지난번에 보낸 내 가방
var _met: Dictionary = {}    # 지금 같은 곳에서 보이는 사람 (새로 보이면 내 가방을 보내 줘요)
var _chk := 0.0
var _ask := 0.0
var _rects: Array = []       # [자리, 아이템 id("" = 장화), 장화 id, 신화인지]
var _pick := -1              # 휴대폰: 눌러서 고른 칸


func setup(h: Node) -> void:
	hud = h
	world = h.world
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	visible = false
	if bags_run != Game.run_seed:
		bags_run = Game.run_seed
		bags.clear()


# ------------------------------------------------------------------ 여닫기
func open(v: bool) -> void:
	if v and (world.player == null or not hud.free_screen() or hud.map_open or hud.chat_open()):
		return
	if on == v:
		return
	on = v
	visible = v
	_pick = -1
	_ask = 0.0
	queue_redraw()


## hud 가 먼저 물어봐요. 이 창이 쓴 입력이면 true
func input(ev: InputEvent) -> bool:
	if ev is InputEventKey and ev.keycode == KEY_TAB:
		if not ev.pressed:
			var was := on and not Game.touch
			if was:
				open(false)
			return was
		if ev.alt_pressed or ev.ctrl_pressed or ev.meta_pressed or hud.chat_open() or not hud.free_screen():
			return false
		if not ev.echo:
			open(true)
		return true   # 누르고 있는 동안 버튼 고르기(ui_focus_next)로 새지 않게
	if on and ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE and Game.touch:
		open(false)
		return true
	if on and Game.touch and ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var i := _at(ev.position)
		if i >= 0 and i != _pick:
			_pick = i
		else:
			open(false)
			world._no_hold = true   # 창을 닫으려고 누른 자리로 걸어가지 않게 (손을 뗄 때까지)
		return true
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and on and not Game.touch:
		open(false)   # Alt+Tab 등으로 게임 창을 벗어나면 키를 뗀 걸 못 들어요


func _process(dt: float) -> void:
	if on:
		if not hud.free_screen() or hud.map_open or world.player == null:
			open(false)
		else:
			_ask -= dt
			if _ask <= 0.0:   # 보고 있는 동안: 골드까지 새로 물어봐요
				_ask = 1.0
				Net.wev("bagq", [])
			queue_redraw()
	_chk -= dt
	if _chk <= 0.0:
		_chk = 0.5
		_sync()


# ------------------------------------------------------------------ 가방 주고받기
func _mine() -> Array:
	return [Game.inv.duplicate(), Game.boots, Game.myth, int(world.player.gold), int(world.player.lv), Game.inv_cap()]


func _sync() -> void:
	if not Net.online or world.player == null:
		return
	var s := "%s|%s|%s|%d" % [",".join(PackedStringArray(Game.inv)), Game.boots, Game.myth, Game.inv_cap()]
	if s != _sig:
		_sig = s
		send(0)
	for id in world.others:
		var here: bool = is_instance_valid(world.others[id]) and world.others[id].visible
		if here and not _met.has(id):
			send(id)
			world.loot_sync(id)
	_met = {}
	for id in world.others:
		_met[id] = true


## 내 가방 보내기 (peer 0 = 모두에게)
func send(peer: int) -> void:
	if world.player != null:
		Net.wev("bag", _mine(), peer)


func got(peer: int, a: Array) -> void:
	if a.size() >= 6 and a[0] is Array:
		bags[peer] = a


# ------------------------------------------------------------------ 그리기
## 줄 목록: 나 → 동료(방에 들어온 차례) → 용병
func rows() -> Array:
	var out: Array = []
	var p = world.player
	out.append({"n": Net.my_name if Net.online else "나", "h": Game.hero, "b": str(p.bdef.get("id", "")), "lv": int(p.lv), "bag": _mine(), "c": Color(1, 0.95, 0.6), "st": "쓰러짐" if p.dead else "", "me": true})
	if Net.online:
		for id in Net.roster:
			if id == Net.me:
				continue
			var r: Dictionary = Net.roster[id]
			var g = world.others.get(id)
			var here: bool = g != null and is_instance_valid(g) and g.visible
			var bag: Array = bags.get(id, [])
			out.append({"n": str(r.get("n", "동료")), "h": str(r.get("h", "glad")), "b": str(r.get("b", "")), "lv": int(g.lv) if here else (int(bag[4]) if bag.size() > 4 else 1), "bag": bag, "c": Color(0.6, 0.85, 1),
				"st": "다른 곳에 있습니다" if not here else ("쓰러짐" if g.dead else "")})
	for m in world.mercs:
		if not is_instance_valid(m) or m.slot < 0 or m.slot >= Game.mercs.size():
			continue
		var d: Dictionary = Game.mercs[m.slot]
		out.append({"n": "용병", "h": str(d.h), "b": str(DB.builds[d.h][int(d.get("b", 0))].id), "lv": int(p.lv), "bag": [d.get("inv", []), "", str(d.get("myth", "")), int(d.get("gold", 0)), int(p.lv), Game.inv_cap()], "c": Color(0.56, 0.89, 1), "st": "쓰러짐" if m.dead else ""})
	return out


func _draw() -> void:
	_rects = []
	if not on or world.player == null:
		return
	var list := rows()
	var tall := Fit.tall
	var cell := 40.0 if not tall else 52.0
	var gap := 4.0
	var rh := 62.0 if not tall else 128.0
	var ab := Game.mode == "abyss"   # 어비스 원정: 장착한 6칸만 보여 주고 가방은 개수만
	var w := 236.0 + ((Game.EQ_MAX if ab else SLOTS) + 1) * (cell + gap) + 12.0 + (176.0 if ab else 84.0) if not tall else 24.0 + (SLOTS + 1) * (cell + gap)
	var h := 44.0 + list.size() * rh + 8.0
	# 휴대폰은 화면이 작아서 크게. 아래 스킬 막대와 위 보스 체력바는 가리지 않게
	var k := clampf(minf(size.x * 0.94 / w, (size.y - 210.0) / h), 0.6, 1.6 if Game.touch else 1.0)
	var o := Vector2((size.x - w * k) / 2.0, maxf(84.0, (size.y - 150.0 - h * k) / 2.0 + 20.0))
	draw_set_transform(o, 0.0, Vector2(k, k))
	draw_rect(Rect2(0, 0, w, h), Color(0.06, 0.052, 0.05, 0.93))
	draw_rect(Rect2(0, 0, w, h), Color(0.55, 0.45, 0.3, 0.9), false, 1.5)
	_t(Vector2(14, 28), "우리 팀 장비", 17, GOLD)
	_tr(Vector2(w - 14, 27), "아이템을 누르면 설명 · 다른 곳을 누르면 닫힙니다" if Game.touch else "Tab을 떼면 닫힙니다 · 아이템에 마우스를 올리면 설명", 12, DIM)
	var y := 40.0
	for r in list:
		_row(r, y, w, rh, cell, gap, tall, o, k)
		y += rh
	if _pick >= _rects.size():
		_pick = -1
	var hot := _hot()
	if hot >= 0:
		var q: Rect2 = _rects[hot][0]
		draw_rect(Rect2((q.position - o) / k, q.size / k).grow(1), Color(1, 1, 1, 0.9), false, 2)


func _row(r: Dictionary, y: float, w: float, rh: float, cell: float, gap: float, tall: bool, o: Vector2, k: float) -> void:
	draw_rect(Rect2(6, y + 2, w - 12, rh - 4), Color(1, 0.9, 0.6, 0.07) if r.get("me", false) else Color(1, 1, 1, 0.035))
	var off: bool = r.st != ""
	var pt: Texture2D = load("res://scripts/pick_ui.gd").face(str(r.h), str(r.b))
	var pr := Rect2(12, y + 8, 46, 46)
	if pt != null:
		draw_texture_rect(pt, pr, false, Color(0.5, 0.5, 0.5) if off else Color.WHITE)
	draw_rect(pr, Color(0.55, 0.45, 0.3), false, 1)
	draw_rect(Rect2(pr.position.x, pr.end.y - 14, 24, 14), Color(0, 0, 0, 0.75))
	_tc(Vector2(pr.position.x + 12, pr.end.y - 3), str(r.lv), 11, Color(1, 0.95, 0.8))
	_t(Vector2(66, y + 25), _cut(str(r.n), 162.0, 15), 15, r.c)
	var bn := ""
	for b in DB.builds.get(r.h, []):
		if str(b.id) == r.b:
			bn = " · " + str(b.n)
	_t(Vector2(66, y + 44), _cut(r.st if off else str(DB.heroes[r.h].name) + bn, 162.0, 12), 12, Color(0.85, 0.6, 0.55) if off else Color(0.76, 0.72, 0.64))
	var x := 236.0 if not tall else 14.0
	var iy := y + (rh - cell) / 2.0 if not tall else y + 64.0
	var bag: Array = r.bag
	if bag.is_empty():
		_t(Vector2(x, iy + cell / 2.0 + 5), "정보를 받는 중입니다 (같은 곳에 있어야 보입니다)", 12, DIM)
		return
	var inv: Array = bag[0]
	var myths: PackedStringArray = str(bag[2]).split(",", false)
	var ab := Game.mode == "abyss"
	var sl := Game.EQ_MAX if ab else SLOTS
	if ab:
		var bt := "가방 %d/%d" % [maxi(0, inv.size() - sl), maxi(0, int(bag[5]) - sl)]
		if int(bag[5]) > sl:
			_t(Vector2(x + (sl + 1) * (cell + gap) + 18.0, iy + cell / 2.0 + 5), bt, 13, Color(0.76, 0.72, 0.64))
	for i in sl + 1:
		var bx := x + i * (cell + gap) + (8.0 if i == sl else 0.0)
		var c := Rect2(bx, iy, cell, cell)
		var boots := i == sl
		if not boots and i >= int(bag[5]) and i >= inv.size():   # 아직 안 열린 칸
			draw_rect(c, Color(0, 0, 0, 0.22))
			draw_line(c.position + Vector2(cell * 0.36, cell * 0.5), c.position + Vector2(cell * 0.64, cell * 0.5), Color(1, 1, 1, 0.12), 2)
			continue
		draw_rect(c, Color(0, 0, 0, 0.55))
		var tex: Texture2D = null
		var ec: Color = Color(0.36, 0.32, 0.27)
		if boots:
			if str(bag[1]) != "":
				tex = DB.tex("res://art/icons/boots/%s.png" % bag[1])
				ec = TIER_C[2]
			else:
				_tc(c.get_center() + Vector2(0, 4), "장화", 10, Color(0.42, 0.39, 0.35))
		elif i < inv.size() and DB.items.has(str(inv[i])):
			tex = DB.item_icon(str(inv[i]))
			ec = TIER_C[clampi(int(DB.items[inv[i]].t), 0, 4)]
			if str(inv[i]) in myths:
				ec = TIER_C[4]
		if tex != null:
			draw_texture_rect(tex, c.grow(-2), false, Color(0.6, 0.6, 0.6) if off else Color.WHITE)
			_rects.append([Rect2(o + c.position * k, c.size * k), "" if boots else str(inv[i]), str(bag[1]), not boots and str(inv[i]) in myths])
		draw_rect(c, ec, false, 2 if tex != null else 1)
	if tall:
		_tr(Vector2(w - 16, y + 32), "%d G" % int(bag[3]), 16, GOLD)
	else:
		_tr(Vector2(w - 16, y + rh / 2.0 + 6), "%d G" % int(bag[3]), 15, GOLD)


# ------------------------------------------------------------------ 설명 (hud 의 설명 칸을 같이 써요)
func _at(m: Vector2) -> int:
	for i in _rects.size():
		if (_rects[i][0] as Rect2).grow(2).has_point(m):
			return i
	return -1


func _hot() -> int:
	return _pick if Game.touch else _at(get_local_mouse_position())


## 지금 가리키는 아이템: [자리, 설명]. 없으면 빈 것
func tip() -> Array:
	var i := _hot() if on else -1
	if i < 0 or i >= _rects.size():
		return []
	var e: Array = _rects[i]
	if e[1] == "":
		for bt in DB.boots:
			if str(bt.id) == e[2]:
				return [e[0], "[b]%s[/b]  [color=#9c958a]장화[/color]\n[color=#cfc6b4]%s[/color]" % [bt.n, bt.d]]
		return []
	var it: Dictionary = DB.items[e[1]]
	var t := "[b]%s[/b]%s\n[color=#cfc6b4]%s[/color]" % [it.n, "  [color=#f2c14e]신화[/color]" if e[3] else "", hud.shop._stats_text(it.get("s", {}))]
	if it.has("my"):
		t += "\n[color=#f2c14e]%s[/color]" % it.my
	return [e[0], t]


# ------------------------------------------------------------------ 글씨
func _cut(s: String, w: float, sz: int) -> String:
	if hud.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x <= w:
		return s
	while s.length() > 1 and hud.font.get_string_size(s + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > w:
		s = s.left(-1)
	return s + "…"


func _t(p: Vector2, s: String, sz: int, c: Color) -> void:
	draw_string_outline(hud.font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 3, Color(0, 0, 0, 0.8))
	draw_string(hud.font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)


func _tc(p: Vector2, s: String, sz: int, c: Color) -> void:
	_t(p - Vector2(hud.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x / 2.0, 0), s, sz, c)


func _tr(p: Vector2, s: String, sz: int, c: Color) -> void:
	_t(p - Vector2(hud.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x, 0), s, sz, c)
