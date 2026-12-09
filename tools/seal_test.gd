extends SceneTree
## 보스방 봉인 · 에피소드 개방 시험 (시험 슬롯 user://test_slot*)
## godot --path . --resolution 1280x720 --script res://tools/seal_test.gd -- <사진 저장 앞이름>
var t := 0.0
var step := -1
var ok := true
var pre := ""

func chk(name: String, v: bool) -> void:
	print(("  ✓ " if v else "  ✗ ") + name)
	if not v: ok = false

func _process(dt: float) -> bool:
	t += dt
	var M = root.get_node("Meta")
	var G = root.get_node("Game")
	var cs = current_scene
	match step:
		-1:
			var a := OS.get_cmdline_user_args()
			pre = a[0] if a.size() > 0 else ""
			M.prefix = "user://test_"
			for i in 3: M.erase_slot(i)
			M.use_slot(0)
			print("[1] 에피소드 개방")
			chk("처음엔 에피소드 1만 열림", M.ep_open(0) and not M.ep_open(1))
			M.data.epClr = {"0": 2}
			chk("에피소드 1 보통 완수로는 안 열림", not M.ep_open(1))
			M.data.epClr = {"0": 3}
			chk("에피소드 1 어려움 완수 → 에피소드 2 열림, 3은 닫힘", M.ep_open(1) and not M.ep_open(2))
			M.data.epClr = {"0": 3, "1": 3}
			chk("에피소드 2 어려움 완수 → 에피소드 3 열림", M.ep_open(2) and not M.ep_open(3))
			M.data.epClr = {"0": 3}
			M.save()
			change_scene_to_file("res://scenes/title.tscn")
			step = 0
		0:
			if cs == null or t < 1.0: return false
			cs._pick_ep(3)
			chk("잠긴 에피소드 4는 눌러도 안 골라짐 (지금 %d)" % (cs._ep + 1), cs._ep == 0)
			cs._pick_ep(1)
			chk("열린 에피소드 2는 골라짐", cs._ep == 1)
			if pre != "": root.get_viewport().get_texture().get_image().save_png(pre + "_ep.png")
			G.new_run("glad", 1, 0, "")
			G.act = 4
			G.in_town = false
			change_scene_to_file("res://scenes/world.tscn")
			step = 1
			t = 0.0
		1:
			if cs == null or cs.get("player") == null or t < 1.5: return false
			if cs.hud.augs_open(): cs.hud.pick_aug(str(cs.hud._aug_cards[0].id))
			if cs.hud.boons_open(): cs.hud.pick_boon(str(G.boon_pool(1)[0].id))
			if paused: return false
			print("[2] 보스방 봉인 (5막)")
			var p = cs.player
			var b: Dictionary = cs.field.br
			var c: Vector2 = cs.dungeon.fpos(Vector2(b.cx, b.cy))
			chk("들어가기 전엔 안 닫힘", cs.seal.is_empty())
			p.position = c + Vector2(0, 40)
			p.reset_physics_interpolation()
			step = 2
			t = 0.0
		2:
			if t < 0.4 or paused: return false
			var p = cs.player
			chk("보스방 안에 들어가면 닫힘", not cs.seal.is_empty())
			var c: Vector2 = cs.seal.c
			var R: float = cs.seal.R
			var dd: Dictionary = cs.field.br.doors[0]
			var out: Vector2 = c + Vector2(dd.dx, dd.dy) * (R + 120)
			chk("문 밖 자리는 막힘 (in_seal=false)", not cs.in_seal(out))
			var to: Vector2 = p.skills.clamp_to(p.position, out, 2000)
			chk("이동기 도착점이 방 안으로 줄어듦 (중심에서 %.0f / 반지름 %.0f)" % [to.distance_to(c), R], cs.in_seal(to))
			p.skills.teleport(out)
			chk("순간이동으로 밖에 못 나감", cs.in_seal(p.position))
			p.position = out   # 돌진·밀려남처럼 억지로 밖에 놓아도
			step = 3
			t = 0.0
		3:
			if t < 0.3: return false
			var p = cs.player
			chk("밖으로 밀려나가도 다음 순간 방 안으로 돌아옴 (중심에서 %.0f)" % p.position.distance_to(cs.seal.c), cs.in_seal(p.position) and cs.dungeon.walkable(p.position))
			if pre != "": root.get_viewport().get_texture().get_image().save_png(pre + "_seal.png")
			cs.boss_ref.take_hit(999999.0, false, p, false)
			step = 4
			t = 0.0
		4:
			if t < 0.5: return false
			chk("보스를 잡으면 열림", cs.seal.is_empty())
			print("결과: " + ("모두 통과" if ok else "실패 있음"))
			for i in 3: M.erase_slot(i)
			return true
	return false
