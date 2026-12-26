class_name EnemySprite
extends Node2D
static var _hgt = null      # scripts/height.gd (서로 부르는 사이라 처음 쓸 때 불러요)
## 8방향 몬스터 시트 (art/enemies/*8.png: 가로로 8칸, 0 = 오른쪽부터 시계 방향)
## 자세가 있는 몬스터는 세로로 여러 줄이에요: 줄 0 = 서 있기, enemy_sprites.json 의 pose = {자세 이름: 줄}, rows = [시작 y, 높이, 발 아래로 내려간 만큼]
##   walk·walk2 걷기 · atk 평타 (준비부터) · leap 평타 (덮칠 때만) · mel = [준비 자세, 때리는 자세] · 나머지는 보스 기술 자세 (pose() 로 불러요)

var kind := ""
var face := 0.0
var moving := false
var attacking := false:     # 공격 준비를 시작할 때 소리 (멀티에서 받은 몬스터도 같아요)
	set(v):
		if v and not attacking and is_inside_tree():
			Sfx.mon(kind, "attack", global_position)
		attacking = v
var hurt := 0.0
var radius := 16.0
var big := 1.0
var drop := 0.0             # 뛰어내리는 동안: 아래 바닥까지 남은 높이 (그림자가 바닥에 붙게)
var lift := 0.0:            # 땅에서 떠 있는 높이 (scripts/height.gd). 그림자는 땅에 남아요
	set(v):
		lift = v
		position.y = -v
var col := Color.GRAY
var col2 := Color.WHITE

var _t := 0.0
var _cfg: Dictionary = {}
var _tex: Texture2D

# ---- 움직임: 그림은 그대로 두고 _body 를 기울이고 눌러서 (매 프레임 다시 그리지 않아서 가벼워요)
var blink := false          # 경고 깜빡임 (폭탄 거미 · 불사): 밝기 2배
var ranged := false         # 원거리: 공격할 때 덮치지 않고 뒤로 움찔
var fixed := false          # 건물·알 (땅에 박힌 것): 흔들리기만 해요
var _body: Node2D
var _over: Node2D           # 상태이상 표시 (있을 때만)
var _w := 0.0               # 공격 준비 0 → 1
var _lunge := 9.0           # 덮친 뒤 지난 시간
var _wk := 0.0              # 걷기 (0 = 서 있음, 1 = 걷는 중)
var _step := 0.0
var _hs := 0.0              # 맞은 방향 (좌우)
var _stop := 0.0            # 히트스탑: 그림만 멈춤
var _fl_t := 0.0            # 흰 번쩍임 남은 시간
var _fl_a := 0.0            # 흰 번쩍임 진하기
var _fl_gap := 0.0          # 다음 번쩍임까지 (1초에 3번을 넘지 않게)
var _key := []              # 그림을 다시 그려야 하는지
var _key0 := []
var _pose: Dictionary = {}  # 자세 이름 → 줄
var _pq: Array = []         # 지금 하는 기술 자세와 이어질 자세 [[줄, 남은 시간], …]
var _calm := 0.0            # 싸움이 시작되기 전에 쉬는 자세 (볼드런: 검을 꽂고 무릎 꿇기). 깨어나도 잠깐 이어져요
var _npose := 0             # 멀티: 방장이 알려 준 자세 줄 (0 = 없음)
static var _shadow: Texture2D
static var _view := Rect2()
static var _view_f := -1


## 맞았을 때. dir: 맞은 쪽 → 몬스터 · heavy: 치명타·대검 3타·R · dot: 출혈·독 (번쩍이지 않아요)
func hit(dir: Vector2, heavy: bool, dot := false) -> void:
	if dot:
		return
	hurt = 0.12
	if absf(dir.x) > 0.01:
		_hs = signf(dir.x)
	var big_one := radius >= 40.0
	if heavy and not big_one:
		_stop = 0.07
	if _fl_gap <= 0.0:
		_fl_gap = 0.34
		_fl_t = 0.08 if heavy else 0.05
		_fl_a = (0.4 if big_one else (1.0 if heavy else 0.75)) * (0.4 if Game.weak_flash else 1.0)


