extends Control

# ==================================================
# BUBBLE KNIGHT - CINEMATIC GLOW MENU
# Godot 4.7.2
# ==================================================

const DESIGN_SIZE := Vector2(1672.0, 941.0)

const BG_MAIN := "res://assets/backgrounds/main_menu_bg.png"
const BG_LEVEL := "res://assets/backgrounds/level_select_bg.png"
const BG_CHARACTER := "res://assets/backgrounds/character_select_bg.png"
const BG_SHOP := "res://assets/backgrounds/shop_bg.png"
const BG_CONTROLS := "res://assets/backgrounds/controls_bg.png"

const HOVER_DIR := "res://assets/ui/hover_buttons/"

const GAME_SCENE_PATH := "res://scenes/main/main.tscn"
const LEVEL_PROGRESS_SAVE_PATH := "user://bubble_knight_progress.cfg"

@export_group("Level Select Assets")
@export var level_2_unlocked_background: Texture2D
@export var all_levels_unlocked_background: Texture2D

@export_group("Level Scenes")
@export var level_2_scene: PackedScene
@export var level_3_scene: PackedScene

var world_root: Control
var background: TextureRect
var atmosphere: MagicAtmosphere
var hitbox_root: Control

var notice_layer: Control
var notice_panel: PanelContainer
var notice_timer: Timer

var current_screen := "main"
var highest_unlocked_level: int = 1

var hitboxes: Array[Dictionary] = []

var elapsed_time := 0.0


# ==================================================
# MAGIC PARTICLES
# ==================================================

class MagicAtmosphere:
	extends Control

	var rng := RandomNumberGenerator.new()
	var particles: Array[Dictionary] = []
	var elapsed := 0.0

	func _ready() -> void:

		rng.randomize()

		mouse_filter = Control.MOUSE_FILTER_IGNORE

		var view := get_viewport_rect().size

		for i in range(120):

			particles.append({
				"pos": Vector2(
					rng.randf_range(0, view.x),
					rng.randf_range(0, view.y)
				),
				"speed": rng.randf_range(10.0, 40.0),
				"radius": rng.randf_range(1.1, 3.0),
				"phase": rng.randf_range(0.0, TAU),
				"drift": rng.randf_range(4.0, 17.0),
				"warm": rng.randf() < 0.28,
				"star": rng.randf() < 0.25
			})


	func _process(delta: float) -> void:

		elapsed += delta

		var view := get_viewport_rect().size

		for i in range(particles.size()):

			var p: Dictionary = particles[i]
			var pos: Vector2 = p["pos"]

			pos.y -= float(p["speed"]) * delta

			pos.x += (
				sin(elapsed * 0.75 + float(p["phase"]))
				* float(p["drift"])
				* delta
			)

			if pos.y < -20:

				pos.y = view.y + 30
				pos.x = rng.randf_range(0, view.x)

			if pos.x < -15:
				pos.x = view.x + 15

			if pos.x > view.x + 15:
				pos.x = -15

			p["pos"] = pos
			particles[i] = p

		queue_redraw()


	func _draw() -> void:

		for p in particles:

			var pos: Vector2 = p["pos"]
			var radius: float = float(p["radius"])
			var phase: float = float(p["phase"])

			var pulse := (
				0.55 + 0.45 * sin(elapsed * 3.0 + phase)
			)

			var color: Color

			if bool(p["warm"]):

				color = Color(1.0, 0.18, 0.32, pulse)

			else:

				color = Color(0.78, 0.32, 1.0, pulse)

			draw_circle(
				pos,
				radius * 5.0,
				Color(
					color.r,
					color.g,
					color.b,
					0.13 * pulse
				)
			)

			draw_circle(
				pos,
				radius * 2.0,
				Color(
					color.r,
					color.g,
					color.b,
					0.3 * pulse
				)
			)

			draw_circle(
				pos,
				radius,
				color
			)

			if bool(p["star"]):

				var star_size := radius * 3.5

				draw_line(
					pos + Vector2(-star_size, 0),
					pos + Vector2(star_size, 0),
					Color(1, 0.88, 1, pulse),
					1.2,
					true
				)

				draw_line(
					pos + Vector2(0, -star_size),
					pos + Vector2(0, star_size),
					Color(1, 0.88, 1, pulse),
					1.2,
					true
				)


# ==================================================
# READY
# ==================================================

func _ready() -> void:

	process_mode = Node.PROCESS_MODE_ALWAYS

	set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	mouse_filter = Control.MOUSE_FILTER_PASS

	get_tree().paused = false

	_create_world()
	_create_background()
	_create_atmosphere()
	_create_hitbox_root()
	_create_notice()

	_show_main_menu()

	get_viewport().size_changed.connect(
		_on_viewport_resized
	)

	print("Bubble Knight Glow Menu Ready!")


# ==================================================
# WORLD
# ==================================================

