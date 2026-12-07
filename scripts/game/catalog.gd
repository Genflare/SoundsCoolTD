class_name CoolCatalog
extends RefCounted

const FILES = {
	"balance": "res://data/balance.json",
	"map": "res://data/maps/echo_pass.json",
	"factions": "res://data/factions/roster.json",
	"towers": "res://data/towers/roster.json",
	"enemies": "res://data/enemies/roster.json",
	"archive_30": "res://data/waves/echo_pass.json",
	"archive_40": "res://data/waves/archive_40.json"
}
const TOWER_EFFECT_STYLES = ["bolt", "mortar", "spire"]
const TOWER_DATA := "res://data/towers/"
const ENEMY_VISUALS = ["scout", "runner", "heavy", "flyer", "boss"]

var balance: Dictionary
var map: Dictionary
var factions: Dictionary
var towers: Dictionary
var enemies: Dictionary
var waves: Array
var wave_sets := {}
var campaigns: Dictionary
var active_factions: Array[String] = []
var errors: PackedStringArray = []
var content_hash := ""

func load_all() -> bool:
	var raw := {}
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	for key: String in FILES:
		var path: String = FILES[key]
		var expected := TYPE_DICTIONARY if key in ["balance", "map"] else TYPE_ARRAY
		var value: Variant = _read_definition(path, expected, digest)
		if value != null:
			raw[key] = value
	if not errors.is_empty():
		return false
	balance = raw.balance
	map = CoolLayout.generate(raw.map, errors)
	factions = _index(raw.factions, "Faction")
	towers = _load_towers(raw.towers, digest)
	enemies = _index(raw.enemies, "Enemy")
	wave_sets = {"archive_30": raw.archive_30, "archive_40": raw.archive_40}
	campaigns = _index(balance.get("campaign_options", []) if balance.get("campaign_options") is Array else [], "Campaign")
	waves = wave_sets.get(balance.get("default_campaign", ""), [])
	_validate_campaigns()
	_validate_balance()
	_validate_towers()
	_validate_factions()
	_validate_enemies()
	for id: String in wave_sets:
		_validate_waves(wave_sets[id], id)
	_validate_map()
	content_hash = digest.finish().hex_encode()
	return errors.is_empty()

func _read_definition(path: String, expected: int, digest: HashingContext) -> Variant:
	var source := FileAccess.get_file_as_string(path)
	digest.update(path.to_utf8_buffer())
	digest.update(source.to_utf8_buffer())
	var parser := JSON.new()
	if parser.parse(source) != OK:
		errors.append("%s:%d %s" % [path, parser.get_error_line(), parser.get_error_message()])
		return null
	if typeof(parser.data) != expected:
		errors.append("%s has the wrong top-level type." % path)
		return null
	return parser.data

func _load_towers(ids: Array, digest: HashingContext) -> Dictionary:
	var catalog := {}
	var pattern := RegEx.create_from_string("^[a-z0-9_]+$")
	for entry: Variant in ids:
		if entry is not String or pattern.search(entry) == null:
			errors.append("Tower roster contains an invalid ID.")
			continue
		var id: String = entry
		if catalog.has(id):
			errors.append("Tower roster ID %s is duplicated." % id)
			continue
		var path := TOWER_DATA + id + ".json"
		var row: Variant = _read_definition(path, TYPE_DICTIONARY, digest)
		if row == null:
			continue
		if row.get("id") != id:
			errors.append("%s must declare ID '%s'." % [path, id])
			continue
		catalog[id] = row
	return catalog

func _index(rows: Array, label: String) -> Dictionary:
	var result := {}
	for row: Variant in rows:
		if row is not Dictionary or row.get("id", "") is not String or row.get("id", "").is_empty():
			errors.append("%s has a missing or invalid ID." % label)
			continue
		var id: String = row.id
		if result.has(id):
			errors.append("%s ID %s is duplicated." % [label, id])
			continue
		result[id] = row
	return result

func _number(row: Dictionary, key: String, min_value: float, max_value: float, context: String, whole := false) -> bool:
	var value: Variant = row.get(key)
	if (value is int or value is float) and is_finite(float(value)) and value >= min_value and value <= max_value and (not whole or float(value) == floorf(value)):
		return true
	errors.append("%s has an invalid %s." % [context, key])
	return false

func _text(row: Dictionary, key: String, context: String) -> void:
	if row.get(key) is not String or row[key].strip_edges().is_empty():
		errors.append("%s needs %s." % [context, key])

func _enabled(row: Dictionary, context: String) -> bool:
	if row.get("enabled") is bool:
		return row.enabled
	errors.append("%s needs a boolean enabled flag." % context)
	return false

