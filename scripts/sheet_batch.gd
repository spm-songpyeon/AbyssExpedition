class_name SheetBatch
extends Node2D
## 그림 이펙트 한꺼번에 그리기 (렉 줄이기)
## 예전: 이펙트 하나마다 노드 하나 (각자 매 프레임 움직이고 그려요) → 많이 터지면 무거워요.
## 지금: 효과 층마다 이 노드 하나가 모든 그림 이펙트를 들고 한 번에 그려요.
##  - 같은 그림끼리 모아 그려서 그래픽카드에 보내는 횟수가 줄어요
##  - 같은 그림이 너무 많이 겹치면 새로 안 그려요 (MAX_SAME)
##  - 화면 밖에 있는 건 그리지 않아요
## 새 이펙트도 SheetFX.area · play · fly 로 부르면 자동으로 여기서 그려져요.

const MAX_SAME := 14          # 같은 그림이 동시에 이보다 많으면 새 것은 건너뛰어요
const MAX_ALL := 160          # 한 층에 이보다 많으면 새 것은 건너뛰어요

var groups := {}             # 그림 → [[tex, pos, w, life, t, rot, sy, alpha, f0, f1, mv_a, mv_b], ...] (같은 그림끼리 모아 둬요)
var _n := 0                  # 모두 몇 개


## parent 아래 z 층의 묶음 노드 (없으면 만들어요)
static func on(parent: Node, z: int) -> SheetBatch:
	var key := "_sheet_batch_%s" % str(z).replace("-", "m")   # 이름표에는 - 를 못 써요
	if parent.has_meta(key):
		var b = parent.get_meta(key)
		if is_instance_valid(b):
			return b
	var nb := SheetBatch.new()
	nb.z_index = z
	parent.add_child(nb)
	parent.set_meta(key, nb)
	return nb


## pace: 때리는 박자로 넘기기 (SheetFX.PACE) · run: 돌진 자국 [길이, 빠르기, 따라갈 캐릭터(없으면 null), 지금까지 간 거리, 멈춘 때]
func add(tx: Texture2D, p: Vector2, w: float, life: float, rot: float, sy: float, alpha: float, f0: int, f1: int, mv_a := Vector2.INF, mv_b := Vector2.ZERO, pace := false, run := []) -> void:
	var g: Array = groups.get(tx, [])
	if g.size() >= MAX_SAME or _n >= MAX_ALL:
		return
	if g.is_empty():
		groups[tx] = g
	g.append([tx, p, w, maxf(0.01, life), 0.0, rot, sy, alpha, f0, f1, mv_a, mv_b, pace, run])
	_n += 1


func _process(dt: float) -> void:
	if _n == 0:
		return
	_n = 0
	for tx in groups.keys():
		var keep: Array = []
		for it in groups[tx]:
			it[4] += dt
			if it[4] >= it[3]:
				continue
			if it[10] != Vector2.INF:
				it[1] = (it[10] as Vector2).lerp(it[11], minf(1.0, it[4] / it[3]))
			if not (it[13] as Array).is_empty():
				_run(it, dt)
			keep.append(it)
		if keep.is_empty():
			groups.erase(tx)
		else:
			groups[tx] = keep
			_n += keep.size()
	queue_redraw()


## 돌진 자국: 앞머리가 캐릭터를 따라가요. 벽에 막혀 멈추면 자국도 거기서 멈춰요
func _run(it: Array, dt: float) -> void:
	var r: Array = it[13]
	if float(r[4]) >= 0.0:
		return
	var n = r[2]
	if n != null and is_instance_valid(n):
		r[3] = clampf((n.position - (it[1] as Vector2)).dot(Vector2.from_angle(it[5])), float(r[3]), float(r[0]))
		if (n._dash as Dictionary).is_empty():
			r[4] = it[4]
	else:
		r[3] = minf(float(r[0]), float(r[3]) + float(r[1]) * dt)
	if float(r[3]) >= float(r[0]):
		r[4] = it[4]


func _draw() -> void:
	if _n == 0:
		return
	# 화면에 보이는 곳
	var view := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	# 같은 그림끼리 붙여 그리면 그래픽카드에 한 번에 보내져요
	for tx: Texture2D in groups:
		var fw := tx.get_width() / float(SheetFX.N)
		var fh := float(tx.get_height())
		for it in groups[tx]:
			var p: Vector2 = it[1]
			var w: float = it[2]
			if not view.grow(w).has_point(p):
				continue
			var f0: int = it[8]
			var f1: int = it[9]
			var h := w * fh / fw
			if not (it[13] as Array).is_empty():   # 돌진 자국: 간 만큼만 그려요 (달리는 동안은 가장 긴 칸, 멈춘 뒤 다음 칸들로 흩어짐)
				var r: Array = it[13]
				var k := clampf(float(r[3]) / float(r[0]), 0.0, 1.0)
				if k < 0.04:
					continue
				var j := 3 if float(r[4]) < 0.0 else mini(6, 3 + int((float(it[4]) - float(r[4])) / SheetFX.RUN_OUT * 4.0))
				draw_set_transform(p, it[5], Vector2(1, it[6]))
				draw_texture_rect_region(tx, Rect2(-(w - float(r[0])) / 2.0, -h / 2, w * k, h), Rect2((j + 1.0 - k) * fw, 0, fw * k, fh), Color(1, 1, 1, it[7]))
				continue
			var i := SheetFX.pace_at(it[4] / it[3], f0, f1) if it[12] else mini(f1, f0 + int(it[4] / it[3] * (f1 - f0 + 1)))
			draw_set_transform(p, it[5], Vector2(1, it[6]))
			draw_texture_rect_region(tx, Rect2(-w / 2, -h / 2, w, h), Rect2(i * fw, 0, fw, fh), Color(1, 1, 1, it[7]))
	draw_set_transform(Vector2.ZERO)
