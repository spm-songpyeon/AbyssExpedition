extends SceneTree
## 막별 필드 도트 시안: 막마다 바닥 타일 4종 + 벽(절벽) 앞면 + 소품, 그리고 그걸로 꾸민 필드 스냅샷(1280×720, 3배)
## godot --headless --path . --script res://tools/field_tiles.gd -- <저장 폴더>
## 방식: 16px 타일 · 막마다 6단계 팔레트 · 쿼터뷰(위에서 비스듬히) 절벽 앞면 · 소품은 손으로 찍은 작은 그림

const T := 16
const SC := 2
const LW := 640
const LH := 360
const FH := 32          # 절벽 앞면 높이(저해상도 px = 월드 64px)

var out_dir := "."
var th := {}            # 지금 그리는 막의 팔레트


static func hh(x: int, y: int, s: int = 0) -> int:
	var h := (x * 374761393 + y * 668265263 + s * 1442695041) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	return (h ^ (h >> 16)) & 0xFFFFFFFF


static func hf(x: int, y: int, s: int = 0) -> float:
	return hh(x, y, s) / 4294967296.0


static func P(a: Array) -> Array:
	return a.map(func(c): return Color.html(c))


# ---------------------------------------------------------------- 막별 팔레트
func themes() -> Array:
	return [
		{"key": "cave", "name": "1막 · 잿빛 거미굴",
			"fl": P(["#1e1a18", "#2f2925", "#433a33", "#574b41", "#6e6052", "#8c7d6c"]),
			"face": P(["#1a1412", "#2d2420", "#43362f", "#5c4a3f", "#776152"]),
			"top": P(["#0d0b0a", "#171311", "#221c19"]),
			"acc": P(["#4f5a2c", "#6b7a36", "#ff8a3a", "#ffc070"]),      # 이끼, 이끼 밝게, 불씨, 불씨 밝게
			"light": Color.html("#ffb070"), "moss": Color.html("#56602e"), "dark": 0.84, "enemy": "gwar"},
		{"key": "castle", "name": "2막 · 몰락한 왕성",
			"fl": P(["#1d1e26", "#2c2e38", "#3e414d", "#525664", "#6b6f7e", "#8a8e9c"]),
			"face": P(["#1e1b1c", "#352d2c", "#4d413c", "#66574f", "#807064"]),
			"top": P(["#0b0b10", "#14141b", "#1d1d26"]),
			"acc": P(["#5a1820", "#8a2430", "#c8a24a", "#f0d27a"]),      # 융단, 융단 밝게, 금장, 금장 밝게
			"light": Color.html("#9fc0ff"), "moss": Color.html("#4a5440"), "dark": 0.86, "enemy": "skel"},
		{"key": "hell", "name": "3막 · 불꽃 첨탑",
			"fl": P(["#121011", "#1e1a1a", "#2a2423", "#372e2b", "#463a35", "#5a4a42"]),
			"face": P(["#120807", "#21100c", "#341a13", "#4b261b", "#633425"]),
			"top": P(["#080303", "#110606", "#1c0a08"]),
			"acc": P(["#b8321a", "#ff6a1e", "#ffb02e", "#fff0a0"]),      # 용암 단계
			"light": Color.html("#ff7a3a"), "dark": 0.85, "enemy": "imp", "void": true},
		{"key": "desert", "name": "4막 · 황혼 사구",
			"fl": P(["#4a3040", "#6a4248", "#8a5a52", "#a8705c", "#c48a68", "#dca882"]),
			"face": P(["#3a2236", "#58344a", "#7a4a54", "#9a6260", "#b87c6c"]),
			"top": P(["#24162a", "#321e34", "#40283e"]),
			"acc": P(["#e8e0cc", "#b8ac94", "#3c7a48", "#5aa05a"]),      # 뼈, 뼈 그림자, 선인장, 선인장 밝게
			"light": Color.html("#ffb27a"), "dark": 0.76, "enemy": "scorp"},
		{"key": "ice", "name": "5막 · 얼어붙은 미궁",
			"fl": P(["#3a5274", "#5878a0", "#7c9cc4", "#a2bede", "#c6dcf0", "#eef6ff"]),
			"face": P(["#1c2c4a", "#2c4470", "#3f6296", "#5a86bc", "#86b0dc"]),
			"top": P(["#0c1222", "#141c32", "#1e2a46"]),
			"acc": P(["#8ae0ff", "#d0f4ff", "#ffffff", "#5a7aa0"]),      # 얼음 결정
			"light": Color.html("#bfe8ff"), "dark": 0.8, "enemy": "fwolf"},
	]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out_dir = a[0]
	var ts := themes()
	var sheet := Image.create_empty(5 * 118 + 4, 150, false, Image.FORMAT_RGBA8)
	sheet.fill(Color.html("#16120f"))
	for i in ts.size():
		th = ts[i]
		var snap := _snapshot(i)
		snap.save_png(out_dir + "/field2_%d.png" % (i + 1))
		_compare(i, snap)
		_sheet_col(sheet, i)
	sheet.resize(sheet.get_width() * 3, sheet.get_height() * 3, Image.INTERPOLATE_NEAREST)
	sheet.save_png(out_dir + "/field_tileset.png")
	print("저장: ", out_dir)
	quit()


func _blank(w: int, h: int) -> Image:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


func _wpx(img: Image, x: int, y: int, c: Color) -> void:
	img.set_pixel(posmod(x, img.get_width()), posmod(y, img.get_height()), c)


## 타일 안 보로노이(돌 조각) 경계: 0 = 조각 안, 1 = 경계
func _voro(x: int, y: int, v: int, n: int) -> Array:
	var best := 1e9
	var second := 1e9
	var id := 0
	for k in n:
		var sx := hf(v, k, 11) * T
		var sy := hf(v, k, 12) * T
		for oy in [-T, 0, T]:
			for ox in [-T, 0, T]:
				var d := Vector2(x - sx - ox, y - sy - oy).length()
				if d < best:
					second = best
					best = d
					id = k
				elif d < second:
					second = d
	return [second - best < 1.1, id, best]


