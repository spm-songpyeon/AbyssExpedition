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
	if Practice.on():   # 테스트 서버: 저장하지 않고(슬롯 없음), 에피소드 모두 열기
		slot = -1
		data = _blank()
		for e in 10:
			data.epClr[str(e)] = 3
		return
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
	return {"badges": 0, "shards": 0, "cshards": 0, "up": {}, "titles": {}, "eq": "", "runes": {}, "req": [], "slots": 0, "core": "",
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
	if str(data.get("name", "")) == "":   # 예전 슬롯: 이 기기의 멀티 이름(없으면 원정대장)을 원정대 이름으로
		data.name = old_name()
		d = null
	if d == null:
		save()
	if prefix != "user://":   # 시험 도구: 진짜 설정(최근 슬롯)은 건드리지 않아요
		return
	var cf := ConfigFile.new()
	cf.load(LAST)
	cf.set_value("meta", "slot", i)
	cf.save(LAST)


## 원정대 이름 (원정대장 이름): 슬롯마다 따로. 멀티에서도 이 이름으로 보여요
const NAME_MAX := 12
func team_name() -> String:
	var n := str(data.get("name", "")).strip_edges()
	return n if n != "" else old_name()


func slot_name(i: int) -> String:
	var v = _read(_path(i))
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
	var v = _read(_path(i))
	if v is Dictionary:
		v.name = n
		_write(_path(i), v)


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
	var v = _read(_path(i))
	if v == null:
		return
	v.badges = int(v.get("badges", 0)) + b
	v.shards = int(v.get("shards", 0)) + sh
	v.cshards = int(v.get("cshards", 0)) + cs
	_write(_path(i), v)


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


# ------------------------------------------------------------------ 룬 (웹판 runeLv · coreV · rslots · offerRunes)
const SLOTC := [40, 90]                       # 일반 룬 칸 추가 비용 (휘장)
const CORECH := [[0.0, 0.0, 0.0], [0.0, 0.0, 0.01], [0.10, 0.13, 0.15], [0.18, 0.22, 0.25], [0.29, 0.33, 0.35]]   # [에피소드][난이도] 핵심 룬 확률 (웹판 + 에피소드 2 어려움 1%)
const GLAD_N := [1, 1, 2, 2, 3]                 # 투기장의 함성: 레벨별 Q 추가 횟수
const BARB_CAP := [0.7, 0.75, 0.8, 0.85, 0.9]   # 피의 광란: 레벨별 체력 상한
const BARB_LOW := [0.5, 0.55, 0.6, 0.65, 0.7]   # 피의 광란: 레벨별 발동 체력 (이하)
const SHARD_COST := 100                      # 파편으로 미보유 일반 룬 얻기
## 핵심 룬 파편 (에피소드 2부터, 사용자 규칙): [에피소드][난이도] = [확률, 개수]. 쉬움은 확률, 보통·어려움은 확정
const CSHARD := [[[0, 0], [0, 0], [0, 0]], [[0.5, 3], [1.0, 5], [1.0, 8]]]
const CSHARD_COST := 130                     # 핵심 룬 파편으로 미보유 핵심 룬 얻기
var last_cshards := 0                        # 방금 보상에서 받은 핵심 룬 파편 (보상 창 표시용)


func is_core(id: String) -> bool:
	return id.begins_with("c_")


func rune_lv(id: String) -> int:
	return int(data.get("runes", {}).get(id, 0))


func r_max(id: String) -> int:
	return 5 if is_core(id) else 3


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


## 장착한 일반 룬의 값 (안 꼈으면 0)
func rune_v(id: String) -> float:
	var lv := rune_lv(id)
	if lv <= 0 or not equipped().has(id):
		return 0.0
	return float(rune_def(id).v[lv - 1])


## 장착한 핵심 룬의 값 (안 꼈으면 0)
func core_v(id: String) -> float:
	if str(data.get("core", "")) != id:
		return 0.0
	var lv := rune_lv(id)
	return float(rune_def(id).v[lv - 1]) if lv > 0 else 0.0


func _num(r: Dictionary, lv: int) -> String:
	var v: float = float(r.v[clampi(lv, 1, r.v.size()) - 1])
	if r.get("p", 0):
		var s := "%.1f" % (v * 100.0)
		return (s.trim_suffix(".0")) + "%"
	return (str(int(v)) if v == floorf(v) else str(v)) + str(r.get("unit", ""))


## 룬 설명 한 줄 (웹판 runeTxt / coreTxt)
func rune_txt(id: String, lv: int) -> String:
	var r := rune_def(id)
	if is_core(id):
		var u := str(r.u).replace("{cap}", "%d%%" % int(BARB_CAP[clampi(lv, 1, 5) - 1] * 100)).replace("{low}", "%d%%" % int(BARB_LOW[clampi(lv, 1, 5) - 1] * 100)).replace("{n}", "%d번" % GLAD_N[clampi(lv, 1, 5) - 1])
		return "%s %s%s%s" % [u, r.get("pre", ""), _num(r, lv), r.get("tail", "")]
	return "%s %s%s" % [r.u, "" if r.get("act", 0) else "+", _num(r, lv)]


## 에피소드 개방: 에피소드 1은 처음부터, 다음 에피소드는 앞 에피소드를 어려움으로 깨야 열려요 (epClr 3 = 어려움 완수)
func ep_open(e: int) -> bool:
	return e <= 0 or int(data.get("epClr", {}).get(str(e - 1), 0)) >= 3


## 원정 성공 룬 보상 (웹판 offerRunes, 무작위) → [{id, core, from, lv, sh}]
func offer_runes() -> Array:
	if slot < 0:
		return []
	var e: int = clampi(Game.ep, 0, CORECH.size() - 1)
	var d: int = clampi(Game.diff, 0, 2)
	var clr: Dictionary = data.get("epClr", {})
	if ep_open(e) and int(clr.get(str(e), 0)) < d + 1:   # 내가 아직 안 연 에피소드는 기록하지 않아요 (건너뛰기 막기)
		clr[str(e)] = d + 1
	data.epClr = clr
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
		var list: Array = DB.cores if core else DB.runes
		var id := str(list[randi() % list.size()].id)
		var cur := rune_lv(id)
		if cur < r_max(id):
			rs[id] = cur + 1
			if core:
				if str(data.get("core", "")) == "":
					data.core = id
			else:
				var req: Array = data.get("req", [])
				if not req.has(id) and equipped().size() < rslots():
					req.append(id)
				data.req = req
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
	return s


# ------------------------------------------------------------------ 진행 중 원정 저장 / 이어하기
const RUN_KEYS := ["hero", "build", "diff", "ep", "act", "run_seed", "in_town", "badge", "carry", "inv", "boots",
	"sup", "sk_up", "myth", "mercs", "augs", "aug_pick", "boons", "rerolls", "free_rr", "undy", "kills", "run_time", "s_calls", "salt", "stone_buys", "cp"]


## 마을·막에 들어갈 때마다 불러요 (멀티에서는 저장 안 함)
func save_run() -> void:
	if slot < 0 or Net.online or settled or Game.tut:
		return
	run = pack_run()
	_write(_rpath(slot), run)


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
	var r: Dictionary = run
	for k in RUN_KEYS:
		if r.has(k):
			Game.set(k, _copy(r[k]))
	Game.aug_hold = r.get("aug_ids", []).map(func(id): return Game.aug_def(str(id))).filter(func(x): return not x.is_empty())
	settled = false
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


# ------------------------------------------------------------------ 저장 코드 (exe ↔ 웹 옮기기)
## 슬롯 하나를 글자 한 줄로: "AE1-" + 검사 8자리 + "-" + base64(gzip(JSON)). 손으로 고치면 검사가 틀려 거절돼요.
const CODE_SALT := "abyss-save:"


func export_code(i: int) -> String:
	var d = peek(i)
	if d == null:
		return ""
	var r = d.get("run")
	d.erase("run")
	var raw := JSON.stringify({"v": 1, "m": d, "r": r}).to_utf8_buffer()
	var b := Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_GZIP))
	return "AE1-%s-%s" % [(CODE_SALT + b).sha256_text().substr(0, 8), b]


