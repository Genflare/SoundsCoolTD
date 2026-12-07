extends SceneTree

const PLAN := preload("res://tests/basic_maze_plan.gd")
const CASE_TIMEOUT := 600.0
const DEFAULT_STEP := 1.0 / 30.0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var session := root.get_node("Session")
	var catalog: CoolCatalog = session.catalog
	if not catalog.errors.is_empty():
		_fail(str(catalog.errors))
		return
	var options := _options()
	if options.is_empty():
		return
	var first := int(options.get("from", "1"))
	var last := int(options.get("to", str(catalog.active_factions.size())))
	var seed_value := int(options.get("seed", "5"))
	var tick := float(options.get("step", str(DEFAULT_STEP)))
	if first < 1 or last < first or last > catalog.active_factions.size() or tick < 0.008 or tick > 0.1:
		_fail("Use inclusive 1-based roster indices and a step from 0.008 to 0.1 seconds.")
		return
	var campaigns := String(options.get("campaigns", "archive_30,archive_40")).split(",", false)
	var difficulties := String(options.get("difficulties", "2,3")).split(",", false)
	for id in campaigns:
		if not catalog.campaigns.has(id):
			_fail("Unknown campaign " + id)
			return
	for hp in difficulties:
		if catalog.difficulty(float(hp)).is_empty():
			_fail("Unknown difficulty HP multiplier " + hp)
			return
	var archive_baseline: bool = options.get("archive-baseline", "false") == "true"
	if archive_baseline:
		for preset: Dictionary in catalog.balance.difficulty_options:
			preset.erase("use_wave_endurance_scale")
	if not _patch_stats(catalog, options.get("stats", "")):
		return
	var selected := String(options.get("builders", "")).split(",", false)
	for builder in selected:
		if builder not in catalog.active_factions:
			_fail("Unknown builder " + builder)
			return
	var results := []
	var output := String(options.get("output", "build/basic-maze.json"))
	for index in range(first - 1, last):
		var builder: String = catalog.active_factions[index]
		if not selected.is_empty() and builder not in selected:
			continue
		for campaign in campaigns:
			for hp in difficulties:
				var result := _trial(catalog, builder, campaign, float(hp), tick, seed_value)
				result["roster_index"] = index + 1
				results.append(result)
				print("BASIC %s %s %s: %s cleared=%d lives=%d escaped=%d bosses=%s" % [
					builder, campaign, result.difficulty, "PASS" if result.passed else "FAIL",
					result.cleared, result.lives, result.escaped, JSON.stringify(result.bosses)
				])
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file == null:
		_fail("Cannot write " + output)
		return
	var report := {
		"seed": seed_value, "step": tick, "range": [first, last], "builders_filter": selected,
		"revision": catalog.balance.revision, "content": catalog.content_hash,
		"method": "Manual builder, two alternating walls, tier-I towers only, preparation purchases",
		"overrides": options.get("stats", ""), "archive_baseline": archive_baseline, "runs": results
	}
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print("Wrote %d trials to %s" % [results.size(), output])
	quit()

func _options() -> Dictionary:
	var options := {"output": "build/basic-maze.json"}
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=", true, 1)
		if not argument.begins_with("--") or parts.size() != 2 or parts[0] not in ["from", "to", "seed", "step", "campaigns", "difficulties", "output", "stats", "archive-baseline", "builders"]:
			_fail("Unknown argument " + argument)
			return {}
		options[parts[0]] = parts[1]
	return options

func _patch_stats(catalog: CoolCatalog, path: String) -> bool:
	if path.is_empty():
		return true
	var patch: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not patch is Dictionary:
		_fail("Stats must be an object keyed by tower ID.")
		return false
	for id in patch:
		var fields: Variant = patch[id]
		if not catalog.towers.has(id) or not fields is Dictionary:
			_fail("Invalid tower override for " + str(id))
			return false
		catalog.towers[id].merge(fields, true)
	return true

