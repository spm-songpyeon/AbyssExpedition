extends Node
## 한 번의 원정(런) 상태와 입력 설정.

var hero := "glad"
var diff := 1
var ep := 0
var act := 0
var run_seed := 0

# 다음 막으로 넘어갈 때 이어지는 플레이어 상태
var carry: Dictionary = {}


func _ready() -> void:
	_setup_input()


func new_run(h: String, d: int, e: int) -> void:
	hero = h
	diff = d
	ep = e
	act = 0
	carry = {}
	run_seed = randi()


func _setup_input() -> void:
	var keys := {
		"move_up": [KEY_UP], "move_down": [KEY_DOWN],
		"move_left": [KEY_LEFT], "move_right": [KEY_RIGHT],
		"skill_q": [KEY_Q], "skill_w": [KEY_W], "skill_e": [KEY_E], "skill_r": [KEY_R],
		"spell_d": [KEY_D], "spell_f": [KEY_F],
		"potion_hp": [KEY_1], "potion_mp": [KEY_2],
		"interact": [KEY_G], "pause": [KEY_ESCAPE],
	}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in keys[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)