func _create_world() -> void:

	world_root = Control.new()

	world_root.name = "MenuWorld"

	world_root.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	world_root.mouse_filter = (
		Control.MOUSE_FILTER_IGNORE
	)

	world_root.clip_contents = false

	add_child(world_root)


# ==================================================
# BACKGROUND
# ==================================================

func _create_background() -> void:

	background = TextureRect.new()

	background.name = "MenuBackground"

	background.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	background.expand_mode = (
		TextureRect.EXPAND_IGNORE_SIZE
	)

	background.stretch_mode = (
		TextureRect.STRETCH_SCALE
	)

	background.texture_filter = (
		CanvasItem.TEXTURE_FILTER_LINEAR
	)

	background.mouse_filter = (
		Control.MOUSE_FILTER_IGNORE
	)

	world_root.add_child(background)

	_set_background(BG_MAIN)


func _set_background(path: String) -> void:

	if not ResourceLoader.exists(path):

		push_error(
			"Background tidak ditemukan: " + path
		)

		return

	var texture: Texture2D = load(path) as Texture2D

	if texture == null:
		return

	background.texture = texture


# ==================================================
# PARTICLE LAYER
# ==================================================

func _create_atmosphere() -> void:

	atmosphere = MagicAtmosphere.new()

	atmosphere.name = "MagicalParticles"

	atmosphere.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	atmosphere.z_index = 2

	world_root.add_child(atmosphere)


# ==================================================
# HITBOX LAYER
# ==================================================

func _create_hitbox_root() -> void:

	hitbox_root = Control.new()

	hitbox_root.name = "MenuHitboxes"

	hitbox_root.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	hitbox_root.z_index = 10

	hitbox_root.mouse_filter = (
		Control.MOUSE_FILTER_PASS
	)

	world_root.add_child(hitbox_root)


# ==================================================
# HOVER TEXTURE
# ==================================================

func _load_hover_texture(
	asset_name: String
) -> Texture2D:

	var path: String = (
		HOVER_DIR
		+ asset_name
		+ ".png"
	)

	if not ResourceLoader.exists(path):

		push_warning(
			"Hover image tidak ditemukan: " + path
		)

		return null

	var texture: Texture2D = load(path) as Texture2D

	return texture


# ==================================================
# GLOW MATERIAL
# ==================================================

func _make_additive_material() -> CanvasItemMaterial:

	var material := CanvasItemMaterial.new()

	material.blend_mode = (
		CanvasItemMaterial.BLEND_MODE_ADD
	)

	return material


# ==================================================
# INVISIBLE BUTTON STYLE
# ==================================================

func _make_invisible_style() -> StyleBoxFlat:

	var style := StyleBoxFlat.new()

	style.bg_color = Color(0, 0, 0, 0)
	style.border_color = Color(0, 0, 0, 0)

	style.set_border_width_all(0)

	return style


# ==================================================
# CREATE BUTTON + GLOW
# ==================================================

