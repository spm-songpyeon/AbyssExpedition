extends Node2D
## 탐험가의 시체 (어비스 원정): 보물상자처럼 방에 놓여 있고, 뒤지면 상점 아이템이나 골드가 나와요
## 확률과 놓는 수는 data/corpse.json. 무엇이 나올지는 원정 씨앗으로 미리 정해져서 나갔다 와도 같아요
## 그림: art/obj/corpse.png (tools/sprite/mk_corpse.js) 막마다 한 줄 × [안 뒤진 것, 뒤진 것]
## world.gd 의 interacts 에 {kind "corpse", node 나, st 0 그대로 · 1 뒤지는 중 · 2 빈 것} 으로 들어가요. 나온 아이템은 loot.gd

const CastT = preload("res://scripts/cast_time.gd")
const Loot = preload("res://scripts/loot.gd")
const ROW := {"cave": 0, "castle": 1, "hell": 2, "desert": 3, "ice": 4}
const SZ := Vector2(118, 80)
const FOOT := Vector2(56, 70)
const DIG := 0.75            # 뒤지는 시간 (초)
const GOLD_C := Color(1, 0.82, 0.42)
static var _c: Dictionary = {}

var world: Node2D
var it: Dictionary           # interacts 안의 내 항목
var row := 0
var drop: Dictionary         # {t 등급(0 = 골드), id, g}
var _sx := 0.0
var _wait := 0.0


static func cfg() -> Dictionary:
	if _c.is_empty():
		_c = JSON.parse_string(FileAccess.get_file_as_string("res://data/corpse.json"))
	return _c


## 무엇이 나올지: 등급을 먼저 뽑고, 그 등급에서 아이템을 하나
static func roll(rng: RandomNumberGenerator, act: int, hero: String, build: String) -> Dictionary:
	var c := cfg()
	var p: Array = c.p[clampi(act, 0, c.p.size() - 1)]
	var x := rng.randf()
	var y := rng.randf()
	var z := rng.randf()
	var g := int(round(lerpf(float(c.gold[0]), float(c.gold[1]), y) * (1.0 + float(c.gold_act) * act)))
	var t := 0
	for k in [2, 1, 0]:   # 전설부터
		x -= float(p[k])
		if x < 0.0:
			t = k + 1
			break
	if t == 0:
		return {"t": 0, "id": "", "g": g}
	var pool := _pool(t, hero, build) if y < float(c.fit) else []
	if pool.is_empty():
		pool = DB.items.keys().filter(func(id): return int(DB.items[id].t) == t)
	return {"t": t, "id": str(pool[mini(pool.size() - 1, int(z * pool.size()))]), "g": g}


## 지금 무기에 맞는 아이템: 공격력 무기는 공격, 주문력 무기는 주문. 네 번에 한 번꼴로 방어 (몸으로 막는 무기는 둘 중 하나)
static func _pool(t: int, hero: String, build: String) -> Array:
	var main := "ap" if CastT.is_ap(hero, build) else "atk"
	var heal := build in ["holy", "harm"]
	var a: Array = []
	var d: Array = []
	for id in DB.items:
		var q: Dictionary = DB.items[id]
		if int(q.t) != t:
			continue
		if str(q.cat) == "def":
			d.append(id)
		elif str(q.cat) == main and (heal or not (q.get("s", {}) as Dictionary).has("healp")):
			a.append(id)
	if a.is_empty() or d.is_empty():
		return a + d
	var n := 1 if build == "guard" else 3
	var out: Array = []   # 공격 쪽 전체 : 방어 쪽 전체 = n : 1 이 되게 같은 것을 여러 번 넣어요
	for k in n * d.size():
		out.append_array(a)
	for k in a.size():
		out.append_array(d)
	return out


