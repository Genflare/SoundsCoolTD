extends SceneTree

var errors: Array[String] = []
var serial := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var content: CoolCatalog = root.get_node("Session").catalog
	if not content.errors.is_empty():
		print("FAIL catalog ", content.errors)
		quit(1)
		return
	_check(content.active_factions.size() == 47, "47 enabled builders")
	_check(content.towers.size() == 141, "141 original tower types")
	_layout(content)
	_campaigns(content)
	_wave_endurance(content)
	_live_routes(content)
	_equal_spawns(content)
	_early_start(content)
	_anti_juggle(content)
	_roster(content)
	for issue in errors:
		print("FAIL ", issue)
	if errors.is_empty():
		print("PASS 47 three-tower builders, both archive campaigns, equal spawns, early starts and forward-only routing")
	quit(0 if errors.is_empty() else 1)

func _layout(content: CoolCatalog) -> void:
	var current := CoolBoard.new(content.map, 8)
	_check(current.dimensions == Vector2i(136, 32), "default board size")
	for zone in current.zones:
		_check(zone.rect.size == Vector2i(30, 12), "default zones are 30×12")
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/echo_pass.json"))
	source.serpentine.zone_size = [22, 10]
	source.serpentine.columns = 3
	var issues := PackedStringArray()
	var resized := CoolLayout.generate(source, issues)
	_check(issues.is_empty() and not resized.is_empty(), "resize and reflow worked")
	if resized.is_empty():
		return
	for seats in [1, 2, 4, 8]:
		var board := CoolBoard.new(resized, seats)
		_check(board.routes({}).size() == seats, "every resized zone has a ground route")
		_check(board.flights().size() == seats, "every resized zone has an air route")
		for seat in seats - 1:
			var waypoints := board.link(seat)
			_check(waypoints.front() == board.zones[seat].outbound, "connector begins at outbound")
			_check(waypoints.back() == board.zones[seat + 1].inbound, "connector ends at next inbound")
			for index in range(1, waypoints.size()):
				var a: Vector2i = waypoints[index - 1]
				var b: Vector2i = waypoints[index]
				_check(a.x == b.x or a.y == b.y, "connectors follow grid axes")
				var direction := (b - a).sign()
				var point := a + direction
				while point != b:
					_check(board.owner(point) == -1, "connector passes outside build zones")
					point += direction
		_check(board.link(seats - 1).is_empty(), "last active zone is the final exit")
	source.serpentine.zone_size = [2, 2]
	_check(CoolLayout.generate(source, issues).is_empty(), "invalid zone dimensions rejected")

func _campaigns(content: CoolCatalog) -> void:
	for profile in ["archive_30", "archive_40"]:
		var length := 30 if profile == "archive_30" else 40
		var first_time := 80.0 if length == 30 else 45.0
		var schedule := content.campaign_waves(profile)
		_check(schedule.size() == length, "%d-wave archive schedule" % length)
		var expected_air := [5, 14, 23, 28] if length == 30 else [5, 14, 23, 28, 31, 37]
		var discovered_air := []
		for wave: Dictionary in schedule:
			if content.enemies[wave.main[0].enemy].route == "air":
				discovered_air.append(int(wave.number))
		_check(discovered_air == expected_air, "archive air milestones")
		var game := _game(content, "hearthward", {"campaign":profile})
		_check(game.prep_left == first_time and game.command(0, "start_wave", {}) != "", "classic timer is enforced")
		game.step(first_time - 0.10)
		_check(game.phase == CoolMatch.PREP, "preparation before the opening deadline")
		game.step(0.11)
		_check(game.phase == CoolMatch.WAVE and game.enemies.is_empty(), "opening countdown starts wave")
		game.step(0.149)
		_check(game.enemies.is_empty(), "opening spawn wait")
		game.step(0.002)
		_check(game.enemies.size() == 1, "first spawn at 0.15 seconds")
		game.step(0.34)
		_check(game.enemies.size() == 1, "wave spawn interval before threshold")
		game.step(0.01)
		_check(game.enemies.size() == 2, "wave spawn cadence is 0.35 seconds")
		game._finish_wave(true)
		_check(game.phase == CoolMatch.PREP and game.prep_left == 20.0, "inter-wave countdown is 20 seconds")
		var endgame := _game(content, "stormthread", {"campaign":profile, "early_start":true, "hp":1.0})
		endgame.wave_index = length - 1
		endgame.cleared = length - 1
		endgame.command(0, "start_wave", {})
		endgame.step(0.16)
		var boss: Dictionary = endgame.enemies.values().front()
		var boss_hp := 220000 if length == 30 else 590000
		_check(boss.type == "boss" and boss.hp == boss_hp, "Object HP keeps the raw archive boss")
		for frame in 3600:
			if endgame.phase == CoolMatch.RESULT:
				break
			endgame.step(1.0 / 60.0)
		_check(endgame.phase == CoolMatch.RESULT and endgame.won and endgame.cleared == length and endgame.escaped == 1, "campaign resolves at the correct wave and final gate")

	for choice: Dictionary in content.balance.difficulty_options:
		for profile in ["archive_30", "archive_40"]:
			var game := _game(content, "hearthward", {"hp":choice.health, "campaign":profile, "early_start":true})
			_check(game.command(0, "start_wave", {}).is_empty(), "optional early start works")
			game.step(0.16)
			var foe: Dictionary = game.enemies.values().front()
			var raw := 27 if profile == "archive_30" else 33
			var scale := _expected_endurance(game, choice, game.waves[0])
			_check(is_equal_approx(foe.hp, raw * choice.health * scale), "%s health scaling in %s" % [choice.id, profile])
			if profile == "archive_40":
				var buffs: Dictionary = game.campaign.difficulty_modifiers[choice.id]
				_check(is_equal_approx(foe.armor_points, buffs.armor), "extended campaign adds archive armor")
				_check(is_equal_approx(foe.speed, minf(522.0 / 128, 275.0 / 128 * buffs.speed)), "extended campaign applies movement modifier")
				_check(is_equal_approx(game._tower_damage, buffs.tower_damage), "extended campaign applies tower damage multiplier")

