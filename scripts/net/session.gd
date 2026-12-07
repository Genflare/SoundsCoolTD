extends Node

signal changed
signal enemy_update(kind: String, payload: Dictionary)
signal effects(payload: Dictionary)
signal notice(message: String)

const PROTOCOL := 7
const DEFAULT_PORT := 7000
const MAX_PLAYERS := 8
const SNAPSHOT_INTERVAL := 0.1
const ROWS_PER_PACKET := 24
const RECONNECT_WINDOW_MS := 25000
const RECONNECT_INTERVAL_MS := 1000
const RECONNECT_ATTEMPT := 4.0

var catalog := CoolCatalog.new()
var page := "menu"
var mode := ""
var endpoint := ""
var status := ""
var lobby: Array = []
var match_state := {}
var settings := {}
var match_key := ""
var remote_enemies := {}
var local_peer := 1
var simulation: CoolMatch
var speed_multiplier := 1
var saved_reconnect := {}

var _rng := RandomNumberGenerator.new()
var _seed := 0
var _connection_timer := 0.0
var _snapshot_time := 0.0
var _snapshot_seq := 0
var _outbox: Array = []
var _fx_outbox: Array = []
var _dirty := false
var _published_paths: Array = []
var _command_seq := 0
var _command_seen := {}
var _pending := {}
var _closing := false
var _ending_session := false
var _lobby_dirty := false
var _data_ok := false
var _lobby_tickets := {}
var _seat_tickets := {}
var _guest_address := ""
var _guest_port := 0
var _guest_token := ""
var _attempt_ticket := {}
var _reconnect_deadline := 0
var _retry_at := 0

func _ready() -> void:
	if multiplayer is SceneMultiplayer:
		multiplayer.server_relay = false
	saved_reconnect = CoolReconnectTicket.read()
	_data_ok = catalog.load_all()
	if not _data_ok:
		status = "Content failed validation. See the Godot output."
		for error: String in catalog.errors:
			push_error(error)
	multiplayer.peer_connected.connect(_peer_connected)
	multiplayer.peer_disconnected.connect(_peer_disconnected)
	multiplayer.connected_to_server.connect(_client_connected)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_server_disconnected)

func solo() -> void:
	if not _data_ok:
		return
	_close()
	mode = "solo"
	_create_lobby()

func host(port: int) -> void:
	if not _data_ok or not _valid_port(port):
		return
	_close()
	var network := ENetMultiplayerPeer.new()
	network.set_bind_ip("0.0.0.0")
	var error := network.create_server(port, MAX_PLAYERS - 1, 3)
	if error != OK:
		_tell("Could not bind UDP port %d. Choose another port." % port)
		return
	multiplayer.multiplayer_peer = network
	mode = "host"
	var addresses := PackedStringArray(["127.0.0.1:%d" % port])
	for address in IP.get_local_addresses():
		if address.is_valid_ip_address() and "." in address and not address.begins_with("127.") and not address.begins_with("169.254."):
			addresses.append("%s:%d" % [address, port])
	endpoint = "  ·  ".join(addresses)
	_create_lobby()

func join(address: String, port: int) -> void:
	if not _data_ok or not _valid_port(port):
		return
	address = address.strip_edges()
	if not address.is_valid_ip_address() or ":" in address:
		_tell("Enter an IPv4 address such as 127.0.0.1.")
		return
	var remembered := saved_reconnect.duplicate() if _saved_endpoint(address, port) else {}
	_close()
	_set_guest_endpoint(address, port)
	_attempt_ticket = remembered
	page = "connecting"
	status = "Joining %s" % endpoint
	if not _connect_guest(7.0):
		menu("Could not open a connection to %s." % endpoint)
		return
	changed.emit()

func reconnect_last() -> void:
	if _data_ok and not saved_reconnect.is_empty():
		_begin_reconnect()

func _saved_endpoint(address: String, port: int) -> bool:
	return saved_reconnect.get("address", "") == address and saved_reconnect.get("port", 0) == port

