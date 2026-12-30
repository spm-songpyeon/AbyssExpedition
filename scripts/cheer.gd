extends CanvasLayer
## 축하 장면: 신화 아이템 완성 · 막보스 처치 · 새 에피소드 열림 (2026-12-26)
## 순서는 셋 다 같아요: 잠깐 멈춤·빛이 모임 → 번쩍하며 공개 → 이름을 읽을 시간 → 사라짐. 능력치나 보상은 바뀌지 않아요
## 부르기: load("res://scripts/cheer.gd").new() 를 add_child 한 다음 myth() · boss() · episode() · news()
## news = 멀티에서 동료가 신화 아이템을 완성했을 때 화면 위에 잠깐 뜨는 띠 (상점이나 증강 창보다 앞에, 아무것도 막지 않아요)

const UI := preload("res://scripts/pick_ui.gd")
const PickEp := preload("res://scripts/pick_ep.gd")
const MYTH := Color(1, 0.5, 0.2)
const GOLD := Color(1, 0.8, 0.36)
const DUCK := -9.0          # 축하하는 동안 배경 음악을 이만큼 작게

var kind := ""
var t := 0.0
var end := 3.0              # 이때부터 사라져요
var hit := 0.5              # 번쩍하며 공개되는 때
var cb := Callable()
var col := GOLD
var skip_ok := true         # 눌러서 넘길 수 있는지 (막보스 처치는 싸움터를 가리지 않으니 넘기기 없음)
var _hit_done := false
var _fade := 0.35
var _top: Control
var _font: Font
var _motes: Array = []      # 모여드는 빛 [각도, 거리, 빠르기, 크기]
var _bits: Array = []       # 튀어 나가는 불티 [자리, 빠르기, 남은 시간, 크기]
var _pic: TextureRect
var _l1: Label
var _l2: Label
var _l3: Label
var _hint: Label
var _slow := false
var _ts0 := 1.0
var _map: TextureRect       # 새 에피소드: 액자 속 배경
var _who: TextureRect       # 새 에피소드: 보스
var _seal: Array = []       # 새 에피소드: 반으로 쪼개지는 봉인
var _halo: TextureRect


func _init() -> void:
	layer = 118
	process_mode = Node.PROCESS_MODE_ALWAYS


func _setup(k: String) -> void:
	kind = k
	_font = load("res://fonts/Pretendard-Bold.otf")
	_top = Control.new()
	_top.set_anchors_preset(Control.PRESET_FULL_RECT)
	_top.mouse_filter = Control.MOUSE_FILTER_STOP if skip_ok else Control.MOUSE_FILTER_IGNORE
	_top.draw.connect(_paint)
	add_child(_top)
	for i in 34:
		_motes.append([randf() * TAU, randf_range(260, 620), randf_range(0.75, 1.0), randf_range(2, 5)])
	var i := AudioServer.get_bus_index(Music.BUS_BGM)
	if i >= 0 and k != "news":
		AudioServer.set_bus_volume_db(i, AudioServer.get_bus_volume_db(i) + DUCK)


## 가장자리가 눈에 띄지 않게 천천히 옅어지는 둥근 빛
func _soft(c: Color) -> TextureRect:
	var r := UI.glow(c)
	var g: Gradient = (r.texture as GradientTexture2D).gradient
	for p: float in [0.2, 0.4, 0.6, 0.8]:
		g.add_point(p, Color(c, c.a * (1.0 - p) * (1.0 - p)))
	return r


func _text(s: String, sz: int, c: Color) -> Label:
	var l := UI.lab(s, sz, c, _font, 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.modulate.a = 0.0
	_top.add_child(l)
	return l


## 신화 아이템 완성: 어두워지고 빛이 모였다가 아이템이 나타나요. sub = 용병이 산 것이면 용병 이름
func myth(id: String, sub := "") -> void:
	col = MYTH
	hit = 0.6
	end = 2.7
	_setup("myth")
	_halo = _soft(Color(1, 0.45, 0.14, 0.75))
	_halo.modulate.a = 0.0
	_top.add_child(_halo)
	_pic = UI.pic(DB.item_icon(id), false)
	_pic.visible = false
	_top.add_child(_pic)
	var fr := Panel.new()   # 액자
	fr.add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0), Color(1, 0.78, 0.4), 4, 4))
	(fr.get_theme_stylebox("panel") as StyleBoxFlat).draw_center = false
	fr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, -4)
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic.add_child(fr)
	_l1 = _text("신화 아이템 완성" if sub == "" else sub + " · 신화 아이템 완성", 20, Color(1, 0.72, 0.42))
	_l2 = _text(str(DB.items[id].n), 46, Color(1, 0.93, 0.8))
	Sfx.play("buff_on")


