class_name CoolMatch
extends RefCounted

signal changed
signal enemy_event(kind: String, payload: Dictionary)
signal shot(payload: Dictionary)

const PREP := "prepare"
const WAVE := "wave"
const RESULT := "result"

var catalog: CoolCatalog
var board: CoolBoard
var seats: Array
var towers := {}
var enemies := {}
var paths: Array
var flights: Array
var gold: Array[int] = []
var lives := 0
var hp_multiplier := 1.0
var campaign: Dictionary
var waves: Array
var early_start := false
var live_building := false
var _enemy_speed := 1.0
var _enemy_armor := 0.0
var _tower_damage := 1.0
var _enemy_speed_cap := 50.0
var _use_wave_endurance_scale := false
var _difficulty_endurance := 1.0
var _wave_endurance_scale := 1.0
var phase := PREP
var wave_index := 0
var cleared := 0
var defeated := 0
var escaped := 0
var won := false
var prep_left := 0.0
var _combat_random := RandomNumberGenerator.new()
var seed_value: int
var last_gate := {}
var report := {}
var log_path: String

var _upcoming: Array[Dictionary] = []
var _next_spawn := 0
var _next_id := 1
var _elapsed := 0.0
var _duration := 0.0
var _route_meta := {}
var _target_grid := {}
const BUCKET_SIZE := 4.0
var _log: FileAccess

func _init(content: CoolCatalog, roster: Array, seed_number: int, match_key: String, settings := {}) -> void:
	catalog = content
	seats = roster.duplicate(true)
	seed_value = seed_number
	_combat_random.seed = seed_number
	var campaign_id: String = settings.get("campaign", catalog.balance.default_campaign)
	campaign = catalog.campaigns[campaign_id]
	waves = catalog.campaign_waves(campaign_id)
	early_start = settings.get("early_start", false)
	live_building = bool(catalog.balance.live_building)
	prep_left = float(campaign.first_prep)
	board = CoolBoard.new(catalog.map, seats.size())
	flights = board.flights()
	paths = board.routes(towers)
	hp_multiplier = float(settings.get("hp", catalog.balance.hp_multiplier))
	var difficulty := catalog.difficulty(hp_multiplier)
	var difficulty_id: String = difficulty.get("id", "")
	_use_wave_endurance_scale = difficulty.get("use_wave_endurance_scale", false)
	var modifier: Dictionary = campaign.get("difficulty_modifiers", {}).get(difficulty_id, {})
	_enemy_speed = float(modifier.get("speed", 1.0))
	_enemy_armor = float(modifier.get("armor", 0.0))
	_tower_damage = float(modifier.get("tower_damage", 1.0))
	var endurance: float = difficulty.get("endurance", 1.0)
	_difficulty_endurance = float(modifier.get("endurance", endurance)) if _use_wave_endurance_scale else 1.0
	_enemy_speed_cap = float(campaign.get("enemy_speed_cap", 50.0))
	lives = int(settings.get("lives", 0))
	if lives <= 0:
		lives = int(catalog.balance.lives_by_players[seats.size() - 1])
	for seat: Dictionary in seats:
		var bonus := int(catalog.balance.random_bonus) if seat.random else 0
		gold.append(int(catalog.balance.starting_gold) + bonus)
	DirAccess.make_dir_recursive_absolute("user://balance-logs")
	log_path = "user://balance-logs/match-%s.jsonl" % match_key
	_log = FileAccess.open(log_path, FileAccess.WRITE)
	_log_line({
		"event": "match", "map": catalog.map.id, "revision": catalog.balance.revision,
		"content": catalog.content_hash, "campaign": campaign.id, "seed": seed_value, "player_count": seats.size(),
		"factions": seats.map(func(seat: Dictionary) -> String: return seat.faction),
		"hp_multiplier": hp_multiplier, "starting_lives": lives, "random": seats.map(func(seat: Dictionary) -> bool: return seat.random)
	})

func public_state() -> Dictionary:
	var tower_list: Array = []
	for tower: Dictionary in towers.values():
		tower_list.append({"cell": tower.cell, "id": tower.id, "seat": tower.seat, "level": tower.level})
	return {
		"seats": seats, "towers": tower_list, "paths": paths, "gold": gold, "lives": lives,
		"phase": phase, "wave": wave_index, "cleared": cleared, "defeated": defeated,
		"escaped": escaped, "won": won, "last_gate": last_gate, "prep": ceili(prep_left),
		"campaign": campaign.id, "early_start": early_start, "build_open": _build_open()
	}

