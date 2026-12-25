class_name BossEvo
extends RefCounted
## 진화 보스 (웹판 EVO · evoAI · drawEvo). 에피소드 3·5 의 보스가 진화해요.
## 보스마다 진화 기술(d) 하나가 더 생기고, 체력 50% 에서 한 번 '각성'해요.
## 강화 단계 lv: 1 = 에피소드 3 · 2 = 에피소드 5 · 3 = 에피소드 5 어려움 (기술 간격이 더 짧고, 체력 20% 에서 한 번 더 각성)
## BossAI 가 만들고, 매 프레임 tick 을 불러요.

const CDM := [1.0, 1.0, 0.85, 0.7]      # 진화 기술 간격 배율 [lv]
const SPM := [1.0, 0.8, 0.75, 0.7]      # 원래 기술 간격 배율 [lv] (웹판: 진화 ×0.8)
const ENR := [0.3, 0.3, 0.35, 0.4]      # 격노(기술 간격 ×0.65) 시작 체력 [lv]

var b: BossAI
var e: Enemy
var lv := 1
var v: Dictionary = {}                  # evo.json 한 줄 {n, c, l}
var col := Color.WHITE
var td := 5.0                           # 진화 기술 남은 시간
var awk := false                        # 각성했는지 (체력 50%)
var awk2 := false                       # 두 번째 각성 (lv 3, 체력 20%)
var _q: Array = []                      # 미뤄 둔 일 [남은 시간, Callable]
var _said := false
var _fx: Node2D = null                  # 바닥 그림 (방패 고리·태양 원반·석관·표식)
var _aura: Node2D = null                # 보스 발밑 진화 오라

# 보스별 상태
var was_whirl := false                  # 벨모어
var oath: Array = []                    # 벨모어: 맹세한 기사
var fort := 0.0                         # 볼드런: 대검을 꽂고 버티기
var _fr := 0.0
var core_t := 0.0                       # 이그나르: 불꽃 핵 폭발까지
var cores: Array = []
var _core_s := 0
var fly := 0.0                          # 모르탁스: 하늘에 떠 있는 시간 (맞지 않아요)
var vl := 0.0                           # 카심: 다음 모래 장막까지
var disc := 0.0                         # 네페르칸: 태양 원반
var disc_a := 0.0
var _disc_hit := {}
var ecl := 0.0                          # 네페르칸: 다음 일식까지
var sarc: Array = []                    # 석관 자리 [{p, r}]
var ecl_on := 0.0
var spd0 := -1.0                        # 하랄드
var alpha: Enemy = null
var marks: Array = []                   # 하랄드: 사냥꾼의 표식 [{who, t}]
var clones: Array = []                  # 엘퀴네스: 빙결 분신
var _cl_t := 0.0
var _imm_t := 0.0
var ember: Dictionary = {}              # 엘퀴네스: 마지막 불씨


static func level() -> int:
	if Game.ep == 4:
		return 3 if Game.diff >= 2 else 2
	return 1 if Game.ep == 2 else 0


static func make(bai: BossAI) -> BossEvo:
	var lvl := level()
	if lvl == 0 or not DB.evo.has(bai.e.key):
		return null
	var x := BossEvo.new()
	x.b = bai
	x.e = bai.e
	x.lv = lvl
	x.v = DB.evo[bai.e.key]
	x.col = Color.html(str(x.v.get("c", "#ffffff")))
	x.td = randf_range(4.0, 6.0)
	x.e.display_name = str(x.v.get("n", x.e.display_name))
	x.e.radius *= 1.15
	x.e.sprite.scale *= 1.15
	x._aura = Node2D.new()
	x._aura.z_index = -1
	x._aura.draw.connect(x._draw_aura)
	x.e.add_child(x._aura)
	x._fx = Node2D.new()
	x._fx.draw.connect(x._draw_fx)
	bai._w().fx_layer.add_child(x._fx)
	return x


func w() -> Node:
	return b._w()


func after(s: float, f: Callable) -> void:
	_q.append([s, f])