## 각성 룬이 한꺼번에 열림: 각성 규칙이 생기기 전에 에피소드 3 어려움을 완수한 사람에게 한 번 (title.gd). id = 보여 줄 룬 그림
func awake(id: String, n: int, done: Callable) -> void:
	cb = done
	col = Color(1, 0.62, 0.84)
	hit = 0.6
	end = 12.0
	_setup("awk")
	_halo = _soft(Color(0.95, 0.4, 0.75, 0.7))
	_halo.modulate.a = 0.0
	_top.add_child(_halo)
	_pic = UI.pic(DB.tex("res://art/runes/%s.png" % id), false)
	_pic.visible = false
	_top.add_child(_pic)
	_l1 = _text("에피소드 3 어려움 완수 기록", 20, Color(1, 0.72, 0.88))
	_l2 = _text("각성 룬 %d개가 열렸습니다" % n, 42, Color(1, 0.93, 0.96))
	_l3 = _text("모두 Lv : 1입니다. 룬 창에서 끼울 수 있습니다", 18, Color(0.9, 0.86, 0.88))
	_hint = _text("화면을 누르면 계속합니다" if Game.touch else "클릭 또는 Enter: 계속", 14, Color(0.72, 0.68, 0.7))
	Sfx.play("buff_on")


## 동료의 신화 아이템 소식: 위에서 내려왔다가 올라가요. 여러 명이 잇달아 사면 아래로 쌓여요
var _strip: Panel
var _row := 0
func news(id: String, who: String) -> void:
	col = MYTH
	skip_ok = false
	hit = 0.0
	end = 4.2
	for c in get_parent().get_children():
		if c != self and c.get_script() == get_script() and c.kind == "news" and c._row >= _row:
			_row = c._row + 1
	_setup("news")
	_strip = Panel.new()
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UI.box(Color(0.1, 0.05, 0.03, 0.95), Color(1, 0.62, 0.28), 2, 8)
	sb.shadow_color = Color(1, 0.45, 0.14, 0.4)
	sb.shadow_size = 12
	_strip.add_theme_stylebox_override("panel", sb)
	_top.add_child(_strip)
	_pic = UI.pic(DB.item_icon(id), false)
	_pic.position = Vector2(9, 8)
	_pic.size = Vector2(48, 48)
	_strip.add_child(_pic)
	_l1 = UI.lab("%s님이 신화 아이템을 완성했습니다" % who, UI.fs(14), Color(0.95, 0.86, 0.74), _font)
	_l2 = UI.lab(str(DB.items[id].n), UI.fs(20), Color(1, 0.7, 0.38), _font)
	for l: Label in [_l1, _l2]:
		_strip.add_child(l)
	_l1.position = Vector2(68, 8)
	_l2.position = Vector2(68, 28)
	Sfx.play("bless")


## 막보스 처치: 느려지며 번쩍, 보스 자리에서 빛기둥이 솟고 이름이 떠요. 조작은 막지 않아요
func boss(world: Node, nm: String, sub: String, pos: Vector2, c: Color) -> void:
	col = c
	skip_ok = false
	layer = 11   # 체력 창(10) 바로 위. 정산 창보다 먼저 사라져요
	hit = 0.55
	end = 3.0
	_setup("boss")
	_l1 = _text(nm, 44, Color(1, 0.92, 0.72))
	_l2 = _text(sub, 21, Color(1, 0.8, 0.42))
	_ts0 = Engine.time_scale
	if not Net.online:   # 멀티는 서로 시간이 어긋나면 안 돼서 느려지지 않아요
		_slow = true
		Engine.time_scale = _ts0 * 0.15
	var p := Pillar.new()
	p.col = c
	p.position = pos
	world.fx_layer.add_child(p)
	Net.mute += 1   # 각자 자기 화면에 그려요
	FX.burst(world.fx_layer, pos, c.lightened(0.3), 40, 380)
	FX.burst(world.fx_layer, pos, GOLD, 26, 240)
	FX.ring(world.fx_layer, pos, 150, c.lightened(0.4), 0.5)
	FX.ring(world.fx_layer, pos, 290, GOLD, 0.9)
	Net.mute -= 1
	world.shake(13.0)
	Sfx.play("explosion_big")


