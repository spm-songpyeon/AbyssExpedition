class_name Summon
extends Node2D
const Height = preload("res://scripts/height.gd")   # class_name 을 쓰면 PC판 뼈대가 바뀌어서 이렇게 불러요
## 소환수·설치물: 해골 궁수, 밴시, 지옥불 정령, 포탑.
## 강령술사 소환수는 언데드라 성기사·성직자의 신성 효과(회복·보호막·무적)를 받지 않아요.
## 해골 궁수·지옥불 정령은 체력이 있어서 적이 노리고 때려요 (기본 체력 + 주인 최대 체력 × hp_k, 방어력은 주인의 60%).
## 밴시·포탑은 무적이라 적이 노리지 않아요. 체력이 다 되거나, 시간이 다 되거나, 맵을 떠나면 사라져요.
## 움직임: 따라오기 → 싸우기 → 돌아오기 (아래 "움직임" 참고). 쏠 때는 늘 멈춰 서요.
## 벽: 벽 너머 적은 노리지 않고, 막히면 길을 찾아 돌아가요. 벽에 끼면 주인 곁으로 불러와요. (밴시는 벽을 뚫고 다니고 벽 너머도 공격해요)

var world: Node
var kind := "skel"
var life := -1.0               # -1 = 계속
var rng := 300.0
var rate := 1.0                # 초당 공격
var dmg_fn: Callable           # 공격 피해 (부를 때마다 지금 주문력으로 계산)
var magic := true
var spr := ""                  # 투사체 그림 (없으면 원)
var col := Color(0.8, 0.9, 1)
var speed := 230.0
var still := false             # 포탑: 움직이지 않음
var orbit := 0.0               # 밴시: 싸울 적이 없으면 주인 둘레를 천천히 맴돌아요 (반지름)
var aura_r := 0.0              # 지옥불 정령: 주변 지속 피해
var aura_fn: Callable
var aura_fixed := false        # 오라가 고정 피해 (방어력 무시) — 지옥불 정령
var split := false             # 공격을 절반 물리 + 절반 마법으로 — 지옥불 정령
var on_shot: Callable          # 공격할 때 추가 효과 (적을 넘겨요)
var on_gone: Callable          # 사라질 때 (증강: 화염 군주 폭발)
var haste_t := 0.0             # 공격 속도 +30% 남은 시간 (증강: 피의 의식)
var pierce := 0                # 투사체 관통 (증강: 해골 마법사)
var puppet := false            # 멀티: 다른 사람 소환수 그림자 (움직임은 Ghost 가 넣어 줘요)
var net_peer := 0              # 그림자의 주인 (피해를 보낼 사람)
var net_sid := 0               # 주인 컴퓨터의 진짜 소환수 번호 (그림자)
var no := 0                    # 내 소환수 번호 1~65535 (멀티: 남이 이 번호로 알려 줘요)
static var _no := 0
var _to := Vector2.ZERO
var hp := 1.0
var mhp := 1.0
var body := 12.0
var label := ""
var lead: Node2D = null       # 따라다니는 주인 (없으면 플레이어). 용병 소환수는 그 용병
var free_ai := false          # 지옥불 정령: 주인을 따라다니지 않고 혼자 적을 찾아 움직여요
var undead := true
var inv := true                # 무적 (밴시·포탑). set_hp_k 를 부르면 체력이 생겨요
var hp_k := 0.0                # 주인 최대 체력 × hp_k
var hp_base := 0.0             # 기본 체력 (해골 궁수 30 · 지옥불 정령 100)
var dead := false
var taunt := false             # (적이 고를 때 쓰는 값 — 소환수는 도발하지 않아요)
var _hurt := 0.0
var _hp_t := 0.0
var _stuck := 0.0
var _lp := Vector2.INF          # 주인의 지난 위치 (점멸·텔레포트 알아채기)
## 그림 (웹판 drawPetH2): art/heroes/<atlas>.png + data/h2meta.json. 없으면 예전처럼 도형으로 그려요
const ATLAS := {"skel": "skel", "banshee": "bans", "hell": "hell"}
## 각성 룬 초월 소환의 새 그림 (h2meta 에 있으면 그걸로, 아직 없으면 원래 그림을 크게 + 보랏빛으로)
const UP_ATLAS := {"skel": "lord", "banshee": "scream", "hell": "golem"}
const CURSE := 10.0            # 망령군주 저주: 주변 적 방어력
const CURSE_R := 160.0
var up := false                # 초월한 소환수
var curse_r := 0.0             # 망령군주: 저주가 닿는 반경
var _curse_cd := 0.0
const BODY_R := {"skel": 12.0, "banshee": 13.0, "hell": 22.0}
var face := 0.0
var _mv := false
var _lx := Vector2.INF
var _fT := -99.0               # 공격한 때 (공격 모션 0.42초)
var _fa := 0.0                 # 공격한 방향 (쏘면서 걸어도 몸은 쏜 쪽을 봐요)
var from := Vector2.INF        # 포탑: 던진 사람 손 자리 (여기서 상자로 날아와요)
var _meta: Dictionary = {}
var _tex: Texture2D
var _cmd_t := 0.0             # R 강제 이동 남은 시간
var _cmd_pos := Vector2.ZERO
var _path := PackedVector2Array()
var _repath := 0.0

var _cd := 0.5
var _t := 0.0
var _aura_cd := 0.5
var _ang := 0.0
var _flash := 0.0


var _tk := ""
var _tgt: Node2D = null        # 지금 노리는 적. 고르는 건 0.2초마다 (매 프레임 모든 적의 시야를 재면 소환수가 많을 때 크게 느려져요)
var _tgt_t := 0.0
var _had := false
var _tick := 0


