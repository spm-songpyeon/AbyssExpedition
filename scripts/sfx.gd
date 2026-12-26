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
const LIMIT := {"hit": 4, "hit_crit": 2, "hit_big": 2, "player_hurt": 1, "gold": 1, "ui_click": 1, "explosion_big": 2, "explosion_small": 2}
const GAP := {"hit": 0.045, "hit_crit": 0.06, "hit_big": 0.08, "player_hurt": 0.25, "gold": 0.4, "ui_click": 0.05, "explosion_big": 0.12, "explosion_small": 0.1}
## 소리별 크기 조절 (dB, 고르게 맞춘 뒤 더하기). 피격음은 자주 나서 조금 작게
const VOL := {"hit": -5.0, "hit_crit": -3.0, "hit_big": -4.0, "player_hurt": -4.0, "gold": -13.0, "ui_click": -9.0, "turret_shot": -6.0, "roll": -4.0}
const MATE := -7.0           # 동료·용병이 내는 소리는 내 것보다 작게

## 스킬 → 소리 이름
const SKILL := {
	"glad_spin": "swing_heavy", "glad_iron": "buff_on", "glad_charge": "dash", "glad_slam": "glad_earth_smash", "dual_thrust": "dash",
	"dual_evade": "roll", "dual_dance": "whirl", "dual_storm": "glad_blade_storm", "trk_rain": "arrow_rain", "trk_pierce": "bow_shot",
	"trk_snare": "snare", "trk_focus": "trk_focus", "trk_roll": "roll", "trk_volley": "trk_focus", "sni_aim": "rifle_shot",
	"sni_cloak": "stealth", "sni_mine": "place", "mag_carpet": "sni_carpet_bomb", "mag_bullet": "rifle_shot", "mag_mine": "place",
	"mag_turret": "place", "sni_bomb": "sni_strategic_bomb", "pri_heal": "holy_heal", "pri_shield": "shield_on", "pri_save": "pri_salvation",
	"pri_pray": "pri_salvation", "jdg_spear": "holy_bolt", "jdg_brand": "holy_burst", "jdg_purge": "holy_burst", "jdg_wrath": "pri_judgement",
	"nec_breath": "dark_spell", "nec_rot": "dark_bolt", "nec_bone": "shield_on", "nec_lances": "nec_bone_barrage", "nec_skel": "summon",
	"nec_rite": "dark_spell", "nec_banshee": "summon", "nec_hell": "nec_hellfire", "barb_cleave": "axe_chop", "barb_thirst": "buff_on",
	"barb_leap": "leap_land", "barb_whirl": "barb_whirlwind", "axe_boom": "throw", "axe_storm": "barb_axe_storm", "gun_spray": "shotgun_spray",
	"gun_burst": "gun_burst", "gun_flash": "explosion_small", "gun_cannon": "gun_cannon", "gun_roll": "roll", "gun_barrage": "gun_barrage",
	"pal_throw": "throw", "pal_taunt_h": "taunt", "pal_bash_h": "dash", "pal_judge_h": "pal_holy_judgement", "pal_flail": "blunt_smash",
	"pal_taunt_g": "taunt", "pal_bash": "dash", "pal_judge_g": "pal_holy_judgement", "bard_vigor": "song_buff", "bard_chord": "shield_on",
	"bard_slow": "song_buff", "bard_choir": "bard_chorus", "dis_tune": "sonic_wave", "dis_chord": "sonic_wave", "bard_sonic": "sonic_wave",
	"dis_finale": "bard_finale", "ele_fire": "fire_ball", "ele_frost": "frost_nova", "ele_chain": "lightning", "ele_meteor": "ele_meteor",
	"arc_missile": "magic_bolt", "arc_shield": "shield_on", "arc_crush": "arcane_slash", "arc_overflow": "ele_overflow"}
