extends Node
## 영구 진행: 저장 슬롯 3칸, 휘장, 휘장 강화 (웹판 META · upR · runEnd) — docs/town-smith-meta.md
## 슬롯마다 user://slot{N}_meta.json (영구 정보 META) + user://slot{N}_run.json (진행 중 원정, 끝나면 삭제)
## 아이디로 들어와 있으면 user://id_{아이디}_slot{N}_….json — 아이디마다 슬롯 3칸이 따로 있고, acct.gd 가 서버와 맞춰요

const Acct = preload("res://scripts/acct.gd")

const SLOTS := 3
const ABYSS := 9               # 어비스 원정(새 모드) 저장 칸: 서버 저장·슬롯 고르기와 따로예요 (abyss_mode.gd)
const LAST := "user://settings.cfg"

var who := ""                  # 들어와 있는 아이디 ("" = 아이디 없이, 이 기기에만 저장)
var acct = null                # 아이디 · 서버 저장 (acct.gd)
var slot := -1                 # 지금 쓰는 슬롯 (0~2), -1 = 아직 안 고름
var data: Dictionary = {}      # META (웹판 META_DEF) — _blank() 참고
var run = null                 # 진행 중 원정 (없으면 null)
var open_upg := false          # 영웅 고르기 화면에 들어가면 바로 휘장 강화 창 열기
var menu_to := ""              # 메인 화면에 들어가면 바로 열 화면 ("slots")
var settled := false           # 이번 원정 정산을 이미 했는지 (두 번 받지 않게)
var prefix := "user://"       # 시험 도구는 다른 곳으로 바꿔서 진짜 저장을 건드리지 않아요 (AE_TEST 면 user:// 에 아예 안 써요)

# 저장 보호: 저장할 때마다 번호(rev)가 1씩 올라가요. 다른 탭·창이 더 새 번호로 저장해 두었으면 덮어쓰지 않고 합쳐요
var _base: Dictionary = {}     # 마지막으로 읽거나 저장했을 때의 data (그 뒤로 내가 바꾼 것만 알아내려고)
var _run_mine := false         # 그 뒤로 이 탭·창이 원정 저장을 바꿨는지
var _js = null                 # 웹판 window.abyssSave: 탭끼리 바로 보이는 저장 사본 (tools/artifact/abyss_boot.js)
var mir_test = null            # 시험용 사본 (Dictionary)


func _ready() -> void:
	if Practice.on():   # 테스트 서버: 저장하지 않고(슬롯 없음), 에피소드 모두 열기
		slot = -1
		data = _blank()
		for e in 10:
			data.epClr[str(e)] = 3
		return
	acct = Acct.new()
	acct.meta = self
	add_child(acct)
	if OS.has_environment("AE_TEST"):   # 시험: 진짜 저장을 읽지도 쓰지도 않아요
		data = _blank()
		return
	if OS.has_feature("web"):
		var win = JavaScriptBridge.get_interface("window")
		_js = win.abyssSave if win != null else null
	acct.boot()   # 전에 들어와 있던 아이디
	var cf := ConfigFile.new()
	if cf.load(LAST) == OK:
		var s := int(cf.get_value("meta", _last_key(), -1))
		if s >= 0 and s < SLOTS and peek(s) != null:
			use_slot(s)


func _path(i: int) -> String:
	if i == ABYSS:
		return prefix + _who_px() + "abyss_meta.json"
	return prefix + _who_px() + "slot%d_meta.json" % i


func _rpath(i: int) -> String:
	if i == ABYSS:
		return prefix + _who_px() + "abyss_run.json"
	return prefix + _who_px() + "slot%d_run.json" % i


func _who_px() -> String:
	return "id_%s_" % who if who != "" else ""


func _last_key() -> String:
	return "slot_" + who if who != "" else "slot"


func _mkey(i: int) -> String:
	if i == ABYSS:
		return "-%s-abyss" % who
	return "-%s-%d" % [who, i] if who != "" else str(i)


func _read(p: String) -> Variant:
	if not FileAccess.file_exists(p):
		return null
	var v = JSON.parse_string(FileAccess.get_file_as_string(p))
	return _fix(v) if v is Dictionary else null


## 임시 파일에 다 쓴 뒤 이름을 바꿔요 (쓰다가 꺼져도 원래 파일이 남아요).
## keep: 바꾸기 전 것을 .bak(바로 전) · .day(오늘 처음 저장하기 전) 로 남겨요
func _write(p: String, v: Dictionary, keep := false) -> void:
	if OS.has_environment("AE_TEST") and p.begins_with("user://"):
		return
	var s := JSON.stringify(v, "	")
	if keep and _good(_read(p)):
		var old := FileAccess.get_file_as_string(p)
		if old != s:
			var day := p + ".day"
			if not FileAccess.file_exists(day) or _day(FileAccess.get_modified_time(day)) != _day(int(Time.get_unix_time_from_system())):
				_put_text(day, old)
			_put_text(p + ".bak", old)
	if _put_text(p + ".tmp", s) and DirAccess.rename_absolute(ProjectSettings.globalize_path(p + ".tmp"), ProjectSettings.globalize_path(p)) == OK:
		return
	_put_text(p, s)


func _put_text(p: String, s: String) -> bool:
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(s)
	f.close()
	return FileAccess.get_file_as_string(p) == s


func _day(t: int) -> String:
	return Time.get_date_string_from_unix_time(t)


func _good(v: Variant) -> bool:
	return v is Dictionary and v.has("badges")


func _rm(p: String) -> void:
	if OS.has_environment("AE_TEST") and p.begins_with("user://"):
		return
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## 영구 정보 파일 읽기. 깨졌거나 없어졌으면 백업에서 되살려요
func _read_meta(i: int) -> Variant:
	var p := _path(i)
	var v = _read(p)
	if _good(v):
		return v
	for b in [".bak", ".day"]:
		v = _read(p + b)
		if _good(v):
			if FileAccess.file_exists(p):
				_put_text(p + ".broken", FileAccess.get_file_as_string(p))
			push_warning("슬롯 %d 저장이 손상되어 백업(%s)에서 복구했습니다" % [i + 1, b])
			_write(p, v)
			return v
	return null


func _rev(v: Variant) -> int:
	return int(v.get("rev", 0)) if v is Dictionary else 0


## 웹판 저장 사본 {rev, m, r}. 브라우저 탭마다 파일을 따로 들고 있어서(켤 때 한 번만 읽어요), 다른 탭이 저장한 걸 알려면 이게 필요해요
func _mir_get(i: int) -> Variant:
	var s := ""
	if mir_test is Dictionary:
		s = str(mir_test.get(_mkey(i), ""))
	elif _js != null and prefix == "user://":
		s = str(_js.read(_mkey(i)))
	if s == "":
		return null
	var v = JSON.parse_string(s)
	return _fix(v) if v is Dictionary and v.has("rev") else null


func _mir_set(i: int, rev: int, m: Variant, r: Variant) -> void:
	var s := JSON.stringify({"rev": rev, "m": m, "r": r})
	if mir_test is Dictionary:
		mir_test[_mkey(i)] = s
	elif _js != null and prefix == "user://":
		_js.write(_mkey(i), s)


## 이 기기에 저장이 남는지 (비공개 창처럼 막혀 있으면 false)
func keeps() -> bool:
	return not OS.has_feature("web") or OS.is_userfs_persistent() or (_js != null and bool(_js.ok()))


