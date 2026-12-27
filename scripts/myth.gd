extends RefCounted
## 신화 아이템 고유 효과 (data/it.json 의 t4 아이템, 설명은 각 아이템 "my")
## 플레이어가 하나 들고 있어요 (player.gd mf). 신화는 여러 개 살 수 있어서 Game.myths() 를 하나씩 모두 봐요.
## 대장간 "신화" 탭에서 사요 (같은 신화는 1개만)

var p: Node                 # Player
var t := {}                 # 남은 시간 (이름 → 초)
var n := {}                 # 스택·횟수
var _hit_p5 := {}           # 마나의 원천: 이번 시전에 추가 피해를 준 적
var _ex_hp := 0.0           # 추가 최대 체력 (calc 에서 적어 둬요, 타오르는 루비 반지)
var _aura := 0.0
var _dr := false            # 피해 감소 버프가 있었는지 (수호기사의 칠흑갑옷)
var _p3_ms := 0


func _init(pl: Node) -> void:
	p = pl


func on(id: String) -> bool:
	return Game.has_myth(id)


func _T(k: String) -> float:
	return float(t.get(k, 0.0))


func _N(k: String) -> int:
	return int(n.get(k, 0))


func _say(s: String, c := Color(1, 0.7, 0.3)) -> void:
	FX.text_at(p.world.fx_layer, p.position + Vector2(0, -78), s, c, 14)


# ---------------------------------------------------------------- 능력치 (player.gd calc)
## 곱하기 전에: 잠깐 붙는 버프·스택. 돌려주는 값 {adp, app, asb}
func stat_pre(s: Dictionary) -> Dictionary:
	var o := {"adp": 0.0, "app": 0.0, "asb": 0.0}
	for _id in Game.myths():   # 신화 여러 개: 하나씩 모두
		match _id:
			"m_a4":
				if _T("a4") > 0:
					s.ad += 0.5 * _N("a4")
					o.asb += 0.15 * _N("a4")
			"m_a6":
				if _T("a6as") > 0:
					o.asb += 0.5
				if _T("a6ms") > 0:
					s.ms += 0.3
			"m_a7":
				s.skd += 0.4
				s.buffp += 0.4
			"m_a9":
				if _T("a9ad") > 0:
					s.ad += 5.0
			"m_p1":
				o.app += 0.25
			"m_p4":
				if _T("p4ms") > 0:
					s.ms += 0.4
			"m_p11":
				if _T("p11a") > 0:
					s.ad += 2.0 * _N("p11a")
				if _T("p11b") > 0:
					s.ap += 2.0 * _N("p11b")
			"m_t2":
				var g := _N("t2")
				s.rg += 0.2 * g
				s.ar += 5.0 * int(g / 10)
				s.thf += 5.0 * int(g / 25)
	return o


## 곱한 뒤에: 다른 능력치로 바꾸는 효과. base = 영웅 기본값 (아이템·강화 빼고) {hp, mp, ad, ap, ar}
func stat_post(s: Dictionary, base: Dictionary) -> void:
	var eh: float = maxf(0.0, s.hp - base.hp)
	_ex_hp = eh
	for _id in Game.myths():   # 신화 여러 개: 하나씩 모두
		match _id:
			"m_a8":
				s.ad += floorf(eh / 40.0)
				s.ha += 0.05 * floorf(maxf(0.0, s.ad - base.ad) / 10.0)
			"m_p1":
				s.cs += 0.03 * floorf(s.ap / 5.0)
			"m_p5":
				s.ap *= 1.0 + 0.015 * floorf(maxf(0.0, s.mp - base.mp) / 100.0)
			"m_p7":   # 서로 다시 늘리지 않게 바꾸기 전 값으로
				var ea: float = maxf(0.0, s.ap - base.ap)
				s.ap += floorf(eh / 20.0)
				s.hp += ea * 5.0
			"m_p10":
				var k := 0.01 * floorf(eh / 10.0) + 0.01 * floorf(maxf(0.0, s.mp - base.mp) / 100.0)
				s.healp += k
				s.shp += k
			"m_t5":
				s.ad += floorf(maxf(0.0, s.ar - base.ar) / 20.0)


