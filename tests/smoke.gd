extends SceneTree

const BASIC_PLAN := preload("res://tests/basic_maze_plan.gd")
const BASIC_SPEED := 38
const BASIC_BUILDERS := ["hearthward", "grey_crucible", "cloudsmiths", "flintwatch",
	"pearl_couriers", "indigo_ferrymen", "whitewater_order", "frost_gull_alliance"]

var session: Node
var role: String
var scenario: String
var count: int
var port: int
var player: int
var step := 0
var clock := 0.0
var started := false
var filled_at := -1.0
var phase_stamp := -1
var tested_owner := false
var tallies := {}
var transfers: Array = []
var origins := {}
var intercepted_handoffs := 0
var victory := false
var result_state := {}
var owner_rejected := false
var finished := false
var _basic := false
var _basic_builders: Array = BASIC_BUILDERS
var _basic_target_towers := 0
var _basic_bosses := 0
var _basic_zones: Array[Dictionary] = []
var _basic_zone_by_enemy := {}

func _initialize() -> void:
	call_deferred("_boot")

func _boot() -> void:
	var args := OS.get_cmdline_user_args()
	role = args[1]
	scenario = args[2]
	count = int(args[3])
	port = int(args[4])
	player = int(args[5]) if args.size() > 5 else 0
	_basic = scenario.begins_with("basic_")
	if _basic and args.size() > 6:
		_basic_builders = Array(args[6].split(",", false))
		if _basic_builders.size() != 1 and _basic_builders.size() != count:
			_fail("Pass one builder to repeat or one builder per seat")
			return
	if _basic or scenario in ["full", "extended", "extended_object"]:
		Engine.physics_ticks_per_second = 30
	if _basic:
		for seat in count:
			_basic_zones.append({"native": 0, "incoming": 0, "forwarded": 0, "returned": 0,
				"caught": 0, "escaped": 0, "escaped_origin": 0})
	session = root.get_node("Session")
	if not session.catalog.errors.is_empty():
		_fail("catalog: %s" % str(session.catalog.errors))
		return
	if _basic and _basic_builders.any(func(id: String) -> bool: return not session.catalog.active_factions.has(id)):
		_fail("The basic-maze roster contains an unknown builder")
		return
	session.notice.connect(func(message: String) -> void:
		if "own zone" in message:
			owner_rejected = true
	)
	session.enemy_update.connect(_enemy)
	if _basic:
		session.changed.connect(_record_basic_result)
	match role:
		"local":
			_local.call_deferred()
		"host":
			session.host(port)
			session.speed_multiplier = 38 if _basic or scenario in ["full", "extended", "extended_object"] else 14
			physics_frame.connect(_tick)
		"guest", "overflow", "mismatch", "drop":
			if role == "mismatch":
				session.catalog.content_hash = "different"
			session.join("127.0.0.1", port)
			physics_frame.connect(_tick)

func _tick() -> void:
	if finished:
		return
	clock += 1.0 / Engine.physics_ticks_per_second
	if clock > 280.0:
		_fail("Timeout in %s %s wave %s status %s" % [role, session.page, session.match_state.get("wave", "-"), session.status])
		return
	if role in ["overflow", "mismatch"]:
		if session.page == "lobby":
			_fail("Unexpected admission")
		elif session.page == "menu":
			if role == "mismatch" and not "Version mismatch" in session.status:
				_fail("Mismatch rejected with %s" % session.status)
			else:
				_pass(session.status)
		return
	if session.page == "lobby":
		_lobby()
	elif session.page == "arena":
		_arena()
	elif session.page == "menu" and started:
		_fail("Unexpectedly returned to menu: %s" % session.status)

