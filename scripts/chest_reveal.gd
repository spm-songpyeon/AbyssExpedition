extends CanvasLayer
## 보물상자 열기 연출 (뱀파이어 서바이버 류): 어두워짐 → 상자 흔들림 → 빛 기둥(결과 색) → 뚜껑 열림·결과 → 당첨 글자.
## 혼자: 게임이 멈춘 동안 화면 가득, 클릭·G·Space·Enter 로 건너뛰고 한 번 더 누르면 닫혀요. 안 눌러도 결과가 나오고 조금 뒤 저절로 닫혀요.
## 멀티: 게임이 안 멈추니 가운데 작은 창으로만 보여 주고, 입력을 막지 않고 저절로 닫혀요.
## 처음 판은 제미나이가 만들고, 고친 곳: 클릭 건너뛰기(_input), 타원 그리기, 멀티 자동 닫기, 이름(마법의 돌·물약).

const ICON_HPOT := "res://art/icons/util/pot_hp.png"
const ICON_MPOT := "res://art/icons/util/pot_mp.png"
const ICON_STONE := "res://art/icons/util/stone.png"
const ONLINE_CLOSE := 3.8   # 멀티: 결과 글자까지 보고 나서 저절로 닫혀요 (보는 동안 무적)
const SOLO_CLOSE := 2.6     # 혼자: 결과 글자가 나온 뒤 이만큼 지나면 저절로 닫혀요

class _StageCanvas extends Control:
	var owner_layer: CanvasLayer

	func _draw() -> void:
		if owner_layer != null:
			owner_layer._draw_stage(self)

var _kind: String = "gold"
var _pct: int = 0
var _label: String = ""
var _gold_target: int = 0
var _done: Callable = Callable()
var _compact_mode: bool = false   # (예전 멀티용 작은 창 — 이제 멀티도 화면 가득)
var _online: bool = false          # 멀티: 정해진 시간이 지나면 저절로 닫혀요

var _stage: _StageCanvas
var _icon_rect: TextureRect
var _title_label: Label
var _sub_label: Label
var _counter_label: Label
var _hint_label: Label

var _elapsed: float = 0.0
var _phase: int = 0
var _finished: bool = false
var _fin_t: float = 0.0          # 결과가 나온 뒤 지난 시간
var _closing: bool = false

var _box_scale: float = 0.2
var _box_shake_x: float = 0.0
var _box_shake_rot: float = 0.0
var _lid_open_ratio: float = 0.0
var _pillar_height_ratio: float = 0.0
var _icon_pop_ratio: float = 0.0
var _icon_bob: float = 0.0
var _text_pop_ratio: float = 0.0
var _gold_display: float = 0.0
var _cam_shake_offset: Vector2 = Vector2.ZERO
var _mimic_revealed: bool = false
var _mimic_pop_ratio: float = 0.0

var _coins: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()

	_stage = _StageCanvas.new()
	_stage.owner_layer = self
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE   # 입력은 _input 에서 받아요 (멀티는 게임 조작을 막지 않게)
	add_child(_stage)

	_icon_rect = TextureRect.new()
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon_rect.visible = false
	_stage.add_child(_icon_rect)

	_counter_label = Label.new()
	_counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_counter_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_counter_label.visible = false
	_stage.add_child(_counter_label)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.visible = false
	_stage.add_child(_title_label)

	_sub_label = Label.new()
	_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub_label.visible = false
	_stage.add_child(_sub_label)

	_hint_label = Label.new()
	_hint_label.text = "누르면 바로 받아요 (G · 클릭)"
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.visible = false
	_stage.add_child(_hint_label)

	_apply_font_sizes()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)

func play(kind: String, pct: int, label: String, gold: int, done: Callable) -> void:
	_kind = kind
	_pct = pct
	_label = label
	_gold_target = max(gold, 0)
	_done = done
	_online = _is_online_mode()
	_compact_mode = false

	_elapsed = 0.0
	_phase = 0
	_finished = false
	_fin_t = 0.0
	_closing = false
	_box_scale = 0.2
	_box_shake_x = 0.0
	_box_shake_rot = 0.0
	_lid_open_ratio = 0.0
	_pillar_height_ratio = 0.0
	_icon_pop_ratio = 0.0
	_icon_bob = 0.0
	_text_pop_ratio = 0.0
	_gold_display = 0.0
	_cam_shake_offset = Vector2.ZERO
	_mimic_revealed = false
	_mimic_pop_ratio = 0.0
	_coins.clear()
	_sparks.clear()

	_setup_reward_visuals()
	_apply_font_sizes()
	_start_sequence()