func setup(k: String, def: Dictionary) -> void:
	kind = k
	radius = float(def.get("r", 16))
	col = Color.html(str(def.get("col", "#777777")))
	col2 = Color.html(str(def.get("c2", "#aaaaaa")))
	_cfg = DB.enemy_sprites.get(k, {})
	if not _cfg.is_empty():
		_tex = DB.tex(str(_cfg["src"]))
		_pose = _cfg.get("pose", {})
	_t = randf() * 6.0
	_step = randf() * 6.0
	ranged = float(def.get("rng", 0.0)) > 100.0
	fixed = def.has("prop") or _cfg.has("still") or k in ["dummy", "iprison"]


func _enter_tree() -> void:
	material = mat()
	if _body == null:
		_body = Node2D.new()
		_body.material = material
		_body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # 몸짓은 화면 프레임마다 바로
		_body.draw.connect(_draw_body)
		add_child(_body)


## 몬스터 그림 재질. REAL: 0 = 지금까지의 어두운 색 · 1 = 원래 그림 색 (shaders/outline.gdshader)
const REAL := 0.0
const EDGE := 0.3          # 몬스터 테두리 진하기 (막 테두리 색 × 이 값)
static var _mat: ShaderMaterial
static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/outline.gdshader")
		_mat.set_shader_parameter("real", float(OS.get_environment("AE_REAL")) if OS.has_environment("AE_REAL") else REAL)
	return _mat


## 기술 자세: n 을 t초, 이어서 n2 를 t2초 (그런 자세 그림이 없는 몬스터는 아무 일도 없어요)
func pose(n: String, t: float, n2 := "", t2 := 0.0) -> void:
	if not _pose.has(n):
		return
	_pq = [[int(_pose[n]), t]]
	if _pose.has(n2):
		_pq.append([int(_pose[n2]), t2])


func pose_end() -> void:
	_pq.clear()


## 멀티로 보내는 지금 기술 자세 (0 = 없음)
func pose_i() -> int:
	if not _pq.is_empty():
		return int(_pq[0][0])
	return int(_pose["kneel"]) if _calm > 0.0 else 0


func pose_net(i: int) -> void:
	_npose = i


## 줄 하나: [시작 y, 높이, 발 아래로 내려간 만큼]
func _row(i: int) -> Array:
	var rs: Array = _cfg.get("rows", [])
	return rs[i] if i < rs.size() else [0, _tex.get_height(), 0]


## 지금 그릴 [줄, 뒤집기]
func _frame() -> Array:
	if _pose.is_empty():
		return [0, false]
	var i := pose_i()
	if i == 0:
		i = _npose
	if i > 0:
		return [i, false]
	var mel: Array = _cfg.get("mel", ["atk", "atk"] if _pose.has("atk") else ["", "leap"])
	if _w > 0.0:
		return [int(_pose.get(mel[0], 0)), false]
	if _lunge < (0.3 if radius >= 30.0 else 0.2):
		return [int(_pose.get(mel[1], 0)), false]
	if _wk > 0.4 and _pose.has("walk"):
		if _pose.has("walk2") and _cfg.has("mid"):   # 한 걸음 · 모으기 · 다음 걸음 · 모으기
			var st := int((_step + PI * 0.25) / (PI * 0.5)) % 4
			return [0 if st % 2 == 1 else int(_pose["walk" if st == 0 else "walk2"]), false]
		if _pose.has("walk2"):
			return [int(_pose["walk" if int(_step / PI) % 2 == 0 else "walk2"]), false]
		match int((_step + PI * 0.25) / (PI * 0.5)) % 4:   # 한 걸음 · 모으기 · 반대쪽 한 걸음 · 모으기
			0: return [int(_pose["walk"]), false]
			2: return [int(_pose["walk"]), true]
	return [0, false]


