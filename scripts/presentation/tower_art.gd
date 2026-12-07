class_name CoolTowerArt
extends RefCounted

const MODELS := "res://assets/towers/models/"
const OVERRIDES := "res://assets/towers/overrides/"
const DEFAULT_AIM := "Model/Aim"
const DEFAULT_MUZZLE := "Model/Aim/Idle/Motion/Muzzle"
const DEFAULT_UPGRADE := "Model/UpgradeTrim"

static var _options: Dictionary = {}
static var _reported_missing: Dictionary = {}

static func scene_path(tower_id: String, upgraded := false) -> String:
	var override := _config(tower_id)
	var base: String = override.get("scene", MODELS + tower_id + ".tscn")
	var alternate: String = override.get("upgrade_scene", "") if upgraded else ""
	return base if alternate.is_empty() else alternate

static func mount(tower_id: String, upgraded: bool, parent: Node3D, position: Vector3) -> Dictionary:
	var override := _config(tower_id)
	var path := scene_path(tower_id, upgraded)
	var scene: PackedScene = ResourceLoader.load(path, "PackedScene") if ResourceLoader.exists(path, "PackedScene") else null
	var node: Node = scene.instantiate() if scene != null else null
	if node is not Node3D:
		if node != null:
			node.free()
		if not _reported_missing.has(path):
			_reported_missing[path] = true
			push_warning("Tower '%s' needs a Node3D scene at %s." % [tower_id, path])
		node = _missing_model(tower_id)
	var model := node as Node3D
	model.position = position
	parent.add_child(model)
	var trim := model.get_node_or_null(NodePath(override.get("upgrade_trim", DEFAULT_UPGRADE))) as Node3D
	if trim != null:
		trim.visible = upgraded
	var player := model.get_node_or_null(NodePath(override.get("animation_player", "AnimationPlayer"))) as AnimationPlayer
	var clips: Dictionary = override.get("clips", {}).duplicate()
	if upgraded:
		clips.merge(override.get("upgrade_clips", {}), true)
	var art := {
		"model": model,
		"id": tower_id,
		"upgraded": upgraded,
		"aim": model.get_node_or_null(NodePath(override.get("aim", DEFAULT_AIM))) as Node3D,
		"muzzle": model.get_node_or_null(NodePath(override.get("muzzle", DEFAULT_MUZZLE))) as Node3D,
		"player": player,
		"clips": clips,
		"shot_color": model.get_meta("shot_color", null) if model.has_meta("shot_color") else null,
	}
	if player != null:
		player.animation_finished.connect(func(_finished: StringName) -> void:
			play(art, "idle")
		)
	return art

static func play(art: Dictionary, event: String) -> void:
	var player: AnimationPlayer = art.player
	if not is_instance_valid(player) or not player.is_inside_tree():
		return
	var clip := _clip(art, event)
	if clip.is_empty():
		if event != "idle":
			play(art, "idle")
		return
	if player.is_playing() and player.current_animation == clip:
		if event != "idle":
			player.seek(0.0, true)
	else:
		player.play(clip)

static func _clip(art: Dictionary, event: String) -> String:
	var player: AnimationPlayer = art.player
	var overrides: Dictionary = art.clips
	if overrides.has(event):
		var custom: String = overrides[event]
		return custom if player.has_animation(custom) else ""
	var upgraded := event + "_upgraded"
	if art.upgraded and player.has_animation(upgraded):
		return upgraded
	return event if player.has_animation(event) else ""

static func _config(tower_id: String) -> Dictionary:
	if not _options.has(tower_id):
		var config := {}
		var path := OVERRIDES + tower_id + ".json"
		if FileAccess.file_exists(path):
			var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if value is Dictionary:
				for key in ["scene", "upgrade_scene", "animation_player", "upgrade_trim", "aim", "muzzle"]:
					if value.get(key) is String:
						config[key] = value[key]
				for key in ["clips", "upgrade_clips"]:
					if value.get(key) is Dictionary:
						config[key] = {}
						for event in ["idle", "build", "fire", "upgrade"]:
							if value[key].get(event) is String:
								config[key][event] = value[key][event]
			else:
				push_warning("Tower art override '%s' must be a JSON object." % path)
		_options[tower_id] = config
	return _options[tower_id]

static func _missing_model(tower_id: String) -> Node3D:
	var model := Node3D.new()
	var label := Label3D.new()
	label.text = tower_id.replace("_", " ")
	label.position.y = 0.7
	label.pixel_size = 0.012
	label.modulate = Color("#ff8ac9")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	model.add_child(label)
	return model
