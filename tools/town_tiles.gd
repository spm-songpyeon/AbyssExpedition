extends SceneTree
## 마을 도트 타일 시안: 16×16 타일 세트와, 그 타일로 꾸민 마을 스냅샷(1280×720, 3배)을 PNG로 뽑아요.
## godot --headless --path . --script res://tools/town_tiles.gd -- <저장 폴더>
## 방식: 16px 타일 · 단계별 팔레트(어두울수록 푸르게, 밝을수록 노랗게) · 타일마다 변형 · 들쭉날쭉한 풀/흙 경계 · 쿼터뷰 벽 앞면

const T := 16
const SC := 3

# ---------------------------------------------------------------- 팔레트 (밝기 단계)
var G := ["#24452c", "#2f6233", "#3f7d3a", "#58993f", "#7bb64c", "#a6d264"].map(func(c): return Color.html(c))   # 풀
var D := ["#4d3426", "#6e4a31", "#8f663f", "#b08550", "#cfa86a", "#e6c88e"].map(func(c): return Color.html(c))   # 흙
var S := ["#3a3a46", "#575866", "#7a7b86", "#9d9ea4", "#c3c2bf", "#e2ded4"].map(func(c): return Color.html(c))   # 돌
var W := ["#2b1b12", "#4a2f1d", "#6b4527", "#8f5f33", "#b47f45", "#d3a465"].map(func(c): return Color.html(c))   # 나무
var L := ["#16301f", "#1f4a2a", "#2c6533", "#3f823c", "#5e9e43", "#8cc057"].map(func(c): return Color.html(c))   # 잎
var WA := ["#1f3e66", "#2e5f94", "#4485bf", "#6aaedc", "#a6d8f2"].map(func(c): return Color.html(c))          # 물
var FLW := ["#e8586a", "#f4d35e", "#f7f3ea", "#a77be0", "#ff9a5a"].map(func(c): return Color.html(c))         # 꽃

var out_dir := "."


static func hh(x: int, y: int, s: int = 0) -> int:
	var h := (x * 374761393 + y * 668265263 + s * 1442695041) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	return (h ^ (h >> 16)) & 0xFFFFFFFF


static func hf(x: int, y: int, s: int = 0) -> float:
	return hh(x, y, s) / 4294967296.0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out_dir = a[0]
	var sheet := _sheet()
	sheet.resize(sheet.get_width() * 4, sheet.get_height() * 4, Image.INTERPOLATE_NEAREST)
	sheet.save_png(out_dir + "/town_tileset.png")
	var town := _town()
	town.save_png(out_dir + "/town_snapshot.png")
	_town_v2()
	_bake_game()

	print("저장: ", out_dir)
	quit()


# ================================================================= 타일 그리기
func _px(img: Image, x: int, y: int, c: Color, wrap := true) -> void:
	if wrap:
		x = posmod(x, img.get_width())
		y = posmod(y, img.get_height())
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


func _blank(w := T, h := T) -> Image:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


## 풀: 중간색 바탕 + 손으로 찍은 듯한 풀잎 뭉치(밝은 잎 끝 + 아래 그림자) + 점
func grass(v: int, flowers := 0) -> Image:
	var img := _blank()
	img.fill(G[3])
	# 큰 얼룩 (조금 어두운/밝은 덩어리, 대비는 낮게)
	for k in 3:
		var cx := hh(v, k, 1) % T
		var cy := hh(v, k, 2) % T
		var c: Color = G[2] if k % 2 == 0 else G[4]
		for oy in range(-1, 2):
			for ox in range(-2, 3):
				if absi(ox) + absi(oy) <= 2 and hf(ox + cx, oy + cy, v) < 0.7:
					_px(img, cx + ox, cy + oy, c)
	# 풀잎 뭉치: ㅅ 모양
	for k in 7:
		var x := hh(v, k, 3) % T
		var y := hh(v, k, 4) % T
		_px(img, x, y, G[4])
		_px(img, x - 1, y + 1, G[4])
		_px(img, x + 1, y + 1, G[5] if k % 3 == 0 else G[4])
		_px(img, x, y + 1, G[2])
		_px(img, x - 1, y + 2, G[2])
		_px(img, x + 1, y + 2, G[2])
	for k in 4:
		_px(img, hh(v, k, 5) % T, hh(v, k, 6) % T, G[1])
	for k in flowers:
		var x := 2 + hh(v, k, 7) % 12
		var y := 2 + hh(v, k, 8) % 12
		var c: Color = FLW[hh(v, k, 9) % FLW.size()]
		_px(img, x, y - 1, c)
		_px(img, x - 1, y, c)
		_px(img, x + 1, y, c)
		_px(img, x, y + 1, c)
		_px(img, x, y, FLW[1] if c != FLW[1] else FLW[4])
		_px(img, x, y + 2, G[1])
	return img


## 흙길: 바탕 + 낮은 대비 얼룩 + 자갈(밝은 점 + 오른쪽 아래 그림자) + 바퀴 자국 느낌의 결
func dirt(v: int) -> Image:
	var img := _blank()
	img.fill(D[3])
	for y in T:
		for x in T:
			var n := hf(x >> 1, y >> 1, v + 20)
			if n < 0.18:
				img.set_pixel(x, y, D[2])
			elif n > 0.9:
				img.set_pixel(x, y, D[4])
	for k in 4:
		var x := hh(v, k, 21) % T
		var y := hh(v, k, 22) % T
		_px(img, x, y, D[5])
		_px(img, x + 1, y, D[4])
		_px(img, x, y + 1, D[1])
		_px(img, x + 1, y + 1, D[1])
	return img


## 돌 광장: 줄마다 어긋난 둥근 돌, 진한 줄눈, 위 테두리 밝게 / 아래 어둡게
func cobble(v: int) -> Image:
	var img := _blank()
	img.fill(S[0])
	var rows := [[0, 5], [5, 5], [10, 6]]
	for r in rows.size():
		var y0: int = rows[r][0]
		var h: int = rows[r][1]
		var x := (r * 5 + v * 3) % 8
		var widths := [6, 5, 7, 5, 6]
		var k := 0
		var start := x - 16
		x = start
		while x < start + 32:
			var w: int = widths[(k + r + v) % widths.size()]
			var tone := 2 + hh(k, r, v + 30) % 2
			for yy in range(1, h):
				for xx in range(1, w):
					var corner := (yy == 1 or yy == h - 1) and (xx == 1 or xx == w - 1)
					if corner:
						continue
					var c: Color = S[tone]
					if yy == 1:
						c = S[tone + 1]
					elif yy == h - 1:
						c = S[tone - 1]
					if xx == 1 and yy > 1:
						c = c.lerp(S[tone + 1], 0.5)
					_px(img, x + xx, y0 + yy, c)
			x += w
			k += 1
	return img


## 풀 ↔ 흙 경계 타일 16종 (모서리 4곳 중 어디가 풀인지; 듀얼 그리드 방식)
func transition(mask: int) -> Image:
	var img := grass(mask + 40)
	var d := dirt(mask)
	var corners := [mask & 1, (mask >> 1) & 1, (mask >> 2) & 1, (mask >> 3) & 1]   # 왼위, 오위, 왼아래, 오아래 (1 = 풀)
	var mat := []
	for y in T:
		for x in T:
			var jx := x + int(hf(x, y, mask) * 4) - 2
			var jy := y + int(hf(y, x, mask + 9) * 4) - 2
			var ci := (1 if jx >= T / 2 else 0) + (2 if jy >= T / 2 else 0)
			mat.append(corners[ci])
	for y in T:
		for x in T:
			if mat[y * T + x] == 0:
				img.set_pixel(x, y, d.get_pixel(x, y))
	# 풀 가장자리: 흙 쪽으로 진한 테두리, 풀 아래 흙엔 그림자 한 줄
	for y in T:
		for x in T:
			var g: int = mat[y * T + x]
			var below: int = mat[mini(y + 1, T - 1) * T + x]
			var above: int = mat[maxi(y - 1, 0) * T + x]
			var side: int = mat[y * T + mini(x + 1, T - 1)] & mat[y * T + maxi(x - 1, 0)]
			if g == 1 and (below == 0 or side == 0):
				img.set_pixel(x, y, G[1])
			elif g == 0 and above == 1 and y > 0:
				img.set_pixel(x, y, D[1])
	return img