func top() -> float:
	if _tex:
		var r0 := _row(0)
		return (float(r0[1]) - float(r0[2])) * float(_cfg.get("sc", 1.0)) * big * 0.92 - radius * 0.55 - float(_cfg.get("dy", 0.0)) * big
	return radius * 2.2


## 내 영웅이 큰 보스 그림 뒤에 가려지면 보스가 비쳐 보여요 (내 화면에서만). v: 보스 → 영웅
func veil(v: Vector2, on: bool, dt: float) -> void:
	if _body == null or _tex == null:
		return
	var w := float(_tex.get_width()) / int(_cfg.get("n", 8)) * float(_cfg.get("sc", 1.0)) * big * scale.x
	var hid := on and v.y < -4.0 and v.y > 25.0 - top() * scale.y and absf(v.x) < w * 0.3 + 12.0
	_body.modulate.a = move_toward(_body.modulate.a, 0.5 if hid else 1.0, dt * 3.0)


func _process(dt: float) -> void:
	hurt = maxf(0.0, hurt - dt)
	_fl_gap = maxf(0.0, _fl_gap - dt)
	_fl_t = maxf(0.0, _fl_t - dt)
	_stop = maxf(0.0, _stop - dt)
	if _pose.has("kneel"):
		_calm = 0.9 if str(get_parent().get("rest")) not in ["", "<null>"] else maxf(0.0, _calm - dt)
	if not _pq.is_empty():
		_pq[0][1] = float(_pq[0][1]) - dt
		if float(_pq[0][1]) <= 0.0:
			_pq.pop_front()
	if attacking:
		_w = minf(1.0, _w + dt / 0.26)
	elif _w > 0.0:
		if _w > 0.5:
			_lunge = 0.0
		_w = 0.0
	if _stop > 0.0:
		dt = 0.0
	_t += dt
	_lunge += dt
	if not is_visible_in_tree() or not _on_screen():
		return
	if kind == "dummy" or kind == "iprison" or _tex == null:
		queue_redraw()
		return
	_move_body(dt)
	# 다시 그리기: 바뀐 것이 있을 때만
	var d := _dir()
	var fr := _frame()
	var k := [d, fr[0], fr[1], blink, snappedf(_fl_a, 0.05) if _fl_t > 0.0 else 0.0]
	if k != _key:
		_key = k
		_body.queue_redraw()
	var e := get_parent()
	var lk = e.get("_link")
	var live := (lk != null and is_instance_valid(lk)) or float(e.get("esh")) > 0.0 or float(e.get("hang")) > 0.0
	var k0 := [lift, drop, scale.y, live, big]
	if live or k0 != _key0:
		_key0 = k0
		queue_redraw()
	_status()


## 화면 가까이에 있는가 (밖이면 움직임 계산을 쉬어요)
func _on_screen() -> bool:
	var f := Engine.get_process_frames()
	if _view_f != f:
		_view_f = f
		var vp := get_viewport()
		_view = (vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()).grow(160.0)
	return _view.has_point(global_position)


func _dir() -> int:
	return 0 if int(_cfg.get("n", 8)) == 1 else (int(round(face / (PI / 4.0))) % 8 + 8) % 8


