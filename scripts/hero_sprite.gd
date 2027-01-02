class_name HeroSprite
extends Node2D
const CastT := preload("res://scripts/cast_time.gd")
const Pose := preload("res://scripts/hero_pose.gd")   # 검투사 말고 나머지 영웅의 자세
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
		position.y = -v - bob
var bob := 0.0:            # 계단·비탈을 오르내릴 때 들썩이는 높이 (height.gd tread)
	set(v):
		bob = v
		position.y = -lift - v
var bob_up := false
var _foot := 0             # 몇 번째 걸음 (발소리)
var _walks := true         # 방금 걷는 그림을 그렸는지 (공격·스킬 자세면 false)
var nbr := ""             # 빌드 (일부 스킬 그림이 빌드에 따라 달라요)

var _t := 0.0
var _atk_t0 := -99.0
var _atk_dur := 0.3
var _sk_key := ""
var sid := ""              # 지금 스킬 이름 (예: trk_rain)
var _sids: Array = []      # 이 빌드의 스킬 이름 4개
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

# ---- 공격·스킬 자세: data/h2meta.json 의 v2.act = {tex, p: {자세 이름: 8방향 프레임}}
var _act_tex: Texture2D
var _act: Dictionary = {}
var combo := -1            # 평타 동작 번호 (0~2). 때릴 때마다 무작위
var _nq := -1              # 쌍검 Q 몇 번째 (0~2)
var _nq_t := -99.0
var _atk_end := true       # 평타 자세가 끝났는가 (걷다가 멈췄을 때 다시 나오지 않게)
var _spin_only := false    # 대검 Q: 한 바퀴만 더 (핵심 룬으로 한 번 더 도는 것)
var slam := 0.45           # 대검 R: 뛰어올라 내려찍을 때까지 (skills.gd 가 알려 줘요)
var wind := 0.0            # 시전시간: 스킬이 나가기 전에 자세를 잡는 동안 (초)
var remote := false        # 다른 사람 캐릭터: 쌍검 E·R 연속 베기를 스스로 이어 가요
var _air_t0 := -99.0       # 쌍검 E·R: 적 위에서 베는 한 번
var _air_dur := 0.15
var _air_d := 0            # 벨 때 보던 방향 (그사이 자동 공격이 다른 쪽을 봐도 그대로)
var _air_k := 0            # 0 가로 베기 · 1 교차 베기 · 2 두 검 찌르기
var _stop := 0.0           # 히트스탑: 이 동안 그림만 멈춰요 (게임은 그대로)
var _hop := 0.0            # 동작 때문에 떠 있는 높이 (그림자는 땅에)
var shift := Vector2.ZERO  # 몸 그림이 뛰어오른 만큼 (몸에 붙은 이펙트가 따라가요)
var _trail: Array = []     # 잔상 [자리, 프레임, 뒤집힘, 시각]
var _trail_t := 0.0
# 평타: 맞은 뒤 멈추는 시간 · 칼을 거두는 시간 (초). 전에는 때린 자세로 0.47초 굳어 있었어요
const HOLD := 0.13
const BACK := 0.14
var _cur: Array = []       # 지금 자세 그림 · 바로 앞 자세 그림 (바뀔 때 앞 그림이 아주 잠깐 옅게 남아요)
var _prev: Array = []
var _swap_t := -99.0
var _leap_a := Vector2.ZERO # 도약: 몸 그림이 여기서 저기로 날아가요 (자리는 착지할 때 한 번에 옮겨져요)
var _leap_b := Vector2.ZERO
var _leap_t0 := -99.0
var _leap_dur := 0.0
var _act_t := -99.0        # 자세를 마지막으로 그린 때 (끝나면 선 자세가 살짝 눌렸다 펴져요)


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
	nbr = b
	_sids = []
	for x in DB.builds.get(h, []):
		if str(x.id) == b or _sids.is_empty():
			_sids = (x.sk as Array).map(func(k): return str(k.id))
	_meta = DB.h2meta.get(h, {})
	_tex = DB.tex("res://art/heroes/%s.png" % h) if _meta.has("a") else null   # 예전 그림 (새 SD 그림만 있는 영웅은 없어요)
	var key: String = (V2_BUILD.get(h, {}) as Dictionary).get(b, h)
	_fc = float(FOOT.get(key, 0))
	_v2 = (DB.h2meta.get(key, {}) as Dictionary).get("v2", _meta.get("v2", {}))
	_v2_tex = DB.tex("res://art/heroes/%s.png" % _v2.tex) if not _v2.is_empty() else null
	var ac: Dictionary = _v2.get("act", {})
	_act = ac.get("p", {})
	_act_tex = DB.tex("res://art/heroes/%s.png" % ac.tex) if not ac.is_empty() else null
	if _act_tex == null:
		_act = {}


