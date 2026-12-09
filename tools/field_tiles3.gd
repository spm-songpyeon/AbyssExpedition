extends "res://tools/field_tiles.gd"
## 3차 시안: 막 이름에 맞는 '시그니처' 요소 + 막마다 다른 지형 모양
## godot --headless --path . --script res://tools/field_tiles3.gd -- <저장 폴더>
## 결과: field3_N.png(막별), layer_1~5.png(2막 레이어 분해), board_N.png(지금 게임 / 2차 / 3차 비교)
##  1막 잿빛 거미굴 : 잿빛 바닥 · 벽에 늘어진 거미줄 · 바닥 가로지르는 줄 · 고치 · 초록빛 알
##  2막 몰락한 왕성 : 반듯한 방(사람이 지은 곳) · 기둥 줄 · 아치 창 + 달빛 · 찢어진 융단 · 빠진 판석 · 왕좌
##  3막 불꽃 첨탑   : 허공에 뜬 원형 흑요석 단 · 아래로 떨어지는 옆면 + 불빛 · 먼 첨탑 그림자 · 사슬 · 화로 원
##  4막 황혼 사구   : 낮은 해 → 긴 그림자 · 모래에 반쯤 묻힌 옛 길 · 모래 언덕 벽 · 노을→보라 빛
##  5막 얼어붙은 미궁: 곧은 통로(미로) · 얼음 벽돌 벽 + 눈 덮인 윗면 · 벽 속 얼어붙은 그림자 · 벽 밑 눈더미

var stage := 5                  # 레이어 분해용: 1 바닥 · 2 바닥 변화 · 3 벽 · 4 소품·캐릭터 · 5 빛
var walk := PackedByteArray()
var windows: Array = []         # 2막 창 Vector2(x, 바닥 시작 y)
var webmode := false            # true = 웹판 지형(_walkable) 그대로, 겉모습만 막 특징


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out_dir = a[0]
	var ts := themes3()
	var only4 := a.size() > 1 and a[1] == "web"
	for i in ts.size():
		th = ts[i]
		stage = 5
		if not only4:
			webmode = false
			var snap := _snap3(i)
			snap.save_png(out_dir + "/field3_%d.png" % (i + 1))
			_board(i, snap)
		# 4차: 웹판 지형 그대로 + 막 특징만
		webmode = true
		var s4 := _snap3(i)
		s4.save_png(out_dir + "/field4_%d.png" % (i + 1))
		_board4(i, s4)
	if only4:
		quit()
		return
	webmode = false
	th = ts[1]
	var strip := Image.create_empty(5 * 388 + 4, 226, false, Image.FORMAT_RGBA8)
	strip.fill(Color.html("#16120f"))
	for s in range(1, 6):
		stage = s
		var im := _snap3(1)
		im.save_png(out_dir + "/layer_%d.png" % s)
		im.resize(384, 216, Image.INTERPOLATE_BILINEAR)
		strip.blit_rect(im, Rect2i(0, 0, 384, 216), Vector2i(4 + (s - 1) * 388, 5))
	strip.save_png(out_dir + "/layers.png")
	print("저장: ", out_dir)
	quit()


func themes3() -> Array:
	var ts := themes()
	# 1막: 이름이 '잿빛' → 갈색 흙 대신 회색 재 바닥, 이끼 대신 병든 잿빛 녹색
	ts[0].fl = P(["#1b1b1d", "#29282a", "#393738", "#4b4847", "#615d59", "#7f7a74"])
	ts[0].face = P(["#141315", "#232124", "#353234", "#4a4645", "#625d59"])
	ts[0].moss = Color.html("#3e4236")
	ts[0].light = Color.html("#d8d0c0")
	# 4막: 해 지는 쪽(왼쪽 위)이 밝게
	ts[3].dark = 0.7
	return ts


func _in(x: float, y: float, x0: float, y0: float, x1: float, y1: float, j: float) -> bool:
	return x > x0 + j and x < x1 - j and y > y0 + j and y < y1 - j


