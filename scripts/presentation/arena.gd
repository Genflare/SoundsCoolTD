class_name CoolArena
extends Node3D

const M := preload("res://assets/models/foundry.gd")
const TOWER_ART := preload("res://scripts/presentation/tower_art.gd")
const TITLE_TOWERS = ["boltpost", "prism_mortar", "sky_pylon", "relay_rod", "ember_pot"]
const ICE := Color("#a0e2e2")
const SEAT_COLORS = ["#59d9ce", "#f4b274", "#a1a7ff", "#ed83bd", "#a5d47e", "#f6d370", "#90bbf4", "#f39487"]

var board: CoolBoard
var camera: Camera3D
var focus_seat := 0
var preview := false
var tower_nodes := {}
var _tower_sync_initialized := false
var enemy_nodes := {}
var _floor := Node3D.new()
var _routes := Node3D.new()
var _buildings := Node3D.new()
var _units := Node3D.new()
var _effects := Node3D.new()
var _cursor := Node3D.new()
var _paths: Array = []
var _show_flight := false
var _view_target := Vector3.ZERO
var _hover_cell := CoolBoard.INVALID
var _hover_style := ""
var _zoom := 19.5
var _overview_zoom := 19.5
var _audio: Array[AudioStreamPlayer] = []
var _last_sound := {}
var _clock := 0.0
var muted := false

func setup(layout: Dictionary, active: int, local_seat: int, menu_preview := false) -> void:
	preview = menu_preview
	board = CoolBoard.new(layout, active)
	for group in [_floor, _routes, _buildings, _units, _effects, _cursor]:
		add_child(group)
	_add_lighting()
	_draw_terrain()
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	add_child(camera)
	focus(local_seat, true)
	if preview:
		var rect: Rect2i = board.zones[0].rect
		var pins := [Vector2(0.31, 0.43), Vector2(0.38, 0.63), Vector2(0.57, 0.44), Vector2(0.67, 0.63), Vector2(0.75, 0.31)]
		for index in pins.size():
			var point := Vector2i((pins[index] * Vector2(rect.size - Vector2i.ONE)).round())
			if board.reserved(rect.position + point, 0):
				continue
			var art := TOWER_ART.mount(TITLE_TOWERS[index], index >= 3, _buildings, CoolBoard.world(rect.position + point))
			TOWER_ART.play(art, "idle")
		sync_paths(board.routes({}), false)
	else:
		for voice in 8:
			var player := AudioStreamPlayer.new()
			player.volume_db = -8.0
			add_child(player)
			_audio.append(player)

func _add_lighting() -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("#355368")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("#beddeb")
	world.environment.ambient_light_energy = 0.53
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-49, -32, 0)
	sun.light_color = Color("#ffe8d2")
	sun.light_energy = 0.73
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40
	add_child(sun)

