extends SceneTree

var app: Node
var session: Node

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(1280, 800)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	session = root.get_node("Session")
	await create_timer(0.8).timeout
	var arguments := OS.get_cmdline_user_args()
	if not arguments.is_empty():
		if arguments[0] == "solo-random":
			await _solo_random()
		else:
			await _co_op(arguments[0])
		return
	await _capture("menu")
	await _click_button("Solo")
	var builder_count: int = app._builder_cards.get_child_count()
	if builder_count != 47:
		print("FAIL builder picker displays ", builder_count, " entries")
		quit(1)
		return
	app._builder_query = "Aster"
	app._refilter()
	if app._builder_cards.get_child_count() != 1 or _find_button(app.screen, "Aster Observatory") == null:
		print("FAIL builder filter did not isolate Aster Observatory")
		quit(1)
		return
	app._builder_query = ""
	app._refilter()
	await _capture("builders")
	await _click_button("Allow early wave starts")
	await _click_button("Hearthward")
	await _click_button("Ready")
	await _click_button("Start Match")
	if session.page != "arena":
		quit(1)
		return
	var world: Node3D = app.hud.world
	await create_timer(0.45).timeout
	await _click_button("1  Boltpost")
	var zone: Dictionary = world.board.zones[0]
	for offset in [Vector2i(4, 4), Vector2i(4, 5), Vector2i(4, 6), Vector2i(7, 7), Vector2i(8, 8)]:
		var point: Vector2i = zone.rect.position + offset
		var screen: Vector2 = world.camera.unproject_position(CoolBoard.world(point))
		await _click_at(screen)
	if session.match_state.towers.size() != 5:
		print("FAIL: only ", session.match_state.towers.size(), " mouse placements")
		quit(1)
		return
	await _capture("preparation")
	await _click_button("Start Wave")
	await create_timer(2.55).timeout
	await _capture("combat")
	print("PASS Normal UI clicks placed five towers and started a wave.")
	quit()

func _solo_random() -> void:
	await _click_button("Solo")
	await _click_button("Hearthward")
	await _click_button("Random builder")
	if not _random_lobby(0):
		print("FAIL Solo Random was not visibly selected and hidden")
		quit(1)
		return
	await _capture("random-lobby")
	await _click_button("Ready")
	await _click_button("Start Match")
	if not _random_revealed():
		print("FAIL Solo Random did not reveal the builder and award gold")
		quit(1)
		return
	print("PASS Solo Random showed a selection, then revealed the builder with the bonus in the arena")
	quit()