func _wave_endurance(content: CoolCatalog) -> void:
	for profile in ["archive_30", "archive_40"]:
		for choice: Dictionary in content.balance.difficulty_options:
			var game := _game(content, "hearthward", {"campaign":profile, "hp":choice.health, "early_start":true})
			game.wave_index = game.waves.size() - 1
			var row: Dictionary = game.waves[game.wave_index]
			var group: Dictionary = row.main[0]
			var scale := _expected_endurance(game, choice, row)
			game.command(0, "start_wave", {})
			game.step(0.16)
			var boss: Dictionary = game.enemies.values().front()
			_check(is_equal_approx(boss.max_hp, group.hp * float(choice.health) * scale)
				and is_equal_approx(boss.regen, group.regen * scale), "%s uses selected endurance in %s" % [choice.name, profile])
			_check(is_equal_approx(boss.armor_points, group.armor_points + game._enemy_armor), "endurance preserves armor")

func _expected_endurance(game: CoolMatch, choice: Dictionary, wave: Dictionary) -> float:
	if not choice.get("use_wave_endurance_scale", false):
		return 1.0
	var modifiers: Dictionary = game.campaign.get("difficulty_modifiers", {}).get(choice.id, {})
	return float(modifiers.get("endurance", choice.get("endurance", 1.0))) * float(wave.get("endurance_scale", 1.0))

func _live_routes(content: CoolCatalog) -> void:
	var match_game := _game(content, "hearthward", {"early_start":true})
	match_game.command(0, "start_wave", {})
	for index in 45:
		match_game.step(1.0 / 60.0)
	var id: int = match_game.enemies.keys().front()
	var creep: Dictionary = match_game.enemies[id]
	var initial := match_game.paths.duplicate(true)
	var near: Vector2i = match_game._anchor(creep)
	var gold := match_game.gold[0]
	var deny := match_game.command(0, "place_tower", {"cell":near, "tower":"boltpost"})
	_check(not deny.is_empty() and match_game.gold[0] == gold, "crossed tile was blocked without charging")
	var route: Array = initial[0].native
	var position: Vector2 = creep.pos
	var hp: float = creep.hp
	var blocked := CoolBoard.INVALID
	for index in range(6, route.size() - 1):
		var point: Vector2i = route[index]
		var outcome := match_game.command(0, "place_tower", {"cell":point, "tower":"boltpost"})
		if outcome.is_empty():
			blocked = point
			break
	_check(blocked != CoolBoard.INVALID, "a valid tile could be built during combat")
	if blocked == CoolBoard.INVALID:
		return
	_check(match_game.paths != initial and blocked not in creep.points, "path and live enemy rerouted")
	_check(creep.pos == position and creep.hp == hp and creep.id == id, "live reroute keeps position, HP and ID")
	_check(match_game.command(0, "sell_tower", {"cell":blocked}).is_empty(), "sell reopens the lane during combat")
	_check(match_game.paths == initial and creep.pos == position, "selling restores the route without moving the enemy")
	match_game.step(1.0 / 60.0)
	_check(position.distance_to(creep.pos) <= float(creep.speed) / 60.0 + 0.001, "creep proceeds continuously after replanning")