# ---------------------------------------------------------------- 매 틱
func tick(dt: float) -> void:
	if Game.myths().is_empty():
		return
	var re := false
	for k in t.keys():
		var v: float = t[k] - dt
		if v <= 0.0:
			t.erase(k)
			if k in ["a4", "a6as", "a6ms", "a9ad", "p4ms", "p11a", "p11b", "t2"]:
				if k in ["a4", "p11a", "p11b", "t2"]:   # 싸움이 끊기면(시간이 다 되면) 스택도 모두 사라져요
					n[k] = 0
				re = true
		else:
			t[k] = v
	if re:
		p.calc()
	for _id in Game.myths():   # 신화 여러 개: 하나씩 모두
		match _id:
			"m_a9":   # 피해 감소 버프가 새로 붙으면
				var dr: bool = p.buff.has("iron") or p.buff.has("guard")
				if dr and not _dr:
					t.a9dmg = 5.0
				_dr = dr
			"m_t4":
				if _T("t4r") > 0:
					p.hp = minf(p.stats.hp, p.hp + float(p.stats.hp) * 0.4 / 5.0 * dt)
			"m_t6":
				_aura += dt
				if _aura >= 0.5:
					_aura = 0.0
					for e in p.skills._in(p.position, 120):
						e.take_hit((5.0 + _ex_hp * 0.2) * 0.5, true, p, false)


# ---------------------------------------------------------------- 기본 공격이 맞았을 때 (skills.gd on_basic_hit)
func on_basic(e: Node) -> void:
	for _id in Game.myths():   # 신화 여러 개: 하나씩 모두
		match _id:
			"m_a1":
				n.a1 = mini(50, _N("a1") + 1)
			"m_a2":
				n.a2 = _N("a2") + 1
				if _N("a2") % 4 == 0:
					t.a2 = 3.0
					_say("요정왕: 반드시 치명타")
			"m_a4":
				n.a4 = mini(10, _N("a4") + 1)
				t.a4 = 3.0
				_recalc()
			"m_a6":
				if is_instance_valid(e) and bool(e.get("last_crit")):
					var was := _T("a6ms") > 0
					t.a6ms = 2.0
					if not was:
						_recalc()
			"m_a10":
				p.hp = minf(p.stats.hp, p.hp + 2.0)
				p.mp = minf(p.stats.mp, p.mp + 5.0)
			"m_p3":
				if p.hero in ["nec", "ele", "pri", "bard"] or p.pas == "weight":
					_p3_add(1)
			"m_p11":
				n.p11b = mini(5, _N("p11b") + 1)
				t.p11b = 2.0
				_recalc()
			"m_t5":
				if is_instance_valid(e) and not e.dead:
					e.take_hit(float(p.stats.ar) * 0.5, false, p, false)


## 능력치 다시 계산. 탄막처럼 한꺼번에 여럿을 맞힐 때는 모아서 끝에 한 번만 (렉 줄이기, skills.gd _barrage)
var hold := false
var _late := false
func _recalc() -> void:
	if hold:
		_late = true
	else:
		p.calc()


func release() -> void:
	hold = false
	if _late:
		_late = false
		p.calc()


func _p3_add(k: int) -> void:
	if _N("p3") >= 10:
		return
	n.p3 = mini(10, _N("p3") + k)
	if _N("p3") >= 10:
		_say("마력과다! 다음 공격 +50%", Color(0.7, 0.6, 1))


# ---------------------------------------------------------------- 스킬을 썼을 때 (player.gd cast, skills.cast 다음)
## 스킬을 쓰기 바로 전 (player.gd cast, skills.cast 앞): 스킬 첫 타부터 효과가 들어가야 하는 것
func before_cast(_i: int) -> void:
	for _id in Game.myths():   # 신화 여러 개: 하나씩 모두
		match _id:
			"m_a1":   # 학살자의 쌍검: 10스택 이상이면 이번 스킬 첫 타 +스택×3%, 다음 타부터 +스택×0.8% (1.2초)
				if _N("a1") >= 10:
					t.a1 = 1.2
					n.a1k = _N("a1")
					n.a1h = 0
					_say("학살 %d중첩" % _N("a1"), Color(1, 0.4, 0.35))
				n.a1 = 0