## 새 캐릭터 (어비스 원정): 무기를 고르기 전에는 맨손, 고르면 그 무기를 멘 모습
## 무기 → data/h2meta.json 의 이름 (도구 tools/doll/dot3d: 3D 인형을 도트로 찍은 그림, sheet3d.js 로 묶고 put3d.js 로 넣음). 걷기·서기·평타 그림만 있고, 스킬은 평타 자세를 빌려 써요 (act 의 자세 이름에 이어 둠)
## 휘두르는 무기(대검·도끼·쌍검·망치)는 act 에 N1~N5 가 있어서 me_swing, 나머지(지팡이·활·총·하프)는 원래 영웅과 같은 순서(hero_pose.gd ATK)로 움직여요
const ME := {"": "me", "great": "me_great", "axe": "me_axe", "hammer": "me_hammer", "staff": "me_staff", "skull": "me_skull", "ele": "me_ele",
	"dual": "me_dual", "bow": "me_bow", "sniper": "me_sniper", "cannon": "me_cannon", "twin": "me_twin", "harp": "me_harp"}
var me_wep := ""           # 새 캐릭터가 든 무기 ("" = 맨손이거나 새 캐릭터가 아님)
var _arcs: Dictionary = {} # 평타 자국: 때린 자세 이름 → 방향마다 두 장
var _arc_tex: Texture2D
var _arc: Node2D = null
var _arc_fr: Array = []    # 지금 보이는 자국
var _arc_y := 0.0
var _arc_o := Vector2.ZERO
## 도트가 촘촘해서 이 그림만 부드럽게 줄여 그려요. 그림 색은 막의 빛에 맞춰 두었고, 빛이 약한 마을에서는 그만큼 밝게 칠해요
var _tone := Color.WHITE
func setup_me(town: bool, wep := "") -> void:
	_v2 = DB.h2meta[ME[wep]].v2
	_v2_tex = DB.tex("res://art/heroes/%s.png" % _v2.tex)
	me_wep = wep
	_act = (_v2.get("act", {}) as Dictionary).get("p", {})
	_act_tex = _v2_tex if not _act.is_empty() else null
	if _v2.has("arc"):   # 휘두른 자국: 몸 뒤에, 빛과 테두리 없이
		_arcs = _v2.arc.p
		_arc_tex = DB.tex("res://art/heroes/%s.png" % _v2.arc.tex)
		_arc = Node2D.new()
		_arc.show_behind_parent = true
		var um := CanvasItemMaterial.new()
		um.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_arc.material = um
		_arc.draw.connect(_draw_arc)
		add_child(_arc)
	_fc = 0.0
	_tone = Color(1.35, 1.31, 1.23) if town else Color.WHITE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	queue_redraw()


## 쌍검 E·R 로 베는 중인가: 이때 끼어든 평타는 자세를 바꾸지 않아요 (피해는 그대로 들어가요)
func dancing() -> bool:
	if _t - _air_t0 < _air_dur + 0.16:
		return true
	return remote and _act.has("a1") and (_sk_key == "e" and _t - _sk_t0 - wind < 0.45 or _sk_key == "r" and _t - _sk_t0 - wind < 2.5)


