class_name CoolModels
extends RefCounted

const DARK := Color("#273d50")
const SLATE := Color("#58758a")
const SNOW := Color("#eff8fa")
const TEAL := Color("#8fe5dc")
const GOLD := Color("#f2bc70")
const SCENE_KEYS := "res://assets/manifest.json"

static var _assets: Dictionary = {}
static var _materials := {}

static func load_manifest() -> Dictionary:
	if _assets.is_empty():
		var source: Variant = JSON.parse_string(FileAccess.get_file_as_string(SCENE_KEYS))
		if source is Dictionary:
			_assets = source
	return _assets

static func _replacement(kind: String, key: String) -> Node3D:
	var path: String = load_manifest().get("models", {}).get(kind, {}).get(key, "")
	if not path.is_empty() and ResourceLoader.exists(path, "PackedScene"):
		var scene: PackedScene = load(path)
		var root := scene.instantiate()
		if root is Node3D:
			return root
		root.free()
	return null

static func material(color: Color, glow := false) -> StandardMaterial3D:
	var key := [color, glow]
	if not _materials.has(key):
		var value := StandardMaterial3D.new()
		value.albedo_color = color
		value.roughness = 0.83
		if color.a < 1:
			value.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if glow:
			value.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_materials[key] = value
	return _materials[key]

static func mesh(parent: Node3D, shape: Mesh, offset: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = shape
	instance.material_override = material(color, glow)
	instance.position = offset
	parent.add_child(instance)
	return instance

static func box(parent: Node3D, offset: Vector3, size: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return mesh(parent, shape, offset, color, glow)

static func column(parent: Node3D, offset: Vector3, top: float, bottom: float, height: float,
		color: Color, sides := 6, glow := false) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = sides
	shape.rings = 0
	return mesh(parent, shape, offset, color, glow)

static func crystal(parent: Node3D, offset: Vector3, radius: float, height: float, color: Color, glow := false) -> Node3D:
	var root := Node3D.new()
	root.position = offset
	parent.add_child(root)
	column(root, Vector3.UP * height * 0.23, 0, radius, height * 0.56, color, 5, glow)
	column(root, Vector3.DOWN * height * 0.26, radius, 0, height * 0.42, color.darkened(0.17), 5, glow)
	return root

static func enemy(style: String) -> Node3D:
	var replacement := _replacement("enemy", style)
	if replacement != null:
		return replacement
	var root := Node3D.new()
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var tone := Color("#e46653")
	var size := Vector3(0.49, 0.42, 0.56)
	match style:
		"runner":
			tone = Color("#eb9760")
			size = Vector3(0.37, 0.34, 0.74)
		"heavy":
			tone = Color("#b76f86")
			size = Vector3(0.81, 0.61, 0.75)
		"boss":
			tone = Color("#ff7848")
			size = Vector3(1.15, 1.21, 1.07)
		"flyer":
			tone = Color("#ae84f2")
			size = Vector3(0.38, 0.30, 0.66)
	box(body, Vector3.UP * size.y * 0.63, size, tone.darkened(0.3))
	box(body, Vector3(0, size.y * 0.92, -0.07), Vector3(size.x * 0.82, size.y * 0.41, size.z * 0.59), tone)
	for side in [-1, 1]:
		box(body, Vector3(side * size.x * 0.24, size.y * 0.80, -size.z * 0.53), Vector3(0.07, 0.052, 0.04), GOLD, true)
		if style == "flyer":
			var wing := box(body, Vector3(side * 0.45, 0.16, 0.03), Vector3(0.55, 0.07, 0.37), tone)
			wing.name = "WingL" if side < 0 else "WingR"
			wing.rotation.y = side * 0.31
			crystal(body, Vector3(side * 0.59, 0.16, 0.10), 0.09, 0.23, TEAL, true)
		else:
			for row in [-1, 1]:
				box(body, Vector3(side * size.x * 0.46, size.y * 0.18, row * size.z * 0.31), Vector3(size.x * 0.28, size.y * 0.35, size.z * 0.24), DARK)
			if style in ["heavy", "boss"]:
				crystal(body, Vector3(side * size.x * 0.50, size.y * 0.98, -0.05), size.x * 0.18, size.y * 0.61, tone.lightened(0.28))
	if style == "boss":
		crystal(body, Vector3(0, 1.25, 0.08), 0.22, 0.88, GOLD, true)
	return root

static func gate(color: Color) -> Node3D:
	var replacement := _replacement("scenery", "gate")
	if replacement != null:
		return replacement
	var root := Node3D.new()
	box(root, Vector3(0, 0.045, 0), Vector3(1.25, 0.09, 0.85), SLATE)
	box(root, Vector3(0, 0.11, 0), Vector3(0.48, 0.045, 0.67), color, true)
	for side in [-1, 1]:
		var x := float(side) * 0.54
		box(root, Vector3(x, 0.40, 0), Vector3(0.23, 0.80, 0.28), DARK)
		box(root, Vector3(x, 0.69, 0), Vector3(0.30, 0.12, 0.32), SNOW)
		crystal(root, Vector3(x, 0.88, 0), 0.09, 0.27, color, true)
	return root

static func pine(seed_value: int) -> Node3D:
	var replacement := _replacement("scenery", "pine")
	if replacement != null:
		return replacement
	var root := Node3D.new()
	var height := 0.95 + float(seed_value % 5) * 0.16
	column(root, Vector3.UP * 0.28, 0.06, 0.085, 0.61, Color("#574c44"), 5)
	for tier in 3:
		var radius := height * (0.48 - tier * 0.095)
		var y := height * (0.46 + tier * 0.27)
		column(root, Vector3.UP * y, 0.015, radius, height * 0.72, Color("#305866").lightened(tier * 0.06), 5)
		column(root, Vector3.UP * (y + height * 0.14), 0.0, radius * 0.78, height * 0.49, SNOW, 5)
	return root

static func cliff(seed_value: int) -> Node3D:
	var replacement := _replacement("scenery", "cliff")
	if replacement != null:
		return replacement
	var root := Node3D.new()
	var height := 0.55 + float(seed_value % 7) * 0.19
	var base := column(root, Vector3.UP * height * 0.4, 0.41, 0.67, height, SLATE.darkened(0.25), 5)
	base.rotation.z = 0.18
	column(root, Vector3.UP * height * 0.87, 0.32, 0.47, height * 0.21, SNOW, 5)
	return root
