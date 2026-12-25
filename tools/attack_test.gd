extends SceneTree
## 자동 공격 · 무빙샷 · 몬스터 체력바 시험
## godot --path . --resolution 1280x720 --script res://tools/attack_test.gd -- <사진 앞이름>
var t := 0.0
var step := -1
var ok := true
var pre := ""
var e0
var hp0 := 0.0
var hero := "trk"
var moved := false

func chk(name: String, v: bool) -> void:
	print(("  ✓ " if v else "  ✗ ") + name)
	if not v: ok = false

func _process(dt: float) -> bool:
	t += dt
	var G = root.get_node("Game")
	var cs = current_scene
	match step:
		-1:
			var a := OS.get_cmdline_user_args()
			pre = a[0] if a.size() > 0 else ""
			if a.size() > 1: hero = a[1]
			root.get_node("Meta").slot = -1
			G.new_run(hero, 1, 0, "")
			G.act = 0
			G.in_town = false
			change_scene_to_file("res://scenes/world.tscn")
			step = 0
		0:
			if cs == null or cs.get("player") == null or t < 1.5: return false
			if cs.hud.augs_open(): cs.hud.pick_aug(str(cs.hud._aug_cards[0].id))
			if cs.hud.boons_open(): cs.hud.pick_boon(str(G.boon_pool(1)[0].id))
			if paused: return false
			var p = cs.player
			# 적 하나만 가까이 두고 나머지는 멀리
			var es: Array = cs.enemies().filter(func(e): return not e.dead and e.boss == "" and not e.spawner)
			e0 = es[0]
			for e in cs.enemies().duplicate():
				if e != e0:
					cs._enemy_list.erase(e)
					e.queue_free()
			e0.set_physics_process(false)
			var rr: float = float(p.stats.rng) * 0.6 + 20
			e0.hp = 400.0   # 도중에 쓰러지지 않게
			e0.mhp = 400.0
			for i in 36:   # 영웅 둘레를 돌며 트인 자리에 (안 되면 조금씩 가까이)
				e0.position = p.position + Vector2.from_angle(i * 0.5) * rr * (1.0 if i < 13 else 0.6)
				if cs.dungeon.walkable(e0.position) and cs.dungeon.line_clear(p.position, e0.position):
					break
			hp0 = e0.hp
			print("[1] 가만히 있으면 자동 공격 (%s, 사거리 %.0f)" % [hero, p.stats.rng])
			step = 1
			t = 0.0
		1:
			if t < 2.0: return false
			chk("클릭 없이 적이 맞음 (%.0f → %.0f)" % [hp0, e0.hp], e0.hp < hp0)
			if pre != "": root.get_viewport().get_texture().get_image().save_png(pre + "_bar.png")
			var p = cs.player
			chk("맞은 일반 몬스터 머리 위에 체력바", e0.get_children().any(func(c): return c.get_script() != null and str(c.get_script().resource_path).ends_with("hp_bar.gd") and c.visible))
			print("[2] 움직이면서 쏘기 (무빙샷)")
			var e1 = e0
			e1.hp = e1.mhp
			hp0 = e1.hp
			p.target = null
			var dir: Vector2 = (e1.position - p.position).orthogonal().normalized()
			var dst: Vector2 = p.position + dir * 250
			if not cs.dungeon.walkable(dst): dst = p.position - dir * 250
			p.order_move(dst)
			p._atk_cd = 0.0
			step = 2
			t = 0.0
		2:
			var p = cs.player
			if t < 0.5 and p.target == null and not p.path.is_empty(): moved = true
			if t < 1.6: return false   # 투사체가 날아가는 시간까지
			chk("움직이는 동안 쏜 공격이 맞음 (%.0f → %.0f)" % [hp0, e0.hp], e0.hp < hp0)
			chk("쏘는 동안 걸음을 멈추지 않음", moved)
			print("결과: " + ("모두 통과" if ok else "실패 있음"))
			return true
	return false
