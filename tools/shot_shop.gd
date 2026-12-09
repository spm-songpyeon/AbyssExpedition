extends SceneTree
## 대장간 시험: 마을에서 골드·돌을 주고 사기/팔기 규칙을 확인하고, 탭마다 화면을 찍어요.
## godot --path . --script res://tools/shot_shop.gd -- <저장 앞이름>
var t := 0.0
var step := -1
var w
var pre := "shop"
const TABS := ["atk", "ap", "def", "util", "skill"]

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
		_ok(g.can_buy("axe", p.gold, p.stones) != "", "강화(피의 도끼)는 녹슨 장검 없이 못 사요: " + g.can_buy("axe", p.gold, p.stones))
		w.hud.shop._try_buy("sword")
		_ok(g.inv == ["sword"] and p.gold == 4600, "녹슨 장검 구매 → 칸 1개, 골드 -400")
		_ok(p.stats.ad > ad0, "공격력 %.1f → %.1f" % [ad0, p.stats.ad])
		w.hud.shop._try_buy("axe")
		_ok(g.inv == ["axe"] and p.stones == 5, "피의 도끼 → 같은 칸이 바뀌고 돌 -1")
		w.hud.shop._try_buy("mail")
		_ok(p.stats.hp > hp0 and p.hp == p.stats.hp, "사슬 갑옷 → 최대 체력 %d → %d, 지금 체력도 같이 늘어요" % [hp0, p.stats.hp])
		var v: int = g.sell_value("mail")
		g.sell("mail")
		p.gold += v
		_ok(v == 180 and not "mail" in g.inv, "사슬 갑옷 판매 60%% = %dG" % v)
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
		w.hud.shop.refresh()
		return false
	if t > 0.6:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s_%s.png" % [pre, TABS[step]])
		step += 1
		if step >= TABS.size():
			print("끝")
			return true
		w.hud.shop.tab = TABS[step]
		w.hud.shop.refresh()
		t = 0.0
	return false
