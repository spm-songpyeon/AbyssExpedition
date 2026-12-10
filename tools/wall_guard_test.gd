extends SceneTree
## 벽 속 막기 시험: 5막(5에피 어려움 = 가장 빠른 몬스터)에서 90초 동안 실제 게임처럼 돌리며
## 플레이어·몬스터·용병·소환수 중심이 벽 깊숙이(주변 8칸까지 모두 벽) 3프레임 넘게 머문 적이 있는지 세요.
## 플레이어는 0.6초마다 방향을 바꿔 걷고 1.5초마다 무작위로 점멸 규칙대로 230 안쪽 바닥으로 순간이동해요.
## 하랄드·엘퀴네스를 가까이 불러 돌진·패턴도 쓰게 해요. 사진: tools/_shots/wallg.png
var t := 0.0
var step := -1
var cs
var stay := {}      # 몸 → 벽 속 연속 프레임
var bad := {}       # 이름 → 3프레임 넘게 벽 속
var frames := 0
var dir := Vector2.RIGHT
var turn := 0.0
var blink := 0.0
var blinks := 0
var stops := 0       # 멈춤/쓰러짐 프레임 (0이어야 시험이 의미 있어요)

func _deep(d, p: Vector2) -> bool:
	for o in [Vector2.ZERO, Vector2(8, 0), Vector2(-8, 0), Vector2(0, 8), Vector2(0, -8)]:
		if d.walkable(p + o):
			return false
	return true

func _process(dt: float) -> bool:
	t += dt
	var G = root.get_node("Game")
	cs = current_scene
	match step:
		-1:
			root.get_node("Meta").slot = -1
			G.new_run("nec", 2, 4, "")
			G.act = 4
			G.in_town = false
			G.mercs.append({"h": "glad", "b": 0, "hpf": 1.0, "dead": false})
			change_scene_to_file("res://scenes/world.tscn")
			step = 0
		0:
			if cs == null or cs.get("player") == null or t < 1.5: return false
			if cs.hud.augs_open(): cs.hud.pick_aug(str(cs.hud._aug_cards[0].id))
			if cs.hud.boons_open(): cs.hud.pick_boon(str(G.boon_pool(1)[0].id))
			if paused: return false
			var p = cs.player
			p.cast(0, p.position + Vector2(40, 0))   # 해골 소환
			for k in ["harald", "elq", "fwolf", "fwolf", "fwolf"]:
				var e = cs.spawn_enemy(k, cs.dungeon.random_floor_near(p.position, 300.0))
				if e: e.aggro = true
			step = 1; t = 0.0
		1:
			var p = cs.player
			var d = cs.dungeon
			p.hp = p.stats.hp
			p.buff["inv"] = 99.0   # 시험 중엔 안 쓰러지게
			if paused or p.dead: stops += 1
			p.mp = p.stats.mp
			turn -= dt
			if turn <= 0:
				turn = 0.6
				dir = Vector2.from_angle(randf() * TAU)
				for a in ["move_left", "move_right", "move_up", "move_down"]: Input.action_release(a)
				if dir.x > 0.3: Input.action_press("move_right")
				if dir.x < -0.3: Input.action_press("move_left")
				if dir.y > 0.3: Input.action_press("move_down")
				if dir.y < -0.3: Input.action_press("move_up")
			blink -= dt
			if blink <= 0:   # 점멸과 같은 규칙: 230 안쪽, 도착 자리가 바닥이 될 때까지 줄이기
				blink = 1.5
				var v := Vector2.from_angle(randf() * TAU) * 230.0
				var dst: Vector2 = p.position + v
				while v.length() > 10 and not (d.walkable(dst) and cs.in_seal(dst)):
					v *= 0.85
					dst = p.position + v
				p.position = dst
				p.reset_physics_interpolation()
				blinks += 1
			# 벽 속 검사
			var bodies := [["플레이어", p]]
			for e in cs.enemies(): bodies.append([str(e.display_name), e])
			for m in cs.mercs: bodies.append(["용병", m])
			for s in cs.ent_layer.get_children():
				if s.has_method("set_hp_k"): bodies.append(["소환수 " + str(s.kind), s])
			for b in bodies:
				var o = b[1]
				if not is_instance_valid(o) or o.get("dead") == true: continue
				if _deep(d, o.position):
					stay[o] = int(stay.get(o, 0)) + 1
					if stay[o] > 3: bad[b[0]] = int(bad.get(b[0], 0)) + 1
					if stay[o] == 4 and OS.has_environment("WG_DEBUG"): print("  벽 속: %s 위치 %s 중심바닥 %s safe %s 죽음 %s 물리 %s 얼음 %s" % [b[0], o.position, d.walkable(o.position), o.get("_safe"), o.get("dead"), o.is_physics_processing(), o.get("ice")])
				else:
					stay[o] = 0
			frames += 1
			# 적이 줄면 다시 불러요
			if cs.enemies().size() < 3:
				for k in ["harald", "fwolf", "fwolf"]:
					var e = cs.spawn_enemy(k, d.random_floor_near(p.position, 300.0))
					if e: e.aggro = true
			if t > 90.0:
				for a in ["move_left", "move_right", "move_up", "move_down"]: Input.action_release(a)
				if DisplayServer.get_name() != "headless": root.get_viewport().get_texture().get_image().save_png("res://tools/_shots/wallg.png")
				print("  %d프레임 · 점멸 %d번 · 멈춤/쓰러짐 %d프레임" % [frames, blinks, stops])
				if stops > 0: bad["시험 멈춤"] = stops
				if bad.is_empty():
					print("  OK  90초 동안 벽 속에 3프레임 넘게 머문 몸 없음")
				else:
					print("  실패 벽 속에 머묾: %s" % str(bad))
				print("결과: 실패 %d개" % (0 if bad.is_empty() else 1))
				quit()
	return false
