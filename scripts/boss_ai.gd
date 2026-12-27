class_name BossAI
extends RefCounted
## 보스·중간 보스 패턴 (웹판 bossAI · act5AI). Enemy 가 매 프레임 tick 을 불러요.
## 기본 공격(쫓아가서 때리기)은 Enemy 가 그대로 하고, 여기서는 시간마다 큰 기술을 써요.
## 체력 30% 아래면 격노: 기술 간격 ×0.65. 체력 50% 아래에서 한 번 부하를 불러요.

var e: Enemy
var t := {}                  # 기술별 남은 시간 (a·b·c)
var home := Vector2.INF      # 처음 싸우기 시작한 자리 (용암·모래폭풍 기준)
var busy := 0.0              # 기술 준비 중: 제자리에 서 있어요
var act_t := 0.0             # 공격 패턴을 쓰는 중 (경고 장판이 터질 때까지 · 탄환을 쏜 직후). 용병 스킬 설정이 봐요
var dash_t := 0.0            # 돌진 중
var dash_a := 0.0
var whirl := 0.0             # 칼날 폭풍 (벨모어)
var _wt := 0.0
var hid := 0.0               # 연막 (카심): 안 보이고 맞지 않아요
var storm := false           # 황혼의 모래폭풍 (네페르칸)
var _storm_t := 2.0
var jail: Enemy = null       # 얼음 감옥 (엘퀴네스)
var _sum := false
var evo: BossEvo = null       # 진화 보스 (에피소드 3·5)


func _init(en: Enemy) -> void:
	e = en
	for n in ["a", "b", "c"]:
		t[n] = randf_range(2.0, 4.0)
	evo = BossEvo.make(self)


var _wc: Node = null   # 게임 화면 (보스가 죽어 사라진 뒤에 터지는 장판도 쓸 수 있게 기억해 둬요)


## 보스가 있는 방 안인지 (봉인이 닫혀 있으면 봉인 테두리, 아니면 중간보스·막 보스 방 테두리)
func _in_home(q: Vector2) -> bool:
	var w := _w()
	if w == null:
		return true
	if not w.seal.is_empty() and w.seal.get("who") == e:
		return w.in_seal(q)
	var rm: Dictionary = {}
	if e.boss == "mid" and e == w.mid_ref:
		rm = w.mid_room
	elif e.boss == "act" and w.field != null and e == w.boss_ref:
		rm = w.field.br
	if rm.is_empty():
		return true
	var v: Vector2 = q - w.dungeon.fpos(Vector2(rm.cx, rm.cy))
	var lim: float = float(rm.R) * 0.95
	return maxf(absf(v.x), absf(v.y)) <= lim if rm.get("sq", false) else v.length() <= lim


func _w() -> Node:
	if is_instance_valid(e):
		_wc = e.world
	return _wc


func _log(s: String, c: String) -> void:
	_w().log_msg(s, Color.html(c))


func _ang(p: Node2D) -> float:
	return (p.position - e.position).angle()


## 경고 장판
func zone(kind: String, pos: Vector2, o: Dictionary) -> EZone:
	var z := EZone.new()
	z.world = _w()
	z.src = e
	z.kind = kind
	z.position = pos
	for k in o:
		if k != "aim":
			z.set(k, o[k])
	act_t = maxf(act_t, z.delay)
	_w().fx_layer.add_child(z)
	if (kind == "cone" or kind == "line") and pos == e.position and o.has("a") and o.get("aim", true):   # 몸에서 뻗는 공격: 끝날 때까지 그쪽을 봐요
		aim(float(o.a), float(o.get("delay", 0.5)) + 0.3)
	return z


var _aim_a := 0.0
var _aim_t := 0.0
## 정한 방향을 잠깐 바라봐요 (공격 방향과 그림이 어긋나지 않게)
func aim(a: float, tm: float) -> void:
	_aim_a = a
	_aim_t = tm
	e.face = a
	e.sprite.face = a


