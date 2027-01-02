class_name Skills
extends Node
const Height = preload("res://scripts/height.gd")   # class_name 을 쓰면 PC판 뼈대가 바뀌어서 이렇게 불러요

## 영웅 스킬 80칸 + 빌드 패시브의 "스킬 쪽" 동작.
## 숫자(재사용·마나·피해 공식)는 data/builds.json, 움직임은 여기. 스킬은 id 로 찾아요.
## 설계: docs/build-design.md

## 성직자 은하의 마력: 파티 전체 마나 회복 = 성직자 최대 마나 × PRI_MP (사용자 지정 2026-12-26: 주문력 20%는 뺌)
const PRI_MP := 0.02
## 강령술사 소환수 체력 = 강령술사 최대 체력 × 이 값 (밴시는 무적)
const SKEL_HP := 0.35          # 해골 궁수 체력 = 30 + 강령술사 최대 체력 × 0.35
const SKEL_HP0 := 30.0
const HELL_HP := 0.6           # 지옥불 정령 체력 = 100 + 강령술사 최대 체력 × 0.6
const HELL_HP0 := 100.0
## 수호 서약(성기사): 평타마다 아군 마나 3 + 내 최대 체력 1%, 체력 3 + 내 최대 마나 1% (사용자 지정 2026-12-27)
static func oath_give(st: Dictionary) -> Array:
	return [3.0 + float(st.hp) * 0.01, 3.0 + float(st.mp) * 0.01]
const SONG_MR := 0.5           # 공명(바드 조화): 파티 모두의 마나 재생 +50%
const BARRAGE_R := 300.0       # 탄막(건슬링거 쌍발 사격 R) 반경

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
var banshees: Array = []        # 밴시 (해골과 같은 최대 소환 수까지, 따로 세요)
var hell: Summon = null
## 신화 그림자 세계수: 그림자가 부른 소환수 (체력·피해 40%, 원래 소환수 수에 안 들어가요)
var shadow_pets: Array = []     # 해골 궁수 (최대 소환 수까지, 넘으면 가장 오래된 것부터)
var shadow_bans: Array = []     # 밴시 (그림자가 다시 부르면 바뀌어요)
var shadow_hell: Summon = null  # 지옥불 정령
var shadow_turrets: Array = []  # 포탑 (내 포탑을 치우지 않아요)
var shadow_mines: Array = []    # 지뢰 (내 지뢰 수에 안 들어가요)
var shk := 0.4                  # 그림자가 쓴 스킬의 피해·회복 (성직자 빛의 메아리 Lv : 2 가 한 번 더 쓸 때는 절반)
var _scream := 10.0
const GALE_CUT := 0.5           # 쌍검: 칼바람 하나 · 궁극기 한 번이 줄이는 대기시간 (초)
var thrust_re := 0.0            # 섬광 찌르기 한 번 더 쓸 수 있는 남은 시간
var axe_boom_out := false
var _faith_ms := 0
var bone_left := 0.0            # 본 쉴드로 받은 보호막 중 남은 양
var bone_fx: Node = null        # 본 쉴드 그림 (몸을 도는 뼈 방패)
var thrust_n := 0               # 섬광 찌르기 연속 횟수
var _bas_n := 0                 # 핵심 룬 연쇄 번개: 평타 횟수
var _aw_n := 0                  # 빌드 각성 룬: 적중 횟수 (응징의 방패: 버티는 동안 맞은 횟수)
var _aw_cd := 0.0               # 빌드 각성 룬: 다시 나올 수 있을 때까지 (초)
var _aw_t := 0.0                # 흐른 시간 (초)
var _aw_els := {}               # 원소 합일: 지금까지 쓴 원소 (쓴 순서대로)
# 각성 룬 Lv : 2 (data/cores.json 의 two)
var sni_free := false           # 저격 본능: 다음 Q는 시전시간·마나 없음
var aw_big := false             # 도끼 되받기: 다음 기본 공격이 큰 도끼
var _aw_cnt := 0                # 빛의 메아리: Q·W·E 를 쓴 횟수
var _ele_k := 0                 # 원소 공명: 이어서 안 나온 횟수
var _of_add := 0.0              # 마력 폭주: 이번 오버플로우가 늘어난 시간
var _hv_q := -1                 # 어둠의 수확: 이번 원정 처치 수 / 30
var _hv_due := false            # 어둠의 수확: 쏟아질 지옥불이 기다리는 중 (주변에 적이 오면)
const GLAD_KILL := 1             # 투기장의 함성 Lv : 2: 처치로 늘어나는 횟수의 한도 (3이면 적이 몰릴 때 지금 최고보다 64% 더 잡아서 낮춤, s158_dps.gd)
var _gl_add := 0                # 투기장의 함성: 처치로 늘어난 섬광 찌르기 횟수
var _cur_i := -1                 # 지금 쓰는 스킬 칸 (직업 전용 핵심 룬)
var _cur_aim := Vector2.ZERO
var _echo := false              # 원소 공명으로 한 번 더 시전 중
var _ovl_t := -99.0             # 핵심 룬 과부하: 다음에 쓸 수 있는 때 (초)
var _aeg_t := -99.0             # 핵심 룬 수호 보호막
var cmd_target: Enemy = null    # 지휘 증강: 소환수가 먼저 노릴 적
var turrets: Array = []         # 쌍둥이 포탑
var shadow := false             # 신화 그림자 세계수: 그림자가 한 번 더 쓰는 중 (피해·회복 40%)
var casting := false            # 스킬을 쓰는 중 (신화 요정 여왕의 지팡이: 범위 +40%)
var roll_ch := 0                # 연속 구르기 남은 횟수


func setup(pl: Player) -> void:
	p = pl
	w = pl.world


func _physics_process(dt: float) -> void:
	if p == null or p.dead:
		return
	_aw_t += dt
	_aw_cd = maxf(0.0, _aw_cd - dt)
	if p.hero == "nec":
		_harvest_tick()
	var i := 0
	while i < _later.size():
		_later[i][0] -= dt
		if _later[i][0] <= 0:
			var f: Callable = _later[i][1]
			var tg: String = _later[i][2]
			_later.remove_at(i)
			if f.is_valid():
				w.dmg_tag = tg
				f.call()
				w.dmg_tag = ""
		else:
			i += 1
	# 지뢰 충전: 15초마다 1개 (최대 3개)
	if p.has_skill("sni_mine") or p.has_skill("mag_mine"):
		if mine_ch < mine_max():
			_mine_t += dt
			if _mine_t >= 15.0:
				_mine_t = 0.0
				mine_ch += 1
	if thrust_re > 0:
		thrust_re -= dt
		if thrust_re <= 0:
			p.cd[0] = p.skill_cd(0)
	# 소환 빌드: 최대 마나 1200 이상이면 밴시가 10초마다 비명
	banshees = banshees.filter(func(x): return is_instance_valid(x))
	if not banshees.is_empty() and p.stats.mp >= 1200:
		_scream -= dt
		if _scream <= 0:
			_scream = 10.0
			for bs in banshees:   # 밴시마다 제자리에서 비명
				if not SheetFX.shown("nec_scream_burst"):
					FX.ring(w.fx_layer, bs.position, 200, Color(0.75, 0.85, 1), 0.5, true)
				SheetFX.area(w.fx_layer, "nec_scream_burst", bs.position, 200.0, 0.6, true)
				for e in _in(bs.position, 200):
					e.stun = maxf(e.stun, 1.0)
	pets = pets.filter(func(x): return is_instance_valid(x))


## 소환 빌드 최대 소환 수: 기본 2, 최대 마나 600 이상 +1, 증강 군단 +1 (해골·밴시가 각각 따로 이만큼)
func pet_cap() -> int:
	return 2 + (1 if p.stats.mp >= 600 else 0) + (1 if A("ns_legion") > 0 else 0)


func mine_max() -> int:
	return 3 + int(V("sn_ech"))


func later(t: float, f: Callable) -> void:
	_later.append([t, f, w.dmg_tag])   # 나중에 터져도 어느 스킬 피해인지 기억해요


## 자세를 잡은 뒤(t 초) 쏘기: 피해 배율은 스킬을 쓴 순간의 것으로
func _wind(t: float, f: Callable) -> void:
	if t <= 0.0:
		f.call()
		return
	var m := _mul
	later(t, func():
		var keep := _mul
		_mul = m
		f.call()
		_mul = keep)


# ---------------------------------------------------------------- 자세에 붙는 그림
## 몸에 붙어 한 번 재생 (멀티: 다른 사람 화면에는 그 자리에)
func _on_body(n: Node2D, id: String, wd: float, life_s: float, off: Vector2, alpha := 1.0, behind := false) -> void:
	if not SheetFX.has(id):
		return
	SheetFX.attach(n, id, wd, life_s, off, alpha, behind, 0.0)
	if Net.send_ok():
		Net.fx("sheet", [id, n.position + off, wd, life_s, 0.0, 1.0, alpha, 0, SheetFX.N - 1, behind])


## 스스로 적을 찾아가는 스킬: 준비할 때부터 몸도 맞힐 적 쪽을 봐요 (전에는 몸은 마우스 쪽, 탄은 적 쪽으로 갈라졌어요). 적이 없으면 겨눈 곳 그대로
func aim_at(id: String, aim: Vector2) -> Vector2:
	var e: Enemy = null
	match id:
		"sni_aim":
			e = nearest(aim, 200)
		"nec_breath":
			e = nearest(aim, 300)
			if e == null:
				e = nearest(p.position, 500)
		"ele_chain":
			e = nearest(aim, 160)
			if e == null:
				e = nearest(p.position, 520)
		"axe_storm":
			e = nearest(p.position, 350)
	return e.position if e != null and e.position.distance_to(p.position) > 4.0 else aim


## 이어서 쏘는 동안: 서 있으면 쏘는 쪽으로 몸을 돌려요
func _turn(to: Vector2) -> void:
	if p.dead or p.sprite.moving or not p._dash.is_empty() or p.air != null:
		return
	p.face = (to - p.position).angle()
	p.sprite.face = p.face


## 저격수 Q: 총 끝에 기운이 모였다가 (시전시간 동안) 크게 터지며 나가요
const CastT := preload("res://scripts/cast_time.gd")
func _charge(dir: Vector2, t: float) -> void:
	if not SheetFX.has("sni_charge"):
		return
	var c := p.position + dir * Vector2(43, 26) + Vector2(0, -29)
	var c2 := p.position + dir * Vector2(50, 32) + Vector2(0, -29)
	var tp: Array = p.TIPS.get("me_%s_sk" % p.sprite.me_wep, [])
	if not tp.is_empty():   # 새 캐릭터: 겨눈 총구에
		var v: Array = tp[posmod(int(round(dir.angle() / (PI / 4.0))), 8)]
		c = p.position + Vector2(v[0], v[1])
		c2 = c
	SheetFX.play(w.fx_layer, "sni_charge", c, 46.0, t + 0.02, 0.0, 1.0, 1.0, 0, 5)
	later(t, func(): SheetFX.play(w.fx_layer, "sni_charge", c2, 92.0, 0.18, 0.0, 1.0, 1.0, 6, 7))


## 추적자 R: 하늘에서 내려온 빛이 활을 축복해요
func _bless() -> void:
	if SheetFX.has("trk_bless"):
		_on_body(p, "trk_bless", 100.0, 1.0, Vector2(0, -116), 0.9, true)   # 몸 뒤로: 활을 든 모습이 가려지지 않게
	else:
		SheetFX.area(w.fx_layer, "trk_focus_cast", p.position, 70.0, 0.8, false, 0.9, 1)


## 추적자 E: 걸린 적의 몸을 덩굴이 휘감아요 (적 크기에 맞춰)
func _bind(e: Enemy) -> void:
	var wd := clampf(maxf(e.sprite.top() * 1.3, e.radius * 3.0), 64.0, 210.0)
	_on_body(e, "trk_bind", wd, 1.0, Vector2(0, -wd * 0.5 + 8.0 + e.radius * 0.35))


## 바드 R: 등 뒤에 하프 날개 (뒷모습일 때는 몸 앞에)
func _wings(life_s: float) -> void:
	_on_body(p, "bard_wings", 124.0, life_s, Vector2(0, -42), 0.95, sin(p.face) > -0.3)


# ================================================================ 공통 도구
func _in(c: Vector2, r: float) -> Array:
	if casting and p.mf:
		r *= p.mf.range_k()
	var out: Array = []
	for e in w.enemies():
		if not e.dead and e.position.distance_to(c) < r + e.radius and Height.area_hits(w.dungeon, c, e.position):
			out.append(e)
	return out


func nearest(c: Vector2, r: float, skip: Array = []) -> Enemy:
	var best: Enemy = null
	var bd := r
	for e in w.enemies():
		if e.dead or e in skip or e.guarded():
			continue
		var d: float = e.position.distance_to(c)
		if d < bd and Height.area_hits(w.dungeon, c, e.position):
			bd = d
			best = e
	return best


## 스킬 치명타는 비전 마법만
func can_crit() -> bool:
	return p.pas == "resonate"


## 비전 마법의 스킬 치명타 확률: 기본 공격 치명타 확률 + 패시브 5% + 증강 '날카로운 마력' (스킬에만)
func crit_rate() -> float:
	return minf(1.0, float(p.stats.cr) + 0.05 + V("ea_crit") / 100.0)


## 스킬이 치명타로 맞을 때마다 차는 마나 (증강 '마력 순환')
func crit_mana() -> float:
	return V("ea_mana") if A("ea_mana") > 0 else 10.0


## 스킬 피해 한 번. 치명타는 '마력 공명'(비전 마법) 패시브일 때만.
func hit(e: Enemy, d: float, magic: bool, crit_ok := false, crit_d := -1.0) -> float:
	if e == null or e.dead:
		return 0.0
	d *= _mul * (1.0 + float(p.stats.get("skd", 0.0)))   # 룬 비전 공명: 스킬 피해
	var crit := false
	if crit_ok and can_crit() and randf() < crit_rate():
		crit = true
		d = (crit_d * _mul) if crit_d > 0 else d * (1.5 + float(p.stats.cdm))
		if p.pas == "resonate":
			p.mp = minf(p.stats.mp, p.mp + crit_mana())
	if p.mf:   # 신화: 학살 스택 · (비전 마법) 요정왕 확정 치명타
		var sm: Array = p.mf.skill_mod(d, crit)
		d = sm[0]
		crit = sm[1]
	_cast_hit = true
	# 신앙의 불꽃: 스킬이 적을 맞히면 1스택 (한 번 시전에 여러 번 쌓이지 않게 0.4초에 1번)
	if p.pas == "faith" and p.faith < 5 and Time.get_ticks_msec() - _faith_ms > 400:
		_faith_ms = Time.get_ticks_msec()
		p.faith += 1
		if p.faith == 5:
			say("신앙 5중첩", Color(1, 0.95, 0.6))
	if p.buff.has("slowsong"):
		e.slow = maxf(e.slow, 1.5 if A("bh_eslow") > 0 else 1.0)
		if A("bh_edmg") > 0:
			e.take_hit(_ap() * V("bh_edmg") / 100.0, true, p, false)
	var got := e.take_hit(d, magic, p, false, crit)
	aw_hit(e, d, magic, crit)
	if p.mf:
		p.mf.on_skill_hit(e, got, magic)
	return got


## 연쇄 번개 한 줄기: 번개 그림 + 맞은 자리 번쩍임 (그림이 없으면 원래 선)
func _bolt(a: Vector2, b: Vector2) -> void:
	if SheetFX.has("ele_chain_bolt"):
		SheetFX.beam(w.fx_layer, "ele_chain_bolt", a, b + Vector2(0, -20), 0.3, 64.0, 1, 6)
		SheetFX.area(w.fx_layer, "ele_chain_hit", b + Vector2(0, -20), 55.0, 0.4, false, 0.9)
		for e in _in(b, 24):   # 감전 표시 0.8초 (enemy_sprite.gd)
			e.set_meta("shock_ms", Time.get_ticks_msec() + 800)
	else:
		FX.line(w.fx_layer, a, b, Color(0.7, 0.85, 1), 3, 0.3, true)


## art: 같이 나오는 새 그림 이름. 그림이 범위를 보여 주니 예전 원은 그리지 않아요 (그림이 없거나 꺼져 있으면 원)
func aoe(c: Vector2, r: float, d: float, magic: bool, col: Color, crit_ok := false, art := "") -> Array:
	var got := _in(c, r)
	for e in got:
		hit(e, d, magic, crit_ok)
	if not SheetFX.shown(art):
		FX.ring(w.fx_layer, c, r, col, 0.4, true)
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


## 폭발탄이 터지는 순간: 직접 맞은 적(on)은 이미 다 맞았으니 빼고, 주변은 50%
func _shell_boom(c: Vector2, r: float, d: float, on: Enemy) -> void:
	for e in _in(c, r):
		if e != on:
			hit(e, d * 0.4, false)
	Sfx.play("explosion_small", c)
	if not SheetFX.shown("gun_cannon_hit"):
		FX.ring(w.fx_layer, c, r, Color(1, 0.6, 0.3), 0.4, true)
	SheetFX.area(w.fx_layer, "gun_cannon_hit", c + Vector2(0, -16), r, 0.5)
	w.shake(4)
	if A("gc_qburn") > 0:   # 불붙은 자리: 0.5초마다 6번
		var tick := d * 0.040 * _mul
		var z := _zone(c, r, 3.05, 0.5, Color(1, 0.5, 0.2), func(hs):
			for e in hs:
				e.take_hit(tick, false, p, false))
		z._next = 0.5
		later(0.3, func(): SheetFX.area(w.fx_layer, "ele_meteor_area", c, r, 2.7, false, 0.6, 1))


