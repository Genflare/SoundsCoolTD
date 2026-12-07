extends Node

const UI := preload("res://scripts/ui/toolkit.gd")
const ARENA := preload("res://scenes/arena.tscn")
const GAME_UI := preload("res://scripts/ui/match_hud.gd")

var screen: Control
var backdrop: CoolArena
var hud: CoolMatchHud
var canvas := CanvasLayer.new()
var _page := ""
var _status: Label
var _address: LineEdit
var _port: LineEdit
var _builder_cards: GridContainer
var _roster_scroll: ScrollContainer
var _builder_query := ""
var _builder_family := ""
var _lobby_endpoint: Label
var _lobby_ready: Button
var _lobby_start: Button
var _lobby_random: Button
var _lobby_early: CheckButton
var _lobby_seats: Array[Dictionary] = []
var _lobby_options_by_id := {}
var _builder_buttons := {}

func _ready() -> void:
	if "--smoke" in OS.get_cmdline_user_args():
		return
	get_window().min_size = Vector2i(930, 570)
	add_child(canvas)
	Session.changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	if _page != Session.page:
		_page = Session.page
		_builder_query = ""
		_builder_family = ""
		_roster_scroll = null
		if hud != null:
			hud.set_process(false)
			hud.set_process_unhandled_input(false)
			hud.queue_free()
			hud = null
		if screen != null:
			screen.queue_free()
		screen = Control.new()
		screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		canvas.add_child(screen)
		screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_status = null
		if _page == "arena":
			if backdrop != null:
				backdrop.queue_free()
				backdrop = null
			hud = GAME_UI.new()
			add_child(hud)
			hud.setup(screen)
		else:
			_ensure_backdrop()
			_draw_page()
	elif _page == "lobby":
		_update_lobby()
	elif _page == "arena":
		hud.refresh()
	if _status != null:
		_status.text = Session.status

func _ensure_backdrop() -> void:
	if backdrop == null and Session.catalog.map.has("zones"):
		backdrop = ARENA.instantiate()
		add_child(backdrop)
		backdrop.setup(Session.catalog.map, 1, 0, true)

func _draw_page() -> void:
	match _page:
		"lobby":
			_lobby()
		"connecting", "reconnecting":
			_connecting()
		_:
			_menu()

func _menu() -> void:
	var wash := ColorRect.new()
	wash.color = Color("#10202c", 0.19)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.dock(screen, wash, Vector4(0, 0, 1, 1), Vector4.ZERO)
	var menu := UI.panel(Color("#122433", 0.97), 32)
	UI.dock(screen, menu, Vector4(0, 0.5, 0, 0.5), Vector4(48, -344, 567, 344))
	var content := UI.vbox(12)
	menu.add_child(content)
	content.add_child(UI.label("ECHO PASS", 15, UI.TEAL, true))
	content.add_child(UI.label("Sounds CoolTD", 58, UI.LIGHT, true))
	var description := UI.label("Shape the maze. Defend the pass together.", 20, UI.SOFT)
	content.add_child(description)
	UI.spacer(content, 17)
	content.add_child(UI.button("Solo", Session.solo, true, 57))
	content.add_child(UI.button("Host Co-op", func() -> void: Session.host(_read_port()), false, 52))
	UI.spacer(content, 12)
	content.add_child(UI.label("JOIN BY IP", 14, UI.TEAL, true))
	var fields := UI.hbox()
	content.add_child(fields)
	_address = UI.input("127.0.0.1", 240)
	_address.placeholder_text = "Host IPv4 address"
	_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fields.add_child(_address)
	_port = UI.input(str(Session.DEFAULT_PORT), 94)
	_port.placeholder_text = "UDP port"
	fields.add_child(_port)
	content.add_child(UI.button("Join Co-op", func() -> void: Session.join(_address.text, _read_port()), false, 46))
	if not Session.saved_reconnect.is_empty():
		var reconnect := UI.button("Reconnect to Last Match", Session.reconnect_last, false, 41)
		reconnect.tooltip_text = "%s:%d" % [Session.saved_reconnect.address, Session.saved_reconnect.port]
		content.add_child(reconnect)
	_status = UI.label(Session.status, 15, UI.RED)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 48
	content.add_child(_status)
	UI.flex(content)
	content.add_child(UI.label("Inspired by wintermaulTD", 16, UI.SOFT))
	content.add_child(UI.label("Special thanks to Gorly", 16, UI.SOFT))
	var badge := UI.panel(Color("#14283a", 0.93), 12)
	UI.dock(screen, badge, Vector4(1, 1, 1, 1), Vector4(-363, -82, -35, -35))
	badge.add_child(UI.label("%d WAVES   /   SOLO OR 2–8 CO-OP" % Session.catalog.waves.size(), 16, UI.LIGHT, true))

