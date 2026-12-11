
extends Node

# =========================================================
# BUBBLE KNIGHT - FINAL ENDING CUTSCENE
# Godot 4.7
#
# Dipanggil langsung oleh Door.gd setelah animasi pintu
# Crimson Keep selesai dibuka.
# =========================================================

@export_group("Ending Settings")

@export var main_menu_scene: PackedScene

@export_range(1.0, 1.2)
var ending_camera_zoom: float = 1.06

@export var ending_text: String = "THE JOURNEY IS COMPLETE"
@export var final_subtitle: String = "THANK YOU FOR PLAYING"


# =========================================================
# GAME REFERENCES
# =========================================================

var main_node: Node
var player: CharacterBody2D
var camera: Camera2D
var environment: CanvasItem

var original_camera_zoom: Vector2 = Vector2.ONE
var original_camera_offset: Vector2 = Vector2.ZERO
var original_environment_modulate: Color = Color.WHITE

var ending_started: bool = false


# =========================================================
# UI REFERENCES
# =========================================================

var overlay_layer: CanvasLayer
var overlay_control: Control

var fade_rect: ColorRect
var flash_rect: ColorRect
var vignette_rect: ColorRect

var top_bar: ColorRect
var bottom_bar: ColorRect

var location_label: Label
var ending_label: Label
var title_label: Label
var subtitle_label: Label
var continue_label: Label

var menu_button: Button

var effects_root: Node2D

var sigil_outer: MagicSigil
var sigil_inner: MagicSigil


# =========================================================
# MAGIC SIGIL
# =========================================================

class MagicSigil extends Node2D:

	var radius: float = 145.0
	var tint: Color = Color(0.45, 0.78, 1.0, 0.8)

	func _draw() -> void:

		# Lingkaran utama.
		draw_arc(
			Vector2.ZERO,
			radius,
			0.0,
			TAU,
			100,
			tint,
			2.0,
			true
		)

		# Lingkaran bagian dalam.
		draw_arc(
			Vector2.ZERO,
			radius * 0.86,
			0.0,
			TAU,
			100,
			tint,
			1.2,
			true
		)

		draw_arc(
			Vector2.ZERO,
			radius * 0.58,
			0.0,
			TAU,
			80,
			tint,
			1.0,
			true
		)

		# Ornamen rune.
		for i in range(12):

			var angle := TAU * float(i) / 12.0

			var direction := Vector2(
				cos(angle),
				sin(angle)
			)

			draw_line(
				direction * radius * 0.72,
				direction * radius * 0.96,
				tint,
				2.0,
				true
			)


# =========================================================
# READY
# =========================================================

func _ready() -> void:

	# Cutscene tetap bisa berjalan saat game pause.
	process_mode = Node.PROCESS_MODE_ALWAYS

	main_node = get_parent()

	if main_node == null:

		push_error(
			"[Ending] Root level tidak ditemukan."
		)

		return

	# Cari Player.
	player = main_node.get_node_or_null(
		"Player"
	) as CharacterBody2D

	if player == null:

		player = _find_node_by_name(
			main_node,
			"Player"
		) as CharacterBody2D

	if player == null:

		push_error(
			"[Ending] Player tidak ditemukan."
		)

		return

	# Cari Camera.
	camera = player.get_node_or_null(
		"Camera2D"
	) as Camera2D

	if camera == null:

		push_error(
			"[Ending] Camera2D tidak ditemukan."
		)

		return

	# Cari Environment.
	var environment_node := _find_node_by_name(
		main_node,
		"Environment"
	)

	if environment_node is CanvasItem:
		environment = environment_node as CanvasItem

	# Simpan kondisi awal.
	original_camera_zoom = camera.zoom
	original_camera_offset = camera.offset

	if environment != null:
		original_environment_modulate = environment.modulate

	# Bangun tampilan ending.
	_create_overlay()

	print("[Ending] EndingCutscene initialized.")


# =========================================================
# FIND NODE
# =========================================================

