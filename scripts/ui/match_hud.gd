class_name CoolMatchHud
extends Node

const UI := preload("res://scripts/ui/toolkit.gd")
const ARENA := preload("res://scenes/arena.tscn")

var world: CoolArena
var screen: Control
var local_seat := 0
var selected := ""
var selected_tile := CoolBoard.INVALID
var cards: Array[Button] = []
var seats: Array[Button] = []
var kit: Array
var campaign_waves: Array
var structures := {}
var _gold: Label
var _lives: Label
var _wave: Label
var _preview: Label
var _detail: Label
var _info: Label
var _toast: Label
var _run: Button
var _upgrade: Button
var _sell: Button
var _mute: Button
var _seat_tag: Label
var _modal: Control
var _notice_clock := 0.0
var _old_phase := ""
var _old_escape := 0
var _local_name := ""

func setup(layer: Control) -> void:
	screen = layer
	local_seat = maxi(0, Session.seat_index())
	var roster: Array = Session.match_state.seats
	var faction: Dictionary = Session.catalog.factions[roster[local_seat].faction]
	kit = faction.towers
	campaign_waves = Session.catalog.campaign_waves(Session.match_state.campaign)
	_local_name = faction.name
	world = ARENA.instantiate()
	add_child(world)
	world.setup(Session.catalog.map, roster.size(), local_seat)
	Session.enemy_update.connect(world.enemy_event)
	Session.effects.connect(world.shot)
	Session.notice.connect(_notice)
	_header()
	_seat_selector(roster.size())
	_build_deck()
	var status := UI.panel(Color("#132436", 0.94), 9)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.dock(screen, status, Vector4(0.5, 1, 0.5, 1), Vector4(-255, -238, 255, -198))
	_toast = UI.label("", 16, UI.GOLD, true)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_child(_toast)
	status.hide()
	refresh()
	if roster[local_seat].random and Session.match_state.phase == CoolMatch.PREP and Session.match_state.wave == 0:
		_notice("Random builder  ·  %s" % _local_name)

func _header() -> void:
	var header := UI.panel(Color("#122433", 0.98), 12)
	UI.dock(screen, header, Vector4(0, 0, 1, 0), Vector4(22, 19, -22, 97))
	var row := UI.hbox(15)
	header.add_child(row)
	var map_name := UI.vbox(1)
	map_name.add_child(UI.label("ECHO PASS", 24, UI.LIGHT, true))
	_seat_tag = UI.label("", 15, UI.SOFT)
	map_name.add_child(_seat_tag)
	row.add_child(map_name)
	UI.flex(row)
	_gold = _stat(row, "GOLD", UI.GOLD)
	_lives = _stat(row, "SHARED LIVES", UI.RED)
	_wave = _stat(row, "WAVE", UI.TEAL)
	UI.flex(row)
	_mute = UI.button("Sound On", _toggle_sound, false, 39)
	_mute.custom_minimum_size.x = 108
	row.add_child(_mute)
	row.add_child(UI.button("Menu", _leave_dialog, false, 39))

func _stat(row: HBoxContainer, title: String, color: Color) -> Label:
	var column := UI.vbox(1)
	column.custom_minimum_size.x = 113
	column.add_child(UI.label(title, 13, UI.SOFT, true))
	var value := UI.label("", 27, color, true)
	column.add_child(value)
	row.add_child(column)
	return value

func _seat_selector(count: int) -> void:
	var row := UI.hbox(6)
	UI.dock(screen, row, Vector4(0, 0, 0, 0), Vector4(22, 109, 610, 149))
	for seat in count:
		var item := UI.button("F%d" % (seat + 1), func() -> void: _focus(seat), seat == local_seat, 39)
		item.custom_minimum_size.x = 55
		row.add_child(item)
		seats.append(item)