## 몸짓: 통통 걷기 · 숨쉬기 · 공격 준비(뒤로 젖힘) → 덮치기 · 맞으면 젖혀지기
func _move_body(dt: float) -> void:
	var feet := radius * 0.55
	var o := Vector2.ZERO
	var rot := 0.0
	var sx := 1.0
	var sy := 1.0
	var heavy := clampf((radius - 16.0) / 34.0, 0.0, 1.0)   # 큰 몬스터일수록 묵직하게
	var k0fr := _frame()
	if not fixed:
		_wk = move_toward(_wk, 1.0 if moving else 0.0, dt * 8.0)
		if _wk > 0.0:   # 걷기: 한 걸음마다 통, 좌우로 기우뚱
			_step += dt * lerpf(13.0, 7.0, heavy)
			var h := absf(sin(_step))
			var g := _wk * (0.4 if _pose.has("walk") else 1.0)   # 걷는 그림이 있으면 통통거림은 조금만
			o.y -= h * lerpf(3.2, 4.0, heavy) * g
			rot += sin(_step) * lerpf(0.075, 0.035, heavy) * g
			var land := maxf(0.0, 1.0 - h * 3.0) * g
			sx += land * 0.06
			sy -= land * 0.07
		if _wk < 1.0:   # 서 있기: 천천히 숨쉬기
			var br := sin(_t * 2.6) * 0.016 * (1.0 - _wk)
			sy += br
			sx -= br * 0.6
		var dir := Vector2.from_angle(face)
		var tilt := signf(dir.x) if absf(dir.x) > 0.3 else 0.0
		if _w > 0.0:   # 공격 준비: 몸을 뒤로 당기고 움츠려요 (준비 자세 그림이 있으면 당기기만)
			var g := 0.3 if int(k0fr[0]) > 0 else 1.0
			o -= dir * lerpf(5.0, 9.0, heavy) * _w * Vector2(1, 0.7)
			rot -= tilt * lerpf(0.14, 0.08, heavy) * _w * g
			sx += 0.07 * _w * g
			sy -= 0.09 * _w * g
		if _lunge < 0.24:   # 덮치기: 확 나갔다가 돌아와요 (원거리는 쏘고 뒤로 움찔)
			var q := _lunge / 0.24
			var f := q / 0.25 if q < 0.25 else 1.0 - (q - 0.25) / 0.75
			if ranged:
				o -= dir * 4.0 * f
				rot -= tilt * 0.08 * f
			else:
				o += dir * lerpf(14.0, 22.0, heavy) * f * Vector2(1, 0.75)
				rot += tilt * lerpf(0.2, 0.1, heavy) * f * (0.4 if int(k0fr[0]) > 0 else 1.0)
				sx += 0.08 * f
				sy -= 0.04 * f
	if hurt > 0.0:   # 맞으면: 맞은 반대쪽으로 젖혀지고 떨려요 (모든 사람 화면에서)
		var hk := minf(1.0, hurt / 0.12)
		o.x += sin(hurt * 70.0) * 2.5 * hk
		sx += 0.07 * hk
		sy -= 0.07 * hk
		if not fixed:
			rot += _hs * lerpf(0.2, 0.05, heavy) * hk
	if moving and not fixed:   # 계단·비탈을 오르내릴 때 들썩여요
		var ew = get_parent().get("world")
		if ew != null and get_parent().get("air") == null:
			if _hgt == null:
				_hgt = load("res://scripts/height.gd")
			o.y -= float(_hgt.step_bob(ew.dungeon, get_parent().position))
	_body.transform = Transform2D(rot, Vector2(sx, sy), 0.0, Vector2(o.x, feet + o.y))


## 상태이상 표시 (sheet_fx.gd status_draw): 걸려 있을 때만 그려요
func _status() -> void:
	var e := get_parent()
	if not (e is Enemy):
		return
	var on: bool = not e.dead and (e.stun > 0.0 or e.slow > 0.0 or e.slow2 > 0.0 or e.bleed_t > 0.0 or e.dis > 0 or int(e.get_meta("shock_ms", 0)) > Time.get_ticks_msec())
	if on and _over == null:
		_over = Node2D.new()
		_over.draw.connect(_draw_status)
		add_child(_over)
	if _over != null and (on or _over.visible):
		_over.visible = on
		_over.queue_redraw()