func _find_node_by_name(
	root: Node,
	target_name: String
) -> Node:

	if root.name == target_name:
		return root

	for child in root.get_children():

		var found := _find_node_by_name(
			child,
			target_name
		)

		if found != null:
			return found

	return null


# =========================================================
# HIDE GAME HUD
# =========================================================

func _hide_game_hud() -> void:

	# Sembunyikan HUD utama.
	var hud := _find_node_by_name(
		main_node,
		"HUD"
	)

	if hud is CanvasLayer:
		hud.visible = false

	elif hud is CanvasItem:
		hud.visible = false

	# Sembunyikan Inventory HUD.
	var inventory_hud := _find_node_by_name(
		main_node,
		"InventoryHUD"
	)

	if inventory_hud is CanvasLayer:
		inventory_hud.visible = false

	elif inventory_hud is CanvasItem:
		inventory_hud.visible = false


# =========================================================
# FREEZE PLAYER
# =========================================================

func _freeze_player() -> void:

	if not is_instance_valid(player):
		return

	# Hentikan gerakan Aero.
	player.velocity = Vector2.ZERO

	player.set_process(false)
	player.set_physics_process(false)

	player.set_process_input(false)
	player.set_process_unhandled_input(false)


# =========================================================
# CREATE OVERLAY
# =========================================================

