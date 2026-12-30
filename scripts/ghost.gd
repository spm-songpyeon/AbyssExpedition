class_name Ghost
extends Node2D
## 멀티플레이: 다른 사람 캐릭터의 그림자. 그 사람 컴퓨터가 20번/초 보내 주는 상태를 따라 그려요.
## 방장 컴퓨터에서는 몬스터가 이 그림자도 노리고, 때리면 Net.hurt 로 그 사람에게 피해를 보내요.

var world: Node
var peer := 0
var nm := ""
var hero := "glad"
var hp := 1.0
var stats := {"hp": 1.0}
var shield := 0.0
var mp := 0.0
var mmp := 1.0               # 파티원 창에 보여 줄 마나
var dead := false
var cloak := false
var lv := 1
var buff: Dictionary = {}     # 바드 노래 같은 것이 써 넣어도 되게 (그림자에서는 쓰지 않아요)
var taunt := false
var tp := -1.0               # 정신집중(S·B 이동)이 얼마나 찼는지 (0~1, 안 하면 -1)
var buffs: Array = []        # 그 사람이 보내 준 버프 목록 (머리 위 아이콘)
var sprite: HeroSprite
var bid := ""                # 빌드 이름 (소리 고르기)
var _to := Vector2.ZERO
var _nl := NetLerp.new()      # 받은 자리를 보낸 시각과 함께 (고르게 이어 그리기)
var _pets: Array = []         # 소환수 그림자 (Summon.puppet)
var ice: IceBox = null        # 얼어붙은 모습


func setup(w: Node, id: int, h: String, name_s: String, b := "") -> void:
	world = w
	peer = id
	hero = h
	nm = name_s
	bid = b if b != "" else str(DB.builds[h][0].id) if DB.builds.has(h) else ""
	sprite = HeroSprite.new()
	sprite.remote = true
	sprite.setup(h, b)
	add_child(sprite)
	ice = IceBox.new()
	add_child(ice)


func cloaked() -> bool:
	return cloak


## 받은 상태: [x, y, 방향, 움직임, 체력, 최대 체력, 쓰러짐, 은신, 레벨, 보호막, 소환수 [종류, x, y, 색]...]
func apply(d: Array) -> void:
	_to = Vector2(d[0], d[1])
	if d.size() > 13:
		Net.clock_in(peer, float(d[13]))
		_nl.push(float(d[13]), _to)
	if position == Vector2.ZERO or (_nl.empty() and position.distance_to(_to) > 300):
		position = _to
	sprite.face = d[2]
	sprite.moving = d[3]
	hp = d[4]
	stats.hp = maxf(1.0, d[5])
	dead = d[6]
	cloak = d[7]
	lv = d[8]
	shield = d[9]
	if d.size() > 15:
		mp = float(d[14])
		mmp = maxf(1.0, float(d[15]))
	_lift = float(d[16]) if d.size() > 16 else 0.0   # 짚라인 등으로 떠 있는 높이
	zipping = d.size() > 17 and bool(d[17])
	tp = float(d[18]) if d.size() > 18 else -1.0
	visible = true
	modulate.a = 0.45 if cloak else (0.5 if dead else 1.0)
	ice.set_t(float(d[11]) if d.size() > 11 else 0.0)
	buffs = Buffs.unpack(d[12]) if d.size() > 12 and d[12] is Array else []
	var pets: Array = Summon.unpack(d[10]) if d.size() > 10 and d[10] is PackedByteArray else []
	while _pets.size() < pets.size():
		var s := Summon.new()
		s.world = world
		s.puppet = true
		world.ent_layer.add_child(s)
		_pets.append(s)
	while _pets.size() > pets.size():
		_pets.pop_back().queue_free()
	for i in pets.size():
		var q: Array = pets[i]
		var s: Summon = _pets[i]
		s.kind = q[0]
		s.up = q.size() > 8 and bool(q[8])
		s._to = Vector2(q[1], q[2])
		s.col = q[3]
		s.aura_r = q[4]
		s.net_peer = peer
		s.net_sid = int(q[5])
		if q.size() > 7 and float(q[6]) >= 0.0:   # 체력 있는 소환수: 몬스터가 노리고 맞아요 (방장 컴퓨터만)
			s.inv = false
			s.hp = float(q[6])
			s.mhp = maxf(1.0, float(q[7]))
			if Net.is_host and not s.is_in_group("pets"):
				s.add_to_group("pets")
		else:
			s.inv = true
			if s.is_in_group("pets"):
				s.remove_from_group("pets")
		if s.position == Vector2.ZERO:
			s.position = s._to
	if d[-1] is PackedByteArray and d.size() > 11:   # 소환수들이 쏜 것은 늘 맨 끝 (Net._process 가 마지막에 붙여요. 칸이 늘어도 어긋나지 않게)
		_shots(d[-1])
	queue_redraw()


