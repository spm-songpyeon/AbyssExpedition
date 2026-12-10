extends SceneTree
## 중간보스 방 봉인 시험: 들어가면 닫힘 · 소환수도 방 안으로 · 밖으로 못 나감 · 중간보스를 잡으면 열림 · 보스방은 그대로
## 사진 tools/_shots/seal_mid.png
var t := 0.0
var step := -1
var fails := 0
var cs

func _ok(c: bool, m: String) -> void:
	print(("  OK  " if c else "  실패 ") + m)
	if not c: fails += 1

func _process(dt: float) -> bool:
	t += dt
	var G = root.get_node("Game")
	cs = current_scene
	if cs and cs.get("hud") and step > 0:   # 보상 창이 뜨면 골라서 닫아요
		if cs.hud.augs_open(): cs.hud.pick_aug(str(cs.hud._aug_cards[0].id))
		if cs.hud.boons_open(): cs.hud.pick_boon(str(G.boon_pool(1)[0].id))
	match step:
		-1:
			root.get_node("Meta").slot = -1
			G.new_run("nec", 0, 0, "summon")
			G.act = 1
			G.in_town = false
			change_scene_to_file("res://scenes/world.tscn")
			step = 0
		0:
			if cs == null or cs.get("player") == null or t < 2.0: return false
			if cs.hud.augs_open(): cs.hud.pick_aug(str(cs.hud._aug_cards[0].id))
			var p = cs.player
			p.buff["inv"] = 999.0
			_ok(not cs.mid_room.is_empty() and cs.mid_ref != null, "중간보스 방과 중간보스 찾음 (%s)" % (cs.mid_ref.key if cs.mid_ref else "없음"))
			p.skills.cast(0, p.position)
			p.skills.cast(0, p.position)
			p.skills.cast(3, p.position)
			step = 1; t = 0.0
		1:
			if t < 0.4: return false
			var p = cs.player
			var b: Dictionary = cs.mid_room
			var c: Vector2 = cs.dungeon.fpos(Vector2(b.cx, b.cy))
			# 소환수는 멀리 두고 강령술사만 방 안으로 걸어 들어간 것처럼
			for s in cs.ent_layer.get_children():
				if s.has_method("set_hp_k"): s._lp = c + Vector2(0, 100)
			p.position = c + Vector2(0, 100)
			p.reset_physics_interpolation()
			cs.mid_ref.stun = 999.0
			step = 2; t = 0.0
		2:
			if t < 0.5: return false
			_ok(not cs.seal.is_empty() and cs.seal.get("kind") == "mid", "중간보스 방에 들어가면 닫힘")
			var out := []
			for s in cs.ent_layer.get_children():
				if s.has_method("set_hp_k") and not s.still and not cs.in_seal(s.position): out.append(s.kind)
			_ok(out.is_empty(), "소환수도 모두 방 안 (밖에 남은 것 %s)" % [out])
			var im: Image = root.get_viewport().get_texture().get_image()
			im.save_png("res://tools/_shots/seal_mid.png")
			# 밖으로 나가 보기
			var c: Vector2 = cs.seal.c
			cs.player.position = c + Vector2(0, float(cs.seal.R) + 200)
			step = 3; t = 0.0
		3:
			if t < 0.3: return false
			_ok(cs.in_seal(cs.player.position), "닫힌 동안 밖으로 나가면 방 안으로 되돌아옴")
			cs.mid_ref.take_hit(999999.0, false, cs.player)
			step = 4; t = 0.0
		4:
			if paused:   # 중간보스를 잡으면 카메라가 보스방을 비추는 동안 멈춰요
				t = 0.0
				return false
			if t < 0.5: return false
			_ok(cs.seal.is_empty(), "중간보스를 잡으면 열림")
			# 보스방도 그대로 되는지
			var b: Dictionary = cs.field.br
			var c: Vector2 = cs.dungeon.fpos(Vector2(b.cx, b.cy))
			cs.player.position = c + Vector2(0, 80)
			cs.player.reset_physics_interpolation()
			cs.boss_ref.stun = 999.0
			step = 5; t = 0.0
		5:
			if t < 0.5: return false
			_ok(not cs.seal.is_empty() and cs.seal.get("kind") == "boss", "보스방도 그대로 닫힘")
			print("결과: 실패 %d개" % fails)
			return true
	return false