## 목책 (쿼터뷰): 뾰족한 통나무 + 묶은 띠 + 아래 그림자. 가로 16, 세로 40
func palisade() -> Image:
	var img := _blank(T, 40)
	for i in 4:
		var x0 := i * 4
		var top := 3 + (hh(i, 0, 50) % 3)
		for y in range(top, 37):
			for xx in 4:
				var c: Color = W[2]
				if xx == 0:
					c = W[1]
				elif xx == 1:
					c = W[3]
				elif xx == 3:
					c = W[1]
				if y > 30:
					c = c.darkened(0.25)
				img.set_pixel(x0 + xx, y, c)
		img.set_pixel(x0 + 1, top - 1, W[3])
		img.set_pixel(x0 + 2, top - 1, W[2])
		img.set_pixel(x0 + 1, top - 2, W[4])
		for y in [top + 4, top + 13, top + 20]:
			if hf(i, y, 51) < 0.5:
				img.set_pixel(x0 + 2, y, W[1])
	for x in T:
		img.set_pixel(x, 14, W[1])
		img.set_pixel(x, 15, W[4])
		img.set_pixel(x, 16, W[1])
		img.set_pixel(x, 26, W[1])
		img.set_pixel(x, 27, W[4])
		img.set_pixel(x, 28, W[1])
		img.set_pixel(x, 37, Color(0, 0, 0, 0.35))
		img.set_pixel(x, 38, Color(0, 0, 0, 0.2))
	return img


## 나무 (쿼터뷰): 둥근 수관(왼위 빛, 오른아래 어둠, 잎 뭉치) + 줄기 + 바닥 그림자. 32×44
func tree(v: int) -> Image:
	var img := _blank(32, 44)
	var cx := 16.0
	var cy := 15.0
	for y in range(36, 43):
		for x in range(5, 28):
			var dx := (x - 16.0) / 11.0
			var dy := (y - 39.0) / 3.5
			if dx * dx + dy * dy < 1:
				img.set_pixel(x, y, Color(0, 0, 0, 0.3))
	for y in range(26, 40):
		for x in range(13, 19):
			var c: Color = W[2] if x < 15 else (W[1] if x > 16 else W[3])
			img.set_pixel(x, y, c)
	img.set_pixel(12, 39, W[1])
	img.set_pixel(19, 39, W[1])
	for y in 32:
		for x in 32:
			var dx := (x - cx) / 14.0
			var dy := (y - cy) / 13.0
			var r := dx * dx + dy * dy
			var wob := (hf(x >> 2, y >> 2, v + 60) - 0.5) * 0.35
			if r + wob < 1.0:
				var lit := -(dx + dy) * 0.5 + (hf(x >> 1, y >> 1, v + 61) - 0.5) * 0.5
				var idx := 2
				if lit > 0.35:
					idx = 4
				elif lit > 0.05:
					idx = 3
				elif lit < -0.45:
					idx = 1
				if r + wob > 0.85:
					idx = maxi(0, idx - 1)
				img.set_pixel(x, y, L[idx])
	for k in 9:
		var x := 6 + hh(v, k, 62) % 18
		var y := 4 + hh(v, k, 63) % 16
		if img.get_pixel(x, y).a > 0 and x + y < 34:
			img.set_pixel(x, y, L[5])
			if x + 1 < 32:
				img.set_pixel(x + 1, y, L[4])
	return img


func bush(v: int) -> Image:
	var img := _blank(16, 14)
	for y in 14:
		for x in 16:
			var dx := (x - 8.0) / 7.5
			var dy := (y - 7.0) / 6.0
			var r := dx * dx + dy * dy + (hf(x >> 1, y >> 1, v + 70) - 0.5) * 0.3
			if r < 1:
				var lit := -(dx + dy) * 0.5
				img.set_pixel(x, y, L[4] if lit > 0.3 else (L[3] if lit > -0.2 else L[2]))
	for x in range(3, 13):
		img.set_pixel(x, 13, Color(0, 0, 0, 0.3))
	return img


func fence_h() -> Image:
	var img := _blank(T, 14)
	for x in T:
		img.set_pixel(x, 4, W[4])
		img.set_pixel(x, 5, W[2])
		img.set_pixel(x, 8, W[4])
		img.set_pixel(x, 9, W[2])
		img.set_pixel(x, 12, Color(0, 0, 0, 0.25))
	for y in range(1, 12):
		img.set_pixel(1, y, W[3])
		img.set_pixel(2, y, W[2])
		img.set_pixel(3, y, W[1])
	return img


func well() -> Image:
	var img := _blank(32, 34)
	# 지붕 기둥
	for y in range(2, 24):
		img.set_pixel(4, y, W[3]); img.set_pixel(5, y, W[1])
		img.set_pixel(26, y, W[3]); img.set_pixel(27, y, W[1])
	for x in range(1, 31):
		for y in range(0, 4):
			img.set_pixel(x, y, W[4] if y == 0 else (W[2] if y < 3 else W[1]))
	# 돌 테두리 (위 타원 + 앞면)
	for y in range(14, 32):
		for x in range(2, 30):
			var dx := (x - 16.0) / 14.0
			var top := 18.0
			var dy := (y - top) / 5.0
			var inside_top := dx * dx + dy * dy < 1
			var front := y >= top and y < 29 and absf(dx) < 1 and (y - top) / 5.0 * (y - top) / 5.0 + dx * dx >= 0
			if inside_top:
				var ddx := (x - 16.0) / 10.0
				var ddy := (y - top) / 3.2
				img.set_pixel(x, y, WA[1] if ddx * ddx + ddy * ddy < 1 else S[4])
			elif front and y > top:
				var row := (y - int(top)) / 3
				var c: Color = S[2] if (x / 4 + row) % 2 == 0 else S[3]
				if (y - int(top)) % 3 == 0:
					c = S[1]
				img.set_pixel(x, y, c)
	for x in range(4, 28):
		img.set_pixel(x, 30, Color(0, 0, 0, 0.3))
	return img


func campfire() -> Image:
	var img := _blank(28, 24)
	for k in 10:
		var a := k / 10.0 * TAU
		var x := int(14 + cos(a) * 11)
		var y := int(17 + sin(a) * 5)
		for oy in range(-1, 2):
			for ox in range(-2, 2):
				img.set_pixel(clampi(x + ox, 0, 27), clampi(y + oy, 0, 23), S[3] if oy < 0 else S[1])
	for x in range(7, 21):
		img.set_pixel(x, 17, W[2]); img.set_pixel(x, 18, W[1])
	var flame := [[14, 6, 0], [13, 8, 0], [15, 9, 0], [12, 11, 1], [16, 11, 1], [14, 10, 2], [13, 13, 2], [15, 13, 2], [14, 15, 3], [12, 14, 3], [16, 15, 3]]
	var fc := [Color.html("#fff2a8"), Color.html("#ffd04a"), Color.html("#ff9a2e"), Color.html("#e8521f")]
	for f in flame:
		for oy in range(0, 3):
			for ox in range(-1, 2):
				var p: Color = fc[mini(3, f[2] + (1 if absi(ox) == 1 else 0))]
				img.set_pixel(f[0] + ox, f[1] + oy, p)
	return img


func barrel() -> Image:
	var img := _blank(12, 16)
	for y in range(2, 15):
		for x in range(1, 11):
			var c: Color = W[3] if x < 4 else (W[2] if x < 8 else W[1])
			if y == 4 or y == 11:
				c = S[1]
			img.set_pixel(x, y, c)
	for x in range(2, 10):
		img.set_pixel(x, 1, W[4])
		img.set_pixel(x, 2, W[2])
	for x in range(1, 11):
		img.set_pixel(x, 15, Color(0, 0, 0, 0.3))
	return img


func crate() -> Image:
	var img := _blank(14, 15)
	for y in range(0, 4):
		for x in range(1, 13):
			img.set_pixel(x, y, W[4] if y == 0 else W[3])
	for y in range(4, 14):
		for x in range(1, 13):
			var c: Color = W[2]
			if x == 1 or x == 12 or y == 4 or y == 13 or x == y - 2 or x == 15 - y:
				c = W[1]
			img.set_pixel(x, y, c)
	for x in range(1, 13):
		img.set_pixel(x, 14, Color(0, 0, 0, 0.3))
	return img


func dummy() -> Image:
	var img := _blank(16, 26)
	for y in range(8, 25):
		img.set_pixel(7, y, W[3]); img.set_pixel(8, y, W[1])
	for x in range(2, 14):
		img.set_pixel(x, 11, W[3]); img.set_pixel(x, 12, W[1])
	var straw := [Color.html("#f0cf6e"), Color.html("#d9b45a"), Color.html("#b8943a")]
	for y in range(9, 19):
		for x in range(4, 12):
			img.set_pixel(x, y, straw[0] if x < 6 else (straw[1] if x < 10 else straw[2]))
	for x in range(4, 12):
		img.set_pixel(x, 13, straw[2])
	for y in range(2, 8):
		for x in range(5, 11):
			if not ((y == 2 or y == 7) and (x == 5 or x == 10)):
				img.set_pixel(x, y, straw[0] if x < 8 else straw[1])
	img.set_pixel(6, 4, W[0]); img.set_pixel(9, 4, W[0])
	for x in range(4, 12):
		img.set_pixel(x, 25, Color(0, 0, 0, 0.3))
	return img


