extends Node
## 배경음악 — 오토로드 Music
##
## - 막 안: 필드 곡. 근처(화면 안쪽)에서 싸우는 중간보스가 있으면 중간보스 곡, 막보스면 막보스 곡.
## - 마을: 마을 곡 (town.mp3). 메뉴: 조용.
## - 파일: res://audio/bgm/act<막>_field|mid|boss.mp3 — 그 막 곡이 없으면 1막 곡을 써요.
## - 곡이 바뀔 때는 2초 동안 겹쳐서 넘어가요.
## - 반복 이음새: 받은 곡들은 끝이 작아지며 사라져서, 사라지기 전에(TAIL초 남았을 때) 처음부터 다시 틀고 3초 겹쳐요.

const DIR := "res://audio/bgm/"
const VOL := -4.0                 # 전체 크기 (곡들이 한계를 살짝 넘어서 조금 낮춰요)
const FIELD_VOL := -3.0           # 필드는 오래 들으니 조금 더 작게 (보스전에서 커지는 느낌)
const TOWN_VOL := -5.0            # 마을은 오래 머무는 곳이라 더 작게
const SWITCH_T := 2.0             # 곡 바꿀 때 겹치는 시간
const LOOP_T := 3.0               # 반복 이음새에서 겹치는 시간
## 곡 끝에서 작아지기 시작하는 지점 (끝에서 몇 초 전) — 재 본 값. 모르는 곡은 5초
const TAIL := {"act1_field": 9.0, "act1_mid": 5.0, "act1_boss": 8.0, "town": 8.5,
	"act2_field": 6.0, "act2_mid": 5.0, "act2_boss": 5.0, "act3_field": 5.0, "act3_mid": 4.0, "act3_boss": 4.0,
	"act4_field": 5.0, "act4_mid": 3.0, "act4_boss": 6.0, "act5_field": 6.0, "act5_mid": 4.0, "act5_boss": 5.0}
## 곡 처음의 무음 (초) — 건너뛰고 틀어요. 재 본 값
const HEAD := {"act2_field": 1.0, "act2_mid": 3.5, "act2_boss": 3.0, "act3_mid": 2.0, "act3_boss": 1.0, "act4_mid": 2.0,
	"act4_boss": 2.0, "act5_field": 1.0, "act5_boss": 2.0}
const BOSS_R := 900.0             # 이 거리 안에서 싸우는 보스만 보스 곡

## 소리 통로 (오디오 버스): 모두 Master 로 모여요. 소리를 새로 넣을 때 bus 를 이 이름으로 정하면 설정이 먹어요
const BUS_BGM := "BGM"
const BUS_SFX := "SFX"            # 스킬·타격·아이템·UI 효과음
const BUS_MON := "Monster"        # 몬스터 울음·공격·죽는 소리
const SETTINGS := "user://settings.cfg"
const VOL_DEF := {"master": 100, "bgm": 80, "sfx": 100, "mon": 100}
const VOL_BUS := {"master": "Master", "bgm": BUS_BGM, "sfx": BUS_SFX, "mon": BUS_MON}
var vol := VOL_DEF.duplicate()    # 0~100

var cur := ""                     # 지금 곡 열쇠 (act1_field …), 없으면 ""
var _voices: Array = []           # [{p 플레이어, fade 남은 초(+는 커짐 −는 작아짐), dur}]
var _cache := {}
## 아티팩트판: 배경음악은 게임 묶음에 없고 bgm/<곡>.mp3 로 따로 올려요. 필요할 때 받아 와요 (받는 동안은 조용)
var _web := OS.has_feature("artifact")
var _pending := {}                # 받는 중인 곡
var _fail := {}                   # 못 받은 곡 → 다시 시도할 시각
var _bgm_cb = null                # 자바스크립트가 부를 함수 (붙잡아 둬야 해요)
var _pick_t := 0.0
var _hold := 0.0                  # 보스 곡이 너무 자주 바뀌지 않게 잠깐 붙잡기


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # 일시정지 중에도 음악은 계속
	for b in [BUS_BGM, BUS_SFX, BUS_MON]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	var cf := ConfigFile.new()
	if cf.load(SETTINGS) == OK:
		for k in VOL_DEF:
			vol[k] = clampi(int(cf.get_value("sound", k, VOL_DEF[k])), 0, 100)
	for k in vol:
		_apply(k)
	if cf.get_value("display", "screen", "") in SCREENS:
		screen = str(cf.get_value("display", "screen"))
	_apply_screen()