# ================================================================= 바닥 타일
func floor_tile(v: int) -> Image:
	var fl: Array = th.fl
	var acc: Array = th.acc
	var img := _blank(T, T)
	match th.key:
		"cave":      # 잿빛 흙바닥 + 깨진 돌판 + 자갈 + 이끼
			for y in T:
				for x in T:
					var r := _voro(x, y, v, 4)
					var c: Color = fl[2] if hh(r[1], v, 3) % 3 else fl[3]
					if r[0] and hf(x, y, v) < 0.8:
						c = fl[1]
					elif hf(x >> 1, y >> 1, v + 5) > 0.88:
						c = fl[3]
					img.set_pixel(x, y, c)
			for k in 3:
				var x := hh(v, k, 7) % T
				var y := hh(v, k, 8) % T
				_wpx(img, x, y, fl[5]); _wpx(img, x + 1, y, fl[4]); _wpx(img, x, y + 1, fl[0]); _wpx(img, x + 1, y + 1, fl[1])
			if v % 2 == 1:
				for k in 5:
					_wpx(img, 3 + hh(v, k, 9) % 5, 9 + hh(v, k, 10) % 4, acc[0 if k % 2 else 1])
		"castle":    # 판석 한 장 = 타일 한 칸(월드 32px, 웹판 tile 32), 줄눈, 위쪽 밝게, 가끔 금
			var tone := 2 + hh(v, 0, 20) % 2
			for y in T:
				for x in T:
					var c: Color = fl[tone]
					if x == 0 or y == 0:
						c = fl[1]
					elif y == 1:
						c = fl[tone + 1].lerp(fl[tone], 0.4)
					elif x == T - 1 or y == T - 1:
						c = fl[tone - 1].lerp(fl[tone], 0.4)
					elif hf(x, y, v + 22) > 0.93:
						c = fl[tone].darkened(0.08)
					img.set_pixel(x, y, c)
			if v == 2 or v == 3:
				var cx := 3 + hh(v, 1, 21) % 5
				var cy := 3 + hh(v, 2, 21) % 4
				for k in 7:
					_wpx(img, cx + k, cy + k / 2, fl[1])
		"hell":      # 현무암 육각 조각 + 빛나는 용암 틈
			for y in T:
				for x in T:
					var r := _voro(x, y, v + 30, 5)
					var c: Color = fl[2 + hh(r[1], v, 31) % 2]
					if r[2] < 2.0:
						c = fl[4]
					if r[0]:
						c = fl[0]
					img.set_pixel(x, y, c)
			for y in T:
				for x in T:
					if img.get_pixel(x, y) == acc[1] and hf(x, y, 33) < 0.3:
						img.set_pixel(x, y, acc[2])
		"desert":    # 모래 물결 무늬
			for y in T:
				for x in T:
					var w := posmod(y + int(round(sin((x + v * 5) * 0.4) * 1.5)), 8)
					var c: Color = fl[3]
					if w == 0:
						c = fl[4]
					elif w == 1:
						c = fl[5] if hf(x, y, v) < 0.3 else fl[4]
					elif w == 2:
						c = fl[2]
					if hf(x, y, v + 40) > 0.95:
						c = fl[2]
					img.set_pixel(x, y, c)
			if v == 3:
				_wpx(img, 9, 6, fl[1]); _wpx(img, 10, 6, fl[2]); _wpx(img, 9, 5, fl[5])
		"ice":       # 얼음판: 금 + 대각 광택 + 눈 뭉치
			for y in T:
				for x in T:
					var r := _voro(x, y, v + 50, 3)
					var c: Color = fl[3]
					if r[0] and hf(x, y, v + 52) < 0.7:
						c = fl[2]
					elif posmod(x + y + v * 3, 16) == 0 and hf(x, y, 51) < 0.6:
						c = fl[4]
					img.set_pixel(x, y, c)
			if v == 1:
				for y in range(9, 14):
					for x in range(2, 9):
						var dx := (x - 5.0) / 3.5
						var dy := (y - 11.0) / 2.2
						if dx * dx + dy * dy < 1:
							img.set_pixel(x, y, fl[5] if dy < 0.2 else fl[4])
	return img


