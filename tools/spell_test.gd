extends SceneTree
## 스펠 시험: 룬 창에서 D·F 바꾸기 (사진 tools/_shots/sp_win.png) → 원정에서 6가지 써 보기
var t := 0.0
var step := -1
var fails := 0
var w = null
var keep: Array = []

func _ok(c: bool, m: String) -> void:
	print(("  OK  " if c else "  실패 ") + m)
	if not c: fails += 1

func _btn_named(nm: String):
	for b in w._spl.get_children():
		if b is Button and _has_text(b, nm):
			return b
	return null

func _has_text(n: Node, s: String) -> bool:
	if n is Label and n.text == s: return true
	for c in n.get_children():
		if _has_text(c, s): return true
	return false

func _process(dt: float) -> bool:
	t += dt
	var M = root.get_node("Meta")
	var G = root.get_node("Game")
	var cs = current_scene
	match step:
		-1:
			M.slot = -1
			keep = M.data.get("spl", ["heal", "flash"]).duplicate()
			M.data["spl"] = ["heal", "flash"]
			w = load("res://scripts/rune_win.gd").new(load("res://fonts/Pretendard-Bold.otf") if ResourceLoader.exists("res://fonts/Pretendard-Bold.otf") else ThemeDB.fallback_font, load("res://fonts/Pretendard-Regular.otf"), "glad")
			root.add_child(w)
			step = 0
		0:
			if t < 0.5: return false
			# D 칸 → 총명, 그다음(자동으로 F 칸) → 유체화
			_btn_named("총명").pressed.emit()
			_btn_named("유체화").pressed.emit()
			_ok(M.data.spl == ["clar", "ghost"], "룬 창에서 D=총명 F=유체화로 바꿈 (%s)" % [M.data.spl])
			step = 1
			t = 0.0
		1:
			if t < 0.4: return false
			root.get_viewport().get_texture().get_image().save_png("res://tools/_shots/sp_win.png")
			w.queue_free()
			G.new_run("glad", 1, 0, "")
			G.act = 0
			G.in_town = false
			change_scene_to_file("res://scenes/world.tscn")
			step = 2
			t = 0.0
		2:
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
			step = 3
			t = 0.0
		3:
			if t < 0.3: return false
			var p = cs.player
			_ok(p.shield > 0, "방어막 효과 (보호막 %.0f)" % p.shield)
			root.get_viewport().get_texture().get_image().save_png("res://tools/_shots/sp_run.png")
			M.data["spl"] = keep
			print("결과: 실패 %d개" % fails)
			return true
	return false