func _is_online_mode() -> bool:
	var net_node := get_node_or_null("/root/Net")
	if net_node != null and "online" in net_node:
		return bool(net_node.online)
	return false

func _setup_reward_visuals() -> void:
	_icon_rect.visible = false
	_icon_rect.texture = null
	_counter_label.visible = false
	_title_label.visible = false
	_sub_label.visible = false

	match _kind:
		"hpot":
			_icon_rect.texture = _load_texture_safe(ICON_HPOT)
		"mpot":
			_icon_rect.texture = _load_texture_safe(ICON_MPOT)
		"stone":
			_icon_rect.texture = _load_texture_safe(ICON_STONE)
		"boon":
			_title_label.text = "축복"
		"aug":
			_title_label.text = "스킬 증강"
		"mimic":
			_title_label.text = "므엑~!"
		_:
			_counter_label.text = "0G"

func _load_texture_safe(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			return res
	return null

func _on_viewport_resized() -> void:
	_apply_font_sizes()
	_stage.queue_redraw()

func _apply_font_sizes() -> void:
	var vp_size := get_viewport().get_visible_rect().size
	var scale_f := clampf(minf(vp_size.x / 1280.0, vp_size.y / 720.0), 0.75, 1.65)
	if _compact_mode:
		scale_f *= 0.72

	var title_size := int(round(38.0 * scale_f))
	var sub_size := int(round(22.0 * scale_f))
	var counter_size := int(round(30.0 * scale_f))

	_title_label.add_theme_font_size_override("font_size", title_size)
	_title_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.65, 1.0))
	_title_label.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 1.0))
	_title_label.add_theme_constant_override("outline_size", max(2, int(round(5.0 * scale_f))))

	_sub_label.add_theme_font_size_override("font_size", sub_size)
	_sub_label.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88, 1.0))
	_sub_label.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.03, 1.0))
	_sub_label.add_theme_constant_override("outline_size", max(2, int(round(4.0 * scale_f))))

	_hint_label.add_theme_font_size_override("font_size", int(round(17.0 * scale_f)))
	_hint_label.add_theme_color_override("font_color", Color(0.78, 0.74, 0.68, 0.95))
	_hint_label.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.03, 1.0))
	_hint_label.add_theme_constant_override("outline_size", max(2, int(round(3.0 * scale_f))))

	_counter_label.add_theme_font_size_override("font_size", counter_size)
	_counter_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25, 1.0))
	_counter_label.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.02, 1.0))
	_counter_label.add_theme_constant_override("outline_size", max(2, int(round(4.0 * scale_f))))

func _tw() -> Tween:
	var t := create_tween()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	return t

