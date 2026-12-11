extends Area2D

var nearby_player: Node2D = null

var menu_layer: CanvasLayer
var menu_open: bool = false
var previous_pause_state: bool = false

var f_was_down: bool = false
var escape_was_down: bool = false

var light_status_label: Label
var guardian_status_label: Label
var void_status_label: Label

var light_trade_button: Button
var guardian_trade_button: Button
var void_trade_button: Button


# ==========================================
# EXPORTED ASSETS
# ==========================================

@export_group("Aether Altar Menu Assets")

@export var light_fragment_icon: Texture2D
@export var guardian_sigil_icon: Texture2D
@export var void_core_icon: Texture2D

@export_subgroup("Typography")
@export var altar_title_font: Font
@export var altar_body_font: Font

@export_subgroup("Popup Decoration")
@export var altar_popup_border: Texture2D


@onready var altar_sprite: Sprite2D = $Sprite2D
@onready var interaction_prompt: Label = $InteractionPrompt
@onready var altar_collision: CollisionShape2D = $CollisionShape2D


# ==========================================
# READY
# ==========================================

func _ready() -> void:

	process_mode = Node.PROCESS_MODE_ALWAYS

	# COLLISION
	collision_layer = 0
	collision_mask = 1
	monitoring = true

	var circle := CircleShape2D.new()
	circle.radius = 105.0

	altar_collision.shape = circle
	altar_collision.position = Vector2(0, -55)

	# ALTAR SPRITE
	altar_sprite.scale = Vector2(0.18, 0.18)
	altar_sprite.position = Vector2(0, -113)
	altar_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	# INTERACTION PROMPT
	interaction_prompt.text = "TEKAN F UNTUK BERINTERAKSI"
	interaction_prompt.position = Vector2(-140, -245)
	interaction_prompt.size = Vector2(280, 30)

	interaction_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	interaction_prompt.add_theme_font_size_override("font_size", 14)

	interaction_prompt.add_theme_color_override(
		"font_color",
		Color(0.85, 0.72, 1.0)
	)

	if altar_body_font != null:
		interaction_prompt.add_theme_font_override(
			"font",
			altar_body_font
		)

	interaction_prompt.z_index = 20
	interaction_prompt.visible = false

	# PARTICLES
	create_altar_particles()

	# PLAYER DETECTION
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)

	# BUILD MENU
	build_altar_menu()

	if not GameInventory.inventory_changed.is_connected(_refresh_menu):
		GameInventory.inventory_changed.connect(_refresh_menu)

	if not GameInventory.upgrades_changed.is_connected(_refresh_menu):
		GameInventory.upgrades_changed.connect(_refresh_menu)

	print("Aether Altar initialized.")


# ==========================================
# PARTICLE EFFECT
# ==========================================

func create_altar_particles() -> void:

	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 0.75))
	gradient.set_color(1, Color(1, 1, 1, 0.0))

	var particle_texture := GradientTexture2D.new()
	particle_texture.gradient = gradient
	particle_texture.width = 16
	particle_texture.height = 16
	particle_texture.fill = GradientTexture2D.FILL_RADIAL
	particle_texture.fill_from = Vector2(0.5, 0.5)
	particle_texture.fill_to = Vector2(1.0, 0.5)

	var particles := CPUParticles2D.new()
	particles.name = "AltarMagicParticles"
	particles.position = Vector2(0, -180)
	particles.z_index = -1
	particles.texture = particle_texture

	particles.amount = 10
	particles.lifetime = 2.4
	particles.preprocess = 1.2
	particles.explosiveness = 0.0
	particles.randomness = 0.9

	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 35.0

	particles.direction = Vector2(0, -1)
	particles.spread = 180.0

	particles.initial_velocity_min = 5.0
	particles.initial_velocity_max = 9.0
	particles.gravity = Vector2(0, -3)

	particles.scale_amount_min = 0.12
	particles.scale_amount_max = 0.25

	particles.color = Color(0.75, 0.52, 1.0, 0.7)
	particles.color_ramp = gradient

	particles.local_coords = true
	particles.emitting = true

	add_child(particles)

	# CYAN SPARKLE PARTICLES
	var cyan_particles := CPUParticles2D.new()

	cyan_particles.name = "CyanSparkleParticles"
	cyan_particles.position = Vector2(0, -180)
	cyan_particles.z_index = 11
	cyan_particles.texture = particle_texture

	cyan_particles.amount = 35
	cyan_particles.lifetime = 1.8
	cyan_particles.preprocess = 1.8
	cyan_particles.explosiveness = 0.0
	cyan_particles.randomness = 1.0

	cyan_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	cyan_particles.emission_sphere_radius = 42.0

	cyan_particles.direction = Vector2(0, -1)
	cyan_particles.spread = 180.0

	cyan_particles.initial_velocity_min = 10.0
	cyan_particles.initial_velocity_max = 23.0
	cyan_particles.gravity = Vector2(0, -7)

	cyan_particles.scale_amount_min = 0.35
	cyan_particles.scale_amount_max = 0.65

	cyan_particles.color = Color(0.35, 0.88, 1.0, 1.0)
	cyan_particles.local_coords = true
	cyan_particles.emitting = true

	add_child(cyan_particles)

	print("Aether Altar magic particles activated.")


