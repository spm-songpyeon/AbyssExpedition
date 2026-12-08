extends Node
## 한 번의 원정(런) 상태와 입력 설정.

var hero := "glad"
var diff := 1
var ep := 0
var act := 0             # 다음에 들어갈 막 (막 보스를 잡으면 바로 +1, 웹판 actClear와 같음)
var run_seed := 0
var in_town := true      # 지금 장면이 마을인지 (원정은 마을에서 시작)
var badge := 0.0         # 이번 원정에서 쌓인 휘장 점수 (정산은 나중 단계에서)

# 장면을 옮길 때 이어지는 플레이어 상태
var carry: Dictionary = {}

const DMUL := [1.0, 1.2, 1.45]


func _ready() -> void:
	_setup_input()


func new_run(h: String, d: int, e: int) -> void:
	hero = h
	diff = d
	ep = e
	act = 0
	in_town = true
	badge = 0.0
	carry = {}
	run_seed = randi()


## 아이템 칸 수: 6칸 + 돌파한 막마다 1칸, 최대 10칸 (아이템은 다음 단계에서)
func inv_cap() -> int:
	return mini(10, 6 + act)


## 휘장 배율 = DMUL[난이도] × (1 + 0.2 × 에피소드)
func badge_mul() -> float:
	return DMUL[diff] * (1.0 + 0.2 * ep)


func acts_total() -> int:
	return int(DB.episodes[ep].acts)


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
