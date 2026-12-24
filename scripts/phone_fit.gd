extends Node
## 휴대폰 화면 맞춤 (Game.touch 일 때만 일해요. PC판은 아무것도 안 바뀌어요). game.gd 가 붙여요
## 1) 창 키우기: win(칸, 창) 으로 맡긴 창을 화면에 꽉 차게 키워요 (넘치면 줄여요)
## 2) 세로 화면: 휴대폰을 세로로 들면 화면 기준을 720×1280 으로 바꾸고 tall = true.
##    옆으로 늘어놓던 것은 flip·cols·msize·on 으로 맡겨 두면 세로로 쌓여요. 돌릴 때마다 다시 맞춰요
## (class_name 을 쓰면 PC판 뼈대가 바뀌어서 preload 로 불러요: const Fit := preload("res://scripts/phone_fit.gd"))

const WIDE := Vector2i(1280, 720)
const TALL := Vector2i(720, 1280)
const FILL := 0.97          # 창이 화면을 채우는 정도
const G_TURN := "phone_turn"
const G_WIN := "phone_win"

static var tall := false    # 지금 세로로 들고 있는지


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100   # 다른 것들이 다 바뀐 뒤에 맞춰요
	_turn()


func _process(_dt: float) -> void:
	if not Game.touch:
		return
	_turn()
	for n in get_tree().get_nodes_in_group(G_WIN):
		fit(n)


## 세로 ↔ 가로. 정사각형에 가까울 때 왔다 갔다 하지 않게 조금 넉넉히 봐요
func _turn() -> void:
	if not Game.touch:
		return
	var w := get_tree().root.size
	var t := tall
	if w.y > w.x * 1.1:
		t = true
	elif w.x > w.y * 1.02:
		t = false
	if t == tall:
		return
	tall = t
	get_tree().root.content_scale_size = TALL if tall else WIDE
	for n in get_tree().get_nodes_in_group(G_TURN):
		for f in n.get_meta("turn", []):
			f.call(tall)


## 돌릴 때마다 f(세로인지) 를 불러요. 지금 한 번 바로 불러요
static func on(n: Node, f: Callable) -> void:
	var l: Array = n.get_meta("turn", [])
	l.append(f)
	n.set_meta("turn", l)
	n.add_to_group(G_TURN)
	f.call(tall)


## 가로 화면에서는 옆으로, 세로 화면에서는 아래로 쌓는 줄
static func flip(sep := 16) -> BoxContainer:
	var b := BoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	on(b, func(t: bool): b.vertical = t)
	return b


## 한 줄: 휴대폰에서는 넘치면 다음 줄로 (PC 는 그냥 한 줄)
static func row(sep := 8) -> Container:
	if not Game.touch:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", sep)
		return h
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", sep)
	f.add_theme_constant_override("v_separation", sep)
	return f


static func cols(g: GridContainer, wide: int, t_cols: int) -> void:
	on(g, func(t: bool): g.columns = t_cols if t else wide)


static func msize(c: Control, wide: Vector2, t_size: Vector2) -> void:
	on(c, func(t: bool): c.custom_minimum_size = t_size if t else wide)


## 화면 가운데에 붙는 창(PRESET_CENTER)의 크기
static func center(p: Control, wide: Vector2, t_size: Vector2) -> void:
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	on(p, func(t: bool):
		var s := t_size if t else wide
		p.custom_minimum_size = s
		p.offset_left = -s.x / 2
		p.offset_right = s.x / 2
		p.offset_top = -s.y / 2
		p.offset_bottom = s.y / 2)


## 세로에서만 줄을 바꿔 쓰는 긴 글 (가로에서는 한 줄이라 창 너비가 그대로예요)
static func wrap_tall(l: Label, w := 0.0) -> void:
	on(l, func(t: bool):
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if t else TextServer.AUTOWRAP_OFF
		l.custom_minimum_size.x = w if t else 0.0)


## 창을 화면에 맞게: node = 창이 가운데에 들어 있는 칸(화면 전체), panel = 창. maxk = 가장 크게 몇 배
static func win(node: Control, panel: Control, maxk := 1.7) -> void:
	node.set_meta("fit_p", panel)
	node.set_meta("fit_k", maxk)
	node.add_to_group(G_WIN)
	node.ready.connect(func(): fit.call_deferred(node), CONNECT_ONE_SHOT)


static func fit(node: Control) -> void:
	if not Game.touch or not is_instance_valid(node) or not node.is_visible_in_tree():
		return
	var p = node.get_meta("fit_p")
	if p == null or not is_instance_valid(p) or p.size.x < 10.0 or p.size.y < 10.0:
		return
	if node.grow_horizontal != Control.GROW_DIRECTION_BOTH:   # 창이 화면보다 커도 가운데에 있게
		node.grow_horizontal = Control.GROW_DIRECTION_BOTH
		node.grow_vertical = Control.GROW_DIRECTION_BOTH
	var a := node.get_parent_area_size()
	a = Vector2(a.x * (node.anchor_right - node.anchor_left) + node.offset_right - node.offset_left,
		a.y * (node.anchor_bottom - node.anchor_top) + node.offset_bottom - node.offset_top)
	var k := clampf(minf(a.x * FILL / p.size.x, a.y * FILL / p.size.y), 0.3, float(node.get_meta("fit_k")))
	node.pivot_offset = node.size / 2.0
	node.scale = Vector2(k, k)
