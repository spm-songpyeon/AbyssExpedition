class_name Skills
extends Node
## 영웅 스킬 80칸 + 빌드 패시브의 "스킬 쪽" 동작.
## 숫자(재사용·마나·피해 공식)는 data/builds.json, 움직임은 여기. 스킬은 id 로 찾아요.
## 설계: docs/build-design.md

var p: Player
var w: Node

var _later: Array = []          # [남은 시간, 함수]
var _el := ""                   # 원소 순환: 직전 원소
var _el2 := ""                  # 그 전 원소
var _mul := 1.0                 # 이번 시전 피해 배율 (원소 순환·신앙 등)
var _cast_hit := false          # 이번 시전이 적을 맞혔는지 (신앙)
var mines: Array = []
var mine_ch := 3
var _mine_t := 0.0
var turret: Summon = null
var pets: Array = []            # 해골 궁수
var banshee: Summon = null
var hell: Summon = null
var _scream := 10.0
var thrust_re := 0.0            # 섬광 찌르기 한 번 더 쓸 수 있는 남은 시간
var axe_boom_out := false
var _faith_ms := 0
var bone_left := 0.0            # 본 쉴드로 받은 보호막 중 남은 양


func setup(pl: Player) -> void:
	p = pl
	w = pl.world


func _physics_process(dt: float) -> void:
	if p == null or p.dead:
		return
	var i := 0
	while i < _later.size():
		_later[i][0] -= dt
		if _later[i][0] <= 0:
			var f: Callable = _later[i][1]
			_later.remove_at(i)
			if f.is_valid():
				f.call()
		else:
			i += 1
	# 지뢰 충전: 15초마다 1개 (최대 3개)
	if p.has_skill("sni_mine") or p.has_skill("mag_mine"):
		if mine_ch < 3:
			_mine_t += dt
			if _mine_t >= 15.0:
				_mine_t = 0.0
				mine_ch += 1
	if thrust_re > 0:
		thrust_re -= dt
		if thrust_re <= 0:
			p.cd[0] = p.skill_cd(0)
	# 소환 빌드: 최대 마나 1200 이상이면 밴시가 10초마다 비명
	if banshee and is_instance_valid(banshee) and p.stats.mp >= 1200:
		_scream -= dt
		if _scream <= 0:
			_scream = 10.0
			FX.ring(w.fx_layer, banshee.position, 200, Color(0.75, 0.85, 1), 0.5)
			for e in _in(banshee.position, 200):
				e.stun = maxf(e.stun, 1.0)
	pets = pets.filter(func(x): return is_instance_valid(x))


func later(t: float, f: Callable) -> void:
	_later.append([t, f])


# ================================================================ 공통 도구
func _in(c: Vector2, r: float) -> Array:
	var out: Array = []
	for e in w.enemies():
		if not e.dead and e.position.distance_to(c) < r + e.radius:
			out.append(e)
	return out


func nearest(c: Vector2, r: float, skip: Array = []) -> Enemy:
	var best: Enemy = null
	var bd := r
	for e in w.enemies():
		if e.dead or e in skip:
			continue
		var d: float = e.position.distance_to(c)
		if d < bd:
			bd = d
			best = e
	return best


func can_crit() -> bool:
	return p.pas == "resonate" or p.buff.has("crit_next")


## 스킬 피해 한 번. 치명타는 '마력 공명'(비전 마법) 패시브일 때만.
func hit(e: Enemy, d: float, magic: bool, crit_ok := false, crit_d := -1.0) -> float:
	if e == null or e.dead:
		return 0.0
	d *= _mul
	var crit := false
	if crit_ok and can_crit() and randf() < float(p.stats.cr):
		crit = true
		d = (crit_d * _mul) if crit_d > 0 else d * (1.5 + float(p.stats.cdm))
		if p.pas == "resonate":
			p.mp = minf(p.stats.mp, p.mp + 3.0)
	_cast_hit = true
	# 신앙의 불꽃: 스킬이 적을 맞히면 1스택 (한 번 시전에 여러 번 쌓이지 않게 0.4초에 1번)
	if p.pas == "faith" and p.faith < 5 and Time.get_ticks_msec() - _faith_ms > 400:
		_faith_ms = Time.get_ticks_msec()
		p.faith += 1
		if p.faith == 5:
			say("신앙 5스택", Color(1, 0.95, 0.6))
	if p.buff.has("slowsong"):
		e.slow = maxf(e.slow, 1.0)
	return e.take_hit(d, magic, p, false, crit)


func aoe(c: Vector2, r: float, d: float, magic: bool, col: Color, crit_ok := false) -> Array:
	var got := _in(c, r)
	for e in got:
		hit(e, d, magic, crit_ok)
	FX.ring(w.fx_layer, c, r, col, 0.4)
	return got


func shoot(a: float, d: float, magic: bool, spr: String, spd: float, dist: float, pierce := 0, radius := 10.0) -> Projectile:
	var pr: Projectile = p._shoot(a, d, magic, spr, spd)
	pr.max_dist = dist
	pr.pierce = pierce
	pr.radius = radius
	pr.crit_ok = false
	var m := _mul
	pr.hit_fn = func(e): return _late_hit(e, d * m, magic)
	return pr