# ==========================================
# PLAYER DETECTION
# ==========================================

func _on_body_entered(body: Node2D) -> void:

	if not body.is_in_group("player"):
		return

	nearby_player = body
	interaction_prompt.visible = true

	print("Aero mendekati Aether Altar.")


func _on_body_exited(body: Node2D) -> void:

	if body != nearby_player:
		return

	nearby_player = null
	interaction_prompt.visible = false

	if menu_open:
		close_altar_menu()


# ==========================================
# INPUT
# ==========================================

func _process(_delta: float) -> void:

	var f_down := Input.is_key_pressed(KEY_F)

	if f_down and not f_was_down:
		if not menu_open and is_instance_valid(nearby_player):
			open_altar_menu()

	f_was_down = f_down

	var escape_down := Input.is_key_pressed(KEY_ESCAPE)

	if menu_open and escape_down and not escape_was_down:
		close_altar_menu()

	escape_was_down = escape_down


# ==========================================
# BUILD MENU
# ==========================================

func build_altar_menu() -> void:

	menu_layer = CanvasLayer.new()
	menu_layer.name = "AetherAltarMenu"
	menu_layer.layer = 100
	menu_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(menu_layer)

	var root := Control.new()
	root.name = "MenuRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	menu_layer.add_child(root)

	# BACKDROP
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.012, 0.008, 0.035, 0.88)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.add_child(center)

	# FRAME CONTAINER
	# Rasio mengikuti gambar border 1672 x 941.
	var frame_container := Control.new()
	frame_container.name = "AltarFrameContainer"
	frame_container.custom_minimum_size = Vector2(1200, 675)
	frame_container.mouse_filter = Control.MOUSE_FILTER_PASS
	frame_container.clip_contents = false
	center.add_child(frame_container)

	# PANEL BAGIAN DALAM
	var panel := PanelContainer.new()
	panel.name = "AltarPanel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	panel.offset_left = 94
	panel.offset_top = 118
	panel.offset_right = -94
	panel.offset_bottom = -105

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.045, 0.025, 0.085, 0.98)
	panel_style.border_color = Color(0.78, 0.61, 0.34, 0.0)
	panel_style.set_border_width_all(0)
	panel_style.set_corner_radius_all(8)

	panel_style.shadow_color = Color(0.20, 0.09, 0.36, 0.42)
	panel_style.shadow_size = 8
	panel_style.shadow_offset = Vector2(0, 3)

	panel.add_theme_stylebox_override("panel", panel_style)
	frame_container.add_child(panel)

	var margin := MarginContainer.new()

	margin.add_theme_constant_override("margin_left", 21)
	margin.add_theme_constant_override("margin_right", 21)
	margin.add_theme_constant_override("margin_top", 7)
	margin.add_theme_constant_override("margin_bottom", 7)

	panel.add_child(margin)

	var main_column := VBoxContainer.new()
	main_column.add_theme_constant_override("separation", 6)
	margin.add_child(main_column)

	# HEADER
	var header := HBoxContainer.new()
	header.custom_minimum_size = Vector2(0, 44)
	header.add_theme_constant_override("separation", 12)
	main_column.add_child(header)

	var left_ornament := Label.new()
	left_ornament.text = "✦"
	left_ornament.custom_minimum_size = Vector2(36, 0)
	left_ornament.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	left_ornament.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_style_menu_label(
		left_ornament,
		23,
		Color(0.86, 0.68, 0.40, 1.0),
		0
	)

	header.add_child(left_ornament)

	var title_column := VBoxContainer.new()
	title_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_column.alignment = BoxContainer.ALIGNMENT_CENTER
	title_column.add_theme_constant_override("separation", 1)
	header.add_child(title_column)

	var title := Label.new()
	title.text = "AETHER ALTAR"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	_style_menu_label(
		title,
		25,
		Color(0.96, 0.82, 0.57, 1.0),
		2
	)

	title_column.add_child(title)

	var title_subtitle := Label.new()
	title_subtitle.text = "ANCIENT POWER EXCHANGE"
	title_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_style_menu_label(
		title_subtitle,
		10,
		Color(0.72, 0.61, 0.86, 1.0),
		0
	)

	title_column.add_child(title_subtitle)

	# CLOSE BUTTON
	var close_button := Button.new()
	close_button.text = "X"
	close_button.custom_minimum_size = Vector2(42, 36)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	_style_menu_button(
		close_button,
		Color(0.62, 0.39, 0.52, 1.0),
		true
	)

	close_button.pressed.connect(close_altar_menu)
	header.add_child(close_button)

	# INTRO
	var intro := Label.new()
	intro.text = "Tukarkan material yang kamu kumpulkan untuk memperkuat kemampuan Aero."
	intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_style_menu_label(
		intro,
		13,
		Color(0.82, 0.76, 0.91, 1.0),
		0
	)

	main_column.add_child(intro)

	main_column.add_child(_make_menu_divider())

	# LIGHT FRAGMENT
	var light_data := create_upgrade_row(
		"LIGHT FRAGMENT",
		"3 item → Energy maksimum +10. Batas Energy: 150.",
		_trade_light,
		light_fragment_icon,
		Color(0.72, 0.82, 1.0, 1.0),
		"✦"
	)

	light_status_label = light_data["status"]
	light_trade_button = light_data["button"]

	main_column.add_child(light_data["row"])

	# GUARDIAN SIGIL
	var guardian_data := create_upgrade_row(
		"GUARDIAN SIGIL",
		"3 item → Durasi Bubble Shield +1 detik. Bonus maksimal +2 detik.",
		_trade_guardian,
		guardian_sigil_icon,
		Color(0.55, 0.88, 0.91, 1.0),
		"⬡"
	)

	guardian_status_label = guardian_data["status"]
	guardian_trade_button = guardian_data["button"]

	main_column.add_child(guardian_data["row"])

	# VOID CORE
	var void_data := create_upgrade_row(
		"VOID CORE",
		"3 item → Pulihkan HP +3 dan Energy +20. HP maksimal 10.",
		_trade_void,
		void_core_icon,
		Color(0.86, 0.62, 1.0, 1.0),
		"◆"
	)

	void_status_label = void_data["status"]
	void_trade_button = void_data["button"]

	main_column.add_child(void_data["row"])

	main_column.add_child(_make_menu_divider())

	# FOOTER
	var footer := Label.new()
	footer.text = "TEKAN ESC ATAU X UNTUK MENUTUP"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_style_menu_label(
		footer,
		10,
		Color(0.68, 0.59, 0.79, 1.0),
		0
	)

	main_column.add_child(footer)

	# ORNATE BORDER OVERLAY
	if altar_popup_border != null:

		var border := TextureRect.new()
		border.name = "AltarDecorativeBorder"
		border.texture = altar_popup_border

		border.set_anchors_and_offsets_preset(
			Control.PRESET_FULL_RECT
		)

		border.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		border.stretch_mode = TextureRect.STRETCH_SCALE

		border.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		border.mouse_filter = Control.MOUSE_FILTER_IGNORE

		border.z_index = 20

		frame_container.add_child(border)

	else:

		push_warning(
			"Aset Altar Popup Border belum diatur pada Inspector."
		)

	menu_layer.visible = false


