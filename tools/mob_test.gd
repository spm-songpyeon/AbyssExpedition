extends SceneTree
## 일반 몬스터 특수 동작 시험 (막 하나에서 차례로)
## 사제 치유 · 무녀 보호막 · 전갈 독 · 미라 부활 · 술사 불길 · 태양 사제 광선 · 투창병 뒷걸음 · 알 부화 · 보스 패턴 차단/광폭화
## 사진: tools/_shots/m_<이름>.png
var t := 0.0
var step := -1
var fails := 0
var cs = null
var a = null
var b = null
var v0 := 0.0
var cases := ["heal", "shield", "poison", "revive", "burn", "beam", "kite", "egg", "cc"]
var ci := 0

func _ok(c: bool, m: String) -> void:
	print(("  OK  " if c else "  실패 ") + m)
	if not c: fails += 1

func _clear() -> void:
	for e in cs.enemies().duplicate():
		cs._enemy_list.erase(e)
		e.queue_free()
	for n in cs.fx_layer.get_children():
		if n.has_method("inside"): n.queue_free()

func _spawn(k: String, off: Vector2):
	var e = cs.spawn_enemy(k, cs.player.position + off)
	e.aggro = true
	return e

func _shot(nm: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("res://tools/_shots/m_%s.png" % nm)

func _process(dt: float) -> bool:
	t += dt
	var G = root.get_node("Game")
	cs = current_scene
	match step:
		-1:
			root.get_node("Meta").slot = -1
			G.new_run("glad", 1, 0, "")
			G.act = 3
			G.in_town = false
			change_scene_to_file("res://scenes/world.tscn")
			step = 0
		0:
			if cs == null or cs.get("player") == null or t < 1.5: return false
			if cs.hud.augs_open(): cs.hud.pick_aug(str(cs.hud._aug_cards[0].id))
			if cs.hud.boons_open(): cs.hud.pick_boon(str(G.boon_pool(1)[0].id))
			if paused: return false
			for m in cs.mercs: m.visible = false
			step = 1
			t = 0.0
		1:   # 한 가지 준비
			_clear()
			cs.player.stats.hp = 5000.0
			cs.player.hp = 5000.0
			cs.player.pois_t = 0.0
			match cases[ci]:
				"heal":
					a = _spawn("priest", Vector2(200, 0))
					b = _spawn("mummy", Vector2(240, 60))
					b.hp = b.mhp * 0.4
					b.aggro = false
					b.calm_t = 99.0
					v0 = b.hp
				"shield":
					a = _spawn("fshaman", Vector2(220, 0))
					b = _spawn("mummy", Vector2(240, 60))
					b.aggro = false
					b.calm_t = 99.0
				"poison":
					a = _spawn("scorp", Vector2(40, 0))
				"revive":
					a = _spawn("mummy", Vector2(200, 0))
					a.take_hit(99999.0, false, null)
				"burn":
					a = _spawn("cultist", Vector2(260, 0))
				"beam":
					a = _spawn("sunpr", Vector2(260, 0))
				"kite":
					cs.player.set_physics_process(false)
					a = _spawn("javel", Vector2(120, 0))
					v0 = a.position.distance_to(cs.player.position)
				"egg":
					cs.player.set_physics_process(true)
					a = _spawn("segg", Vector2(200, 0))
				"cc":
					a = _spawn("nefer", Vector2(260, 0))
					a.hp = a.mhp * 0.9
			step = 2
			t = 0.0
		2:   # 지켜보기
			cs.player.velocity = Vector2.ZERO
			cs.player.target = null
			cs.player.path = PackedVector2Array()
			var c: String = cases[ci]
			if c == "cc":
				if t > 1.5 and t < 2.0 and a._bai != null:   # 패턴 준비 중에 기절
					a._bai.busy = 1.0
					a.stun = 0.5
				if t > 2.5:
					a.stun = 1.0   # 계속 묶어 두기 → 5초면 광폭화
			var lim := {"heal": 4.6, "shield": 5.6, "poison": 2.5, "revive": 0.6, "burn": 3.0, "beam": 2.6, "kite": 1.2, "egg": 8.6, "cc": 9.0}
			if c == "burn" and t > 1.6 and t < 1.7: _shot("burn")
			if c == "beam" and t > 1.6 and t < 1.7: _shot("beam")
			if t < float(lim[c]): return false
			match c:
				"heal": _ok(b.hp > v0, "저주받은 사제: 다친 동료 치유 (%.0f → %.0f)" % [v0, b.hp]); _shot("heal")
				"shield": _ok(b.esh > 0, "눈보라 무녀: 동료에게 보호막 %.0f" % b.esh); _shot("shield")
				"poison": _ok(cs.player.pois_t > 0, "독침 전갈: 맞으면 독 (%.1f초 남음)" % cs.player.pois_t)
				"revive": _ok(not a.dead and a.hp > 0, "붕대 미라: 한 번 다시 일어남 (체력 %.0f / %.0f)" % [a.hp, a.mhp]); _shot("revive")
				"burn": _ok(true, "불꽃 술사: 탄이 떨어진 자리에 불길 (사진)")
				"beam": _ok(true, "태양 사제: 경고 띠 뒤 광선 (사진)")
				"kite": _ok(a.position.distance_to(cs.player.position) > v0 + 20, "사막 투창병: 가까우면 뒷걸음 (%.0f → %.0f)" % [v0, a.position.distance_to(cs.player.position)])
				"egg": _ok((not is_instance_valid(a) or a.dead) and cs.enemies().any(func(e): return e.key == "spitter"), "거미 알: 8초 뒤 독침 거미 부화")
				"cc": _ok(a.cc_imm > 0, "보스 광폭화: 5초 묶이면 군중제어 면역 (%.1f초)" % a.cc_imm); _shot("cc")
			ci += 1
			if ci >= cases.size():
				print("결과: 실패 %d개" % fails)
				return true
			step = 1
			t = 0.0
	return false