## pick: 몇 번째 동작인지 (0~2). -1 이면 무작위 (같은 동작이 이어져도 돼요). 피해는 어느 동작이든 같아요
func play_attack(dur: float, pick := -1) -> void:
	if dancing() or (hero != "glad" and Pose.busy(self)):
		return
	combo = pick % 3 if pick >= 0 else randi() % 3
	if me_wep != "":   # 새 캐릭터: 첫 동작(0) → 둘째 동작(2) 번갈아. 한동안 안 때렸으면 다시 첫 동작부터 (하프는 연주 0 · 1)
		combo = (2 if _act.has("N3") else 1) if _me_n == 0 and _t - _me_t < 2.2 else 0
		_me_n = combo
		_me_t = _t
	_sk_key = ""
	_air_t0 = -99.0
	_atk_t0 = _t
	_atk_end = false
	_atk_dur = maxf(0.12, dur)


var _me_n := -1
var _me_t := -99.0
## 새 캐릭터가 휘두르는 무기의 평타 자세 (피해는 0.55 에 들어가요. 그림이 늦지 않게 0.5 에 때린 자세로). 내려 베기 N1 → N2 → N3 · 올려 베기 N4 → N5
## 쌍검은 오른손(N1~N3) → 왼손(N4, N5), 망치는 두 번 다 내려치기
## 때린 순간 자국 두 장이 0.07초, 0.06초 보이고, 자세는 조금 더 머물다가 서기로 돌아와요
func me_swing() -> Dictionary:
	if _act.has("h1"):
		return _swing6()
	var hit := _atk_dur * 0.5
	var ad := _t - _atk_t0
	var af := ad - hit
	var up := combo == 2
	var p := {"d": _dir8(face), "gh": 0.0}
	if af < 0.0:
		p.n = "N4" if up else ("N1" if ad < hit * 0.8 else "N2")
		return p
	if af >= (0.33 if up else 0.3) or (ad >= _atk_dur and moving):
		_atk_end = true
		return {}
	p.n = "N5" if up else "N3"
	if af < 0.13 and nbr != "axe":   # 도끼 투척 빌드는 도끼가 날아가서 자국이 없어요
		p.arc = 0 if af < 0.07 else 1
	if af < 0.07:
		p.hop = 1.04 if up else -1.04   # 힘이 실리는 순간 몸이 아주 살짝 들리거나 내려앉아요
	return p


## 칠 때 몸이 나아가는 거리 (게임 도트, 방향 0~7). 위에서 보는 8방향 공격 표본의 머리 움직임에서. 뒷발은 그만큼 뒤로 그려 두어서 화면에서는 제자리예요
const PUSH := [Vector2(8, 2), Vector2(9, 3), Vector2(0, 17), Vector2(-9, 4), Vector2(-8, 2), Vector2(-9, 1.5), Vector2(0, -6), Vector2(11, 0)]


## 여러 장으로 된 평타 (망치). 첫째 h1~h6: 들기 → 닿기 → 더 깊이 → 튐 → 버티기 → 거두기 · 둘째 k1~k4: 감기 → 돌려 올리기 → 버티기 → 거두기
## 표본처럼 중간 자세 없이 든 자세에서 바로 닿은 자세로 넘어가고, 그 사이는 궤적이 채워요. 닿는 장은 피해가 들어가는 때(0.5)에 나와요
func _swing6() -> Dictionary:
	var hit := _atk_dur * 0.5
	var ad := _t - _atk_t0
	var af := ad - hit
	var c := "k" if combo == 2 else "h"
	var d := _dir8(face)
	var go: Vector2 = PUSH[d]
	var p := {"d": d, "gh": 0.0}
	if af < 0.0:
		p.n = c + "1"
		p.mv = go * -0.25
		return p
	if ad >= _atk_dur and moving or af >= 1.6:
		_atk_end = true
		return {}
	var back := af >= (0.45 if combo != 2 else 0.4)   # 거둔 자세로 다음 공격을 겨눈 채 서 있다가 등에 메요
	if combo == 2:
		p.n = "k4" if back else ("k2" if af < 0.1 else "k3")
	else:
		p.n = "h6" if back else ("h2" if af < 0.05 else ("h3" if af < 0.1 else ("h4" if af < 0.15 else "h5")))
	p.mv = go * (0.25 if back else 0.75)
	if af < 0.1:
		p.arc = 0 if af < 0.05 else 1
		p.an = c + "2"   # 둘째 장에서는 궤적의 뒤쪽 반만 남아요
	return p


