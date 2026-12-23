class_name HeroSprite
extends Node2D
## 웹판 drawH2 를 옮긴 영웅 그림. data/h2meta.json 의 프레임 정보를 써요.
## 프레임 = [x, y, w, h, 기준점x, 기준점y, (뒤집힘)]

const STANCE := {"trk": -1, "sni": -1, "ele": 1, "nec": -1, "pri": 1, "glad": -1}
const FRONT_IDLE := ["sni", "trk"]
const SKIP0 := ["sni"]
const SKILL_DUR := {
	"glad": [0.55, 0.5, 0.45, 0.95], "nec": [0.5, 0.5, 0.6, 0.6], "pri": [0.55, 0.6, 0.55, 0.75],
	"ele": [0.5, 0.6, 0.6, 0.8], "sni": [0.5, 0.7, 0.5, 0.8], "trk": [0.45, 0.5, 0.55, 0.8],
}
const PLACEHOLDER_COL := {"barb": "#b5532f", "gun": "#c9a24a", "pal": "#d9cf9a", "bard": "#8fb4ff"}

var hero := "glad"
var face := 0.0           # 바라보는 각도 (0 = 오른쪽)
var moving := false
var hurt := 0.0
var scale_k := 1.0
var drop := 0.0            # 뛰어내리는 동안: 아래 바닥까지 남은 높이 (그림자가 바닥에 붙게)
var lift := 0.0:           # 땅에서 떠 있는 높이 (scripts/height.gd). 그림자는 땅에 남아요
	set(v):
		lift = v
		position.y = -v
var nbr := ""             # 빌드 (일부 스킬 그림이 빌드에 따라 달라요)

var _t := 0.0
var _atk_t0 := -99.0
var _atk_dur := 0.3
var _sk_key := ""
var _sk_t0 := -99.0
var _sk_dur := 0.5
var _meta: Dictionary = {}
var _tex: Texture2D
var _v2_tex: Texture2D          # 새 SD 그림 (영상에서 뽑은 8방향 걷기·대기). data/h2meta.json 의 <영웅>.v2

## 테두리: 막 배경과 반대되는 옅은 색 (world.gd 가 막에 들어갈 때 정해요). a = 진하기
static var outline := Color(0, 0, 0, 0.0)
static var _omat: ShaderMaterial
## 새 SD 그림(v2) 이 어두운 맵에서 묻히지 않게: 테두리 두께·진하기, 밝기, 발밑 그림자 진하기
static var pop := true
const POP_W := 0.7   # 0.5 는 작은 화면(1280)에서 선이 끊겨 보여요
const POP_A := 0.8
const POP_LIGHT := 1.14
const POP_SHADOW := 0.62

# ---- 공격·스킬 자세 (검투사): data/h2meta.json 의 v2.act = {tex, p: {자세 이름: 8방향 프레임}}
var _act_tex: Texture2D
var _act: Dictionary = {}
var combo := -1            # 평타 몇 타째 (0~2). 1.4초 쉬면 처음부터
var _nq := -1              # 쌍검 Q 몇 번째 (0~2)
var _nq_t := -99.0
var _atk_end := true       # 평타 자세가 끝났는가 (걷다가 멈췄을 때 다시 나오지 않게)
var _spin_only := false    # 대검 Q: 한 바퀴만 더 (핵심 룬으로 한 번 더 도는 것)
var slam := 0.45           # 대검 R: 뛰어올라 내려찍을 때까지 (skills.gd 가 알려 줘요)
var remote := false        # 다른 사람 캐릭터: 쌍검 E·R 연속 베기를 스스로 이어 가요
var _air_t0 := -99.0       # 쌍검 E·R: 적 위에서 베는 한 번
var _air_dur := 0.15
var _air_k := 0            # 0 가로 베기 · 1 교차 베기 · 2 두 검 찌르기
var _stop := 0.0           # 히트스탑: 이 동안 그림만 멈춰요 (게임은 그대로)
var _hop := 0.0            # 동작 때문에 떠 있는 높이 (그림자는 땅에)
var _trail: Array = []     # 잔상 [자리, 프레임, 뒤집힘, 시각]
var _trail_t := 0.0


static func outline_mat() -> ShaderMaterial:
	if _omat == null:
		_omat = ShaderMaterial.new()
		_omat.shader = load("res://shaders/outline.gdshader")
	return _omat


