extends Node2D
## 바닥에 놓인 아이템 (어비스 원정): 시체에서 나온 것이나 누가 버린 것. G 로 줍고, 멀티에서는 먼저 줍는 한 사람만 가져요
## world.gd 의 loots 에 {kind "loot", pos, used, node, lid} 로 들어가요. lid 는 모든 컴퓨터에서 같은 이름표예요
## 멀티 판정은 한 컴퓨터(보통 방장)가 해요: world.gd loot_judge · loot_grant · loot_end

const CastT = preload("res://scripts/cast_time.gd")
const GLOW := [Color.WHITE, Color(0.86, 0.78, 0.66), Color(0.45, 0.75, 1), Color(1, 0.72, 0.25), Color(1, 0.45, 0.2)]   # 등급별 빛
const HOP := 0.42            # 떨어지며 튀는 시간

var world: Node2D
var id := ""
var it: Dictionary
var _from := Vector2.ZERO    # 튀어나온 자리 (내 자리 기준)
var _t := 0.0
var _ask := -9999            # 멀티: 줍겠다고 물어본 시각
var _card: Node = null
var _w := 0.0


static func make(w: Node2D, iid: String, at: Vector2, from: Vector2, lid: String) -> Dictionary:
	var n: Node2D = load("res://scripts/loot.gd").new()
	n.world = w
	n.id = iid
	n.position = at
	n._from = from - at
	n.it = {"pos": at, "kind": "loot", "used": false, "node": n, "lid": lid}
	w.ent_layer.add_child(n)
	return n.it


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _exit_tree() -> void:
	if _card != null and is_instance_valid(_card):
		_card.queue_free()


func _process(dt: float) -> void:
	_t += dt
	_w -= dt
	if _w <= 0.0 or _t < HOP + 0.1:
		_w = 0.05
		queue_redraw()
		var near: bool = _t > HOP and world.player != null and not world.player.dead and world.hud.free_screen() and is_same(world.near_interact(), it)
		if near and _card == null:   # 다가가면 무엇인지 카드로 보여 줘요
			_card = Card.new()
			_card.id = id
			_card.stay = true
			_card.shop = world.hud.shop
			world.add_child(_card)
		elif not near and _card != null:
			_card.queue_free()
			_card = null


func _draw() -> void:
	var c: Color = GLOW[int(DB.items[id].t)]
	var tt := Time.get_ticks_msec() / 1000.0
	var k := clampf(_t / HOP, 0.0, 1.0)
	var o := _from * (1.0 - k) + Vector2(0, -52.0 * sin(k * PI))
	var y := (-20.0 + sin(tt * 2.6 + position.x) * 2.5) * k
	draw_set_transform(Vector2(o.x, 0), 0, Vector2(1, 0.34))
	draw_circle(Vector2.ZERO, 19, Color(0, 0, 0, 0.35))
	if k >= 1.0:
		draw_circle(Vector2.ZERO, 25 + 3 * sin(tt * 3.0), Color(c, 0.2))
	draw_set_transform(Vector2.ZERO)
	if k >= 1.0:   # 멀리서도 보이는 빛기둥
		var h := 70.0 + 26.0 * int(DB.items[id].t)
		draw_polygon(PackedVector2Array([Vector2(-9, 0), Vector2(9, 0), Vector2(6, -h), Vector2(-6, -h)]), PackedColorArray([Color(c, 0.34), Color(c, 0.34), Color(c, 0), Color(c, 0)]))
	var r := Rect2(o + Vector2(-15, y - 15), Vector2(30, 30))
	draw_rect(r.grow(3), Color(0.07, 0.055, 0.06, 0.94))
	draw_texture_rect(DB.item_icon(id), r, false)
	draw_rect(r.grow(3), c, false, 2.0)
	if k >= 1.0:
		var f: Font = world._font
		var s := str(DB.items[id].n)
		var p := Vector2(-f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x / 2.0, 20)
		draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.75))
		draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, c.lightened(0.25))


func hint() -> String:
	var why := Game.can_take(id)
	return "%s 줍기" % DB.items[id].n if why == "" else why


func use() -> void:
	var why := Game.can_take(id)
	if why != "":
		world.log_msg(why + (". 가방(I)에서 버리거나 마을 대장간에서 팔면 자리가 납니다." if Game.inv.size() >= Game.inv_cap() else "."), Color(1, 0.7, 0.54))
		return
	if not Net.online:
		world.loot_end(str(it.lid), Net.me, id)
		return
	if Time.get_ticks_msec() - _ask < 1200:   # 물어보고 기다리는 중
		return
	_ask = Time.get_ticks_msec()
	var j: int = world.loot_judge()
	if j == Net.me:
		world.loot_grant(str(it.lid), Net.me, id)
	else:
		Net.wev("lask", [it.lid, id], j)


