
extends CanvasLayer

# ============================================================
# BUBBLE KNIGHT - BLOOD MOON HUD
# GODOT 4.x
# ============================================================

const BASE_VIEW := Vector2(1280.0, 720.0)

# HUD
const HUD_FRAME_TEXTURE: Texture2D = preload(
	"res://assets/ui/hud/hud_frame.png"
)

# SKILLS
const SKILL_BUBBLE_TEXTURE: Texture2D = preload(
	"res://assets/ui/skills/skill_bubble_shoot.png"
)

const SKILL_SHIELD_TEXTURE: Texture2D = preload(
	"res://assets/ui/skills/skill_bubble_shield.png"
)

const SKILL_ULTIMATE_TEXTURE: Texture2D = preload(
	"res://assets/ui/skills/skill_ultimate.png"
)

# POPUP BACKGROUNDS
const PAUSE_TEXTURE: Texture2D = preload(
	"res://assets/ui/popups/pause_menu.png"
)

const LEVEL_COMPLETED_TEXTURE: Texture2D = preload(
	"res://assets/ui/popups/level_completed.png"
)

const GAME_OVER_TEXTURE: Texture2D = preload(
	"res://assets/ui/popups/game_over.png"
)

# ============================================================
# POPUP BUTTON IMAGES
# Semua gambar berada langsung di folder assets/ui/popups/
# ============================================================

const BTN_RESUME: Texture2D = preload(
	"res://assets/ui/popups/btn_resume.png"
)

const BTN_RESTART_PAUSE: Texture2D = preload(
	"res://assets/ui/popups/btn_restart_pause.png"
)

const BTN_MAIN_MENU_PAUSE: Texture2D = preload(
	"res://assets/ui/popups/btn_main_menu_pause.png"
)

const BTN_TRY_AGAIN: Texture2D = preload(
	"res://assets/ui/popups/btn_try_again.png"
)

const BTN_MAIN_MENU_GAMEOVER: Texture2D = preload(
	"res://assets/ui/popups/btn_main_menu_gameover.png"
)

const BTN_NEXT_LEVEL: Texture2D = preload(
	"res://assets/ui/popups/btn_next_level.png"
)

const BTN_REPLAY_LEVEL: Texture2D = preload(
	"res://assets/ui/popups/btn_replay_level.png"
)

# CHARACTER
const CHARACTER_ATLAS_PATH := "res://assets/characters/aero/aero_dark_fantasy_atlas.png"
const PORTRAIT_RECT := Rect2(24, 0, 100, 96)

# COLORS
const HP_FILL := Color(0.84, 0.08, 0.20, 0.94)
const ENERGY_FILL := Color(0.53, 0.18, 0.88, 0.94)

const GOLD_TEXT := Color(1.0, 0.84, 0.55, 1.0)
const LIGHT_TEXT := Color(0.97, 0.94, 1.0, 1.0)

# SOUND
const UI_HOVER_SFX_PATH := "res://assets/audio/sfx/ui_hover.ogg"
const UI_CLICK_SFX_PATH := "res://assets/audio/sfx/ui_click.ogg"
const UI_OPEN_SFX_PATH := "res://assets/audio/sfx/ui_page_open.ogg"
const UI_LOCKED_SFX_PATH := "res://assets/audio/sfx/ui_locked.ogg"

const SHOOT_COOLDOWN_DURATION: float = 0.85
const SHIELD_COOLDOWN_DURATION: float = 5.0
const SHIELD_ENERGY_COST: int = 25

const LEVEL_PROGRESS_SAVE_PATH := "user://bubble_knight_progress.cfg"

@export_group("Scene Navigation")
@export var main_menu_scene: PackedScene

@export_group("Level Progress")
@export_range(1, 3, 1) var current_level_number: int = 1

@export_group("UI Typography")
@export var ui_title_font: Font
@export var ui_body_font: Font
# ============================================================
# VARIABLES
# ============================================================

var player_node: Node
var hud_root: Control

var hud_frame: TextureRect
var portrait_backplate: ColorRect
var portrait: TextureRect
var aero_name_label: Label

var health_bar: ProgressBar
var energy_bar: ProgressBar

var health_text: Label
var energy_text: Label

var health_caption: Label
var energy_caption: Label

var pause_button: Button

var pause_overlay: Control
var level_completed_overlay: Control
var game_over_overlay: Control

var pause_panel: Control
var level_completed_panel: Control
var game_over_panel: Control

var skill_widgets: Dictionary = {}
var last_view_size := Vector2.ZERO

var shield_active: bool = false
var current_coin_total: int = 0
var completed_next_scene: PackedScene

var ui_hover_player: AudioStreamPlayer
var ui_action_player: AudioStreamPlayer

var ui_hover_sfx: AudioStream
var ui_click_sfx: AudioStream
var ui_open_sfx: AudioStream
var ui_locked_sfx: AudioStream


# ============================================================
# READY
# ============================================================

func _ready() -> void:

	process_mode = Node.PROCESS_MODE_ALWAYS

	var old_health_panel := get_node_or_null(
		"HealthPanel"
	) as Control

	if old_health_panel != null:
		old_health_panel.hide()

	var old_game_over := get_node_or_null(
		"GameOverOverlay"
	) as Control

	if old_game_over != null:
		old_game_over.hide()

	_add_key_alias("shoot", KEY_Q)
	_add_key_alias("shield", KEY_W)
	_add_key_alias("special_skill", KEY_E)
	_add_key_alias("pause", KEY_ESCAPE)

	_load_ui_sounds()

	_build_hud()
	_build_pause_overlay()
	_build_level_completed_overlay()
	_build_game_over_overlay()

	call_deferred("_connect_player")
	call_deferred("_connect_doors")

	_layout_hud()

	print("Bubble Knight Blood Moon HUD initialized.")


func _add_key_alias(
	action_name: String,
	key_code: int
) -> void:

	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)

	var key_event := InputEventKey.new()

	key_event.physical_keycode = key_code
	key_event.keycode = key_code

	if not InputMap.action_has_event(
		action_name,
		key_event
	):
		InputMap.action_add_event(
			action_name,
			key_event
		)


# ============================================================
# BASIC LABEL
# ============================================================