## 지금 공격 패턴을 쓰는 중인지 (평타는 아니에요)
func acting() -> bool:
	return act_t > 0.0 or busy > 0.0 or dash_t > 0.0 or whirl > 0.0


## 보스 탄환 (slow: 맞으면 둔화)
func shoot(a: float, sp: float, d: float, r: float, c: String, life: float, slow := false) -> void:
	var pr := Projectile.new()
	pr.world = _w()
	pr.from_player = false
	pr.position = e.position
	pr.vel = Vector2.from_angle(a) * sp
	pr.dmg = d
	pr.max_dist = sp * life
	pr.col = Color.html(c)
	pr.radius = r
	pr.shooter = e
	pr.slow_t = 1.5 if slow else 0.0
	pr.pat = true   # 5막 추위: 보스 패턴
	act_t = maxf(act_t, 0.6)
	_w().proj_layer.add_child(pr)


## p 주변 무작위 자리 (첫 번째는 p 바로 위)
func around(p: Vector2, j: int, r0: float, r1: float) -> Vector2:
	if j == 0:
		return p
	for k in 8:
		var q := p + Vector2.from_angle(randf() * TAU) * randf_range(r0, r1)
		if _w().dungeon.walkable(q):
			return q
	return p


func spawn(k: String, n: int, spread: float) -> void:
	for j in n:
		var q := e.position + Vector2(randf_range(-spread, spread), randf_range(-spread, spread))
		if not _w().dungeon.walkable(q):
			q = e.position
		var m: Enemy = _w().spawn_enemy(k, q)
		if m:
			m.aggro = true
			m.xp = 0.0     # 보스가 부른 몹: 경험치·골드 없음 (무한 사냥 막기)
			m.gold = 0.0


func _rings(spec: Array, c: String) -> void:
	var p := e.position
	for s in spec:
		var r0: float = s[0]
		var r1: float = s[1]
		var fire := func(_z):
			FX.ring(_w().fx_layer, p, r1, Color.html(c).lightened(0.3), 0.4)
			_w().shake(6.0 if r0 == 0 else 4.0)
		zone("ring" if r0 > 0 else "circle", p, {"r0": r0, "r": r1, "delay": s[2], "dmg": e.dmg * s[3], "col": Color.html(c), "on_fire": fire})


func _blasts(p: Node2D, n: int, r: float, dl: float, step: float, dm: float, c: String, spread: float) -> void:
	var q := p.position
	for j in n:
		var at := around(q, j, 60.0, spread)
		zone("circle", at, {"r": r, "delay": dl + j * step, "dmg": e.dmg * dm, "col": Color.html(c),
			"on_fire": func(z): FX.burst(_w().fx_layer, z.position, Color.html(c).lightened(0.2), 16, 220)})


## 기절로 패턴 끊기: 돌진·칼날 폭풍·준비 동작과 아직 안 터진 경고 장판을 없애요. 끊은 게 있으면 true
func interrupt() -> bool:
	var cut := dash_t > 0 or whirl > 0 or busy > 0
	dash_t = 0.0
	whirl = 0.0
	busy = 0.0
	act_t = 0.0
	e.sprite.pose_end()
	for z in _w().fx_layer.get_children():
		if z is EZone and z.src == e and not z._fired and z.dur < 30.0:
			z.queue_free()
			cut = true
	e.sprite.attacking = false
	return cut


