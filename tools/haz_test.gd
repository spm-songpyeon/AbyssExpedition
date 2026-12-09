extends SceneTree
## 함정 시험: 막마다 함정 종류·개수, 밟으면 효과 (사진: tools/_shots/h<막>.png)
var t := 0.0
var step := -1
var act := 0
var fails := 0
var h: Dictionary = {}
var hp0 := 0.0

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
			act = int(a[0]) if a.size() > 0 else 0
			root.get_node("Meta").slot = -1
			G.new_run("glad", 1, int(a[1]) if a.size() > 1 else 0, "")
			G.act = act
			G.in_town = false
			change_scene_to_file("res://scenes/world.tscn")
			step = 0
		0:
			if cs == null or cs.get("player") == null or t < 1.5: return false
			if cs.hud.augs_open(): cs.hud.pick_aug(str(cs.hud._aug_cards[0].id))
			if cs.hud.boons_open(): cs.hud.pick_boon(str(G.boon_pool(1)[0].id))
			if paused: return false
			var ks := {}
			for x in cs.haz: ks[x.k] = int(ks.get(x.k, 0)) + 1
			print("[에피소드 %d · %d막] 함정 %s" % [G.ep + 1, act + 1, ks])
			_ok(not cs.haz.is_empty(), "함정이 있음")
			h = cs.haz[0]
			for e in cs.enemies():
				e.aggro = false
				e.calm_t = 99.0
				if e.position.distance_to(h.pos) < 700 and e.boss == "":
					cs._enemy_list.erase(e)
					e.queue_free()
			cs.player.position = h.pos + (Vector2(0, 0) if h.k != "bars" else Vector2(0, 10))
			cs.player.reset_physics_interpolation()
			hp0 = cs.player.hp
			step = 1
			t = 0.0
		1:
			if h.k == "storm" or h.k == "bliz":
				cs.player.position = h.pos
			if t < 1.2: return false
			match str(h.k):
				"web": _ok(cs.player.buff.has("hazslow"), "거미줄: 둔화")
				"bars": _ok(not h.arm and cs.player.hp < hp0, "창살 함정: 기절 + 체력 감소 (%.0f → %.0f)" % [hp0, cs.player.hp])
				_: _ok(cs.player.hp < hp0, "%s: 체력 감소 (%.0f → %.0f)" % [h.k, hp0, cs.player.hp])
			root.get_viewport().get_texture().get_image().save_png("res://tools/_shots/h%d.png" % act)
			print("결과: 실패 %d개" % fails)
			return true
	return false
