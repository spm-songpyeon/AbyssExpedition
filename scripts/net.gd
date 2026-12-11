extends Node
## 멀티플레이 (IP 직접 연결, 최대 4명) — 오토로드 Net
##
## 나누는 일:
## - 내 캐릭터(이동·스킬·아이템·증강·상점)는 각자 자기 컴퓨터가 계산해요. 지금 싱글 코드를 그대로 써요.
## - 몬스터는 방장 컴퓨터만 움직여요. 다른 사람 화면의 몬스터는 방장이 보내 주는 위치를 따라가는 '그림자'예요.
##   그림자를 때리면 피해 숫자는 바로 보이고, 실제 체력 깎기는 방장에게 보내요.
## - 맵은 같은 씨앗(seed)으로 모두가 똑같이 만들어요. 처음 생기는 몬스터도 같은 순서라 번호가 같아요.
## - 다른 사람 캐릭터는 Ghost(그림자)로 보여요: 위치·방향·체력·공격 모션·소환수.
## - 스킬 효과(FX)와 투사체는 '그림만' 다른 사람에게 보내요 (피해는 위 규칙대로).

signal roster_changed
signal chat_msg(text: String)
signal net_error(text: String)

const PORT := 24680
const MAXP := 4

var online := false
var is_host := false
var me := 1
var _pet_buf: Dictionary = {}       # 방장: 소환수 그림자가 받은 피해를 잠깐 모아요 (사람 → {"번호|마법|몬스터": 피해})
var _pet_t := 0.0
var my_name := "원정대장"
var roster: Dictionary = {}          # 피어 id → {n 이름, h 영웅, b 빌드, r 준비}
var opts := {"ep": 0, "diff": 0}
var mute := 0                        # 받은 메시지를 처리하는 중이면 다시 보내지 않아요
var _send_t := 0.0
var _snap_t := 0.0
var last_error := ""                 # 메인 화면으로 돌아왔을 때 보여 줄 말


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_gone)


# ------------------------------------------------------------------ 연결
func host(nm: String) -> String:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, MAXP - 1)
	if err != OK:
		return "방을 만들 수 없어요 (포트 %d 가 이미 쓰이는 중일 수 있어요)" % PORT
	multiplayer.multiplayer_peer = peer
	online = true
	is_host = true
	me = 1
	my_name = nm
	roster = {1: {"n": nm, "h": "glad", "b": "", "r": false}}
	roster_changed.emit()
	return ""


func join(ip: String, port: int, nm: String) -> String:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		return "접속할 수 없어요 (IP를 확인해 주세요)"
	multiplayer.multiplayer_peer = peer
	online = true
	is_host = false
	my_name = nm
	return ""


func leave() -> void:
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	online = false
	is_host = false
	me = 1
	roster = {}


func _on_connected() -> void:
	me = multiplayer.get_unique_id()
	_hello.rpc_id(1, my_name)


func _on_failed() -> void:
	leave()
	net_error.emit("접속에 실패했어요. IP·포트와 방장의 방화벽을 확인해 주세요.")


func _on_server_gone() -> void:
	leave()
	last_error = "방장과 연결이 끊겼어요."
	net_error.emit(last_error)
	var tr := get_tree()
	tr.paused = false
	if tr.current_scene and tr.current_scene.scene_file_path != "res://scenes/menu.tscn":
		tr.change_scene_to_file("res://scenes/menu.tscn")


func _on_peer_connected(_id: int) -> void:
	pass


func _on_peer_disconnected(id: int) -> void:
	var nm := str(roster.get(id, {}).get("n", "누군가"))
	if is_host:
		roster.erase(id)
		_push_roster()
	_chat_local("— %s 님이 나갔어요" % nm)
	var w := world()
	if w:
		w.net_peer_left(id)


@rpc("any_peer", "reliable")
func _hello(nm: String) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if _started():
		_kick.rpc_id(id, "이미 원정이 시작된 방이에요.")
		return
	if roster.size() >= MAXP:
		_kick.rpc_id(id, "방이 꽉 찼어요 (최대 %d명)." % MAXP)
		return
	roster[id] = {"n": nm, "h": "glad", "b": "", "r": false}
	_push_roster()
	_chat_all("— %s 님이 들어왔어요" % nm)