func _add_hitbox(
	button_name: String,
	click_rect: Rect2,
	callback: Callable,
	asset_name: String = "",
	display_rect: Rect2 = Rect2(),
	hover_texture_override: Texture2D = null
) -> void:

	if display_rect.size.x <= 0:
		display_rect = click_rect

	var sprite: TextureRect = null
	var glow: TextureRect = null
	var shadow: TextureRect = null

	var texture: Texture2D = hover_texture_override

	if texture == null and not asset_name.is_empty():
		texture = _load_hover_texture(asset_name)

	# --------------------------------------------------
	# INVISIBLE BUTTON
	# --------------------------------------------------

	var button := Button.new()

	button.name = button_name
	button.text = ""
	button.flat = true
	button.clip_contents = false
	button.focus_mode = Control.FOCUS_NONE

	button.mouse_filter = (
		Control.MOUSE_FILTER_STOP
	)

	button.mouse_default_cursor_shape = (
		Control.CURSOR_POINTING_HAND
	)

	var invisible := _make_invisible_style()

	for state in [
		"normal",
		"hover",
		"pressed",
		"focus",
		"disabled"
	]:

		button.add_theme_stylebox_override(
			state,
			invisible
		)

	# --------------------------------------------------
	# HOVER ASSET
	# --------------------------------------------------

	if texture != null:

		# SHADOW.
		shadow = TextureRect.new()

		shadow.name = "Shadow"
		shadow.texture = texture

		shadow.expand_mode = (
			TextureRect.EXPAND_IGNORE_SIZE
		)

		shadow.stretch_mode = (
			TextureRect.STRETCH_SCALE
		)

		shadow.texture_filter = (
			CanvasItem.TEXTURE_FILTER_LINEAR
		)

		shadow.modulate = Color(
			0.10,
			0.025,
			0.25,
			0.9
		)

		shadow.mouse_filter = (
			Control.MOUSE_FILTER_IGNORE
		)

		shadow.z_index = 1
		shadow.visible = false

		button.add_child(shadow)

		# ADDITIVE GLOW.
		glow = TextureRect.new()

		glow.name = "Glow"
		glow.texture = texture

		glow.expand_mode = (
			TextureRect.EXPAND_IGNORE_SIZE
		)

		glow.stretch_mode = (
			TextureRect.STRETCH_SCALE
		)

		glow.texture_filter = (
			CanvasItem.TEXTURE_FILTER_LINEAR
		)

		glow.material = _make_additive_material()

		glow.modulate = Color(
			0.72,
			0.28,
			1.0,
			0.65
		)

		glow.mouse_filter = (
			Control.MOUSE_FILTER_IGNORE
		)

		glow.z_index = 2
		glow.visible = false

		button.add_child(glow)

		# MAIN IMAGE.
		sprite = TextureRect.new()

		sprite.name = "HoverImage"
		sprite.texture = texture

		sprite.expand_mode = (
			TextureRect.EXPAND_IGNORE_SIZE
		)

		sprite.stretch_mode = (
			TextureRect.STRETCH_SCALE
		)

		sprite.texture_filter = (
			CanvasItem.TEXTURE_FILTER_LINEAR
		)

		sprite.mouse_filter = (
			Control.MOUSE_FILTER_IGNORE
		)

		sprite.z_index = 3
		sprite.visible = false

		button.add_child(sprite)

	# --------------------------------------------------
	# MOUSE EVENTS
	# --------------------------------------------------

	button.mouse_entered.connect(
		_on_mouse_entered.bind(button_name)
	)

	button.mouse_exited.connect(
		_on_mouse_exited.bind(button_name)
	)

	button.button_down.connect(
		_on_mouse_down.bind(button_name)
	)

	button.button_up.connect(
		_on_mouse_up.bind(button_name)
	)

	button.pressed.connect(callback)

	hitbox_root.add_child(button)

	hitboxes.append({
		"name": button_name,
		"button": button,
		"sprite": sprite,
		"glow": glow,
		"shadow": shadow,
		"click_rect": click_rect,
		"display_rect": display_rect,
		"base_pos": Vector2.ZERO,
		"pulse_tween": null,
		"transition_tween": null
	})

	_layout_hitboxes()


# ==================================================
# FIND BUTTON
# ==================================================

func _find_button(button_name: String) -> Dictionary:

	for item in hitboxes:

		if String(item["name"]) == button_name:
			return item

	return {}


# ==================================================
# MOUSE ENTER
# ==================================================

func _on_mouse_entered(button_name: String) -> void:

	var item := _find_button(button_name)

	if item.is_empty():
		return

	if item["sprite"] == null:
		return

	_animate_hover(button_name, true)


# ==================================================
# MOUSE EXIT
# ==================================================

func _on_mouse_exited(button_name: String) -> void:

	_animate_hover(button_name, false)


# ==================================================
# HOVER ANIMATION + GLOW
# ==================================================

func _animate_hover(
	button_name: String,
	hovered: bool
) -> void:

	var item := _find_button(button_name)

	if item.is_empty():
		return

	var sprite := item["sprite"] as TextureRect
	var glow := item["glow"] as TextureRect
	var shadow := item["shadow"] as TextureRect

	if sprite == null or glow == null or shadow == null:
		return

	# Stop the old transition.
	var old_transition := (
		item.get("transition_tween") as Tween
	)

	if old_transition and old_transition.is_running():
		old_transition.kill()

	# Stop old glow pulse.
	var old_pulse := item.get("pulse_tween") as Tween

	if old_pulse and old_pulse.is_running():
		old_pulse.kill()

	var base_pos: Vector2 = item["base_pos"]

	var sy := (
		get_viewport_rect().size.y / DESIGN_SIZE.y
	)

	sprite.visible = true
	glow.visible = true
	shadow.visible = true

	var transition := create_tween()

	item["transition_tween"] = transition

	transition.set_parallel(true)

	transition.set_trans(
		Tween.TRANS_BACK
	)

	transition.set_ease(
		Tween.EASE_OUT
	)

	if hovered:

		# BUTTON FLOATING.
		transition.tween_property(
			sprite,
			"position",
			base_pos + Vector2(0, -9 * sy),
			0.22
		)

		transition.tween_property(
			sprite,
			"scale",
			Vector2(1.055, 1.055),
			0.22
		)

		transition.tween_property(
			sprite,
			"modulate",
			Color(1.18, 1.10, 1.30, 1.0),
			0.22
		)

		# ADDITIVE LIGHT.
		transition.tween_property(
			glow,
			"position",
			base_pos + Vector2(0, -9 * sy),
			0.22
		)

		transition.tween_property(
			glow,
			"scale",
			Vector2(1.12, 1.12),
			0.22
		)

		transition.tween_property(
			glow,
			"modulate",
			Color(0.95, 0.55, 1.0, 0.9),
			0.22
		)

		# SHADOW.
		transition.tween_property(
			shadow,
			"position",
			base_pos + Vector2(0, 15 * sy),
			0.22
		)

		transition.tween_property(
			shadow,
			"scale",
			Vector2(1.09, 1.09),
			0.22
		)

		# CONTINUOUS GLOW PULSE.
		var pulse := create_tween()

		pulse.set_loops()

		pulse.set_trans(
			Tween.TRANS_SINE
		)

		pulse.set_ease(
			Tween.EASE_IN_OUT
		)

		pulse.tween_property(
			glow,
			"modulate",
			Color(1.0, 0.76, 1.0, 1.0),
			0.55
		)

		pulse.tween_property(
			glow,
			"modulate",
			Color(0.72, 0.28, 1.0, 0.65),
			0.55
		)

		item["pulse_tween"] = pulse

	else:

		# RESTORE BUTTON.
		transition.tween_property(
			sprite,
			"position",
			base_pos,
			0.18
		)

		transition.tween_property(
			sprite,
			"scale",
			Vector2.ONE,
			0.18
		)

		transition.tween_property(
			sprite,
			"modulate",
			Color.WHITE,
			0.18
		)

		# RESTORE GLOW.
		transition.tween_property(
			glow,
			"position",
			base_pos,
			0.18
		)

		transition.tween_property(
			glow,
			"scale",
			Vector2.ONE,
			0.18
		)

		transition.tween_property(
			glow,
			"modulate",
			Color(0.72, 0.28, 1.0, 0.0),
			0.18
		)

		# RESTORE SHADOW.
		transition.tween_property(
			shadow,
			"position",
			base_pos,
			0.18
		)

		transition.tween_property(
			shadow,
			"scale",
			Vector2.ONE,
			0.18
		)

		transition.finished.connect(
			_hide_hover.bind(button_name)
		)