## 절벽 앞면 한 줄 (가로 T, 세로 FH): 지층 + 세로 금 + 막별 장식
func face_tile(v: int) -> Image:
	var fc: Array = th.face
	var acc: Array = th.acc
	var img := _blank(T, FH)
	for y in FH:
		for x in T:
			var t := float(y) / FH
			var idx := 4 - int(t * 3.2)
			var c: Color = fc[clampi(idx, 1, 4)]
			match th.key:
				"castle":       # 벽돌
					var row := y / 5
					var off := (row % 2) * 4
					if y % 5 == 0 or (x + off) % 8 == 0:
						c = fc[0]
				"desert":       # 사암 줄무늬
					if (y + int(sin(x * 0.4 + v) * 1.5)) % 6 == 0:
						c = fc[clampi(idx + 1, 1, 4)]
					elif (y + int(sin(x * 0.4 + v) * 1.5)) % 6 == 1:
						c = fc[clampi(idx - 1, 0, 4)]
				"ice":          # 얼음 기둥 결
					if (x + v) % 5 == 0:
						c = fc[clampi(idx + 1, 1, 4)]
					elif (x + v) % 5 == 4:
						c = fc[clampi(idx - 1, 0, 4)]
				_:              # 바위: 큰 덩어리 + 금
					var r := _voro(x, y % T, v + 60, 3)
					if r[0]:
						c = fc[0]
					elif r[2] < 2.5 and y < FH * 0.6:
						c = fc[clampi(idx + 1, 1, 4)]
			img.set_pixel(x, y, c)
	# 막별 장식: 불씨 맥 / 용암 흘러내림 / 고드름
	match th.key:
		"cave":
			if v % 3 == 0:
				var x := 3 + hh(v, 1, 61) % 10
				for y in range(6, 15):
					_px(img, x + (y / 4) % 2, y, acc[2] if y % 3 else acc[3])
		"hell":
			if v % 2 == 0:
				var x := 2 + hh(v, 1, 62) % 12
				for y in range(2, FH):
					_px(img, x, y, acc[1] if y < FH - 4 else acc[2])
					_px(img, x + 1, y, acc[0])
		"ice":
			for k in 3:
				var x := (hh(v, k, 63) % T)
				var l := 2 + hh(v, k, 64) % 5
				for y in l:
					_px(img, x, FH - 6 + y, acc[1] if y < 2 else acc[0])
		"castle":
			if v % 4 == 1:          # 걸린 깃발
				for y in range(3, 17):
					for x in range(5, 11):
						if y > 14 and absi(x - 8) < y - 14:
							continue
						_px(img, x, y, acc[1] if x < 7 else acc[0])
				for x in range(4, 12):
					_px(img, x, 3, acc[2])
	return img


# ================================================================= 소품
func props_for() -> Array:
	match th.key:
		"cave": return [stalag(0), stalag(1), web(), eggs(), bones()]
		"castle": return [pillar(true), pillar(false), rubble(), candle(), bones()]
		"hell": return [brazier(), spikes(), skulls(), spikes(), lavapool()]
		"desert": return [cactus(), obelisk(), pot(), bones(), rubble()]
		"ice": return [crystal(0), crystal(1), snowrock(), deadtree(), crystal(2)]
	return []


func _shadow(img: Image, cx: float, cy: float, rx: float, ry: float) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var dx := (x - cx) / rx
			var dy := (y - cy) / ry
			if dx * dx + dy * dy < 1 and img.get_pixel(x, y).a == 0:
				img.set_pixel(x, y, Color(0, 0, 0, 0.35))


func _cone(img: Image, cx: int, base: int, h: int, w: int, pal: Array) -> void:
	for y in h:
		var half := int(w * float(y + 1) / h)
		for x in range(-half, half + 1):
			var c: Color = pal[3] if x < -half / 3 else (pal[2] if x < half / 2 else pal[1])
			if x == -half or x == half:
				c = pal[0]
			_px(img, cx + x, base - h + y, c)


func stalag(v: int) -> Image:
	var img := _blank(20, 30)
	var pal: Array = [th.face[0], th.face[2], th.face[3], th.face[4]]
	_shadow(img, 10, 27, 9, 2.5)
	_cone(img, 10, 27, 24 - v * 6, 7, pal)
	_cone(img, 4 + v * 10, 28, 10, 3, pal)
	return img


func web() -> Image:
	var img := _blank(30, 24)
	var c := Color(0.92, 0.9, 0.86, 0.75)
	for k in 6:
		var a := k / 6.0 * TAU
		for r in 12:
			_px(img, int(15 + cos(a) * r * 1.2), int(12 + sin(a) * r * 0.9), c)
	for ring in [4, 8, 11]:
		for k in 36:
			var a := k / 36.0 * TAU
			_px(img, int(15 + cos(a) * ring * 1.2), int(12 + sin(a) * ring * 0.9), Color(c, 0.5))
	return img


func eggs() -> Image:
	var img := _blank(22, 16)
	_shadow(img, 11, 13, 10, 2.5)
	for e in [[6, 8, 4], [14, 7, 5], [10, 11, 4]]:
		for y in range(-e[2], e[2] + 1):
			for x in range(-e[2], e[2] + 1):
				if x * x + y * y * 1.3 < e[2] * e[2]:
					var c := Color.html("#e8dcc4") if x + y < -1 else (Color.html("#c9b89c") if x + y < 3 else Color.html("#97856c"))
					_px(img, e[0] + x, e[1] + y, c)
	_px(img, 13, 5, Color.html("#ffffff"))
	return img


func bones() -> Image:
	var img := _blank(20, 12)
	var b: Color = Color.html("#e4dccb")
	var s: Color = Color.html("#a69c88")
	for x in range(3, 16):
		_px(img, x, 6, b); _px(img, x, 7, s)
	for p in [[2, 5], [2, 8], [16, 5], [16, 8]]:
		_px(img, p[0], p[1], b); _px(img, p[0] + 1, p[1], s)
	for y in range(2, 6):
		for x in range(8, 13):
			_px(img, x, y, b if y < 4 else s)
	_px(img, 9, 3, Color.html("#2a2420")); _px(img, 11, 3, Color.html("#2a2420"))
	return img


func pillar(broken: bool) -> Image:
	var img := _blank(18, 40)
	var fl: Array = th.fl
	_shadow(img, 9, 37, 9, 2.5)
	var top := 14 if broken else 2
	for y in range(top, 37):
		for x in range(3, 15):
			var c: Color = fl[4] if x < 6 else (fl[3] if x < 11 else fl[2])
			if x == 3 or x == 14:
				c = fl[1]
			if y == 33 or y == top + 3:
				c = fl[5]
			_px(img, x, y, c)
	if broken:
		for x in range(3, 15):
			for y in range(top - 3, top):
				if hf(x, y, 70) < 0.6 - (top - y) * 0.15:
					_px(img, x, y, fl[3])
	for x in range(1, 17):
		_px(img, x, 34, fl[4]); _px(img, x, 35, fl[3]); _px(img, x, 36, fl[1])
		if not broken:
			_px(img, x, 1, fl[5]); _px(img, x, 2, fl[3])
	return img


