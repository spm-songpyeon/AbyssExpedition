extends "res://scripts/title.gd"
## 어비스 원정 준비: 영웅은 고르지 않고 에피소드·난이도만 골라요 (무기는 운명의 제단에서)
## 틀은 title.gd 그대로 쓰고, 첫 단계(영웅 고르기)만 건너뛰어요

const Abyss = preload("res://scripts/abyss_mode.gd")


func _ready() -> void:
	Meta.abyss_on()
	super()


func _remember() -> void:
	super()
	var w := Abyss.weapon(Abyss.main_id())
	_hero = str(w.h)
	_build = str(w.b[0])


func _setup() -> void:
	_s2.fate = true


func _first() -> void:
	_step = 1
	_busy = 0.75
	_s1.visible = false
	_refresh()
	_s2.open(_hero, _build, _ep, _diff)


func _refresh() -> void:
	super()
	_back.text = "‹ 메인 화면"
	_steps.visible = false
	_upg_btn.visible = false   # 휘장 강화는 어비스 원정에 쓰지 않아요 (대장간 강화가 따로 생겨요)
	_team.text = "%s · 어비스 원정" % Meta.team_name()


func go_step(_i: int) -> void:
	pass


func _go_back() -> void:
	if _gone:
		return
	_gone = true
	Meta.menu_to = "main"
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


func _depart() -> void:
	Abyss.start(_ep, _diff)