# ==========================================
# LABEL TYPOGRAPHY
# ==========================================

func _style_menu_label(
	label: Label,
	font_size: int,
	font_color: Color,
	outline_size: int = 0
) -> void:

	label.add_theme_font_size_override(
		"font_size",
		font_size
	)

	label.add_theme_color_override(
		"font_color",
		font_color
	)

	label.add_theme_color_override(
		"font_outline_color",
		Color(0.025, 0.012, 0.045, 0.95)
	)

	label.add_theme_color_override(
		"font_shadow_color",
		Color(0.22, 0.08, 0.38, 0.75)
	)

	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)

	if outline_size > 0:
		label.add_theme_constant_override(
			"outline_size",
			outline_size
		)

	# Cinzel untuk judul, nama item, ornamen, dan label besar.
	# Marcellus untuk deskripsi, status, subtitle, dan teks bantuan.
	var selected_font: Font = altar_body_font

	if font_size >= 16 and altar_title_font != null:
		selected_font = altar_title_font

	if selected_font == null:
		selected_font = altar_title_font

	if selected_font != null:
		label.add_theme_font_override(
			"font",
			selected_font
		)


# ==========================================
# DIVIDER
# ==========================================

func _make_menu_divider() -> ColorRect:

	var divider := ColorRect.new()

	divider.custom_minimum_size = Vector2(0, 2)
	divider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	divider.color = Color(0.62, 0.46, 0.30, 0.72)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE

	return divider


