extends SceneTree
func _initialize() -> void:
	var DBn = root.get_node("DB")
	var t := Time.get_ticks_msec()
	var f := Field.new()
	f.camp_smithy = false
	f._seed(1234 * 31 + 1)
	f.decor = "cave"
	f.th = Field.FTH.cave
	f._gen_rooms(0, DBn.acts[0], 1, 0)
	print("rooms ", Time.get_ticks_msec() - t); t = Time.get_ticks_msec()
	f._open_shapes(1234)
	print("shapes ", Time.get_ticks_msec() - t); t = Time.get_ticks_msec()
	f._build_mask()
	print("mask ", Time.get_ticks_msec() - t, "  size ", f.cw, "x", f.ch); t = Time.get_ticks_msec()
	var d := Dungeon.new()
	d.make_field(f, 1)
	print("nav ", Time.get_ticks_msec() - t); t = Time.get_ticks_msec()
	quit()