## 투사체는 나중에 맞아서 그때의 배율이 아니라 쏠 때의 배율을 써요
func _late_hit(e: Enemy, d: float, magic: bool) -> float:
	var keep := _mul
	_mul = 1.0
	var r := hit(e, d, magic, p.pas == "resonate")
	_mul = keep
	return r


func dash(dir: Vector2, dist: float, spd: float, d: float, opts := {}) -> void:
	p._dash = {"dir": dir.normalized(), "left": dist, "spd": spd, "hit": [], "dmg": d * _mul,
		"stun": opts.get("stun", 0.0), "magic": opts.get("magic", false), "inv": opts.get("inv", false),
		"end": opts.get("end", Callable())}


func clamp_to(from: Vector2, to: Vector2, maxd: float) -> Vector2:
	var v := to - from
	if v.length() > maxd:
		v = v.normalized() * maxd
	var dst := from + v
	while v.length() > 10 and not w.dungeon.walkable(dst):
		v *= 0.85
		dst = from + v
	return dst


func teleport(to: Vector2) -> void:
	if w.dungeon.walkable(to):
		p.position = to
		p.reset_physics_interpolation()


func heal(v: float) -> void:
	v *= p.res_mul()
	p.hp = minf(p.stats.hp, p.hp + v)
	FX.text_at(w.fx_layer, p.position + Vector2(0, -62), "+%d" % int(v), Color(0.5, 1, 0.6), 14)


func add_shield(v: float) -> void:
	v *= p.res_mul()
	p.shield += v
	FX.ring(w.fx_layer, p.position, 46, Color(0.7, 0.85, 1), 0.5)
	FX.text_at(w.fx_layer, p.position + Vector2(0, -62), "보호막 %d" % int(v), Color(0.7, 0.85, 1), 13)


## 아군 = 플레이어 + 살아 있는 용병. 강령술사 소환수는 언데드라 아군 목록에 넣지 않아요 (신성 효과 못 받음).
func mercs() -> Array:
	var ms = w.get("mercs")
	if ms == null:
		return []
	return ms.filter(func(m): return is_instance_valid(m) and not m.dead)


## self_too=false 면 나를 빼고 (수호 서약: 성기사 자신은 회복·보호막을 받지 않아요)
func allies(r: float, self_too := true) -> Array:
	var out: Array = [p] if self_too else []
	for m in mercs():
		if m.position.distance_to(p.position) <= r:
			out.append(m)
	return out


func lowest_ally(self_too := true) -> Node2D:
	var best: Node2D = null
	var bf := 2.0
	for a in allies(99999, self_too):
		var fr: float = a.hp / float(a.stats.hp)
		if fr < bf:
			bf = fr
			best = a
	return best


func heal_ally(a: Node2D, v: float) -> void:
	if a == p:
		heal(v)
	else:
		a.heal_by(v * p.res_mul())


func shield_ally(a: Node2D, v: float) -> void:
	if a == p:
		add_shield(v)
	else:
		a.add_shield(v * p.res_mul())


func say(s: String, c := Color(1, 0.95, 0.8)) -> void:
	FX.text_at(w.fx_layer, p.position + Vector2(0, -66), s, c, 14)


func _ad() -> float:
	return float(p.stats.ad)


func _ap() -> float:
	return float(p.stats.ap)