func command(seat: int, action: String, args: Dictionary) -> String:
	if seat < 0 or seat >= seats.size() or not seats[seat].connected:
		return "That seat is unavailable."
	if action == "start_wave":
		if seat != 0:
			return "Only the host can start a wave."
		if phase != PREP:
			return "You can start a wave during preparation."
		if not early_start:
			return "The next wave starts when its countdown expires."
		_start_wave()
		return ""
	if not _build_open():
		return "Building is closed right now."
	if action not in ["place_tower", "upgrade_tower", "sell_tower"]:
		return "Unknown match command."
	var point: Variant = args.get("cell")
	if point is not Vector2i or board.owner(point) != seat:
		return "Build inside your own zone."
	if action == "place_tower":
		return _place(seat, point, args.get("tower"))
	if not towers.has(point):
		return "Select one of your towers."
	if action == "upgrade_tower":
		return _upgrade(seat, point)
	var sold: Dictionary = towers[point]
	towers.erase(point)
	var plan := _plan_zone(seat)
	if plan.has("error"):
		towers[point] = sold
		return plan.error
	gold[seat] += floori(sold.spent * float(catalog.balance.sell_fraction))
	_commit_plan(seat, plan)
	changed.emit()
	return ""

func _place(seat: int, point: Vector2i, tower_id: Variant) -> String:
	if tower_id is not String or not catalog.factions[seats[seat].faction].towers.has(tower_id):
		return "This tower is unavailable to your builder."
	if board.reserved(point, seat) or towers.has(point):
		return "This tile is reserved or occupied."
	if _creep_on_tile(point, seat):
		return "A ground enemy is crossing this tile."
	var stats := catalog.tower_stats(tower_id, false)
	var cost := int(stats.cost)
	if gold[seat] < cost:
		return "You need %d gold." % cost
	towers[point] = {"cell": point, "id": tower_id, "seat": seat, "level": 0, "spent": cost, "cool": 0.0, "stats": stats}
	var plan := _plan_zone(seat)
	if plan.has("error"):
		towers.erase(point)
		return plan.error
	_commit_plan(seat, plan)
	gold[seat] -= cost
	changed.emit()
	return ""

func _build_open() -> bool:
	return phase == PREP or (phase == WAVE and live_building)

func _ground_in_zone(enemy: Dictionary, seat: int) -> bool:
	return enemy.route == "ground" and enemy.seat == seat and not enemy.link

func _anchor(enemy: Dictionary) -> Vector2i:
	return enemy.points[mini(enemy.segment, enemy.points.size() - 1)]

func _creep_on_tile(point: Vector2i, seat: int) -> bool:
	for enemy: Dictionary in enemies.values():
		if _ground_in_zone(enemy, seat):
			if point == enemy.last_cell or point == _anchor(enemy):
				return true
	return false

func _plan_zone(seat: int) -> Dictionary:
	var plan := board.plan_zone(seat, towers)
	if plan.is_empty():
		return {"error": "Placement would seal a route."}
	var creeps := {}
	for enemy: Dictionary in enemies.values():
		if _ground_in_zone(enemy, seat):
			var route := board.forward_route(seat, towers, _anchor(enemy), enemy.visited)
			if route.is_empty():
				return {"error": "Placement would make a ground enemy backtrack."}
			creeps[enemy.id] = route
	plan.creeps = creeps
	return plan

func _commit_plan(seat: int, plan: Dictionary) -> void:
	var revised := paths.duplicate()
	revised[seat] = plan.routes
	paths = revised
	if phase != WAVE:
		return
	_build_route_meta("ground", paths)
	for enemy: Dictionary in enemies.values():
		if enemy.route != "ground":
			continue
		var tail := _route_tail(enemy)
		if _ground_in_zone(enemy, seat):
			var next := _anchor(enemy)
			enemy.points = plan.creeps[enemy.id]
			enemy.segment = 0
			enemy.remaining = Vector2(enemy.pos).distance_to(Vector2(next)) + CoolBoard.length(enemy.points) + tail
		else:
			enemy.remaining = maxf(0.0, float(enemy.remaining) - float(enemy.tail) + tail)
		enemy.tail = tail

