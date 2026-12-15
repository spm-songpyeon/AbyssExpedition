extends SceneTree
## 버프 아이콘 시트 만들기: art/ui/buffs.png (32×32 칸, 8칸씩 줄, 순서 = Buffs.ORDER)
## 창 모드로 실행해야 그림이 그려져요: Godot --path . --script res://tools/sprite/buff_icons.gd
var vp: SubViewport
var dr: Node2D
var i := -1
var wait := 0
var sheet: Image
var big: Image
func _initialize() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(128, 128)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	dr = load("res://tools/sprite/buff_draw.gd").new()
	vp.add_child(dr)
	var n: int = Buffs.ORDER.size()
	sheet = Image.create(32 * 8, 32 * ceili(n / 8.0), false, Image.FORMAT_RGBA8)
	big = Image.create(128 * 8, 128 * ceili(n / 8.0), false, Image.FORMAT_RGBA8)
func _process(_dt: float) -> bool:
	if wait > 0:
		wait -= 1
		return false
	if i >= 0:
		var im := vp.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		big.blit_rect(im, Rect2i(0, 0, 128, 128), Vector2i((i % 8) * 128, (i / 8) * 128))
		im.resize(32, 32, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(im, Rect2i(0, 0, 32, 32), Vector2i((i % 8) * 32, (i / 8) * 32))
	i += 1
	if i >= Buffs.ORDER.size():
		sheet.save_png("res://art/ui/buffs.png")
		big.save_png("res://tools/_shots/buffs_big.png")
		print("저장: art/ui/buffs.png (%d개)" % i)
		quit()
		return true
	dr.key = Buffs.ORDER[i]
	dr.queue_redraw()
	wait = 2
	return false