func rubble() -> Image:
	var img := _blank(24, 14)
	_shadow(img, 12, 11, 11, 2.5)
	var src: Array = th.fl if th.key == "castle" else th.face
	for s in [[5, 8, 4, 3], [13, 7, 5, 4], [19, 9, 3, 2], [10, 10, 3, 2]]:
		for y in range(-s[3], s[3]):
			for x in range(-s[2], s[2]):
				_px(img, s[0] + x, s[1] + y, src[4] if y < 0 and x < 0 else (src[3] if y < 0 else src[1]))
	return img


func candle() -> Image:
	var img := _blank(12, 30)
	var g: Array = [th.acc[2], th.acc[3]]
	_shadow(img, 6, 28, 5, 1.5)
	for y in range(8, 28):
		_px(img, 5, y, g[1]); _px(img, 6, y, g[0])
	for x in range(2, 10):
		_px(img, x, 27, g[0]); _px(img, x, 8, g[0])
	for cx in [2, 6, 9]:
		for y in range(4, 8):
			_px(img, cx, y, Color.html("#efe6d4"))
		_px(img, cx, 2, Color.html("#ffd860")); _px(img, cx, 3, Color.html("#ff9a3a"))
	return img


func _fire(img: Image, cx: int, by: int, s: float) -> void:
	var fc := [Color.html("#fff2a8"), Color.html("#ffd04a"), Color.html("#ff9a2e"), Color.html("#e8521f")]
	for y in int(12 * s):
		var t := float(y) / (12 * s)
		var w := int((1.0 - t) * 4 * s + 1)
		for x in range(-w, w + 1):
			var ring := int(absf(float(x)) / (w + 0.5) * 3.0 + t * 1.5)
			_px(img, cx + x + int(sin(y * 0.9) * t * 2), by - y, fc[clampi(ring, 0, 3)])


func brazier() -> Image:
	var img := _blank(20, 32)
	_shadow(img, 10, 30, 8, 2)
	var m: Array = [Color.html("#1a1414"), Color.html("#3a302c"), Color.html("#5a4a42")]
	for y in range(18, 30):
		_px(img, 9, y, m[2]); _px(img, 10, y, m[1])
	for x in range(5, 15):
		_px(img, x, 29, m[1])
	for y in range(14, 19):
		for x in range(3 + (y - 14), 17 - (y - 14)):
			_px(img, x, y, m[2] if y == 14 else m[1])
	_fire(img, 10, 14, 1.1)
	return img


func spikes() -> Image:
	var img := _blank(24, 24)
	var pal: Array = [th.face[0], th.face[1], th.face[2], th.face[3]]
	_shadow(img, 12, 21, 11, 2.5)
	_cone(img, 7, 21, 16, 3, pal)
	_cone(img, 15, 22, 20, 4, pal)
	_cone(img, 20, 22, 9, 2, pal)
	for y in range(3, 8):
		_px(img, 15, y, th.acc[1])
	return img


func skulls() -> Image:
	var img := _blank(22, 14)
	_shadow(img, 11, 12, 10, 2)
	var b: Color = Color.html("#d8ccb8")
	var s: Color = Color.html("#988a74")
	for k in [[5, 8], [11, 6], [16, 9]]:
		for y in range(-3, 3):
			for x in range(-3, 3):
				if x * x + y * y < 10:
					_px(img, k[0] + x, k[1] + y, b if x + y < 0 else s)
		_px(img, k[0] - 2, k[1], Color.html("#1a0a08")); _px(img, k[0] + 1, k[1], Color.html("#1a0a08"))
	return img


func lavapool() -> Image:
	var img := _blank(36, 16)
	var a: Array = th.acc
	for y in 16:
		for x in 36:
			var dx := (x - 18.0) / 17.0
			var dy := (y - 8.0) / 7.0
			var r := dx * dx + dy * dy + (hf(x >> 1, y >> 1, 80) - 0.5) * 0.2
			if r < 1:
				var c: Color = a[1]
				if r > 0.8:
					c = th.fl[0]
				elif r > 0.6:
					c = a[0]
				elif hf(x >> 1, y, 81) > 0.8:
					c = a[2]
				elif r < 0.15:
					c = a[3]
				img.set_pixel(x, y, c)
	return img


func cactus() -> Image:
	var img := _blank(20, 32)
	var g: Array = [Color.html("#1e4a2c"), th.acc[2], th.acc[3]]
	_shadow(img, 10, 30, 8, 2)
	for y in range(4, 30):
		for x in range(8, 13):
			_px(img, x, y, g[2] if x < 10 else (g[1] if x < 12 else g[0]))
	for y in range(10, 18):
		_px(img, 4, y, g[1]); _px(img, 5, y, g[0])
	for x in range(4, 8):
		_px(img, x, 17, g[1])
	for y in range(8, 15):
		_px(img, 15, y, g[1]); _px(img, 16, y, g[0])
	for x in range(13, 16):
		_px(img, x, 14, g[1])
	_px(img, 10, 3, Color.html("#ff7aa0"))
	return img


func obelisk() -> Image:
	var img := _blank(16, 40)
	var f: Array = th.face
	_shadow(img, 8, 37, 8, 2.5)
	for y in range(6, 37):
		var w := 4 + (y - 6) / 12
		for x in range(8 - w, 8 + w):
			_px(img, x, y, f[4] if x < 7 else f[2])
	for y in range(1, 6):
		for x in range(8 - (y - 1), 8 + (y - 1)):
			_px(img, x, y, f[4] if x < 8 else f[3])
	for y in [14, 20, 26]:
		_px(img, 6, y, f[0]); _px(img, 8, y, f[0]); _px(img, 7, y + 2, f[0])
	return img