func on_cast(i: int, cost: float, aim: Vector2) -> void:
	for _id in Game.myths():   # 신화 여러 개: 하나씩 모두
		match _id:
			"m_a5":
				n.a5 = mini(7, _N("a5") + 1)
				if _N("a5") >= 7 and _T("a5cd") <= 0:
					var e = p.skills.nearest(p.position, 700)
					if e != null:
						n.a5 = 0
						t.a5cd = 25.0
						e.take_hit(float(p.stats.ad) * 7.77, false, p)
						FX.ring(p.world.fx_layer, e.position, 60, Color(1, 0.3, 0.2), 0.5)
						FX.burst(p.world.fx_layer, e.position, Color(1, 0.4, 0.2), 30, 260)
						_say("종말!", Color(1, 0.35, 0.25))
			"m_a6":
				t.a6as = 3.0
				p.calc()
			"m_a10":
				if cost > 0:
					p.hp = minf(p.stats.hp, p.hp + cost * 0.05)
			"m_p2":
				if _T("p2cd") <= 0 and randf() < (0.15 if i == 3 else 0.3):
					t.p2cd = 5.0
					p.cd[i] = 0.0
					_say("재사용 대기시간 초기화!", Color(0.6, 0.85, 1))
			"m_p4":
				if _T("p4sl") <= 0:
					t.p4sl = 2.0
					for e in p.skills._in(p.position, 200):
						e.slow = maxf(e.slow, 1.5)
					FX.ring(p.world.fx_layer, p.position, 200, Color(0.6, 1, 0.8), 0.4)
			"m_p5":
				if cost > 0:
					t.p5 = 1.2
					n.p5d = int(round(cost * 0.35 * 10.0))
					_hit_p5.clear()
			"m_p6":
				_shadow(i, aim)
			"m_p9":
				n.p9 = _N("p9") + 1
				if _N("p9") % 3 == 0:
					t.p9 = 2.0
					_say("생명수: 피해 +30%", Color(0.5, 1, 0.7))
					var al: Node2D = p.skills.nearest_ally()   # 가장 가까운 아군(용병·멀티의 다른 사람)도 함께
					if al:
						p.skills.buff_ally(al, "m_p9", 2.0)
						FX.ring(p.world.fx_layer, al.position, 40, Color(0.5, 1, 0.7), 0.4)
						if al is Merc:
							FX.text_at(p.world.fx_layer, al.position + Vector2(0, -72), "피해 +30%", Color(0.5, 1, 0.7), 12)
			"m_p11":
				n.p11a = mini(5, _N("p11a") + 1)
				t.p11a = 3.0
				p.calc()
			"m_t3":
				if cost > 0:
					p.skills.add_shield(cost * 0.5)
				if randf() < 0.2:
					p.skills.add_shield(float(p.stats.ar) * 0.1)


## 그림자 세계수: 0.3초 뒤 같은 스킬을 피해 40% 로 한 번 더 (이동기·돌진 스킬은 빼요)
func _shadow(i: int, aim: Vector2) -> void:
	if _T("p6cd") > 0 or Game.is_move_sk(i) or p.skill_def(i).has("dash"):
		return
	t.p6cd = 4.0
	p.skills.later(0.3, func():
		if p.dead:
			return
		var keep: float = p.cd[i]
		p.skills.shadow = true
		p.world.dmg_tag = "QWER"[i]
		p.skills.cast(i, aim)
		p.world.dmg_tag = ""
		p.skills.shadow = false
		p.cd[i] = keep
		FX.burst(p.world.fx_layer, p.position, Color(0.35, 0.25, 0.5), 18, 160)
		_say("그림자", Color(0.7, 0.6, 0.9)))


# ---------------------------------------------------------------- 스킬 피해 (skills.gd hit)
## 요정왕의 대검: 3초 동안 기본 공격이 무조건 치명타 (player.gd _basic_attack 이 물어봐요)
func sure_crit() -> bool:
	return _T("a2") > 0


## 맞히기 전: [피해, 치명타] 를 돌려줘요
func skill_mod(d: float, crit: bool) -> Array:
	for _id in Game.myths():   # 신화 여러 개: 하나씩 모두
		match _id:
			"m_a1":
				if _T("a1") > 0:
					d *= 1.0 + _N("a1k") * (0.03 if _N("a1h") == 0 else 0.008)
					n.a1h = _N("a1h") + 1
			"m_a2":
				if _T("a2") > 0 and p.pas == "resonate":   # 스킬 치명타는 비전 마법만
					var cdm := float(p.stats.cdm)
					if crit:
						d *= (1.9 + cdm) / (1.5 + cdm)
					else:
						d *= 1.9 + cdm
						crit = true
	return [d, crit]


