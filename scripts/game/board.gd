class_name CoolBoard
extends RefCounted

const DIRECTIONS = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const INVALID := Vector2i(-1, -1)

var zones: Array[Dictionary] = []
var dimensions: Vector2i

func _init(layout: Dictionary, active: int) -> void:
	dimensions = cell(layout.size)
	for index in active:
		var row: Dictionary = layout.zones[index]
		var blocked := {}
		for point: Array in row.blocked:
			blocked[cell(point)] = true
		var connector: Array[Vector2i] = []
		for point: Array in row.connector:
			connector.append(cell(point))
		zones.append({
			"rect": Rect2i(int(row.rect[0]), int(row.rect[1]), int(row.rect[2]), int(row.rect[3])),
			"inbound": cell(row.inbound), "outbound": cell(row.outbound),
			"spawn": cell(row.spawn), "blocked": blocked, "connector": connector
		})

static func cell(pair: Array) -> Vector2i:
	return Vector2i(int(pair[0]), int(pair[1]))

static func world(point: Vector2i, height := 0.0) -> Vector3:
	return Vector3(point.x, height, point.y)

func owner(point: Vector2i) -> int:
	for seat in zones.size():
		if zones[seat].rect.has_point(point):
			return seat
	return -1

func reserved(point: Vector2i, seat: int) -> bool:
	var zone := zones[seat]
	return point in [zone.spawn, zone.inbound, zone.outbound] or zone.blocked.has(point)

func routes(occupied: Dictionary) -> Array:
	var layout := []
	for seat in zones.size():
		var plan := plan_zone(seat, occupied)
		if plan.is_empty():
			return []
		layout.append(plan.routes)
	return layout

func plan_zone(seat: int, occupied: Dictionary) -> Dictionary:
	var zone := zones[seat]
	if occupied.has(zone.outbound) or zone.blocked.has(zone.outbound):
		return {}
	var next := _reverse_search(zone, occupied)
	if not next.has(zone.spawn) or not next.has(zone.inbound):
		return {}
	return {
		"routes": {
			"native": _trace(zone.spawn, zone.outbound, next),
			"inbound": _trace(zone.inbound, zone.outbound, next),
			"link": link(seat)
		}
	}

func forward_route(seat: int, occupied: Dictionary, anchor: Vector2i, visited: Dictionary) -> Array[Vector2i]:
	var zone := zones[seat]
	if occupied.has(anchor):
		return []
	var next := _reverse_search(zone, occupied, visited)
	if not next.has(anchor):
		return []
	return _trace(anchor, zone.outbound, next)

func flights() -> Array:
	var layout := []
	for zone in zones:
		layout.append({
			"native": _flight(zone.spawn, zone.outbound),
			"inbound": _flight(zone.inbound, zone.outbound),
			"link": link(layout.size())
		})
	return layout

func _reverse_search(zone: Dictionary, occupied: Dictionary, visited := {}) -> Dictionary:
	var goal: Vector2i = zone.outbound
	var rect: Rect2i = zone.rect
	var queue: Array[Vector2i] = [goal]
	var next := {goal: goal}
	var index := 0
	while index < queue.size():
		var current := queue[index]
		index += 1
		for step: Vector2i in DIRECTIONS:
			var point := current + step
			if rect.has_point(point) and not next.has(point) and not occupied.has(point) and not zone.blocked.has(point) and not visited.has(point):
				next[point] = current
				queue.append(point)
	return next

func _trace(start: Vector2i, goal: Vector2i, next: Dictionary) -> Array[Vector2i]:
	var points: Array[Vector2i] = [start]
	while points.back() != goal:
		points.append(next[points.back()])
	return points

func _flight(start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	var middle := Vector2i(roundi((start.x + goal.x) * 0.5), roundi((start.y + goal.y) * 0.5))
	var points: Array[Vector2i] = [start]
	if middle != start and middle != goal:
		points.append(middle)
	if goal != start:
		points.append(goal)
	return points

func link(seat: int) -> Array[Vector2i]:
	if seat + 1 >= zones.size():
		return []
	var points: Array[Vector2i] = [zones[seat].outbound]
	points.append_array(zones[seat].connector)
	points.append(zones[seat + 1].inbound)
	return points

static func length(points: Array) -> float:
	var total := 0.0
	for index in range(1, points.size()):
		total += Vector2(points[index]).distance_to(Vector2(points[index - 1]))
	return total
