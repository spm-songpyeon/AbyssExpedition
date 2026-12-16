extends Node
class_name Sfx
## 효과음 재생기 — Sfx.play("hit", 위치)
##
## - 파일 찾기: res://audio 아래(배경음악 bgm 폴더 빼고) 어느 폴더든 파일 이름으로 찾아요.
##   hit.mp3, hit_1.ogg, hit_2.ogg … 처럼 끝에 _번호가 붙으면 같은 소리의 변형으로 묶어서 하나를 골라 틀어요.
## - 처음 불러올 때 파일을 한 번 훑어서 (Sfx._measure)
##   · 앞 무음을 건너뛰고  · 소리가 끝나는 곳에서 부드럽게 끊고  · 크기를 고르게 맞춰요 (가장 큰 곳 → 0.9)
## - 틀 때마다 높낮이를 조금씩 바꾸고(±6%), 멀면 작게, 화면 밖(1100 넘게)이면 안 틀어요.
## - 같은 소리는 동시에 LIMIT 개까지, GAP 초 안에 또 부르면 무시 → 몹 30마리를 한꺼번에 때려도 시끄럽지 않게.
## - 소리 통로: 몬스터 소리(mon_·boss_)는 Monster, 나머지는 SFX (설정 창 볼륨이 그대로 먹어요).

const DIR := "res://audio/"
const VOICES := 24
const FAR := 1100.0          # 이보다 멀면 안 틀어요
const NEAR := 350.0          # 이 안은 원래 크기
const FADE := 0.06           # 끊을 때 줄어드는 시간
const TAIL := 0.08           # 소리 끝 뒤로 조금 더 남기기
## 소리별 동시 개수·간격 (없으면 3개 · 0.03초)
const LIMIT := {"hit": 4, "hit_crit": 2, "hit_big": 2, "player_hurt": 1}
const GAP := {"hit": 0.045, "hit_crit": 0.06, "hit_big": 0.08, "player_hurt": 0.25}
## 소리별 크기 조절 (dB, 고르게 맞춘 뒤 더하기). 피격음은 자주 나서 조금 작게
const VOL := {"hit": -5.0, "hit_crit": -3.0, "hit_big": -4.0, "player_hurt": -4.0}

static var _me: Sfx = null
var _files := {}             # 이름 → [경로...]
var _info := {}              # 경로 → {s: 스트림, st: 시작, en: 끝, db: 크기}
var _voices: Array = []      # [{p: 플레이어, key, end, base}]
var _last := {}              # 이름 → 마지막으로 튼 시각
var _now := 0.0


## 어디서든 Sfx.play("이름", 월드 위치). pos 를 안 주면 거리와 상관없이 틀어요
static func play(key: String, pos = null, vol_db := 0.0) -> void:
	var me := _inst()
	if me:
		me._play(key, pos, vol_db)


static func _inst() -> Sfx:
	if _me != null and is_instance_valid(_me):
		return _me
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	_me = Sfx.new()
	_me.name = "Sfx"
	tree.root.add_child.call_deferred(_me)
	return _me


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_voices.append({"p": p, "key": "", "end": 0.0, "base": 0.0})
	_scan(DIR)
	_warm()


## 미리 훑어 두기 (처음 때릴 때 멈칫하지 않게): 한 프레임에 하나씩
func _warm() -> void:
	for key in _files:
		for path in _files[key]:
			_measure(path)
			await get_tree().process_frame


func _scan(d: String) -> void:
	for sub in DirAccess.get_directories_at(d):
		if sub != "bgm":
			_scan(d + sub + "/")
	for f in DirAccess.get_files_at(d):
		var fn := f.trim_suffix(".import").trim_suffix(".remap")   # 내보낸 게임에는 원본 대신 .import 만 보여요
		var ext := fn.get_extension().to_lower()
		if not ext in ["mp3", "ogg", "wav"]:
			continue
		var base := fn.get_basename()
		var m := RegEx.create_from_string("^(.*)_(\\d+)$").search(base)
		var key := m.get_string(1) if m else base
		var path := d + fn
		var arr: Array = _files.get(key, [])
		if not path in arr:
			arr.append(path)
		_files[key] = arr