## 쓰고 나서 이만큼 뒤에 나는 스킬 (초): 땅을 찍는 순간·터지는 순간에 맞춰요
const SKILL_WAIT := {"glad_slam": 0.45, "gun_flash": 0.2}
## 평타 소리 (영웅/빌드 또는 영웅)
const BASIC := {"glad/great": "swing_heavy", "glad/dual": "swing_light", "trk": "bow_shot", "sni": "rifle_shot", "pri": "holy_bolt",
	"nec": "dark_bolt", "barb": "axe_chop", "gun": "pistol_shot", "pal": "blunt_smash", "bard": "lute_note", "ele": "magic_bolt"}
## 몬스터 무리: mon_<무리>_attack · mon_<무리>_death
const MON := {
	"spider": ["cspider", "spitter", "huntsp", "silksp", "quillsp", "fangsp", "boltsp", "venomsp", "shellsp", "cocoon", "babysp", "leadsp", "bombsp", "gwar", "gsham"],
	"skeleton": ["skel", "skarch", "dknight", "wraithsol", "skelxbow", "bonethr", "rskel", "rskarch", "gravegd"],
	"caster": ["priest", "cultist", "sunpr", "cursr", "funpr", "glarepr", "oasisw", "sstormsh", "coldsh", "aurorah", "raisepr", "painpr", "fshaman", "hailcast", "blizsh", "lavacst", "phoenixd", "flamefan"],
	"ghoul": ["mummy", "ghoul", "icecorp", "rdesert"],
	"fire": ["imp", "flamewr"],
	"beast": ["hound", "fwolf", "dfox", "snowwea", "sparkrat"],
	"insect": ["scarab", "scorp", "sworm"],
	"golem": ["golem", "fgiant", "dunecol", "sgolem", "lavabst", "glacbrk", "icewall"],
	"warrior": ["javel", "bandit", "execu", "flamewar", "embthr", "arson", "raider", "sandarch", "frostwar", "icearch", "shadowas", "magarm", "rsandarch"],
	"ice": ["wraith", "frostwr", "elqc"],
	"object": ["nest", "tomb", "gate", "wormh", "fcrys", "ftower", "iprison", "segg", "dummy"],
	"mimic": ["mimic"]}
## 맞는 소리의 재질: 몬스터 무리 → hit_<재질>. 여기 없거나 파일이 아직 없으면 보통 hit
const HIT := {"skeleton": "bone", "spider": "shell", "insect": "shell", "ghoul": "rot", "fire": "flame", "mimic": "wood",
	"warrior": "armor", "golem": "stone", "object": "stone", "ice": "ice"}
## 무리와 재질이 다른 몬스터
const HIT_ONE := {"dummy": "wood", "nest": "shell", "segg": "shell", "fcrys": "ice", "iprison": "ice", "icewall": "ice", "glacbrk": "ice", "fgiant": "ice",
	"bandit": "", "raider": "", "arson": "", "shadowas": "", "embthr": "", "javel": "", "sandarch": "", "icearch": "", "rsandarch": ""}
## 골렘은 몸이 무엇이냐에 따라 무너지는 소리가 달라요: mon_golem_<불·모래·얼음>_death
const GOLEM := {"golem": "fire", "lavabst": "fire", "dunecol": "sand", "sgolem": "sand", "fgiant": "ice", "glacbrk": "ice", "icewall": "ice"}
## 아직 파일이 없는 소리의 대역: [있는 소리, 높낮이, 크기 dB]. 진짜 파일을 넣으면 저절로 그 파일이 나요
## 발소리: 바닥(막)마다 다른 소리 step_<바닥>_1~5 에, 영웅 묶음이 높낮이·크기·갑옷 소리를 얹어요. 듣고 고른 크기 그대로 틀어요 (파일을 다시 고르게 맞추지 않음)
const STEP_DB := -4.0        # 고른 크기 "보통" (작게 -9 · 크게 0)
const STEP_KIND := {"pal": 0, "glad": 0, "barb": 0, "gun": 1, "sni": 1, "trk": 1, "nec": 2, "pri": 2, "ele": 2, "bard": 2}
const STEP_HOW := [[0.86, 1.5, -20.0], [1.0, 0.0, 0.0], [1.14, -3.0, 0.0]]   # 묵직한 갑옷 · 장화 · 가벼운 옷: [높낮이, 크기 dB, 갑옷 소리 dB (0 = 없음)]