# ================================================================ 시전
func cast(i: int, aim: Vector2) -> void:
	var k: Dictionary = p.skill_def(i)
	var id := str(k.id)
	var d := p.skill_dmg(i)
	var a := (aim - p.position).angle()
	var dir := Vector2.from_angle(a)
	_mul = 1.0
	_cast_hit = false
	# 원소 순환: 직전과 다른 원소 +15%, 화염 → 서리 → 번개 순서면 +30%
	if p.pas == "cycle" and k.has("el"):
		var el := str(k.el)
		if _el != "" and el != _el:
			_mul *= 1.30 if (_el2 == "fire" and _el == "frost" and el == "bolt") else 1.15
		_el2 = _el
		_el = el
	var faith_boom := p.pas == "faith" and p.faith >= 5
	match id:
		# ------------------------------------------------ 검투사 · 대검
		"glad_spin":
			aoe(p.position, 120, d, false, Color(1, 0.84, 0.63))
		"glad_iron":
			p.buff["iron"] = 3.0
			FX.ring(w.fx_layer, p.position, 50, Color(0.75, 0.8, 0.9), 0.5)
			say("강철 의지", Color(0.8, 0.85, 1))
		"glad_charge":
			dash(dir, 230, 900, d, {"stun": 0.0, "end": func(): aoe(p.position, 130, d, false, Color(1, 0.8, 0.5))})
		"glad_slam":
			FX.ring(w.fx_layer, p.position, 320, Color(1, 0.6, 0.3, 0.5), 0.45)
			later(0.45, func():
				for e in aoe(p.position, 320, d, false, Color(1, 0.6, 0.3)):
					e.stun = maxf(e.stun, 1.0)
				FX.burst(w.fx_layer, p.position, Color(0.6, 0.45, 0.3), 30, 260)
				w.shake(8))
		# ------------------------------------------------ 검투사 · 쌍검
		"dual_thrust":
			var second := thrust_re > 0
			thrust_re = 0.0
			dash(dir, 250, 1300, d, {"end": func():
				if not second and p._dash_hits > 0:
					p.cd[0] = 0.0
					thrust_re = 3.0
					say("한 번 더!", Color(1, 0.9, 0.5))})
			FX.slash(w.fx_layer, p.position + dir * 40, a, 40, Color(0.9, 0.95, 1))
		"dual_evade":
			dash(-dir, 170, 1200, 0.0, {"inv": true})
			p.buff["inv"] = 0.5
			p.buff["crit_next"] = 99.0
			p.crit_n = 2
			say("잔상", Color(0.8, 0.9, 1))
		"dual_dance":
			_dance(int(k.get("hits", 3)), 0.15, 350, d)
		"dual_storm":
			p.buff["inv"] = 2.6
			_dance(int(k.get("hits", 8)), 2.5 / 8.0, 300, d, 70.0)
		# ------------------------------------------------ 추적자
		"trk_rain":
			var c := clamp_to(p.position, aim, 600)
			var z := _zone(c, 150, 1.3, 9.0, Color(1, 0.9, 0.6), Callable())
			z.on_tick = func(_h): pass
			var m := _mul
			for n in 4:
				later(0.3 * n + 0.1, func():
					for e in _in(c, 150):
						e.take_hit(d * m, false, p, false)
					FX.burst(w.fx_layer, c + Vector2(randf_range(-80, 80), randf_range(-50, 50)), Color(1, 0.9, 0.6), 6, 90))
		"trk_pierce":
			var dm := d
			if p.buff.has("focus"):
				p.cd[1] = p.skill_cd(1) * 0.05
				p.mp += float(k.mp)
				dm *= 1.0 + float(p.stats.ha)
			var pr := shoot(a, dm, false, "arrow", 950, 850, 99, 12)
			pr.scale_k = 1.0
			if p.pas == "mark":
				pr.on_hit = func(e):
					e.vuln = maxf(e.vuln, 0.10)
					e.vuln_t = 4.0
		"trk_snare":
			var c := clamp_to(p.position, aim, 500)
			for e in aoe(c, 140, d, true, Color(0.6, 1, 0.6)):
				e.stun = maxf(e.stun, 1.0)
			var tick := d * 0.1 * _mul
			_zone(c, 140, 4.0, 0.5, Color(0.5, 0.9, 0.5), func(hs):
				for e in hs:
					e.take_hit(tick, true, p, false))
		"trk_focus":
			p.buff["focus"] = 6.0
			say("집중 사격")
		"trk_roll":
			dash(dir, 170, 900, 0.0, {"inv": true})
			p.buff["extra_shot"] = 3.0
		"trk_volley":
			p.buff["volley"] = 6.0
			say("집중 사격")
		# ------------------------------------------------ 저격수
		"sni_aim":
			var n := 1 + int(float(p.stats.cr) / 0.25)
			var e0 := nearest(aim, 200)
			for s in n:
				later(0.12 * s, func():
					var aa := a if e0 == null or e0.dead else (e0.position - p.position).angle()
					var pr := shoot(aa, d * p.range_mul(e0), false, "bullet", 1300, 900, 0, 10)
					pr.scale_k = 1.0)
			w.shake(2)
		"sni_cloak":
			p.buff["cloak"] = 2.0
			p.target = null
			say("은폐", Color(0.7, 0.8, 0.9))
		"sni_mine", "mag_mine":
			_mine(clamp_to(p.position, aim, 650), d)
			mine_ch -= 1
			p.cd[i] = 1.0 if mine_ch > 0 else 15.0 - _mine_t
		"sni_bomb":
			p.buff["bomb"] = 6.0
			for n in 12:
				later(0.5 * n, func():
					var e := nearest(p.position, 450)
					if e == null:
						return
					var c: Vector2 = e.position + Vector2(randf_range(-30, 30), randf_range(-20, 20))
					FX.beam(w.fx_layer, c, Color(1, 0.7, 0.3), 18)
					aoe(c, 80, d, true, Color(1, 0.6, 0.3)))
		"mag_bullet":
			var pr := shoot(a, d, true, "bullet", 1100, 800, 99, 12)
			pr.col = Color(0.5, 0.85, 1)
			pr.on_hit = func(e): e.marked = 4.0
		"mag_turret":
			if turret and is_instance_valid(turret):
				turret.queue_free()
			turret = _summon("turret", clamp_to(p.position, aim, 300))
			turret.still = true
			turret.life = 10.0
			turret.rate = 2.0
			turret.rng = 450
			turret.col = Color(0.5, 0.85, 1)
			turret.label = "포탑"
			var b := float(k.b)
			var sc := float(k.sc)
			turret.dmg_fn = func(): return b + sc * _ap()
		"mag_carpet":
			var hits := int(k.get("hits", 8))
			for n in hits:
				later(0.15 * n, func():
					var c := p.position + dir * (90.0 * (n + 1))
					FX.beam(w.fx_layer, c, Color(0.55, 0.85, 1), 22)
					aoe(c, 90, d, true, Color(0.5, 0.8, 1))
					w.shake(2))
		# ------------------------------------------------ 성직자
		"pri_heal":
			var lo := lowest_ally()
			heal_ally(lo, lo.stats.hp * 0.25 + _ap() * 0.8)
			FX.ring(w.fx_layer, lo.position, 40, Color(1, 0.95, 0.6), 0.5)
			p.mp = minf(p.stats.mp, p.mp + p.stats.mp * 0.15)
		"pri_shield":
			for al in allies(320):
				shield_ally(al, al.stats.hp * 0.15 + _ap())
		"pri_save":
			for al in allies(99999):
				al.buff["inv"] = 1.0
				heal_ally(al, al.stats.hp)
			FX.ring(w.fx_layer, p.position, 90, Color(1, 0.95, 0.6), 0.6)
		"pri_pray":
			p.buff["inv"] = 3.0
			heal(p.stats.hp)
			FX.beam(w.fx_layer, p.position, Color(1, 0.95, 0.7), 40)
		"jdg_spear":
			var pr := shoot(a, d, true, "", 1000, 650, 99, 12)
			pr.col = Color(1, 0.95, 0.6)
		"jdg_brand":
			var c := clamp_to(p.position, aim, 500)
			var tick := d * 0.5 * _mul
			_zone(c, 140, 3.0, 0.5, Color(1, 0.9, 0.5), func(hs):
				for e in hs:
					e.mvuln = maxf(e.mvuln, 0.15)
					e.mvuln_t = 0.6
					e.take_hit(tick, true, p, false))
			_cast_hit = not _in(c, 140).is_empty()
		"jdg_purge":
			var got := aoe(p.position, 180, d, true, Color(1, 0.95, 0.6))
			if got.size() > 0:
				heal(p.stats.hp * 0.03 * got.size() / p.res_mul())
		"jdg_wrath":
			var hits := int(k.get("hits", 10))
			for n in hits:
				later(0.2 * n, func():
					var e := nearest(p.position, 400)
					var c: Vector2 = (e.position if e else p.position + Vector2(randf_range(-200, 200), randf_range(-120, 120)))
					FX.beam(w.fx_layer, c, Color(1, 0.95, 0.6), 24)
					aoe(c, 60, d, true, Color(1, 0.95, 0.6)))
		# ------------------------------------------------ 강령술사
		"nec_breath":
			var e0 := nearest(aim, 300)
			if e0 == null:
				e0 = nearest(p.position, 500)
			var pr := shoot(a if e0 == null else (e0.position - p.position).angle(), d * 0.2, true, "dorb", 520, 700, 0, 12)
			pr.home = e0
			var tick := d * 0.1 * _mul
			pr.on_hit = func(e):
				var z := _zone(e.position, 40, 4.0, 0.5, Color(0.6, 0.9, 0.5), func(_hs):
					if is_instance_valid(e) and not e.dead:
						e.take_hit(tick, true, p, false))
				z.follow = e
		"nec_rot":
			var pr := shoot(a, d, true, "spore", 800, 650, 99, 12)
			pr.col = Color(0.6, 0.9, 0.4)
		"nec_bone":
			var v: float = (p.stats.hp * 0.15 + _ap() * 0.8) * p.res_mul()
			p.shield += v
			bone_left = v
			p.buff["bone"] = 3.0
			say("본 쉴드", Color(0.92, 0.9, 0.8))
			later(3.0, func():
				if bone_left > 0:
					p.shield = maxf(0.0, p.shield - bone_left)
					bone_left = 0.0)
		"nec_lances":
			var hits := int(k.get("hits", 7))
			for n in hits:
				var aa := a + deg_to_rad(-30.0 + 60.0 * n / maxf(1, hits - 1))
				var pr := shoot(aa, d, true, "", 900, 600, 99, 10)
				pr.col = Color(0.92, 0.9, 0.8)
		"nec_skel":
			var cap := 2 + (1 if p.stats.mp >= 600 else 0)
			if pets.size() >= cap:
				pets[0].queue_free()
				pets.remove_at(0)
			var s := _summon("skel", p.position + Vector2(randf_range(-30, 30), 30))
			s.rng = 300
			s.rate = 1.0
			s.col = Color(0.9, 0.85, 0.6)
			s.spr = "arrow"
			s.magic = true
			s.dmg_fn = func(): return 1.0 + 0.45 * _ap()
			if p.stats.mp >= 900:
				s.col = Color(1, 0.55, 0.2)
				s.on_shot = func(e):
					e.take_hit(0.15 * _ap(), true, p, false)
			pets.append(s)
		"nec_rite":
			for s in pets:
				s.hp = s.mhp
				FX.ring(w.fx_layer, s.position, 30, Color(0.6, 0.3, 0.8), 0.5)
			heal(p.stats.hp * 0.2)
			FX.ring(w.fx_layer, p.position, 120, Color(0.6, 0.3, 0.8), 0.6)
		"nec_banshee":
			if banshee and is_instance_valid(banshee):
				banshee.queue_free()
			banshee = _summon("banshee", p.position)
			banshee.orbit = 70
			banshee.life = 40.0
			banshee.rng = 260
			banshee.rate = 1.2
			banshee.col = Color(0.75, 0.85, 1)
			banshee.dmg_fn = func(): return 1.5 + 0.5 * _ap()
		"nec_hell":
			if hell and is_instance_valid(hell):
				hell.queue_free()
			hell = _summon("hell", p.position + Vector2(30, 20))
			hell.life = 45.0
			hell.rng = 220
			hell.rate = 1.0
			hell.col = Color(1, 0.5, 0.15)
			hell.spr = "fireball"
			hell.aura_r = 110
			hell.free_ai = true
			hell.speed = 170
			say("지옥불 정령 — R 로 이동", Color(1, 0.6, 0.3))
			hell.dmg_fn = func(): return 2.0 + 0.6 * _ap()
			hell.aura_fn = func(): return 0.3 + 0.1 * _ap()
		# ------------------------------------------------ 바바리안
		"barb_cleave":
			_cone(a, 170, deg_to_rad(55), d, false, Color(1, 0.6, 0.4))
		"barb_thirst":
			p.buff["thirst"] = 5.0
			FX.ring(w.fx_layer, p.position, 60, Color(1, 0.3, 0.3), 0.5)
			say("피의 갈증", Color(1, 0.5, 0.5))
		"barb_leap":
			var c := clamp_to(p.position, aim, 380)
			p.buff["inv"] = 0.35
			later(0.3, func():
				teleport(c)
				for e in aoe(c, 140, d, false, Color(1, 0.7, 0.4)):
					e.slow = maxf(e.slow, 1.0)
				w.shake(5))
		"barb_whirl":
			p.buff["whirl"] = 4.0
			for n in 10:
				later(0.4 * n, func():
					var got := _in(p.position, 150)
					var m := 1.5 if got.size() == 1 else 1.0
					for e in got:
						hit(e, d * m, false)
					FX.slash(w.fx_layer, p.position, randf() * TAU, 120, Color(1, 0.8, 0.6)))
		"axe_boom":
			_boomerang(a, d)
		"axe_storm":
			var hits := int(k.get("hits", 12))
			for n in hits:
				later(0.25 * n, func():
					var e := nearest(p.position, 350)
					if e == null:
						return
					var pr := shoot((e.position - p.position).angle(), d, false, "", 800, 400, 0, 12)
					pr.home = e
					pr.col = Color(0.85, 0.85, 0.9))
		# ------------------------------------------------ 건슬링거
		"gun_spray":
			for n in 6:
				shoot(a + deg_to_rad(-20.0 + 8.0 * n), d, false, "bullet", 1000, 420, 0, 8)
		"gun_burst":
			var e0 := nearest(aim, 250)
			if e0 == null:
				e0 = nearest(p.position, 500)
			var hits := int(k.get("hits", 5))
			for n in hits:
				later(0.12 * n, func():
					if e0 == null or e0.dead:
						return
					var pr := shoot((e0.position - p.position).angle(), d, false, "bullet", 1300, 600, 0, 10)
					pr.home = e0
					if n == hits - 1:
						pr.on_hit = func(e): e.knock((e.position - p.position).normalized() * 420))
		"gun_flash":
			var c := clamp_to(p.position, aim, 500)
			for e in aoe(c, 120, d, false, Color(1, 1, 0.8)):
				e.stun = maxf(e.stun, 0.8)
			FX.burst(w.fx_layer, c, Color(1, 1, 0.85), 20, 200)
		"gun_cannon":
			var pr := shoot(a, d, false, "fireball", 900, 900, 99, 26)
			pr.scale_k = 2.2
			w.shake(6)
		"gun_roll":
			dash(dir, 170, 900, 0.0, {"inv": true})
			p.buff["extra_shot"] = 3.0
		"gun_barrage":
			for n in 24:
				later(0.125 * n, func():
					var got := _in(p.position, 420)
					if got.is_empty():
						return
					var e: Enemy = got[randi() % got.size()]
					var pr := shoot((e.position - p.position).angle(), d, false, "bullet", 1200, 460, 0, 8)
					pr.home = e)
		# ------------------------------------------------ 성기사
		"pal_throw":
			var pr := shoot(a, d, true, "", 800, 600, 99, 16)
			pr.col = Color(0.95, 0.9, 0.6)
			pr.on_hit = func(e): e.stun = maxf(e.stun, 0.5)
		"pal_taunt_h":
			for e in aoe(p.position, 280, d, true, Color(1, 0.85, 0.5)):
				e.taunt_by(p, 3.0)
			add_shield(p.stats.hp * 0.15)
		"pal_bash", "pal_bash_h":
			var hb := id == "pal_bash_h"
			dash(dir, 220, 900, d, {"stun": 0.8, "magic": true, "end": func():
				if hb:
					add_shield(p.stats.hp * 0.07)
				else:   # 수호 서약: 나를 뺀 아군(용병)에게 성기사 최대 체력 15% 보호막
					for al in allies(99999, false):
						shield_ally(al, p.stats.hp * 0.15)})
		"pal_judge_h":
			aoe(p.position, 220, d, true, Color(1, 0.95, 0.6))
			var tick := d * 0.1
			_zone(p.position, 220, 4.0, 0.5, Color(1, 0.95, 0.6), func(hs):
				for e in hs:
					e.take_hit(tick, true, p, false))
			for al in allies(220):
				heal_ally(al, al.stats.hp * 0.15)
		"pal_flail":
			var c := p.position + dir * 60
			for e in aoe(c, 130, d, true, Color(1, 0.9, 0.6)):
				e.stun = maxf(e.stun, 1.0)
		"pal_taunt_g":
			for e in _in(p.position, 154):
				e.taunt_by(p, 2.0)
			p.buff["guard"] = 2.0
			FX.ring(w.fx_layer, p.position, 154, Color(1, 0.6, 0.3), 0.5)
			say("도발", Color(1, 0.7, 0.4))
		"pal_judge_g":
			for e in aoe(p.position, 220, d, true, Color(1, 0.95, 0.6)):
				e.stun = maxf(e.stun, 1.5)
			for al in allies(220, false):   # 수호 서약: 성기사 자신은 회복하지 않아요
				heal_ally(al, al.stats.hp * 0.15)
		# ------------------------------------------------ 바드
		"bard_vigor":
			p.buff["vigor"] = 6.0
			for m in allies(400, false):
				m.buff["haste"] = 6.0
			FX.ring(w.fx_layer, p.position, 90, Color(1, 0.85, 0.4), 0.5)
			say("활력의 선율", Color(1, 0.9, 0.5))
		"bard_chord":
			for al in allies(400):
				shield_ally(al, al.stats.hp * 0.12 + _ap() * 0.8)
		"bard_slow":
			p.buff["slowsong"] = 6.0
			say("느림의 선율", Color(0.6, 0.8, 1))
		"bard_choir":
			for n in 3:
				later(2.0 * n, func():
					p.buff["vigor"] = 3.0
					for al in allies(400):
						if al != p:
							al.buff["haste"] = 3.0
						shield_ally(al, (al.stats.hp * 0.12 + _ap() * 0.8) * 0.5)
					var e := nearest(p.position, 500)
					if e:
						_sonic((e.position - p.position).angle(), (4 + 0.7 * _ap()) * 0.5)
					FX.ring(w.fx_layer, p.position, 120, Color(1, 0.85, 0.4), 0.5))
		"bard_sonic":
			_sonic(a, d)
		"dis_tune":
			var tick := d * _mul
			var z := _zone(p.position, 260, 4.0, 0.5, Color(0.8, 0.6, 1), func(hs):
				for e in hs:
					e.take_hit(tick, true, p, false))
			z.follow = p
		"dis_chord":
			for n in int(k.get("hits", 3)):
				_sonic(a + deg_to_rad(-15.0 + 15.0 * n), d)
		"dis_finale":
			FX.ring(w.fx_layer, p.position, 320, Color(0.85, 0.6, 1, 0.5), 1.5)
			later(1.5, func():
				for e in _in(p.position, 320):
					var st: int = e.dis
					e.dis = 0
					hit(e, d * (1.0 + 0.2 * st), true)
				FX.ring(w.fx_layer, p.position, 320, Color(0.85, 0.6, 1), 0.5)
				w.shake(6))
		# ------------------------------------------------ 원소술사 · 원소
		"ele_fire":
			var pr := shoot(a, 0.0, true, "fireball", 750, 600, 0, 12)
			var m := _mul
			pr.hit_fn = func(e):
				var keep := _mul
				_mul = m
				aoe(e.position, 95, d, true, Color(1, 0.55, 0.2))
				_mul = keep
				return 0.0
		"ele_frost":
			for e in aoe(p.position, 170, d, true, Color(0.6, 0.85, 1)):
				e.slow = maxf(e.slow, 2.0)
		"ele_chain":
			var e0 := nearest(aim, 160)
			if e0 == null:
				e0 = nearest(p.position, 520)
			if e0:
				FX.line(w.fx_layer, p.position + Vector2(0, -30), e0.position, Color(0.7, 0.85, 1), 3, 0.3, true)
				var done: Array = [e0]
				var dm := d
				hit(e0, dm, true)
				var cur := e0
				for n in 4:
					var nx := nearest(cur.position, 250, done)
					if nx == null:
						break
					dm *= 0.85
					FX.line(w.fx_layer, cur.position, nx.position, Color(0.7, 0.85, 1), 3, 0.3, true)
					hit(nx, dm, true)
					done.append(nx)
					cur = nx
		"ele_meteor":
			var c := clamp_to(p.position, aim, 600)
			FX.ring(w.fx_layer, c, 190, Color(1, 0.4, 0.2, 0.6), 0.85)
			var m := _mul
			later(0.85, func():
				var keep := _mul
				_mul = m
				aoe(c, 190, d, true, Color(1, 0.5, 0.2))
				_mul = keep
				FX.burst(w.fx_layer, c, Color(1, 0.5, 0.2), 30, 260)
				w.shake(9))
		# ------------------------------------------------ 원소술사 · 비전
		"arc_missile":
			_missile(aim, d, float(k.cb) + float(k.csc) * _ap() + float(k.cb) + float(k.csc) * _ad(), false)
			if p.buff.has("overflow"):
				later(0.1, func():
					_missile(aim, 3.6 + 0.4 * _ad() + 3.6 + 0.4 * _ap(), 7.2 + 0.7 * _ad() + 7.2 + 0.7 * _ap(), true))
		"arc_shield":
			add_shield(20.0)
			p.buff["arcsh"] = 2.0
		"arc_crush":
			var got := _in(p.position, 200)
			FX.ring(w.fx_layer, p.position, 200, Color(0.7, 0.6, 1), 0.4)
			FX.slash(w.fx_layer, p.position, a, 150, Color(0.75, 0.65, 1))
			var d2 := 8 + 0.8 * _ad() + 8 + 0.8 * _ap()
			for e in got:
				hit(e, d, true, true)
			# 마나 폭발: 터진 자리 주변 적은 폭발 피해를 한 번만 받아요 (몰려 있어도 겹쳐 맞지 않게)
			var burst: Array = []
			for e in got:
				FX.ring(w.fx_layer, e.position, 80, Color(0.6, 0.5, 1), 0.3)
				for e2 in _in(e.position, 80):
					if not e2 in burst:
						burst.append(e2)
			for e2 in burst:
				hit(e2, d2, true, true)
		"arc_overflow":
			var lvl := mini(2, int(Game.sk_up[3]))
			p.buff["overflow"] = 10.0 + lvl
			p.overflow_k = 0.3 + 0.1 * lvl
			p.calc()
			FX.ring(w.fx_layer, p.position, 110, Color(0.7, 0.6, 1), 0.7)
			say("오버플로우", Color(0.8, 0.7, 1))
			later(10.0 + lvl, func(): p.calc())
	# 빌드 패시브: 스킬을 쓸 때마다
	_after_cast(k, faith_boom)