func _make_label(
	value: String,
	font_size: int,
	color: Color
) -> Label:

	var label := Label.new()

	label.text = value

	label.add_theme_font_size_override(
		"font_size",
		font_size
	)

	label.add_theme_color_override(
		"font_color",
		color
	)

	label.add_theme_color_override(
		"font_outline_color",
		Color(0.025, 0.008, 0.045, 1.0)
	)

	label.add_theme_color_override(
		"font_shadow_color",
		Color(0.34, 0.08, 0.56, 0.88)
	)

	label.add_theme_constant_override(
		"outline_size",
		3
	)

	label.add_theme_constant_override(
		"shadow_offset_x",
		1
	)

	label.add_theme_constant_override(
		"shadow_offset_y",
		2
	)

	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if ui_body_font != null:
		label.add_theme_font_override(
			"font",
			ui_body_font
		)

	return label


# ============================================================
# SKILL COOLDOWN SHADER
# ============================================================

func _make_skill_cooldown_material() -> ShaderMaterial:

	var shader := Shader.new()

	shader.code = """
shader_type canvas_item;

uniform float cooldown_ratio : hint_range(0.0, 1.0) = 0.0;
uniform vec4 cooldown_tint : source_color = vec4(0.11, 0.045, 0.23, 1.0);
uniform vec4 edge_tint : source_color = vec4(0.78, 0.52, 1.0, 1.0);
uniform float edge_width : hint_range(0.005, 0.06) = 0.028;

void fragment() {
	vec4 base_color = texture(TEXTURE, UV) * COLOR;
	float ratio = clamp(cooldown_ratio, 0.0, 1.0);

	// Saat cooldown penuh, batas berada di bagian paling atas.
	// Saat cooldown selesai, batas bergerak ke bagian bawah.
	float boundary = 1.0 - ratio;
	float active = step(0.001, ratio);

	// Area di bawah garis diberi lapisan ungu gelap.
	float covered = smoothstep(
		boundary - 0.012,
		boundary + 0.012,
		UV.y
	) * active;

	// Warna ungu gelap tetap mempertahankan detail ikon.
	vec3 purple_shade = (
		base_color.rgb * 0.30
		+ cooldown_tint.rgb * 0.70
	);

	vec3 shaded_color = mix(
		base_color.rgb,
		purple_shade,
		covered * 0.82
	);

	// Garis cahaya lavender di batas cooldown.
	float distance_to_edge = abs(UV.y - boundary);
	float edge_glow = (
		1.0 - smoothstep(0.0, edge_width, distance_to_edge)
	) * active;

	float edge_core = (
		1.0 - smoothstep(0.0, 0.009, distance_to_edge)
	) * active;

	// Denyut lembut agar garis tidak terlihat statis.
	float pulse = 0.86 + 0.14 * sin(TIME * 5.0 + UV.x * 10.0);

	shaded_color += edge_tint.rgb * edge_glow * 0.38 * pulse;
	shaded_color = mix(
		shaded_color,
		edge_tint.rgb,
		edge_core * 0.72
	);

	// Alpha asli ikon tetap dipertahankan.
	COLOR = vec4(shaded_color, base_color.a);
}
"""

	var material := ShaderMaterial.new()
	material.shader = shader
	return material


# ============================================================
# HEALTH AND ENERGY BAR
# ============================================================

func _make_progress_bar(
	fill_color: Color
) -> ProgressBar:

	var bar := ProgressBar.new()

	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0

	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.z_index = 1

	var is_health := fill_color.r > fill_color.b

	var background := StyleBoxFlat.new()

	if is_health:

		background.bg_color = Color(
			0.075, 0.012, 0.030, 0.98
		)

		background.border_color = Color(
			0.55, 0.22, 0.32, 1.0
		)

	else:

		background.bg_color = Color(
			0.035, 0.012, 0.075, 0.98
		)

		background.border_color = Color(
			0.53, 0.34, 0.76, 1.0
		)

	background.set_border_width_all(1)
	background.set_corner_radius_all(6)
	background.anti_aliasing = true

	var fill := StyleBoxFlat.new()

	fill.bg_color = fill_color
	fill.border_color = fill_color.lightened(0.35)

	fill.set_border_width_all(1)
	fill.set_corner_radius_all(5)

	fill.shadow_color = fill_color.lightened(0.12)
	fill.shadow_size = 4
	fill.shadow_offset = Vector2.ZERO

	fill.anti_aliasing = true

	bar.add_theme_stylebox_override(
		"background",
		background
	)

	bar.add_theme_stylebox_override(
		"fill",
		fill
	)

	return bar


# ============================================================
# UI SOUND
# ============================================================

func _load_ui_sounds() -> void:

	ui_hover_player = AudioStreamPlayer.new()
	ui_hover_player.name = "HUDHoverSFX"
	ui_hover_player.bus = &"Master"
	ui_hover_player.process_mode = Node.PROCESS_MODE_ALWAYS

	add_child(ui_hover_player)

	ui_action_player = AudioStreamPlayer.new()
	ui_action_player.name = "HUDActionSFX"
	ui_action_player.bus = &"Master"
	ui_action_player.process_mode = Node.PROCESS_MODE_ALWAYS

	add_child(ui_action_player)

	if ResourceLoader.exists(UI_HOVER_SFX_PATH):
		ui_hover_sfx = load(UI_HOVER_SFX_PATH) as AudioStream
	else:
		push_warning("SFX hover tidak ditemukan.")

	if ResourceLoader.exists(UI_CLICK_SFX_PATH):
		ui_click_sfx = load(UI_CLICK_SFX_PATH) as AudioStream
	else:
		push_warning("SFX click tidak ditemukan.")

	if ResourceLoader.exists(UI_OPEN_SFX_PATH):
		ui_open_sfx = load(UI_OPEN_SFX_PATH) as AudioStream

	if ResourceLoader.exists(UI_LOCKED_SFX_PATH):
		ui_locked_sfx = load(UI_LOCKED_SFX_PATH) as AudioStream


func _play_hover_sfx() -> void:

	if ui_hover_sfx == null:
		return

	if not is_instance_valid(ui_hover_player):
		return

	ui_hover_player.stream = ui_hover_sfx
	ui_hover_player.play()


func _play_action_sfx(sound: AudioStream) -> void:

	if sound == null:
		return

	if not is_instance_valid(ui_action_player):
		return

	ui_action_player.stream = sound
	ui_action_player.play()


func _play_ui_hover() -> void:
	_play_hover_sfx()


func _play_ui_click() -> void:
	_play_action_sfx(ui_click_sfx)


func _play_ui_open() -> void:

	if ui_open_sfx != null:
		_play_action_sfx(ui_open_sfx)
	else:
		_play_action_sfx(ui_click_sfx)


