extends SceneTree
## 룬 시험 (진짜 저장은 안 건드려요: tools/_shots/test_slot*)
## godot --headless --path . -s tools/rune_test.gd
var t := 0.0
var step := -1
var ok := true
var base := {}

func chk(name: String, v: bool) -> void:
	print(("  ✓ " if v else "  ✗ ") + name)
	if not v: ok = false

func _process(dt: float) -> bool:
	t += dt
	var M = root.get_node("Meta")
	var G = root.get_node("Game")
	var cs = current_scene
	match step:
		-1:
			M.prefix = "res://tools/_shots/test_"
			for i in 3: M.erase_slot(i)
			M.use_slot(0)
			M.save()
			G.new_run("glad", 0, 0, "")
			change_scene_to_file("res://scenes/world.tscn")
			step = 0
		0:
			if cs == null or cs.get("player") == null or t < 1.0: return false
			var p = cs.player
			base = p.stats.duplicate()
			print("[1] 일반 룬 장착 → 능력치")
			M.data.runes = {"adr": 3, "skin": 3, "vital": 3, "crit": 3, "focus": 3, "arcane": 3, "xp": 3, "c_holy": 5}
			M.data.req = ["adr", "skin", "vital", "crit"]
			M.data.core = "c_holy"
			M.data.slots = 2   # 칸 4개 다 열기
			p.calc()
			chk("공격력 +3: %.1f → %.1f" % [base.ad, p.stats.ad], absf(p.stats.ad - base.ad - 3.0) < 0.11)
			chk("방어력 +9: %.0f → %.0f" % [base.ar, p.stats.ar], absf(p.stats.ar - base.ar - 9.0) < 0.01)
			chk("치명타 +5%%: %.2f → %.2f" % [base.cr, p.stats.cr], absf(p.stats.cr - base.cr - 0.05) < 0.001)
			chk("최대 체력 +7%%: %.0f → %.0f" % [base.hp, p.stats.hp], absf(p.stats.hp - round(base.hp * 1.07)) <= 1.0)
			chk("성스러운 보호 Lv5 회복 +25%%: %.2f" % p.stats.healp, absf(p.stats.healp - 0.25) < 0.001)
			chk("안 낀 룬(집중 공격)은 효과 없음: bas %.2f" % p.stats.bas, p.stats.bas == 0.0)
			M.data.slots = 0
			chk("칸 2개로 줄이면 앞의 2개만 장착: %s" % [M.equipped()], M.equipped().size() == 2)
			M.data.req = ["adr", "focus"]
			p.calc()
			chk("집중 공격 끼면 bas +8%%: %.2f" % p.stats.bas, absf(p.stats.bas - 0.08) < 0.001)
			print("[1b] 직업 전용 핵심 룬")
			M.data.runes = {"c_pri": 5, "c_bard": 5, "c_barb": 5, "c_trk": 5, "c_glad": 5}
			M.data.req = []
			M.data.core = "c_glad"
			p.calc()
			var cd0: float = p.skill_cd(0)
			M.data.core = "c_pri"
			chk("빛의 메아리는 성직자만: 검투사 Q 재사용 그대로 (%.2f → %.2f)" % [cd0, p.skill_cd(0)], absf(cd0 - p.skill_cd(0)) < 0.001)
			p.hero = "barb"
			M.data.core = "c_barb"
			p.hp = p.stats.hp * 0.4
			var iv: float = p._attack_interval()
			M.data.core = ""
			var iv0: float = p._attack_interval()
			chk("피의 광란: 체력 40%%일 때 공격 간격 %.3f → %.3f (+45%%)" % [iv0, iv], absf(iv0 / iv - 1.45) < 0.02)
			p.hero = "glad"
			p.hp = p.stats.hp
			var en = null
			for e in cs.enemies():
				if not e.dead: en = e
			if en:
				p.hero = "trk"
				M.data.core = "c_trk"
				p.skills.trk_mark(en)
				chk("사냥꾼의 표식: 받는 피해 +18%% 4초 (%.2f, %.1f초)" % [en.cmark, en.cmark_t], absf(en.cmark - 0.18) < 0.001 and en.cmark_t == 4.0)
				p.hero = "glad"
				en.cmark_t = 0.0
			M.data.core = "c_glad"
			chk("투기장의 함성 Lv5: Q 3번 더 (%d) · Q 피해 보너스 %.2f · %s" % [p.skills._glad_more(), p.skills_bonus(0), M.rune_txt("c_glad", 5)], p.skills._glad_more() == 3 and absf(p.skills_bonus(0) - 0.25) < 0.001)
			M.data.runes.c_glad = 1
			chk("투기장의 함성 Lv1: Q 1번 더 (%d)" % p.skills._glad_more(), p.skills._glad_more() == 1)
			p.hero = "barb"
			M.data.core = "c_barb"
			M.data.runes.c_barb = 1
			chk("피의 광란 Lv1: 체력 상한 70%% (%.0f)" % p.hp_cap(), absf(p.hp_cap() - p.stats.hp * 0.7) < 0.01)
			M.data.runes.c_barb = 5
			chk("피의 광란 Lv5: 체력 상한 90%% (%.0f) · 설명: %s" % [p.hp_cap(), M.rune_txt("c_barb", 5)], absf(p.hp_cap() - p.stats.hp * 0.9) < 0.01)
			p.hp = p.stats.hp * 0.68
			var i5: float = p._attack_interval()
			M.data.runes.c_barb = 1
			var i1: float = p._attack_interval()
			chk("체력 68%%: Lv5(70%% 이하)는 발동 %.3f, Lv1(50%% 이하)은 안 함 %.3f" % [i5, i1], i5 < i1)
			M.data.runes.c_barb = 5
			p.hero = "pri"
			M.data.core = ""
			var w0: float = p.skill_cd(1)
			M.data.core = "c_pri"
			chk("빛의 메아리 Lv5: W 재사용 30%% 감소 (%.2f → %.2f)" % [w0, p.skill_cd(1)], absf(p.skill_cd(1) - w0 * 0.7) < 0.02)
			p.hero = "glad"
			p.hp = p.stats.hp
			M.data.core = ""
			print("[2] 원정 성공 보상 개수 · 파편")
			var cnt := func(e, d, n):
				var c := {"got": 0, "core": 0, "two_core": 0, "sh": 0, "csh": 0}
				for k in n:
					M.data.runes = {}
					M.data.shards = 0
					M.data.cshards = 0
					M.data.req = []
					M.data.core = ""
					G.ep = e
					G.diff = d
					var g: Array = M.offer_runes()
					c.got += g.size()
					var nc := 0
					for x in g:
						if x.core: nc += 1
					c.core += nc
					if nc >= 2: c.two_core += 1
					c.sh += int(M.data.shards)
					c.csh += int(M.data.cshards)
				return c
			var px: String = M.prefix   # 뽑기만 수천 번: 그때마다 저장하면 1분이 넘어서, 없는 폴더로 돌려 저장을 건너뛰어요
			M.prefix = "res://tools/_shots/none/x_"
			var a = cnt.call(0, 0, 50)
			chk("EP1 쉬움: 룬 1개씩 (%d/50), 파편 없음 (%d)" % [a.got, a.sh], a.got == 50 and a.sh == 0)
			a = cnt.call(0, 1, 50)
			chk("EP1 보통: 룬 1개씩 (%d/50) + 파편 15씩 (%d)" % [a.got, a.sh], a.got == 50 and a.sh == 750)
			a = cnt.call(0, 2, 50)
			chk("EP1 어려움: 룬 2개씩 (%d/100) + 파편 20씩 (%d), 핵심 룬 0 (%d)" % [a.got, a.sh, a.core], a.got == 100 and a.sh == 1000 and a.core == 0)
			a = cnt.call(1, 0, 400)
			chk("EP2 쉬움: 핵심 파편 50%% 확률 3개 → 평균 %.2f (1.5 근처)" % (a.csh / 400.0), absf(a.csh / 400.0 - 1.5) < 0.35)
			a = cnt.call(1, 1, 50)
			chk("EP2 보통: 핵심 파편 확정 5 (%d/250)" % a.csh, a.csh == 250)
			a = cnt.call(1, 2, 3000)
			chk("EP2 어려움: 핵심 파편 확정 8 (%d/24000)" % a.csh, a.csh == 24000)
			chk("EP2 어려움: 핵심 룬 약 1%% (%d / 6000번 뽑기 → %.2f%%), 한 번에 2개는 없음 (%d)" % [a.core, a.core / 60.0, a.two_core], a.core > 20 and a.core < 110 and a.two_core == 0)
			a = cnt.call(4, 2, 2000)
			chk("EP5 어려움: 웹판 핵심 룬 확률 35%% → %.1f%%" % (a.core / 40.0), absf(a.core / 4000.0 - 0.35) < 0.04)
			print("[3] 같은 룬 레벨업 · 최대면 파편")
			M.data.runes = {"adr": 3}
			M.data.shards = 0
			G.ep = 0
			G.diff = 0
			var got := 0
			for k in 300:
				for x in M.offer_runes():
					if x.id == "adr":
						got += 1
						chk("최대(Lv3) adr → 파편 10 (%d)" % x.sh, x.sh == 10) if got == 1 else null
			chk("300번 중 adr이 나온 적 있음 (%d번)" % got, got > 0)
			M.prefix = px
			print("[4] 원정 성공 → 룬 보상 창 → 결과 창")
			M.data.runes = {}
			M.data.req = []
			M.data.core = ""
			G.ep = 0
			G.diff = 1
			G.act = 4
			cs._after_settle(true)
			step = 1
			t = 0.0
		1:
			if t < 0.5: return false
			chk("룬 보상 창 열림", cs.hud.runes_open())
			chk("축복 창으로는 안 보임", not cs.hud.boons_open())
			var n := 0
			for k in M.data.runes: n += 1
			chk("룬 1개 얻음 (%d)" % n, n == 1)
			chk("첫 일반 룬은 빈 칸에 자동 장착 (%s)" % [M.data.req], M.data.req.size() == 1 or M.data.core != "")
			cs.hud.close_runes()
			step = 2
			t = 0.0
		2:
			if t < 0.5: return false
			chk("결과 창 열림", cs.hud._end.visible)
			chk("휘장 +20 이상 정산: %d" % M.badges(), M.badges() >= 20)
			print("결과: " + ("모두 통과" if ok else "실패 있음"))
			for i in 3: M.erase_slot(i)
			return true
	return false