func _upgrade(seat: int, point: Vector2i) -> String:
	var tower: Dictionary = towers[point]
	if tower.level > 0:
		return "This tower is fully upgraded."
	var stats := catalog.tower_stats(tower.id, true)
	var cost := int(stats.cost)
	if gold[seat] < cost:
		return "You need %d gold for this upgrade." % cost
	gold[seat] -= cost
	tower.level = 1
	tower.spent += cost
	tower.stats = stats
	changed.emit()
	return ""

func disconnect_seat(seat: int) -> void:
	seats[seat].connected = false
	changed.emit()

func reconnect_seat(seat: int, peer_id: int) -> void:
	seats[seat].peer = peer_id
	seats[seat].connected = true
	changed.emit()

func _start_wave() -> void:
	var wave: Dictionary = waves[wave_index].duplicate()
	wave.merge(wave.player_overrides.get(str(seats.size()), {}), true)
	if _use_wave_endurance_scale:
		_wave_endurance_scale = _difficulty_endurance * float(wave.get("endurance_scale", 1.0))
	_upcoming.clear()
	_next_spawn = 0
	_elapsed = 0
	var profile := seats.size() - 1
	_queue_group(wave.main, 0, float(catalog.balance.spawn_delay))
	for seat in range(1, seats.size()):
		var delay: float = wave.native_delay + wave.native_stagger * (seat - 1) + float(catalog.balance.native_delay_by_players[profile])
		_queue_group(wave.main, seat, delay)
	_upcoming.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.time < b.time or (a.time == b.time and a.order < b.order)
	)
	for tower: Dictionary in towers.values():
		tower.cool = 0.0
	_build_route_meta("ground", paths)
	_build_route_meta("air", flights)
	_begin_wave_report()
	phase = WAVE
	changed.emit()

func _begin_wave_report() -> void:
	var tower_report: Array = []
	for tower: Dictionary in towers.values():
		tower_report.append({"seat": tower.seat + 1, "id": tower.id, "level": tower.level,
			"tile": [tower.cell.x, tower.cell.y]})
	report = {
		"event": "wave", "wave": wave_index + 1, "gold_start": gold.duplicate(),
		"towers": tower_report, "endurance_scale": _wave_endurance_scale,
		"spawns": {}, "kills": {}, "handoffs": [], "zones": [], "lives_start": lives
	}
	for seat in seats.size():
		report.zones.append({"seat": seat + 1, "native": 0, "incoming": 0, "outgoing": 0, "final_escapes": 0})

func _queue_group(groups: Array, seat: int, start: float) -> void:
	var time := start
	for group: Dictionary in groups:
		for index in int(group.count):
			_upcoming.append({"time": time, "seat": seat, "group": group, "order": _upcoming.size()})
			time += float(group.gap)

func _build_route_meta(key: String, layout: Array) -> void:
	var after := 0.0
	var meta := layout.duplicate(true)
	for seat in range(layout.size() - 1, -1, -1):
		var entry: Dictionary = meta[seat]
		entry["after"] = CoolBoard.length(entry.link) + after
		entry["link_after"] = after
		after = CoolBoard.length(entry.inbound) + float(entry.after)
	_route_meta[key] = meta

func _route_tail(enemy: Dictionary) -> float:
	var routes: Array = _route_meta[enemy.route]
	var route: Dictionary = routes[enemy.seat]
	if enemy.origin_seat == seats.size() - 1 and seats.size() > 1:
		return CoolBoard.length(routes[0].inbound) if enemy.seat == enemy.origin_seat else 0.0
	return route.link_after if enemy.link else route.after

func step(delta: float) -> void:
	if phase == PREP:
		var last_second := ceili(prep_left)
		prep_left = maxf(0, prep_left - delta)
		if is_zero_approx(prep_left):
			_start_wave()
		elif ceili(prep_left) != last_second:
			changed.emit()
		return
	if phase != WAVE:
		return
	_elapsed += delta
	_duration += delta
	while _next_spawn < _upcoming.size() and _upcoming[_next_spawn].time <= _elapsed:
		var spawn: Dictionary = _upcoming[_next_spawn]
		_next_spawn += 1
		_spawn(spawn.seat, spawn.group)
	_index_targets()
	for tower: Dictionary in towers.values():
		tower.cool = maxf(0.0, tower.cool - delta)
		if tower.cool <= 0.00001:
			_attack(tower)
	for id: int in enemies.keys():
		if enemies.has(id):
			_move(enemies[id], delta)
		if phase == RESULT:
			return
	if _next_spawn >= _upcoming.size() and enemies.is_empty():
		_finish_wave(true)