func _play_ui_locked() -> void:

	if ui_locked_sfx != null:
		_play_action_sfx(ui_locked_sfx)
	else:
		_play_action_sfx(ui_click_sfx)


func _pulse_input_action(action_name: String) -> void:

	if not InputMap.has_action(action_name):

		push_warning(
			"Input action belum terdaftar: " + action_name
		)

		return

	if get_tree().paused:
		return

	Input.action_press(action_name)

	await get_tree().physics_frame

	Input.action_release(action_name)


# ============================================================
# TRANSPARENT BUTTON STYLE
# Digunakan oleh skill dan pause button.
# ============================================================

func _make_transparent_style(
	hovered: bool = false
) -> StyleBoxFlat:

	var style := StyleBoxFlat.new()

	if hovered:

		style.bg_color = Color(
			0.48, 0.27, 0.75, 0.10
		)

	else:

		style.bg_color = Color(0, 0, 0, 0)

	style.border_color = Color(0, 0, 0, 0)
	style.set_border_width_all(0)
	style.set_corner_radius_all(8)

	return style


# ============================================================
# POPUP BUTTON TEXTURE SELECTOR
# ============================================================

func _get_popup_button_texture(
	button_name: String
) -> Texture2D:

	match button_name:

		"ResumeHitbox":
			return BTN_RESUME

		"RestartHitbox":
			return BTN_RESTART_PAUSE

		"MainMenuHitbox":
			return BTN_MAIN_MENU_PAUSE

		"TryAgainHitbox":
			return BTN_TRY_AGAIN

		"GameOverMainMenuHitbox":
			return BTN_MAIN_MENU_GAMEOVER

		"NextLevelHitbox":
			return BTN_NEXT_LEVEL

		"ReplayLevelHitbox":
			return BTN_REPLAY_LEVEL

		_:
			push_warning(
				"Texture popup tidak ditemukan: " + button_name
			)

			return null


# ============================================================
# CREATE POPUP TEXTURE BUTTON
# ============================================================

func _make_image_hitbox(
	parent: Control,
	button_name: String,
	rect: Rect2,
	callback: Callable
) -> TextureButton:

	var texture := _get_popup_button_texture(
		button_name
	)

	if texture == null:
		return null

	var button := TextureButton.new()

	button.name = button_name

	button.position = rect.position
	button.size = rect.size
	button.custom_minimum_size = rect.size

	button.texture_normal = texture
	button.texture_hover = texture
	button.texture_pressed = texture
	button.texture_disabled = texture

	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_SCALE

	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	button.focus_mode = Control.FOCUS_NONE

	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.mouse_filter = Control.MOUSE_FILTER_STOP

	button.pivot_offset = rect.size / 2.0
	button.z_index = 5

	button.set_meta(
		"popup_base_position",
		rect.position
	)

	button.set_meta(
		"popup_hovered",
		false
	)

	button.mouse_entered.connect(
		_on_popup_button_mouse_entered.bind(button)
	)

	button.mouse_exited.connect(
		_on_popup_button_mouse_exited.bind(button)
	)

	button.button_down.connect(
		_on_popup_button_down.bind(button)
	)

	button.button_up.connect(
		_on_popup_button_up.bind(button)
	)

	# Callback sudah menangani SFX klik.
	# Jangan sambungkan _play_ui_click dua kali.
	button.pressed.connect(callback)

	parent.add_child(button)

	return button


# ============================================================
# POPUP BUTTON HOVER
# ============================================================

func _on_popup_button_mouse_entered(
	button: TextureButton
) -> void:

	if not is_instance_valid(button):
		return

	button.set_meta("popup_hovered", true)

	_play_ui_hover()

	_animate_popup_button(
		button,
		true
	)


func _on_popup_button_mouse_exited(
	button: TextureButton
) -> void:

	if not is_instance_valid(button):
		return

	button.set_meta("popup_hovered", false)

	_animate_popup_button(
		button,
		false
	)


# ============================================================
# POPUP BUTTON ANIMATION
# ============================================================

func _animate_popup_button(
	button: TextureButton,
	hovered: bool
) -> void:

	if not is_instance_valid(button):
		return

	var old_tween := button.get_meta(
		"popup_tween"
	) as Tween

	if old_tween != null and old_tween.is_running():
		old_tween.kill()

	var base_position: Vector2 = button.get_meta(
		"popup_base_position",
		button.position
	)

	var tween := create_tween()

	button.set_meta(
		"popup_tween",
		tween
	)

	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_BACK)
	tween.set_ease(Tween.EASE_OUT)

	if hovered:

		# Tombol terangkat sedikit.
		tween.tween_property(
			button,
			"position",
			base_position + Vector2(0, -7),
			0.18
		)

		# Tombol membesar.
		tween.tween_property(
			button,
			"scale",
			Vector2(1.055, 1.055),
			0.18
		)

		# Cahaya gambar sedikit meningkat.
		tween.tween_property(
			button,
			"modulate",
			Color(1.12, 1.08, 1.22, 1.0),
			0.18
		)

	else:

		tween.tween_property(
			button,
			"position",
			base_position,
			0.18
		)

		tween.tween_property(
			button,
			"scale",
			Vector2.ONE,
			0.18
		)

		tween.tween_property(
			button,
			"modulate",
			Color.WHITE,
			0.18
		)


# ============================================================
# BUTTON PRESS ANIMATION
# ============================================================

func _on_popup_button_down(
	button: TextureButton
) -> void:

	if not is_instance_valid(button):
		return

	var old_tween := button.get_meta(
		"popup_tween"
	) as Tween

	if old_tween != null and old_tween.is_running():
		old_tween.kill()

	var tween := create_tween()

	button.set_meta(
		"popup_tween",
		tween
	)

	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)

	tween.tween_property(
		button,
		"scale",
		Vector2(0.96, 0.96),
		0.07
	)


func _on_popup_button_up(
	button: TextureButton
) -> void:

	if not is_instance_valid(button):
		return

	var hovered: bool = bool(
		button.get_meta(
			"popup_hovered",
			false
		)
	)

	_animate_popup_button(
		button,
		hovered
	)


# ============================================================
# BUILD HUD
# ============================================================

func _build_hud() -> void:

	hud_root = Control.new()
	hud_root.name = "ImageBasedHUD"

	hud_root.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	hud_root.mouse_filter = Control.MOUSE_FILTER_PASS

	add_child(hud_root)

	_build_hud_frame()
	_build_skills()
	_build_pause_button()


