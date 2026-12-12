extends SceneTree
## 영상 프레임 → 걷기 프레임 줄 (배경 지우기 + 줄이기 + 발 위치 맞추기)
## godot --headless --path . -s tools/sprite/vstrip.gd -- <이름> <x,y,w,h 자를 곳> <키 픽셀> <프레임 번호들 콤마>
## 입력: tools/_shots/vframes/<이름>_<번호>.png   결과: tools/_shots/<이름>_strip.png (+ 4배 확대본 _strip4.png)
## 배경: 테두리에서부터 하늘색으로 이어진 곳만 지워요 (눈처럼 하늘색이어도 안쪽은 남아요)

const PAD := 6
const BIG_HOLE := 400          # 이보다 큰 갇힌 배경색 덩어리는 지워요 (원본 픽셀 수. 눈 ~200 · 가슴 보석 ~150 은 남아요)
const FRINGE := 3              # 지운 곳 가장자리의 하늘색 섞인 픽셀을 몇 겹 더 벗길지

func _bgish(c: Color) -> bool:
	return c.g - c.r > 0.18 and c.b - c.r > 0.18 and absf(c.g - c.b) < 0.16

func _key(im: Image) -> void:
	var w := im.get_width()
	var h := im.get_height()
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
		if not _bgish(im.get_pixelv(p)):
			continue
		seen[p.y * w + p.x] = 1
		im.set_pixelv(p, Color(0, 0, 0, 0))
		st.append(p + Vector2i(1, 0))
		st.append(p + Vector2i(-1, 0))
		st.append(p + Vector2i(0, 1))
		st.append(p + Vector2i(0, -1))
	# 지팡이와 옷 사이처럼 갇힌 배경: 배경색 덩어리가 크면 지워요 (눈은 작아서 남아요)
	for y0 in h:
		for x0 in w:
			if seen[y0 * w + x0] == 1 or not _bgish(im.get_pixel(x0, y0)):
				continue
			var comp: Array[Vector2i] = []
			var q: Array[Vector2i] = [Vector2i(x0, y0)]
			seen[y0 * w + x0] = 1
			while not q.is_empty():
				var c: Vector2i = q.pop_back()
				comp.append(c)
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var n: Vector2i = c + o
					if n.x >= 0 and n.y >= 0 and n.x < w and n.y < h and seen[n.y * w + n.x] == 0 and _bgish(im.get_pixelv(n)):
						seen[n.y * w + n.x] = 1
						q.append(n)
			if comp.size() > BIG_HOLE:
				for c in comp:
					im.set_pixelv(c, Color(0, 0, 0, 0))
	# 가장자리 번짐: 투명한 곳 바로 옆인데 하늘색이 섞인 픽셀 (초록 옷은 파랑이 낮아서 안 걸려요)
	for pass_i in FRINGE:
		var kill: Array[Vector2i] = []
		for y in h:
			for x in w:
				var c := im.get_pixel(x, y)
				if c.a < 0.5 or not (c.g - c.r > 0.07 and c.b - c.r > 0.07 and absf(c.g - c.b) < 0.2):
					continue
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var n: Vector2i = Vector2i(x, y) + o
					if n.x >= 0 and n.y >= 0 and n.x < w and n.y < h and im.get_pixelv(n).a < 0.5:
						kill.append(Vector2i(x, y))
						break
		for p in kill:
			im.set_pixelv(p, Color(0, 0, 0, 0))

func _shrink(im: Image, k: float) -> Image:
	var w := int(round(im.get_width() * k))
	var h := int(round(im.get_height() * k))
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var ya := int(y / k)
		var yb := mini(im.get_height(), maxi(ya + 1, int((y + 1) / k)))
		for x in w:
			var xa := int(x / k)
			var xb := mini(im.get_width(), maxi(xa + 1, int((x + 1) / k)))
			var acc := Color(0, 0, 0, 0)
			var n := 0
			var tot := 0
			for yy in range(ya, yb):
				for xx in range(xa, xb):
					tot += 1
					var c := im.get_pixel(xx, yy)
					if c.a > 0.5:
						acc += c
						n += 1
			if n > 0 and n * 2 >= tot:
				out.set_pixel(x, y, Color(acc.r / n, acc.g / n, acc.b / n, 1))
	return out

func _outline(im: Image) -> void:
	var src := im.duplicate()
	for y in im.get_height():
		for x in im.get_width():
			if src.get_pixel(x, y).a > 0.5:
				continue
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < im.get_width() and q.y < im.get_height() and src.get_pixelv(q).a > 0.5:
					im.set_pixel(x, y, Color(0.07, 0.06, 0.09))
					break

## 발 바닥 = 맨 아래 불투명 줄 (그림자는 하늘색이라 지워져요)
func _feet(im: Image) -> int:
	for y in range(im.get_height() - 1, -1, -1):
		for x in im.get_width():
			if im.get_pixel(x, y).a > 0.5:
				return y
	return im.get_height() - 1

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var nm := a[0]
	var rc := a[1].split(",")
	var rect := Rect2i(int(rc[0]), int(rc[1]), int(rc[2]), int(rc[3]))
	var ids := Array(a[3].split(",")).map(func(s): return int(s))
	var frames := []
	var k := 0.0
	for i in ids:
		var im := Image.load_from_file(ProjectSettings.globalize_path("res://tools/_shots/vframes/%s_%03d.png" % [nm, i]))
		im.convert(Image.FORMAT_RGBA8)
		var r := im.get_region(rect)
		_key(r)
		frames.append(r)
	# 배율: 첫 프레임 몸 높이(맨 위 ~ 발)를 키 픽셀로
	var f0: Image = frames[0]
	var used := f0.get_used_rect()
	k = float(a[2]) / float(used.size.y)
	var outs := []
	var cw := 0
	var chh := 0
	for f in frames:
		var s := _shrink(f, k)
		_outline(s)
		outs.append(s)
		cw = s.get_width()
		chh = maxi(chh, s.get_height())
	# 발 바닥을 같은 줄에 (걸을 때 몸이 위아래로 움직이는 건 그대로 두고, 발 기준만 맞춰요)
	var foot := []
	for s in outs:
		foot.append(_feet(s))
	var fmax: int = foot.max()
	var strip := Image.create(cw * outs.size(), chh + PAD * 2, false, Image.FORMAT_RGBA8)
	for i in outs.size():
		var s: Image = outs[i]
		strip.blit_rect(s, Rect2i(Vector2i.ZERO, s.get_size()), Vector2i(i * cw, PAD + fmax - foot[i] ))
	strip.save_png("res://tools/_shots/%s_strip.png" % nm)
	var big := strip.duplicate()
	big.resize(strip.get_width() * 4, strip.get_height() * 4, Image.INTERPOLATE_NEAREST)
	var bg := Image.create(big.get_width(), big.get_height(), false, Image.FORMAT_RGBA8)
	bg.fill(Color(0.17, 0.16, 0.19))
	bg.blend_rect(big, Rect2i(Vector2i.ZERO, big.get_size()), Vector2i.ZERO)
	bg.save_png("res://tools/_shots/%s_strip4.png" % nm)
	print("배율 %.3f, 칸 %dx%d, 발 %s" % [k, cw, chh, str(foot)])
	quit()
