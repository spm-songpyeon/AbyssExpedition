class_name RoomPeer
extends MultiplayerPeerExtension
## 웹판 멀티 연결: IP 대신 Claude room 으로 주고받아요 (Web 오토로드 → window.abyssNet).
## 기존 멀티 코드(@rpc)는 그대로 써요. 모두가 서로 직접 이어져요 (방장을 거치지 않아요).
## 방을 만든 사람은 번호 1, 참가자는 아무 번호나 골라요. 방장은 바뀔 수 있어요 (host_id: 소식의 h 로 알아요)

const JOIN_WAIT := 15.0                  # 이 안에 방장을 못 찾으면 실패

var _id := 1
var _host := false
var _status := MultiplayerPeer.CONNECTION_DISCONNECTED
var _in: Array = []                      # [보낸 사람, 내용]
var _target := 0
var _mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE
var _chan := 0
var _peers := {}
var _wait := 0.0
var _t0 := 0
var last_from := {}                      # 번호 → 마지막으로 받은 시각 (자리 비움 알기)
var fail_msg := ""                       # 방에 못 들어간 까닭 (브라우저가 알려 줘요)
var gaps := []                           # 놓친 메시지가 있었던 사람 번호 (Net 이 가져가요)
var host_id := 1                         # 방에 들어갈 때 찾은 방장
var evs := []                            # 연결 소식 (Net 이 가져가요): ["down"] 내가 끊김 · ["up"] 다시 붙음 · ["lost"] 못 붙음 · ["away", 번호] 남이 끊김
var wait := JOIN_WAIT                    # 방장을 기다리는 시간 (다시 들어갈 때는 더 길게)
var _hosts := {}                         # 번호 → 방장이라고 알렸는지
var reopen := false                      # 다시 들어가기: 방장이 아무도 없으면 내가 방장이 돼요
var _pend: Array = []                    # 묶는 중인 소식 [내용, 꼭 가야 하는지, 채널, 받을 사람들]
var _in_at := 0                          # 방(중계 서버)에 들어간 시각


func start(host: bool, code: String, nm: String) -> void:
	_host = host
	_id = 1 if host else randi_range(2, 1 << 30)
	_status = MultiplayerPeer.CONNECTION_CONNECTED if host else MultiplayerPeer.CONNECTION_CONNECTING
	_t0 = Time.get_ticks_msec()
	Web.peer = self
	Web.join(code, _id, nm)
	Web.set_host(host)


## Web 이 넘겨주는 일
func feed(e: Dictionary) -> void:
	match str(e.get("t", "")):
		"pkt":
			_in.append([int(e.get("f", 0)), Marshalls.base64_to_raw(str(e.get("d", "")))])
			last_from[int(e.get("f", 0))] = Time.get_ticks_msec()
		"gap":
			gaps.append(int(e.get("f", 0)))
		"peer":
			var id := int(e.get("id", 0))
			if bool(e.get("on", false)):
				if _peers.has(id):
					return
				_peers[id] = true
				_hosts[id] = int(e.get("h", 1 if id == 1 else 0)) == 1
				if not _host and _status == MultiplayerPeer.CONNECTION_CONNECTING:
					_seek()
				elif _status == MultiplayerPeer.CONNECTION_CONNECTED:
					peer_connected.emit(id)
			elif _peers.has(id):
				_peers.erase(id)
				_hosts.erase(id)
				peer_disconnected.emit(id)   # 방장이 나가도 방은 그대로예요: 다른 사람이 이어받아요 (Net)
		"host":
			_hosts[int(e.get("id", 0))] = int(e.get("h", 0)) == 1
			if not _host and _status == MultiplayerPeer.CONNECTION_CONNECTING:
				_seek()
		"down", "up", "lost":
			evs.append([str(e.t)])
		"away":
			evs.append(["away", int(e.get("id", 0))])
		"joined":
			_in_at = Time.get_ticks_msec()
		"joinfail":
			fail_msg = str(e.get("m", ""))
			_status = MultiplayerPeer.CONNECTION_DISCONNECTED