# ============================================================
# HUD FRAME
# ============================================================

func _build_hud_frame() -> void:

	portrait_backplate = ColorRect.new()

	portrait_backplate.name = "PortraitInset"

	portrait_backplate.color = Color(
		0.025, 0.008, 0.045, 0.76
	)

	portrait_backplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_backplate.z_index = 0

	hud_root.add_child(portrait_backplate)

	var atlas := load(
		CHARACTER_ATLAS_PATH
	) as Texture2D

	if atlas != null:

		var atlas_texture := AtlasTexture.new()

		atlas_texture.atlas = atlas
		atlas_texture.region = PORTRAIT_RECT

		portrait = TextureRect.new()
		portrait.name = "AeroPortrait"

		portrait.texture = atlas_texture

		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE

		portrait.stretch_mode = (
			TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		)

		portrait.texture_filter = (
			CanvasItem.TEXTURE_FILTER_LINEAR
		)

		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.z_index = 1

		hud_root.add_child(portrait)

	else:

		push_warning(
			"Portrait atlas tidak ditemukan."
		)

	# HP Caption.
	health_caption = _make_label(
		"VITALITY",
		10,
		Color(1.0, 0.80, 0.72, 1.0)
	)

	health_caption.name = "HealthCaption"
	health_caption.z_index = 21

	hud_root.add_child(health_caption)

	# Health Bar.
	health_bar = _make_progress_bar(HP_FILL)
	health_bar.name = "HealthBar"

	hud_root.add_child(health_bar)

	health_text = _make_label(
		"5 / 5",
		10,
		LIGHT_TEXT
	)

	health_text.name = "HealthText"
	health_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	health_text.z_index = 21

	hud_root.add_child(health_text)

	# Energy Caption.
	energy_caption = _make_label(
		"ARCANE ENERGY",
		10,
		Color(0.88, 0.78, 1.0, 1.0)
	)

	energy_caption.name = "EnergyCaption"
	energy_caption.z_index = 21

	hud_root.add_child(energy_caption)

	# Energy Bar.
	energy_bar = _make_progress_bar(ENERGY_FILL)
	energy_bar.name = "EnergyBar"

	hud_root.add_child(energy_bar)

	energy_text = _make_label(
		"100 / 100",
		10,
		LIGHT_TEXT
	)

	energy_text.name = "EnergyText"
	energy_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	energy_text.z_index = 21

	hud_root.add_child(energy_text)

	# Aero Name.
	aero_name_label = _make_label(
		"A E R O",
		13,
		GOLD_TEXT
	)

	aero_name_label.name = "AeroName"
	
	if ui_title_font != null:
		aero_name_label.add_theme_font_override(
		"font",
		ui_title_font
	)

	aero_name_label.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	aero_name_label.z_index = 21

	hud_root.add_child(aero_name_label)

	# Frame harus selalu berada di lapisan paling atas.
	hud_frame = TextureRect.new()

	hud_frame.name = "HUDFrame"
	hud_frame.texture = HUD_FRAME_TEXTURE

	hud_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud_frame.stretch_mode = TextureRect.STRETCH_SCALE

	hud_frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	hud_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_frame.z_index = 20

	hud_root.add_child(hud_frame)

	# Menghilangkan caption dan angka HP/energy.
	health_caption.hide()
	energy_caption.hide()

	health_text.hide()
	energy_text.hide()


# ============================================================
# SKILL ICONS
# ============================================================

func _build_skills() -> void:

	var skill_definitions: Array[Dictionary] = [

		{
			"id": "bubble",
			"key": "Q",
			"name": "SHOOT",
			"texture": SKILL_BUBBLE_TEXTURE,
			"action": "shoot",
			"enabled": true
		},

		{
			"id": "shield",
			"key": "W",
			"name": "SHIELD",
			"texture": SKILL_SHIELD_TEXTURE,
			"action": "shield",
			"enabled": true
		},

		{
			"id": "ultimate",
			"key": "E",
			"name": "ULTIMATE",
			"texture": SKILL_ULTIMATE_TEXTURE,
			"action": "special_skill",
			"enabled": true
		}
	]

	for item in skill_definitions:

		var skill_id := String(item["id"])

		var card := Control.new()

		card.name = "Skill_" + skill_id
		card.size = Vector2(88, 108)

		card.clip_contents = true
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE

		hud_root.add_child(card)

		var icon := TextureRect.new()

		icon.name = "SkillIcon"
		icon.texture = item["texture"] as Texture2D

		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE

		icon.stretch_mode = (
			TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		)

		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE

		# Material cooldown dibuat terpisah untuk setiap ikon.
		var cooldown_material := _make_skill_cooldown_material()
		icon.material = cooldown_material

		card.add_child(icon)

		# Cooldown Overlay.
		var cooldown_overlay := ColorRect.new()

		cooldown_overlay.name = "CooldownOverlay"

		cooldown_overlay.color = Color(
			0.012, 0.006, 0.025, 0.78
		)

		cooldown_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cooldown_overlay.visible = false
		cooldown_overlay.z_index = 2

		card.add_child(cooldown_overlay)

		# Cooldown Sweep.
		var cooldown_line := ColorRect.new()

		cooldown_line.name = "CooldownSweepLine"

		cooldown_line.color = Color(
			0.88, 0.66, 1.0, 0.95
		)

		cooldown_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cooldown_line.visible = false
		cooldown_line.z_index = 3

		card.add_child(cooldown_line)

		# Click Area.
		var click_area := Button.new()

		click_area.name = "SkillClickArea"
		click_area.text = ""

		click_area.focus_mode = Control.FOCUS_NONE
		click_area.flat = true

		click_area.mouse_default_cursor_shape = (
			Control.CURSOR_POINTING_HAND
		)

		click_area.add_theme_stylebox_override(
			"normal",
			_make_transparent_style(false)
		)

		click_area.add_theme_stylebox_override(
			"hover",
			_make_transparent_style(true)
		)

		click_area.add_theme_stylebox_override(
			"pressed",
			_make_transparent_style(true)
		)

		click_area.add_theme_stylebox_override(
			"disabled",
			_make_transparent_style(false)
		)

		click_area.mouse_entered.connect(
			_on_skill_mouse_entered.bind(skill_id)
		)

		click_area.mouse_exited.connect(
			_on_skill_mouse_exited.bind(skill_id)
		)

		click_area.pressed.connect(
			_on_skill_button_pressed.bind(skill_id)
		)

		click_area.tooltip_text = (
			"Klik untuk menggunakan " + String(item["name"])
		)

		click_area.disabled = not bool(item["enabled"])

		card.add_child(click_area)

		# Key Badge.
		var key_badge := PanelContainer.new()

		key_badge.name = "KeyBadge"

		key_badge.add_theme_stylebox_override(
			"panel",
			_make_key_badge_style()
		)

		card.add_child(key_badge)

		var key_label := _make_label(
			String(item["key"]),
			12,
			LIGHT_TEXT
		)

		key_label.horizontal_alignment = (
			HORIZONTAL_ALIGNMENT_CENTER
		)

		key_badge.add_child(key_label)

		var name_label := _make_label(
			String(item["name"]),
			9,
			GOLD_TEXT
		)

		name_label.name = "SkillName"
		
		if ui_title_font != null:
			name_label.add_theme_font_override(
		"font",
		ui_title_font
		)
		

		name_label.horizontal_alignment = (
			HORIZONTAL_ALIGNMENT_CENTER
		)

		card.add_child(name_label)

		skill_widgets[skill_id] = {

			"root": card,
			"icon": icon,
			"overlay": cooldown_overlay,
			"sweep": cooldown_line,
			"button": click_area,
			"cooldown_material": cooldown_material,

			"enabled": bool(item["enabled"]),
			"cooldown_ratio": 0.0
		}