func _gone() -> bool:
	return not is_instance_valid(e) or e.dead


## 원래 기술 간격 배율 / 격노 문턱
func spm() -> float:
	return SPM[lv]


func enr_at() -> float:
	return ENR[lv]


## 받는 피해 조정 (Enemy.take_hit 앞에서): 하늘에 떠 있음·분신이 살아 있음 = 0, 맹세한 기사가 살아 있음 = ×0.6
func guard(raw: float) -> float:
	if fly > 0:
		return 0.0
	if _clones_alive():
		if _imm_t <= 0:
			_imm_t = 0.6
			FX.text_at(w().fx_layer, e.position + Vector2(0, -e.sprite.top() - 10), "면역 — 분신을 먼저!", Color(0.75, 0.91, 1), 14)
		return 0.0
	if _oath_on():
		return raw * 0.6
	return raw


func untargetable() -> bool:
	return fly > 0


func _oath_on() -> bool:
	return oath.any(func(o): return is_instance_valid(o) and not o.dead)


func _clones_alive() -> bool:
	return clones.any(func(o): return is_instance_valid(o) and not o.dead)


func _foes() -> Array:
	return e._foes().filter(func(o): return is_instance_valid(o) and not o.dead)


func _spawn(k: String, at: Vector2) -> Enemy:
	var q := at if w().dungeon.walkable(at) else e.position
	var m: Enemy = w().spawn_enemy(k, q)
	if m:
		m.aggro = true
		m.xp = 0.0
		m.gold = 0.0
	return m


## 대상 쪽으로 걸어가는 장판 줄 (벨모어 망령 분신·이그나르 화염 회오리)
func _walker(from: Vector2, p: Node2D, n: int, gap: float, step: float, r: float, dl: float, dm: float, c: String) -> void:
	var g := [from]
	for i in n:
		after(i * gap, func():
			if _gone():
				return
			var to: Vector2 = p.position if is_instance_valid(p) else g[0]
			var cur: Vector2 = g[0]
			var nx := cur + (to - cur).limit_length(step)
			if w().dungeon.walkable(nx):
				g[0] = nx
			b.zone("circle", g[0], {"r": r, "delay": dl, "dmg": e.dmg * dm, "col": Color.html(c),
				"on_fire": func(z): FX.burst(w().fx_layer, z.position, Color.html(c).lightened(0.3), 10, 160)}))


# ------------------------------------------------------------------ 한 프레임
## true 면 이번 프레임 움직임을 맡았어요 (엘퀴네스가 불씨를 끄러 걸어갈 때)
func tick(dt: float, p: Node2D, sp: float) -> bool:
	if not _said:
		_said = true
		w().log_msg(str(v.get("l", "")), col)
		FX.text_at(w().fx_layer, e.position + Vector2(0, -e.sprite.top() - 24), "진화 · " + e.display_name, col, 18)
	var i := _q.size() - 1
	while i >= 0:   # 미뤄 둔 일
		_q[i][0] -= dt
		if _q[i][0] <= 0:
			var f: Callable = _q[i][1]
			_q.remove_at(i)
			f.call()
		i -= 1
	_imm_t -= dt
	td -= dt
	var cd: float = CDM[lv] * sp
	var now_awk := false
	if not awk and e.hp < e.mhp * 0.5:
		awk = true
		now_awk = true
	if lv >= 3 and awk and not awk2 and e.hp < e.mhp * 0.2:   # 에피소드 5 어려움: 체력 20% 에서 한 번 더 각성
		awk2 = true
		now_awk = true
		w().log_msg("%s이(가) 다시 각성합니다!" % e.display_name, col)
		w().shake(10.0)
	var free := b.busy <= 0 and b.dash_t <= 0 and b.whirl <= 0 and b.hid <= 0
	var moved := false
	match e.key:
		"grak": _grak(p, cd, free, now_awk)
		"silk": _silk(p, cd, now_awk)
		"belmor": _belmor(p, now_awk)
		"vold": _vold(p, dt, cd, now_awk)
		"ignar": _ignar(p, dt, cd, now_awk)
		"mortax": _mortax(p, dt, cd, now_awk)
		"kasim": _kasim(dt, now_awk)
		"nefer": _nefer(p, dt, cd, now_awk)
		"harald": _harald(p, dt, cd, now_awk)
		"elq": moved = _elq(dt, cd, now_awk)
	_aura.queue_redraw()
	_fx.queue_redraw()
	return moved