# ================================================================= 타일 세트 한 장
func _sheet() -> Image:
	var tiles: Array = []
	for v in 4:
		tiles.append(grass(v))
	tiles.append(grass(7, 3))
	tiles.append(grass(8, 4))
	for v in 3:
		tiles.append(dirt(v))
	tiles.append(cobble(0))
	tiles.append(cobble(1))
	for m in 16:
		tiles.append(transition(m))
	var cols := 9
	var big: Array = [palisade(), tree(0), tree(1), bush(0), well(), campfire(), barrel(), crate(), dummy(), fence_h()]
	var rows := ceili(tiles.size() / float(cols))
	var w := cols * (T + 2) + 2
	var h := rows * (T + 2) + 2 + 100
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color.html("#1b1714"))
	for k in tiles.size():
		img.blit_rect(tiles[k], Rect2i(0, 0, T, T), Vector2i(2 + (k % cols) * (T + 2), 2 + (k / cols) * (T + 2)))
	var x := 2
	var y := rows * (T + 2) + 4
	for b in big:
		img.blend_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), Vector2i(x, y))
		x += b.get_width() + 3
		if x > w - 30:
			x = 2
			y += 46
	return img


# ================================================================= 마을 스냅샷
const MW := 27
const MH := 15

var _mat := []          # 타일별 바닥: 0 풀, 1 흙, 2 돌


func _set_mat(x: int, y: int, m: int) -> void:
	if x >= 0 and y >= 0 and x < MW and y < MH:
		_mat[y * MW + x] = m


func _get_mat(x: int, y: int) -> int:
	return _mat[clampi(y, 0, MH - 1) * MW + clampi(x, 0, MW - 1)]


func _town() -> Image:
	_mat.resize(MW * MH)
	_mat.fill(0)
	# 길: 북문 → 광장 → 남쪽 / 대장간 / 훈련장
	for y in range(2, MH):
		_set_mat(13, y, 1)
		_set_mat(14, y, 1)
	for x in range(5, 14):
		_set_mat(x, 9, 1)
		_set_mat(x, 10, 1)
	for x in range(14, 21):
		_set_mat(x, 10 + (x - 14) / 3, 1)
		_set_mat(x, 11 + (x - 14) / 3, 1)
	for y in range(6, 11):
		_set_mat(7, y, 1)
		_set_mat(8, y, 1)
	# 돌 광장
	for y in MH:
		for x in MW:
			var dx := (x - 13.5) / 4.6
			var dy := (y - 8.2) / 3.0
			if dx * dx + dy * dy < 1:
				_set_mat(x, y, 2)
	var lw := MW * T
	var lh := MH * T
	var lo := Image.create_empty(lw, lh, false, Image.FORMAT_RGBA8)
	var gt: Array = []
	for v in 4:
		gt.append(grass(v))
	gt.append(grass(7, 3))
	gt.append(grass(8, 4))
	var dt: Array = [dirt(0), dirt(1), dirt(2)]
	var ct: Array = [cobble(0), cobble(1)]
	# 바닥 칠하기: 들쭉날쭉한 경계로 재질 고르기
	var pm := PackedByteArray()
	pm.resize(lw * lh)
	for y in lh:
		for x in lw:
			var jx := x + int(hf(x >> 1, y >> 1, 90) * 6) - 3
			var jy := y + int(hf(y >> 1, x >> 1, 91) * 6) - 3
			pm[y * lw + x] = _get_mat(floori(jx / float(T)), floori(jy / float(T)))
	for y in lh:
		for x in lw:
			var tx := x / T
			var ty := y / T
			var m := pm[y * lw + x]
			var c: Color
			if m == 0:
				var vi := hh(tx, ty, 92) % 10
				var tile: Image = gt[4 + (vi % 2)] if vi >= 8 else gt[vi % 4]
				c = tile.get_pixel(x % T, y % T)
			elif m == 1:
				c = (dt[hh(tx, ty, 93) % 3] as Image).get_pixel(x % T, y % T)
			else:
				c = (ct[hh(tx, ty, 94) % 2] as Image).get_pixel(x % T, y % T)
			lo.set_pixel(x, y, c)
	# 경계선: 풀 가장자리 진한 테두리, 풀 아래 흙 그림자 / 광장 테두리 돌
	for y in range(1, lh - 1):
		for x in range(1, lw - 1):
			var m := pm[y * lw + x]
			var up := pm[(y - 1) * lw + x]
			var dn := pm[(y + 1) * lw + x]
			var lf := pm[y * lw + x - 1]
			var rt := pm[y * lw + x + 1]
			if m == 0 and (dn != 0 or lf != 0 or rt != 0):
				lo.set_pixel(x, y, G[1])
			elif m != 0 and up == 0:
				lo.set_pixel(x, y, D[1] if m == 1 else S[1])
			elif m == 2 and (up == 1 or dn == 1 or lf == 1 or rt == 1):
				lo.set_pixel(x, y, S[4] if up != 2 else S[1])
	# 목책 (위쪽), 북문 자리 비우기
	var pal := palisade()
	for tx in MW:
		if tx >= 12 and tx <= 15:
			continue
		lo.blend_rect(pal, Rect2i(0, 0, T, 40), Vector2i(tx * T, -8))
	# 북문 기둥·아치
	var gx0 := 12 * T + 8
	var gx1 := 16 * T - 8
	for y in range(0, 34):
		for k in 5:
			lo.set_pixel(gx0 - 4 + k, y, W[1 + mini(k, 3)])
			lo.set_pixel(gx1 - 1 + k, y, W[1 + mini(k, 3)])
	for x in range(gx0 - 6, gx1 + 6):
		for y in range(2, 7):
			lo.set_pixel(x, y, W[4] if y == 2 else (W[2] if y < 6 else W[1]))
	# 포털 (북문 안쪽, 빛나는 원)
	for y in range(30, 46):
		for x in range(gx0 + 2, gx1 - 2):
			var dx := (x - (gx0 + gx1) / 2.0) / 22.0
			var dy := (y - 38.0) / 7.0
			var r := dx * dx + dy * dy
			if r < 1:
				var c := Color.html("#ffb067") if r > 0.7 else (Color.html("#ffe0a8") if r > 0.45 else Color.html("#ff8a3a"))
				lo.set_pixel(x, y, lo.get_pixel(x, y).lerp(c, 0.85))
	# 소품 놓기 (y 순서로)
	var props: Array = []
	var tree_pos := [[0, 2], [24, 2], [1, 11], [25, 10], [22, 12], [3, 13], [18, 2], [9, 2]]
	for k in tree_pos.size():
		props.append([tree(k), tree_pos[k][0] * T, tree_pos[k][1] * T - 18])
	for p in [[10, 6], [17, 4], [6, 12], [11, 13], [16, 13], [26, 6]]:
		props.append([bush(p[0] + p[1]), p[0] * T, p[1] * T])
	props.append([well(), 20 * T, 4 * T])
	props.append([barrel(), 10 * T + 4, 7 * T + 4])
	props.append([barrel(), 11 * T, 7 * T + 9])
	props.append([crate(), 9 * T + 2, 8 * T])
	props.append([campfire(), 13 * T + 2, 7 * T + 4])
	# 훈련장 울타리 + 짚인형
	var fh_img := fence_h()
	for tx in range(18, 25):
		props.append([fh_img, tx * T, 9 * T + 2])
		props.append([fh_img, tx * T, 13 * T + 4])
	for p in [[19, 10], [21, 11], [23, 10]]:
		props.append([dummy(), p[0] * T, p[1] * T])
	props.sort_custom(func(p, q): return p[2] + p[0].get_height() < q[2] + q[0].get_height())
	for p in props:
		var im: Image = p[0]
		lo.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(p[1], p[2]))
	# 3배 키우기 + 대장간 그림 얹기
	lo.resize(lw * SC, lh * SC, Image.INTERPOLATE_NEAREST)
	var sm := Image.load_from_file(ProjectSettings.globalize_path("res://art/town/smithy_town.png"))
	if sm:
		sm.convert(Image.FORMAT_RGBA8)
		lo.blend_rect(sm, Rect2i(Vector2i.ZERO, sm.get_size()), Vector2i(20, 64))
	var view := lo.get_region(Rect2i(8, 0, 1280, 720))
	return view


