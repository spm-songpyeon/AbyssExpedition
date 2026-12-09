extends SceneTree
## 보스 패턴 시험: 보스 한 명을 플레이어 앞에 두고 8초 동안 지켜봐요 (플레이어는 죽지 않게)
## 인자: 보스 키 [막 번호]   사진: tools/_shots/b_<키>_1.png, _2.png
var t := 0.0
var step := -1
var k := "grak"
var b = null
var zones := 0
var shots := 0
var kinds := {}
var summ := 0
var n0 := 0
var shot_n := 0

func _process(dt: float) -> bool:
	t += dt
	var G = root.get_node("Game")
	var cs = current_scene
	match step:
		-1:
			var a := OS.get_cmdline_user_args()
			k = a[0] if a.size() > 0 else "grak"
			root.get_node("Meta").slot = -1
			G.new_run("glad", 1, 0, "")
			G.act = int(a[1]) if a.size() > 1 else 0
			G.in_town = false
			change_scene_to_file("res://scenes/world.tscn")
			step = 0
		0:
			if cs == null or cs.get("player") == null or t < 1.5: return false
			if cs.hud.augs_open(): cs.hud.pick_aug(str(cs.hud._aug_cards[0].id))
			if cs.hud.boons_open(): cs.hud.pick_boon(str(G.boon_pool(1)[0].id))
			if paused: return false
			for e in cs.enemies().duplicate():
				cs._enemy_list.erase(e)
				e.queue_free()
			for m in cs.mercs: m.visible = false
			b = cs.spawn_enemy(k, cs.player.position + Vector2(260, 0))
			b.aggro = true
			b.hp = b.mhp * 0.45   # 50% 소환·격노 아래 패턴도 보게
			cs.player.stats.hp = 99999.0
			cs.player.hp = 99999.0
			n0 = cs.enemies().size()
			step = 1
			t = 0.0
		1:
			cs.player.hp = 99999.0
			for z in cs.fx_layer.get_children():
				if z.has_method("inside") and not z.has_meta("seen"):
					z.set_meta("seen", true)
					zones += 1
					kinds[z.kind] = true
			for pr in cs.proj_layer.get_children():
				if "from_player" in pr and not pr.from_player and not pr.has_meta("seen"):
					pr.set_meta("seen", true)
					shots += 1
			var any_z: bool = cs.fx_layer.get_children().any(func(z): return z.has_method("inside") and not z._fired)
			if k == "elq" and t > 10.6 and shot_n < 3:
				shot_n = 3
				root.get_viewport().get_texture().get_image().save_png("res://tools/_shots/b_jail.png")
			if any_z and shot_n < 2 and t > 1.0 + shot_n * 3.0:
				shot_n += 1
				root.get_viewport().get_texture().get_image().save_png("res://tools/_shots/b_%s_%d.png" % [k, shot_n])
			if t < (12.5 if k == "elq" else 9.0): return false
			summ = cs.enemies().size() - n0
			var ok: bool = (zones + shots > 0 or b._bai.whirl > 0 or b._bai._wt != 0.0) and not b.dead
			print("%s [%s] 장판 %d개 %s · 탄 %d발 · 부하 %d · %s" % ["  OK  " if ok else "  실패 ", b.display_name, zones, kinds.keys(), shots, summ, "얼음 감옥" if cs.enemies().any(func(e): return e.key == "iprison") else ""])
			return true
	return false