## 탄막 한 번 (0.125초마다): 반경 안의 모든 적을 때리고, 맞은 적마다 평타 적중 효과(증강·신화·핵심 룬·생명력 흡수)도 나와요. 치명타는 없어요
func _barrage(d: float, r: float, n: int) -> void:
	if p.dead:
		return
	var got := _in(p.position, r)
	got.shuffle()
	if n % 4 == 0:
		FX.ring(w.fx_layer, p.position, r, Color(1, 0.8, 0.4, 0.6), 0.45, true)
	for j in 3:   # 보이는 총알 (피해는 아래에서 한꺼번에): 적이 있으면 적에게, 없으면 빙 둘러
		var a := TAU * (n * 0.137 + j / 3.0)
		var far := r
		if j < got.size():
			var v: Vector2 = got[j].position - p.position
			a = v.angle()
			far = maxf(40.0, v.length())
		var hs: bool = Net.hush
		Net.hush = true
		var pr: Projectile = p._shoot(a, 0.0, false, "bullet", 1400.0)
		Net.hush = hs
		pr.visual = true
		pr.max_dist = far
		if Net.send_ok():
			Net.proj(pr)
	if p.mf:
		p.mf.hold = true
	for e in got:
		if not is_instance_valid(e) or e.dead:
			continue
		e.last_crit = false
		var fl: float = e._flinch
		var pu: Vector2 = e._push
		p.lifesteal(_late_hit(e, d, false))
		on_basic_hit(e, d, (e.position - p.position).angle(), false)
		if n % 8 != 0 and is_instance_valid(e):   # 움찔·밀림은 1초에 한 번만 (초당 8번이면 적이 다가오지 못해요)
			e._flinch = fl
			e._push = pu
	if p.mf:
		p.mf.release()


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
	while v.length() > 10 and not w.can_land(dst):
		v *= 0.85
		dst = from + v
	return dst


func teleport(to: Vector2) -> void:
	if w.can_land(to):
		p.position = to
		p.reset_physics_interpolation()


func heal(v: float) -> void:
	v *= p.res_mul() * (1.0 + float(p.stats.get("healp", 0.0)))   # 룬 치유의 손길
	if shadow:
		v *= shk
	if p.mf:
		p.mf.on_healed()
	if p.buff.has("curse"):   # 회복 감소 (저주술사)
		v *= 0.5
	p.hp = minf(p.stats.hp, p.hp + v)
	FX.text_at(w.fx_layer, p.position + Vector2(0, -62), "+%d" % int(v), Color(0.5, 1, 0.6), 14)


func add_shield(v: float, dur: float = Game.SH_DUR) -> void:
	v *= p.res_mul() * (1.0 + float(p.stats.get("shp", 0.0)))   # 룬 수호의 손길
	if shadow:
		v *= shk
	Game.shield_add(p, v, dur)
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
	var os = w.get("others")   # 멀티: 다른 사람도 아군 (회복·보호막은 그 사람에게 보내요)
	if os != null:
		for g in os.values():
			if is_instance_valid(g) and g.visible and not g.dead and g.position.distance_to(p.position) <= r:
				out.append(g)
	return out


## 멀티: 체력 비율이 가장 낮은 다른 사람 (용병·나 빼고). 없으면 null
func _lowest_person() -> Node2D:
	var best: Node2D = null
	var bf := 2.0
	var os = w.get("others")
	if os == null:
		return null
	for g in os.values():
		if is_instance_valid(g) and g.visible and not g.dead:
			var fr: float = g.hp / float(g.stats.hp)
			if fr < bf:
				bf = fr
				best = g
	return best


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
		if shadow:
			v *= shk
		if p.mf:
			p.mf.on_support(a)
		a.heal_by(v * p.res_mul() * (1.0 + float(p.stats.get("healp", 0.0))))


## 아군 마나 채우기 (나 · 용병 · 멀티의 다른 사람)
func mana_ally(a: Node2D, v: float) -> void:
	if a == p:
		p.mp = minf(p.stats.mp, p.mp + v)
		FX.text_at(w.fx_layer, p.position + Vector2(0, -78), "마나 +%d" % maxi(1, roundi(v)), Color(0.5, 0.75, 1), 13)
	else:
		a.add_mana(v)


func shield_ally(a: Node2D, v: float) -> void:
	if a == p:
		add_shield(v)
	else:
		if shadow:
			v *= shk
		if p.mf:
			p.mf.on_support(a)
		a.add_shield(v * p.res_mul() * (1.0 + float(p.stats.get("shp", 0.0))))


## 활력의 선율 공격 속도 (증강까지): 다른 사람에게 보낼 때 함께 보내요
func _vigor_as() -> float:
	return V("bh_qas") / 100.0 if A("bh_qas") > 0 else 0.25


## 아군에게 버프 주기: 나·용병은 바로, 멀티의 다른 사람에게는 그 사람 컴퓨터로 보내요 (amt = 세기, 0이면 기본값)
func buff_ally(a: Node2D, k: String, t: float, amt := 0.0) -> void:
	if a is Ghost:
		a.give_buff(k, t, amt)
	else:
		a.buff[k] = maxf(float(a.buff.get(k, 0.0)), t)


## 마나 재생 배율: 살아 있는 조화 바드가 파티(나·용병·멀티의 다른 사람)에 있으면 모두 1.5배. 바드가 여럿이어도 한 번만
func song_mr() -> float:
	if p.pas == "resonance" and not p.dead:
		return 1.0 + SONG_MR
	for m in mercs():
		if m.h == "bard" and str(m.bdef().get("id", "")) == "harm":
			return 1.0 + SONG_MR
	var os = w.get("others")
	if os != null:
		for g in os.values():
			if is_instance_valid(g) and g.visible and not g.dead and g.hero == "bard" and g.bid == "harm":
				return 1.0 + SONG_MR
	return 1.0


## 나와 가장 가까운 아군 (용병 · 멀티의 다른 사람, 소환수 빼고). 없으면 null
func nearest_ally() -> Node2D:
	var best: Node2D = null
	var bd := 1e9
	for a in allies(99999, false):
		var d: float = a.position.distance_to(p.position)
		if d < bd:
			bd = d
			best = a
	return best


func say(s: String, c := Color(1, 0.95, 0.8)) -> void:
	FX.text_at(w.fx_layer, p.position + Vector2(0, -66), s, c, 14)


## 증강 레벨·숫자 (짧게)
func A(id: String) -> int:
	return Game.al(id)


func V(id: String, i := 0) -> float:
	return Game.av(id, i)


## 평타가 적을 맞힐 때 (근접은 바로, 원거리는 투사체가 닿을 때) — 평타 증강
## crit_ok=false: 여기서 나오는 추가 피해도 치명타가 없어요 (탄막)
func on_basic_hit(e: Enemy, d: float, a: float, crit_ok := true) -> void:
	if p.mf:
		p.mf.on_basic(e)
	if e == null or not is_instance_valid(e):
		return
	var was_crit := e.last_crit   # 아래의 추가 피해들이 last_crit 를 지우기 전에
	var c := e.position
	_core_basic(e, d)
	aw_basic(e, d)
	if p.buff.has("volley"):   # 속사 궁수: 집중 사격 중 기본 공격도 사냥꾼의 표식
		trk_mark(e)
	# 검투사
	if A("gl_aoe") > 0 and randf() < V("gl_aoe") / 100.0:
		for x in _in(c, 100):
			if x != e:
				x.take_hit(d * 0.6, false, p, false)
		FX.ring(w.fx_layer, c, 100, Color(1, 0.85, 0.6), 0.3)
	if A("gl_wave") > 0 and randf() < V("gl_wave") / 100.0:
		var pr := shoot(a, d * 0.8, false, "glad_wave" if SheetFX.has("glad_wave_proj") else "", 900, 500, 99, 18)
		pr.col = Color(0.9, 0.95, 1)
		pr.scale_k = 0.95   # 초승달 칼날은 조금 크게
	if A("du_twin") > 0 and randf() < V("du_twin") / 100.0 and not e.dead:
		later(0.1, func():
			if is_instance_valid(e) and not e.dead:
				e.take_hit(d * 0.5, false, p, crit_ok)
				FX.slash(w.fx_layer, e.position + Vector2(0, -14), a + 1.2, 24, Color(0.9, 0.95, 1)))
	if A("du_bleed") > 0 and not e.dead:
		e.bleed(_ad() * V("du_bleed") / 100.0, 3.0)
	if p.gale_c > 0 and p.buff.has("gale") and p.cd[0] > 0.0 and thrust_re <= 0.0:   # 칼바람 하나를 써서 섬광 찌르기를 앞당겨요 (이미 쓸 수 있으면 아껴 둬요)
		p.gale_c -= 1
		p.cd[0] = maxf(0.0, p.cd[0] - GALE_CUT)
	# 성기사
	if A("pl_ah") > 0 and randf() < 0.3:
		var lo := lowest_ally(false)
		if lo:
			heal_ally(lo, 5 + 0.3 * _ap())
	if A("pl_as") > 0 and randf() < 0.3:
		var lo := lowest_ally(false)
		if lo:
			shield_ally(lo, 3 + lo.stats.hp * 0.05)
	if p.pas == "oath":   # 수호 서약: 성기사 자신을 뺀 모든 아군 (용병·다른 플레이어, 소환수 제외)
		var gv := oath_give(p.stats)
		for al in allies(99999, false):
			mana_ally(al, gv[0])
			heal_ally(al, gv[1])
	if A("pm_ah") > 0 and randf() < V("pm_ah") / 100.0:
		heal(p.stats.hp * 0.03)
	if A("pm_asl") > 0 and not e.dead:
		e.slow = maxf(e.slow, 1.0)
	# 바바리안
	if A("br_as") > 0 and randf() < V("br_as") / 100.0:
		p.br_as_n = mini(5, p.br_as_n + 1) if p.buff.has("br_as") else 1
		p.buff["br_as"] = 2.0
	if A("br_wcd") > 0 and randf() < 0.25:
		p.cd[1] = maxf(0.0, p.cd[1] - V("br_wcd"))
	# 성직자
	if A("ph_atk") > 0 and randf() < V("ph_atk") / 100.0:
		heal(p.stats.hp * 0.03)
	if A("ph_amana") > 0:   # 성스러운 기도: 나·용병·다른 플레이어 모두 (거리 상관없이)
		for al in allies(99999):
			mana_ally(al, V("ph_amana"))
	if A("pj_atk") > 0 and randf() < V("pj_atk") / 100.0:
		FX.beam(w.fx_layer, c, Color(1, 0.95, 0.6), 14)
		for x in _in(c, 50):
			x.take_hit(2 + 0.3 * _ap(), true, p, false)
	if A("pj_burn") > 0 and not e.dead:
		e.bleed(_ap() * V("pj_burn") / 100.0, 2.0)
	# 강령술사
	if A("nm_atk") > 0:
		p.mp = minf(p.stats.mp, p.mp + V("nm_atk"))
	if A("nm_curse") > 0 and not e.dead:
		e.mvuln = maxf(e.mvuln, V("nm_curse") / 100.0)
		e.mvuln_t = 2.0
	if A("ns_cmd") > 0:
		p.buff["cmd"] = 3.0
		cmd_target = e
	if A("ns_atk") > 0 and randf() < V("ns_atk") / 100.0:
		var pr := shoot(a, 0.4 * _ap(), true, "arrow", 800, 500, 0, 8)
		pr.home = e
	# 원소술사
	if A("ee_atk") > 0 and randf() < V("ee_atk") / 100.0:
		for x in _in(c, 60):
			x.take_hit(0.4 * _ap(), true, p, false)
		FX.ring(w.fx_layer, c, 60, Color(1, 0.55, 0.2), 0.3)
	if A("ee_acool") > 0:
		p.cd[0] = maxf(0.0, p.cd[0] - V("ee_acool"))
	if A("ea_atk") > 0 and not e.dead:
		e.take_hit((_ad() + _ap()) * V("ea_atk") / 100.0, true, p, false)
	if A("ea_acrit") > 0 and was_crit:
		p.cd[0] = maxf(0.0, p.cd[0] - 1.0)
	# 건슬링거
	if A("gn_ric") > 0 and randf() < V("gn_ric") / 100.0:
		var nx := nearest(c, 250, [e])
		if nx:
			FX.line(w.fx_layer, c + Vector2(0, -16), nx.position + Vector2(0, -16), Color(1, 0.85, 0.5), 2, 0.15)
			nx.take_hit(d * 0.5, false, p, crit_ok)
	# 바드
	if A("bh_atk") > 0 and randf() < V("bh_atk") / 100.0 and p.pas == "resonance":
		p.res_n = mini(res_cap(), p.res_n + 1)
		p.buff["res"] = 10.0
	if A("bh_amp") > 0:
		p.mp = minf(p.stats.mp, p.mp + V("bh_amp"))
	if A("bd_atk") > 0 and not e.dead:
		add_dis(e)
	if A("bd_aslow") > 0 and not e.dead:
		e.slow = maxf(e.slow, 1.0)
	# 느림의 선율 중 추가 마법 피해
	if p.buff.has("slowsong") and A("bh_edmg") > 0 and not e.dead:
		e.take_hit(_ap() * V("bh_edmg") / 100.0, true, p, false)


func _ad() -> float:
	return float(p.stats.ad)


func _ap() -> float:
	return float(p.stats.ap)