func _draw_status() -> void:
	var e := get_parent()
	var st := {}
	if e.stun > 0.0: st["stun"] = true
	if e.slow > 0.0 or e.slow2 > 0.0: st["ice"] = true
	if e.bleed_t > 0.0: st["burn"] = true
	if e.dis > 0: st["discord"] = true
	if int(e.get_meta("shock_ms", 0)) > Time.get_ticks_msec(): st["shock"] = true
	if not st.is_empty():
		SheetFX.status_draw(_over, _t, radius * 0.55, top(), radius, st)


## 바닥에 붙는 것: 그림자 · 보호막 고리 · 거미줄 · 지켜 주는 선
func _draw() -> void:
	var feet := radius * 0.55
	if kind == "dummy":
		_draw_dummy(feet)
		return
	if kind == "iprison":
		_draw_jail()
		return
	if _tex == null:
		draw_set_transform(Vector2(0, feet), 0, Vector2(1, 0.36))
		draw_circle(Vector2.ZERO, radius, Color(0, 0, 0, 0.4))
		draw_set_transform(Vector2.ZERO)
		draw_circle(Vector2(0, -radius * 0.4), radius, col if hurt <= 0.04 else col.lightened(0.6))
		draw_circle(Vector2(cos(face) * radius * 0.5, -radius * 0.5), radius * 0.25, col2)
		return
	var lk = get_parent().get("_link")
	if lk != null and is_instance_valid(lk) and not lk.dead:   # 무적의: 지켜 주는 동료에게 선
		var to: Vector2 = (lk.position - get_parent().position) / scale
		draw_line(Vector2(0, -radius * 0.6), to + Vector2(0, -radius * 0.6), Color(1, 0.95, 0.6, 0.55 + 0.25 * sin(_t * 6.0)), 2.0)
	if float(get_parent().get("esh")) > 0:   # 보호막 고리
		draw_arc(Vector2(0, -radius * 0.4), radius + 12, 0, TAU, 32, Color(0.75, 0.86, 1, 0.85), 2.5)
	# 그림자
	var sw := float(_tex.get_width()) / int(_cfg.get("n", 8)) * float(_cfg.get("sc", 1.0)) * big * float(_cfg.get("shw", 0.36)) * 1.05
	var hg = get_parent().get("hang")
	if hg != null and float(hg) > 0.0:   # 벽에 매달린 거미: 벽 위에서 내려온 거미줄
		draw_line(Vector2(0, -radius), Vector2(0, -(122.0 - lift) / scale.y), Color(0.92, 0.9, 0.84, 0.75), 1.5)
	if lift < 40.0:   # 벽에 붙어 있을 때는 그림자가 없어요
		var k := 1.0 - lift / 60.0
		var c := Vector2(0, feet - 1 + (lift + drop) / scale.y)
		draw_texture_rect(shadow_tex(), Rect2(c - Vector2(sw, sw * 0.36) * k, Vector2(sw, sw * 0.36) * 2.0 * k), false)


## 그림자 한 장 (동그라미 두 겹을 매번 그리는 대신 그림 하나로)
static func shadow_tex() -> Texture2D:
	if _shadow == null:
		var n := 96
		var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var r := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length()
				var a := 0.45 * clampf(n / 2.0 - r, 0.0, 1.0)
				a = 1.0 - (1.0 - a) * (1.0 - 0.3 * clampf(n / 2.0 * 0.571 - r + 0.5, 0.0, 1.0))
				im.set_pixel(x, y, Color(0, 0, 0, a))
		_shadow = ImageTexture.create_from_image(im)
	return _shadow