## 보스가 쓰러지면 남은 그림을 치워요
func cleanup() -> void:
	_q.clear()
	if is_instance_valid(_fx):
		_fx.queue_free()
	for o in oath + clones + cores:
		if is_instance_valid(o) and not o.dead and o.key in ["elqc", "fcrys"]:
			o._die(e)
	if not ember.is_empty():   # 절대영도가 끝나요: 잠긴 모닥불을 풀어요
		for h in w().hearths:
			h.erase("lock")


# ------------------------------------------------------------------ 보스별 진화 기술
func _grak(p: Node2D, cd: float, free: bool, now_awk: bool) -> void:
	if td <= 0 and free:   # 피의 연속 돌진 3번
		td = 11.0 * cd
		b.busy = 3.0
		for i in 3:
			after(i * 0.95, func():
				if _gone() or e.stun > 0:
					return
				var a := b._ang(p)
				e.sprite.pose("crouch", 0.55)
				b.zone("line", e.position, {"a": a, "len": 440.0, "w": 80.0, "delay": 0.55, "dmg": e.dmg * 1.3, "col": Color.html("#ff2a2a"),
					"on_fire": func(_z):
						b.dash_t = 0.3
						b.dash_a = a}))
		w().log_msg("핏빛 사냥꾼 세리카가 연속 돌진을 준비합니다!", Color.html("#ff8a7a"))
	if now_awk:
		for j in 4:
			_spawn("gwar", e.position + Vector2(randf_range(-80, 80), randf_range(-80, 80)))
		e.sprite.pose("raise", 1.4)
		e.atk_spd *= 1.3
		for o in w().enemies():
			if not o.dead and o != e and o.position.distance_to(e.position) < 600:
				o.atk_spd *= 1.3
		FX.ring(w().fx_layer, e.position, 260, col, 0.5)
		w().shake(8.0)
		w().log_msg("세리카: \"어머니를 위해!\" — 부하들의 공격 속도가 오릅니다", Color.html("#ff8a7a"))


func _silk(p: Node2D, cd: float, now_awk: bool) -> void:
	if td <= 0:   # 거미줄 감옥: 원 안에 있으면 1.5초 속박
		td = 12.0 * cd
		e.sprite.pose("raise", 1.6)
		var c := p.position
		b.zone("circle", c, {"r": 150.0, "delay": 2.0, "dmg": e.dmg * 0.3, "stun_t": 1.5, "col": Color.html("#e6e0ff"),
			"on_fire": func(_z): FX.ring(w().fx_layer, c, 150, Color.html("#f0eaff"), 0.4)})
		w().log_msg("실케라가 거미줄 감옥을 짭니다 — 원 밖으로 빠져나가세요!", Color.html("#d79bff"))
	if now_awk:   # 거미 알 4개: 8초 안에 깨지 않으면 부화
		for j in 4:
			var a := j * PI / 2.0 + randf_range(-0.4, 0.4)
			_spawn("segg", e.position + Vector2.from_angle(a) * 300.0)
		e.sprite.pose("raise", 1.6)
		w().log_msg("실케라가 알을 낳았습니다! 8초 안에 깨지 않으면 부화합니다", Color.html("#d79bff"))


