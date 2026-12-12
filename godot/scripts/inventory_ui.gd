class_name InventoryUI
extends Control

signal interact_requested
@onready var open_button: Button = $OpenInventoryButton
@onready var close_button: Button = $InventoryPanel/PanelContent/Header/CloseButton
@onready var backdrop: ColorRect = $InventoryBackdrop
@onready var interact_button: Button = $InteractButton
@onready var pickup_prompt: Label = $PickupPrompt
@onready var panel: Control = $InventoryPanel
@onready var items_list: VBoxContainer = $InventoryPanel/PanelContent/ItemsScroll/ItemsList
@onready var message: Label = $Message

var inventory: Inventory


func _ready() -> void:
	open_button.pressed.connect(_toggle_inventory)
	close_button.pressed.connect(_close_inventory)
	_style_button(open_button)
	_style_button(close_button)
	open_button.add_theme_font_size_override("font_size", 18)
	interact_button.pressed.connect(func(): interact_requested.emit())
	interact_button.hide()
	pickup_prompt.hide()
	interact_button.text = ""
	interact_button.icon = _make_pixel_e_icon()
	interact_button.expand_icon = true
	interact_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	interact_button.custom_minimum_size = Vector2(88, 88)
	interact_button.tooltip_text = "Pick up nearby item"
	for style_name in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		interact_button.add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("171a19")
	panel_style.border_color = Color("5a574a")
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(4)
	panel_style.content_margin_left = 18
	panel_style.content_margin_right = 18
	panel_style.content_margin_top = 16
	panel_style.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", panel_style)
	backdrop.z_index = 1
	panel.z_index = 2
	$InventoryPanel/PanelContent/Header/InventoryTitle.add_theme_color_override("font_color", Color("e6dfcc"))
	panel.hide()


func setup(source: Inventory) -> void:
	inventory = source
	inventory.changed.connect(_refresh_items)
	_refresh_items()


func set_nearby_item(item: ItemData) -> void:
	interact_button.visible = item != null
	pickup_prompt.visible = item != null
	if item != null:
		pickup_prompt.text = "PICK UP\n" + item.display_name


func _toggle_inventory() -> void:
	_set_inventory_open(not panel.visible)


func _close_inventory() -> void:
	_set_inventory_open(false)


func _set_inventory_open(is_open: bool) -> void:
	panel.visible = is_open
	backdrop.visible = is_open
	open_button.visible = not is_open
	if is_open:
		_refresh_items()


func _refresh_items() -> void:
	items_list.add_theme_constant_override("separation", 12)
	for child in items_list.get_children():
		child.queue_free()
	if inventory == null or inventory.items.is_empty():
		var empty_label := Label.new()
		empty_label.text = "Your inventory is empty"
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_label.add_theme_color_override("font_color", Color("a9a394"))
		items_list.add_child(empty_label)
		return
	for item in inventory.items:
		var row_panel := PanelContainer.new()
		var row_style := StyleBoxFlat.new()
		row_style.bg_color = Color("202321")
		row_style.border_color = Color("373b35")
		row_style.set_border_width_all(1)
		row_style.set_corner_radius_all(2)
		row_style.content_margin_left = 12
		row_style.content_margin_right = 12
		row_style.content_margin_top = 8
		row_style.content_margin_bottom = 8
		row_panel.add_theme_stylebox_override("panel", row_style)
		items_list.add_child(row_panel)
		var row := HBoxContainer.new()
		row.custom_minimum_size.y = 72
		row_panel.add_child(row)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(68, 68)
		icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = item.icon
		row.add_child(icon)
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_label := Label.new()
		name_label.text = item.display_name
		name_label.add_theme_font_size_override("font_size", 24)
		name_label.add_theme_color_override("font_color", Color("e6dfcc"))
		details.add_child(name_label)
		if not item.tags.is_empty():
			var tags_label := Label.new()
			tags_label.text = " · ".join(item.tags)
			tags_label.add_theme_color_override("font_color", Color("aaa493"))
			details.add_child(tags_label)
		row.add_child(details)


func _style_button(button: Button) -> void:
	button.add_theme_color_override("font_color", Color("ded7c5"))
	button.add_theme_color_override("font_hover_color", Color("f0e4c0"))
	button.add_theme_font_size_override("font_size", 18)
	for state in [&"normal", &"hover", &"pressed", &"focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("252824") if state == &"normal" else Color("34372e")
		style.border_color = Color("716648")
		style.set_border_width_all(1)
		style.set_corner_radius_all(3)
		style.content_margin_left = 12
		style.content_margin_right = 12
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		button.add_theme_stylebox_override(state, style)


func _make_pixel_e_icon() -> Texture2D:
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(32):
			var dx := x - 15
			var dy := y - 15
			var distance := dx * dx + dy * dy
			if distance <= 225:
				image.set_pixel(x, y, Color("092735") if distance >= 196 else Color("48d7e5"))
	var letter := ["11111", "10000", "10000", "11110", "10000", "10000", "11111"]
	for row in range(letter.size()):
		for column in range(letter[row].length()):
			if letter[row][column] == "1":
				for pixel_y in range(2):
					for pixel_x in range(2):
						image.set_pixel(11 + column * 2 + pixel_x, 9 + row * 2 + pixel_y, Color("092735"))
	return ImageTexture.create_from_image(image)


func show_message(text: String) -> void:
	message.text = text
	message.show()
	get_tree().create_timer(1.4).timeout.connect(message.hide)