# ------------------------------------------------------------------ 화면 모드 (설정 창)
## window 창모드 · full 전체화면(화면을 독차지) · borderless 전체창모드(테두리 없는 꽉 찬 창, 알트탭이 빨라요)
const SCREENS := ["window", "full", "borderless"]
const WIN_SIZE := Vector2i(1280, 720)
var screen := "window"


func set_screen(m: String) -> void:
	if not m in SCREENS:
		return
	screen = m
	_apply_screen()
	var cf := ConfigFile.new()
	cf.load(SETTINGS)
	cf.set_value("display", "screen", m)
	if not OS.has_environment("AE_TEST"):   # 시험 중엔 저장하지 않아요
		cf.save(SETTINGS)


func _apply_screen() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("mobile"):   # 휴대폰 앱은 늘 꽉 찬 화면
		return
	# 웹판: 게임 화면 칸(canvas)만 전체화면으로 하면 한글 조합칸·채팅 글칸이 밖에 남아 영어만 쳐져요 → 페이지 전체를 전체화면으로
	if OS.has_feature("web"):
		if screen in ["full", "borderless"]:
			JavaScriptBridge.eval("(function(){var d=document.documentElement;if(!document.fullscreenElement&&!document.webkitFullscreenElement){var r=d.requestFullscreen||d.webkitRequestFullscreen;if(r){var p=r.call(d);if(p&&p.catch)p.catch(function(){});}}})()", true)
		else:
			JavaScriptBridge.eval("(function(){if(document.fullscreenElement||document.webkitFullscreenElement){var x=document.exitFullscreen||document.webkitExitFullscreen;if(x){var p=x.call(document);if(p&&p.catch)p.catch(function(){});}}})()", true)
		return
	var w := get_window()
	match screen:
		"full":
			w.borderless = false
			w.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		"borderless":
			w.borderless = false
			w.mode = Window.MODE_FULLSCREEN   # 고도의 '테두리 없는 꽉 찬 창' (독차지하지 않음)
		_:
			var was_win := w.mode == Window.MODE_WINDOWED and not w.borderless
			w.mode = Window.MODE_WINDOWED
			w.borderless = false
			if not was_win:
				var sc := w.current_screen
				var ss := DisplayServer.screen_get_size(sc)
				w.size = Vector2i(mini(WIN_SIZE.x, ss.x), mini(WIN_SIZE.y, ss.y))
				w.position = DisplayServer.screen_get_position(sc) + (ss - w.size) / 2


## Alt+Enter: 창모드 ↔ 전체화면 (전체창모드였으면 창모드로)
func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ENTER and ev.alt_pressed:
		get_viewport().set_input_as_handled()
		set_screen("full" if screen == "window" else "window")


# ------------------------------------------------------------------ 볼륨 (소리 설정 창)
func get_vol(k: String) -> int:
	return int(vol.get(k, 100))


func set_vol(k: String, v: int) -> void:
	vol[k] = clampi(v, 0, 100)
	_apply(k)
	var cf := ConfigFile.new()
	cf.load(SETTINGS)
	cf.set_value("sound", k, vol[k])
	if not OS.has_environment("AE_TEST"):   # 시험 중엔 저장하지 않아요
		cf.save(SETTINGS)


func _apply(k: String) -> void:
	var i := AudioServer.get_bus_index(str(VOL_BUS[k]))
	if i < 0:
		return
	var v: float = vol[k] / 100.0
	AudioServer.set_bus_mute(i, v <= 0.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))


func _stream(key: String) -> AudioStream:
	if _cache.has(key):
		return _cache[key]
	if _web:
		_fetch(key)
		return null
	var path := DIR + key + ".mp3"
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	if s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = false   # 반복은 여기서 직접 (이음새 겹치기)
	_cache[key] = s
	return s


## 아티팩트판: 곡 하나 받기 (끝나면 _on_bgm)
func _fetch(key: String) -> void:
	if not key in TAIL or _pending.has(key) or _cache.has(key):
		return
	if float(_fail.get(key, 0.0)) > Time.get_ticks_msec() / 1000.0:
		return
	var win = JavaScriptBridge.get_interface("window")
	if win == null:
		return
	if _bgm_cb == null:
		_bgm_cb = JavaScriptBridge.create_callback(_on_bgm)
	_pending[key] = true
	win.abyssFetchB64("bgm/%s.mp3" % key, _bgm_cb)


func _on_bgm(args: Array) -> void:
	var key := str(args[0]).get_file().get_basename()
	_pending.erase(key)
	var b64 := str(args[1]) if args.size() > 1 else ""
	if b64 == "":
		_fail[key] = Time.get_ticks_msec() / 1000.0 + 15.0   # 15초 뒤 다시
		return
	var s := AudioStreamMP3.new()
	s.data = Marshalls.base64_to_raw(b64)
	s.loop = false
	_cache[key] = s