const FALL := {
	"dash": ["swing_light", 0.8, -2.0], "whirl": ["swing_light", 1.1, -1.0], "roll": ["swing_light", 1.25, -7.0], "throw": ["swing_heavy", 1.2, -2.0],
	"leap_land": ["blunt_smash", 0.8, 0.0], "arrow_rain": ["bow_shot", 0.9, -1.0], "snare": ["bow_shot", 1.3, -4.0],
	"shotgun_spray": ["pistol_shot", 0.8, 0.0], "gun_burst": ["pistol_shot", 1.0, -1.0], "turret_shot": ["pistol_shot", 1.35, -8.0],
	"explosion_small": ["hit_big", 0.75, 1.0], "explosion_big": ["hit_big", 0.6, 3.0],
	"fire_ball": ["magic_bolt", 0.75, 0.0], "frost_nova": ["magic_bolt", 1.2, 0.0], "lightning": ["magic_bolt", 1.4, 0.0], "arcane_slash": ["swing_heavy", 1.15, 0.0],
	"holy_heal": ["holy_bolt", 0.85, 0.0], "holy_burst": ["holy_bolt", 0.75, 0.0], "shield_on": ["holy_bolt", 1.2, -3.0],
	"dark_spell": ["dark_bolt", 0.75, 0.0], "summon": ["dark_bolt", 0.65, 0.0], "sonic_wave": ["lute_note", 1.2, 0.0], "song_buff": ["lute_note", 0.8, 0.0],
	"glad_earth_smash": ["blunt_smash", 0.7, 2.0], "glad_blade_storm": ["swing_light", 0.9, 1.0], "trk_focus": ["bow_shot", 0.8, 0.0],
	"sni_carpet_bomb": ["hit_big", 0.6, 3.0], "sni_strategic_bomb": ["hit_big", 0.6, 3.0], "pri_salvation": ["holy_bolt", 0.65, 2.0], "pri_judgement": ["holy_bolt", 0.65, 2.0],
	"nec_bone_barrage": ["dark_bolt", 0.85, 2.0], "nec_hellfire": ["dark_bolt", 0.6, 2.0], "barb_whirlwind": ["swing_heavy", 0.8, 2.0], "barb_axe_storm": ["axe_chop", 0.85, 2.0],
	"gun_cannon": ["rifle_shot", 0.75, 2.0], "gun_barrage": ["pistol_shot", 1.05, 1.0], "pal_holy_judgement": ["blunt_smash", 0.7, 2.0],
	"bard_chorus": ["lute_note", 0.7, 2.0], "bard_finale": ["lute_note", 0.6, 2.0], "ele_meteor": ["hit_big", 0.55, 3.0], "ele_overflow": ["magic_bolt", 0.7, 2.0]}

static var _me: Sfx = null
static var quiet := 0.0      # 전투 장면 미리보기(battle_show.gd)가 도는 동안 자리가 있는 소리를 줄이는 정도 (dB)
var _files := {}             # 이름 → [경로...]
var _info := {}              # 경로 → {s: 스트림, st: 시작, en: 끝, db: 크기}
var _voices: Array = []      # [{p: 플레이어, key, end, base}]
var _last := {}              # 이름 → 마지막으로 튼 시각
var _foot := {}              # 바닥 → 방금 튼 발소리 번호 (같은 소리가 잇달아 안 나게)
var _now := 0.0