# ================================================================ 시전
func cast(i: int, aim: Vector2) -> void:
	var k: Dictionary = p.skill_def(i)
	var id := str(k.id)
	var sh_k := shk if shadow else 1.0   # 그림자 세계수: 이 스킬에서 나오는 피해는 모두 40% (나중에 터지는 것도)
	var d := p.skill_dmg(i) * sh_k
	_cur_i = i
	_cur_aim = aim
	var a := (aim - p.position).angle()
	var dir := Vector2.from_angle(a)
	_mul = 1.0
	_cast_hit = false
	# 원소 순환: 직전과 다른 원소 +15%, 화염 → 서리 → 번개 순서면 +30%
	if p.pas == "cycle" and k.has("el"):
		var el := str(k.el)
		if _el != "" and el != _el:
			var tune := (V("ee_tune") - 15.0) / 100.0 if A("ee_tune") > 0 else 0.0
			_mul *= (1.30 if (_el2 == "fire" and _el == "frost" and el == "bolt") else 1.15) + tune
			if A("ee_mana") > 0:
				p.mp = minf(p.stats.mp, p.mp + V("ee_mana"))
		_el2 = _el
		_el = el
	var faith_boom := p.pas == "faith" and p.faith >= faith_cap()
	match id:
		# ------------------------------------------------ 검투사 · 대검
		"glad_spin":
			_glad_spin(d, _mul, [_glad_more(), 0])
		"glad_iron":
			p.buff["iron"] = 3.0 + V("gl_wd")
			FX.ring(w.fx_layer, p.position, 50, Color(0.75, 0.8, 0.9), 0.5)
			SheetFX.attach(p, "glad_iron", 150.0, 3.0 + V("gl_wd"), Vector2(0, -20), 0.75)   # 몸을 두른 방패 고리
			say("강철 의지", Color(0.8, 0.85, 1))
		"glad_charge":
			var er := 130.0 * (1.0 + V("gl_ea") / 100.0)
			var cdist := 230.0 * (1.3 if A("gl_er") > 0 else 1.0)
			dash(dir, cdist, 900, d, {"stun": 0.0, "end": func():
				SheetFX.area(w.fx_layer, "glad_charge_land", p.position, er, 0.45, true, 0.9)
				for e in aoe(p.position, er, d, false, Color(1, 0.8, 0.5), false, "glad_charge_land"):
					if A("gl_es") > 0:
						e.stun = maxf(e.stun, 1.0)})
			SheetFX.run(w.fx_layer, "glad_charge_dash", p.position + Vector2(0, -30), dir.angle(), cdist, 900.0, 80.0, p)
		"glad_slam":
			var wind := CastT.time(p, "glad_slam")   # 공격 속도가 빠르면 짧아져요
			p.sprite.slam = wind
			FX.ring(w.fx_layer, p.position, 320, Color(1, 0.6, 0.3, 0.5), wind, true)
			later(wind, func():
				p.sprite.land_now()
				SheetFX.area(w.fx_layer, "glad_slam", p.position, 320.0, 0.6, true, 0.85)
				p.heavy = true
				for e in aoe(p.position, 320, d, false, Color(1, 0.6, 0.3), false, "glad_slam"):
					e.stun = maxf(e.stun, 1.0)
				p.heavy = false
				FX.burst(w.fx_layer, p.position, Color(0.6, 0.45, 0.3), 30, 260)
				w.shake(8))
		# ------------------------------------------------ 검투사 · 쌍검
		"dual_thrust":
			var again := thrust_re > 0
			thrust_re = 0.0
			thrust_n = thrust_n + 1 if again else 0
			var max_re := (2 if A("du_q2") > 0 else 1) + _glad_more()   # 각성 룬 투기장의 함성: 다시 쓸 수 있는 횟수 +
			if not again:
				_gl_add = 0
			dash(dir, 250, 1300, d, {"end": func():
				SheetFX.area(w.fx_layer, "dual_thrust_land", p.position, 60.0, 0.35, false, 0.9, 1)
				if _gl_add < GLAD_KILL and p._dash_fell > 0 and Meta.awk2("c_glad"):   # Lv : 2 처치하면 한 번 더
					_gl_add += 1
				if thrust_n < max_re + _gl_add and p._dash_hits > 0:
					p.cd[0] = 0.0
					thrust_re = 3.0
					_recast_mark()
					say("한 번 더!", Color(1, 0.9, 0.5))})
			SheetFX.run(w.fx_layer, "dual_thrust", p.position + Vector2(0, -30), dir.angle(), 250.0, 1300.0, 70.0, p)
			SheetFX.dual(w.fx_layer, [1, 3, 2][clampi(p.sprite._nq, 0, 2)], p.position + dir.normalized() * 60.0 + Vector2(0, -24), a, 1.15)   # 1 교차 · 2 양쪽으로 풀기 · 3 사선 (자세와 같게)
		"dual_evade":
			dash(dir, 170, 1200, 0.0, {"inv": true, "end": func(): SheetFX.area(w.fx_layer, "dual_evade_land", p.position, 55.0, 0.35, false, 0.9, 1)})   # 구르기류: 마우스(방향키면 나아가던) 방향으로
			SheetFX.run(w.fx_layer, "dual_evade_dash", p.position + Vector2(0, -30), dir.angle(), 170.0, 1200.0, 60.0, p)
			p.buff["inv"] = 0.5
			p.buff["crit_next"] = 99.0
			p.crit_n = int(V("du_wcrit")) if A("du_wcrit") > 0 else 2
			if A("du_wms") > 0:
				p.buff["wms"] = 1.5
			say("잔상", Color(0.8, 0.9, 1))
		"dual_dance":
			_dance(int(k.get("hits", 3)) + (1 if A("du_e4") > 0 else 0), 0.15, 350, d)
		"dual_storm":
			var sh := int(k.get("hits", 8)) + (3 if A("du_rlong") > 0 else 0) - (3 if A("du_rshort") > 0 else 0)
			p.buff["inv"] = 2.6 * sh / 8.0
			for c in [0, 2]:   # 궁극기를 쓰면 섬광 찌르기와 칼춤이 조금 앞당겨져요
				p.cd[c] = maxf(0.0, p.cd[c] - GALE_CUT)
			SheetFX.area(w.fx_layer, "dual_storm_burst", p.position, 300.0, 0.5, true, 0.85)
			_dance(sh, 2.5 / 8.0, 300, d, 70.0)
		# ------------------------------------------------ 추적자
		"trk_rain":
			var c := clamp_to(p.position, aim, 600)
			var z := _zone(c, 150, 1.3, 0.25, Color(1, 0.9, 0.6), Callable())
			SheetFX.area(w.fx_layer, "trk_rain_area", c, 150.0, 1.3, true, 0.85)
			z.on_tick = func(_h):
				if A("tr_qas") > 0 and p.position.distance_to(c) < 150:
					p.buff["rainas"] = 0.4
			var m := _mul
			for n in 4:
				later(0.3 * n + 0.1, func():
					for e in _in(c, 150):
						e.take_hit(d * m, false, p, false)
						if A("tr_qsl") > 0:   # 레벨마다 20 / 30 / 40%
							e.slow_by(V("tr_qsl") / 100.0, 1.0)
						if A("tr_qar") > 0:
							e.shred(V("tr_qar"), 4.0)
					var hp2 := c + Vector2(randf_range(-80, 80), randf_range(-50, 50))
					if SheetFX.has("trk_rain_hit"):
						SheetFX.area(w.fx_layer, "trk_rain_hit", hp2 + Vector2(0, -20), 45.0, 0.35, false, 0.9, 0)
					else:
						FX.burst(w.fx_layer, hp2, Color(1, 0.9, 0.6), 6, 90))
		"trk_pierce":
			var dm := d
			var quick: bool = p.buff.has("focus")   # 집중 사격 중에는 모으지 않고 바로 쏴요
			if quick:
				p.cd[1] = p.skill_cd(1) * 0.05
				p.mp += float(k.mp)
				dm *= 1.0 + float(p.stats.ha)
			_wind(0.0, func():
				var pr := shoot(a, dm, false, "trk_pierce" if SheetFX.has("trk_pierce_proj") else "arrow", 950, 850, 99, 12.0 * (1.8 if A("ts_wwide") > 0 else 1.0))
				pr.scale_k = 1.0
				pr.hit_fx = "trk_pierce_hit"
				pr.hit_fx_r = 40.0
				if p.pas == "mark":
					var mv := V("ts_mark") / 100.0 if A("ts_mark") > 0 else 0.10
					var mt := V("ts_markd") if A("ts_markd") > 0 else 4.0
					pr.on_hit = func(e):
						e.vuln = maxf(e.vuln, mv)
						e.vuln_t = mt
						trk_mark(e)
				else:
					pr.on_hit = trk_mark
				if xv() > 0.0:
					var h0 := pr.on_hit
					pr.on_hit = func(e):
						h0.call(e)
						aw_rain(e.position, sh_k)
				if A("ts_wsplit") > 0:
					pr.on_end = func(at: Vector2):
						for s in [-1, 1]:
							var p2 := _shoot_from(at, a + s * 0.35, dm * 0.5, false, 380)
							p2.spr = "arrow")
		"trk_snare":
			var c := clamp_to(p.position, aim, 500)
			SheetFX.area(w.fx_layer, "trk_snare_area", c, 140.0, 0.6, true, 0.9)
			for e in aoe(c, 140, d, true, Color(0.6, 1, 0.6), false, "trk_snare_area"):
				e.stun = maxf(e.stun, 1.0)
				_bind(e)
			var tick := d * 0.1 * _mul
			var zl := 4.0
			if A("tr_ez") > 0:
				tick = d * V("tr_ez") / 100.0 * 0.5 * _mul
				zl = 3.0
			if A("tr_eb") > 0:
				zl = 2.0
			_zone(c, 140, zl, 0.5, Color(0.5, 0.9, 0.5), func(hs):
				for e in hs:
					e.take_hit(tick, true, p, false))
			later(0.5, func(): SheetFX.area(w.fx_layer, "trk_thorn_area", c, 140.0, maxf(0.5, zl - 0.5), true, 0.75))
		"trk_focus":
			p.buff["focus"] = 6.0 + V("ts_rd")
			_bless()
			say("집중 사격")
		"trk_roll":
			SheetFX.area(w.fx_layer, "trk_roll_land", p.position, 55.0, 0.4, false, 0.9, 1)
			SheetFX.attach(p, "trk_roll_shield", 120.0, 0.45, Vector2(0, -30), 0.8)
			dash(dir, 170, 900, 0.0, {"inv": true})
			p.buff["extra_shot"] = 3.0
			if A("tr_wst") > 0 and p.buff.has("volley"):
				p.buff["cloak"] = 1.0
				say("은신", Color(0.7, 0.8, 0.9))
		"trk_volley":
			p.buff["volley"] = 6.0
			_bless()
			SheetFX.attach(p, "trk_volley", 125.0, 6.0, Vector2(0, -30), 0.7)
			say("집중 사격")
		# ------------------------------------------------ 저격수
		"sni_aim":
			var n := 1 + int(float(p.stats.cr) / 0.25)
			if A("sn_qcr") > 0 and randf() < V("sn_qcr") / 100.0:   # 약점 포착: 한 발 더
				n += 1
			d *= 1.0 + V("sn_qcd") / 100.0   # 관통 탄두
			var thru := 0
			var fell := [not (p.buff.has("aw_shot") and not shadow and Meta.awk2("c_xrifle"))]   # Lv : 2 강화된 사격으로 처치: 한 번 쏠 때 한 번만
			if p.buff.has("aw_shot") and not shadow:   # 각성 룬 그늘 속 한 발
				p.buff.erase("aw_shot")
				d *= 1.0 + xv()
				thru = 99
			var e0 := nearest(aim, 200)
			for s in n:
				later(0.12 * s, func():
					var aa := a if e0 == null or e0.dead else (e0.position - p.position).angle()
					_turn(p.position + Vector2.from_angle(aa) * 50.0)
					var dd := d * p.range_mul(e0)
					var pr := shoot(aa, dd, false, "sni_aim" if SheetFX.has("sni_aim_proj") else "bullet", 1300, 900, thru, 10)
					pr.scale_k = 1.4 if thru > 0 else 1.0
					if not fell[0]:
						var h0 := pr.hit_fn
						pr.hit_fn = func(e):
							var got = h0.call(e)
							if not fell[0] and _fell(e):
								fell[0] = true
								p.cd[1] *= 0.5
								say("그늘로", Color(0.7, 0.8, 0.9))
							return got
					pr.hit_fx = "sni_aim_hit"
					pr.hit_fx_r = 40.0)
			w.shake(3)
		"sni_cloak":
			p.buff["cloak"] = 2.0 + V("sn_wd")
			SheetFX.attach(p, "sni_cloak", 120.0, 2.0 + V("sn_wd"), Vector2(0, -30), 0.75)
			p.target = null
			say("은폐", Color(0.7, 0.8, 0.9))
		"sni_mine", "mag_mine":
			_mine(clamp_to(p.position, aim, 650), d)
			if not shadow:
				mine_ch -= 1
			p.cd[i] = 1.0 if mine_ch > 0 else 15.0 - _mine_t
		"sni_bomb":
			p.buff["bomb"] = 6.0 + V("sn_rd")
			for n in 12 + int(V("sn_rd") * 2):
				later(0.5 * n, func():
					var e := nearest(p.position, 450)
					if e == null:
						return
					var c: Vector2 = e.position + Vector2(randf_range(-30, 30), randf_range(-20, 20))
					if SheetFX.has("sni_bomb_proj"):   # 하늘에서 비스듬히 떨어지는 폭탄 → 0.2초 뒤 터짐
						var from := c - Vector2(0.45, 1.0).normalized() * 360.0
						SheetFX.fly(w.fx_layer, "sni_bomb_proj", from, c + Vector2(0, -20), 0.2, 70.0, (c - from).angle())
						later(0.2, func():
							SheetFX.area(w.fx_layer, "sni_bomb_hit", c, 80.0, 0.45)
							aoe(c, 80, d, bool(k.get("magic", 0)), Color(1, 0.6, 0.3), false, "sni_bomb_hit"))
					else:
						FX.beam(w.fx_layer, c, Color(1, 0.7, 0.3), 18)
						aoe(c, 80, d, bool(k.get("magic", 0)), Color(1, 0.6, 0.3)))
		"mag_bullet":
			_wind(0.0, func():
				var pr := shoot(a, d, true, "mag_bullet" if SheetFX.has("mag_bullet_proj") else "bullet", 1100, 800, 99, 12)
				pr.col = Color(0.5, 0.85, 1)
				pr.hit_fx = "mag_bullet_hit"
				pr.hit_fx_r = 38.0
				var first := [true]
				pr.on_hit = func(e):
					if e.marked <= 0.0:
						SheetFX.area(w.fx_layer, "mag_bullet_mark", e.position, 40.0, 0.6, true, 0.9)
					e.marked = 4.0
					if A("sm_mark") > 0:
						e.vuln = maxf(e.vuln, V("sm_mark") / 100.0)
						e.vuln_t = 4.0
					if A("sm_split") > 0 and first[0]:
						first[0] = false
						var nn := int(V("sm_split"))
						for s in nn:
							var p2 := _shoot_from(e.position, a + deg_to_rad(-40.0 + 80.0 * s / maxf(1, nn - 1)), d * 0.4, true, 320)
							p2.col = Color(0.5, 0.85, 1)
							p2._hit = [e])
		"mag_turret":
			var tl: Array = (shadow_turrets if shadow else turrets).filter(func(x): return is_instance_valid(x))
			if tl.size() >= (2 if A("sm_twin") > 0 else 1):
				tl[0].queue_free()
				tl.remove_at(0)
			turret = _summon("turret", clamp_to(p.position, aim, 300))
			turret.from = p.position + Vector2(0, -44)   # 접힌 상자를 던지면 날아가서 펴져요
			tl.append(turret)
			turret.still = true
			turret.life = V("sm_tlife") if A("sm_tlife") > 0 else 10.0
			turret.rate = 2.0 * (1.0 + V("sm_tas") / 100.0)
			turret.rng = 450
			turret.col = Color(0.5, 0.85, 1)
			turret.label = "포탑"
			var b := float(k.b)
			var sc := float(k.sc)
			turret.dmg_fn = func(): return (b + sc * _ap()) * (1.0 + Meta.rune_v("petp"))   # 일반 룬 망자의 사슬
			if xv() > 0.0:   # 각성 룬 전류 포탑
				turret.on_shot = func(e):
					if e.marked > 0.0:
						aw_blast(e.position, 90.0, _ap() * xv() * sh_k, true, Color(0.5, 0.85, 1), "sni_overcharge_hit")
						if Meta.awk2("c_xmag"):   # Lv : 2 가까운 적 2명에게 더 이어져요
							var from: Vector2 = e.position
							for o in near_list(from, 260, 3).filter(func(x): return x != e).slice(0, 2):
								FX.line(w.fx_layer, from + Vector2(0, -24), o.position + Vector2(0, -24), Color(0.5, 0.85, 1), 3, 0.25, true)
								o.take_hit(_ap() * xv() * sh_k * 0.5, true, p, false)
			if shadow:
				_weaken(turret)
				shadow_turrets = tl
			else:
				turrets = tl
		"mag_carpet":
			var hits := int(k.get("hits", 8)) + (3 if A("sm_long") > 0 else 0)
			var cr := 90.0 * (1.0 + V("sm_wide") / 100.0)
			var cmag := bool(k.get("magic", 0))   # 정밀 총열 융단 폭격은 공격력 기반 물리 피해
			for n in hits:
				later(0.15 * n, func():
					var c := p.position + dir * (90.0 * (n + 1))
					if SheetFX.has("mag_carpet"):
						SheetFX.area(w.fx_layer, "mag_carpet", c, cr, 0.5)
					else:
						FX.beam(w.fx_layer, c, Color(0.55, 0.85, 1) if cmag else Color(1, 0.8, 0.5), 22)
					aoe(c, cr, d, cmag, Color(1, 0.75, 0.45) if not cmag else Color(0.5, 0.8, 1), false, "mag_carpet")
					w.shake(2))
		# ------------------------------------------------ 성직자
		"pri_heal":
			var lo := lowest_ally()
			var hv: float = 30.0 + _ap() * 0.8   # 은하의 마력: 30 + 주문력 80%
			var over: float = maxf(0.0, lo.hp + hv * p.res_mul() - lo.stats.hp)
			heal_ally(lo, hv)
			aw_star(lo, hv)
			if A("ph_over") > 0 and over > 0:   # 넘친 회복량은 보호막으로
				shield_ally(lo, over / p.res_mul())
			if lo is Node2D and SheetFX.has("pri_heal"):
				SheetFX.attach(lo, "pri_heal", 120.0, 0.8, Vector2(0, -30), 0.85)
			else:
				FX.ring(w.fx_layer, lo.position, 40, Color(1, 0.95, 0.6), 0.5)
			var mv: float = p.stats.mp * PRI_MP * (1.0 + (V("ph_qmp") / 100.0 if A("ph_qmp") > 0 else 0.0))
			if _echo:   # 빛의 메아리로 한 번 더: 마나도 절반
				mv *= shk
			for al in allies(99999):   # 파티 전체 (거리 상관없이)
				mana_ally(al, mv)
		"pri_shield":
			for al in allies(320):
				shield_ally(al, (20.0 + _ap()) * (1.0 + V("ph_wsh") / 100.0))   # 마법공학 방어막: 20 + 주문력 100%
				if al is Node2D:
					SheetFX.attach(al, "pri_shield", 120.0, 2.0, Vector2(0, -30), 0.7)
		"pri_save":
			for al in allies(99999):
				buff_ally(al, "inv", 1.0)
				heal_ally(al, al.stats.hp)
				if al is Node2D:
					SheetFX.attach(al, "pri_save_shield", 120.0, 1.0, Vector2(0, -30), 0.7)
					SheetFX.attach(al, "pri_save_heal", 120.0, 0.8, Vector2(0, -30), 0.8)
			if SheetFX.has("pri_save_cast"):
				SheetFX.area(w.fx_layer, "pri_save_cast", p.position, 90.0, 0.8, true, 0.9)
			else:
				FX.ring(w.fx_layer, p.position, 90, Color(1, 0.95, 0.6), 0.6)
			if A("ph_ezone") > 0:
				aoe(p.position, 200, (3 + _ap() * V("ph_ezone") / 100.0) * sh_k, true, Color(1, 0.95, 0.6))
		"pri_pray":
			p.buff["inv"] = 3.0 + (1.0 if A("ph_rinv") > 0 else 0.0)
			heal(p.stats.hp)
			if SheetFX.has("pri_pray_cast"):
				SheetFX.area(w.fx_layer, "pri_pray_cast", p.position, 80.0, 0.9, false, 0.9, 1)
				SheetFX.attach(p, "pri_pray_heal", 120.0, 3.0 + (1.0 if A("ph_rinv") > 0 else 0.0), Vector2(0, -30), 0.7)
			else:
				FX.beam(w.fx_layer, p.position, Color(1, 0.95, 0.7), 40)
		"jdg_spear":
			var sp := "jdg_spear" if SheetFX.has("jdg_spear_proj") else ""
			var pr := shoot(a, d, true, sp, 1000, 650, 99, 12)
			pr.col = Color(1, 0.95, 0.6)
			pr.hit_fx = "jdg_spear_hit"
			pr.hit_fx_r = 40.0
			if A("pj_split") > 0:
				pr.on_end = func(at: Vector2):
					for s in [-1, 0, 1]:
						var p2 := _shoot_from(at, a + s * 0.5, d * 0.4, true, 300)
						p2.col = Color(1, 0.95, 0.6)
						p2.spr = sp
		"jdg_brand":
			var c := clamp_to(p.position, aim, 500)
			var br := 140.0 * (1.0 + V("pj_wide") / 100.0)
			_brand(c, br, 3.0, d * 0.5 * _mul)
			_cast_hit = not _in(c, br).is_empty()
		"jdg_purge":
			var got := aoe(p.position, 180, d, true, Color(1, 0.95, 0.6), false, "jdg_purge")
			SheetFX.area(w.fx_layer, "jdg_purge", p.position, 180.0, 0.5, true, 0.9)
			if got.size() > 0:
				heal(p.stats.hp * (V("pj_heal") / 100.0 if A("pj_heal") > 0 else 0.03) * got.size() / p.res_mul())
			if A("pj_estun") > 0:
				for e in got:
					e.stun = maxf(e.stun, 0.6)
		"jdg_wrath":
			var hits := int(k.get("hits", 10)) + (4 if A("pj_more") > 0 else 0)
			var wr := 100.0 if A("pj_big") > 0 else 60.0
			for n in hits:
				later(0.2 * n, func():
					var e := nearest(p.position, 400)
					var c: Vector2 = (e.position if e else p.position + Vector2(randf_range(-200, 200), randf_range(-120, 120)))
					if SheetFX.has("jdg_wrath"):
						SheetFX.area(w.fx_layer, "jdg_wrath", c, wr, 0.5, false, 0.9, 1)
					else:
						FX.beam(w.fx_layer, c, Color(1, 0.95, 0.6), 24)
					aoe(c, wr, d, true, Color(1, 0.95, 0.6), false, "jdg_wrath"))
		# ------------------------------------------------ 강령술사
		"nec_breath":
			var e0 := nearest(aim, 300)
			if e0 == null:
				e0 = nearest(p.position, 500)
			var pr := shoot(a if e0 == null else (e0.position - p.position).angle(), d * 0.2, true, "nec_breath" if SheetFX.has("nec_breath_proj") else "dorb", 520, 700, 0, 12)
			pr.home = e0
			pr.hit_fx = "nec_breath_hit"
			pr.hit_fx_r = 48.0
			pr.on_hit = _breath_on.bind(d * 0.1 * _mul)
		"nec_rot":
			for s in ([-0.12, 0.12] if A("nm_two") > 0 else [0.0]):
				var pr := shoot(a + s, d, true, "nec_rot" if SheetFX.has("nec_rot_proj") else "spore", 800, 650, 99, 12)
				pr.col = Color(0.6, 0.9, 0.4)
				if SheetFX.has("nec_rot_hit"):
					pr.hit_fx = "nec_rot_hit"
					pr.hit_fx_r = 34.0
				pr.on_hit = func(e):
					if A("nm_wshred") > 0:
						e.shred(V("nm_wshred"), 4.0)
					if xv() > 0.0 and float(e.get_meta("aw_br", -1.0)) > _aw_t and float(e.get_meta("aw_brx", -1.0)) < _aw_t:   # 각성 룬 역병 폭발: 걸려 있는 숨결 하나에 한 번씩
						e.set_meta("aw_br", -1.0)
						var near := near_list(e.position, 130, 12) if Meta.awk2("c_xmagic") else []
						aw_blast(e.position, 130.0, _ap() * xv() * sh_k, true, Color(0.6, 0.9, 0.4), "nec_breath_hit")
						for o in near:   # Lv : 2 폭발에 맞은 가장 가까운 적에게 숨결이 옮겨붙어요 (이 탄환으로는 바로 안 터져요)
							if o != e and not o.dead and float(o.get_meta("aw_br", -1.0)) <= _aw_t:
								o.set_meta("aw_brx", _aw_t + 1.0)
								_breath_on(o, p.skill_dmg(0) * 0.1 * sh_k)
								break
		"nec_bone":
			var v: float = (p.stats.hp * 0.15 + _ap() * 0.8) * (1.0 + V("nm_bsh") / 100.0) * p.res_mul()
			Game.shield_add(p, v, 3.0)   # 본 쉴드: 3초
			bone_left = v
			p.buff["bone"] = 3.0
			if is_instance_valid(bone_fx):
				bone_fx.queue_free()
			bone_fx = SheetFX.attach(p, "nec_bone_shield", 150.0, 3.0, Vector2(0, -16))   # 허리 아래를 돌아요
			say("본 쉴드", Color(0.92, 0.9, 0.8))
			later(3.0, func():
				bone_left = 0.0)
		"nec_lances":
			var hits := int(V("nm_storm")) if A("nm_storm") > 0 else int(k.get("hits", 7))
			SheetFX.play(w.fx_layer, "nec_spear_cast", p.position + dir * 80 + Vector2(0, -30), 220.0, 0.35, a)   # 시전 순간 부채꼴 뼈창
			for n in hits:
				var aa := a + deg_to_rad(-30.0 + 60.0 * n / maxf(1, hits - 1))
				var pr := shoot(aa, d, true, "nec_spear" if SheetFX.has("nec_spear_proj") else "", 900, 600, 99, 10)
				pr.col = Color(0.92, 0.9, 0.8)
				pr.hit_fx = "nec_spear_hit"
				pr.hit_fx_r = 38.0
				if A("nm_rhome") > 0:
					pr.home = nearest(p.position + Vector2.from_angle(aa) * 250, 200)
					pr.turn = 2.0
		"nec_skel":   # 해골 궁수: 한 번에 한 마리 (가득 차 있으면 가장 오래된 해골이 사라져요)
			var cap := pet_cap()
			if shadow:
				shadow_pets = shadow_pets.filter(func(x): return is_instance_valid(x) and not x.dead)
				while shadow_pets.size() >= cap:
					shadow_pets[0].queue_free()
					shadow_pets.remove_at(0)
			elif pets.size() >= cap:
				var old := 0
				while old < pets.size() - 1 and pets[old].up:   # 망령군주는 남기고 가장 오래된 해골부터
					old += 1
				pets[old].queue_free()
				pets.remove_at(old)
			var s := _summon("skel", p.position + Vector2(randf_range(-30, 30), 30))
			s.set_hp_k(SKEL_HP, SKEL_HP0)
			s.rng = 300
			s.rate = 1.0
			s.col = Color(0.9, 0.85, 0.6)
			s.spr = "nec_arrow" if SheetFX.has("nec_arrow_proj") else "arrow"
			SheetFX.area(w.fx_layer, "nec_skel_summon", s.position, 55.0, 0.8, false, 0.95, 1)   # 해골 손이 올라오는 마법진
			s.magic = false   # 해골 화살은 물리 피해 (세기는 주문력)
			s.dmg_fn = func(): return 0.45 * _ap() * pet_mul()
			s.rate = 1.0 + V("ns_quick") / 100.0
			if A("ns_mage") > 0:
				s.spr = ""
				s.pierce = 99
				s.col = Color(0.7, 0.6, 1)
			if p.stats.mp >= 900:
				s.col = Color(1, 0.55, 0.2)
				s.on_shot = func(e):
					e.take_hit(0.15 * _ap() * sh_k, true, p, false)
			if shadow:
				_weaken(s)
				shadow_pets.append(s)
			else:
				aw_up(s)
				pets.append(s)
		"nec_rite":
			var rv := (10.0 + _ap()) * p.res_mul()   # 소환수 회복: 10 + 주문력 100%
			var rl: Array = pets.duplicate()
			if hell and is_instance_valid(hell):
				rl.append(hell)
			for s in rl:
				s.heal_by(rv)
				FX.text_at(w.fx_layer, s.position + Vector2(0, -50), "+%d" % int(rv), Color(0.6, 1, 0.6), 12)
				if A("ns_blood") > 0:
					s.haste_t = 5.0
				if not SheetFX.shown("nec_rite"):
					FX.ring(w.fx_layer, s.position, 30, Color(0.6, 0.3, 0.8), 0.5)
			heal(p.stats.hp * 0.2)
			if not SheetFX.shown("nec_rite"):
				FX.ring(w.fx_layer, p.position, 120, Color(0.6, 0.3, 0.8), 0.6)
			SheetFX.area(w.fx_layer, "nec_rite", p.position, 70.0, 0.8, false, 0.9, 1)   # 초록 나선 빛기둥
			for s in rl:
				SheetFX.area(w.fx_layer, "nec_rite", s.position, 45.0, 0.8, false, 0.85, 1)
		"nec_banshee":   # 밴시: 최대 소환 수만큼 한꺼번에 (최대 수가 늘면 부르는 수도 늘어요). 있던 밴시는 새로 바뀌어요
			var lst: Array = shadow_bans if shadow else banshees
			for x in lst:
				if is_instance_valid(x):
					x.queue_free()
			lst = []
			var nb := pet_cap()
			var a0 := randf() * TAU
			SheetFX.area(w.fx_layer, "nec_banshee_summon", p.position + Vector2(0, -30), 90.0, 1.0, false, 0.85, 0)   # 도는 유령들
			for j in nb:
				var banshee := _summon("banshee", p.position)
				banshee.orbit = 70
				banshee._ang = a0 + TAU * j / nb   # 둘레에 같은 간격으로 벌려 세워요
				banshee.life = V("ns_blong") if A("ns_blong") > 0 else 40.0
				banshee.rng = 260
				banshee.rate = 1.2
				banshee.col = Color(0.75, 0.85, 1)
				banshee.dmg_fn = func(): return 0.5 * _ap() * pet_mul()
				if A("ns_wail") > 0:
					banshee.on_shot = func(e): e.slow = maxf(e.slow, 1.0)
				if shadow:
					_weaken(banshee)
				else:
					aw_up(banshee)
				lst.append(banshee)
			if shadow:
				shadow_bans = lst
			else:
				banshees = lst
		"nec_hell":
			var main_hell := hell
			if shadow:   # 그림자: 따로 한 마리 더 (원래 정령은 그대로)
				hell = shadow_hell
			if hell and is_instance_valid(hell):
				hell.queue_free()
			hell = _summon("hell", p.position + Vector2(30, 20))
			hell.life = -1.0   # 죽을 때까지 계속
			SheetFX.area(w.fx_layer, "nec_hell_summon", hell.position, 80.0, 0.8, false, 0.95, 1)
			hell.rng = 220
			hell.rate = 1.0
			hell.col = Color(1, 0.5, 0.15)
			hell.spr = "nec_fire" if SheetFX.has("nec_fire_proj") else "fireball"   # 해골 불덩이
			hell.aura_r = 110.0 * (1.0 + V("ns_aura") / 100.0)
			if SheetFX.has("nec_hell_aura"):   # 정령 주변을 태우는 불 고리 (계속): 고리 폭 = 오라 지름
				SheetFX.attach(hell, "nec_hell_aura", hell.aura_r * 2.0 / SheetFX.fill("nec_hell_aura"), -1.0, Vector2(0, 0), 0.8, true, 10.0)
			hell.free_ai = true
			hell.set_hp_k(HELL_HP, HELL_HP0)
			hell.speed = 170
			say("지옥불 정령 — R 로 이동", Color(1, 0.6, 0.3))
			hell.dmg_fn = func(): return 0.6 * _ap() * pet_mul()
			hell.split = true   # 공격: 절반 물리 + 절반 마법
			hell.aura_fixed = true
			hell.aura_fn = func(): return 0.5   # 화염 오라: 고정 피해 0.5 (방어력·소환수 배율 무시)
			if A("ns_lord") > 0:
				var hs := hell
				hs.on_gone = func():
					FX.burst(w.fx_layer, hs.position, Color(1, 0.5, 0.15), 30, 260)
					for e in _in(hs.position, 180):
						e.take_hit((8 + 1.2 * _ap()) * sh_k, true, p, false)
					FX.ring(w.fx_layer, hs.position, 180, Color(1, 0.5, 0.15), 0.5)
					w.shake(6)
			if shadow:
				_weaken(hell)
				shadow_hell = hell
				hell = main_hell
			else:
				aw_up(hell)
		# ------------------------------------------------ 바바리안
		"barb_cleave":
			var got: Array = aoe(p.position, 170, d, false, Color(1, 0.6, 0.4), false, "barb_cleave") if A("br_q360") > 0 else _cone(a, 170, deg_to_rad(55), d, false, Color(1, 0.6, 0.4), "barb_cleave")
			if SheetFX.has("barb_cleave"):   # 내리쪼개는 붉은 초승달 + 갈라진 땅
				if A("br_q360") > 0:
					SheetFX.area(w.fx_layer, "barb_cleave", p.position + Vector2(0, -20), 170, 0.45)
				else:
					SheetFX.cleave(w.fx_layer, p.position + Vector2(0, 16), a)
			if A("br_qls") > 0 and got.size() > 0:
				heal(d * _mul * got.size() * V("br_qls") / 100.0 / p.res_mul() / sh_k)
			if A("br_qst") > 0:
				for e in got:
					e.stun = maxf(e.stun, V("br_qst"))
		"barb_thirst":
			var td := 5.0 + V("br_wd")
			p.buff["thirst"] = td
			if SheetFX.has("barb_thirst"):   # 몸을 감싸는 붉은 불꽃 (지속 시간 동안)
				SheetFX.attach(p, "barb_thirst", 96.0, td, Vector2(0, -34), 0.8)
			else:
				FX.ring(w.fx_layer, p.position, 60, Color(1, 0.3, 0.3), 0.5)
			if A("br_waoe") > 0:   # 피의 폭풍: 1초마다 주변 공격력 피해, 피흡
				var rr := V("br_waoe", 0)
				var kk := V("br_waoe", 1) / 100.0
				for n in int(td):
					later(1.0 + n, func():
						var sum := 0.0
						for e in _in(p.position, rr):
							sum += e.take_hit(_ad() * kk * sh_k, false, p, false)
						p.lifesteal(sum)
						FX.ring(w.fx_layer, p.position, rr, Color(1, 0.3, 0.3), 0.3))
			say("피의 갈증", Color(1, 0.5, 0.5))
		"barb_leap":
			var c := clamp_to(p.position, aim, 380)
			var lr := 140.0 * (1.0 + V("br_ea") / 100.0)
			p.buff["inv"] = 0.35
			p.sprite.leap(p.position, c, 0.3)   # 몸 그림은 0.3초 동안 날아가요
			later(0.3, func():
				teleport(c)
				p.sprite.leap_end()
				if SheetFX.has("barb_leap_hit"):   # 착지: 갈라진 땅 + 붉은 폭발
					SheetFX.area(w.fx_layer, "barb_leap_crack", c, lr, 1.0, true, 0.9, 1)
					SheetFX.area(w.fx_layer, "barb_leap_hit", c, lr, 0.5, true)   # 몸 아래에: 내려찍는 자세가 폭발에 가려졌어요
				for e in aoe(c, lr, d, false, Color(1, 0.7, 0.4), false, "barb_leap_hit"):
					if A("br_est") > 0:
						e.stun = maxf(e.stun, 0.5)
					else:
						e.slow = maxf(e.slow, 1.0)
				w.shake(5)
				if A("br_er") > 0:   # 여진
					later(0.5, func():
						aoe(c, lr, d * V("br_er") / 100.0, false, Color(1, 0.6, 0.35))
						w.shake(3)))
		"barb_whirl":
			var wdur := 4.0 + V("br_rd")
			var gap := 0.3 if A("br_rt") > 0 else 0.4
			p.buff["whirl"] = wdur
			var wsheet := SheetFX.has("barb_whirl")
			if wsheet:   # 몸 둘레를 도는 붉은 회오리 (반경 150)
				SheetFX.attach(p, "barb_whirl", 300.0 / SheetFX.fill("barb_whirl"), wdur, Vector2(0, -8), 0.8, true)
			for n in int(wdur / gap):
				later(gap * n, func():
					var got := _in(p.position, 150)
					var m := 1.5 if got.size() == 1 else 1.0
					var sum := 0.0
					for e in got:
						sum += hit(e, d * m, false)
					if A("br_rls") > 0 and sum > 0:
						heal(sum * 0.1 / p.res_mul())
					if not wsheet:
						FX.slash(w.fx_layer, p.position, randf() * TAU, 120, Color(1, 0.8, 0.6)))
		"axe_boom":
			if A("ba_twin") > 0:
				_boomerang(a - 0.25, d)
				_boomerang(a + 0.25, d)
			else:
				_boomerang(a, d)
		"axe_storm":
			var hits := int(k.get("hits", 12)) + (4 if A("ba_more") > 0 else 0)
			for n in hits:
				later(0.25 * n, func():
					var e := nearest(p.position, 350)
					if e == null:
						return
					_turn(e.position)
					if n >= 2 and not p.dead and not p.sprite.moving and p._dash.is_empty() and p._cw.is_empty():   # 던지는 내내 던지는 동작 (전에는 두 번만 던지고 가만히 서 있었어요)
						p.sprite.play_skill(3, true)
					var pr := shoot((e.position - p.position).angle(), d, false, "barb_axe" if SheetFX.has("barb_axe_proj") else "axe", 800, 400, 0, 12)
					pr.home = e
					pr.col = Color(0.85, 0.85, 0.9)
					if SheetFX.has("barb_axe_hit"):
						pr.hit_fx = "barb_axe_hit"
						pr.hit_fx_r = 30.0
					if A("ba_rls") > 0:
						var m := _mul
						pr.hit_fn = func(x):
							var got := _late_hit(x, d * m, false)
							heal(got * V("ba_rls") / 100.0 / p.res_mul())
							return got)
		# ------------------------------------------------ 건슬링거
		"gun_spray":
			var nb := 8 if A("gn_q8") > 0 else 6
			for n in nb:
				shoot(a + deg_to_rad(-20.0 + 40.0 * n / (nb - 1)), d, false, "bullet", 1000, 420, 0, 8)
		"gun_shell":   # 폭발탄: 처음 맞은 적에게서 터져요. 맞은 적이 없으면 날아간 끝에서
			var br := 110.0 * (1.0 + V("gc_qwide") / 100.0)
			var m := _mul
			var pr := shoot(a, 0.0, false, "gun_shell", 850, 560, 0, 13)
			pr.scale_k = 1.5
			pr.hit_fn = func(e):
				var keep := _mul
				_mul = m
				var got := hit(e, d * (1.0 + V("gc_qd") / 100.0), false)
				_shell_boom(e.position, br, d, e)
				_mul = keep
				return got
			pr.on_end = func(at: Vector2):
				var keep := _mul
				_mul = m
				_shell_boom(at, br, d, null)
				_mul = keep
			w.shake(2)
		"gun_recoil":   # 반동 사격: 앞쪽 부채꼴의 적은 밀쳐내고, 나는 반대쪽으로 물러나요
			var at := p.position
			var k0 := 1.0 + V("gc_wwide") / 100.0
			var push := A("gc_push") > 0
			var got := _cone(a, 235.0 * k0, deg_to_rad(38), d, false, Color(1, 0.65, 0.3), "gun_cannon_hit")
			for e in got:
				e.knock((e.position - at).normalized() * 700.0)
				if push:
					e.stun = maxf(e.stun, 0.5)
			for q in [[70, 0, 62, 0.0], [135, -30, 70, 0.04], [135, 30, 70, 0.04], [195, 0, 78, 0.08]]:   # 총구에서 바깥으로 번지는 폭발
				var c := at + Vector2(q[0], q[1]).rotated(a) * k0
				later(q[3], func(): SheetFX.area(w.fx_layer, "gun_cannon_hit", c + Vector2(0, -16), q[2] * k0, 0.5))
			Sfx.play("explosion_small", at)
			w.shake(6)
			dash(-dir, 210.0 if push else 150.0, 900, 0.0)
			if A("gc_wcd") > 0 and not shadow and not got.is_empty():   # 반동 장전: 맞은 적마다 (최대 3명)
				var cut := V("gc_wcd") * mini(3, got.size())
				later(0.05, func(): p.cd[1] = maxf(0.0, p.cd[1] - cut))
		"gun_flash":
			var c := clamp_to(p.position, aim, 500)
			var fr := 120.0 * (1.0 + V("gn_ewide") / 100.0)
			var fst := 0.8 + (0.4 if A("gn_estun") > 0 else 0.0)
			var boom := func():
				for e in aoe(c, fr, d, false, Color(1, 1, 0.8), false, "gun_flash_hit"):
					e.stun = maxf(e.stun, fst)
				if SheetFX.has("gun_flash_hit"):   # 여러 갈래 섬광 폭발
					SheetFX.area(w.fx_layer, "gun_flash_hit", c + Vector2(0, -16), fr, 0.45)
				else:
					FX.burst(w.fx_layer, c, Color(1, 1, 0.85), 20, 200)
			if SheetFX.has("gun_flash_proj"):   # 던진 섬광탄이 날아가서 (0.2초) 터져요
				SheetFX.fly(w.fx_layer, "gun_flash_proj", p.position + Vector2(0, -30), c + Vector2(0, -16), 0.2, 54)
				later(0.2, boom)
			else:
				boom.call()
		"gun_cannon":
			var pr := shoot(a, d, false, "gun_shell", 900, 900, 99, 26)
			pr.scale_k = 2.2
			if SheetFX.has("gun_cannon_hit"):   # 맞을 때마다 큰 폭발
				pr.hit_fx = "gun_cannon_hit"
				pr.hit_fx_r = 60.0
			w.shake(6)
			if A("gc_frag") > 0:
				var m := _mul
				pr.on_end = func(at: Vector2):
					var keep := _mul
					_mul = m
					aoe(at, 140, d * 0.6, false, Color(1, 0.6, 0.3), false, "gun_cannon_hit")
					_mul = keep
					if SheetFX.has("gun_cannon_hit"):
						SheetFX.area(w.fx_layer, "gun_cannon_hit", at + Vector2(0, -16), 140, 0.5)
					w.shake(4)
		"gun_roll":
			dash(dir, 170, 900, 0.0, {"inv": true})
			if Meta.awk2("c_xtwin") and not shadow:   # Lv : 2 구르기가 끝나면 탄환 세례
				later(0.2, func():
					if not p.dead:
						aw_shower(_ad() * (1.0 + p.basic_bonus()) * (Game.av("gt_hit") / 100.0 if Game.al("gt_hit") > 0 else 0.6) * xv()))
			p.buff["extra_shot"] = 3.0
			if A("gt_roll2") > 0:   # 연속 구르기: 첫 구르기 뒤 1.5초 안에 한 번 더
				if roll_ch <= 0:
					roll_ch = 1
					later(0.05, func(): p.cd[1] = 0.0)
					later(1.5, func():
						if roll_ch > 0:
							roll_ch = 0
							p.cd[1] = maxf(p.cd[1], p.skill_cd(1) - 1.5))
				else:
					roll_ch = 0
		"gun_barrage":
			var bdur := 3.0 + V("gt_long")
			p.buff["barrage"] = bdur
			var bd := d * _mul
			var br: float = BARRAGE_R * (p.mf.range_k() if casting and p.mf else 1.0)
			for n in int(bdur / 0.125):
				later(0.125 * n, _barrage.bind(bd, br, n))
		# ------------------------------------------------ 성기사
		"pal_throw":
			var pr := shoot(a, d, true, "pal_throw" if SheetFX.has("pal_throw_proj") else "", 800, 600, 99, 16)
			if SheetFX.has("pal_throw_hit"):   # 도는 금빛 망치 + 맞으면 빛 터짐
				pr.hit_fx = "pal_throw_hit"
				pr.hit_fx_r = 34.0
			pr.col = Color(0.95, 0.9, 0.6)
			var st := V("pm_qst") if A("pm_qst") > 0 else 0.5
			var rung := [0]
			pr.on_hit = func(e):
				e.stun = maxf(e.stun, st)
				_pal_core()
				if xv() > 0.0 and rung[0] < 3:   # 각성 룬 울리는 망치
					rung[0] += 1
					aw_blast(e.position, 80.0, (1 + 0.4 * _ap()) * (1.0 + V("pm_wd") / 100.0) * xv() * sh_k, true, Color(1, 0.95, 0.6), "pal_weight")
					aw_weight()
			if A("pm_qback") > 0:   # 되돌아오는 망치
				pr.on_end = func(at: Vector2):
					var p2 := _shoot_from(at, (p.position - at).angle(), d, true, at.distance_to(p.position))
					p2.col = Color(0.95, 0.9, 0.6)
					p2.radius = 16
		"pal_taunt_h":
			var tr := 280.0 * (1.0 + V("pm_wr") / 100.0)
			for e in aoe(p.position, tr, d, true, Color(1, 0.85, 0.5), false, "pal_taunt"):
				e.taunt_by(p, 3.0)
			if SheetFX.has("pal_taunt"):   # 퍼지는 빛 고리
				SheetFX.area(w.fx_layer, "pal_taunt", p.position + Vector2(0, -20), tr, 0.5)
			add_shield(p.stats.hp * (V("pm_wsh") / 100.0 if A("pm_wsh") > 0 else 0.15))
		"pal_bash", "pal_bash_h":
			var hb := id == "pal_bash_h"
			var dist := 220.0 * (1.3 if hb and A("pm_er") > 0 else 1.0)
			var bst := 0.8 + (0.5 if not hb and A("pl_est") > 0 else 0.0)
			if SheetFX.has("pal_bash_dash"):   # 방패를 앞세운 빛 돌진 → 끝에서 방패 빛 터짐
				SheetFX.play(w.fx_layer, "pal_bash_dash", p.position + dir.normalized() * dist * 0.5 + Vector2(0, -30), 130, 0.3, dir.angle())
				later(dist / 900.0, func(): SheetFX.area(w.fx_layer, "pal_bash_hit", p.position + dir.normalized() * 30 + Vector2(0, -30), 70, 0.35))
			dash(dir, dist, 900, d, {"stun": bst, "magic": true, "end": func():
				if hb:
					add_shield(p.stats.hp * (V("pm_esh") / 100.0 if A("pm_esh") > 0 else 0.07))
				else:   # 수호 서약: 나를 뺀 아군(용병)에게 성기사 최대 체력 15% 보호막
					for al in allies(99999, A("pl_eself") > 0):   # 자기 수호 증강이면 성기사 자신도
						shield_ally(al, p.stats.hp * (V("pl_ec") / 100.0 if A("pl_ec") > 0 else 0.15))})
		"pal_judge_h":
			aoe(p.position, 220, d, true, Color(1, 0.95, 0.6), false, "pal_judge_area")
			if SheetFX.has("pal_judge"):   # 하늘에서 내리꽂는 빛기둥 + 바닥 십자 마법진
				SheetFX.area(w.fx_layer, "pal_judge", p.position + Vector2(0, -40), 220, 0.6)
				SheetFX.area(w.fx_layer, "pal_judge_area", p.position, 220, 1.0, true, 0.8, 1)
			var tick := d * 0.1
			_zone(p.position, 220, V("pm_rz") if A("pm_rz") > 0 else 4.0, 0.5, Color(1, 0.95, 0.6), func(hs):
				for e in hs:
					e.take_hit(tick, true, p, false))
			for al in allies(220):
				heal_ally(al, al.stats.hp * (V("pm_rh") / 100.0 if A("pm_rh") > 0 else 0.15))
				_pal_heal_fx(al)
		"pal_flail":
			var c := p.position + dir * 60
			var fh := aoe(c, 130, d, true, Color(1, 0.9, 0.6), false, "pal_flail")
			if SheetFX.has("pal_flail"):   # 하늘에서 내려치는 빛 망치 + 십자 빛 터짐
				SheetFX.area(w.fx_layer, "pal_flail", c + Vector2(0, -40), 130, 0.45)
				for e in fh:
					SheetFX.area(w.fx_layer, "pal_flail_hit", e.position + Vector2(0, -24), 30, 0.35, false, 0.9, 0)
			if not fh.is_empty():
				_pal_core()
			for e in fh:
				e.stun = maxf(e.stun, 1.0 + (0.5 if A("pl_qst") > 0 else 0.0))
				if A("pl_qar") > 0:
					e.shred(V("pl_qar"), 4.0)
			if A("pl_qs") > 0:   # 성기사 자신은 빼고
				for al in allies(220, false):
					shield_ally(al, V("pl_qs"))
		"pal_taunt_g":
			var gt := 2.0 + (1.0 if A("pl_wd") > 0 else 0.0)
			for e in _in(p.position, 154):
				e.taunt_by(p, gt)
			p.buff["guard"] = gt
			if xv() > 0.0 and not shadow:   # 각성 룬 응징의 방패
				_aw_n = 0
				later(gt, aw_shield)
				if Meta.awk2("c_xguard"):   # Lv : 2 아군이 받는 피해를 나눠 받아요 (멀티의 다른 사람에게는 알려 줘요, 용병은 merc.take_hit 이 물어봐요)
					for al in allies(99999, false):
						if al is Ghost:
							al.give_buff("pguard", gt)
						SheetFX.attach(al, "pal_shield", 90.0, gt, Vector2(0, -34), 0.3)
			if A("pl_ws") > 0:
				for al in allies(154, false):
					shield_ally(al, V("pl_ws"))
			if SheetFX.has("pal_oath"):   # 날개 달린 빛 마법진 + 몸을 감싸는 방어막 (버티는 동안)
				SheetFX.area(w.fx_layer, "pal_oath", p.position + Vector2(0, -26), 154, 0.6, true, 0.85, 1)
				SheetFX.attach(p, "pal_shield", 104.0, gt, Vector2(0, -34), 0.55)
			else:
				FX.ring(w.fx_layer, p.position, 154, Color(1, 0.6, 0.3), 0.5)
			say("도발", Color(1, 0.7, 0.4))
		"pal_judge_g":
			var jr := 220.0 * (1.0 + V("pl_rr") / 100.0)
			for e in aoe(p.position, jr, d, true, Color(1, 0.95, 0.6), false, "pal_judge2"):
				e.stun = maxf(e.stun, 1.5)
			if SheetFX.has("pal_judge2"):   # 빛기둥 마법진 + 등 뒤 천사 날개
				SheetFX.area(w.fx_layer, "pal_judge2", p.position + Vector2(0, -30), jr, 0.7)
				SheetFX.play(w.fx_layer, "pal_wings", p.position + Vector2(0, -50), 150, 0.8)
			for al in allies(jr, false):   # 수호 서약: 성기사 자신은 회복하지 않아요
				heal_ally(al, al.stats.hp * (V("pl_rh") / 100.0 if A("pl_rh") > 0 else 0.15))
				_pal_heal_fx(al)
				if A("pl_rs") > 0:
					shield_ally(al, p.stats.hp * 0.1)
		# ------------------------------------------------ 바드
		"bard_vigor":
			var vd := (6.0 + V("bh_qd")) * (1.0 + float(p.stats.get("buffp", 0.0)))   # 룬 고무: 버프 효과
			p.buff["vigor"] = vd
			p.vigor_in = 0.0
			for m in allies(400, false):
				buff_ally(m, "haste" if m is Merc else "vigor", vd, _vigor_as())
			if SheetFX.has("bard_vigor"):   # 높은음자리 빛 터짐 + 나·용병 발밑에 도는 악보 고리 (지속 동안)
				SheetFX.area(w.fx_layer, "bard_vigor", p.position + Vector2(0, -30), 90, 0.5)
				for al in allies(400):
					SheetFX.attach(al, "bard_vigor_aura", 84.0, vd, Vector2(0, -4), 0.7, true)
			else:
				FX.ring(w.fx_layer, p.position, 90, Color(1, 0.85, 0.4), 0.5)
			say("활력의 선율", Color(1, 0.9, 0.5))
		"bard_chord":
			for al in allies(400):
				shield_ally(al, (al.stats.hp * 0.12 + _ap() * 0.8) * (1.0 + V("bh_wsh") / 100.0))
				if SheetFX.has("bard_chord_shield"):   # 음표가 도는 물방울 보호막 (3초)
					SheetFX.attach(al, "bard_chord_shield", 96.0, 3.0, Vector2(0, -34), 0.6)
				if A("bh_wheal") > 0:
					heal_ally(al, al.stats.hp * V("bh_wheal") / 100.0)
		"bard_slow":
			p.buff["slowsong"] = 6.0
			if SheetFX.has("bard_slow"):   # 발밑에 피어오르는 높은음자리 마법진
				SheetFX.area(w.fx_layer, "bard_slow", p.position, 110, 0.8, true, 0.85, 1)
			say("느림의 선율", Color(0.6, 0.8, 1))
		"bard_choir":
			var half := V("bh_rfull") / 100.0 if A("bh_rfull") > 0 else 0.5
			_wings(1.8)
			var gap := 2.0 * (1.0 - Meta.core_v("c_bard"))   # 핵심 룬 앙코르: 간격 2초 → 최대 50% 짧게
			if SheetFX.has("bard_choir"):   # 날개 달린 분홍 마법진
				SheetFX.area(w.fx_layer, "bard_choir", p.position, 170, 1.0, true, 0.85, 1)
			for n in (4 if A("bh_r4") > 0 else 3):
				later(gap * n, func():
					p.buff["vigor"] = 3.0
					for al in allies(400):
						if al != p:
							buff_ally(al, "haste" if al is Merc else "vigor", 3.0, _vigor_as())
						shield_ally(al, (al.stats.hp * 0.12 + _ap() * 0.8) * half)
					var e := nearest(p.position, 500)
					if e:
						_sonic((e.position - p.position).angle(), (4 + 0.7 * _ap()) * half * sh_k)
					if SheetFX.has("bard_vigor"):
						SheetFX.area(w.fx_layer, "bard_vigor", p.position + Vector2(0, -30), 120, 0.5)
					else:
						FX.ring(w.fx_layer, p.position, 120, Color(1, 0.85, 0.4), 0.5))
		"bard_sonic":
			_sonic(a, d, "bard_sonic")
			if A("bd_e2") > 0:   # 메아리
				later(0.4, func(): _sonic(a, d * 0.5, "bard_sonic"))
		"dis_tune":
			var tick := d * _mul
			var z := _zone(p.position, 260.0 * (1.0 + V("bd_qr") / 100.0), 4.0, 0.5, Color(0.8, 0.6, 1), func(hs):
				for e in hs:
					e.take_hit(tick, true, p, false)
					if A("bd_qst") > 0 and Time.get_ticks_msec() - int(e.get_meta("dis_ms", 0)) >= 1000:
						e.set_meta("dis_ms", Time.get_ticks_msec())
						add_dis(e))
			z.follow = p
			if SheetFX.has("bard_tune"):   # 발밑에 도는 음파 고리 (4초)
				SheetFX.attach(p, "bard_tune", 2.0 * z.r / SheetFX.fill("bard_tune"), 4.0, Vector2(0, -4), 0.6, true)
		"dis_chord":
			var nc := int(V("bd_w4")) if A("bd_w4") > 0 else int(k.get("hits", 3))
			for n in nc:
				_sonic(a + deg_to_rad(-15.0 * (nc - 1) / 2.0 + 15.0 * n), d, "bard_chord")
		"dis_finale":
			var ft := CastT.time(p, "dis_finale")   # 연주 1.5초: 시전속도 증가로 짧아져요
			p.sprite.slam = ft
			FX.ring(w.fx_layer, p.position, 320, Color(0.85, 0.6, 1, 0.5), ft, true)
			_wings(ft + 0.3)
			var per := V("bd_rst") / 100.0 if A("bd_rst") > 0 else 0.2
			later(ft, func():
				var got: Array = []
				for e in _in(p.position, 320):
					var st: int = e.dis
					e.dis = 0
					got.append([e, st])
					hit(e, d * (1.0 + per * st), true)
				if SheetFX.has("bard_finale"):   # 큰 음파 고리 폭발
					SheetFX.area(w.fx_layer, "bard_finale", p.position + Vector2(0, -20), 320, 0.6)
				else:
					FX.ring(w.fx_layer, p.position, 320, Color(0.85, 0.6, 1), 0.5, true)
				w.shake(6)
				if A("bd_curtain") > 0:   # 커튼콜: 1초 뒤 40%
					later(1.0, func():
						for g in got:
							if is_instance_valid(g[0]) and not g[0].dead:
								hit(g[0], d * (1.0 + per * g[1]) * 0.4, true)
						FX.ring(w.fx_layer, p.position, 320, Color(0.85, 0.6, 1), 0.4, true)))
		# ------------------------------------------------ 원소술사 · 원소
		"ele_fire":
			var pr := shoot(a, 0.0, true, "ele_fire" if SheetFX.has("ele_fire_proj") else "fireball", 750, 600, 0, 12)
			var m := _mul
			pr.hit_fn = func(e):
				var keep := _mul
				_mul = m
				var c: Vector2 = e.position
				var fr := 95.0 * (1.0 + V("ee_big") / 100.0)
				aoe(c, fr, d, true, Color(1, 0.55, 0.2), false, "ele_fire_hit")
				Sfx.play("fire_burst", c)
				SheetFX.area(w.fx_layer, "ele_fire_hit", c, fr, 0.5)
				if A("ee_split") > 0:   # 분열 화염구: 불씨 3개
					for s in 3:
						var p2 := _shoot_from(c, randf() * TAU, d * 0.3 * m, true, 160)
						p2.spr = "ele_fire" if SheetFX.has("ele_fire_proj") else "fireball"
						p2.scale_k = 0.4
				_mul = keep
				return 0.0
		"ele_frost":
			var frr := 170.0 * (1.0 + V("ee_wr") / 100.0)
			SheetFX.area(w.fx_layer, "ele_frost_burst", p.position, frr, 0.7, true, 0.85)
			var froz := aoe(p.position, frr, d, true, Color(0.6, 0.85, 1), false, "ele_frost_burst")
			if not froz.is_empty():   # 맞은 적이 있으면 얼음이 갈라지는 소리를 살짝 늦게
				var fpos: Vector2 = p.position
				later(0.12, func(): Sfx.play("frost_hit", fpos, -2.0))
			for e in froz:
				if A("ee_ice") > 0:
					e.stun = maxf(e.stun, 1.0)
				else:
					e.slow = maxf(e.slow, 2.0)
		"ele_chain":
			var e0 := nearest(aim, 160)
			if e0 == null:
				e0 = nearest(p.position, 520)
			if e0:
				_bolt(p.position + Vector2(0, -30), e0.position)
				var done: Array = [e0]
				var dm := d
				hit(e0, dm, true)
				var cur := e0
				var fall := 1.0 - (V("ee_edmg") / 100.0 if A("ee_edmg") > 0 else 0.15)
				for n in (int(V("ee_chain")) if A("ee_chain") > 0 else 4):
					var nx := nearest(cur.position, 250, done)
					if nx == null:
						break
					dm *= fall
					_bolt(cur.position, nx.position)
					hit(nx, dm, true)
					done.append(nx)
					cur = nx
		"ele_meteor":
			var c := clamp_to(p.position, aim, 600)
			var mr := 190.0 * (1.3 if A("ee_huge") > 0 else 1.0)
			FX.ring(w.fx_layer, c, mr, Color(1, 0.4, 0.2, 0.6), 0.85, true)
			SheetFX.area(w.fx_layer, "ele_meteor_area", c, mr, 0.85 + (1.0 if A("ee_twin") > 0 else 0.0), false, 0.75, 1)   # 떨어질 자리: 달아오르는 용암 바닥
			var m := _mul
			for n in (2 if A("ee_twin") > 0 else 1):
				if SheetFX.has("ele_meteor_fall"):   # 하늘에서 비스듬히 떨어지는 운석: 0.85초 뒤 바위가 가운데에 닿아요
					var mw := 220.0 * (1.3 if A("ee_huge") > 0 else 1.0)
					var land := c - Vector2(0.163, 0.2) * mw + Vector2(0, -10)   # 그림 속 바위가 칸 가운데보다 오른쪽 아래에 있어요
					var go := func(): SheetFX.fly(w.fx_layer, "ele_meteor_fall", land - Vector2(0.7, 1.0).normalized() * 560.0, land, 0.85, mw)
					if n == 0:
						go.call()
					else:
						later(n * 1.0, go)
				later(0.85 + n * 1.0, func():
					var keep := _mul
					_mul = m * (1.0 if n == 0 else 0.5)
					aoe(c, mr, d, true, Color(1, 0.5, 0.2), false, "ele_meteor_hit")
					_mul = keep
					FX.burst(w.fx_layer, c, Color(1, 0.5, 0.2), 30, 260)
					SheetFX.area(w.fx_layer, "ele_meteor_hit", c, mr, 0.6, true)
					w.shake(9))
		# ------------------------------------------------ 원소술사 · 비전
		"arc_missile":
			var mcd := (float(k.cb) + float(k.csc) * _ap() + float(k.cb) + float(k.csc) * _ad()) * sh_k
			_missile(aim, d, mcd, false)
			if A("ea_multi") > 0:
				later(0.12, func(): _missile(aim, d * 0.5, mcd * 0.5, false))
			if p.buff.has("overflow"):
				later(0.1, func():
					_missile(aim, (0.9 + 0.4 * _ad() + 0.9 + 0.4 * _ap()) * sh_k, (1.8 + 0.7 * _ad() + 1.8 + 0.7 * _ap()) * sh_k, true))
		"arc_shield":
			add_shield(V("ea_wsh") if A("ea_wsh") > 0 else 20.0, 2.0)   # 비전 보호막: 2초
			p.buff["arcsh"] = 2.0
			SheetFX.attach(p, "arc_shield", 125.0, 2.0, Vector2(0, -26), 0.7)   # 수정 구체
			if A("ea_mirror") > 0:   # 마나 거울: 끝날 때 마력 폭발
				later(2.0, func():
					SheetFX.area(w.fx_layer, "arc_mirror_burst", p.position, 140.0, 0.45, true, 0.9)
					aoe(p.position, 140, (1 + 0.5 * _ap()) * sh_k, true, Color(0.7, 0.6, 1), false, "arc_mirror_burst"))
		"arc_crush":
			var cr := 200.0 * (1.0 + V("ea_er") / 100.0)
			var got := _in(p.position, cr)
			if not SheetFX.shown("arc_crush"):
				FX.ring(w.fx_layer, p.position, cr, Color(0.7, 0.6, 1), 0.4, true)
			SheetFX.area(w.fx_layer, "arc_crush", p.position, cr, 0.5, true, 0.9)   # 마나의 검이 휘돌며 벰
			if SheetFX.has("ele_sword"):   # 등 뒤에서 나타난 마나의 검이 크게 휘둘러요
				SheetFX.play(w.fx_layer, "ele_sword", p.position + Vector2(0, -34) + dir * 46.0, 150.0, 0.5, a, -1.0 if cos(a) < 0 else 1.0, 1.0, 0, SheetFX.N - 1, true)   # 몸 뒤로
			else:
				FX.slash(w.fx_layer, p.position, a, 150, Color(0.75, 0.65, 1))
			var d2 := (2 + 0.8 * _ad() + 2 + 0.8 * _ap()) * sh_k
			for e in got:
				hit(e, d, true, true)
			# 마나 폭발: 터진 자리 주변 적은 폭발 피해를 한 번만 받아요 (몰려 있어도 겹쳐 맞지 않게)
			var burst: Array = []
			for e in got:
				if not SheetFX.shown("arc_mana_hit"):
					FX.ring(w.fx_layer, e.position, 80, Color(0.6, 0.5, 1), 0.3, true)
				var bp: Vector2 = e.position + Vector2(0, -20)   # 그 사이 쓰러져 사라져도 터지는 그림은 나오게
				later(0.15, func(): SheetFX.area(w.fx_layer, "arc_mana_hit", bp, 80.0, 0.4, false, 0.85, 0))   # 마나 폭발
				for e2 in _in(e.position, 80):
					if not e2 in burst:
						burst.append(e2)
			for e2 in burst:
				hit(e2, d2, true, true)
			if A("ea_double") > 0:   # 이중 크러시: 0.3초 뒤 50%
				later(0.3, func():
					for e2 in burst:
						if is_instance_valid(e2) and not e2.dead:
							hit(e2, d2 * 0.5, true, true))
		"arc_overflow":
			var lvl := mini(2, int(Game.sk_up[3]))
			p.buff["overflow"] = 10.0 + lvl + V("ea_flow")
			p.overflow_k = 0.3 + 0.1 * lvl
			_of_add = 0.0
			p.calc()
			if not SheetFX.shown("arc_overflow"):
				FX.ring(w.fx_layer, p.position, 110, Color(0.7, 0.6, 1), 0.7)
			SheetFX.attach(p, "arc_overflow", 140.0, 10.0 + lvl + V("ea_flow"), Vector2(0, -12), 0.75, true)   # 몸에 두르는 푸른 불꽃
			say("오버플로우", Color(0.8, 0.7, 1))
			later(10.0 + lvl + V("ea_flow"), func(): p.calc())
	# 빌드 패시브: 스킬을 쓸 때마다
	_after_cast(k, faith_boom)


