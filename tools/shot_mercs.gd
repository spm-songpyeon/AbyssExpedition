extends SceneTree
## 용병·지옥불 정령 사진: 마을 대장간 용병 탭 → 1막에서 용병 전투 → 지옥불 정령 R 강제 이동
## godot --path . --resolution 1280x720 --script res://tools/shot_mercs.gd -- <저장 앞이름>
var t := 0.0
var step := 0
var w
var pre := "merc"
var _cd_log: Array = []


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		pre = a[0]
	root.get_node("Game").new_run("nec", 0, 0, "summon")
	root.get_node("Game").build = "summon"   # DB 가 아직 안 읽혀서 빌드 확인을 못 해요 → 직접 넣어요
	change_scene_to_file("res://scenes/world.tscn")


func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, n])
	print("저장: ", n)


func _hire(h: String, b: int) -> void:
	var g = root.get_node("Game")
	g.mercs.append({"h": h, "b": b, "hpf": 1.0, "dead": false})
	w.add_merc_node(g.mercs.size() - 1)


func _process(dt: float) -> bool:
	t += dt
	var g = root.get_node("Game")
	match step:
		0:
			if current_scene and current_scene.get("player") and current_scene.hud and t > 1.0:
				w = current_scene
				w.player.gold = 500
				_hire("glad", 0)
				_hire("pri", 0)
				_hire("pal", 0)
				w.player.gold -= 180
				w.hud.shop.tab = "merc"
				w.hud.shop.open_shop()
				step = 1
				t = 0.0
		1:
			if t > 0.6:
				_shot("1_shop")
				w.hud.shop.close_shop()
				step = 2
				t = 0.0
		2:
			if t > 1.5:
				_shot("2_town")
				w._use_portal()
				step = 3
				t = 0.0
		3:
			if t > 1.0 and current_scene and current_scene != w and current_scene.get("player"):
				w = current_scene
				var p = w.player
				p.lv = 9
				p.calc()
				p.hp = p.stats.hp
				p.mp = p.stats.mp
				for m in w.mercs:
					m.calc()
					m.hp = m.stats.hp
				# 가장 가까운 적 무리 앞으로
				var best = null
				for e in w.enemies():
					if e.boss == "" and not e.spawner and (best == null or e.position.distance_to(p.position) < best.position.distance_to(p.position)):
						best = e
				if best:
					var to: Vector2 = best.position + (p.position - best.position).normalized() * 260
					if w.dungeon.walkable(to):
						p.position = to
						p.reset_physics_interpolation()
				for m in w.mercs:
					m.place_near_player()
				step = 4
				t = 0.0
		4:
			if t > 2.5:
				_shot("3_fight")
				var p = w.player
				p.cast(3, p.position + Vector2(120, 0))
				print("지옥불 정령 소환: R 재사용 %.1f초  스킬 %s  정령 %s  빌드 %s" % [p.cd[3], p.skill_def(3).get("id"), p.skills.hell, root.get_node("Game").build])
				step = 5
				t = 0.0
		5:
			if t > 2.5:
				_shot("4_hell")
				var p = w.player
				print("2.5초 뒤 R 재사용 %.1f초 (멈춰 있어야 해요)" % p.cd[3])
				var hp0: Vector2 = p.skills.hell.position
				var to: Vector2 = p.position + Vector2(-260, -60)
				if not w.dungeon.walkable(to):
					to = p.position + Vector2(200, 100)
				p.cast(3, to)
				print("R 다시 누름 → 정령 %s 에서 %s 로 이동 명령 (마나 %d)" % [hp0, to, p.mp])
				step = 6
				t = 0.0
		6:
			if t > 1.6:
				_shot("5_hell_move")
				var p = w.player
				print("정령 위치 %s, 플레이어와 거리 %.0f" % [p.skills.hell.position, p.skills.hell.position.distance_to(p.position)])
				p.skills.hell.life = 0.01
				step = 7
				t = 0.0
		7:
			if t > 2.0:
				var p = w.player
				print("정령이 사라진 뒤 2초: R 재사용 %.1f초 (줄어들어야 해요)" % p.cd[3])
				for m in w.mercs:
					print("  %s HP %d/%d 보호막 %.1f" % [m.nm, m.hp, m.stats.hp, m.shield])
				return true
	return false