func _belmor(p: Node2D, now_awk: bool) -> void:
	if b.whirl > 0:
		was_whirl = true
	elif was_whirl:   # 칼날 폭풍이 끝나면 망령 분신 둘이 따라 해요
		was_whirl = false
		for c in 2:
			_walker(e.position + Vector2(randf_range(-120, 120), randf_range(-120, 120)), p, 6, 0.5, 80.0, 105.0, 0.35, 0.3, "#8fd8ff")
		w().log_msg("벨모어의 망령 분신이 칼날 폭풍을 따라 합니다!", Color.html("#8fd8ff"))
	if now_awk:
		for j in 2:
			var o := _spawn("dknight", e.position + Vector2(randf_range(-140, 140), randf_range(-140, 140)))
			if o:
				o.display_name = "맹세한 " + o.display_name
				oath.append(o)
		w().log_msg("벨모어: \"맹세한 기사들이여!\" — 기사가 살아 있는 동안 벨모어가 받는 피해 -40%", Color.html("#8fd8ff"))


func _vold(p: Node2D, dt: float, cd: float, now_awk: bool) -> void:
	if td <= 0 and b.busy <= 0 and fort <= 0:   # 대검 내려치기: 긴 띠 + 3초 둔화 자국
		td = 9.0 * cd
		b.busy = 1.2
		e.sprite.pose("raise", 0.9, "slam", 0.45)
		var a := b._ang(p)
		b.zone("line", e.position, {"a": a, "len": 520.0, "w": 90.0, "delay": 0.9, "dmg": e.dmg * 1.4, "col": Color.html("#9fd0ff"),
			"on_fire": func(z):
				w().shake(7.0)
				for q in 12:
					FX.burst(w().fx_layer, z.position + Vector2.from_angle(a) * q * 43.0, Color.html("#a08a70"), 3, 120)
				b.zone("line", z.position, {"a": a, "len": 520.0, "w": 90.0, "delay": 0.02, "dur": 3.0, "tick": 0.5, "tick_mul": 0.06, "slow": true, "col": Color.html("#8a7a6a")})})
		w().log_msg("볼드런이 대검을 치켜듭니다!", Color.html("#9fd0ff"))
	if now_awk:
		fort = 6.0
		b.busy = 6.0
		e.sprite.pose_end()   # 대검을 바닥에 꽂고 선 그림 = 서 있기
		_fr = 0.0
		w().log_msg("볼드런이 대검을 꽂고 버팁니다! 투석이 쏟아집니다", Color.html("#9fd0ff"))
	if fort > 0:
		fort -= dt
		_fr -= dt
		if _fr <= 0:
			_fr = 1.0
			var q := p.position
			for j in 6:
				var at := q if j == 0 else q + Vector2.from_angle(randf() * TAU) * randf_range(80, 220)
				b.zone("circle", at, {"r": 100.0, "delay": 1.1, "dmg": e.dmg * 0.9, "col": Color.html("#c9a27a"),
					"on_fire": func(z): FX.burst(w().fx_layer, z.position, Color.html("#a08a70"), 16, 200)})
		if fort <= 0:
			fort = 0.0
			b.busy = 0.0
			b.t.a = 0.0


func _ignar(p: Node2D, dt: float, cd: float, now_awk: bool) -> void:
	if td <= 0:   # 화염 회오리 둘이 쫓아와요
		td = 13.0 * cd
		for c in 2:
			var a0 := b._ang(p) + (1.2 if c == 1 else -1.2)
			_walker(e.position + Vector2.from_angle(a0) * 120.0, p, 12, 0.5, 75.0, 70.0, 0.3, 0.35, "#ff6a1a")
		w().log_msg("이그나르가 화염 회오리를 일으킵니다!", Color.html("#ffb38a"))
	if now_awk:   # 불꽃 핵 3개: 10초 안에 모두 부숴야 해요
		core_t = 10.0
		_core_s = 11
		cores = []
		for j in 3:
			var a := j * TAU / 3.0 + randf_range(-0.3, 0.3)
			var o := _spawn("fcrys", e.position + Vector2.from_angle(a) * 380.0)
			if o:
				cores.append(o)
		w().log_msg("불꽃 핵이 생겨났습니다! 10초 안에 모두 파괴하세요!", Color.html("#ff6a1a"))
	if core_t > 0:
		core_t -= dt
		var left := cores.filter(func(o): return is_instance_valid(o) and not o.dead)
		if left.is_empty():
			core_t = 0.0
			w().log_msg("불꽃 핵을 모두 파괴했습니다!", Color.html("#ffd27a"))
		elif ceili(core_t) != _core_s and core_t > 0:
			_core_s = ceili(core_t)
			FX.text_at(w().fx_layer, e.position + Vector2(0, -e.sprite.top() - 40), "폭발까지 %d초" % _core_s, Color.html("#ff6a1a"), 20)
		elif core_t <= 0:
			b.zone("circle", e.position, {"r": 2400.0, "delay": 0.8, "dmg": e.dmg * 3.0, "col": Color.html("#ff3a1a"),
				"on_fire": func(_z):
					w().shake(16.0)
					FX.ring(w().fx_layer, e.position, 900, Color.html("#ffb36b"), 0.6)
					for o in left:
						if is_instance_valid(o) and not o.dead:
							o._die(e)})
			w().log_msg("불꽃 핵이 폭발합니다!", Color.html("#ff6a1a"))