# ================================================================= 마을 2차: 실제 게임 크기 (저해상도 1px = 월드 2px)
## 웹판 마을 좌표(월드 0~1800)를 그대로 써요: 가운데 (900,900), 대장간 (560,500), 포털 (900,300), 훈련장 (600,1240), 시작 (900,1420)
const TW2 := 900
const TH2 := 900


func vn(x: float, y: float, s: float, seed: int) -> float:
	var gx := floorf(x / s)
	var gy := floorf(y / s)
	var fx := x / s - gx
	var fy := y / s - gy
	fx = fx * fx * (3 - 2 * fx)
	fy = fy * fy * (3 - 2 * fy)
	return lerpf(lerpf(hf(int(gx), int(gy), seed), hf(int(gx) + 1, int(gy), seed), fx),
		lerpf(hf(int(gx), int(gy) + 1, seed), hf(int(gx) + 1, int(gy) + 1, seed), fx), fy)


func _seg_d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0, 1)
	return (p - (a + ab * t)).length()


## 바닥 종류: 0 숲(바깥), 1 풀, 2 흙길, 3 돌 광장, 5 꽃밭
func _mat2(x: int, y: int) -> int:
	var wx := x + (vn(x, y, 23, 7) - 0.5) * 14
	var wy := y + (vn(x, y + 300, 23, 8) - 0.5) * 14
	var p := Vector2(wx, wy)
	var dx := (wx - 450.0) / 316.0
	var dy := (wy - 450.0) / 291.0
	var gate := absf(wx - 450) < 40 and wy > 100 and wy < 450
	if dx * dx + dy * dy > 1 and not gate:
		return 0
	# 돌 광장 (둥글게)
	var pd := Vector2((wx - 450) / 96.0, (wy - 455) / 80.0)
	if pd.length() < 1:
		return 3
	# 길: 본길(북문~남쪽 시작점), 대장간·상점·훈련장 갈림길
	var paths := [
		[Vector2(450, 110), Vector2(450, 720), 21.0],
		[Vector2(450, 330), Vector2(300, 290), 14.0],
		[Vector2(450, 330), Vector2(540, 305), 14.0],
		[Vector2(450, 560), Vector2(330, 600), 14.0],
		[Vector2(450, 520), Vector2(615, 618), 12.0],
		[Vector2(540, 455), Vector2(600, 452), 12.0],
		[Vector2(360, 462), Vector2(195, 474), 12.0],
	]
	for s in paths:
		if _seg_d(p, s[0], s[1]) < s[2]:
			return 2
	return 1


## 불규칙한 둥근 자갈 (월드 좌표 보로노이, 칸 7px)
func _cobble_px(x: int, y: int) -> Color:
	var cs := 7.0
	var gx := floori(x / cs)
	var gy := floori(y / cs)
	var b1 := 1e9
	var b2 := 1e9
	var id := 0
	var cen := Vector2.ZERO
	for oy in range(-1, 2):
		for ox in range(-1, 2):
			var cx := gx + ox
			var cy := gy + oy
			var s := Vector2((cx + 0.15 + hf(cx, cy, 31) * 0.7) * cs, (cy + 0.15 + hf(cx, cy, 32) * 0.7) * cs)
			var d := (Vector2(x, y) - s).length()
			if d < b1:
				b2 = b1
				b1 = d
				id = hh(cx, cy, 33)
				cen = s
			elif d < b2:
				b2 = d
	var edge := b2 - b1
	if edge < 1.2:
		return S[1]
	var tone: Color = [S[3], S[4], S[3].lerp(D[4], 0.35), S[3].lerp(S[2], 0.5)][id % 4]
	var rel := Vector2(x, y) - cen
	if edge < 2.2 and rel.y > 0:
		return tone.darkened(0.22)
	if edge < 2.2 and rel.y < 0 and rel.x < 1:
		return tone.lightened(0.18)
	return tone


func stall() -> Image:      # 상점 자리: 줄무늬 차양 노점
	var img := _blank(52, 46)
	for y in range(42, 46):
		for x in range(4, 50):
			img.set_pixel(x, y, Color(0, 0, 0, 0.3))
	for y in range(14, 43):
		for x in [6, 7, 44, 45]:
			img.set_pixel(x, y, W[2] if x % 2 == 0 else W[1])
	for y in range(28, 42):
		for x in range(5, 47):
			var c: Color = W[3] if y == 28 else (W[2] if y < 31 else W[1])
			img.set_pixel(x, y, c)
	for k in 5:                         # 진열된 물건
		var c: Color = [FLW[0], FLW[1], WA[3], FLW[3], FLW[4]][k]
		for yy in range(24, 28):
			for xx in range(10 + k * 7, 15 + k * 7):
				img.set_pixel(xx, yy, c.darkened(0.25) if yy == 27 else c)
	for y in range(2, 16):
		for x in range(0, 52):
			var off := y - 2
			if x < 2 + (13 - off) / 3 or x > 49 - (13 - off) / 3:
				continue
			var stripe := (x / 6) % 2 == 0
			var c: Color = Color.html("#e8545a") if stripe else Color.html("#f6ead2")
			if y > 12:
				c = c.darkened(0.2)
			if y == 2:
				c = c.lightened(0.2)
			img.set_pixel(x, y, c)
	for x in range(0, 52, 6):
		for y in range(16, 18):
			if x + 2 < 52:
				img.set_pixel(x + 2, y, Color.html("#e8545a").darkened(0.2))
	return img


func lamp() -> Image:       # 길가 등불
	var img := _blank(10, 36)
	for y in range(8, 34):
		img.set_pixel(4, y, W[1]); img.set_pixel(5, y, W[0])
	for x in range(2, 8):
		img.set_pixel(x, 34, Color(0, 0, 0, 0.3))
	for y in range(1, 8):
		for x in range(2, 8):
			var c: Color = Color.html("#ffe7a0") if x > 2 and x < 7 and y > 1 and y < 7 else W[0]
			img.set_pixel(x, y, c)
	return img


func flowerbed(v: int) -> Color:
	return FLW[v % FLW.size()]


func sign_board() -> Image:
	var img := _blank(22, 26)
	for y in range(10, 25):
		img.set_pixel(10, y, W[2]); img.set_pixel(11, y, W[1])
	for y in range(2, 12):
		for x in range(1, 21):
			img.set_pixel(x, y, W[4] if y == 2 else (W[3] if y < 10 else W[1]))
	for k in 3:
		for x in range(4, 18 - k * 3):
			img.set_pixel(x, 5 + k * 2, W[1])
	return img