func _init() -> void:
	_no = _no % 65535 + 1
	no = _no
	_tick = _no % 3


## 다시 그리기: 자리는 노드가 옮겨 주므로 그림은 초당 20번이면 충분해요 (소환수마다 엇갈리게). 던져서 펴지는 포탑만 매 프레임
func _redraw() -> void:
	_tick += 1
	if _tick % 3 == 0 or kind == "turret" or _t < 0.1:
		queue_redraw()


## 종류에 맞는 그림 불러오기 (멀티 그림자는 종류가 나중에 정해져서 그릴 때마다 확인)
func _ensure_tex() -> void:
	var tk := kind + ("*" if up else "")
	if _tk == tk:
		return
	_tk = tk
	_tex = null
	_meta = {}
	var ak: String = ATLAS.get(kind, "")
	if up and DB.h2meta.has(UP_ATLAS.get(kind, "")):
		ak = UP_ATLAS[kind]
	if ak != "" and DB.h2meta.has(ak):
		_meta = DB.h2meta[ak]
		_tex = DB.tex("res://art/heroes/%s.png" % ak)
		material = HeroSprite.outline_mat()
		if (_meta.a as Dictionary).has("atk8"):   # 새 그림: 보랏빛이 까맣게 죽지 않게, 가는 활이 끊기지 않게
			material = _pet_mat()
			texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		body = BODY_R.get(kind, body)


const REAL := 0.5   # 0 = 게임의 진한 색 · 1 = 원래 그림 색 (shaders/outline.gdshader)
static var _pmat: ShaderMaterial
static func _pet_mat() -> ShaderMaterial:
	if _pmat == null:
		_pmat = ShaderMaterial.new()
		_pmat.shader = load("res://shaders/outline.gdshader")
		_pmat.set_shader_parameter("real", REAL)
	return _pmat


var _safe := Vector2.INF   # 벽 속 막기: 마지막으로 바닥이었던 자리 (Dungeon.keep_out)


func _physics_process(dt: float) -> void:
	_t += dt
	if not puppet and world and world.dungeon and kind != "banshee":   # 밴시는 유령이라 벽을 뚫고 다녀요
		_safe = world.dungeon.keep_out(self, _safe)
	_mv = _lx != Vector2.INF and position.distance_to(_lx) > 0.25
	if _mv and position.distance_to(_lx) < 60:
		face = (position - _lx).angle()
	_lx = position
	if puppet:
		_hurt = maxf(0.0, _hurt - dt)
		position = position.lerp(_to, minf(1.0, dt * 14.0))
		_redraw()
		return
	_flash = maxf(0.0, _flash - dt)
	_hurt = maxf(0.0, _hurt - dt)
	if air != null:   # 뛰어내리는 중
		air = air.tick(self, dt)
		queue_redraw()
		return
	if not inv:
		_hp_t -= dt
		if _hp_t <= 0:
			_hp_t = 1.0
			_sync_hp()
	# 벽에 끼었으면 (0.4초) 주인 곁으로
	if not world.dungeon.walkable(position) and orbit <= 0:
		_stuck += dt
		var lp: Node2D = lead if lead and is_instance_valid(lead) else world.player
		if _stuck > 0.4 and lp:
			position = lp.position + Vector2(randf_range(-20, 20), 24)
			_path = PackedVector2Array()
			_stuck = 0.0
	else:
		_stuck = 0.0
	haste_t = maxf(0.0, haste_t - dt)
	if life > 0 and _t >= life:
		FX.burst(world.fx_layer, position, col, 12, 120)
		if on_gone.is_valid():
			on_gone.call()
		queue_free()
		return
	var p: Node2D = lead if lead and is_instance_valid(lead) else world.player
	if p == null:
		return
	if lead and not is_instance_valid(lead):
		queue_free()
		return
	# 주인이 한 번에 크게 움직였으면 (점멸·텔레포트·강제 이동) 곁으로 따라가요. 포탑은 제자리
	if not still and _lp != Vector2.INF and p.position.distance_to(_lp) > 160:
		_follow_jump(p)
	if _lp != Vector2.INF and p.position.distance_to(_lp) > 0.5:   # 주인이 가는 쪽 (천천히 돌려서, 살짝 방향을 틀 때 자리가 휙 바뀌지 않게)
		_hd = lerp_angle(_hd, (p.position - _lp).angle(), minf(1.0, dt * 4.0))
	_lp = p.position
	var tgt := _target(dt, p)
	_cd -= dt
	var ready := tgt != null and _cd <= 0
	if not still:
		_ai(dt, tgt, p)
		ready = ready and _rest >= SETTLE and not _ret and _cmd_t <= 0
	if ready and position.distance_to(tgt.position) <= rng and _sees(tgt):
		var r := rate * (1.3 if haste_t > 0 else 1.0)
		_cd = 1.0 / r
		_root = minf(ROOT, 0.55 / r)
		_attack(tgt)
	if curse_r > 0:   # 망령군주의 저주: 주변 적 방어력 감소
		_curse_cd -= dt
		if _curse_cd <= 0:
			_curse_cd = 0.5
			for e in world.enemies():
				if not e.dead and e.position.distance_to(position) < curse_r + e.radius:
					e.shred(CURSE, 1.0)
	if aura_r > 0:
		_aura_cd -= dt
		if _aura_cd <= 0:
			_aura_cd = 0.5
			world.dmg_tag = "pet"
			for e in world.enemies():
				if not e.dead and e.position.distance_to(position) < aura_r + e.radius and Height.area_hits(world.dungeon, position, e.position):
					e.take_hit(aura_fn.call(), true, _src(), false, false, aura_fixed)
			world.dmg_tag = ""
	_redraw()


func _src() -> Node:
	return lead if lead and is_instance_valid(lead) else world.player