func _draw_arc() -> void:
	if _arc_fr.is_empty():
		return
	var K: float = float(_v2.s) * scale_k
	_arc.draw_texture_rect_region(_arc_tex, Rect2(_arc_o.x - float(_arc_fr[4]) * K, 16 * scale_k + _arc_y + _arc_o.y - float(_arc_fr[5]) * K, float(_arc_fr[2]) * K, float(_arc_fr[3]) * K), Rect2(_arc_fr[0], _arc_fr[1], _arc_fr[2], _arc_fr[3]))


## 쌍검 E·R: 적 바로 위에서 한 번 베기 (skills.gd 의 _dance 가 순간이동할 때마다)
func play_air(k: int, dur: float) -> void:
	_air_k = k
	_air_d = _dir8(face)
	_air_t0 = _t
	_air_dur = dur


## 히트스탑: 때린 사람 그림만 잠깐 멈춰요 (멀티 때문에 게임 전체는 안 멈춰요)
func hitstop(s: float) -> void:
	_stop = maxf(_stop, s)


## ct: 시전시간 (이만큼 자세를 잡은 뒤 스킬이 나가요)
func play_skill(i: int, again := false, ct := 0.0) -> void:
	if i == 0:
		_nq = (_nq + 1) % 3 if _t - _nq_t < 3.4 else 0
		_nq_t = _t
	_spin_only = again
	_atk_t0 = -99.0
	_air_t0 = -99.0
	slam = 0.45
	_sk_key = ["q", "w", "e", "r"][i]
	sid = _sids[i] if i < _sids.size() else ""
	_sk_t0 = _t
	wind = 0.0 if CastT.INNER.has(sid) else ct
	if CastT.INNER.has(sid):   # 준비가 스킬 안에 있는 것 (뛰어올라 내려찍기 · 피날레 연주)
		slam = ct if ct > 0.0 else CastT.base(sid)
	var d: Array = SKILL_DUR.get(hero, [0.5, 0.5, 0.5, 0.8])
	_sk_dur = d[i] + wind


## 시전하다 끊겼어요: 자세를 바로 풀어요
func stop_skill() -> void:
	_sk_key = ""
	wind = 0.0


func skill_time(i: int) -> float:
	var d: Array = SKILL_DUR.get(hero, [0.5, 0.5, 0.5, 0.8])
	return d[i]


func _process(dt: float) -> void:
	hurt = maxf(0.0, hurt - dt)
	if _stop > 0.0:
		_stop -= dt
	else:
		_t += dt
	_footstep()
	queue_redraw()
	if _arc != null:
		_arc.queue_redraw()