func _create_overlay() -> void:

	# CanvasLayer.
	overlay_layer = CanvasLayer.new()

	overlay_layer.layer = 100
	overlay_layer.process_mode = Node.PROCESS_MODE_ALWAYS

	add_child(overlay_layer)

	# Control utama.
	overlay_control = Control.new()

	overlay_control.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	overlay_control.process_mode = Node.PROCESS_MODE_ALWAYS

	overlay_control.mouse_filter = Control.MOUSE_FILTER_IGNORE

	overlay_layer.add_child(overlay_control)

	# -----------------------------------------------------
	# FADE RECT
	# -----------------------------------------------------

	fade_rect = ColorRect.new()

	fade_rect.color = Color.BLACK
	fade_rect.modulate.a = 0.0

	fade_rect.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	overlay_control.add_child(fade_rect)

	# -----------------------------------------------------
	# VIGNETTE
	# -----------------------------------------------------

	vignette_rect = ColorRect.new()

	vignette_rect.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	vignette_rect.modulate.a = 0.0

	var vignette_shader := Shader.new()

	vignette_shader.code = """
	shader_type canvas_item;

	uniform vec4 vignette_color : source_color =
		vec4(0.015, 0.025, 0.08, 1.0);

	uniform float strength : hint_range(0.0, 1.0) = 0.40;

	void fragment() {

		float distance_from_center =
			distance(SCREEN_UV, vec2(0.5));

		float shade = smoothstep(
			0.22,
			0.78,
			distance_from_center
		);

		COLOR = vec4(
			vignette_color.rgb,
			shade * strength
		);
	}
	"""

	var vignette_material := ShaderMaterial.new()

	vignette_material.shader = vignette_shader

	vignette_rect.material = vignette_material

	overlay_control.add_child(vignette_rect)

	# -----------------------------------------------------
	# LIGHT FLASH
	# -----------------------------------------------------

	flash_rect = ColorRect.new()

	flash_rect.color = Color(0.65, 0.87, 1.0)
	flash_rect.modulate.a = 0.0

	flash_rect.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	overlay_control.add_child(flash_rect)

	# -----------------------------------------------------
	# MAGIC EFFECTS
	# -----------------------------------------------------

	effects_root = Node2D.new()

	overlay_control.add_child(effects_root)

	_create_magic_sigils()

	# -----------------------------------------------------
	# FONT
	# -----------------------------------------------------

	var title_font := SystemFont.new()

	title_font.font_names = PackedStringArray([
		"Cinzel",
		"Georgia",
		"Times New Roman"
	])

	title_font.allow_system_fallback = true
	title_font.font_weight = 700

	var subtitle_font := SystemFont.new()

	subtitle_font.font_names = PackedStringArray([
		"Montserrat",
		"Georgia",
		"Arial"
	])

	subtitle_font.allow_system_fallback = true

	# -----------------------------------------------------
	# LOCATION LABEL
	# -----------------------------------------------------

	location_label = _make_label(
		"CRIMSON KEEP",
		16,
		subtitle_font,
		Color(0.88, 0.73, 0.45)
	)

	location_label.anchor_left = 0.0
	location_label.anchor_right = 1.0

	location_label.anchor_top = 0.25
	location_label.anchor_bottom = 0.32

	location_label.offset_left = 20
	location_label.offset_right = -20

	overlay_control.add_child(location_label)

	# -----------------------------------------------------
	# ENDING LABEL
	# -----------------------------------------------------

	ending_label = _make_label(
		ending_text,
		25,
		title_font,
		Color(0.86, 0.93, 1.0)
	)

	ending_label.anchor_left = 0.0
	ending_label.anchor_right = 1.0

	ending_label.anchor_top = 0.35
	ending_label.anchor_bottom = 0.46

	ending_label.offset_left = 15
	ending_label.offset_right = -15

	overlay_control.add_child(ending_label)

	# -----------------------------------------------------
	# MAIN TITLE
	# -----------------------------------------------------

	title_label = _make_label(
		"BUBBLE KNIGHT",
		70,
		title_font,
		Color(0.78, 0.92, 1.0)
	)

	title_label.add_theme_color_override(
		"font_outline_color",
		Color(0.025, 0.045, 0.12)
	)

	title_label.add_theme_color_override(
		"font_shadow_color",
		Color(0.10, 0.45, 0.95, 0.9)
	)

	title_label.add_theme_constant_override(
		"outline_size",
		8
	)

	title_label.add_theme_constant_override(
		"shadow_offset_x",
		2
	)

	title_label.add_theme_constant_override(
		"shadow_offset_y",
		5
	)

	title_label.add_theme_constant_override(
		"shadow_outline_size",
		12
	)

	title_label.anchor_left = 0.0
	title_label.anchor_right = 1.0

	title_label.anchor_top = 0.43
	title_label.anchor_bottom = 0.57

	title_label.offset_left = 15
	title_label.offset_right = -15

	overlay_control.add_child(title_label)

	# -----------------------------------------------------
	# SUBTITLE
	# -----------------------------------------------------

	subtitle_label = _make_label(
		final_subtitle,
		20,
		subtitle_font,
		Color(0.91, 0.78, 0.49)
	)

	subtitle_label.anchor_left = 0.0
	subtitle_label.anchor_right = 1.0

	subtitle_label.anchor_top = 0.59
	subtitle_label.anchor_bottom = 0.67

	subtitle_label.offset_left = 15
	subtitle_label.offset_right = -15

	overlay_control.add_child(subtitle_label)

	# -----------------------------------------------------
	# CONTINUE TEXT
	# -----------------------------------------------------

	continue_label = _make_label(
		"YOUR ADVENTURE WILL LIVE ON...",
		15,
		subtitle_font,
		Color(0.72, 0.80, 0.94)
	)

	continue_label.anchor_left = 0.0
	continue_label.anchor_right = 1.0

	continue_label.anchor_top = 0.70
	continue_label.anchor_bottom = 0.78

	continue_label.offset_left = 15
	continue_label.offset_right = -15

	overlay_control.add_child(continue_label)

	# -----------------------------------------------------
	# MAIN MENU BUTTON
	# -----------------------------------------------------

	menu_button = Button.new()

	menu_button.text = "MAIN MENU"

	menu_button.custom_minimum_size = Vector2(230, 54)

	menu_button.anchor_left = 0.5
	menu_button.anchor_right = 0.5

	menu_button.anchor_top = 0.83
	menu_button.anchor_bottom = 0.83

	menu_button.offset_left = -115
	menu_button.offset_right = 115

	menu_button.offset_top = 0
	menu_button.offset_bottom = 54

	menu_button.modulate.a = 0.0

	menu_button.disabled = true

	menu_button.process_mode = Node.PROCESS_MODE_ALWAYS

	menu_button.mouse_filter = Control.MOUSE_FILTER_STOP

	_style_menu_button()

	menu_button.pressed.connect(_on_menu_pressed)

	overlay_control.add_child(menu_button)

	# -----------------------------------------------------
	# CINEMATIC BARS
	# -----------------------------------------------------

	top_bar = ColorRect.new()

	top_bar.color = Color.BLACK

	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0

	top_bar.anchor_top = 0.0
	top_bar.anchor_bottom = 0.0

	top_bar.offset_bottom = 0

	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	overlay_control.add_child(top_bar)

	bottom_bar = ColorRect.new()

	bottom_bar.color = Color.BLACK

	bottom_bar.anchor_left = 0.0
	bottom_bar.anchor_right = 1.0

	bottom_bar.anchor_top = 1.0
	bottom_bar.anchor_bottom = 1.0

	bottom_bar.offset_top = 0

	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	overlay_control.add_child(bottom_bar)

	# -----------------------------------------------------
	# HIDE ALL ENDING TEXT INITIALLY
	# -----------------------------------------------------

	location_label.modulate.a = 0.0
	ending_label.modulate.a = 0.0
	title_label.modulate.a = 0.0
	subtitle_label.modulate.a = 0.0
	continue_label.modulate.a = 0.0

	title_label.scale = Vector2(0.85, 0.85)