## R 을 다시 누르면: 그 곳으로 강제 이동 (도착하거나 4초 지나면 다시 혼자 싸워요)
func command(to: Vector2) -> void:
	_cmd_pos = to
	_cmd_t = 4.0
	_path = PackedVector2Array()
	FX.ring(world.fx_layer, to, 30, col, 0.4)


# ------------------------------------------------------------------ 움직임
## 여러 게임의 소환수를 재 보고 같은 점만 골랐어요 (롤 요릭·애니·아이번, 마인크래프트 늑대, 테라리아, Alterworld 개발 일지):
##  · 싸우기: 사거리 안에 들면 멈춰 서서 쏴요. 쏘고 나서 다음 발까지 남는 시간에만 걸어요
##  · 앞장서기: 싸움이 나면 주인보다 적 쪽으로 나가 서요. 적은 가까운 쪽을 노리니까 주인 대신 맞아 줘요 (맞지 않는 밴시는 빼고)
##  · 따라오기: 주인 뒤쪽 제자리로 와서 서요. 조금 움직인 것(55)으로는 따라 움직이지 않아요 (주인이 서 있는데 계속 돌아다니면 어수선해요)
##  · 돌아오기: 주인과 너무 멀어지면(BACK) 싸움을 그만두고 달려와요. 멀수록 빨라요. 그래도 멀면(WARP) 순간이동
##  · R(강제 이동) 중에는 쏘지 않고 곧장 가요
const ROOT := 0.42             # 쏘는 동안 발을 멈추는 시간 (공격 동작 길이. 공격이 빠르면 짧아져요)
const SETTLE := 0.1            # 멈추고 나서 쏘기까지
const WARP := 620.0
## 지옥불 정령: 주인과 이만큼 넘게 멀어지면 (화면 밖) 싸우는 중이든 강제 이동(R) 중이든 주인 곁으로 순간이동해요
const HELL_FAR := 700.0
const SLOT := [0.55, -0.55, 1.35, -1.35]   # 주인 등 뒤에서 벌어진 각도 (넷이 한 줄)
static var _crews := {}        # 주인 번호 → 그 주인의 소환수들 (자리 나누기)
var _crew := 0
var _hd := PI / 2.0            # 주인이 가는 쪽
var _off := Vector2(-40, 30)   # 내 자리 (주인 기준)
var _off_t := 0.0
var _sep := Vector2.ZERO       # 다른 소환수와 겹쳤을 때 비켜설 쪽
var _root := 0.0
var _rest := 0.0               # 멈춰 선 시간
var _ret := false              # 돌아오는 중
var _fol := false              # 따라가는 중
var _chase := false            # 사거리까지 다가가는 중
var _jam := 0.0
var _slot := 0                 # 자리 번호
var _lead_on := false          # 주인보다 앞으로 나가는 중
const FRONT := 120.0           # 주인보다 이만큼 앞
const SPREAD := [0.5, -0.5, 0.9, -0.9]


## 싸우는 동안 주인과 벌어져도 되는 거리 · 싸움을 그만두는 거리 · 다시 싸우는 거리
func _keep() -> float:
	return 420.0 if free_ai else (190.0 if orbit > 0 else 260.0)


func _back() -> float:
	return 520.0 if free_ai else (330.0 if orbit > 0 else 420.0)


func _near() -> float:
	return 300.0 if free_ai else (150.0 if orbit > 0 else 200.0)


## 나서서 싸우는 거리: 주인에게서 이만큼 안의 적만
func _zone() -> float:
	return 340.0 if orbit > 0 else _keep() + rng * 0.85


func _exit_tree() -> void:
	if _crews.has(_crew):
		_crews[_crew].erase(self)
		if _crews[_crew].is_empty():
			_crews.erase(_crew)


## 0.2초마다: 내 자리와, 겹친 소환수가 있는지
func _find_slot(p: Node2D) -> void:
	var id := p.get_instance_id()
	if id != _crew:
		_exit_tree()
		_crew = id
		if not _crews.has(id):
			_crews[id] = []
		_crews[id].append(self)
	var i := 0
	var mine := true
	var near := 24.0 if _sep == Vector2.ZERO else 36.0
	_sep = Vector2.ZERO
	for o in _crews[id]:
		if o == self:
			mine = false
			continue
		if not is_instance_valid(o) or o.still:
			continue
		if (o.orbit > 0) != (orbit > 0):   # 떠다니는 밴시와 걷는 소환수는 자리를 따로 나눠요
			continue
		if mine:
			i += 1
		var d: Vector2 = position - o.position
		if d.length() < near:
			_sep += d.normalized() if d.length() > 1.0 else Vector2.from_angle(no * 2.4)
	_sep = _sep.normalized()
	_slot = i
	var v := Vector2.from_angle(_hd + PI + SLOT[i % 4]) * ((95.0 if orbit > 0 else 60.0) + 42.0 * (i / 4)) * Vector2(1, 0.8)
	if orbit <= 0 and not world.dungeon.walk_clear(p.position, p.position + v, 12.0):   # 벽이면 주인 쪽으로 바짝
		v *= 0.4
		if not world.dungeon.walk_clear(p.position, p.position + v, 12.0):
			v = Vector2.ZERO
	_off = v


## 멀수록 빨리 (주인이 장화를 신고 뛰어도 따라와요)
func _pace(far: float) -> float:
	return clampf(0.9 + far / 250.0, 1.0, 2.2)


## 싸울 때 설 자리: 주인과 적 사이, 옆으로 조금씩 벌려서
func _front(tgt: Node2D, p: Node2D) -> Vector2:
	var to: Vector2 = tgt.position - p.position
	return p.position + Vector2.from_angle(to.angle() + SPREAD[_slot % 4]) * minf(FRONT + 30.0 * (_slot / 4), to.length() * 0.6)


