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
static var _sil := {}            # 그림 → 흰 실루엣 (테두리용)


static func outline_mat() -> ShaderMaterial:
	if _omat == null:
		_omat = ShaderMaterial.new()
		_omat.shader = load("res://shaders/outline.gdshader")
	return _omat


## 같은 그림을 상하좌우로 조금씩 밀어서 한 가지 색으로 찍어요 → 바깥에 얇은 테두리
static func stamp(ci: CanvasItem, tex: Texture2D, dst: Rect2, src: Rect2, w := 1.6) -> void:
	if outline.a <= 0.0:
		return
	var c := Color(outline.r + 4.0, outline.g + 4.0, outline.b + 4.0, outline.a)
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


func play_attack(dur: float) -> void:
	_atk_t0 = _t
	_atk_dur = maxf(0.12, dur)


func play_skill(i: int) -> void:
	_sk_key = ["q", "w", "e", "r"][i]
	_sk_t0 = _t
	var d: Array = SKILL_DUR.get(hero, [0.5, 0.5, 0.5, 0.8])
	_sk_dur = d[i]


func skill_time(i: int) -> float:
	var d: Array = SKILL_DUR.get(hero, [0.5, 0.5, 0.5, 0.8])
	return d[i]


func _process(dt: float) -> void:
	_t += dt
	hurt = maxf(0.0, hurt - dt)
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
	# 그림자
	var v2p := pop and _v2_tex != null
	draw_set_transform(Vector2(0, 14 + lift + drop), 0, Vector2(1, 0.36) * (1.0 - minf(0.4, lift / 200.0)))
	draw_circle(Vector2.ZERO, 22.0 if v2p else 20.0, Color(0, 0, 0, POP_SHADOW if v2p else 0.42))
	draw_set_transform(Vector2.ZERO)
	if _v2_tex:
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
	var sil := _silhouette(tex)
	var c := Color(outline.r, outline.g, outline.b, maxf(outline.a, POP_A))
	var w := POP_W * scale_k
	for a in 8:
		var o := Vector2.from_angle(a * PI / 4.0) * w
		draw_texture_rect_region(sil, Rect2(dst.position + o, dst.size), src, c)


static func _silhouette(tex: Texture2D) -> Texture2D:
	if not _sil.has(tex):
		var im := tex.get_image()
		if im.is_compressed():
			im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		var white := Image.create(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8)
		white.fill(Color.WHITE)
		var out := Image.create(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8)
		out.blit_rect_mask(white, im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i.ZERO)
		_sil[tex] = ImageTexture.create_from_image(out)
	return _sil[tex]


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
