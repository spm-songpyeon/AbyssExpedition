extends Node
## 카드 고르기 연출 (클로드 판). 지켜야 할 약속은 scripts/pick_fx.gd 맨 위에 있어요.
##   고르기 전: 카드가 한 장씩 아래에서 튀어 올라오며 번쩍
##   고를 때: 마우스를 올린 카드가 떠오르고 색 빛이 번져요
##   고른 뒤: 고른 카드가 번쩍 + 빛 고리, 나머지는 떨어지며 사라지고, 고른 카드는 영웅 쪽으로 날아가요
##            → 게임 화면에서 영웅 발밑 빛 고리 + 빛 기둥 + 이름 글자

const IN_T := 0.26      # 카드 한 장이 올라오는 시간
const IN_GAP := 0.07    # 카드 사이 간격
const OUT_FLASH := 0.12
const OUT_FLY := 0.24

var _tw: Array[Tween] = []
var _done: Callable
var _cards: Array = []


func _keep(t: Tween) -> Tween:
	_tw.append(t)
	return t


func _rest(c: Control) -> void:
	c.position = Vector2.ZERO
	c.scale = Vector2.ONE
	c.rotation = 0.0
	c.modulate = Color.WHITE


func _glow(card: Control, tint: Color) -> Panel:
	var h := card.get_parent()
	var g: Panel = h.get_node_or_null("Glow")
	if g == null:
		g = Panel.new()
		g.name = "Glow"
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(tint, 0.0)
		sb.shadow_color = Color(tint, 0.75)
		sb.shadow_size = 22
		sb.set_corner_radius_all(10)
		g.add_theme_stylebox_override("panel", sb)
		g.size = card.size
		g.modulate.a = 0.0
		h.add_child(g)
		h.move_child(g, 0)
	return g


# ------------------------------------------------------------------ 1. 고르기 전
func intro(cards: Array, tint: Color) -> void:
	_cards = cards
	for i in cards.size():
		var c: Control = cards[i]
		c.pivot_offset = c.size / 2.0
		c.position = Vector2(0, 70)
		c.scale = Vector2(0.86, 0.86)
		c.rotation = deg_to_rad(-4.0 + 8.0 * (i % 2))
		c.modulate = Color(1, 1, 1, 0)
		var d := IN_GAP * i
		var t := _keep(c.create_tween().set_parallel())
		t.tween_property(c, "position", Vector2.ZERO, IN_T).set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(c, "scale", Vector2.ONE, IN_T).set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(c, "rotation", 0.0, IN_T).set_delay(d).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(c, "modulate", Color(1.9, 1.9, 1.9, 1), IN_T * 0.6).set_delay(d)
		t.chain().tween_property(c, "modulate", Color.WHITE, 0.16)
		# 착지할 때 테두리 빛이 한 번 번졌다 사라져요
		var g := _glow(c, tint)
		var tg := _keep(g.create_tween())
		tg.tween_interval(d + IN_T * 0.6)
		tg.tween_property(g, "modulate:a", 1.0, 0.08)
		tg.tween_property(g, "modulate:a", 0.0, 0.25)