# ==================================================
# HIDE HOVER
# ==================================================

func _hide_hover(button_name: String) -> void:

	var item := _find_button(button_name)

	if item.is_empty():
		return

	var button := item["button"] as Button

	if button.is_hovered():
		return

	for key in ["sprite", "glow", "shadow"]:

		var node := item[key] as TextureRect

		if node:
			node.visible = false


# ==================================================
# MOUSE DOWN - STRONG FLASH
# ==================================================

func _on_mouse_down(button_name: String) -> void:

	var item := _find_button(button_name)

	if item.is_empty():
		return

	var sprite := item["sprite"] as TextureRect
	var glow := item["glow"] as TextureRect

	if sprite == null or glow == null:
		return

	var old := item.get("transition_tween") as Tween

	if old and old.is_running():
		old.kill()

	var base_pos: Vector2 = item["base_pos"]

	var sy := (
		get_viewport_rect().size.y / DESIGN_SIZE.y
	)

	sprite.visible = true
	glow.visible = true

	var tween := create_tween()

	item["transition_tween"] = tween

	tween.set_parallel(true)

	tween.set_trans(
		Tween.TRANS_QUAD
	)

	tween.set_ease(
		Tween.EASE_OUT
	)

	# Small press movement.
	tween.tween_property(
		sprite,
		"position",
		base_pos + Vector2(0, -2 * sy),
		0.07
	)

	tween.tween_property(
		sprite,
		"scale",
		Vector2(1.025, 1.025),
		0.07
	)

	# Bright click flash.
	tween.tween_property(
		glow,
		"modulate",
		Color(1.0, 0.86, 1.0, 1.0),
		0.07
	)


func _on_mouse_up(button_name: String) -> void:

	var item := _find_button(button_name)

	if item.is_empty():
		return

	var button := item["button"] as Button

	_animate_hover(
		button_name,
		button.is_hovered()
	)


# ==================================================
# LAYOUT
# ==================================================

func _layout_hitboxes() -> void:

	if not is_instance_valid(hitbox_root):
		return

	var view := get_viewport_rect().size

	var sx := view.x / DESIGN_SIZE.x
	var sy := view.y / DESIGN_SIZE.y

	for item in hitboxes:

		var button := item["button"] as Button

		var click_rect: Rect2 = item["click_rect"]
		var display_rect: Rect2 = item["display_rect"]

		button.position = Vector2(
			click_rect.position.x * sx,
			click_rect.position.y * sy
		)

		button.size = Vector2(
			click_rect.size.x * sx,
			click_rect.size.y * sy
		)

		var local_pos := Vector2(
			(display_rect.position.x - click_rect.position.x) * sx,
			(display_rect.position.y - click_rect.position.y) * sy
		)

		var display_size := Vector2(
			display_rect.size.x * sx,
			display_rect.size.y * sy
		)

		for key in ["sprite", "glow", "shadow"]:

			var node := item[key] as TextureRect

			if node == null:
				continue

			node.position = local_pos
			node.size = display_size
			node.pivot_offset = display_size * 0.5

		item["base_pos"] = local_pos