# ==========================================
# BUTTON STYLE
# ==========================================

func _make_button_style(
	background_color: Color,
	border_color: Color,
	border_width: int = 1
) -> StyleBoxFlat:

	var style := StyleBoxFlat.new()

	style.bg_color = background_color
	style.border_color = border_color

	style.set_border_width_all(border_width)
	style.set_corner_radius_all(7)

	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 7
	style.content_margin_bottom = 7

	return style


func _style_menu_button(
	button: Button,
	accent_color: Color,
	is_close_button: bool = false
) -> void:

	var base_color := Color(0.22, 0.14, 0.34, 1.0)
	var hover_color := Color(0.34, 0.22, 0.48, 1.0)
	var pressed_color := Color(0.15, 0.09, 0.25, 1.0)

	if is_close_button:

		base_color = Color(0.25, 0.12, 0.23, 1.0)
		hover_color = Color(0.48, 0.20, 0.34, 1.0)
		pressed_color = Color(0.16, 0.07, 0.16, 1.0)

	button.add_theme_stylebox_override(
		"normal",
		_make_button_style(base_color, accent_color, 1)
	)

	button.add_theme_stylebox_override(
		"hover",
		_make_button_style(
			hover_color,
			Color(1.0, 0.84, 0.58, 1.0),
			2
		)
	)

	button.add_theme_stylebox_override(
		"pressed",
		_make_button_style(pressed_color, accent_color, 1)
	)

	button.add_theme_stylebox_override(
		"disabled",
		_make_button_style(
			Color(0.15, 0.13, 0.20, 1.0),
			Color(0.34, 0.30, 0.39, 1.0),
			1
		)
	)

	button.add_theme_stylebox_override(
		"focus",
		_make_button_style(
			base_color,
			Color(1.0, 0.84, 0.58, 1.0),
			2
		)
	)

	button.add_theme_color_override(
		"font_color",
		Color(0.98, 0.88, 0.68, 1.0)
	)

	button.add_theme_color_override(
		"font_hover_color",
		Color(1.0, 0.96, 0.84, 1.0)
	)

	button.add_theme_color_override(
		"font_pressed_color",
		Color(0.92, 0.82, 0.68, 1.0)
	)

	button.add_theme_color_override(
		"font_disabled_color",
		Color(0.55, 0.51, 0.61, 1.0)
	)

	button.add_theme_font_size_override(
		"font_size",
		12 if is_close_button else 13
	)

	var button_font: Font = altar_title_font

	if button_font == null:
		button_font = altar_body_font

	if button_font != null:
		button.add_theme_font_override(
			"font",
			button_font
		)


# ==========================================
# ITEM CARD STYLE
# ==========================================