## 맞힌 뒤: got = 실제로 준 피해
func on_skill_hit(e: Node, got: float, magic: bool) -> void:
	var i: int = p.skills._cur_i
	for _id in Game.myths():   # 신화 여러 개: 하나씩 모두
		match _id:
			"m_a3":
				var k := "a3_%d" % i
				if got > 0 and _T(k) <= 0:
					t[k] = 15.0
					p.skills.heal(got * 0.2)
					p.mp = minf(p.stats.mp, p.mp + got * 0.4)
			"m_p3":
				if magic and Time.get_ticks_msec() - _p3_ms > 200:
					_p3_ms = Time.get_ticks_msec()
					_p3_add(3)
			"m_p4":
				if _T("p4cd") <= 0:
					t.p4cd = 4.0
					t.p4ms = 2.0
					p.calc()
			"m_p5":
				if _T("p5") > 0 and is_instance_valid(e) and not e.dead and not _hit_p5.has(e.get_instance_id()):
					_hit_p5[e.get_instance_id()] = true
					e.take_hit(_N("p5d") / 10.0, true, p, false, false, true)


## 스킬 범위 배율 (skills.gd _in, 스킬을 쓰는 동안만)
func range_k() -> float:
	return 1.4 if Game.has_myth("m_p4") else 1.0


# ---------------------------------------------------------------- 주는 피해 전체 (enemy.gd take_hit, 고정 피해 빼고)
func out_mul() -> float:
	var m := 1.0
	for _id in Game.myths():   # 신화 여러 개: 하나씩 모두
		match _id:
			"m_a9":
				if _T("a9dmg") > 0:
					m *= 1.35
			"m_p9":
				if _T("p9") > 0:
					m *= 1.3
			"m_p3":
				if _N("p3") >= 10:
					n.p3 = 0
					m *= 1.5
	return m


## 내 생명수의 성배가 켜져 있는지 (아군 것과 겹치지 않게)
func chalice() -> bool:
	return _T("p9") > 0.0 and Game.has_myth("m_p9")


# ---------------------------------------------------------------- 받는 쪽
## 맞았을 때 (player.gd take_hit, 체력을 깎은 다음). 쓰러질 피해면 true 를 돌려주면 살아남아요
func on_hurt(d: float) -> bool:
	for _id in Game.myths():   # 신화 여러 개: 하나씩 모두
		match _id:
			"m_t1":
				if d > 0 and p.hp > 0:
					p.hp = minf(p.stats.hp, p.hp + 3.0)
			"m_t2":
				if d > 0:
					n.t2 = mini(50, _N("t2") + 1)
					t.t2 = 10.0
					p.calc()
			"m_t4":
				if p.hp <= 0 and _T("t4d") <= 0:
					t.t4d = 45.0
					p.hp = maxf(1.0, p.hp + d * 0.8)
					p.buff["inv"] = 3.0
					FX.ring(p.world.fx_layer, p.position, 80, Color(1, 0.6, 0.3), 0.8)
					_say("오크 족장: 버텨냈다!", Color(1, 0.6, 0.3))
					return true
				if p.hp > 0 and p.hp < float(p.stats.hp) * 0.3 and _T("t4l") <= 0:
					t.t4l = 35.0
					t.t4r = 5.0
					_say("오크 족장: 회복", Color(0.5, 1, 0.6))
	return false


## 내가 회복을 받았을 때 (skills.gd heal)
func on_healed() -> void:
	if Game.has_myth("m_a9"):
		var was := _T("a9ad") > 0
		t.a9ad = 10.0
		if not was:
			p.calc()


## 내가 보호막을 받았을 때 (game.gd shield_add)
func on_shielded() -> void:
	if Game.has_myth("m_a9"):
		t.a9dmg = 5.0


## 아군(나 말고)을 회복·보호막 했을 때 (skills.gd heal_ally · shield_ally)
func on_support(a: Node) -> void:
	if Game.has_myth("m_p8") and a != p:
		p.skills.buff_ally(a, "m_p8", 3.0)


