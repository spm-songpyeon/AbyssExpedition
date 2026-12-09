extends SceneTree
## 멀티 시험: 같은 컴퓨터에서 두 개를 띄워요.
##   방장:   godot --headless --path . --script res://tools/net_test.gd -- host <초> <영웅> <빌드>
##   참가자: godot --headless --path . --script res://tools/net_test.gd -- join <초> <영웅> <빌드>
## 방장이 방을 만들고, 참가자가 127.0.0.1 로 들어와 준비 → 방장이 출발 → 마을에서 방장이 포털 → 1막에서 함께 싸워요.
var role := "host"
var limit := 60.0
var hero := "glad"
var build := ""
var t := 0.0
var scene_t := 0.0
var last_scene: Node = null
var started := false
var shot := ""
var log_t := 0.0
var ready_t := 0.0

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: role = a[0]
	if a.size() > 1: limit = float(a[1])
	if a.size() > 2: hero = a[2]
	if a.size() > 3: build = a[3]
	if a.size() > 4: shot = a[4]
	change_scene_to_file("res://scenes/menu.tscn")

func _process(dt: float) -> bool:
	t += dt
	var net = root.get_node("Net")
	var cs := current_scene
	if cs != last_scene:
		last_scene = cs
		scene_t = 0.0
	scene_t += dt
	if cs == null:
		return false
	if not started and t > 1.0 and not net.online:
		if role == "host":
			print("[방장] 방 만들기: ", net.host("방장") == "")
			net.set_pick(hero, build, false)
		else:
			print("[참가] 접속 시도: ", net.join("127.0.0.1", net.PORT, "참가자") == "")
		started = true
	if not cs.has_method("net_pstate"):
		# 대기실
		if role == "join" and net.online and net.roster.has(net.me) and not net.roster[net.me].r:
			net.set_pick(hero, build, true)
			print("[참가] 준비 완료 (%s %s)" % [hero, build])
		if role == "host" and net.roster.size() >= 2 and net.all_ready():
			ready_t += dt
			if shot != "" and not has_meta("lobby"):
				set_meta("lobby", true)
				cs._chat_lines.append("참가자: 성직자로 갈게요")
				cs._refresh_room()
			if shot != "" and ready_t > 0.6 and not has_meta("saved"):
				set_meta("saved", true)
				root.get_viewport().get_texture().get_image().save_png("%s_lobby.png" % shot)
			if (shot == "" or ready_t > 1.2) and not has_meta("go"):
				set_meta("go", true)
				print("[방장] 모두 준비 → 출발 (방 %d명)" % net.roster.size())
				net.host_start()
		return t > 25.0 and not net.online   # 연결 실패면 끝
	var w = cs
	var p = w.player
	if p == null:
		return false
	if w.hud.augs_open():
		w.hud.pick_aug(str(w.hud._aug_cards[0].id))
	if w.in_town:
		if role == "host" and scene_t > 4.0 and scene_t < 4.1:
			print("[방장] 마을: 동료 그림자 %d · 포털로 출발" % w.others.size())
			w._use_portal()
		if role == "join" and scene_t > 3.0 and scene_t < 3.1:
			print("[참가] 마을: 동료 그림자 %d" % w.others.size())
			w._use_portal()   # 참가자는 혼자 못 가요 (메시지만)
		return t > limit
	if OS.has_environment("NT_IDLE"):   # 가만히 서 있기 (다른 사람이 맞는지 보려고)
		p.hp = p.stats.hp
		p.target = null
		p.path = PackedVector2Array()
	else:
		p.hp = maxf(p.hp, p.stats.hp * (0.0 if OS.has_environment("NT_DIE") else 0.4))
	if OS.has_environment("NT_IDLE"):
		pass
	elif p.target == null or not is_instance_valid(p.target) or p.target.dead:
		var best = null
		var bd := 1e9
		for e in w.enemies():
			if e.dead or e.boss != "":
				continue
			var d: float = e.position.distance_to(p.position)
			if d < bd: bd = d; best = e
		if best: p.order_attack(best)
	if not OS.has_environment("NT_IDLE") and p.target and is_instance_valid(p.target) and p.position.distance_to(p.target.position) < p.stats.rng + 60:
		var tp: Vector2 = p.target.position
		for i in 4: p.cast(i, tp)
	log_t -= dt
	if log_t <= 0:
		log_t = 5.0
		var gs := []
		for id in w.others:
			var g = w.others[id]
			gs.append("%s(%s) 위치 %s 체력 %d/%d" % [g.nm, g.hero, Vector2i(g.position), g.hp, g.stats.hp])
		var proxies := 0
		for e in w.enemies():
			if e.proxy: proxies += 1
		print("[%s %.0fs] %s 나 %s %s체력 %d/%d Lv %d 골드 %d 피해 %d · 몬스터 %d (그림자 %d) · 동료 %s" % [role, t, w.act_def.n, Vector2i(p.position), "(쓰러짐) " if p.dead else "", p.hp, p.stats.hp, p.lv, p.gold, p.dealt, w.enemies().size(), proxies, gs])
	if shot != "" and int(scene_t * 2) != int((scene_t - dt) * 2) and int(scene_t) % 8 == 0 and int(scene_t) > 0:
		root.get_viewport().get_texture().get_image().save_png("%s_%s_%03d.png" % [shot, role, int(t)])
	if t > limit:
		print("[%s] 끝" % role)
		return true
	return false
