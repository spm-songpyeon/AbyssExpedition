extends SceneTree
## 빌드 화면 사진: (1) 타이틀의 빌드 고르기 + 미리보기 (2) 캐릭터 창 (3) 스킬 창
## godot --path . --script res://tools/shot_builds.gd -- <영웅> <빌드> <미리볼 칸 0~3> <저장 앞이름>
var a: PackedStringArray
var t := 0.0
var step := 0
var tt
var hd: Node


func _initialize() -> void:
	a = OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/title.tscn")


func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [a[3], n])
	print("저장: ", n)


func _process(dt: float) -> bool:
	t += dt
	match step:
		0:
			if current_scene and t > 0.5:
				tt = current_scene
				tt._pick_hero(a[0])   # 영웅 자세히 보기가 열려요
				hd = tt.get_children().filter(func(c): return c.has_method("_pick_build"))[0]
				hd._pick_build(a[1])
				hd._show(int(a[2]))
				step = 1
				t = 0.0
		1:
			if t > 1.05:
				_shot("select")
				hd.on_go.call(a[1])   # 원정 출발
				step = 2
				t = 0.0
		2:
			if t > 2.0 and current_scene and current_scene.get("player"):
				var w = current_scene
				w.player.lv = 7
				w.player.calc()
				w.hud.info.toggle("char")
				step = 3
				t = 0.0
		3:
			if t > 0.5:
				_shot("char")
				current_scene.hud.info.toggle("skill")
				current_scene.hud.info._preview(int(a[2]))
				step = 4
				t = 0.0
		4:
			if t > 1.05:
				_shot("skill")
				return true
	return false
