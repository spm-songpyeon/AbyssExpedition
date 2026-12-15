extends SceneTree
## 일러스트 → 초상화 (art/portraits/<id>.png, 312×420, 배경 투명)
## godot --headless --path . -s tools/sprite/portrait.gd -- <원본 경로> <영웅 id> <얼굴 x> <얼굴 y>
## 얼굴 x, y: 원본 그림에서 얼굴(눈 사이) 위치. 초상화에서 얼굴이 (156, 70) 에 오게 맞춰요
## (게임 하단 초상화·로비 영웅 버튼이 이 위치 둘레를 잘라 써요)
## 배경: 테두리에서 이어진 거의 검은색(또는 거의 흰색) 을 투명하게 해요

const W := 312
const H := 420
const FACE := Vector2(156, 70)

func _bg(c: Color, white: bool) -> bool:
	return (minf(c.r, minf(c.g, c.b)) > 0.93) if white else (maxf(c.r, maxf(c.g, c.b)) < 0.07)

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var im := Image.load_from_file(a[0])
	im.convert(Image.FORMAT_RGBA8)
	var hero := a[1]
	var face := Vector2(float(a[2]), float(a[3]))
	var w := im.get_width()
	var h := im.get_height()
	var white := _bg(im.get_pixel(2, 2), true)
	# 테두리에서 이어진 배경 지우기
	var seen := PackedByteArray()
	seen.resize(w * h)
	var st: Array[Vector2i] = []
	for x in w:
		st.append(Vector2i(x, 0))
		st.append(Vector2i(x, h - 1))
	for y in h:
		st.append(Vector2i(0, y))
		st.append(Vector2i(w - 1, y))
	while not st.is_empty():
		var p: Vector2i = st.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h or seen[p.y * w + p.x] == 1:
			continue
		var c: Color = im.get_pixelv(p)
		if not _bg(c, white):
			continue
		seen[p.y * w + p.x] = 1
		im.set_pixelv(p, Color(0, 0, 0, 0))
		st.append(p + Vector2i(1, 0))
		st.append(p + Vector2i(-1, 0))
		st.append(p + Vector2i(0, 1))
		st.append(p + Vector2i(0, -1))
	# 가장자리: 배경 바로 옆의 어두운(밝은) 픽셀은 반투명하게 (검은 테 줄이기)
	var src: Image = im.duplicate()
	for y in h:
		for x in w:
			var c := src.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var edge := false
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and src.get_pixelv(q).a < 0.5:
					edge = true
					break
			if edge:
				var v := maxf(c.r, maxf(c.g, c.b)) if not white else 1.0 - minf(c.r, minf(c.g, c.b))
				c.a = clampf(v / 0.3, 0.0, 1.0)
				im.set_pixel(x, y, c)
	# 크기: 그림 키가 H 가 되게
	var k := float(H) / float(h)
	im.premultiply_alpha()
	im.resize(int(round(w * k)), H, Image.INTERPOLATE_LANCZOS)
	var out := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var off := Vector2i((FACE - face * k).round())
	off.y = mini(off.y, 0)   # 위가 비지 않게
	out.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), off)
	# 미리 곱한 알파 되돌리기
	for y in H:
		for x in W:
			var c := out.get_pixel(x, y)
			if c.a > 0.004:
				out.set_pixel(x, y, Color(minf(c.r / c.a, 1), minf(c.g / c.a, 1), minf(c.b / c.a, 1), c.a))
	out.save_png("res://art/portraits/%s.png" % hero)
	print("저장: art/portraits/%s.png  배율 %.3f  위치 %s  배경 %s" % [hero, k, off, "흰색" if white else "검은색"])
	quit()
