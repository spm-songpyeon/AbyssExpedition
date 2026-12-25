class_name EZone
extends Node2D
const Height = preload("res://scripts/height.gd")   # class_name 을 쓰면 PC판 뼈대가 바뀌어서 이렇게 불러요
## 몬스터(보스) 경고 장판 (웹판 zone owner:'e'): 바닥에 범위가 먼저 보이고, delay 초 뒤 터져요.
## kind: circle(원) · ring(고리, r0~r) · line(띠, 방향 a·길이 len·폭 w) · cone(부채꼴, 반각 h)
## dur > 0 이면 터진 뒤에도 남아서 tick 초마다 dmg × tick_mul 피해.

var world: Node
var src: Node = null          # 쏜 보스 (피해 출처)
var kind := "circle"
var r := 100.0
var r0 := 0.0
var a := 0.0
var len := 400.0
var w := 80.0
var h := 0.5
var delay := 1.0
var dmg := 0.0
var dur := 0.0
var tick := 0.5
var tick_mul := 0.2
var col := Color(1, 0.3, 0.2)
var slow := false             # 맞으면 둔화 (모래폭풍 띠)
var stun_t := 0.0             # 맞으면 기절 (얼음 덫)
var on_fire: Callable         # 터질 때 (이 장판을 넘겨요)
var pat := true               # 5막 추위: 패턴·특수 공격 (몬스터 평타로 까는 장판은 false)
var visual := false           # 멀티: 방장이 보낸 장판 (내 캐릭터만 내 화면에서 맞았는지 봐요)

var _t := 0.0
var _boss := false             # 보스가 깐 장판: 그 보스가 쓰러지면 피해 없이 바로 사라져요
var _over := false
var _fired := false
var _next := 0.0


func _ready() -> void:
	z_index = -4
	_boss = is_instance_valid(src) and src is Enemy and src.boss != ""
	if pat and is_instance_valid(src) and src is Enemy and src.boss != "":   # 보스가 큰 기술을 준비하는 소리
		Sfx.play("boss_%s_warn" % src.key, src.position)
	if not visual and Net.online and Net.is_host:   # 다른 사람 화면에도 경고가 보이게
		var sn: int = src.nid if src is Enemy else -1
		Net.wev("ez", [kind, position, r, r0, a, len, w, h, delay, dur, col.to_html(), Net.now_s(), dmg, slow, stun_t, tick, tick_mul, sn])


## 방장이 보낸 경고 장판 그림 만들기
static func from_net(wd: Node, d: Array) -> void:
	var z := EZone.new()
	z.world = wd
	z.visual = true
	z.kind = str(d[0])
	z.position = d[1]
	z.r = d[2]
	z.r0 = d[3]
	z.a = d[4]
	z.len = d[5]
	z.w = d[6]
	z.h = d[7]
	z.delay = d[8]
	z.dur = d[9]
	z.col = Color.html(str(d[10]))
	if d.size() > 17:
		# 방장 시계로 만든 시각 → 늦게 받은 만큼 앞당겨서 방장 화면과 같은 때 터지게 (경고는 최소 40%는 보여요)
		var hn := Net.their_now(Net.host_pid)
		if hn >= 0:
			z._t = clampf(hn - float(d[11]), 0.0, z.delay * 0.6)
		z.dmg = float(d[12])
		z.slow = bool(d[13])
		z.stun_t = float(d[14])
		z.tick = float(d[15])
		z.tick_mul = float(d[16])
		z.src = wd.eid.get(int(d[17]))
	wd.fx_layer.add_child(z)


func _targets() -> Array:
	var ts: Array = [world.player]
	var ms = world.get("mercs")
	if ms != null:
		ts.append_array(ms)
	if visual:   # 방장이 보낸 장판: 내 캐릭터만 (내 화면에서 피했으면 안 맞아요)
		return [world.player].filter(func(o): return o != null and is_instance_valid(o) and not o.dead)
	# 다른 사람 그림자는 넣지 않아요: 그 사람 화면의 장판이 그 사람을 판정해요
	if world.has_method("pet_targets"):   # 소환수 (해골 궁수·지옥불 정령)
		ts.append_array(world.pet_targets())
	return ts.filter(func(o): return o != null and is_instance_valid(o) and not o.dead and o.visible)