## 지옥불 정령이 살아 있으면 R 재사용 대기가 멈춰요
func cd_frozen(i: int) -> bool:
	return str(p.skill_def(i).get("id", "")) == "nec_hell" and hell != null and is_instance_valid(hell)


## 살아 있는 지옥불 정령에게 R: 소환 대신 그 곳으로 강제 이동 (마나·재사용 없음)
func redirect(i: int, aim: Vector2) -> bool:
	if not cd_frozen(i):
		return false
	hell.command(aim)
	return true


func _after_cast(k: Dictionary, faith_boom: bool) -> void:
	match p.pas:
		"gale":
			if k.has("dash"):
				p.gale_n = mini(3, p.gale_n + 1)
				p.buff["gale"] = 3.0
		"overcharge":
			p.charge_n += 1
			if p.charge_n >= 3:
				p.charge_n = 0
				p.buff["charged"] = 99.0
				say("과충전!", Color(0.5, 0.85, 1))
		"meteor":
			_meteor()
		"faith":
			if faith_boom:
				p.faith = 0
				for n in 3:
					later(0.15 * n, _meteor.bind(false))

		"resonance":
			p.res_n = mini(5, p.res_n + 1)
			p.buff["res"] = 10.0


## 신비로운 유성: 용병이 있으면 체력 비율이 가장 낮은 용병에게 떨어져 보호막 (3 + 주문력 60%), 없으면 가까운 적에게
func _meteor(to_ally := true) -> void:
	var ms := mercs() if to_ally else []
	if not ms.is_empty():
		ms.sort_custom(func(a, b): return a.hp / a.stats.hp < b.hp / b.stats.hp)
		var m: Node2D = ms[0]
		FX.beam(w.fx_layer, m.position, Color(0.75, 0.7, 1), 20)
		later(0.15, func():
			if is_instance_valid(m):
				shield_ally(m, 3 + 0.6 * _ap()))
		return
	var e := nearest(p.position, 500)
	if e == null:
		return
	var c := e.position
	FX.beam(w.fx_layer, c, Color(0.75, 0.7, 1), 20)
	later(0.15, func():
		for x in _in(c, 90):
			x.take_hit(3 + 0.9 * _ap(), true, p, false)
		FX.ring(w.fx_layer, c, 90, Color(0.7, 0.65, 1), 0.35))


