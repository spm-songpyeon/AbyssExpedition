extends SceneTree
## 보호막 시험: 5초 동안 서서히 줄고 5초에 사라지는지, 맞으면 깎이는지, 시간 적힌 보호막(비전 2초)은 그 시간에 사라지는지
var t := 0.0
var step := -1
var pre := ""
var log_t := [0.0, 1.0, 2.5, 4.9, 5.2]
var li := 0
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
			root.get_node("Meta").slot = -1
			G.new_run("pri", 1, 0, "")
			G.act = 0
			G.in_town = false
			G.mercs = [{"h": "glad", "b": 0, "hpf": 1.0, "dead": false, "gold": 700.0, "inv": [], "myth": ""}]
			change_scene_to_file("res://scenes/world.tscn")
			step = 0
		0:
			if cs == null or cs.get("player") == null or t < 1.5: return false
			if cs.hud.augs_open(): cs.hud.pick_aug(str(cs.hud._aug_cards[0].id))
			if cs.hud.boons_open(): cs.hud.pick_boon(str(G.boon_pool(1)[0].id))
			if paused: return false
			for e in cs.enemies():   # 방해 없이
				e.position += Vector2(0, 0)
				e.aggro = false
				e.set_physics_process(false)
			cs.player.shield += 40.0                       # 이름 없는 보호막 → 5초
			cs.mercs[0].add_shield(30.0)
			step = 1
			t = 0.0
		1:
			if li < log_t.size() and t >= log_t[li]:
				print("%.1f초: 플레이어 보호막 %.1f, 용병 보호막 %.1f" % [t, cs.player.shield, cs.mercs[0].shield])
				if li == 1:
					_ok(cs.player.shield < 40.0 and cs.player.shield > 28.0, "1초 뒤 서서히 줄어듦 (약 32)")
					if pre != "": root.get_viewport().get_texture().get_image().save_png(pre + "_shield.png")
				if li == 3: _ok(cs.player.shield > 0.0 and cs.player.shield < 3.0, "4.9초에 조금 남음")
				if li == 4:
					_ok(cs.player.shield == 0.0 and cs.mercs[0].shield == 0.0, "5초가 지나면 사라짐")
				li += 1
			if li >= log_t.size():
				cs.player.shield += 50.0
				cs.player.take_hit(20.0, true, null)
				print("맞은 뒤: %.1f" % cs.player.shield)
				_ok(cs.player.shield > 25.0 and cs.player.shield < 50.0, "맞으면 보호막이 먼저 깎임")
				cs.player.shield = 0.0
				cs.player.sh_layers.clear()
				cs.player.skills.add_shield(20.0, 2.0)
				step = 2
				t = 0.0
		2:
			if t < 2.1: return false
			_ok(cs.player.shield == 0.0, "2초짜리 보호막은 2초에 사라짐")
			cs.player.shield += 40.0
			step = 3
			t = 0.0
		3:
			if t < 3.0: return false
			cs.player.shield += 40.0
			print("3초에 새 보호막: %.1f" % cs.player.shield)
			step = 4
		4:
			if t < 5.2: return false
			print("5.2초: %.1f (첫 보호막은 사라지고 두 번째만 남음)" % cs.player.shield)
			_ok(cs.player.shield > 19.0 and cs.player.shield < 26.0, "겹친 보호막은 시간이 따로 돎")
			print("결과: 실패 %d개" % fails)
			return true
	return false