## 한 프레임. true 면 이번 프레임 움직임을 보스 패턴이 맡았어요 (기본 AI 건너뜀)
func tick(dt: float, p: Node2D) -> bool:
	if home == Vector2.INF:
		home = e.position
	var enr := e.hp < e.mhp * (evo.enr_at() if evo else 0.3)
	var sp := (0.65 if enr else 1.0) * (1.0 / 1.3 if e.key == "mortax" else 1.0) * (evo.spm() if evo else 1.0)
	for n in ["a", "b", "c"]:
		t[n] -= dt
	_aim_t -= dt
	act_t -= dt
	var half := not _sum and e.hp < e.mhp * 0.5
	if half:
		_sum = true
	_patterns(p, sp, enr, half)
	if storm:
		_storm_tick(dt)
	if evo and evo.tick(dt, p, sp):
		return true
	# 움직임
	if dash_t > 0:
		dash_t -= dt
		e.sprite.pose("dash", 0.12)
		busy = maxf(0.0, busy - dt)
		e.velocity = Vector2.from_angle(dash_a) * 1400.0
		var nx: Vector2 = e.position + e.velocity * dt
		if not e.world.dungeon.walkable(nx) or not _in_home(nx):   # 벽이나 방 테두리(빨간 봉인)에 닿으면 돌진 끝 — 문으로 빠져나가지 않게
			dash_t = 0.0
			e.velocity = Vector2.ZERO
			return true
		e.move_and_slide()
		if e.get_slide_collision_count() > 0:   # 벽 테두리에 부딪혔어요 (몸끼리는 안 부딪혀요)
			dash_t = 0.0
		e.sprite.moving = true
		return true
	if whirl > 0:
		whirl -= dt
		_wt -= dt
		e.velocity = Vector2.from_angle(_ang(p)) * 175.0
		if not _in_home(e.position + e.velocity * dt):   # 칼날 폭풍도 방 밖으로는 안 따라가요
			e.velocity = Vector2.ZERO
		e.move_and_slide()
		e.sprite.moving = true
		e.sprite.attacking = true
		e.sprite.face += dt * 18.0
		if _wt <= 0:
			_wt = 0.3
			FX.ring(_w().fx_layer, e.position, 110, Color(0.9, 0.85, 0.8), 0.2)
			for o in [_w().player] + _w().mercs:
				if is_instance_valid(o) and not o.dead and o.position.distance_to(e.position) < 124:
					Player.pat_hit = true
					o.take_hit(e.dmg * 0.35, false, e)
					Player.pat_hit = false
		if whirl <= 0:
			e.sprite.attacking = false
		return true
	if hid > 0:
		hid -= dt
		busy = maxf(0.0, busy - dt)
		e.velocity = Vector2.ZERO
		if hid <= 0:   # 연막에서 튀어나와 기습
			var q := p.position + Vector2.from_angle(randf() * TAU) * 70.0
			e.position = q if _w().dungeon.walkable(q) else p.position
			e.reset_physics_interpolation()
			e.visible = true
			zone("circle", p.position, {"r": 85.0, "delay": 0.45, "dmg": e.dmg * 1.4, "col": Color(1, 0.29, 0.23)})
			FX.burst(_w().fx_layer, e.position, Color(0.54, 0.5, 0.44), 20, 160)
		return true
	if busy > 0:
		busy -= dt
		e.velocity = Vector2.ZERO
		e.sprite.moving = false
		e.face = _aim_a if _aim_t > 0 else _ang(p)
		e.sprite.face = e.face
		return true
	return false