## 발이 땅에 닿는 그림(영웅마다 다름)이 나올 때 발소리. 걷기 그림은 8장에 두 걸음, 1초에 10장
const FOOT := {"pal": 2, "glad": 3, "gladg": 2, "barb": 1, "gun": 2, "gunh": 1, "sni": 0, "trk": 3, "nec": 0, "pri": 0, "ele": 1, "bard": 1}   # 그림 이름 → 발이 가장 벌어진 장면 (과 그 네 장 뒤)
var _fc := 0.0
func _footstep() -> void:
	var n := floori(((_t + 0.03) * 10.0 - _fc) / 4.0)   # 0.03 = 소리가 가장 커지기까지
	if n == _foot:
		return
	_foot = n
	var o := get_parent()
	if not moving or not _walks or lift + _hop > 2.0 or Sfx.quiet < 0.0 or o == null or o.get("air") != null or not is_visible_in_tree():
		return
	var w = o.get("world")
	if w == null or not is_instance_valid(w) or w.get("dungeon") == null or not "field" in w.dungeon or w.dungeon.field == null and not Game.in_town:
		return
	Sfx.step("town" if Game.in_town else str(w.dungeon.field.decor), hero, o.global_position, w.get("player") == o)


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
	_walks = ps.is_empty()
	_hop = float(ps.get("hop", 0.0)) * scale_k
	if _arc != null:
		_arc_fr = _arcs[ps.get("an", ps.n)][ps.d][ps.arc] if ps.has("arc") else []
		_arc_y = -_hop
		_arc_o = Vector2(ps.mv) * scale_k if ps.has("arc") and ps.has("mv") else Vector2.ZERO   # 내딛은 만큼 자국도 같이
	var fly := _leap_off()
	shift = Vector2(0, -_hop) + fly
	# 그림자
	var v2p := pop and _v2_tex != null
	var stp: Vector2 = Vector2(ps.mv) * scale_k if ps.has("mv") else Vector2.ZERO   # 내딛은 발 밑으로 그림자도 같이
	draw_set_transform(Vector2(fly.x + stp.x, 14 + lift + bob + drop + fly.y + stp.y), 0, Vector2(1, 0.36) * (1.0 - minf(0.4, (lift + _hop) / 200.0)))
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
	if hero != "glad":
		return Pose.pose(self)
	var d := _dir8(face)
	var great := _act.has("spin")
	# 쌍검 E·R: 적 위에서 베기
	var at := _t - _air_t0
	if at < _air_dur + 0.16:
		return _air_pose(_air_k, at / _air_dur, _air_d)
	if at < _air_dur + 0.28 and not moving:   # 내려서며 자세 잡기
		return {"n": "xd", "d": _air_d, "sx": 1.04, "sy": 0.95}
	# 스킬
	var st := _t - _sk_t0 - wind
	if _sk_key != "" and st < 0.0:   # 시전 준비: 뒤로 당기며 몸을 낮춰요
		var q := 1.0 - pow(-st / wind, 2.0)
		var p := {"n": "raise" if great else ("w" if _sk_key == "q" else "xr"), "d": d, "fwd": -6.0 * q, "rot": -0.05 * q, "sx": 1.0 + 0.04 * q, "sy": 1.0 - 0.07 * q}
		if great and _sk_key == "q":   # 회전 베기는 칼을 옆으로 빼 두었다가
			p.n = "spin"
			p.d = posmod(d - 2, 8)
		return p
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
			if st < 0.28:   # 섬광 찌르기: 1 교차하며 숙이기 · 2 위로 풀기 · 3 사선으로 긋기
				return {"n": ["q1", "q2", "q3"][maxi(0, _nq)], "d": d, "fwd": 8.0 - 14.0 * st, "rot": 0.08 * (1.0 - st / 0.28), "tr": st < 0.2}
			if st < 0.4 and not moving:   # 발을 딛고 자세 잡기
				return {"n": "xd", "d": d, "fwd": 4.0 * (0.4 - st) / 0.12, "sx": 1.03, "sy": 0.96}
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
				if st < 0.5 and (st < 0.4 or not moving):
					var q := minf(1.0, (st - 0.24) / 0.12)
					return {"n": "land", "d": d, "sx": 1.1 - 0.1 * q, "sy": 0.86 + 0.14 * q}
				if st < 0.62 and not moving:   # 칼을 세우며 일어서기
					return {"n": "parry", "d": d, "fwd": 4.0 * (0.62 - st) / 0.12, "sy": 1.0 - 0.05 * (0.62 - st) / 0.12}
			elif remote and st < 0.45:
				return _air_pose(0, fmod(st, 0.15) / 0.15, [0, 4, 1, 3][int(st / 0.15) % 4])
		"r":
			if great:   # 높이 뛰어올라 내려찍기
				var u := st / maxf(0.05, slam)
				if u < 0.14:
					return {"n": "raise", "d": d, "sx": 1.06, "sy": 0.9}
				if u < 1.0:
					var v := (u - 0.14) / 0.86
					return {"n": "air", "d": d, "hop": 105.0 * (1.0 - pow(1.0 - v / 0.6, 2.0) if v < 0.6 else 1.0 - pow((v - 0.6) / 0.4, 2.0)), "tr": v > 0.6}
				var w := st - slam
				if w < 0.4 and (w < 0.16 or not moving):
					var q := minf(1.0, w / 0.14)
					return {"n": "land", "d": d, "sx": 1.14 - 0.14 * q, "sy": 0.8 + 0.2 * q}
				if w < 0.54 and not moving:   # 칼을 세우며 일어서기
					return {"n": "parry", "d": d, "fwd": 4.0 * (0.54 - w) / 0.14, "sy": 1.0 - 0.05 * (0.54 - w) / 0.14}
			elif remote and st < 2.5:
				var i := int(st / 0.3125)
				return _air_pose(i % 3, fmod(st, 0.3125) / 0.18, [0, 4, 1, 3][i % 4])   # 얼굴이 보이는 쪽으로만
	_sk_key = ""   # 여기까지 왔으면 스킬 자세는 끝났어요
	if _atk_end:
		return {}
	if me_wep != "":
		return me_swing()
	# 평타 3타 (맞는 순간은 0.55): 당기기 → 휘두르기 → 잠깐 멈춤 → 칼 거두기 → 서기
	var ad := _t - _atk_t0
	var k := ad / _atk_dur
	var af := ad - _atk_dur * 0.55
	if k < 1.0 or (af < HOLD + BACK and not moving):
		return _swing_pose(maxi(0, combo), k, af, great, d)
	_atk_end = true
	return {}