## 지옥불 정령이 살아 있으면 R 재사용 대기가 멈춰요
func cd_frozen(i: int) -> bool:
	return str(p.skill_def(i).get("id", "")) == "nec_hell" and hell != null and is_instance_valid(hell)


## 한 번 더 찌를 수 있는 동안 발밑에 뜨는 표시 (내 화면에만)
var _re_mark: Node2D = null
func _recast_mark() -> void:
	if _re_mark == null or not is_instance_valid(_re_mark) or _re_mark.is_queued_for_deletion():
		_re_mark = preload("res://scripts/recast_mark.gd").new()
		_re_mark.p = p
		p.add_child(_re_mark)
		p.move_child(_re_mark, 0)
	_re_mark.again()


## 살아 있는 지옥불 정령에게 R: 소환 대신 그 곳으로 강제 이동 (마나·재사용 없음). 그림자 세계수 정령도 함께 움직여요
func redirect(i: int, aim: Vector2) -> bool:
	if not cd_frozen(i):
		return false
	hell.command(aim)
	if shadow_hell != null and is_instance_valid(shadow_hell) and not shadow_hell.dead:   # 그림자 정령도 같은 곳으로
		shadow_hell.command(aim + Vector2(40, 30))
	return true


func _after_cast(k: Dictionary, faith_boom: bool) -> void:
	if _echo and p.hero == "pri":   # 각성 룬 빛의 메아리로 한 번 더 나간 스킬: 스킬만
		return
	match p.pas:
		"gale":
			if k.has("dash"):
				var cap := int(V("du_gale")) if A("du_gale") > 0 else 3
				p.gale_n = mini(cap, p.gale_n + 1)
				p.gale_c = mini(cap, p.gale_c + 1)
				p.buff["gale"] = 3.0
		"resonate":
			if str(k.get("id", "")) != "arc_missile":
				_echo_missile()
		"overcharge":
			p.charge_n += 1
			if p.charge_n >= charge_need():
				p.charge_n = 0
				p.buff["charged"] = 99.0
				say("과충전!", Color(0.5, 0.85, 1))
		"meteor":
			for n in (int(V("ph_two")) if A("ph_two") > 0 else 1):
				later(0.12 * n, _meteor.bind(true, n))
		"faith":
			if faith_boom:
				p.faith = 0
				aw_spears()
				for n in (int(V("pj_met")) if A("pj_met") > 0 else 3):
					later(0.15 * n, _meteor.bind(false, n))

		"resonance":
			p.res_n = mini(res_cap(), p.res_n + 1)
			p.buff["res"] = 10.0
	_core_cast()