## 같은 그림을 상하좌우로 조금씩 밀어서 한 가지 색으로 찍어요 → 바깥에 얇은 테두리
static func stamp(ci: CanvasItem, tex: Texture2D, dst: Rect2, src: Rect2, w := 1.6, k := 1.0) -> void:
	if outline.a <= 0.0:
		return
	var c := Color(outline.r + 4.0, outline.g + 4.0, outline.b + 4.0, outline.a * k)
	for o in [Vector2(w, 0), Vector2(-w, 0), Vector2(0, w), Vector2(0, -w)]:
		ci.draw_texture_rect_region(tex, Rect2(dst.position + o, dst.size), src, c)


func _enter_tree() -> void:
	material = outline_mat()


## 빌드마다 다른 새 SD 그림: 영웅 → {빌드: data/h2meta.json 의 이름} (없는 빌드는 영웅 기본 v2)
const V2_BUILD := {"glad": {"great": "gladg"}, "gun": {"cannon": "gunh"}}
var _v2: Dictionary = {}
func setup(h: String, b := "") -> void:
	hero = h
	_meta = DB.h2meta.get(h, {})
	_tex = DB.tex("res://art/heroes/%s.png" % h) if _meta.has("a") else null   # 예전 그림 (새 SD 그림만 있는 영웅은 없어요)
	var key: String = (V2_BUILD.get(h, {}) as Dictionary).get(b, h)
	_v2 = (DB.h2meta.get(key, {}) as Dictionary).get("v2", _meta.get("v2", {}))
	_v2_tex = DB.tex("res://art/heroes/%s.png" % _v2.tex) if not _v2.is_empty() else null
	var ac: Dictionary = _v2.get("act", {})
	_act = ac.get("p", {})
	_act_tex = DB.tex("res://art/heroes/%s.png" % ac.tex) if not ac.is_empty() else null
	if _act_tex == null:
		_act = {}


func play_attack(dur: float) -> void:
	combo = (combo + 1) % 3 if _t - _atk_t0 < 1.4 else 0
	_sk_key = ""
	_air_t0 = -99.0
	_atk_t0 = _t
	_atk_end = false
	_atk_dur = maxf(0.12, dur)


## 쌍검 E·R: 적 바로 위에서 한 번 베기 (skills.gd 의 _dance 가 순간이동할 때마다)
func play_air(k: int, dur: float) -> void:
	_air_k = k
	_air_t0 = _t
	_air_dur = dur


## 히트스탑: 때린 사람 그림만 잠깐 멈춰요 (멀티 때문에 게임 전체는 안 멈춰요)
func hitstop(s: float) -> void:
	_stop = maxf(_stop, s)


func play_skill(i: int, again := false) -> void:
	if i == 0:
		_nq = (_nq + 1) % 3 if _t - _nq_t < 3.4 else 0
		_nq_t = _t
	_spin_only = again
	_atk_t0 = -99.0
	_air_t0 = -99.0
	slam = 0.45
	_sk_key = ["q", "w", "e", "r"][i]
	_sk_t0 = _t
	var d: Array = SKILL_DUR.get(hero, [0.5, 0.5, 0.5, 0.8])
	_sk_dur = d[i]


func skill_time(i: int) -> float:
	var d: Array = SKILL_DUR.get(hero, [0.5, 0.5, 0.5, 0.8])
	return d[i]


func _process(dt: float) -> void:
	hurt = maxf(0.0, hurt - dt)
	if _stop > 0.0:
		_stop -= dt
	else:
		_t += dt
	queue_redraw()


func _dir8(f: float) -> int:
	var a := atan2(sin(f), cos(f))
	return (int(round(a / (PI / 4.0))) % 8 + 8) % 8


func _skill_anim(k: String) -> String:
	if hero == "pri":
		return {"q": "cast", "w": "buff", "e": "cast", "r": "buff"}[k]
	if hero == "sni" and k == "q":
		return "qa" if nbr == "flag" else "atk"
	if hero == "trk" and k == "w" and nbr == "shot":
		return ""
	return k


