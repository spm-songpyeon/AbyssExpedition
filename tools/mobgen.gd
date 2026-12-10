extends SceneTree
## 몬스터 그림 생성기 (임시 그림): 8방향 픽셀 시트 → art/enemies/<id>8.png
## godot --headless --path . --script res://tools/mobgen.gd [-- id ...]   (id 를 주면 그것만)
## 몸 모양: spider 거미 · human 사람형 (bulk 로 거인·골렘) · beast 네발 짐승
## 작은 캔버스에 구(球)를 쌓아 3D 비슷하게 그린 뒤 3배로 키워요. 0 = 오른쪽부터 시계 방향 (enemy_sprite.gd 와 같은 순서)

const SC := 3
const L := Vector3(-0.55, -0.7, 0.55)
var W := 64
var H := 46
var img: Image
var zbuf: PackedFloat32Array
var f := Vector2.RIGHT
var rt := Vector2.DOWN
var cx := 32.0
var cy := 38.0

const SPEC := {
	# ---- 1막 거미굴 (거미)
	"huntsp": {"body": "spider", "c": "#4a3a2e", "c2": "#5e4a3a", "pat": "spots", "size": 1.0},
	"silksp": {"body": "spider", "c": "#a89c88", "c2": "#e6dfcf", "pat": "stripes", "size": 0.95},
	"quillsp": {"body": "spider", "c": "#3a2a22", "c2": "#5a3a2a", "pat": "quills", "size": 1.0},
	"fangsp": {"body": "spider", "c": "#2a1a18", "c2": "#4a2018", "pat": "spots", "size": 1.45, "fangs": "#e8d8c0"},
	"boltsp": {"body": "spider", "c": "#262634", "c2": "#34345a", "pat": "glow", "glow": "#ffe45a", "size": 0.8, "leg": 1.2},
	"venomsp": {"body": "spider", "c": "#24321a", "c2": "#3e6a22", "pat": "glow", "glow": "#9be15d", "size": 0.95},
	"shellsp": {"body": "spider", "c": "#5a4a3a", "c2": "#8a7a68", "pat": "plates", "size": 1.3},
	"cocoon": {"body": "spider", "c": "#4a3a2e", "c2": "#efe9dc", "pat": "silk", "size": 1.05},
	# ---- 2막 몰락한 왕성 (언데드)
	"wraithsol": {"body": "human", "skin": "#d8d0b8", "head": "skull", "torso": "#64646c", "legs": "#4a4a50", "wep": "sword", "off": "shield", "offc": "#5a4634", "eye": "#9be1c8"},
	"skelxbow": {"body": "human", "skin": "#d8d0b8", "head": "skull", "torso": "#5a4a3a", "legs": "#d8d0b8", "wep": "xbow", "eye": "#9be1c8", "thin": 1},
	"bonethr": {"body": "human", "skin": "#d8d0b8", "head": "skull", "torso": "#4a4440", "legs": "#d8d0b8", "wep": "bone", "eye": "#9be1c8", "thin": 1},
	"execu": {"body": "human", "skin": "#8a7a70", "head": "hood", "gear": "#1a1a1e", "torso": "#8a7a70", "legs": "#2a2224", "wep": "axe", "bulk": 1.45, "h": 1.25, "eye": "#ff4a3a"},
	"ghoul": {"body": "human", "skin": "#8a9a88", "head": "bare", "torso": "#6a7a68", "legs": "#4a5a48", "wep": "claws", "hunch": 0.8, "bulk": 0.9, "eye": "#ffe45a"},
	"cursr": {"body": "human", "skin": "#c8c0b0", "head": "hood", "gear": "#4a2a5a", "robe": "#3a2240", "wep": "staff", "orb": "#b47aff", "eye": "#b47aff"},
	"gravegd": {"body": "human", "skin": "#7a7a80", "head": "helmet", "gear": "#7a7a82", "torso": "#64646c", "legs": "#4a4a50", "wep": "sword", "off": "shield", "offc": "#6a6a72", "bulk": 1.35, "h": 1.15, "eye": "#9be1c8"},
	"funpr": {"body": "human", "skin": "#c8c0b0", "head": "hood", "gear": "#26262a", "robe": "#202024", "wep": "censer", "orb": "#9be1c8", "eye": "#9be1c8"},
	# ---- 3막 불꽃 첨탑 (화염)
	"flamewar": {"body": "human", "skin": "#b07050", "head": "horn", "gear": "#7a2a18", "torso": "#7a2a18", "legs": "#4a1a10", "wep": "sword", "wepc": "#ffb060", "eye": "#ffd060"},
	"embthr": {"body": "human", "skin": "#4a3028", "head": "bare", "torso": "#5a3020", "legs": "#3a2018", "wep": "torch", "orb": "#ff8a3a", "eye": "#ffd060", "thin": 1},
	"flamefan": {"body": "human", "skin": "#b07050", "head": "hood", "gear": "#8a2a10", "robe": "#6a2010", "wep": "staff", "orb": "#ff8a3a", "eye": "#ffd060"},
	"lavabst": {"body": "human", "skin": "#3a2a24", "head": "bare", "torso": "#3a2a24", "legs": "#2a1e1a", "wep": "fists", "bulk": 1.9, "h": 1.3, "crack": "#ff7a2a", "eye": "#ffd060", "small_head": 1},
	"sparkrat": {"body": "beast", "c": "#5a3020", "c2": "#3a2018", "glow": "#ff8a3a", "ear": 0.6, "tail": "thin", "size": 0.8},
	"arson": {"body": "human", "skin": "#b07050", "head": "hood", "gear": "#3a3030", "robe": "#5a2a1a", "wep": "torch", "orb": "#ff8a3a", "eye": "#ffd060"},
	"magarm": {"body": "human", "skin": "#3a2a24", "head": "helmet", "gear": "#4a2a20", "torso": "#3a2a24", "legs": "#2a1e1a", "wep": "club", "off": "shield", "offc": "#4a2a20", "bulk": 1.45, "h": 1.15, "crack": "#ff7a2a", "eye": "#ffd060"},
	"phoenixd": {"body": "human", "skin": "#d8a070", "head": "crown", "gear": "#ffd34d", "robe": "#e8782a", "wep": "fan", "wings": "#ffa040", "eye": "#3a2018"},
	# ---- 4막 황혼 사구 (사막)
	"raider": {"body": "human", "skin": "#a07050", "head": "turban", "gear": "#d8c8a0", "torso": "#8a5a3a", "legs": "#5a3a24", "wep": "sword", "eye": "#2a1a10"},
	"sandarch": {"body": "human", "skin": "#a07050", "head": "turban", "gear": "#c8a870", "torso": "#a08050", "legs": "#6a4a2a", "wep": "bow", "eye": "#2a1a10"},
	"sstormsh": {"body": "human", "skin": "#a07050", "head": "hood", "gear": "#b09060", "robe": "#8a6a3a", "wep": "staff", "orb": "#ffd86b", "eye": "#ffd86b"},
	"dunecol": {"body": "human", "skin": "#b08860", "head": "turban", "gear": "#8a5a3a", "torso": "#b08860", "legs": "#6a4a2a", "wep": "club", "bulk": 1.85, "h": 1.35, "eye": "#2a1a10", "small_head": 1},
	"dfox": {"body": "beast", "c": "#d8903a", "c2": "#f4ead8", "ear": 1.4, "tail": "bushy", "size": 0.9},
	"glarepr": {"body": "human", "skin": "#c89a70", "head": "hood", "gear": "#e8c860", "robe": "#f0e0a0", "wep": "staff", "orb": "#fff2a0", "eye": "#fff2a0"},
	"sgolem": {"body": "human", "skin": "#c8a878", "head": "bare", "torso": "#c8a878", "legs": "#a88858", "wep": "fists", "bulk": 1.75, "h": 1.25, "eye": "#4ac8ff", "small_head": 1, "rock": 1},
	"oasisw": {"body": "human", "skin": "#a07050", "head": "hood", "gear": "#2a8a8a", "robe": "#3aa0a0", "wep": "staff", "orb": "#8fe3ff", "eye": "#2a1a10"},
	# ---- 5막 얼어붙은 미궁 (얼음)
	"frostwar": {"body": "human", "skin": "#c8d8e8", "head": "helmet", "gear": "#8ab0d0", "torso": "#4a6a8a", "legs": "#34506a", "wep": "sword", "wepc": "#bfe8ff", "eye": "#bfe8ff"},
	"icearch": {"body": "human", "skin": "#c8d8e8", "head": "hood", "gear": "#d8e8f0", "torso": "#6a8aa8", "legs": "#4a6a88", "wep": "bow", "eye": "#3a5a8a"},
	"hailcast": {"body": "human", "skin": "#c8d8e8", "head": "hood", "gear": "#3a5a8a", "robe": "#2a4a7a", "wep": "staff", "orb": "#bfe8ff", "eye": "#bfe8ff"},
	"glacbrk": {"body": "human", "skin": "#a8c8e0", "head": "bare", "torso": "#5a7a9a", "legs": "#3a5a7a", "wep": "hammer", "bulk": 1.8, "h": 1.35, "eye": "#2a4a7a", "small_head": 1},
	"snowwea": {"body": "beast", "c": "#eef2f6", "c2": "#c8d4e0", "ear": 0.7, "tail": "long", "size": 0.75},
	"coldsh": {"body": "human", "skin": "#a8c0d8", "head": "hood", "gear": "#1a2a4a", "robe": "#22345a", "wep": "staff", "orb": "#8fe3ff", "eye": "#8fe3ff"},
	"icewall": {"body": "human", "skin": "#c8d8e8", "head": "helmet", "gear": "#c8d8e8", "torso": "#8aa8c8", "legs": "#5a7898", "wep": "sword", "wepc": "#bfe8ff", "off": "shield", "offc": "#a8d8f0", "bulk": 1.45, "h": 1.15, "eye": "#3a5a8a"},
	"aurorah": {"body": "human", "skin": "#c8d8e8", "head": "hood", "gear": "#2a8a7a", "robe": "#3aa08a", "wep": "censer", "orb": "#9fffd0", "eye": "#2a4a7a"},
	# ---- 2단계: 막 전용 몹
	"babysp": {"body": "spider", "c": "#4a3a2e", "c2": "#6a5440", "pat": "spots", "size": 0.6},
	"leadsp": {"body": "spider", "c": "#2a2020", "c2": "#6a2a22", "pat": "plates", "size": 1.4, "fangs": "#e8c060"},
	"rskel": {"body": "human", "skin": "#e0d8c0", "head": "skull", "torso": "#3a3a40", "legs": "#e0d8c0", "wep": "sword", "eye": "#7dff9a", "thin": 1},
	"rskarch": {"body": "human", "skin": "#e0d8c0", "head": "skull", "torso": "#3a4a3a", "legs": "#e0d8c0", "wep": "bow", "eye": "#7dff9a", "thin": 1},
	"raisepr": {"body": "human", "skin": "#c8c0b0", "head": "hood", "gear": "#e8e0c8", "robe": "#d8d0b8", "wep": "staff", "orb": "#7dff9a", "eye": "#7dff9a"},
	"painpr": {"body": "human", "skin": "#c8c0b0", "head": "hood", "gear": "#5a1018", "robe": "#4a0c14", "wep": "staff", "orb": "#ff3a4a", "eye": "#ff3a4a"},
	"flamewr": {"body": "human", "skin": "#3a2018", "head": "bare", "torso": "#3a2018", "legs": "#2a1610", "wep": "claws", "crack": "#ffb040", "eye": "#fff0a0", "bulk": 1.1},
	"lavacst": {"body": "human", "skin": "#3a2018", "head": "hood", "gear": "#2a1a14", "robe": "#3a1a10", "wep": "staff", "orb": "#ff5a1a", "eye": "#ffb040"},
	"rdesert": {"body": "human", "skin": "#c8b088", "head": "turban", "gear": "#6a4a2a", "torso": "#8a6a44", "legs": "#c8b088", "wep": "sword", "eye": "#7dff9a", "thin": 1},
	"rsandarch": {"body": "human", "skin": "#c8b088", "head": "turban", "gear": "#8a5a3a", "torso": "#a08050", "legs": "#c8b088", "wep": "bow", "eye": "#7dff9a", "thin": 1},
	"shadowas": {"body": "human", "skin": "#5a4a5a", "head": "hood", "gear": "#1a141e", "torso": "#241c2a", "legs": "#1a141e", "wep": "claws", "eye": "#c070ff", "thin": 1},
	"frostwr": {"body": "human", "skin": "#8ab0d0", "head": "bare", "torso": "#4a6a8a", "legs": "#34506a", "wep": "claws", "crack": "#bfe8ff", "eye": "#ffffff", "bulk": 1.1},
	"blizsh": {"body": "human", "skin": "#c8d8e8", "head": "hood", "gear": "#e8f0f8", "robe": "#c8d8e8", "wep": "staff", "orb": "#8fe3ff", "eye": "#3a6a9a"},
	"icecorp": {"body": "human", "skin": "#a8c8e0", "head": "bare", "torso": "#6a8aa8", "legs": "#4a6a88", "wep": "claws", "hunch": 0.8, "eye": "#ffffff", "rock": 1},
}