## 소환수들이 쏜 것: [맨 뒤 번호, (소환수 번호, 방향, 거리, 그림)...]. 두 번씩 오니까 이미 본 번호는 걸러요
var _shot_n := -1
func _shots(b: PackedByteArray) -> void:
	if b.size() < 7:
		return
	var last := b.decode_u16(0)
	var n := (b.size() - 2) / 5
	var fresh := n if _shot_n < 0 else mini(n, (last - _shot_n) & 0xFFFF)
	_shot_n = last
	for i in range(n - fresh, n):
		var o := 2 + i * 5
		for s in _pets:
			if s.net_sid == b.decode_u16(o):
				s.puppet_shot(b.decode_u8(o + 2) / 256.0 * TAU, b.decode_u8(o + 3) * 4.0, b.decode_u8(o + 4))
				break


## 동료의 평타·스킬 소리 (내 것보다 작게)
func play(kind: int, v: float) -> void:
	if kind == 0:
		Sfx.play(Sfx.basic(hero, bid), position, Sfx.MATE)
		sprite.play_attack(v, clampi(int(round(v * 1000.0)) % 10, 0, 3) - 1 if v < 10.0 else -1)   # 셋째 자리 = 검투사 동작 번호 (없으면 무작위)
	else:
		var ct := snappedf((v - int(v)) * 10.0, 0.001)   # 소수 자리 = 시전시간
		for b in DB.builds.get(hero, []):
			if str(b.id) == bid and int(v) < b.sk.size():
				var id := str(b.sk[int(v)].id)
				Sfx.skill(id, position, Sfx.MATE, ct if id == "glad_slam" else ct + float(Sfx.SKILL_WAIT.get(id, 0.0)) if id != "dis_finale" else 0.0)
		sprite.play_skill(int(v), false, ct)


var _lift := 0.0
var zipping := false          # 짚라인을 타는 중 (terrain.gd 가 도르래를 그려요)
func _process(dt: float) -> void:
	if tp >= 0.0:   # 가만히 있으면 상태가 1초에 한 번만 와서, 그 사이는 여기서 이어 채워요
		tp = minf(1.0, tp + dt / world.TP_CAST)
	if _lift != sprite.lift:
		sprite.lift = move_toward(sprite.lift, _lift, dt * 200.0)
	if _nl.empty():
		position = position.lerp(_to, minf(1.0, dt * 14.0))
		return
	var rt := Net.render_t(peer)
	var to := _nl.sample(rt) if rt >= 0 else _to
	position = to if position.distance_to(to) > NetLerp.TELEPORT else position.lerp(to, minf(1.0, dt * 25.0))


func clear_pets() -> void:
	for s in _pets:
		if is_instance_valid(s):
			s.queue_free()
	_pets.clear()


func _exit_tree() -> void:
	clear_pets()


# ---- 방장 컴퓨터에서 몬스터가 쓰는 것
func take_hit(raw: float, magic: bool, src: Node) -> void:
	if dead:
		return
	var nid: int = src.nid if src is Enemy else -1
	Net.hurt(peer, raw, magic, nid)


# ---- 스킬이 아군에게 주는 것 (성직자 회복·보호막 등) → 그 사람에게 보내요
func heal_by(v: float) -> void:
	Net.help(peer, "heal", v)
	FX.text_at(world.fx_layer, position + Vector2(0, -62), "+%d" % int(v), Color(0.5, 1, 0.6), 14)


func add_mana(v: float) -> void:
	Net.help(peer, "mana", v)
	FX.text_at(world.fx_layer, position + Vector2(0, -78), "마나 +%d" % maxi(1, roundi(v)), Color(0.5, 0.75, 1), 13)


func add_shield(v: float) -> void:
	Net.help(peer, "shield", v)
	FX.text_at(world.fx_layer, position + Vector2(0, -62), "보호막 %d" % int(v), Color(0.7, 0.85, 1), 13)


## 버프 (구원 무적 · 활력의 선율 · 신화 성배·세계수의 자애) → 그 사람 컴퓨터에서 켜져요. 받는 쪽: world.net_help
func give_buff(k: String, t: float, amt := 0.0) -> void:
	Net.help(peer, "b:%s:%.3f" % [k, amt], t)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.5))
	draw_circle(Vector2(0, 2), 16, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	var w := 44.0
	var y := -70.0
	draw_rect(Rect2(-w / 2, y, w, 5), Color(0, 0, 0, 0.65))
	draw_rect(Rect2(-w / 2, y, w * clampf(hp / float(stats.hp), 0, 1), 5), Color(0.4, 0.75, 1.0))
	if shield > 0:
		draw_rect(Rect2(-w / 2, y + 5, w * minf(1.0, shield / float(stats.hp)), 2), Color(0.75, 0.9, 1))
	var f := ThemeDB.fallback_font
	var label := "%s  Lv %d%s" % [nm, lv, "  (쓰러짐)" if dead else ""]
	draw_string(f, Vector2(-w * 2, y - 5), label, HORIZONTAL_ALIGNMENT_CENTER, w * 4, 12, Color(0.6, 0.85, 1))
	Buffs.draw_row(self, Vector2(0, y - 20), buffs, 16.0, f)   # 버프 아이콘
