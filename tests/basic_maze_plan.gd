extends RefCounted

static func has_air(content: CoolCatalog, wave: Dictionary) -> bool:
	return wave.main.any(func(group: Dictionary) -> bool: return content.enemies[group.enemy].route == "air")

static func build(content: CoolCatalog, board: CoolBoard, state: Dictionary, seat: int, waves: Array) -> Array[Dictionary]:
	var kit: Array = content.factions[state.seats[seat].faction].towers
	var starter: String = kit[0]
	var special: String = kit[1]
	var air_id: String = kit[2]
	var air_cost: int = int(content.towers[air_id].cost)
	var wave: int = state.wave
	var air := has_air(content, waves[wave])
	var next_air := wave + 1 < waves.size() and has_air(content, waves[wave + 1])
	var wave_award := int(content.balance.wave_gold) + wave * int(content.balance.wave_gold_step)
	var reserve := maxi(0, air_cost - wave_award) if next_air else 0
	var plan := {"gold": state.gold[seat], "occupied": {}, "routes": state.paths[seat], "orders": [] as Array[Dictionary]}
	var air_count := 0
	for tower: Dictionary in state.towers:
		if tower.seat == seat:
			plan.occupied[tower.cell] = true
			air_count += int(tower.id == air_id)
	var flight: Array = []
	if air:
		var air_waves := waves.slice(0, wave + 1).filter(func(row: Dictionary) -> bool: return has_air(content, row)).size()
		flight = _flight_samples(board.flights()[seat].native)
		_buy_positions(board, seat, content.tower_stats(air_id, false), plan, flight, 0, maxi(0, 2 * air_waves - air_count))
	var starter_cost := int(content.towers[starter].cost)
	for point in _wall_cells(board, seat):
		if board.reserved(point, seat) or plan.occupied.has(point):
			continue
		if plan.gold - reserve < starter_cost:
			return plan.orders
		_buy(board, seat, plan, point, starter, starter_cost)
	if plan.gold > reserve and (not air or content.towers[special].target != "ground"):
		var lane: Array = flight if air else plan.routes.native
		_buy_positions(board, seat, content.tower_stats(special, false), plan, lane, reserve, 100)
	return plan.orders

static func _wall_cells(board: CoolBoard, seat: int) -> Array[Vector2i]:
	var zone := board.zones[seat]
	var rect: Rect2i = zone.rect
	var westbound: bool = zone.spawn.x > rect.get_center().x
	var wall_a := roundi((rect.size.x - 1) * 0.17)
	var wall_b := roundi((rect.size.x - 1) * 0.31)
	if westbound:
		wall_a = rect.size.x - 1 - wall_a
		wall_b = rect.size.x - 1 - wall_b
	for obstacle: Vector2i in zone.blocked:
		var offset := obstacle - rect.position
		if offset.y == 0:
			wall_a = offset.x
		elif offset.y == rect.size.y - 1:
			wall_b = offset.x
	var points: Array[Vector2i] = []
	for row in range(rect.size.y - 1):
		points.append(rect.position + Vector2i(wall_a, row))
	for row in range(rect.size.y - 1, 0, -1):
		points.append(rect.position + Vector2i(wall_b, row))
	return points

static func _buy_positions(board: CoolBoard, seat: int, stats: Dictionary, plan: Dictionary, lane: Array, reserve: int, limit: int) -> void:
	var cost := int(stats.cost)
	if limit <= 0 or plan.gold - reserve < cost:
		return
	var candidates := []
	var zone := board.zones[seat]
	var rect: Rect2i = zone.rect
	var route: Array = plan.routes.native
	var center := Vector2(rect.get_center())
	var westbound: bool = zone.spawn.x > rect.get_center().x
	var reach_squared := float(stats.range) * float(stats.range)
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var tile := Vector2i(x, y)
			if board.reserved(tile, seat) or plan.occupied.has(tile) or tile in route:
				continue
			var score := 0
			for waypoint in lane:
				if Vector2(tile).distance_squared_to(Vector2(waypoint)) <= reach_squared:
					score += 1
			if score:
				candidates.append({"point": tile, "score": score, "center": Vector2(tile).distance_squared_to(center)})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.score != b.score:
			return a.score > b.score
		if a.center != b.center:
			return a.center < b.center
		if a.point.x == b.point.x:
			return a.point.y < b.point.y
		return a.point.x > b.point.x if westbound else a.point.x < b.point.x
	)
	var built := 0
	for row in candidates:
		if built >= limit or plan.gold - reserve < cost:
			return
		if _buy(board, seat, plan, row.point, stats.id, cost):
			built += 1

static func _buy(board: CoolBoard, seat: int, plan: Dictionary, point: Vector2i, tower_id: String, cost: int) -> bool:
	plan.occupied[point] = true
	var revised := board.plan_zone(seat, plan.occupied)
	if revised.is_empty():
		plan.occupied.erase(point)
		return false
	plan.routes = revised.routes
	plan.gold -= cost
	plan.orders.append({"cell": point, "tower": tower_id})
	return true

static func _flight_samples(points: Array) -> Array[Vector2]:
	var samples: Array[Vector2] = [Vector2(points.front())]
	for index in range(1, points.size()):
		var previous := Vector2(points[index - 1])
		var next := Vector2(points[index])
		var segments := maxi(1, ceili(previous.distance_to(next)))
		for step in range(1, segments + 1):
			samples.append(previous.lerp(next, float(step) / segments))
	return samples