# ==================================================
# CLEAR BUTTONS
# ==================================================

func _clear_hitboxes() -> void:

	for item in hitboxes:

		for key in [
			"pulse_tween",
			"transition_tween"
		]:

			var tween := item.get(key) as Tween

			if tween and tween.is_running():
				tween.kill()

		var button := item["button"] as Button

		if is_instance_valid(button):
			button.queue_free()

	hitboxes.clear()

	_hide_notice()


# ==================================================
# BACKGROUND ANIMATION
# ==================================================

func _process(delta: float) -> void:

	elapsed_time += delta

	if not is_instance_valid(world_root):
		return

	var view := get_viewport_rect().size

	if view.x <= 0 or view.y <= 0:
		return

	var mouse := get_viewport().get_mouse_position()

	var direction := (
		mouse - view * 0.5
	) / (view * 0.5)

	var target_offset := Vector2(
		-direction.x * 9.0,
		-direction.y * 7.0
	)

	world_root.position = world_root.position.lerp(
		target_offset,
		clampf(delta * 1.8, 0.0, 1.0)
	)

	world_root.pivot_offset = view * 0.5

	var zoom := (
		1.035
		+ 0.006 * sin(elapsed_time * 0.35)
	)

	world_root.scale = Vector2(zoom, zoom)


# ==================================================
# NOTICE
# ==================================================

func _create_notice() -> void:

	notice_layer = Control.new()

	notice_layer.name = "NoticeLayer"

	notice_layer.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	notice_layer.z_index = 50

	notice_layer.mouse_filter = (
		Control.MOUSE_FILTER_IGNORE
	)

	add_child(notice_layer)

	notice_timer = Timer.new()

	notice_timer.one_shot = true
	notice_timer.wait_time = 1.8

	notice_timer.process_mode = (
		Node.PROCESS_MODE_ALWAYS
	)

	notice_timer.timeout.connect(
		_hide_notice
	)

	add_child(notice_timer)


func _show_notice(message: String) -> void:

	_hide_notice()

	notice_panel = PanelContainer.new()

	notice_panel.name = "MenuNotice"

	notice_panel.custom_minimum_size = Vector2(
		520,
		58
	)

	var style := StyleBoxFlat.new()

	style.bg_color = Color(
		0.045,
		0.018,
		0.085,
		0.97
	)

	style.border_color = Color(
		0.95,
		0.65,
		0.28,
		1.0
	)

	style.set_border_width_all(2)
	style.set_corner_radius_all(10)

	style.shadow_color = Color(0, 0, 0, 0.8)
	style.shadow_size = 12
	style.shadow_offset = Vector2(0, 4)

	notice_panel.add_theme_stylebox_override(
		"panel",
		style
	)

	var label := Label.new()

	label.text = message

	label.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	label.vertical_alignment = (
		VERTICAL_ALIGNMENT_CENTER
	)

	label.add_theme_font_size_override(
		"font_size",
		18
	)

	label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.86, 0.62)
	)

	label.mouse_filter = (
		Control.MOUSE_FILTER_IGNORE
	)

	notice_panel.add_child(label)

	add_child(notice_panel)

	_layout_notice()

	notice_timer.start()


func _layout_notice() -> void:

	if not is_instance_valid(notice_panel):
		return

	var view := get_viewport_rect().size

	notice_panel.position = Vector2(
		(view.x - 520) * 0.5,
		view.y - 92
	)

	notice_panel.size = Vector2(520, 58)


func _hide_notice() -> void:

	if is_instance_valid(notice_panel):
		notice_panel.queue_free()

	notice_panel = null


# ==================================================
# MAIN MENU
# ==================================================

func _show_main_menu() -> void:

	current_screen = "main"

	_clear_hitboxes()

	_set_background(BG_MAIN)

	_add_hitbox(
		"Play",
		Rect2(185, 384, 435, 76),
		_show_level_select,
		"main_play",
		Rect2(180, 376, 468, 100)
	)

	_add_hitbox(
		"LevelSelect",
		Rect2(205, 465, 410, 67),
		_show_level_select,
		"main_level_select",
		Rect2(205, 459, 427, 80)
	)

	_add_hitbox(
		"Character",
		Rect2(205, 535, 410, 65),
		_show_character_select,
		"main_character",
		Rect2(205, 528, 427, 78)
	)

	_add_hitbox(
		"Shop",
		Rect2(205, 603, 410, 64),
		_show_shop,
		"main_shop",
		Rect2(205, 596, 427, 79)
	)

	_add_hitbox(
		"Controls",
		Rect2(205, 672, 410, 64),
		_show_controls,
		"main_controls",
		Rect2(205, 665, 427, 81)
	)

	_add_hitbox(
		"Quit",
		Rect2(205, 740, 410, 64),
		_on_quit_pressed,
		"main_quit",
		Rect2(205, 733, 427, 81)
	)


