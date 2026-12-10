extends SceneTree
## 자동 플레이 검사: godot --headless --path . --script res://tools/autoplay.gd -- <영웅> <초>
## 가까운 적을 공격하고 스킬을 쓰면서, 막을 넘어가는지 확인해요.

var hero := "glad"
var limit := 120.0
var t := 0.0
var world: Node
var shot := ""
var acts_seen := {}

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: hero = a[0]
	if a.size() > 1: limit = float(a[1])
	if a.size() > 2: shot = a[2]
	var g = root.get_node("Game")
	g.new_run(hero, 0, 0)
	if a.size() > 3: g.build = a[3]   # 빌드 (없으면 첫 번째)
	if OS.get_environment("AP_ACT") != "":   # 시작 막 (1부터): AP_ACT=3
		g.act = int(OS.get_environment("AP_ACT")) - 1
		g.in_town = false
	# 용병: AP_MERCS="glad:0,pri:0,nec:1"
	for x in OS.get_environment("AP_MERCS").split(",", false):
		var q: PackedStringArray = x.split(":")
		g.mercs.append({"h": q[0], "b": int(q[1]) if q.size() > 1 else 0, "hpf": 1.0, "dead": false})
	# 룬: AP_RUNES="c_thunder:5,adr:3,focus:3" (핵심 룬은 장착 칸, 일반 룬은 일반 칸)
	var M = root.get_node("Meta")
	if OS.get_environment("AP_RUNES") != "":   # 진짜 저장 슬롯은 건드리지 않게
		M.slot = -1
		M.data = M._blank()
	for x in OS.get_environment("AP_RUNES").split(",", false):
		var q: PackedStringArray = x.split(":")
		M.data.runes[q[0]] = int(q[1]) if q.size() > 1 else 1
		if q[0].begins_with("c_"): M.data.core = q[0]
		else: M.data.req.append(q[0])
	change_scene_to_file("res://scenes/world.tscn")

## 마을 대장간: 가진 재료로 레어 조합 먼저, 그다음 공격·방어 기본 아이템 (자동 검사용 단순 규칙)
func _shop(g, p) -> void:
	var bought: Array = []
	for round_i in 8:
		var pick := ""
		for x in root.get_node("DB").items:   # 가진 재료를 쓰는 레어 조합 먼저
			if pick == "" and int(root.get_node("DB").items[x].t) >= 2 and not (g.buy_plan(x).used as Array).is_empty() and g.can_buy(x, p.gold, p.stones) == "":
				pick = x
		if pick == "":
			for x in ["sword", "lgem", "cloak", "buck", "scope", "wand"]:
				if pick == "" and g.can_buy(x, p.gold, p.stones) == "":
					pick = x
		if pick == "":
			break
		world.hud.shop._try_buy(pick)
		bought.append(pick)
	print("    대장간 구매: %s  → 공격력 %.1f 체력 %d 방어력 %d  남은 골드 %d" % [bought, p.stats.ad, p.stats.hp, p.stats.ar, p.gold])


func Game_boons_first(w) -> Array:
	var ids: Array = []
	for row in w.hud._boon_box.get_children():
		if row is HBoxContainer:
			for b in row.get_children():
				ids.append(b)
	var g = root.get_node("Game")
	var pick: String = g.boon_pool(1)[0].id
	w.hud.pick_boon(pick)
	return [pick, g.boons]