## 평타 한 번 (c 몇 타째 0~2 · k 0 → 1 이 휘두르기 · af 맞은 뒤 흐른 시간)
## 자세 그림은 몇 장뿐이라, 앞뒤로 밀고 기울이는 움직임이 끊기지 않게 이어 줘요
func _swing_pose(c: int, k: float, af: float, great: bool, d: int) -> Dictionary:
	var pre := k < 0.5
	var p := {"d": d}
	if pre:   # 뒤로 당기며 몸을 젖혀요
		var q := 1.0 - pow(1.0 - k / 0.5, 2.0)
		p.fwd = -5.0 * q
		p.rot = -0.06 * q
		p.sy = 1.0 - 0.04 * q
	else:     # 앞으로 확 나갔다가 → 멈춤 → 거두면서 제자리로
		var go := clampf((k - 0.5) / 0.1, 0.0, 1.0)
		var bk := smoothstep(HOLD, HOLD + BACK, af)
		var sq := 0.08 * (1.0 - clampf(af / 0.1, 0.0, 1.0)) * go
		p.fwd = lerpf(-5.0, 11.0, go) * (1.0 - 0.25 * clampf(af / HOLD, 0.0, 1.0)) * (1.0 - bk)
		p.rot = lerpf(-0.06, 0.09, go) * (1.0 - bk)
		p.sx = 1.0 + sq
		p.sy = 1.0 - sq
	var back := not pre and af > HOLD
	p.gh = 0.22 if back else 0.5   # 앞 자세가 옅게 남는 정도 (칼을 거둘 때는 아주 조금만)
	if great:
		p.n = (["raise", "parry", "h2"] if pre else (["parry", "raise", "raise"] if back else ["h1", "h2", "h3"]))[c]
		if c == 2 and not pre and not back:   # 올려 베기: 몸이 살짝 떠요
			p.hop = 7.0 * sin(clampf((af + 0.02) / (HOLD + 0.02), 0.0, 1.0) * PI)
			p.sy = 2.0 - p.sy
			p.sx = 2.0 - p.sx
		return p
	if back:
		p.n = "xd"
		return p
	match c:
		0:   # 두 번 빠르게 찌르기: 칼을 뒤로 뺐다가 한 번, 다시 한 번
			p.n = "w" if k < 0.18 else ("t1" if pre else "t2")
			if pre and k >= 0.18:
				var q := (k - 0.18) / 0.32
				p.fwd = 9.0 - 12.0 * q
				p.rot = 0.06 - 0.08 * q
		1:   # 두 검을 머리 위로 교차했다가 내려 긋기
			p.n = "xr" if pre else "xd"
		_:   # 사선으로 긋기: 한 칼을 들었다가 → 두 검을 모두 내려 그어요
			p.n = "s1" if pre else "s2"
	return p