func _spawn(seat: int, group: Dictionary) -> void:
	var definition: Dictionary = catalog.enemies[group.enemy]
	var hp: float = group.get("hp", definition.hp) * group.hp_scale * hp_multiplier * _wave_endurance_scale
	var enemy := {
		"id": _next_id, "type": group.enemy, "seat": seat, "origin_seat": seat, "hp": hp, "max_hp": hp,
		"route": definition.route,
		"speed": minf(_enemy_speed_cap, float(group.get("speed", definition.speed)) * float(group.speed_scale) * _enemy_speed),
		"armor": group.get("armor", "none"), "armor_points": float(group.get("armor_points", 0.0)) + _enemy_armor,
		"regen": float(group.get("regen", 0.0)) * _wave_endurance_scale,
		"guard_until": _elapsed + float(catalog.balance.spawn_guard_seconds),
		"bounty": int(group.get("bounty", definition.bounty)), "slows": [], "burns": [], "shreds": [], "link": false
	}
	_next_id += 1
	var route: Dictionary = _route_meta[enemy.route][seat]
	_set_route(enemy, route.native, _route_tail(enemy))
	enemies[enemy.id] = enemy
	report.zones[seat].native += 1
	_increment(report.spawns, enemy.type)
	enemy_event.emit("spawn", enemy_view(enemy))

func _set_route(enemy: Dictionary, points: Array, tail: float) -> void:
	enemy.points = points
	enemy.segment = 1
	enemy.pos = Vector2(points.front())
	enemy.remaining = CoolBoard.length(points) + tail
	enemy.tail = tail
	if enemy.route == "ground" and not enemy.link:
		enemy.last_cell = points.front()
		enemy.visited = {enemy.last_cell: true}

func _move(enemy: Dictionary, delta: float) -> void:
	enemy.hp = minf(enemy.max_hp, enemy.hp + enemy.regen * delta)
	var burn := _strongest(enemy.burns)
	if not burn.is_empty():
		enemy.hp = maxf(0.0, float(enemy.hp) - float(burn.strength) * delta)
		if enemy.hp == 0.0:
			_award_defeat(enemy, burn.seat)
			return
	var slow := float(_strongest(enemy.slows).get("strength", 0.0))
	var budget: float = enemy.speed * (1.0 - slow) * delta
	while budget > 0.00001:
		var points: Array = enemy.points
		if enemy.segment >= points.size():
			if not _advance(enemy):
				return
			continue
		var target := Vector2(points[enemy.segment])
		var current: Vector2 = enemy.pos
		var distance := current.distance_to(target)
		var movement := minf(budget, distance)
		enemy.pos = current.move_toward(target, movement)
		enemy.remaining = maxf(0.0, enemy.remaining - movement)
		budget -= movement
		if distance <= movement + 0.00001:
			if enemy.route == "ground" and not enemy.link:
				enemy.last_cell = points[enemy.segment]
				enemy.visited[enemy.last_cell] = true
			enemy.segment += 1

func _advance(enemy: Dictionary) -> bool:
	var seat: int = enemy.seat
	if enemy.link:
		_enter_zone(enemy, seat + 1)
		return true
	if seat + 1 < seats.size() and seat >= enemy.origin_seat:
		enemy.link = true
		report.zones[seat].outgoing += 1
		var route: Dictionary = _route_meta[enemy.route][seat]
		_set_route(enemy, route.link, _route_tail(enemy))
		return true
	if seat == seats.size() - 1 and seat == enemy.origin_seat and seats.size() > 1:
		report.zones[seat].outgoing += 1
		_enter_zone(enemy, 0, true)
		return true
	escaped += 1
	lives -= 1
	report.zones[seat].final_escapes += 1
	last_gate = {"seat": seat, "final": true}
	_remove(enemy, "escaped")
	if lives <= 0:
		_finish_wave(false)
	else:
		changed.emit()
	return false