# ================================================================ 핵심 룬 (공용 7종 중 시전·평타 쪽)
func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## 가까운 적 n명 (c에서 r 안)
func near_list(c: Vector2, r: float, n: int) -> Array:
	var l := _in(c, r)
	l.sort_custom(func(a, b): return a.position.distance_squared_to(c) < b.position.distance_squared_to(c))
	return l.slice(0, n)


## 연쇄 번개: 기본 공격 3번째마다 주변 적 3명에게 번개 (평타 피해 × 값)
func _core_basic(e: Enemy, d: float) -> void:
	var tv := Meta.core_v("c_thunder")
	if tv <= 0.0:
		return
	_bas_n += 1
	if _bas_n % 3 != 0:
		return
	for o in near_list(e.position, 320, 3):
		FX.line(w.fx_layer, e.position + Vector2(0, -30), o.position + Vector2(0, -30), Color(0.8, 0.7, 1), 3.0, 0.25, true)
		o.take_hit(d * tv, true, p, false)


## 스킬을 쓰면: 과부하 · 수호 보호막 · 질주
func _core_cast() -> void:
	var now := _now()
	var ov := Meta.core_v("c_overload")
	if ov > 0.0 and now >= _ovl_t:
		_ovl_t = now + 3.0
		later(1.0, func():
			if p.dead:
				return
			var t := nearest(p.position, 420)
			var c: Vector2 = t.position if t else p.position
			for e in _in(c, 110):
				e.take_hit((_ad() + _ap()) * ov, true, p, false)
			FX.ring(w.fx_layer, c, 110, Color(0.8, 0.7, 1), 0.45)
			FX.burst(w.fx_layer, c, Color(0.8, 0.7, 1), 14))
	var av := Meta.core_v("c_aegis")
	if av > 0.0 and now >= _aeg_t:
		_aeg_t = now + 10.0
		var mx: float = float(p.stats.hp)
		var add := maxf(0.0, minf(mx * 0.3, p.shield + mx * av) - p.shield)
		Game.shield_add(p, add, 3.0)   # 핵심 룬 수호: 3초
		FX.ring(w.fx_layer, p.position, 40, Color(0.75, 0.9, 1), 0.4)
	if Meta.core_v("c_swift") > 0.0:
		p.buff["swift"] = 2.0
	_class_core_cast()
	aw_cast()