## 들어가는 중: 방장을 찾았으면 이어진 것으로. 먼저 본 다른 참가자들까지 한꺼번에 알려요
## (방장보다 먼저 보인 사람을 빠뜨리면 그 사람과 서로 안 보였어요)
func _seek() -> void:
	for id in _peers:
		if _hosts.get(id, false) or (id == 1 and Time.get_ticks_msec() - _t0 > 4000 and not _hosts.values().has(true)):
			host_id = id
			_status = MultiplayerPeer.CONNECTION_CONNECTED
			for pid in _peers.keys():
				peer_connected.emit(pid)
			return


func _poll() -> void:
	_out()
	if _status == MultiplayerPeer.CONNECTION_CONNECTING:
		if (Time.get_ticks_msec() - _t0) / 1000.0 > wait:
			_close()
		else:
			_seek()
			if _status == MultiplayerPeer.CONNECTION_CONNECTING and reopen and _in_at > 0:
				var n := 0   # 같이 기다리는 사람이 있으면 번호가 작은 사람부터 (5초씩)
				for id in _peers:
					if id < _id:
						n += 1
				if Time.get_ticks_msec() - _in_at > (6000 if _peers.is_empty() else 18000 + n * 5000):
					host_id = _id
					_status = MultiplayerPeer.CONNECTION_CONNECTED
					for pid in _peers.keys():
						peer_connected.emit(pid)


func _get_available_packet_count() -> int:
	return _in.size()


func _get_packet_script() -> PackedByteArray:
	if _in.is_empty():
		return PackedByteArray()
	return _in.pop_front()[1]


func _get_packet_peer() -> int:
	return int(_in[0][0]) if not _in.is_empty() else 0


func _get_packet_channel() -> int:
	return 0


func _get_packet_mode() -> MultiplayerPeer.TransferMode:
	return MultiplayerPeer.TRANSFER_MODE_RELIABLE


func _put_packet_script(p_buffer: PackedByteArray) -> Error:
	if _status != MultiplayerPeer.CONNECTION_CONNECTED:
		return ERR_UNCONFIGURED
	# 엔진은 모두에게 보내는 것도 한 사람씩 똑같은 내용을 잇달아 넘겨줘요. 그대로 실으면 사람 수만큼 부풀어서
	# (6명이면 5배) 자리가 모자라 소식이 몇 초씩 밀려요 → 모두에게 가는 똑같은 것은 '모두(0)'로 한 번만 보내요
	var rel := _mode == MultiplayerPeer.TRANSFER_MODE_RELIABLE
	if _pend.is_empty() or _pend[1] != rel or _pend[2] != _chan or _pend[3].has(_target) or _pend[0] != p_buffer:
		_out()
		_pend = [p_buffer, rel, _chan, {}]
	_pend[3][_target] = true
	if _pend[3].size() >= _peers.size():
		_out()
	return OK


## 묶던 소식을 내보내요: 방의 모두가 받을 것이면 한 번, 아니면 받을 사람마다
func _out() -> void:
	if _pend.is_empty():
		return
	var q := _pend
	_pend = []
	if q[3].size() > 1 and q[3].size() == _peers.size() and _peers.keys().all(func(id): return q[3].has(id)):
		Web.send(0, q[1], q[0], q[2])
	else:
		for id in q[3]:
			Web.send(id, q[1], q[0], q[2])


func _get_max_packet_size() -> int:
	return 60000


func _set_target_peer(p_peer: int) -> void:
	_target = p_peer


func _set_transfer_mode(p_mode: MultiplayerPeer.TransferMode) -> void:
	_mode = p_mode


func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
	return _mode


func _set_transfer_channel(p_channel: int) -> void:
	_chan = p_channel


func _get_transfer_channel() -> int:
	return _chan


func _is_server() -> bool:
	return _host


func _get_unique_id() -> int:
	return _id


func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
	return _status


func _is_server_relay_supported() -> bool:
	return false


func _set_refuse_new_connections(_p_enable: bool) -> void:
	pass


func _is_refusing_new_connections() -> bool:
	return false


func _disconnect_peer(p_peer: int, _p_force: bool) -> void:
	if _peers.has(p_peer):
		_peers.erase(p_peer)
		peer_disconnected.emit(p_peer)


func _close() -> void:
	_out()
	_status = MultiplayerPeer.CONNECTION_DISCONNECTED
	_in.clear()
	_peers.clear()
	if Web.peer == self:
		Web.peer = null
	Web.leave()
