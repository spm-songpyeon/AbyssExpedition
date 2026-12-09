extends SceneTree
## 마을(미리 만들기 시작) → 막 1 들어가는 시간 재기
func _initialize() -> void:
	await process_frame
	var g = root.get_node("/root/Game")
	g.new_run("glad", 1, 0)
	g.in_town = true
	var w = load("res://scenes/world.tscn").instantiate()
	var t0 := Time.get_ticks_msec()
	root.add_child(w)
	print("[측정] 마을 로딩 %d ms" % (Time.get_ticks_msec() - t0))
	await create_timer(5.0).timeout
	w.queue_free()
	await process_frame
	g.in_town = false
	var w2 = load("res://scenes/world.tscn").instantiate()
	t0 = Time.get_ticks_msec()
	root.add_child(w2)
	print("[측정] 막1 들어가기 %d ms (마을에서 5초 있은 뒤)" % (Time.get_ticks_msec() - t0))
	await create_timer(1.0).timeout
	quit()
