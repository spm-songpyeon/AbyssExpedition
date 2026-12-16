extends SceneTree
## 영상 프레임 → 영웅 v2 시트 (8방향 걷기 + 8방향 대기)
## godot --headless --path . -s tools/sprite/vsheet.gd -- <영웅 id> [프레임 이름 앞부분] [걷기 시작 프레임]
## 입력 (tools/_shots/vframes, tools/sprite/vgrab.js 로 12장/초 로 뽑은 것):
##   w0~w7_###.png : 방향별 제자리 걷기 영상 (한 명)
##   idle_###.png  : 대기 영상. 4칸 × 2줄 격자로 8방향이 나오는 부분을 써요 (앞부분이 다른 장면이면 건너뛰어요)
## 결과: art/heroes/<id>_v2.png, tools/_shots/<id>_v2_meta.json (→ node tools/sprite/merge_meta.js <id>), tools/_shots/<id>_v2_preview.png
## 방향 순서: 0 오른쪽, 1 오른쪽 아래, 2 아래, 3 왼쪽 아래, 4 왼쪽, 5 왼쪽 위, 6 위, 7 오른쪽 위 (격자도 이 순서)

const H := 140                 # 아래 방향 캐릭터 전체 키 (시트 픽셀). 게임에서 S 배
const S := 0.47
const WALK_N := 8
const IDLE_N := 4
const PAD := 6
const BIG_HOLE := 400          # 갇힌 배경색 덩어리: 이보다 크면 지워요 (눈·보석은 작아서 남아요)
const FRINGE := 3
const HOLE_DIFF := 0.16          # 작은 틈이 배경색과 이만큼 이내로 같으면 지워요 (r·g·b 차이 합)
const SMALL := 900             # 따로 떨어진 작은 조각 (반짝이·제미나이 표식): 지워요. 해골 불꽃은 이보다 커요

var dir := "res://tools/_shots/vframes/"

func _frame(nm: String, i: int) -> Image:
	var im := Image.load_from_file(ProjectSettings.globalize_path(dir + "%s_%03d.png" % [nm, i]))
	im.convert(Image.FORMAT_RGBA8)
	return im

func _count(nm: String) -> int:
	var n := 0
	while FileAccess.file_exists(ProjectSettings.globalize_path(dir + "%s_%03d.png" % [nm, n])):
		n += 1
	return n

func _bgish(c: Color) -> bool:
	return c.g - c.r > 0.18 and c.b - c.r > 0.18 and absf(c.g - c.b) < 0.16

## 배경 지우기: 테두리에서 이어진 하늘색 + 갇힌 큰 하늘색 + 가장자리 번짐 + 작은 조각·반짝이
func _key(im: Image) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var bgc := im.get_pixel(2, 2)   # 배경색 (구석)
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
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h or seen[p.y * w + p.x] == 1 or not _bgish(im.get_pixelv(p)):
			continue
		seen[p.y * w + p.x] = 1
		im.set_pixelv(p, Color(0, 0, 0, 0))
		st.append(p + Vector2i(1, 0))
		st.append(p + Vector2i(-1, 0))
		st.append(p + Vector2i(0, 1))
		st.append(p + Vector2i(0, -1))
	# 갇힌 배경색: 크거나, 작아도 배경색과 거의 같으면 (머리카락 사이 틈) 지워요. 눈·보석은 색이 달라서 남아요
	for c in _comps(im, seen, func(c): return _bgish(c)):
		var avg := Color(0, 0, 0, 0)
		for p in c:
			avg += im.get_pixelv(p)
		avg /= float(c.size())
		var near := absf(avg.r - bgc.r) + absf(avg.g - bgc.g) + absf(avg.b - bgc.b) < HOLE_DIFF
		# 머리카락 색과 섞인 밝은 하늘색 틈 (빨강이 낮고 초록·파랑이 높고 둘이 비슷함)
		var cyanish := avg.r < 0.5 and avg.g > 0.7 and avg.b > 0.7 and absf(avg.g - avg.b) < 0.12
		if c.size() > BIG_HOLE or near or cyanish:
			for p in c:
				im.set_pixelv(p, Color(0, 0, 0, 0))
	for k in FRINGE:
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
	# 떨어진 조각: 작거나, 하얗게 반짝이는 것 (반짝이·제미나이 별)
	var seen2 := PackedByteArray()
	seen2.resize(w * h)
	for c in _comps(im, seen2, func(c): return c.a > 0.5):
		var avg := Color(0, 0, 0, 0)
		for p in c:
			avg += im.get_pixelv(p)
		avg /= float(c.size())
		var pale := avg.r > 0.62 and avg.g > 0.8 and avg.b > 0.8
		if c.size() < SMALL or (pale and c.size() < SMALL * 6):
			for p in c:
				im.set_pixelv(p, Color(0, 0, 0, 0))

