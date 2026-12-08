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
	change_scene_to_file("res://scenes/world.tscn")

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
		else:
			print("[%.1fs] 막 %d 시작: %s" % [t, world.act_i + 1, world.act_def.n])
	if world.hud.settle_open():
		print("[%.1fs] 정산: 골드 %d  돌 %d" % [t, p.gold, p.stones])
		world.hud.settle_continue()
	p.hp = maxf(p.hp, p.stats.hp * 0.5)   # 검사용: 죽지 않게
	if world.portal_pos != Vector2.INF:
		if p.path.is_empty(): p.order_move(world.portal_pos)
	elif p.target == null or not is_instance_valid(p.target) or p.target.dead:
		var best = null
		var bd := 1e9
		for e in world.enemies():
			var d: float = e.position.distance_to(p.position) + (0.0 if e.boss == "" or world.enemies().size() < 6 else 4000.0) - (300.0 if e.spawner else 0.0)
			if d < bd: bd = d; best = e
		if best: p.order_attack(best)
	if p.target and is_instance_valid(p.target) and p.position.distance_to(p.target.position) < p.stats.rng + 60:
		var tp: Vector2 = p.target.position
		for i in 4: p.cast(i, tp)
	if int(t * 4) % 40 == 0 and int((t - dt) * 4) % 40 != 0:
		print("[%.1fs] Lv %d  HP %d/%d  골드 %d  남은 적 %d  막 %d  피해 %d" % [t, p.lv, p.hp, p.stats.hp, p.gold, world.enemies().size(), g.act + 1, p.dealt])
	if shot != "" and (int(t * 2) != int((t - dt) * 2)) and int(t * 2) % 10 == 0:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s_%03d.png" % [shot, int(t)])
	if t > limit:
		print("끝: Lv %d 골드 %d 막 %d 처치후=%s" % [p.lv, p.gold, g.act + 1, world.cleared])
		return true
	return false