## 0 벽/허공 · 1 바닥 · 2 구멍(용암·틈·무너진 바닥)
func _walk3(x: int, y: int, i: int) -> int:
	var cx := float((x >> 2) * 4 + 2)
	var cy := float((y >> 2) * 4 + 2)
	if webmode:
		# 웹판 생성 방식 그대로. 구멍은 웹판처럼: 지옥 = 용암, 얼음 = 틈, 나머지 = 바위(벽)
		var m := _walkable(x, y, i)
		if m == 2 and th.key != "hell" and th.key != "ice":
			return 0
		return m
	match th.key:
		"castle":   # 사람이 지은 곳 → 반듯한 방. 가장자리만 살짝 무너짐
			var j := (vn(cx, cy, 24, 600) - 0.5) * 8.0
			if _in(cx, cy, 60, 120, 420, 338, j) or _in(cx, cy, 400, 172, 660, 258, j) or _in(cx, cy, 175, 28, 305, 130, j):
				if _in(cx, cy, 95, 250, 165, 305, 0) and vn(cx, cy, 12, 601) < 0.7:
					return 2
				return 1
			return 0
		"hell":     # 허공에 뜬 원형 단 2개 + 다리
			var r1 := Vector2((cx - 285.0) / 220.0, (cy - 232.0) / 140.0).length_squared() + (vn(cx, cy, 30, 610) - 0.5) * 0.1
			var r2 := Vector2((cx - 585.0) / 92.0, (cy - 105.0) / 64.0).length_squared() + (vn(cx, cy, 30, 611) - 0.5) * 0.1
			var on_bridge := cx > 470 and cx < 560 and absf(cy - (205.0 - (cx - 470.0) * 0.9)) < 16
			return 1 if r1 < 1 or r2 < 1 or on_bridge else 0
		"ice":      # 미로: 곧은 통로, 직각, 막다른 길
			var hw := 24.0
			var ok := false
			for vx in [70.0, 575.0]:
				if absf(cx - vx) < hw and cy > 50 and cy < 335:
					ok = true
			if absf(cx - 330) < hw and cy > 50 and cy < 160:
				ok = true
			if absf(cx - 200) < hw and cy > 290:
				ok = true                                   # 아래로 빠지는 막다른 길
			for hy in [75.0, 305.0]:
				if absf(cy - hy) < hw and cx > 45 and cx < 600:
					ok = true
			if absf(cy - 200) < hw and (cx < 240 or cx > 420) and cx > 45 and cx < 600:
				ok = true
			if _in(cx, cy, 225, 140, 435, 262, 0):
				ok = true                                   # 가운데 기둥 방
			if not ok:
				return 0
			if absf(cy - 305) < 20 and absf(cx - 420) < 6:
				return 2                                    # 얼음 틈
			if absf(cx - 575) < 20 and absf(cy - 140) < 5:
				return 2
			return 1
	return _walkable(x, y, i)