## 직업 전용 핵심 룬 (스킬을 쓴 뒤)
func _class_core_cast() -> void:
	var i := _cur_i
	match p.hero:
		"sni":   # 저격 본능: Q를 쓴 뒤 확률로 재사용 대기 초기화
			if i == 0 and randf() < Meta.core_v("c_sni"):
				p.cd[0] = 0.0
				sni_free = Meta.awk2("c_sni")   # Lv : 2 이어서 쓰는 Q 는 바로, 마나 없이 (player.cast)
				say("저격 본능!", Color(1, 0.9, 0.55))
		"ele":   # 원소 공명: 확률로 0.3초 뒤 같은 스킬을 한 번 더 (마나·재사용 대기 그대로)
			var ev := Meta.core_v("c_ele")
			var two := Meta.awk2("c_ele")
			var lucky := randf() < ev + (0.02 * _ele_k if two else 0.0)
			if not _echo and i >= 0 and ev > 0.0 and two:   # Lv : 2 안 나올 때마다 2%씩 쌓여요
				_ele_k = 0 if lucky else _ele_k + 1
			if not _echo and i >= 0 and lucky:
				var aim := _cur_aim
				var sh := shadow
				later(0.3, func():
					if p.dead:
						return
					var c0: float = p.cd[i]
					_echo = true
					shadow = sh   # 그림자가 쓴 스킬이 울리면 그것도 40%
					cast(i, aim)
					shadow = false
					_echo = false
					p.cd[i] = c0
					say("원소 공명!", Color(0.8, 0.7, 1)))
		"nec":   # 어둠의 수확: W를 쓰면 이번 원정 30마리마다 유도 지옥불 +1
			var hv := int(Meta.core_v("c_harvest"))
			if i == 1 and hv > 0:
				_hellfire(mini(hv, int(Game.kills / 30)), 0.6)
		"pri":   # 빛의 메아리 Lv : 2: Q·W·E 5번마다 마지막 스킬이 절반의 효과로 한 번 더 (구원 제외)
			if i >= 0 and i < 3 and not _echo and not shadow and Meta.awk2("c_pri") and str(p.skill_def(i).get("id", "")) != "pri_save":
				_aw_cnt += 1
				if _aw_cnt >= 5:
					_aw_cnt = 0
					var aim := _cur_aim
					later(0.4, func():
						if p.dead:
							return
						var c0: float = p.cd[i]
						_echo = true
						shadow = true
						shk = 0.5
						cast(i, aim)
						shk = 0.4
						shadow = false
						_echo = false
						p.cd[i] = c0
						say("빛의 메아리!", Color(1, 0.95, 0.6)))
		"gun":   # 총잡이의 리듬 Lv : 2: 스킬을 쓰면 다음 기본 공격이 바로 5번째
			if Meta.awk2("c_gun"):
				p.atk_n += 4 - p.atk_n % 5
		"bard":   # 앙코르 Lv : 2: 궁극기를 쓰면 Q·W·E 재사용 대기 초기화
			if i == 3 and Meta.awk2("c_bard"):
				for q in 3:
					p.cd[q] = 0.0
				say("앙코르!", Color(1, 0.85, 0.5))


## 유도 지옥불 n개 (강령술사 어둠의 수확)
func _hellfire(n: int, spread: float) -> void:
	var ts := near_list(p.position, 520, n)
	var dd := p.skill_dmg(1) * 0.9
	for j in (n if not ts.is_empty() else 0):
		var t: Enemy = ts[j % ts.size()]
		var pr := shoot((t.position - p.position).angle() + randf_range(-spread, spread), dd, true, "spore", 620, 900, 0, 12)
		pr.home = t
		pr.rehome = true
		pr.col = Color(1, 0.48, 0.16)


## 어둠의 수확 Lv : 2: 지옥불을 다 모은 뒤에도 30마리마다 8개. 마지막 적을 잡아서 찼으면 다음 적이 올 때까지 기다려요
func _harvest_tick() -> void:
	var q := int(Game.kills / 30)
	if _hv_q < 0 or q < _hv_q:
		_hv_q = q
	if q > _hv_q:
		_hv_q = q
		_hv_due = Meta.awk2("c_harvest") and q > int(Meta.core_v("c_harvest"))
	if _hv_due and nearest(p.position, 500) != null:
		_hv_due = false
		_mul = 1.0
		var keep: String = w.dmg_tag
		w.dmg_tag = "W"
		_hellfire(8, 1.6)
		w.dmg_tag = keep
		say("어둠의 수확", Color(1, 0.55, 0.25))


## 이번 타격으로 쓰러졌는지 (멀티 참가자 화면의 적은 방장이 쓰러뜨리기 전이라 체력으로 봐요)
func _fell(e) -> bool:
	return not is_instance_valid(e) or e.dead or e.hp <= 0.0


## 검투사 회전 베기 한 바퀴. st = [더 돌 횟수, 처치로 늘어난 횟수] — 각성 룬 투기장의 함성은 0.4초마다 한 번 더
func _glad_spin(d: float, m: float, st: Array) -> void:
	if p.dead:
		return
	var keep := _mul
	_mul = m
	var qr := 120.0 * (1.0 + V("gl_qr") / 100.0)
	SheetFX.area(w.fx_layer, "glad_spin", p.position, qr, 0.4, true, 0.9)
	var got := aoe(p.position, qr, d, false, Color(1, 0.84, 0.63), false, "glad_spin")
	if A("gl_qls") > 0 and got.size() > 0:
		heal(d * _mul * got.size() * V("gl_qls") / 100.0 / p.res_mul() / (shk if shadow else 1.0))   # 그림자: 피해가 이미 40%라 두 번 줄이지 않아요
	_mul = keep
	if st[1] < GLAD_KILL and Meta.awk2("c_glad") and got.any(_fell):   # Lv : 2 처치하면 한 바퀴 더
		st[1] += 1
		st[0] += 1
	if st[0] <= 0:
		return
	st[0] -= 1
	later(0.4, func():
		if not p.dead:
			p.sprite.play_skill(0, true)
			Net.anim(1, 0)
		_glad_spin(d, m, st))