## 조건에 맞는 픽셀 덩어리들 (seen 에 표시하며)
func _comps(im: Image, seen: PackedByteArray, ok: Callable) -> Array:
	var w := im.get_width()
	var h := im.get_height()
	var out := []
	for y0 in h:
		for x0 in w:
			if seen[y0 * w + x0] == 1 or not ok.call(im.get_pixel(x0, y0)):
				continue
			var comp: Array[Vector2i] = []
			var q: Array[Vector2i] = [Vector2i(x0, y0)]
			seen[y0 * w + x0] = 1
			while not q.is_empty():
				var c: Vector2i = q.pop_back()
				comp.append(c)
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var n: Vector2i = c + o
					if n.x >= 0 and n.y >= 0 and n.x < w and n.y < h and seen[n.y * w + n.x] == 0 and ok.call(im.get_pixelv(n)):
						seen[n.y * w + n.x] = 1
						q.append(n)
			out.append(comp)
	return out

func _shrink(im: Image, k: float) -> Image:
	var w := maxi(1, int(round(im.get_width() * k)))
	var h := maxi(1, int(round(im.get_height() * k)))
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

## 작은 흑백 (주기 찾기용)
func _thumb(im: Image, r: Rect2i) -> PackedFloat32Array:
	var t := im.get_region(r)
	t.resize(48, 54, Image.INTERPOLATE_BILINEAR)
	var a := PackedFloat32Array()
	for y in 54:
		for x in 48:
			a.append(t.get_pixel(x, y).get_luminance())
	return a

