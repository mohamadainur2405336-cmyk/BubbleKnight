
extends Node

# =========================================================
# BUBBLE KNIGHT - CINEMATIC OPENING
# Godot 4.7
# =========================================================

@export var wait_for_dialogue: bool = true
@export var dialogue_start_delay: float = 0.9

@export_range(0.85, 1.0) var opening_zoom: float = 0.96
@export_range(1.0, 1.15) var closing_zoom: float = 1.04

# Penanda agar opening tidak diputar ulang saat Level 1 di-reload.
const OPENING_COMPLETED_META: StringName = &"bloodmoon_opening_cutscene_completed"

var main_node: Node
var player: CharacterBody2D
var camera: Camera2D
var environment: CanvasItem
var visual: CanvasItem

var overlay_layer: CanvasLayer
var overlay_control: Control
var fade_rect: ColorRect
var vignette_rect: ColorRect
var flash_rect: ColorRect

var top_bar: ColorRect
var bottom_bar: ColorRect

var location_label: Label
var title_label: Label
var subtitle_label: Label

var effects_root: Node2D
var sigil_outer: MagicSigil
var sigil_inner: MagicSigil

var original_camera_zoom: Vector2
var original_camera_offset: Vector2
var original_environment_modulate: Color
var original_visual_modulate: Color

var saved_nodes: Array[Dictionary] = []
var player_process_state: Dictionary = {}

var cutscene_finished: bool = false


# =========================================================
# MAGIC SIGIL - GAMBARAN LINGKARAN SIHIR
# =========================================================

class MagicSigil extends Node2D:
	var radius: float = 145.0
	var tint: Color = Color(0.45, 0.78, 1.0, 0.8)

	func _draw() -> void:
		var center := Vector2.ZERO

		# Lingkaran utama.
		draw_arc(
			center, radius,
			0.0, TAU, 100,
			tint, 2.0, true
		)

		# Lingkaran bagian dalam.
		draw_arc(
			center, radius * 0.86,
			0.0, TAU, 100,
			tint, 1.2, true
		)

		draw_arc(
			center, radius * 0.58,
			0.0, TAU, 80,
			tint, 1.0, true
		)

		# Garis-garis rune.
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

		# Ornamen segitiga kecil.
		for i in range(6):
			var angle := TAU * float(i) / 6.0
			var direction := Vector2(
				cos(angle),
				sin(angle)
			)

			var point := direction * radius * 0.69
			var side := Vector2(
				-direction.y,
				direction.x
			) * 7.0

			draw_line(
				point - side,
				point + side,
				tint,
				2.0,
				true
			)

		# Garis rune pendek di bagian dalam.
		for i in range(8):
			var angle := TAU * float(i) / 8.0
			var direction := Vector2(
				cos(angle),
				sin(angle)
			)

			draw_line(
				direction * radius * 0.39,
				direction * radius * 0.48,
				tint,
				2.0,
				true
			)


# =========================================================
# READY
# =========================================================

func _ready() -> void:
	main_node = get_parent()

	if main_node == null:
		push_error("OpeningCutscene harus menjadi child langsung Main.")
		queue_free()
		return

	# Saat retry Level 1, opening sudah pernah selesai.
	# Lewati cutscene tanpa menyentuh HUD atau gameplay.
	if get_tree().has_meta(OPENING_COMPLETED_META):
		cutscene_finished = true
		queue_free()
		return

	player = main_node.get_node_or_null("Player") as CharacterBody2D
	environment = main_node.get_node_or_null("Environment") as CanvasItem

	if player == null:
		push_error("Player tidak ditemukan.")
		queue_free()
		return

	camera = player.get_node_or_null("Camera2D") as Camera2D
	visual = player.get_node_or_null("Visual") as CanvasItem

	if camera == null:
		push_error("Camera2D tidak ditemukan.")
		queue_free()
		return

	original_camera_zoom = camera.zoom
	original_camera_offset = camera.offset

	if environment != null:
		original_environment_modulate = environment.modulate

	if visual != null:
		original_visual_modulate = visual.modulate

	_create_overlay()

	await get_tree().process_frame

	# Titik tengah untuk animasi skala judul.
	title_label.pivot_offset = title_label.size / 2.0
	location_label.pivot_offset = location_label.size / 2.0

	if wait_for_dialogue:
		await get_tree().create_timer(dialogue_start_delay).timeout

		while DialogueManager.is_dialogue_active():
			await get_tree().process_frame

	_play_opening()