# ================================================================ 스킬별 도우미
func _zone(c: Vector2, r: float, life: float, every: float, col: Color, f: Callable) -> Zone:
	var z := Zone.new()
	z.world = w
	z.position = c
	z.r = r
	z.life = life
	z.every = every
	z.col = col
	z.on_tick = f
	w.fx_layer.add_child(z)
	return z


func _summon(kind: String, at: Vector2) -> Summon:
	var s := Summon.new()
	s.world = w
	s.kind = kind
	s.position = at
	w.ent_layer.add_child(s)
	FX.burst(w.fx_layer, at, Color(0.7, 0.6, 0.9), 14, 140)
	return s


func _cone(a: float, length: float, half: float, d: float, magic: bool, col: Color) -> Array:
	var got: Array = []
	for e in _in(p.position, length):
		var da := absf(angle_difference(a, (e.position - p.position).angle()))
		if da <= half or e.position.distance_to(p.position) < 40:
			got.append(e)
			hit(e, d, magic)
	FX.slash(w.fx_layer, p.position + Vector2.from_angle(a) * 60, a, 90, col)
	FX.slash(w.fx_layer, p.position + Vector2.from_angle(a) * 100, a, 110, col)
	return got


## 칼춤·천검난무: 가까운 적에게 차례로 순간이동하며 베기
func _dance(n: int, gap: float, r: float, d: float, splash := 0.0) -> void:
	var c0 := p.position
	var m := _mul
	for s in n:
		later(gap * s, func():
			var got := _in(c0, r)
			if got.is_empty():
				return
			var e: Enemy = got[randi() % got.size()]
			var side := Vector2.from_angle(randf() * TAU) * (e.radius + 18)
			FX.line(w.fx_layer, p.position + Vector2(0, -20), e.position + side + Vector2(0, -20), Color(0.85, 0.95, 1, 0.8), 2, 0.2)
			teleport(e.position + side)
			p.face = (e.position - p.position).angle()
			p.sprite.face = p.face
			p.sprite.play_attack(0.15)
			var keep := _mul
			_mul = m
			if splash > 0:
				for x in _in(e.position, splash):
					hit(x, d, false)
			else:
				hit(e, d, false)
			_mul = keep
			FX.slash(w.fx_layer, e.position + Vector2(0, -14), randf() * TAU, 30 + splash * 0.5, Color(0.9, 0.95, 1)))