func _lobby() -> void:
	if role == "host" and scenario.contains("extended") and session.settings.campaign != "archive_40":
		session.submit("settings", {"option":"campaign", "value":"archive_40"})
		return
	if role == "host" and _basic and scenario.ends_with("_normal") and session.settings.hp != 3:
		session.submit("settings", {"option":"hp", "value":3})
		return
	if role == "host" and scenario == "extended_object" and session.settings.hp != 1:
		session.submit("settings", {"option":"hp", "value":1})
		return
	if role == "host" and not session.settings.early_start:
		session.submit("settings", {"option":"early_start", "value":true})
		return
	if started:
		if result_state.is_empty():
			_fail("Unexpected rematch before results")
		elif scenario == "chain" and role == "guest" and player == 1 and count >= 3:
			_pass("Handoff and disconnected-seat persistence verified, %s" % str(result_state))
		else:
			_pass("Rematch reached, %s" % str(result_state))
		return
	var local: int = session.seat_index()
	var row: Dictionary = session.lobby[local]
	if step == 0:
		var choice := "frostglass" if scenario == "chain" else ("random" if player == 1 else session.catalog.active_factions[player % 4] as String)
		if _basic:
			choice = _basic_builders[local % _basic_builders.size()]
		elif scenario == "extended_object":
			choice = "stormthread"
		session.submit("select_faction", {"id": choice})
		step = 1
	if step == 1 and (row.random or not row.faction.is_empty()):
		session.submit("ready")
		step = 2
	if role == "host" and session.lobby.size() == count and session.can_start():
		if filled_at < 0.0:
			filled_at = clock
			print("LOBBY_FULL count=", count)
		var hold := 8.0 if count == 8 and not _basic else 0.15
		if clock - filled_at < hold:
			return
		if scenario == "chain":
			var group := {"enemy":"scout", "count":1, "hp":4000, "hp_scale":1.0, "speed_scale":1.0,
				"speed":3.1, "gap":0.35, "armor":"none", "armor_points":0, "regen":0.0}
			session.catalog.waves[0].main = [group]
			if count == 2:
				group.gap = 6.0
				var interception := group.duplicate()
				interception.merge({"enemy":"flyer", "hp":160, "speed":2.75, "gap":0.7}, true)
				session.catalog.waves[0].main.append(interception)
			session.catalog.towers.shard_beacon.slow_time = 12.0
			session.catalog.waves.resize(1)
		if _basic:
			session._seed = 5
			session.speed_multiplier = 0
		session.submit("start_match")

func _arena() -> void:
	var state: Dictionary = session.match_state
	if not started:
		started = true
		var own: int = session.seat_index()
		var random: bool = state.seats[own].random
		var expected: int = int(session.catalog.balance.starting_gold) + (int(session.catalog.balance.random_bonus) if random else 0)
		if state.gold[own] != expected or state.seats.size() != count:
			_fail("Unexpected start state: %s" % str(state.gold))
			return
		if _basic and state.seats[own].faction != _basic_builders[own % _basic_builders.size()]:
			_fail("The co-op basic-maze roster does not match the benchmark")
			return
		if role == "drop":
			session.menu()
			_pass("Guest left during match")
			return
	if state.phase == CoolMatch.PREP:
		_prepare(state)
	elif state.phase == CoolMatch.RESULT:
		_results(state)