func _validate_balance() -> void:
	_text(balance, "revision", "Balance")
	for key in ["random_bonus", "starting_gold", "wave_gold", "wave_gold_step"]:
		_number(balance, key, 0, 100000, "Balance", true)
	for key in ["spawn_delay", "spawn_guard_seconds"]:
		_number(balance, key, 0.01, 300, "Balance")
	_number(balance, "hp_multiplier", 0.01, 50, "Balance")
	if balance.get("live_building") is not bool:
		errors.append("Balance needs a boolean live_building flag.")
	var options: Variant = balance.get("difficulty_options")
	var lives: Variant = balance.get("lives_options")
	if options is not Array or options.is_empty():
		errors.append("Balance needs health presets.")
	else:
		var has_default := false
		for option: Variant in options:
			if option is not Dictionary:
				errors.append("Health presets need name and health fields.")
				continue
			_text(option, "name", "Health preset")
			if option.has("use_wave_endurance_scale") and option.use_wave_endurance_scale is not bool:
				errors.append("Health presets need a boolean use_wave_endurance_scale flag.")
			if option.has("endurance"):
				_number(option, "endurance", 0.01, 5, "Health preset")
			if _number(option, "health", 0.01, 50, "Health preset") and option.health == balance.get("hp_multiplier"):
				has_default = true
		if not has_default:
			errors.append("Health presets must include hp_multiplier.")
	if lives is not Array or lives.is_empty():
		errors.append("Balance needs lives presets.")
	else:
		for life: Variant in lives:
			_number({"lives": life}, "lives", 1, 1000, "Lives preset", true)
	_number(balance, "armor_coefficient", 0, 1, "Balance")
	var order: Variant = balance.get("armor_order")
	var matrix: Variant = balance.get("damage_matrix")
	if order is not Array or order.size() != 8 or matrix is not Dictionary:
		errors.append("Balance needs an armor order and damage matrix.")
	else:
		var unique := {}
		for kind: Variant in order:
			if kind is not String or kind.is_empty() or unique.has(kind):
				errors.append("Balance armor types must have unique names.")
			else:
				unique[kind] = true
		for attack: String in ["hero", "magic", "normal", "pierce", "siege", "spells", "chaos"]:
			var amounts: Variant = matrix.get(attack)
			if amounts is not Array or amounts.size() != order.size():
				errors.append("Balance damage matrix is missing the %s row." % attack)
				continue
			for amount: Variant in amounts:
				_number({"amount": amount}, "amount", 0, 50, attack)
	for key in ["max_slow", "sell_fraction"]:
		_number(balance, key, 0, 1 if key == "sell_fraction" else 0.95, "Balance")
	for key in ["lives_by_players", "native_delay_by_players"]:
		var values: Variant = balance.get(key)
		if values is not Array or values.size() != 8:
			errors.append("Balance %s must have eight player-count values." % key)
			continue
		for value: Variant in values:
			_number({key: value}, key, 1 if key == "lives_by_players" else 0, 1000 if key == "lives_by_players" else 60, "Balance", key == "lives_by_players")

func _validate_towers() -> void:
	for id: String in towers:
		var row: Dictionary = towers[id]
		_enabled(row, id)
		_text(row, "name", id)
		_text(row, "role", id)
		if row.get("target") not in ["ground", "air", "both"] or row.get("visual") not in TOWER_EFFECT_STYLES:
			errors.append("%s has an unknown target or tower effect style." % id)
		_validate_tower_stats(row, id)
		if row.get("upgrade") is Dictionary:
			var upgraded := row.duplicate()
			upgraded.merge(row.upgrade, true)
			for key in row.upgrade:
				if key not in ["cost", "range", "damage", "cooldown", "slow", "slow_time", "splash", "chain", "chain_range", "chain_scale", "damage_type", "damage_base", "damage_dice", "damage_sides", "extra_targets", "burn_damage", "burn_time", "shred", "shred_time"]:
					errors.append("%s upgrade cannot override %s." % [id, key])
			_number(row.upgrade, "cost", 1, 100000, id + " upgrade", true)
			_validate_tower_stats(upgraded, id + " upgrade")
		else:
			errors.append("%s needs an upgrade." % id)

