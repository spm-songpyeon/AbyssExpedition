extends SceneTree
## 스펠 창 시험: 타이틀 → 스펠 창에서 D·F 바꾸기 → 원정에서 6가지 써 보기 (시험 슬롯 tools/_shots/test_slot*)
## 사진: tools/_shots/sp_title.png · sp_win.png · sp_run.png
var t := 0.0
var step := -1
var fails := 0
var w = null

func _ok(c: bool, m: String) -> void:
	print(("  OK  " if c else "  실패 ") + m)
	if not c: fails += 1

func _process(dt: float) -> bool:
	t += dt
	var M = root.get_node("Meta")
	var G = root.get_node("Game")
	var cs = current_scene
	match step:
		-1:
			M.prefix = "res://tools/_shots/test_"
			for i in 3: M.erase_slot(i)
			M.use_slot(0)
			M.data["spl"] = ["heal", "flash"]
			M.save()
			change_scene_to_file("res://scenes/title.tscn")
			step = 0
		0:
			if cs == null or t < 1.0: return false
			root.get_viewport().get_texture().get_image().save_png("res://tools/_shots/sp_title.png")
			cs.open_spells()
			for c in cs.get_children():
				if c.has_method("_pick"): w = c
			step = 1
			t = 0.0
		1:
			if t < 0.4: return false
			w._pick("clar")    # D 칸 → 총명 (그다음 F 칸이 골라져요)
			w._pick("ghost")   # F 칸 → 유체화
			_ok(M.data.spl == ["clar", "ghost"], "스펠 창에서 D=총명 F=유체화 (%s)" % [M.data.spl])
			step = 2
			t = 0.0
		2:
			if t < 0.4: return false
			root.get_viewport().get_texture().get_image().save_png("res://tools/_shots/sp_win.png")
			w.close()
			step = 3
			t = 0.0
		3:
			if t < 0.3: return false
			_ok(cs._spell_btn.text.contains("총명"), "타이틀 버튼: %s" % cs._spell_btn.text)
			G.new_run("glad", 1, 0, "")
			G.act = 0
			G.in_town = false
			change_scene_to_file("res://scenes/world.tscn")
			step = 4
			t = 0.0
		4:
			if cs == null or cs.get("player") == null or t < 1.5: return false
			if cs.hud.augs_open(): cs.hud.pick_aug(str(cs.hud._aug_cards[0].id))
			if cs.hud.boons_open(): cs.hud.pick_boon(str(G.boon_pool(1)[0].id))
			if paused: return false
			var p = cs.player
			_ok(p.SPELLS[0].id == "clar" and p.SPELLS[1].id == "ghost", "원정 D·F 칸: %s · %s" % [p.SPELLS[0].n, p.SPELLS[1].n])
			var ms0: float = p.move_spd()
			p.cast(4, p.position)
			p.cast(5, p.position)
			_ok(p.buff.has("clar") and p.buff.has("ghost") and p.move_spd() > ms0 * 1.5, "총명·유체화 효과 (이동 %.0f → %.0f)" % [ms0, p.move_spd()])
			for id in ["barr", "dance"]:
				p.SPELLS[0] = p.SPELL_DEF[id].duplicate()
				p.SPELLS[0]["id"] = id
				p.cd[4] = 0.0
				p.cast(4, p.position)
			_ok(p.buff.has("dance"), "검무 효과")
			step = 5
			t = 0.0
		5:
			if t < 0.3: return false
			_ok(cs.player.shield > 0, "방어막 효과 (보호막 %.0f)" % cs.player.shield)
			print("결과: 실패 %d개" % fails)
			return true
	return false