func _mine(c: Vector2, d: float) -> void:
	mines = mines.filter(func(x): return is_instance_valid(x))
	if mines.size() >= 3:
		mines[0].queue_free()
		mines.remove_at(0)
	var z := Zone.new()
	z.world = w
	z.position = c
	z.r = 40
	z.life = 60.0
	z.every = 0.1
	z.col = Color(1, 0.4, 0.3)
	var m := _mul
	z.on_tick = func(hs):
		if z._t < 0.5 or hs.is_empty():
			return
		var keep := _mul
		_mul = m
		for e in aoe(c, 110, d, true, Color(1, 0.55, 0.3)):
			e.stun = maxf(e.stun, 1.0)
		_mul = keep
		FX.burst(w.fx_layer, c, Color(1, 0.6, 0.3), 20, 200)
		z.queue_free()
	w.fx_layer.add_child(z)
	mines.append(z)


func _sonic(a: float, d: float) -> void:
	var pr := shoot(a, d, true, "", 760, 520, 99, 16)
	pr.col = Color(0.8, 0.65, 1)
	pr.on_hit = func(e):
		e.slow = maxf(e.slow, 1.5)
		if p.pas == "discord":
			e.dis += 1
			e.dis_t = 6.0
			if e.dis >= 3:
				e.dis = 0
				var c: Vector2 = e.position
				for x in _in(c, 120):
					x.take_hit(2 + 0.6 * _ap(), true, p, false)
				FX.ring(w.fx_layer, c, 120, Color(0.85, 0.6, 1), 0.35)