func _diff(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var d := 0.0
	for i in a.size():
		d += absf(a[i] - b[i])
	return d

## 한 바퀴 길이: s0 프레임과 가장 비슷해지는 다음 프레임 (lo 이상)
func _period(nm: String, s0: int, n: int, r: Rect2i, lo: int, hi: int) -> int:
	var t0 := _thumb(_frame(nm, s0), r)
	var best := lo
	var bd := INF
	for lag in range(lo, mini(hi, n - s0 - 1) + 1):
		var d := _diff(t0, _thumb(_frame(nm, s0 + lag), r))
		if d < bd:
			bd = d
			best = lag
	return best

## 한 동작: 고른 프레임들을 잘라 배경을 지운 원본 크기 그림
func _clip(nm: String, ids: Array, r: Rect2i) -> Array:
	var out := []
	for i in ids:
		var im := _frame(nm, i).get_region(r)
		_key(im)
		out.append(im)
	return out

## 같은 동작 프레임들을 같은 테두리로 자르고 (위치 흔들림은 그대로), 줄이고, 기준점 계산
func _finish(raw: Array, k: float) -> Dictionary:
	var u := Rect2i()
	for im in raw:
		var ur: Rect2i = im.get_used_rect()
		u = ur if u.size == Vector2i.ZERO else u.merge(ur)
	var frames := []
	for im in raw:
		var s := _shrink(im.get_region(u), k)
		_outline(s)
		frames.append(s)
	var f0: Image = frames[0]
	var w := f0.get_width()
	var h := f0.get_height()
	var foot := 0
	for f in frames:
		var fu: Rect2i = f.get_used_rect()
		foot = maxi(foot, fu.end.y - 1)
	var sx := 0.0
	var n := 0
	for y in range(int(h * 0.6), int(h * 0.85)):
		for x in w:
			if f0.get_pixel(x, y).a > 0.5:
				sx += x
				n += 1
	return {"f": frames, "ax": int(round(sx / maxi(1, n))), "ay": foot}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var hero: String = args[0]
	var pre: String = (str(args[1]) + "_") if args.size() > 1 else ""   # 프레임 이름 앞부분 (예: pal → pal_w0_000.png)
	var s0: int = int(args[2]) if args.size() > 2 else 0   # 걷기 시작 프레임 (영상 앞부분이 서 있는 자세면 건너뛰어요)
	var full := Rect2i(0, 0, 1280, 720)
	# 걷기 배율: 아래 방향 첫 프레임 키를 H 로
	var w2 := _clip(pre + "w2", [0], full)
	var kw := float(H) / float((w2[0] as Image).get_used_rect().size.y)
	var walks := []
	for d in 8:
		var nm := pre + "w%d" % d
		var n := _count(nm)
		var per := _period(nm, s0, n, Rect2i(0, 360, 900, 360), 14, 40)   # 다리 쪽
		if per < 22:   # 한 걸음만 잡혔으면 (대각선은 양발이 비슷해 보여요) 두 걸음으로: 다른 방향과 빠르기를 맞춰요
			per = _period(nm, s0, n, Rect2i(0, 360, 900, 360), per * 2 - 3, per * 2 + 3)
		var ids := []
		for i in WALK_N:
			ids.append(s0 + int(round(i * per / float(WALK_N))))
		print("걷기 %d: 한 바퀴 %d 프레임 (%.2f초) → %s" % [d, per, per / 12.0, str(ids)])
		var raw := _clip(nm, ids, full)
		# 영상마다 캐릭터 크기가 달라서, 방향마다 키를 H 에 맞춰요 (한 바퀴 중 가장 큰 키 기준)
		var hmax := 0
		for im: Image in raw:
			hmax = maxi(hmax, im.get_used_rect().size.y)
		var kd := float(H) / float(maxi(1, hmax))
		print("  배율 %.3f (아래 방향 기준 %.3f)" % [kd, kw])
		walks.append(_finish(raw, kd))
	# 대기: 4칸 × 2줄 격자(8방향)가 나오는 프레임 찾기. 7칸 이상에 캐릭터가 있으면 격자예요
	var ni := _count(pre + "idle")
	var cells := []
	for d in 8:
		cells.append(Rect2i((d % 4) * 320, (d / 4) * 360, 320, 360))
	var g0 := -1
	for i in ni:
		var fr := _frame(pre + "idle", i)
		var full_cells := 0
		for r: Rect2i in cells:
			var cnt := 0
			for y in range(r.position.y + 40, r.end.y - 20, 8):
				for x in range(r.position.x + 40, r.end.x - 40, 8):
					if not _bgish(fr.get_pixel(x, y)):
						cnt += 1
			if cnt > 40:
				full_cells += 1
		if full_cells >= 7:
			g0 = i
			break
	var idles := []
	if g0 >= 0:
		g0 = mini(ni - 1, g0 + 3)   # 바뀌는 순간은 건너뛰어요
		print("대기 격자 시작: 프레임 %d / %d" % [g0, ni])
		var id2 := _clip(pre + "idle", [g0], cells[2])
		var ki := float(H) / float((id2[0] as Image).get_used_rect().size.y)
		var iper := _period(pre + "idle", g0, ni, cells[2], 8, 40)
		var iids := []
		for i in IDLE_N:
			iids.append(g0 + int(round(i * iper / float(IDLE_N))))
		print("대기: 한 바퀴 %d 프레임 (%.2f초) → %s" % [iper, iper / 12.0, str(iids)])
		for d in 8:
			idles.append(_finish(_clip(pre + "idle", iids, cells[d]), ki))
	else:
		# 8방향 격자 대기 영상이 없으면: 방향마다 걷기 중 두 발이 가장 모인 장면(폭이 가장 좁은) 한 장을 대기로 써요
		print("대기: 8방향 격자 영상이 아니라서 걷기 장면으로 대신해요")
		for d in 8:
			var W: Dictionary = walks[d]
			var best := 0
			var bw := 99999
			for j in W.f.size():
				var uw: int = (W.f[j] as Image).get_used_rect().size.x
				if uw < bw:
					bw = uw
					best = j
			idles.append({"f": [W.f[best]], "ax": W.ax, "ay": W.ay})
	# 시트: 칸 크기 = 가장 큰 것
	var lft := 0
	var rgt := 0
	var top := 0
	for set in walks + idles:
		var f0: Image = set.f[0]
		lft = maxi(lft, set.ax)
		rgt = maxi(rgt, f0.get_width() - set.ax)
		top = maxi(top, set.ay)
	var cw := lft + rgt + PAD * 2
	var chh := top + PAD * 2
	var ax := lft + PAD
	var ay := top + PAD
	var cols := maxi(WALK_N, IDLE_N)
	var sheet := Image.create(cw * cols, chh * 16, false, Image.FORMAT_RGBA8)
	var meta_w := []
	var meta_i := []
	var meta_d := []
	for d in 8:
		for row in [d, 8 + d]:
			var set: Dictionary = walks[d] if row < 8 else idles[d]
			var lst := []
			for j in set.f.size():
				var f: Image = set.f[j]
				sheet.blit_rect(f, Rect2i(Vector2i.ZERO, f.get_size()), Vector2i(j * cw + ax - set.ax, row * chh + ay - set.ay))
				lst.append([j * cw, row * chh, cw, chh, ax, ay])
			if row < 8:
				meta_w.append(lst)
			else:
				meta_i.append(lst)
				meta_d.append(lst[0])
	sheet.save_png("res://art/heroes/%s_v2.png" % hero)
	var entry := {"v2": 1, "tex": hero + "_v2", "s": S, "a": {"dir": meta_d, "w8": meta_w, "i8": meta_i}, "m": {}}
	var fa := FileAccess.open("res://tools/_shots/%s_v2_meta.json" % hero, FileAccess.WRITE)
	fa.store_string(JSON.stringify(entry))
	fa.close()
	# 미리보기: 2배, 어두운 바닥
	var pv := Image.create(sheet.get_width() * 2, sheet.get_height() * 2, false, Image.FORMAT_RGBA8)
	pv.fill(Color(0.2, 0.19, 0.22))
	var big := sheet.duplicate()
	big.resize(sheet.get_width() * 2, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
	pv.blend_rect(big, Rect2i(Vector2i.ZERO, big.get_size()), Vector2i.ZERO)
	pv.save_png("res://tools/_shots/%s_v2_preview.png" % hero)
	print("저장: art/heroes/%s_v2.png (%dx%d, 칸 %dx%d)" % [hero, sheet.get_width(), sheet.get_height(), cw, chh])
	quit()