func _make_item_card_style(accent_color: Color) -> StyleBoxFlat:

	var style := StyleBoxFlat.new()

	style.bg_color = Color(0.085, 0.055, 0.14, 0.98)

	style.border_color = Color(
		accent_color.r,
		accent_color.g,
		accent_color.b,
		0.62
	)

	style.set_border_width_all(1)
	style.set_corner_radius_all(9)

	style.shadow_color = Color(0.015, 0.005, 0.035, 0.45)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 2)

	return style


# ==========================================
# CREATE UPGRADE ROW
# ==========================================

func create_upgrade_row(
	title_text: String,
	description_text: String,
	action: Callable,
	item_icon_texture: Texture2D,
	accent_color: Color,
	fallback_symbol: String
) -> Dictionary:

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 92)

	card.add_theme_stylebox_override(
		"panel",
		_make_item_card_style(accent_color)
	)

	var card_margin := MarginContainer.new()

	card_margin.add_theme_constant_override("margin_left", 11)
	card_margin.add_theme_constant_override("margin_right", 11)
	card_margin.add_theme_constant_override("margin_top", 6)
	card_margin.add_theme_constant_override("margin_bottom", 6)

	card.add_child(card_margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 13)

	card_margin.add_child(row)

	# ICON FRAME
	var icon_frame := PanelContainer.new()

	icon_frame.custom_minimum_size = Vector2(66, 66)
	icon_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var icon_frame_style := StyleBoxFlat.new()

	icon_frame_style.bg_color = Color(0.035, 0.022, 0.065, 1.0)

	icon_frame_style.border_color = Color(
		accent_color.r,
		accent_color.g,
		accent_color.b,
		0.9
	)

	icon_frame_style.set_border_width_all(1)
	icon_frame_style.set_corner_radius_all(8)

	icon_frame.add_theme_stylebox_override(
		"panel",
		icon_frame_style
	)

	row.add_child(icon_frame)

	var icon_center := CenterContainer.new()
	icon_frame.add_child(icon_center)

	if item_icon_texture != null:

		var icon := TextureRect.new()

		icon.name = "ItemIcon"
		icon.texture = item_icon_texture
		icon.custom_minimum_size = Vector2(56, 56)

		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE

		icon.stretch_mode = (
			TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		)

		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE

		icon_center.add_child(icon)

	else:

		var placeholder := Label.new()

		placeholder.text = fallback_symbol

		placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		placeholder.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

		_style_menu_label(
			placeholder,
			34,
			accent_color,
			1
		)

		icon_center.add_child(placeholder)

	# ITEM INFORMATION
	var info := VBoxContainer.new()

	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	info.add_theme_constant_override("separation", 3)

	row.add_child(info)

	var title := Label.new()
	title.text = title_text

	_style_menu_label(
		title,
		16,
		accent_color,
		1
	)

	info.add_child(title)

	var description := Label.new()
	description.text = description_text

	description.autowrap_mode = (
		TextServer.AUTOWRAP_WORD_SMART
	)

	_style_menu_label(
		description,
		12,
		Color(0.91, 0.87, 0.96, 1.0),
		0
	)

	info.add_child(description)

	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_style_menu_label(
		status,
		11,
		Color(0.72, 0.66, 0.82, 1.0),
		0
	)

	info.add_child(status)

	# TRADE BUTTON
	var trade_button := Button.new()

	trade_button.text = "TUKAR"
	trade_button.custom_minimum_size = Vector2(132, 46)

	trade_button.size_flags_vertical = (
		Control.SIZE_SHRINK_CENTER
	)

	trade_button.focus_mode = Control.FOCUS_NONE

	trade_button.mouse_default_cursor_shape = (
		Control.CURSOR_POINTING_HAND
	)

	_style_menu_button(
		trade_button,
		accent_color
	)

	trade_button.pressed.connect(action)

	row.add_child(trade_button)

	return {
		"row": card,
		"status": status,
		"button": trade_button
	}


# ==========================================
# OPEN MENU
# ==========================================

func open_altar_menu() -> void:

	if menu_open:
		return

	if not is_instance_valid(nearby_player):
		return

	if bool(nearby_player.get("is_dead")):
		return

	previous_pause_state = get_tree().paused

	menu_open = true

	interaction_prompt.visible = false

	_refresh_menu()

	menu_layer.visible = true
	menu_layer.show()

	get_tree().paused = true


