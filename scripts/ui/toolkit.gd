class_name CoolUI
extends RefCounted

const LIGHT := Color("#edf5fc")
const SOFT := Color("#a3bacb")
const INK := Color("#101f2e")
const PANEL := Color("#152637")
const BORDER := Color("#325066")
const TEAL := Color("#98e5d9")
const GOLD := Color("#f4c183")
const RED := Color("#ffaea5")

static func frame(fill: Color, edge: Color, radius := 14, padding := 0) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = fill
	result.border_color = edge
	result.set_border_width_all(1)
	result.set_corner_radius_all(radius)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		result.set_content_margin(side, padding)
	return result

static func dock(parent: Control, node: Control, anchors: Vector4, offsets: Vector4) -> void:
	parent.add_child(node)
	node.anchor_left = anchors.x
	node.anchor_top = anchors.y
	node.anchor_right = anchors.z
	node.anchor_bottom = anchors.w
	node.offset_left = offsets.x
	node.offset_top = offsets.y
	node.offset_right = offsets.z
	node.offset_bottom = offsets.w

static func panel(tone := PANEL, padding := 18) -> PanelContainer:
	var item := PanelContainer.new()
	item.add_theme_stylebox_override("panel", frame(tone, BORDER, 14, padding))
	item.mouse_filter = Control.MOUSE_FILTER_STOP
	return item

static func vbox(space := 8) -> VBoxContainer:
	var item := VBoxContainer.new()
	item.add_theme_constant_override("separation", space)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item

static func hbox(space := 8) -> HBoxContainer:
	var item := HBoxContainer.new()
	item.add_theme_constant_override("separation", space)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item

static func label(value: String, size := 16, tint := LIGHT, strong := false) -> Label:
	var item := Label.new()
	item.text = value
	item.add_theme_color_override("font_color", tint)
	item.add_theme_font_size_override("font_size", size)
	if strong:
		var font := SystemFont.new()
		font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI"])
		font.font_weight = 650
		item.add_theme_font_override("font", font)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item

static func button(value: String, callback: Callable, primary := false, height := 43) -> Button:
	var item := Button.new()
	item.text = value
	item.focus_mode = Control.FOCUS_NONE
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.custom_minimum_size.y = height
	item.add_theme_font_size_override("font_size", 17)
	item.add_theme_color_override("font_color", INK if primary else LIGHT)
	item.add_theme_color_override("font_hover_color", INK if primary else TEAL)
	item.add_theme_color_override("font_pressed_color", TEAL)
	item.add_theme_color_override("font_disabled_color", Color("#7891a5"))
	item.add_theme_stylebox_override("normal", frame(TEAL if primary else Color("#1e3549"), TEAL if primary else BORDER, 9, 9))
	item.add_theme_stylebox_override("hover", frame(Color("#beece0") if primary else Color("#27475c"), TEAL, 9, 9))
	item.add_theme_stylebox_override("pressed", frame(INK, TEAL, 9, 9))
	item.add_theme_stylebox_override("disabled", frame(Color("#1a2c3f"), Color("#273e52"), 9, 9))
	item.pressed.connect(callback)
	return item

static func input(value: String, width: int) -> LineEdit:
	var item := LineEdit.new()
	item.text = value
	item.custom_minimum_size = Vector2(width, 43)
	item.add_theme_font_size_override("font_size", 17)
	item.add_theme_color_override("font_color", LIGHT)
	item.add_theme_color_override("caret_color", TEAL)
	item.add_theme_stylebox_override("normal", frame(INK, BORDER, 9, 9))
	item.add_theme_stylebox_override("focus", frame(INK, TEAL, 9, 9))
	return item

static func spacer(parent: Container, pixels: int) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = pixels
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gap)

static func flex(parent: Container) -> void:
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gap)