func _set_guest_endpoint(address: String, port: int) -> void:
	_guest_address = address
	_guest_port = port
	mode = "guest"
	endpoint = "%s:%d" % [address, port]

func _connect_guest(timeout: float) -> bool:
	var network := ENetMultiplayerPeer.new()
	if network.create_client(_guest_address, _guest_port, 3) != OK:
		return false
	multiplayer.multiplayer_peer = network
	_connection_timer = timeout
	return true

func _begin_reconnect() -> void:
	var ticket := saved_reconnect.duplicate()
	_close()
	_attempt_ticket = ticket
	_set_guest_endpoint(ticket.address, ticket.port)
	page = "reconnecting"
	status = "Trying to recover your seat at %s. The match keeps running." % endpoint
	_reconnect_deadline = Time.get_ticks_msec() + RECONNECT_WINDOW_MS
	_retry_at = Time.get_ticks_msec()
	changed.emit()

func _retry_reconnect() -> void:
	_close_transport()
	_connection_timer = 0.0
	_retry_at = Time.get_ticks_msec() + RECONNECT_INTERVAL_MS

func _poll_reconnect() -> void:
	if page != "reconnecting":
		return
	var now := Time.get_ticks_msec()
	if now >= _reconnect_deadline:
		menu("Reconnect timed out. You can retry from the menu while the host's match is open.")
	elif _retry_at != 0 and now >= _retry_at:
		_retry_at = 0
		if not _connect_guest(RECONNECT_ATTEMPT):
			_retry_reconnect()

func _remember_match() -> void:
	if not CoolReconnectTicket.valid_token(_guest_token):
		return
	saved_reconnect = {"address": _guest_address, "port": _guest_port, "key": match_key, "token": _guest_token}
	CoolReconnectTicket.write(saved_reconnect)

func _forget_match() -> void:
	saved_reconnect = {}
	CoolReconnectTicket.clear()

func _valid_port(port: int) -> bool:
	if port >= 1024 and port <= 65535:
		return true
	_tell("Enter a UDP port from 1024 to 65535.")
	return false

func menu(message := "") -> void:
	if _ending_session:
		return
	if mode == "host" and multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		var peers := _admitted_peers()
		if not peers.is_empty():
			_ending_session = true
			multiplayer.multiplayer_peer.refuse_new_connections = true
			for peer_id in peers:
				_host_ended.rpc_id(peer_id)
			multiplayer.multiplayer_peer.host.flush()
			await get_tree().create_timer(0.25).timeout
			_ending_session = false
	_close()
	status = message
	changed.emit()

func _close_transport() -> void:
	_closing = true
	if multiplayer.has_multiplayer_peer():
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_closing = false

func _close() -> void:
	_close_transport()
	mode = ""
	page = "menu"
	status = ""
	endpoint = ""
	lobby.clear()
	settings.clear()
	local_peer = 1
	_connection_timer = 0.0
	_pending.clear()
	_lobby_tickets.clear()
	_seat_tickets.clear()
	_attempt_ticket.clear()
	_guest_address = ""
	_guest_port = 0
	_guest_token = ""
	_reconnect_deadline = 0
	_retry_at = 0
	_lobby_dirty = false
	_command_seen.clear()
	_reset_match()

func _reset_match() -> void:
	simulation = null
	match_key = ""
	match_state = {}
	remote_enemies.clear()
	_outbox.clear()
	_fx_outbox.clear()
	_snapshot_seq = 0
	_published_paths = []
	_snapshot_time = 0.0
	_dirty = false

func _create_lobby() -> void:
	_rng.randomize()
	_seed = _rng.seed
	lobby = [_seat(1)]
	settings = {
		"hp": catalog.balance.hp_multiplier, "lives": 0,
		"campaign": catalog.balance.default_campaign, "early_start": mode == "host"
	}
	page = "lobby"
	_broadcast_lobby()