func _c(s) -> Color:
	return Color.html(str(s))


func _hash(x: int, y: int, k: int) -> float:
	var h := (x * 374761393 + y * 668265263 + k * 1442695041) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 10000) / 10000.0


func _put(x: int, y: int, c: Color, depth: float) -> void:
	if x < 0 or y < 0 or x >= W or y >= H:
		return
	var i := y * W + x
	if depth < zbuf[i]:
		return
	zbuf[i] = depth
	img.set_pixel(x, y, c)


## 3D 점 → (화면 x, 화면 y, 깊이). 앞쪽(화면 아래)·위쪽일수록 깊이가 커요 (가까움)
func proj(fx: float, ry: float, z: float) -> Vector3:
	var g: Vector2 = f * fx + rt * ry
	return Vector3(cx + g.x, cy + g.y * 0.6 - z, g.y + z * 0.45)


## 구. o: pat(spots·crack·glow·rock·plates·silk·stripes) glow(색) emit(빛남) metal
func ball(p: Vector3, r: float, base: Color, o := {}) -> void:
	var ln := L.normalized()
	var s := proj(p.x, p.y, p.z)
	var pat := str(o.get("pat", ""))
	var key := int(o.get("key", 0))
	var emit := bool(o.get("emit", false))
	for py in range(int(s.y - r) - 1, int(s.y + r) + 2):
		for px in range(int(s.x - r) - 1, int(s.x + r) + 2):
			var dx := (px + 0.5 - s.x) / r
			var dy := (py + 0.5 - s.y) / (r * 0.94)
			var d2 := dx * dx + dy * dy
			if d2 >= 1.0:
				continue
			var nz := sqrt(1.0 - d2)
			var c: Color
			if emit:
				c = base.lerp(Color.WHITE, 0.45 * nz)
			else:
				var diff := clampf(Vector3(dx, dy, nz).dot(ln), 0.0, 1.0)
				c = base * (0.34 + 0.76 * diff)
				if o.get("metal", false) and diff > 0.85:
					c = c.lightened(0.35)
				elif diff > 0.94:
					c = c.lightened(0.18)
				var h := _hash(px, py, key)
				if h < 0.13:
					c = c.darkened(0.22)
				elif h > 0.94:
					c = c.lightened(0.1)
				# 무늬 (구 중심 기준 좌표를 방향에 맞춰 돌려요)
				var u := dx * f.x + dy * f.y
				var v := -dx * f.y + dy * f.x
				match pat:
					"spots":
						if _hash(int(u * 4 + 9), int(v * 4 + 9), key + 7) < 0.25:
							c = c.darkened(0.3)
					"stripes":
						if absf(sin(u * 9.0)) < 0.3:
							c = c.darkened(0.35)
					"glow", "crack":
						var k1 := absf(sin(u * 5.0 + sin(v * 4.0) * 1.4))
						var k2 := absf(sin(v * 4.5 + u * 1.5 + 1.0))
						var kk := minf(k1, k2)
						var gc: Color = o.get("glow", Color(1, 0.6, 0.2))
						if kk < 0.17 and d2 < 0.92:
							c = gc.lerp(Color.WHITE, 0.25) * (0.8 + 0.2 * nz)
						elif kk < 0.32 and d2 < 0.92:
							c = c.lerp(gc, 0.4)
					"rock":
						if _hash(int(u * 3 + 9), int(v * 3 + 9), key + 3) < 0.3:
							c = c.darkened(0.18)
						if absf(sin(u * 6.0 + v * 2.0)) < 0.08:
							c = c.darkened(0.4)
					"plates":
						if absf(sin(u * 4.5)) < 0.12 or absf(sin(v * 4.5)) < 0.12:
							c = c.darkened(0.45)
					"silk":
						if absf(sin(u * 7.0 + v * 3.0)) < 0.25:
							c = c.lightened(0.15)
						elif absf(sin(v * 6.0 - u * 2.0)) < 0.15:
							c = c.darkened(0.12)
			c.a = 1.0
			_put(px, py, c, s.z + nz * r * 0.9)


