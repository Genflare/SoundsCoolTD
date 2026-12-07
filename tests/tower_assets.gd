extends SceneTree

var failures: PackedStringArray = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var content: CoolCatalog = root.get_node("Session").catalog
	var gallery := Node3D.new()
	root.add_child(gallery)
	_check(content.errors.is_empty(), str(content.errors))
	if "--override-check" in OS.get_cmdline_user_args():
		_verify_override(gallery)
	else:
		_verify_catalog(content, gallery)
	for failure in failures:
		print("FAIL ", failure)
	if failures.is_empty():
		print("PASS Individual tower scenes, clips and upgraded stats" if not "--override-check" in OS.get_cmdline_user_args() else "PASS An art override changes only the selected tower and level")
	quit(0 if failures.is_empty() else 1)

func _verify_catalog(content: CoolCatalog, gallery: Node3D) -> void:
	_check(content.towers.size() == 141, "141 loaded tower definitions")
	var scenes := {}
	for id: String in content.towers:
		var path := CoolTowerArt.scene_path(id)
		_check(ResourceLoader.exists(path, "PackedScene"), "%s has a packaged scene" % id)
		_check(not scenes.has(path), "%s has an independent scene path" % id)
		scenes[path] = id
		var art := CoolTowerArt.mount(id, false, gallery, Vector3.ZERO)
		_check(art.model.get_meta("tower_id", "") == id, "%s resolves the correct asset" % id)
		_check(art.aim != null and art.muzzle != null and art.shot_color is Color, "%s has aim, muzzle and beam tint" % id)
		var player: AnimationPlayer = art.player
		if player != null:
			for clip in ["idle", "idle_upgraded", "build", "fire", "fire_upgraded", "upgrade"]:
				_check(player.has_animation(clip), "%s has %s" % [id, clip])
			_check(not art.model.get_node("Model/UpgradeTrim").visible, "%s starts at the base appearance" % id)
			CoolTowerArt.play(art, "build")
			player.advance(0.0)
			_check(player.current_animation == "build" and art.model.get_node("Model").scale.y < 0.7, "%s plays its build animation" % id)
			CoolTowerArt.play(art, "fire")
			player.advance(0.0)
			player.seek(player.get_animation("fire").length * 0.13, true)
			var motion: Node3D = art.model.get_node("Model/Aim/Idle/Motion")
			_check(motion.position.length_squared() + motion.rotation.length_squared() > 0.00001
				or not motion.scale.is_equal_approx(Vector3.ONE), "%s moves during its fire clip" % id)
			player.advance(2.0)
			_check(player.current_animation == "idle", "%s returns to idle after firing" % id)
		else:
			_check(false, "%s has an AnimationPlayer" % id)
		art.model.free()
		var upgraded := CoolTowerArt.mount(id, true, gallery, Vector3.ZERO)
		if upgraded.player != null:
			_check(upgraded.model.get_node("Model/UpgradeTrim").visible, "%s displays upgraded components" % id)
			CoolTowerArt.play(upgraded, "upgrade")
			_check(upgraded.player.current_animation == "upgrade", "%s plays its upgrade animation" % id)
			CoolTowerArt.play(upgraded, "fire")
			_check(upgraded.player.current_animation == "fire_upgraded", "%s selects an upgraded firing clip" % id)
		upgraded.model.free()
		var base := content.tower_stats(id, false)
		var raised := content.tower_stats(id, true)
		_check(base.id == id and raised.id == id and raised.cost == content.towers[id].upgrade.cost, "%s resolves its per-file balance and upgrade" % id)
	_verify_balance_isolation(content)

func _verify_balance_isolation(content: CoolCatalog) -> void:
	var other := content.tower_stats("longbow_stand", true)
	var source: Dictionary = content.towers.boltpost
	var old_cost: Variant = source.cost
	var old_upgrade: Variant = source.upgrade.cost
	source.cost = 11
	source.upgrade.cost = 157
	_check(content.tower_stats("boltpost", false).cost == 11, "the individual base price is adjustable")
	_check(content.tower_stats("boltpost", true).cost == 157, "the individual upgrade price is adjustable")
	_check(content.tower_stats("longbow_stand", true) == other, "other towers retain their settings")
	source.cost = old_cost
	source.upgrade.cost = old_upgrade

func _verify_override(gallery: Node3D) -> void:
	var base := CoolTowerArt.mount("boltpost", false, gallery, Vector3.ZERO)
	var upgrade := CoolTowerArt.mount("boltpost", true, gallery, Vector3.RIGHT)
	var neighbor := CoolTowerArt.mount("longbow_stand", false, gallery, Vector3.LEFT)
	_check(base.model.get_meta("tower_id", "") == "ember_pot", "base replacement applies to Boltpost")
	_check(upgrade.model.get_meta("tower_id", "") == "relay_rod", "upgraded Boltpost uses the alternate model")
	_check(neighbor.model.get_meta("tower_id", "") == "longbow_stand", "another bolt tower keeps its own scene")
	CoolTowerArt.play(base, "fire")
	CoolTowerArt.play(upgrade, "fire")
	CoolTowerArt.play(neighbor, "fire")
	_check(base.player.current_animation == "build", "base clip alias applies")
	_check(upgrade.player.current_animation == "upgrade", "the upgrade clip alias applies independently")
	_check(neighbor.player.current_animation == "fire", "another tower's clip is unaffected")

func _check(ok: bool, description: String) -> void:
	if not ok:
		failures.append(description)