## 새 에피소드: 봉인이 깨지고 그 에피소드의 마지막 막과 보스가 드러나요
func episode(e: int, done: Callable) -> void:
	cb = done
	col = GOLD
	hit = 1.05
	end = 9.0
	_setup("ep")
	var a := PickEp.ep_acts(e) - 1
	var evo := PickEp.evolved(e)
	var bk := str(DB.acts[a].boss)
	if evo and DB.evo.has(bk):
		col = Color(str(DB.evo[bk].c))
	_map = UI.pic(DB.tex("res://art/menu/act_%d%s.png" % [a + 1, "b" if evo else ""]), true)
	_map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_map.clip_contents = true
	_top.add_child(_map)
	_halo = _soft(Color(col, 0.6))
	_halo.modulate.a = 0.0
	_top.add_child(_halo)
	_who = UI.pic(DB.tex("res://art/menu/boss_%s.png" % bk), false)
	_who.self_modulate = Color.BLACK
	_top.add_child(_who)
	var st := DB.tex("res://art/menu/seal.png")
	for i in 2:   # 봉인: 왼쪽 반 · 오른쪽 반
		var at := AtlasTexture.new()
		at.atlas = st
		var w := st.get_width() / 2.0
		at.region = Rect2(w * i, 0, w, st.get_height())
		var r := UI.pic(at, false)
		r.self_modulate = Color(0.86, 0.2, 0.15)
		_top.add_child(r)
		_seal.append(r)
	_l1 = _text("새로운 에피소드가 열렸습니다", 20, Color(1, 0.8, 0.42))
	_l2 = _text(str(DB.episodes[e].n), 48, Color(1, 0.93, 0.8))
	_l3 = _text("보스들이 더 강한 모습으로 나타납니다" if evo else "새로운 막: %s" % str(DB.acts[a].n), 18, Color(0.9, 0.86, 0.78))
	_hint = _text("화면을 누르면 계속합니다" if Game.touch else "클릭 또는 Enter: 계속", 14, Color(0.72, 0.68, 0.6))
	Sfx.play("dark_spell")


func _process(d: float) -> void:
	var dt := d / maxf(0.01, Engine.time_scale)   # 느려진 동안에도 장면은 제 속도로
	t += dt
	if _slow:   # 0.45초 느리게 → 1초까지 원래 빠르기로
		Engine.time_scale = _ts0 * lerpf(0.15, 1.0, smoothstep(0.45, 1.0, t))
		if t >= 1.0:
			_slow = false
			Engine.time_scale = _ts0
	if not _hit_done and t >= hit:
		_hit_done = true
		_reveal()
	for b in _bits:
		b[0] += b[1] * dt
		b[1] = b[1] * maxf(0.0, 1.0 - dt * 2.2) + Vector2(0, 160) * dt
		b[2] -= dt
	_bits = _bits.filter(func(b): return b[2] > 0.0)
	if t >= end + _fade:
		_finish()
		return
	_place()
	_top.modulate.a = clampf((end + _fade - t) / _fade, 0.0, 1.0)
	_top.queue_redraw()


func _reveal() -> void:
	if kind == "news":
		return
	if kind == "boss":
		Sfx.play("holy_burst")
		return
	Sfx.play("holy_burst")
	Sfx.play("bless" if kind in ["myth", "awk"] else "explosion_small")
	if _pic:
		_pic.visible = true
	for i in 46:
		_bits.append([Vector2.ZERO, Vector2.from_angle(randf() * TAU) * randf_range(140, 620), randf_range(0.5, 1.2), randf_range(3, 7)])


## 뒤로 살짝 튕기며 커지는 곡선 (0 → 1.1 → 1)
static func _back(x: float) -> float:
	var y := clampf(x, 0.0, 1.0) - 1.0
	return 1.0 + 2.7 * y * y * y + 1.7 * y * y


func _mid() -> Vector2:
	return Vector2(_top.size.x / 2.0, _top.size.y * (0.42 if kind != "boss" else 0.3))


func _put(l: Label, y: float, from: float) -> void:
	l.size = Vector2(_top.size.x, 0)
	l.position = Vector2(0, y + 14.0 * (1.0 - smoothstep(from, from + 0.22, t)))
	l.modulate.a = smoothstep(from, from + 0.18, t)