## 슬롯의 가장 새 저장 {m 영구 정보, r 진행 중 원정}. 파일과 사본 중 번호가 높은 쪽을 쓰고, 뒤처진 쪽을 맞춰 놓아요
func _load(i: int) -> Dictionary:
	var f = _read_meta(i)
	var r = _read(_rpath(i))
	var w = _mir_get(i)
	if w == null:
		if f != null:
			_mir_set(i, _rev(f), f, r)
		return {"m": f, "r": r if f != null else null}
	var wm = w.get("m")
	var wr := int(w.rev)
	if f != null:
		var later: bool = wm is Dictionary and int(f.get("ts", 0)) > int(wm.get("ts", 0))
		if _rev(f) > wr or (_rev(f) == wr and later):   # 파일이 더 새것
			_mir_set(i, _rev(f), f, r)
			return {"m": f, "r": r}
		if later:   # 번호를 모르는 옛 빌드 탭이 나중에 저장한 것: 어느 쪽도 버리지 않게 큰 쪽으로 합쳐요
			var m := _merge_max(wm, f)
			m.rev = wr + 1
			_put(i, m, r)
			return {"m": m, "r": r}
		if _rev(f) == wr and wm is Dictionary and int(f.get("ts", 0)) == int(wm.get("ts", 0)):   # 같은 저장
			return {"m": f, "r": r}
	if wm == null:   # 다른 탭에서 지운 슬롯
		for p in [_path(i), _rpath(i)]:
			_rm(p)
		return {"m": null, "r": null}
	_put(i, wm, w.get("r"))
	return {"m": wm, "r": w.get("r")}


## 파일(백업 포함)과 사본에 함께 적어요
func _put(i: int, m: Dictionary, r: Variant) -> void:
	_write(_path(i), m, true)
	if r is Dictionary:
		_write(_rpath(i), r)
	else:
		_rm(_rpath(i))
	_mir_set(i, _rev(m), m, r)
	if acct != null and i != ABYSS:
		acct.touch()


## 그 슬롯에서 지금까지 쓴 가장 높은 번호
func _top(i: int, m: Variant) -> int:
	var w = _mir_get(i)
	return maxi(_rev(m), int(w.rev) if w != null else 0)


const ADD_KEYS := ["badges", "shards", "cshards", "ap", "runs", "wins"]   # 합칠 때 서로의 변화를 더하는 것
## 세 갈래 합치기: cur(다른 탭이 저장한 것)에 내가 base 뒤로 바꾼 것(mine)만 얹어요
func _merge3(base: Dictionary, mine: Dictionary, cur: Dictionary) -> Dictionary:
	var o := cur.duplicate(true)
	for k in mine:
		var a = base.get(k)
		var b = mine[k]
		var c = cur.get(k)
		if k in ADD_KEYS:
			o[k] = maxi(0, int(c if c != null else 0) + int(b) - int(a if a != null else 0))
		elif b is Dictionary and c is Dictionary:
			o[k] = _merge_dict(a if a is Dictionary else {}, b, c)
		elif c == null or b != a:
			o[k] = maxi(int(b), int(c)) if b is int and c is int and c != a else b
	if base.get("runes") is Dictionary and mine.get("runes") is Dictionary and cur.get("runes") is Dictionary:
		_rune_once(base.runes, mine.runes, cur.runes, o)
	return o


## 룬 분해와 합치기: 같은 룬을 두 곳에서 따로 분해했으면 파편은 한 번만 줘요.
## 한쪽에서 분해한 룬이 다른 쪽에서 레벨이 올랐으면 오른 만큼만 남겨요 (갈아 버린 룬이 되살아나지 않게)
func _rune_once(a: Dictionary, b: Dictionary, c: Dictionary, o: Dictionary) -> void:
	for id in a:
		var l := int(a[id])
		var x := int(b.get(id, 0))
		var y := int(c.get(id, 0))
		if l <= 0 or (x > 0 and y > 0):
			continue
		if x <= 0 and y <= 0:
			var k := "cshards" if is_core(id) else "shards"
			o[k] = maxi(0, int(o.get(k, 0)) - grind_val(id, l))
		elif maxi(x, y) > l:
			o.runes[id] = maxi(x, y) - l
		else:
			o.runes.erase(id)


func _merge_dict(base: Dictionary, mine: Dictionary, cur: Dictionary) -> Dictionary:
	var o := cur.duplicate(true)
	for k in base.keys() + mine.keys():
		var a = base.get(k)
		var b = mine.get(k)
		var c = cur.get(k)
		if b == a or b == c:
			continue
		if c != a and b is int and c is int:   # 둘 다 바꿨으면 높은 쪽
			o[k] = maxi(b, c)
		elif b == null:
			o.erase(k)
		else:
			o[k] = b
	return o


func _merge_max(x: Dictionary, y: Dictionary) -> Dictionary:
	var o := y.duplicate(true)
	for k in x:
		var b = y.get(k)
		if b == null:
			o[k] = x[k]
		elif x[k] is Dictionary and b is Dictionary:
			o[k] = _merge_max(x[k], b)
		elif x[k] is int and b is int:
			o[k] = maxi(x[k], b)
	return o


## JSON은 숫자를 모두 소수로 읽어요 → 딱 떨어지는 수는 정수로 되돌려요
func _fix(v: Variant) -> Variant:
	if v is float and v == floorf(v) and absf(v) < 1e15:
		return int(v)
	if v is Array:
		return v.map(_fix)
	if v is Dictionary:
		var o := {}
		for k in v:
			o[k] = _fix(v[k])
		return o
	return v


func _blank() -> Dictionary:
	return {"badges": 0, "shards": 0, "cshards": 0, "up": {}, "titles": {}, "eq": "", "runes": {}, "awl": {}, "awt": {}, "ap": 0, "awv": 1, "req": [], "slots": 0, "core": "", "own": "", "rpg": {}, "rpk": "",
		"spl": ["heal", "flash"], "epClr": {}, "runs": 0, "wins": 0, "best": 0, "ts": 0}


## 슬롯 내용 읽기 (없으면 빈 슬롯 = null). 진행 중 원정은 "run" 에 같이 넣어 돌려줘요.
func peek(i: int) -> Variant:
	var v := _load(i)
	if v.m == null:
		return null
	var d := _blank()
	d.awv = 0   # 옛 저장에는 이 표시가 없어요 → _awk_move 가 한 번 옮겨요
	d.merge(v.m, true)
	for k in ["runes", "awl", "awt", "epClr", "rpg", "up"]:   # 값이 깨져 있어도 게임이 멈추지 않게
		if not (d[k] is Dictionary):
			d[k] = {}
	d["run"] = v.r
	return d


func use_slot(i: int) -> void:
	slot = i
	var d = peek(i)
	if d == null and FileAccess.file_exists(_path(i)):   # 백업도 없이 깨진 파일: 새로 시작하기 전에 따로 남겨 둬요
		_put_text(_path(i) + ".broken", FileAccess.get_file_as_string(_path(i)))
	data = d if d != null else _blank()
	run = data.get("run")
	data.erase("run")
	_base = data.duplicate(true)
	_run_mine = false
	_split_core()
	if _awk_move():
		d = null   # 옮긴 것을 바로 저장
	if str(data.get("name", "")) == "":   # 예전 슬롯: 이 기기의 멀티 이름(없으면 원정대장)을 원정대 이름으로
		data.name = old_name()
		d = null
	if d == null:
		save()
	if i == ABYSS or prefix != "user://" or OS.has_environment("AE_TEST"):   # 시험 도구: 진짜 설정(최근 슬롯)은 건드리지 않아요
		return
	var cf := ConfigFile.new()
	cf.load(LAST)
	cf.set_value("meta", _last_key(), i)
	cf.save(LAST)


