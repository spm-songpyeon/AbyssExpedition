extends SceneTree
## 상점(대장간): 막마다 랜덤 방에 건물이 있는지, 처음부터 열리는지 · 야영지 모닥불은 그대로인지
var t := 0.0
var step := -1
var pre := ""
var act := 0
var fails := 0

func _ok(c: bool, m: String) -> void:
	print(("  OK  " if c else "  실패 ") + m)
	if not c: fails += 1

func _process(dt: float) -> bool:
	t += dt
	var G = root.get_node("Game")
	var cs = current_scene
	match step:
		-1:
			var a := OS.get_cmdline_user_args()
			pre = a[0] if a.size() > 0 else ""
			act = int(a[1]) if a.size() > 1 else 0
			root.get_node("Meta").slot = -1
			G.new_run("glad", 1, 0, "")
			G.act = act
			G.in_town = false
			change_scene_to_file("res://scenes/world.tscn")
			step = 0
		0:
			if cs == null or cs.get("player") == null or t < 1.5: return false
			if cs.hud.augs_open(): cs.hud.pick_aug(str(cs.hud._aug_cards[0].id))
			if cs.hud.boons_open(): cs.hud.pick_boon(str(G.boon_pool(1)[0].id))
			if paused: return false
			_ok(cs.town_npc != Vector2.INF, "[%d막] 랜덤 방에 대장간이 있음" % (act + 1))
			for e in cs.enemies():
				if e.boss != "mid" and e.position.distance_to(cs.town_npc) < 900:
					cs._enemy_list.erase(e)
					e.queue_free()
			cs.player.position = cs.town_npc + Vector2(0, 40)
			cs.player.reset_physics_interpolation()
			step = 1
			t = 0.0
		1:
			if t < 1.0: return false
			cs._smith_open()
			_ok(cs.hud.shop.visible, "중간 보스 전에도 상점이 열림")
			cs.hud.shop.close_shop()
			if pre != "": root.get_viewport().get_texture().get_image().save_png(pre + "_shop.png")
			for e in cs.enemies():
				if e.boss == "mid": e.take_hit(999999.0, false, cs.player, false)
			step = 2
			t = 0.0
		2:
			if t < 5.0: return false
			cs.player.position = cs.town_npc + Vector2(0, 40)
			cs.player.reset_physics_interpolation()
			step = 3
			t = 0.0
		3:
			if t < 0.8: return false
			if pre != "": root.get_viewport().get_texture().get_image().save_png(pre + "_open.png")
			cs._smith_open()
			_ok(cs.hud.shop.visible, "상점이 열림")
			cs.hud.shop.close_shop()
			_ok(cs.camp_fire != Vector2.INF, "모닥불이 있음")
			cs.player.hp = 10.0
			cs.player.mp = 5.0
			var e = cs.spawn_enemy(str(cs.act_def.pool[0][0]), cs.camp_fire + Vector2(250, 0))
			e.aggro = true
			G.run_time = 125.0
			cs.player.target = null   # 상점 방(몬스터 방)에서 잡은 공격 대상을 놓고 모닥불로
			cs.player.path = PackedVector2Array()
			cs.player.position = cs.camp_fire + Vector2(40, 30)
			cs.player.reset_physics_interpolation()
			set_meta("e", e)
			step = 4
			t = 0.0
		4:
			if cs.hud.augs_open(): cs.hud.pick_aug(str(cs.hud._aug_cards[0].id))
			if paused:
				t = 0.0
				return false
			if t < 1.0: return false
			var e = get_meta("e")
			cs._use_camp()   # 모닥불은 G로 써요 (3번)
			_ok(cs.player.hp == cs.player.stats.hp and cs.player.mp == cs.player.stats.mp, "모닥불 G: 체력·마나 가득")
			_ok(cs.player.buff.has("inv"), "모닥불 곁: 무적")
			_ok(not e.aggro, "모닥불 곁: 몬스터 어그로 풀림")
			var hp0: float = cs.player.hp
			cs.player.take_hit(50.0, false, e)
			_ok(cs.player.hp == hp0, "모닥불 곁: 맞아도 피해 없음")
			_ok(G.run_time > 125.5, "플레이 시간은 원정 전체로 이어짐 (%.0f초)" % G.run_time)
			if pre != "": root.get_viewport().get_texture().get_image().save_png(pre + "_fire.png")
			print("결과: 실패 %d개" % fails)
			return true
	return false
