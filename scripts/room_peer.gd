class_name RoomPeer
extends MultiplayerPeerExtension
## 웹판 멀티 연결: IP 대신 Claude room 으로 주고받아요 (Web 오토로드 → window.abyssNet).
## 기존 멀티 코드(@rpc)는 그대로 써요. 모두가 서로 직접 이어져요 (방장을 거치지 않아요).
## 방장은 번호 1, 참가자는 아무 번호나 골라요.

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


func start(host: bool, code: String, nm: String) -> void:
	_host = host
	_id = 1 if host else randi_range(2, 1 << 30)
	_status = MultiplayerPeer.CONNECTION_CONNECTED if host else MultiplayerPeer.CONNECTION_CONNECTING
	_t0 = Time.get_ticks_msec()
	Web.peer = self
	Web.join(code, _id, nm)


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
				if not _host and id == 1 and _status == MultiplayerPeer.CONNECTION_CONNECTING:
					# 방장을 찾았어요: 먼저 본 다른 참가자들까지 한꺼번에 알려요
					# (방장보다 먼저 보인 사람을 빠뜨리면 그 사람과 서로 안 보였어요)
					_status = MultiplayerPeer.CONNECTION_CONNECTED
					for pid in _peers:
						peer_connected.emit(pid)
				elif _status == MultiplayerPeer.CONNECTION_CONNECTED:
					peer_connected.emit(id)
			elif _peers.has(id):
				_peers.erase(id)
				peer_disconnected.emit(id)
				if not _host and id == 1:
					_close()
		"joinfail":
			fail_msg = str(e.get("m", ""))
			_status = MultiplayerPeer.CONNECTION_DISCONNECTED


func _poll() -> void:
	if _status == MultiplayerPeer.CONNECTION_CONNECTING:
		if (Time.get_ticks_msec() - _t0) / 1000.0 > JOIN_WAIT:
			_close()
		elif _peers.has(1):
			_status = MultiplayerPeer.CONNECTION_CONNECTED
			for id in _peers:
				peer_connected.emit(id)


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
	Web.send(_target, _mode == MultiplayerPeer.TRANSFER_MODE_RELIABLE, p_buffer, _chan)
	return OK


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
	_status = MultiplayerPeer.CONNECTION_DISCONNECTED
	_in.clear()
	_peers.clear()
	if Web.peer == self:
		Web.peer = null
	Web.leave()