func _read_port() -> int:
	return int(_port.text) if _port.text.is_valid_int() else 0

func _connecting() -> void:
	var panel := UI.panel()
	UI.dock(screen, panel, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-270, -115, 270, 115))
	var content := UI.vbox(15)
	panel.add_child(content)
	var reconnecting := Session.page == "reconnecting"
	content.add_child(UI.label("Reconnecting" if reconnecting else "Joining Co-op", 34, UI.LIGHT, true))
	_status = UI.label(Session.status, 17, UI.SOFT)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_status)
	content.add_child(UI.button("Back to Menu" if reconnecting else "Cancel", func() -> void: Session.menu()))

func _lobby() -> void:
	var wash := ColorRect.new()
	wash.color = Color("#101e2c", 0.73)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.dock(screen, wash, Vector4(0, 0, 1, 1), Vector4.ZERO)
	var page := UI.panel(Color("#142637", 0.99), 23)
	UI.dock(screen, page, Vector4(0, 0, 1, 1), Vector4(70, 65, -70, -65))
	var column := UI.vbox(15)
	page.add_child(column)
	var top := UI.hbox(12)
	column.add_child(top)
	var title := "Choose your builder" if Session.mode == "solo" else "Co-op lobby"
	top.add_child(UI.label(title, 37, UI.LIGHT, true))
	UI.flex(top)
	top.add_child(UI.button("Back to Menu", func() -> void: Session.menu(), false, 42))
	_lobby_endpoint = UI.label("", 17, UI.SOFT)
	_lobby_endpoint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(_lobby_endpoint)
	var area := UI.hbox(19)
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(area)
	var roster := UI.vbox(11)
	roster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.add_child(roster)
	roster.add_child(UI.label("%d BUILDERS" % Session.catalog.active_factions.size(), 16, UI.TEAL, true))
	_builder_filters(roster)
	_roster_scroll = ScrollContainer.new()
	_roster_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_roster_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roster.add_child(_roster_scroll)
	_builder_cards = GridContainer.new()
	_builder_cards.columns = 2
	_builder_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_builder_cards.add_theme_constant_override("h_separation", 12)
	_builder_cards.add_theme_constant_override("v_separation", 12)
	_roster_scroll.add_child(_builder_cards)
	_draw_builder_cards()
	_lobby_random = UI.button("Random builder  /  +%d gold" % int(Session.catalog.balance.random_bonus),
		func() -> void: Session.submit("select_faction", {"id": "random"}), false, 47)
	_lobby_random.tooltip_text = "Your builder is revealed when the match starts."
	roster.add_child(_lobby_random)
	var seats_panel := UI.panel(Color("#10202f"), 14)
	seats_panel.custom_minimum_size.x = 325
	area.add_child(seats_panel)
	var seats := UI.vbox(8)
	seats_panel.add_child(seats)
	_lobby_options_by_id.clear()
	_lobby_options(seats)
	seats.add_child(UI.label("SEATS", 16, UI.TEAL, true))
	_lobby_seats.clear()
	for index in (1 if Session.mode == "solo" else Session.MAX_PLAYERS):
		var line := UI.hbox()
		var label := UI.label("", 15, UI.LIGHT)
		var detail := UI.label("", 15, UI.SOFT)
		line.add_child(label)
		UI.flex(line)
		line.add_child(detail)
		seats.add_child(line)
		_lobby_seats.append({"label": label, "detail": detail})
	UI.flex(seats)
	_lobby_ready = UI.button("Ready", func() -> void: Session.submit("ready"), false)
	seats.add_child(_lobby_ready)
	_lobby_start = null
	if Session.mode != "guest":
		_lobby_start = UI.button("Start Match", func() -> void: Session.submit("start_match"), true, 48)
		seats.add_child(_lobby_start)
	_status = UI.label(Session.status, 16, UI.RED)
	_status.custom_minimum_size.y = 22
	column.add_child(_status)
	_update_lobby()