func _wv(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= LW or y >= LH:
		return 0
	return walk[y * LW + x]


func _snap3(i: int) -> Image:
	walk.resize(LW * LH)
	for y in LH:
		for x in LW:
			walk[y * LW + x] = _walk3(x, y, i)
	windows.clear()
	var img := Image.create_empty(LW, LH, false, Image.FORMAT_RGBA8)
	var ft: Array = []
	for v in 8:
		ft.append(floor_tile(v if v < 4 else v * 7 + 4))
	var fc: Array = [face_tile(0), face_tile(1), face_tile(2), face_tile(3)]
	for y in LH:
		for x in LW:
			var m := walk[y * LW + x]
			img.set_pixel(x, y, _floor_px(x, y, i, ft) if m == 1 else _wall_px(x, y, i, m, fc))
	if stage >= 2:
		_sig_floor(img, i)
	if stage >= 3:
		_sig_back(img, i)
	var lights: Array = []
	if stage >= 4:
		lights = _props(img, i)
	img.resize(LW * 2, LH * 2, Image.INTERPOLATE_NEAREST)
	if stage >= 4:
		_put_hero(img, Vector2(640, 400))
		var ep := [Vector2(900, 330), Vector2(1010, 420), Vector2(420, 520)]
		for k in 3:
			_put_enemy(img, th.enemy, _near_walk(ep[k]), [2, 3, 1][k])
	if stage >= 5:
		_light(img, lights)
	return img


func _near_walk(p: Vector2) -> Vector2:
	var q := Vector2i(p / 2)
	for r in range(0, 120, 4):
		for oy in range(-r, r + 1, 4):
			for ox in range(-r, r + 1, 4):
				if _wv(q.x + ox, q.y + oy) == 1 and _wv(q.x + ox, q.y + oy - 12) == 1:
					return Vector2(q.x + ox, q.y + oy) * 2
	return p


# ---------------------------------------------------------------- 바닥 한 점
func _floor_px(x: int, y: int, i: int, ft: Array) -> Color:
	var fl: Array = th.fl
	var c: Color
	if stage < 2:
		return (ft[0] as Image).get_pixel(x % T, y % T)
	var vi := hh(x / T, y / T, 130 + i) % 10
	c = (ft[[0, 4, 5, 6, 7, 0, 4, 1, 2, 3][vi]] as Image).get_pixel(x % T, y % T)
	match th.key:
		"cave":     # 재가 내려앉은 점
			if hf(x, y, 700) > 0.986:
				c = fl[5]
			elif hf(x >> 1, y >> 1, 701) > 0.97:
				c = fl[4]
		"castle":   # 빠진 판석: 흙 + 자갈
			if hf(x / T, y / T, 702) < 0.07:
				c = Color.html("#2e2622") if hf(x, y, 703) < 0.8 else Color.html("#4a3f36")
				if x % T == 0 or y % T == 0:
					c = fl[1]
		"hell" when webmode:   # 웹판 지형: 흑요석 벽돌을 곧게 깐 바닥 + 가끔 빛나는 이음매
			var row := y / 7
			var bx := posmod(x + (row % 2) * 7, 14)
			c = fl[2 + hh((x + (row % 2) * 7) / 14, row, 704) % 2]
			if y % 7 == 0 or bx == 0:
				c = fl[0]
				if hf((x + (row % 2) * 7) / 14, row, 705) < 0.06:
					c = th.acc[1]
			elif y % 7 == 1:
				c = fl[4]
		"hell":     # 흑요석 벽돌을 동심원으로 깐 단 (사람이 만든 첨탑 바닥)
			var ctr := Vector2(285, 232) if x < 470 else Vector2(585, 105)
			var d := Vector2(x - ctr.x, (y - ctr.y) * 1.55)
			var r := d.length()
			var band := int(r / 10.0)
			var seg := (atan2(d.y, d.x) + PI) * r / 15.0 + band * 0.5
			var fr := r / 10.0 - band
			var fs := seg - floorf(seg)
			c = fl[2 + hh(band, int(seg), 704) % 2]
			if fr < 0.14 or fs < 0.07:
				c = fl[0]
				if hf(band, int(seg), 705) < 0.05:
					c = th.acc[1]                      # 가끔 빛나는 이음매
			elif fr < 0.3:
				c = fl[4]                              # 벽돌 윗면 빛
			if x > 470 and x < 562 and absf(y - (205.0 - (x - 470.0) * 0.9)) < 16:
				c = fl[3] if (x + int(y * 0.9)) % 8 else fl[0]   # 다리 널
		"ice":      # 바닥은 조용하게: 금 대부분 지우기
			if c == fl[2] and hf(x, y, 706) < 0.7:
				c = fl[3]
	var mo := vn(x, y, 75, 150 + i)
	var so := vn(x, y, 95, 190 + i)
	if th.has("moss") and mo > 0.62 and th.key != "hell":
		c = c.lerp(th.moss, clampf((mo - 0.62) * 3, 0, 0.5))
	if so < 0.28:
		c = c.darkened((0.28 - so) * 0.9)
	if th.key == "cave" or th.key == "castle":
		if absf(vn(x, y, 17, 34 + i) - 0.5) < 0.012:
			c = c.darkened(0.45)
	if stage >= 3:
		var sh := 0.0
		for k in range(1, 4):
			var w := _wv(x, y - k * 4)
			if w == 0 and not th.get("void", false):
				sh = maxf(sh, (4.0 - k) / 3.0)
		c = c.darkened(0.42 * sh)
	return c


# ---------------------------------------------------------------- 벽 / 허공 한 점
func _wall_px(x: int, y: int, i: int, m: int, fc: Array) -> Color:
	if stage < 3:
		return Color.html("#0a0a0c")
	var fl: Array = th.fl
	var face: Array = th.face
	var top: Array = th.top
	var acc: Array = th.acc
	var k := -1     # 아래쪽 바닥까지 거리 → 솟은 벽 앞면
	for d in range(1, FH + 1):
		if _wv(x, y + d) == 1:
			k = d
			break
	var u := -1     # 위쪽 바닥까지 거리 → 떨어지는 옆면(뜬 단·구멍)
	for d in range(1, FH + 1):
		if _wv(x, y - d) == 1:
			u = d
			break
	# 허공(3막) · 무너진 바닥(2막) · 얼음 틈(5막): 떨어지는 면
	if th.get("void", false) or m == 2:
		if m == 2 and th.key == "ice":
			return top[0].lerp(face[1], clampf(1.0 - float(u if u > 0 else FH) / FH, 0, 1) * 0.6)
		if u > 0:
			var r := FH - u
			var c: Color = (fc[hh(x / T, 3, 120 + i) % 4] as Image).get_pixel(x % T, clampi(u - 1, 0, FH - 1))
			if u <= 2:
				return face[4].lightened(0.15)                       # 단 가장자리
			c = c.darkened(clampf(float(u) / FH, 0, 1) * 0.5)
			if th.key == "hell":
				c = c.lerp(acc[0], clampf(float(u) / FH, 0, 1) * 0.55)  # 아래 불빛이 비침
				if (x * 7 + 3) % 23 == 0 and u > 6:
					c = acc[1] if u < FH - 3 else acc[2]               # 흘러내리는 용암 줄
			return c
		if m == 2 and th.key == "hell":
			var n2 := vn(x, y, 9, 400)                               # 용암 웅덩이 (웹판 holes)
			var lc: Color = acc[1] if n2 > 0.45 else (acc[2] if n2 > 0.3 else acc[0])
			return acc[3] if n2 > 0.72 else lc
		if k > 0 and k <= 2:
			return face[4]                                           # 단 뒤쪽 테두리
		if th.key == "hell":
			var n := vn(x, y, 46, 620)
			var c2: Color = top[0].lerp(acc[0].darkened(0.55), clampf((n - 0.35) * 1.4, 0, 0.7))
			if hf(x, y, 8) > 0.996:
				c2 = acc[2]
			return c2
		return top[0]
	if k > 0:
		var ftile: Image = fc[hh(x / T, 0, 120 + i) % 4]
		var r2 := FH - k
		var c3 := ftile.get_pixel(x % T, r2)
		match th.key:
			"cave":     # 벽에 늘어진 거미줄 커튼
				if hf(x / 22, 0, 710) < 0.4:
					var a := 0.55 * (1.0 - float(r2) / FH)
					if (x + r2 / 2) % 5 == 0 or (x - r2 / 3) % 7 == 0:
						c3 = c3.lerp(Color.html("#dcd8cc"), a)
			"castle":   # 아치 창
				var wx := posmod(x, 84)
				if wx >= 34 and wx <= 46 and r2 >= 5 and r2 <= 23:
					var dx := absf(wx - 40.0)
					if r2 - 5 >= dx * dx / 6.0:
						c3 = Color.html("#152038") if wx > 40 else Color.html("#3a5a8a")
						if r2 == 23 and wx == 40:
							windows.append(Vector2(x, y + k))      # 창 아래 바닥 시작점
			"ice":      # 얼음 벽돌 + 속에 얼어붙은 그림자
				var bx := posmod(x + (r2 / 8) * 5, 12)
				if r2 % 8 == 0 or bx == 0:
					c3 = face[1]
				elif r2 % 8 == 1 or bx == 1:
					c3 = face[4]
				var fx := posmod(x, 110) - 60
				if fx > -3 and fx < 3 and r2 > 8 and r2 < 26 or Vector2(fx, r2 - 7).length() < 3:
					c3 = c3.lerp(Color.html("#101a30"), 0.55)
			"desert":   # 모래 비탈: 딱딱한 선 없이 부드럽게
				var t := float(r2) / FH
				c3 = fl[4].lerp(fl[2], t)
				if posmod(r2 + int(sin(x * 0.15) * 2), 6) == 0:
					c3 = c3.lightened(0.06)
		if r2 < 2:
			c3 = (fl[5] if th.key == "ice" else face[4].lightened(0.2))  # 위 테두리 (얼음은 눈)
		elif k <= 2:
			c3 = c3.darkened(0.3)
		return c3
	# 높은 지대 윗면
	var c4: Color
	var bump := vn(x, y, 11, 22 + i)
	match th.key:
		"castle":   # 벽 윗면: 석재 블록
			c4 = top[2] if (posmod(x, 12) and posmod(y, 8)) else top[0]
		"ice":      # 눈 덮인 윗면
			c4 = fl[4] if bump > 0.62 else th.face[4].lerp(fl[4], 0.5)
		"desert":   # 모래 언덕
			c4 = fl[2].darkened(0.18)
			if posmod(y + int(sin(x * 0.12) * 3), 7) == 0:
				c4 = c4.lightened(0.12)
		_:
			var base: Color = fl[2].darkened(0.25)
			c4 = base.darkened(0.25) if bump < 0.35 else (base.lightened(0.08) if bump > 0.7 else base)
	for o in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]:
		if _wv(x + o.x, y + o.y) == 1:
			c4 = face[4]
	return c4