func _build_deck() -> void:
	var deck := UI.panel(Color("#142637", 0.98), 14)
	UI.dock(screen, deck, Vector4(0, 1, 1, 1), Vector4(22, -184, -22, -18))
	var horizontal := UI.hbox(20)
	deck.add_child(horizontal)
	var arsenal := UI.vbox(7)
	arsenal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	horizontal.add_child(arsenal)
	var line := UI.hbox(10)
	arsenal.add_child(line)
	line.add_child(UI.label(_local_name.to_upper(), 17, UI.TEAL, true))
	UI.flex(line)
	line.add_child(UI.label("Click a tower, then a tile  ·  Esc clears selection", 14, UI.SOFT))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	arsenal.add_child(scroll)
	var strip := UI.hbox(7)
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(strip)
	for index in kit.size():
		var id: String = kit[index]
		var stats: Dictionary = Session.catalog.tower_stats(id, false)
		var caption := "%s%s  ·  %d g\n%s  /  %s" % [
			"%d  " % (index + 1) if index < 9 else "", stats.name, stats.cost, _target_label(stats.target), stats.damage_type.capitalize()
		]
		var item := UI.button(caption, func() -> void: _choose(id), false, 65)
		item.tooltip_text = stats.role + "\n" + _stats_text(stats)
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		strip.add_child(item)
		cards.append(item)
	_detail = UI.label("", 14, UI.SOFT)
	_detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	arsenal.add_child(_detail)
	var actions := UI.vbox(7)
	actions.custom_minimum_size.x = 400
	horizontal.add_child(actions)
	_preview = UI.label("", 17, UI.LIGHT, true)
	actions.add_child(_preview)
	_info = UI.label("", 14, UI.SOFT)
	_info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	actions.add_child(_info)
	var buttons := UI.hbox(7)
	actions.add_child(buttons)
	_upgrade = UI.button("Upgrade", _upgrade_selected, false, 40)
	_sell = UI.button("Sell", _sell_selected, false, 40)
	_upgrade.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(_upgrade)
	buttons.add_child(_sell)
	_run = UI.button("Start Wave", func() -> void: Session.submit("start_wave"), true, 39)
	actions.add_child(_run)

func refresh() -> void:
	var state: Dictionary = Session.match_state
	var phase: String = state.phase
	var wave: Dictionary = campaign_waves[state.wave]
	_gold.text = "%d g" % state.gold[local_seat]
	_lives.text = str(state.lives)
	_wave.text = "%02d / %02d" % [state.wave + 1, campaign_waves.size()]
	_seat_tag.text = "Viewing zone %d  ·  Your zone %d" % [world.focus_seat + 1, local_seat + 1]
	var units := PackedStringArray()
	var air := false
	for group: Dictionary in wave.main:
		var definition: Dictionary = Session.catalog.enemies[group.enemy]
		units.append("%d %s" % [group.count, definition.name])
		air = air or definition.route == "air"
	_preview.text = "%s  ·  %s" % ["Incoming air" if air else "Wave %02d" % int(wave.number), wave.name]
	_preview.add_theme_color_override("font_color", Color("#e1c0fb") if air else UI.LIGHT)
	var summary := " + ".join(units)
	if seats.size() > 1:
		summary += " per zone"
	if not air and phase == CoolMatch.PREP:
		var air_wave := _next_air_wave(int(state.wave))
		if air_wave > 0:
			summary += "  ·  Next air wave %d" % air_wave
	_info.text = summary
	_info.tooltip_text = summary
	structures.clear()
	for row: Dictionary in state.towers:
		structures[row.cell] = row
	world.sync_paths(state.paths, air)
	world.sync_towers(state.towers)
	for index in seats.size():
		var caption := "F%d" % (index + 1)
		if not state.seats[index].connected:
			caption += " ·"
		seats[index].text = caption
		seats[index].tooltip_text = "Zone %d · %s" % [
			index + 1, Session.catalog.factions[state.seats[index].faction].name
		]
		if not state.seats[index].connected:
			seats[index].tooltip_text += " · Disconnected. Seat held for reconnect."
		var active := index == world.focus_seat
		seats[index].add_theme_color_override("font_color", UI.INK if active else UI.LIGHT)
		seats[index].add_theme_stylebox_override("normal", UI.frame(UI.TEAL if active else UI.PANEL, UI.BORDER, 8, 8))
	var prepare := phase == CoolMatch.PREP
	for index in cards.size():
		cards[index].disabled = not state.build_open or world.focus_seat != local_seat
		var picked: bool = kit[index] == selected
		var fill := Color("#2c504d") if picked else Color("#1e3549")
		cards[index].add_theme_stylebox_override("normal", UI.frame(fill, UI.TEAL if picked else UI.BORDER, 9, 9))
	_run.disabled = not prepare or Session.mode == "guest" or not state.early_start
	if prepare:
		if _run.disabled:
			_run.text = "Wave begins in %ds" % state.prep
		else:
			_run.text = "Start Wave  ·  %ds  [Space]" % state.prep
	else:
		_run.text = "Wave in progress" if phase == CoolMatch.WAVE else "Match complete"
	_selection_details(state.build_open)
	if phase != _old_phase:
		if phase == CoolMatch.WAVE:
			world.sound("wave")
		elif phase == CoolMatch.RESULT:
			world.sound("win" if state.won else "loss")
			_results()
		_old_phase = phase
	if state.escaped > _old_escape:
		_notice("Enemy escaped  ·  %d shared lives left" % state.lives)
		_old_escape = state.escaped