var _home := -1   # 어비스 원정에 들어가기 전에 쓰던 슬롯
## 어비스 원정 저장으로 바꿔요. 지금 모드에서 모은 룬과 연 에피소드는 읽기만 해서 가져와요 (휘장 강화는 가져오지 않아요)
func abyss_on() -> void:
	if slot == ABYSS:
		return
	_home = slot
	var st := data.duplicate(true)
	use_slot(ABYSS)
	data.name = str(st.get("name", data.get("name", "")))
	for k in ["runes", "awl", "epClr"]:
		data[k] = _merge_max(st.get(k, {}), data.get(k, {}))
	data.slots = maxi(int(st.get("slots", 0)), int(data.get("slots", 0)))
	data.up = {}   # 휘장 강화는 가방 칸만 가져와요
	if int(st.get("up", {}).get("bag", 0)) > 0:
		data.up = {"bag": int(st.up.bag)}
	for k in ["req", "core", "own"]:
		if str(data.get("rpk", "")) == "" and data.get(k) in [null, "", []]:   # 페이지를 쓴 뒤에는 일부러 뺀 빈 칸이에요
			data[k] = _copy(st.get(k, data.get(k)))
	var pg: Dictionary = _copy(st.get("rpg", {}))   # 룬 페이지: 어비스 원정에서 따로 바꾼 것은 그대로
	pg.merge(data.get("rpg", {}), true)
	data.rpg = pg
	save()


## 원래 쓰던 슬롯으로 돌아가요 (메인 화면에 들어올 때)
func abyss_off() -> void:
	if slot != ABYSS:
		return
	if _home >= 0:
		use_slot(_home)
	else:
		use_who(who)


## 하던 어비스 원정만 들여다봐요 (슬롯을 바꾸지 않아요)
func abyss_peek() -> Variant:
	return _load(ABYSS).r


## 원정대 이름 (원정대장 이름): 슬롯마다 따로. 멀티에서도 이 이름으로 보여요
## 한글은 12자, 영어·숫자는 16자까지 (영어 글자는 폭이 좁아요)
const NAME_MAX := 16
const NAME_KO := 12


## 이름이 너무 길면 true (한글 같은 넓은 글자를 넓이로 쳐서 12자)
static func name_long(n: String) -> bool:
	n = n.strip_edges()
	var w := 0.0
	for i in n.length():
		w += 1.0 if n.unicode_at(i) > 0x2E7F or (n.unicode_at(i) >= 0x1100 and n.unicode_at(i) < 0x1200) else 0.75
	return n.length() > NAME_MAX or w > NAME_KO


func team_name() -> String:
	var n := str(data.get("name", "")).strip_edges()
	return n if n != "" else old_name()


func slot_name(i: int) -> String:
	var v = _load(i).m
	var n := str(v.get("name", "")).strip_edges() if v is Dictionary else ""
	return n if n != "" else old_name()


func set_slot_name(i: int, n: String) -> void:
	n = n.strip_edges().left(NAME_MAX)
	if n == "":
		return
	if i == slot:
		data.name = n
		save()
		return
	_edit(i, func(v): v.name = n)


## 지금 쓰지 않는 슬롯 고치기
func _edit(i: int, fn: Callable) -> void:
	var v := _load(i)
	if v.m == null:
		return
	fn.call(v.m)
	_stamp(v.m)
	v.m.rev = _top(i, v.m) + 1
	_put(i, v.m, v.r)


## 슬롯에 이름이 없을 때: 예전에 멀티에서 쓰던 이름 (없으면 원정대장)
func old_name() -> String:
	var cf := ConfigFile.new()
	cf.load(LAST)
	var n := str(cf.get_value("net", "name", "")).strip_edges()
	return n if n != "" else "원정대장"


## 우편함 보상: 그 슬롯에 휘장·룬 파편·핵심 룬 파편을 더해요 (지금 쓰는 슬롯이면 바로, 아니면 파일에)
func add_reward(i: int, b: int, sh: int, cs := 0) -> void:
	if i == slot:
		data.badges = badges() + b
		data.shards = int(data.get("shards", 0)) + sh
		data.cshards = int(data.get("cshards", 0)) + cs
		save()
		return
	_edit(i, func(v):
		v.badges = int(v.get("badges", 0)) + b
		v.shards = int(v.get("shards", 0)) + sh
		v.cshards = int(v.get("cshards", 0)) + cs)


func save() -> void:
	if slot < 0:
		return
	var n := _load(slot)
	if _rev(n.m) > _rev(data):   # 다른 탭·창이 먼저 저장했어요 → 그 위에 내가 바꾼 것만 얹어요
		if int(data.get("awv", 0)) >= 1:   # 옛 판이 저장한 것이면 각성 룬을 새 규칙으로 바꾼 다음 합쳐요
			awk_fix(n.m)
		data = _merge3(_base, data, n.m)
		if not _run_mine:
			run = n.r
	_stamp(data)
	data.rev = maxi(_top(slot, n.m), _rev(data)) + 1
	data.ts = int(Time.get_unix_time_from_system())
	_put(slot, data, run)
	_base = data.duplicate(true)
	_run_mine = false


## 이 기록의 표식: 같은 칸을 지우고 새로 시작한 것과 섞이지 않게
func _stamp(m: Dictionary) -> void:
	if str(m.get("born", "")) == "":
		m.born = Acct._rnd(6)


func erase_slot(i: int) -> void:
	_erase_files(i)
	if i == slot:
		slot = -1
		data = _blank()
		run = null
	if acct != null:
		acct.touch()


func _erase_files(i: int) -> void:
	var top := _top(i, _read(_path(i)))
	for p in [_path(i), _path(i) + ".bak", _path(i) + ".day", _path(i) + ".tmp", _path(i) + ".broken", _rpath(i)]:
		_rm(p)
	_mir_set(i, top + 1, null, null)   # 지웠다는 표시 (안 남기면 다른 탭의 옛 저장이 되살아나요)


# ------------------------------------------------------------------ 아이디 (acct.gd · id_win.gd 가 써요)
## 다른 아이디의 저장 3칸으로 바꿔요 ("" = 아이디 없이). 슬롯은 다시 골라야 해요
func use_who(id: String) -> void:
	who = id
	slot = -1
	data = _blank()
	run = null
	_base = {}
	_run_mine = false


## 서버에서 온 저장을 이 기기에 적어요. 게임 중이면 다음 save() 때 합쳐져요
func put_server(i: int, m: Variant, r: Variant) -> void:
	if m == null:
		_erase_files(i)
		return
	m.rev = _top(i, _load(i).m) + 1
	_put(i, m, r)


## 파일이 더 새것이면 지금 쓰는 슬롯을 다시 읽어요 (메뉴에서만: 게임 중에는 부르지 않아요)
func refresh() -> void:
	if slot < 0:
		return
	var d = peek(slot)
	if d == null:
		use_who(who)
		return
	data = d
	run = data.get("run")
	data.erase("run")
	_base = data.duplicate(true)
	_run_mine = false
	if _awk_move():   # 서버에서 옛 저장을 받아온 경우
		save()


## 아이디 없이 하던 이 기기의 저장 3칸 (빈 칸은 null)
func guest_saves() -> Array:
	var w := who
	who = ""
	var out := range(SLOTS).map(func(i): return peek(i))
	who = w
	return out