func _start_sequence() -> void:
	if _kind == "mimic":
		_play_mimic_sequence()
		return

	_phase = 0
	var t_pop := _tw()
	t_pop.tween_property(self, "_box_scale", 1.06, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t_pop.tween_property(self, "_box_scale", 1.0, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	var t_shake := _tw()
	for i in range(6):
		var dir := -1.0 if i % 2 == 0 else 1.0
		var amp := lerpf(11.0, 3.0, float(i) / 5.0)
		t_shake.tween_property(self, "_box_shake_x", dir * amp, 0.045)
		t_shake.parallel().tween_property(self, "_box_shake_rot", dir * 0.065, 0.045)
	t_shake.tween_property(self, "_box_shake_x", 0.0, 0.04)
	t_shake.parallel().tween_property(self, "_box_shake_rot", 0.0, 0.04)

	var t_pillar := _tw()
	t_pillar.tween_interval(0.6)
	t_pillar.tween_callback(func() -> void:
		_phase = 1
		_spawn_sparks(18)
	)
	t_pillar.tween_property(self, "_pillar_height_ratio", 1.0, 0.65).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

	if _kind == "aug":
		var t_cam := _tw()
		t_cam.tween_interval(0.6)
		for j in range(18):
			var mag := lerpf(14.0, 2.0, float(j) / 17.0)
			var rand_vec := Vector2(_rng.randf_range(-mag, mag), _rng.randf_range(-mag, mag))
			t_cam.tween_property(self, "_cam_shake_offset", rand_vec, 0.045)
		t_cam.tween_property(self, "_cam_shake_offset", Vector2.ZERO, 0.06)

	var t_open := _tw()
	t_open.tween_interval(1.4)
	t_open.tween_callback(func() -> void:
		_phase = 2
		_on_chest_opened()
	)
	t_open.tween_property(self, "_lid_open_ratio", 1.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t_open.parallel().tween_property(self, "_icon_pop_ratio", 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var t_text := _tw()
	t_text.tween_interval(2.0)
	t_text.tween_callback(func() -> void:
		_phase = 3
		_finished = true
		_show_result_text()
	)
	t_text.tween_property(self, "_text_pop_ratio", 1.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _play_mimic_sequence() -> void:
	_phase = 0
	var t_pop := _tw()
	t_pop.tween_property(self, "_box_scale", 1.08, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t_pop.tween_property(self, "_box_scale", 1.0, 0.12)

	var t_shake := _tw()
	for i in range(8):
		var dir := -1.0 if i % 2 == 0 else 1.0
		t_shake.tween_property(self, "_box_shake_x", dir * 8.0, 0.05)
		t_shake.parallel().tween_property(self, "_box_shake_rot", dir * 0.05, 0.05)
	t_shake.tween_property(self, "_box_shake_x", 0.0, 0.04)
	t_shake.parallel().tween_property(self, "_box_shake_rot", 0.0, 0.04)

	# 처음엔 금색 빛이 새는 척하다가 1초에 빨강으로
	var t_fake := _tw()
	t_fake.tween_interval(0.5)
	t_fake.tween_property(self, "_pillar_height_ratio", 0.35, 0.4)

	var t_turn := _tw()
	t_turn.tween_interval(1.0)
	t_turn.tween_callback(func() -> void:
		_phase = 4
		_mimic_revealed = true
		_pillar_height_ratio = 0.0
		_title_label.visible = true
		_title_label.add_theme_color_override("font_color", Color(1.0, 0.22, 0.22, 1.0))
		_spawn_sparks(24)
	)
	t_turn.parallel().tween_property(self, "_lid_open_ratio", 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t_turn.parallel().tween_property(self, "_mimic_pop_ratio", 1.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t_turn.parallel().tween_property(self, "_box_scale", 1.16, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	for j in range(10):
		var mag := 12.0 - float(j) * 0.8
		t_turn.tween_property(self, "_cam_shake_offset", Vector2(_rng.randf_range(-mag, mag), _rng.randf_range(-mag, mag)), 0.04)
	t_turn.tween_property(self, "_cam_shake_offset", Vector2.ZERO, 0.04)
	t_turn.tween_interval(0.35)
	t_turn.tween_callback(func() -> void:
		_finish_and_close()
	)

func _on_chest_opened() -> void:
	_spawn_sparks(28)
	if _kind == "gold":
		_counter_label.visible = true
		_spawn_coins(26)
		var t_gold := _tw()
		t_gold.tween_property(self, "_gold_display", float(_gold_target), 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	elif _kind in ["hpot", "mpot", "stone"]:
		if _icon_rect.texture != null:
			_icon_rect.visible = true
	elif _kind in ["boon", "aug"]:
		_title_label.visible = true

func _show_result_text() -> void:
	_sub_label.text = _build_result_sentence()
	_sub_label.visible = true
	_hint_label.visible = not _online

func _build_result_sentence() -> String:
	var item_text := _label if not _label.is_empty() else _default_kind_name()
	if _kind == "gold":
		var amount := _gold_target if _gold_target > 0 else int(round(_gold_display))
		return "축하합니다! %d%% 확률로 골드 %dG에 당첨!" % [_pct, amount]
	return "축하합니다! %d%% 확률로 %s에 당첨!" % [_pct, item_text]

func _default_kind_name() -> String:
	match _kind:
		"gold":
			return "골드"
		"hpot":
			return "체력 물약"
		"mpot":
			return "마나 물약"
		"stone":
			return "마법의 돌"
		"boon":
			return "축복"
		"aug":
			return "스킬 증강"
		"mimic":
			return "미믹"
		_:
			return "보상"

func _spawn_coins(count: int) -> void:
	for i in range(count):
		_coins.append({
			"pos": Vector2.ZERO,
			"vel": Vector2(_rng.randf_range(-260.0, 260.0), _rng.randf_range(-520.0, -240.0)),
			"radius": _rng.randf_range(5.5, 9.5),
			"phase": _rng.randf_range(0.0, TAU),
			"life": 1.4
		})

func _spawn_sparks(count: int) -> void:
	for i in range(count):
		var angle := _rng.randf_range(-PI * 0.92, -PI * 0.08)
		var speed := _rng.randf_range(90.0, 360.0)
		_sparks.append({
			"pos": Vector2(_rng.randf_range(-28.0, 28.0), _rng.randf_range(-16.0, 8.0)),
			"vel": Vector2(cos(angle) * speed, sin(angle) * speed),
			"size": _rng.randf_range(3.0, 6.5),
			"life": _rng.randf_range(0.45, 0.95),
			"max_life": 0.95
		})

## 클릭·G·Space: 처음엔 마지막 장면으로, 한 번 더 누르면 닫혀요. 멀티는 보는 동안 무적이고, 정해진 시간이 지나면 저절로 닫혀요
func _input(event: InputEvent) -> void:
	if _closing:
		return
	var triggered := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		triggered = true
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_G, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			triggered = true
	if not triggered:
		return
	get_viewport().set_input_as_handled()
	if _online:   # 멀티: 모두 함께 멈춰서 보는 중이라 혼자 건너뛸 수 없어요 (정해진 시간에 다 같이 닫혀요)
		return
	skip()

## 건너뛰기 (시험에서도 불러요)
func skip() -> void:
	if _closing:
		return
	if _kind == "mimic" or _finished:
		_finish_and_close()
	else:
		_jump_to_final_state()

func _jump_to_final_state() -> void:
	_finished = true
	_phase = 3
	_box_scale = 1.0
	_box_shake_x = 0.0
	_box_shake_rot = 0.0
	_lid_open_ratio = 1.0
	_pillar_height_ratio = 1.0
	_icon_pop_ratio = 1.0
	_text_pop_ratio = 1.0
	_cam_shake_offset = Vector2.ZERO
	_gold_display = float(_gold_target)
	if not _counter_label.visible and not _icon_rect.visible and not _title_label.visible:
		_on_chest_opened()
	_gold_display = float(_gold_target)
	_show_result_text()
	_stage.queue_redraw()

func _finish_and_close() -> void:
	if _closing:
		return
	_closing = true
	var cb := _done
	_done = Callable()
	if cb.is_valid():
		cb.call()
	queue_free()

func _process(delta: float) -> void:
	if _closing:
		return
	_elapsed += delta
	if _online and _elapsed >= ONLINE_CLOSE:
		_finish_and_close()
		return
	if _finished and not _online:
		_fin_t += delta
		if _fin_t >= SOLO_CLOSE:
			_finish_and_close()
			return
	_icon_bob = sin(_elapsed * 5.0) * 6.0

	if _kind == "gold" and _counter_label.visible:
		_counter_label.text = "%dG" % int(round(_gold_display))

	var i := _coins.size() - 1
	while i >= 0:
		var c: Dictionary = _coins[i]
		c["vel"] = c["vel"] + Vector2(0.0, 980.0) * delta
		c["pos"] = c["pos"] + c["vel"] * delta
		c["phase"] = float(c["phase"]) + delta * 14.0
		c["life"] = float(c["life"]) - delta
		_coins[i] = c
		if float(c["life"]) <= 0.0:
			_coins.remove_at(i)
		i -= 1

	var j := _sparks.size() - 1
	while j >= 0:
		var s: Dictionary = _sparks[j]
		s["pos"] = s["pos"] + s["vel"] * delta
		s["vel"] = s["vel"] * (1.0 - minf(1.0, delta * 2.5))
		s["life"] = float(s["life"]) - delta
		_sparks[j] = s
		if float(s["life"]) <= 0.0:
			_sparks.remove_at(j)
		j -= 1

	_update_ui_positions()
	_stage.queue_redraw()

func _get_area_rect() -> Rect2:
	var vp := get_viewport().get_visible_rect().size
	if not _compact_mode:
		return Rect2(Vector2.ZERO, vp)
	var w := vp.x * (1.0 / 3.0)
	var h := vp.y * (1.0 / 3.0)
	var pos := (vp - Vector2(w, h)) * 0.5
	return Rect2(pos, Vector2(w, h))

func _update_ui_positions() -> void:
	var area := _get_area_rect()
	var center := area.get_center() + _cam_shake_offset
	var base_unit := minf(area.size.x, area.size.y)
	var scale_f := clampf(base_unit / 720.0, 0.35, 1.65)

	var icon_size := 76.0 * scale_f * maxf(_icon_pop_ratio, 0.01)
	_icon_rect.size = Vector2(icon_size, icon_size)
	_icon_rect.position = center + Vector2(-icon_size * 0.5, -135.0 * scale_f * maxf(_icon_pop_ratio, 0.1) + _icon_bob * scale_f - icon_size * 0.5)

	var label_w := maxf(220.0, area.size.x * 0.85)
	_counter_label.size = Vector2(label_w, 44.0 * scale_f)
	_counter_label.position = center + Vector2(-label_w * 0.5, -175.0 * scale_f * maxf(_icon_pop_ratio, 0.2) + _icon_bob * scale_f)

	if _kind == "mimic":
		var m_scale := maxf(_mimic_pop_ratio, 0.1)
		_title_label.size = Vector2(label_w, 56.0 * scale_f)
		_title_label.position = center + Vector2(-label_w * 0.5, -155.0 * scale_f * m_scale)
	else:
		var t_scale := maxf(_text_pop_ratio, 0.1)
		_title_label.size = Vector2(label_w, 52.0 * scale_f)
		_title_label.position = center + Vector2(-label_w * 0.5, -165.0 * scale_f * t_scale)

	var sub_y_offset := 88.0 * scale_f + (1.0 - _text_pop_ratio) * 18.0 * scale_f
	_sub_label.size = Vector2(maxf(240.0, area.size.x * 0.92), 42.0 * scale_f)
	_sub_label.position = center + Vector2(-_sub_label.size.x * 0.5, sub_y_offset)
	_hint_label.size = _sub_label.size
	_hint_label.position = _sub_label.position + Vector2(0.0, 40.0 * scale_f)

func _draw_stage(canvas: Control) -> void:
	var vp := get_viewport().get_visible_rect().size
	var area := _get_area_rect()

	if not _compact_mode:
		canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.0, 0.0, 0.0, 0.70), true)
	else:
		canvas.draw_rect(area, Color(0.04, 0.03, 0.05, 0.86), true)
		canvas.draw_rect(area, Color(0.88, 0.68, 0.24, 0.95), false, 2.5)

	var center := area.get_center() + _cam_shake_offset
	var unit := minf(area.size.x, area.size.y)
	var s := (unit / 720.0) * _box_scale * 2.2
	if _compact_mode:
		s *= 0.75

	if _pillar_height_ratio > 0.01 and not _mimic_revealed:
		_draw_light_pillars(canvas, center, unit, s)

	_draw_sparks(canvas, center, s)
	_draw_chest(canvas, center, s)
	_draw_coins(canvas, center, s)

func _get_theme_color() -> Color:
	if _kind == "mimic":
		return Color(0.95, 0.16, 0.18, 1.0) if _mimic_revealed else Color(1.0, 0.80, 0.22, 1.0)
	match _kind:
		"gold":
			return Color(1.0, 0.82, 0.24, 1.0)
		"hpot":
			return Color(0.96, 0.22, 0.26, 1.0)
		"mpot":
			return Color(0.22, 0.56, 1.0, 1.0)
		"stone":
			return Color(0.56, 0.89, 1.0, 1.0)
		"boon":
			return Color(0.72, 0.34, 1.0, 1.0)
		"aug":
			return Color.from_hsv(fmod(_elapsed * 0.75, 1.0), 0.88, 1.0, 1.0)
		_:
			return Color(1.0, 0.82, 0.24, 1.0)

## 빛 기둥: 아래는 진하고 위로 갈수록 옅어져요
func _pillar(canvas: Control, px: float, py: float, w: float, h: float, col: Color, core: Color) -> void:
	var top := py - h
	var clear := Color(col.r, col.g, col.b, 0.0)
	var cclear := Color(core.r, core.g, core.b, 0.0)
	canvas.draw_polygon(PackedVector2Array([Vector2(px - w * 0.5, top), Vector2(px + w * 0.5, top), Vector2(px + w * 0.5, py), Vector2(px - w * 0.5, py)]), PackedColorArray([clear, clear, col, col]))
	canvas.draw_polygon(PackedVector2Array([Vector2(px - w * 0.22, top), Vector2(px + w * 0.22, top), Vector2(px + w * 0.22, py), Vector2(px - w * 0.22, py)]), PackedColorArray([cclear, cclear, core, core]))

func _draw_light_pillars(canvas: Control, center: Vector2, unit: float, s: float) -> void:
	var max_h := minf(area_top_distance(center), unit * 0.62) * _pillar_height_ratio
	if max_h <= 2.0:
		return
	var py := center.y - 24.0 * s

	if _kind == "aug":
		var offsets: Array[float] = [-34.0 * s, 0.0, 34.0 * s]
		var widths: Array[float] = [20.0 * s, 32.0 * s, 20.0 * s]
		for idx in range(3):
			var hue := fmod(_elapsed * 0.85 + float(idx) * 0.28, 1.0)
			_pillar(canvas, center.x + offsets[idx], py, widths[idx], max_h, Color.from_hsv(hue, 0.9, 1.0, 0.42), Color.from_hsv(hue, 0.4, 1.0, 0.72))
	elif _kind == "boon":
		for off_x: float in [-20.0 * s, 20.0 * s]:
			_pillar(canvas, center.x + off_x, py, 24.0 * s, max_h, Color(0.72, 0.34, 1.0, 0.44), Color(0.90, 0.72, 1.0, 0.75))
	else:
		var base_col := _get_theme_color()
		var core := base_col.lightened(0.45)
		core.a = 0.72
		_pillar(canvas, center.x, py, 30.0 * s, max_h, Color(base_col.r, base_col.g, base_col.b, 0.42), core)

func area_top_distance(center: Vector2) -> float:
	var area := _get_area_rect()
	return maxf(40.0, center.y - area.position.y - 16.0)

## 타원 (Rect2 안에 꽉 차게)
func _ellipse(canvas: Control, r: Rect2, col: Color, filled := true, width := 1.0) -> void:
	var pts := PackedVector2Array()
	var c := r.get_center()
	for k in 24:
		var a := TAU * float(k) / 24.0
		pts.append(c + Vector2(cos(a) * r.size.x * 0.5, sin(a) * r.size.y * 0.5))
	if filled:
		canvas.draw_colored_polygon(pts, col)
	else:
		pts.append(pts[0])
		canvas.draw_polyline(pts, col, width, true)

func _draw_chest(canvas: Control, center: Vector2, s: float) -> void:
	var tr := Transform2D.IDENTITY
	tr = tr.scaled(Vector2(s, s))
	tr = tr.rotated(_box_shake_rot)
	tr = tr.translated(center + Vector2(_box_shake_x * s, 0.0))

	canvas.draw_set_transform_matrix(tr)

	var gold_border := Color(0.92, 0.72, 0.24, 1.0)
	if _mimic_revealed:
		gold_border = Color(0.85, 0.16, 0.20, 1.0)

	var wood_dark := Color(0.24, 0.13, 0.07, 1.0)
	var wood_mid := Color(0.38, 0.21, 0.11, 1.0)
	if _mimic_revealed:
		wood_dark = Color(0.32, 0.08, 0.10, 1.0)
		wood_mid = Color(0.52, 0.12, 0.15, 1.0)

	_ellipse(canvas, Rect2(-56.0, 22.0, 112.0, 26.0), Color(0.0, 0.0, 0.0, 0.55))

	var body_rect := Rect2(-46.0, -10.0, 92.0, 44.0)
	canvas.draw_rect(body_rect, wood_mid, true)
	canvas.draw_rect(Rect2(-46.0, 18.0, 92.0, 16.0), wood_dark, true)
	canvas.draw_rect(body_rect, gold_border, false, 3.0)

	canvas.draw_rect(Rect2(-34.0, -10.0, 9.0, 44.0), gold_border, true)
	canvas.draw_rect(Rect2(25.0, -10.0, 9.0, 44.0), gold_border, true)

	if _mimic_revealed:
		canvas.draw_rect(Rect2(-38.0, -14.0, 76.0, 16.0), Color(0.12, 0.02, 0.03, 1.0), true)
		for tx: float in [-26.0, -10.0, 6.0, 22.0]:
			canvas.draw_colored_polygon(
				PackedVector2Array([Vector2(tx, -12.0), Vector2(tx + 8.0, -12.0), Vector2(tx + 4.0, 2.0)]),
				Color(0.95, 0.92, 0.84, 1.0)
			)
		canvas.draw_circle(Vector2(-16.0, 6.0), 6.5, Color(1.0, 0.90, 0.20, 1.0))
		canvas.draw_circle(Vector2(16.0, 6.0), 6.5, Color(1.0, 0.90, 0.20, 1.0))
		canvas.draw_circle(Vector2(-16.0, 6.0), 2.5, Color(0.85, 0.05, 0.05, 1.0))
		canvas.draw_circle(Vector2(16.0, 6.0), 2.5, Color(0.85, 0.05, 0.05, 1.0))
	else:
		canvas.draw_rect(Rect2(-8.0, -4.0, 16.0, 18.0), gold_border, true)
		canvas.draw_circle(Vector2(0.0, 3.0), 3.0, Color(0.12, 0.08, 0.04, 1.0))

	if _pillar_height_ratio > 0.0 and _lid_open_ratio < 0.85 and not _mimic_revealed:
		var slit_col := _get_theme_color()
		slit_col.a = clampf(_pillar_height_ratio * 1.2, 0.0, 0.95)
		canvas.draw_rect(Rect2(-42.0, -14.0, 84.0, 6.0), slit_col, true)

	# 뚜껑: 왼쪽 경첩을 축으로 열려요
	var lid_rot := -_lid_open_ratio * 1.15
	var lid_tr := Transform2D.IDENTITY
	lid_tr = lid_tr.rotated(lid_rot)
	lid_tr = lid_tr.translated(Vector2(-48.0, -10.0 - _lid_open_ratio * 4.0))
	canvas.draw_set_transform_matrix(tr * lid_tr)

	var lid_rect := Rect2(0.0, -18.0, 96.0, 18.0)
	canvas.draw_rect(lid_rect, wood_mid, true)
	canvas.draw_rect(lid_rect, gold_border, false, 3.0)
	canvas.draw_rect(Rect2(14.0, -18.0, 9.0, 18.0), gold_border, true)
	canvas.draw_rect(Rect2(73.0, -18.0, 9.0, 18.0), gold_border, true)

	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_coins(canvas: Control, center: Vector2, s: float) -> void:
	for c in _coins:
		var pos: Vector2 = center + Vector2(0.0, -18.0 * s) + (c["pos"] as Vector2) * s * 0.45
		var r: float = float(c["radius"]) * s * 0.45
		var w_scale := maxf(0.25, absf(cos(float(c["phase"]))))
		var rr := Rect2(pos.x - r * w_scale, pos.y - r * 0.85, r * 2.0 * w_scale, r * 1.7)
		_ellipse(canvas, rr, Color(1.0, 0.82, 0.18, 1.0))
		_ellipse(canvas, rr, Color(0.95, 0.62, 0.10, 1.0), false, 1.5)

func _draw_sparks(canvas: Control, center: Vector2, s: float) -> void:
	var base_col := _get_theme_color()
	for sp in _sparks:
		var life_ratio := clampf(float(sp["life"]) / maxf(0.01, float(sp["max_life"])), 0.0, 1.0)
		var pos: Vector2 = center + Vector2(0.0, -16.0 * s) + (sp["pos"] as Vector2) * s * 0.45
		var sz: float = float(sp["size"]) * s * 0.45 * (0.5 + 0.5 * life_ratio)
		var col := Color(base_col.r, base_col.g, base_col.b, life_ratio)
		canvas.draw_circle(pos, sz, col)

func _exit_tree() -> void:
	if get_viewport() != null and get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.disconnect(_on_viewport_resized)