func _process(dt: float) -> bool:
	t += dt
	world = current_scene
	if world == null or not world.has_method("enemies"):
		return false
	var p = world.player
	if p == null:
		return false
	var g = root.get_node("Game")
	var sk := ("town%d" % world.act_i) if world.in_town else ("act%d" % world.act_i)
	if not acts_seen.has(sk):
		acts_seen[sk] = t
		if world.in_town:
			print("[%.1fs] 마을 도착 (다음: %s)  골드 %d  돌 %d" % [t, g.act + 1, p.gold, p.stones])
			_shop(g, p)
		else:
			print("[%.1fs] 막 %d 시작: %s" % [t, world.act_i + 1, world.act_def.n])
	# 증강: AP_AUGS=all 이면 이 빌드의 증강을 모두 최대 레벨로 (오류 검사용). 창이 열리면 첫 카드
	if OS.get_environment("AP_AUGS") == "all" and not acts_seen.has("augs"):
		acts_seen["augs"] = t
		for x in g.aug_list():
			g.augs[x.id] = g.aug_max(x)
		g.aug_pick = 0
		p.lv = 15
		p.calc()
		print("    증강 %d개 모두 최대 레벨" % g.augs.size())
	if world.hud.augs_open():
		var c0: Dictionary = world.hud._aug_cards[0]
		print("[%.1fs] 증강 선택: %s (%s)" % [t, c0.n, c0.id])
		world.hud.pick_aug(str(c0.id))
	if world.hud.runes_open():
		print("[%.1fs] 룬 보상 창 → 확인" % t)
		world.hud.close_runes()
		return false
	if world.hud.boons_open():
		var c: Array = Game_boons_first(world)
		print("[%.1fs] 축복 선택: %s" % [t, c])
	if not world.near_interact().is_empty():
		print("[%.1fs] G: %s" % [t, world.g_hint()])
		world._use_interact(world.near_interact())
	if world.hud.settle_open():
		print("[%.1fs] 정산: 골드 %d  돌 %d" % [t, p.gold, p.stones])
		world.hud.settle_continue()
	p.hp = maxf(p.hp, p.stats.hp * 0.5)   # 검사용: 죽지 않게
	if world.portal_pos != Vector2.INF:
		if p.path.is_empty(): p.order_move(world.portal_pos)
	elif p.target == null or not is_instance_valid(p.target) or p.target.dead:
		var best = null
		var bd := 1e9
		var gated: bool = not world.gate.is_empty() and not world.gate.open
		for e in world.enemies():
			if gated and e.boss == "act":
				continue
			var d: float = e.position.distance_to(p.position) + (0.0 if e.boss == "" or world.enemies().size() < 6 else 4000.0) - (300.0 if e.spawner else 0.0)
			if d < bd: bd = d; best = e
		if best: p.order_attack(best)
	if p.target and is_instance_valid(p.target) and p.position.distance_to(p.target.position) < p.stats.rng + 60:
		var tp: Vector2 = p.target.position
		for i in 4: p.cast(i, tp)
	if int(t * 4) % 40 == 0 and int((t - dt) * 4) % 40 != 0:
		print("[%.1fs] Lv %d  HP %d/%d  골드 %d  남은 적 %d  막 %d  피해 %d" % [t, p.lv, p.hp, p.stats.hp, p.gold, world.enemies().size(), g.act + 1, p.dealt])
		for m in world.mercs:
			print("    %s  HP %d/%d  %s  거리 %.0f" % [m.nm, m.hp, m.stats.hp, "쓰러짐" if m.dead else "", m.position.distance_to(p.position)])
	if shot != "" and (int(t * 2) != int((t - dt) * 2)) and int(t * 2) % 10 == 0:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s_%03d.png" % [shot, int(t)])
	if OS.has_environment("AP_DEBUG") and int(t) % 20 == 0 and int(t - dt) % 20 != 0:
		print("  위치 %s 대상 %s 거리 %.0f 길 %d 속도 %.0f 돌진 %s 버프 %s" % [p.position, p.target.key if p.target and is_instance_valid(p.target) else "-", p.position.distance_to(p.target.position) if p.target and is_instance_valid(p.target) else -1.0, p.path.size(), p.velocity.length(), not p._dash.is_empty(), p.buff.keys()])
	if t > limit:
		print("끝: Lv %d 골드 %d 막 %d 처치후=%s" % [p.lv, p.gold, g.act + 1, world.cleared])
		return true
	return false