## 코드를 그 슬롯에 덮어써요. 잘 되면 "", 안 되면 이유를 돌려줘요.
func import_code(i: int, t: String) -> String:
	var s := ""
	for ch in t:
		if ch not in " \t\r\n":
			s += ch
	if not s.begins_with("AE1-") or s.length() < 14 or s[12] != "-":
		return "저장 코드가 아니에요. AE1- 로 시작하는 코드를 통째로 붙여 넣어 주세요."
	var b := s.substr(13)
	if (CODE_SALT + b).sha256_text().substr(0, 8) != s.substr(4, 8):
		return "코드가 잘렸거나 바뀌었어요. 다시 복사해 주세요."
	var z := Marshalls.base64_to_raw(b)
	var raw := z.decompress_dynamic(4 << 20, FileAccess.COMPRESSION_GZIP) if z.size() > 0 else PackedByteArray()
	var v = JSON.parse_string(raw.get_string_from_utf8()) if raw.size() > 0 else null
	if not (v is Dictionary) or not (v.get("m") is Dictionary) or not v.m.has("badges"):
		return "코드를 읽지 못했어요. 다시 복사해 주세요."
	var m: Dictionary = _fix(v.m)
	_write(_path(i), m)
	var rp := _rpath(i)
	if v.get("r") is Dictionary:
		_write(rp, _fix(v.r))
	elif FileAccess.file_exists(rp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(rp))
	if i == slot:
		use_slot(i)
	return ""