func pot() -> Image:
	var img := _blank(14, 16)
	_shadow(img, 7, 14, 6, 1.5)
	var c: Array = [Color.html("#6a3424"), Color.html("#9a5434"), Color.html("#c27848")]
	for y in range(3, 14):
		var w := int(5 - absf(y - 9) * 0.45)
		for x in range(7 - w, 7 + w):
			_px(img, x, y, c[2] if x < 6 else (c[1] if x < 9 else c[0]))
	for x in range(4, 10):
		_px(img, x, 2, c[2])
	return img


func crystal(v: int, pal: Array = []) -> Image:
	var img := _blank(22, 30)
	var a: Array = th.acc if pal.is_empty() else pal
	_shadow(img, 11, 27, 9, 2)
	for s in [[11, 27, 22 - v * 4, 3], [6, 28, 12, 2], [16, 28, 15 - v * 2, 2]]:
		for y in s[2]:
			var w: int = s[3] if y > 3 else int(s[3] * y / 4.0)
			for x in range(-w, w + 1):
				var c: Color = a[1] if x < 0 else a[0]
				if x == -w:
					c = a[2]
				elif x == w:
					c = a[3]
				_px(img, s[0] + x, s[1] - s[2] + y, c)
	return img


func snowrock() -> Image:
	var img := _blank(26, 18)
	_shadow(img, 13, 15, 12, 2.5)
	var f: Array = th.face
	for y in 16:
		for x in 26:
			var dx := (x - 13.0) / 11.0
			var dy := (y - 9.0) / 6.0
			if dx * dx + dy * dy < 1:
				var c: Color = f[3] if dx + dy < 0 else f[1]
				if dy < -0.2 + sin(x * 0.7) * 0.15:
					c = th.fl[5] if dx < 0.3 else th.fl[4]
				img.set_pixel(x, y, c)
	return img


func deadtree() -> Image:
	var img := _blank(26, 40)
	_shadow(img, 13, 37, 9, 2)
	var c: Array = [Color.html("#2a2830"), Color.html("#4a4654"), Color.html("#6a6676")]
	for y in range(12, 37):
		_px(img, 12, y, c[2]); _px(img, 13, y, c[1]); _px(img, 14, y, c[0])
	for b in [[13, 20, -1, 8], [13, 16, 1, 9], [13, 26, 1, 6], [12, 14, -1, 5]]:
		for k in b[3]:
			_px(img, b[0] + b[2] * k, b[1] - k / 2, c[1])
			if k == b[3] - 1:
				_px(img, b[0] + b[2] * k, b[1] - k / 2 - 1, th.fl[5])
	for x in range(10, 17):
		_px(img, x, 11, th.fl[5])
	return img


# ================================================================= 문서 방식 소품 (fieldDecor 목록)
func gshroom() -> Image:      # 빛나는 버섯 (1막)
	var img := _blank(18, 16)
	_shadow(img, 9, 14, 8, 1.5)
	var cap := [Color.html("#bff6ff"), Color.html("#62d6e8"), Color.html("#2a8aa0")]
	for m in [[5, 10, 3], [11, 7, 4], [14, 12, 2]]:
		for y in range(m[1], 14):
			_px(img, m[0], y, Color.html("#d8e8e0"))
		for x in range(-m[2], m[2] + 1):
			_px(img, m[0] + x, m[1] - 1, cap[1] if x > 0 else cap[0])
			if absi(x) < m[2]:
				_px(img, m[0] + x, m[1] - 2, cap[0])
			_px(img, m[0] + x, m[1], cap[2])
	return img


func pcrys() -> Image:        # 보라 수정 (1막)
	return crystal(1, P(["#8a4ad0", "#d8a8ff", "#f4e4ff", "#4a2480"]))


func statue() -> Image:       # 석상 (2막)
	var img := _blank(20, 44)
	var fl: Array = th.fl
	_shadow(img, 10, 41, 9, 2.5)
	for y in range(32, 41):
		for x in range(2, 18):
			_px(img, x, y, fl[4] if y == 32 else (fl[3] if x < 10 else fl[2]))
	for y in range(10, 32):
		var w := 4 if y > 14 else 3
		for x in range(10 - w, 10 + w):
			_px(img, x, y, fl[4] if x < 9 else fl[2])
	for y in range(3, 10):
		for x in range(7, 13):
			_px(img, x, y, fl[4] if x < 10 else fl[3])
	for y in range(12, 26):
		_px(img, 15, y - 6, fl[3])
	_px(img, 15, 4, fl[5]); _px(img, 15, 5, fl[4])
	return img


func torch() -> Image:        # 벽 횃불
	var img := _blank(10, 22)
	for y in range(10, 22):
		_px(img, 4, y, Color.html("#5a3a22")); _px(img, 5, y, Color.html("#3a2414"))
	_fire(img, 5, 10, 0.7)
	return img


func dune() -> Image:         # 모래 언덕 (4막)
	var img := _blank(40, 14)
	var fl: Array = th.fl
	for y in 14:
		for x in 40:
			var dx := (x - 20.0) / 19.0
			var hgt := (1.0 - dx * dx) * 11.0
			if 13 - y < hgt:
				var lit := x < 20 - (13 - y)
				img.set_pixel(x, y, fl[5] if lit and 13 - y > hgt - 2 else (fl[4] if lit else fl[2]))
	return img


func hearth() -> Image:       # 모닥불 (5막)
	var img := _blank(26, 22)
	_shadow(img, 13, 18, 12, 3)
	for k in 8:
		var a := k / 8.0 * TAU
		var x := int(13 + cos(a) * 9)
		var y := int(16 + sin(a) * 4)
		for oy in 2:
			for ox in 3:
				_px(img, x + ox - 1, y + oy, th.face[3] if oy == 0 else th.face[1])
	for x in range(7, 20):
		_px(img, x, 16, Color.html("#6a4428")); _px(img, x, 17, Color.html("#3a2414"))
	_fire(img, 13, 16, 1.0)
	return img


