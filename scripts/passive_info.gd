extends RefCounted
## 빌드 패시브 20개가 "지금 어떻게 적용되고 있는지". 아래 바 패시브 칸(hud.gd)과 캐릭터 창(info_win.gd)이 같이 써요.
## 숫자는 실제 계산식(player.gd · skills.gd)과 똑같이: 증강·강화 제단으로 바뀐 값까지 넣어요.
##
## state(p) → {
##   s   칸 아래 짧은 글 (7자쯤)      now  설명 창의 "지금" 줄
##   n, max  쌓인 수 / 최대 (max 0 = 쌓이는 패시브가 아님)
##   on  지금 효과가 있는지 (없으면 칸이 어두워요)   hot  다음 한 번이 특별함 · 최대로 쌓임 (칸이 빛나요)
##   left  남은 시간 0~1 (-1 = 시간 없음) }

const EL := {"fire": "화염", "frost": "서리", "bolt": "번개"}


static func state(p: Player) -> Dictionary:
	var o := {"s": "", "now": "", "n": 0, "max": 0, "on": true, "hot": false, "left": -1.0}
	var st: Dictionary = p.stats
	var ap := float(st.ap)
	var sk = p.skills
	var k := 1.0 + Game.sv("pas")   # 스킬 강화 제단: 패시브 효과 증가 (피의 사냥꾼·거리 비례 피해·속사 궁수만)
	match p.pas:
		"grit":
			o.n = mini(5, sk._in(p.position, 200).size())
			o.max = 5
			o.on = o.n > 0
			o.hot = o.n == 5
			o.s = "방어 +%d" % (2 * o.n)
			o.now = "주변 적 %d명 → 방어력 +%d" % [o.n, 2 * o.n]
		"gale":
			o.max = int(Game.av("du_gale")) if Game.al("du_gale") > 0 else 3
			o.n = p.gale_n if p.buff.has("gale") else 0
			o.hot = o.n >= o.max
			o.left = float(p.buff.get("gale", 0.0)) / 3.0 if o.n > 0 else -1.0
			o.s = "공격 속도 +%d%%" % (20 + 10 * o.n)
			o.now = "공격 속도 +20%%, 공격력 -10%% (항상) · 돌진 %d/%d중첩 → 공격 속도 +%d%% 더" % [o.n, o.max, 10 * o.n]
			if p.gale_c > 0:
				o.now += " · 다음 기본 공격 %d번이 섬광 찌르기 대기시간 -0.5초" % p.gale_c
			if Game.al("du_swift") > 0:
				o.now += " · 쌓인 동안 이동 속도 +%d%%" % int(Game.av("du_swift"))
		"mark":
			for e in p.world.enemies():
				if is_instance_valid(e) and not e.dead and e.vuln_t > 0.0:
					o.n += 1
			o.on = o.n > 0
			o.s = "표식 %d명" % o.n
			o.now = "표식이 붙은 적 %d명 · 표식이 붙으면 %d초간 받는 피해 +%d%%" % [o.n, int(Game.av("ts_markd")) if Game.al("ts_markd") > 0 else 4, int(Game.av("ts_mark")) if Game.al("ts_mark") > 0 else 10]
		"rapid":
			o.s = "치명 +%d%%" % int(round(15 * k))
			o.now = "항상 적용: 치명타 확률 +%s%%, 치명타 피해 +%s%% → 지금 치명타 확률 %d%%" % [_n(15 * k), _n(7.5 * k), int(round(minf(1.0, float(st.cr)) * 100))]
		"range":
			var t = p.target if p.target != null else p.atk_to
			var ok: bool = t != null and is_instance_valid(t) and not t.dead
			var m := int(round((p.range_mul(t if ok else null) - 1.0) * 100))
			o.on = m > 0
			o.s = "거리 +%d%%" % m
			var near := 50 if Game.al("sn_p2") > 0 else 0
			o.now = ("대상까지 거리 %d → 피해 +%d%%" % [int(p.position.distance_to(t.position)), m]) if ok else ("폭격 중 → 피해 +%d%%" % m if m > 0 else "대상이 없습니다")
			o.now += " (%d부터 세지고 %d 넘으면 최대) · 치명타 피해 +%s%% (항상)" % [400 - near, 500 - near, _n(30 * k)]
		"overcharge":
			o.max = sk.charge_need()
			o.hot = p.buff.has("charged")
			o.n = o.max if o.hot else mini(p.charge_n, o.max)
			o.s = "폭발!" if o.hot else "%d / %d" % [o.n, o.max]
			o.now = "다음 기본 공격이 마법 폭발!" if o.hot else "스킬 %d/%d번 씀" % [o.n, o.max]
			o.now += " · 폭발 피해 %s (반경 %d) · 기본 공격마다 마법 피해 +%s" % [_n(4 + 0.8 * ap), int(Game.av("sm_big")) if Game.al("sm_big") > 0 else 90, _n(ap * (Game.av("sm_atk") / 100.0 if Game.al("sm_atk") > 0 else 0.5))]
		"meteor":
			var c := int(Game.av("ph_two")) if Game.al("ph_two") > 0 else 1
			if Net.online:
				o.s = "보호막 %s" % _n(3 + 0.6 * ap, true)
				o.now = "멀티: 스킬을 쓰면 체력이 가장 낮은 동료에게 보호막 %s%s" % [_n(3 + 0.6 * ap), " × %d번" % c if c > 1 else ""]
			else:
				var md := (3 + 0.9 * ap) * (1.0 + Game.av("ph_big") / 100.0)
				o.s = "피해 %s" % _n(md, true)
				o.now = "스킬을 쓰면 가까운 적에게 유성 %d개 (1개 피해 %s)" % [c, _n(md)]
		"faith":
			o.max = sk.faith_cap()
			o.n = mini(p.faith, o.max)
			o.hot = o.n >= o.max
			o.on = o.n > 0
			o.s = "준비!" if o.hot else "%d / %d" % [o.n, o.max]
			o.now = "%s · 유성 %d개 (1개 피해 %s)" % ["다음 스킬에 유성이 함께 떨어집니다!" if o.hot else "신앙 %d/%d" % [o.n, o.max], int(Game.av("pj_met")) if Game.al("pj_met") > 0 else 3, _n(3 + 0.9 * ap)]
		"lore":
			var c := 0.75 if Game.al("nm_conv") > 0 else 0.5
			o.s = "주문 +%s" % _n(float(st.ad) * c)
			o.now = "공격력 %s의 %d%% → 주문력 +%s, 그 다음 최종 주문력 +%d%% → 지금 주문력 %s" % [_n(float(st.ad)), int(c * 100), _n(float(st.ad) * c), int(Game.av("nm_lore")) if Game.al("nm_lore") > 0 else 20, _n(ap)]
		"lord":
			var mp := float(st.mp)
			o.max = 3
			var ln: Array = []
			for q in [[600, "해골·밴시 +1"], [900, "해골 불화살"], [1200, "밴시 비명"]]:
				var open: bool = mp >= q[0]
				o.n += int(open)
				ln.append("%s %s%s" % ["✓" if open else "✗", q[1], "" if open else " (마나 %d 더)" % int(ceil(q[0] - mp))])
			o.on = o.n > 0
			o.hot = o.n == 3
			o.s = "열림 %d/3" % o.n
			o.now = "최대 마나 %d · %s" % [int(mp), " · ".join(ln)]
		"blood":
			var bk := p.blood_k()
			var m := p.blood_mul()
			o.on = bk > 0.01
			o.hot = bk >= 1.0
			o.s = "공격 속도 +%d%%" % int(40 * bk * m)
			o.now = "체력 %d%% → 공격 속도 +%d%%, 생명력 흡수 +%d%% · 적중하면 체력 %s 회복" % [int(100 * p.hp / float(st.hp)), int(40 * bk * m), int(10 * bk * m), _n(p.vamp_amt())]
		"axes":
			var need := 3 if Game.al("ba_wrist") > 0 else 4
			_count(o, p, need, "큰 도끼!")
			o.now = "%s (피해 %s) · 적중하면 체력 %s 회복" % ["다음 기본 공격에 꿰뚫는 도끼!" if o.hot else "기본 공격 %d/%d · %d번째에 꿰뚫는 도끼" % [o.n, need, need], _n((2 + float(st.ad)) * (1.0 + Game.av("ba_heavy") / 100.0)), _n(p.vamp_amt())]
			if p.buff.has("axe"):
				o.now += " · 도끼를 주워 공격 속도 +20%"
		"cannon":
			var b := int(Game.av("gc_heavy")) if Game.al("gc_heavy") > 0 else roundi(p.CANNON_BAS * 100.0)
			o.s = "피해 +%d%%" % b
			var hit := float(st.ad) * (1.0 + p.basic_bonus())
			var up := float(st["as"]) / (float(p.def["as"]) * p.CANNON_AS) - 1.0   # 장비·증강·레벨로 오른 공격 속도
			o.now = "기본 공격 1번 %s 피해, 주변(반경 %d) %s · 1초에 %.2f번 (오른 공격 속도 +%d%%)" % [_n(hit), 95 if Game.al("gc_boom") > 0 else 70, _n(hit * 0.35), 1.0 / p._attack_interval(), roundi(up * 100.0)]
		"twin":
			var h := int(Game.av("gt_hit")) if Game.al("gt_hit") > 0 else 60
			o.s = "2발 %d%%" % h
			o.now = "항상 적용: 기본 공격 한 번에 2발, 한 발에 %d%% (합쳐서 %d%%)" % [h, h * 2]
		"weight":
			var need := 2 if Game.al("pm_w2") > 0 else 3
			_count(o, p, need, "빛 폭발!")
			o.now = "%s (반경 80, 피해 %s) · 기본 공격은 마법 피해" % ["다음 기본 공격에 빛 폭발!" if o.hot else "기본 공격 %d/%d · %d번째에 빛 폭발" % [o.n, need, need], _n((1 + 0.4 * ap) * (1.0 + Game.av("pm_wd") / 100.0))]
		"oath":
			o.s = "방어 +20"
			o.now = "항상 적용: 최대 체력 +20%%, 방어력 +20 → 지금 최대 체력 %d, 방어력 %d" % [int(st.hp), int(st.ar)]
			var gv: Array = sk.oath_give(st)
			o.now += " · 기본 공격마다 아군 마나 +%s, 체력 +%s" % [_n(gv[0]), _n(gv[1])]
		"resonance":
			o.max = sk.res_cap()
			o.n = p.res_n if p.buff.has("res") else 0
			o.on = o.n > 0
			o.hot = o.n >= o.max
			o.left = float(p.buff.get("res", 0.0)) / 10.0 if o.n > 0 else -1.0
			var pc := int(round((p.res_mul() - 1.0) * 100))
			o.s = "회복 +%d%%" % pc
			o.now = "공명 %d/%d → 보호막·회복량 +%d%% · 공격력의 절반 → 주문력 +%s (항상) · 파티 마나 재생 +%d%% (항상)" % [o.n, o.max, pc, _n(float(st.ad) * 0.5), int(sk.SONG_MR * 100)]
		"discord":
			var need := 2 if Game.al("bd_fast") > 0 else 3
			var c := 0
			for e in p.world.enemies():
				if is_instance_valid(e) and not e.dead and e.dis > 0:
					c += 1
					o.n = maxi(o.n, e.dis)
			o.on = c > 0
			o.s = "불협 %d" % o.n
			o.now = "불협이 쌓인 적 %d명 (가장 많은 적 %d) · %d번 쌓일 때마다 주변에 피해 %s" % [c, o.n, need, _n((2 + 0.6 * ap) * (1.0 + Game.av("bd_big") / 100.0))]
		"cycle":
			var tune := int(Game.av("ee_tune")) if Game.al("ee_tune") > 0 else 15
			o.on = sk._el != ""
			o.hot = sk._el2 == "fire" and sk._el == "frost"
			o.s = "번개 +%d%%" % (tune + 15) if o.hot else ("직전 %s" % EL.get(sk._el, "") if o.on else "원소 대기")
			o.now = "화염 → 서리까지 이었습니다: 다음에 번개를 쓰면 피해 +%d%%!" % (tune + 15) if o.hot else (("직전 원소 %s → 다른 원소를 쓰면 피해 +%d%%" % [EL.get(sk._el, ""), tune]) if o.on else "아직 쓴 원소가 없습니다. 스킬을 쓰면 시작됩니다") + " (화염 → 서리 → 번개로 이으면 번개 +%d%%)" % (tune + 15)
		"resonate":
			var cr := int(round(sk.crit_rate() * 100))
			o.on = cr > 0
			o.s = "치명 %d%%" % cr
			o.now = "스킬이 %d%% 확률로 치명타 (피해 %d%%) · 치명타마다 마나 %d 회복" % [cr, int(round((1.5 + float(st.cdm)) * 100)), int(sk.crit_mana())]
	if Game.sv("pas") > 0.0 and p.pas in ["blood", "range", "rapid"]:
		o.now += " · 강화 제단 효과 +%d%% 포함" % int(round(Game.sv("pas") * 100))
	return o


## 기본 공격 몇 번째마다 터지는 패시브 (도끼 투척 · 신성한 무게)
static func _count(o: Dictionary, p: Player, need: int, word: String) -> void:
	o.max = need
	o.n = p.atk_n % need
	o.hot = o.n == need - 1
	o.s = word if o.hot else "%d / %d" % [o.n, need]


static func _n(v: float, whole := false) -> String:
	return str(int(round(v))) if whole or absf(v) >= 100.0 or is_equal_approx(v, round(v)) else "%.1f" % v


## 아이콘: 영웅_빌드_p.png
static func icon(hero: String, build: String) -> Texture2D:
	var f := "res://art/icons/skill/%s_%s_p.png" % [hero, build]
	return load(f) if ResourceLoader.exists(f) else null