func _mortax(p: Node2D, dt: float, cd: float, now_awk: bool) -> void:
	if fly > 0:
		fly -= dt
		e.sprite.modulate.a = 0.25
		if fly <= 0:
			fly = 0.0
			e.sprite.modulate.a = 1.0
	if td <= 0 and b.busy <= 0 and fly <= 0:   # 몸을 돌리며 화염 7갈래
		td = 14.0 * cd
		b.busy = 2.6
		var a0 := b._ang(p)
		var dir := 1.0 if randf() < 0.5 else -1.0
		for i in 7:
			var a := a0 + dir * (-PI / 2.0 + i * PI / 6.0)
			after(i * 0.25, func():
				if _gone() or e.stun > 0:
					return
				b.zone("cone", e.position, {"a": a, "aim": false, "len": 560.0, "h": 0.32, "delay": 0.6, "dmg": e.dmg * 0.9, "col": Color.html("#ff4a2a")}))
			after(maxf(0.0, i * 0.25 + 0.38), func():   # 불길이 터질 때 그쪽을 보고 있게
				if not _gone() and e.stun <= 0:
					b.aim(a, 0.32))
		w().log_msg("모르탁스가 몸을 돌리며 불길을 뿜습니다 — 등 뒤로 피하세요!", Color.html("#ff8a7a"))
	if now_awk:   # 하늘로 날아올라 운석 12개 → 내려찍기
		fly = 3.6
		b.busy = 3.4
		for j in 12:
			after(j * 0.2, func():
				if _gone() or not is_instance_valid(p):
					return
				var at := b.around(p.position, 1, 0.0, 220.0)
				b.zone("circle", at, {"r": 95.0, "delay": 1.0, "dmg": e.dmg * 0.8, "col": Color.html("#ff6b3a"),
					"on_fire": func(z): FX.burst(w().fx_layer, z.position, Color.html("#ff8a3a"), 16, 220)}))
		after(2.2, func():
			if _gone() or not is_instance_valid(p):
				return
			var l := p.position
			b.zone("circle", l, {"r": 220.0, "delay": 0.9, "dmg": e.dmg * 1.5, "col": Color.html("#ff2a1a"),
				"on_fire": func(_z):
					if _gone():
						return
					if w().dungeon.walkable(l) and b._in_home(l):
						e.position = l
						e.reset_physics_interpolation()
					fly = 0.0
					e.sprite.modulate.a = 1.0
					w().shake(12.0)
					FX.ring(w().fx_layer, l, 220, Color.html("#ffb36b"), 0.5)
					FX.burst(w().fx_layer, l, Color.html("#ff8a3a"), 40, 300)}))
		w().log_msg("모르탁스가 하늘로 날아오릅니다!", Color.html("#ff8a7a"))


func _kasim(dt: float, now_awk: bool) -> void:
	if now_awk:
		vl = 0.01
	if vl > 0:
		vl -= dt
		if vl <= 0:   # 모래 장막 12초 (30초마다): 내 주변 말고는 어두워져요
			vl = 30.0
			w().veil_t = 12.0
			w().log_msg("모래 장막이 드리웁니다! 카심이 모습을 감춥니다", Color.html("#9a8aff"))