func _draw_terrain() -> void:
	var width := board.dimensions.x
	var depth := board.dimensions.y
	M.box(_floor, Vector3((width - 1) * 0.5, -0.66, (depth - 1) * 0.5), Vector3(width + 32, 1.0, depth + 29), Color("#648496"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 928
	for seat in board.zones.size():
		var zone := board.zones[seat]
		var rect: Rect2i = zone.rect
		var color := Color(SEAT_COLORS[seat])
		var center := Vector3(rect.position.x + (rect.size.x - 1) * 0.5, -0.20, rect.position.y + (rect.size.y - 1) * 0.5)
		M.box(_floor, center, Vector3(rect.size.x + 0.30, 0.34, rect.size.y + 0.30), Color("#425d70"))
		_draw_tiles(rect, rng)
		for cell: Vector2i in zone.blocked:
			_drop(M.cliff(rng.randi_range(0, 100)), CoolBoard.world(cell))
		M.box(_floor, center + Vector3(0, 0.16, rect.size.y * 0.5 + 0.10), Vector3(rect.size.x, 0.044, 0.11), color.darkened(0.24), true)
		var marker := Label3D.new()
		marker.text = "ZONE %02d" % (seat + 1)
		marker.modulate = color.lightened(0.13)
		marker.outline_size = 9
		marker.outline_modulate = Color("#263b4b")
		marker.font_size = 33
		marker.pixel_size = 0.009
		marker.rotation.x = -0.83
		marker.position = center + Vector3(0, 0.27, rect.size.y * 0.5 + 0.49)
		_floor.add_child(marker)
		var outgoing := M.gate(M.GOLD if seat + 1 == board.zones.size() else ICE)
		outgoing.rotation.y = _gate_rotation(rect, zone.outbound)
		_drop(outgoing, CoolBoard.world(zone.outbound))
		if seat + 1 == board.zones.size() and seat > 0:
			var exit_label := Label3D.new()
			exit_label.text = "EXIT  /  RETURN TO ZONE 1"
			exit_label.font_size = 23
			exit_label.pixel_size = 0.009
			exit_label.modulate = M.GOLD.lightened(0.35)
			exit_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			exit_label.position = CoolBoard.world(zone.outbound, 2.15)
			_floor.add_child(exit_label)
		var incoming := M.gate(color.darkened(0.18))
		incoming.rotation.y = _gate_rotation(rect, zone.inbound)
		_drop(incoming, CoolBoard.world(zone.inbound))
		if zone.spawn != zone.inbound:
			M.column(_floor, CoolBoard.world(zone.spawn, 0.035), 0.31, 0.36, 0.065, color.darkened(0.20), 6, true)
		_draw_scenery(rect, rng)
		if seat + 1 < board.zones.size():
			var link := board.link(seat)
			for index in range(1, link.size()):
				var from := CoolBoard.world(link[index - 1], -0.05)
				var to := CoolBoard.world(link[index], -0.05)
				_beam(_floor, from, to, 0.75, Color("#91abb9"), false)
	for edge in [-1, depth + 1]:
		for x in range(-5, width + 5, 2):
			var rock := M.cliff(rng.randi_range(0, 100))
			rock.scale *= rng.randf_range(1.3, 2.5)
			_drop(rock, Vector3(x, -0.17, edge + rng.randf_range(-0.5, 0.8)))
	if preview:
		for i in 36:
			var tree := M.pine(i)
			tree.scale *= rng.randf_range(1.0, 1.8)
			_drop(tree, Vector3(rng.randf_range(-12, 0), -0.17, rng.randf_range(-7, 22)))

func _draw_tiles(rect: Rect2i, rng: RandomNumberGenerator) -> void:
	var shape := BoxMesh.new()
	shape.size = Vector3(0.973, 0.17, 0.973)
	var tiles := MultiMesh.new()
	tiles.transform_format = MultiMesh.TRANSFORM_3D
	tiles.use_colors = true
	tiles.mesh = shape
	tiles.instance_count = rect.size.x * rect.size.y
	var index := 0
	for z in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var snow := Color("#c3d6df") if (x + z) % 2 == 0 else Color("#b5ccd7")
			tiles.set_instance_transform(index, Transform3D(Basis.IDENTITY, Vector3(x, -0.088, z)))
			tiles.set_instance_color(index, snow.darkened(rng.randf_range(0, 0.09)))
			index += 1
	var terrain := MultiMeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.85
	terrain.multimesh = tiles
	terrain.material_override = material
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor.add_child(terrain)

func _gate_rotation(rect: Rect2i, point: Vector2i) -> float:
	return PI * 0.5 if point.x in [rect.position.x, rect.end.x - 1] else 0.0

func _draw_scenery(rect: Rect2i, rng: RandomNumberGenerator) -> void:
	for x in range(rect.position.x, rect.end.x, 2):
		var left := rng.randi_range(0, 100)
		var tree := M.pine(left)
		tree.scale *= rng.randf_range(0.75, 1.34)
		tree.rotation.y = rng.randf_range(0, TAU)
		_drop(tree, Vector3(x + rng.randf_range(-0.33, 0.33), -0.11, rect.position.y - 0.92))
		if x % 3 == 1:
			_drop(M.cliff(left), Vector3(x, -0.15, rect.end.y + 0.91))

func _drop(node: Node3D, point: Vector3) -> void:
	node.position = point
	_floor.add_child(node)

func focus(seat: int, immediate := false) -> void:
	if seat < 0 or seat >= board.zones.size():
		return
	focus_seat = seat
	var rect: Rect2i = board.zones[seat].rect
	_view_target = Vector3(rect.position.x + (rect.size.x - 1) * 0.5, 0, rect.position.y + (rect.size.y - 1) * 0.5)
	_view_target.x -= rect.size.x * 0.24 if preview else 0.45
	_view_target.z += 0.85 if preview else 0.95
	if immediate:
		camera.position = _view_target + Vector3(5.2, 17, 15)
		camera.look_at(_view_target)
	_overview_zoom = _fit_zone(rect)
	_zoom = _overview_zoom * (1.12 if preview else 1.0)
	if immediate:
		camera.size = _zoom

func _fit_zone(rect: Rect2i) -> float:
	var basis := camera.global_transform.basis
	var projected_width := absf(basis.x.x) * rect.size.x + absf(basis.x.z) * rect.size.y
	var projected_height := absf(basis.y.x) * rect.size.x + absf(basis.y.z) * rect.size.y
	var aspect := get_viewport().get_visible_rect().size.aspect()
	return maxf(projected_width / (aspect * 0.86), projected_height / 0.64)

func zoom(amount: float) -> void:
	_zoom = clampf(_zoom + amount, 10.5, _overview_zoom * 1.30)

func pan(screen_delta: Vector2) -> void:
	var basis := camera.global_transform.basis
	var right := Vector3(basis.x.x, 0, basis.x.z).normalized()
	var forward := Vector3(basis.y.x, 0, basis.y.z).normalized()
	var scale_per_pixel := camera.size / get_viewport().get_visible_rect().size.y
	var offset := (right * -screen_delta.x + forward * screen_delta.y) * scale_per_pixel
	var rect: Rect2i = board.zones[focus_seat].rect
	_view_target += offset
	_view_target.x = clampf(_view_target.x, rect.position.x, rect.end.x - 1)
	_view_target.z = clampf(_view_target.z, rect.position.y, rect.end.y - 1)

func cell_under_pointer(screen: Vector2) -> Vector2i:
	var ray := camera.project_ray_normal(screen)
	var origin := camera.project_ray_origin(screen)
	if is_zero_approx(ray.y):
		return CoolBoard.INVALID
	var point := origin - ray * (origin.y / ray.y)
	return Vector2i(roundi(point.x), roundi(point.z))

func hover(point: Vector2i, reach: float, legal: bool) -> void:
	var key := "%s:%s" % [str(reach), str(legal)]
	if point == _hover_cell and key == _hover_style:
		return
	_hover_cell = point
	_hover_style = key
	_clear(_cursor)
	if board.owner(point) < 0:
		return
	var color := Color("#f5d294") if legal else Color("#f1928b")
	M.box(_cursor, CoolBoard.world(point, 0.07), Vector3(0.92, 0.027, 0.92), Color(color, 0.54), true)
	if reach > 0.0:
		_ring(_cursor, CoolBoard.world(point, 0.09), reach, Color(color, 0.58))

func sync_paths(paths: Array, show_air: bool) -> void:
	if paths == _paths and show_air == _show_flight:
		return
	_paths = paths
	_show_flight = show_air
	_clear(_routes)
	for route: Dictionary in paths:
		_draw_route(route.inbound, Color("#346a75"), 0.09, false)
		_draw_route(route.native, Color("#4aa3a2"), 0.07, true)
		_draw_route(route.link, Color("#79c1c1"), 0.18, false)
	if show_air:
		for route: Dictionary in board.flights():
			_draw_route(route.native, Color("#9469c4"), 0.11, true)

func _draw_route(points: Array, color: Color, width: float, dotted: bool) -> void:
	for index in range(1, points.size()):
		var first := CoolBoard.world(points[index - 1], 0.032 if dotted else 0.019)
		var second := CoolBoard.world(points[index], first.y)
		if dotted:
			var steps := maxi(1, roundi(first.distance_to(second) * 2))
			for dot in steps:
				M.column(_routes, first.lerp(second, (dot + 0.55) / steps), width, width, 0.018, color, 5, true)
		else:
			_beam(_routes, first, second, width, color, true)

func sync_towers(rows: Array) -> void:
	var live := {}
	for row: Dictionary in rows:
		var point: Vector2i = row.cell
		live[point] = true
		var stamp := "%s/%d" % [row.id, row.level]
		if tower_nodes.has(point) and tower_nodes[point].stamp == stamp:
			continue
		var previous: Dictionary = tower_nodes.get(point, {})
		var was_upgraded: bool = previous.get("id", "") == row.id and int(row.level) > 0
		if not previous.is_empty():
			previous.model.queue_free()
		var art := TOWER_ART.mount(row.id, int(row.level) > 0, _buildings, CoolBoard.world(point))
		art["stamp"] = stamp
		tower_nodes[point] = art
		var event := "idle"
		if _tower_sync_initialized:
			event = "upgrade" if was_upgraded else "build"
			sound(event, 0.13 if was_upgraded else 0.11)
		TOWER_ART.play(art, event)
	for point: Vector2i in tower_nodes.keys():
		if not live.has(point):
			tower_nodes[point].model.queue_free()
			tower_nodes.erase(point)
	_tower_sync_initialized = true

func enemy_event(kind: String, event: Dictionary) -> void:
	match kind:
		"spawn":
			var style: String = Session.catalog.enemies[event.type].visual
			var flying: bool = Session.catalog.enemies[event.type].route == "air"
			var root := M.enemy(style)
			var height := 2.0 if flying else 0.07
			root.position = _point(event.pos, height)
			_units.add_child(root)
			var bar := Node3D.new()
			root.add_child(bar)
			bar.rotation.x = -0.82
			bar.position = Vector3(0, 1.82 if style == "boss" else 0.86 if style == "heavy" else 0.58, 0)
			M.box(bar, Vector3.ZERO, Vector3(0.76, 0.095, 0.029), Color("#202b3d"), true)
			var hp := M.box(bar, Vector3(0, 0, 0.02), Vector3(0.70, 0.045, 0.03), Color("#ec927b"), true)
			enemy_nodes[event.id] = {"root": root, "body": root.get_node_or_null("Body"), "bar": hp, "bar_root": bar, "height": height, "max": event.max_hp, "hit": 0.0}
		"handoff":
			var actor: Dictionary = enemy_nodes.get(event.id, {})
			if event.wrapped and not actor.is_empty():
				actor.root.position = _point(event.pos, actor.height)
			_pulse(_point(event.pos, 0.10), ICE, 0.94)
			if event.seat == focus_seat:
				sound("handoff", 0.28)
		"remove":
			if enemy_nodes.has(event.id):
				enemy_nodes[event.id].root.queue_free()
				enemy_nodes.erase(event.id)
			if event.reason == "escaped":
				_pulse(_point(event.pos, 0.10), M.GOLD, 1.34)
				sound("leak", 0.26)
			elif event.reason == "defeated":
				_pulse(_point(event.pos, 0.1), Color("#e37f68"), 0.38)

func shot(event: Dictionary) -> void:
	var origin := _point(event.from, 0.98)
	var target := _point(event.to, 2.12 if event.air else 0.44)
	var color := Color(SEAT_COLORS[event.seat])
	if tower_nodes.has(event.tower):
		var art: Dictionary = tower_nodes[event.tower]
		if art.shot_color is Color:
			color = art.shot_color
		if Vector2(event.tower).is_equal_approx(event.from):
			var head: Node3D = art.aim
			if head != null:
				var level_target := Vector3(target.x, head.global_position.y, target.z)
				if head.global_position.distance_squared_to(level_target) > 0.01:
					head.look_at(level_target, Vector3.UP)
			var muzzle: Node3D = art.muzzle
			if muzzle != null:
				origin = muzzle.global_position
			TOWER_ART.play(art, "fire")
	if enemy_nodes.has(event.id):
		enemy_nodes[event.id].hit = 0.10
	var trace := Node3D.new()
	_effects.add_child(trace)
	if event.style == "mortar":
		var arc := origin.lerp(target, 0.48) + Vector3.UP * 0.64
		_beam(trace, origin, arc, 0.069, color, true)
		_beam(trace, arc, target, 0.069, color, true)
		_pulse(_point(event.to, 0.07), color, 0.59)
	else:
		_beam(trace, origin, target, 0.057 if event.air else 0.039, color.lightened(0.2), true)
	var tween := create_tween()
	tween.tween_interval(0.08)
	tween.tween_callback(trace.queue_free)
	if board.owner(event.tower) == focus_seat:
		sound(event.style, 0.115)

func sound(key: String, cooldown := 0.0) -> void:
	if muted or _audio.is_empty() or _clock - float(_last_sound.get(key, -2.0)) < cooldown:
		return
	var path: String = M.load_manifest().get("audio", {}).get(key, "")
	if path.is_empty() or not ResourceLoader.exists(path, "AudioStream"):
		return
	for player in _audio:
		if not player.playing:
			player.stream = load(path)
			player.play()
			_last_sound[key] = _clock
			return

func _process(delta: float) -> void:
	if camera == null:
		return
	_clock += delta
	var desired := _view_target + Vector3(5.2, 17, 15)
	camera.position = camera.position.lerp(desired, 1.0 - exp(-delta * 10.0))
	camera.size = lerpf(camera.size, _zoom, 1.0 - exp(-delta * 9.0))
	if preview:
		return
	var source: Dictionary = Session.remote_enemies if Session.simulation == null else Session.simulation.enemies
	for id: int in enemy_nodes:
		if not source.has(id):
			continue
		var actor: Dictionary = enemy_nodes[id]
		var data: Dictionary = source[id]
		var root: Node3D = actor.root
		var target := _point(data.pos, actor.height)
		if root.position.distance_squared_to(target) > 0.004:
			var direction := target - root.position
			root.rotation.y = lerp_angle(root.rotation.y, atan2(-direction.x, -direction.z), minf(delta * 16, 1.0))
		root.position = root.position.lerp(target, 1.0 - exp(-delta * 19.0))
		var body: Node3D = actor.body
		if body != null:
			actor.hit = maxf(0, float(actor.hit) - delta)
			body.position.y = sin(_clock * (10.0 if actor.height > 1 else 15.0) + id) * 0.065
			body.scale = Vector3.ONE * (1.14 if actor.hit > 0.0 else 1.0)
			var wing: Node3D = body.get_node_or_null("WingL")
			if wing != null:
				wing.rotation.z = sin(_clock * 13.0 + id) * 0.38
				body.get_node("WingR").rotation.z = -wing.rotation.z
		actor.bar_root.global_basis = camera.global_basis
		var ratio := clampf(data.hp / actor.max, 0, 1)
		actor.bar.scale.x = maxf(0.005, ratio)
		actor.bar.position.x = (ratio - 1.0) * 0.35

func _pulse(point: Vector3, color: Color, radius: float) -> void:
	var pulse := Node3D.new()
	pulse.position = point
	_effects.add_child(pulse)
	_ring(pulse, Vector3.ZERO, radius, color)
	pulse.scale = Vector3.ONE * 0.48
	var tween := create_tween()
	tween.tween_property(pulse, "scale", Vector3.ONE * 1.45, 0.22)
	tween.tween_callback(pulse.queue_free)

func _ring(parent: Node3D, point: Vector3, width: float, color: Color) -> void:
	var shape := TorusMesh.new()
	shape.inner_radius = maxf(0.02, width - 0.036)
	shape.outer_radius = width + 0.036
	shape.rings = 40
	shape.ring_segments = 5
	M.mesh(parent, shape, point, color, true)

func _beam(parent: Node3D, first: Vector3, second: Vector3, width: float, color: Color, glow: bool) -> void:
	var length := first.distance_to(second)
	if length < 0.002:
		return
	var beam := M.box(parent, (first + second) * 0.5, Vector3(width, width, length), color, glow)
	beam.look_at(parent.to_global(second), Vector3.UP)

func _point(value: Vector2, height: float) -> Vector3:
	return Vector3(value.x, height, value.y)

func _clear(group: Node) -> void:
	for child in group.get_children():
		group.remove_child(child)
		child.queue_free()