# ---------------------------------------------------------------- 바닥 위 시그니처
func _sig_floor(img: Image, i: int) -> void:
	var acc: Array = th.acc
	var fl: Array = th.fl
	match th.key:
		"cave":     # 바닥을 가로지르는 거미줄 몇 가닥
			var silk := Color(0.86, 0.84, 0.78, 0.33)
			for s in [[40, 140, 250, 60], [470, 120, 640, 250], [90, 330, 260, 255], [380, 340, 520, 260]]:
				var n := int(Vector2(s[2] - s[0], s[3] - s[1]).length())
				for t in n:
					var f := float(t) / n
					var px := int(lerpf(s[0], s[2], f))
					var py := int(lerpf(s[1], s[3], f) + sin(f * PI) * 6)
					if _wv(px, py) == 1:
						img.set_pixel(px, py, img.get_pixel(px, py).blend(silk))
		"castle":   # 찢어진 융단 (왕좌 방향)
			for y in range(190, 240):
				for x in range(230, LW):
					if _wv(x, y) != 1 or _wv(x, y - 4) != 1:
						continue
					var tear := vn(x, y, 16, 720)
					if tear < 0.28 or (y < 194 or y > 235) and tear < 0.36:
						continue
					var c: Color = acc[0]
					if y < 192 or y > 237:
						c = acc[2]
					elif y < 195 or y > 234:
						c = acc[0].darkened(0.3)
					elif posmod(x - y, 12) == 0:
						c = acc[0].darkened(0.15)
					if tear < 0.33:
						c = c.darkened(0.35)               # 찢어진 가장자리
					img.set_pixel(x, y, c)
				# 왕좌 앞 계단 (뒷방 입구)
			for y in (range(0) if webmode else range(118, 132)):
				for x in range(195, 286):
					if _wv(x, y) == 1:
						img.set_pixel(x, y, fl[4] if (y - 118) % 4 == 0 else fl[3])
		"hell":     # 작은 단 가운데 불의 문양(목표 지점)
			for y in range(60, 150):
				for x in range(520, 650):
					var d := Vector2(x - 585, (y - 105) * 1.55).length()
					var a := atan2((y - 105) * 1.55, x - 585)
					if webmode or _wv(x, y) != 1:
						continue
					if absf(d - 42) < 1.5 or absf(d - 30) < 1 or (d > 30 and d < 42 and posmod(int(a * 8 / PI * 2), 4) == 0 and absf(d - 36) < 4):
						img.set_pixel(x, y, acc[1])
		"desert":   # 모래에 반쯤 묻힌 옛 길
			for y in LH:
				for x in LW:
					if _wv(x, y) != 1:
						continue
					var ly := 330.0 - x * 0.32
					if absf(y - ly) > 26:
						continue
					if vn(x, y, 22, 730) < 0.48:
						continue
					var row := int((y - ly + 26) / 9.0)
					var bx := posmod(x + row * 7, 16)
					var c: Color = Color.html("#9a6a5a") if hh(x / 16, row, 731) % 2 else Color.html("#8a5c52")
					if bx == 0 or int(y - ly + 26) % 9 == 0:
						c = Color.html("#5a3a40")
					elif int(y - ly + 26) % 9 == 1:
						c = Color.html("#b8846c")
					img.set_pixel(x, y, c)
		"ice":      # 벽 밑에 쌓인 눈
			for y in LH:
				for x in LW:
					if _wv(x, y) != 1:
						continue
					var dep := 5 + int(vn(x, y, 14, 740) * 6)
					for d in range(1, dep + 1):
						if _wv(x, y - d) == 0:
							img.set_pixel(x, y, fl[5] if d < dep - 2 else fl[4])
							break