func _town2() -> Array:
	_sample_ground()
	var gt: Array = []
	for v in 4:
		gt.append(grass(v))
	gt.append(grass(7, 2))
	var dt: Array = [dirt(0), dirt(1), dirt(2)]
	var mat := PackedByteArray()
	mat.resize(TW2 * TH2)
	for y in TH2:
		for x in TW2:
			mat[y * TW2 + x] = _mat2(x, y)
	var lo := Image.create_empty(TW2, TH2, false, Image.FORMAT_RGBA8)
	for y in TH2:
		for x in TW2:
			var m := mat[y * TW2 + x]
			var c: Color
			match m:
				0:   # 숲 바닥(나무 밑 그늘)
					var cn := vn(x, y, 7, 40) + (vn(x, y, 3, 44) - 0.5) * 0.35
					c = L[1] if cn < 0.38 else (L[2] if cn < 0.6 else (L[3] if cn < 0.78 else L[4]))
				1, 5:
					var vi := hh(x / T, y / T, 92) % 9
					c = _grass_px(x, y)
					var big := vn(x, y, 60, 41)            # 큰 얼룩: 반복 덮기
					if big > 0.64:
						c = c.lerp(G[4], 0.35)
					elif big < 0.3:
						c = c.lerp(G[2], 0.4)
					if m == 5:
						var h := hh(x / 3, y / 3, 43)
						if h % 4 == 0:
							c = flowerbed(h / 4)
						elif h % 4 == 1:
							c = G[2]
				2:
					c = _dirt_px(x, y)
				3:
					c = _cobble2_px(x, y)
			lo.set_pixel(x, y, c)
	# 경계: 풀 가장자리 진한 테두리, 길 위쪽 그늘, 광장 테두리
	for y in range(1, TH2 - 1):
		for x in range(1, TW2 - 1):
			var m := mat[y * TW2 + x]
			var up := mat[(y - 1) * TW2 + x]
			var dn := mat[(y + 1) * TW2 + x]
			var lf := mat[y * TW2 + x - 1]
			var rt := mat[y * TW2 + x + 1]
			if (m == 1 or m == 5) and (dn == 2 or dn == 3 or lf == 2 or rt == 2 or lf == 3 or rt == 3):
				lo.set_pixel(x, y, G[1])
			elif (m == 2 or m == 3) and (up == 1 or up == 5):
				lo.set_pixel(x, y, D[1] if m == 2 else S[1])
			elif m == 3 and (up == 2 or dn == 2 or lf == 2 or rt == 2):
				lo.set_pixel(x, y, S[2])
	# 소품 목록 [그림, x, y(왼위)] — 아래쪽부터 겹치게 정렬
	var props: Array = []
	var lights: Array = []
	# 숲 테두리: 타원 바깥 둘레에 나무를 촘촘히
	for k in 70:
		var a := k / 70.0 * TAU
		for ring in [1.04, 1.16, 1.3]:
			var tx: float = 450 + cos(a + ring) * 316 * ring + (hf(k, int(ring * 10), 50) - 0.5) * 30
			var ty: float = 450 + sin(a + ring) * 291 * ring + (hf(k, int(ring * 10), 51) - 0.5) * 30
			if absf(tx - 450) < 60 and ty < 300:
				continue
			if sin(a + ring) < -0.55 and ring < 1.1:
				continue                          # 북쪽은 목책
			props.append([tree(k % 5), int(tx) - 16, int(ty) - 40])
	# 북쪽 목책 + 문
	var pal := palisade()
	for px in range(170, 740, 16):
		if absi(px + 8 - 450) < 44:
			continue
		var t := (px + 8 - 450.0) / 316.0
		if absf(t) >= 1:
			continue
		var by := 450 - 291 * sqrt(1 - t * t) * 0.98
		props.append([pal, px, int(by) - 30])
	# 대장간은 큰 그림이라 나중에, 자리만
	props.append([bonfire(), 428, 432])
	lights.append([Vector2(450, 462), Color.html("#ffb050"), 140.0])
	for b in [[330, 490, 0], [560, 520, 1], [520, 210, 2], [380, 690, 3], [740, 470, 4], [250, 520, 5]]:
		props.append([bush(b[2]), b[0], b[1]])
	for t2 in [[690, 660], [210, 360], [725, 600]]:
		props.append([tree(t2[0] % 3), t2[0] - 16, t2[1] - 40])
	# 훈련장 울타리 + 짚인형 (웹판 (540,1220) (650,1210) (600,1290) → /2)
	var fh := fence_h()
	for fx in range(230, 370, 16):
		props.append([fh, fx, 572])
		props.append([fh, fx, 672])
	for d in ([] if _for_game else [[270, 610], [325, 605], [300, 645]]):
		var di := dummy()
		props.append([di, d[0] - 8, d[1] - 24])
	props.sort_custom(func(p, q): return p[2] + p[0].get_height() < q[2] + q[0].get_height())
	for p in props:
		var im: Image = p[0]
		lo.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(p[1], p[2]))
	if not _for_game:
		_portal(lo)
	lights.append([Vector2(450, 150), Color.html("#ffa050"), 90.0])
	_last_lo = lo.duplicate()
	_last_lights = lights.duplicate()
	# 큰 그림(대장간) 얹기 + 여명 빛
	var big := lo.duplicate() as Image
	big.resize(TW2 * 2, TH2 * 2, Image.INTERPOLATE_NEAREST)
	lights.append([Vector2(280, 230), Color.html("#ff8a3a"), 70.0])
	# 제미나이 그림(art/town/gen) — 월드 좌표 발밑 기준, 아래쪽 것이 앞에 오게
	var spr: Array = []                     # [그림, 발밑(월드)]
	spr.append([_gen("../smithy_town"), Vector2(560 - 264 + 261, 500 - 285 + 314)])
	spr.append([_gen("shop"), Vector2(1200, 612)])
	spr.append([_gen("house_blue"), Vector2(1300, 905)])
	spr.append([_gen("house_red"), Vector2(470, 952)])
	spr.append([_gen("well"), Vector2(1375, 1110)])
	spr.append([_gen("cart"), Vector2(1225, 1262)])
	spr.append([_gen("logs"), Vector2(1350, 1228)])
	spr.append([_gen("crates"), Vector2(1100, 1280)])
	spr.append([_gen("barrels"), Vector2(770, 600)])
	spr.append([_gen("board"), Vector2(1035, 668)])
	for pp in [Vector2(1150, 995), Vector2(700, 1085), Vector2(560, 1015)]:
		spr.append([_gen("planter"), pp])
	var lamp_img := _gen("lamp")
	for lp in [Vector2(840, 470), Vector2(960, 780), Vector2(840, 1130), Vector2(960, 1370), Vector2(1110, 650), Vector2(700, 650)]:
		spr.append([lamp_img, lp])
		var lw := lamp_img.get_width()
		var lh := lamp_img.get_height()
		lights.append([Vector2(lp.x - lw / 2.0 + lw * 0.76, lp.y - lh * 0.6) / 2, Color.html("#ffd080"), 55.0])
	# 창문 불빛 (건물 그림의 창 위치 대략)
	for wl in [Vector2(1190, 470), Vector2(1250, 790), Vector2(1360, 790), Vector2(440, 710), Vector2(530, 830)]:
		lights.append([wl / 2, Color.html("#ffc870"), 30.0])
	spr.sort_custom(func(p, q): return p[1].y < q[1].y)
	for s in spr:
		var im: Image = s[0]
		var at: Vector2 = s[1] - Vector2(im.get_width() / 2.0, im.get_height())
		big.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(at))
	return [big, lights]


func _gen(n: String) -> Image:
	var im := Image.load_from_file(ProjectSettings.globalize_path("res://art/town/gen/" + n + ".png"))
	im.convert(Image.FORMAT_RGBA8)
	return im


## 여명(동틀 녘) 빛: 오른쪽 위에서 오는 따뜻한 햇빛 + 그늘은 살짝 보라
func _dawn(img: Image, org: Vector2, lights: Array) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var wp := org + Vector2(x, y)
			var sun := clampf(0.5 + (wp.x - wp.y) / 3600.0, 0, 1)
			var lum := c.get_luminance()
			var warm := Color(1.06, 0.99, 0.88)
			var shade := Color(0.93, 0.9, 1.02)
			var k := warm.lerp(shade, clampf(0.55 - lum, 0, 1) * 0.8)
			c = Color(c.r * k.r, c.g * k.g, c.b * k.b) * (1.0 + sun * 0.14) + Color(0.025, 0.02, 0.0)
			for l in lights:
				var lp: Vector2 = (l[0] as Vector2) * 2
				var d := (wp - lp).length()
				var rr: float = l[2] * 2
				if d < rr:
					var q := 1.0 - d / rr
					c += (l[1] as Color) * q * q * 0.18
			c.a = 1
			img.set_pixel(x, y, c)


func _town_v2() -> void:
	var r := _town2()
	var big: Image = r[0]
	var lights: Array = r[1]
	# 게임 화면 1280×720: 광장 남쪽에 선 모습
	var org := Vector2(900 - 640, 900 - 380)
	var view := big.get_region(Rect2i(Vector2i(org), Vector2i(1280, 720)))
	_put_hero(view, Vector2(640, 470))
	_dawn(view, org, lights)
	view.save_png(out_dir + "/town2_view.png")
	# 마을 전체 지도 (절반 크기)
	var whole := big.duplicate() as Image
	_dawn(whole, Vector2.ZERO, lights)
	whole.resize(900, 900, Image.INTERPOLATE_BILINEAR)
	whole.save_png(out_dir + "/town2_map.png")
	# 1차와 나란히
	var old := Image.load_from_file(out_dir + "/town_snapshot.png")
	if old:
		old.convert(Image.FORMAT_RGBA8)
		var out := Image.create_empty(1280, 400, false, Image.FORMAT_RGBA8)
		out.fill(Color.html("#16120f"))
		old.resize(632, 356, Image.INTERPOLATE_BILINEAR)
		var nw := view.duplicate() as Image
		nw.resize(632, 356, Image.INTERPOLATE_BILINEAR)
		out.blit_rect(old, Rect2i(0, 0, 632, 356), Vector2i(4, 40))
		out.blit_rect(nw, Rect2i(0, 0, 632, 356), Vector2i(644, 40))
		out.save_png(out_dir + "/town_compare.png")


func _put_hero(img: Image, feet: Vector2) -> void:
	var meta: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/h2meta.json")) as Dictionary)["glad"]
	var fr: Array = meta["a"]["dir"][1]
	var tex := Image.load_from_file(ProjectSettings.globalize_path("res://art/heroes/glad.png"))
	tex.convert(Image.FORMAT_RGBA8)
	var K: float = float(meta["s"])
	var src := tex.get_region(Rect2i(int(fr[0]), int(fr[1]), int(fr[2]), int(fr[3])))
	src.resize(maxi(1, int(fr[2] * K)), maxi(1, int(fr[3] * K)), Image.INTERPOLATE_BILINEAR)
	for y in range(int(feet.y + 8), int(feet.y + 24)):
		for x in range(int(feet.x - 22), int(feet.x + 22)):
			var dx := (x - feet.x) / 22.0
			var dy := (y - feet.y - 16) / 8.0
			if dx * dx + dy * dy < 1:
				img.set_pixel(x, y, img.get_pixel(x, y).darkened(0.4))
	img.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(feet + Vector2(-fr[4] * K, 16 - fr[5] * K)))


