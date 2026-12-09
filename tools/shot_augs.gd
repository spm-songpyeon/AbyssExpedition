extends SceneTree
## 증강 사진: 고르기 창 (새 증강 + 강화 카드) → 스킬 창 (K) 에 붙은 증강
## godot --path . --resolution 1280x720 --script res://tools/shot_augs.gd -- <저장 앞이름> <영웅> <빌드>
var t := 0.0
var step := 0
var w
var pre := "aug"
var hero := "glad"
var build := "great"


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	if a.size() > 1: hero = a[1]
	if a.size() > 2: build = a[2]
	var g = root.get_node("Game")
	g.new_run(hero, 0, 0, build)
	g.build = build   # DB 가 아직 안 읽혀서 직접 넣어요
	change_scene_to_file("res://scenes/world.tscn")


func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, n])
	print("저장: ", n)


func _process(dt: float) -> bool:
	t += dt
	var g = root.get_node("Game")
	match step:
		0:
			if current_scene and current_scene.get("player") and current_scene.hud and t > 1.0:
				w = current_scene
				if w.hud.augs_open():
					_shot("1_start")
					w.hud.pick_aug(str(w.hud._aug_cards[0].id))
				# 원정 중반처럼: Lv 7, 가진 증강 몇 개, 돌 2개
				w.player.lv = 7
				var list: Array = g.aug_list()
				for i in 4:
					g.augs[list[i * 2].id] = 1 + (i % 2)
				w.player.stones = 2
				w.player.calc()
				g.aug_pick = 1
				w.hud.show_augs()
				step = 1
				t = 0.0
		1:
			if t > 0.6:
				_shot("2_pick")
				w.hud.pick_aug(str(w.hud._aug_cards[0].id))
				w.hud.info.toggle("skill")
				step = 2
				t = 0.0
		2:
			if t > 0.8:
				_shot("3_skillwin")
				print("증강: ", g.augs)
				return true
	return false