func _seat(peer_id: int) -> Dictionary:
	return {"peer": peer_id, "faction": "", "ready": false, "random": false, "connected": true}

func seat_index() -> int:
	var list: Array = match_state.get("seats", lobby)
	for index in list.size():
		if list[index].peer == local_peer:
			return index
	return -1

func can_start() -> bool:
	var minimum := 1 if mode == "solo" else 2
	if lobby.size() < minimum:
		return false
	return lobby.all(func(seat: Dictionary) -> bool: return seat.ready)

func submit(action: String, args := {}) -> void:
	if _ending_session:
		return
	status = ""
	if mode == "guest" and page in ["lobby", "arena"]:
		_command_seq += 1
		_request.rpc_id(1, match_key, _command_seq, action, args)
	elif mode in ["solo", "host"]:
		_route_command(1, action, args)

func _route_command(peer_id: int, action: String, args: Dictionary) -> void:
	var reply := ""
	if page == "lobby":
		reply = _lobby_command(peer_id, action, args)
	elif page == "arena":
		if action == "play_again" and peer_id == 1 and simulation.phase == CoolMatch.RESULT:
			_play_again()
			return
		var seat := -1
		for index in simulation.seats.size():
			if simulation.seats[index].peer == peer_id:
				seat = index
				break
		reply = simulation.command(seat, action, args)
		if reply.is_empty():
			_publish()
	if reply.is_empty():
		return
	if peer_id == 1:
		_tell(reply)
	else:
		_receive_notice.rpc_id(peer_id, reply)

func _lobby_command(peer_id: int, action: String, args: Dictionary) -> String:
	var seat := {}
	for row: Dictionary in lobby:
		if row.peer == peer_id:
			seat = row
			break
	if seat.is_empty():
		return "Your seat is unavailable."
	if action == "settings":
		if peer_id != 1:
			return "Only the host can change match options."
		var option: Variant = args.get("option")
		var value: Variant = args.get("value")
		if option == "hp":
			if not catalog.balance.difficulty_options.any(func(p: Dictionary) -> bool: return p.health == value):
				return "Unknown health preset."
			settings.hp = value
		elif option == "lives":
			if value != 0 and value not in catalog.balance.lives_options:
				return "Unknown lives preset."
			settings.lives = value
		elif option == "campaign":
			if value is not String or not catalog.campaigns.has(value):
				return "Unknown campaign."
			settings.campaign = value
		elif option == "early_start":
			if value is not bool:
				return "Unknown wave timer option."
			settings.early_start = value
		else:
			return "Unknown match option."
		for row: Dictionary in lobby:
			row.ready = false
		_broadcast_lobby()
		return ""
	if action == "start_match":
		if peer_id != 1 or not can_start():
			return "All connected players must be ready."
		_start_match()
		return ""
	if action == "select_faction":
		if seat.ready:
			return "Unready to change your manual selection."
		if seat.random:
			return "This seat's random draw is locked for the match."
		var choice: Variant = args.get("id")
		if choice == "random":
			seat.faction = ""
			seat.random = true
		elif choice is String and catalog.active_factions.has(choice):
			seat.faction = choice
		else:
			return "Choose an available builder."
	elif action == "ready":
		if seat.faction.is_empty() and not seat.random:
			return "Pick a builder first."
		seat.ready = not seat.ready
	else:
		return "This command is unavailable in the lobby."
	_broadcast_lobby()
	return ""

func _start_match() -> void:
	_seat_tickets.clear()
	if mode == "host":
		for seat in range(1, lobby.size()):
			var token: String = _lobby_tickets[lobby[seat].peer]
			_seat_tickets[token] = seat
	_reset_match()
	var roster := lobby.duplicate(true)
	var picks := catalog.active_factions
	for seat: Dictionary in roster:
		if seat.random:
			seat.faction = picks[_rng.randi_range(0, picks.size() - 1)]
	match_key = "%d-%d-%d" % [Time.get_unix_time_from_system() * 1000.0, Time.get_ticks_usec(), _rng.randi()]
	page = "arena"
	simulation = CoolMatch.new(catalog, roster, _seed, match_key, settings)
	simulation.changed.connect(func() -> void: _dirty = true)
	simulation.enemy_event.connect(_on_enemy)
	simulation.shot.connect(_on_effect)
	_dirty = true
	_publish()