## 이 기기의 저장 from 칸을 지금 아이디의 to 칸으로 복사해요 (원래 것도 그대로 남아요)
func copy_guest(from: int, to: int, mails: Array) -> void:
	var w := who
	who = ""
	var v := _load(from)
	who = w
	if who == "" or v.m == null:
		return
	var m: Dictionary = v.m.duplicate(true)
	var got: Dictionary = m.get("mail", {})
	for id in mails:   # 이 기기에서 이미 받은 우편·쿠폰을 아이디로 또 받지 않게
		got[id] = 1
	m.mail = got
	m.born = Acct._rnd(6)
	m.rev = _top(to, _load(to).m) + 1
	_put(to, m, v.r)


## 아이디로 받은 우편: 어느 칸에서 받았는지 (안 받았으면 -1)
func mail_slot(id: String) -> int:
	for i in SLOTS:
		var d = peek(i)
		if d != null and d.get("mail") is Dictionary and d.mail.has(id):
			return i
	return -1


func mail_mark(i: int, id: String) -> void:
	if i == slot:
		if not (data.get("mail") is Dictionary):
			data.mail = {}
		data.mail[id] = 1
		save()
		return
	_edit(i, func(v):
		if not (v.get("mail") is Dictionary):
			v.mail = {}
		v.mail[id] = 1)


# ------------------------------------------------------------------ 휘장 강화
## 강화 단계 (웹판 upR)
func up_r(id: String) -> int:
	return int(data.get("up", {}).get(id, 0))


func badges() -> int:
	return int(data.get("badges", 0))


## 지금 보여 줄 휘장 강화 (어비스 원정 것은 그 모드에 들어갈 수 있는 사람에게만)
func upgs() -> Array:
	if preload("res://scripts/abyss_mode.gd").can():
		return DB.upg
	return DB.upg.filter(func(u): return not u.get("ab", false))


func upg_def(id: String) -> Dictionary:
	for u in DB.upg:
		if u.id == id:
			return u
	return {}


## 강화를 모두 적용한 상태(upg)에서 이 강화를 한 단계 올릴 수 있는지: "" = 가능, 아니면 이유
func can_up(u: Dictionary, upg: Dictionary, left: int) -> String:
	var lv := int(upg.get(u.id, 0))
	if lv >= u.c.size():
		return "최대 단계"
	if u.has("req"):
		var r := upg_def(str(u.req))
		if int(upg.get(u.req, 0)) < r.c.size():
			return "%s 최대 단계 필요" % r.n
	if left < int(u.c[lv]):
		return "휘장 부족"
	return ""


## 지금까지 쓴 휘장 합
func spent(upg: Dictionary) -> int:
	var t := 0
	for id in upg:
		var u := upg_def(id)
		for k in int(upg[id]):
			t += int(u.c[k])
	return t


# ------------------------------------------------------------------ 룬 (웹판 runeLv · coreV · rslots · offerRunes)
const SLOTC := [40, 90]                       # 일반 룬 칸 추가 비용 (휘장)
const CORECH := [[0.0, 0.0, 0.0], [0.0, 0.0, 0.01], [0.04, 0.05, 0.06], [0.07, 0.09, 0.10], [0.12, 0.13, 0.15]]   # [에피소드][난이도] 핵심 룬 확률 (각성 룬을 보상에서 뺀 뒤: 예전 확률 가운데 공용 핵심 룬 몫 7/17 만큼)
const GLAD_N := [1, 1, 2, 2, 2, 3]                   # 투기장의 함성: 강화 +0~+5 별 Q 추가 횟수
const BARB_CAP := [0.7, 0.74, 0.78, 0.82, 0.86, 0.9]   # 피의 광란: 강화별 체력 상한
const BARB_LOW := [0.5, 0.54, 0.58, 0.62, 0.66, 0.7]   # 피의 광란: 강화별 발동 체력 (이하)
const SHARD_COST := 100                      # 파편으로 미보유 일반 룬 얻기
## 핵심 룬 파편 (에피소드 2부터, 사용자 규칙): [에피소드][난이도] = [확률, 개수]. 쉬움은 확률, 보통·어려움은 확정
## 에피소드 3~5 는 핵심 룬이 확률로 나오는데, 운이 나빠도 조금씩 모이게 파편도 줘요 (2026-12-26 사용자 지시)
const CSHARD := [[[0, 0], [0, 0], [0, 0]], [[0.5, 3], [1.0, 5], [1.0, 8]],
	[[0.5, 3], [1.0, 5], [1.0, 8]], [[0.5, 4], [1.0, 6], [1.0, 9]], [[0.5, 5], [1.0, 7], [1.0, 10]]]
const CSHARD_COST := 130                     # 핵심 룬 파편으로 미보유 핵심 룬 얻기
## 룬 파편 강화 (일반 룬만): Lv 1→2, 2→3 … 9→10. 분해하면 그 레벨까지 드는 파편의 20%를 돌려줘요
const UPCOST := [50, 80, 120, 170, 230, 300, 400, 500, 650]
const GRIND := 0.2
## 각성 룬 (사용자 규칙): 에피소드 3 어려움을 깨면 Lv : 1, 에피소드 5 어려움을 깨면 Lv : 2 (새 효과). 강화 +1~+5 는 어비스 포인트로.
## 저장: runes[id] = 강화 + 1 (1~6) · awl[id] = 2 면 Lv : 2 · awt["영웅/빌드"] = 아직 안 고른 각성 [Lv, …] · ap = 어비스 포인트
const AP := {2: [1, 2, 3], 4: [2, 4, 6]}     # 에피소드 → 난이도별 어비스 포인트
const APCOST := [3, 6, 9, 12, 15]            # 강화 +1 ~ +5
const AWK_CAP := [0, 2, 5]                   # Lv : 1 은 +2 까지, Lv : 2 는 +5 까지
const CONV := 10                             # 핵심 룬 파편 1개 ↔ 룬 파편 10개
var last_awk := {}                           # 방금 보상에서 받은 각성 {ap, got: [{id, lv, up}], pick: Lv} (보상 창 표시용)
var last_cshards := 0                        # 방금 보상에서 받은 핵심 룬 파편 (보상 창 표시용)


func is_core(id: String) -> bool:
	return id.begins_with("c_")


func rune_lv(id: String) -> int:
	return int(data.get("runes", {}).get(id, 0))


func r_max(id: String) -> int:
	return (6 if is_awk(id) else 5) if is_core(id) else 10


## 일반 룬 장착 칸 수
func rslots() -> int:
	return 2 + int(data.get("slots", 0))


func rune_def(id: String) -> Dictionary:
	for r in (DB.cores if is_core(id) else DB.runes):
		if r.id == id:
			return r
	return {}


## 장착한 일반 룬 id 목록 (보유한 것만)
func equipped() -> Array:
	return data.get("req", []).filter(func(x): return rune_lv(str(x)) > 0).slice(0, rslots())


# ---- 룬 페이지: 영웅·빌드마다 따로 저장해요. rpg = {"glad/great": {"c": 핵심, "o": 각성, "r": [일반 칸 그대로]}}, rpk = 지금 쓰는 페이지
# 게임은 data.core(핵심 룬) · data.own(각성 룬 = 영웅 전용) · data.req(일반 룬)만 봐요. 페이지를 바꾸면 셋을 갈아 끼우고, 끼우거나 빼면 페이지에도 바로 적어요
func page_key(h: String, b := "") -> String:
	var bl: Array = DB.builds.get(h, [])
	if not bl.any(func(x): return str(x.id) == b):
		b = str(bl[0].id) if not bl.is_empty() else ""
	return "%s/%s" % [h, b]