func _prepare(state: Dictionary) -> void:
	var local: int = session.seat_index()
	var wave: int = state.wave
	if phase_stamp != wave:
		phase_stamp = wave
		var board := CoolBoard.new(session.catalog.map, count)
		var zone: Dictionary = board.zones[local]
		var kit: Array = session.catalog.factions[state.seats[local].faction].towers
		if wave == 0 and not tested_owner:
			tested_owner = true
			var foreign: Vector2i = board.zones[(local + 1) % count].rect.position + Vector2i.ONE
			session.submit("place_tower", {"cell":foreign, "tower":kit[0]})
		if _basic:
			var waves: Array = session.catalog.campaign_waves(state.campaign)
			if role == "host":
				session.speed_multiplier = 0
				_basic_target_towers = state.towers.size()
				for seat in count:
					_basic_target_towers += BASIC_PLAN.build(session.catalog, board, state, seat, waves).size()
			for order in BASIC_PLAN.build(session.catalog, board, state, local, waves):
				session.submit("place_tower", order)
		elif scenario == "chain":
			if local == 0 and wave == 0:
				var point: Vector2i = zone.outbound + Vector2i(-1, 0)
				session.submit("place_tower", {"cell":point, "tower":kit[0]})
			elif local == 1 and count == 2 and wave == 0:
				for offset in [Vector2i(7,5), Vector2i(11,7)]:
					session.submit("place_tower", {"cell":zone.rect.position + offset, "tower":kit[2]})
		else:
			_build(session.catalog, session.submit, state, local, board)
		filled_at = clock
	var wait := 0.20 if _basic else 0.8
	if role != "host" or clock - filled_at < wait:
		return
	if _basic:
		if state.towers.size() != _basic_target_towers:
			if clock - filled_at > 6.0:
				_fail("Wave %d received %d of %d planned towers" % [wave + 1, state.towers.size(), _basic_target_towers])
			return
		session.speed_multiplier = BASIC_SPEED
	if scenario == "chain" and count >= 3 and state.seats[count - 1].connected:
		if state.seats.filter(func(row: Dictionary) -> bool: return row.connected).size() == count:
			return
	session.submit("start_wave")

func _enemy(kind: String, data: Dictionary) -> void:
	if _basic:
		_basic_enemy(kind, data)
	if kind == "spawn" and scenario == "chain":
		origins[data.id] = data.seat
	if kind == "handoff" and scenario == "chain":
		if data.type == "flyer" and origins[data.id] == 0:
			intercepted_handoffs += 1
		elif data.type == "scout":
			transfers.append(data.duplicate())
	if kind == "remove":
		tallies[data.reason] = int(tallies.get(data.reason, 0)) + 1

func _basic_enemy(kind: String, data: Dictionary) -> void:
	var seat: int = data.seat
	match kind:
		"spawn":
			origins[data.id] = seat
			_basic_zone_by_enemy[data.id] = seat
			_basic_zones[seat].native += 1
		"handoff":
			var from: int = _basic_zone_by_enemy[data.id]
			_basic_zones[from].forwarded += 1
			_basic_zones[seat].incoming += 1
			if data.wrapped:
				if from != count - 1 or seat != 0 or origins[data.id] != from:
					_fail("Unexpected return at the last exit")
				_basic_zones[seat].returned += 1
			_basic_zone_by_enemy[data.id] = seat
		"remove":
			var origin: int = origins[data.id]
			if data.reason == "defeated":
				_basic_bosses += int(data.type == "boss")
				_basic_zones[seat].caught += int(seat != origin)
			elif data.reason == "escaped":
				var expected_exit := 0 if origin == count - 1 else count - 1
				if seat != expected_exit:
					_fail("An enemy cost a life at the wrong exit")
				_basic_zones[seat].escaped += 1
				_basic_zones[origin].escaped_origin += 1
			origins.erase(data.id)
			_basic_zone_by_enemy.erase(data.id)

func _record_basic_result() -> void:
	if started and result_state.is_empty() and session.page == "arena" and session.match_state.phase == CoolMatch.RESULT:
		_results(session.match_state)