func _on_skill_mouse_entered(
	skill_id: String
) -> void:

	_play_ui_hover()

	if not skill_widgets.has(skill_id):
		return

	var icon := skill_widgets[skill_id]["icon"] as TextureRect

	if skill_id == "ultimate":

		icon.modulate = Color(
			0.76, 0.67, 0.86, 0.95
		)

	else:

		icon.modulate = Color(
			1.15, 1.08, 1.22, 1.0
		)


func _on_skill_mouse_exited(
	skill_id: String
) -> void:

	if not skill_widgets.has(skill_id):
		return

	var icon := skill_widgets[skill_id]["icon"] as TextureRect

	if skill_id == "shield" and shield_active:

		icon.modulate = Color(
			1.12, 0.90, 1.20, 1.0
		)

	elif skill_id == "ultimate":

		icon.modulate = Color(
			0.58, 0.52, 0.68, 0.85
		)

	else:

		icon.modulate = Color.WHITE


func _on_skill_button_pressed(
	skill_id: String
) -> void:

	if get_tree().paused:
		return

	if not is_instance_valid(player_node):
		return

	match skill_id:

		"bubble":

			var shoot_cooldown := 0.0

			if _has_property(
				player_node,
				"shoot_cooldown_timer"
			):

				shoot_cooldown = float(
					player_node.get("shoot_cooldown_timer")
				)

			if shoot_cooldown > 0.0:

				_play_ui_locked()
				return

			_play_ui_click()
			_pulse_input_action("shoot")

		"shield":

			var can_use := true

			if player_node.has_method("can_use_shield"):

				can_use = bool(
					player_node.call("can_use_shield")
				)

			if not can_use:

				_play_ui_locked()
				return

			_play_ui_click()
			_pulse_input_action("shield")

		"ultimate":

			var controller := player_node.get_node_or_null(
				"UltimateController"
			)

			if controller == null:

				_play_ui_locked()
				push_warning("UltimateController belum terpasang.")
				return

			if not controller.can_use_ultimate():

				_play_ui_locked()
				return

			if controller.activate_ultimate():

				_play_ui_click()


func _make_key_badge_style() -> StyleBoxFlat:

	var style := StyleBoxFlat.new()

	style.bg_color = Color(
		0.075, 0.035, 0.12, 0.96
	)

	style.border_color = Color(
		0.80, 0.63, 0.91, 0.95
	)

	style.set_border_width_all(1)
	style.set_corner_radius_all(5)

	return style


# ============================================================
# PAUSE BUTTON
# ============================================================

func _build_pause_button() -> void:

	pause_button = Button.new()

	pause_button.name = "PauseButton"
	pause_button.text = "Ⅱ"

	pause_button.focus_mode = Control.FOCUS_NONE

	pause_button.mouse_default_cursor_shape = (
		Control.CURSOR_POINTING_HAND
	)

	pause_button.add_theme_font_size_override(
		"font_size",
		24
	)

	pause_button.add_theme_color_override(
		"font_color",
		GOLD_TEXT
	)

	pause_button.add_theme_stylebox_override(
		"normal",
		_make_pause_button_style(
			Color(0.055, 0.025, 0.10, 0.90)
		)
	)

	pause_button.add_theme_stylebox_override(
		"hover",
		_make_pause_button_style(
			Color(0.20, 0.10, 0.30, 0.98)
		)
	)

	pause_button.add_theme_stylebox_override(
		"pressed",
		_make_pause_button_style(
			Color(0.28, 0.13, 0.38, 1.0)
		)
	)

	pause_button.mouse_entered.connect(_play_ui_hover)
	pause_button.pressed.connect(_toggle_pause)

	hud_root.add_child(pause_button)


func _make_pause_button_style(
	bg_color: Color
) -> StyleBoxFlat:

	var style := StyleBoxFlat.new()

	style.bg_color = bg_color
	style.border_color = Color(0.78, 0.61, 0.89, 1.0)

	style.set_border_width_all(2)
	style.set_corner_radius_all(8)

	return style


# ============================================================
# IMAGE POPUP FACTORY
# ============================================================

func _create_image_popup(
	popup_name: String,
	popup_texture: Texture2D
) -> Dictionary:

	var overlay := Control.new()

	overlay.name = popup_name

	overlay.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	overlay.z_index = 100
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP

	overlay.hide()

	add_child(overlay)

	# Dark Background.
	var shade := ColorRect.new()

	shade.name = "DarkBackground"

	shade.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	shade.color = Color(
		0.012, 0.006, 0.028, 0.82
	)

	shade.mouse_filter = Control.MOUSE_FILTER_STOP

	overlay.add_child(shade)

	# Center Container.
	var center := CenterContainer.new()

	center.name = "CenterContainer"

	center.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	center.mouse_filter = Control.MOUSE_FILTER_IGNORE

	overlay.add_child(center)

	# Artwork Panel.
	var panel := Control.new()

	panel.name = "PopupArtwork"

	panel.custom_minimum_size = Vector2(870, 580)
	panel.size = Vector2(870, 580)

	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	center.add_child(panel)

	# Background Image.
	var image := TextureRect.new()

	image.name = "PopupImage"
	image.texture = popup_texture

	image.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_SCALE

	image.mouse_filter = Control.MOUSE_FILTER_IGNORE

	panel.add_child(image)

	return {
		"overlay": overlay,
		"panel": panel,
		"image": image
	}