func _patterns(p: Node2D, sp: float, enr: bool, half: bool) -> void:
	var free := busy <= 0 and dash_t <= 0 and whirl <= 0 and hid <= 0
	match e.key:
		"grak":   # 실케라의 맏딸 세리카: 경고 띠 뒤 돌진 · 깡충거미 부르기
			if t.a <= 0 and free:
				t.a = 7.0 * sp
				_dash_line(p, 440.0, 0.9, 1.6, 1.25, "#ff4a3a")
			if half:
				spawn("gwar", 2, 60)
				e.sprite.pose("raise", 1.2)
				_log("세리카: \"동생들아, 나와라!\"", "#ff9aa0")
		"silk":   # 거미 여왕: 독 웅덩이 · 거미줄 탄(둔화) · 새끼 거미
			if t.a <= 0:
				t.a = 6.0 * sp
				e.sprite.pose("cast", 0.8)
				var q := p.position
				for j in 3 + (2 if enr else 0):
					zone("circle", around(q, j, 60, 150), {"r": 85.0, "delay": 1.0, "dmg": e.dmg * 0.7, "dur": 3.0, "tick": 0.5, "tick_mul": 0.18, "col": Color.html("#8fe34a")})
			if t.b <= 0:
				t.b = 5.0 * sp
				e.sprite.pose("cast", 0.6)
				var a := _ang(p)
				for j in range(-2, 3):
					shoot(a + j * 0.22, 340, e.dmg * 0.55, 9, "#e6e0ff", 2.4, true)
			if t.c <= 0:
				t.c = 14.0 * sp
				spawn("cspider", 4, 70)
				e.sprite.pose("raise", 1.2)
				_log("실케라가 새끼 거미를 불러냅니다!", "#d79bff")
		"belmor":   # 타락한 기사단장: 칼날 폭풍 (돌면서 쫓아와요)
			if t.a <= 0 and free:
				t.a = 9.0 * sp
				whirl = 2.6
				Sfx.play("boss_belmor_warn", e.position)   # 바닥 예고가 없는 기술이라 따로
				_wt = 0.0
				_log("벨모어가 칼날 폭풍을 일으킵니다!", "#ffb38a")
			if half:
				spawn("skel", 3, 80)
		"vold":   # 망자의 왕: 세 겹 충격파 · 투석기 돌
			if t.a <= 0 and free:
				t.a = 8.5 * sp
				busy = 2.4
				e.sprite.pose("raise", 0.9, "slam", 1.4)
				_rings([[0.0, 160.0, 0.9, 1.3], [160.0, 310.0, 1.5, 1.1], [310.0, 460.0, 2.1, 0.9]], "#8fc4ff")
			if t.b <= 0:
				t.b = 6.0 * sp
				_blasts(p, 3, 100, 1.1, 0.0, 0.9, "#c9a27a", 180)
				if busy <= 0:
					e.sprite.pose("raise", 0.8)
			if half:
				spawn("dknight", 3, 120)
				if busy <= 0:
					e.sprite.pose("kneel", 1.3)   # 검을 땅에 꽂고 기사들을 불러요
				_log("볼드런: \"기사들이여, 일어나라!\"", "#9fd0ff")
		"ignar":   # 화염 군주: 세 겹 화염 · 운석
			if t.a <= 0 and free:
				t.a = 7.0 * sp
				busy = 1.9
				_rings([[0.0, 140.0, 0.8, 1.2], [140.0, 280.0, 1.25, 1.0], [280.0, 420.0, 1.7, 0.85]], "#ff5a2a")
				_log("이그나르가 화염을 끌어모읍니다!", "#ffb38a")
			if t.b <= 0:
				t.b = 5.0 * sp
				_blasts(p, 4, 90, 1.0, 0.0, 0.8, "#ff6b3a", 170)
			if half:
				spawn("imp", 4, 90)
				_log("이그나르: \"불꽃의 자식들아, 깨어나라!\"", "#ffb38a")
		"kasim":   # 모래칼날: 연막 뒤 기습 · 칼날 부채
			if t.a <= 0 and free:
				t.a = 8.0 * sp
				hid = 1.1
				Sfx.play("boss_kasim_warn", e.position)
				busy = 1.4
				e.visible = false
				FX.burst(_w().fx_layer, e.position, Color(0.54, 0.5, 0.44), 30, 200)
				_log("카심이 연막 속으로 사라집니다!", "#ffb38a")
			if t.b <= 0 and hid <= 0:
				t.b = 5.0 * sp
				var a := _ang(p)
				for j in range(-2, 3):
					shoot(a + j * 0.18, 520, e.dmg * 0.5, 7, "#e6e0d0", 1.4)
			if half:
				spawn("bandit", 2, 80)
				_log("카심: \"애들아, 일할 시간이다!\"", "#ffb38a")
		"nefer":   # 황혼왕: 태양 광선 · 모래 탄(둔화) · 미라 · 모래폭풍
			if t.a <= 0 and free:
				t.a = 7.0 * sp
				busy = 1.3
				var a0 := _ang(p)
				var n := 5 if enr else 3
				for j in n:
					zone("line", e.position, {"a": a0 + (j - (n - 1) / 2.0) * 0.42, "len": 640.0, "w": 46.0, "delay": 1.1, "dmg": e.dmg * 1.2, "col": Color.html("#ffd86b"),
						"on_fire": func(_z): _w().shake(4.0)})
				aim(a0, 1.4)
				_log("네페르칸이 태양의 힘을 모읍니다!", "#ffd86b")
			if t.b <= 0:
				t.b = 5.0 * sp
				var a := _ang(p)
				for j in range(-1, 2):
					shoot(a + j * 0.3, 300, e.dmg * 0.5, 10, "#e8dcb8", 2.6, true)
			if t.c <= 0:
				t.c = 15.0 * sp
				spawn("mummy", 2 + (1 if enr else 0), 130)
				_log("네페르칸: \"일어나라, 나의 신하들이여.\"", "#ffb38a")
			if half:
				storm = true
				_log("황혼의 모래폭풍이 왕릉을 뒤덮습니다! 표시된 띠를 피하세요", "#ffcf6a")
		"mortax":   # 심연의 화룡: 화염 숨결(부채꼴) · 발구르기 · 운석 · 용암
			if t.a <= 0 and free:
				t.a = 6.5 * sp
				busy = 1.5
				zone("cone", e.position, {"a": _ang(p), "len": 540.0, "h": 0.48, "delay": 1.0, "dmg": e.dmg * 1.5, "col": Color.html("#ff4a2a"),
					"on_fire": func(_z): _w().shake(8.0)})
				_log("모르탁스가 숨을 들이쉽니다!", "#ff8a7a")
			if t.b <= 0 and free and e.position.distance_to(p.position) < 240:
				t.b = 5.0 * sp
				busy = 0.9
				zone("circle", e.position, {"r": 190.0, "delay": 0.7, "dmg": e.dmg * 1.1, "col": Color.html("#c9a27a"),
					"on_fire": func(z): FX.ring(_w().fx_layer, z.position, 190, Color.html("#e0c0a0"), 0.4)})
			if t.c <= 0:
				t.c = 11.0 * sp
				_blasts(p, 6, 100, 1.2, 0.12, 0.8, "#ff6b3a", 260)
			if half:
				for j in 4:
					zone("circle", around(home, 1, 120, 420), {"r": 110.0, "delay": 1.5, "dmg": e.dmg * 0.4, "dur": 40.0, "tick": 0.5, "tick_mul": 0.12, "col": Color.html("#ff5a2a")})
				spawn("hound", 3, 120)
				_log("모르탁스: \"첨탑이 불타오른다!\" — 용암이 솟구칩니다", "#ff8a7a")
		"harald":   # 서리 사냥꾼: 얼음 파편 · 얼음 덫(기절) · 돌진
			if t.a <= 0.35 and t.a > 0.0 and free and e.sprite.pose_i() == 0:   # 던지기 직전부터 창을 치켜들어요
				e.sprite.pose("throw", 0.45)
			if t.a <= 0 and free:
				t.a = 5.0 * sp
				var a := _ang(p)
				var n := 7 if enr else 5
				for j in n:
					shoot(a + (j - (n - 1) / 2.0) * 0.16, 620, e.dmg * 0.6, 7, "#e0f2ff", 1.4)
			if t.b <= 0:
				t.b = 9.0 * sp
				if busy <= 0:
					e.sprite.pose("trap", 1.0)
				var q := p.position
				for j in 3:
					zone("circle", around(q, j, 80, 170), {"r": 70.0, "delay": 1.4, "dmg": e.dmg * 0.5, "stun_t": 1.0, "col": Color.html("#9fe6ff")})
				_log("하랄드가 얼음 덫을 던집니다!", "#9fe6ff")
			if t.c <= 0 and free:
				t.c = 8.0 * sp
				_dash_line(p, 460.0, 0.7, 1.3, 1.1, "#9fe6ff")
			if half:
				spawn("fwolf", 4, 100)
				if busy <= 0:
					e.sprite.pose("throw", 1.0)
				_log("하랄드: \"사냥개들아, 물어뜯어라!\"", "#9fe6ff")
		"elq":   # 빙결의 정령: 세 겹 냉기 폭풍 · 얼음 가시 · 얼음 감옥
			if t.a <= 0 and free:
				t.a = 8.5 * sp
				busy = 2.0
				_rings([[0.0, 150.0, 0.9, 1.2], [150.0, 300.0, 1.4, 1.0], [300.0, 450.0, 1.9, 0.85]], "#7fdcff")
				_log("엘퀴네스가 냉기 폭풍을 일으킵니다!", "#9fe6ff")
			if t.b <= 0:
				t.b = 6.0 * sp
				_blasts(p, 6, 80, 1.1, 0.08, 0.8, "#bfe8ff", 200)
			if not t.has("c0"):
				t["c0"] = true
				t.c = 10.0
			if t.c <= 0 and (jail == null or not is_instance_valid(jail) or jail.dead):
				t.c = 16.0 * sp
				_jail(p)
			if half:
				e.atk_spd *= 1.4
				e.spd *= 1.2
				spawn("wraith", 2, 120)
				_w().shake(10.0)
				FX.ring(_w().fx_layer, e.position, 500, Color.html("#bfe8ff"), 0.6)
				_w().hearths_out()
				_log("엘퀴네스: \"인간은… 언제나 배신한다! 모두 얼어붙어라!\" — 모닥불이 모두 꺼졌습니다", "#9fe6ff")