func _results(state: Dictionary) -> void:
	if not result_state.is_empty():
		var delay := 5.0 if _basic else 1.0
		if role == "host" and clock - filled_at > delay:
			session.submit("play_again")
		return
	var handoff_count := transfers.size()
	if _basic:
		var campaign: Array = session.catalog.campaign_waves(state.campaign)
		var expected_bosses := 0
		var expected_per_zone := 0
		for row: Dictionary in campaign:
			for group: Dictionary in row.main:
				expected_per_zone += int(group.count)
				if group.enemy == "boss":
					expected_bosses += count * int(group.count)
		print("BASIC_COOP ", JSON.stringify({"players": count, "campaign": state.campaign, "hp": session.settings.hp,
			"waves": state.cleared, "lives": state.lives, "kills": state.defeated, "escapes": state.escaped,
			"bosses": _basic_bosses, "expected_bosses": expected_bosses, "zones": _basic_zones,
			"builders": state.seats.map(func(seat: Dictionary) -> String: return seat.faction)}))
		if not state.won or state.cleared != campaign.size() or _basic_bosses != expected_bosses:
			_fail("Basic maze fell short of completing the campaign and defeating every boss")
			return
		if state.towers.any(func(tower: Dictionary) -> bool: return tower.level != 0):
			_fail("The basic-maze test unexpectedly upgraded a tower")
			return
		if _basic_zones.any(func(zone: Dictionary) -> bool: return zone.native != expected_per_zone):
			_fail("An active zone did not receive the complete spawn schedule")
			return
		var losses := 0
		for zone in _basic_zones:
			losses += int(zone.escaped)
			handoff_count += int(zone.incoming)
		if losses != state.escaped or losses != int(session.catalog.balance.lives_by_players[count - 1]) - state.lives:
			_fail("Final escapes do not match shared life losses")
			return
	elif scenario == "chain":
		if state.escaped != count or state.lives != int(session.catalog.balance.lives_by_players[count - 1]) - count:
			_fail("Expected one final deduction per ground enemy, saw %d leaks and %s" % [state.escaped, tallies])
			return
		var first_chain := transfers.filter(func(event: Dictionary) -> bool: return origins[event.id] == 0)
		if first_chain.size() != count - 1 or first_chain.front().hp >= first_chain.front().max_hp:
			_fail("Expected damaged Player 1 enemy throughout chain: %s" % str(first_chain))
			return
		for index in first_chain.size():
			if first_chain[index].seat != index + 1 or first_chain[index].id != first_chain.front().id:
				_fail("Wrong seat or identity in handoff")
				return
		var wrapped := transfers.filter(func(event: Dictionary) -> bool: return event.wrapped)
		if wrapped.size() != 1 or wrapped[0].seat != 0 or origins[wrapped[0].id] != count - 1:
			_fail("Expected one return from the last spawn to Player 1")
			return
		if count == 2 and (intercepted_handoffs != 1 or int(tallies.get("defeated", 0)) != 2):
			_fail("Expected the incoming flyer to reach Zone 2 and both flyers to be defeated")
			return
		if first_chain.front().slows.is_empty():
			_fail("The first handoff lost its slow status")
			return
		if count >= 3 and state.seats.filter(func(row: Dictionary) -> bool: return row.connected).size() != count - 1:
			_fail("Dropped guest's match seat was not retained")
			return
	elif not state.won or state.cleared != (40 if scenario in ["extended", "extended_object"] else 30):
		_fail("Expected a full victory in %s. Reached %d after %d leaks" % [state.campaign, state.cleared, state.escaped])
		return
	if not tested_owner or not owner_rejected:
		_fail("Foreign placement rejection missing")
		return
	result_state = {"waves":state.cleared,"lives":state.lives,"kills":state.defeated,"leaks":state.escaped,"handoffs":handoff_count}
	filled_at = clock
	print("RESULT ", result_state)