## 몬스터 그림 (발이 0,0). 움직임은 _move_body 가 노드째로 기울이고 눌러요
func _draw_body() -> void:
	if _tex == null or kind == "dummy" or kind == "iprison":
		return
	var sc := float(_cfg.get("sc", 1.0)) * big
	var fw := float(_tex.get_width()) / int(_cfg.get("n", 8))
	var fr := _frame()
	var r := _row(int(fr[0]))
	var fh := float(r[1])
	var d := _dir()
	var src := Rect2(d * fw, float(r[0]), fw, fh)
	if fr[1]:   # 반대쪽 걸음: 거울 방향의 그림을 뒤집어요 (오른쪽 ↔ 왼쪽)
		src = Rect2(((12 - d) % 8) * fw, float(r[0]), -fw, fh)
	# dy: 다리를 넓게 벌린 큰 거미는 맨 앞발이 아니라 발 전체의 가운데가 그림자에 오게 내려 그려요
	var dst := Rect2(-fw * sc / 2, (float(r[2]) - fh) * sc + float(_cfg.get("dy", 0.0)) * big, fw * sc, fh * sc)
	if _cfg.has("glow"):
		var g: Array = _cfg["glow"]
		_body.draw_texture_rect_region(_tex, dst.grow(2), src, Color(g[0], g[1], g[2], float(g[3]) * 0.35))
	HeroSprite.stamp(_body, _tex, dst, src, 1.2, EDGE)
	_body.draw_texture_rect_region(_tex, dst, src, Color(2, 2, 2) if blink else Color.WHITE)
	if _fl_t > 0.0:   # 흰 번쩍임: 그림 모양 그대로 흰색을 덮어요 (던전이 어두워서 1보다 밝게 넣어야 진짜 흰색으로 보여요)
		_body.draw_texture_rect_region(_tex, dst, src, Color(7.3, 7.3, 7.3, _fl_a))


# ---------------------------------------------------------------- 쓰러지기
static var _falls := 0
const FALL_MAX := 24        # 한꺼번에 많이 죽어도 이만큼만 (렉 방지)
const SPIDER := ["cspider", "spitter", "huntsp", "silksp", "quillsp", "fangsp", "boltsp", "venomsp", "shellsp", "babysp", "leadsp", "bombsp", "gwar", "gsham", "cocoon", "grak", "silk"]


## 죽을 때: 사람 모양은 옆으로 쓰러지고, 거미는 뒤집히고, 건물은 주저앉아요. 그리고 흐려져요
func fall(layer: Node) -> void:
	if _tex == null or layer == null or _falls >= FALL_MAX or Game.lite_level() >= 2 or not is_visible_in_tree() or not _on_screen():
		return
	var f := Fall.new()
	f.tex = _tex
	var fw := float(_tex.get_width()) / int(_cfg.get("n", 8))
	var r := _row(0)
	f.src = Rect2(_dir() * fw, float(r[0]), fw, float(r[1]))
	f.sz = Vector2(fw, float(r[1])) * float(_cfg.get("sc", 1.0)) * big * scale
	f.side = _hs if _hs != 0.0 else (1.0 if cos(face) < 0.0 else -1.0)
	f.kind = 2 if fixed else (1 if kind in SPIDER else 0)
	f.big = radius >= 40.0
	f.flash = 0.4 if Game.weak_flash else 1.0
	f.position = get_parent().position + Vector2(0, (radius * 0.55 + float(_cfg.get("dy", 0.0)) * big) * scale.y - lift)
	layer.add_child(f)