## 경고 띠를 깔고, 터지는 순간 그 방향으로 돌진
func _dash_line(p: Node2D, ln: float, dl: float, dm: float, bz: float, c: String) -> void:
	var a := _ang(p)
	busy = bz
	e.sprite.pose("crouch", dl)
	var go := func(_z):
		dash_t = 0.32
		dash_a = a
	zone("line", e.position, {"a": a, "len": ln, "w": 80.0, "delay": dl, "dmg": e.dmg * dm, "col": Color.html(c), "on_fire": go})


## 얼음 감옥: 플레이어를 가둬요. 4초 안에 부수지 못하면 큰 피해 (최대 공격력 ×2.5)
func _jail(p: Node2D) -> void:
	if not (p is Player or p is Ghost):
		return
	var j: Enemy = _w().spawn_enemy("iprison", p.position)
	if j == null:
		return
	if not Net.online:   # 혼자일 때는 감옥이 약해요 (웹판 40%)
		j.mhp = round(j.mhp * 0.4)
		j.hp = j.mhp
	j.jail_who = p
	j.jail_t = 4.0
	j.jail_d = e.dmg
	j.jail_src = e
	jail = j
	_log("얼음 감옥에 갇혔습니다! 공격해서 부수세요 (용병이 돕습니다)", "#9fe6ff")


## 황혼의 모래폭풍: 4.5초마다 보스 방을 가로지르는 띠 (밟으면 피해 + 둔화)
func _storm_tick(dt: float) -> void:
	_storm_t -= dt
	if _storm_t > 0:
		return
	_storm_t = 4.5
	var horiz := randf() < 0.5
	var c := home + (Vector2(0, randf_range(-300, 300)) if horiz else Vector2(randf_range(-300, 300), 0))
	var d := Vector2.RIGHT if horiz else Vector2.DOWN
	zone("line", c - d * 700.0, {"a": d.angle(), "len": 1400.0, "w": 200.0, "delay": 1.6, "dmg": e.dmg * 0.24, "dur": 3.0, "tick": 0.5, "tick_mul": 0.5, "slow": true, "col": Color.html("#d8b070")})