## 배경 시그니처 (3막: 먼 첨탑 + 사슬)
func _sig_back(img: Image, i: int) -> void:
	if th.key != "hell":
		return
	var top: Array = th.top
	var acc: Array = th.acc
	for sp in [[45, 30, 150], [130, 10, 90], [625, 250, 140], [420, 330, 110]]:
		var bx: int = sp[0]
		var tip: int = sp[1]
		for y in range(tip, LH):
			var w := int((y - tip) * 0.09) + 2
			for x in range(bx - w, bx + w + 1):
				if _wv(x, y) == 0 and _is_void(img, x, y):
					var c: Color = top[2] if x < bx else top[1]
					if (y - tip) % 14 == 6 and absi(x - bx) <= 1 and y < tip + int(sp[2]):
						c = acc[2]
					img.set_pixel(x, y, c)
	for cx in [200, 380, 500, 610]:
		for y in LH:
			if _wv(cx, y) == 0 and _is_void(img, cx, y):
				var link := y % 6
				img.set_pixel(cx, y, Color.html("#4a3a34") if link < 4 else Color.html("#20181a"))
				if link == 1 or link == 2:
					_px(img, cx + 1, y, Color.html("#2a2022"))


func _is_void(img: Image, x: int, y: int) -> bool:
	for d in range(1, FH + 1):
		if _wv(x, y - d) == 1 or _wv(x, y + d) == 1 and d <= 3:
			return false
	return true