## 주인보다 뒤에 있으면 앞으로 나가요. 적이 이미 주인에게 붙었으면 그 자리에서 쏴요
func _step_up(d: float, tgt: Node2D, p: Node2D) -> bool:
	if orbit > 0 or free_ai:   # 밴시는 맞지 않고, 정령은 적에게 다가가니까 늘 앞이에요
		return false
	var pd: float = tgt.position.distance_to(p.position)
	if pd < 90.0:
		_lead_on = false
	elif d > pd - 25.0:
		_lead_on = true
	if _lead_on and position.distance_to(_front(tgt, p)) < 12.0:
		_lead_on = false
	return _lead_on


func _ai(dt: float, tgt: Node2D, p: Node2D) -> void:
	var far := position.distance_to(p.position)
	if far > (HELL_FAR if free_ai else WARP):
		_follow_jump(p)
		_rest = 0.0
		return
	_off_t -= dt
	if _off_t <= 0 or _crew == 0:
		_off_t = 0.2 + 0.01 * (no % 5)
		_find_slot(p)
	_root -= dt
	if _root > 0:   # 쏘는 중
		_rest += dt
		return
	var goal := Vector2.INF
	var k := 1.0
	if _cmd_t > 0:   # 강제 이동 (R)
		_cmd_t -= dt
		goal = _cmd_pos
		if position.distance_to(_cmd_pos) < 14:
			_cmd_t = 0.0
	else:
		_ret = far > (_near() if _ret else _back())
		if _ret:
			goal = p.position + _off
			k = _pace(far)
		elif tgt:
			_fol = false
			var d := position.distance_to(tgt.position)
			var hit := d <= rng and _sees(tgt)
			if hit and _cd <= SETTLE:   # 곧 쏴요: 서서 겨눠요
				_chase = false
			elif hit and far > _keep():   # 쏘는 사이: 주인 쪽으로
				goal = p.position + _off
				k = _pace(far)
			elif hit and _step_up(d, tgt, p):   # 쏘는 사이: 주인보다 앞으로
				goal = _front(tgt, p)
			elif hit and _sep != Vector2.ZERO:   # 쏘는 사이: 겹치면 비켜서요
				goal = position + _sep * 40.0
			else:   # 다가가기: 정령은 불 고리가 닿게 더 가까이
				var stop := rng * (0.6 if free_ai else 0.85)
				_chase = not hit or d > (stop if _chase or free_ai else rng)
				if _chase and far <= _keep() * 0.85:
					goal = tgt.position
				elif not hit and far > _keep():   # 닿지도 않고 주인과도 멀어요: 돌아가요 (사이 구간에서는 서 있어서 왔다 갔다 하지 않아요)
					goal = p.position + _off
					k = _pace(far)
			if goal == Vector2.INF:
				face = (tgt.position - position).angle()
		elif orbit > 0:
			_ang += dt * 0.9
			goal = p.position + Vector2(cos(_ang), sin(_ang) * 0.7) * orbit
			k = _pace(far)
		else:
			var at := p.position + _off
			var d := position.distance_to(at)
			if d > 55.0:
				_fol = true
			elif d < 12.0:
				_fol = false
			if _fol:
				goal = at
				k = _pace(far)
			elif _sep != Vector2.ZERO:
				goal = position + _sep * 40.0
	if goal == Vector2.INF:
		_rest += dt
		return
	_rest = 0.0
	var was := position
	if orbit > 0:   # 밴시는 벽을 뚫고 떠다녀요. 다 오면 스르르 느려져요
		var d := position.distance_to(goal)
		position = position.move_toward(goal, minf(speed * k, d * 5.0) * dt)
	else:
		_go(goal, dt, k)
	_jam = _jam + dt if position.distance_to(was) < 0.2 else 0.0
	if _jam > 0.6:   # 막혀서 제자리걸음: 그냥 서요
		_jam = 0.0
		_fol = false


## 목표로 한 걸음: 곧게 갈 수 없으면 길을 찾아 돌아가요. 벽에 막히면 벽을 따라 미끄러져요
func _go(goal: Vector2, dt: float, k := 1.0) -> void:
	var dir := (goal - position).normalized()
	var nx := goal
	if not world.dungeon.walk_clear(position, goal, 12.0):
		_repath -= dt
		if _repath <= 0 or _path.is_empty():
			_path = world.dungeon.path(position, goal)
			_repath = 0.5
		while _path.size() > 0 and position.distance_to(_path[0]) < 16:
			_path.remove_at(0)
		if _path.size() > 0:
			dir = (_path[0] - position).normalized()
			nx = _path[0]
	else:
		_path = PackedVector2Array()
	if Height.step(self, world.dungeon, dir, nx):
		return
	var stp := dir * minf(speed * k * dt * Height.pace(world.dungeon, position, dir), position.distance_to(nx))
	if world.dungeon.walkable(position + stp):
		position += stp
	elif world.dungeon.walkable(position + Vector2(stp.x, 0)):
		position.x += stp.x
	elif world.dungeon.walkable(position + Vector2(0, stp.y)):
		position.y += stp.y


## 주인 곁 빈 바닥으로 옮겨요
var air: Height.Air = null   # scripts/height.gd
func _follow_jump(p: Node2D) -> void:
	air = null
	var to: Vector2 = p.position + _off
	if not world.dungeon.walkable(to) or not world.dungeon.line_clear(p.position, to):
		to = p.position + Vector2(randf_range(-16, 16), 20)
		if not world.dungeon.walkable(to):
			to = p.position
	FX.burst(world.fx_layer, position, col, 8, 90)
	position = to
	_path = PackedVector2Array()
	_cmd_t = 0.0
	_ret = false
	_fol = false
	FX.burst(world.fx_layer, position, col, 8, 90)