func has(key: String) -> bool:
	return _files.has(key)


## 파일 한 번 훑기: 앞 무음·소리 끝·가장 큰 곳
func _measure(path: String) -> Dictionary:
	if _info.has(path):
		return _info[path]
	var s: AudioStream = load(path)
	var inf := {"s": s, "st": 0.0, "en": s.get_length() if s else 0.0, "db": 0.0}
	if s:
		var pb := s.instantiate_playback()
		if pb and pb.has_method("mix_audio"):
			pb.start(0.0)
			var rate := 44100.0
			var buf: PackedVector2Array = pb.mix_audio(1.0, int(minf(s.get_length(), 6.0) * rate))
			var win := int(rate * 0.01)
			var env := PackedFloat32Array()
			var peak := 0.0
			for i in range(0, buf.size(), win):
				var mx := 0.0
				for j in range(i, mini(i + win, buf.size())):
					mx = maxf(mx, maxf(absf(buf[j].x), absf(buf[j].y)))
				env.append(mx)
				peak = maxf(peak, mx)
			if peak > 0.001:
				var st := -1
				var en := 0
				for i in env.size():
					if env[i] > peak * 0.05:
						if st < 0:
							st = i
						en = i
				inf.st = maxf(0.0, st * 0.01 - 0.01)
				inf.en = minf(s.get_length(), en * 0.01 + TAIL)
				inf.db = clampf(linear_to_db(0.9 / peak), -6.0, 9.0)
	_info[path] = inf
	return inf


func _play(key: String, pos, vol_db: float) -> void:
	if not _files.has(key):
		return
	var cam_pos = _listener()
	var dist_db := 0.0
	if pos != null and cam_pos != null:
		var d: float = (pos as Vector2).distance_to(cam_pos)
		if d > FAR:
			return
		dist_db = -12.0 * clampf((d - NEAR) / (FAR - NEAR), 0.0, 1.0)
	if _now - float(_last.get(key, -9.0)) < float(GAP.get(key, 0.03)):
		return
	var busy := 0
	for v in _voices:
		if v.key == key and v.p.playing:
			busy += 1
	if busy >= int(LIMIT.get(key, 3)):
		return
	var arr: Array = _files[key]
	var inf := _measure(arr[randi() % arr.size()])
	if inf.s == null:
		return
	var v := _free_voice()
	var p: AudioStreamPlayer = v.p
	p.stream = inf.s
	p.bus = Music.BUS_MON if key.begins_with("mon_") or key.begins_with("boss_") else Music.BUS_SFX
	p.pitch_scale = randf_range(0.94, 1.06)
	v.base = float(inf.db) + float(VOL.get(key, 0.0)) + dist_db + vol_db
	p.volume_db = v.base
	p.play(float(inf.st))
	v.key = key
	v.end = _now + (float(inf.en) - float(inf.st)) / p.pitch_scale
	_last[key] = _now


func _free_voice() -> Dictionary:
	var best: Dictionary = _voices[0]
	for v in _voices:
		if not v.p.playing:
			return v
		if v.end < best.end:
			best = v
	return best   # 다 차 있으면 곧 끝날 소리를 끊고 써요


## 듣는 자리: 지금 화면의 카메라 가운데
func _listener():
	var vp := get_viewport()
	var cam := vp.get_camera_2d() if vp else null
	return cam.get_screen_center_position() if cam else null


func _process(dt: float) -> void:
	_now += dt
	for v in _voices:
		var p: AudioStreamPlayer = v.p
		if not p.playing:
			continue
		var left: float = v.end - _now
		if left <= 0.0:
			p.stop()
			v.key = ""
		elif left < FADE:
			p.volume_db = v.base + linear_to_db(maxf(0.001, left / FADE))