# ==================================================
# LEVEL SELECT
# ==================================================

func _show_level_select() -> void:

	current_screen = "level"

	_clear_hitboxes()

	# Baca progres terbaru setiap kali halaman Select Level dibuka.
	highest_unlocked_level = _load_highest_unlocked_level()
	_set_level_select_background(highest_unlocked_level)

	# Gambar hover kartu yang terbuka diambil dari background aktif.
	# Mask transparan akan mengikuti bentuk bingkai kartu.
	var level_2_hover_texture: Texture2D = null
	var level_3_hover_texture: Texture2D = null

	if highest_unlocked_level >= 2:
		level_2_hover_texture = _make_hover_crop_texture(
			background.texture,
			Rect2(640, 230, 400, 535)
		)

	if highest_unlocked_level >= 3:
		level_3_hover_texture = _make_hover_crop_texture(
			background.texture,
			Rect2(1055, 230, 410, 535)
		)

	# Level 1 selalu terbuka dari awal.
	_add_hitbox(
		"Level01",
		Rect2(250, 650, 305, 72),
		_start_game,
		"level_01",
		Rect2(195, 230, 405, 535)
	)

	# Level 2 terbuka setelah Level 1 selesai.
	var level_2_callback := Callable(self, "_on_locked_level_pressed").bind(2)

	if highest_unlocked_level >= 2:
		level_2_callback = Callable(self, "_start_level_2")

	_add_hitbox(
		"Level02",
		Rect2(690, 650, 290, 72),
		level_2_callback,
		"level_02" if highest_unlocked_level < 2 else "",
		Rect2(640, 230, 400, 535),
		level_2_hover_texture
	)

	# Level 3 terbuka setelah Level 2 selesai.
	var level_3_callback := Callable(self, "_on_locked_level_pressed").bind(3)

	if highest_unlocked_level >= 3:
		level_3_callback = Callable(self, "_start_level_3")

	_add_hitbox(
		"Level03",
		Rect2(1125, 650, 290, 72),
		level_3_callback,
		"level_03" if highest_unlocked_level < 3 else "",
		Rect2(1055, 230, 410, 535),
		level_3_hover_texture
	)

	_add_hitbox(
		"LevelBack",
		Rect2(32, 815, 295, 94),
		_show_main_menu,
		"level_back",
		Rect2(20, 800, 315, 120)
	)


# ==================================================
# CREATE TRANSPARENT HOVER TEXTURE
# ==================================================