## 매직 미사일: 가까운 적을 쫓아가는 미사일. 치명타면 치명타 공식으로.
func _missile(aim: Vector2, d: float, crit_d: float, true_dmg: bool) -> void:
	var e0 := nearest(aim, 250)
	if e0 == null:
		e0 = nearest(p.position, 450)
	var a := (aim - p.position).angle() if e0 == null else (e0.position - p.position).angle()
	var pr: Projectile = p._shoot(a, d, true, "eorb", 820)
	pr.max_dist = 470
	pr.home = e0
	pr.col = Color(0.7, 0.6, 1)
	pr.hit_fn = func(e):
		var dd := d
		var cd := crit_d
		if true_dmg:   # 방어 무시: 방어력으로 깎이는 만큼 미리 키워요
			var k := DB.armor_mul(e.ar, true)
			dd /= k
			cd /= k
		var keep := _mul
		_mul = 1.0
		var r := hit(e, dd, true, true, cd)
		_mul = keep
		return r


## 회전 도끼: 갔다가 돌아오며 두 번 벱니다. 돌아온 도끼를 받으면 재사용 −40%
func _boomerang(a: float, d: float) -> void:
	var b := Boom.new()
	b.sk = self
	b.dir = Vector2.from_angle(a)
	b.d = d * _mul
	b.position = p.position
	w.proj_layer.add_child(b)