# =========================================================
# LABEL HELPER
# =========================================================

func _make_label(
	content: String,
	font_size: int,
	font: Font,
	font_color: Color
) -> Label:

	var label := Label.new()

	label.text = content

	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	label.add_theme_font_override(
		"font",
		font
	)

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
		Color(0.025, 0.035, 0.09)
	)

	label.add_theme_constant_override(
		"outline_size",
		3
	)

	return label


# =========================================================
# TWEEN HELPER
# =========================================================

func _new_cutscene_tween() -> Tween:

	var tween := create_tween()

	tween.set_pause_mode(
		Tween.TWEEN_PAUSE_PROCESS
	)

	return tween


# =========================================================
# MENU BUTTON STYLE
# =========================================================

func _style_menu_button() -> void:

	var normal := StyleBoxFlat.new()

	normal.bg_color = Color(0.07, 0.15, 0.28, 0.95)

	normal.border_color = Color(0.47, 0.76, 0.95)

	normal.set_border_width_all(2)

	normal.set_corner_radius_all(8)

	normal.content_margin_left = 18
	normal.content_margin_right = 18
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10

	var hover := normal.duplicate() as StyleBoxFlat

	hover.bg_color = Color(0.13, 0.27, 0.44, 1.0)

	hover.border_color = Color(0.85, 0.91, 1.0)

	var pressed := normal.duplicate() as StyleBoxFlat

	pressed.bg_color = Color(0.04, 0.09, 0.20, 1.0)

	menu_button.add_theme_stylebox_override(
		"normal",
		normal
	)

	menu_button.add_theme_stylebox_override(
		"hover",
		hover
	)

	menu_button.add_theme_stylebox_override(
		"pressed",
		pressed
	)

	menu_button.add_theme_color_override(
		"font_color",
		Color(0.88, 0.95, 1.0)
	)

	menu_button.add_theme_color_override(
		"font_hover_color",
		Color.WHITE
	)

	menu_button.add_theme_font_size_override(
		"font_size",
		19
	)


# =========================================================
# CREATE MAGIC SIGILS
# =========================================================

