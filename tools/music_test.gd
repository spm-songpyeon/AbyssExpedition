extends SceneTree
## 배경음악 시험: 1막 필드 곡 → 중간보스 곡 → 막보스 곡 → 보스가 죽으면 필드 · 반복 이음새 · 마을은 조용 · 5막은 1막 곡으로
var t := 0.0
var step := -1
var fails := 0
var M

func _ok(c: bool, m: String) -> void:
	print(("  OK  " if c else "  실패 ") + m)
	if not c: fails += 1

func _boss(cs, kind: String):
	for e in cs.enemies():
		if e.boss == kind and not e.dead: return e
	return null

func _process(dt: float) -> bool:
	t += dt
	var G = root.get_node("Game")
	M = root.get_node("Music")
	var cs = current_scene
	match step:
		-1:
			root.get_node("Meta").slot = -1
			G.new_run("glad", 1, 0, "")
			G.act = 0
			G.in_town = false
			change_scene_to_file("res://scenes/world.tscn")
			step = 0
		0:
			if cs == null or cs.get("player") == null or t < 3.0: return false
			if cs.hud.augs_open(): cs.hud.pick_aug(str(cs.hud._aug_cards[0].id))
			_ok(M.cur == "act1_field", "1막 들어가면 필드 곡 (%s)" % M.cur)
			var mb = _boss(cs, "mid")
			cs.player.position = mb.position + Vector2(200, 0)
			cs.player.reset_physics_interpolation()
			mb.aggro = true
			step = 1; t = 0.0
		1:
			cs.player.hp = cs.player.stats.hp
			if t < 3.0: return false
			_ok(M.cur == "act1_mid", "중간보스와 싸우면 중간보스 곡 (%s)" % M.cur)
			var n := 0
			for v in M._voices: if is_instance_valid(v.p) and v.p.playing: n += 1
			_ok(n == 1, "앞 곡은 다 작아져서 치워짐 (재생 중 %d개)" % n)
			var mb = _boss(cs, "mid")   # 중간보스는 쓰러뜨려요 (살아 있으면 쫓아와서 중간보스 곡이 맞아요)
			mb.take_hit(999999.0, false, cs.player)
			var b = _boss(cs, "act")
			cs.player.position = b.position + Vector2(200, 0)
			cs.player.reset_physics_interpolation()
			b.aggro = true
			step = 2; t = 0.0
		2:
			cs.player.hp = cs.player.stats.hp
			if t < 1.0: return false
			_ok(M.cur == "act1_boss", "막보스 곡 (%s)" % M.cur)
			# 반복 이음새: 곡 끝 12초 전으로 건너뛰기
			var v = M._voices[-1]
			v.p.seek(v.p.stream.get_length() - 12.0)
			step = 3; t = 0.0
		3:
			cs.player.hp = cs.player.stats.hp
			if t < 4.5: return false
			var keys := []
			for v in M._voices: keys.append("%s %.1f초" % [v.key, v.p.get_playback_position()])
			_ok(M._voices.size() >= 1 and M._voices[-1].p.get_playback_position() < 3.0, "곡 끝(작아지기 전)에 처음부터 다시 겹쳐 틀기 %s" % [keys])
			var b = _boss(cs, "act")
			b.hp = 0.0
			b.take_hit(99999.0, false, cs.player)
			step = 4; t = 0.0
		4:
			if t < 5.5: return false
			_ok(M.cur == "act1_field", "보스가 쓰러지면 잠시 뒤 필드 곡 (%s)" % M.cur)
			G.act = 4
			G.in_town = true
			change_scene_to_file("res://scenes/world.tscn")
			step = 5; t = 0.0
		5:
			if t < 3.0: return false
			_ok(M.cur == "town", "마을은 마을 곡 (%s)" % M.cur)
			G.in_town = false
			change_scene_to_file("res://scenes/world.tscn")
			step = 6; t = 0.0
		6:
			if cs == null or cs.get("player") == null or cs.in_town: return false   # 5막 맵이 다 만들어질 때까지
			if not has_meta("t6"): set_meta("t6", t)
			if t - float(get_meta("t6")) < 3.0: return false
			_ok(M.cur == "act5_field", "5막은 5막 필드 곡 (%s)" % M.cur)
			var v = M._voices[-1]
			_ok(v.p.get_playback_position() > 1.0, "5막 필드: 처음 무음 1초 건너뜀 (%.1f초부터)" % v.p.get_playback_position())
			print("결과: 실패 %d개" % fails)
			return true
	return false
