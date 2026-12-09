extends SceneTree
## 스크립트 문법 검사: godot --headless --path . --script res://tools/check.gd
func _initialize() -> void:
	for f in ["skills", "zone", "summon", "player", "enemy", "projectile", "fx", "game", "hud", "world", "title", "shop", "info_win", "skill_preview", "skill_text", "net", "ghost", "menu", "merc", "meta", "upg_win", "rune_win", "update_check", "hp_bar"]:
		var s = load("res://scripts/%s.gd" % f)
		print(f, ": ", "ok" if s and s.can_instantiate() else "실패")
	quit()