# ---------------------------------------------------------------- 버프 칸 표시 (hud.gd _buff_bar)
## 지금 켜져 있는 신화 효과: [[이름, 설명, 남은 초(-1 = 시간 없음), 스택], ...]. 아이콘은 신화 아이템 그림
func show_list() -> Array:
	var o: Array = []
	var cur := [""]
	var add := func(nm: String, ds: String, tk: String, st := 0):
		var left := _T(tk) if tk != "" else -1.0
		o.append([nm, ds, left, st, cur[0]])   # 5번째: 신화 아이템 id (아이콘)
	for _id in Game.myths():   # 신화 여러 개: 하나씩 모두
		cur[0] = _id
		match _id:
			"m_a1":
				if _T("a1") > 0:
					add.call("학살", "이번 스킬 피해 증가 (%d중첩)" % _N("a1k"), "a1", _N("a1k"))
				elif _N("a1") > 0:
					add.call("학살 중첩", "10중첩 이상일 때 스킬 피해 +중첩×3%", "", _N("a1"))
			"m_a2":
				if _T("a2") > 0:
					add.call("요정왕", "기본 공격이 반드시 치명타 · 치명타 피해 +40%", "a2")
				else:
					add.call("요정왕 준비", "4번째 기본 공격마다 3초 동안 기본 공격이 반드시 치명타", "", _N("a2") % 4)
			"m_a4":
				if _T("a4") > 0:
					add.call("광란", "중첩당 공격력 +0.5 · 공격 속도 +15%", "a4", _N("a4"))
			"m_a5":
				if _T("a5cd") > 0:
					add.call("종말 대기", "다시 발동할 수 있을 때까지", "a5cd")
				elif _N("a5") > 0:
					add.call("종말 준비", "7번째 스킬마다 가까운 적에게 큰 피해", "", _N("a5"))
			"m_a6":
				if _T("a6as") > 0:
					add.call("질풍 (공격 속도)", "공격 속도 +50%", "a6as")
				if _T("a6ms") > 0:
					add.call("질풍 (이동 속도)", "이동 속도 +30%", "a6ms")
			"m_a9":
				if _T("a9ad") > 0:
					add.call("칠흑갑옷 (공격력)", "공격력 +5", "a9ad")
				if _T("a9dmg") > 0:
					add.call("칠흑갑옷 (피해)", "주는 피해 +35%", "a9dmg")
			"m_p2":
				if _T("p2cd") > 0:
					add.call("초기화 대기", "다시 초기화할 수 있을 때까지", "p2cd")
			"m_p3":
				if _N("p3") > 0:
					add.call("마력 과다", "10중첩이면 다음 공격 +50%", "", _N("p3"))
			"m_p4":
				if _T("p4ms") > 0:
					add.call("이동 속도", "이동 속도 +40%", "p4ms")
			"m_p5":
				if _T("p5") > 0:
					add.call("마나의 원천", "스킬이 처음 맞힌 적마다 추가 피해", "p5")
			"m_p6":
				if _T("p6cd") > 0:
					add.call("그림자 대기", "그림자가 다시 스킬을 따라 쓸 때까지", "p6cd")
			"m_p9":
				if _T("p9") > 0:
					add.call("생명수", "주는 피해 +30%", "p9")
				else:
					add.call("생명수 준비", "3번째 스킬마다 2초 동안 피해 +30%", "", _N("p9") % 3)
			"m_p11":
				if _T("p11a") > 0:
					add.call("공격력 중첩", "중첩당 공격력 +2", "p11a", _N("p11a"))
				if _T("p11b") > 0:
					add.call("주문력 중첩", "중첩당 주문력 +2", "p11b", _N("p11b"))
			"m_t2":
				if _T("t2") > 0:
					add.call("맞을수록 단단", "중첩당 체력 재생 +0.2 · 10중첩마다 방어력 +5", "t2", _N("t2"))
			"m_t4":
				if _T("t4r") > 0:
					add.call("오크 족장 회복", "5초 동안 최대 체력 40% 회복", "t4r")
				if _T("t4d") > 0:
					add.call("버텨내기 대기", "쓰러질 피해를 다시 버틸 수 있을 때까지", "t4d")
	return o