## 관절 이은 막대 (작은 구를 줄지어 찍어요)
func rod(a: Vector3, b: Vector3, r: float, c: Color, o := {}) -> void:
	var dl := a.distance_to(b)
	var n := int(dl / maxf(0.5, r * 0.6)) + 1
	for i in n + 1:
		var t := float(i) / n
		ball(a.lerp(b, t), r, c, o)


# ------------------------------------------------------------------ 거미
func spider(sp: Dictionary) -> void:
	var s := float(sp.get("size", 1.0))
	var lg := float(sp.get("leg", 1.0))
	var carap := _c(sp.c)
	var abd := _c(sp.c2)
	var legc := carap.lightened(0.08)
	var hips := [5.0, 3.0, 1.0, -1.0]
	var knees := [10.0, 4.5, -2.0, -7.5]
	var feet := [16.0, 7.0, -6.0, -15.0]
	for side in [-1.0, 1.0]:
		for i in 4:
			var h := Vector3(hips[i] * s, 3.5 * s * side, 7.0 * s)
			var k := Vector3(knees[i] * s * lg, 13.0 * s * lg * side, 10.5 * s)
			var ft := Vector3(feet[i] * s * lg, 19.5 * s * lg * side, 0.0)
			rod(h, k, 1.0 * s, legc)
			rod(k, ft, 0.7 * s, legc)
	var pat := str(sp.get("pat", "spots"))
	var gc := _c(sp.get("glow", "#ff9a3a"))
	ball(Vector3(-8.0 * s, 0, 10.0 * s), 11.0 * s, abd, {"pat": pat, "glow": gc, "key": 1, "metal": pat == "plates"})
	if pat == "quills":   # 가시털: 배에서 뒤·위로 가시
		for q in 7:
			var a := -1.2 + q * 0.4
			var base := Vector3(-8.0 * s + cos(a) * -4.0 * s, sin(a) * 8.0 * s, 16.0 * s)
			rod(base, base + Vector3(-4.0 * s, sin(a) * 4.0 * s, 6.0 * s), 0.6, Color(0.85, 0.78, 0.62))
	ball(Vector3(3.0 * s, 0, 7.0 * s), 6.0 * s, carap, {"key": 2, "metal": pat == "plates"})
	ball(Vector3(8.5 * s, 0, 6.0 * s), 4.6 * s, carap * 0.92, {"key": 3})
	if sp.has("fangs"):
		for side in [-1.0, 1.0]:
			rod(Vector3(11.5 * s, 1.3 * s * side, 5.0 * s), Vector3(13.5 * s, 1.0 * s * side, 1.5 * s), 0.9 * s, _c(sp.fangs))
	if f.y > -0.25:   # 눈: 앞을 볼 때
		var ec := Color(1, 0.25, 0.15)
		for e in [[-1.6, 1.0], [1.6, 1.0], [-0.7, 2.2], [0.7, 2.2]]:
			var p := proj(12.5 * s, e[0] * s, (6.0 + e[1] * 0.6) * s)
			_put(int(p.x), int(p.y), ec, 9999.0)