## 등급 색 빛기둥이 솟아요. 등급이 높을수록 크고 오래가요
class Beam extends Node2D:
	var c := Color.WHITE
	var t := 1
	var a := 0.0

	func _ready() -> void:
		z_index = 30
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m

	func _process(dt: float) -> void:
		a += dt / (0.7 + 0.45 * t)
		if a >= 1.0:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var h := (120.0 + 110.0 * t) * minf(1.0, a * 7.0)
		var w := (9.0 + 7.0 * t) * (1.0 - a * 0.75)
		var f := 1.0 - a * a
		for q in [[2.4, 0.10], [1.4, 0.2], [0.6, 0.5], [0.22, 0.9]]:
			var x: float = w * q[0]
			var e: float = q[1] * f
			draw_polygon(PackedVector2Array([Vector2(-x, 0), Vector2(x, 0), Vector2(x * 0.8, -h), Vector2(-x * 0.8, -h)]), PackedColorArray([Color(c, e), Color(c, e), Color(c, 0), Color(c, 0)]))
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.34))
		draw_circle(Vector2.ZERO, w * 2.6, Color(c, 0.28 * f))


## 이 아이템이 재료인 아이템 (내 무기에 맞는 것부터 셋까지)
static func makes(iid: String) -> String:
	var mine := "ap" if CastT.is_ap(Game.hero, Game.build) else "atk"
	var a: Array = []
	var b: Array = []
	for k in DB.items:
		if (DB.items[k].get("r", {}) as Dictionary).has(iid):
			(a if str(DB.items[k].cat) == mine else b).append(str(DB.items[k].n))
	var all := a + b
	return " · ".join(all.slice(0, 3)) + (" 등" if all.size() > 3 else "")


## 위쪽 가운데 작은 카드: 아이템 이름·능력치·재료로 쓰는 곳. note = 맨 아래 한 줄, stay = 부른 쪽이 지울 때까지
class Card extends CanvasLayer:
	var id := ""
	var note := ""
	var stay := false
	var shop: Node
	var _p: PanelContainer

	func _process(_dt: float) -> void:   # 상점·가방 같은 창이 열려 있으면 가리지 않게 숨어요
		visible = shop.world.hud.free_screen()

	func _ready() -> void:
		layer = 11
		process_mode = Node.PROCESS_MODE_ALWAYS
		add_to_group("loot_card")
		for q in get_tree().get_nodes_in_group("loot_card"):   # 카드는 하나만
			if q != self and not q.stay:
				q.queue_free()
		var q: Dictionary = DB.items[id]
		var t := int(q.t)
		_p = PanelContainer.new()
		_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.055, 0.06, 0.94)
		sb.border_color = GLOW[t]
		sb.set_border_width_all(2)
		sb.set_content_margin_all(12)
		sb.set_corner_radius_all(3)
		_p.add_theme_stylebox_override("panel", sb)
		add_child(_p)
		var h := HBoxContainer.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_theme_constant_override("separation", 12)
		_p.add_child(h)
		var ic := TextureRect.new()
		ic.texture = DB.item_icon(id)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.custom_minimum_size = Vector2(52, 52)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_theme_constant_override("separation", 3)
		h.add_child(v)
		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_theme_constant_override("separation", 8)
		v.add_child(top)
		top.add_child(_l(str(q.n), 19, shop.TIER_C[t], true))
		top.add_child(_l("%s 아이템" % shop.TIER_N[t], 13, Color(0.68, 0.64, 0.58)))
		v.add_child(_l(shop._stats_text(q.get("s", {})), 14, Color(0.9, 0.87, 0.8)))
		var up: String = load("res://scripts/loot.gd").makes(id)
		if up != "":
			v.add_child(_l("재료로 쓰는 곳: " + up, 13, Color(0.62, 0.8, 0.95)))
		if note != "":
			v.add_child(_l(note, 13, Color(0.65, 0.92, 0.6)))
		_p.modulate.a = 0.0
		_p.reset_size()
		_put.call_deferred()
		var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
		tw.tween_property(_p, "modulate:a", 1.0, 0.15)
		if not stay:
			tw.tween_interval(3.6)
			tw.tween_property(_p, "modulate:a", 0.0, 0.4)
			tw.tween_callback(queue_free)

	func _put() -> void:
		var s := get_viewport().get_visible_rect().size
		_p.position = Vector2((s.x - _p.size.x) / 2.0, 76.0 if s.x > s.y else 250.0)

	func _l(s: String, z: int, c: Color, bold := false) -> Label:
		var l := Label.new()
		l.text = s
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_override("font", load("res://fonts/Pretendard-%s.otf" % ("Bold" if bold else "Regular")))
		l.add_theme_font_size_override("font_size", z)
		l.add_theme_color_override("font_color", c)
		return l