func _play_again() -> void:
	var connected: Array = lobby.filter(func(seat: Dictionary) -> bool: return seat.connected)
	_reset_match()
	_rng.randomize()
	_seed = _rng.seed
	lobby = connected.map(func(seat: Dictionary) -> Dictionary: return _seat(seat.peer))
	_seat_tickets.clear()
	_lobby_tickets.clear()
	if mode == "host":
		for row: Dictionary in lobby:
			if row.peer != 1:
				_lobby_tickets[row.peer] = CoolReconnectTicket.issue()
	page = "lobby"
	_broadcast_lobby()

func _physics_process(delta: float) -> void:
	if _ending_session:
		return
	_poll_reconnect()
	if _lobby_dirty:
		_lobby_dirty = false
		if mode == "host" and page == "lobby":
			_broadcast_lobby()
	if _connection_timer > 0.0:
		_connection_timer -= delta
		if _connection_timer <= 0.0:
			_connection_failed()
	if not _pending.is_empty():
		var now := Time.get_ticks_msec()
		for peer_id: int in _pending.keys():
			if now > _pending[peer_id]:
				_pending.erase(peer_id)
				multiplayer.multiplayer_peer.disconnect_peer(peer_id)
	if simulation == null:
		return
	for run in speed_multiplier:
		simulation.step(delta)
	_snapshot_time += delta
	if _snapshot_time < SNAPSHOT_INTERVAL:
		return
	_snapshot_time = fmod(_snapshot_time, SNAPSHOT_INTERVAL)
	_publish()
	if mode != "host" or simulation.phase != CoolMatch.WAVE:
		_fx_outbox.clear()
		return
	_snapshot_seq += 1
	var rows := simulation.position_rows()
	var peers := _admitted_peers()
	for offset in range(0, rows.size(), ROWS_PER_PACKET):
		var packet := rows.slice(offset, offset + ROWS_PER_PACKET)
		for peer_id in peers:
			_receive_positions.rpc_id(peer_id, match_key, _snapshot_seq, packet)
	for offset in range(0, _fx_outbox.size(), 5):
		var packet := _fx_outbox.slice(offset, offset + 5)
		for peer_id in peers:
			_receive_effects.rpc_id(peer_id, match_key, packet)
	_fx_outbox.clear()

func _publish() -> void:
	if not _outbox.is_empty():
		if mode == "host":
			for peer_id in _admitted_peers():
				_receive_enemies.rpc_id(peer_id, match_key, _outbox)
		_outbox.clear()
	if not _dirty:
		return
	_dirty = false
	match_state = simulation.public_state()
	if mode == "host":
		var packet := match_state.duplicate()
		if _published_paths == match_state.paths:
			packet.erase("paths")
		else:
			_published_paths = match_state.paths
		for peer_id in _admitted_peers():
			_receive_state.rpc_id(peer_id, match_key, packet)
	changed.emit()

func _on_enemy(kind: String, payload: Dictionary) -> void:
	enemy_update.emit(kind, payload)
	if mode == "host":
		if kind == "handoff" and payload.wrapped:
			payload["sequence"] = _snapshot_seq
		_outbox.append([kind, payload])

func _on_effect(payload: Dictionary) -> void:
	effects.emit(payload)
	if mode == "host" and _fx_outbox.size() < 40:
		_fx_outbox.append(payload)

func _admitted_peers() -> PackedInt32Array:
	var result := PackedInt32Array()
	var network := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if network == null:
		return result
	var live := multiplayer.get_peers()
	for row: Dictionary in lobby:
		if not row.connected or not live.has(row.peer):
			continue
		var peer := network.get_peer(row.peer)
		if peer != null and peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
			result.append(row.peer)
	return result

