class_name FXBatch
extends Node2D
## 짧은 효과(숫자·원·파편·베기·번개·빛기둥) 한꺼번에 움직이고 그리기 (렉 줄이기)
## 효과 층마다 이 노드 하나. 화면 밖 효과는 그리지 않고, 너무 많으면 새 것은 건너뛰어요.

const MAX_ALL := 260          # 한 층에 동시에 이보다 많으면 새 것은 건너뛰어요 (피해 숫자는 TEXT_MAX 까지)
const TEXT_MAX := 60          # 떠오르는 숫자·글씨는 이만큼까지 (넘으면 가장 오래된 것부터 지워요)

var items: Array[FX] = []
var _texts := 0


static func on(parent: Node, z: int) -> FXBatch:
	var key := "_fx_batch_%s" % str(z).replace("-", "m")
	if parent.has_meta(key):
		var b = parent.get_meta(key)
		if is_instance_valid(b):
			return b
	var nb := FXBatch.new()
	nb.z_index = z
	parent.add_child(nb)
	parent.set_meta(key, nb)
	return nb


func add(f: FX) -> void:
	if f.kind == FX.Kind.TEXT:
		if _texts >= TEXT_MAX:   # 새 숫자가 더 중요해요: 가장 오래된 숫자를 지워요
			for i in items.size():
				if items[i].kind == FX.Kind.TEXT:
					items.remove_at(i)
					_texts -= 1
					break
		_texts += 1
	elif items.size() >= MAX_ALL:
		return
	items.append(f)


func _process(dt: float) -> void:
	if items.is_empty():
		return
	var keep: Array[FX] = []
	_texts = 0
	for f in items:
		if f.step(dt):
			keep.append(f)
			if f.kind == FX.Kind.TEXT:
				_texts += 1
	items = keep
	queue_redraw()


func _draw() -> void:
	if items.is_empty():
		return
	var view := (get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()).grow(120)
	for f in items:
		var p := f.position
		if f.kind == FX.Kind.LINE:   # 선은 두 끝 중 하나라도 보이면
			if not (view.has_point(p) or view.has_point(p + f.to)):
				continue
		elif f.kind == FX.Kind.BEAM:   # 빛기둥은 위로 길어요
			if not view.grow_individual(0, 0, 0, 420).has_point(p):
				continue
		elif not view.grow(f.radius).has_point(p):
			continue
		f.paint(self)
	draw_set_transform(Vector2.ZERO)