func _make_hover_crop_texture(
	source_texture: Texture2D,
	design_rect: Rect2
) -> Texture2D:

	if source_texture == null:
		return null

	var source_image: Image = source_texture.get_image()

	if source_image == null or source_image.is_empty():
		push_warning("Gagal membaca gambar background Select Level.")
		return null

	var scale_x := float(source_image.get_width()) / DESIGN_SIZE.x
	var scale_y := float(source_image.get_height()) / DESIGN_SIZE.y

	var crop_rect := Rect2i(
		int(round(design_rect.position.x * scale_x)),
		int(round(design_rect.position.y * scale_y)),
		int(round(design_rect.size.x * scale_x)),
		int(round(design_rect.size.y * scale_y))
	)

	crop_rect.position.x = clampi(
		crop_rect.position.x,
		0,
		source_image.get_width() - 1
	)

	crop_rect.position.y = clampi(
		crop_rect.position.y,
		0,
		source_image.get_height() - 1
	)

	crop_rect.size.x = mini(
		crop_rect.size.x,
		source_image.get_width() - crop_rect.position.x
	)

	crop_rect.size.y = mini(
		crop_rect.size.y,
		source_image.get_height() - crop_rect.position.y
	)

	if crop_rect.size.x <= 0 or crop_rect.size.y <= 0:
		return null

	var card_image: Image = source_image.get_region(crop_rect)

	if card_image == null or card_image.is_empty():
		return null

	# Background asal berformat RGB.
	# Ubah menjadi RGBA agar transparansi benar-benar berfungsi.
	card_image.convert(Image.FORMAT_RGBA8)

	# Bentuk dasar siluet kartu Level 2.
	# Ukuran dasar 400 x 535 pixel.
	var base_polygon := PackedVector2Array([
		Vector2(196, 10),
		Vector2(211, 27),
		Vector2(231, 34),
		Vector2(248, 31),
		Vector2(265, 37),
		Vector2(286, 35),
		Vector2(307, 38),
		Vector2(329, 32),
		Vector2(348, 43),
		Vector2(368, 58),
		Vector2(389, 76),
		Vector2(380, 96),
		Vector2(390, 121),
		Vector2(383, 151),
		Vector2(388, 181),
		Vector2(382, 211),
		Vector2(388, 244),
		Vector2(382, 274),
		Vector2(386, 306),
		Vector2(389, 333),
		Vector2(378, 356),
		Vector2(387, 376),
		Vector2(375, 397),
		Vector2(377, 445),
		Vector2(365, 463),
		Vector2(346, 479),
		Vector2(326, 473),
		Vector2(304, 484),
		Vector2(278, 483),
		Vector2(251, 495),
		Vector2(226, 512),
		Vector2(200, 533),
		Vector2(174, 512),
		Vector2(149, 497),
		Vector2(123, 487),
		Vector2(98, 483),
		Vector2(75, 480),
		Vector2(55, 469),
		Vector2(37, 451),
		Vector2(30, 432),
		Vector2(27, 399),
		Vector2(22, 376),
		Vector2(10, 357),
		Vector2(20, 336),
		Vector2(14, 307),
		Vector2(18, 277),
		Vector2(13, 245),
		Vector2(19, 214),
		Vector2(15, 183),
		Vector2(20, 152),
		Vector2(14, 122),
		Vector2(23, 94),
		Vector2(10, 73),
		Vector2(30, 53),
		Vector2(44, 40),
		Vector2(66, 45),
		Vector2(88, 35),
		Vector2(112, 38),
		Vector2(138, 33),
		Vector2(161, 32),
		Vector2(181, 21)
	])

	# Sesuaikan siluet berdasarkan ukuran crop kartu.
	var mask_scale := Vector2(
		float(card_image.get_width()) / 400.0,
		float(card_image.get_height()) / 535.0
	)

	var card_polygon := PackedVector2Array()

	for point in base_polygon:
		card_polygon.append(point * mask_scale)

	# Hilangkan alpha seluruh area terlebih dahulu.
	for y in range(card_image.get_height()):
		for x in range(card_image.get_width()):

			var pixel := card_image.get_pixel(x, y)
			pixel.a = 0.0

			card_image.set_pixel(x, y, pixel)

	# Isi alpha hanya pada bagian dalam bentuk kartu.
	# Scanline digunakan agar proses pembuatan mask lebih ringan.
	for y in range(card_image.get_height()):

		var scan_y := float(y) + 0.5
		var intersections: Array[float] = []

		for i in range(card_polygon.size()):

			var point_a: Vector2 = card_polygon[i]
			var point_b: Vector2 = card_polygon[
				(i + 1) % card_polygon.size()
			]

			if (
				(point_a.y <= scan_y and point_b.y > scan_y)
				or (point_b.y <= scan_y and point_a.y > scan_y)
			):

				var intersection_x := point_a.x + (
					(scan_y - point_a.y)
					/ (point_b.y - point_a.y)
				) * (point_b.x - point_a.x)

				intersections.append(intersection_x)

		intersections.sort()

		for i in range(0, intersections.size() - 1, 2):

			var left_x: float = intersections[i]
			var right_x: float = intersections[i + 1]

			var first_x := maxi(
				0,
				int(ceil(left_x - 0.5))
			)

			var last_x := mini(
				card_image.get_width() - 1,
				int(floor(right_x - 0.5))
			)

			for x in range(first_x, last_x + 1):

				var pixel := card_image.get_pixel(x, y)
				pixel.a = 1.0

				card_image.set_pixel(x, y, pixel)

	return ImageTexture.create_from_image(card_image)


# ==================================================
# LEVEL PROGRESS
# ==================================================

func _load_highest_unlocked_level() -> int:

	var config := ConfigFile.new()
	var error := config.load(LEVEL_PROGRESS_SAVE_PATH)

	if error != OK and error != ERR_FILE_NOT_FOUND:

		push_warning(
			"Gagal membaca progres level. Progres default Level 1 digunakan."
		)

		return 1

	return clampi(
		int(config.get_value("progress", "highest_unlocked_level", 1)),
		1,
		3
	)


func _set_level_select_background(unlocked_level: int) -> void:

	if unlocked_level >= 3:

		if all_levels_unlocked_background != null:
			background.texture = all_levels_unlocked_background
			return

		push_warning(
			"Aset Select Level semua terbuka belum diatur pada Inspector Main Menu."
		)

	elif unlocked_level >= 2:

		if level_2_unlocked_background != null:
			background.texture = level_2_unlocked_background
			return

		push_warning(
			"Aset Select Level Level 2 terbuka belum diatur pada Inspector Main Menu."
		)

	_set_background(BG_LEVEL)


func _on_locked_level_pressed(level_number: int) -> void:

	var required_level := level_number - 1

	_show_notice(
		"Selesaikan Level " + str(required_level) + " terlebih dahulu untuk membuka level ini."
	)


func _start_level_2() -> void:

	if highest_unlocked_level < 2:
		_on_locked_level_pressed(2)
		return

	if level_2_scene == null:

		push_warning(
			"Scene Level 2 belum diatur pada Inspector Main Menu."
		)

		_show_notice(
			"Scene Level 2 belum dihubungkan."
		)

		return

	_start_selected_level(
		level_2_scene,
		"Level 2"
	)