# ================================================================= 마을 3차: 작게 줄인 마을 (빈터 약 940×860)
## 저해상도 좌표(= 월드 ÷ 2). 빈터 x 215~685, y 240~670, 모서리 둥글게
const C3 := Rect2(215, 240, 470, 430)


func _in_clear(wx: float, wy: float) -> bool:
	var r := 100.0
	var qx := clampf(wx, C3.position.x + r, C3.end.x - r)
	var qy := clampf(wy, C3.position.y + r, C3.end.y - r)
	return Vector2(wx - qx, (wy - qy) * 1.1).length() < r


func _mat3(x: int, y: int) -> int:
	var wx := x + (vn(x, y, 23, 7) - 0.5) * 14
	var wy := y + (vn(x, y + 300, 23, 8) - 0.5) * 14
	var p := Vector2(wx, wy)
	var gate := absf(wx - 450) < 34 and wy > 190 and wy < 300
	if not _in_clear(wx, wy) and not gate:
		return 0
	var pd := Vector2((wx - 450) / 80.0, (wy - 482) / 64.0)
	if pd.length() < 1:
		return 3
	var paths := [
		[Vector2(450, 190), Vector2(450, 700), 18.0],
		[Vector2(450, 400), Vector2(300, 428), 13.0],
		[Vector2(450, 380), Vector2(585, 318), 13.0],
		[Vector2(450, 545), Vector2(330, 585), 13.0],
		[Vector2(490, 520), Vector2(590, 575), 11.0],
	]
	for s in paths:
		if _seg_d(p, s[0], s[1]) < s[2]:
			return 2
	return 1


## 큰 화톳불: 돌 테두리 + 장작 + 큰 불 (모닥불 기도 자리)
func bonfire() -> Image:
	var img := _blank(44, 40)
	for y in range(30, 39):
		for x in range(2, 42):
			var dx := (x - 22.0) / 20.0
			var dy := (y - 33.0) / 5.5
			if dx * dx + dy * dy < 1:
				img.set_pixel(x, y, Color(0, 0, 0, 0.3))
	for k in 14:
		var a := k / 14.0 * TAU
		var sx := int(22 + cos(a) * 16)
		var sy := int(31 + sin(a) * 6)
		for oy in range(-2, 2):
			for ox in range(-2, 3):
				if absi(ox) + absi(oy) < 4:
					img.set_pixel(clampi(sx + ox, 0, 43), clampi(sy + oy, 0, 39), S[4] if oy < -1 else (S[3] if oy < 1 else S[1]))
	for l in [[10, 27, 34, 31], [12, 33, 32, 25]]:
		for k in 24:
			var t := k / 23.0
			var lx := int(lerpf(l[0], l[2], t))
			var ly := int(lerpf(l[1], l[3], t))
			img.set_pixel(lx, ly, W[3]); img.set_pixel(lx, ly + 1, W[1])
	if _for_game:
		return img
	var fc := [Color.html("#fff4b0"), Color.html("#ffd24a"), Color.html("#ff9a2e"), Color.html("#e8521f")]
	for y in 24:
		var t := y / 24.0
		var w := int((1.0 - t * t) * 9) + 1
		for x in range(-w, w + 1):
			var wob := int(sin(y * 0.7 + x) * t * 2.5)
			var ring := int(absf(float(x)) / (w + 0.5) * 3.2 + t * 1.4)
			var px := 22 + x + wob
			var py := 30 - y
			if px >= 0 and px < 44 and py >= 0:
				img.set_pixel(px, py, fc[clampi(ring, 0, 3)])
	return img


## 나무 틀 화단
func planter(w: int) -> Image:
	var img := _blank(w, 16)
	for x in w:
		img.set_pixel(x, 15, Color(0, 0, 0, 0.3))
	for y in range(4, 15):
		for x in w:
			var c: Color = W[3] if y == 4 else (W[2] if y < 6 else (W[1] if y > 11 else D[1]))
			if x == 0 or x == w - 1:
				c = W[1]
			if y >= 6 and y <= 11 and x > 0 and x < w - 1:
				c = W[2] if (x / 5) % 2 == 0 else W[3]
			img.set_pixel(x, y, c)
	for k in w / 2:                       # 꽃과 잎
		var x := 2 + (k * 7 + hh(k, w, 3) % 3) % (w - 4)
		var c: Color = FLW[hh(k, w, 4) % FLW.size()]
		var y := 1 + hh(k, w, 5) % 3
		img.set_pixel(x, y + 2, L[3]); img.set_pixel(x, y + 3, L[2])
		img.set_pixel(x, y, c); img.set_pixel(x - 1, y + 1, c); img.set_pixel(x + 1, y + 1, c); img.set_pixel(x, y + 1, FLW[1] if c != FLW[1] else FLW[4])
		img.set_pixel(x + 2, 4, L[4]); img.set_pixel(x - 2, 4, L[3])
	return img


func _town3() -> Array:
	var gt: Array = []
	for v in 4:
		gt.append(grass(v))
	gt.append(grass(7, 2))
	var dt: Array = [dirt(0), dirt(1), dirt(2)]
	var mat := PackedByteArray()
	mat.resize(TW2 * TH2)
	for y in TH2:
		for x in TW2:
			mat[y * TW2 + x] = _mat3(x, y)
	var lo := Image.create_empty(TW2, TH2, false, Image.FORMAT_RGBA8)
	for y in TH2:
		for x in TW2:
			var m := mat[y * TW2 + x]
			var c: Color
			match m:
				0:
					var cn := vn(x, y, 7, 40) + (vn(x, y, 3, 44) - 0.5) * 0.35
					c = L[1] if cn < 0.38 else (L[2] if cn < 0.6 else (L[3] if cn < 0.78 else L[4]))
				1:
					var vi := hh(x / T, y / T, 92) % 9
					c = (gt[4 if vi == 8 else vi % 4] as Image).get_pixel(x % T, y % T)
					var big := vn(x, y, 60, 41)
					if big > 0.64:
						c = c.lerp(G[4], 0.35)
					elif big < 0.3:
						c = c.lerp(G[2], 0.4)
				2:
					c = (dt[hh(x / T, y / T, 93) % 3] as Image).get_pixel(x % T, y % T)
				3:
					c = _cobble_px(x, y)
			lo.set_pixel(x, y, c)
	for y in range(1, TH2 - 1):
		for x in range(1, TW2 - 1):
			var m := mat[y * TW2 + x]
			var up := mat[(y - 1) * TW2 + x]
			var dn := mat[(y + 1) * TW2 + x]
			var lf := mat[y * TW2 + x - 1]
			var rt := mat[y * TW2 + x + 1]
			if m == 1 and (dn >= 2 or lf >= 2 or rt >= 2):
				lo.set_pixel(x, y, G[1])
			elif m >= 2 and up == 1:
				lo.set_pixel(x, y, D[1] if m == 2 else S[1])
			elif m == 3 and (up == 2 or dn == 2 or lf == 2 or rt == 2):
				lo.set_pixel(x, y, S[2])
			elif m == 1 and up == 0:
				lo.set_pixel(x, y, L[1])        # 숲 그늘
	var props: Array = []
	var lights: Array = []
	# 숲: 빈터 둘레 바깥으로 나무 3겹
	var k := 0
	for ty in range(150, 760, 22):
		for tx in range(120, 790, 24):
			var jx := tx + int((hf(tx, ty, 50) - 0.5) * 16)
			var jy := ty + int((hf(tx, ty, 51) - 0.5) * 14)
			if _in_clear(jx, jy + 10) or _in_clear(jx - 14, jy) or _in_clear(jx + 14, jy):
				continue
			if absf(jx - 450) < 50 and jy < 300:
				continue
			var near := false
			for o in [Vector2(0, 40), Vector2(40, 0), Vector2(-40, 0), Vector2(0, -40), Vector2(0, 70)]:
				if _in_clear(jx + o.x, jy + o.y):
					near = true
			if not near:
				continue
			if jy < 270 and jx > 250 and jx < 700:
				continue                       # 북쪽은 목책
			props.append([tree(k % 5), jx - 16, jy - 40])
			k += 1
	var pal := palisade()
	for px in range(392, 690, 16):
		if absi(px + 8 - 450) < 38:
			continue
		props.append([pal, px, 214])
	props.append([stall(), 560, 262])
	props.append([crate(), 612, 300]); props.append([barrel(), 548, 296])
	props.append([sign_board(), 474, 425])
	props.append([well(), 580, 548])
	props.append([bonfire(), 428, 452])
	lights.append([Vector2(450, 478), Color.html("#ffb050"), 130.0])
	for lp in [[426, 300], [474, 380], [426, 560], [474, 640], [540, 345], [372, 420]]:
		props.append([lamp(), lp[0] - 5, lp[1] - 34])
		lights.append([Vector2(lp[0], lp[1] - 30), Color.html("#ffd080"), 55.0])
	props.append([planter(40), 500, 440])
	props.append([planter(36), 362, 486])
	props.append([planter(32), 500, 600])
	for b in [[240, 500, 0], [640, 470, 1], [620, 620, 2], [235, 640, 3]]:
		props.append([bush(b[2]), b[0], b[1]])
	var fh := fence_h()
	for fx in range(240, 384, 16):
		props.append([fh, fx, 556])
		props.append([fh, fx, 648])
	for d in [[280, 595], [340, 590], [310, 628]]:
		props.append([dummy(), d[0] - 8, d[1] - 24])
	props.sort_custom(func(p, q): return p[2] + p[0].get_height() < q[2] + q[0].get_height())
	for p in props:
		var im: Image = p[0]
		lo.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(p[1], p[2]))
	for y in range(226, 248):
		for x in range(420, 481):
			var dx := (x - 450.0) / 28.0
			var dy := (y - 237.0) / 9.0
			var r := dx * dx + dy * dy
			if r < 1:
				lo.set_pixel(x, y, Color.html("#ffd9a0") if r < 0.35 else (Color.html("#ff9a4a") if r < 0.75 else Color.html("#ffc070")))
	lights.append([Vector2(450, 236), Color.html("#ffa050"), 90.0])
	var big := lo.duplicate() as Image
	big.resize(TW2 * 2, TH2 * 2, Image.INTERPOLATE_NEAREST)
	var sm := Image.load_from_file(ProjectSettings.globalize_path("res://art/town/smithy_town.png"))
	sm.convert(Image.FORMAT_RGBA8)
	big.blend_rect(sm, Rect2i(Vector2i.ZERO, sm.get_size()), Vector2i(580 - 264, 790 - 285))
	lights.append([Vector2(300, 390), Color.html("#ff8a3a"), 70.0])
	return [big, lights]