## 막마다 놓기: 보물상자와 같은 방 규칙 (시작·보스·야영지·중간보스·상점 방 제외), 서로와 상자에서 떨어지게
static func build(w: Node2D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = Game.run_seed * 167 + Game.act * 6151 + Game.ep * 89 + Game.diff * 23 + 909
	var n := int(cfg().n[clampi(Game.diff, 0, 2)])
	var cand: Array = []
	for i in w.field.rooms.size():
		var rm: Dictionary = w.field.rooms[i]
		if i == 0 or ["boss", "camp", "midb", "safe", "filler", "shop"].any(func(k): return rm.get(k, false)):
			continue
		cand.append(rm)
	var put: Array = []
	var tries := 0
	while put.size() < n and tries < 800 and not cand.is_empty():
		tries += 1
		var rm: Dictionary = cand[rng.randi() % cand.size()]
		var rr := minf(float(rm.w), float(rm.h)) * (0.2 + rng.randf() * 0.18)
		var p: Vector2 = w.dungeon.fpos(Vector2(rm.cx, rm.cy) + Vector2.from_angle(rng.randf() * TAU) * rr)
		if not w._open_spot(p, 44) or not w._open_spot(p + Vector2(0, -26), 40):
			continue
		if put.any(func(q): return q.distance_to(p) < (700.0 if tries < 400 else 300.0)) or w.interacts.any(func(q): return q.pos.distance_to(p) < 170.0):
			continue
		put.append(p)
		var nd: Node2D = load("res://scripts/corpse.gd").new()
		nd.world = w
		nd.position = p
		nd.row = int(ROW.get(w.field.decor, 0))
		nd.drop = roll(rng, Game.act, Game.hero, Game.build)
		nd.it = {"pos": p, "kind": "corpse", "used": false, "st": 0, "node": nd, "label": "탐험가의 시체"}
		w.ent_layer.add_child(nd)
		w.interacts.append(nd.it)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(dt: float) -> void:
	_wait -= dt
	if int(it.st) != 2 and (_wait <= 0.0 or int(it.st) == 1):   # 반짝임·들썩임
		_wait = 0.05
		queue_redraw()


func _draw() -> void:
	var st := int(it.st)
	var tt := Time.get_ticks_msec() / 1000.0
	if row < 3:   # 모래·눈더미는 바닥에 녹아드니 그림자가 필요 없어요
		draw_set_transform(Vector2(0, 2), 0, Vector2(1, 0.26))
		draw_circle(Vector2.ZERO, 54, Color(0, 0, 0, 0.34))
		draw_set_transform(Vector2.ZERO)
	var done := st == 2
	draw_texture_rect_region(DB.tex("res://art/obj/corpse.png"), Rect2(-FOOT + Vector2(_sx, 0), SZ), Rect2(Vector2(SZ.x if done else 0.0, row * SZ.y), SZ), Color(0.74, 0.72, 0.74) if done else Color.WHITE)
	if st == 0:   # 아직 안 뒤졌으면 배낭이 반짝
		var k := maxf(0.0, sin(tt * 2.4 + position.x))
		var g := Vector2(-18, -44)
		var r := 2.0 + 6.0 * k * k
		if k > 0.05:
			for q in [Vector2(r, 0), Vector2(0, r)]:
				draw_line(g - q, g + q, Color(1, 0.96, 0.75, k), 1.5)
			draw_circle(g, 1.6 * k + 0.6, Color(1, 1, 0.92, k))


## G 단추에 적는 글
func hint() -> String:
	return "시체 뒤지기"


func use() -> void:
	if int(it.st) != 0:
		return
	if Net.online:   # 누가 뒤지든 모두에게 같은 것이 하나만 나와요 (골드는 모두가 같이 받아요)
		Net.wev("cdig", [world.interacts.find(it), drop.t, drop.id, drop.g])
	dig()


func dig() -> void:
	it.used = true
	it.st = 1
	Sfx.play("chest_open")
	var tw := create_tween()   # 배낭을 뒤지는 동안 들썩들썩
	for k in 5:
		tw.tween_property(self, "_sx", 2.4 if k % 2 == 0 else -2.4, DIG / 6.0)
		tw.tween_callback(func(): FX.burst(world.fx_layer, position + Vector2(-24, -26), Color(0.72, 0.66, 0.56, 0.8), 5, 70))
	tw.tween_property(self, "_sx", 0.0, DIG / 6.0)
	tw.tween_callback(_open)


func _open() -> void:
	it.st = 2
	queue_redraw()
	if int(drop.t) == 0:
		var g := int(drop.g)
		world.player.gold += g
		Game.merc_earn(float(g))
		Sfx.play("gold")
		FX.burst(world.fx_layer, position + Vector2(-20, -36), GOLD_C, 18, 190)
		FX.text_at(world.fx_layer, position + Vector2(0, -78), "+%dG" % g, GOLD_C, 20)
		world.log_msg("시체에서 %dG를 찾았습니다." % g, GOLD_C)
		world.autosave()
		return
	var id := str(drop.id)
	var t := int(drop.t)
	Sfx.play("bless" if t >= 2 else "buy")
	var c: Color = Loot.GLOW[t]
	var b := Loot.Beam.new()
	b.c = c
	b.t = t
	b.position = position + Vector2(0, -8)
	world.fx_layer.add_child(b)
	FX.burst(world.fx_layer, position + Vector2(-10, -36), c, 10 + 12 * t, 150 + 60 * t)
	if t == 3:
		world.shake(5.0)
	world.log_msg("시체에서 %s 아이템 %s을(를) 찾았습니다." % [world.hud.shop.TIER_N[t], DB.items[id].n], world.hud.shop.TIER_C[t])
	if not Net.online and Game.can_take(id) == "":   # 혼자면 바로 챙겨요
		world.loot_take(id)
	else:   # 멀티: 바닥에 하나. 먼저 줍는 사람이 가져요 (혼자인데 칸이 찼을 때도 바닥에)
		world.loot_put(id, world.loot_spot(position + Vector2(10, 30)), position + Vector2(-20, -30), "c%d" % world.interacts.find(it))
		world.autosave()


## 이미 뒤진 시체로 (이어하기)
func empty() -> void:
	it.st = 2
	it.used = true
	queue_redraw()