## 아티팩트판: 이 막 곡 셋을 미리 받고, 다른 막 곡은 메모리에서 비워요 (틀고 있는 곡은 그대로)
func _web_act(act: int) -> void:
	var keep := ["town", cur]
	for k in ["field", "mid", "boss"]:
		keep.append("act%d_%s" % [act + 1, k])
		_fetch("act%d_%s" % [act + 1, k])
	for k in _cache.keys():
		if not k in keep:
			_cache.erase(k)


## 그 막 곡이 없으면 1막 곡
func _key_for(act: int, kind: String) -> String:
	if _web:   # 받는 중이면 조용히 기다려요 (1막 곡으로 바꿔 틀지 않아요)
		_web_act(act)
		var wk := "act%d_%s" % [act + 1, kind]
		return wk if _cache.get(wk) != null else ""
	var k := "act%d_%s" % [act + 1, kind]
	if _stream(k) != null:
		return k
	k = "act1_" + kind
	return k if _stream(k) != null else ""


func _want() -> String:
	var w := get_tree().current_scene
	if w == null or not w.has_method("net_pstate") or w.player == null:
		return ""
	if w.in_town:
		return "town" if _stream("town") != null else ""
	var kind := "field"
	var pp: Vector2 = w.player.position
	for e in w.enemies():
		if e.dead or e.boss == "" or not e.aggro:
			continue
		if e.position.distance_to(pp) > BOSS_R:
			continue
		if e.boss == "act":
			kind = "boss"
			break
		kind = "mid"
	return _key_for(int(w.act_i), kind)


func _base_db(key: String) -> float:
	if key == "town":
		return VOL + TOWN_VOL
	return VOL + (FIELD_VOL if key.ends_with("_field") else 0.0)


func _start(key: String, fade: float) -> void:
	var s := _stream(key)
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = BUS_BGM
	p.volume_db = -60.0 if fade > 0 else _base_db(key)
	add_child(p)
	p.play(float(HEAD.get(key, 0.0)))
	_voices.append({"p": p, "key": key, "fade": fade, "dur": fade, "looped": false})


func _fade_out_all(t: float) -> void:
	for v in _voices:
		if float(v.fade) >= 0.0:
			v.fade = -t
			v.dur = t
			v["from"] = (v.p as AudioStreamPlayer).volume_db


func play(key: String) -> void:
	if key == cur:
		return
	_fade_out_all(SWITCH_T)
	cur = key
	if key != "":
		_start(key, SWITCH_T)


func _process(dt: float) -> void:
	_pick_t -= dt
	_hold -= dt
	if _pick_t <= 0:
		_pick_t = 0.25
		var k := _want()
		if k != cur:
			# 보스 곡 → 필드로 돌아갈 때만 3초 기다려요 (보스가 잠깐 멀어져도 끊기지 않게)
			var down := k.ends_with("_field")
			if not down or _hold <= 0:
				play(k)
		if k != "" and not k.ends_with("_field"):
			_hold = 3.0
	for v in _voices.duplicate():
		var p: AudioStreamPlayer = v.p
		if not is_instance_valid(p):
			_voices.erase(v)
			continue
		var base := _base_db(str(v.key))
		var f: float = v.fade
		if f > 0:   # 커지는 중
			f = maxf(0.0, f - dt)
			v.fade = f
			p.volume_db = lerpf(-60.0, base, 1.0 - f / maxf(0.01, float(v.dur)) if f > 0 else 1.0)
			if f <= 0:
				p.volume_db = base
		elif f < 0:   # 작아지는 중 → 다 작아지면 치워요
			f = minf(0.0, f + dt)
			v.fade = f if f < 0 else -0.0001
			var k := -f / maxf(0.01, float(v.dur))
			p.volume_db = lerpf(-60.0, float(v.get("from", base)), k)
			if f >= 0:
				_voices.erase(v)
				p.queue_free()
				continue
		# 반복 이음새: 곡 끝이 작아지기 전에 처음부터 다시 틀어 겹쳐요
		if str(v.key) == cur and not v.looped and float(v.fade) >= 0.0:
			var left := p.stream.get_length() - p.get_playback_position()
			if left <= float(TAIL.get(v.key, 5.0)) or not p.playing:
				v.looped = true
				v.fade = -LOOP_T
				v.dur = LOOP_T
				v["from"] = p.volume_db
				_start(cur, LOOP_T)