## 쌍검 1타의 칼끝 자리 (발밑 가운데 기준, 방향 8개): 자세 그림에서 잰 값. 그림을 바꾸면 다시 재요 (first t1 · second t2)
const TIP1 := [[43, -27], [33, -15], [-2, 5], [-39, -15], [-43, -27], [-35, -42], [15, -65], [39, -42]]
const TIP2 := [[48, -27], [45, -10], [1, 5], [-45, -10], [-48, -27], [-43, -47], [10, -76], [42, -47]]
func stab_tip(second: bool) -> Vector2:
	var q: Array = (TIP2 if second else TIP1)[_dir8(face)]
	return Vector2(q[0], q[1] + 16) * scale_k + Vector2.from_angle(face) * (8.0 if second else 5.0)


## 적보다 살짝 위에서 베는 자세 (k: 0 → 1 이 한 번)
func _air_pose(kind: int, k: float, d: int) -> Dictionary:
	var up := 15.0 * (1.0 - clampf((k - 1.0) / 1.0, 0.0, 1.0))
	match kind:
		0:
			return {"n": "a1" if k < 0.3 or not _act.has("a0") else "a0", "d": d, "hop": up, "fwd": 5.0, "tr": k < 0.4}
		1:
			return {"n": "xr" if k < 0.4 else "xd", "d": d, "hop": up + (4.0 if k < 0.4 else 0.0), "fwd": 0.0 if k < 0.4 else 6.0}
	return {"n": "a3", "d": d, "hop": up, "fwd": 8.0}


## 지금 화면에 보이는 자리 (움직임은 물리 프레임 사이를 부드럽게 이어 그려서, 그 중간 자리)
var _pa := Vector2.ZERO
var _pb := Vector2.ZERO
static var _hgt = null      # scripts/height.gd (서로 부르는 사이라 처음 쓸 때 불러요)
func _physics_process(_dt: float) -> void:
	var o := get_parent()
	var w = o.get("world") if o != null else null
	if w != null and is_instance_valid(w) and w.get("dungeon") != null:   # 계단·비탈에서 들썩이기
		if _hgt == null:
			_hgt = load("res://scripts/height.gd")
		_hgt.tread(self, o, w.dungeon)
	_pa = _pb
	_pb = global_position


func _here() -> Vector2:
	return _pa.lerp(_pb, Engine.get_physics_interpolation_fraction()) if _pa.distance_to(_pb) < 60.0 else global_position