func _draw() -> void:
	_draw_main()
	var o := get_parent()
	var bf = o.get("buff") if o != null else null
	if bf is Dictionary and not bool(o.get("dead")):   # 상태이상 표시 (sheet_fx.gd status_draw)
		var st := {}
		if bf.has("stun"): st["stun"] = true
		if bf.has("chill") or bf.has("hazslow"): st["ice"] = true
		if float(o.get("pois_t") if o.get("pois_t") != null else 0.0) > 0.0: st["poison"] = true
		if not st.is_empty():
			SheetFX.status_draw(self, _t, 16.0 * scale_k, 66.0 * scale_k, 18.0 * scale_k, st)


func _draw_main() -> void:
	var ps: Dictionary = _pose() if not _act.is_empty() else {}
	_hop = float(ps.get("hop", 0.0)) * scale_k
	# 그림자
	var v2p := pop and _v2_tex != null
	draw_set_transform(Vector2(0, 14 + lift + drop), 0, Vector2(1, 0.36) * (1.0 - minf(0.4, (lift + _hop) / 200.0)))
	draw_circle(Vector2.ZERO, 22.0 if v2p else 20.0, Color(0, 0, 0, POP_SHADOW if v2p else 0.42))
	draw_set_transform(Vector2.ZERO)
	if _v2_tex:
		if not ps.is_empty():
			_draw_act(ps)
		else:
			_draw_trail()
			_draw_v2(_dir8(face))
		return
	if _tex == null:
		_draw_placeholder()
		return
	var A: Dictionary = _meta["a"]
	var c := cos(face)
	var d := _dir8(face)
	var side := absf(c) > 0.38
	var fr: Array = []
	var flip := c < 0
	var sy := 0.0
	var by := 0.0
	var nm := "dir"
	var last_act := maxf(_atk_t0 + _atk_dur, _sk_t0 + _sk_dur)
	var combat := _t - last_act < 1.4
	if _sk_key != "" and _t - _sk_t0 < _sk_dur:
		var kk := _skill_anim(_sk_key)
		if kk != "" and A.has(kk):
			var L: Array = A[kk]
			if hero in SKIP0 and L.size() > 2:
				L = L.slice(1)
			nm = kk
			fr = L[mini(L.size() - 1, int((_t - _sk_t0) / _sk_dur * L.size()))]
	if fr.is_empty() and A.has("atk") and _t - _atk_t0 < _atk_dur:
		var L2: Array = A["atk"]
		nm = "atk"
		fr = L2[mini(L2.size() - 1, int((_t - _atk_t0) / _atk_dur * L2.size()))]
	if fr.is_empty() and moving:
		if hero == "pri":
			fr = (A["wdir"] if int(_t * 6) % 2 == 1 else A["dir"])[d]
			flip = false
			by = -absf(sin(_t * 12)) * 1.5
		elif side and A.has("walk"):
			nm = "walk"
			var W: Array = A["walk"]
			fr = W[int(_t * 10) % W.size()]
		else:
			fr = A["dir"][d]
			flip = false
			by = -absf(sin(_t * 11)) * 2.2
	if fr.is_empty() and combat and side and A.has("atk") and STANCE.has(hero):
		nm = "atk"
		var L3: Array = A["atk"]
		var k: int = STANCE[hero]
		fr = L3[L3.size() + k if k < 0 else k]
		sy = 1.0 + sin(_t * 3.2) * 0.01
	if fr.is_empty():
		var front_idle := hero in FRONT_IDLE
		if hero == "pri":
			fr = (A["dir2"] if int(_t * 1.3) % 2 == 1 else A["dir"])[d]
			flip = false
		elif A.has("idle") and ((d == 2) if front_idle else (d in [0, 1, 3, 4])):
			nm = "idle"
			var I: Array = A["idle"]
			fr = I[int(_t * 7) % I.size()]
			flip = false if front_idle else (d == 3 or d == 4)
		else:
			fr = A["dir"][d]
			flip = false
			sy = 1.0 + sin(_t * 3.2) * 0.012
	var m: Dictionary = _meta.get("m", {})
	var K: float = float(_meta["s"]) * scale_k * float(m.get(nm, 1.0))
	var fl := (fr.size() > 6 and int(fr[6]) == 1) != flip
	var sx := -1.0 if fl else 1.0
	draw_set_transform(Vector2(0, 16 * scale_k + by), 0, Vector2(sx, sy if sy != 0.0 else 1.0))
	var src := Rect2(fr[0], fr[1], fr[2], fr[3])
	var dst := Rect2(-float(fr[4]) * K, -float(fr[5]) * K, float(fr[2]) * K, float(fr[3]) * K)
	var mod := Color(1.8, 1.8, 1.8) if hurt > 0.04 else Color.WHITE
	stamp(self, _tex, dst, src)
	draw_texture_rect_region(_tex, dst, src, mod)
	draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- 공격·스킬 자세 (검투사)
