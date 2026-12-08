extends SceneTree
## 제미나이로 만든 분홍 배경(#FF00FF) 그림 → 배경 지우기 → 대장간과 같은 비율(0.43배)로 줄이기 → PNG 저장
## 소품 모음 그림은 덩어리별로 잘라서 따로 저장해요.
## godot --headless --path . --script res://tools/cut_town_art.gd
## 원본: art/town/src/*.webp (.gdignore 로 게임 내보내기에서 빠짐) → 결과: art/town/gen/*.png

const SCALE := 0.43        # smithy_original(가로 2000) → smithy_town.png(가로 522) 와 같은 비율
const SRC := "res://art/town/src/"
const OUT := "res://art/town/gen/"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for n in ["shop", "house_blue", "house_red"]:
		var img := _key(_load(n))
		_save(_crop(img), n)
	var sheet := _key(_load("props_sheet"))
	var names := ["cart", "barrels", "crates", "well", "planter", "lamp", "board", "logs"]
	var parts := _split(sheet)
	print("소품 덩어리: ", parts.size())
	for i in parts.size():
		var nm: String = names[i] if i < names.size() else "prop%d" % i
		_save(sheet.get_region(parts[i]), nm)
	quit()


func _load(n: String) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(SRC + n + ".webp"))
	img.convert(Image.FORMAT_RGBA8)
	return img


## 분홍 배경 지우기 + 가장자리 분홍 빼기 + 오른쪽 아래 별 표시(워터마크) 지우기
func _key(img: Image) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			var m := minf(c.r, c.b) - c.g          # 분홍 정도
			if m > 0.42 or (x > w - 160 and y > h - 150):
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif m > 0.16:
				# 분홍이 섞인 가장자리: 분홍을 빼고 반투명
				var k := (m - 0.16) / 0.26
				var g := c.g
				c.r = lerpf(c.r, g + (c.r - c.b) * 0.5 + 0.05, k)
				c.b = lerpf(c.b, g, k)
				c.a = 1.0 - k * 0.85
				if c.get_luminance() > 0.33 and absf(c.r - c.b) < 0.2:
					var gv := (c.r + c.g + c.b) / 3.0
					c = Color(gv, gv, gv, c.a)
				img.set_pixel(x, y, c)
			elif m > 0.02 and absf(c.r - c.b) < 0.18 and c.get_luminance() > 0.38:
				# 분홍빛이 밴 밝은 회색(굴뚝 연기 등) → 회색으로 (보라 꽃은 r·b 차이가 커서 안 건드림)
				var gy := (c.r + c.g + c.b) / 3.0
				img.set_pixel(x, y, Color(gy, gy, gy * 1.02, c.a))
	return img


func _crop(img: Image) -> Image:
	return img.get_region(img.get_used_rect())


## 소품 모음: 투명하지 않은 덩어리 찾기 → 가까운 덩어리는 합치기 → 위 줄부터 왼→오 순서
func _split(img: Image) -> Array:
	var w := img.get_width()
	var h := img.get_height()
	var step := 4                               # 4px 칸으로 거칠게 봐도 충분
	var gw := w / step
	var gh := h / step
	var occ := PackedByteArray()
	occ.resize(gw * gh)
	for gy in gh:
		for gx in gw:
			occ[gy * gw + gx] = 1 if img.get_pixel(gx * step + 2, gy * step + 2).a > 0.5 else 0
	var seen := PackedByteArray()
	seen.resize(gw * gh)
	var boxes: Array = []
	for gy in gh:
		for gx in gw:
			var i := gy * gw + gx
			if occ[i] == 0 or seen[i] == 1:
				continue
			var r := Rect2i(gx, gy, 1, 1)
			var st := [Vector2i(gx, gy)]
			seen[i] = 1
			var n := 0
			while st.size() > 0:
				var p: Vector2i = st.pop_back()
				n += 1
				r = r.expand(p).expand(p + Vector2i.ONE)
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q: Vector2i = p + o
					if q.x >= 0 and q.y >= 0 and q.x < gw and q.y < gh:
						var j := q.y * gw + q.x
						if occ[j] == 1 and seen[j] == 0:
							seen[j] = 1
							st.append(q)
			if n > 20:
				boxes.append(Rect2i(r.position * step, r.size * step))
	# 겹치거나 가까운 상자 합치기
	var merged := true
	while merged:
		merged = false
		for a in boxes.size():
			for b in range(a + 1, boxes.size()):
				if (boxes[a] as Rect2i).grow(30).intersects(boxes[b]):
					boxes[a] = (boxes[a] as Rect2i).merge(boxes[b])
					boxes.remove_at(b)
					merged = true
					break
			if merged:
				break
	boxes = boxes.filter(func(r): return r.size.x * r.size.y > 6000)
	boxes.sort_custom(func(p, q):
		var rp: int = 0 if p.get_center().y < h / 2 else 1
		var rq: int = 0 if q.get_center().y < h / 2 else 1
		return rp < rq or (rp == rq and p.position.x < q.position.x))
	return boxes


func _save(img: Image, n: String) -> void:
	img = _crop(img)
	var tw := maxi(1, int(img.get_width() * SCALE))
	var th := maxi(1, int(img.get_height() * SCALE))
	img.resize(tw, th, Image.INTERPOLATE_LANCZOS)
	# 반투명 테두리 정리: 거의 투명하면 지우고, 거의 불투명하면 꽉 채움
	for y in th:
		for x in tw:
			var c := img.get_pixel(x, y)
			if c.a < 0.25:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif c.a > 0.8:
				c.a = 1.0
				img.set_pixel(x, y, c)
	img.save_png(ProjectSettings.globalize_path(OUT + n + ".png"))
	print(n, ": ", tw, "x", th)