## 벽 너머가 아닌지 (아주 가까우면 그냥 보여요). 밴시는 유령이라 벽 너머도 보고 공격해요
func _sees(e: Node2D) -> bool:
	if kind == "banshee":
		return true
	return position.distance_to(e.position) < 40 or Height.sight(world.dungeon, position, e.position)


## 노리는 적: 0.2초마다 새로 골라요 (소환수마다 엇갈리게). 그 적이 죽거나 멀어지면 바로 다시 골라요
func _target(dt: float, p: Node2D) -> Node2D:
	# 지휘 증강: 플레이어가 평타로 친 적을 먼저
	var sk = world.player.get("skills") if world.player else null
	if sk and world.player.buff.has("cmd") and sk.cmd_target and is_instance_valid(sk.cmd_target) and not sk.cmd_target.dead and sk.cmd_target.position.distance_to(position) < rng + 260 and _sees(sk.cmd_target):
		return sk.cmd_target
	_tgt_t -= dt
	if _had and (not is_instance_valid(_tgt) or _tgt.dead or _tgt.untargetable() or _tgt.position.distance_to(position) > (600.0 if free_ai else rng + 260) or (not still and _tgt.position.distance_to(p.position) > _zone() + 80.0)):
		_had = false
		_tgt = null
		_tgt_t = 0.0
	if _tgt_t <= 0.0:
		_tgt_t = 0.2 + 0.01 * (no % 5)
		_tgt = _pick_target(p)
		_had = _tgt != null
	return _tgt


## 가까운 적부터. 표식이 있으면 먼저, 노리던 적은 조금 더 가까운 적이 나타나도 바꾸지 않아요. 주인에게서 너무 먼 적에게는 나서지 않아요
func _pick_target(p: Node2D) -> Node2D:
	var best: Node2D = null
	var bd := 1e9
	var far := 600.0 if free_ai else rng + 260
	var zone := _zone()
	for e in world.enemies():
		if e.dead or e.untargetable():
			continue
		var r: float = e.position.distance_to(position)
		if r >= far or (not still and e.position.distance_to(p.position) > zone):
			continue
		var d := r - (400.0 if e.marked > 0 else 0.0) - (60.0 if _had and e == _tgt else 0.0)
		if d < bd and _sees(e):
			bd = d
			best = e
	return best


# ------------------------------------------------------------------ 체력 (해골 궁수·지옥불 정령)
## 체력 켜기: 주인 최대 체력 × k. 적이 노릴 수 있게 돼요
func set_hp_k(k: float, base := 0.0) -> void:
	inv = false
	hp_k = k
	hp_base = base
	mhp = 0.0
	_sync_hp()
	hp = mhp
	add_to_group("pets")


## 주인 최대 체력이 바뀌면 (레벨·아이템) 같은 비율로 따라가요
func _sync_hp() -> void:
	var o := _src()
	if o == null or o.get("stats") == null:
		return
	var m: float = maxf(1.0, round(hp_base + float(o.stats.hp) * hp_k))
	if mhp > 0 and m != mhp:
		hp = hp / mhp * m
	mhp = m


func armor() -> float:
	var o := _src()
	return float(o.stats.ar) * 0.6 if o and o.get("stats") != null else 0.0


func take_hit(raw: float, magic: bool, _from: Node = null) -> float:
	if puppet:   # 다른 사람 소환수 그림자: 방장이면 피해를 주인에게 보내요 (체력은 주인이 깎아서 다시 알려 줘요)
		if not inv and not dead and Net.online and Net.is_host and net_peer > 0:
			Net.pet_hurt(net_peer, net_sid, raw, magic, _from.nid if _from is Enemy else -1)
			_hurt = 0.15
		return 0.0
	if inv or dead:
		return 0.0
	if _from is Enemy and not _from.elite.is_empty() and not _from.dead and not _from._chain:   # 엘리트 특성 (도둑질하는 등). 충격·연타로 맞은 건 다시 안 불러요 (끝없는 반복 막기)
		_from.elite_hit.call_deferred(self, raw)
	var d := maxf(0.1, round(raw * DB.armor_mul(armor(), magic) * 10.0) / 10.0)
	hp -= d
	_hurt = 0.15
	FX.text_at(world.fx_layer, position + Vector2(0, -40), ("%.1f" % d) if d < 10 else str(int(d)), Color(1, 0.6, 0.5), 12)
	if hp <= 0:
		_die()
	return d


func heal_by(v: float) -> void:
	if not inv and not dead:
		hp = minf(mhp, hp + v)


func _die() -> void:
	hp = 0.0
	dead = true
	remove_from_group("pets")
	FX.burst(world.fx_layer, position, col, 16, 150)
	if on_gone.is_valid():
		on_gone.call()
	queue_free()


func _attack(e: Node2D) -> void:
	_flash = 0.15
	if kind == "turret":
		Sfx.play("turret_shot", position)
	_fT = _t
	face = (e.position - position).angle()
	_fa = face
	var pr := Projectile.new()
	pr.world = world
	pr.position = position
	pr.vel = (e.position - position).normalized() * 600
	if lead == null or lead == world.player:   # 멀티: 한 발마다 따로 알리지 않고 내 소식에 함께 실어요 (Net.pshot)
		pr.quiet = true
		Net.pshot(no, face, minf(rng + 80.0, 1020.0) if pierce > 0 else position.distance_to(e.position), SPRS.find(spr))
	pr.dmg = dmg_fn.call()
	pr.magic = magic
	_shot_look(pr)
	pr.crit_ok = false
	var sv := _src()
	var dm: float = pr.dmg
	var sp := split
	pr.hit_fn = func(x):
		if sp:   # 절반 물리 + 절반 마법 (숫자도 흰색·보라색 두 줄로)
			return x.take_hit(dm * 0.5, false, sv, false) + x.take_hit(dm * 0.5, true, sv, false)
		return x.take_hit(dm, magic, sv, false)
	pr.max_dist = rng + 80
	pr.pierce = pierce
	if pierce == 0:
		pr.home = e
	if on_shot.is_valid():
		pr.on_hit = on_shot
	pr.tag = "pet"
	world.proj_layer.add_child(pr)


