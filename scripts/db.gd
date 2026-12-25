extends Node
## 웹판(index.html)에서 뽑아낸 게임 데이터를 읽어 두는 곳.
## data/*.json 은 tools/export_data 로 다시 뽑을 수 있어요.

var heroes: Dictionary = {}
var enemies: Dictionary = {}
var affix: Dictionary = {}     # 엘리트 접두어 6종
var elite: Array = []          # 엘리트 등장 (난이도별 n·p·aff·extra·kid)
var acts: Array = []
var town: Dictionary = {}    # 마을 「여명의 쉼터」 (바닥·벽 색, 어둠)
var epd: Array = []          # [에피소드][난이도] = [체력, 피해, 방어력, 이동속도] 배율
var diff: Array = []
var episodes: Array = []
var xpn: Array = []
var lvmax: int = 15
var unl: Array = [1, 1, 3, 5]
var aug: Dictionary = {}
var branch: Dictionary = {}
var items: Dictionary = {}
var boots: Array = []
var supg: Array = []
var upg: Array = []
var boons: Array = []
var runes: Array = []
var cores: Array = []          # 핵심 룬 17종 (1개만 장착, 최대 Lv5)
var spells: Array = []
var evo: Dictionary = {}        # 진화 보스 이름·색·대사 (에피소드 3·5, scripts/boss_evo.gd)
var augs: Dictionary = {}       # 스킬 증강 (영웅 → 목록). tools/gen_augs.js 로 만들어요
var mb: Dictionary = {}         # 용병 빌드 (영웅 → 2개)
var builds: Dictionary = {}     # 영웅 → 빌드 2개 (패시브·스킬 4칸). tools/gen_builds.js 로 만들어요
var h2meta: Dictionary = {}
var enemy_sprites: Dictionary = {}
var fx_frames := {
	"spore": [0, 0, 63, 48], "dorb": [65, 0, 40, 41], "eorb": [160, 0, 35, 29],
	"fireball": [197, 0, 26, 22], "bullet": [225, 0, 77, 21], "arrow": [321, 0, 58, 15],
}

const A1_MOB := 1.3
## 일반 몹(둥지 포함, 보스 빼고) 한 마리 보상 배율. 몹 수 배율(Field.MOB_K 1.0)에 맞춰서 (1.5배였을 때 0.51·0.52 → ×1.5)
## 1막을 다 돌면 예전처럼 보스 뒤 5레벨쯤, 골드는 예전보다 15%쯤 많게 맞췄어요 (tools/_shots/xpcalc.gd 로 계산)
const MOB_XP := 0.77
const MOB_G := 0.78
const XPM := 0.605
const MOB_X := 1.6
const MOB_SPD := 0.85 * 1.6

var _tex_cache: Dictionary = {}


func _ready() -> void:
	heroes = _j("heroes")
	enemies = _j("enemy")
	affix = _j("affix")
	elite = _j("elite")
	acts = _j("acts")
	town = _j("town")
	epd = _j("epd")
	diff = _j("diff")
	episodes = _j("epis")
	xpn = _j("xpn")
	lvmax = int(_j("lvmax"))
	unl = _j("unl")
	aug = _j("aug")
	branch = _j("branch")
	builds = _j("builds")
	mb = _j("mb")
	augs = _j("augs")
	items = _j("it")
	boots = _j("boots")
	supg = _j("supg")
	cores = _j("cores")
	upg = _j("upg")
	boons = _j("boons")
	runes = _j("runes")
	spells = _j("spells")
	evo = _j("evo")
	h2meta = _j("h2meta")
	enemy_sprites = _j("enemy_sprites")


func _j(name: String) -> Variant:
	var path := "res://data/%s.json" % name
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("데이터를 못 읽었습니다: " + path)
		return {}
	return JSON.parse_string(f.get_as_text())


## 아이템 아이콘: ic 가 있으면 그 그림 (새 아이템이 옛 아이콘을 빌려 써요)
func item_icon(id: String) -> Texture2D:
	return tex("res://art/icons/item/%s.png" % str(items[id].get("ic", id)))


func tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]


## 에피소드·난이도 몬스터 배율 {hp, dmg, ar}
func mob_mul(ep: int, d: int) -> Dictionary:
	var m: Array = epd[clampi(ep, 0, epd.size() - 1)][clampi(d, 0, 2)]
	return {"hp": float(m[0]), "dmg": float(m[1]), "ar": float(m[2]), "spd": float(m[3]) if m.size() > 3 else 1.0}


func armor_mul(ar: float, magic: bool) -> float:
	var a := maxf(0.0, ar * 0.5 if magic else ar)
	return 100.0 / (100.0 + a)


func has_h2(hero: String) -> bool:
	return h2meta.has(hero)