@rpc("authority", "reliable")
func _kick(why: String) -> void:
	leave()
	net_error.emit(why)


func _started() -> bool:
	return get_tree().current_scene != null and get_tree().current_scene.scene_file_path == "res://scenes/world.tscn"


func _push_roster() -> void:
	_roster.rpc(roster, opts)
	roster_changed.emit()


@rpc("authority", "reliable")
func _roster(r: Dictionary, o: Dictionary) -> void:
	roster = r
	opts = o
	roster_changed.emit()


## 내 영웅·빌드·준비 상태 바꾸기
func set_pick(h: String, b: String, ready: bool) -> void:
	if is_host:
		roster[1] = {"n": my_name, "h": h, "b": b, "r": ready}
		_push_roster()
	else:
		_pick.rpc_id(1, h, b, ready)


@rpc("any_peer", "reliable")
func _pick(h: String, b: String, ready: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if is_host and roster.has(id):
		roster[id] = {"n": roster[id].n, "h": h, "b": b, "r": ready}
		_push_roster()


func set_opts(ep: int, diff: int) -> void:
	if is_host:
		opts = {"ep": ep, "diff": diff}
		_push_roster()


func all_ready() -> bool:
	for id in roster:
		if id != 1 and not roster[id].r:
			return false
	return roster.size() >= 1


# ------------------------------------------------------------------ 채팅
func say(t: String) -> void:
	if t.strip_edges() == "":
		return
	_chat.rpc("%s: %s" % [my_name, t.strip_edges()])
	_chat_local("%s: %s" % [my_name, t.strip_edges()])


func _chat_all(t: String) -> void:
	_chat.rpc(t)
	_chat_local(t)


@rpc("any_peer", "reliable")
func _chat(t: String) -> void:
	_chat_local(t)


func _chat_local(t: String) -> void:
	chat_msg.emit(t)
	var w := world()
	if w:
		w.log_msg(t, Color(0.75, 0.9, 1))


# ------------------------------------------------------------------ 원정 시작
@rpc("authority", "reliable")
func _start(seed_v: int, o: Dictionary) -> void:
	_begin(seed_v, o)


func _begin(seed_v: int, o: Dictionary) -> void:
	var mine: Dictionary = roster.get(me, {"h": "glad", "b": ""})
	Game.new_run(str(mine.h), int(o.diff), int(o.ep), str(mine.b))
	Game.run_seed = seed_v
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/world.tscn")


## 방장: 씨앗을 정해서 모두에게 보내고 나도 출발
func host_start() -> void:
	if not is_host:
		return
	var s := randi() % 2000000000 + 1
	_start.rpc(s, opts)
	_begin(s, opts)


# ------------------------------------------------------------------ 게임 안
func world() -> Node:
	var cs := get_tree().current_scene
	if cs and cs.has_method("net_pstate"):
		return cs
	return null


func send_ok() -> bool:
	return online and mute == 0


## 장면 열쇠: 같은 장면(같은 마을·같은 막)끼리만 메시지를 적용해요
func scene_key(w: Node) -> String:
	return ("t%d" if w.in_town else "a%d") % w.act_i


func _physics_process(dt: float) -> void:
	if not online:
		return
	var w := world()
	if w == null or w.player == null:
		return
	_pet_t -= dt
	if _pet_t <= 0 and not _pet_buf.is_empty():
		_pet_t = 0.1
		_pet_flush()
	_send_t -= dt
	if _send_t <= 0:
		_send_t = 0.05
		_pstate.rpc(scene_key(w), w.net_my_state())
	if is_host and not w.in_town:
		_snap_t -= dt
		if _snap_t <= 0:
			_snap_t = 0.05
			_esnap.rpc(scene_key(w), w.net_enemy_snap())


@rpc("any_peer", "unreliable_ordered")
func _pstate(key: String, d: Array) -> void:
	var w := world()
	if w and scene_key(w) == key:
		w.net_pstate(multiplayer.get_remote_sender_id(), d)
	elif w:
		w.net_peer_away(multiplayer.get_remote_sender_id())


@rpc("authority", "unreliable_ordered")
func _esnap(key: String, d: PackedFloat32Array) -> void:
	var w := world()
	if w and scene_key(w) == key:
		w.net_esnap(d)


## 공격·스킬 모션
func anim(kind: int, v: float) -> void:
	if send_ok() and world():
		_anim.rpc(scene_key(world()), kind, v)


@rpc("any_peer", "reliable")
func _anim(key: String, kind: int, v: float) -> void:
	var w := world()
	if w and scene_key(w) == key:
		w.net_anim(multiplayer.get_remote_sender_id(), kind, v)


## 효과 그림 (FX.ring 등) — 피해 숫자(text_at)는 보내지 않아요
func fx(fn: String, args: Array) -> void:
	var w := world()
	if send_ok() and w:
		_fx.rpc(scene_key(w), fn, args)


@rpc("any_peer", "unreliable")
func _fx(key: String, fn: String, args: Array) -> void:
	var w := world()
	if w == null or scene_key(w) != key:
		return
	mute += 1
	var L: Node = w.fx_layer
	match fn:
		"ring": FX.ring(L, args[0], args[1], args[2], args[3])
		"burst": FX.burst(L, args[0], args[1], args[2], args[3])
		"slash": FX.slash(L, args[0], args[1], args[2], args[3])
		"line": FX.line(L, args[0], args[1], args[2], args[3], args[4], args[5])
		"beam": FX.beam(L, args[0], args[1], args[2])
	mute -= 1


## 투사체 그림
func proj(p: Projectile) -> void:
	var w := world()
	if send_ok() and w:
		_proj.rpc(scene_key(w), [p.position, p.vel, p.spr, p.col, p.radius, p.scale_k, p.max_dist, p.from_player])


@rpc("any_peer", "unreliable")
func _proj(key: String, a: Array) -> void:
	var w := world()
	if w == null or scene_key(w) != key:
		return
	mute += 1
	var pr := Projectile.new()
	pr.world = w
	pr.visual = true
	pr.position = a[0]
	pr.vel = a[1]
	pr.spr = a[2]
	pr.col = a[3]
	pr.radius = a[4]
	pr.scale_k = a[5]
	pr.max_dist = a[6]
	pr.from_player = a[7]
	w.proj_layer.add_child(pr)
	mute -= 1


## 장판 그림 (따라다니는 대상: 나 = "p", 몬스터 = 번호)
func zone(z: Zone) -> void:
	var w := world()
	if not send_ok() or w == null or not is_instance_valid(z):
		return
	var fw := ""
	if z.follow == w.player:
		fw = "p"
	elif z.follow is Enemy:
		fw = "e%d" % z.follow.nid
	_zone.rpc(scene_key(w), [z.position, z.r, z.life - z._t, z.col, fw])


@rpc("any_peer", "unreliable")
func _zone(key: String, a: Array) -> void:
	var w := world()
	if w == null or scene_key(w) != key:
		return
	var z := Zone.new()
	z.world = w
	z.visual = true
	z.position = a[0]
	z.r = a[1]
	z.life = a[2]
	z.col = a[3]
	var fw: String = a[4]
	if fw == "p":
		z.follow = w.others.get(multiplayer.get_remote_sender_id())
	elif fw.begins_with("e"):
		z.follow = w.eid.get(int(fw.substr(1)))
	w.fx_layer.add_child(z)


## 그림자 몬스터를 때림 → 방장에게 피해 보내기
func edmg(nid: int, d: float) -> void:
	if online and not is_host:
		_edmg.rpc_id(1, nid, d)


@rpc("any_peer", "reliable")
func _edmg(nid: int, d: float) -> void:
	var w := world()
	if w and is_host:
		w.net_edmg(nid, d, multiplayer.get_remote_sender_id())


## 그림자 몬스터에 건 상태 (기절·둔화·표식·도발 …) → 방장에게
func estat(nid: int, st: Dictionary) -> void:
	if online and not is_host:
		_estat.rpc_id(1, nid, st)


@rpc("any_peer", "reliable")
func _estat(nid: int, st: Dictionary) -> void:
	var w := world()
	if w and is_host:
		w.net_estat(nid, st, multiplayer.get_remote_sender_id())


## 방장: 몬스터가 죽음 / 새로 생김
func edie(w: Node, nid: int) -> void:
	if online and is_host:
		_edie.rpc(scene_key(w), nid)


@rpc("authority", "reliable")
func _edie(key: String, nid: int) -> void:
	var w := world()
	if w and scene_key(w) == key:
		mute += 1
		w.net_edie(nid)
		mute -= 1


func espawn(w: Node, e: Enemy) -> void:
	if online and is_host and is_instance_valid(e):
		_espawn.rpc(scene_key(w), e.nid, e.key, e.position, e.xp, e.gold, e.elite)


@rpc("authority", "reliable")
func _espawn(key: String, nid: int, k: String, pos: Vector2, xp: float, gold: float, el: Array) -> void:
	var w := world()
	if w and scene_key(w) == key:
		w.net_espawn(nid, k, pos, xp, gold, el)


## 방장의 몬스터가 다른 사람 캐릭터를 때림 → 그 사람에게
func hurt(peer: int, raw: float, magic: bool, src_nid: int) -> void:
	if online:
		_hurt.rpc_id(peer, raw, magic, src_nid)


@rpc("authority", "reliable")
func _hurt(raw: float, magic: bool, src_nid: int) -> void:
	var w := world()
	if w:
		w.net_hurt(raw, magic, src_nid)


## 방장: 다른 사람 소환수 그림자가 맞음 → 0.1초씩 모아서 주인에게 한 번에 보내요 (렉 줄이기)
func pet_hurt(peer: int, sid: int, raw: float, magic: bool, src_nid: int) -> void:
	if not online:
		return
	if not _pet_buf.has(peer):
		_pet_buf[peer] = {}
	var b: Dictionary = _pet_buf[peer]
	var k := "%d|%d|%d" % [sid, int(magic), src_nid]
	b[k] = float(b.get(k, 0.0)) + raw


func _pet_flush() -> void:
	for peer in _pet_buf:
		var list: Array = []
		for k in _pet_buf[peer]:
			var p: PackedStringArray = str(k).split("|")
			list.append([int(p[0]), p[1] == "1", int(p[2]), float(_pet_buf[peer][k])])
		if peer in multiplayer.get_peers():
			_pet_hurt.rpc_id(peer, list)
	_pet_buf.clear()


@rpc("authority", "reliable")
func _pet_hurt(list: Array) -> void:
	var w := world()
	if w:
		w.net_pet_hurt(list)


## 다른 사람에게 회복·보호막 (성직자·성기사·바드)
func help(peer: int, kind: String, v: float) -> void:
	if online:
		_help.rpc_id(peer, kind, v)


@rpc("any_peer", "reliable")
func _help(kind: String, v: float) -> void:
	var w := world()
	if w:
		w.net_help(kind, v, multiplayer.get_remote_sender_id())


## 방장이 포털에 들어감 → 모두 함께 이동
func portal(w: Node) -> void:
	if online and is_host:
		_portal.rpc(scene_key(w))


@rpc("authority", "reliable")
func _portal(key: String) -> void:
	var w := world()
	if w and scene_key(w) == key:
		w.net_portal()


## 일시정지: 멀티에서는 게임을 멈추지 않아요 (다른 사람은 계속 움직여요)
func pause(tree: SceneTree, v: bool) -> void:
	tree.paused = v and not online


## 장면 안 사건 (모닥불·상자·경고 장판·상태 이상·얼음 감옥 …): peer 0 이면 모두에게, 아니면 그 사람에게만
## 받는 쪽은 world.net_wev(kind, args, 보낸 사람) — 받아서 처리하는 동안은 다시 보내지 않아요 (mute)
func wev(kind: String, args: Array, peer := 0) -> void:
	var w := world()
	if not send_ok() or w == null:
		return
	if peer == 0:
		_wev.rpc(scene_key(w), kind, args)
	elif peer != me:
		_wev.rpc_id(peer, scene_key(w), kind, args)


@rpc("any_peer", "reliable")
func _wev(key: String, kind: String, args: Array) -> void:
	var w := world()
	if w and scene_key(w) == key:
		mute += 1
		w.net_wev(kind, args, multiplayer.get_remote_sender_id())
		mute -= 1