## 투사체 모양 (진짜와 멀티 그림자가 같이 써요)
func _shot_look(pr: Projectile) -> void:
	pr.spr = spr
	pr.col = col
	if spr == "nec_arrow":   # 해골 궁수 화살: 맞으면 뼛조각이 튀어요
		pr.hit_fx = "nec_arrow_hit"
		pr.hit_fx_r = 34.0
	elif spr == "nec_fire":   # 지옥불 정령: 보라·초록 불꽃이 터져요
		pr.hit_fx = "nec_fire_hit"
		pr.hit_fx_r = 38.0
		pr.scale_k = 0.42   # 작은 해골 불덩이
	elif kind == "banshee" and SheetFX.has("nec_banshee_hit"):   # 밴시: 유령이 퍼져요
		pr.hit_fx = "nec_banshee_hit"
		pr.hit_fx_r = 36.0
	if up and kind != "hell":   # 초월: 화살과 비명이 더 커요
		pr.scale_k *= 1.5
	if kind == "banshee":   # 밴시 공격은 벽을 뚫고 날아가요
		pr.ghost = true


# ------------------------------------------------------------------ 멀티: 작게 묶어 보내기
## 한 마리에 16바이트 (전에는 96바이트라, 소환수가 많으면 피해·스킬 소식이 나갈 자리가 없었어요)
const KINDS := ["skel", "banshee", "hell", "turret"]
const SPRS := ["", "nec_arrow", "arrow", "nec_fire", "fireball", "bullet"]   # 투사체 그림 (여기 없으면 원)
const ROW := 16


static func pack(list: Array) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(list.size() * ROW)
	var o := 0
	for s in list:
		var k := minf(1.0, 60000.0 / maxf(1.0, s.mhp))
		b.encode_u8(o, maxi(0, KINDS.find(s.kind)) | (0x80 if s.up else 0))   # 맨 앞 비트 = 초월
		b.encode_s16(o + 1, clampi(roundi(s.position.x), -32768, 32767))
		b.encode_s16(o + 3, clampi(roundi(s.position.y), -32768, 32767))
		b.encode_u8(o + 5, clampi(int(s.col.r * 255.0), 0, 255))
		b.encode_u8(o + 6, clampi(int(s.col.g * 255.0), 0, 255))
		b.encode_u8(o + 7, clampi(int(s.col.b * 255.0), 0, 255))
		b.encode_u16(o + 8, clampi(roundi(s.aura_r), 0, 65535))
		b.encode_u16(o + 10, s.no)
		b.encode_u16(o + 12, 65535 if s.inv else clampi(ceili(s.hp * k), 0, 60000))   # 65535 = 무적
		b.encode_u16(o + 14, clampi(roundi(s.mhp * k), 1, 60000))
		o += ROW
	return b


## → [[종류, x, y, 색, 오라, 번호, 체력(무적이면 -1), 최대 체력, 초월]...]
static func unpack(b: PackedByteArray) -> Array:
	var out: Array = []
	for i in b.size() / ROW:
		var o := i * ROW
		var h := b.decode_u16(o + 12)
		out.append([KINDS[mini(b.decode_u8(o) & 0x7F, KINDS.size() - 1)], float(b.decode_s16(o + 1)), float(b.decode_s16(o + 3)), Color8(b.decode_u8(o + 5), b.decode_u8(o + 6), b.decode_u8(o + 7)),
			float(b.decode_u16(o + 8)), b.decode_u16(o + 10), -1.0 if h == 65535 else float(h), float(b.decode_u16(o + 14)), b.decode_u8(o) >= 0x80])
	return out


## 그림자가 쏘는 그림: 주인이 알려 준 방향·거리로 (맞히지 않아요. 피해는 주인이 따로 보내요)
func puppet_shot(a: float, dist: float, si: int) -> void:
	_fT = _t
	_flash = 0.15
	face = a
	_fa = a
	spr = SPRS[si] if si >= 0 and si < SPRS.size() else ""
	var pr := Projectile.new()
	pr.world = world
	pr.visual = true
	pr.position = position
	pr.vel = Vector2.from_angle(a) * 600
	_shot_look(pr)
	pr.max_dist = maxf(20.0, dist)
	world.proj_layer.add_child(pr)


