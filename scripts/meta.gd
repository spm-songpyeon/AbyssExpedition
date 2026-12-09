extends Node
## 영구 진행: 저장 슬롯 3칸, 휘장, 휘장 강화 (웹판 META · upR · runEnd) — docs/town-smith-meta.md
## 슬롯마다 user://slot{N}_meta.json (영구 정보 META) + user://slot{N}_run.json (진행 중 원정, 끝나면 삭제)

const SLOTS := 3
const LAST := "user://settings.cfg"

var slot := -1                 # 지금 쓰는 슬롯 (0~2), -1 = 아직 안 고름
var data: Dictionary = {}      # META (웹판 META_DEF) — _blank() 참고
var run = null                 # 진행 중 원정 (없으면 null)
var open_upg := false          # 영웅 고르기 화면에 들어가면 바로 휘장 강화 창 열기
var menu_to := ""              # 메인 화면에 들어가면 바로 열 화면 ("slots")
var settled := false           # 이번 원정 정산을 이미 했는지 (두 번 받지 않게)
var prefix := "user://"       # 시험 도구는 "user://test_" 로 바꿔서 진짜 저장을 건드리지 않아요


func _ready() -> void:
	var cf := ConfigFile.new()
	if cf.load(LAST) == OK:
		var s := int(cf.get_value("meta", "slot", -1))
		if s >= 0 and s < SLOTS and FileAccess.file_exists(_path(s)):
			use_slot(s)


func _path(i: int) -> String:
	return prefix + "slot%d_meta.json" % i


func _rpath(i: int) -> String:
	return prefix + "slot%d_run.json" % i


func _read(p: String) -> Variant:
	if not FileAccess.file_exists(p):
		return null
	var v = JSON.parse_string(FileAccess.get_file_as_string(p))
	return _fix(v) if v is Dictionary else null


func _write(p: String, v: Dictionary) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(v, "	"))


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
	return {"badges": 0, "shards": 0, "up": {}, "titles": {}, "eq": "", "runes": {}, "req": [], "slots": 0, "core": "",
		"spl": ["heal", "flash"], "epClr": {}, "runs": 0, "wins": 0, "best": 0, "ts": 0}


## 슬롯 내용 읽기 (없으면 빈 슬롯 = null). 진행 중 원정은 "run" 에 같이 넣어 돌려줘요.
func peek(i: int) -> Variant:
	var v = _read(_path(i))
	if v == null:
		return null
	var d := _blank()
	d.merge(v, true)
	d["run"] = _read(_rpath(i))
	return d


func use_slot(i: int) -> void:
	slot = i
	var d = peek(i)
	data = d if d != null else _blank()
	run = data.get("run")
	data.erase("run")
	if d == null:
		save()
	var cf := ConfigFile.new()
	cf.load(LAST)
	cf.set_value("meta", "slot", i)
	cf.save(LAST)


func save() -> void:
	if slot < 0:
		return
	data.ts = int(Time.get_unix_time_from_system())
	_write(_path(slot), data)


func erase_slot(i: int) -> void:
	for p in [_path(i), _rpath(i)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	if i == slot:
		slot = -1
		data = _blank()
		run = null


# ------------------------------------------------------------------ 휘장 강화
## 강화 단계 (웹판 upR)
func up_r(id: String) -> int:
	return int(data.get("up", {}).get(id, 0))


func badges() -> int:
	return int(data.get("badges", 0))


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


# ------------------------------------------------------------------ 진행 중 원정 저장 / 이어하기
const RUN_KEYS := ["hero", "build", "diff", "ep", "act", "run_seed", "in_town", "badge", "carry", "inv", "boots",
	"sup", "sk_up", "myth", "mercs", "augs", "aug_pick", "boons", "rerolls", "free_rr", "undy", "kills", "run_time"]


## 마을·막에 들어갈 때마다 불러요 (멀티에서는 저장 안 함)
func save_run() -> void:
	if slot < 0 or Net.online or settled:
		return
	var r := {}
	for k in RUN_KEYS:
		r[k] = Game.get(k)
	run = r
	_write(_rpath(slot), r)


func has_run() -> bool:
	return run is Dictionary


func resume() -> void:
	var r: Dictionary = run
	for k in RUN_KEYS:
		if r.has(k):
			Game.set(k, r[k])
	settled = false


func clear_run() -> void:
	run = null
	if slot >= 0 and FileAccess.file_exists(_rpath(slot)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_rpath(slot)))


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
		if win:
			data.wins = int(data.wins) + 1
		data.best = maxi(int(data.best), Game.act)
		save()
		clear_run()
	return {"got": got, "total": badges()}