func _validate_tower_stats(row: Dictionary, id: String) -> void:
	_number(row, "cost", 1, 100000, id, true)
	_number(row, "range", 0.1, 64, id)
	_number(row, "damage", 0.01, 100000, id)
	_number(row, "cooldown", 0.05, 60, id)
	var matrix: Variant = balance.get("damage_matrix")
	if matrix is Dictionary and not matrix.has(row.get("damage_type", "chaos")):
		errors.append("%s has an unknown damage type." % id)
	if row.has("damage_base"):
		_number(row, "damage_base", 0, 100000, id)
		_number(row, "damage_dice", 1, 20, id, true)
		_number(row, "damage_sides", 1, 1000, id, true)
	if row.has("slow") or row.has("slow_time"):
		_number(row, "slow", 0, 0.95, id)
		_number(row, "slow_time", 0.01, 60, id)
	if row.has("splash"):
		_number(row, "splash", 0, 30, id)
	if row.has("extra_targets"):
		_number(row, "extra_targets", 1, 12, id, true)
	if row.has("burn_damage") or row.has("burn_time"):
		_number(row, "burn_damage", 0.01, 100000, id)
		_number(row, "burn_time", 0.01, 60, id)
	if row.has("shred") or row.has("shred_time"):
		_number(row, "shred", 0.01, 500, id)
		_number(row, "shred_time", 0.01, 60, id)
	if row.has("chain") or row.has("chain_range") or row.has("chain_scale"):
		_number(row, "chain", 1, 10, id, true)
		_number(row, "chain_range", 0.01, 30, id)
		_number(row, "chain_scale", 0.01, 1, id)

func _validate_factions() -> void:
	for id: String in factions:
		var row: Dictionary = factions[id]
		_text(row, "name", id)
		_text(row, "description", id)
		_text(row, "family", id)
		if row.get("color") is not String or not Color.html_is_valid(row.color):
			errors.append("%s needs a valid color." % id)
		if not _enabled(row, id):
			continue
		active_factions.append(id)
		if row.get("towers") is not Array or row.towers.is_empty():
			errors.append("%s needs at least one tower." % id)
			continue
		var seen := {}
		var targets := []
		for tower_id: Variant in row.towers:
			if tower_id is not String or not towers.has(tower_id) or not towers[tower_id].get("enabled", false) or seen.has(tower_id):
				errors.append("%s has a missing, retired, or duplicate tower %s." % [id, tower_id])
				continue
			seen[tower_id] = true
			targets.append(towers[tower_id].get("target"))
		if "both" not in targets and ("ground" not in targets or "air" not in targets):
			errors.append("%s needs ground and air coverage." % id)
	if active_factions.is_empty():
		errors.append("Enable at least one faction.")

func _validate_enemies() -> void:
	for id: String in enemies:
		var row: Dictionary = enemies[id]
		_enabled(row, id)
		_text(row, "name", id)
		if row.get("route") not in ["air", "ground"] or row.get("visual") not in ENEMY_VISUALS:
			errors.append("%s has an unknown route or enemy visual." % id)
		_number(row, "hp", 1, 1000000, id)
		_number(row, "speed", 0.1, 30, id)
		_number(row, "bounty", 0, 10000, id, true)

func _validate_campaigns() -> void:
	if not campaigns.has(balance.get("default_campaign", "")):
		errors.append("Balance needs an enabled default campaign.")
	for id: String in campaigns:
		var row: Dictionary = campaigns[id]
		if not wave_sets.has(id):
			errors.append("Campaign %s needs a wave file." % id)
		_text(row, "name", id)
		for key in ["first_prep", "later_prep"]:
			_number(row, key, 0.01, 300, id)
		if row.has("enemy_speed_cap"):
			_number(row, "enemy_speed_cap", 0.1, 50, id)
		if row.has("difficulty_modifiers"):
			_validate_difficulty_modifiers(row, id)

func _validate_difficulty_modifiers(campaign: Dictionary, id: String) -> void:
	var modifiers: Variant = campaign.difficulty_modifiers
	if modifiers is not Dictionary:
		errors.append("%s needs a difficulty modifier table." % id)
		return
	var options: Variant = balance.get("difficulty_options")
	if options is not Array:
		return
	for option: Variant in options:
		if option is not Dictionary:
			continue
		var row: Variant = modifiers.get(option.get("id"))
		if row is not Dictionary:
			errors.append("%s has missing difficulty modifiers." % id)
			continue
		_number(row, "speed", 0.1, 5, id)
		_number(row, "armor", 0, 100, id)
		_number(row, "tower_damage", 0.01, 5, id)
		if row.has("endurance"):
			_number(row, "endurance", 0.01, 5, id)

func campaign_waves(id: String) -> Array:
	return wave_sets.get(id, waves)

func difficulty(health: float) -> Dictionary:
	for option: Dictionary in balance.difficulty_options:
		if float(option.health) == health:
			return option
	return {}