# ============================================================
# PAUSE POPUP
# ============================================================

func _build_pause_overlay() -> void:

	var popup := _create_image_popup(
		"PauseOverlay",
		PAUSE_TEXTURE
	)

	pause_overlay = popup["overlay"] as Control
	pause_panel = popup["panel"] as Control

	# Resume.
	_make_image_hitbox(
		pause_panel,
		"ResumeHitbox",
		Rect2(210, 220, 450, 100),
		_resume_game
	)

	# Restart.
	_make_image_hitbox(
		pause_panel,
		"RestartHitbox",
		Rect2(245, 320, 380, 78),
		_restart_game
	)

	# Main Menu.
	_make_image_hitbox(
		pause_panel,
		"MainMenuHitbox",
		Rect2(245, 405, 380, 77),
		_go_to_main_menu
	)


# ============================================================
# LEVEL COMPLETED POPUP
# ============================================================

func _build_level_completed_overlay() -> void:

	var popup := _create_image_popup(
		"LevelCompletedOverlay",
		LEVEL_COMPLETED_TEXTURE
	)

	level_completed_overlay = popup["overlay"] as Control
	level_completed_panel = popup["panel"] as Control

	# Next Level.
	_make_image_hitbox(
		level_completed_panel,
		"NextLevelHitbox",
		Rect2(205, 310, 460, 88),
		_on_next_level_pressed
	)

	# Replay.
	_make_image_hitbox(
		level_completed_panel,
		"ReplayLevelHitbox",
		Rect2(205, 405, 460, 80),
		_on_replay_pressed
	)


# ============================================================
# GAME OVER POPUP
# ============================================================

func _build_game_over_overlay() -> void:

	var popup := _create_image_popup(
		"GameOverOverlayNew",
		GAME_OVER_TEXTURE
	)

	game_over_overlay = popup["overlay"] as Control
	game_over_panel = popup["panel"] as Control

	# Try Again.
	_make_image_hitbox(
		game_over_panel,
		"TryAgainHitbox",
		Rect2(235, 280, 400, 85),
		_on_retry_pressed
	)

	# Main Menu.
	_make_image_hitbox(
		game_over_panel,
		"GameOverMainMenuHitbox",
		Rect2(235, 375, 400, 80),
		_go_to_main_menu
	)


# ============================================================
# VIEW LAYOUT
# ============================================================

func _layout_hud() -> void:

	if not is_instance_valid(hud_root):
		return

	var view := get_viewport().get_visible_rect().size

	var sx: float = view.x / BASE_VIEW.x
	var sy: float = view.y / BASE_VIEW.y

	# HUD FRAME.
	hud_frame.position = Vector2(
		8.0 * sx,
		7.0 * sy
	)

	hud_frame.size = Vector2(
		512.0 * sx,
		192.0 * sy
	)

	# PORTRAIT BACKPLATE.
	if is_instance_valid(portrait_backplate):

		portrait_backplate.position = Vector2(
			49.0 * sx,
			49.0 * sy
		)

		portrait_backplate.size = Vector2(
			98.0 * sx,
			96.0 * sy
		)

	# AERO PORTRAIT.
	if is_instance_valid(portrait):

		portrait.position = Vector2(
			44.0 * sx,
			44.0 * sy
		)

		portrait.size = Vector2(
			108.0 * sx,
			108.0 * sy
		)

	# AERO NAME.
	aero_name_label.position = Vector2(
		45.0 * sx,
		157.0 * sy
	)

	aero_name_label.size = Vector2(
		108.0 * sx,
		24.0 * sy
	)

	# HEALTH BAR.
	health_bar.position = Vector2(
		205.0 * sx,
		66.0 * sy
	)

	health_bar.size = Vector2(
		276.0 * sx,
		18.0 * sy
	)

	health_bar.custom_minimum_size = health_bar.size

	health_caption.position = Vector2(
		214.0 * sx,
		64.0 * sy
	)

	health_caption.size = Vector2(
		115.0 * sx,
		18.0 * sy
	)

	health_text.position = Vector2(
		425.0 * sx,
		64.0 * sy
	)

	health_text.size = Vector2(
		48.0 * sx,
		18.0 * sy
	)

	# ENERGY BAR.
	energy_bar.position = Vector2(
		205.0 * sx,
		117.0 * sy
	)

	energy_bar.size = Vector2(
		276.0 * sx,
		18.0 * sy
	)

	energy_bar.custom_minimum_size = energy_bar.size

	energy_caption.position = Vector2(
		214.0 * sx,
		112.0 * sy
	)

	energy_caption.size = Vector2(
		132.0 * sx,
		18.0 * sy
	)

	energy_text.position = Vector2(
		421.0 * sx,
		112.0 * sy
	)

	energy_text.size = Vector2(
		52.0 * sx,
		18.0 * sy
	)

	# SKILLS.
	var card_width: float = 88.0 * sx
	var card_gap: float = 8.0 * sx

	var start_x: float = 22.0 * sx
	var skill_y: float = view.y - 118.0 * sy

	var skill_ids: Array[String] = [
		"bubble",
		"shield",
		"ultimate"
	]

	for i in range(skill_ids.size()):

		var data: Dictionary = skill_widgets[
			skill_ids[i]
		]

		var card := data["root"] as Control

		card.position = Vector2(
			start_x + i * (card_width + card_gap),
			skill_y
		)

		card.size = Vector2(
			card_width,
			108.0 * sy
		)

		var icon := data["icon"] as TextureRect

		icon.position = Vector2(
			4.0 * sx,
			0.0
		)

		icon.size = Vector2(
			80.0 * sx,
			80.0 * sy
		)

		var overlay := data["overlay"] as ColorRect
		var sweep := data["sweep"] as ColorRect

		var inner_margin_x: float = 8.0 * sx
		var inner_margin_y: float = 8.0 * sy

		var inner_width: float = (
			icon.size.x - inner_margin_x * 2.0
		)

		var inner_height: float = (
			icon.size.y - inner_margin_y * 2.0
		)

		var dark_ratio: float = float(
			data.get("cooldown_ratio", 0.0)
		)

		var dark_height: float = (
			inner_height * dark_ratio
		)

		var boundary_y: float = (
			icon.position.y
			+ inner_margin_y
			+ inner_height
			- dark_height
		)

		overlay.position = Vector2(
			icon.position.x + inner_margin_x,
			boundary_y
		)

		overlay.size = Vector2(
			inner_width,
			dark_height
		)

		# Lapisan cooldown hitam lama tidak digunakan.
		overlay.visible = false

		sweep.position = Vector2(
			icon.position.x + inner_margin_x,
			boundary_y - 1.0
		)

		sweep.size = Vector2(
			inner_width,
			2.0 * sy
		)

		# Garis lama disembunyikan karena shader menggantikannya.
		sweep.visible = false

		var click_area := data["button"] as Button

		click_area.position = icon.position
		click_area.size = icon.size

		var key_badge := card.get_node(
			"KeyBadge"
		) as PanelContainer

		key_badge.position = Vector2(
			61.0 * sx,
			62.0 * sy
		)

		key_badge.size = Vector2(
			23.0 * sx,
			21.0 * sy
		)

		key_badge.custom_minimum_size = key_badge.size

		var key_label := key_badge.get_child(0) as Label

		key_label.set_anchors_and_offsets_preset(
			Control.PRESET_FULL_RECT
		)

		var name_label := card.get_node(
			"SkillName"
		) as Label

		name_label.position = Vector2(
			0.0,
			85.0 * sy
		)

		name_label.size = Vector2(
			88.0 * sx,
			17.0 * sy
		)

	# PAUSE BUTTON.
	pause_button.position = Vector2(
		view.x - 64.0 * sx,
		14.0 * sy
	)

	pause_button.size = Vector2(
		48.0 * sx,
		50.0 * sy
	)

	pause_button.custom_minimum_size = pause_button.size

	last_view_size = view