func _town_v3() -> void:
	var r := _town3()
	var big: Image = r[0]
	var lights: Array = r[1]
	var org := Vector2(900 - 640, 900 - 380)
	var view := big.get_region(Rect2i(Vector2i(org), Vector2i(1280, 720)))
	_put_hero(view, Vector2(640, 1090 - 520))
	_dawn(view, org, lights)
	view.save_png(out_dir + "/town3_view.png")
	var whole := big.get_region(Rect2i(200, 300, 1400, 1300))
	_dawn(whole, Vector2(200, 300), lights)
	whole.resize(700, 650, Image.INTERPOLATE_BILINEAR)
	whole.save_png(out_dir + "/town3_map.png")
	var old := Image.load_from_file(out_dir + "/town2_view.png")
	if old:
		old.convert(Image.FORMAT_RGBA8)
		var out := Image.create_empty(1280, 400, false, Image.FORMAT_RGBA8)
		out.fill(Color.html("#16120f"))
		old.resize(632, 356, Image.INTERPOLATE_BILINEAR)
		var nw := view.duplicate() as Image
		nw.resize(632, 356, Image.INTERPOLATE_BILINEAR)
		out.blit_rect(old, Rect2i(0, 0, 632, 356), Vector2i(4, 40))
		out.blit_rect(nw, Rect2i(0, 0, 632, 356), Vector2i(644, 40))
		out.save_png(out_dir + "/town_compare23.png")


## 집 (쿼터뷰): 지붕(색 v) + 회벽·나무 기둥 + 문 + 불 켜진 창 + 돌 기단 + 그림자. 햇빛은 오른쪽 위
func house(v: int, w := 72, h := 70, shop := false) -> Image:
	var img := _blank(w, h + 4)
	var roofs := [["#7a2a2a", "#a63a34", "#c85a48"], ["#2a4a6a", "#3a6690", "#5a88b4"], ["#3a5a2a", "#4e7a36", "#6e9a4a"], ["#6a3a1a", "#9a5a2a", "#c07a3a"]]
	var rf: Array = P(roofs[v % roofs.size()])
	var pl: Array = P(["#b8a888", "#d8c8a4", "#ece0c0"])
	var wall_top := int(h * 0.5)
	# 그림자
	for x in range(4, w):
		for y in range(h, h + 4):
			img.set_pixel(x, y, Color(0, 0, 0, 0.3 - (y - h) * 0.06))
	# 벽
	for y in range(wall_top, h - 3):
		for x in range(5, w - 5):
			var c: Color = pl[1] if x < w / 2 else pl[2]
			if y > h - 8:
				c = pl[0]
			if x == 5 or x == w - 6 or x == w / 2 or y == wall_top:
				c = W[1] if x != w - 6 else W[2]
			img.set_pixel(x, y, c)
	for y in range(h - 3, h):                  # 돌 기단
		for x in range(4, w - 4):
			img.set_pixel(x, y, S[3] if (x / 4 + y) % 2 == 0 else S[2])
	# 문
	var dx0 := w / 2 - 6
	for y in range(h - 20, h - 3):
		for x in range(dx0, dx0 + 12):
			var c: Color = W[2] if (x - dx0) % 4 != 0 else W[1]
			if x == dx0 or x == dx0 + 11 or y == h - 20:
				c = W[0]
			img.set_pixel(x, y, c)
	img.set_pixel(dx0 + 9, h - 11, Color.html("#e8c060"))
	# 창 (따뜻한 불빛)
	for wx0 in [10, w - 22]:
		for y in range(wall_top + 6, wall_top + 16):
			for x in range(wx0, wx0 + 12):
				var c := Color.html("#ffd890") if y < wall_top + 11 else Color.html("#f0b860")
				if x == wx0 or x == wx0 + 11 or y == wall_top + 6 or y == wall_top + 15 or x == wx0 + 6 or y == wall_top + 11:
					c = W[1]
				img.set_pixel(x, y, c)
		for x in range(wx0 - 1, wx0 + 13):
			img.set_pixel(x, wall_top + 16, W[3])
	# 지붕: 아래가 넓은 사다리꼴, 줄마다 기와
	for y in range(2, wall_top + 3):
		var t := float(y - 2) / (wall_top + 1)
		var inset := int((1.0 - t) * 12)
		for x in range(inset, w - inset):
			var row := (y - 2) / 4
			var c: Color = rf[1] if x < w / 2 else rf[2]
			if (y - 2) % 4 == 3:
				c = rf[0]
			elif (x + row * 3) % 7 == 0:
				c = rf[0].lerp(c, 0.5)
			if y == 2:
				c = rf[2].lightened(0.2)
			if y >= wall_top + 1:
				c = rf[0].darkened(0.2)
			img.set_pixel(x, y, c)
	# 굴뚝
	if v % 2 == 0:
		for y in range(0, 12):
			for x in range(w - 22, w - 15):
				img.set_pixel(x, y, S[3] if x < w - 18 else S[2])
		for x in range(w - 23, w - 14):
			img.set_pixel(x, 0, S[4])
	# 상점 간판 + 차양
	if shop:
		for y in range(wall_top - 2, wall_top + 4):
			for x in range(8, w - 8):
				var stripe := (x / 6) % 2 == 0
				img.set_pixel(x, y, (Color.html("#e8545a") if stripe else Color.html("#f6ead2")).darkened(0.15 if y > wall_top + 1 else 0.0))
		for y in range(wall_top + 18, wall_top + 28):
			for x in range(w - 16, w - 2):
				img.set_pixel(x, y, W[3] if y > wall_top + 18 else W[1])
		for y in range(wall_top + 20, wall_top + 26):          # 금화 그림
			for x in range(w - 12, w - 6):
				if Vector2(x - (w - 9) + 0.5, y - (wall_top + 23) + 0.5).length() < 3:
					img.set_pixel(x, y, Color.html("#f4d35e"))
	return img


static func P(a: Array) -> Array:
	return a.map(func(c): return Color.html(c))