## 각성 룬인지 (한 영웅 또는 그 영웅의 한 빌드만 쓰는 룬)
func is_awk(id: String) -> bool:
	return is_core(id) and rune_def(id).has("hero")


## 각성 룬의 레벨: 0 = 없음, 1 = Lv : 1, 2 = Lv : 2
func awk_lv(id: String) -> int:
	return 0 if rune_lv(id) <= 0 else clampi(int(data.get("awl", {}).get(id, 1)), 1, 2)


## 끼운 각성 룬이 Lv : 2 라서 새 효과가 나오는지
func awk2(id: String) -> bool:
	return str(data.get("own", "")) == id and awk_lv(id) >= 2


## 룬 레벨 글: 일반·핵심 "Lv 3" · 각성 "Lv : 2  +3"
func lv_txt(id: String, gap := "  ") -> String:
	if not is_awk(id):
		return "Lv %d" % rune_lv(id)
	return "Lv : %d%s" % [awk_lv(id), "%s+%d" % [gap, rune_lv(id) - 1] if rune_lv(id) > 1 else ""]


## 이 영웅·빌드가 쓸 수 있는 각성 룬 두 개 [빌드 전용, 영웅 공용]
func awk_list(h: String, b: String) -> Array:
	var o: Array = DB.cores.filter(func(r): return r.has("hero") and _fits(r, h, b))
	o.sort_custom(func(x, y): return x.has("build") and not y.has("build"))
	return o.map(func(r): return str(r.id))


## 아직 고르지 않은 각성 [Lv, …]
func awk_wait(h: String, b: String) -> Array:
	var v = data.get("awt", {}).get(page_key(h, b), [])
	return v if v is Array else []


func _awk_give(id: String, lv: int) -> void:
	data.runes[id] = maxi(1, rune_lv(id))
	if lv >= 2:
		data.awl[id] = 2
	_rune_auto(id)


## 룬 창·보상 창에서 고르기
func awk_pick(id: String, h: String, b: String) -> bool:
	save()
	var q := awk_wait(h, b).duplicate()
	if q.is_empty() or rune_lv(id) > 0 or not awk_list(h, b).has(id):
		return false
	q.sort()
	var lv := int(q.pop_back())
	data.awt[page_key(h, b)] = q
	_awk_give(id, lv)
	save()
	return true


## 원정 완수 → 어비스 포인트와 각성 (에피소드 3·5 만). 각성은 어려움에서, 방금 쓴 영웅·빌드의 룬으로
func _awk_reward(e: int, d: int) -> void:
	last_awk = {}
	if slot < 0 or slot == ABYSS or not AP.has(e):
		return
	data.ap = int(data.get("ap", 0)) + int(AP[e][d])
	last_awk = {"ap": int(AP[e][d]), "got": [], "pick": 0}
	if d < 2:
		return
	var k := page_key(Game.hero, Game.build)
	var h := k.get_slice("/", 0)
	var b := k.get_slice("/", 1)
	var l := awk_list(h, b)
	var free: Array = l.filter(func(x): return rune_lv(x) <= 0)
	var q := awk_wait(h, b).duplicate()
	var lv := 1
	if e == 4:   # 에피소드 5: 낀 각성 룬 → 다른 각성 룬 → 아직 안 고른 각성 순서로 Lv : 2
		lv = 2
		var one: Array = l.filter(func(x): return awk_lv(x) == 1)
		if not one.is_empty():
			var id := str(data.get("own", ""))
			id = id if id in one else str(one[0])
			data.awl[id] = 2
			last_awk.got.append({"id": id, "lv": 2, "up": true})
			return
		if q.has(1):
			q[q.find(1)] = 2
			data.awt[k] = q
			last_awk.pick = 2
			return
	if free.size() <= q.size():   # 둘 다 가졌거나 고르기만 남았어요
		last_awk.pick = 0 if q.is_empty() else int(q.max())
		return
	q.append(lv)
	q.sort()
	if q.size() < free.size():
		data.awt[k] = q
		last_awk.pick = int(q.max())
		return
	for id in free:   # 고를 것이 없으면 바로
		var n := int(q.pop_back())
		_awk_give(id, n)
		last_awk.got.append({"id": id, "lv": n, "up": false})
	data.awt.erase(k)


## 옛 저장(각성 룬 Lv 1~5)을 새 강화(+0~+5)로 한 번 옮겨요. 예전 숫자보다 내려가지 않게 Lv 2부터 한 칸씩 올려요
## 각성 규칙이 생기기 전에 에피소드 3 어려움을 이미 완수한 사람은 없는 각성 룬을 모두 Lv : 1 로 열어 줘요 (2026-12-30 사용자 지시)
func _awk_move() -> bool:
	if int(data.get("awv", 0)) >= 1:
		return false
	if slot >= 0 and not FileAccess.file_exists(_path(slot) + ".awk0"):   # 바꾸기 전 저장을 한 벌 남겨 둬요
		_write(_path(slot) + ".awk0", data)
	awk_fix(data)
	if slot == ABYSS:
		data.awn = 0
	return true


## 옛 저장 하나를 새 규칙으로 (이미 옮긴 것은 그대로). 이번에 열어 준 룬 수를 돌려줘요. 아이디 저장을 합치기 전(acct.gd)에도 불러서 옛것과 새것이 섞이지 않게 해요
func awk_fix(d: Dictionary) -> int:
	if int(d.get("awv", 0)) >= 1:
		return 0
	for k in ["runes", "awl", "awt", "epClr"]:
		if not (d.get(k) is Dictionary):
			d[k] = {}
	for id in d.runes:
		if is_awk(str(id)) and int(d.runes[id]) >= 2:
			d.runes[id] = mini(6, int(d.runes[id]) + 1)
	var n := 0
	if int(d.epClr.get("2", 0)) >= 3:
		for q in DB.cores:
			if q.has("hero") and int(d.runes.get(str(q.id), 0)) <= 0:
				d.runes[str(q.id)] = 1
				n += 1
	d.awv = 1
	d.awn = n   # 이번에 열어 준 룬 수: 마을에서 한 번 알리고 0으로 (world.gd)
	return n


## 이 영웅·빌드가 쓸 수 있는 핵심·각성 룬인지
func core_ok(id: String, h: String, b: String) -> bool:
	return id != "" and rune_lv(id) > 0 and _fits(rune_def(id), h, b)


func _fits(r: Dictionary, h: String, b: String) -> bool:
	return str(r.get("hero", h)) == h and str(r.get("build", b)) == b


## 누구 룬인지: "검투사 전용" · "검투사 대검 전용" (공용이면 "")
func rune_who(r: Dictionary) -> String:
	if not r.has("hero"):
		return ""
	var h := str(r.hero)
	for b in DB.builds.get(h, []):
		if str(b.id) == str(r.get("build", "")):
			return "%s %s 전용" % [DB.heroes[h].name, b.n]
	return "%s 전용" % DB.heroes[h].name


## 가진 것 가운데 레벨이 가장 높은 핵심 룬(h = "") 또는 그 영웅·빌드의 각성 룬. 없으면 ""
func _best(h := "", b := "") -> String:
	var o := ""
	for r in DB.cores:
		if r.has("hero") == (h != "") and _fits(r, h, b) and rune_lv(str(r.id)) > (rune_lv(o) if o != "" else 0):
			o = str(r.id)
	return o