func _nefer(p: Node2D, dt: float, cd: float, now_awk: bool) -> void:
	if td <= 0 and disc <= 0:   # 태양 원반 2개가 7초 동안 돌아요
		td = 13.0 * cd
		disc = 7.0
		disc_a = randf() * TAU
		w().log_msg("네페르칸 주위로 태양 원반이 돕니다!", Color.html("#ffd86b"))
	if disc > 0:
		disc -= dt
		disc_a += dt * 2.2
		for j in 2:
			var dp := e.position + Vector2.from_angle(disc_a + j * PI) * 190.0
			for o in _foes():
				var r: float = float(o.get("radius")) if o.get("radius") != null else 16.0
				if o.position.distance_to(dp) < 38.0 + r and w().time >= float(_disc_hit.get(o.get_instance_id(), 0.0)):
					_disc_hit[o.get_instance_id()] = w().time + 0.5
					Player.pat_hit = true
					o.take_hit(e.dmg * 0.5, true, e)
					Player.pat_hit = false
	if now_awk:
		ecl = 0.01
	if ecl > 0:
		ecl -= dt
		if ecl <= 0:
			ecl = 30.0
			_eclipse()
	if ecl_on > 0:
		ecl_on -= dt


## 일식: 4초 뒤 석관 뒤에 숨지 않은 사람에게 큰 피해
func _eclipse() -> void:
	if sarc.is_empty():
		var a0 := randf() * TAU
		for j in 3:
			var a := a0 + j * TAU / 3.0
			var q := e.position + Vector2.from_angle(a) * 270.0
			if not w().dungeon.walkable(q):
				q = b.around(e.position, 1, 150.0, 300.0)
			sarc.append({"p": q, "r": 38.0})
	ecl_on = 4.0
	w().ecl_t = 4.0
	w().log_msg("일식! 하늘이 어두워집니다 — 석관 뒤에 숨으세요!", Color.html("#ffe27a"))
	after(4.0, func():
		if _gone():
			return
		w().flash_t = 0.6
		w().shake(14.0)
		FX.ring(w().fx_layer, e.position, 700, Color.html("#fff2b0"), 0.6)
		for o in _foes():
			if not _sarc_block(o.position):
				Player.pat_hit = true
				o.take_hit(e.dmg * 3.5, true, e)
				Player.pat_hit = false)


func _sarc_block(o: Vector2) -> bool:
	for s in sarc:
		var vv := o - e.position
		var l2 := maxf(1.0, vv.length_squared())
		var k: float = (s.p - e.position).dot(vv) / l2
		if k <= 0.0 or k >= 1.0:
			continue
		if (e.position + vv * k).distance_to(s.p) < s.r:
			return true
	return false


func _harald(p: Node2D, dt: float, cd: float, now_awk: bool) -> void:
	if spd0 < 0:
		spd0 = e.spd
	e.spd = spd0 * (1.3 if is_instance_valid(alpha) and not alpha.dead else 1.0)
	if td <= 0:   # 사냥꾼의 표식: 2.4초 따라다니다가 얼음 창 5개
		td = 10.0 * cd
		marks.append({"who": p, "t": 2.4})
		if b.busy <= 0:
			e.sprite.pose("throw", 0.8)
		FX.text_at(w().fx_layer, p.position + Vector2(0, -60), "사냥꾼의 표식", Color.html("#ff8a7a"), 15)
		after(2.4, func():
			if _gone() or e.stun > 0 or not is_instance_valid(p):
				return
			var x := p.position
			for j in 5:
				var at := x if j == 0 else x + Vector2.from_angle(j * 1.257) * 55.0
				b.zone("circle", at, {"r": 60.0, "delay": 0.6 + j * 0.06, "dmg": e.dmg * 0.55, "col": Color.html("#cfe8ff"),
					"on_fire": func(z): FX.burst(w().fx_layer, z.position, Color.html("#e0f6ff"), 10, 160)}))
		w().log_msg("하랄드가 사냥감에게 표식을 새깁니다!", Color.html("#ff8a7a"))
	for m in marks:
		m.t -= dt
	marks = marks.filter(func(m): return m.t > 0 and is_instance_valid(m.who))
	if now_awk:   # 늑대왕: 살아 있는 동안 하랄드가 빨라져요
		var c := _spawn("fwolf", e.position + Vector2(randf_range(-80, 80), randf_range(-80, 80)))
		if c:
			c.make_elite(2)
			c.display_name = "늑대왕 " + c.display_name
			c.mhp = round(c.mhp * 2.0)
			c.hp = c.mhp
			c.sprite.scale *= 1.3
			alpha = c
		e.sprite.pose("throw", 1.4)
		w().log_msg("하랄드: \"늑대왕이여, 깨어나라!\" — 늑대왕이 살아 있는 동안 하랄드가 빨라집니다", Color.html("#ff8a7a"))