func _update_lobby() -> void:
	var own_index := Session.seat_index()
	var own: Dictionary = Session.lobby[own_index]
	var campaign_id: String = Session.settings.campaign
	_lobby_endpoint.text = "%s  ·  %d waves" % [Session.catalog.map.name, Session.catalog.campaign_waves(campaign_id).size()]
	if Session.mode != "solo":
		_lobby_endpoint.text += "  ·  UDP  " + Session.endpoint
	for index in _lobby_seats.size():
		var label: Label = _lobby_seats[index].label
		var detail: Label = _lobby_seats[index].detail
		label.text = "Seat %d" % (index + 1)
		detail.text = "Open"
		detail.add_theme_color_override("font_color", UI.SOFT)
		if index >= Session.lobby.size():
			continue
		var row: Dictionary = Session.lobby[index]
		if index == 0 and Session.mode != "solo":
			label.text += " · Host"
		if index == own_index:
			label.text += " · You"
		if row.random:
			detail.text = "Random"
		else:
			detail.text = "Choosing" if row.faction.is_empty() else Session.catalog.factions[row.faction].name
		if row.ready:
			detail.text += " ✓"
			detail.add_theme_color_override("font_color", UI.TEAL)
	_lobby_ready.text = "Unready" if own.ready else "Ready"
	_lobby_ready.disabled = own.faction.is_empty() and not own.random
	_lobby_random.disabled = own.ready or own.random
	var random_label := "Random selected  ✓" if own.random else "Random builder"
	_lobby_random.text = "%s  /  +%d gold" % [random_label, int(Session.catalog.balance.random_bonus)]
	_lobby_random.add_theme_color_override("font_disabled_color", UI.TEAL if own.random else Color("#7891a5"))
	_lobby_random.add_theme_stylebox_override("disabled", UI.frame(
		Color("#2d504d") if own.random else Color("#1a2c3f"), UI.TEAL if own.random else Color("#273e52"), 9, 9
	))
	if _lobby_start != null:
		_lobby_start.disabled = not Session.can_start()
	_lobby_early.set_pressed_no_signal(Session.settings.early_start)
	for option: String in _lobby_options_by_id:
		var control: Dictionary = _lobby_options_by_id[option]
		var index: int = control.values.find(Session.settings[option])
		if index >= 0:
			control.picker.select(index)
	_update_builder_buttons(own)

func _update_builder_buttons(own: Dictionary) -> void:
	for id: String in _builder_buttons:
		var button: Button = _builder_buttons[id]
		var picked: bool = own.faction == id
		button.text = Session.catalog.factions[id].name + ("  ✓" if picked else "")
		button.disabled = own.ready or own.random
		button.add_theme_stylebox_override("normal", UI.frame(
			Color("#2d554f") if picked else Color("#1e3549"), UI.TEAL if picked else UI.BORDER, 9, 9
		))

func _builder_filters(parent: VBoxContainer) -> void:
	var controls := UI.hbox(8)
	parent.add_child(controls)
	var entry := UI.input(_builder_query, 180)
	entry.placeholder_text = "Search builders or towers"
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(entry)
	entry.text_changed.connect(func(value: String) -> void:
		_builder_query = value
		_refilter()
	)
	var options := OptionButton.new()
	options.custom_minimum_size.x = 135
	controls.add_child(options)
	var families: Array[String] = [""]
	for id: String in Session.catalog.active_factions:
		var family: String = Session.catalog.factions[id].family
		if family not in families:
			families.append(family)
	families.sort()
	for index in families.size():
		options.add_item("All roles" if families[index].is_empty() else families[index])
		if families[index] == _builder_family:
			options.select(index)
	options.item_selected.connect(func(index: int) -> void:
		_builder_family = families[index]
		_refilter()
	)