class Fall extends Node2D:
	var tex: Texture2D
	var src: Rect2
	var sz: Vector2
	var side := 1.0
	var kind := 0
	var big := false
	var flash := 1.0
	var t := 0.0
	var _lit := true
	var _b: Node2D

	func _ready() -> void:
		EnemySprite._falls += 1
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_b = Node2D.new()
		_b.material = EnemySprite.mat()
		_b.draw.connect(_paint)
		add_child(_b)
		_process(0.0)

	func _exit_tree() -> void:
		EnemySprite._falls -= 1

	func _process(dt: float) -> void:
		t += dt
		if _lit and t > 0.07:
			_lit = false
			_b.queue_redraw()
		var T := 0.55 if big else 0.32
		var q := clampf((t - 0.05) / T, 0.0, 1.0)
		var e := q * q * (3.0 - 2.0 * q)
		var c := Vector2(0, -sz.y * 0.5)
		var rot := 0.0
		var sc := Vector2.ONE
		if kind == 0:      # 옆으로 쓰러짐
			rot = side * 1.45 * e
			c = c.lerp(Vector2(side * sz.y * 0.22, -sz.x * 0.2), e)
			c.y -= sin(q * PI) * 6.0
		elif kind == 1:    # 거미: 튀어 올라 뒤집힘
			rot = side * PI * e
			c = c.lerp(Vector2(side * 12.0, -sz.y * 0.36), e)
			c.y -= sin(q * PI) * 16.0
			sc.y = 1.0 - 0.18 * e
		else:              # 건물: 주저앉음
			sc = Vector2(1.0 + 0.12 * e, 1.0 - 0.75 * e)
			c = Vector2(0, -sz.y * 0.5 * sc.y)
		_b.transform = Transform2D(rot, sc, 0.0, c)
		var hold := T + (0.6 if big else 0.18)
		modulate.a = 1.0 - clampf((t - hold) / 0.4, 0.0, 1.0)
		if t > hold + 0.4:
			queue_free()

	func _paint() -> void:
		var dst := Rect2(-sz / 2.0, sz)
		_b.draw_texture_rect_region(tex, dst, src, Color(0.82, 0.82, 0.82))
		if _lit:
			_b.draw_texture_rect_region(tex, dst, src, Color(7.3, 7.3, 7.3, 0.85 * flash))


## 훈련용 짚인형: 나무 기둥 + 가로대 + 짚 몸통 (맞으면 살짝 흔들림)
func _draw_dummy(feet: float) -> void:
	draw_set_transform(Vector2(0, feet), 0, Vector2(1, 0.36))
	draw_circle(Vector2.ZERO, 16, Color(0, 0, 0, 0.4))
	draw_set_transform(Vector2(sin(_t * 40) * 2 if hurt > 0 else 0.0, 0))
	var wood := Color(0.42, 0.29, 0.17)
	var straw := col if hurt <= 0.04 else col.lightened(0.4)
	draw_rect(Rect2(-3, -44, 6, 44 + feet), wood)
	draw_rect(Rect2(-20, -34, 40, 5), wood)
	draw_rect(Rect2(-11, -40, 22, 26), straw)
	draw_rect(Rect2(-11, -40, 22, 4), col2)
	draw_rect(Rect2(-11, -24, 22, 3), col2)
	draw_circle(Vector2(0, -50), 9, straw)
	draw_circle(Vector2(-3, -51), 1.5, Color(0.2, 0.15, 0.1))
	draw_circle(Vector2(3, -51), 1.5, Color(0.2, 0.15, 0.1))
	draw_set_transform(Vector2.ZERO)


## 얼음 감옥: 얼음 기둥 + 남은 초
func _draw_jail() -> void:
	var r := radius
	var c := Color(0.62, 0.85, 1, 0.55) if hurt <= 0.04 else Color(0.9, 0.97, 1, 0.75)
	draw_colored_polygon(PackedVector2Array([Vector2(-r, 6), Vector2(-r, -r * 1.6), Vector2(0, -r * 2.4), Vector2(r, -r * 1.6), Vector2(r, 6)]), c)
	draw_polyline(PackedVector2Array([Vector2(-r, 6), Vector2(-r, -r * 1.6), Vector2(0, -r * 2.4), Vector2(r, -r * 1.6), Vector2(r, 6), Vector2(-r, 6)]), Color(0.91, 0.97, 1), 2.0)
	draw_rect(Rect2(-r * 0.6, -r * 2, 5, r * 1.8), Color(1, 1, 1, 0.5))
	var jt: float = get_parent().get("jail_t")
	if jt > 0:
		draw_string(ThemeDB.fallback_font, Vector2(-8, -r * 2.9), str(ceili(jt)), HORIZONTAL_ALIGNMENT_CENTER, 16, 18, Color.WHITE)
