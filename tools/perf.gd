extends SceneTree
## 렉 측정: 1막에 들어가 자동으로 싸우면서 2초마다 한 프레임에 걸리는 시간(ms)을 찍어요.
## godot --path . --resolution 1280x720 --script res://tools/perf.gd -- <영웅> <빌드> <초> [용병 "glad:0,pri:0"]
var t := 0.0
var limit := 30.0
var w
var step := 0
var _acc := 0.0
var _n := 0
var _worst := 0.0
var _last_us := 0
var _mv := 0.0
var _dir := Vector2.RIGHT


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var g = root.get_node("Game")
	g.new_run(a[0] if a.size() > 0 else "nec", 0, 0, a[1] if a.size() > 1 else "")
	if a.size() > 1:
		g.build = a[1]
	if a.size() > 2:
		limit = float(a[2])
	if a.size() > 3:
		for x in a[3].split(",", false):
			var q: PackedStringArray = x.split(":")
			g.mercs.append({"h": q[0], "b": int(q[1]), "hpf": 1.0, "dead": false})
	g.in_town = false
	change_scene_to_file("res://scenes/world.tscn")


func _process(dt: float) -> bool:
	var now := Time.get_ticks_usec()
	var frame_ms := (now - _last_us) / 1000.0 if _last_us > 0 else 0.0
	_last_us = now
	if current_scene == null or current_scene.get("player") == null:
		return false
	w = current_scene
	t += dt
	if t < 1.0:
		return false
	_acc += frame_ms
	_n += 1
	_worst = maxf(_worst, frame_ms)
	var p = w.player
	if OS.get_environment("PERF_MOVE") != "":
		_mv -= dt
		if _mv <= 0:
			_mv = 0.15
			if fmod(t, 3.0) < 0.15:
				_dir = Vector2.from_angle(randf() * TAU)
			w._click(p.position + _dir * 300, false)
	elif p.target == null or not is_instance_valid(p.target):
		var best = null
		for e in w.enemies():
			if best == null or e.position.distance_to(p.position) < best.position.distance_to(p.position):
				best = e
		if best:
			p.order_attack(best)
	if fmod(t, 2.0) < dt:
		var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		print("[%4.1fs] 평균 %.1fms (%.0f fps)  최악 %.1fms  물리 %.1fms  그리기 %.1fms  노드 %d  적 %d  투사체 %d  효과 %d" % [
			t, _acc / maxf(1, _n), 1000.0 / maxf(0.1, _acc / maxf(1, _n)), _worst,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			nodes, w.enemies().size(), w.proj_layer.get_child_count(), w.fx_layer.get_child_count()])
		_acc = 0.0
		_n = 0
		_worst = 0.0
	return t > limit