func _broadcast_lobby() -> void:
	if mode == "host":
		for peer_id in _admitted_peers():
			_receive_lobby.rpc_id(peer_id, lobby, settings, _lobby_tickets[peer_id])
	changed.emit()

func _tell(message: String) -> void:
	status = message
	notice.emit(message)
	changed.emit()

func _peer_connected(peer_id: int) -> void:
	if mode == "host":
		_pending[peer_id] = Time.get_ticks_msec() + 4000

func _peer_disconnected(peer_id: int) -> void:
	_pending.erase(peer_id)
	_command_seen.erase(peer_id)
	if mode != "host" or _closing or _ending_session:
		return
	for index in lobby.size():
		if lobby[index].peer != peer_id:
			continue
		if page == "lobby":
			lobby.remove_at(index)
			_lobby_tickets.erase(peer_id)
			_lobby_dirty = true
		else:
			lobby[index].connected = false
			simulation.disconnect_seat(index)
			_publish()
		break

func _client_connected() -> void:
	if mode == "guest":
		local_peer = multiplayer.get_unique_id()
		_hello.rpc_id(1, PROTOCOL, catalog.content_hash, _attempt_ticket.get("key", ""), _attempt_ticket.get("token", ""))

func _connection_failed() -> void:
	if mode != "guest":
		return
	if page == "reconnecting":
		_retry_reconnect()
	else:
		menu("Could not join. The address may be unreachable, or the lobby is full or closed.")

func _server_disconnected() -> void:
	if mode != "guest" or _closing:
		return
	if page == "reconnecting":
		_retry_reconnect()
	elif page == "arena" and _saved_endpoint(_guest_address, _guest_port):
		_begin_reconnect()
	else:
		menu("The host ended the session.")

func _reject(peer_id: int, reason: String, retryable := false) -> void:
	_receive_rejection.rpc_id(peer_id, reason, retryable)
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		var connected: ENetPacketPeer = multiplayer.multiplayer_peer.get_peer(peer_id)
		if connected != null:
			connected.peer_disconnect_later()