## 어디서든 Sfx.play("이름", 월드 위치). pos 를 안 주면 거리와 상관없이 틀어요
static func play(key: String, pos = null, vol_db := 0.0) -> void:
	var me := _inst()
	if me:
		me._play(key, pos, vol_db)


## 발소리 한 걸음. mine = 내 영웅 (동료·용병은 작게, 한꺼번에 둘까지)
static func step(ground: String, hero: String, pos: Vector2, mine: bool) -> void:
	var me := _inst()
	if me:
		me._step(ground, hero, pos, mine)


## 스킬 소리. wait < 0 이면 표(SKILL_WAIT)대로 기다렸다가 나요
static func skill(id: String, pos = null, vol_db := 0.0, wait := -1.0) -> void:
	var key := str(SKILL.get(id, ""))
	if key == "":
		return
	var t: float = wait if wait >= 0.0 else float(SKILL_WAIT.get(id, 0.0))
	var tree := Engine.get_main_loop() as SceneTree
	if t > 0.0 and tree != null:
		tree.create_timer(t, false).timeout.connect(func(): Sfx.play(key, pos, vol_db))
	else:
		play(key, pos, vol_db)


static func basic(hero: String, build: String) -> String:
	return str(BASIC.get("%s/%s" % [hero, build], BASIC.get(hero, "")))


## 몬스터 소리. what: "attack" · "death"
static var _grp := {}   # 몬스터 이름 → 무리
static func mon(key: String, what: String, pos = null) -> void:
	if what == "death" and GOLEM.has(key):
		play("mon_golem_%s_death" % GOLEM[key], pos, -5.0)
	elif _group(key) != "":
		play("mon_%s_%s" % [_grp[key], what], pos, -5.0)


static func _group(key: String) -> String:
	if _grp.is_empty():
		for g in MON:
			for k in MON[g]:
				_grp[k] = g
	return str(_grp.get(key, ""))


## 몬스터가 맞는 소리: 뼈·껍데기·갑옷·바위… 재질마다 달라요.
## 치명타와 큰 몬스터는 원래의 묵직한 소리가 나고, 재질 소리는 그 밑에 살짝 깔려요
static func hit(key: String, crit: bool, big: bool, pos = null) -> void:
	var mat := str(HIT_ONE.get(key, HIT.get(_group(key), "")))
	var s := _inst()
	var k := "hit_" + mat
	if mat == "" or s == null or not s.has(k):
		k = "hit"
	if crit or big:
		play("hit_crit" if crit else "hit_big", pos)
		if k != "hit":
			play(k, pos, -6.0)
	else:
		play(k, pos)


## 재질별 피격음은 모두 합쳐서 "hit" 하나로 세요 (동시 개수·간격·크기)
static func _fam(key: String) -> String:
	return "hit" if key.begins_with("hit_") and key != "hit_crit" and key != "hit_big" else key


static func _limit(key: String) -> int:
	return int(LIMIT.get(key, 1 if key.begins_with("boss_") else 3))


## 같은 소리를 다시 낼 때까지 (초): 보스 예고·신음은 가끔만, 몬스터 무리는 한꺼번에 안 겹치게
static func _gap(key: String) -> float:
	if GAP.has(key):
		return float(GAP[key])
	if key.begins_with("boss_"):
		return 6.0 if key.ends_with("_hurt") else (2.5 if key.ends_with("_warn") else 1.0)
	if key.begins_with("mon_"):
		return 0.25 if key.ends_with("_attack") else 0.08
	return 0.03


## 버튼을 누르면 딸깍: 화면에 생기는 모든 버튼에 저절로 달려요
func _on_node(n: Node) -> void:
	if n is BaseButton and not n.pressed.is_connected(_click):
		n.pressed.connect(_click)


func _click() -> void:
	_play("ui_click", null, 0.0)