# ------------------------------------------------------------------ 네발 짐승
func beast(sp: Dictionary) -> void:
	var s := float(sp.get("size", 1.0))
	var c := _c(sp.c)
	var c2 := _c(sp.c2)
	var o := {"pat": "glow" if sp.has("glow") else "", "glow": _c(sp.get("glow", "#ffffff")), "key": 4}
	for side in [-1.0, 1.0]:
		for fx in [5.0, -5.0]:
			rod(Vector3(fx * s, 2.6 * s * side, 6.0 * s), Vector3((fx + 1.0) * s, 2.8 * s * side, 0.0), 1.3 * s, c * 0.85)
	for i in 5:
		var fx := -6.0 + i * 3.0
		ball(Vector3(fx * s, 0, 8.0 * s), (4.4 - absf(fx) * 0.08) * s, c, o)
	ball(Vector3(-1.0 * s, 0, 6.2 * s), 3.4 * s, c2, {"key": 5})   # 배
	ball(Vector3(10.0 * s, 0, 10.5 * s), 3.8 * s, c, o)
	ball(Vector3(13.0 * s, 0, 9.5 * s), 2.2 * s, c2, {"key": 6})   # 주둥이
	var ear := float(sp.get("ear", 1.0))
	for side in [-1.0, 1.0]:
		rod(Vector3(9.5 * s, 2.0 * s * side, 13.0 * s), Vector3(8.8 * s, 2.6 * s * side, (13.0 + 4.0 * ear) * s), 1.0 * s, c)
	match str(sp.get("tail", "thin")):
		"bushy":
			for i in 6:
				ball(Vector3((-10.0 - i * 1.6) * s, 0, (9.0 + i * 0.9) * s), (2.4 + i * 0.25) * s, c2 if i == 5 else c, {"key": 7})
		"long":
			rod(Vector3(-10.0 * s, 0, 8.0 * s), Vector3(-19.0 * s, 0, 12.0 * s), 1.3 * s, c)
		_:
			rod(Vector3(-10.0 * s, 0, 8.0 * s), Vector3(-17.0 * s, 0, 5.0 * s), 0.7 * s, c2.lightened(0.2))
	if f.y > -0.25:
		for side in [-1.0, 1.0]:
			var p := proj(12.0 * s, 1.5 * s * side, 11.5 * s)
			_put(int(p.x), int(p.y), Color(0.1, 0.06, 0.05) if not sp.has("glow") else _c(sp.glow), 9999.0)