# ---------------------------------------------------------------- 소품
func cocoon() -> Image:
	var img := _blank(12, 26)
	for y in 8:
		_px(img, 6, y, Color(0.85, 0.83, 0.78, 0.6))
	for y in range(8, 24):
		var w := int(sin((y - 8) / 16.0 * PI) * 4.5) + 1
		for x in range(6 - w, 6 + w):
			var c := Color.html("#d6d0c2") if x < 5 else Color.html("#a49c8c")
			if (y + x / 2) % 3 == 0:
				c = c.darkened(0.2)
			_px(img, x, y, c)
	return img


func bigweb() -> Image:
	var img := _blank(48, 36)
	var c := Color(0.9, 0.88, 0.82, 0.7)
	for k in 7:
		var a := k / 6.0 * PI * 0.5
		for r in 40:
			_px(img, int(r * cos(a) * 1.15), int(r * sin(a) * 0.85), c)
	for ring in [8, 15, 22, 29, 36]:
		for k in 40:
			var a := k / 39.0 * PI * 0.5
			var sag := sin(fmod(a, PI / 12.0) / (PI / 12.0) * PI) * 1.5
			_px(img, int((ring + sag) * cos(a) * 1.15), int((ring + sag) * sin(a) * 0.85), Color(c, 0.5))
	return img


func eggs2() -> Image:       # 초록빛이 비치는 알 무더기
	var img := eggs()
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.9 and c.get_luminance() > 0.5:
				img.set_pixel(x, y, c.lerp(Color.html("#b8f090"), 0.45))
	return img


func throne() -> Image:
	var img := _blank(30, 44)
	var fl: Array = th.fl
	var acc: Array = th.acc
	_shadow(img, 15, 41, 13, 2.5)
	for y in range(2, 30):
		for x in range(7, 23):
			var c: Color = fl[3] if x < 15 else fl[2]
			if x == 7 or x == 22 or y == 2:
				c = acc[2]
			elif x > 9 and x < 20 and y > 5:
				c = acc[0] if x < 15 else acc[0].darkened(0.25)
			_px(img, x, y, c)
	for x in [7, 15, 22]:
		_px(img, x, 0, acc[3]); _px(img, x, 1, acc[2])
	for y in range(28, 41):
		for x in range(4, 26):
			var c: Color = fl[4] if y == 28 else (fl[3] if x < 15 else fl[2])
			if y > 33 and (x < 6 or x > 23):
				continue
			if y == 31:
				c = acc[1]
			_px(img, x, y, c)
	return img


func ice_pillar() -> Image:
	var img := _blank(20, 46)
	var fl: Array = th.fl
	var acc: Array = th.acc
	_shadow(img, 10, 43, 9, 2.5)
	for y in range(4, 43):
		for x in range(4, 16):
			var c: Color = acc[1] if x < 8 else (fl[4] if x < 12 else fl[2])
			if x == 4 or x == 15:
				c = fl[1]
			if y < 9:
				c = fl[5]
			_px(img, x, y, c)
	for x in range(2, 18):
		_px(img, x, 41, fl[4]); _px(img, x, 42, fl[2])
	return img


func buried_pillar() -> Image:
	var img := pillar(true)
	var fl: Array = th.fl
	for y in range(26, img.get_height()):
		for x in img.get_width():
			if y > 30 - int(sin(x * 0.5) * 2) and img.get_pixel(x, y).a > 0:
				img.set_pixel(x, y, fl[4] if y < 33 else fl[3])
	return img


