extends SceneTree
## 대장간 시험: 마을에서 골드·돌을 주고 사기/팔기 규칙을 확인하고, 탭마다 화면을 찍어요.
## godot --path . --script res://tools/shot_shop.gd -- <저장 앞이름>
var t := 0.0
var step := -1
var w
var pre := "shop"
const TABS := ["t1", "t2", "t3", "t3", "util"]
const SEL := ["sword", "dagger", "pilj", "slime", ""]

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		pre = a[0]
	root.get_node("Game").new_run("glad", 1, 0)
	change_scene_to_file("res://scenes/world.tscn")

func _ok(c: bool, s: String) -> void:
	print(("  [통과] " if c else "  [실패] ") + s)

func _process(dt: float) -> bool:
	t += dt
	if w == null:
		if current_scene == null or current_scene.get("player") == null or current_scene.hud == null:
			return false
		w = current_scene
		var g = root.get_node("Game")
		var p = w.player
		p.gold = 5000
		p.stones = 6
		var ad0: float = p.stats.ad
		var hp0: float = p.stats.hp
		w.hud.shop._try_buy("sword")
		_ok(g.inv == ["sword"] and p.gold == 4750, "녹슨 장검 구매 → 칸 1개, 골드 -250")
		_ok(p.stats.ad > ad0, "공격력 %.1f → %.1f" % [ad0, p.stats.ad])
		w.hud.shop._try_buy("sword")
		_ok(g.inv == ["sword", "sword"] and p.stones == 6, "기본 아이템은 여러 개: 녹슨 장검 2개, 돌은 그대로")
		w.hud.shop._try_buy("lgem")
		_ok(p.stats.hp > hp0 and p.hp == p.stats.hp, "생명의 보석 → 최대 체력 %d → %d, 지금 체력도 같이 늘어요" % [hp0, p.stats.hp])
		var v: int = g.sell_value("lgem")
		g.sell("lgem")
		p.gold += v
		_ok(v == 120 and not "lgem" in g.inv, "생명의 보석 판매 60%% = %dG" % v)
		var G0 = root.get_node("DB")
		var n1 := 0
		var n2 := 0
		var n3 := 0
		for k in G0.items:
			n1 += 1 if int(G0.items[k].t) == 1 else 0
			n2 += 1 if int(G0.items[k].t) == 2 else 0
			n3 += 1 if int(G0.items[k].t) == 3 else 0
		_ok(n1 == 11 and n2 == 22 and n3 == 27, "아이템: 일반 %d개, 레어 %d개, 전설 %d개" % [n1, n2, n3])
		var tabs: Array = []
		for tb in w.hud.shop.TABS:
			tabs.append(tb[1])
		_ok(not "신화" in tabs, "신화 탭은 숨김 → %s" % str(tabs))
		# 레어 조합: 장검 2개 가진 채로 예리한 장검 → 모자란 장검 1개 값 + 조합비, 돌 1
		var g1: int = p.gold
		var bp: Dictionary = g.buy_plan("ksword")
		_ok(int(bp.gold) == 500 and int(bp.stones) == 1, "예리한 장검 조합 값: 장검 2개 가진 채 → %dG · 돌 %d (장검 250 + 조합비 250)" % [int(bp.gold), int(bp.stones)])
		w.hud.shop._try_buy("ksword")
		_ok(g.inv == ["ksword"] and p.gold == g1 - 500 and p.stones == 5, "예리한 장검 조합 → 칸 %s, 골드 -%d, 돌 %d" % [str(g.inv), g1 - p.gold, p.stones])
		_ok(g.sell_value("ksword") == 600, "예리한 장검 판매값 = (장검 3개 750 + 조합비 250) × 60%% = %dG" % g.sell_value("ksword"))
		g.inv = ["scope", "lgem", "cloak"]
		g1 = p.gold
		w.hud.shop._try_buy("robin")
		_ok(g.inv == ["lgem", "robin"] and p.gold == g1 - 520, "로빈훗의 모자: 화살깃 1·바람 망토 1 가진 채 → 화살깃 1개 값 180 + 조합비 340 = %dG, 칸 %s" % [g1 - p.gold, str(g.inv)])
		# 전설 조합: 예리한 장검 2개 가진 채 라구르 대검 → 녹슨 장검 250 + 조합비 450, 돌 3
		g.inv = ["ksword", "ksword"]
		p.stones = 9
		g1 = p.gold
		var bp3: Dictionary = g.buy_plan("ragur")
		w.hud.shop._try_buy("ragur")
		_ok(int(bp3.gold) == 700 and g.inv == ["ragur"] and p.gold == g1 - 700 and p.stones == 6, "라구르 대검 조합: 예리한 장검 2개 + 녹슨 장검 값 → %dG · 돌 %d, 칸 %s" % [int(bp3.gold), int(bp3.stones), str(g.inv)])
		_ok(g.sell_value("ragur") == 1620, "라구르 대검 판매값 = 2700 × 60%% = %dG" % g.sell_value("ragur"))
		g.inv = []
		var bp4: Dictionary = g.buy_plan("doomb")
		_ok(int(bp4.gold) == 2500 and int(bp4.stones) == 5, "파멸의 대검을 맨손에서: %dG · 돌 %d (2500G · 돌 5)" % [int(bp4.gold), int(bp4.stones)])
		var tot_ok := true
		for k in G0.items:
			if int(G0.items[k].t) == 3 and int(g.buy_plan(k).stones) != 5:
				tot_ok = false
		_ok(tot_ok, "전설 27개 모두 맨손에서 사면 마법의 돌 5개")
		g.inv = ["lgem", "lgem", "lgem", "lgem", "lgem", "lgem"]
		_ok(g.can_buy("bshield", 9999, 9) == "아이템 칸이 가득 찼어요" and g.can_buy("lorb", 9999, 9) == "", "칸이 가득 차면 재료 없는 조합은 막고, 재료를 쓰는 조합(생명의 보주)은 돼요")
		g.inv = []
		g.inv = ["sword", "doom", "fort"]
		g.carry = {"gold": 100}
		g.myth = "fort"
		root.get_node("Meta").run = {"inv": g.inv, "carry": g.carry, "myth": g.myth, "mercs": []}
		root.get_node("Meta").resume()
		_ok(g.inv == ["sword"] and g.myth == "" and int(g.carry.gold) == 100 + 960 + 1830, "옛 아이템(파멸의 대검·불멸의 요새)은 빼고 골드로 돌려줌 → %s, 골드 %d" % [str(g.inv), int(g.carry.gold)])
		g.inv = ["robin", "scope", "lgem", "lgem", "dust", "sword"]
		p.gold = 1500
		p.calc()
		for k in 6:
			g.inv.append("x%d" % k) if false else null
		var cd0: float = p.skill_cd(0)
		g.sk_up[0] = 1
		_ok(p.skill_cd(0) < cd0, "Q 연마 1단계: 재사용 대기 %.1f → %.1f초" % [cd0, p.skill_cd(0)])
		g.sk_up[0] = 0
		w.hud.shop.open_shop()
		t = 0.0
		step = 0
		w.hud.shop.tab = TABS[0]
		w.hud.shop.sel = SEL[0]
		w.hud.shop.refresh()
		return false
	if t > 0.6:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s_%d_%s.png" % [pre, step, TABS[step]])
		step += 1
		if step >= TABS.size():
			print("끝")
			return true
		w.hud.shop.tab = TABS[step]
		w.hud.shop.sel = SEL[step]
		w.hud.shop.refresh()
		t = 0.0
	return false
