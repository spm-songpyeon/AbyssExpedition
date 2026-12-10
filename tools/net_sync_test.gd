extends SceneTree
## 멀티 동기화 시험 (같은 컴퓨터에서 두 개): 5막에서
##  엘리트가 양쪽에서 같은지 · 모닥불 켜짐/꺼짐 · 얼음 상자 · 보스 경고 장판 그림 · 기절 전달 · 상자 열림 · 얼음 감옥
##   방장:   godot --path . --script res://tools/net_sync_test.gd -- host
##   참가자: godot --path . --script res://tools/net_sync_test.gd -- join
## 결과는 화면 출력 + tools/_shots/ns_<역할>_elite.txt (두 파일이 같아야 해요), 사진 ns_<역할>.png
var role := "host"
var t := 0.0
var st := 0.0
var last: Node = null
var started := false
var fails := 0
var done := {}
var ch_i := -1
var hold := Vector2.INF

func _ok(c: bool, m: String) -> void:
	print(("  OK  " if c else "  실패 ") + "[%s] %s" % [role, m])
	if not c: fails += 1

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: role = a[0]
	change_scene_to_file("res://scenes/menu.tscn")

func once(k: String) -> bool:
	if done.has(k): return false
	done[k] = true
	return true

func _process(dt: float) -> bool:
	t += dt
	var net = root.get_node("Net")
	var G = root.get_node("Game")
	var cs := current_scene
	if cs != last:
		last = cs
		st = 0.0
	st += dt
	if cs == null or t > 90.0:
		if t > 90.0: print("[%s] 시간 초과 · 실패 %d개" % [role, fails])
		return t > 90.0
	if not started and t > 1.0 and not net.online:
		if role == "host":
			net.host("방장")
			net.set_pick("glad", "", false)
		else:
			net.join("127.0.0.1", net.PORT, "참가자")
		started = true
	if not cs.has_method("net_pstate"):
		if role == "join" and net.online and net.roster.has(net.me) and not net.roster[net.me].r:
			net.set_pick("pri", "", true)
		if role == "host" and net.roster.size() >= 2 and net.all_ready() and once("go"):
			net.host_start()
		return false
	var w = cs
	var p = w.player
	if p == null:
		return false
	if w.hud.augs_open(): w.hud.pick_aug(str(w.hud._aug_cards[0].id))
	if w.hud.boons_open(): w.hud.pick_boon(str(G.boon_pool(1)[0].id))
	p.hp = p.stats.hp
	if w.in_town:
		G.act = 4   # 5막으로
		if role == "host" and st > 4.0 and once("portal"):
			w._use_portal()
		return false
	# ---------------- 5막
	if hold != Vector2.INF and not p.buff.has("stun") and p.frz <= 0:
		pass
	if st > 2.0 and once("elite"):
		var lines: Array = []
		for e in w.enemies():
			if not e.elite.is_empty():
				lines.append("%d %s %s" % [e.nid, e.key, ",".join(e.elite)])
		lines.sort()
		var f := FileAccess.open("res://tools/_shots/ns_%s_elite.txt" % role, FileAccess.WRITE)
		f.store_string("\n".join(lines))
		f.close()
		print("[%s] 엘리트 %d마리 기록" % [role, lines.size()])
		# 서로 가까이 (시작 방 모닥불 옆)
		p.position = w.hearths[0].pos + Vector2(-90 if role == "host" else 90, 60)
		p.reset_physics_interpolation()
		for e in w.enemies():
			if e.position.distance_to(p.position) < 900 and e.boss == "" and not e.proxy:
				e.aggro = false
				e.calm_t = 999.0
	if st > 2.0 and st < 17.0:
		p.target = null
		p.path = PackedVector2Array()
		p.cold = minf(p.cold, 50.0)
	if role == "host":
		if st > 4.0 and once("hlit"):
			w._use_interact(w.hearths[0])   # 방장이 모닥불 0 켬
		if st > 6.0 and once("ez"):
			var g = w.others.values()[0] if w.others.size() > 0 else null
			_ok(g != null, "참가자 그림자가 보임")
			if g:   # 참가자 발밑에 얼음 덫 경고 장판 (기절 1초)
				var z = load("res://scripts/ezone.gd").new()
				z.world = w
				z.position = g.position
				z.r = 70.0
				z.delay = 1.0
				z.dmg = 0.01
				z.stun_t = 1.0
				z.col = Color(0.62, 0.9, 1)
				w.fx_layer.add_child(z)
		if st > 9.0 and once("ice"):
			var g = w.others.values()[0]
			_ok(g.ice.t > 0, "참가자가 얼어붙은 모습이 방장 화면에도 보임")
			_ok(w.hearths[1].used, "참가자가 켠 모닥불 1이 방장 화면에도 켜짐")
			var ci := -1
			for i in w.interacts.size():
				if w.interacts[i].kind == "chest" and w.interacts[i].used: ci = i
			_ok(ci >= 0, "참가자가 연 상자가 방장 화면에서도 열림")
			root.get_viewport().get_texture().get_image().save_png("res://tools/_shots/ns_host.png")
		if st > 10.0 and once("jail"):
			var g = w.others.values()[0]
			var j = w.spawn_enemy("iprison", g.position)
			j.jail_who = g
			j.jail_t = 3.0
			j.jail_d = 0.1
			j.jail_src = null
		if st > 15.0 and once("hout"):
			w.hearths_out()
		if st > 17.0 and once("mid"):   # 방장이 중간보스 방에 들어감 → 참가자도 방 안으로
			var b: Dictionary = w.mid_room
			if not b.is_empty() and w.mid_ref:
				w.mid_ref.stun = 999.0
				p.position = w.dungeon.fpos(Vector2(b.cx, b.cy)) + Vector2(0, 90)
				p.reset_physics_interpolation()
		if st > 18.5 and once("chk_mid_h"):
			_ok(w.seal.get("kind") == "mid", "방장: 중간보스 방 닫힘")
		if st > 21.0 and once("end"):
			print("[host] 결과: 실패 %d개" % fails)
			return true
	else:
		if st > 6.0 and once("chk_hlit"):
			_ok(w.hearths[0].used, "방장이 켠 모닥불 0이 참가자 화면에도 켜짐")
			w._light_hearth(w.hearths[1])   # 참가자가 모닥불 1 켬
		if st > 6.6 and st < 7.0 and once("chk_ez"):
			var n := 0
			for z in w.fx_layer.get_children():
				if z.has_method("inside") and z.visual: n += 1
			_ok(n > 0, "방장의 경고 장판이 참가자 화면에도 보임 (%d개)" % n)
			root.get_viewport().get_texture().get_image().save_png("res://tools/_shots/ns_join.png")
		if st > 7.6 and once("chk_stun"):
			_ok(p.buff.has("stun"), "방장 장판의 기절이 참가자에게 걸림")
			p.frz = 4.0   # 얼어붙기 (방장 화면에 보여야 해요)
			for a in w.interacts:            # 상자 하나 열기 (미믹 아닌 것)
				if a.kind == "chest" and not a.used and w.chest_res(float(a.roll))[0] != "mimic":
					w._open_chest(a)
					print("[join] 상자 %d 열기" % w.interacts.find(a))
					break
		if st > 11.5 and once("chk_jail"):
			var j = null
			for e in w.enemies():
				if e.key == "iprison": j = e
			_ok(j != null and j.jail_who == p and p.position.distance_to(j.position) < 5.0, "얼음 감옥: 참가자가 감옥 자리에 붙잡힘")
			root.get_viewport().get_texture().get_image().save_png("res://tools/_shots/ns_jail.png")
		if st > 16.5 and once("chk_hout"):
			_ok(not w.hearths[0].used and not w.hearths[1].used, "엘퀴네스 50%: 모닥불 꺼짐이 참가자 화면에도")
		if st > 19.5 and once("chk_mid"):
			_ok(w.seal.get("kind") == "mid" and w.in_seal(p.position), "방장이 중간보스 방에 들어가면 참가자도 방 안으로 옮겨지고 닫힘")
			root.get_viewport().get_texture().get_image().save_png("res://tools/_shots/ns_seal.png")
			print("[join] 결과: 실패 %d개" % fails)
			return true
	return false