## 소품 배치 → 빛 목록
func _props(img: Image, i: int) -> Array:
	var list: Array = []
	var lights: Array = []
	var none = null
	var ds: Array = []
	match th.key:
		"cave":
			ds = [[stalag(0), 2, none, true], [stalag(1), 2, none, true], [gshroom(), 2, Color.html("#62d6e8"), false],
				[eggs2(), 2, Color.html("#9ae06a"), false], [bones(), 2, none, false], [cocoon(), 2, none, true]]
			if webmode:
				ds.append([bigweb(), 2.5, none, true])
		"castle":
			ds = [[rubble(), 4, none, false], [candle(), 1, Color.html("#ffc060"), false], [bones(), 1, none, false]]
		"hell":
			ds = [[spikes(), 2, none, true], [skulls(), 2, none, false]]
			if webmode:
				ds.append([brazier(), 2, Color.html("#ff8a3a"), false])
		"desert":
			ds = [[bones(), 2, none, false], [obelisk(), 1, none, true], [dune(), 2, none, false], [pot(), 1, none, false],
				[buried_pillar(), 1.5, none, false]]
		"ice":
			ds = [[crystal(0), 1, Color.html("#8ae0ff"), true], [snowrock(), 2, none, false]]
			if webmode:
				ds.append([ice_pillar(), 1.5, Color.html("#8ae0ff"), false])
	# 흩뿌리기: 바닥 35% (적이 잘 보이게) / 벽 가장자리 55%
	var tw := 0.0
	for e in ds:
		tw += e[1]
	for gy in range(0, LH, 80):
		for gx in range(0, LW, 80):
			var px := gx + int(hf(gx, gy, 500 + i) * 76)
			var py := gy + int(hf(gx, gy, 501 + i) * 76)
			if px >= LW or py >= LH or absi(px - 320) < 55 and absi(py - 200) < 55:
				continue
			var m := _wv(px, py)
			var edge: bool = m == 0 and _wv(px, mini(py + 30, LH - 1)) == 1 and not th.get("void", false)
			if m == 1 and _wv(px, py - 6) == 1 and hf(gx, gy, 502 + i) < 0.35 or edge and hf(gx, gy, 503 + i) < 0.55:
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
	# 막별 고정 배치(랜드마크·질서) — 웹 지형에선 4막 해 빛만
	match ("web_" + th.key) if webmode and th.key != "desert" else th.key:
		"cave":
			for p in [[34, 38], [560, 60], [300, 18]]:
				if _wv(p[0], p[1] + 40) == 1 or true:
					img.blend_rect(bigweb() if p[0] < 300 else _flip(bigweb()), Rect2i(0, 0, 48, 36), Vector2i(p[0] - (0 if p[0] < 300 else 48), p[1]))
		"castle":
			for x in [100, 185, 270, 355]:
				for yy in [152, 330]:
					if _wv(x, yy) == 1:
						var pl := pillar(x == 185 and yy == 330)
						list.append([pl, x - 9, yy - 40])
			list.append([throne(), 240 - 15, 92 - 44])
			lights.append([Vector2(200, 70), Color.html("#ffc060")])
			lights.append([Vector2(282, 70), Color.html("#ffc060")])
			list.append([candle(), 195, 42]); list.append([candle(), 277, 42])
		"hell":     # 단 둘레에 화로 원
			for k in 8:
				var a := k / 8.0 * TAU + 0.3
				var p := Vector2(285 + cos(a) * 188, 232 + sin(a) * 116)
				if _wv(int(p.x), int(p.y)) == 1 and absf(p.x - 320) + absf(p.y - 200) > 60:
					var b := brazier()
					list.append([b, int(p.x) - 10, int(p.y) - 32])
					lights.append([p - Vector2(0, 20), Color.html("#ff8a3a")])
			for x in range(0, LW, 36):       # 단 아래 불빛
				for y in range(LH - 1, 0, -1):
					if _wv(x, y) == 1 and _wv(x, y + 1) == 0:
						lights.append([Vector2(x, y + 22), Color.html("#ff5a1a")])
						break
		"ice":
			for p in [[255, 165], [405, 165], [255, 255], [405, 255]]:
				list.append([ice_pillar(), p[0] - 10, p[1] - 46])
				lights.append([Vector2(p[0], p[1] - 25), Color.html("#8ae0ff")])
			list.append([hearth(), 368, 228])
			lights.append([Vector2(381, 238), Color.html("#ffa040")])
		"desert":
			lights.append([Vector2(-60, 40), Color.html("#ffb070")])
	list.sort_custom(func(p, q): return p[2] + p[0].get_height() < q[2] + q[0].get_height())
	for p in list:
		if th.key == "desert":
			_long_shadow(img, p[0], p[1], p[2])
	for p in list:
		img.blend_rect(p[0], Rect2i(Vector2i.ZERO, p[0].get_size()), Vector2i(p[1], p[2]))
	return lights