func _create_magic_sigils() -> void:

	var viewport_size := get_viewport().get_visible_rect().size

	var center := viewport_size / 2.0

	sigil_outer = MagicSigil.new()

	sigil_outer.radius = 190.0

	sigil_outer.tint = Color(
		0.43,
		0.78,
		1.0,
		0.8
	)

	sigil_outer.position = center

	sigil_outer.modulate.a = 0.0

	effects_root.add_child(sigil_outer)

	sigil_inner = MagicSigil.new()

	sigil_inner.radius = 145.0

	sigil_inner.tint = Color(
		0.95,
		0.77,
		0.43,
		0.7
	)

	sigil_inner.position = center

	sigil_inner.modulate.a = 0.0

	effects_root.add_child(sigil_inner)


# =========================================================
# ROTATE MAGIC SIGILS
# =========================================================

func _start_sigil_rotation() -> void:

	var outer_spin := _new_cutscene_tween()

	outer_spin.set_loops()

	outer_spin.tween_property(
		sigil_outer,
		"rotation",
		TAU,
		30.0
	).as_relative().set_trans(
		Tween.TRANS_LINEAR
	)

	var inner_spin := _new_cutscene_tween()

	inner_spin.set_loops()

	inner_spin.tween_property(
		sigil_inner,
		"rotation",
		-TAU,
		24.0
	).as_relative().set_trans(
		Tween.TRANS_LINEAR
	)


# =========================================================
# START ENDING
# =========================================================

func start_ending() -> void:

	if ending_started:
		return

	if player == null or camera == null:

		push_error(
			"[Ending] Player atau Camera belum siap."
		)

		return

	ending_started = true

	print("[Ending] Starting cinematic.")

	# Sembunyikan HUD.
	_hide_game_hud()

	# Hentikan hanya Player.
	_freeze_player()

	# Jalankan animasi.
	_play_ending()


# =========================================================
# PLAY ENDING
# =========================================================

func _play_ending() -> void:

	# Pastikan fade dimulai dari transparan.
	fade_rect.modulate.a = 0.0

	# -----------------------------------------------------
	# STAGE 1 - CINEMATIC REVEAL
	# -----------------------------------------------------

	var reveal := _new_cutscene_tween()

	reveal.set_parallel(true)

	reveal.tween_property(
		fade_rect,
		"modulate:a",
		0.28,
		1.4
	)

	reveal.tween_property(
		vignette_rect,
		"modulate:a",
		1.0,
		1.5
	)

	reveal.tween_property(
		camera,
		"zoom",
		original_camera_zoom * ending_camera_zoom,
		2.5
	)

	reveal.tween_property(
		camera,
		"offset",
		original_camera_offset + Vector2(0, -10),
		2.5
	)

	reveal.tween_property(
		top_bar,
		"offset_bottom",
		48.0,
		1.1
	)

	reveal.tween_property(
		bottom_bar,
		"offset_top",
		-48.0,
		1.1
	)

	await reveal.finished

	# -----------------------------------------------------
	# STAGE 2 - MAGIC LIGHT FLASH
	# -----------------------------------------------------

	var flash := _new_cutscene_tween()

	flash.tween_property(
		flash_rect,
		"modulate:a",
		0.30,
		0.15
	)

	flash.tween_property(
		flash_rect,
		"modulate:a",
		0.0,
		0.9
	)

	await get_tree().create_timer(
		0.5,
		true
	).timeout

	# -----------------------------------------------------
	# STAGE 3 - MAGIC SIGILS
	# -----------------------------------------------------

	var magic := _new_cutscene_tween()

	magic.set_parallel(true)

	magic.tween_property(
		sigil_outer,
		"modulate:a",
		0.75,
		1.5
	)

	magic.tween_property(
		sigil_inner,
		"modulate:a",
		0.52,
		1.5
	)

	magic.tween_property(
		sigil_outer,
		"scale",
		Vector2(1.08, 1.08),
		2.0
	)

	magic.tween_property(
		sigil_inner,
		"scale",
		Vector2(1.04, 1.04),
		2.0
	)

	_start_sigil_rotation()

	_spawn_sparkles()

	await magic.finished

	await get_tree().create_timer(
		0.9,
		true
	).timeout

	# -----------------------------------------------------
	# STAGE 4 - ENDING MESSAGE
	# -----------------------------------------------------

	var message_tween := _new_cutscene_tween()

	message_tween.tween_property(
		ending_label,
		"modulate:a",
		1.0,
		1.5
	)

	await message_tween.finished

	await get_tree().create_timer(
		2.4,
		true
	).timeout

	var message_out := _new_cutscene_tween()

	message_out.tween_property(
		ending_label,
		"modulate:a",
		0.0,
		0.8
	)

	await message_out.finished

	# -----------------------------------------------------
	# STAGE 5 - BUBBLE KNIGHT LOGO
	# -----------------------------------------------------

	var title_tween := _new_cutscene_tween()

	title_tween.set_parallel(true)

	title_tween.tween_property(
		location_label,
		"modulate:a",
		1.0,
		1.0
	)

	title_tween.tween_property(
		title_label,
		"modulate:a",
		1.0,
		1.4
	)

	title_tween.tween_property(
		title_label,
		"scale",
		Vector2.ONE,
		1.4
	).set_trans(
		Tween.TRANS_BACK
	).set_ease(
		Tween.EASE_OUT
	)

	title_tween.tween_property(
		subtitle_label,
		"modulate:a",
		1.0,
		1.4
	).set_delay(0.5)

	title_tween.tween_property(
		continue_label,
		"modulate:a",
		1.0,
		1.4
	).set_delay(1.0)

	await title_tween.finished

	await get_tree().create_timer(
		3.0,
		true
	).timeout

	# -----------------------------------------------------
	# STAGE 6 - MAIN MENU BUTTON
	# -----------------------------------------------------

	var button_tween := _new_cutscene_tween()

	button_tween.tween_property(
		menu_button,
		"modulate:a",
		1.0,
		1.0
	)

	await button_tween.finished

	# Aktifkan tombol setelah seluruh animasi selesai.
	menu_button.disabled = (
		main_menu_scene == null
	)

	print("[Ending] Ending cinematic complete.")