func _validate_waves(schedule: Array, campaign: String) -> void:
	if schedule.is_empty():
		errors.append("Campaign %s has no waves." % campaign)
	var index := 0
	for row: Variant in schedule:
		index += 1
		var label := "Wave %d" % index
		if row is not Dictionary or row.get("number") != index:
			errors.append("%s is missing or out of sequence." % label)
			continue
		_text(row, "name", label)
		_number(row, "native_delay", 0, 60, label)
		_number(row, "native_stagger", 0, 60, label)
		if row.has("endurance_scale"):
			_number(row, "endurance_scale", 0.001, 10, label)
		_validate_groups(row.get("main"), label)
		if row.get("player_overrides") is not Dictionary:
			errors.append("%s needs a player_overrides object." % label)
			continue
		for count: String in row.player_overrides:
			var override_row: Variant = row.player_overrides[count]
			if count not in ["2", "3", "4", "5", "6", "7", "8"] or override_row is not Dictionary:
				errors.append("%s has an invalid player override." % label)
				continue
			for key in override_row:
				if key in ["native_delay", "native_stagger"]:
					_number(override_row, key, 0, 60, label)
				else:
					errors.append("%s has an unknown player override field %s." % [label, key])

func _validate_groups(groups: Variant, label: String) -> void:
	if groups is not Array or groups.is_empty():
		errors.append("%s needs a valid spawn group list." % label)
		return
	for row: Variant in groups:
		if row is not Dictionary or row.get("enemy") is not String or not enemies.has(row.enemy) or not enemies[row.enemy].get("enabled", false):
			errors.append("%s references an unknown or retired enemy." % label)
			continue
		_number(row, "count", 1, 500, label, true)
		_number(row, "gap", 0.05, 60, label)
		_number(row, "hp_scale", 0.01, 100, label)
		_number(row, "speed_scale", 0.01, 10, label)
		for stat in ["hp", "speed", "bounty", "regen", "armor_points"]:
			if row.has(stat):
				_number(row, stat, 0.01 if stat in ["hp", "speed"] else 0, 1000000, label, stat == "bounty")
		var order: Variant = balance.get("armor_order")
		if order is Array and row.get("armor", "none") not in order:
			errors.append("%s references an unknown armor type." % label)

func _validate_map() -> void:
	_text(map, "name", "Map")
	_text(map, "id", "Map")
	if not _int_array(map.get("size"), 2) or int(map.size[0]) < 1 or int(map.size[1]) < 1 or int(map.size[0]) > CoolLayout.MAP_LIMIT or int(map.size[1]) > CoolLayout.MAP_LIMIT:
		errors.append("Map size exceeds the supported range of 1–%d cells per axis." % CoolLayout.MAP_LIMIT)
		return
	if map.get("zones") is not Array or map.zones.size() != 8:
		errors.append("Map needs eight ordered zones.")
		return
	var bounds := Rect2i(Vector2i.ZERO, CoolBoard.cell(map.size))
	var used: Array[Rect2i] = []
	for row: Variant in map.zones:
		if row is not Dictionary or not _int_array(row.get("rect"), 4):
			errors.append("Map zone needs x, z, width and depth.")
			continue
		var rect := Rect2i(int(row.rect[0]), int(row.rect[1]), int(row.rect[2]), int(row.rect[3]))
		if not rect.has_area() or not bounds.encloses(rect):
			errors.append("A zone is outside the map bounds.")
		for prev in used:
			if prev.intersects(rect):
				errors.append("Build zones overlap.")
		used.append(rect)
		for key in ["inbound", "outbound", "spawn"]:
			if not _int_array(row.get(key), 2) or not rect.has_point(CoolBoard.cell(row[key])):
				errors.append("Zone %s needs an in-bounds %s." % [row.get("id", "?"), key])
		for key in ["blocked", "connector"]:
			if row.get(key) is not Array:
				errors.append("Zone needs the %s list." % key)
				continue
			for point: Variant in row[key]:
				var enclosure := rect if key == "blocked" else bounds
				if not _int_array(point, 2) or not enclosure.has_point(CoolBoard.cell(point)):
					errors.append("Zone %s has an invalid %s point." % [row.get("id", "?"), key])
	if errors.is_empty():
		var board := CoolBoard.new(map, 8)
		if board.routes({}).is_empty() or board.flights().size() != 8:
			errors.append("Every native and inbound spawn needs a route to its exit.")

func _int_array(value: Variant, count: int) -> bool:
	if value is not Array or value.size() != count:
		return false
	for coordinate: Variant in value:
		if (coordinate is not float and coordinate is not int) or float(coordinate) != floorf(coordinate):
			return false
	return true

func tower_stats(id: String, upgraded: bool) -> Dictionary:
	var row: Dictionary = towers[id]
	var stats := row.duplicate()
	if upgraded:
		stats.merge(row.upgrade, true)
	if stats.has("damage_base"):
		stats.damage = float(stats.damage_base) + int(stats.damage_dice) * (int(stats.damage_sides) + 1) / 2.0
	return stats