func _flip(im: Image) -> Image:
	im.flip_x()
	return im


## 4막: 낮은 해(왼쪽) → 오른쪽으로 길게 눕는 그림자
func _long_shadow(img: Image, im: Image, ox: int, oy: int) -> void:
	var hb := im.get_height()
	for v in hb:
		for u in im.get_width():
			if im.get_pixel(u, v).a < 0.9:
				continue
			var up := hb - v
			for s in 2:
				var sx := ox + u + int(up * 1.6) + s
				var sy := oy + hb - int(up * 0.35)
				if sx >= 0 and sy >= 0 and sx < LW and sy < LH and _wv(sx, sy) == 1:
					img.set_pixel(sx, sy, img.get_pixel(sx, sy).lerp(Color.html("#2a1830"), 0.38))


# ---------------------------------------------------------------- 빛
func _light(img: Image, lights: Array) -> void:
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
			var tint := Color(1, 1, 1)
			match th.key:
				"desert":   # 왼쪽 위 노을 → 오른쪽 아래 보라
					var g := clampf((x / float(W2)) * 0.6 + (y / float(H2)) * 0.4, 0, 1)
					tint = Color(1.12, 0.95, 0.82).lerp(Color(0.78, 0.7, 1.0), g)
					b = lerpf(b, 1.0, 0.35 * (1.0 - g))
				"castle":   # 창으로 드는 달빛
					var lx := x / 2.0
					var ly := y / 2.0
					for wv in windows:
						var t: float = ly - (wv as Vector2).y
						if t > 0 and t < 110:
							var sx: float = (wv as Vector2).x + t * 0.45
							if absf(lx - sx) < 6 + t * 0.06:
								add += Color(0.45, 0.6, 1.0) * 0.55 * (1.0 - t / 110.0)
			c = Color(c.r * b * tint.r + add.r * 0.6, c.g * b * tint.g + add.g * 0.6, c.b * b * tint.b + add.b * 0.6)
			img.set_pixel(x, y, c)


# ---------------------------------------------------------------- 비교판: 지금 게임 / 2차 / 3차
func _board(i: int, snap: Image) -> void:
	var out := Image.create_empty(3 * 640 + 8, 368, false, Image.FORMAT_RGBA8)
	out.fill(Color.html("#16120f"))
	var srcs := [out_dir + "/now_%d.png" % (i + 1), out_dir + "/field2_%d.png" % (i + 1)]
	for k in 2:
		var im := Image.load_from_file(srcs[k])
		if im:
			im.convert(Image.FORMAT_RGBA8)
			im.resize(632, 356, Image.INTERPOLATE_BILINEAR)
			out.blit_rect(im, Rect2i(0, 0, 632, 356), Vector2i(4 + k * 640, 6))
	var nw := snap.duplicate() as Image
	nw.resize(632, 356, Image.INTERPOLATE_BILINEAR)
	out.blit_rect(nw, Rect2i(0, 0, 632, 356), Vector2i(4 + 2 * 640, 6))
	out.save_png(out_dir + "/board_%d.png" % (i + 1))


# ---------------------------------------------------------------- 비교판: 웹 게임 / 4차 시안
func _board4(i: int, snap: Image) -> void:
	var out := Image.create_empty(2 * 640 + 4, 368, false, Image.FORMAT_RGBA8)
	out.fill(Color.html("#16120f"))
	var im := Image.load_from_file(out_dir + "/web_%d.jpg" % (i + 1))
	if im:
		im.convert(Image.FORMAT_RGBA8)
		im.resize(632, 356, Image.INTERPOLATE_BILINEAR)
		out.blit_rect(im, Rect2i(0, 0, 632, 356), Vector2i(4, 6))
	var nw := snap.duplicate() as Image
	nw.resize(632, 356, Image.INTERPOLATE_BILINEAR)
	out.blit_rect(nw, Rect2i(0, 0, 632, 356), Vector2i(4 + 640, 6))
	out.save_png(out_dir + "/board4_%d.png" % (i + 1))