@rpc("any_peer", "call_remote", "reliable", 0)
func _hello(protocol: int, content_hash: String, requested_match: String, token: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if mode != "host" or _ending_session or not _pending.has(sender):
		return
	_pending.erase(sender)
	if protocol != PROTOCOL or content_hash != catalog.content_hash:
		_reject(sender, "Version mismatch. Use the host's build and balance data.")
	elif page == "arena":
		_resume_guest(sender, requested_match, token)
	elif page != "lobby" or lobby.size() >= MAX_PLAYERS:
		_reject(sender, "This lobby is full or closed.")
	else:
		lobby.append(_seat(sender))
		_lobby_tickets[sender] = CoolReconnectTicket.issue()
		_broadcast_lobby()

func _resume_guest(sender: int, requested_match: String, token: String) -> void:
	if requested_match != match_key or not CoolReconnectTicket.valid_token(token) or not _seat_tickets.has(token):
		_reject(sender, "The match is in progress. Only its players can reconnect.")
		return
	var seat: int = _seat_tickets[token]
	var row: Dictionary = lobby[seat]
	if row.connected:
		_reject(sender, "Your seat is still connected. Trying again.", true)
		return
	_publish()
	row.peer = sender
	row.connected = true
	simulation.reconnect_seat(seat, sender)
	var active := []
	for enemy: Dictionary in simulation.enemies.values():
		active.append(simulation.enemy_view(enemy))
	_receive_resumed.rpc_id(sender, match_key, simulation.public_state(), active, _snapshot_seq)
	_publish()

@rpc("any_peer", "call_remote", "reliable", 0)
func _request(key: String, serial: int, action: String, args: Dictionary) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if mode != "host" or _ending_session or key != match_key or serial <= int(_command_seen.get(sender, 0)):
		return
	if not lobby.any(func(seat: Dictionary) -> bool: return seat.peer == sender and seat.connected):
		return
	_command_seen[sender] = serial
	_route_command(sender, action, args)

@rpc("authority", "call_remote", "reliable", 0)
func _receive_rejection(message: String, retryable: bool) -> void:
	if mode != "guest":
		return
	if page == "reconnecting" and retryable:
		status = message
		_retry_reconnect()
		changed.emit()
	else:
		menu(message)

@rpc("authority", "call_remote", "reliable", 0)
func _host_ended() -> void:
	if mode == "guest":
		if _saved_endpoint(_guest_address, _guest_port):
			_forget_match()
		menu("The host ended the session.")

@rpc("authority", "call_remote", "reliable", 0)
func _receive_notice(message: String) -> void:
	_tell(message)

@rpc("authority", "call_remote", "reliable", 0)
func _receive_lobby(rows: Array, options: Dictionary, token: String) -> void:
	if mode != "guest":
		return
	_connection_timer = 0.0
	_reconnect_deadline = 0
	_retry_at = 0
	_attempt_ticket.clear()
	_guest_token = token
	if _saved_endpoint(_guest_address, _guest_port):
		_forget_match()
	_reset_match()
	lobby = rows
	settings = options
	page = "lobby"
	status = ""
	changed.emit()

@rpc("authority", "call_remote", "reliable", 0)
func _receive_state(key: String, state: Dictionary) -> void:
	if page != "arena":
		if page != "lobby":
			return
		match_key = key
		page = "arena"
		_remember_match()
	if key != match_key:
		return
	if not state.has("paths"):
		state["paths"] = match_state.get("paths", [])
	match_state = state
	status = ""
	changed.emit()

@rpc("authority", "call_remote", "reliable", 0)
func _receive_resumed(key: String, snapshot: Dictionary, active: Array, sequence: int) -> void:
	if mode != "guest" or page not in ["reconnecting", "connecting"] or key != _attempt_ticket.get("key", ""):
		return
	_guest_token = _attempt_ticket.token
	_attempt_ticket.clear()
	_connection_timer = 0.0
	_reconnect_deadline = 0
	_retry_at = 0
	match_key = key
	match_state = snapshot
	remote_enemies.clear()
	page = "arena"
	status = ""
	_remember_match()
	changed.emit()
	for enemy: Dictionary in active:
		enemy["sequence"] = sequence
		remote_enemies[enemy.id] = enemy
		enemy_update.emit("spawn", enemy)
	notice.emit("Reconnected to zone %d." % (seat_index() + 1))

@rpc("authority", "call_remote", "reliable", 0)
func _receive_enemies(key: String, batch: Array) -> void:
	if key != match_key or page != "arena":
		return
	for row: Array in batch:
		var event: Dictionary = row[1]
		match row[0]:
			"spawn":
				event["sequence"] = 0
				remote_enemies[event.id] = event
			"handoff":
				if remote_enemies.has(event.id):
					var enemy: Dictionary = remote_enemies[event.id]
					enemy.seat = event.seat
					enemy.slows = event.slows
					if event.wrapped and event.sequence >= enemy.sequence:
						enemy.pos = event.pos
						enemy.hp = event.hp
						enemy.sequence = event.sequence
			"remove":
				remote_enemies.erase(event.id)
		enemy_update.emit(row[0], event)

@rpc("authority", "call_remote", "unreliable", 1)
func _receive_positions(key: String, serial: int, rows: Array) -> void:
	if key != match_key or page != "arena":
		return
	for row: Array in rows:
		var enemy: Dictionary = remote_enemies.get(row[0], {})
		if not enemy.is_empty() and serial > enemy.sequence:
			enemy.pos = row[1]
			enemy.hp = row[2]
			enemy.sequence = serial

@rpc("authority", "call_remote", "unreliable", 2)
func _receive_effects(key: String, rows: Array) -> void:
	if key != match_key or page != "arena":
		return
	for payload: Dictionary in rows:
		effects.emit(payload)
