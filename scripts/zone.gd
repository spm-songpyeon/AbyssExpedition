class_name Zone
extends Node2D
const Height = preload("res://scripts/height.gd")   # class_name 을 쓰면 PC판 뼈대가 바뀌어서 이렇게 불러요
## 장판: 정해진 시간 동안 일정 간격으로 범위 안 적에게 효과를 줘요.
## follow 가 있으면 그 대상(플레이어·적)을 따라다녀요.

var world: Node
var r := 100.0
var life := 3.0
var every := 0.5
var col := Color(1, 0.9, 0.5)
var follow: Node2D = null
var on_tick: Callable          # on_tick.call(적 배열)
var show := true
var visual := false        # 멀티: 다른 사람이 깐 장판 그림 (효과 없음)

var _t := 0.0
var _next := 0.0


var tag := ""   # 피해 집계 꼬리표 (만들 때의 world.dmg_tag)


func _ready() -> void:
	if tag == "" and world:
		tag = world.dmg_tag
	if not visual and show and Net.send_ok():
		Net.zone.call_deferred(self)   # 따라갈 대상(follow)이 정해진 다음에 보내요


func _physics_process(dt: float) -> void:
	_t += dt
	if follow != null:
		if not is_instance_valid(follow) or follow.get("dead"):
			queue_free()
			return
		position = follow.position
	_next -= dt
	if _next <= 0 and not visual:
		_next += every
		if on_tick.is_valid():
			var hit: Array = []
			for e in world.enemies():
				if not e.dead and e.position.distance_to(position) < r + e.radius and Height.area_hits(world.dungeon, position, e.position):
					hit.append(e)
			var t0: String = world.dmg_tag
			world.dmg_tag = tag
			on_tick.call(hit)
			world.dmg_tag = t0
	if _t >= life:
		queue_free()
	queue_redraw()


func _draw() -> void:
	if not show:
		return
	var a := clampf(minf(_t * 5.0, (life - _t) * 3.0), 0.0, 1.0)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)   # 실제로 맞는 범위 그대로 (몬스터 경고 장판과 같은 모양)
	draw_circle(Vector2.ZERO, r, Color(col, 0.13 * a))
	draw_arc(Vector2.ZERO, r, 0, TAU, 48, Color(col, 0.55 * a), 2.0)
	var w := fmod(_t * 0.8, 1.0)
	draw_arc(Vector2.ZERO, r * w, 0, TAU, 40, Color(col, 0.3 * a * (1.0 - w)), 2.0)
