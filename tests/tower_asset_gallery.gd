extends SceneTree

const ART := preload("res://scripts/presentation/tower_art.gd")
const MODEL_UTILS := preload("res://assets/models/foundry.gd")
const UI := preload("res://scripts/ui/toolkit.gd")
const IDS = [
	"boltpost", "shard_beacon", "ember_pot", "coil_ward",
	"longbow_stand", "prism_mortar", "kiln_cannon", "relay_rod",
	"sky_pylon", "rime_spire", "spark_fan", "cloudhook"
]

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	root.size = Vector2i(1280, 800)
	var lab := Node3D.new()
	root.add_child(lab)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#132637")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#d3f1ff")
	environment.environment.ambient_light_energy = 0.46
	lab.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -36, 0)
	sun.light_color = Color("#fff3dc")
	sun.light_energy = 0.87
	sun.shadow_enabled = true
	lab.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 9.5
	lab.add_child(camera)
	camera.position = Vector3(0, 13.5, 13)
	camera.look_at(Vector3(0, -0.34, -0.10))
	camera.current = true
	MODEL_UTILS.box(lab, Vector3(0, -0.40, 0), Vector3(38, 0.5, 33), Color("#435e73"))
	var content: CoolCatalog = root.get_node("Session").catalog
	for index in IDS.size():
		var tower_id: String = IDS[index]
		var row := floori(float(index) / 4)
		var location := Vector3((index % 4 - 1.5) * 2.85, 0.03, (row - 1) * 3.05)
		MODEL_UTILS.box(lab, location + Vector3.DOWN * 0.14, Vector3(2.29, 0.26, 1.82), Color("#1e374b"))
		MODEL_UTILS.box(lab, location + Vector3.DOWN * 0.036, Vector3(2.14, 0.075, 1.67), Color("#55788b"))
		var model := ART.mount(tower_id, index in [5, 10], lab, location)
		ART.play(model, "idle")
		model.aim.rotation.y = -0.31
		var label := Label3D.new()
		label.text = content.towers[tower_id].name
		label.position = location + Vector3(0, 0.16, 1.02)
		label.font_size = 34
		label.pixel_size = 0.0072
		label.outline_size = 7
		label.modulate = Color("#f4f8fd")
		label.outline_modulate = Color("#182e44")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.add_child(label)
	var overlay := CanvasLayer.new()
	root.add_child(overlay)
	var heading := UI.label("Sounds CoolTD tower models", 31, UI.LIGHT, true)
	heading.position = Vector2(46, 32)
	overlay.add_child(heading)
	await create_timer(0.48).timeout
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png("res://build/tower-gallery.png")
	print("Tower gallery capture: ", error)
	quit(error)
