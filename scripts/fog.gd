extends Node2D
## 시야 안개 (스타크래프트처럼): 안 가 본 곳은 완전한 암흑, 가 봤지만 지금 안 보이는 곳은 지형만 조금 어둡게 (몬스터는 숨어요).
## 시야 끝(FAR)은 가장 먼 몬스터 사거리(430)보다 넓어요 — 안 보이는 적에게 맞지 않게.
## 멀티에서는 파티원이 보는 곳도 함께 보이고, 보스·중간 보스 방은 들어가면 방 전체가 보여요 (예고 장판을 봐야 하니까)

const NEAR := 370.0
const FAR := 515.0
const TS := 48.0

var w: Node                        # world
var _im: Image
var _tx: ImageTexture
var _val := PackedByteArray()      # 칸마다 가 본 정도 0~255
var _grow := PackedInt32Array()    # 지금 밝아지는 칸
var _last := {}                    # 눈 번호 → 마지막 칸 (칸이 바뀔 때만 다시 봐요)
var _room := {}                    # 방 번호 → 밝아진 정도 0~1
var peek := Vector3.ZERO           # 잠깐 비춰 주는 곳 (자리 xy · 반지름): 가 본 곳으로 치지 않아요
var _t := 0.0
var _org := Vector2.ZERO
var _p0 := Vector2.INF             # 지난 물리 틱과 이번 틱의 내 자리 (화면은 그 사이를 매끄럽게 이어 그려요)
var _p1 := Vector2.INF


func setup(world: Node) -> void:
	w = world
	z_index = 18                   # 몬스터·투사체·이름표 위, 피해 숫자·효과 아래
	var d = w.dungeon
	_val.resize(d.w * d.h)
	_im = Image.create_from_data(d.w, d.h, false, Image.FORMAT_R8, _val)
	_tx = ImageTexture.create_from_image(_im)
	_org = d.center_of(Vector2i.ZERO) - Vector2(TS, TS) * 0.5
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fog.gdshader")
	m.set_shader_parameter("ex", _tx)
	m.set_shader_parameter("org", _org)
	m.set_shader_parameter("size", Vector2(d.w, d.h) * TS)
	material = m
	_p0 = w.player.position
	_p1 = _p0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_tick(0.0)


func _draw() -> void:
	draw_rect(Rect2(_org, Vector2(w.dungeon.w, w.dungeon.h) * TS).grow(3000.0), Color.BLACK)


func _physics_process(_dt: float) -> void:
	_p0 = _p1
	_p1 = w.player.position


func _process(dt: float) -> void:
	_tick(dt)


func _tick(dt: float) -> void:
	var eyes: Array[Vector4] = []
	if _p1.distance_to(w.player.position) > 200.0:   # 순간이동
		_p0 = w.player.position
		_p1 = _p0
	var me := _p0.lerp(_p1, Engine.get_physics_interpolation_fraction())
	var hi := 1.0 + float(w.up_n) * 0.07     # 높은 곳에서는 더 멀리 보여요
	eyes.append(Vector4(me.x, me.y, NEAR * hi, FAR * hi))
	for g in w.others.values():
		if is_instance_valid(g) and g.visible and eyes.size() < 6:
			eyes.append(Vector4(g.position.x, g.position.y, NEAR, FAR))
	var people := eyes.size()
	for i in w.field.rooms.size():   # 보스·중간 보스 방: 누가 들어가면 방 전체
		var rm: Dictionary = w.field.rooms[i]
		if not (rm.get("boss", false) or rm.get("midb", false)):
			continue
		var c: Vector2 = w.dungeon.fpos(Vector2(rm.cx, rm.cy))
		var R := float(rm.R)
		var on := false
		for k in people:
			on = on or Vector2(eyes[k].x, eyes[k].y).distance_to(c) < R * 1.05
		var a := move_toward(float(_room.get(i, 0.0)), 1.0 if on else 0.0, dt * 1.6)
		_room[i] = a
		if a > 0.0:
			eyes.append(Vector4(c.x, c.y, R * 1.35 * a, (R * 1.35 + 170.0) * a))
	if w.terrain:                    # 짚라인 앞에 서면 도착할 곳도 보여요
		for z in w.terrain.zips:
			if me.distance_to(z.pos) < 150.0 and eyes.size() < 12:
				eyes.append(Vector4(z.to.x, z.to.y, 90.0, 210.0))
	while eyes.size() > 12:
		eyes.pop_back()
	var seen := eyes.size()          # 여기까지만 가 본 곳으로 남겨요
	if peek.z > 0.0:
		seen = mini(seen, 11)
		eyes.resize(seen)
		eyes.append(Vector4(peek.x, peek.y, peek.z, peek.z + 170.0))
	for e in w._enemy_list:          # 지나온 곳에는 지형만 보이고, 지금 눈에 안 닿는 적은 이름표·체력바까지 숨어요
		if is_instance_valid(e) and e.visible:
			var a := 0.0
			for q in eyes:
				a = maxf(a, 1.0 - smoothstep(q.w - 40.0, q.w + 10.0, e.position.distance_to(Vector2(q.x, q.y))))
			if e.modulate.a != a:
				e.modulate.a = a
	var m := material as ShaderMaterial
	m.set_shader_parameter("n", eyes.size())
	var pad := eyes.duplicate()
	pad.resize(12)
	m.set_shader_parameter("eye", pad)
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.06
	for k in seen:
		_open(k, eyes[k])
	_brighten()


## 눈 하나가 새로 본 칸을 밝힐 목록에 넣어요
func _open(k: int, e: Vector4) -> void:
	var d = w.dungeon
	var c: Vector2i = d.cell_of(Vector2(e.x, e.y))
	var r := e.w - 40.0
	var key := [c, int(r / 24.0)]
	if _last.get(k) == key:
		return
	_last[k] = key
	var n := ceili(r / TS)
	for y in range(maxi(0, c.y - n), mini(d.h, c.y + n + 1)):
		for x in range(maxi(0, c.x - n), mini(d.w, c.x + n + 1)):
			var i: int = y * d.w + x
			if _val[i] == 0 and Vector2(x - c.x, y - c.y).length() * TS <= r:
				_val[i] = 1
				_grow.append(i)


## 이어하기: 전에 밝혀 둔 곳을 처음부터 밝게 (칸마다 0 = 안 가 봄)
func remember(seen: PackedByteArray) -> void:
	for i in mini(seen.size(), _val.size()):
		if seen[i] > 0:
			_val[i] = 255
	_im.set_data(w.dungeon.w, w.dungeon.h, false, Image.FORMAT_R8, _val)
	_tx.update(_im)


func _brighten() -> void:
	if _grow.is_empty():
		return
	var left := PackedInt32Array()
	for i in _grow:
		var v := mini(255, _val[i] + 20)
		_val[i] = v
		if v < 255:
			left.append(i)
	_grow = left
	_im.set_data(w.dungeon.w, w.dungeon.h, false, Image.FORMAT_R8, _val)
	_tx.update(_im)
