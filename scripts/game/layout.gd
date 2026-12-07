class_name CoolLayout
extends RefCounted

const MAP_LIMIT := 512

static func generate(source: Dictionary, errors: PackedStringArray) -> Dictionary:
	if not source.has("serpentine"):
		return source
	var config: Variant = source.serpentine
	if config is not Dictionary:
		errors.append("The serpentine layout needs an object.")
		return {}
	if not _pair(config.get("zone_size"), 6, 96) or not _pair(config.get("gap"), 2, 24) or not _pair(config.get("margin"), 1, 16):
		errors.append("Use two whole numbers for zone_size (6–96), gap (2–24), and margin (1–16).")
		return {}
	if not _whole(config.get("columns"), 1, 8) or not _whole(config.get("slots"), 8, 8):
		errors.append("Echo Pass needs eight slots and between one and eight columns.")
		return {}
	for field in ["entry_row", "exit_row", "turn_inset"]:
		if not _fraction(config.get(field)):
			errors.append("The %s value must be a fraction from zero to one." % field)
			return {}
	var obstacles: Variant = config.get("obstacles", [])
	if obstacles is not Array:
		errors.append("Serpentine obstacles must be a list.")
		return {}
	var size := CoolBoard.cell(config.zone_size)
	for obstacle: Variant in obstacles:
		if obstacle is not Dictionary or not _fraction(obstacle.get("along")) or obstacle.get("from") not in ["top", "bottom"] or not _whole(obstacle.get("cells"), 1, size.y - 1):
			errors.append("Each obstacle needs an along fraction, top/bottom edge, and a cell count shorter than the zone.")
			return {}

	var count := int(config.slots)
	var columns := int(config.columns)
	var gap := CoolBoard.cell(config.gap)
	var margin := CoolBoard.cell(config.margin)
	var rows := ceili(float(count) / columns)
	var bounds := margin * 2 + Vector2i(
		columns * size.x + (columns - 1) * gap.x, rows * size.y + (rows - 1) * gap.y
	)
	if bounds.x > MAP_LIMIT or bounds.y > MAP_LIMIT:
		errors.append("The generated map exceeds %d tiles on one axis." % MAP_LIMIT)
		return {}
	var zones: Array = []
	for seat in count:
		var row := floori(float(seat) / columns)
		var lane := seat % columns
		var eastbound := row % 2 == 0
		var column := lane if eastbound else columns - 1 - lane
		var origin := margin + Vector2i(column, row) * (size + gap)
		zones.append(_zone(config, seat, origin, size, eastbound, lane == 0 and row > 0, lane == columns - 1 and seat < count - 1))
	for index in count - 1:
		var from := CoolBoard.cell(zones[index].outbound)
		var to := CoolBoard.cell(zones[index + 1].inbound)
		var a: Array = zones[index].rect
		var b: Array = zones[index + 1].rect
		zones[index].connector = _waypoints(from, to, a[1] != b[1])
	return {"id": source.get("id", ""), "name": source.get("name", ""), "size": [bounds.x, bounds.y], "zones": zones}

static func _zone(config: Dictionary, seat: int, origin: Vector2i, size: Vector2i, east: bool, turn_in: bool, turn_out: bool) -> Dictionary:
	var last := size - Vector2i.ONE
	var entry_side := 0 if east else last.x
	var exit_side := last.x if east else 0
	var inset := clampi(roundi(float(config.turn_inset) * last.x), 1, last.x - 1)
	var entry_row := roundi(float(config.entry_row) * last.y)
	var exit_row := roundi(float(config.exit_row) * last.y)
	var inbound := origin + Vector2i(entry_side, entry_row)
	var outbound := origin + Vector2i(exit_side, exit_row)
	if turn_in:
		inbound = origin + Vector2i(inset if east else last.x - inset, 0)
	if turn_out:
		outbound = origin + Vector2i(last.x - inset if east else inset, last.y)
	var spawn := inbound if seat == 0 else origin + Vector2i(entry_side, exit_row)
	var blocked: Array = []
	for obstacle: Dictionary in config.get("obstacles", []):
		var along := clampi(roundi(last.x * float(obstacle.along)), 1, last.x - 1)
		var x := along if east else last.x - along
		for depth in int(obstacle.cells):
			var y := depth if obstacle.from == "top" else last.y - depth
			var point := origin + Vector2i(x, y)
			var pair := [point.x, point.y]
			if point not in [inbound, outbound, spawn] and pair not in blocked:
				blocked.append(pair)
	return {
		"id": "seat_%d" % (seat + 1), "rect": [origin.x, origin.y, size.x, size.y],
		"inbound": [inbound.x, inbound.y], "outbound": [outbound.x, outbound.y],
		"spawn": [spawn.x, spawn.y], "blocked": blocked, "connector": []
	}

static func _waypoints(from: Vector2i, to: Vector2i, row_turn: bool) -> Array:
	var corners: Array[Vector2i]
	if row_turn:
		var pivot := floori((from.y + to.y) * 0.5)
		corners = [Vector2i(from.x, pivot), Vector2i(to.x, pivot)]
	else:
		var pivot := floori((from.x + to.x) * 0.5)
		corners = [Vector2i(pivot, from.y), Vector2i(pivot, to.y)]
	var output: Array = []
	for point in corners:
		var pair := [point.x, point.y]
		if point != from and point != to and pair not in output:
			output.append(pair)
	return output

static func _pair(value: Variant, minimum: int, maximum: int) -> bool:
	return value is Array and value.size() == 2 and _whole(value[0], minimum, maximum) and _whole(value[1], minimum, maximum)

static func _whole(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is float or value is int) and value >= minimum and value <= maximum and float(value) == floorf(value)

static func _fraction(value: Variant) -> bool:
	return (value is float or value is int) and value >= 0.0 and value <= 1.0