func _process(_delta: float) -> void:

	var view := get_viewport().get_visible_rect().size

	if view != last_view_size:
		_layout_hud()

	_update_skill_states()


# ============================================================
# PLAYER CONNECTIONS
# ============================================================

func _connect_player() -> void:

	var players := get_tree().get_nodes_in_group(
		"player"
	)

	if players.is_empty():

		push_warning(
			"Player tidak ditemukan dalam group 'player'."
		)

		return

	player_node = players[0]

	_connect_player_signal(
		"health_changed",
		_on_health_changed
	)

	_connect_player_signal(
		"energy_changed",
		_on_energy_changed
	)

	_connect_player_signal(
		"coins_changed",
		_on_coins_changed
	)

	_connect_player_signal(
		"player_died",
		_on_player_died
	)

	_connect_player_signal(
		"shield_state_changed",
		_on_shield_state_changed
	)

	_update_initial_hud()

	print("HUD connected to Player.")


func _connect_player_signal(
	signal_name: String,
	callback: Callable
) -> void:

	if (
		is_instance_valid(player_node)
		and player_node.has_signal(signal_name)
	):

		if not player_node.is_connected(
			signal_name,
			callback
		):

			player_node.connect(
				signal_name,
				callback
			)


func _has_property(
	object: Object,
	property_name: String
) -> bool:

	if not is_instance_valid(object):
		return false

	for info in object.get_property_list():

		if String(info.name) == property_name:
			return true

	return false


func _player_int(
	property_name: String,
	fallback: int = 0
) -> int:

	if _has_property(player_node, property_name):
		return int(player_node.get(property_name))

	return fallback


func _update_initial_hud() -> void:

	if not is_instance_valid(player_node):
		return

	var max_hp := int(
		player_node.call("get_max_health")
	) if player_node.has_method("get_max_health") else 5

	var max_energy := int(
		player_node.call("get_max_energy")
	) if player_node.has_method("get_max_energy") else 100

	var coins := int(
		player_node.call("get_coins")
	) if player_node.has_method("get_coins") else 0

	_on_health_changed(
		_player_int("health", max_hp),
		max_hp
	)

	_on_energy_changed(
		_player_int("energy", 100),
		max_energy
	)

	_on_coins_changed(coins)


func _on_health_changed(
	current: int,
	maximum: int
) -> void:

	if not is_instance_valid(health_bar):
		return

	health_bar.max_value = maxf(
		float(maximum),
		1.0
	)

	health_bar.value = clampf(
		float(current),
		0.0,
		float(maximum)
	)

	health_text.text = "%d / %d" % [
		current,
		maximum
	]


func _on_energy_changed(
	current: int,
	maximum: int
) -> void:

	if not is_instance_valid(energy_bar):
		return

	energy_bar.max_value = maxf(
		float(maximum),
		1.0
	)

	energy_bar.value = clampf(
		float(current),
		0.0,
		float(maximum)
	)

	energy_text.text = "%d / %d" % [
		current,
		maximum
	]

	_update_skill_states()


func _on_coins_changed(total: int) -> void:

	current_coin_total = maxi(
		total,
		0
	)


func _on_shield_state_changed(
	active: bool,
	_cooldown: float
) -> void:

	shield_active = active

	_update_skill_states()


# ============================================================
# SKILL COOLDOWN
# ============================================================

func _set_skill_cooldown(
	skill_id: String,
	ratio: float
) -> void:

	if not skill_widgets.has(skill_id):
		return

	var data: Dictionary = skill_widgets[skill_id]

	ratio = clampf(
		ratio,
		0.0,
		1.0
	)

	data["cooldown_ratio"] = ratio
	skill_widgets[skill_id] = data

	var icon := data["icon"] as TextureRect
	var overlay := data["overlay"] as ColorRect
	var sweep := data["sweep"] as ColorRect
	var button := data["button"] as Button
	var cooldown_material := data["cooldown_material"] as ShaderMaterial

	# Pertahankan shader cooldown yang sudah dibuat.
	if cooldown_material != null:

		cooldown_material.set_shader_parameter(
			"cooldown_ratio",
			ratio
		)

	# Sembunyikan overlay hitam lama.
	overlay.visible = false
	sweep.visible = false

	# Tombol tetap bisa diklik agar SFX locked tetap berfungsi.
	button.disabled = false

	if skill_id == "shield" and shield_active:

		icon.modulate = Color(
			1.12, 0.90, 1.20, 1.0
		)

	elif skill_id == "ultimate" and ratio > 0.001:

		icon.modulate = Color(
			0.55, 0.48, 0.62, 0.78
		)

	else:

		icon.modulate = Color.WHITE