func _enter_zone(enemy: Dictionary, destination: int, wrapped := false) -> void:
	var previous: int = enemy.seat
	enemy.seat = destination
	enemy.link = false
	var route: Dictionary = _route_meta[enemy.route][destination]
	_set_route(enemy, route.inbound, _route_tail(enemy))
	report.zones[destination].incoming += 1
	report.handoffs.append({"id": enemy.id, "type": enemy.type, "from": previous + 1,
		"to": destination + 1, "hp": snappedf(enemy.hp, 0.01), "slows": _active_slows(enemy),
		"wrapped": wrapped})
	last_gate = {"seat": destination, "final": false}
	var payload := enemy_view(enemy)
	payload["wrapped"] = wrapped
	enemy_event.emit("handoff", payload)
	changed.emit()

func _attack(tower: Dictionary) -> void:
	var stats: Dictionary = tower.stats
	var origin := Vector2(tower.cell)
	var target := _target(origin, stats.range, stats.target, {})
	if target.is_empty():
		return
	var touched := {target.id: true}
	tower.cool = float(stats.cooldown)
	var rolled := _roll_damage(stats)
	_strike(tower, target, rolled, origin)
	for index in int(stats.get("extra_targets", 0)):
		var secondary := _target(origin, stats.range, stats.target, touched)
		if secondary.is_empty():
			break
		touched[secondary.id] = true
		_strike(tower, secondary, rolled, origin)
	if stats.has("splash"):
		var center: Vector2 = target.pos
		for other: Dictionary in _nearby(center, stats.splash):
			if other.id != target.id and _can_hit(other, center, stats.splash, stats.target):
				_hit(other, stats, rolled, tower.seat)
	if stats.has("chain"):
		var center: Vector2 = target.pos
		var damage := rolled
		for index in int(stats.chain):
			var bounce := _target(center, stats.chain_range, stats.target, touched)
			if bounce.is_empty():
				break
			touched[bounce.id] = true
			damage *= float(stats.chain_scale)
			_strike(tower, bounce, damage, center)
			center = bounce.pos

func _target(origin: Vector2, reach: float, layer: String, exclude: Dictionary) -> Dictionary:
	var best := {}
	for enemy: Dictionary in _nearby(origin, reach):
		if exclude.has(enemy.id) or not _can_hit(enemy, origin, reach, layer):
			continue
		if best.is_empty() or enemy.remaining < best.remaining - 0.00001 or (
			is_equal_approx(enemy.remaining, best.remaining) and enemy.id < best.id
		):
			best = enemy
	return best

func _can_hit(enemy: Dictionary, origin: Vector2, reach: float, layer: String) -> bool:
	return enemies.has(enemy.id) and _elapsed >= enemy.guard_until and (layer == "both" or layer == enemy.route) and origin.distance_squared_to(enemy.pos) <= reach * reach

func _roll_damage(stats: Dictionary) -> float:
	if not stats.has("damage_base"):
		return float(stats.damage)
	var rolled := float(stats.damage_base)
	for die in int(stats.damage_dice):
		rolled += _combat_random.randi_range(1, int(stats.damage_sides))
	return rolled

func _strike(tower: Dictionary, enemy: Dictionary, damage: float, origin: Vector2) -> void:
	shot.emit({"tower": tower.cell, "from": origin, "to": enemy.pos, "id": enemy.id,
		"air": enemy.route == "air", "style": tower.stats.visual, "seat": tower.seat})
	_hit(enemy, tower.stats, damage, tower.seat)

func _hit(enemy: Dictionary, stats: Dictionary, damage: float, seat: int) -> void:
	var armor_index: int = catalog.balance.armor_order.find(enemy.armor)
	var versus: Array = catalog.balance.damage_matrix[stats.get("damage_type", "chaos")]
	var shred := float(_strongest(enemy.shreds).get("strength", 0.0))
	var armor := maxf(0.0, float(enemy.armor_points) - shred)
	var reduction: float = 1.0 + float(catalog.balance.armor_coefficient) * armor
	enemy.hp = maxf(0.0, enemy.hp - damage * _tower_damage * float(versus[armor_index]) / reduction)
	if enemy.hp <= 0.0:
		_award_defeat(enemy, seat)
		return
	if stats.has("slow"):
		_add_effect(enemy.slows, minf(stats.slow, catalog.balance.max_slow), stats.slow_time, seat)
	if stats.has("shred"):
		_add_effect(enemy.shreds, stats.shred, stats.shred_time, seat)
	if stats.has("burn_damage"):
		_add_effect(enemy.burns, float(stats.burn_damage) * _tower_damage, stats.burn_time, seat)

