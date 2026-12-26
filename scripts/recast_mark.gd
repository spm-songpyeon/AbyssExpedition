extends Node2D
# 섬광 찌르기를 한 번 더 쓸 수 있는 동안 발밑에 뜨는 표시: 남은 시간만큼 줄어드는 금빛 고리 + 찌를 방향 화살

var p: Node                 # 플레이어
var _t := 0.0
var _age := 0.0
var _aim := Vector2.ZERO
var _aim_t := -1.0
const GOLD := Color(1.0, 0.82, 0.36)
const FLAT := 0.5           # 바닥에 누운 고리


func _process(dt: float) -> void:
	_t += dt
	_age += dt
	if not is_instance_valid(p) or p.skills == null or p.skills.thrust_re <= 0.0 or p.dead:
		queue_free()
		return
	position = Vector2(0, 14.0 + float(p.sprite.lift))   # 그림자와 같은 자리
	queue_redraw()


func again() -> void:
	_age = 0.0


func _draw() -> void:
	if not is_instance_valid(p) or p.skills == null:
		return
	var left: float = p.skills.thrust_re
	var late := left < 0.9
	var col := GOLD.lerp(Color(1, 0.42, 0.2), 0.75) if late else GOLD
	var pop := clampf(1.0 - _age / 0.22, 0.0, 1.0)   # 열리는 순간 안으로 조여들어요
	var r := 30.0 + 26.0 * pop
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, FLAT))
	draw_arc(Vector2.ZERO, r, 0, TAU, 40, Color(0, 0, 0, 0.35), 5.0)
	draw_arc(Vector2.ZERO, r, -PI / 2.0, -PI / 2.0 + TAU * clampf(left / 3.0, 0.0, 1.0), 40, Color(col, 0.95 if not late or fmod(_t, 0.2) < 0.12 else 0.45), 3.0)
	draw_set_transform(Vector2.ZERO)
	if not (Game.ctrl == "mouse" and not Game.touch):   # 휴대폰·방향키 조작: 스킬이 저절로 겨누는 쪽 (world.gd 와 같은 규칙)
		if _t - _aim_t > 0.1:
			_aim_t = _t
			_aim = p.world.auto_aim() - p.position
	else:
		_aim = get_global_mouse_position() - p.global_position
	var d := _aim
	if d.length() < 8.0:
		return
	d = d.normalized()
	var n := d.orthogonal()
	for k in 3:   # >>> 바깥으로 흐르는 화살
		var f := fposmod(_t * 1.6 - k * 0.33, 1.0)
		var c := d * (44.0 + k * 15.0)
		var a := 0.25 + 0.6 * (1.0 - f)
		draw_polyline(PackedVector2Array([c - d * 6.0 + n * 7.0, c, c - d * 6.0 - n * 7.0]), Color(col, a), 3.0)
