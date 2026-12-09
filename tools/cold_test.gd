extends SceneTree
## 5막 추위·모닥불 시험: 모닥불 개수 · 추위 차오름 · 100이면 얼어붙음 · G로 피우기 · 불 곁에서 녹기 · 엘퀴네스 50%에 꺼짐
## 사진: tools/_shots/c_cold.png (꺼진 불·게이지), c_lit.png (켜진 불)
var t := 0.0
var step := -1
var fails := 0
var h = null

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
			G.new_run("glad", 1, 0, "")
			G.act = 4
			G.in_town = false
			change_scene_to_file("res://scenes/world.tscn")
			step = 0
		0:
			if cs == null or cs.get("player") == null or t < 1.5: return false
			if cs.hud.augs_open(): cs.hud.pick_aug(str(cs.hud._aug_cards[0].id))
			if cs.hud.boons_open(): cs.hud.pick_boon(str(G.boon_pool(1)[0].id))
			if paused: return false
			_ok(cs.cold_map() and cs.hearths.size() >= 5, "5막 모닥불 %d개 (시작 방·무작위 방·보스 방 양쪽)" % cs.hearths.size())
			for e in cs.enemies().duplicate():
				cs._enemy_list.erase(e)
				e.queue_free()
			for x in cs.haz: x.pos = Vector2(-99999, -99999)
			h = cs.hearths[0]
			cs.player.position = h.pos + Vector2(0, 70)
			cs.player.reset_physics_interpolation()
			cs.player.cold = 97.0
			step = 1
			t = 0.0
		1:
			if t < 0.5: return false
			root.get_viewport().get_texture().get_image().save_png("res://tools/_shots/c_cold.png")
			if t < 3.5: return false
			_ok(cs.player.frz > 0 or cs.player.buff.has("stun") or cs.player.cold < 5.0, "추위 100: 얼어붙음 (추위 %.0f로 초기화)" % cs.player.cold)
			_ok(cs.g_hint() == "모닥불 피우기", "꺼진 불 앞 안내: %s" % cs.g_hint())
			cs._use_interact(cs.near_interact())
			cs.player.cold = 60.0
			step = 2
			t = 0.0
		2:
			if t < 1.2: return false
			_ok(h.used and cs.player.cold < 40.0, "불을 피우고 곁에 있으면 추위가 내려감 (60 → %.0f)" % cs.player.cold)
			root.get_viewport().get_texture().get_image().save_png("res://tools/_shots/c_lit.png")
			cs.hearths_out()
			_ok(not h.used, "엘퀴네스 50%: 모닥불이 모두 꺼짐")
			print("결과: 실패 %d개" % fails)
			return true
	return false