## 범위 안인지 (몸 반지름 14 만큼 넉넉하게)
func inside(p: Vector2) -> bool:
	var d := p - position
	match kind:
		"circle":
			return d.length() < r + 14.0
		"ring":
			var l := d.length()
			return l > r0 - 14.0 and l < r + 14.0
		"line":
			var u := d.dot(Vector2.from_angle(a))
			var v := d.dot(Vector2.from_angle(a + PI / 2))
			return u > -14.0 and u < len + 14.0 and absf(v) < w / 2.0 + 7.0
		"cone":
			return d.length() < len + 14.0 and absf(angle_difference(a, d.angle())) < h
	return false


func _hit(mult: float) -> void:
	for o in _targets():
		if not inside(o.position) or not Height.area_hits(world.dungeon, position, o.position):
			continue
		if dmg > 0:
			Player.pat_hit = pat
			o.take_hit(dmg * mult, false, src if is_instance_valid(src) else null)
			Player.pat_hit = false
		if slow:
			world.status_on(o, "slow", 0.8)
		if stun_t > 0:
			world.status_on(o, "stun", stun_t)
			FX.text_at(world.fx_layer, o.position + Vector2(0, -40), "얼음 덫", Color(0.75, 0.91, 1), 13)


func _physics_process(dt: float) -> void:
	_t += dt
	if _boss and not _over and (not is_instance_valid(src) or src.dead):   # 이긴 뒤에 남은 용암·예고에 다치지 않게
		_over = true
		create_tween().tween_property(self, "modulate:a", 0.0, 0.4).finished.connect(queue_free)
	if _over:
		queue_redraw()
		return
	if not _fired and _t >= delay:
		_fired = true
		if pat and is_instance_valid(src) and src is Enemy and src.boss != "":   # 보스 기술이 터지는 소리
			Sfx.play("explosion_big" if kind != "circle" or r >= 150.0 else "explosion_small", position, -4.0)
		_hit(1.0)
		if on_fire.is_valid() and not visual:
			on_fire.call(self)
		_next = tick
	elif _fired and dur > 0 and _t < delay + dur:
		_next -= dt
		if _next <= 0:
			_next += tick
			_hit(tick_mul)
	if _t >= delay + maxf(dur, 0.0) + 0.25:
		queue_free()
	queue_redraw()


func _shape(pts_r: float, rr0: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	match kind:
		"line":
			var f := Vector2.from_angle(a)
			var s := Vector2.from_angle(a + PI / 2) * w / 2.0
			pts = PackedVector2Array([s, f * len + s, f * len - s, -s])
		"cone":
			pts.append(Vector2.ZERO)
			for i in 17:
				pts.append(Vector2.from_angle(a - h + 2.0 * h * i / 16.0) * pts_r)
		_:
			for i in 40:
				pts.append(Vector2.from_angle(TAU * i / 40.0) * pts_r)
	return pts


func _draw() -> void:
	var k := clampf(_t / maxf(delay, 0.01), 0.0, 1.0)
	if _fired:
		var fade := 1.0
		if dur <= 0:
			fade = clampf(1.0 - (_t - delay) / 0.25, 0.0, 1.0)
		else:
			fade = clampf((delay + dur + 0.25 - _t) / 0.4, 0.0, 1.0)
		_fill(1.0, Color(col, (0.55 if dur <= 0 else 0.3) * fade))
		return
	# 경고: 테두리 + 안쪽이 차오름
	_fill(1.0, Color(col, 0.12))
	_outline(Color(col, 0.75))
	_fill(k, Color(col, 0.22))


func _fill(k: float, c: Color) -> void:
	match kind:
		"line":
			var f := Vector2.from_angle(a)
			var s := Vector2.from_angle(a + PI / 2) * w / 2.0
			if len * k > 2.0:
				draw_colored_polygon(PackedVector2Array([s, f * len * k + s, f * len * k - s, -s]), c)
		"cone":
			if len * k > 2.0:
				draw_colored_polygon(_shape(len * k, 0.0), c)
		"ring":
			var rr := r0 + (r - r0) * k
			draw_arc(Vector2.ZERO, (r0 + rr) / 2.0, 0, TAU, 48, c, maxf(1.0, rr - r0))
		_:
			if r * k > 1.0:
				draw_colored_polygon(_shape(r * k, 0.0), c)


func _outline(c: Color) -> void:
	match kind:
		"ring":
			draw_arc(Vector2.ZERO, r0, 0, TAU, 48, c, 2.0)
			draw_arc(Vector2.ZERO, r, 0, TAU, 48, c, 2.0)
		"line", "cone":
			var p := _shape(len, 0.0)
			p.append(p[0])
			draw_polyline(p, c, 2.0)
		_:
			draw_arc(Vector2.ZERO, r, 0, TAU, 48, c, 2.0)