# ==========================================
# CLOSE MENU
# ==========================================

func close_altar_menu() -> void:

	if not menu_open:
		return

	menu_open = false

	menu_layer.visible = false

	get_tree().paused = previous_pause_state

	if is_instance_valid(nearby_player):
		interaction_prompt.visible = true


# ==========================================
# REFRESH MENU
# ==========================================

func _refresh_menu() -> void:

	if light_status_label == null:
		return

	# LIGHT FRAGMENT
	var light_remaining := GameInventory.get_remaining_trades(
		"light_fragment"
	)

	light_status_label.text = (
		"Dimiliki: %d | Transaksi tersisa: %d"
		% [
			GameInventory.light_fragments,
			light_remaining
		]
	)

	light_trade_button.disabled = (
		not GameInventory.can_trade_light_fragments()
	)

	if light_remaining <= 0:
		light_trade_button.text = "MAKSIMAL"
	elif GameInventory.light_fragments < 3:
		light_trade_button.text = "ITEM KURANG"
	else:
		light_trade_button.text = "TUKAR"

	# GUARDIAN SIGIL
	var guardian_remaining := GameInventory.get_remaining_trades(
		"guardian_sigil"
	)

	guardian_status_label.text = (
		"Dimiliki: %d | Transaksi tersisa: %d"
		% [
			GameInventory.guardian_sigils,
			guardian_remaining
		]
	)

	guardian_trade_button.disabled = (
		not GameInventory.can_trade_guardian_sigils()
	)

	if guardian_remaining <= 0:
		guardian_trade_button.text = "MAKSIMAL"
	elif GameInventory.guardian_sigils < 3:
		guardian_trade_button.text = "ITEM KURANG"
	else:
		guardian_trade_button.text = "TUKAR"

	# VOID CORE
	var void_remaining := GameInventory.get_remaining_trades(
		"void_core"
	)

	if not is_instance_valid(nearby_player):

		void_trade_button.disabled = true
		void_status_label.text = "Player tidak ditemukan."

		return

	var current_hp := int(
		nearby_player.get("health")
	)

	var current_energy := int(
		nearby_player.get("energy")
	)

	var current_max_energy := int(
		nearby_player.call("get_max_energy")
	)

	var can_void := GameInventory.can_trade_void_cores(
		current_hp,
		current_energy,
		current_max_energy
	)

	void_status_label.text = (
		"Dimiliki: %d | Sisa transaksi: %d | HP: %d/10 | Energy: %d/%d"
		% [
			GameInventory.void_cores,
			void_remaining,
			current_hp,
			current_energy,
			current_max_energy
		]
	)

	void_trade_button.disabled = not can_void

	if void_remaining <= 0:
		void_trade_button.text = "MAKSIMAL"
	elif GameInventory.void_cores < 3:
		void_trade_button.text = "ITEM KURANG"
	elif not can_void:
		void_trade_button.text = "PENUH"
	else:
		void_trade_button.text = "TUKAR"


# ==========================================
# TRADE LIGHT FRAGMENT
# ==========================================

func _trade_light() -> void:

	if GameInventory.trade_light_fragments():
		print("Light Fragment berhasil ditukarkan!")

	_refresh_menu()


# ==========================================
# TRADE GUARDIAN SIGIL
# ==========================================

func _trade_guardian() -> void:

	if GameInventory.trade_guardian_sigils():
		print("Guardian Sigil berhasil ditukarkan!")

	_refresh_menu()


# ==========================================
# TRADE VOID CORE
# ==========================================

func _trade_void() -> void:

	if not is_instance_valid(nearby_player):
		return

	var current_hp := int(
		nearby_player.get("health")
	)

	var current_energy := int(
		nearby_player.get("energy")
	)

	var current_max_energy := int(
		nearby_player.call("get_max_energy")
	)

	if GameInventory.trade_void_cores(
		current_hp,
		current_energy,
		current_max_energy
	):

		print("Void Core berhasil ditukarkan!")

	_refresh_menu()


# ==========================================
# CLEANUP
# ==========================================

func _exit_tree() -> void:

	if menu_open:
		get_tree().paused = previous_pause_state