# ================================================================= 바닥: 원본 대장간 그림(art/town/src/smithy_original.webp)에서 뽑은 색·질감
## 풀: 원본 풀밭 조각 3개를 저해상도(월드 ÷ 2 = 원본 × 0.215)로 줄여, 불규칙한 칸마다 다른 조각·다른 위치를 찍어요(이음새가 안 보이게)
## 흙·돌: 원본에서 색만 뽑아 지금 방식(보로노이 자갈, 얼룩 흙)으로 그려요
var _gp: Array = []          # 풀 조각들
var _stone: Array = []       # 돌 색 후보
var _grout := Color()
var _moss := Color()
var _gsampled := false


func _quant(cols: Array, qs: Array) -> Array:
	cols.sort_custom(func(a, b): return a.get_luminance() < b.get_luminance())
	var out := []
	for q in qs:
		out.append(cols[clampi(int(q * (cols.size() - 1)), 0, cols.size() - 1)])
	return out


func _sample_ground() -> void:
	if _gsampled:
		return
	_gsampled = true
	var src := Image.load_from_file(ProjectSettings.globalize_path("res://art/town/src/smithy_original.webp"))
	src.convert(Image.FORMAT_RGBA8)
	var gcols: Array = []
	for r in [Rect2i(320, 800, 140, 140), Rect2i(1830, 420, 70, 140), Rect2i(1860, 600, 130, 100)]:
		var p := src.get_region(r)
		p.resize(maxi(8, int(r.size.x * 0.215)), maxi(8, int(r.size.y * 0.215)), Image.INTERPOLATE_BILINEAR)
		_gp.append(p)
		for y in range(0, r.size.y, 3):
			for x in range(0, r.size.x, 3):
				gcols.append(src.get_pixel(r.position.x + x, r.position.y + y))
	var gq := _quant(gcols, [0.03, 0.15, 0.35, 0.6, 0.85, 0.97])
	for i in 6:
		G[i] = gq[i]
	# 나무 잎·숲 바닥도 같은 풀빛 계열로 (조금 더 짙게)
	for i in 6:
		L[i] = (gq[i] as Color).darkened(0.18 - i * 0.02)
	# 돌바닥
	var cob := Rect2i(690, 795, 520, 100)
	var dcols: Array = []
	var greens: Array = []
	for y in range(0, cob.size.y, 2):
		for x in range(0, cob.size.x, 2):
			var c := src.get_pixel(cob.position.x + x, cob.position.y + y)
			var lum := c.get_luminance()
			if c.g > c.r + 0.03 and c.g > c.b + 0.08:
				greens.append(c)
			elif lum > 0.42:
				_stone.append(c)
			elif lum < 0.26:
				dcols.append(c)
	_grout = _avg(dcols)
	_moss = _avg(greens) if greens.size() > 0 else G[3]
	# 흙: 원본 흙길(주황빛 갈색) 픽셀
	var dirt_cols: Array = []
	for r in [Rect2i(1240, 800, 200, 40), Rect2i(1500, 880, 120, 30), Rect2i(360, 660, 120, 60)]:
		for y in range(0, r.size.y, 2):
			for x in range(0, r.size.x, 2):
				var c := src.get_pixel(r.position.x + x, r.position.y + y)
				if c.r > c.g + 0.06 and c.g > c.b + 0.02:
					dirt_cols.append(c)
	if dirt_cols.size() > 20:
		var dq := _quant(dirt_cols, [0.03, 0.15, 0.35, 0.6, 0.85, 0.97])
		for i in 6:
			D[i] = dq[i]
	print("바닥 색 뽑기: 풀 ", gcols.size(), " / 돌 ", _stone.size(), " / 흙 ", dirt_cols.size())


func _avg(cols: Array) -> Color:
	if cols.is_empty():
		return Color(0.3, 0.25, 0.2)
	var s := Color(0, 0, 0, 0)
	for c in cols:
		s += c
	return s / cols.size()


func _pp(i: int, n: int) -> int:      # 거울처럼 왕복하는 좌표 (조각 끝에서 끊기지 않게)
	var m := posmod(i, n * 2)
	return m if m < n else n * 2 - 1 - m


func _grass_px(x: int, y: int) -> Color:
	# 불규칙한 칸(보로노이, 약 22px) → 칸마다 조각·위치가 달라요
	var cs := 22.0
	var gx := floori(x / cs)
	var gy := floori(y / cs)
	var best := 1e9
	var cid := 0
	for oy in range(-1, 2):
		for ox in range(-1, 2):
			var cx := gx + ox
			var cy := gy + oy
			var s := Vector2((cx + hf(cx, cy, 61)) * cs, (cy + hf(cx, cy, 62)) * cs)
			var d := (Vector2(x, y) - s).length_squared()
			if d < best:
				best = d
				cid = hh(cx, cy, 63)
	var p: Image = _gp[cid % _gp.size()]
	var ox2 := (cid >> 4) % 97
	var oy2 := (cid >> 11) % 89
	var gc := p.get_pixel(_pp(x + ox2, p.get_width()), _pp(y + oy2, p.get_height()))
	if gc.get_luminance() < (G[1] as Color).get_luminance():
		gc = G[2]
	return gc


func _dirt_px(x: int, y: int) -> Color:
	var n := vn(x, y, 5, 71) * 0.6 + vn(x, y, 2, 72) * 0.4
	var c: Color = D[4] if n > 0.45 else D[3]
	if n > 0.72:
		c = D[5]
	elif n < 0.22 or hh(x, y, 74) % 11 == 0:
		c = D[2]
	var h := hh(x / 2, y / 2, 73)
	if h % 53 == 0:
		c = _stone[h % _stone.size()] if _stone.size() > 0 else S[3]
	return c


func _cobble2_px(x: int, y: int) -> Color:
	var cs := 9.0
	var gx := floori(x / cs)
	var gy := floori(y / cs)
	var b1 := 1e9
	var b2 := 1e9
	var id := 0
	var cen := Vector2.ZERO
	for oy in range(-1, 2):
		for ox in range(-1, 2):
			var cx := gx + ox
			var cy := gy + oy
			var s := Vector2((cx + 0.15 + hf(cx, cy, 31) * 0.7) * cs, (cy + 0.15 + hf(cx, cy, 32) * 0.7) * cs)
			var d := (Vector2(x, y) - s) * Vector2(1, 1.15)
			var dl := d.length()
			if dl < b1:
				b2 = b1
				b1 = dl
				id = hh(cx, cy, 33)
				cen = s
			elif dl < b2:
				b2 = dl
	var edge := b2 - b1
	if edge < 1.4:
		return _moss.darkened(0.2) if hh(x, y, 34) % 9 == 0 else _grout
	var tone: Color = _stone[id % _stone.size()] if _stone.size() > 0 else S[3]
	var rel := Vector2(x, y) - cen
	if edge < 2.4 and rel.y > 0:
		return tone.darkened(0.25)
	if edge < 2.4 and rel.y < 0:
		return tone.lightened(0.12)
	if hf(x, y, 35) > 0.93:
		return tone.darkened(0.08)
	return tone


var _for_game := false
var _last_lo: Image
var _last_lights: Array = []


func _portal(lo: Image) -> void:
	for y in range(140, 162):
		for x in range(420, 481):
			var dx := (x - 450.0) / 28.0
			var dy := (y - 151.0) / 9.0
			var r := dx * dx + dy * dy
			if r < 1:
				var c := Color.html("#ffd9a0") if r < 0.35 else (Color.html("#ff9a4a") if r < 0.75 else Color.html("#ffc070"))
				lo.set_pixel(x, y, c)


## 게임용: 바닥·숲·목책·울타리·화톳불 받침만 구운 한 장 (저해상도 900×900 = 월드 1800×1800, 게임에서 2배)
## 건물·소품·짚인형·포털·불꽃은 게임이 따로 그려요
func _bake_game() -> void:
	_for_game = true
	_town2()
	var lo := _last_lo
	_dawn_lo(lo, _last_lights)
	lo.save_png(ProjectSettings.globalize_path("res://art/town/gen/town_ground.png"))
	_for_game = false
	print("게임용 마을 바닥 저장")


func _dawn_lo(img: Image, lights: Array) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var sun := clampf(0.5 + (x - y) / 1800.0, 0, 1)
			var lum := c.get_luminance()
			var k := Color(1.06, 0.99, 0.88).lerp(Color(0.93, 0.9, 1.02), clampf(0.55 - lum, 0, 1) * 0.8)
			c = Color(c.r * k.r, c.g * k.g, c.b * k.b) * (1.0 + sun * 0.14) + Color(0.025, 0.02, 0.0)
			for l in lights:
				var d := (Vector2(x, y) - (l[0] as Vector2)).length()
				var rr: float = l[2]
				if d < rr:
					var q := 1.0 - d / rr
					c += (l[1] as Color) * q * q * 0.18
			c.a = 1
			img.set_pixel(x, y, c)
