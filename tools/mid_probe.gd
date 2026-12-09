extends SceneTree
## 중간 보스 확인용: 막마다 관문이 생기는지, 중간 보스를 잡으면 관문·메시지·카메라가 나오는지
var t := 0.0
var step := -1
var act := 0
var pre := ""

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
			G.mercs = [{"h": "pri", "b": 0, "hpf": 1.0, "dead": false, "gold": 700.0, "inv": [], "myth": ""}, {"h": "ele", "b": 0, "hpf": 1.0, "dead": false, "gold": 700.0, "inv": [], "myth": ""}]
			G.in_town = false
			change_scene_to_file("res://scenes/world.tscn")
			step = 0
		0:
			if cs == null or cs.get("player") == null or t < 1.5: return false
			if cs.hud.augs_open(): cs.hud.pick_aug(str(cs.hud._aug_cards[0].id))
			if cs.hud.boons_open(): cs.hud.pick_boon(str(G.boon_pool(1)[0].id))
			if paused: return false
			var mid = null
			for e in cs.enemies():
				if e.boss == "mid": mid = e
			print("[%d막] 관문 있음=%s  중간보스=%s  보스 체력바 대상=%s" % [act + 1, not cs.gate.is_empty(), mid.display_name if mid else "없음", cs.boss_ref.display_name if cs.boss_ref else "없음"])
			if mid:
				cs.player.position = mid.position + Vector2(120, 0)
				cs.player.reset_physics_interpolation()
			step = 1
			t = 0.0
		1:
			if t < 1.0: return false
			var mid = null
			for e in cs.enemies():
				if e.boss == "mid": mid = e
			if mid:
				mid.aggro = true
				mid.take_hit(mid.hp * 0.4, false, cs.player, false)
			step = 2
			t = 0.0
		2:
			if t < 0.5: return false
			if pre != "": root.get_viewport().get_texture().get_image().save_png(pre + "_midhp.png")
			for e in cs.enemies():
				if e.boss == "mid": e.take_hit(999999.0, false, cs.player, false)
			step = 3
			t = 0.0
		3:
			if t < 5.0: return false
			if cs.mercs.size() > 1: cs.mercs[1].hp *= 0.45
			print("  보스 표시 자리=%s" % cs.boss_mark())
			print("  처치 뒤: 관문 열림=%s  게임 멈춤(카메라 연출)=%s" % [cs.gate.get("open", "관문없음"), paused])
			if pre != "": root.get_viewport().get_texture().get_image().save_png(pre + "_gate.png")
			return true
	return false
