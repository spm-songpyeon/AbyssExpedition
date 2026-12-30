extends SceneTree
## 강령술사 소환수 시험: 체력(해골 30 + 강령술사 최대 체력 × 35% · 지옥불 100 + × 60%) · 암흑 의식 회복(10 + 주문력 100%) · 기본 공격력 없음 · 밴시 무적 · 적이 소환수를 노리고 때림 · 죽으면 사라짐
## 벽: 벽 너머 적에게 쏘지 않음 · 벽에 끼면 빠져나옴. 사진 tools/_shots/pet_hit.png
var t := 0.0
var step := -1
var fails := 0
var cs
var sk
var e
var wall_a := Vector2.ZERO
var wall_b := Vector2.ZERO
var bad_shots := 0
var seen := {}

func _ok(c: bool, m: String) -> void:
	print(("  OK  " if c else "  실패 ") + m)
	if not c: fails += 1

func _pets(kind: String) -> Array:
	var r := []
	for n in cs.ent_layer.get_children():
		if n.has_method("set_hp_k") and n.kind == kind and not n.is_queued_for_deletion(): r.append(n)
	return r

func _clear() -> void:
	for x in cs.enemies().duplicate():
		cs._enemy_list.erase(x)
		x.queue_free()

func _process(dt: float) -> bool:
	t += dt
	var G = root.get_node("Game")
	cs = current_scene
	match step:
		-1:
			root.get_node("Meta").slot = -1
			G.new_run("nec", 0, 0, "summon")
			G.act = 0
			G.in_town = false
			change_scene_to_file("res://scenes/world.tscn")
			step = 0
		0:
			if cs == null or cs.get("player") == null or t < 2.0: return false
			if cs.hud.augs_open(): cs.hud.pick_aug(str(cs.hud._aug_cards[0].id))
			_clear()
			var p = cs.player
			p.buff["inv"] = 999.0
			var aim: Vector2 = p.position + Vector2(100, 0)
			p.skills.cast(0, aim)
			p.skills.cast(0, aim)
			p.skills.cast(2, aim)
			p.skills.cast(3, aim)
			step = 1; t = 0.0
		1:
			if t < 1.5: return false
			var p = cs.player
			var aim0: Vector2 = p.position + Vector2(100, 0)
			var hpm: float = p.stats.hp
			var sks := _pets("skel")
			var hl := _pets("hell")
			var bs := _pets("banshee")
			_ok(sks.size() == 2 and hl.size() == 1 and bs.size() == p.skills.pet_cap(), "소환: 해골 %d · 지옥불 %d · 밴시 %d" % [sks.size(), hl.size(), bs.size()])
			_ok(not sks[0].inv and sks[0].mhp == round(30 + hpm * 0.35), "해골 궁수 체력 %d (30 + 강령술사 %d × 35%%)" % [sks[0].mhp, hpm])
			_ok(not hl[0].inv and hl[0].mhp == round(100 + hpm * 0.6), "지옥불 정령 체력 %d (100 + × 60%%)" % hl[0].mhp)
			_ok(bs[0].inv and bs[0].take_hit(50.0, false, null) == 0.0, "밴시는 무적")
			var pt: Array = cs.pet_targets()
			_ok(pt.size() == 3 and not bs[0] in pt, "적이 노릴 수 있는 소환수 3 (밴시 빠짐)")
			_ok(sks[0].mhp < hl[0].mhp, "해골보다 지옥불 정령 체력이 높음")
			var ap: float = p.skills._ap()
			_ok(absf(sks[0].dmg_fn.call() - 0.45 * ap * p.skills.pet_mul()) < 0.01 and absf(hl[0].dmg_fn.call() - 0.6 * ap * p.skills.pet_mul()) < 0.01 and absf(bs[0].dmg_fn.call() - 0.5 * ap * p.skills.pet_mul()) < 0.01, "소환수 기본 공격력 없음 (주문력 %d → 해골 %.1f · 지옥불 %.1f · 밴시 %.1f)" % [ap, sks[0].dmg_fn.call(), hl[0].dmg_fn.call(), bs[0].dmg_fn.call()])
			sks[0].hp = 1.0
			hl[0].hp = 1.0
			p.skills.cast(1, aim0)
			var rv: float = (10.0 + ap) * p.res_mul()
			_ok(absf(sks[0].hp - minf(sks[0].mhp, 1.0 + rv)) < 0.01 and absf(hl[0].hp - minf(hl[0].mhp, 1.0 + rv)) < 0.01, "암흑 의식(W): 해골 %.1f · 지옥불 정령 %.1f 로 회복 (10 + 주문력 %d = %.1f, 전체 회복 아님)" % [sks[0].hp, hl[0].hp, ap, rv])
			sks[0].hp = sks[0].mhp
			hl[0].hp = hl[0].mhp
			var im: Image = root.get_viewport().get_texture().get_image()
			if im != null: im.get_region(Rect2i(im.get_width() / 2 - 300, im.get_height() / 2 - 190, 600, 340)).save_png("res://tools/_shots/pet_look.png")
			# 레벨이 오르면 따라감
			p.lv += 9
			p.calc()
			step = 2; t = 0.0
		2:
			if t < 1.2: return false
			var p = cs.player
			var sks := _pets("skel")
			_ok(sks[0].mhp == round(30 + p.stats.hp * 0.35), "레벨 10: 해골 체력도 따라 오름 (%d / 강령술사 %d)" % [sks[0].mhp, p.stats.hp])
			# 적이 해골을 노리게: 해골 옆에 적, 강령술사는 멀리
			sk = sks[0]
			p.position = sk.position + Vector2(-260, 0)
			p.reset_physics_interpolation()
			e = cs.spawn_enemy(str(cs.act_def.pool[0][0]), sk.position + Vector2(50, 0))
			e.aggro = true
			e.dmg = sk.mhp * 0.2
			e.mhp = 99999.0
			e.hp = e.mhp
			for k in ["skel", "banshee", "hell"]:   # 소환수가 쏘면 적이 밀려나서 못 닿아요: 이 시험 동안만 쏘지 않게
				for q in _pets(k): q.set_meta("rate", q.rate); q.rate = 0.01; q._cd = 99.0
			step = 3; t = 0.0
		3:
			if t < 0.6 and is_instance_valid(sk) and sk.hp >= sk.mhp: return false
			if t < 0.6: pass
			if not has_meta("shot"):
				set_meta("shot", true)
				var im: Image = root.get_viewport().get_texture().get_image()
				if im != null: im.save_png("res://tools/_shots/pet_hit.png")
			if t < 6.0: return false
			var hurt := []
			for k in ["skel", "banshee", "hell"]:
				for q in _pets(k): q.rate = q.get_meta("rate"); q._cd = 0.0
			for k in ["skel", "hell"]:
				for q in _pets(k):
					if q.hp < q.mhp: hurt.append(k)
			_ok(hurt.size() > 0 or _pets("skel").size() + _pets("hell").size() < 3, "적이 소환수를 노려서 때림 (다친 소환수 %s)" % [hurt])
			if is_instance_valid(sk) and not sk.dead:
				sk.take_hit(99999.0, false, null)
			step = 4; t = 0.0
		4:
			if t < 0.2: return false
			_ok(not is_instance_valid(sk), "체력이 다 되면 해골이 사라짐")
			_ok(cs.player.skills.pets.size() == 1, "강령술사 해골 목록에서도 빠짐 (남은 %d)" % cs.player.skills.pets.size())
			_clear()
			# 벽 사이: 가까운데 벽으로 막힌 두 점 찾기
			var d = cs.dungeon
			var p = cs.player
			var found := false
			for i in 4000:
				var a: Vector2 = p.position + Vector2(randf_range(-1500, 1500), randf_range(-1500, 1500))
				var b: Vector2 = a + Vector2.from_angle(randf() * TAU) * randf_range(150, 230)
				if d.walkable(a) and d.walkable(b) and not d.line_clear(a, b) and d.path(a, b).size() > 0:
					wall_a = a; wall_b = b; found = true
					break
			_ok(found, "벽을 사이에 둔 두 점 찾음")
			p.position = wall_a + Vector2(0, 0)
			p.reset_physics_interpolation()
			sk = _pets("skel")[0]
			sk.position = wall_a + Vector2(10, 0) if d.walkable(wall_a + Vector2(10, 0)) else wall_a
			e = cs.spawn_enemy(str(cs.act_def.pool[0][0]), wall_b)
			e.stun = 999.0
			e.aggro = false
			for x in cs.proj_layer.get_children(): seen[x] = true
			step = 5; t = 0.0
		5:
			# 해골이 쏜 화살이 벽 너머로 나갔는지
			for x in cs.proj_layer.get_children():
				if seen.has(x): continue
				seen[x] = true
				if x.get("tag") == "pet" and is_instance_valid(sk) and x.position.distance_to(sk.position) < 30:
					if not cs.dungeon.line_clear(x.position, e.position) and x.position.distance_to(e.position) > 40:
						bad_shots += 1
			cs.player.position = wall_a
			if t < 3.0: return false
			_ok(bad_shots == 0, "벽 너머 적에게 쏘지 않음 (벽에 막힌 화살 %d발)" % bad_shots)
			# 벽에 끼우기
			var d = cs.dungeon
			var inwall: Vector2 = sk.position
			for i in 400:
				var q: Vector2 = sk.position + Vector2(randf_range(-200, 200), randf_range(-200, 200))
				if not d.walkable(q):
					inwall = q
					break
			sk.position = inwall
			step = 6; t = 0.0
		6:
			if t < 1.0: return false
			_ok(cs.dungeon.walkable(sk.position), "벽에 끼면 빠져나옴")
			# 점멸: 강령술사가 멀리 순간이동하면 소환수가 따라옴
			var p = cs.player
			var to: Vector2 = cs.dungeon.random_floor_near(p.position, 900.0, 500.0)
			p.position = to
			p.reset_physics_interpolation()
			step = 7; t = 0.0
		7:
			if t < 0.2: return false
			var far := []
			for k in ["skel", "hell", "banshee"]:
				for q in _pets(k):
					if q.position.distance_to(cs.player.position) > 150: far.append("%s %d" % [k, q.position.distance_to(cs.player.position)])
			_ok(far.is_empty(), "점멸·텔레포트하면 소환수가 곁으로 따라옴 (멀리 남은 것 %s)" % [far])
			print("결과: 실패 %d개" % fails)
			return true
	return false