func _add_effect(statuses: Array, strength: float, duration: float, seat: int) -> void:
	for status: Dictionary in statuses:
		if status.strength == strength and status.seat == seat:
			status.until = maxf(status.until, _elapsed + duration)
			return
	statuses.append({"strength": strength, "until": _elapsed + duration, "seat": seat})

func _strongest(statuses: Array) -> Dictionary:
	var best := {}
	for index in range(statuses.size() - 1, -1, -1):
		var status: Dictionary = statuses[index]
		if status.until <= _elapsed:
			statuses.remove_at(index)
		elif best.is_empty() or status.strength > best.strength:
			best = status
	return best

func _award_defeat(enemy: Dictionary, seat: int) -> void:
	gold[seat] += int(enemy.bounty)
	defeated += 1
	_increment(report.kills, enemy.type)
	_remove(enemy, "defeated")
	changed.emit()

func _remove(enemy: Dictionary, reason: String) -> void:
	var payload := enemy_view(enemy)
	payload["reason"] = reason
	enemies.erase(enemy.id)
	enemy_event.emit("remove", payload)

func enemy_view(enemy: Dictionary) -> Dictionary:
	return {"id": enemy.id, "type": enemy.type, "pos": enemy.pos, "seat": enemy.seat,
		"hp": enemy.hp, "max_hp": enemy.max_hp, "slows": _active_slows(enemy)}

func _active_slows(enemy: Dictionary) -> Array:
	var visible := []
	for status: Dictionary in enemy.slows:
		if status.until > _elapsed:
			visible.append([status.strength, snappedf(status.until - _elapsed, 0.001)])
	return visible

func position_rows() -> Array:
	var rows := []
	for enemy: Dictionary in enemies.values():
		rows.append([enemy.id, enemy.pos, enemy.hp])
	return rows

func _finish_wave(survived: bool) -> void:
	if survived:
		cleared += 1
		for seat in gold.size():
			gold[seat] += int(catalog.balance.wave_gold) + wave_index * int(catalog.balance.wave_gold_step)
	report["gold_end"] = gold.duplicate()
	report["lives_end"] = lives
	report["life_loss"] = report.lives_start - lives
	report["seconds"] = snappedf(_elapsed, 0.01)
	report["cleared"] = survived
	_log_line(report)
	if not survived or wave_index + 1 >= waves.size():
		won = survived
		phase = RESULT
		for enemy: Dictionary in enemies.values():
			_remove(enemy, "ended")
		_log_line({"event": "result", "won": won, "waves": cleared, "lives": lives,
			"defeated": defeated, "escaped": escaped, "seconds": snappedf(_duration, 0.01)})
	else:
		wave_index += 1
		prep_left = float(campaign.later_prep)
		phase = PREP
	changed.emit()

func _increment(table: Dictionary, key: String) -> void:
	table[key] = int(table.get(key, 0)) + 1

func _log_line(row: Dictionary) -> void:
	if _log != null:
		_log.store_line(JSON.stringify(row))
		_log.flush()

func _index_targets() -> void:
	_target_grid.clear()
	for enemy: Dictionary in enemies.values():
		if _elapsed < enemy.guard_until:
			continue
		var bucket := _bucket(enemy.pos)
		if not _target_grid.has(bucket):
			_target_grid[bucket] = []
		_target_grid[bucket].append(enemy)

func _nearby(point: Vector2, radius: float) -> Array:
	if _target_grid.is_empty():
		return []
	var bounds := Vector2.ONE * radius
	var low := _bucket(point - bounds)
	var high := _bucket(point + bounds)
	var candidates := []
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			var position := Vector2i(x, y)
			if _target_grid.has(position):
				candidates.append_array(_target_grid[position])
	return candidates

func _bucket(point: Vector2) -> Vector2i:
	return Vector2i((point / BUCKET_SIZE).floor())
