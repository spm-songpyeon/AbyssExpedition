extends SceneTree
## 보물상자 · 스킬 강화 제단 · 엘리트 시험 (사진은 tools/_shots)
var t := 0.0
var step := -1
var act := 0
var diff := 1
var fails := 0
var pre := "res://tools/_shots/f"
var chest: Dictionary = {}

func _ok(c: bool, m: String) -> void:
	print(("  OK  " if c else "  실패 ") + m)
	if not c: fails += 1

func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s%d_%s.png" % [pre, act, n])

func _clear_pops(cs) -> bool:
	if cs.hud.augs_open(): cs.hud.pick_aug(str(cs.hud._aug_cards[0].id))
	if cs.hud.boons_open(): cs.hud.pick_boon(str(root.get_node("Game").boon_pool(1)[0].id))
	return paused

func _go(cs, p: Vector2) -> void:
	for e in cs.enemies():
		if e.position.distance_to(p) < 500 and e.boss == "":
			e.aggro = false
			e.calm_t = 99.0
	cs.player.position = p + Vector2(0, 70)
	cs.player.reset_physics_interpolation()

func _process(dt: float) -> bool:
	t += dt
	var G = root.get_node("Game")
	var cs = current_scene
	match step:
		-1:
			var a := OS.get_cmdline_user_args()
			act = int(a[0]) if a.size() > 0 else 0
			diff = int(a[1]) if a.size() > 1 else 1
			root.get_node("Meta").slot = -1
			G.new_run("glad", diff, 0, "")
			G.act = act
			G.in_town = false
			change_scene_to_file("res://scenes/world.tscn")
			step = 0
		0:
			if cs == null or cs.get("player") == null or t < 1.5: return false
			if _clear_pops(cs): return false
			var chests: Array = cs.interacts.filter(func(x): return x.kind == "chest")
			var salts: Array = cs.interacts.filter(func(x): return x.kind == "salt")
			var els: Array = cs.enemies().filter(func(e): return not e.elite.is_empty())
			var aff := {}
			for e in els:
				for k in e.elite: aff[k] = int(aff.get(k, 0)) + 1
			print("[%d막 %s] 상자 %d개, 스킬 제단 %d개, 엘리트 %d마리 %s" % [act + 1, ["쉬움", "보통", "어려움"][diff], chests.size(), salts.size(), els.size(), aff])
			var want: Array = [[2, 2], [3, 4], [5, 6]][diff]
			_ok(chests.size() >= want[0] and chests.size() <= want[1], "상자 수가 난이도에 맞음 (%d~%d)" % want)
			_ok(salts.size() == 1, "스킬 강화 제단 1개")
			_ok(els.size() > 0, "엘리트가 있음")
			# (엘리트 특성은 이제 1막부터 모두 나와요 — 예전 "1막에 강철 없음" 확인은 뺐어요)
			# 상자: 골드
			chest = chests[0]
			chest.roll = 0.2
			_go(cs, chest.pos)
			step = 1
			t = 0.0
		1:
			if t < 0.6: return false
			set_meta("g0", cs.player.gold)
			cs._use_interact(chest)
			_shot("chest_open")
			step = 2
			t = 0.0
		2:
			if t < 2.2: return false
			if cs.chest_fx: cs.chest_fx.skip()   # 상자 연출: 마지막 장면 → 닫기
			if cs.chest_fx: cs.chest_fx.skip()
			_ok(cs.player.gold >= int(get_meta("g0")) + 70, "골드 상자: +%dG" % (cs.player.gold - int(get_meta("g0"))))
			_shot("chest_gold")
			var chests: Array = cs.interacts.filter(func(x): return x.kind == "chest" and not x.used)
			chest = chests[0]
			chest.roll = 0.9
			_go(cs, chest.pos)
			set_meta("n0", cs.enemies().size())
			step = 3
			t = 0.0
		3:
			if t < 0.6: return false
			cs._use_interact(chest)
			step = 4
			t = 0.0
		4:
			if t < 2.2: return false
			_ok(cs.enemies().any(func(e): return e.key == "mimic"), "미믹 상자: 미믹이 나타남")
			_shot("mimic")
			for e in cs.enemies():
				if e.key == "mimic": e.take_hit(999999.0, false, cs.player, false)
			var salt: Dictionary = cs.interacts.filter(func(x): return x.kind == "salt")[0]
			_go(cs, salt.pos)
			set_meta("salt", salt)
			step = 5
			t = 0.0
		5:
			if t < 0.6: return false
			if _clear_pops(cs): return false
			cs.player.stones = 2
			cs._use_interact(get_meta("salt"))
			_ok(cs.hud.salt_open(), "스킬 강화 제단 창이 열림")
			_shot("salt")
			step = 6
			t = 0.0
		6:
			if t < 1.0: return false   # 카드가 다 뜰 때까지는 안 눌려요
			var rr: Button = cs.hud._boon_box.get_child(cs.hud._boon_box.get_child_count() - 1)
			rr.emit_signal("pressed")   # 다시 뽑기
			_ok(cs.player.stones == 1, "다시 뽑기에 마법의 돌 1개")
			step = 61
			t = 0.0
		61:
			if t < 1.0: return false
			var s0: Dictionary = G.salt.duplicate(true)
			var card: Button = cs.hud._boon_box.find_children("*", "Button", true, false).filter(func(b): return b.size.y > 100 and not b.is_queued_for_deletion())[0]
			card.emit_signal("pressed")
			_ok(str(G.salt) == str(s0), "카드만 누르면 아직 안 받음 (선택만)")
			cs.hud._pk.salt.ok.emit_signal("pressed")
			_ok(str(G.salt) != str(s0), "받기: 강화가 적용됨 %s" % G.salt)
			_ok(get_meta("salt").used, "제단을 다 씀")
			# 엘리트 사진
			var els: Array = cs.enemies().filter(func(e): return not e.elite.is_empty())
			if els.size() > 0:
				_go(cs, els[0].position + Vector2(0, -160))
			step = 7
			t = 0.0
		7:
			if t < 0.8: return false
			_shot("elite")
			cs.hud.shop.open_shop()
			cs.hud.shop.tab = "util"
			cs.hud.shop.refresh()
			step = 8
			t = 0.0
		8:
			if t < 0.5: return false
			_shot("shop")
			print("결과: 실패 %d개" % fails)
			return true
	return false