func _local() -> void:
	var content: CoolCatalog = session.catalog
	var player_seat := {"peer":1,"faction":"hearthward","ready":true,"random":false,"connected":true}
	var rules := CoolMatch.new(content, [player_seat], 42, "rules-%d" % Time.get_ticks_usec(), {"early_start":true})
	var zone := rules.board.zones[0]
	var rect: Rect2i = zone.rect
	var initial := rules.paths.duplicate(true)
	var point: Vector2i = initial[0].native[3]
	if rules.command(0, "place_tower", {"cell":zone.spawn,"tower":"boltpost"}).is_empty():
		_fail("Allowed a tower on a spawn")
		return
	if not rules.command(0, "place_tower", {"cell":point,"tower":"boltpost"}).is_empty() or initial == rules.paths or rules.gold[0] != 92:
		_fail("Placement did not reroute or charge")
		return
	if rules.command(0, "upgrade_tower", {"cell":point}).is_empty():
		_fail("Upgrade bypassed funds")
		return
	rules.gold[0] = 500
	if not rules.command(0, "upgrade_tower", {"cell":point}).is_empty() or rules.towers[point].stats.damage <= 15:
		_fail("Upgrade did not change combat stats")
		return
	var before_sale := int(rules.gold[0])
	rules.command(0, "sell_tower", {"cell":point})
	if rules.gold[0] - before_sale != floori((8 + 150) * .75) or rules.paths != initial:
		_fail("Sale failed to restore route or correct payout")
		return
	for z in range(rect.position.y, rect.end.y):
		point = Vector2i(rect.position.x + 7, z)
		var reason := rules.command(0, "place_tower", {"cell":point,"tower":"boltpost"})
		if z == rect.end.y - 1 and "seal a route" not in reason:
			_fail("Expected route seal to be rejected")
			return
	var defeated_match := CoolMatch.new(content, [player_seat], 4, "defeat-%d" % Time.get_ticks_usec(), {"early_start":true})
	for wave in 4:
		if defeated_match.phase == CoolMatch.RESULT:
			break
		defeated_match.command(0,"start_wave",{})
		_finish(defeated_match)
	if defeated_match.won or defeated_match.phase != CoolMatch.RESULT or defeated_match.lives != 0:
		_fail("No-build defeat did not terminate at zero lives")
		return
	for faction: String in ["hearthward", "frostglass", "cinderforged", "stormthread"]:
		var roster: Array = [player_seat.duplicate()]
		roster[0].faction = faction
		var options := {"hp": 1.0, "early_start":true} if scenario == "local" else {"early_start":true}
		var match_game := CoolMatch.new(content, roster, 5, "solo-%s-%d" % [faction, Time.get_ticks_usec()], options)
		for wave in content.waves.size():
			if match_game.phase == CoolMatch.RESULT:
				break
			_build(content, func(action: String, data: Dictionary) -> void: match_game.command(0, action, data),
				match_game.public_state(), 0, match_game.board)
			match_game.command(0, "start_wave", {})
			_finish(match_game)
		print("SOLO %s won=%s cleared=%d kills=%d lives=%d escapes=%d log=%s" % [
			faction, match_game.won, match_game.cleared, match_game.defeated, match_game.lives, match_game.escaped, match_game.log_path
		])
		victory = victory or match_game.won
	if victory:
		_pass("Rules, defeat, and a complete 30-wave solo victory")
	else:
		_fail("No full solo victory with the scripted placements")

func _finish(game: CoolMatch) -> void:
	for frame in 20000:
		if game.phase != CoolMatch.WAVE:
			return
		game.step(1.0 / 60.0)
	_fail("Simulation did not resolve wave %d" % (game.wave_index + 1))