class Boom extends Node2D:
	var sk: Skills
	var dir := Vector2.RIGHT
	var d := 1.0
	var t := 0.0
	var back := false
	var hit_out: Array = []
	var hit_back: Array = []

	func _physics_process(dt: float) -> void:
		t += dt
		var p: Player = sk.p
		if not back:
			position += dir * 900 * dt
			if t > 0.5 or not sk.w.dungeon.walkable(position):
				back = true
		else:
			var to := p.position - position
			if to.length() < 30:
				var cdv := p.skill_cd(2) * 0.4
				p.cd[2] = maxf(0.0, p.cd[2] - cdv)
				FX.text_at(sk.w.fx_layer, p.position + Vector2(0, -60), "도끼 회수", Color(0.9, 0.9, 1), 12)
				queue_free()
				return
			position += to.normalized() * 1000 * dt
		var lst: Array = hit_back if back else hit_out
		for e in sk._in(position, 30):
			if not e in lst:
				lst.append(e)
				sk.hit(e, d, false)
		if t > 3.0:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2(0, -18), t * 18.0, Vector2.ONE)
		draw_line(Vector2(-12, 0), Vector2(12, 0), Color(0.5, 0.35, 0.2), 4)
		draw_colored_polygon(PackedVector2Array([Vector2(6, -4), Vector2(16, -10), Vector2(16, 6), Vector2(6, 3)]), Color(0.85, 0.85, 0.9))