func _co_op(role: String) -> void:
	var hosting := role == "host"
	app._port.text = "7352"
	await _click_button("Host Co-op" if hosting else "Join Co-op")
	if not await _wait_for(func() -> bool: return session.page == "lobby" and session.lobby.size() == 2):
		quit(1)
		return
	if not session.settings.early_start:
		print("FAIL Co-op lobby did not enable host early starts")
		quit(1)
		return
	var faction_id := "hearthward" if hosting else "stormthread"
	await _click_button("Hearthward" if hosting else "Stormthread")
	if not await _wait_for(func() -> bool: return session.lobby[session.seat_index()].faction == faction_id):
		print("FAIL Builder selection did not replicate")
		quit(1)
		return
	if not hosting:
		await _click_button("Random builder")
		if not await _wait_for(func() -> bool: return _random_lobby(1)):
			quit(1)
			return
	elif not await _wait_for(func() -> bool:
		return session.lobby[1].random and session.lobby[1].faction.is_empty() and app._lobby_seats[1].detail.text.begins_with("Random")
	):
		quit(1)
		return
	await _click_button("Ready")
	if not await _wait_for(func() -> bool:
		return session.page == "arena" or session.lobby[session.seat_index()].ready
	):
		print("FAIL Ready signal did not replicate")
		quit(1)
		return
	if hosting:
		if not await _wait_for(func() -> bool: return session.can_start()):
			quit(1)
			return
		await _click_button("Start Match")
	if not await _wait_for(func() -> bool: return session.page == "arena"):
		quit(1)
		return
	if (not hosting and not _random_revealed()) or (hosting and (
		not session.match_state.seats[1].random or not session.catalog.active_factions.has(session.match_state.seats[1].faction)
	)):
		print("FAIL The random builder was missing when the arena loaded")
		quit(1)
		return
	var world: Node3D = app.hud.world
	var away := 1 if hosting else 0
	await _press_key(KEY_F1 + away)
	if world.focus_seat != away:
		print("FAIL Function key did not switch to the other zone")
		quit(1)
		return
	await _press_key(KEY_F1 + session.seat_index())
	if world.focus_seat != session.seat_index():
		print("FAIL Function key did not return to the owned zone")
		quit(1)
		return
	if hosting:
		await _click_button("1  Boltpost")
		var cell: Vector2i = world.board.zones[0].rect.position + Vector2i(4, 4)
		await _click_at(world.camera.unproject_position(CoolBoard.world(cell)))
	if not await _wait_for(func() -> bool: return session.match_state.get("towers", []).size() == 1):
		quit(1)
		return
	if hosting:
		await _capture("co-op")
		await _click_button("Start Wave")
	if not await _wait_for(func() -> bool:
		return session.match_state.get("phase") == CoolMatch.WAVE and session.match_state.get("wave") == 0
	):
		quit(1)
		return
	if not await _wait_for(func() -> bool:
		return not (session.simulation.enemies if hosting else session.remote_enemies).is_empty()
	):
		quit(1)
		return
	if hosting:
		await create_timer(0.4).timeout
		await _click_button("Menu")
		await _click_button("Back to Menu")
		if not await _wait_for(func() -> bool: return session.page == "menu"):
			quit(1)
			return
	else:
		if not await _wait_for(func() -> bool: return session.page == "menu" and "host ended" in session.status):
			quit(1)
			return
	print("PASS ", role, " verified the Random lobby and arena, switched zones and started the wave")
	quit()

func _random_lobby(seat: int) -> bool:
	var row: Dictionary = session.lobby[seat]
	return row.random and row.faction.is_empty() and app._lobby_random.text.begins_with("Random selected") \
		and app._lobby_random.disabled and not app._lobby_ready.disabled and app._lobby_seats[seat].detail.text == "Random"

func _random_revealed() -> bool:
	if session.page != "arena":
		return false
	var seat: int = session.seat_index()
	var row: Dictionary = session.match_state.seats[seat]
	if not row.random or not session.catalog.active_factions.has(row.faction):
		return false
	var builder: Dictionary = session.catalog.factions[row.faction]
	return app.hud._local_name == builder.name and app.hud._toast.text.contains(builder.name) \
		and session.match_state.gold[seat] == session.catalog.balance.starting_gold + session.catalog.balance.random_bonus

func _press_key(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	root.push_input(key, true)
	await process_frame

func _wait_for(check: Callable, seconds := 10.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if check.call():
			return true
		await create_timer(0.10).timeout
	print("FAIL UI timeout. Page ", session.page, " status ", session.status, " settings ", session.settings, " lobby ", session.lobby)
	return false

func _capture(name: String) -> void:
	await RenderingServer.frame_post_draw
	var file := "res://build/%s.png" % name
	root.get_texture().get_image().save_png(file)
	print("Captured ", file)

func _click_button(name: String) -> void:
	var button := _find_button(app.screen, name)
	if button == null:
		print("No button ", name)
		return
	await _click_at(button.get_global_rect().get_center())

func _click_at(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event, true)
	var release := event.duplicate()
	release.pressed = false
	root.push_input(release, true)
	await process_frame
	await process_frame

func _find_button(parent: Node, name: String) -> Button:
	for child in parent.get_children():
		if child is Button and child.text.begins_with(name):
			return child
		var result := _find_button(child, name)
		if result != null:
			return result
	return null