## 예전에는 핵심 칸 하나를 같이 썼어요 → 거기 낀 영웅 전용 룬을 각성 칸으로 옮겨요
func _split_core() -> void:
	var c := str(data.get("core", ""))
	if c != "" and is_awk(c):
		if str(data.get("own", "")) == "":
			data["own"] = c
		data.core = _best()


## 그 페이지에 든 것 {"c", "o", "r"} (바꾸지 않고 보기만). 처음 여는 페이지는 지금 낀 룬을 그대로 가져오고, 각성 칸에는 그 영웅의 각성 룬을 넣어요
func rune_page(h: String, b := "") -> Dictionary:
	var k := page_key(h, b)
	if k == str(data.get("rpk", "")):
		return {"c": str(data.get("core", "")), "o": str(data.get("own", "")), "r": data.get("req", [])}
	var v = data.get("rpg", {}).get(k)
	if v is Dictionary and v.has("o"):
		return v
	var c := str(data.get("core", ""))
	return {"c": c if c != "" and rune_lv(c) > 0 and not is_awk(c) else _best(), "o": _best(h, k.get_slice("/", 1)), "r": data.get("req", [])}


## 이 영웅·빌드의 페이지로 바꿔 끼워요 (원정을 시작하거나 이어할 때, 룬 창에서 페이지를 넘길 때)
func use_page(h: String, b := "") -> void:
	if slot < 0 or not DB.builds.has(h):
		return
	_split_core()
	var v := rune_page(h, b)
	data.core = str(v.get("c", ""))
	data["own"] = str(v.get("o", ""))
	data.req = _copy(v.get("r", []))
	data["rpk"] = page_key(h, b)
	_page_keep()


func _page_keep() -> void:
	var k := str(data.get("rpk", ""))
	if k == "":
		return
	if not (data.get("rpg") is Dictionary):
		data["rpg"] = {}
	data.rpg[k] = {"c": str(data.get("core", "")), "o": str(data.get("own", "")), "r": _copy(data.get("req", []))}


# ---- 룬 파편: 강화 · 분해 · 변환. 먼저 저장을 한 번 맞춰서(save), 다른 창에서 이미 쓴 룬과 파편을 또 쓰지 않게 해요
## 한 단계 올리는 데 드는 것: 일반 룬 → 룬 파편, 각성 룬 → 어비스 포인트 (못 올리면 0)
func up_cost(id: String) -> int:
	var lv := rune_lv(id)
	if is_awk(id):   # 각성 룬은 어비스 포인트로 (어비스 원정에서는 못 해요: 들어갈 때마다 지금 모드의 룬을 가져와서)
		return 0 if lv <= 0 or slot == ABYSS or lv - 1 >= int(AWK_CAP[awk_lv(id)]) else int(APCOST[lv - 1])
	return 0 if is_core(id) or lv <= 0 or lv >= r_max(id) else int(UPCOST[lv - 1])


func rune_up(id: String) -> bool:
	save()
	var c := up_cost(id)
	var k := "ap" if is_awk(id) else "shards"
	if c <= 0 or int(data.get(k, 0)) < c:
		return false
	data[k] = int(data[k]) - c
	data.runes[id] = rune_lv(id) + 1
	save()
	return true


## 분해하면 나오는 파편: 일반 룬 → 룬 파편, 핵심 룬 → 핵심 룬 파편. 얻고 키우는 데 드는 값의 20%. 각성 룬은 분해할 수 없어요
func grind_val(id: String, lv := -1) -> int:
	if lv < 0:
		lv = rune_lv(id)
	if lv <= 0 or is_awk(id):
		return 0
	if is_core(id):
		return roundi(CSHARD_COST * GRIND) * lv
	var c := SHARD_COST
	for i in mini(lv, r_max(id)) - 1:
		c += int(UPCOST[i])
	return roundi(c * GRIND)


## 어비스 원정에서는 못 갈아요: 들어갈 때마다 지금 모드의 룬을 가져와서, 갈아도 룬이 다시 생겨요
func can_grind() -> bool:
	return slot >= 0 and slot != ABYSS


## 룬 분해. 나온 파편 개수를 돌려줘요 (못 갈면 0). 모든 페이지에서 빠져요
func rune_grind(id: String) -> int:
	save()
	var n := grind_val(id)
	if n <= 0 or not can_grind():
		return 0
	var k := "cshards" if is_core(id) else "shards"
	data[k] = int(data.get(k, 0)) + n
	data.runes.erase(id)
	rune_out(id)
	for p in data.get("rpg", {}).values():
		if str(p.get("c", "")) == id:
			p["c"] = ""
		if str(p.get("o", "")) == id:
			p["o"] = ""
		p["r"] = (p.get("r", []) as Array).map(func(x): return "" if str(x) == id else x)
	save()
	return n


## 파편 변환: to_core 면 룬 파편 10n → 핵심 룬 파편 n, 아니면 거꾸로
func shard_conv(n: int, to_core: bool) -> bool:
	save()
	var s := int(data.get("shards", 0))
	var c := int(data.get("cshards", 0))
	if n <= 0 or (s < n * CONV if to_core else c < n):
		return false
	data.shards = s + (-n if to_core else n) * CONV
	data.cshards = c + (n if to_core else -n)
	save()
	return true


## 일반 룬 칸 그대로 (빈 칸은 ""). 석판에서 하나를 빼도 다른 룬이 자리를 옮기지 않게
func sockets() -> Array:
	var n := rslots()
	var o: Array = data.get("req", []).map(func(x): return str(x) if rune_lv(str(x)) > 0 else "")
	while o.size() > n and o.has(""):
		o.erase("")
	o.resize(mini(o.size(), n))
	while o.size() < n:
		o.append("")
	return o


## 룬 끼우기. at = 일반 룬 칸 번호 (-1 = 첫 빈 칸, 이미 다른 룬이 있으면 바꿔 끼워요). 못 끼우면 false
func rune_in(id: String, at := -1) -> bool:
	if rune_lv(id) <= 0:
		return false
	if is_core(id):
		data["own" if is_awk(id) else "core"] = id
	else:
		var s := sockets()
		var was := s.find(id)
		if at < 0:
			at = was if was >= 0 else s.find("")
		if at < 0 or at >= s.size():
			return false
		if was >= 0:   # 이미 낀 룬을 옮기면 두 칸을 맞바꿔요
			s[was] = s[at]
		s[at] = id
		data.req = s
	_page_keep()
	return true


func rune_out(id: String) -> void:
	if is_core(id):
		for k in ["core", "own"]:
			if str(data.get(k, "")) == id:
				data[k] = ""
	else:
		data.req = sockets().map(func(x): return "" if x == id else x)
	_page_keep()


## 새로 얻은 룬: 빈 칸이 있으면 바로 끼워요. 각성 룬은 그 영웅(빌드 전용이면 그 빌드)의 페이지에 있는 빈 각성 칸에 넣어요
func _rune_auto(id: String) -> void:
	if not is_core(id):
		if not sockets().has(id):
			rune_in(id)
		return
	var r := rune_def(id)
	var own := r.has("hero")
	for k in data.get("rpg", {}):
		if own and _fits(r, str(k).get_slice("/", 0), str(k).get_slice("/", 1)) and str(data.rpg[k].get("o", "")) == "":
			data.rpg[k]["o"] = id
	var me := str(data.get("rpk", ""))
	if str(data.get("own" if own else "core", "")) == "" and (not own or me == "" or _fits(r, me.get_slice("/", 0), me.get_slice("/", 1))):
		rune_in(id)


