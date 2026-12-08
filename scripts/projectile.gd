class_name Projectile
extends Node2D
## 화살·탄환·마법구. 벽에 닿거나 사거리를 넘으면 사라져요.

var world: Node            # World
var vel := Vector2.ZERO
var dmg := 1.0
var magic := false
var from_player := true
var pierce := 0
var max_dist := 600.0
var radius := 8.0
var spr := ""              # data FX 프레임 이름 (없으면 원으로)
var col := Color(1, 0.85, 0.5)
var crit_ok := true
var on_hit: Callable

var _dist := 0.0
var _hit: Array = []
var _fx: Texture2D


func _ready() -> void:
	if spr != "":
		_fx = DB.tex("res://art/heroes/fx.png")


func _physics_process(dt: float) -> void:
	var step := vel * dt
	position += step
	_dist += step.length()
	if _dist > max_dist or not world.dungeon.walkable(position):
		queue_free()
		return
	if from_player:
		for e in world.enemies():
			if e in _hit or e.dead:
				continue
			if position.distance_to(e.position) < e.radius + radius:
				_hit.append(e)
				e.take_hit(dmg, magic, world.player, crit_ok)
				if on_hit.is_valid():
					on_hit.call(e)
				if pierce <= 0:
					queue_free()
					return
				pierce -= 1
	else:
		var p: Node2D = world.player
		if p and not p.dead and position.distance_to(p.position) < 14 + radius:
			p.take_hit(dmg, magic, null)
			queue_free()


func _draw() -> void:
	draw_set_transform(Vector2(0, -16), vel.angle(), Vector2.ONE)   # 땅 위치는 그대로, 그림만 띄워요
	if _fx and DB.fx_frames.has(spr):
		var f: Array = DB.fx_frames[spr]
		var k := 0.7
		draw_texture_rect_region(_fx, Rect2(-f[2] * k / 2, -f[3] * k / 2, f[2] * k, f[3] * k), Rect2(f[0], f[1], f[2], f[3]))
	else:
		draw_circle(Vector2.ZERO, radius, Color(col, 0.35))
		draw_circle(Vector2.ZERO, radius * 0.55, col)