## 지금 보여 줄 자세. 비어 있으면 평소처럼 걷기·대기
## n 자세 이름 · d 방향(0~7) · fl 좌우 뒤집기 · hop 뜬 높이 · fwd 앞으로 내민 거리 · sx, sy 찌그러짐 · tr 잔상 남기기
func _pose() -> Dictionary:
	var d := _dir8(face)
	var great := _act.has("spin")
	# 쌍검 E·R: 적 위에서 베기
	var at := _t - _air_t0
	if at < _air_dur + 0.16:
		return _air_pose(_air_k, at / _air_dur, d)
	# 스킬
	var st := _t - _sk_t0
	match _sk_key:
		"q":
			if great:   # 왼쪽 → 오른쪽으로 휘두르고, 이어서 한 바퀴
				var n := 0.0
				if _spin_only:
					if st >= 0.36:
						return {}
					n = 8.0 * st / 0.34
				else:
					if st >= 0.56:
						return {}
					n = -2.0 + 4.0 * minf(1.0, st / 0.15) + (6.0 * clampf((st - 0.19) / 0.31, 0.0, 1.0))
				return {"n": "spin", "d": posmod(d + int(roundf(n)), 8), "hop": 3.0 * sin(minf(1.0, st / 0.5) * PI), "sx": 1.05}
			if st < 0.34:   # 섬광 찌르기: 1 교차하며 숙이기 · 2 위로 풀기 · 3 사선으로 긋기
				return {"n": ["q1", "q2", "q3"][maxi(0, _nq)], "d": d, "fwd": 4.0, "tr": st < 0.2}
		"w":
			if great:   # 패링: 칼을 세워 막아요
				if st < 0.6 and (st < 0.3 or not moving):
					return {"n": "parry", "d": d, "fwd": -3.0 * (1.0 - minf(1.0, st / 0.12)), "sy": 1.0 - 0.06 * (1.0 - minf(1.0, st / 0.1))}
			elif st < 0.24:   # 잔상 회피
				return {"n": "w", "d": d, "tr": st < 0.17}
		"e":
			if great:   # 달려가 뛰어올랐다가 내려찍기
				var o := get_parent()
				var dsh = o.get("_dash") if o else null
				var fly := dsh is Dictionary and not (dsh as Dictionary).is_empty()
				if st < 0.24 or (fly and st < 0.6):
					return {"n": "air", "d": d, "hop": 34.0 * sin(clampf(st / 0.27, 0.0, 0.9) * PI), "tr": true}
				if st < 0.62 and (st < 0.4 or not moving):
					var q := minf(1.0, (st - 0.24) / 0.12)
					return {"n": "land", "d": d, "sx": 1.1 - 0.1 * q, "sy": 0.86 + 0.14 * q}
			elif remote and st < 0.45:
				return _air_pose(0, fmod(st, 0.15) / 0.15, posmod(d + int(st / 0.15) * 3, 8))
		"r":
			if great:   # 높이 뛰어올라 내려찍기
				var u := st / maxf(0.05, slam)
				if u < 0.14:
					return {"n": "raise", "d": d, "sx": 1.06, "sy": 0.9}
				if u < 1.0:
					var v := (u - 0.14) / 0.86
					return {"n": "air", "d": d, "hop": 105.0 * (1.0 - pow(1.0 - v / 0.6, 2.0) if v < 0.6 else 1.0 - pow((v - 0.6) / 0.4, 2.0)), "tr": v > 0.6}
				var w := st - slam
				if w < 0.5 and (w < 0.16 or not moving):
					var q := minf(1.0, w / 0.14)
					return {"n": "land", "d": d, "sx": 1.14 - 0.14 * q, "sy": 0.8 + 0.2 * q}
			elif remote and st < 2.5:
				var i := int(st / 0.3125)
				return _air_pose(i % 3, fmod(st, 0.3125) / 0.18, posmod(d + i * 3, 8))
	_sk_key = ""   # 여기까지 왔으면 스킬 자세는 끝났어요
	if _atk_end:
		return {}
	# 평타 3타 (맞는 순간은 0.55). 마지막 자세를 잠깐 이어 줘서 다음 타와 이어져요
	var ad := _t - _atk_t0
	var k := ad / _atk_dur
	if k < 1.0 or (ad < _atk_dur + 0.3 and not moving):
		var hit := clampf((k - 0.5) / 0.3, 0.0, 1.0)      # 휘두른 직후 0 → 1
		var pull := -3.0 * clampf(k / 0.3, 0.0, 1.0)       # 휘두르기 전 뒤로 당김
		var push := 9.0 * (1.0 - hit * 0.6)
		var sq := 0.07 * (1.0 - hit)
		var pre := k < 0.5
		if great:
			var a: String = [["raise", "h1"], ["h1", "h2"], ["h2", "h3"]][maxi(0, combo)][0 if pre else 1]
			return {"n": a, "d": d, "fwd": pull if pre else push, "sx": 1.0 if pre else 1.0 + sq, "sy": 0.96 if pre else 1.0 - sq * (1.0 if combo < 2 else -1.0), "hop": 5.0 * (1.0 - hit) if combo == 2 and not pre else 0.0}
		match maxi(0, combo):
			0:   # 두 번 빠르게 찌르기
				return {"n": "t1" if k < 0.42 else "t2", "d": d, "fwd": 8.0 * (1.0 - clampf((k if k < 0.42 else k - 0.42) / 0.42, 0.0, 1.0) * 0.6)}
			1:   # 두 검을 교차했다가 내려 긋기
				return {"n": "xr" if pre else "xd", "d": d, "fwd": pull if pre else push, "sy": 1.0 if pre else 1.0 - sq, "sx": 1.0 if pre else 1.0 + sq}
			_:   # 사선으로 번갈아 긋기
				return {"n": "s1" if k < 0.45 else "s2", "d": d, "fwd": 7.0 * (1.0 - clampf((k if k < 0.45 else k - 0.45) / 0.45, 0.0, 1.0) * 0.6)}
	_atk_end = true
	return {}