# ------------------------------------------------------------------ 사람형
func human(sp: Dictionary) -> void:
	var b := float(sp.get("bulk", 1.0))
	var hh := float(sp.get("h", 1.0))
	var hunch := float(sp.get("hunch", 0.0))
	var thin := 0.7 if sp.has("thin") else 1.0
	var skin := _c(sp.skin)
	var torso := _c(sp.get("torso", sp.get("robe", "#666666")))
	var legs := _c(sp.get("legs", sp.get("robe", "#444444")))
	var crack := sp.has("crack")
	var bo := {"pat": "crack" if crack else ("rock" if sp.has("rock") else ""), "glow": _c(sp.get("crack", "#ff7a2a")), "key": 11}
	# 다리
	for side in [-1.0, 1.0]:
		var hip := Vector3(0, 3.0 * b * side, 11.0 * hh)
		var foot := Vector3(1.2 * side, 3.4 * b * side, 1.2)
		rod(hip, foot, 2.5 * b * thin, legs, bo)
		ball(foot + Vector3(0.8, 0, -0.2), 1.6 * b, legs.darkened(0.3), {"key": 12})
	# 로브
	if sp.has("robe"):
		var rc := _c(sp.robe)
		for i in 7:
			var z := (3.0 + i * 1.5) * hh
			ball(Vector3(hunch * (z - 12.0) * 0.3, 0, z), (7.2 - i * 0.3) * b, rc, {"key": 13 + i})
	# 몸통
	var lean := func(z: float) -> float: return hunch * (z - 11.0 * hh) * 0.55
	for i in 3:
		var z: float = [13.0, 16.5, 19.5][i] * hh - hunch * i * 1.6
		ball(Vector3(lean.call(z), 0, z), [5.4, 6.2, 6.0][i] * b * (0.85 if sp.has("thin") else 1.0), torso, bo.merged({"key": 20 + i}))
	var shz := 20.0 * hh - hunch * 3.0
	var shx: float = lean.call(shz)
	# 날개 (불사조 무희)
	if sp.has("wings"):
		var wc := _c(sp.wings)
		for side in [-1.0, 1.0]:
			for k in 6:
				var a := 0.2 + k * 0.22
				rod(Vector3(shx - 2.0, 3.0 * side, shz), Vector3(shx - 4.0, (5.0 + 9.0 * cos(a)) * side, shz + 10.0 * sin(a)), 1.1, wc, {"emit": true})
	# 팔
	var hr := Vector3(shx + 3.5, 7.4 * b, 12.5 * hh)
	var hl := Vector3(shx + 3.0, -7.4 * b, 12.5 * hh)
	var wep := str(sp.get("wep", ""))
	if wep in ["bow", "xbow", "staff", "censer", "fan"]:
		hr = Vector3(shx + 5.0, 4.6 * b, 14.0 * hh)
	if wep == "bow":
		hl = Vector3(shx + 6.0, -2.5 * b, 16.0 * hh)
	var arm := torso if sp.has("robe") or crack or sp.has("rock") else skin
	var ar := 2.1 * b * thin
	for pr in [[Vector3(shx, 6.6 * b, shz), hr], [Vector3(shx, -6.6 * b, shz), hl]]:
		rod(pr[0], pr[1], ar, arm, bo)
		ball(pr[1], ar * 1.15, skin, bo.merged({"key": 30}))
	# 무기
	var wc := _c(sp.get("wepc", "#c8ccd2"))
	var wood := Color(0.45, 0.3, 0.18)
	var oc := _c(sp.get("orb", "#ffffff"))
	match wep:
		"sword":
			rod(hr, hr + Vector3(5.0, 0.5, 10.0) * hh, 0.9, wc, {"metal": true, "emit": sp.has("wepc")})
			rod(hr + Vector3(0.6, -1.6, 0.8), hr + Vector3(0.6, 1.8, 0.8), 0.7, Color(0.75, 0.6, 0.3))
		"axe":
			rod(hr + Vector3(-1, 0, -2), hr + Vector3(3.0, 0, 14.0) * hh, 0.9, wood)
			for k in 4:
				ball(hr + Vector3(4.0 + k * 0.4, 0, (10.0 + k * 1.3) * hh), 2.0 + (1.5 - absf(k - 1.5)) * 0.6, Color(0.6, 0.6, 0.65), {"metal": true})
		"club":
			rod(hr, hr + Vector3(4.0, 0, 12.0) * hh, 1.4 * b, wood.lightened(0.1), {"pat": "rock", "key": 40})
		"hammer":
			rod(hr + Vector3(-1, 0, -2), hr + Vector3(3.0, 0, 14.0) * hh, 0.9, wood)
			rod(hr + Vector3(3.0, -3.0, 14.0 * hh), hr + Vector3(3.0, 3.0, 14.0 * hh), 2.6, Color(0.55, 0.6, 0.68), {"metal": true})
		"staff":
			rod(Vector3(hr.x, hr.y, 1.0), Vector3(hr.x, hr.y, 30.0 * hh), 0.8, wood)
			ball(Vector3(hr.x, hr.y, 31.5 * hh), 2.3, oc, {"emit": true})
		"censer":
			rod(hr, hr + Vector3(2.0, 0, -4.0), 0.4, Color(0.7, 0.65, 0.5))
			ball(hr + Vector3(2.0, 0, -6.0), 2.0, oc, {"emit": true})
		"torch":
			rod(hr, hr + Vector3(1.5, 0, 6.0), 0.8, wood)
			ball(hr + Vector3(1.8, 0, 8.0), 2.2, oc, {"emit": true})
			ball(hr + Vector3(1.8, 0, 10.0), 1.3, oc.lerp(Color(1, 1, 0.7), 0.5), {"emit": true})
		"bow":
			for k in 9:
				var t := (k - 4) / 4.0
				ball(hl + Vector3(1.5 - t * t * 1.5, 0, t * 8.0), 0.8, wood.lightened(0.15))
			rod(hl + Vector3(0, 0, 8.0), hl + Vector3(0, 0, -8.0), 0.3, Color(0.9, 0.9, 0.85))
		"xbow":
			rod(hr + Vector3(-2, 0, 0), hr + Vector3(7, 0, 0.5), 0.9, wood)
			rod(hr + Vector3(5, -3.5, 0.5), hr + Vector3(5, 3.5, 0.5), 0.6, Color(0.6, 0.6, 0.65))
		"bone":
			rod(hr + Vector3(0, 0, -1), hr + Vector3(1.5, 0, 5.0), 0.8, Color(0.9, 0.86, 0.75))
		"fan":
			for k in 7:
				var a := -0.9 + k * 0.3
				rod(hr, hr + Vector3(2.0, sin(a) * 5.0, 3.0 + cos(a) * 4.0), 0.6, Color(1, 0.8, 0.4), {"emit": true})
		"claws":
			for h in [hr, hl]:
				for k in 3:
					rod(h, h + Vector3(2.5, (k - 1) * 0.8, -1.5), 0.35, Color(0.95, 0.92, 0.85))
	if str(sp.get("off", "")) == "shield":
		var sc2 := _c(sp.get("offc", "#666666"))
		for k in 5:
			ball(hl + Vector3(1.8 + k * 0.15, 0, -1.0 + k * 0.4), 4.2 * b, sc2, {"metal": true, "key": 50})
		ball(hl + Vector3(3.0, 0, 0), 1.2 * b, Color(0.8, 0.7, 0.4), {"metal": true})
	# 머리
	var hz := 24.5 * hh - hunch * 5.0
	var hx: float = lean.call(hz) + hunch * 2.0
	var hrad := 4.6 * (0.8 if sp.has("small_head") else 1.0) * (1.0 + (b - 1.0) * 0.4)
	var head := Vector3(hx, 0, hz)
	ball(head, hrad, skin, {"key": 60, "pat": bo.pat, "glow": bo.glow})
	var gear := _c(sp.get("gear", "#555555"))
	match str(sp.get("head", "bare")):
		"skull":
			pass
		"helmet":
			ball(head + Vector3(-0.6, 0, 1.0), hrad * 1.12, gear, {"metal": true, "key": 61})
		"hood":
			ball(head + Vector3(-1.0, 0, 0.9), hrad * 1.22, gear, {"key": 62})
		"turban":
			ball(head + Vector3(-0.4, 0, 1.6), hrad * 1.05, gear, {"pat": "stripes", "key": 63})
		"horn":
			ball(head + Vector3(-0.6, 0, 1.0), hrad * 1.1, gear, {"metal": true, "key": 64})
			for side in [-1.0, 1.0]:
				rod(head + Vector3(0, 2.6 * side, 2.6), head + Vector3(-1.5, 4.5 * side, 6.5), 0.8, Color(0.85, 0.8, 0.7))
		"crown":
			for k in 5:
				var a := k * TAU / 5.0
				ball(head + Vector3(cos(a) * 2.6, sin(a) * 2.6, 3.2), 0.9, gear, {"metal": true})
	if f.y > -0.25:   # 얼굴: 앞을 볼 때 눈 두 개
		var ec := _c(sp.get("eye", "#201010"))
		for side in [-1.0, 1.0]:
			var p := proj(hx + hrad * 0.82, 1.3 * side * hrad / 3.6, hz + 0.3)
			_put(int(p.x), int(p.y), ec, 9999.0)
			if str(sp.get("head", "")) == "skull":
				_put(int(p.x), int(p.y) + 1, Color(0.1, 0.08, 0.06), 9998.0)