func _equal_spawns(content: CoolCatalog) -> void:
	for campaign in ["archive_30", "archive_40"]:
		var game := _game(content, "hearthward", {"campaign": campaign}, 8)
		for index in game.waves.size():
			game.wave_index = index
			game._start_wave()
			var expected := []
			for group: Dictionary in game.waves[index].main:
				for unit in int(group.count):
					expected.append(group)
			for seat in 8:
				var spawns := game._upcoming.filter(func(entry: Dictionary) -> bool: return entry.seat == seat)
				var groups := spawns.map(func(entry: Dictionary) -> Dictionary: return entry.group)
				_check(groups == expected, "%s wave %d has the same units at seat %d" % [campaign, index + 1, seat + 1])

func _early_start(content: CoolCatalog) -> void:
	var game := _game(content, "hearthward", {"early_start": true}, 2)
	var starting_gold := game.gold.duplicate()
	var starting_lives := game.lives
	_check(not game.command(1, "start_wave", {}).is_empty() and game.phase == CoolMatch.PREP, "guest cannot start the wave")
	_check(game.command(0, "start_wave", {}).is_empty() and game.phase == CoolMatch.WAVE and game.wave_index == 0,
		"host starts the current wave immediately")
	game.step(0.2)
	var pending := game._upcoming.size()
	_check(not game.command(0, "start_wave", {}).is_empty(), "repeated start cannot restart combat")
	_check(not game.command(0, "skip_wave", {"wave": 0}).is_empty(), "legacy skip command is rejected")
	_check(game.enemies.size() == 1 and game._upcoming.size() == pending and game.cleared == 0
		and game.gold == starting_gold and game.lives == starting_lives, "combat retains its normal spawns and rules")
	var automatic := _game(content, "hearthward", {"early_start": false}, 2)
	_check(not automatic.command(0, "start_wave", {}).is_empty(), "host can require the full countdown")
	automatic.step(automatic.prep_left)
	_check(automatic.phase == CoolMatch.WAVE, "countdown still starts the current wave")

func _anti_juggle(content: CoolCatalog) -> void:
	var game := _game(content, "hearthward", {"early_start": true})
	game.board = CoolBoard.new({"size": [7, 3], "zones": [{
		"rect": [0, 0, 7, 3], "spawn": [0, 2], "inbound": [0, 2], "outbound": [6, 2],
		"blocked": [[3, 1]], "connector": []
	}]}, 1)
	game.paths = game.board.routes({})
	game.flights = game.board.flights()
	game.command(0, "start_wave", {})
	game._spawn(0, game.waves[0].main[0])
	var enemy: Dictionary = game.enemies.values().front()
	game._move(enemy, 2.4 / float(enemy.speed))
	var point := Vector2i(4, 2)
	_check(not game.board.plan_zone(0, {point: true}).is_empty(), "the static route still exists around the blockage")
	var gold := game.gold[0]
	var position: Vector2 = enemy.pos
	for attempt in 3:
		var reason := game.command(0, "place_tower", {"cell": point, "tower": "boltpost"})
		_check("backtrack" in reason and game.gold[0] == gold and enemy.pos == position and game.towers.is_empty(),
			"blocking the forward route cannot make a live enemy revisit a tile")
	game._move(enemy, 5.0)
	_check(game.escaped == 1 and game.enemies.is_empty(), "the enemy continues to the exit after rejected juggle attempts")

func _roster(content: CoolCatalog) -> void:
	for builder: String in content.active_factions:
		_check(content.factions[builder].towers.size() == 3, "%s has exactly three towers" % builder)
		var game := _game(content, builder, {})
		var zone: Dictionary = game.board.zones[0]
		var point: Vector2i = zone.rect.position + Vector2i.ONE
		var first: String = content.factions[builder].towers[0]
		_check(game.command(0, "place_tower", {"cell":point, "tower":first}).is_empty(), "%s can build its starter" % builder)
	var fixture := _game(content, "grey_crucible", {"early_start":true})
	fixture.command(0, "start_wave", {})
	fixture.step(0.16)
	var enemy: Dictionary = fixture.enemies.values().front()
	var health: float = enemy.hp
	fixture._hit(enemy, {"damage_type":"chaos", "burn_damage":8, "burn_time":1.5, "shred":4, "shred_time":2.0}, 1.0, 0)
	fixture.step(0.25)
	_check(enemy.hp < health - 1 and not enemy.shreds.is_empty(), "burn and armor effects are active")

func _game(content: CoolCatalog, faction: String, settings: Dictionary, seat_count := 1) -> CoolMatch:
	serial += 1
	var seats := []
	for seat in seat_count:
		seats.append({"peer": seat + 1, "faction": faction, "ready": true, "random": false, "connected": true})
	return CoolMatch.new(content, seats, 42, "runway-%d-%d" % [Time.get_ticks_usec(), serial], settings)

func _check(ok: bool, description: String) -> void:
	if not ok:
		errors.append(description)