func _place() -> void:
	if kind == "news":
		var w := minf(_top.size.x - 24.0, maxf(_l1.get_minimum_size().x, _l2.get_minimum_size().x) + 90.0)
		_strip.size = Vector2(w, 64)
		_strip.position = Vector2((_top.size.x - w) / 2.0, lerpf(-80.0, 16.0 + _row * 74.0, _back(t / 0.35)))
		return
	var c := _mid()
	var k := clampf((t - hit) / 0.26, 0.0, 1.0)
	for l: Label in ([_l1, _l2, _l3] if kind == "awk" else [_l1, _l2]):   # 좁은 화면(휴대폰 세로): 이름이 잘리지 않게
		if l.get_minimum_size().x > _top.size.x - 40.0 and l.get_theme_font_size("font_size") > 14:
			l.add_theme_font_size_override("font_size", int(l.get_theme_font_size("font_size") * 0.85))
	match kind:
		"myth", "awk":
			var s := lerpf(2.1, 1.0, _back(k)) * 144.0   # 아이콘 96 → 144
			_pic.size = Vector2(s, s)
			_pic.position = c - _pic.size / 2.0
			_halo.size = Vector2.ONE * (150.0 + 420.0 * _back(k) if t >= hit else 60.0 + 130.0 * t / hit)
			_halo.position = c - _halo.size / 2.0
			_halo.modulate.a = clampf(t / hit, 0.0, 1.0) * (0.85 + 0.15 * sin(t * 5.0))
			_put(_l1, c.y + 112.0, hit + 0.12)
			_put(_l2, c.y + 138.0, hit + 0.2)
			if kind == "awk":
				_put(_l3, c.y + 200.0, hit + 0.35)
				_put(_hint, c.y + 240.0, hit + 0.8)
		"boss":
			_put(_l1, c.y - 34.0, hit)
			_put(_l2, c.y + 26.0, hit + 0.18)
		"ep":
			var w := minf(640.0, _top.size.x - 40.0)
			_map.size = Vector2(w, w * 0.5)
			_map.position = c - _map.size / 2.0 + Vector2(0, -30)
			var lit := smoothstep(hit, hit + 0.35, t)
			_map.modulate = Color(0.13, 0.12, 0.13).lerp(Color.WHITE, lit)
			var bs := _who.texture.get_size() if _who.texture else Vector2.ONE
			var z := minf(_map.size.y * 0.95 / bs.y, w * 0.6 / bs.x)
			_who.size = bs * z * lerpf(1.12, 1.0, _back(k))
			_who.position = Vector2(c.x - _who.size.x / 2.0, _map.position.y + _map.size.y - _who.size.y)
			_who.self_modulate = Color.BLACK.lerp(Color.WHITE, lit)
			_halo.size = Vector2.ONE * w * 0.75
			_halo.position = c - _halo.size / 2.0 + Vector2(0, -30)
			_halo.modulate.a = lit * 0.8
			var sh := Vector2.ZERO
			if t > 0.35 and t < hit:   # 깨지기 전에 점점 세게 흔들려요
				sh = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 7.0 * smoothstep(0.35, hit, t)
			var go := maxf(0.0, t - hit)
			for i in 2:
				var r: TextureRect = _seal[i]
				var dir := -1.0 if i == 0 else 1.0
				r.size = Vector2(78, 156) * lerpf(1.5, 1.0, _back(t / 0.3))
				r.pivot_offset = r.size / 2.0
				r.position = c + Vector2(0, -30) + sh + Vector2(-r.size.x if i == 0 else 0.0, -r.size.y / 2.0) + Vector2(dir * 330.0 * go, -120.0 * go + 620.0 * go * go)
				r.rotation = dir * go * 2.4
				r.modulate.a = clampf(t / 0.15, 0.0, 1.0) * (1.0 - smoothstep(0.45, 0.8, go))
			var y := _map.position.y + _map.size.y
			_put(_l1, y + 18.0, hit + 0.15)
			_put(_l2, y + 44.0, hit + 0.22)
			_put(_l3, y + 108.0, hit + 0.4)
			_put(_hint, y + 146.0, hit + 0.9)