# ------------------------------------------------------------------ 시트
func _frame(sp: Dictionary, dir: int) -> Image:
	img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	zbuf = PackedFloat32Array()
	zbuf.resize(W * H)
	zbuf.fill(-99999.0)
	var a := dir * PI / 4.0
	f = Vector2(cos(a), sin(a))
	rt = Vector2(-sin(a), cos(a))
	match str(sp.body):
		"spider": spider(sp)
		"beast": beast(sp)
		_: human(sp)
	var out := img.duplicate()
	for y in H:
		for x in W:
			if img.get_pixel(x, y).a > 0.0:
				continue
			for o in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				var qx: int = x + o[0]
				var qy: int = y + o[1]
				if qx >= 0 and qy >= 0 and qx < W and qy < H and img.get_pixel(qx, qy).a > 0.0:
					out.set_pixel(x, y, Color(0.07, 0.05, 0.04, 1.0))
					break
	out.resize(W * SC, H * SC, Image.INTERPOLATE_NEAREST)
	return out


func _size(sp: Dictionary) -> void:
	match str(sp.body):
		"spider":
			var s := float(sp.get("size", 1.0)) * maxf(1.0, float(sp.get("leg", 1.0)))
			W = int(ceil(64 * s))
			H = int(ceil(46 * s))
			cx = W / 2.0
			cy = H / 2.0 + 9.0 * s
		"beast":
			var s := float(sp.get("size", 1.0))
			W = int(ceil(60 * s))
			H = int(ceil(44 * s))
			cx = W / 2.0
			cy = H - 8.0 * s
		_:
			var b := float(sp.get("bulk", 1.0))
			var hh := float(sp.get("h", 1.0))
			W = int(ceil(56 * maxf(b, 1.0) + (16 if sp.has("wings") else 0)))
			H = int(ceil(44 * hh + 6))
			cx = W / 2.0
			cy = H - 7.0


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	var n := 0
	for id in SPEC:
		if not only.is_empty() and not id in only:
			continue
		var sp: Dictionary = SPEC[id]
		_size(sp)
		var sheet := Image.create(W * SC * 8, H * SC, false, Image.FORMAT_RGBA8)
		sheet.fill(Color(0, 0, 0, 0))
		for d in 8:
			sheet.blit_rect(_frame(sp, d), Rect2i(0, 0, W * SC, H * SC), Vector2i(d * W * SC, 0))
		sheet.save_png(ProjectSettings.globalize_path("res://art/enemies/%s8.png" % id))
		n += 1
	print("mobgen ", n)
	quit()