func _hook(n: Node) -> void:
	_on_node(n)
	for c in n.get_children():
		_hook(c)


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
	get_tree().node_added.connect(_on_node)
	_hook(get_tree().root)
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
	if s and not "/step_" in path:   # 발소리는 이미 크기를 맞춰 둔 파일이에요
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
				for j in range(i, mini(i + win, buf.size()), 3):   # 3칸마다 하나씩만 봐도 크기는 거의 같아요 (느린 기기 배려)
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
	var src := key
	var tone := 1.0
	if not _files.has(key):   # 아직 없는 소리: 비슷한 소리를 대역으로 (FALL)
		var f: Array = FALL.get(key, [])
		if f.is_empty() or not _files.has(f[0]):
			return
		src = str(f[0])
		tone = float(f[1])
		vol_db += float(f[2])
	var cam_pos = _listener()
	var dist_db := 0.0
	if pos != null and cam_pos != null:
		var d: float = (pos as Vector2).distance_to(cam_pos)
		if d > FAR:
			return
		dist_db = -12.0 * clampf((d - NEAR) / (FAR - NEAR), 0.0, 1.0)
	if pos != null:
		dist_db += quiet
	var fam := _fam(key)
	if _now - float(_last.get(fam, -9.0)) < _gap(fam):
		return
	var busy := 0
	for v in _voices:
		if _fam(v.key) == fam and v.p.playing:
			busy += 1
	if busy >= _limit(fam):
		return
	var arr: Array = _files[src]
	var inf := _measure(arr[randi() % arr.size()])
	if inf.s == null:
		return
	var v := _free_voice()
	var p: AudioStreamPlayer = v.p
	p.stream = inf.s
	p.bus = Music.BUS_MON if key.begins_with("mon_") or key.begins_with("boss_") else Music.BUS_SFX
	p.pitch_scale = tone * randf_range(0.94, 1.06)
	v.base = float(inf.db) + float(VOL.get(fam, 0.0)) + dist_db + vol_db
	p.volume_db = v.base
	p.play(float(inf.st))
	v.key = key
	v.end = _now + (float(inf.en) - float(inf.st)) / p.pitch_scale
	_last[fam] = _now


func _step(ground: String, hero: String, pos: Vector2, mine: bool) -> void:
	var arr: Array = _files.get("step_" + ground, [])
	var key := "step_me" if mine else "step_mate"
	if arr.is_empty() or _now - float(_last.get(key, -9.0)) < (0.12 if mine else 0.07):
		return
	var db := STEP_DB
	if not mine:
		var ear = _listener()
		var d: float = pos.distance_to(ear) if ear != null else 0.0
		if d > FAR or _voices.filter(func(v): return v.key == key and v.p.playing).size() >= 2:
			return
		db += MATE - 12.0 * clampf((d - NEAR) / (FAR - NEAR), 0.0, 1.0)
	var how: Array = STEP_HOW[int(STEP_KIND.get(hero, 1))]
	var i := randi() % arr.size()
	if i == int(_foot.get(ground, -1)):
		i = (i + 1 + randi() % maxi(1, arr.size() - 1)) % arr.size()
	_foot[ground] = i
	_last[key] = _now
	_foot_voice(key, arr[i], float(how[0]) * randf_range(0.96, 1.04), db + float(how[1]) - randf() * 1.5)
	var arm: Array = _files.get("step_armor", [])
	if float(how[2]) != 0.0 and not arm.is_empty():
		_foot_voice(key + "_armor", arm[randi() % arm.size()], randf_range(0.95, 1.05), db + float(how[2]))


func _foot_voice(key: String, path: String, tone: float, db: float) -> void:
	var v := _free_voice()
	if v.p.playing:   # 자리가 다 찼으면 발소리는 양보해요
		return
	var inf := _measure(path)
	if inf.s == null:
		return
	v.p.stream = inf.s
	v.p.bus = Music.BUS_SFX
	v.p.pitch_scale = tone
	v.base = db
	v.p.volume_db = db
	v.p.play()
	v.key = key
	v.end = _now + float(inf.en) / tone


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