## 막별 [그림, 가중치, 빛 색(없으면 null), 벽 위 소품?]
func decor_set() -> Array:
	var none = null
	match th.key:
		"cave": return [[stalag(0), 3, none, true], [stalag(1), 2, none, true], [gshroom(), 3, Color.html("#62d6e8"), false],
			[eggs(), 1, none, false], [pcrys(), 1.2, Color.html("#b070ff"), true], [web(), 1, none, true]]
		"castle": return [[rubble(), 4, none, false], [candle(), 1, Color.html("#ffc060"), false], [statue(), 0.6, none, true],
			[pillar(true), 0.6, none, true], [pillar(false), 0.4, none, true]]
		"hell": return [[spikes(), 3, none, true], [brazier(), 1, Color.html("#ff8a3a"), false], [skulls(), 1, none, false]]
		"desert": return [[bones(), 2, none, false], [obelisk(), 1, none, true], [dune(), 2, none, false],
			[brazier(), 0.6, Color.html("#ff9a4a"), false], [pot(), 1, none, false]]
		"ice": return [[crystal(0), 2, Color.html("#8ae0ff"), true], [crystal(1), 1, Color.html("#8ae0ff"), true],
			[snowrock(), 2, none, false], [deadtree(), 1, none, false]]
	return []


# ================================================================= 값 노이즈 (웹판 fvn 과 같은 생각)
func vn(x: float, y: float, s: float, seed: int) -> float:
	var gx := floorf(x / s)
	var gy := floorf(y / s)
	var fx := x / s - gx
	var fy := y / s - gy
	fx = fx * fx * (3 - 2 * fx)
	fy = fy * fy * (3 - 2 * fy)
	var a := hf(int(gx), int(gy), seed)
	var b := hf(int(gx) + 1, int(gy), seed)
	var c := hf(int(gx), int(gy) + 1, seed)
	var d := hf(int(gx) + 1, int(gy) + 1, seed)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


# ================================================================= 필드 스냅샷 (게임 화면 크기 그대로)
## 저해상도 1px = 월드 2px (웹판 fChunk 와 같은 2px 도트). 화면 1280×720 = 월드 1280×720.
## 마스크는 웹판처럼 8px(=저해상도 4px) 칸, 경계는 좌표 흔들기로 구불구불.
func _walkable(x: int, y: int, i: int) -> int:
	var cx := (x >> 2) * 4 + 2
	var cy := (y >> 2) * 4 + 2
	var wa := 60.0 if th.key == "ice" else (90.0 if th.key == "castle" else 160.0)   # 2막은 덜 구불구불(사람이 지은 벽)
	var wx := cx + (vn(cx, cy, 170, 340 + i) - 0.5) * wa * 0.5 + (vn(cx + 250, cy, 45, 90 + i) - 0.5) * 35 * 0.5
	var wy := cy + (vn(cx, cy + 250, 170, 341 + i) - 0.5) * wa * 0.5 + (vn(cx, cy + 250, 45, 91 + i) - 0.5) * 35 * 0.5
	# 큰 방(반지름 월드 600 = 300) 중심은 화면 아래쪽, 오른쪽으로 넓은 통로
	var inside := false
	var dx := (wx - 300.0) / 300.0
	var dy := (wy - 330.0) / 290.0
	if dx * dx + dy * dy < 1:
		inside = true
	var pw := 120.0 if th.key == "hell" else (230.0 if th.key == "desert" else 170.0)
	if wx > 420 and absf(wy - 215.0) < pw * 0.5 + (40 if wx > 560 else 0):
		inside = true
	if wx > 560 and wy > 120:
		inside = true
	if not inside:
		return 0
	# 구멍
	var holes := [[170.0, 250.0, 42.0], [470.0, 300.0, 34.0]]
	if th.key == "hell":
		holes = [[160.0, 265.0, 70.0], [500.0, 300.0, 46.0]]
	if th.key == "ice":
		if absf(wx - 160) < 70 and absf(wy - 262) < 12:
			return 2
		if absf(wx - 470) < 14 and absf(wy - 300) < 50:
			return 2
		return 1
	for h in holes:
		var hx: float = (wx - h[0]) / h[2]
		var hy: float = (wy - h[1]) * 1.2 / h[2]
		if hx * hx + hy * hy < 1:
			return 2
	return 1