## 성광 낙인 바닥 (E 스킬 · 각성 룬 하늘의 창 Lv : 2)
func _brand(c: Vector2, r: float, life: float, tick: float) -> void:
	var mv := V("pj_wv") / 100.0 if A("pj_wv") > 0 else 0.15
	SheetFX.area(w.fx_layer, "jdg_brand", c, r, life, true, 0.8)
	_zone(c, r, life, 0.5, Color(1, 0.9, 0.5), func(hs):
		for e in hs:
			e.mvuln = maxf(e.mvuln, mv)
			e.mvuln_t = 0.6
			e.take_hit(tick, true, p, false))


## 죽음의 숨결이 붙어요: 4초 동안 0.5초마다 tick
func _breath_on(e, tick: float) -> void:
	e.set_meta("aw_br", _aw_t + 0.8)   # 숨결에 걸려 있는 때 (각성 룬 역병 폭발)
	var cur := [e]
	var z := _zone(e.position, 40, 4.0, 0.5, Color(0.6, 0.9, 0.5), Callable())
	z.follow = e
	z.on_tick = func(_hs):
		var t = cur[0]
		if t != null and not is_instance_valid(t):
			t = null
			cur[0] = null
		if (t == null or t.dead) and A("nm_spread") > 0:
			# 전염: 붙은 적이 죽으면 가까운 적에게 옮겨 붙어요
			t = nearest(z.position, 250)
			cur[0] = t
			z.follow = t
			if t:
				FX.line(w.fx_layer, z.position, t.position, Color(0.6, 0.9, 0.5), 2, 0.2)
		if t != null and is_instance_valid(t) and not t.dead:
			t.set_meta("aw_br", _aw_t + 0.8)
			t.take_hit(tick, true, p, false)


## 적이 쓰러질 때 (world.on_enemy_dead): 표식·불협이 가까운 적에게 옮겨 가요
func aw_dead(e: Enemy) -> void:
	if p.dead:
		return
	if e.cmark_t > 0.0 and Meta.awk2("c_trk"):
		var o := nearest(e.position, 420, [e])
		if o:
			FX.line(w.fx_layer, e.position + Vector2(0, -24), o.position + Vector2(0, -24), Color(1, 0.5, 0.45), 2, 0.3)
			trk_mark(o)
	if e.dis > 1 and Meta.awk2("c_xdis"):
		var o := nearest(e.position, 300, [e])
		if o:
			FX.line(w.fx_layer, e.position + Vector2(0, -24), o.position + Vector2(0, -24), Color(0.85, 0.6, 1), 3, 0.3, true)
			o.dis += mini(10, int(e.dis / 2))
			o.dis_t = 6.0


## 응징의 방패 Lv : 2: 버티는 중이면 아군이 받을 피해의 20%를 대신 받아요. 남은 피해를 돌려줘요
func share(d: float) -> float:
	if p.dead or Game.build != "guard" or not p.buff.has("guard") or not Meta.awk2("c_xguard"):
		return d
	p.share_hit(d * 0.2)
	return d * 0.8


## 신성한 무게가 터질 때 (성기사 울리는 망치 Lv : 2)
func aw_weight() -> void:
	if Meta.awk2("c_xhammer"):
		p.cd[0] = maxf(0.0, p.cd[0] - 0.5)


## 급소 꿰뚫기 Lv : 2: 집중 사격을 쓰면 박힌 화살이 모두 터져요
func _arrows_pop() -> void:
	var d := _ad() * (1.0 + p.basic_bonus()) * 0.5
	for e in w.enemies():
		var n := int(e.get_meta("aw_ar", 0))
		if e.dead or n <= 0:
			continue
		e.set_meta("aw_ar", 0)
		e.take_hit(d * n, false, p, false)
		SheetFX.area(w.fx_layer, "trk_pierce_hit", e.position + Vector2(0, -20), 40.0 + 8.0 * n, 0.4, false, 0.95, 0)


# ================================================================ 빌드 각성 룬 (빌드마다 하나: data/cores.json 의 "build", 이름은 c_x + 빌드)
## 지금 빌드의 각성 룬 값 (안 꼈으면 0)
func xv() -> float:
	return Meta.core_v("c_x" + Game.build)


## 룬이 일으키는 폭발 한 번. 이 피해는 다른 룬·치명타를 다시 부르지 않아요
func aw_blast(c: Vector2, r: float, d: float, magic: bool, col: Color, art := "", under := false) -> void:
	for e in _in(c, r):
		e.take_hit(d, magic, p, false)
	if art != "" and SheetFX.has(art):
		SheetFX.area(w.fx_layer, art, c + Vector2(0, 0 if under else -16), r, 0.45, under, 0.9)
	else:
		FX.ring(w.fx_layer, c, r, col, 0.4, true)


## 스킬이 적중할 때: 잔영검무(쌍검) · 마력 폭주(비전 마법)
func aw_hit(e: Enemy, d: float, magic: bool, crit: bool) -> void:
	if Game.build == "dual":
		var v := xv()
		if v > 0.0:
			later(0.4, func():
				if is_instance_valid(e) and not e.dead:
					var both: Array = [e]
					if Meta.awk2("c_xdual"):   # Lv : 2 가장 가까운 다른 적도
						var o := nearest(e.position, 200, [e])
						if o:
							both.append(o)
					for x in both:
						x.take_hit(d * v, magic, p, false)
						SheetFX.area(w.fx_layer, "dual_dance_hit", x.position + Vector2(0, -20), 48.0, 0.3, false, 0.6, 0))
	elif crit and Game.build == "arcane":
		if _of_add < 3.0 and p.buff.has("overflow") and Meta.awk2("c_xarcane"):   # Lv : 2 오버플로우가 길어져요 (최대 3초)
			p.buff["overflow"] += minf(0.3, 3.0 - _of_add)
			_of_add = minf(3.0, _of_add + 0.3)
		var v := xv()
		if v > 0.0 and _aw_cd <= 0.0 and p.cd[3] > 0.0:
			_aw_cd = 0.5
			p.cd[3] = maxf(0.0, p.cd[3] - v)


## 기본 공격이 적중할 때: 땅울림(대검) · 급소 꿰뚫기(속사 궁수) · 대구경 포탄(핸드 캐논) · 탄환 세례(쌍발 사격)
func aw_basic(e: Enemy, d: float) -> void:
	if not Game.build in ["great", "shot", "cannon", "twin"]:
		return
	var v := xv()
	if v <= 0.0:
		return
	match Game.build:
		"great":
			_aw_n += 1
			if _aw_n % 3 == 0:
				var c := e.position
				later(0.08, func():
					aw_blast(c, 150.0, p.skill_dmg(3) * v, false, Color(1, 0.6, 0.3), "glad_slam", true)
					w.shake(3))
				if Meta.awk2("c_xgreat"):   # Lv : 2 바라보는 쪽으로 두 번 더 번져요
					var to := (c - p.position).normalized()
					for n in 2:
						later(0.26 + 0.18 * n, func(): aw_blast(c + to * 130.0 * (n + 1), 150.0, p.skill_dmg(3) * v * 0.5, false, Color(1, 0.6, 0.3), "glad_slam", true))
		"shot":
			var n := int(e.get_meta("aw_n", 0)) + 1
			e.set_meta("aw_n", n)
			if n % 4 == 0:
				p.cd[3] = maxf(0.0, p.cd[3] - 0.5)
				if not e.dead:
					e.take_hit(d * v, false, p, false)
				SheetFX.area(w.fx_layer, "trk_pierce_hit", e.position + Vector2(0, -20), 40.0, 0.35, false, 0.95, 0)
				if Meta.awk2("c_xshot"):   # Lv : 2 화살이 박혀요 (최대 5개, 집중 사격을 쓰면 터져요)
					e.set_meta("aw_ar", mini(5, int(e.get_meta("aw_ar", 0)) + 1))
		"cannon":
			_aw_n += 1
			if _aw_n % 4 == 0:
				var c := e.position
				aw_blast(c, 140.0, d * v, false, Color(1, 0.6, 0.3), "gun_cannon_hit")
				w.shake(3)
				if Meta.awk2("c_xcannon"):   # Lv : 2 작은 포탄 3개
					var a0 := randf() * TAU
					for j in 3:
						var to := c + Vector2.from_angle(a0 + TAU * j / 3.0) * 120.0
						FX.line(w.fx_layer, c + Vector2(0, -20), to + Vector2(0, -16), Color(1, 0.7, 0.35), 3, 0.22)
						later(0.22, func(): aw_blast(to, 70.0, d * v * 0.3, false, Color(1, 0.6, 0.3), "gun_cannon_hit"))
		"twin":
			if p.buff.has("barrage"):
				return
			_aw_n += 1
			if _aw_n % 12 == 0:
				aw_shower(d * v)


## 탄환 세례: 보이는 탄환 12발 + 주변 피해
func aw_shower(d: float) -> void:
	var a0 := randf() * TAU
	for j in 12:
		var hs: bool = Net.hush
		Net.hush = true
		var pr: Projectile = p._shoot(a0 + TAU * j / 12.0, 0.0, false, "bullet", 1100.0)
		Net.hush = hs
		pr.visual = true
		pr.max_dist = 180.0
		if Net.send_ok():
			Net.proj(pr)
	aw_blast(p.position, 200.0, d, false, Color(1, 0.8, 0.4))


## 스킬을 쓴 뒤: 그늘 속 한 발(정밀 총열) · 도끼바람(광전사) · 공명 파동(조화) · 원소 합일(원소 마법)
func aw_cast() -> void:
	if not Game.build in ["rifle", "berserk", "harm", "elem", "shot"]:
		return
	var v := xv()
	if v <= 0.0:
		return
	var k := shk if shadow else 1.0
	match Game.build:
		"shot":
			if _cur_i == 3 and Meta.awk2("c_xshot"):
				_arrows_pop()
		"rifle":
			if _cur_i == 1 and not shadow:
				p.cd[0] = 0.0
				p.buff["aw_shot"] = 8.0
				say("그늘 속 한 발", Color(0.8, 0.9, 1))
		"berserk":
			if _cur_i == 0:
				SheetFX.attach(p, "barb_whirl", 300.0 / SheetFX.fill("barb_whirl"), 1.6, Vector2(0, -8), 0.6, true)
				for n in 4:
					later(0.4 * (n + 1), func():
						p._vamp_cd = maxf(p._vamp_cd, 0.02)   # 이 피해로는 피의 본능 회복이 나오지 않아요
						for e in _in(p.position, 150):
							e.take_hit(p.skill_dmg(3) * v * k, false, p, false)
						if Meta.awk2("c_xberserk"):   # Lv : 2 몸 쪽으로 끌어당겨요 (보스·소환 건물은 knock 이 막아요)
							for e in _in(p.position, 260):
								var far: float = e.position.distance_to(p.position)
								if far > 70.0:
									e.knock((p.position - e.position) / far * minf(60.0, far - 60.0) * 10.8))
		"harm":
			if p.res_n >= res_cap():
				var d := _ap() * v * k
				aw_blast(p.position, 300.0, d, true, Color(1, 0.85, 0.5), "bard_finale")
				for al in allies(300):
					heal_ally(al, d * 0.5 / k)   # 그림자의 40%는 heal_ally 안에서
				if Meta.awk2("c_xharm"):   # Lv : 2 파동에 닿은 아군에게서 한 번 더 (최대 3명)
					for al in allies(300, false).slice(0, 3):
						later(0.3, func():
							if is_instance_valid(al):
								aw_blast(al.position, 150.0, d * 0.5, true, Color(1, 0.85, 0.5), "bard_finale"))
		"elem":
			var el := str(p.skill_def(_cur_i).get("el", "")) if _cur_i >= 0 else ""
			if el != "" and not shadow:
				_aw_els[el] = true
				if _aw_els.size() >= 3:
					var twice: bool = _aw_els.keys() == ["fire", "frost", "bolt"] and Meta.awk2("c_xelem")   # Lv : 2 순서를 지키면 한 번 더
					_aw_els = {}
					var t := nearest(_cur_aim, 260)
					if t == null:
						t = nearest(p.position, 520)
					if t:
						var c := t.position
						SheetFX.area(w.fx_layer, "ele_frost_burst", c, 160.0, 0.6, true, 0.85)
						later(0.3, func():
							aw_blast(c, 160.0, _ap() * v, true, Color(0.8, 0.7, 1), "ele_fire_hit")
							SheetFX.area(w.fx_layer, "ele_chain_hit", c + Vector2(0, -20), 120.0, 0.4, false, 0.9)
							w.shake(4))
						if twice:
							later(0.8, func():
								aw_blast(c, 160.0, _ap() * v * 0.5, true, Color(0.8, 0.7, 1), "ele_fire_hit")
								SheetFX.area(w.fx_layer, "ele_frost_burst", c, 160.0, 0.5, true, 0.7)
								w.shake(3))


## 쏟아지는 화살(사냥꾼의 기술)
func aw_rain(c: Vector2, k: float) -> void:
	var v := xv()
	if v <= 0.0 or _aw_cd > 0.0:
		return
	_aw_cd = 2.0
	var d := p.skill_dmg(0) * v * k
	_rain_at(c, d)
	if Meta.awk2("c_xskill"):   # Lv : 2 표식이 새겨진 다른 적 한 명에게도 (화살이 꿰뚫고 지나가며 표식을 새긴 뒤에 봐요)
		later(0.45, func():
			var l := near_list(c, 600, 40).filter(func(e): return e.vuln_t > 0.0 and e.position.distance_to(c) > 40.0)
			var far := l.filter(func(e): return e.position.distance_to(c) > 110.0)   # 첫 화살비가 닿지 않는 적부터
			if not l.is_empty():
				_rain_at((l[0] if far.is_empty() else far[0]).position, d))


func _rain_at(c: Vector2, d: float) -> void:
	SheetFX.area(w.fx_layer, "trk_rain_area", c, 110.0, 1.0, true, 0.85)
	for n in 3:
		later(0.15 + 0.3 * n, func():
			for e in _in(c, 110):
				e.take_hit(d, false, p, false)
			SheetFX.area(w.fx_layer, "trk_rain_hit", c + Vector2(randf_range(-60, 60), randf_range(-40, 40) - 20), 45.0, 0.35, false, 0.9, 0))


## 별의 인도(수호 성직자): 4초 동안 받은 아군을 따라다니며 1초마다 아군 회복 + 적 피해
func aw_star(al: Node2D, hv: float) -> void:
	var v := xv() * (shk if shadow else 1.0)
	if v <= 0.0 or al == null:
		return
	SheetFX.attach(al, "pri_save_heal", 110.0, 4.0, Vector2(0, -34), 0.45, true)
	for n in 4:
		later(float(n + 1), func():
			if not is_instance_valid(al) or al.dead:
				return
			var c := al.position
			FX.ring(w.fx_layer, c, 200, Color(1, 0.95, 0.6, 0.6), 0.45)
			for x in allies(99999):
				if x.position.distance_to(c) <= 200.0:
					heal_ally(x, hv * v)
			for e in _in(c, 200):
				e.take_hit(hv * v, true, p, false))
	if Meta.awk2("c_xholy"):   # Lv : 2 별이 사라질 때 터져요
		var big := hv * 0.2 * (shk if shadow else 1.0)
		later(4.15, func():
			if not is_instance_valid(al) or al.dead:
				return
			var c := al.position
			for x in allies(99999):
				if x.position.distance_to(c) <= 200.0:
					shield_ally(x, big)
			aw_blast(c, 200.0, big, true, Color(1, 0.95, 0.6), "pri_meteor_hit"))


## 하늘의 창(심판): 신앙의 불꽃이 유성을 부를 때 빛의 창 3자루
func aw_spears() -> void:
	var v := xv() * (shk if shadow else 1.0)
	var ts := near_list(p.position, 600, 3) if v > 0.0 else []
	if ts.is_empty():
		return
	var d := p.skill_dmg(0) * v
	var sp := "jdg_spear" if SheetFX.has("jdg_spear_proj") else ""
	for n in 3:
		var t: Enemy = ts[n % ts.size()]
		later(0.15 * n, func():
			if p.dead or not is_instance_valid(t):
				return
			var pr := shoot((t.position - p.position).angle(), d, true, sp, 1000, 760, 0, 12)
			pr.home = t
			pr.col = Color(1, 0.95, 0.6)
			pr.hit_fx = "jdg_spear_hit"
			pr.hit_fx_r = 40.0
			if Meta.awk2("c_xjudge"):   # Lv : 2 맞은 자리에 작은 낙인
				pr.on_hit = func(e): _brand(e.position, 80.0, 2.0, p.skill_dmg(1) * 0.5))


## 도끼 되받기(투척 도끼): 도끼를 줍거나 돌아온 회전 도끼를 받을 때
func aw_axe() -> void:
	var v := xv()
	if v <= 0.0 or Game.build != "axe":
		return
	p.cd[2] = maxf(0.0, p.cd[2] - 1.0)
	aw_big = Meta.awk2("c_xaxe")   # Lv : 2 다음 기본 공격이 바로 큰 도끼 (player._land_attack)
	aw_blast(p.position, 150.0, (2 + _ad()) * (1.0 + V("ba_heavy") / 100.0) * v, false, Color(1, 0.7, 0.4), "barb_cleave")


## 응징의 방패(수호 서약): 도발의 함성이 끝날 때
func aw_shield() -> void:
	if p.dead:
		return
	aw_blast(p.position, 180.0, float(p.stats.hp) * xv() * (1.0 + 0.1 * mini(10, _aw_n)), true, Color(1, 0.9, 0.6), "pal_taunt")
	w.shake(4)


## 번지는 불협(불협화음)
func aw_spread(e: Enemy) -> void:
	var v := xv()
	if v <= 0.0:
		return
	var o := nearest(e.position, 260, [e])
	if o == null:
		if not e.dead:
			e.take_hit(_ap() * v, true, p, false)
		return
	FX.line(w.fx_layer, e.position + Vector2(0, -24), o.position + Vector2(0, -24), Color(0.85, 0.6, 1), 3, 0.3, true)
	o.take_hit(_ap() * v, true, p, false)
	later(0.15, func():
		if is_instance_valid(o):
			add_dis(o))