func _selection_details(build_open: bool) -> void:
	var owned: Dictionary = structures.get(selected_tile, {})
	var active: bool = not owned.is_empty() and owned.seat == local_seat
	_sell.disabled = not active or not build_open
	_upgrade.disabled = not active or not build_open or int(owned.get("level", 1)) == 1
	_sell.text = "Sell"
	_upgrade.text = "Upgrade"
	_upgrade.tooltip_text = ""
	if active:
		var stats := Session.catalog.tower_stats(owned.id, owned.level > 0)
		var base := Session.catalog.tower_stats(owned.id, false)
		var improved := Session.catalog.tower_stats(owned.id, true)
		_detail.text = "%s%s  ·  %s" % [base.name, " II" if owned.level else "", _stats_text(stats)]
		var spent: int = int(base.cost) + (int(improved.cost) if owned.level else 0)
		_sell.text = "Sell  +%d g" % floori(spent * float(Session.catalog.balance.sell_fraction))
		_upgrade.text = "Upgrade  %d g" % int(improved.cost) if not owned.level else "Fully upgraded"
		_upgrade.tooltip_text = "%s → %s" % [_stats_text(base), _stats_text(improved)]
	elif not selected.is_empty():
		var stats := Session.catalog.tower_stats(selected, false)
		_detail.text = "%s  ·  %s  ·  %s" % [stats.name, stats.role, _stats_text(stats)]
	else:
		_detail.text = "Choose a tower to see its range, or click a built tower to upgrade or sell."

func _next_air_wave(after: int) -> int:
	for index in range(after + 1, campaign_waves.size()):
		for group: Dictionary in campaign_waves[index].main:
			if Session.catalog.enemies[group.enemy].route == "air":
				return index + 1
	return -1

func _target_label(value: String) -> String:
	return "Ground + air" if value == "both" else value.capitalize()

func _stats_text(stats: Dictionary) -> String:
	return "%.1f avg dmg  /  %.2fs  /  %.1f range" % [stats.damage, stats.cooldown, stats.range]

func _focus(seat: int) -> void:
	world.focus(seat)
	selected = ""
	selected_tile = CoolBoard.INVALID
	refresh()

func _choose(id: String) -> void:
	if Session.match_state.build_open and world.focus_seat == local_seat:
		selected = "" if selected == id else id
		selected_tile = CoolBoard.INVALID
		refresh()

func _upgrade_selected() -> void:
	Session.submit("upgrade_tower", {"cell": selected_tile})

func _sell_selected() -> void:
	Session.submit("sell_tower", {"cell": selected_tile})

func _toggle_sound() -> void:
	world.muted = not world.muted
	_mute.text = "Sound Off" if world.muted else "Sound On"
	if world.muted:
		for child in world.get_children():
			if child is AudioStreamPlayer:
				child.stop()

func _process(delta: float) -> void:
	if _toast == null or Session.page != "arena" or not Session.match_state.has("build_open"):
		return
	_notice_clock -= delta
	if _notice_clock <= 0.0:
		_toast.get_parent().hide()
	if _modal != null or get_viewport().gui_get_hovered_control() != null:
		world.hover(CoolBoard.INVALID, 0, false)
		return
	var point := world.cell_under_pointer(get_viewport().get_mouse_position())
	var owner := world.board.owner(point)
	var reach := 0.0
	var legal := false
	if owner == local_seat:
		legal = not structures.has(point) and not world.board.reserved(point, owner) and Session.match_state.build_open
		var occupied: Dictionary = structures.get(point, {})
		if not occupied.is_empty():
			reach = Session.catalog.tower_stats(occupied.id, occupied.level > 0).range
		elif not selected.is_empty():
			reach = float(Session.catalog.towers[selected].range)
			legal = legal and int(Session.match_state.gold[local_seat]) >= int(Session.catalog.towers[selected].cost)
	world.hover(point, reach, legal)