func _elq(dt: float, cd: float, now_awk: bool) -> bool:
	if td <= 0 and not _clones_alive():   # 빙결 분신 2개: 다 깰 때까지 엘퀴네스는 피해를 받지 않아요
		td = 26.0 * cd
		clones = []
		for j in 2:
			var a := randf() * TAU
			var c := _spawn("elqc", e.position + Vector2.from_angle(a) * 260.0)
			if c:
				c.mhp = round(e.mhp * 0.05)
				c.hp = c.mhp
				clones.append(c)
		_cl_t = 3.0
		w().log_msg("빙결 분신이 나타났습니다! 분신을 먼저 깨야 엘퀴네스에게 피해가 들어갑니다", Color.html("#9fe6ff"))
	if _clones_alive():   # 분신: 6초마다 두 겹 얼음 고리
		_cl_t -= dt
		if _cl_t <= 0:
			_cl_t = 6.0
			for c in clones:
				if is_instance_valid(c) and not c.dead:
					var x: Vector2 = c.position
					b.zone("circle", x, {"r": 140.0, "delay": 0.9, "dmg": e.dmg * 0.8, "col": Color.html("#7fdcff"),
						"on_fire": func(_z): FX.ring(w().fx_layer, x, 140, Color.html("#e0f6ff"), 0.35)})
					b.zone("ring", x, {"r0": 140.0, "r": 280.0, "delay": 1.4, "dmg": e.dmg * 0.7, "col": Color.html("#7fdcff"),
						"on_fire": func(_z): FX.ring(w().fx_layer, x, 280, Color.html("#e0f6ff"), 0.35)})
	if now_awk and ember.is_empty():   # 절대영도: 모든 모닥불이 꺼지고 잠겨요. 가운데 마지막 불씨만 피울 수 있어요
		for h in w().hearths:
			h.used = false
			h["lock"] = true
		var br: Dictionary = w().field.br if w().field else {}
		var at: Vector2 = w().dungeon.fpos(Vector2(br.cx, br.cy)) if not br.is_empty() else e.position
		ember = {"kind": "hearth", "pos": at, "used": false, "spent": false, "t": 0.0, "boss": true, "ember": true, "label": "마지막 불씨"}
		w().interacts.append(ember)
		w().hearths.append(ember)
		w().log_msg("절대영도! 추위가 극심해집니다 — 투기장 가운데의 마지막 불씨만 피울 수 있습니다", Color.html("#9fe6ff"))
	if not ember.is_empty() and ember.used:   # 엘퀴네스가 불씨를 끄러 와요
		if e.position.distance_to(ember.pos) < 90.0:
			ember.used = false
			FX.ring(w().fx_layer, ember.pos, 120, Color.html("#bfe8ff"), 0.5)
			w().log_msg("엘퀴네스가 마지막 불씨를 꺼버렸습니다! 다시 피우세요", Color.html("#9fe6ff"))
		elif b.busy <= 0 and e.stun <= 0:
			e.velocity = (ember.pos - e.position).normalized() * e.spd * 0.55
			e.move_and_slide()
			e.sprite.moving = true
			return true
	return false