func _update_skill_states() -> void:

	if not is_instance_valid(player_node):
		return

	# ========================================================
	# BUBBLE SHOOT
	# ========================================================

	var shoot_remaining: float = 0.0

	if _has_property(
		player_node,
		"shoot_cooldown_timer"
	):

		shoot_remaining = float(
			player_node.get("shoot_cooldown_timer")
		)

	_set_skill_cooldown(
		"bubble",
		clampf(
			shoot_remaining / SHOOT_COOLDOWN_DURATION,
			0.0,
			1.0
		)
	)

	# ========================================================
	# BUBBLE SHIELD
	# ========================================================

	var shield_remaining: float = 0.0

	if _has_property(
		player_node,
		"shield_cooldown_timer"
	):

		shield_remaining = float(
			player_node.get("shield_cooldown_timer")
		)

	if _has_property(
		player_node,
		"is_shield_active"
	):

		shield_active = bool(
			player_node.get("is_shield_active")
		)

	var current_energy: int = _player_int(
		"energy",
		100
	)

	var shield_ratio: float = clampf(
		shield_remaining / SHIELD_COOLDOWN_DURATION,
		0.0,
		1.0
	)

	if shield_active:

		shield_ratio = 1.0

	elif (
		shield_remaining <= 0.0
		and current_energy < SHIELD_ENERGY_COST
	):

		shield_ratio = 1.0

	_set_skill_cooldown(
		"shield",
		shield_ratio
	)

	# ========================================================
	# ARCANE BUBBLE STORM
	# ========================================================

	var ultimate_ratio: float = 1.0

	var controller := player_node.get_node_or_null(
		"UltimateController"
	)

	if controller != null:

		var remaining := float(
			controller.get("cooldown_timer")
		)

		var maximum_cooldown := float(
			controller.get("ultimate_cooldown")
		)

		var required_energy := int(
			controller.get("energy_cost")
		)

		var casting := bool(
			controller.get("is_casting")
		)

		if casting:

			ultimate_ratio = 1.0

		elif current_energy < required_energy:

			ultimate_ratio = 1.0

		else:

			ultimate_ratio = clampf(
				remaining / maxf(maximum_cooldown, 0.001),
				0.0,
				1.0
			)

	_set_skill_cooldown(
		"ultimate",
		ultimate_ratio
	)


# ============================================================
# DOOR CONNECTION
# ============================================================

func _connect_doors() -> void:

	for door in get_tree().get_nodes_in_group("doors"):

		if door.has_signal("level_completed"):

			var callback := Callable(
				self,
				"_on_level_completed"
			)

			if not door.is_connected(
				"level_completed",
				callback
			):

				door.connect(
					"level_completed",
					callback
				)


# ============================================================
# GAME OVER
# ============================================================

func _on_player_died() -> void:

	if is_instance_valid(pause_overlay):
		pause_overlay.hide()

	if is_instance_valid(level_completed_overlay):
		level_completed_overlay.hide()

	if is_instance_valid(game_over_overlay):
		game_over_overlay.show()

	_play_ui_open()

	get_tree().paused = true


# ============================================================
# PAUSE INPUT
# ============================================================

func _unhandled_input(event: InputEvent) -> void:

	if event is InputEventKey:

		var key_event := event as InputEventKey

		if (
			key_event.pressed
			and not key_event.echo
			and key_event.keycode == KEY_ESCAPE
		):

			if get_tree().paused:

				_resume_game()

			else:

				_toggle_pause()

			get_viewport().set_input_as_handled()


# ============================================================
# PAUSE FLOW
# ============================================================

func _toggle_pause() -> void:

	if get_tree().paused:

		_resume_game()
		return

	_play_ui_open()

	pause_overlay.show()

	get_tree().paused = true


func _resume_game() -> void:

	_play_ui_click()

	if is_instance_valid(pause_overlay):
		pause_overlay.hide()

	get_tree().paused = false


func _restart_game() -> void:

	_play_ui_click()

	get_tree().paused = false

	get_tree().reload_current_scene()


func _go_to_main_menu() -> void:

	_play_ui_click()

	get_tree().paused = false

	if main_menu_scene == null:

		push_warning(
			"Main Menu Scene belum dipilih pada Inspector HUD."
		)

		return

	get_tree().change_scene_to_packed(
		main_menu_scene
	)


# ============================================================
# LEVEL COMPLETED FLOW
# ============================================================

func _save_level_progress(next_unlocked_level: int) -> void:

	var config := ConfigFile.new()
	var load_error := config.load(LEVEL_PROGRESS_SAVE_PATH)

	if load_error != OK and load_error != ERR_FILE_NOT_FOUND:
		push_warning("Gagal membaca file progres level.")
		return

	var current_unlocked_level := clampi(
		int(config.get_value("progress", "highest_unlocked_level", 1)),
		1,
		3
	)

	var new_unlocked_level := clampi(
		maxi(current_unlocked_level, next_unlocked_level),
		1,
		3
	)

	if new_unlocked_level <= current_unlocked_level:
		return

	config.set_value(
		"progress",
		"highest_unlocked_level",
		new_unlocked_level
	)

	var save_error := config.save(LEVEL_PROGRESS_SAVE_PATH)
	if save_error != OK:
		push_error("Gagal menyimpan progres level.")
	else:
		print("[LevelProgress] Level ", new_unlocked_level, " berhasil dibuka.")


func _on_level_completed(
	target_scene: PackedScene = null
) -> void:

	# Progres disimpan segera setelah pintu menyatakan level selesai.
	# Replay atau retry tidak akan mengurangi progres yang sudah tersimpan.
	if current_level_number < 3:
		_save_level_progress(current_level_number + 1)

	completed_next_scene = target_scene

	if is_instance_valid(pause_overlay):
		pause_overlay.hide()

	if is_instance_valid(game_over_overlay):
		game_over_overlay.hide()

	if is_instance_valid(level_completed_overlay):
		level_completed_overlay.show()

	_play_ui_open()

	get_tree().paused = true


func _on_next_level_pressed() -> void:

	_play_ui_click()

	if completed_next_scene == null:

		push_warning(
			"Next Level belum diatur pada Door > Next Scene."
		)

		return

	var target: PackedScene = completed_next_scene

	get_tree().paused = false

	get_tree().change_scene_to_packed(
		target
	)


func _on_replay_pressed() -> void:

	_play_ui_click()

	get_tree().paused = false

	get_tree().reload_current_scene()


func _on_retry_pressed() -> void:

	_play_ui_click()

	get_tree().paused = false

	get_tree().reload_current_scene()