func _unhandled_input(event: InputEvent) -> void:
	if world == null or Session.page != "arena":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and Session.match_state.phase != CoolMatch.RESULT:
			if _modal != null:
				_close_modal()
			elif not selected.is_empty() or selected_tile != CoolBoard.INVALID:
				selected = ""
				selected_tile = CoolBoard.INVALID
				refresh()
			else:
				_leave_dialog()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_SPACE and _modal == null and not _run.disabled:
			Session.submit("start_wave")
			get_viewport().set_input_as_handled()
		elif event.keycode >= KEY_F1 and event.keycode <= KEY_F8 and _modal == null:
			var seat: int = event.keycode - KEY_F1
			if seat < seats.size():
				_focus(seat)
				get_viewport().set_input_as_handled()
		elif event.keycode >= KEY_1 and event.keycode <= KEY_9 and _modal == null:
			var index: int = event.keycode - KEY_1
			if index < kit.size():
				_choose(kit[index])
				get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion and _modal == null and (event.button_mask & MOUSE_BUTTON_MASK_MIDDLE) != 0:
		world.pan(event.relative)
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventMouseButton or not event.pressed or _modal != null:
		return
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			world.zoom(-1.3)
		MOUSE_BUTTON_WHEEL_DOWN:
			world.zoom(1.3)
		MOUSE_BUTTON_RIGHT:
			selected = ""
			selected_tile = CoolBoard.INVALID
			refresh()
		MOUSE_BUTTON_LEFT:
			var point := world.cell_under_pointer(event.position)
			if structures.has(point):
				if structures[point].seat == local_seat:
					selected = ""
					selected_tile = point
					refresh()
				else:
					_notice("This tower belongs to zone %d." % (structures[point].seat + 1))
			elif not selected.is_empty():
				Session.submit("place_tower", {"cell": point, "tower": selected})
			else:
				selected_tile = CoolBoard.INVALID
				refresh()
		_:
			return
	get_viewport().set_input_as_handled()

func _notice(message: String) -> void:
	_toast.text = message
	_toast.get_parent().show()
	_notice_clock = 3.5

func _new_modal(title: String, tint: Color) -> VBoxContainer:
	_close_modal()
	var shade := ColorRect.new()
	shade.color = Color("#0d1926", 0.79)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	UI.dock(screen, shade, Vector4(0, 0, 1, 1), Vector4.ZERO)
	_modal = shade
	var panel := UI.panel(Color("#172b3f"), 25)
	UI.dock(shade, panel, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-280, -142, 280, 142))
	var column := UI.vbox(13)
	panel.add_child(column)
	column.add_child(UI.label(title, 36, tint, true))
	return column

func _close_modal() -> void:
	if _modal != null:
		_modal.queue_free()
		_modal = null

func _leave_dialog() -> void:
	if _modal != null:
		return
	var column := _new_modal("Leave this match?", UI.LIGHT)
	var message := "The session ends for all players when the host leaves." if Session.mode == "host" else "Return to the main menu."
	column.add_child(UI.label(message, 16, UI.SOFT))
	UI.flex(column)
	column.add_child(UI.button("Keep Playing", _close_modal, true))
	column.add_child(UI.button("Back to Menu", func() -> void: Session.menu()))

func _results() -> void:
	var state: Dictionary = Session.match_state
	var title := "The pass holds" if state.won else "The pass fell"
	var tint := UI.TEAL if state.won else UI.RED
	var column := _new_modal(title, tint)
	column.add_child(UI.label("%d waves cleared  ·  %d defeated  ·  %d leaks" % [state.cleared, state.defeated, state.escaped], 21, UI.LIGHT, true))
	column.add_child(UI.label("%d shared lives remaining" % state.lives, 16, UI.SOFT))
	UI.flex(column)
	if Session.mode != "guest":
		column.add_child(UI.button("Play Again", func() -> void: Session.submit("play_again"), true))
	else:
		column.add_child(UI.label("The host can open a rematch.", 16, UI.SOFT))
	column.add_child(UI.button("Back to Menu", func() -> void: Session.menu()))