## 장착한 일반 룬의 값 (안 꼈으면 0)
func rune_v(id: String) -> float:
	var lv := rune_lv(id)
	if lv <= 0 or not equipped().has(id):
		return 0.0
	var v: Array = rune_def(id).v
	return float(v[mini(lv, v.size()) - 1])


## 장착한 핵심 룬 · 각성 룬의 값 (안 꼈으면 0)
func core_v(id: String) -> float:
	if str(data.get("core", "")) != id and str(data.get("own", "")) != id:
		return 0.0
	var lv := rune_lv(id)
	var v: Array = rune_def(id).v
	return float(v[mini(lv, v.size()) - 1]) if lv > 0 else 0.0


func _num(r: Dictionary, lv: int) -> String:
	var v: float = float(r.v[clampi(lv, 1, r.v.size()) - 1])
	if r.get("p", 0):
		var s := "%.1f" % (v * 100.0)
		return (s.trim_suffix(".0")) + "%"
	return (str(int(v)) if v == floorf(v) else str(v)) + str(r.get("unit", ""))


## 각성 룬 설명: 위에 "검투사 전용"을 따로 적는 곳에서는 글 끝의 (검투사 전용)을 빼요
func awk_txt(id: String, lv: int) -> String:
	var who: String = DB.heroes[str(rune_def(id).hero)].name
	return rune_txt(id, lv).replace(" (%s 전용)" % who, "").replace(", %s 전용)" % who, ")")


## 룬 설명 한 줄 (웹판 runeTxt / coreTxt)
func rune_txt(id: String, lv: int) -> String:
	var r := rune_def(id)
	if is_core(id):
		var q := clampi(lv, 1, 6) - 1
		var u := str(r.u).replace("{cap}", "%d%%" % roundi(BARB_CAP[q] * 100)).replace("{low}", "%d%%" % roundi(BARB_LOW[q] * 100)).replace("{n}", "%d번" % GLAD_N[q])
		return "%s %s%s%s" % [u, r.get("pre", ""), _num(r, lv), r.get("tail", "")]
	return "%s %s%s" % [r.u, "" if r.get("act", 0) else "+", _num(r, lv)]


## 에피소드 개방: 에피소드 1은 처음부터, 다음 에피소드는 앞 에피소드를 어려움으로 깨야 열려요 (epClr 3 = 어려움 완수)
func ep_open(e: int) -> bool:
	return e <= 0 or int(data.get("epClr", {}).get(str(e - 1), 0)) >= 3


## 에피소드를 깬 기록. 마지막 보스를 잡은 순간 바로 저장해요: 정산 창을 누르기 전에 나가거나 끊겨도 남아요.
## 혼자 하든 멀티로 하든 같은 기록이라, 멀티에서 어려움을 깨면 혼자 할 때도 다음 에피소드가 열려요.
## 돌려주는 값: 이번에 새로 열린 에피소드 번호 (없으면 -1)
func mark_clear() -> int:
	if slot < 0 or Game.tut:
		return -1
	var e: int = clampi(Game.ep, 0, DB.episodes.size() - 1)
	var d: int = clampi(Game.diff, 0, 2)
	var clr: Dictionary = data.get("epClr", {})
	if not ep_open(e) or int(clr.get(str(e), 0)) >= d + 1:   # 내가 아직 안 연 에피소드는 기록하지 않아요 (건너뛰기 막기)
		return -1
	var had := ep_open(e + 1)
	clr[str(e)] = d + 1
	data.epClr = clr
	var got := e + 1 if e + 1 < DB.episodes.size() and not had and ep_open(e + 1) else -1
	if got > 0:
		data["epNew"] = got   # 다음에 에피소드 고르기에 들어가면 봉인이 깨지는 장면을 보여 줘요 (title.gd _new_ep)
	save()
	return got


## 원정 성공 룬 보상 (웹판 offerRunes, 무작위) → [{id, core, from, lv, sh}]
func offer_runes() -> Array:
	if slot < 0:
		return []
	var e: int = clampi(Game.ep, 0, CORECH.size() - 1)
	var d: int = clampi(Game.diff, 0, 2)
	mark_clear()
	# 개수 (사용자 규칙): 쉬움 1 · 보통 1 + 파편 · 어려움 2 + 파편. 같은 룬이 이미 최대면 파편으로 바꿔 줘요
	var n := 2 if d == 2 else 1
	var got: Array = []
	var rs: Dictionary = data.get("runes", {})
	var cores_got := 0
	for k in n:
		var core := randf() < float(CORECH[e][d])
		if core and e == 1 and cores_got >= 1:   # 에피소드 2: 핵심 룬은 떠도 하나만
			core = false
		if core:
			cores_got += 1
		var list: Array = DB.runes
		if core:
			list = DB.cores.filter(func(r): return not r.has("hero"))   # 각성 룬은 무작위로 나오지 않아요
		var id := str(list[randi() % list.size()].id)
		var cur := rune_lv(id)
		if cur < r_max(id):
			rs[id] = cur + 1
			data.runes = rs
			_rune_auto(id)
			got.append({"id": id, "core": core, "from": cur, "lv": cur + 1, "sh": 0})
		else:
			var sh := 10 + 5 * e + 5 * d
			data.shards = int(data.get("shards", 0)) + sh
			got.append({"id": id, "core": core, "from": cur, "lv": cur, "sh": sh})
		data.runes = rs
	if d >= 1:   # 보통·어려움 완수: 파편 추가
		data.shards = int(data.get("shards", 0)) + 10 + 5 * e + 5 * d
	last_cshards = 0
	if e < CSHARD.size():
		var cs: Array = CSHARD[e][d]
		if float(cs[1]) > 0 and randf() < float(cs[0]):
			last_cshards = int(cs[1])
			data.cshards = int(data.get("cshards", 0)) + last_cshards
	_awk_reward(e, d)
	save()
	return got


## 이번 원정 보상 안내 (원정 준비 화면 문구)
func reward_hint(e: int, d: int) -> String:
	var n := "2개" if d == 2 else "1개"
	var ch := float(CORECH[clampi(e, 0, CORECH.size() - 1)][clampi(d, 0, 2)])
	var s := "원정 성공 보상: 무작위 룬 %s" % n
	if ch > 0:
		s += " · 핵심 룬 확률 %d%%" % int(round(ch * 100))
	if d >= 1:
		s += " · 룬 파편 +%d" % (10 + 5 * e + 5 * d)
	if e < CSHARD.size() and float(CSHARD[e][d][1]) > 0:
		var cs: Array = CSHARD[e][d]
		s += " · 핵심 룬 파편 %s%d" % ["" if float(cs[0]) >= 1.0 else "%d%% 확률로 " % int(float(cs[0]) * 100), int(cs[1])]
	if AP.has(e):
		s += " · 어비스 포인트 +%d" % int(AP[e][clampi(d, 0, 2)])
		if d == 2:
			s += " · 각성 룬 Lv : %d" % (1 if e == 2 else 2)
	return s


# ------------------------------------------------------------------ 진행 중 원정 저장 / 이어하기
const RUN_KEYS := ["hero", "build", "diff", "ep", "act", "run_seed", "in_town", "badge", "carry", "inv", "boots",
	"sup", "sk_up", "myth", "mercs", "augs", "aug_pick", "boons", "rerolls", "free_rr", "undy", "kills", "run_time", "s_calls", "salt", "stone_buys", "cp", "mode", "fate", "weapon"]