# =========================================================
# MEMBUAT OVERLAY
# =========================================================

func _create_overlay() -> void:
	overlay_layer = CanvasLayer.new()
	overlay_layer.layer = 100
	add_child(overlay_layer)

	overlay_control = Control.new()
	overlay_control.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)
	overlay_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_layer.add_child(overlay_control)

	# -----------------------------------------------------
	# FADE RECT
	# -----------------------------------------------------

	fade_rect = ColorRect.new()
	fade_rect.color = Color.BLACK
	fade_rect.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_control.add_child(fade_rect)

	# -----------------------------------------------------
	# VIGNETTE / SISI LAYAR LEBIH GELAP
	# -----------------------------------------------------

	vignette_rect = ColorRect.new()
	vignette_rect.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)
	vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var vignette_shader := Shader.new()
	vignette_shader.code = """
	shader_type canvas_item;

	uniform vec4 vignette_color : source_color =
		vec4(0.015, 0.025, 0.08, 1.0);

	uniform float strength : hint_range(0.0, 1.0) = 0.36;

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
	flash_rect.color = Color(0.62, 0.85, 1.0, 1.0)
	flash_rect.modulate.a = 0.0
	flash_rect.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_control.add_child(flash_rect)

	# -----------------------------------------------------
	# FX ROOT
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
	subtitle_font.font_weight = 500

	# -----------------------------------------------------
	# LOCATION NAME
	# -----------------------------------------------------

	location_label = Label.new()
	location_label.text = "B L O O D M O O N   C A S T L E"
	location_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	location_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	location_label.anchor_left = 0.0
	location_label.anchor_right = 1.0
	location_label.anchor_top = 0.29
	location_label.anchor_bottom = 0.36
	location_label.offset_left = 15
	location_label.offset_right = -15

	location_label.modulate.a = 0.0
	location_label.add_theme_font_override("font", subtitle_font)
	location_label.add_theme_font_size_override("font_size", 16)

	location_label.add_theme_color_override(
		"font_color",
		Color(0.88, 0.73, 0.45)
	)
	location_label.add_theme_constant_override("outline_size", 2)

	overlay_control.add_child(location_label)

	# -----------------------------------------------------
	# MAIN TITLE
	# -----------------------------------------------------

	title_label = Label.new()
	title_label.text = "BUBBLE KNIGHT"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	title_label.anchor_left = 0.0
	title_label.anchor_right = 1.0
	title_label.anchor_top = 0.37
	title_label.anchor_bottom = 0.53
	title_label.offset_left = 15
	title_label.offset_right = -15

	title_label.modulate.a = 0.0
	title_label.scale = Vector2(0.84, 0.84)

	title_label.add_theme_font_override("font", title_font)
	title_label.add_theme_font_size_override("font_size", 68)

	title_label.add_theme_color_override(
		"font_color",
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

	title_label.add_theme_constant_override("outline_size", 8)
	title_label.add_theme_constant_override("shadow_offset_x", 2)
	title_label.add_theme_constant_override("shadow_offset_y", 5)
	title_label.add_theme_constant_override("shadow_outline_size", 12)

	overlay_control.add_child(title_label)

	# -----------------------------------------------------
	# SUBTITLE
	# -----------------------------------------------------

	subtitle_label = Label.new()
	subtitle_label.text = "A JOURNEY BEGINS"
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	subtitle_label.anchor_left = 0.0
	subtitle_label.anchor_right = 1.0
	subtitle_label.anchor_top = 0.55
	subtitle_label.anchor_bottom = 0.64
	subtitle_label.offset_left = 15
	subtitle_label.offset_right = -15

	subtitle_label.modulate.a = 0.0
	subtitle_label.add_theme_font_override("font", subtitle_font)
	subtitle_label.add_theme_font_size_override("font_size", 21)

	subtitle_label.add_theme_color_override(
		"font_color",
		Color(0.91, 0.78, 0.49)
	)

	subtitle_label.add_theme_color_override(
		"font_outline_color",
		Color(0.08, 0.05, 0.03)
	)

	subtitle_label.add_theme_constant_override("outline_size", 2)

	overlay_control.add_child(subtitle_label)

	# -----------------------------------------------------
	# CINEMATIC BLACK BARS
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
	bottom_bar.offset_bottom = 0
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_control.add_child(bottom_bar)


# =========================================================
# MAGIC SIGILS
# =========================================================

func _create_magic_sigils() -> void:
	var center := get_viewport().get_visible_rect().size / 2.0

	sigil_outer = MagicSigil.new()
	sigil_outer.radius = 155.0
	sigil_outer.tint = Color(0.43, 0.78, 1.0, 0.8)
	sigil_outer.position = center
	sigil_outer.modulate.a = 0.0
	effects_root.add_child(sigil_outer)

	sigil_inner = MagicSigil.new()
	sigil_inner.radius = 112.0
	sigil_inner.tint = Color(0.95, 0.77, 0.43, 0.7)
	sigil_inner.position = center
	sigil_inner.scale = Vector2(0.95, 0.95)
	sigil_inner.modulate.a = 0.0
	effects_root.add_child(sigil_inner)


func _start_sigil_rotation() -> void:
	var outer_spin := create_tween()
	outer_spin.set_loops()

	outer_spin.tween_property(
		sigil_outer,
		"rotation",
		TAU,
		28.0
	).as_relative().set_trans(Tween.TRANS_LINEAR)

	var inner_spin := create_tween()
	inner_spin.set_loops()

	inner_spin.tween_property(
		sigil_inner,
		"rotation",
		-TAU,
		22.0
	).as_relative().set_trans(Tween.TRANS_LINEAR)


# =========================================================
# GAMEPLAY FREEZE / RESTORE
# =========================================================

func _freeze_gameplay() -> void:
	saved_nodes.clear()

	player_process_state = {
		"process": player.is_processing(),
		"physics": player.is_physics_processing(),
		"input": player.is_processing_input(),
		"unhandled_input": player.is_processing_unhandled_input()
	}

	player.set_process(false)
	player.set_physics_process(false)
	player.set_process_input(false)
	player.set_process_unhandled_input(false)

	for child in main_node.get_children():
		if child == self:
			continue

		if child.name in [
			"Player",
			"Environment",
			"InGameBGM",
			"StoryIntro"
		]:
			continue

		var is_canvas_layer := child is CanvasLayer
		var is_canvas_item := child is CanvasItem

		var state: Dictionary = {
			"node": child,
			"process_mode": child.process_mode,
			"is_canvas_layer": is_canvas_layer,
			"is_canvas": is_canvas_item
		}

		# CanvasLayer biasa dipakai untuk HUD dan Inventory.
		if is_canvas_layer:
			state["visible"] = (child as CanvasLayer).visible
		elif is_canvas_item:
			state["visible"] = (child as CanvasItem).visible

		saved_nodes.append(state)

		child.process_mode = Node.PROCESS_MODE_DISABLED

		if is_canvas_layer:
			(child as CanvasLayer).visible = false
		elif is_canvas_item:
			(child as CanvasItem).visible = false


func _restore_gameplay() -> void:
	for state in saved_nodes:
		var node: Node = state["node"]

		if not is_instance_valid(node):
			continue

		node.process_mode = state["process_mode"]

		if state["is_canvas_layer"] and node is CanvasLayer:
			(node as CanvasLayer).visible = state["visible"]
		elif state["is_canvas"] and node is CanvasItem:
			(node as CanvasItem).visible = state["visible"]

	if is_instance_valid(player):
		player.set_process(player_process_state["process"])
		player.set_physics_process(player_process_state["physics"])
		player.set_process_input(player_process_state["input"])
		player.set_process_unhandled_input(
			player_process_state["unhandled_input"]
		)

	if environment != null:
		environment.modulate = original_environment_modulate

	if visual != null:
		visual.modulate = original_visual_modulate

	if camera != null:
		camera.zoom = original_camera_zoom
		camera.offset = original_camera_offset


# =========================================================
# OPENING SEQUENCE
# =========================================================

func _play_opening() -> void:
	_freeze_gameplay()

	camera.zoom = original_camera_zoom * opening_zoom
	camera.offset = original_camera_offset + Vector2(0, -12)

	if environment != null:
		environment.modulate = Color(
			original_environment_modulate.r * 0.4,
			original_environment_modulate.g * 0.42,
			original_environment_modulate.b * 0.58,
			original_environment_modulate.a
		)

	if visual != null:
		var hidden_color := original_visual_modulate
		hidden_color.a = 0.0
		visual.modulate = hidden_color

	# -----------------------------------------------------
	# 1. REVEAL BACKGROUND
	# -----------------------------------------------------

	var reveal := create_tween()
	reveal.set_parallel(true)

	reveal.tween_property(
		fade_rect,
		"modulate:a",
		0.0,
		2.4
	)

	if environment != null:
		reveal.tween_property(
			environment,
			"modulate",
			original_environment_modulate,
			2.8
		)

	reveal.tween_property(
		camera,
		"zoom",
		original_camera_zoom * closing_zoom,
		3.0
	)

	reveal.tween_property(
		camera,
		"offset",
		original_camera_offset + Vector2(0, -3),
		3.0
	)

	reveal.tween_property(
		top_bar,
		"offset_bottom",
		52.0,
		1.0
	).set_delay(0.7)

	reveal.tween_property(
		bottom_bar,
		"offset_top",
		-52.0,
		1.0
	).set_delay(0.7)

	await reveal.finished

	# -----------------------------------------------------
	# 2. AERO APPEARS
	# -----------------------------------------------------

	if visual != null:
		var player_tween := create_tween()

		player_tween.tween_property(
			visual,
			"modulate",
			original_visual_modulate,
			1.5
		)

		await player_tween.finished

	# Magical flash.
	var flash_tween := create_tween()

	flash_tween.tween_property(
		flash_rect,
		"modulate:a",
		0.22,
		0.12
	)

	flash_tween.tween_property(
		flash_rect,
		"modulate:a",
		0.0,
		0.65
	)

	# Bubbles around Aero.
	_spawn_bubbles()

	# Camera returns to original zoom.
	var camera_tween := create_tween()
	camera_tween.set_parallel(true)

	camera_tween.tween_property(
		camera,
		"zoom",
		original_camera_zoom,
		2.0
	)

	camera_tween.tween_property(
		camera,
		"offset",
		original_camera_offset,
		2.0
	)

	await camera_tween.finished

	# -----------------------------------------------------
	# 3. MAGIC SIGIL APPEARS
	# -----------------------------------------------------

	_start_sigil_rotation()

	var sigil_tween := create_tween()
	sigil_tween.set_parallel(true)

	sigil_tween.tween_property(
		sigil_outer,
		"modulate:a",
		0.55,
		1.3
	)

	sigil_tween.tween_property(
		sigil_inner,
		"modulate:a",
		0.48,
		1.3
	)

	sigil_tween.tween_property(
		sigil_outer,
		"scale",
		Vector2(1.08, 1.08),
		1.5
	)

	sigil_tween.tween_property(
		sigil_inner,
		"scale",
		Vector2(1.0, 1.0),
		1.5
	)

	_spawn_screen_sparkles()

	await sigil_tween.finished

	# -----------------------------------------------------
	# 4. TITLE REVEAL
	# -----------------------------------------------------

	var title_tween := create_tween()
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
		1.1
	)

	title_tween.tween_property(
		title_label,
		"scale",
		Vector2.ONE,
		1.1
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	title_tween.tween_property(
		subtitle_label,
		"modulate:a",
		1.0,
		1.2
	).set_delay(0.4)

	await title_tween.finished

	# Judul tetap terlihat.
	await get_tree().create_timer(3.0).timeout

	# -----------------------------------------------------
	# 5. TITLE DISAPPEARS
	# -----------------------------------------------------

	var title_out := create_tween()
	title_out.set_parallel(true)

	title_out.tween_property(
		location_label,
		"modulate:a",
		0.0,
		0.7
	)

	title_out.tween_property(
		title_label,
		"modulate:a",
		0.0,
		0.7
	)

	title_out.tween_property(
		subtitle_label,
		"modulate:a",
		0.0,
		0.7
	)

	title_out.tween_property(
		sigil_outer,
		"modulate:a",
		0.0,
		0.9
	)

	title_out.tween_property(
		sigil_inner,
		"modulate:a",
		0.0,
		0.9
	)

	title_out.tween_property(
		top_bar,
		"offset_bottom",
		0.0,
		0.8
	)

	title_out.tween_property(
		bottom_bar,
		"offset_top",
		0.0,
		0.8
	)

	await title_out.finished

	# -----------------------------------------------------
	# 6. TRANSITION TO GAMEPLAY
	# -----------------------------------------------------

	var dark_tween := create_tween()

	dark_tween.tween_property(
		fade_rect,
		"modulate:a",
		1.0,
		0.8
	)

	await dark_tween.finished

	_restore_gameplay()

	var final_tween := create_tween()

	final_tween.tween_property(
		fade_rect,
		"modulate:a",
		0.0,
		1.2
	)

	await final_tween.finished

	# Simpan status pada SceneTree agar tetap ada ketika scene di-reload.
	get_tree().set_meta(OPENING_COMPLETED_META, true)

	cutscene_finished = true

	if overlay_layer != null:
		overlay_layer.queue_free()


# =========================================================
# WORLD BUBBLES
# =========================================================

func _spawn_bubbles() -> void:
	if player == null:
		return

	for i in range(12):
		var bubble := Node2D.new()

		bubble.position = player.position + Vector2(
			randf_range(-85.0, 85.0),
			randf_range(-100.0, 45.0)
		)

		bubble.scale = Vector2.ZERO
		bubble.modulate.a = 0.0

		var points := PackedVector2Array()
		var radius := randf_range(7.0, 15.0)

		for p in range(20):
			var angle := TAU * float(p) / 20.0

			points.append(
				Vector2(cos(angle), sin(angle)) * radius
			)

		var fill := Polygon2D.new()
		fill.polygon = points
		fill.color = Color(0.55, 0.85, 1.0, 0.13)
		bubble.add_child(fill)

		var outline := Line2D.new()
		outline.points = points
		outline.closed = true
		outline.width = 2.0
		outline.default_color = Color(0.75, 0.95, 1.0, 0.85)
		bubble.add_child(outline)

		add_child(bubble)

		var grow := create_tween()
		grow.set_parallel(true)

		grow.tween_property(
			bubble,
			"scale",
			Vector2.ONE,
			0.35
		)

		grow.tween_property(
			bubble,
			"modulate:a",
			0.85,
			0.35
		)

		var rise := create_tween()
		rise.tween_interval(0.35)
		rise.set_parallel(true)

		rise.tween_property(
			bubble,
			"position",
			bubble.position + Vector2(
				randf_range(-35.0, 35.0),
				-randf_range(75.0, 145.0)
			),
			1.5
		)

		rise.tween_property(
			bubble,
			"modulate:a",
			0.0,
			1.5
		)

		rise.finished.connect(
			func():
				if is_instance_valid(bubble):
					bubble.queue_free()
		)


# =========================================================
# SCREEN SPARKLES
# =========================================================

func _spawn_screen_sparkles() -> void:
	var viewport_size := get_viewport().get_visible_rect().size

	for i in range(22):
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

		sparkle.color = Color(0.72, 0.91, 1.0)
		sparkle.position = Vector2(
			randf_range(35.0, viewport_size.x - 35.0),
			randf_range(55.0, viewport_size.y - 55.0)
		)

		sparkle.scale = Vector2.ONE * randf_range(0.6, 1.5)
		sparkle.modulate.a = 0.0

		effects_root.add_child(sparkle)

		var sparkle_tween := create_tween()
		sparkle_tween.set_parallel(true)

		sparkle_tween.tween_property(
			sparkle,
			"modulate:a",
			randf_range(0.45, 0.95),
			0.45
		)

		sparkle_tween.tween_property(
			sparkle,
			"position",
			sparkle.position + Vector2(
				randf_range(-20.0, 20.0),
				-randf_range(30.0, 75.0)
			),
			2.4
		)

		sparkle_tween.chain().tween_property(
			sparkle,
			"modulate:a",
			0.0,
			0.8
		)

		sparkle_tween.finished.connect(
			func():
				if is_instance_valid(sparkle):
					sparkle.queue_free()
		)
