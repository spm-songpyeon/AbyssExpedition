extends SceneTree
## 몬스터 배율 시험: 에피소드 5 × 난이도 3 = 15가지에서 실제로 소환한 몬스터·보스의
## 체력·공격력·방어력·이동속도가 data/epd.json 배율대로인지 (방어력 배율은 모두 ×1.0)
## 사진: tools/_shots/mobmul_e1.png (1에피 쉬움), mobmul_e5.png (5에피 어려움)
const HP := [[1.0, 1.1, 1.2], [1.1, 1.2, 1.3], [1.3, 1.35, 1.5], [1.5, 1.6, 1.7], [1.8, 1.9, 2.0]]
const DM := [[1.0, 1.2, 1.4], [1.4, 1.6, 1.75], [1.75, 2.0, 2.3], [2.3, 2.5, 2.7], [2.7, 3.0, 3.5]]
const SP := [[1, 1.04, 1.09], [1.13, 1.17, 1.21], [1.26, 1.3, 1.34], [1.39, 1.43, 1.47], [1.51, 1.56, 1.6]]
var t := 0.0
var step := -1
var fails := 0
var ci := 0
var cs = null

func _ok(c: bool, m: String) -> void:
	if not c: print("  실패 " + m)
	if not c: fails += 1

func _near(a: float, b: float) -> bool:
	return absf(a - b) <= maxf(1.0, absf(b) * 0.001)

func _process(dt: float) -> bool:
	t += dt
	var G = root.get_node("Game")
	var DB = root.get_node("DB")
	cs = current_scene
	match step:
		-1:
			root.get_node("Meta").slot = -1
			G.new_run("glad", 0, 0, "")
			G.act = 4
			G.in_town = false
			change_scene_to_file("res://scenes/world.tscn")
			step = 0
		0:
			if cs == null or cs.get("player") == null or t < 1.5: return false
			if cs.hud.augs_open(): cs.hud.pick_aug(str(cs.hud._aug_cards[0].id))
			if cs.hud.boons_open(): cs.hud.pick_boon(str(G.boon_pool(1)[0].id))
			if paused: return false
			cs.player.stats.hp = 99999.0
			cs.player.hp = 99999.0
			step = 1
		1:
			var ep: int = ci / 3
			var d: int = ci % 3
			G.ep = ep
			G.diff = d
			var n_ok := fails
			for k in ["fwolf", "fgiant", "harald", "elq"]:
				var e = cs.spawn_enemy(k, cs.player.position + Vector2(200, 0))
				var df: Dictionary = DB.enemies[k]
				var bm: float = DB.MOB_X if df.has("boss") else DB.MOB_SPD
				var tag := "E%d %s %s" % [ep + 1, ["쉬움", "보통", "어려움"][d], df.n]
				_ok(_near(e.mhp, round(float(df.hp) * HP[ep][d])), "%s 체력 %s (기대 %s)" % [tag, e.mhp, round(float(df.hp) * HP[ep][d])])
				if e.elite.is_empty():
					_ok(_near(e.dmg, float(df.dmg) * DM[ep][d]), "%s 공격력 %s" % [tag, e.dmg])
					_ok(_near(e.ar, float(df.ar)), "%s 방어력 %s (배율 없음)" % [tag, e.ar])
				_ok(_near(e.spd, float(df.spd) * bm * SP[ep][d]), "%s 이동속도 %s" % [tag, e.spd])
				if ci == 0 or ci == 14:
					print("  %s: 체력 %d · 공격력 %.1f · 방어력 %.0f · 이동속도 %.0f" % [tag, e.mhp, e.dmg, e.ar, e.spd])
				if ci != 14:
					cs._enemy_list.erase(e)
					e.queue_free()
			if fails == n_ok:
				print("  OK  에피소드 %d %s: 몬스터·보스 4종 배율 맞음" % [ep + 1, ["쉬움", "보통", "어려움"][d]])
			ci += 1
			if ci >= 15:
				step = 2
				t = 0.0
		2:
			if t < 0.6: return false
			root.get_viewport().get_texture().get_image().save_png("res://tools/_shots/mobmul_e5.png")
			print("  플레이어 이동속도 %.0f (비교용)" % cs.player.move_spd() if cs.player.has_method("move_spd") else "")
			print("결과: 실패 %d개" % fails)
			quit()
	return false
