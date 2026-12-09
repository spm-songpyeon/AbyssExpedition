extends SceneTree
## 빌드 20개 스킬 시험: 마을에서 짚인형 5개 앞에 서서 Q·W·E·R 를 하나씩 쓰고 3초 동안 준 피해를 재요.
## godot --headless --path . --fixed-fps 60 --script res://tools/skill_test.gd -- [영웅] [레벨]
## 결과는 표로 찍혀요 (오류가 나면 그 줄에 SCRIPT ERROR 가 같이 보여요).

var order: Array = []
var lv := 9
var w
var step := 0
var t := 0.0
var cur := 0
var res: Array = []
var base_dealt := 0.0
var row: Dictionary = {}
var only := ""
var started := false


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	only = a[0] if a.size() > 0 and a[0] != "all" else ""
	if a.size() > 1:
		lv = int(a[1])


func _next() -> void:
	if cur >= order.size():
		_report()
		quit()
		return
	var g = root.get_node("Game")
	g.new_run(order[cur][0], 1, 0, order[cur][1])
	g.in_town = true
	w = null
	step = 0
	t = 0.0
	row = {"h": order[cur][0], "b": order[cur][1], "sk": []}
	change_scene_to_file("res://scenes/world.tscn")


func _process(dt: float) -> bool:
	if not started:
		started = true
		for h in root.get_node("DB").builds:
			if only != "" and h != only:
				continue
			for b in root.get_node("DB").builds[h]:
				order.append([h, b.id])
		_next()
		return false
	t += dt
	if w == null:
		if current_scene == null or current_scene.get("player") == null:
			return false
		w = current_scene
		var p = w.player
		p.lv = lv
		p.calc()
		p.hp = p.stats.hp
		p.mp = p.stats.mp
		for e in w.enemies().duplicate():
			w.enemies().erase(e)   # 원래 짚인형은 치워요
			e.queue_free()
		row["home"] = p.position
		for k in 5:
			var e = w.spawn_enemy("dummy", p.position + Vector2(110 + 30 * (k % 2), -60 + 30 * k))
			e.mhp = 9999
			e.hp = 9999
		t = 0.0
		return false
	var p = w.player
	if step < 4:
		if t > 0.5 and not row.has("_cast%d" % step):
			row["_cast%d" % step] = true
			p.position = row.home
			p.reset_physics_interpolation()
			p.cd[step] = 0
			p.mp = p.stats.mp
			base_dealt = p.dealt
			var aim: Vector2 = p.position + Vector2(125, 0)
			p.cast(step, aim)
			row.sk.append({"n": p.skill_def(step).n, "d": 0.0})
		if t > 4.5:
			row.sk[step].d = p.dealt - base_dealt
			step += 1
			t = 0.0
			for c in w.fx_layer.get_children():
				if c is Zone:
					c.queue_free()
	elif step == 4:
		if t < 0.1:
			base_dealt = p.dealt
			var e = w.enemies().filter(func(x): return x.dummy and x.position.distance_to(p.position) < 400)[0]
			p.order_attack(e)
		if t > 6.0:
			row["basic"] = (p.dealt - base_dealt) / 6.0
			row["ad"] = p.stats.ad
			row["ap"] = p.stats.ap
			res.append(row)
			cur += 1
			_next()
	return false


func _report() -> void:
	print("\n=== 레벨 %d · 짚인형 5개 · 스킬 1번에 준 피해 (3~4초 합) / 평타 초당 피해 ===" % lv)
	for r in res:
		var s := "%-5s %-8s 공%4.1f 주%4.1f | " % [r.h, r.b, r.ad, r.ap]
		for k in r.sk:
			s += "%s %d · " % [k.n, int(k.d)]
		s += "| 평타 %.1f/초" % r.basic
		print(s)