func _snapshot(i: int) -> Image:
	var walk := PackedByteArray()
	walk.resize(LW * LH)
	for y in LH:
		for x in LW:
			walk[y * LW + x] = _walkable(x, y, i)
	var img := Image.create_empty(LW, LH, false, Image.FORMAT_RGBA8)
	var ft: Array = []
	for v in 8:
		ft.append(floor_tile(v if v < 4 else v * 7 + 4))
	var fc: Array = [face_tile(0), face_tile(1), face_tile(2), face_tile(3)]
	var fl: Array = th.fl
	var top: Array = th.top
	var lava: bool = th.key == "hell"
	for y in LH:
		for x in LW:
			var m := walk[y * LW + x]
			var c: Color
			if m == 1:
				var tx := x / T
				var ty := y / T
				var vi := hh(tx, ty, 130 + i) % 10
				c = (ft[[0, 4, 5, 6, 7, 0, 4, 1, 2, 3][vi]] as Image).get_pixel(x % T, y % T)
				# 큰 얼룩(이끼/흙) — 타일 반복을 덮어 줌
				var mo := vn(x, y, 75, 150 + i)
				var so := vn(x, y, 95, 190 + i)
				if th.has("moss") and mo > 0.6:
					c = c.lerp(th.moss, clampf((mo - 0.6) * 3, 0, 0.55))
				if so < 0.28:
					c = c.darkened((0.28 - so) * 0.9)
				# 드문 균열 (지옥은 용암)
				if absf(vn(x, y, 26 if lava else 17, 34 + i) - 0.5) < (0.005 if lava else 0.012) and th.key != "desert":
					c = th.acc[1] if lava else c.darkened(0.45)
				# 벽 그림자
				var sh := 0.0
				for k in range(1, 4):
					if y - k * 4 >= 0 and walk[(y - k * 4) * LW + x] != 1:
						sh = maxf(sh, (4.0 - k) / 3.0)
				c = c.darkened(0.42 * sh)
			else:
				# 아래로 FH 안에 바닥이 있으면 절벽 앞면
				var k := -1
				for d in range(1, FH + 1):
					if y + d < LH and walk[(y + d) * LW + x] == 1:
						k = d
						break
				if m == 2 and lava:
					var n := vn(x, y, 9, 400)
					c = th.acc[1] if n > 0.45 else (th.acc[2] if n > 0.3 else th.acc[0])
					if n > 0.72:
						c = th.acc[3]
					# 가장자리 굳은 껍질
					for o in [Vector2i(-3, 0), Vector2i(3, 0), Vector2i(0, -3), Vector2i(0, 3)]:
						var q: Vector2i = Vector2i(x, y) + o
						if q.x >= 0 and q.y >= 0 and q.x < LW and q.y < LH and walk[q.y * LW + q.x] == 1:
							c = th.fl[0] if hf(x, y, 401) < 0.7 else th.acc[0]
				elif m == 2 and th.key == "ice":
					c = th.top[0].lerp(th.face[1], clampf(1.0 - float(k if k > 0 else FH) / FH, 0, 1) * 0.6)
				elif k > 0:
					var ftile: Image = fc[hh(x / T, 0, 120 + i) % 4]
					c = ftile.get_pixel(x % T, FH - k)
					if FH - k < 2:
						c = th.face[4].lightened(0.2)      # 위 테두리
					elif k <= 2:
						c = c.darkened(0.3)                 # 바닥과 만나는 그늘
				else:
					if th.get("void", false):
						c = top[0] if vn(x, y, 30, 7) < 0.7 else top[1]
						if hf(x, y, 8) > 0.996:
							c = th.acc[1]
					else:
						# 높은 지대: 바닥색을 어둡게 + 울퉁불퉁 + 이끼
						var base: Color = fl[2].darkened(0.25)
						var bump := vn(x, y, 11, 22 + i)
						c = base.darkened(0.25) if bump < 0.35 else (base.lightened(0.08) if bump > 0.7 else base)
						if th.has("moss") and vn(x, y, 60, 151 + i) > 0.62:
							c = c.lerp(th.moss.darkened(0.3), 0.5)
						if th.key == "desert" and posmod(y + int(sin(x * 0.12) * 3), 7) == 0:
							c = c.lightened(0.1)
					# 바닥과 맞닿은 옆 테두리
					var near := false
					for o in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]:
						var q: Vector2i = Vector2i(x, y) + o
						if q.x >= 0 and q.y >= 0 and q.x < LW and q.y < LH and walk[q.y * LW + q.x] == 1:
							near = true
					if near:
						c = th.face[4]
			img.set_pixel(x, y, c)
	# 2막: 왕좌 쪽으로 이어지는 융단
	if th.key == "castle":
		for y in range(190, 238):
			for x in range(250, LW):
				if walk[y * LW + x] == 1 and (y - 4 < 0 or walk[(y - 4) * LW + x] == 1):
					var c: Color = th.acc[0]
					if y < 192 or y > 235:
						c = th.acc[2]
					elif y < 194 or y > 233:
						c = th.acc[0].darkened(0.3)
					elif posmod(x - y, 12) == 0:
						c = th.acc[0].darkened(0.15)
					img.set_pixel(x, y, c)
	# 소품: 85px(월드 170) 격자, 바닥 45% / 벽 가장자리 55%
	var ds := decor_set()
	var tw := 0.0
	for e in ds:
		tw += e[1]
	var list: Array = []
	var lights: Array = []
	for gy in range(0, LH, 85):
		for gx in range(0, LW, 85):
			var px := gx + int(hf(gx, gy, 500 + i) * 80)
			var py := gy + int(hf(gx, gy, 501 + i) * 80)
			if px >= LW or py >= LH or absi(px - 320) < 50 and absi(py - 200) < 50:
				continue
			var m := walk[py * LW + px]
			var edge := m == 0 and py + 30 < LH and walk[mini(py + 30, LH - 1) * LW + px] == 1
			if m == 1 and hf(gx, gy, 502 + i) < 0.55 or edge and hf(gx, gy, 503 + i) < 0.7:
				var r := hf(gx, gy, 504 + i) * tw
				var pick: Array = ds[0]
				for e in ds:
					r -= e[1]
					if r <= 0:
						pick = e
						break
				if edge and not pick[3]:
					continue
				var im: Image = pick[0]
				list.append([im, px - im.get_width() / 2, py - im.get_height()])
				if pick[2] != null:
					lights.append([Vector2(px, py - im.get_height() * 0.5), pick[2]])
	# 벽 횃불 (2막·4막 없음 → 2막만)
	if th.key == "castle":
		for tx in [120, 230]:
			for y in range(LH):
				if walk[y * LW + tx] == 1:
					list.append([torch(), tx - 5, y - 26])
					lights.append([Vector2(tx, y - 20), Color.html("#ffb050")])
					break
	if th.key == "ice":
		list.append([hearth(), 400, 150])
		lights.append([Vector2(413, 160), Color.html("#ffa040")])
	if lava:
		for y in range(0, LH, 3):
			for x in range(0, LW, 3):
				if walk[y * LW + x] == 2 and hf(x, y, 77) < 0.008:
					lights.append([Vector2(x, y), Color.html("#ff6a20")])
	list.sort_custom(func(p, q): return p[2] + p[0].get_height() < q[2] + q[0].get_height())
	for p in list:
		img.blend_rect(p[0], Rect2i(Vector2i.ZERO, p[0].get_size()), Vector2i(p[1], p[2]))
	# 화면 크기로 (2배) 키우고 캐릭터·적 얹기
	img.resize(LW * 2, LH * 2, Image.INTERPOLATE_NEAREST)
	_put_hero(img, Vector2(640, 400))
	_put_enemy(img, th.enemy, Vector2(900, 330), 2)
	_put_enemy(img, th.enemy, Vector2(1010, 420), 3)
	_put_enemy(img, th.enemy, Vector2(420, 520), 1)
	# 어둠 + 빛 (막 dark 값, 플레이어 빛, 소품 빛)
	var amb: float = 1.0 - th.dark * 0.72
	var W2 := img.get_width()
	var H2 := img.get_height()
	for y in H2:
		for x in W2:
			var p := Vector2(x, y)
			var dp := (p - Vector2(640, 380)) * Vector2(1, 1.15)
			var L := clampf(1.0 - dp.length() / 560.0, 0, 1)
			L = L * L * (3 - 2 * L)
			var add := Color(0, 0, 0)
			for l in lights:
				var dd := (p - (l[0] as Vector2) * 2).length()
				if dd < 150:
					var k := (1.0 - dd / 150.0)
					add += (l[1] as Color) * k * k * 0.45
			var c := img.get_pixel(x, y)
			var b := amb + (1.0 - amb) * L
			c = Color(c.r * b + add.r * 0.6, c.g * b + add.g * 0.6, c.b * b + add.b * 0.6)
			img.set_pixel(x, y, c)
	return img