## 적보다 살짝 위에서 베는 자세 (k: 0 → 1 이 한 번)
func _air_pose(kind: int, k: float, d: int) -> Dictionary:
	var up := 15.0 * (1.0 - clampf((k - 1.0) / 1.0, 0.0, 1.0))
	match kind:
		0:
			return {"n": "a1", "d": d, "hop": up, "fwd": 5.0, "tr": k < 0.4}
		1:
			return {"n": "xr" if k < 0.4 else "xd", "d": d, "hop": up + (4.0 if k < 0.4 else 0.0), "fwd": 0.0 if k < 0.4 else 6.0}
	return {"n": "a3", "d": d, "hop": up, "fwd": 8.0}


## 지금 화면에 보이는 자리 (움직임은 물리 프레임 사이를 부드럽게 이어 그려서, 그 중간 자리)
var _pa := Vector2.ZERO
var _pb := Vector2.ZERO
func _physics_process(_dt: float) -> void:
	_pa = _pb
	_pb = global_position


func _here() -> Vector2:
	return _pa.lerp(_pb, Engine.get_physics_interpolation_fraction()) if _pa.distance_to(_pb) < 60.0 else global_position


func _draw_act(ps: Dictionary) -> void:
	var fr: Array = _act[ps.n][ps.d]
	var here := _here() - Vector2(0, _hop)
	if ps.get("tr", false) and _t - _trail_t > 0.04:
		_trail_t = _t
		_trail.append([here, fr, _t])
	_draw_trail()
	var K: float = float(_v2.s) * scale_k
	var o := Vector2.from_angle(int(ps.d) * PI / 4.0) * float(ps.get("fwd", 0.0)) * scale_k
	draw_set_transform(Vector2(o.x, 16 * scale_k - _hop + o.y * 0.6), 0, Vector2(float(ps.get("sx", 1.0)), float(ps.get("sy", 1.0))))
	var src := Rect2(fr[0], fr[1], fr[2], fr[3])
	var dst := Rect2(-float(fr[4]) * K, -float(fr[5]) * K, float(fr[2]) * K, float(fr[3]) * K)
	_stamp8(_act_tex, dst, src)
	var lt := POP_LIGHT if pop else 1.0
	draw_texture_rect_region(_act_tex, dst, src, Color(1.8, 1.8, 1.8) if hurt > 0.04 else Color(lt, lt, lt))
	draw_set_transform(Vector2.ZERO)