func _trial(catalog: CoolCatalog, builder: String, campaign: String, hp: float, tick: float, seed_value: int) -> Dictionary:
	var seat := {"peer": 1, "faction": builder, "ready": true, "random": false, "connected": true}
	var key := "basic-%s-%s-%s-%d-%d" % [builder, campaign, hp, OS.get_process_id(), Time.get_ticks_usec()]
	var game := CoolMatch.new(catalog, [seat], seed_value, key, {"early_start": true, "campaign": campaign, "hp": hp})
	var telemetry := {"wave": 0, "leaks": {}, "leak_hp_fractions": 0.0, "spawned_hp": 0.0, "escaped_hp": 0.0, "bosses": []}
	var observe := _observe.bind(telemetry)
	game.enemy_event.connect(observe)
	var wave_reports := []
	var expected_bosses := 0
	for wave: Dictionary in game.waves:
		for group: Dictionary in wave.main:
			if group.enemy == "boss":
				expected_bosses += int(group.count)
	var error := ""
	var starting_lives := game.lives
	for wave_index in game.waves.size():
		if game.phase == CoolMatch.RESULT:
			break
		var wave: Dictionary = game.waves[wave_index]
		var air := PLAN.has_air(catalog, wave)
		telemetry.wave = wave_index + 1
		telemetry.leaks = {}
		telemetry.leak_hp_fractions = 0.0
		telemetry.spawned_hp = 0.0
		telemetry.escaped_hp = 0.0
		for order in PLAN.build(catalog, game.board, game.public_state(), 0, game.waves):
			error = game.command(0, "place_tower", order)
			if not error.is_empty():
				break
		if not error.is_empty():
			break
		error = game.command(0, "start_wave", {})
		if not error.is_empty():
			break
		for frame in ceili(CASE_TIMEOUT / tick):
			if game.phase != CoolMatch.WAVE:
				break
			game.step(tick)
		if game.phase == CoolMatch.WAVE:
			error = "Wave exceeded simulation timeout."
			break
		var report := game.report
		var leak_count: int = report.life_loss
		wave_reports.append({
			"wave": wave_index + 1, "name": wave.name, "air": air, "spawns": report.spawns,
			"kills": report.kills, "leaks": telemetry.leaks, "lost": leak_count,
			"lives": report.lives_end, "gold_start": report.gold_start[0], "gold_end": report.gold_end[0],
			"towers": _tower_counts(game), "seconds": report.seconds,
			"ground_route": CoolBoard.length(game.paths[0].native),
			"escaping_hp_fraction": snappedf(telemetry.leak_hp_fractions / leak_count, .0001) if leak_count > 0 else 0.0,
			"spawned_hp": snappedf(telemetry.spawned_hp, .01),
			"escaped_hp": snappedf(telemetry.escaped_hp, .01),
			"escaped_hp_over_spawned": snappedf(telemetry.escaped_hp / telemetry.spawned_hp, .0001) if telemetry.spawned_hp > 0.0 else 0.0
		})
	game.enemy_event.disconnect(observe)
	var boss_kills: int = telemetry.bosses.filter(func(boss: Dictionary) -> bool: return boss.outcome == "defeated").size()
	return {
		"builder": builder, "name": catalog.factions[builder].name, "campaign": campaign,
		"difficulty": catalog.difficulty(hp).name, "hp": hp,
		"passed": game.won and boss_kills == expected_bosses and error.is_empty(),
		"won": game.won, "cleared": game.cleared, "lives": game.lives, "starting_lives": starting_lives,
		"escaped": game.escaped, "defeated": game.defeated, "bosses": telemetry.bosses,
		"bosses_expected": expected_bosses, "bosses_killed": boss_kills,
		"bottleneck": _bottleneck(wave_reports), "waves": wave_reports, "error": error,
		"engine_log": ProjectSettings.globalize_path(game.log_path)
	}

func _observe(kind: String, event: Dictionary, telemetry: Dictionary) -> void:
	if kind == "spawn":
		telemetry.spawned_hp += float(event.max_hp)
		return
	if kind != "remove":
		return
	var remaining := snappedf(float(event.hp) / float(event.max_hp), .0001)
	if event.type == "boss":
		telemetry.bosses.append({"wave": telemetry.wave, "outcome": event.reason, "remaining_hp": event.hp, "max_hp": event.max_hp, "hp_fraction": remaining})
	if event.reason == "escaped":
		telemetry.leaks[event.type] = int(telemetry.leaks.get(event.type, 0)) + 1
		telemetry.leak_hp_fractions += remaining
		telemetry.escaped_hp += float(event.hp)

func _bottleneck(waves: Array) -> Dictionary:
	var worst := {}
	for wave: Dictionary in waves:
		if wave.lost > 0 and (worst.is_empty() or wave.lost > worst.lost):
			worst = wave
	return worst

func _tower_counts(game: CoolMatch) -> Dictionary:
	var counts := {}
	for tower: Dictionary in game.towers.values():
		counts[tower.id] = int(counts.get(tower.id, 0)) + 1
	return counts

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
