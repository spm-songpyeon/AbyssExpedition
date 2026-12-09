extends SceneTree
## 용병 아이템·골드 시험
## godot --path . --resolution 1280x720 --script res://tools/merc_shop_test.gd -- <사진 앞이름>
var t := 0.0
var step := -1
var ok := true
var pre := ""

func chk(name: String, v: bool) -> void:
	print(("  ✓ " if v else "  ✗ ") + name)
	if not v: ok = false

func _process(dt: float) -> bool:
	t += dt
	var G = root.get_node("Game")
	var cs = current_scene
	match step:
		-1:
			var a := OS.get_cmdline_user_args()
			pre = a[0] if a.size() > 0 else ""
			root.get_node("Meta").slot = -1
			G.new_run("glad", 1, 0, "")
			change_scene_to_file("res://scenes/world.tscn")
			step = 0
		0:
			if cs == null or cs.get("player") == null or t < 1.5: return false
			var p = cs.player
			p.gold = 500
			p.stones = 0
			print("[1] 용병 고용 → 시작 골드 %d" % G.MERC_GOLD0)
			cs.hud.shop.open_shop()
			cs.hud.shop.tab = "merc"
			cs.hud.shop.refresh()
			# 고용 버튼과 같은 일을 해요
			G.mercs.append({"h": "trk", "b": 0, "hpf": 1.0, "dead": false, "gold": float(G.MERC_GOLD0), "inv": [], "myth": ""})
			var m = cs.add_merc_node(0)
			chk("용병 골드 700", cs.hud.shop._mgold(0) == 700)
			var ad0: float = m.stats.ad
			print("[2] 용병 것으로 아이템 사기")
			var sh = cs.hud.shop
			sh.tab = "atk"
			sh.who = 0
			sh.refresh()
			var id := ""
			for k in G.line_of("sword"):
				id = k
				break
			if id == "":
				for k in root.get_node("DB").items:
					if int(root.get_node("DB").items[k].t) == 1 and str(root.get_node("DB").items[k].get("cat", "")) == "atk":
						id = k
						break
			var pr: int = G.price(id)
			sh._try_buy(id)
			chk("용병 골드에서 %dG 빠짐 (700 → %d)" % [pr, sh._mgold(0)], sh._mgold(0) == 700 - pr)
			chk("플레이어 골드는 그대로 (500 → %d)" % p.gold, p.gold == 500)
			chk("용병 아이템 칸에 들어감, 내 칸은 그대로 (%s / %s)" % [G.mercs[0].inv, G.inv], G.mercs[0].inv.has(id) and not G.inv.has(id))
			chk("용병 공격력 올라감 (%.1f → %.1f)" % [ad0, m.stats.ad], m.stats.ad > ad0)
			# 2단계 (마법의 돌이 드는 단계) — 플레이어 돌 0 이어도 살 수 있어야 해요
			var nx: Array = G.line_of(id)
			if nx.size() > 1:
				G.mercs[0].gold = 9999.0
				var st0: int = p.stones
				sh._try_buy(nx[1])
				chk("돌이 드는 %d단계도 돌 없이 구매 (돌 %d → %d)" % [int(root.get_node("DB").items[nx[1]].t), st0, p.stones], G.mercs[0].inv.has(nx[1]) and p.stones == st0)
			step = 1
			t = 0.0
		1:
			if t < 0.5: return false
			var p = cs.player
			var sh = cs.hud.shop
			sh.refresh()
			if pre != "": root.get_viewport().get_texture().get_image().save_png(pre + "_shop.png")
			sh.close_shop()
			print("[3] 골드 나눠 받기 (골드 획득 증가 빼고 50%)")
			p.stats.gm = 1.0   # 골드 획득 +100%
			G.mercs[0].gold = 0.0
			var g0: int = p.gold
			G.in_town = false
			var e = cs.spawn_enemy("spider", p.position + Vector2(300, 0)) if root.get_node("DB").enemies.has("spider") else null
			if e == null:
				for k in root.get_node("DB").enemies:
					if not root.get_node("DB").enemies[k].has("boss") and not root.get_node("DB").enemies[k].has("dummy"):
						e = cs.spawn_enemy(k, p.position + Vector2(300, 0))
						break
			e.gold = 20.0
			cs.on_enemy_dead(e)
			var pg: int = p.gold - g0
			var mg: float = float(G.mercs[0].gold)
			chk("플레이어 +%dG (골드 획득 증가 적용)" % pg, pg > 20)
			chk("용병 +%.1fG = 증가 전 골드의 50%% (골드 획득 증가는 안 받음)" % mg, absf(mg - e.gold * cs._rew_norm() * 0.5) < 0.01)
			print("결과: " + ("모두 통과" if ok else "실패 있음"))
			return true
	return false
