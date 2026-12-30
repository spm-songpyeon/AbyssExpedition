extends RefCounted
## 어비스 원정 (새 모드): 영웅 대신 '운명의 제단'에서 고른 무기로 싸워요. 지금은 관리자만 들어갈 수 있어요
## 저장은 따로 (meta.gd 의 ABYSS 칸)라서 지금 모드의 휘장·룬·원정을 건드리지 않아요
## (class_name 을 쓰면 PC판 뼈대가 바뀌어서 preload 로 불러요)

## 들어갈 수 있는 아이디 (글자 그대로 적지 않고 gh_mail.gd 의 hash_id 와 같은 해시로)
const ADMIN := [
	"9016e94d8d9974efad07b3b2696ec2d5ec4e489272d9e5ee54c2bdb2dd448d98",
	"150204b2b57e1cd4b03e510c6178b9ef917505a1528fa7554429f968712be16c",
	"d17a9e04419f6af84c21dffe903392607a6234061dcd1a7200c347b8c84cb10a",
]
static var open_test := false   # 시험 도구가 켜요
static var _w: Array = []


static func can() -> bool:
	if Practice.on():
		return false
	return open_test or (Meta.who != "" and preload("res://scripts/gh_mail.gd").hash_id(Meta.who) in ADMIN)


static func on() -> bool:
	return Game.mode == "abyss"


static func weapons() -> Array:
	if _w.is_empty():
		_w = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapons.json"))
	return _w


static func weapon(id: String) -> Dictionary:
	for w in weapons():
		if str(w.id) == id:
			return w
	return weapons()[0]


static func tex(id: String) -> Texture2D:
	return DB.tex("res://art/weapons/%s.png" % id)


static func build_name(h: String, b: String) -> String:
	for x in DB.builds.get(h, []):
		if str(x.id) == b:
			return str(x.n)
	return ""


## 내 주무기 (제단의 첫 자리에 늘 나와요). 아직 없으면 ""
static func main_id() -> String:
	return str(Meta.data.get("wpn", ""))


static func set_main(id: String) -> void:
	Meta.data["wpn"] = id
	Meta.save()


## 하던 어비스 원정 (없으면 null). 지금 모드의 슬롯은 그대로 둔 채 읽기만 해요
static func saved_run() -> Variant:
	return Meta.run if Meta.slot == Meta.ABYSS else Meta.abyss_peek()


static func run_text(r: Dictionary) -> String:
	var a := int(r.get("act", 0))
	var where := "운명의 제단" if r.get("fate", false) else (("%d막 앞 마을" % (a + 1)) if r.get("in_town", false) else str(DB.acts[a].n))
	var wp := str(r.get("weapon", ""))
	return "%s  ·  %s  ·  %s" % [str(weapon(wp).n) if wp != "" else "무기 없음", where, DB.diff[int(r.get("diff", 0))].n]


## 새 원정: 무기 없이 마을에서 시작해요. 무기를 고르기 전 모습은 새 캐릭터 (hero_sprite.gd setup_me), 능력치와 스킬은 주무기를 쓰는 영웅
static func start(ep: int, diff: int) -> void:
	var w := weapon(main_id())
	Game.new_run(str(w.h), diff, ep, str(w.b[0]))
	Game.mode = "abyss"
	Game.aug_pick = 0   # 증강은 무기를 고른 뒤에


## 제단의 무기 넷: 첫 자리는 주무기, 나머지는 원정 씨앗으로 정해져서 나갔다 와도 같아요
static func offer() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = Game.run_seed * 13 + 5
	var pool := weapons().map(func(w): return str(w.id))
	var out: Array = []
	if main_id() in pool:
		out.append(main_id())
		pool.erase(main_id())
	while out.size() < 4:
		var k := rng.randi_range(0, pool.size() - 1)
		out.append(pool[k])
		pool.remove_at(k)
	return out