func _draw() -> void:
	var a := 1.0 if life < 0 else clampf((life - _t) * 2.0, 0.3, 1.0)
	var bob := sin(_t * 4.0) * 3.0
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.5))
	draw_circle(Vector2(0, 4), body * 0.9, Color(0, 0, 0, 0.3 * a))
	draw_set_transform(Vector2.ZERO)
	_ensure_tex()
	if _tex and _draw_h2(a):
		_draw_bars()
		return
	var c := col.lightened(0.4) if _flash > 0 else col
	if _hurt > 0:
		c = Color(1, 0.35, 0.3)
	if kind == "turret" and _draw_turret(a):
		_draw_bars()
		return
	match kind:
		"turret":
			draw_rect(Rect2(-12, -14, 24, 14), Color(0.3, 0.3, 0.36, a))
			draw_circle(Vector2(0, -20), 9, Color(c, a))
			draw_line(Vector2(0, -20), Vector2(16, -24), Color(0.2, 0.2, 0.25, a), 4)
		"banshee":
			var pts := PackedVector2Array([Vector2(-11, -8 + bob), Vector2(0, -34 + bob), Vector2(11, -8 + bob), Vector2(6, 4 + bob), Vector2(0, -2 + bob), Vector2(-6, 4 + bob)])
			draw_colored_polygon(pts, Color(c, 0.75 * a))
			draw_circle(Vector2(-3, -24 + bob), 2, Color(0.1, 0, 0.2, a))
			draw_circle(Vector2(3, -24 + bob), 2, Color(0.1, 0, 0.2, a))
		"hell":
			draw_circle(Vector2(0, -22 + bob), 14, Color(1, 0.45, 0.1, 0.5 * a))
			draw_circle(Vector2(0, -22 + bob), 9, Color(1, 0.8, 0.3, a))
			if aura_r > 0:
				draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.62))
				draw_arc(Vector2.ZERO, aura_r, 0, TAU, 40, Color(1, 0.4, 0.1, 0.35 * a), 2)
		_:
			draw_rect(Rect2(-5, -26, 10, 18), Color(0.85, 0.83, 0.75, a))
			draw_circle(Vector2(0, -31), 6, Color(0.92, 0.9, 0.82, a))
			draw_circle(Vector2(-2, -32), 1.5, Color(c, a))
			draw_circle(Vector2(2, -32), 1.5, Color(c, a))
			draw_line(Vector2(6, -28), Vector2(9, -12), Color(0.5, 0.35, 0.2, a), 2)
	_draw_bars()


## 포탑 그림 (art/fx/mag_turret_summon.png 8칸): 1~3칸 설치 · 8칸 서 있는 몸 · 쏠 때 4~6칸 · 끝날 때 7칸 연기
## 그림 속 포탑은 오른쪽을 봐요 → 왼쪽 적을 쏘면 좌우를 뒤집어요. 칸마다 포탑 크기가 달라서 칸별로 그릴 폭을 맞춰요
const TURRET_W := [353.0, 240.0, 231.0, 205.0, 205.0, 205.0, 236.0, 238.0]   # 포탑 몸이 늘 60px 쯤 되게 (칸마다 몸 크기가 달라요)
func _draw_turret(a: float) -> bool:
	var t2 := DB.tex("res://art/fx/sni_turret.png")
	if t2 != null:
		return _draw_turret_box(t2, a)
	var tx := DB.tex("res://art/fx/mag_turret_summon.png")
	if tx == null:
		return false
	var i := 7
	if _t < 0.36:
		i = mini(2, int(_t / 0.12))
	elif life > 0 and life - _t < 0.35:
		i = 6
	elif _t - _fT < 0.24:
		i = 3 + mini(2, int((_t - _fT) / 0.08))
	var fw := tx.get_width() / 8.0
	var fh := float(tx.get_height())
	var w: float = TURRET_W[i]
	var h := w * fh / fw
	draw_set_transform(Vector2(0, -14), 0, Vector2(-1 if cos(face) < 0 else 1, 1))
	draw_texture_rect_region(tx, Rect2(-w / 2, -h / 2, w, h), Rect2(i * fw, 0, fw, fh), Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO)
	return true


## 새 포탑 (art/fx/sni_turret.png 8칸): 1~2칸 날아오는 상자 · 3~6칸 다리를 펴고 총이 올라옴 · 7~8칸 서서 쏘기. 끝날 때는 다시 접혀요
const T_FLY := 0.22
func _draw_turret_box(tx: Texture2D, a: float) -> bool:
	var t := _t if from != Vector2.INF else _t + T_FLY
	var at := Vector2(0, -30)
	var rot := 0.0
	var i := 0
	var sq := 0.0
	if t < T_FLY:
		var u := t / T_FLY
		at = (from - position).lerp(at + Vector2(0, 14), u) + Vector2(0, -46.0 * sin(u * PI))
		rot = u * TAU * (1.0 if from.x < position.x else -1.0)
		i = int(t / 0.05) % 2
	elif life > 0 and life - _t < 0.3:
		i = [0, 3, 4, 5][clampi(int((life - _t) / 0.075), 0, 3)]
	elif t < T_FLY + 0.36:
		i = 2 + int((t - T_FLY) / 0.09)
		sq = 0.18 * maxf(0.0, 1.0 - (t - T_FLY) / 0.12)
	else:
		i = 6 + int(_t / 0.45) % 2
	var shot := clampf(1.0 - (_t - _fT) / 0.14, 0.0, 1.0) if i >= 5 else 0.0
	var fw := tx.get_width() / 8.0
	var fh := float(tx.get_height())
	var wd := 74.0
	var h := wd * fh / fw
	var fl := -1.0 if cos(face) < 0 and i >= 3 else 1.0
	draw_set_transform(at + Vector2(-3.0 * shot * fl, 0), rot, Vector2(fl * (1.0 + sq), 1.0 - sq))
	draw_texture_rect_region(tx, Rect2(-wd / 2, -h / 2, wd, h), Rect2(i * fw, 0, fw, fh), Color(1, 1, 1, maxf(a, 0.7)))
	if shot > 0.3:   # 총구 불꽃
		var fx := DB.tex("res://art/fx/sni_charge.png")
		if fx != null:
			var cw := fx.get_width() / 8.0
			draw_texture_rect_region(fx, Rect2(wd * 0.27 - 15, -h * 0.32 - 15, 30, 30), Rect2(6 * cw, 0, cw, fx.get_height()))
	draw_set_transform(Vector2.ZERO)
	return true