# ------------------------------------------------------------------ 그림
## 보스 발밑: 은은한 빛 + 도는 점선 고리 (진화 색). 맹세 중이면 하늘색 방패 고리, 성채면 돌 벽
func _draw_aura() -> void:
	var c := _aura
	var r := e.radius
	var tt: float = w().time
	c.draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.45))
	c.draw_circle(Vector2.ZERO, r + 46, Color(col, 0.12 + sin(tt * 3.0) * 0.05))
	var n := 14
	for i in n:
		var a0: float = tt * 0.9 + i * TAU / n
		c.draw_arc(Vector2.ZERO, r + 22, a0, a0 + TAU / n * 0.6, 6, Color(col, 0.8), 3.0)
	if _oath_on():
		c.draw_arc(Vector2.ZERO, r + 34, 0, TAU, 40, Color(0.56, 0.85, 1, 0.85), 3.0)
	c.draw_set_transform(Vector2.ZERO)
	if fort > 0:
		for i in 10:
			var a := i * 0.628
			c.draw_rect(Rect2(Vector2(cos(a) * (r + 30), sin(a) * (r + 30) * 0.5) - Vector2(9, 14), Vector2(18, 18)), Color(0.42, 0.37, 0.32))


## 바닥: 태양 원반 · 석관 · 사냥꾼의 표식 · 일식 남은 시간
func _draw_fx() -> void:
	var c := _fx
	if not is_instance_valid(e):
		return
	var tt: float = w().time
	if disc > 0:
		for j in 2:
			var dp := e.position + Vector2.from_angle(disc_a + j * PI) * 190.0 + Vector2(0, -16)
			c.draw_circle(dp, 44, Color(1, 0.85, 0.42, 0.25))
			c.draw_circle(dp, 36, Color(1, 0.85, 0.42, 0.85))
			c.draw_circle(dp, 22, Color(1, 0.96, 0.82))
			for q in 8:
				var bq := q * 0.785 + tt * 4.0
				c.draw_line(dp + Vector2.from_angle(bq) * 38, dp + Vector2.from_angle(bq) * 50, Color(1, 0.72, 0.29), 3)
	for s in sarc:
		var sp: Vector2 = s.p
		c.draw_set_transform(sp, 0, Vector2(1, 0.5))
		c.draw_circle(Vector2.ZERO, 34, Color(0, 0, 0, 0.35))
		c.draw_set_transform(Vector2.ZERO)
		c.draw_rect(Rect2(sp + Vector2(-30, -62), Vector2(60, 70)), Color(0.23, 0.18, 0.13))
		c.draw_rect(Rect2(sp + Vector2(-26, -70), Vector2(52, 70)), Color(0.54, 0.42, 0.23))
		c.draw_rect(Rect2(sp + Vector2(-26, -70), Vector2(52, 6)), Color(0.79, 0.64, 0.29))
		c.draw_rect(Rect2(sp + Vector2(-26, -6), Vector2(52, 6)), Color(0.79, 0.64, 0.29))
		c.draw_rect(Rect2(sp + Vector2(-8, -56), Vector2(16, 36)), Color(0.16, 0.35, 0.48))
		if ecl_on > 0:
			c.draw_arc(sp + Vector2(0, -30), 46, 0, TAU, 32, Color(1, 0.89, 0.48, 0.7), 2.0)
	for m in marks:
		var wp: Vector2 = m.who.position
		c.draw_set_transform(wp, 0, Vector2(1, 0.5))
		c.draw_arc(Vector2.ZERO, 100, 0, TAU, 40, Color(1, 0.35, 0.29, 0.9), 3.0)
		c.draw_arc(Vector2.ZERO, 100 * clampf(m.t / 2.4, 0.0, 1.0), 0, TAU, 40, Color(1, 0.35, 0.29, 0.5), 2.0)
		c.draw_set_transform(Vector2.ZERO)
	c.draw_set_transform(Vector2.ZERO)