## 잔상: 지나온 자리에 옅은 그림이 0.3초 동안 남아요
const TRAIL_LIFE := 0.3
func _draw_trail() -> void:
	while not _trail.is_empty() and _t - float(_trail[0][2]) > TRAIL_LIFE:
		_trail.pop_front()
	if _trail.is_empty():
		return
	var here := _here()
	var K: float = float(_v2.s) * scale_k
	for q in _trail:
		var fr: Array = q[1]
		var a := 1.0 - (_t - float(q[2])) / TRAIL_LIFE
		draw_set_transform((q[0] as Vector2) - here + Vector2(0, 16 * scale_k))
		draw_texture_rect_region(_act_tex, Rect2(-float(fr[4]) * K, -float(fr[5]) * K, float(fr[2]) * K, float(fr[3]) * K), Rect2(fr[0], fr[1], fr[2], fr[3]), Color(1.25, 1.35, 1.6, 0.55 * a))
	draw_set_transform(Vector2.ZERO)


## 새 SD 그림: 8방향 걷기 (8프레임, 10장/초) · 8방향 대기 (천천히 숨쉬기)
## 공격·스킬 그림은 아직 없어서, 그동안은 대기 그림이 살짝 커졌다 돌아와요
func _draw_v2(d: int) -> void:
	var V: Dictionary = _v2
	var fr: Array
	var sc := 1.0
	if moving:
		var W: Array = V.w8[d]
		fr = W[int(_t * 10.0) % W.size()]
	else:
		var I: Array = V.i8[d]
		fr = I[int(_t * 1.25) % I.size()]
		var act := -1.0
		if _t - _atk_t0 < _atk_dur:
			act = (_t - _atk_t0) / _atk_dur
		elif _sk_key != "" and _t - _sk_t0 < _sk_dur:
			act = (_t - _sk_t0) / _sk_dur
		if act >= 0.0:
			sc = 1.0 + sin(act * PI) * 0.08
	var K: float = float(V.s) * scale_k
	draw_set_transform(Vector2(0, 16 * scale_k), 0, Vector2(sc, sc))
	var src := Rect2(fr[0], fr[1], fr[2], fr[3])
	var dst := Rect2(-float(fr[4]) * K, -float(fr[5]) * K, float(fr[2]) * K, float(fr[3]) * K)
	if pop:
		_stamp8(_v2_tex, dst, src)
	else:
		stamp(self, _v2_tex, dst, src)
	var lt := POP_LIGHT if pop else 1.0
	draw_texture_rect_region(_v2_tex, dst, src, Color(1.8, 1.8, 1.8) if hurt > 0.04 else Color(lt, lt, lt))
	draw_set_transform(Vector2.ZERO)


## 진한 테두리: 흰 실루엣을 막 테두리 색으로 8방향으로 밀어 찍어요 (대각선도 끊기지 않게)
func _stamp8(tex: Texture2D, dst: Rect2, src: Rect2) -> void:
	if outline.a <= 0.0:
		return
	var c := Color(outline.r + 8.0, outline.g + 8.0, outline.b + 8.0, maxf(outline.a, POP_A))   # 8 이상 = 진한 실루엣 (outline.gdshader)
	var w := POP_W * scale_k
	for a in 8:
		var o := Vector2.from_angle(a * PI / 4.0) * w
		draw_texture_rect_region(tex, Rect2(dst.position + o, dst.size), src, c)


## 아직 그림이 없는 영웅 (바바리안·건슬링거·성기사·바드): 새 스프라이트 시트를 받으면 교체
func _draw_placeholder() -> void:
	var col := Color.html(PLACEHOLDER_COL.get(hero, "#cccccc"))
	if hurt > 0.04:
		col = col.lightened(0.5)
	var bob := -absf(sin(_t * 11)) * 2.0 if moving else 0.0
	draw_rect(Rect2(-11, -30 + bob, 22, 40), col.darkened(0.2))
	draw_circle(Vector2(0, -38 + bob), 10, col)
	var dx := cos(face) * 8
	draw_circle(Vector2(dx, -38 + bob + sin(face) * 3), 2.5, Color(0.1, 0.1, 0.1))