var _h2: Dictionary = {}
var _es: Dictionary = {}


func _put_hero(img: Image, feet: Vector2) -> void:
	if _h2.is_empty():
		_h2 = JSON.parse_string(FileAccess.get_file_as_string("res://data/h2meta.json"))
	var meta: Dictionary = _h2["glad"]
	var fr: Array = meta["a"]["dir"][1]
	var tex := Image.load_from_file(ProjectSettings.globalize_path("res://art/heroes/glad.png"))
	tex.convert(Image.FORMAT_RGBA8)
	var K: float = float(meta["s"])
	var src := tex.get_region(Rect2i(int(fr[0]), int(fr[1]), int(fr[2]), int(fr[3])))
	src.resize(maxi(1, int(fr[2] * K)), maxi(1, int(fr[3] * K)), Image.INTERPOLATE_BILINEAR)
	_feet_shadow(img, feet + Vector2(0, 16), 22)
	img.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(feet + Vector2(-fr[4] * K, 16 - fr[5] * K)))


func _put_enemy(img: Image, key: String, feet: Vector2, d: int) -> void:
	if _es.is_empty():
		_es = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemy_sprites.json"))
	var cfg: Dictionary = _es.get(key, {})
	if cfg.is_empty():
		return
	var tex := Image.load_from_file(ProjectSettings.globalize_path(cfg["src"]))
	tex.convert(Image.FORMAT_RGBA8)
	var fw := tex.get_width() / 8
	var fhh := tex.get_height()
	var sc: float = float(cfg["sc"])
	var src := tex.get_region(Rect2i(d * fw, 0, fw, fhh))
	src.resize(int(fw * sc), int(fhh * sc), Image.INTERPOLATE_BILINEAR)
	_feet_shadow(img, feet, fw * sc * 0.36)
	img.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(feet + Vector2(-fw * sc / 2, -fhh * sc)))


func _feet_shadow(img: Image, p: Vector2, r: float) -> void:
	for y in range(int(p.y - r * 0.4), int(p.y + r * 0.4) + 1):
		for x in range(int(p.x - r), int(p.x + r) + 1):
			var dx := (x - p.x) / r
			var dy := (y - p.y) / (r * 0.36)
			if dx * dx + dy * dy < 1 and x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
				img.set_pixel(x, y, img.get_pixel(x, y).darkened(0.45))


## 타일 세트 한 열: 바닥 4 + 벽 4 + 소품
func _sheet_col(sheet: Image, i: int) -> void:
	var x0 := 4 + i * 118
	for v in 4:
		sheet.blit_rect(floor_tile(v), Rect2i(0, 0, T, T), Vector2i(x0 + v * 18, 4))
	for v in 4:
		sheet.blit_rect(face_tile(v), Rect2i(0, 0, T, FH), Vector2i(x0 + v * 18, 24))
	var px := x0
	var py := 62
	for im in props_for():
		if px + im.get_width() > x0 + 114:
			px = x0
			py += 40
		sheet.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(px, py))
		px += im.get_width() + 2


## 전(1차 시안) / 후(문서 방식 + 실제 크기) 나란히
func _compare(i: int, snap: Image) -> void:
	var old := Image.load_from_file(out_dir + "/field_%d.png" % (i + 1))
	if old == null:
		return
	old.convert(Image.FORMAT_RGBA8)
	var out := Image.create_empty(1280, 400, false, Image.FORMAT_RGBA8)
	out.fill(Color.html("#16120f"))
	old.resize(632, 356, Image.INTERPOLATE_BILINEAR)
	var nw := snap.duplicate() as Image
	nw.resize(632, 356, Image.INTERPOLATE_BILINEAR)
	out.blit_rect(old, Rect2i(0, 0, 632, 356), Vector2i(4, 40))
	out.blit_rect(nw, Rect2i(0, 0, 632, 356), Vector2i(644, 40))
	out.save_png(out_dir + "/compare_%d.png" % (i + 1))