## 마을·막에 들어갈 때마다 불러요 (멀티에서는 저장 안 함)
func save_run() -> void:
	if slot < 0 or Net.online or settled or Game.tut:
		return
	data["last"] = "%s/%s" % [Game.hero, Game.build]   # 마지막에 한 영웅 (메인화면 모닥불 앞자리)
	run = pack_run()
	_run_mine = true
	save()


## 지금 원정 상태를 통째로 복사해요. 배열을 그대로 가리키면 타이틀로 나갔다 이어할 때
## 얻은 축복·아이템은 남고 맵·골드만 옛날로 돌아가서 제단·상자를 다시 쓸 수 있었어요
func pack_run() -> Dictionary:
	var r := {}
	for k in RUN_KEYS:
		r[k] = _copy(Game.get(k))
	r["aug_ids"] = Game.aug_hold.map(func(x): return str(x.id))   # 보여 준 증강 카드 (나갔다 와도 같은 카드)
	return r


func _copy(v: Variant) -> Variant:
	return v.duplicate(true) if v is Array or v is Dictionary else v


func has_run() -> bool:
	return run is Dictionary


func resume() -> void:
	apply_run(run)


func apply_run(r: Dictionary) -> void:
	Game.mode = ""   # 새 모드가 생기기 전의 저장에는 이 값들이 없어요
	Game.fate = false
	Game.weapon = ""
	for k in RUN_KEYS:
		if r.has(k):
			Game.set(k, _copy(r[k]))
	Game.aug_hold = r.get("aug_ids", []).map(func(id): return Game.aug_def(str(id))).filter(func(x): return not x.is_empty())
	if Game.hero == "gun" and Game.build == "cannon":   # 2026-12-30 핸드 캐논 Q·W 를 바꾸기 전에 고른 증강은 같은 칸의 새 증강으로
		for q in [["gn_q8", "gc_qwide"], ["gn_qd", "gc_qd"], ["gc_more", "gc_wwide"]]:
			if Game.augs.has(q[0]):
				Game.augs[q[1]] = maxi(int(Game.augs.get(q[1], 0)), int(Game.augs[q[0]]))
				Game.augs.erase(q[0])
		Game.aug_hold = Game.aug_hold.filter(func(x): return not str(x.id) in ["gn_q8", "gn_qd"])
	settled = false
	use_page(Game.hero, Game.build)
	_refund_old_items()


## 아이템을 새로 짜면서 없어진 옛 아이템: 칸에서 빼고 옛 판매값(쓴 골드의 60%)을 골드로 돌려줘요
func _refund_old_items() -> void:
	var tbl: Dictionary = DB._j("items_old_refund")
	var g := 0
	for id in Game.inv.duplicate():
		if not DB.items.has(id):
			Game.inv.erase(id)
			g += int(tbl.get(id, 0))
	if g > 0:
		Game.carry["gold"] = int(Game.carry.get("gold", 0)) + g
	if Game.myth != "":   # 없어진 신화는 빼요 (여러 개면 쉼표로)
		Game.myth = ",".join(Array(Game.myths()).filter(func(x): return DB.items.has(x)))
	Game.rewear()
	for d in Game.mercs:
		var mg := 0
		var mi: Array = d.get("inv", [])
		for id in mi.duplicate():
			if not DB.items.has(id):
				mi.erase(id)
				mg += int(tbl.get(id, 0))
		d["gold"] = float(d.get("gold", 0.0)) + mg
		if str(d.get("myth", "")) != "":
			d["myth"] = ",".join(Array(str(d.myth).split(",", false)).filter(func(x): return DB.items.has(x)))


func clear_run() -> void:
	run = null
	_run_mine = true
	save()


## 원정 끝: 휘장 정산 (웹판 runEnd). {got, total} 을 돌려줘요. 마을에서 아무것도 안 하고 포기하면 0개.
func settle(win: bool) -> Dictionary:
	if settled:
		return {"got": 0, "total": badges(), "again": true}
	settled = true
	var none: bool = not win and Game.act <= 0 and Game.in_town and Game.kills <= 0
	var got := 0 if none else maxi(1, int(floor(Game.badge * Game.badge_mul())))
	if slot >= 0:
		data.badges = badges() + got
		data.runs = int(data.runs) + 1
		data["last"] = "%s/%s" % [Game.hero, Game.build]
		if win:
			data.wins = int(data.wins) + 1
		data.best = maxi(int(data.best), Game.act)
		clear_run()   # 휘장과 원정 끝을 한 번에 저장해요
	return {"got": got, "total": badges()}


# ------------------------------------------------------------------ 저장 코드 (exe ↔ 웹 옮기기)
## 슬롯 하나를 글자 한 줄로: "AE1-" + 검사 8자리 + "-" + base64(gzip(JSON)). 손으로 고치면 검사가 틀려 거절돼요.
const CODE_SALT := "abyss-save:"


func export_code(i: int) -> String:
	var d = peek(i)
	if d == null:
		return ""
	var r = d.get("run")
	d.erase("run")
	if who == "":   # 이 기기에서 이미 받은 우편·쿠폰도 적어 둬요 (코드로 아이디에 옮긴 뒤 또 받지 않게)
		var got: Dictionary = d.get("mail", {}).duplicate()
		for id in load("res://scripts/gh_mail.gd").device_got():
			got[id] = 1
		if not got.is_empty():
			d.mail = got
	return pack(d, r)


func pack(m: Dictionary, r: Variant, more := {}) -> String:
	var o := {"v": 1, "m": m, "r": r}
	o.merge(more)
	var raw := JSON.stringify(o).to_utf8_buffer()
	var b := Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_GZIP))
	return "AE1-%s-%s" % [(CODE_SALT + b).sha256_text().substr(0, 8), b]


## 코드를 그 슬롯에 덮어써요. 잘 되면 "", 안 되면 이유를 돌려줘요.
func import_code(i: int, t: String) -> String:
	var v := unpack(t)
	if v.has("err"):
		return v.err
	var m: Dictionary = v.m
	m.rev = maxi(_top(i, _load(i).m), _rev(m)) + 1
	_put(i, m, v.r)
	if i == slot:
		use_slot(i)
	return ""


## 저장 코드 풀기: {m, r, vv} 또는 {err: 이유}
func unpack(t: String) -> Dictionary:
	var s := t.replace(" ", "").replace("\t", "").replace("\r", "").replace("\n", "")
	if not s.begins_with("AE1-") or s.length() < 14 or s[12] != "-":
		return {"err": "저장 코드가 아닙니다. AE1- 로 시작하는 코드를 통째로 붙여 넣어 주세요."}
	var b := s.substr(13)
	if (CODE_SALT + b).sha256_text().substr(0, 8) != s.substr(4, 8):
		return {"err": "코드가 잘렸거나 바뀌었습니다. 다시 복사해 주세요."}
	var z := Marshalls.base64_to_raw(b)
	var raw := z.decompress_dynamic(4 << 20, FileAccess.COMPRESSION_GZIP) if z.size() > 0 else PackedByteArray()
	var v = JSON.parse_string(raw.get_string_from_utf8()) if raw.size() > 0 else null
	if not (v is Dictionary) or not (v.get("m") is Dictionary) or not v.m.has("badges"):
		return {"err": "코드를 읽지 못했습니다. 다시 복사해 주세요."}
	return {"m": _fix(v.m), "r": _fix(v.r) if v.get("r") is Dictionary else null, "vv": _fix(v.vv) if v.get("vv") is Dictionary else {}}