# ------------------------------------------------------------------ 2. 고를 때
func hover(card: Control, on: bool, tint: Color) -> void:
	if _done.is_valid():   # 이미 골랐어요
		return
	card.pivot_offset = card.size / 2.0
	var g := _glow(card, tint)
	var t := _keep(card.create_tween().set_parallel())
	var up := -10.0 if on and not Game.touch else 0.0   # 휴대폰은 떠오르지 않아요 (누르는 순간 카드가 올라가면 아래쪽이 안 눌려요)
	t.tween_property(card, "position:y", up, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(card, "scale", Vector2(1.05, 1.05) if on else Vector2.ONE, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(g, "modulate:a", 0.9 if on else 0.0, 0.12)
	t.tween_property(g, "position:y", up, 0.12)


# ------------------------------------------------------------------ 3. 고른 뒤 (창 안)
func outro(chosen: Control, others: Array, tint: Color, target: Vector2, done: Callable) -> void:
	_kill()
	_done = done
	for c: Control in _cards:
		if is_instance_valid(c) and c != chosen and not others.has(c):
			_rest(c)
	chosen.pivot_offset = chosen.size / 2.0
	_ring(chosen, tint)
	var g := _glow(chosen, tint)
	g.modulate.a = 1.0
	var t := _keep(chosen.create_tween())
	t.tween_property(chosen, "scale", Vector2(1.14, 1.14), OUT_FLASH * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(chosen, "modulate", Color(2.4, 2.4, 2.4, 1), OUT_FLASH * 0.5)
	t.tween_property(chosen, "scale", Vector2(1.0, 1.0), OUT_FLASH * 0.5)
	t.parallel().tween_property(chosen, "modulate", Color(1.6, 1.6, 1.6, 1), OUT_FLASH * 0.5)
	# 영웅 쪽으로 작아지며 날아가요
	var to := target - chosen.size / 2.0 * (chosen.get_parent() as CanvasItem).get_global_transform().get_scale()   # 휴대폰은 창이 커져 있어요
	t.tween_property(g, "modulate:a", 0.0, 0.05)
	t.tween_property(chosen, "global_position", to, OUT_FLY).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(chosen, "scale", Vector2(0.12, 0.12), OUT_FLY).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(chosen, "modulate", Color(tint.r * 2, tint.g * 2, tint.b * 2, 0.0), OUT_FLY).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(_finish)
	for i in others.size():
		var o: Control = others[i]
		o.pivot_offset = o.size / 2.0
		var to2 := _keep(o.create_tween().set_parallel())
		to2.tween_property(o, "position:y", 40.0, 0.22).set_delay(0.03 * i).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		to2.tween_property(o, "rotation", deg_to_rad(-6.0 if i % 2 == 0 else 6.0), 0.22).set_delay(0.03 * i)
		to2.tween_property(o, "modulate:a", 0.0, 0.2).set_delay(0.03 * i)


func _finish() -> void:
	if _done.is_valid():
		var d := _done
		_done = Callable()
		d.call()


## 누른 카드에서 퍼지는 빛 고리 (창 위에 잠깐)
func _ring(card: Control, tint: Color) -> void:
	var r := RingUI.new()
	r.col = tint
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.top_level = true
	r.global_position = card.get_global_transform() * (card.size / 2.0)
	var gk := (card.get_parent() as CanvasItem).get_global_transform().get_scale().x
	r.r0 = card.size.x * 0.35 * gk
	r.r1 = card.size.x * 0.9 * gk
	card.get_parent().add_child(r)


class RingUI extends Control:
	var col := Color.WHITE
	var r0 := 60.0
	var r1 := 200.0
	var t := 0.0
	const LIFE := 0.35
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
	func _process(dt: float) -> void:
		t += dt
		if t >= LIFE:
			queue_free()
		queue_redraw()
	func _draw() -> void:
		var k := t / LIFE
		var e := 1.0 - pow(1.0 - k, 3)
		draw_arc(Vector2.ZERO, lerpf(r0, r1, e), 0, TAU, 64, Color(col, 0.9 * (1.0 - k)), lerpf(10, 2, k), true)
		draw_arc(Vector2.ZERO, lerpf(r0, r1, e) * 0.8, 0, TAU, 64, Color(1, 1, 1, 0.6 * (1.0 - k)), lerpf(4, 1, k), true)


# ------------------------------------------------------------------ 3. 고른 뒤 (게임 화면, 영웅에게)
func after(player: Node2D, tint: Color, title: String) -> void:
	if player == null or not is_instance_valid(player):
		return
	var a := Aura.new()
	a.col = tint
	a.z_index = 40
	player.add_child(a)
	FX.text_at(player.get_parent(), player.position + Vector2(0, -96), title, tint.lightened(0.35), 18)


class Aura extends Node2D:
	var col := Color.WHITE
	var t := 0.0
	const LIFE := 0.6
	func _process(dt: float) -> void:
		t += dt
		if t >= LIFE:
			queue_free()
		queue_redraw()
	func _draw() -> void:
		var k := t / LIFE
		var e := 1.0 - pow(1.0 - k, 3)
		var fade := 1.0 - k
		# 발밑 빛 고리 (납작한 원)
		draw_set_transform(Vector2(0, 0), 0, Vector2(1, 0.42))
		draw_arc(Vector2.ZERO, lerpf(14, 70, e), 0, TAU, 48, Color(col, 0.85 * fade), 5.0 * fade + 1, true)
		draw_circle(Vector2.ZERO, lerpf(10, 46, e), Color(col, 0.18 * fade))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		# 위로 솟는 빛 기둥 (처음엔 굵고 밝다가 가늘어져요)
		var w := lerpf(26, 6, e)
		var h := lerpf(40, 130, e)
		draw_rect(Rect2(-w / 2, -h, w, h), Color(col, 0.35 * fade))
		draw_rect(Rect2(-w / 5, -h, w / 2.5, h), Color(1, 1, 1, 0.45 * fade))


# ------------------------------------------------------------------ 건너뛰기
func skip() -> void:
	_kill()
	for c in _cards:
		if is_instance_valid(c):
			_rest(c)
			var g: Node = c.get_parent().get_node_or_null("Glow")
			if g:
				g.modulate.a = 0.0
	_finish()


func _kill() -> void:
	for t in _tw:
		if t and t.is_valid():
			t.kill()
	_tw.clear()