func _paint() -> void:
	if kind == "news":
		return
	var sz := _top.size
	var c := _mid()
	if kind == "boss":
		if t >= hit:   # 이름 뒤 검은 띠: 가운데서 양쪽으로 펼쳐지고 끝은 옅어져요
			var w := sz.x * 0.46 * _back((t - hit) / 0.3)
			var y0 := c.y - 46.0
			var y1 := c.y + 66.0
			for s: float in [-1.0, 1.0]:
				_top.draw_polygon(PackedVector2Array([Vector2(c.x, y0), Vector2(c.x + s * w, y0), Vector2(c.x + s * w, y1), Vector2(c.x, y1)]), PackedColorArray([Color(0, 0, 0, 0.62), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.62)]))
				for y: float in [y0, y1]:
					_top.draw_polygon(PackedVector2Array([Vector2(c.x, y), Vector2(c.x + s * w * 0.8, y), Vector2(c.x + s * w * 0.8, y + 2), Vector2(c.x, y + 2)]), PackedColorArray([Color(col, 0.95), Color(col, 0), Color(col, 0), Color(col, 0.95)]))
		_top.draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 0.96, 0.86, 0.5 * (1.0 - smoothstep(0.0, 0.22, t))))
		return
	_top.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.02, 0.012, 0.02, 0.88 * smoothstep(0.0, 0.25, t)))
	if kind == "ep":
		c.y -= 30.0
	if t < hit:   # 빛이 가운데로 모여요
		var k := t / hit
		for m in _motes:
			var r: float = m[1] * (1.0 - pow(k, 2.0) * m[2])
			var p := c + Vector2.from_angle(m[0] + k * 1.3) * r
			var q := c + Vector2.from_angle(m[0] + k * 1.3 - 0.05) * (r + 26.0 * k)
			_top.draw_line(q, p, Color(col.lightened(0.35), 0.75 * smoothstep(0.0, 0.3, k)), m[3])
	else:
		var g := t - hit
		var on := smoothstep(0.0, 0.2, g)
		for i in 12:   # 천천히 도는 빛살
			var a := TAU * i / 12.0 + t * 0.22
			var hw := 0.085 if i % 2 == 0 else 0.045
			var ln := (430.0 if i % 2 == 0 else 320.0) * on
			var ca := Color(col, 0.26 * on)
			_top.draw_polygon(PackedVector2Array([c, c + Vector2.from_angle(a - hw) * ln, c + Vector2.from_angle(a + hw) * ln]), PackedColorArray([ca, Color(col, 0), Color(col, 0)]))
		if g < 0.5:   # 퍼지는 고리
			_top.draw_arc(c, 70.0 + 620.0 * (1.0 - pow(1.0 - g / 0.5, 3.0)), 0, TAU, 64, Color(col.lightened(0.5), 0.8 * (1.0 - g / 0.5)), 6.0 * (1.0 - g / 0.5) + 1.0)
		for b in _bits:
			var h: float = b[3]
			_top.draw_rect(Rect2(c + b[0] - Vector2(h, h) / 2.0, Vector2(h, h)), Color(col.lightened(0.45), clampf(b[2] * 2.0, 0.0, 1.0)))
		if g < 0.2:
			_top.draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 0.95, 0.85, 0.6 * (1.0 - g / 0.2)))


## 클릭·G·Space·Enter·Esc: 공개되기 전이면 바로 공개, 공개된 뒤면 닫기
func _input(ev: InputEvent) -> void:
	if not skip_ok:
		return
	var go := false
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		go = true
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		go = ev.keycode in [KEY_G, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]
	if ev is InputEventMouseButton or ev is InputEventKey:
		get_viewport().set_input_as_handled()   # 뒤에 있는 창이 같이 눌리지 않게
	if go:
		skip()


func skip() -> void:
	if t < 0.35:   # 두 번 눌러 산 손이 그대로 넘기지 않게
		return
	if t < hit:
		t = hit
	elif t > hit + 0.4:
		end = minf(end, t)


func _finish() -> void:
	var f := cb
	cb = Callable()
	queue_free()
	if f.is_valid():
		f.call()


func _exit_tree() -> void:
	if _slow:
		Engine.time_scale = _ts0
	Music._apply("bgm")   # 배경 음악 크기 되돌리기


## 보스가 쓰러진 자리에서 솟는 빛기둥 (싸움터 위에 그려요)
class Pillar extends Node2D:
	var t := 0.0
	var col := Color.WHITE

	func _init() -> void:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material = m

	func _process(d: float) -> void:
		t += d / maxf(0.01, Engine.time_scale)
		if t > 2.3:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var on := smoothstep(0.1, 0.3, t) * (1.0 - smoothstep(1.4, 2.3, t))
		var h := 560.0 * smoothstep(0.1, 0.45, t)
		var w := lerpf(120.0, 54.0, smoothstep(0.2, 1.8, t))
		for q in [[w, 0.3, col], [w * 0.55, 0.45, col.lightened(0.4)], [w * 0.2, 0.7, Color(1, 0.97, 0.88)]]:
			var c1 := Color(q[2], q[1] * on)
			var c0 := Color(q[2], 0.0)
			var hw: float = q[0] / 2.0
			for s: float in [-1.0, 1.0]:   # 가운데가 밝고 가장자리는 옅게
				draw_polygon(PackedVector2Array([Vector2(0, -h), Vector2(s * hw, -h), Vector2(s * hw, 0), Vector2(0, 0)]), PackedColorArray([c0, c0, c0, c1]))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, w * 0.9, Color(col, 0.35 * on))
		draw_circle(Vector2.ZERO, w * 0.5, Color(1, 0.95, 0.8, 0.45 * on))
