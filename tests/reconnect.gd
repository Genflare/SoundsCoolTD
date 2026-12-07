extends SceneTree

var session: Node
var role: String
var scenario: String
var port: int
var old_peer := 0
var step := 0
var dropped := false
var preparing := false
var resume_seen := false
var deadline := 0
var target := Vector2i.ZERO
var expected_gold := 97

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	role = args[1]
	scenario = args[2]
	port = int(args[3])
	session = root.get_node("Session")
	deadline = Time.get_ticks_msec() + 34000
	physics_frame.connect(_poll)
	match role:
		"host":
			session.host(port)
			session.submit("settings", {"option":"early_start", "value":true})
			session.submit("select_faction", {"id":"hearthward"})
			session.submit("ready")
		"original", "intruder":
			session.join("127.0.0.1", port)
		"resume":
			if session.saved_reconnect.is_empty():
				_fail("No saved reconnect ticket after process restart")
				return
			session.reconnect_last()

func _poll() -> void:
	if Time.get_ticks_msec() >= deadline:
		_fail("Timed out in %s, state %s, step %d: %s" % [session.page, session.match_state.get("phase"), step, session.status])
		return
	if role == "host":
		_host()
		return
	if role == "intruder":
		if session.page == "menu":
			if "Only its players can reconnect." in session.status:
				_pass("A new guest could not claim the open match seat")
			else:
				_fail("Unexpected rejection: %s" % session.status)
		elif session.page == "arena" or session.page == "lobby":
			_fail("An unauthenticated guest entered an active match")
		return
	if session.page == "reconnecting":
		resume_seen = true
	if role == "original" and session.page == "lobby":
		_choose_builder()
	if session.page != "arena":
		return
	if role == "original" and step < 3:
		_original()
	else:
		_recovered()

func _choose_builder() -> void:
	var index: int = session.seat_index()
	if index < 0:
		return
	var row: Dictionary = session.lobby[index]
	if step == 0:
		session.submit("select_faction", {"id":"stormthread"})
		step = 1
	elif step == 1 and row.faction == "stormthread":
		session.submit("ready")
		step = 2

func _original() -> void:
	if step == 2 and session.match_state.phase == CoolMatch.PREP:
		var board := CoolBoard.new(session.catalog.map, 2)
		target = board.zones[1].rect.position + Vector2i(12, 6)
		session.submit("place_tower", {"cell":target, "tower":"coil_ward"})
		step = 3

func _host() -> void:
	if session.page == "lobby":
		if session.lobby.size() == 2 and session.can_start():
			old_peer = session.lobby[1].peer
			session.catalog.waves.resize(1)
			session.catalog.waves[0].main = [{
				"enemy":"scout", "count":2, "gap":4.0, "hp":10000,
				"hp_scale":1.0, "speed":2.6, "speed_scale":1.0, "regen":0.0
			}]
			session.submit("start_match")
		return
	if session.page != "arena":
		return
	var state: Dictionary = session.match_state
	if state.phase == CoolMatch.PREP and not state.towers.is_empty():
		session.submit("start_wave")
		return
	if state.phase == CoolMatch.WAVE:
		if not preparing and not session.simulation.enemies.is_empty():
			preparing = true
			print("ACTIVE_MATCH ready for reconnect")
			if scenario == "automatic":
				session.multiplayer.multiplayer_peer.disconnect_peer(old_peer)
		if not state.seats[1].connected:
			dropped = true
			if state.towers.size() != 1 or not state.seats[1].faction == "stormthread":
				_fail("Disconnected zone lost its tower or faction")
				return
		if dropped and state.seats[1].connected and state.seats[1].peer != old_peer:
			if state.gold[1] == expected_gold and state.towers.is_empty():
				session.speed_multiplier = 20
				resume_seen = true
		return
	if state.phase == CoolMatch.RESULT:
		if dropped and resume_seen and state.won and state.cleared == 1 and state.escaped == 4:
			_pass("Host preserved the disconnected seat, rebound ownership, and finished the wave")
		else:
			_fail("Reconnect state or match result did not match")

func _recovered() -> void:
	var state: Dictionary = session.match_state
	if role == "original" and scenario == "restart" and state.phase == CoolMatch.WAVE and not session.remote_enemies.is_empty():
		if session.saved_reconnect.is_empty():
			_fail("No reconnect ticket was saved by the guest")
			return
		session._close_transport()
		_pass("Original process left with a saved match ticket")
		return
	if not resume_seen or session.remote_enemies.is_empty() and state.phase == CoolMatch.WAVE:
		return
	if step < 4 and state.phase == CoolMatch.WAVE:
		if session.seat_index() != 1 or state.gold[1] != 90 or state.seats[1].faction != "stormthread" or state.towers.size() != 1:
			_fail("Restored seat, gold, faction or tower failed verification")
			return
		if state.towers[0].seat != 1:
			_fail("Restored tower has the wrong owner")
			return
		session.submit("sell_tower", {"cell":state.towers[0].cell})
		step = 4
	elif step == 4 and state.phase == CoolMatch.RESULT:
		if state.won and state.escaped == 4 and state.towers.is_empty():
			_pass("Guest recovered the same seat, live enemies, tower, gold, and sell control")
		else:
			_fail("Guest saw an inconsistent result")

func _fail(message: String) -> void:
	print("FAIL ", message)
	quit(1)

func _pass(message: String) -> void:
	print("PASS ", message)
	quit(0)
