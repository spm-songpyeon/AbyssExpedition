extends SceneTree
## 스킬 칸 마우스 설명 · 아래 바 장비 칸 · 방향키 구르기 방향 시험
var t := 0.0
var step := -1
var fails := 0
var x0 := 0.0

func _ok(c: bool, m: String) -> void:
	print(("  OK  " if c else "  실패 ") + m)
	if not c: fails += 1

func _process(dt: float) -> bool:
	t += dt
	var G = root.get_node("Game")
	var cs = current_scene
	match step:
		-1:
			root.get_node("Meta").slot = -1
			G.new_run("trk", 1, 0, "shot")
			G.act = 0
			G.in_town = false
			change_scene_to_file("res://scenes/world.tscn")
			step = 0
		0:
			if cs == null or cs.get("player") == null or t < 1.5: return false
			if cs.hud.augs_open(): cs.hud.pick_aug(str(cs.hud._aug_cards[0].id))
			if cs.hud.boons_open(): cs.hud.pick_boon(str(G.boon_pool(1)[0].id))
			if paused: return false
			var ids: Array = DB_items()
			G.inv = ids
			G.boots = "swift" if root.get_node("DB").boots.size() > 0 else ""
			G.boots = str(root.get_node("DB").boots[0].id)
			cs.player.calc()
			for e in cs.enemies():
				e.aggro = false
				e.calm_t = 99.0
			root.get_viewport().warp_mouse(cs.hud._slot_rect(1).get_center())
			step = 1
			t = 0.0
		1:
			if t < 0.4: return false
			_ok(cs.hud._tip.visible and cs.hud._tip_txt.text.contains("구르기"), "W 칸에 마우스: 스킬 설명이 보임")
			root.get_viewport().get_texture().get_image().save_png("res://tools/_shots/u_tip.png")
			root.get_viewport().warp_mouse(cs.hud._inv_rect(0).get_center())
			step = 2
			t = 0.0
		2:
			if t < 0.4: return false
			_ok(cs.hud._tip.visible and cs.hud._tip_i == 100, "장비 칸에 마우스: 아이템 설명이 보임")
			root.get_viewport().get_texture().get_image().save_png("res://tools/_shots/u_inv.png")
			root.get_viewport().warp_mouse(Vector2(640, 200))
			# 방향키 조작: 오른쪽으로 걷다가 W(구르기) → 오른쪽으로 굴러야 함 (가까운 적 쪽이 아니라)
			G.ctrl = "keys"
			cs.player.move_a = 0.0
			cs.player.cd[1] = 0.0
			cs.player.mp = cs.player.stats.mp
			x0 = cs.player.position.x
			var ev := InputEventAction.new()
			ev.action = "skill_w"
			ev.pressed = true
			cs._unhandled_input(ev)
			step = 3
			t = 0.0
		3:
			if t < 0.6: return false
			var dx: float = cs.player.position.x - x0
			_ok(dx > 100.0, "방향키 구르기: 나아가던 오른쪽으로 %.0f 이동" % dx)
			print("결과: 실패 %d개" % fails)
			return true
	return false

func DB_items() -> Array:
	var out: Array = []
	for id in root.get_node("DB").items:
		out.append(id)
		if out.size() >= 5: break
	return out