## 초월 소환(소환 강령술사): 해골 하나 → 망령군주, 밴시 → 비명녀, 지옥불 정령 → 용암 심장 골렘
func aw_up(s: Summon) -> void:
	var v := xv()
	if v <= 0.0 or Game.build != "summon":
		return
	if s.kind == "skel" and pets.filter(func(x): return is_instance_valid(x) and x.up and not x.dead).size() >= (2 if Meta.awk2("c_xsummon") else 1):   # Lv : 2 해골 둘까지
		return
	s.up = true
	var f := s.dmg_fn
	s.dmg_fn = func(): return f.call() * (1.0 + v)
	match s.kind:
		"skel":
			s.pierce = 99
			s.curse_r = Summon.CURSE_R
			say("망령군주", Color(0.8, 0.6, 1))
		"banshee":
			s.pierce = 99
		"hell":
			s.on_shot = func(e):
				var c: Vector2 = e.position
				for x in _in(c, 90):
					if x != e:   # 정령 공격처럼 절반 물리 + 절반 마법
						x.take_hit(f.call() * (1.0 + v) * 0.25, false, p, false)
						x.take_hit(f.call() * (1.0 + v) * 0.25, true, p, false)
				SheetFX.area(w.fx_layer, "nec_fire_hit", c + Vector2(0, -16), 90.0, 0.4, false, 0.8, 0)


## 투기장의 함성: 검투사 Q 추가 횟수 (+0~+5 → 1·1·2·2·2·3번), 피해 증가는 player.skills_bonus
func _glad_more() -> int:
	return Meta.GLAD_N[Meta.rune_lv("c_glad") - 1] if p.hero == "glad" and Meta.core_v("c_glad") > 0.0 else 0


## 사냥꾼의 표식: 맞은 적이 4초간 받는 피해 증가 (다른 표식과 더해요)
func trk_mark(e) -> void:
	var cv := Meta.core_v("c_trk")
	if p.hero == "trk" and cv > 0.0 and is_instance_valid(e):
		e.cmark = cv
		e.cmark_t = 4.0


## 신성한 방벽: 성기사 Q가 맞으면 보호막 (최대 체력 50%까지)
## 성기사 회복: 몸 위로 올라가는 빛 나선
func _pal_heal_fx(al: Node2D) -> void:
	if SheetFX.has("pal_heal") and is_instance_valid(al):
		SheetFX.attach(al, "pal_heal", 80.0, 0.8, Vector2(0, -30), 0.85)


func _pal_core() -> void:
	var cv := Meta.core_v("c_pal")
	if p.hero != "pal" or cv <= 0.0:
		return
	var mx: float = float(p.stats.hp)
	p.shield = maxf(p.shield, minf(mx * 0.5, p.shield + mx * cv))   # 이미 50%가 넘으면 깎지 않아요
	if Meta.awk2("c_pal"):   # Lv : 2 체력 비율이 가장 낮은 아군도 (그 아군 최대 체력의 50%까지)
		var lo := lowest_ally(false)
		if lo and lo.shield < float(lo.stats.hp) * 0.5:
			lo.add_shield(mx * cv)
	FX.ring(w.fx_layer, p.position, 26, Color(1, 0.88, 0.54), 0.4)


## 신비로운 유성: 혼자 할 때는 가까운 적에게 (용병이 있어도). 멀티에서는 체력 비율이 가장 낮은 동료(사람)에게 보호막 (3 + 주문력 60%)
func _meteor(to_ally := true, nth := 0) -> void:
	# 용병에게는 보내지 않아요: 혼자 할 때는 용병이 있어도 늘 적에게 떨어져요
	if to_ally and Net.online:   # 멀티: 적에게 떨어지지 않아요 (혼자일 때만). 대신 체력 비율이 가장 낮은 동료(사람, 용병 빼고)에게 보호막
		var a := _lowest_person()
		if a != null:
			FX.beam(w.fx_layer, a.position, Color(0.75, 0.7, 1), 20)
			later(0.15, func():
				if is_instance_valid(a):
					shield_ally(a, 3 + 0.6 * _ap()))
		return
	# 유성우: 여러 개면 서로 다른 적에게
	var near: Array = _in(p.position, 500)
	near.sort_custom(func(a, b): return a.position.distance_to(p.position) < b.position.distance_to(p.position))
	if near.is_empty():
		return
	var e: Enemy = near[nth % near.size()]
	var c := e.position
	var md := (3 + 0.9 * _ap()) * (1.0 + V("ph_big") / 100.0)
	var fancy := SheetFX.has("pri_meteor_fall")
	if fancy:   # 비스듬히 떨어지는 빛 유성 (그림이 오른쪽 아래를 향해요)
		SheetFX.fly(w.fx_layer, "pri_meteor_fall", c + Vector2(-150, -260), c + Vector2(0, -20), 0.15, 90.0)
	else:
		FX.beam(w.fx_layer, c, Color(0.75, 0.7, 1), 20)
	later(0.15, func():
		for x in _in(c, 90):
			x.take_hit(md, true, p, false)
		if fancy:
			SheetFX.area(w.fx_layer, "pri_meteor_hit", c, 90.0, 0.45)
		else:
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


## 그림자 세계수 소환수: 체력·피해 40%, 어둡게
func _weaken(s: Summon) -> void:
	var f := s.dmg_fn
	if f.is_valid():
		s.dmg_fn = func(): return f.call() * 0.4
	var af := s.aura_fn
	if af.is_valid():
		s.aura_fn = func(): return af.call() * 0.4
	if not s.inv:
		s.set_hp_k(s.hp_k * 0.4, s.hp_base * 0.4)
	s.modulate = Color(0.6, 0.5, 0.85, 0.85)
	s.label = "그림자"


func _summon(kind: String, at: Vector2) -> Summon:
	var s := Summon.new()
	s.world = w
	s.kind = kind
	s.position = at
	w.ent_layer.add_child(s)
	FX.burst(w.fx_layer, at, Color(0.7, 0.6, 0.9), 14, 140)
	return s


func _cone(a: float, length: float, half: float, d: float, magic: bool, col: Color, art := "") -> Array:
	var got: Array = []
	for e in _in(p.position, length):
		var da := absf(angle_difference(a, (e.position - p.position).angle()))
		if da <= half or e.position.distance_to(p.position) < 40:
			got.append(e)
			hit(e, d, magic)
	if not SheetFX.shown(art):   # 새 그림이 있으면 예전 칼자국은 그리지 않아요
		FX.slash(w.fx_layer, p.position + Vector2.from_angle(a) * 60, a, 90, col)
		FX.slash(w.fx_layer, p.position + Vector2.from_angle(a) * 100, a, 110, col)
	return got


## 쌍검 E·R 로 적 옆에 내려서는 자리: 왼쪽·오른쪽을 번갈아 (적보다 조금 위까지) → 얼굴이 보여요
## 아무 방향이나 고르면 적 아래쪽에 서서 등만 보이는 때가 절반이었어요. 벽이면 반대쪽, 둘 다 벽이면 아무 데나
func _dance_side(e: Enemy, s: int) -> Vector2:
	var r: float = e.radius + 18
	for i in 2:
		var a := randf_range(-0.7, 0.15)
		var v := Vector2(cos(a) * (1.0 if (s + i) % 2 == 0 else -1.0), sin(a)) * r
		if w.can_land(e.position + v):
			return v
	return Vector2.from_angle(randf() * TAU) * r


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
			var side := _dance_side(e, s)
			FX.line(w.fx_layer, p.position + Vector2(0, -20), e.position + side + Vector2(0, -20), Color(0.85, 0.95, 1, 0.4), 2, 0.12)
			var was: Vector2 = p.sprite.global_position
			teleport(e.position + side)
			p.face = (e.position - p.position).angle()
			p.sprite.face = p.face
			var kd := s % 3 if splash > 0 else (1 if s == n - 1 else 0)   # 0 가로 · 1 교차해 내려 긋기 · 2 두 검 찌르기. 칼춤 마지막은 내려 긋기
			p.sprite.play_air(kd, 0.18 if splash > 0 or s == n - 1 else 0.13)
			p.sprite.streak(was, p.sprite.global_position)   # 지나온 길에 잔상 (전에는 흰 막대기만 길게 남았어요)
			var keep := _mul
			_mul = m
			if splash > 0:
				for x in _in(e.position, splash):
					hit(x, d, false)
			else:
				hit(e, d, false)
			_mul = keep
			if splash > 0:   # 천검난무: 얽힌 칼날
				SheetFX.play(w.fx_layer, "dual_storm", e.position + Vector2(0, -24), 2.0 * (splash + 30.0) / SheetFX.fill("dual_storm"), 0.35, 0.0, 1.0, 0.95, 5, 7, false)   # 흩어지는 칼날 잔상(6~8칸)만
			elif s == n - 1:   # 칼춤 마지막 일격: X자 내려찍기
				SheetFX.area(w.fx_layer, "dual_dance_last", e.position + Vector2(0, -20), 70.0, 0.4, false, 0.9, 0)
			else:
				SheetFX.area(w.fx_layer, "dual_dance_hit", e.position + Vector2(0, -20), 55.0, 0.3, false, 0.9, 0)
			if splash > 0:   # 몸동작과 같은 모양의 칼자국을 적 위에 (전에는 흰 줄이 아무 방향으로나 나왔어요)
				SheetFX.dual(w.fx_layer, [3, 1, 0][kd], e.position + Vector2.from_angle(p.face) * 10.0 + Vector2(0, -22), p.face, 0.9))


func _mine(c: Vector2, d: float) -> void:
	var ml: Array = (shadow_mines if shadow else mines).filter(func(x): return is_instance_valid(x))
	if ml.size() >= mine_max():
		ml[0].queue_free()
		ml.remove_at(0)
	var z := Zone.new()
	z.world = w
	z.position = c
	z.r = 40
	z.life = 60.0
	z.every = 0.1
	z.col = Color(1, 0.4, 0.3)
	SheetFX.area(w.fx_layer, "sni_mine_summon", c, 45.0, 0.6, false, 0.9, 1)
	var m := _mul
	z.on_tick = func(hs):
		if z._t < 0.5 or (hs.is_empty() and not z.has_meta("force")):
			return
		var keep := _mul
		_mul = m
		for e in aoe(c, 110.0 * (1.0 + V("sn_ea") / 100.0), d, true, Color(1, 0.55, 0.3), false, "sni_mine_hit"):
			e.stun = maxf(e.stun, 1.0 + (0.5 if A("sn_est") > 0 else 0.0))
		_mul = keep
		Sfx.play("explosion_small", c)
		if SheetFX.has("sni_mine_hit"):
			SheetFX.area(w.fx_layer, "sni_mine_hit", c, 110.0 * (1.0 + V("sn_ea") / 100.0), 0.5)
		else:
			FX.burst(w.fx_layer, c, Color(1, 0.6, 0.3), 20, 200)
		z.queue_free()
		if A("sm_chain") > 0:   # 연쇄 지뢰: 250 안의 다른 지뢰도 터뜨려요
			for o in mines + shadow_mines:
				if is_instance_valid(o) and o != z and o.position.distance_to(c) < 250 and not o.is_queued_for_deletion():
					o._t = maxf(o._t, 0.5)
					o.set_meta("force", true)
	w.fx_layer.add_child(z)
	ml.append(z)
	if shadow:
		shadow_mines = ml
	else:
		mines = ml


## spr: 음파 그림 (E 음파 = bard_sonic, W 날카로운 화음 = bard_chord, 대합창 = bard_wave). 없으면 bard_wave → 원래 원
func _sonic(a: float, d: float, spr := "bard_wave") -> void:
	if not SheetFX.has(spr + "_proj"):
		spr = "bard_wave" if SheetFX.has("bard_wave_proj") else ""
	var pr := shoot(a, d, true, spr, 760, 520, 99, 16)   # 퍼져 나가는 음파 그림
	pr.col = Color(0.8, 0.65, 1)
	var sl := V("bd_eslow") if A("bd_eslow") > 0 else 1.5
	pr.on_hit = func(e):
		e.slow = maxf(e.slow, sl)
		add_dis(e)


## 불협의 울림: 1스택. 스택은 계속 쌓이고 (6초 안에 다시 못 쌓으면 모두 사라져요), 3스택마다 — 빠른 울림이면 2스택마다 — 터져요.
## 쌓인 스택은 피날레가 모두 써서 스택마다 피해를 올려요
func add_dis(e: Enemy) -> void:
	if p.pas != "discord" or e == null or e.dead:
		return
	e.dis += 1
	e.dis_t = 6.0
	if e.dis % (2 if A("bd_fast") > 0 else 3) == 0:
		var c: Vector2 = e.position
		var bd := (2 + 0.6 * _ap()) * (1.0 + V("bd_big") / 100.0)
		for x in _in(c, 120):
			x.take_hit(bd, true, p, false)
		if SheetFX.has("bard_dis_burst"):   # 불협 터짐: 빨강·파랑 일그러진 폭발
			SheetFX.area(w.fx_layer, "bard_dis_burst", c + Vector2(0, -20), 120, 0.4)
		else:
			FX.ring(w.fx_layer, c, 120, Color(0.85, 0.6, 1), 0.35)
		aw_spread(e)


func res_cap() -> int:
	return 7 if A("bh_max") > 0 else 5


## 과충전에 필요한 스킬 수 (전술 지휘 증강: 폭격 중 −1)
func charge_need() -> int:
	return maxi(1, (2 if A("sm_ch") > 0 else 3) - (1 if A("sn_rp") > 0 and p.buff.has("bomb") else 0))


func faith_cap() -> int:
	return 4 if A("pj_hot") > 0 else 5


## 모든 소환수 피해 배율 (소환물 피해 아이템 + 망자의 힘 증강, 합연산)
func pet_mul() -> float:
	return 1.0 + float(p.stats.get("pet", 0.0)) + V("ns_pow") / 100.0


## 다른 자리에서 쏘는 스킬 투사체 (갈라지는 화살·되돌아오는 망치·불씨 등)
func _shoot_from(at: Vector2, a: float, d: float, magic: bool, dist: float) -> Projectile:
	var pr := Projectile.new()
	pr.world = w
	pr.position = at
	pr.vel = Vector2.from_angle(a) * 800
	pr.dmg = d
	pr.magic = magic
	pr.max_dist = dist
	pr.crit_ok = false
	pr.col = Color(0.75, 0.6, 1) if magic else Color(1, 0.85, 0.5)
	pr.hit_fn = func(e): return _late_hit(e, d, magic)
	w.proj_layer.add_child(pr)
	return pr


## 매직 미사일 패시브: 다른 스킬을 쓸 때마다 미사일이 저절로 한 발 나가요 (피해 60%, 오버플로우 중에는 100%)
func _echo_missile() -> void:
	if not p.skill_unlocked(0):
		return
	var r := 1.0 if p.buff.has("overflow") else 0.6
	var aim := _cur_aim
	var keep: String = w.dmg_tag
	w.dmg_tag = "Q"   # 피해 집계는 매직 미사일로
	later(0.1, func():
		var k: Dictionary = p.skill_def(0)
		var cb := float(k.cb) * 2.0 + float(k.csc) * (_ap() + _ad())
		_missile(aim, p.skill_dmg(0) * r, cb * r, false)
		Sfx.play("magic_bolt", p.position, -7.0))
	w.dmg_tag = keep


## 매직 미사일: 가까운 적을 쫓아가는 미사일. 치명타면 치명타 공식으로.
func _missile(aim: Vector2, d: float, crit_d: float, true_dmg: bool) -> void:
	var e0 := nearest(aim, 250)
	if e0 == null:
		e0 = nearest(p.position, 450)
	var a := (aim - p.position).angle() if e0 == null else (e0.position - p.position).angle()
	var pr: Projectile = p._shoot(a, d, true, "arc_missile" if SheetFX.has("arc_missile_proj") else "eorb", 820)
	pr.max_dist = 470
	pr.hit_fx = "arc_mana_hit"
	pr.hit_fx_r = 34.0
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
	b.out_t = 0.5 * (1.0 + V("ba_far") / 100.0)
	w.proj_layer.add_child(b)


class Boom extends Node2D:
	var sk: Skills
	var dir := Vector2.RIGHT
	var d := 1.0
	var t := 0.0
	var back := false
	var hit_out: Array = []
	var hit_back: Array = []
	var out_t := 0.5
	var z0 := -1.0   # 던진 자리의 땅 높이

	func _physics_process(dt: float) -> void:
		t += dt
		var p: Player = sk.p
		if z0 < 0.0:
			z0 = Height.ground(sk.w.dungeon, position)
		if not back:
			position += dir * 900 * dt
			if t > out_t or not Height.shot_ok(sk.w.dungeon, position, z0):
				back = true
		else:
			var to := p.position - position
			if to.length() < 30:
				var cdv := p.skill_cd(2) * 0.4
				p.cd[2] = maxf(0.0, p.cd[2] - cdv)
				FX.text_at(sk.w.fx_layer, p.position + Vector2(0, -60), "도끼 회수", Color(0.9, 0.9, 1), 12)
				sk.aw_axe()
				queue_free()
				return
			position += to.normalized() * 1000 * dt
		var lst: Array = hit_back if back else hit_out
		for e in sk._in(position, 30):
			if not e in lst and Height.shot_hits(sk.w.dungeon, e.position, z0):
				lst.append(e)
				sk.hit(e, d, false)
		if t > 3.0:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var tx := DB.tex("res://art/fx/barb_axe_proj.png")
		if tx:   # 회전 도끼: 도는 손도끼 그림 (조금 크게)
			draw_set_transform(Vector2(0, -18), 0.0, Vector2.ONE)
			SheetFX.draw_loop(self, tx, t, 14.0, 78.0, 2)
			return
		draw_set_transform(Vector2(0, -18), t * 18.0, Vector2.ONE)
		draw_line(Vector2(-12, 0), Vector2(12, 0), Color(0.5, 0.35, 0.2), 4)
		draw_colored_polygon(PackedVector2Array([Vector2(6, -4), Vector2(16, -10), Vector2(16, 6), Vector2(6, 3)]), Color(0.85, 0.85, 0.9))