func _draw_act(ps: Dictionary) -> void:
	var fr: Array = _act[ps.n][ps.d]
	if fr != _cur:
		_prev = _cur if _t - _act_t < 0.05 else []
		_cur = fr
		_swap_t = _t
	_act_t = _t
	var fly := _leap_off()
	var here := _here() - Vector2(0, _hop) + fly
	if ps.get("tr", false) and _t - _trail_t > 0.04:
		_trail_t = _t
		_trail.append([here, fr, _t])
	_draw_trail()
	var K: float = float(_v2.s) * scale_k
	var o := Vector2.from_angle(int(ps.d) * PI / 4.0) * float(ps.get("fwd", 0.0)) * scale_k
	if ps.has("mv"):   # 나아가는 거리를 화면 그대로 준 것 (망치 평타)
		o = Vector2(ps.mv.x, ps.mv.y / 0.6) * scale_k
	var tilt: float = float(ps.get("rot", 0.0)) * [1.0, 0.7, 0.0, -0.7, -1.0, -0.7, 0.0, 0.7][int(ps.d)]   # 보는 쪽으로 기울기 (앞·뒤를 볼 때는 안 기울어요)
	draw_set_transform(Vector2(o.x, 16 * scale_k - _hop + o.y * 0.6) + fly, tilt, Vector2(float(ps.get("sx", 1.0)), float(ps.get("sy", 1.0))))
	var g := 1.0 - (_t - _swap_t) / 0.07
	if g > 0.0 and not _prev.is_empty():   # 자세가 바뀌는 순간: 앞 자세가 옅게 남아 뚝 끊겨 보이지 않아요
		draw_texture_rect_region(_act_tex, Rect2(-float(_prev[4]) * K, -float(_prev[5]) * K, float(_prev[2]) * K, float(_prev[3]) * K), Rect2(_prev[0], _prev[1], _prev[2], _prev[3]), Color(1.15, 1.15, 1.15, float(ps.get("gh", 0.3)) * g))
	var src := Rect2(fr[0], fr[1], fr[2], fr[3])
	var dst := Rect2(-float(fr[4]) * K, -float(fr[5]) * K, float(fr[2]) * K, float(fr[3]) * K)
	_stamp8(_act_tex, dst, src)
	var lt := POP_LIGHT if pop else 1.0
	draw_texture_rect_region(_act_tex, dst, src, Color(1.8, 1.8, 1.8) if hurt > 0.04 else Color(lt * _tone.r, lt * _tone.g, lt * _tone.b))
	draw_set_transform(Vector2.ZERO)


## 도약 (바바리안 E): dur 초 동안 몸 그림이 a → b 로 날아가요. 착지하면 leap_end
func leap(a: Vector2, b: Vector2, dur: float) -> void:
	_leap_a = a
	_leap_b = b
	_leap_t0 = _t
	_leap_dur = dur


func leaping() -> bool:
	return _leap_dur > 0.0 and _t - _leap_t0 <= _leap_dur + 0.1


func leap_end() -> void:
	_leap_dur = 0.0
	if _sk_key != "" and sid == "barb_leap":
		_sk_t0 = _t - 0.3 - wind
	_pa = global_position
	_pb = global_position


func _leap_off() -> Vector2:
	if _leap_dur <= 0.0 or _t - _leap_t0 > _leap_dur + 0.1:
		return Vector2.ZERO
	return _leap_a.lerp(_leap_b, clampf((_t - _leap_t0) / _leap_dur, 0.0, 1.0)) - _here()


## 대지 분쇄: 땅이 터지는 바로 그 순간 몸도 땅에 닿게 (타격 멈춤이 먼저 걸려 공중에 떠 있었어요)
func land_now() -> void:
	if _sk_key == "r" and _t - _sk_t0 < slam:
		_sk_t0 = _t - slam


## 순간이동한 길에 잔상을 띄엄띄엄 남겨요 (출발한 쪽부터 먼저 사라져요)
func streak(a: Vector2, b: Vector2) -> void:
	if _cur.is_empty() or a.distance_to(b) < 40.0:
		return
	for i in 3:
		var k := (i + 0.6) / 3.4
		_trail.append([a.lerp(b, k), _cur, _t - TRAIL_LIFE * (0.62 - 0.2 * i)])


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
	var st := clampf(1.0 - (_t - _act_t) / 0.16, 0.0, 1.0) * 0.045   # 자세가 끝난 직후: 살짝 눌렸다 펴져요
	draw_set_transform(Vector2(0, 16 * scale_k), 0, Vector2(sc * (1.0 + st * 0.6), sc * (1.0 - st)))
	var src := Rect2(fr[0], fr[1], fr[2], fr[3])
	var dst := Rect2(-float(fr[4]) * K, -float(fr[5]) * K, float(fr[2]) * K, float(fr[3]) * K)
	if pop:
		_stamp8(_v2_tex, dst, src)
	else:
		stamp(self, _v2_tex, dst, src)
	var lt := POP_LIGHT if pop else 1.0
	draw_texture_rect_region(_v2_tex, dst, src, Color(1.8, 1.8, 1.8) if hurt > 0.04 else Color(lt * _tone.r, lt * _tone.g, lt * _tone.b))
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