func _refilter() -> void:
	_draw_builder_cards()
	_roster_scroll.set_deferred("scroll_vertical", 0)

func _draw_builder_cards() -> void:
	_builder_buttons.clear()
	for item in _builder_cards.get_children():
		_builder_cards.remove_child(item)
		item.queue_free()
	var own: Dictionary = Session.lobby[Session.seat_index()]
	var query := _builder_query.strip_edges().to_lower()
	for id: String in Session.catalog.active_factions:
		var faction: Dictionary = Session.catalog.factions[id]
		if not _builder_family.is_empty() and faction.family != _builder_family:
			continue
		var kits := PackedStringArray()
		for kit_id: String in faction.towers:
			kits.append(Session.catalog.towers[kit_id].name)
		var kit_names := "  ·  ".join(kits)
		var searchable := "%s %s %s %s" % [faction.name, faction.family, faction.description, kit_names]
		if not query.is_empty() and query not in searchable.to_lower():
			continue
		var card := UI.panel(Color("#1a3043"), 12)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_builder_cards.add_child(card)
		var contents := UI.vbox(7)
		card.add_child(contents)
		var chosen := UI.button(faction.name,
			func() -> void: Session.submit("select_faction", {"id": id}), false, 42)
		_builder_buttons[id] = chosen
		contents.add_child(chosen)
		var role := UI.label(faction.description, 15, Color(faction.color))
		role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		role.custom_minimum_size.y = 42
		contents.add_child(role)
		var names := UI.label(kit_names, 14, UI.SOFT)
		names.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		contents.add_child(names)
	if _builder_cards.get_child_count() == 0:
		_builder_cards.add_child(UI.label("No builders match your search.", 17, UI.SOFT))
	_update_builder_buttons(own)

func _lobby_options(parent: VBoxContainer) -> void:
	var campaigns := Session.catalog.campaigns.values()
	var campaign_labels := PackedStringArray()
	var campaign_ids := []
	for campaign: Dictionary in campaigns:
		campaign_ids.append(campaign.id)
		campaign_labels.append("%s  ·  %d waves" % [campaign.name, Session.catalog.campaign_waves(campaign.id).size()])
	_match_option(parent, "campaign", campaign_labels, campaign_ids)
	var row := UI.hbox(8)
	parent.add_child(row)
	var health_labels := PackedStringArray()
	var health_values := []
	for choice: Dictionary in Session.catalog.balance.difficulty_options:
		var label: String = choice.name.trim_prefix("Classic ")
		if not choice.get("use_wave_endurance_scale", false):
			label += " ×%d" % int(choice.health)
		health_labels.append(label)
		health_values.append(choice.health)
	_match_option(row, "hp", health_labels, health_values)
	var lives := PackedStringArray(["Default lives"])
	var lives_values := [0]
	for value: Variant in Session.catalog.balance.lives_options:
		lives.append("%d lives" % int(value))
		lives_values.append(value)
	_match_option(row, "lives", lives, lives_values)
	_lobby_early = CheckButton.new()
	_lobby_early.text = "Allow early wave starts"
	_lobby_early.button_pressed = Session.settings.early_start
	_lobby_early.disabled = Session.mode == "guest"
	_lobby_early.tooltip_text = "The countdown runs automatically. This option enables Start Wave before it expires."
	parent.add_child(_lobby_early)
	_lobby_early.toggled.connect(func(value: bool) -> void:
		Session.submit("settings", {"option": "early_start", "value": value})
	)

func _match_option(parent: Container, option: String, labels: PackedStringArray, values: Array) -> void:
	var picker := OptionButton.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.custom_minimum_size.y = 34
	picker.add_theme_stylebox_override("normal", UI.frame(Color("#1e3549"), UI.BORDER, 8, 8))
	picker.tooltip_text = "Changing match options clears the lobby's Ready states."
	picker.disabled = Session.mode == "guest"
	parent.add_child(picker)
	_lobby_options_by_id[option] = {"picker": picker, "values": values}
	for index in labels.size():
		picker.add_item(labels[index])
		if values[index] == Session.settings[option]:
			picker.select(index)
	picker.item_selected.connect(func(index: int) -> void:
		Session.submit("settings", {"option": option, "value": values[index]})
	)