## 다쳤으면 작은 체력 막대 (머리 위)
func _draw_bars(top := -50.0) -> void:
	if inv or mhp <= 0 or hp >= mhp:
		return
	draw_set_transform(Vector2.ZERO)
	var bw := 26.0
	var y := _top if _tex else top
	draw_rect(Rect2(-bw / 2, y, bw, 3), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(-bw / 2, y, bw * clampf(hp / mhp, 0, 1), 3), Color(0.55, 0.9, 0.5))


var _top := -50.0

static func _dir8(a: float) -> int:   # 0 오른쪽 · 2 아래 · 4 왼쪽 · 6 위
	return posmod(roundi(a / (PI / 4.0)), 8)


## 웹판 drawPetH2: 공격 0.42초 → 공격 모션, 옆으로 움직이면 걷기, 아래·옆 아래쪽이면 숨쉬기, 나머지는 8방향
func _draw_h2(a: float) -> bool:
	var A: Dictionary = _meta.get("a", {})
	if not A.has("dir"):
		return false
	var fly := kind == "banshee"
	var bob := sin(_t * 3.0) * 4.0 if fly else 0.0
	draw_set_transform(Vector2(0, 4), 0, Vector2(1, 0.4))   # 그림자
	draw_circle(Vector2.ZERO, body * 0.9, Color(0, 0, 0, 0.32 * a))
	draw_set_transform(Vector2.ZERO)
	var c := cos(face)
	var d := _dir8(face)
	var nm := "dir"
	var fr: Array = []
	var flip := c < 0
	var sy := 0.0
	var mv8 := Vector2.ZERO
	if A.has("atk8"):   # 새 그림: 서기·걷기·공격이 모두 8방향
		flip = false
		var u := (_t - _fT) / 0.42
		if u < 1.0:
			fr = A.atk8[_dir8(_fa)]
			var push := (1.0 - u) * (1.0 - u)
			if kind == "hell":   # 주먹을 내지르며 몸이 앞으로
				mv8 = Vector2.from_angle(_fa) * Vector2(1, 0.62) * 8.0 * push
			elif fly:   # 비명을 지를 때 몸이 부풀어요
				sy = 1.0 + 0.09 * push
			else:   # 활을 쏜 반동
				mv8 = Vector2.from_angle(_fa) * Vector2(1, 0.62) * -3.0 * push
		elif _mv and A.has("w8"):   # 한 발 → 서기 → 반대발 → 서기
			var st := int(_t * (6.5 if kind == "hell" else 8.5)) % 4
			fr = A.dir[d] if st % 2 == 1 else A.w8[st / 2][d]
		else:
			fr = A.dir[d]
			sy = 1.0 + sin(_t * 3.0) * 0.015
	elif _t - _fT < 0.42 and A.has("atk"):
		nm = "atk"
		var L: Array = A.atk
		fr = L[mini(L.size() - 1, int((_t - _fT) / 0.42 * L.size()))]
	elif _mv and A.has("walk") and absf(c) > 0.38:
		nm = "walk"
		fr = A.walk[int(_t * 9) % A.walk.size()]
	elif _mv:
		fr = A.dir[d]
		flip = false
		sy = 1.0 + absf(sin(_t * 10)) * 0.03
	elif A.has("idle") and d in [0, 1, 3, 4]:
		nm = "idle"
		fr = A.idle[int(_t * 4) % A.idle.size()]
		flip = d == 3 or d == 4
	else:
		fr = A.dir[d]
		flip = false
		sy = 1.0 + sin(_t * 3.0) * 0.015
	var K: float = float(_meta.s) * float(_meta.get("m", {}).get(nm, 1.0))
	var plain: bool = up and not DB.h2meta.has(UP_ATLAS.get(kind, ""))   # 초월했는데 새 그림이 아직 없음
	if plain:
		K *= 1.25
	var fl := (fr.size() > 6 and int(fr[6]) == 1) != flip
	var oy := body * 0.7 - bob
	if _mv and not fly and air == null and world != null:   # 계단·비탈에서 들썩여요
		oy -= Height.step_bob(world.dungeon, position)
	draw_set_transform(Vector2(0, oy) + mv8, 0, Vector2(-1.0 if fl else 1.0, sy if sy != 0.0 else 1.0))
	var src := Rect2(fr[0], fr[1], fr[2], fr[3])
	var dst := Rect2(-float(fr[4]) * K, -float(fr[5]) * K, float(fr[2]) * K, float(fr[3]) * K)
	var mod := Color(1, 1, 1, a)
	if plain:
		mod = Color(1.25, 1.05, 0.95, a) if kind == "hell" else Color(0.95, 0.72, 1.2, a)
	if _hurt > 0:
		mod = Color(1.6, 0.6, 0.55, a)
	HeroSprite.stamp(self, _tex, dst, src)
	draw_texture_rect_region(_tex, dst, src, mod)
	draw_set_transform(Vector2.ZERO)
	_top = oy - float(fr[5]) * K - 6.0
	if plain:   # 작은 금빛 왕관
		for q in [[-8, 0, 16, 4], [-8, -4, 4, 4], [-2, -6, 4, 6], [4, -4, 4, 4]]:
			draw_rect(Rect2(q[0], _top - 2 + q[1], q[2], q[3]), Color(1, 0.82, 0.35, a))
		_top -= 10.0
	if up and kind == "skel":   # 망령군주의 저주가 닿는 곳
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.62))
		draw_arc(Vector2.ZERO, CURSE_R, 0, TAU, 40, Color(0.7, 0.4, 1, 0.28 * a), 2)
		draw_set_transform(Vector2.ZERO)
	if aura_r > 0:   # 지옥불 정령 불꽃 둘레
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.62))
		draw_arc(Vector2.ZERO, aura_r, 0, TAU, 40, Color(1, 0.4, 0.1, 0.35 * a), 2)
		draw_set_transform(Vector2.ZERO)
	return true