func _start_level_3() -> void:

	if highest_unlocked_level < 3:
		_on_locked_level_pressed(3)
		return

	if level_3_scene == null:

		push_warning(
			"Scene Level 3 belum diatur pada Inspector Main Menu."
		)

		_show_notice(
			"Scene Level 3 belum dihubungkan."
		)

		return

	_start_selected_level(
		level_3_scene,
		"Level 3"
	)


func _start_selected_level(
	level_scene: PackedScene,
	level_label: String
) -> void:

	if level_scene == null:

		_show_notice(
			"Scene " + level_label + " belum tersedia."
		)

		return

	get_tree().paused = false

	var error := get_tree().change_scene_to_packed(level_scene)

	if error != OK:
		push_error("Gagal membuka " + level_label + ".")


# ==================================================
# CHARACTER SELECT
# ==================================================

func _show_character_select() -> void:

	current_screen = "character"

	_clear_hitboxes()

	_set_background(BG_CHARACTER)

	_add_hitbox(
		"Character02",
		Rect2(185, 590, 290, 100),
		_on_locked_character_pressed,
		"character_02",
		Rect2(155, 225, 355, 490)
	)

	_add_hitbox(
		"Character03",
		Rect2(1195, 590, 290, 100),
		_on_locked_character_pressed,
		"character_03",
		Rect2(1160, 225, 365, 490)
	)

	_add_hitbox(
		"CharacterPrevious",
		Rect2(375, 765, 265, 88),
		_on_locked_character_pressed,
		"character_previous",
		Rect2(365, 765, 285, 95)
	)

	_add_hitbox(
		"CharacterSelect",
		Rect2(675, 645, 325, 80),
		_on_aero_selected,
		"character_selected",
		Rect2(650, 635, 365, 105)
	)

	_add_hitbox(
		"CharacterNext",
		Rect2(1025, 765, 270, 88),
		_on_locked_character_pressed,
		"character_next",
		Rect2(1015, 765, 290, 95)
	)

	_add_hitbox(
		"CharacterBack",
		Rect2(35, 815, 282, 94),
		_show_main_menu,
		"character_back",
		Rect2(28, 808, 314, 112)
	)


func _on_locked_character_pressed() -> void:

	_show_notice(
		"Karakter lainnya belum terbuka."
	)


func _on_aero_selected() -> void:

	_show_notice(
		"Aero sudah dipilih!"
	)


# ==================================================
# SHOP
# ==================================================

func _show_shop() -> void:

	current_screen = "shop"

	_clear_hitboxes()

	_set_background(BG_SHOP)

	_add_hitbox(
		"MoonlightArmor",
		Rect2(250, 640, 300, 77),
		_on_shop_item_pressed,
		"shop_01",
		Rect2(225, 265, 355, 465)
	)

	_add_hitbox(
		"CrimsonBubble",
		Rect2(660, 640, 325, 77),
		_on_shop_item_pressed,
		"shop_02",
		Rect2(650, 265, 360, 465)
	)

	_add_hitbox(
		"VioletTrail",
		Rect2(1085, 640, 315, 77),
		_on_shop_item_pressed,
		"shop_03",
		Rect2(1065, 265, 365, 465)
	)

	_add_hitbox(
		"ShopBack",
		Rect2(645, 800, 365, 90),
		_show_main_menu,
		"shop_back",
		Rect2(635, 790, 385, 125)
	)


func _on_shop_item_pressed() -> void:

	_show_notice(
		"Item shop ini akan tersedia nanti."
	)


# ==================================================
# CONTROLS
# ==================================================

func _show_controls() -> void:

	current_screen = "controls"

	_clear_hitboxes()

	_set_background(BG_CONTROLS)

	_add_hitbox(
		"ControlsBack",
		Rect2(645, 785, 365, 92),
		_show_main_menu,
		"controls_back",
		Rect2(635, 780, 385, 130)
	)


# ==================================================
# START GAME
# ==================================================

func _start_game() -> void:

	get_tree().paused = false

	var error := get_tree().change_scene_to_file(
		GAME_SCENE_PATH
	)

	if error != OK:

		push_error(
			"Gagal membuka gameplay: "
			+ GAME_SCENE_PATH
		)


# ==================================================
# QUIT
# ==================================================

func _on_quit_pressed() -> void:

	get_tree().quit()


# ==================================================
# VIEWPORT
# ==================================================

func _on_viewport_resized() -> void:

	_layout_hitboxes()
	_layout_notice()


# ==================================================
# ESCAPE
# ==================================================

func _unhandled_key_input(event: InputEvent) -> void:

	if not event is InputEventKey:
		return

	if not event.pressed or event.echo:
		return

	if (
		event.keycode == KEY_ESCAPE
		and current_screen != "main"
	):

		_show_main_menu()

		get_viewport().set_input_as_handled()
