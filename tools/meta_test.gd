extends SceneTree
## 휘장·저장 슬롯 시험 (진짜 저장은 안 건드려요: tools/_shots/test_slot*)
var t := 0.0
var step := -1
var w: Node = null
var ok := true

func chk(name: String, v: bool) -> void:
	print(("  ✓ " if v else "  ✗ ") + name)
	if not v: ok = false

func _initialize() -> void:
	pass

func _setup() -> void:
	var M = root.get_node("Meta")
	M.prefix = "res://tools/_shots/test_"
	for i in 3: M.erase_slot(i)
	M.use_slot(0)
	M.data.badges = 20000
	var up := {}
	for u in root.get_node("DB").upg:
		up[u.id] = u.c.size()
	M.data.up = up
	M.save()
	print("[1] 강화 %d종 전부 찍고 새 원정" % up.size())
	root.get_node("Game").new_run("glad", 1, 0, "")
	change_scene_to_file("res://scenes/world.tscn")

func _process(dt: float) -> bool:
	t += dt
	var M = root.get_node("Meta")
	var G = root.get_node("Game")
	var cs = current_scene
	if step == -1:
		step = 0
		_setup()
		return false
	if cs == null: return false
	match step:
		0:
			if t < 1.5: return false
			w = cs
			print("    slot=", M.slot, " up=", M.data.get("up"), " fate=", M.up_r("fate"), " prefix=", M.prefix)
			var p = w.player
			chk("시작 골드 860 (200 + 60×11): %d" % p.gold, p.gold == 860)
			chk("시작 마법의 돌 2: %d" % p.stones, p.stones == 2)
			chk("시작 체력 물약 4: %d" % p.pots[0], p.pots[0] == 4)
			chk("시작 증강 2개 (기본 1 + 선견지명): %d" % G.aug_pick, G.aug_pick == 2)
			chk("무료 다시 뽑기 1: %d" % G.free_rr, G.free_rr == 1)
			chk("증강 카드 5장: %d" % G.aug_cards(1).size(), G.aug_cards(1).size() == 5)
			chk("대장간 가격 -15%% (400 → 340): %d" % G.disc(400), G.disc(400) == 340)
			var full: Dictionary = p.stats.duplicate()
			var keep: Dictionary = M.data.up
			M.data.up = {}
			p.calc()
			var base: Dictionary = p.stats.duplicate()
			M.data.up = keep
			p.calc()
			print("    공격력 %.1f → %.1f · 체력 %d → %d · 방어력 %d → %d · 이속 %d → %d · 쿨감 %.2f → %.2f · 보스피해 %.2f → %.2f" % [base.ad, full.ad, base.hp, full.hp, base.ar, full.ar, base.spd, full.spd, base.ha, full.ha, base.bd, full.bd])
			chk("체력 +25%%", absf(full.hp - round(base.hp * 1.25)) <= 1)
			chk("방어력 +6", full.ar - base.ar == 6)
			chk("엘리트·보스 피해 +30%%", absf(full.bd - base.bd - 0.3) < 0.001)
			chk("진행 중 원정 저장 파일", FileAccess.file_exists(M._rpath(0)))
			M.data.up.erase("fore")
			step = 1; t = 0
		1:
			if t < 0.5: return false
			print("[2] 이어하기: 메인 화면으로 갔다가 다시")
			G.hero = "pri"; G.act = 9
			M.use_slot(0); M.resume()
			chk("되살린 영웅 glad: %s" % G.hero, G.hero == "glad")
			chk("되살린 막 0: %d" % G.act, G.act == 0)
			chk("되살린 골드 860: %d" % int(G.carry.gold), int(G.carry.gold) == 860)
			change_scene_to_file("res://scenes/world.tscn")
			step = 2; t = 0
		2:
			if t < 1.5: return false
			var p = cs.player
			chk("이어하기 후 마을 · 골드 860: %d" % p.gold, cs.in_town and p.gold == 860)
			print("[3] 불사의 각인 → 두 번째는 쓰러짐 → 결과 창")
			p.take_hit(99999, false, null)
			chk("불사의 각인으로 살아남음 (체력 %d)" % p.hp, not p.dead and p.hp > 0)
			p.buff.erase("inv")
			p.take_hit(99999, false, null)
			chk("두 번째는 쓰러짐", p.dead)
			step = 3; t = 0
		3:
			if t < 0.5: return false
			chk("결과 창 열림", cs.hud._end.visible)
			print("    " + cs.hud._end_title.text + " / " + cs.hud._end_sub.text + " / " + cs.hud._end_badge.text)
			chk("마을에서 처치 0이면 휘장 0", cs.hud._end_badge.text.contains("+0"))
			chk("진행 파일 삭제됨", not FileAccess.file_exists(M._rpath(0)))
			chk("원정 수 1: %d" % int(M.data.runs), int(M.data.runs) == 1)
			print("[4] 정산 계산: 1막 완수 + 중간보스 (점수 14 × 난이도 배율)")
			M.settled = false
			G.badge = 14.0; G.act = 1; G.in_town = false
			var r = M.settle(false)
			chk("휘장 +14 × 배율: %d" % r.got, r.got == int(floor(14 * G.badge_mul())))
			chk("두 번 정산 안 됨", M.settle(false).got == 0)
			for i in 3: M.erase_slot(i)
			print("결과: ", "모두 통과" if ok else "실패 있음")
			return true
	return false