# =========================================================
# SPAWN SPARKLES
# =========================================================

func _spawn_sparkles() -> void:

	var viewport_size := get_viewport().get_visible_rect().size

	for i in range(28):

		var sparkle := Polygon2D.new()

		sparkle.polygon = PackedVector2Array([
			Vector2(0, -5),
			Vector2(1.8, -1.8),
			Vector2(5, 0),
			Vector2(1.8, 1.8),
			Vector2(0, 5),
			Vector2(-1.8, 1.8),
			Vector2(-5, 0),
			Vector2(-1.8, -1.8)
		])

		sparkle.color = Color(
			randf_range(0.65, 0.9),
			randf_range(0.82, 1.0),
			1.0
		)

		sparkle.position = Vector2(
			randf_range(30.0, viewport_size.x - 30.0),
			randf_range(45.0, viewport_size.y - 45.0)
		)

		sparkle.scale = Vector2.ONE * randf_range(
			0.7,
			1.6
		)

		sparkle.modulate.a = 0.0

		effects_root.add_child(sparkle)

		var sparkle_tween := _new_cutscene_tween()

		sparkle_tween.set_parallel(true)

		sparkle_tween.tween_property(
			sparkle,
			"modulate:a",
			randf_range(0.45, 0.9),
			0.6
		)

		sparkle_tween.tween_property(
			sparkle,
			"position",
			sparkle.position + Vector2(
				randf_range(-25.0, 25.0),
				-randf_range(35.0, 85.0)
			),
			2.8
		)

		sparkle_tween.chain().tween_property(
			sparkle,
			"modulate:a",
			0.0,
			1.0
		)

		sparkle_tween.finished.connect(
			func():
				if is_instance_valid(sparkle):
					sparkle.queue_free()
		)


# =========================================================
# MAIN MENU
# =========================================================

func _on_menu_pressed() -> void:

	if main_menu_scene == null:

		push_warning(
			"Main Menu Scene belum dipasang di Inspector."
		)

		return

	get_tree().paused = false

	get_tree().change_scene_to_packed(
		main_menu_scene
	)