func _build(content: CoolCatalog, command: Callable, state: Dictionary, local: int, board: CoolBoard) -> void:
	var faction: String = state.seats[local].faction
	var kit: Array = content.factions[faction].towers
	var gold: int = state.gold[local]
	var wave: int = state.wave
	var rect: Rect2i = board.zones[local].rect
	var occupied := {}
	for row: Dictionary in state.towers:
		if row.seat == local:
			occupied[row.cell] = row
	var backwards: bool = board.zones[local].inbound.x > rect.get_center().x
	var wall_a := roundi((rect.size.x - 1) * (0.83 if backwards else 0.17))
	var wall_b := roundi((rect.size.x - 1) * (0.69 if backwards else 0.31))
	for absolute: Vector2i in board.zones[local].blocked:
		var offset := absolute - rect.position
		if offset.y == 0:
			wall_a = offset.x
		elif offset.y == rect.size.y - 1:
			wall_b = offset.x
	var preferred: Array[Vector2i] = []
	for z in range(rect.size.y - 1):
		preferred.append(Vector2i(wall_a, z))
	for z in range(rect.size.y - 1, 0, -1):
		preferred.append(Vector2i(wall_b, z))
	var third_wall := wall_a + (3 if backwards else -3)
	for z in range(rect.size.y - 1, 1, -1):
		preferred.append(Vector2i(third_wall, z))
	var middle := floori((wall_a + wall_b) * 0.5)
	var air_slots: Array[Vector2i] = [Vector2i(middle - 1,7), Vector2i(middle + 1,6), Vector2i(middle + 1,8), Vector2i(middle - 1,8)]
	var special_slots: Array[Vector2i] = [Vector2i(middle - 1,7), Vector2i(middle - 2,5), Vector2i(middle + 2,5), Vector2i(middle + 1,5)]
	var starter: String = kit[0]
	var special: String = kit[1]
	var air: String = kit[2]
	if wave >= 4:
		var main: String = starter if faction in ["hearthward", "stormthread"] else special
		var focus := [main, air, special]
		if wave in [4, 13, 22, 27]:
			focus = [air, main, special]
		for id: String in focus:
			var cost: int = int(content.towers[id].upgrade.cost)
			if gold < cost:
				continue
			var slots := []
			for point: Vector2i in occupied:
				if occupied[point].id == id and occupied[point].level == 0:
					slots.append(point)
			slots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
				return _coverage(content, id, a, state.paths[local].native) > _coverage(content, id, b, state.paths[local].native)
			)
			for point: Vector2i in slots:
				if gold < cost:
					break
				command.call("upgrade_tower", {"cell":point})
				gold -= cost
			if wave < 10:
				break
	if wave in [3, 4, 11, 12, 13, 20, 21, 22, 26, 27]:
		var air_count := 0
		for tower: Dictionary in occupied.values():
			air_count += int(tower.id == air)
		var desired := 2 if wave < 26 else 3
		for offset in air_slots:
			var point := rect.position + offset
			var cost := int(content.towers[air].cost)
			if air_count >= desired or gold < cost:
				break
			if not occupied.has(point) and not board.reserved(point, local):
				command.call("place_tower", {"cell":point,"tower":air})
				occupied[point] = {"id":air,"level":0}
				air_count += 1
				gold -= cost
	if faction in ["frostglass", "cinderforged"] and wave >= 4:
		var amount := 0
		for tower: Dictionary in occupied.values():
			amount += int(tower.id == special)
		for offset in special_slots:
			var point := rect.position + offset
			var cost := int(content.towers[special].cost)
			if amount >= 2 or gold < cost:
				break
			if not occupied.has(point) and not board.reserved(point, local):
				command.call("place_tower", {"cell":point,"tower":special})
				occupied[point] = {"id":special,"level":0}
				amount += 1
				gold -= cost
	var max_wall := 16 if wave == 0 else 19 if wave < 4 else preferred.size() if wave >= 16 else 22
	for index in mini(max_wall, preferred.size()):
		var point := rect.position + preferred[index]
		var cost := int(content.towers[starter].cost)
		if gold < cost or (wave >= 4 and occupied.size() >= 17 and wave < 8):
			break
		if occupied.has(point) or board.reserved(point, local):
			continue
		command.call("place_tower", {"cell":point,"tower":starter})
		occupied[point] = {"id":starter,"level":0}
		gold -= cost

func _coverage(content: CoolCatalog, id: String, point: Vector2i, route: Array) -> int:
	var reach: float = content.towers[id].upgrade.range
	var hit_cells := 0
	for tile: Vector2i in route:
		if Vector2(tile).distance_squared_to(Vector2(point)) < reach * reach:
			hit_cells += 1
	return hit_cells


func _fail(message: String) -> void:
	if not finished:
		finished = true
		print("FAIL ", message)
		quit(1)

func _pass(message: String) -> void:
	if not finished:
		finished = true
		print("PASS ", message)
		quit(0)
