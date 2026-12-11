
extends CharacterBody2D

signal health_changed(current_health: int, maximum_health: int)
signal boss_awakened
signal boss_defeated
signal phase_two_started
signal player_hit(target: Node2D, damage: int, attack_name: StringName)


# ==================================================
# SPRITESHEET
# ==================================================

const BOSS_SHEET: Texture2D = preload(
	"res://assets/boss/Crimson_Sovereign_Spritesheet_Godot.png"
)

const VOID_PROJECTILE_SCENE: PackedScene = preload(
	"res://scenes/projectiles/crimson_void_projectile.tscn"
)

const FRAME_WIDTH: int = 171
const FRAME_HEIGHT: int = 192
const GRID_COLUMNS: int = 6
const GRID_ROWS: int = 8


# ==================================================
# STATE
# ==================================================

enum BossState {
	DORMANT,
	AWAKENING,
	IDLE,
	CHASE,
	BLINK,
	SWORD_SLASH,
	VOID_PROJECTILE,
	SOVEREIGN_RUPTURE,
	CHARGE_WINDUP,
	CHARGE,
	RECOVERY,
	HURT,
	DEAD
}

var state: BossState = BossState.DORMANT


# ==================================================
# BOSS STATISTICS
# ==================================================

@export_group("Boss Statistics")

@export var max_health: int = 40
@export var walk_speed: float = 125.0
@export var gravity: float = 1200.0

var health: int = 20


# ==================================================
# VISUAL ALIGNMENT
# ==================================================

@export_group("Visual Alignment")

@export var sprite_vertical_offset: float = -84.0
@export_range(0.5, 1.0, 0.05) var sprite_size_multiplier: float = 0.85

@export var hitbox_size: Vector2 = Vector2(145, 65)
@export var hitbox_offset: Vector2 = Vector2(0, -32.5)

var base_sprite_scale: Vector2 = Vector2.ONE
var base_sprite_position: Vector2 = Vector2.ZERO

var hurt_flash_tween: Tween
var phase_transition_tween: Tween
var capture_tween: Tween

var phase_aura: Sprite2D
var phase_aura_base_scale: Vector2 = Vector2(2.6, 1.75)
var phase_aura_time: float = 0.0


# ==================================================
# ARENA BOUNDARIES
# ==================================================

@export_group("Arena Boundaries")

@export var arena_left_world_x: float = 970.0
@export var arena_right_world_x: float = 2020.0

var arena_left_x: float = 970.0
var arena_right_x: float = 2020.0


# ==================================================
# BOSS AWAKENING
# ==================================================

@export_group("Boss Awakening")

@export var dormant_scan_interval: float = 0.25
@export var awakening_duration: float = 1.4
@export var dormant_animation_speed: float = 0.45

var dormant_scan_timer: float = 0.0
var has_seen_minions: bool = false
var last_minion_count: int = -1


# ==================================================
# PLAYER DETECTION
# ==================================================

@export_group("Player Detection")

@export var player_group: StringName = &"player"
@export var detection_range: float = 850.0
@export var stop_distance: float = 115.0
@export var detection_vertical_range: float = 180.0

var player: Node2D = null
var player_collision_exception: PhysicsBody2D = null


# ==================================================
# ATTACK RECOVERY
# ==================================================

@export_group("Attack Recovery")

@export var recovery_duration: float = 0.70
@export var phase_two_recovery_duration: float = 0.45

var recovery_timer: float = 0.0
var state_timer: float = 0.0


# ==================================================
# SWORD SLASH
# ==================================================

@export_group("Sword Slash")

@export var sword_slash_range: float = 205.0
@export var sword_slash_vertical_range: float = 120.0

@export var sword_slash_duration: float = 0.65
@export var sword_slash_impact_time: float = 0.32

@export var sword_slash_damage: int = 2
@export var sword_slash_cooldown: float = 1.6

var sword_slash_cooldown_timer: float = 0.0
var sword_hit_done: bool = false


# ==================================================
# VOID PROJECTILE
# ==================================================

@export_group("Void Projectile")

@export var void_projectile_min_range: float = 280.0
@export var void_projectile_range: float = 820.0

@export var void_projectile_speed: float = 520.0
@export var phase_two_projectile_speed_multiplier: float = 1.35

@export var void_projectile_damage: int = 2
@export var void_projectile_cooldown: float = 4.0

@export var void_projectile_duration: float = 0.80
@export var void_projectile_release_time: float = 0.35

var void_projectile_cooldown_timer: float = 0.0
var void_projectile_hit_done: bool = false


# ==================================================
# CRIMSON CHARGE
# ==================================================

@export_group("Crimson Charge")

@export var charge_min_range: float = 220.0
@export var charge_max_range: float = 600.0

@export var charge_speed: float = 450.0
@export var charge_duration: float = 0.65
@export var charge_windup: float = 0.55

@export var charge_damage: int = 2
@export var charge_hit_range: float = 135.0

@export var charge_cooldown: float = 6.0
@export var phase_two_charge_cooldown: float = 5.0

var charge_cooldown_timer: float = 0.0
var charge_direction: float = 1.0
var charge_hit_done: bool = false


# ==================================================
# CRIMSON BLINK
# ==================================================

@export_group("Crimson Blink")

@export var blink_cooldown: float = 8.0
@export var phase_two_blink_cooldown: float = 6.5

@export var blink_min_range: float = 280.0
@export var blink_distance: float = 175.0

@export var blink_out_duration: float = 0.18
@export var blink_in_duration: float = 0.22

var blink_cooldown_timer: float = 2.0
var blink_elapsed: float = 0.0
var blink_has_moved: bool = false
var blink_target_position: Vector2 = Vector2.ZERO


# ==================================================
# SOVEREIGN RUPTURE
# Triggered at 30, 20, and 10 HP.
# ==================================================

@export_group("Sovereign Rupture")

@export var slam_damage: int = 1
@export var slam_duration: float = 0.72
@export var slam_impact_time: float = 0.40

@export var slam_shake_strength: float = 16.0
@export var slam_shake_duration: float = 0.48
@export var phase_two_shake_multiplier: float = 1.35

var next_rupture_health_threshold: int = 30
var pending_ruptures: int = 0
var rupture_hit_done: bool = false

var screen_shake_tween: Tween
var shake_camera: Camera2D
var camera_original_offset: Vector2 = Vector2.ZERO


# ==================================================
# HURT
# ==================================================

@export_group("Hurt")

@export var hurt_duration: float = 0.35


# ==================================================
# NODES
# ==================================================

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


# ==================================================
# VARIABLES
# ==================================================

var is_defeated: bool = false
var is_trapped: bool = false
var phase_two: bool = false

var last_attack_name: StringName = &""

var player_death_signal_connected: bool = false
var boss_ui_hidden_for_game_over: bool = false


# ==================================================
# BOSS HEALTH UI
# ==================================================

var boss_ui_canvas: CanvasLayer
var boss_ui_root: Control
var boss_panel: PanelContainer

var boss_title_label: Label
var boss_hp_label: Label
var boss_hp_bar: ProgressBar

var boss_hp_fill_style: StyleBoxFlat
var boss_panel_style: StyleBoxFlat

var boss_phase_label: Label
var boss_subtitle_label: Label

var boss_hp_tween: Tween


# ==================================================
# READY
# ==================================================

func _ready() -> void:
	add_to_group("mobs")
	add_to_group("bosses")

	max_health = maxi(max_health, 1)
	health = max_health

	next_rupture_health_threshold = 30
	pending_ruptures = 0

	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	floor_snap_length = 12.0
	floor_stop_on_slope = true

	collision_layer = 1
	collision_mask = 1

	setup_sprite()
	setup_collision()
	setup_arena()
	setup_animations()
	setup_phase_aura()
	create_boss_health_ui()

	call_deferred("connect_player_game_over_signal")

	state = BossState.DORMANT

	play_animation("idle")

	animated_sprite.speed_scale = dormant_animation_speed
	animated_sprite.modulate = Color(0.60, 0.60, 0.68, 1.0)

	health_changed.emit(health, max_health)
	update_boss_health_ui(false)

	print("===================================")
	print("[Boss] CRIMSON SOVEREIGN initialized.")
	print("[Boss] HP: ", health)
	print("[Boss] Rupture thresholds: 30 / 20 / 10")
	print("[Boss] State: DORMANT")
	print("===================================")


# ==================================================
# SPRITE SETUP
# ==================================================

func setup_sprite() -> void:
	animated_sprite.centered = true

	var vertical_adjustment := (
		float(FRAME_HEIGHT)
		* (1.0 - sprite_size_multiplier)
		* 0.5
	)

	base_sprite_scale = (
		animated_sprite.scale * sprite_size_multiplier
	)

	base_sprite_position = Vector2(
		0.0,
		sprite_vertical_offset + vertical_adjustment
	)

	animated_sprite.scale = base_sprite_scale
	animated_sprite.position = base_sprite_position

	animated_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


# ==================================================
# COLLISION SETUP
# ==================================================

func setup_collision() -> void:
	var rectangle := RectangleShape2D.new()

	rectangle.size = hitbox_size

	collision_shape.shape = rectangle
	collision_shape.position = hitbox_offset
	collision_shape.disabled = false


# ==================================================
# ARENA SETUP
# ==================================================

func setup_arena() -> void:
	var left_marker := get_node_or_null(
		"BossArenaLeft"
	) as Marker2D

	var right_marker := get_node_or_null(
		"BossArenaRight"
	) as Marker2D

	if left_marker != null:
		arena_left_x = left_marker.global_position.x
	else:
		arena_left_x = arena_left_world_x

	if right_marker != null:
		arena_right_x = right_marker.global_position.x
	else:
		arena_right_x = arena_right_world_x

	if arena_left_x > arena_right_x:
		var temporary := arena_left_x
		arena_left_x = arena_right_x
		arena_right_x = temporary

	print(
		"[Boss] Arena boundaries: ",
		arena_left_x,
		" - ",
		arena_right_x
	)


# ==================================================
# ANIMATION SETUP
# ==================================================

func setup_animations() -> void:
	if BOSS_SHEET.get_width() != FRAME_WIDTH * GRID_COLUMNS:
		push_error("[Boss] Sprite sheet width must be 1026.")
		return

	if BOSS_SHEET.get_height() != FRAME_HEIGHT * GRID_ROWS:
		push_error("[Boss] Sprite sheet height must be 1536.")
		return

	var frames := SpriteFrames.new()

	if frames.has_animation("default"):
		frames.remove_animation("default")

	add_animation_row(frames, "idle", 0, 1.0, true, 1)
	add_animation_row(frames, "walk", 1, 10.0, true)

	add_animation_row(frames, "sword_slash", 2, 14.0, false)
	add_animation_row(frames, "void_projectile", 3, 14.0, false)

	add_animation_row(frames, "sovereign_rupture", 4, 13.0, false)
	add_animation_row(frames, "crimson_charge", 5, 14.0, false)

	add_animation_row(frames, "hurt", 6, 10.0, false)
	add_animation_row(frames, "death", 7, 8.0, false)

	animated_sprite.sprite_frames = frames

	print("[Boss] All animations loaded.")


func add_animation_row(
	frames: SpriteFrames,
	animation_name: StringName,
	row: int,
	fps: float,
	loop: bool,
	frame_count: int = GRID_COLUMNS
) -> void:
	frames.add_animation(animation_name)
	frames.set_animation_speed(animation_name, fps)
	frames.set_animation_loop(animation_name, loop)

	var total_frames := clampi(
		frame_count,
		1,
		GRID_COLUMNS
	)

	for column in range(total_frames):
		var atlas := AtlasTexture.new()

		atlas.atlas = BOSS_SHEET

		atlas.region = Rect2(
			column * FRAME_WIDTH,
			row * FRAME_HEIGHT,
			FRAME_WIDTH,
			FRAME_HEIGHT
		)

		frames.add_frame(animation_name, atlas)


# ==================================================
# PHASE TWO AURA
# ==================================================

func setup_phase_aura() -> void:
	var image := Image.create(
		128,
		128,
		false,
		Image.FORMAT_RGBA8
	)

	var center := Vector2(63.5, 63.5)

	for y in range(128):
		for x in range(128):
			var distance := Vector2(x, y).distance_to(center) / 63.5

			var alpha := pow(
				maxf(0.0, 1.0 - distance),
				2.0
			) * 0.65

			var aura_color := Color(
				0.95,
				0.025,
				0.25,
				1.0
			).lerp(
				Color(0.48, 0.025, 1.0, 1.0),
				distance
			)

			aura_color.a = alpha
			image.set_pixel(x, y, aura_color)

	var aura_texture := ImageTexture.create_from_image(image)

	phase_aura = Sprite2D.new()
	phase_aura.name = "CrimsonPhaseAura"
	phase_aura.texture = aura_texture

	phase_aura.position = base_sprite_position
	phase_aura.scale = Vector2(2.6, 1.75)
	phase_aura.z_index = -1

	phase_aura.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	var aura_material := CanvasItemMaterial.new()
	aura_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	phase_aura.material = aura_material
	phase_aura.modulate = Color(1.0, 0.8, 1.0, 0.0)
	phase_aura.visible = false

	add_child(phase_aura)


func update_phase_two_visuals(delta: float) -> void:
	if not phase_two or not is_instance_valid(phase_aura):
		return

	if not phase_aura.visible:
		return

	phase_aura_time += delta

	var pulse := (
		0.58
		+ absf(sin(phase_aura_time * 3.5)) * 0.30
	)

	var scale_pulse := (
		1.0
		+ sin(phase_aura_time * 2.5) * 0.045
	)

	phase_aura.modulate = Color(
		1.15,
		0.82,
		1.25,
		pulse
	)

	phase_aura.scale = Vector2(2.6, 1.75) * scale_pulse


# ==================================================
# BOSS HEALTH UI
# ==================================================

func create_boss_health_ui() -> void:
	boss_ui_canvas = CanvasLayer.new()
	boss_ui_canvas.name = "BossHealthCanvas"
	boss_ui_canvas.layer = 20

	add_child(boss_ui_canvas)

	boss_ui_root = Control.new()
	boss_ui_root.name = "BossHealthRoot"

	boss_ui_root.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	boss_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_ui_canvas.add_child(boss_ui_root)

	boss_panel = PanelContainer.new()
	boss_panel.name = "BossHealthPanel"

	boss_panel.anchor_left = 1.0
	boss_panel.anchor_right = 1.0
	boss_panel.anchor_top = 0.0
	boss_panel.anchor_bottom = 0.0

	boss_panel.offset_left = -510.0
	boss_panel.offset_right = -78.0
	boss_panel.offset_top = 76.0
	boss_panel.offset_bottom = 176.0

	boss_panel.custom_minimum_size = Vector2(432.0, 100.0)
	boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	boss_panel_style = StyleBoxFlat.new()

	boss_panel_style.bg_color = Color(0.025, 0.012, 0.035, 0.96)
	boss_panel_style.border_color = Color(0.55, 0.12, 0.24, 1.0)

	boss_panel_style.set_border_width_all(1)
	boss_panel_style.border_width_top = 3
	boss_panel_style.set_corner_radius_all(10)

	boss_panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	boss_panel_style.shadow_size = 7
	boss_panel_style.shadow_offset = Vector2(0, 3)

	boss_panel_style.content_margin_left = 13.0
	boss_panel_style.content_margin_right = 13.0
	boss_panel_style.content_margin_top = 9.0
	boss_panel_style.content_margin_bottom = 9.0

	boss_panel.add_theme_stylebox_override(
		"panel",
		boss_panel_style
	)

	boss_ui_root.add_child(boss_panel)

	var vertical := VBoxContainer.new()
	vertical.add_theme_constant_override("separation", 5)
	boss_panel.add_child(vertical)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vertical.add_child(header)

	var boss_tag := Label.new()
	boss_tag.text = "BOSS"
	boss_tag.custom_minimum_size = Vector2(42, 20)

	boss_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	boss_tag.add_theme_font_size_override("font_size", 10)
	boss_tag.add_theme_color_override(
		"font_color",
		Color(1.0, 0.82, 0.86, 1.0)
	)

	boss_tag.add_theme_color_override(
		"font_outline_color",
		Color(0.15, 0.0, 0.025, 1.0)
	)

	boss_tag.add_theme_constant_override("outline_size", 2)
	header.add_child(boss_tag)

	boss_title_label = Label.new()
	boss_title_label.text = "CRIMSON SOVEREIGN"
	boss_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	boss_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	boss_title_label.add_theme_font_size_override("font_size", 16)

	boss_title_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.86, 0.89, 1.0)
	)

	boss_title_label.add_theme_color_override(
		"font_outline_color",
		Color(0.10, 0.0, 0.025, 1.0)
	)

	boss_title_label.add_theme_constant_override("outline_size", 3)
	header.add_child(boss_title_label)

	boss_phase_label = Label.new()
	boss_phase_label.text = "PHASE I"

	boss_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	boss_phase_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	boss_phase_label.add_theme_font_size_override("font_size", 10)
	boss_phase_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.55, 0.62, 1.0)
	)

	header.add_child(boss_phase_label)

	boss_subtitle_label = Label.new()
	boss_subtitle_label.text = "THE AWAKENED TYRANT"
	boss_subtitle_label.add_theme_font_size_override("font_size", 9)

	boss_subtitle_label.add_theme_color_override(
		"font_color",
		Color(0.70, 0.58, 0.66, 1.0)
	)

	vertical.add_child(boss_subtitle_label)

	boss_hp_bar = ProgressBar.new()
	boss_hp_bar.name = "BossHPBar"

	boss_hp_bar.min_value = 0
	boss_hp_bar.max_value = max_health
	boss_hp_bar.value = health
	boss_hp_bar.show_percentage = false

	boss_hp_bar.custom_minimum_size = Vector2(400.0, 17.0)
	boss_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var background_style := StyleBoxFlat.new()

	background_style.bg_color = Color(0.105, 0.025, 0.045, 1.0)
	background_style.border_color = Color(0.35, 0.10, 0.17, 1.0)

	background_style.set_border_width_all(1)
	background_style.set_corner_radius_all(5)

	boss_hp_bar.add_theme_stylebox_override(
		"background",
		background_style
	)

	boss_hp_fill_style = StyleBoxFlat.new()
	boss_hp_fill_style.bg_color = Color(0.88, 0.035, 0.15, 1.0)

	boss_hp_fill_style.set_corner_radius_all(5)
	boss_hp_fill_style.shadow_color = Color(0.9, 0.015, 0.10, 0.35)
	boss_hp_fill_style.shadow_size = 3

	boss_hp_bar.add_theme_stylebox_override(
		"fill",
		boss_hp_fill_style
	)

	vertical.add_child(boss_hp_bar)

	boss_panel.hide()
	update_boss_health_ui(false)


func update_boss_health_ui(animate: bool = true) -> void:
	if not is_instance_valid(boss_hp_bar):
		return

	boss_hp_bar.max_value = max_health
	boss_hp_bar.value = float(health) if not animate else boss_hp_bar.value

	if boss_hp_tween and boss_hp_tween.is_running():
		boss_hp_tween.kill()

	if animate:
		boss_hp_tween = create_tween()

		boss_hp_tween.tween_property(
			boss_hp_bar,
			"value",
			float(health),
			0.18
		).set_trans(
			Tween.TRANS_SINE
		).set_ease(
			Tween.EASE_OUT
		)
	else:
		boss_hp_bar.value = health

	if is_instance_valid(boss_phase_label):
		boss_phase_label.text = "PHASE II" if phase_two else "PHASE I"

	if is_instance_valid(boss_hp_fill_style):
		boss_hp_fill_style.bg_color = (
			Color(1.0, 0.015, 0.30, 1.0)
			if phase_two
			else Color(0.88, 0.035, 0.15, 1.0)
		)


# ==================================================
# PLAYER CONNECTION
# ==================================================

func connect_player_game_over_signal() -> void:
	var found_player := get_tree().get_first_node_in_group("player")

	if not is_instance_valid(found_player):
		return

	player = found_player as Node2D

	if found_player.has_signal("player_died"):
		var callback := Callable(self, "_on_player_game_over")

		if not found_player.is_connected("player_died", callback):
			found_player.connect("player_died", callback)

		player_death_signal_connected = true

	if _object_has_property(found_player, "is_dead"):
		if bool(found_player.get("is_dead")):
			_on_player_game_over()


func _process(_delta: float) -> void:
	if boss_ui_hidden_for_game_over:
		return

	if not is_instance_valid(player):
		connect_player_game_over_signal()
		return

	if _object_has_property(player, "is_dead"):
		if bool(player.get("is_dead")):
			_on_player_game_over()


func _on_player_game_over() -> void:
	if boss_ui_hidden_for_game_over:
		return

	boss_ui_hidden_for_game_over = true

	if is_instance_valid(boss_ui_canvas):
		boss_ui_canvas.hide()

	if is_instance_valid(boss_panel):
		boss_panel.hide()

	stop_screen_shake()

	velocity = Vector2.ZERO
	set_physics_process(false)


# ==================================================
# PHYSICS PROCESS
# ==================================================

func _physics_process(delta: float) -> void:
	if is_defeated or is_trapped:
		return

	update_phase_two_visuals(delta)

	if state == BossState.BLINK:
		velocity = Vector2.ZERO
		update_blink(delta)
		return

	if not is_on_floor():
		velocity.y += gravity * delta
	elif velocity.y > 0.0:
		velocity.y = 0.0

	if state == BossState.DORMANT:
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)

		move_and_slide()
		apply_arena_bounds()
		check_dormant_condition(delta)
		return

	if state == BossState.AWAKENING:
		velocity.x = 0.0

		update_awakening(delta)

		move_and_slide()
		apply_arena_bounds()
		return

	update_attack_cooldowns(delta)

	player = find_player()

	if (
		state == BossState.IDLE
		or state == BossState.CHASE
		or state == BossState.RECOVERY
	):
		if is_instance_valid(player):
			update_facing_direction()

	match state:
		BossState.IDLE, BossState.CHASE:
			update_neutral_state(delta)

		BossState.SWORD_SLASH:
			update_sword_slash(delta)

		BossState.VOID_PROJECTILE:
			update_void_projectile(delta)

		BossState.SOVEREIGN_RUPTURE:
			update_sovereign_rupture(delta)

		BossState.CHARGE_WINDUP:
			update_charge_windup(delta)

		BossState.CHARGE:
			update_charge(delta)

		BossState.RECOVERY:
			update_recovery(delta)

		BossState.HURT:
			update_hurt(delta)

		BossState.DEAD:
			velocity = Vector2.ZERO

	move_and_slide()

	var touched_boundary := apply_arena_bounds()

	if state == BossState.CHARGE:
		check_charge_hit()

		if touched_boundary or is_on_wall():
			finish_attack()


func update_attack_cooldowns(delta: float) -> void:
	sword_slash_cooldown_timer = maxf(
		sword_slash_cooldown_timer - delta,
		0.0
	)

	void_projectile_cooldown_timer = maxf(
		void_projectile_cooldown_timer - delta,
		0.0
	)

	charge_cooldown_timer = maxf(
		charge_cooldown_timer - delta,
		0.0
	)

	blink_cooldown_timer = maxf(
		blink_cooldown_timer - delta,
		0.0
	)


# ==================================================
# COUNT LIVING MINIONS
# ==================================================

func count_alive_minions() -> int:
	var scene_root := get_tree().current_scene

	if scene_root == null:
		return 0

	var candidates := scene_root.find_children(
		"*",
		"Node2D",
		true,
		false
	)

	var alive_count: int = 0

	for enemy in candidates:
		if enemy == self:
			continue

		if enemy.is_in_group("bosses"):
			continue

		if enemy.is_queued_for_deletion():
			continue

		if not enemy.has_method("apply_bubble_damage"):
			continue

		if _object_has_property(enemy, "is_defeated"):
			if bool(enemy.get("is_defeated")):
				continue

		if _object_has_property(enemy, "is_trapped"):
			if bool(enemy.get("is_trapped")):
				continue

		if _object_has_property(enemy, "health"):
			if int(enemy.get("health")) <= 0:
				continue

		alive_count += 1

	return alive_count


func _object_has_property(
	object: Object,
	property_name: String
) -> bool:
	if not is_instance_valid(object):
		return false

	for info in object.get_property_list():
		if String(info.name) == property_name:
			return true

	return false


# ==================================================
# DORMANT CONDITION
# ==================================================

func check_dormant_condition(delta: float) -> void:
	dormant_scan_timer += delta

	if dormant_scan_timer < dormant_scan_interval:
		return

	dormant_scan_timer = 0.0

	var remaining := count_alive_minions()

	if remaining > 0:
		has_seen_minions = true

		if remaining != last_minion_count:
			last_minion_count = remaining
			print("[Boss] Minions remaining: ", remaining)

		return

	if has_seen_minions:
		awaken_boss()
	else:
		if last_minion_count != 0:
			print("[Boss] Waiting for minions.")
			last_minion_count = 0


# ==================================================
# AWAKEN BOSS
# ==================================================

func awaken_boss() -> void:
	if state != BossState.DORMANT:
		return

	state = BossState.AWAKENING
	state_timer = awakening_duration

	play_animation("idle")

	animated_sprite.speed_scale = 1.0
	animated_sprite.modulate = Color.WHITE

	if is_instance_valid(boss_panel):
		boss_panel.show()

	update_boss_health_ui(false)
	boss_awakened.emit()

	print("===================================")
	print("[Boss] CRIMSON SOVEREIGN AWAKENED!")
	print("===================================")


func update_awakening(delta: float) -> void:
	state_timer -= delta

	play_animation("idle")

	var pulse := (
		0.75
		+ absf(sin(float(Time.get_ticks_msec()) / 130.0)) * 0.25
	)

	animated_sprite.modulate = Color(
		pulse,
		pulse,
		pulse,
		1.0
	)

	if state_timer <= 0.0:
		state = BossState.IDLE

		animated_sprite.modulate = Color.WHITE

		sword_slash_cooldown_timer = 0.5
		void_projectile_cooldown_timer = 1.0

		print("[Boss] Crimson Sovereign ready to fight!")


# ==================================================
# ARENA BOUNDARIES
# ==================================================

func apply_arena_bounds() -> bool:
	var previous_x := global_position.x

	global_position.x = clampf(
		global_position.x,
		arena_left_x,
		arena_right_x
	)

	var touched_boundary := not is_equal_approx(
		previous_x,
		global_position.x
	)

	if touched_boundary:
		velocity.x = 0.0

	return touched_boundary


# ==================================================
# FIND PLAYER
# ==================================================

func find_player() -> Node2D:
	if is_instance_valid(player):
		register_player_collision_exception(player)
		return player

	for candidate in get_tree().get_nodes_in_group(player_group):
		if candidate is Node2D:
			player = candidate as Node2D
			register_player_collision_exception(player)
			return player

	return null


func register_player_collision_exception(target: Node2D) -> void:
	if not target is PhysicsBody2D:
		return

	var target_body := target as PhysicsBody2D

	if player_collision_exception == target_body:
		return

	if is_instance_valid(player_collision_exception):
		remove_collision_exception_with(player_collision_exception)

	add_collision_exception_with(target_body)
	player_collision_exception = target_body


func update_facing_direction() -> void:
	if not is_instance_valid(player):
		return

	animated_sprite.flip_h = (
		player.global_position.x < global_position.x
	)


# ==================================================
# NEUTRAL / CHASE / ATTACK SELECTION
# ==================================================

func update_neutral_state(delta: float) -> void:
	if pending_ruptures > 0:
		start_sovereign_rupture()
		return

	if not is_instance_valid(player):
		state = BossState.IDLE
		velocity.x = move_toward(velocity.x, 0.0, walk_speed * delta)
		play_animation("idle")
		return

	if (
		player.global_position.x < arena_left_x
		or player.global_position.x > arena_right_x
	):
		state = BossState.IDLE
		velocity.x = 0.0
		play_animation("idle")
		return

	var distance_x := absf(
		player.global_position.x - global_position.x
	)

	var distance_y := absf(
		player.global_position.y - global_position.y
	)

	if distance_y > detection_vertical_range:
		state = BossState.IDLE
		velocity.x = 0.0
		play_animation("idle")
		return

	if distance_x > detection_range:
		state = BossState.IDLE
		velocity.x = 0.0
		play_animation("idle")
		return

	# 1. Pedang untuk jarak dekat.

	if (
		distance_x <= sword_slash_range
		and sword_slash_cooldown_timer <= 0.0
	):
		start_sword_slash()
		return

	# 2. Charge untuk jarak menengah jika sudah siap.

	if (
		distance_x >= charge_min_range
		and distance_x <= charge_max_range
		and charge_cooldown_timer <= 0.0
	):
		start_crimson_charge()
		return

	# 3. Projectile untuk jarak menengah hingga jauh.

	if (
		distance_x >= void_projectile_min_range
		and distance_x <= void_projectile_range
		and void_projectile_cooldown_timer <= 0.0
	):
		start_void_projectile()
		return

	# 4. Blink hanya jika serangan lain belum bisa dipakai.

	if (
		distance_x >= blink_min_range
		and blink_cooldown_timer <= 0.0
	):
		start_blink()
		return

	# 5. Jika belum bisa menyerang, boss berjalan mengejar Aero.

	if distance_x > stop_distance:
		state = BossState.CHASE

		var direction := signf(
			player.global_position.x - global_position.x
		)

		var speed := walk_speed

		if phase_two:
			speed *= 1.15

		velocity.x = direction * speed
		play_animation("walk")
	else:
		state = BossState.IDLE

		velocity.x = move_toward(
			velocity.x,
			0.0,
			walk_speed * 4.0 * delta
		)

		play_animation("idle")


# ==================================================
# SWORD SLASH
# ==================================================

func start_sword_slash() -> void:
	state = BossState.SWORD_SLASH

	state_timer = sword_slash_duration
	sword_hit_done = false

	sword_slash_cooldown_timer = (
		sword_slash_cooldown
		if not phase_two
		else sword_slash_cooldown * 0.85
	)

	last_attack_name = &"sword_slash"

	velocity.x = 0.0

	animated_sprite.speed_scale = (
		1.0 if not phase_two else 1.25
	)

	animated_sprite.modulate = get_visual_tint()

	play_animation("sword_slash")

	print("[Boss] GREAT SWORD SLASH!")


func update_sword_slash(delta: float) -> void:
	state_timer -= delta

	velocity.x = move_toward(
		velocity.x,
		0.0,
		1200.0 * delta
	)

	var elapsed := sword_slash_duration - state_timer

	if (
		not sword_hit_done
		and elapsed >= sword_slash_impact_time
	):
		sword_hit_done = true
		check_sword_slash_hit()

	if state_timer <= 0.0:
		finish_attack()


func check_sword_slash_hit() -> void:
	if not is_instance_valid(player):
		return

	var distance_x := absf(
		player.global_position.x - global_position.x
	)

	var distance_y := absf(
		player.global_position.y - global_position.y
	)

	if (
		distance_x <= sword_slash_range
		and distance_y <= sword_slash_vertical_range
	):
		damage_player(
			get_attack_damage(sword_slash_damage),
			&"Great Sword Slash"
		)


# ==================================================
# VOID PROJECTILE
# ==================================================

func start_void_projectile() -> void:
	state = BossState.VOID_PROJECTILE

	state_timer = (
		void_projectile_duration
		if not phase_two
		else void_projectile_duration * 0.85
	)

	void_projectile_hit_done = false

	void_projectile_cooldown_timer = void_projectile_cooldown

	last_attack_name = &"void_projectile"

	velocity.x = 0.0

	animated_sprite.speed_scale = (
		1.0 if not phase_two else 1.3
	)

	animated_sprite.modulate = get_visual_tint()

	play_animation("void_projectile")

	print("[Boss] VOID PROJECTILE PREPARING!")


func update_void_projectile(delta: float) -> void:
	state_timer -= delta

	velocity.x = move_toward(
		velocity.x,
		0.0,
		1200.0 * delta
	)

	var duration := (
		void_projectile_duration
		if not phase_two
		else void_projectile_duration * 0.85
	)

	var release_time := (
		void_projectile_release_time
		if not phase_two
		else void_projectile_release_time * 0.85
	)

	var elapsed := duration - state_timer

	if (
		not void_projectile_hit_done
		and elapsed >= release_time
	):
		void_projectile_hit_done = true
		spawn_void_projectile()

	if state_timer <= 0.0:
		finish_attack()


func spawn_void_projectile() -> void:
	if not is_instance_valid(player):
		print("[Boss] Cannot fire projectile: Player not found.")
		return

	var target_position := player.global_position

	var projectile_damage_value := void_projectile_damage

	# Damage tetap 2 di kedua phase.
	var projectile_speed_value := void_projectile_speed

	if phase_two:
		projectile_speed_value *= phase_two_projectile_speed_multiplier

	call_deferred(
		"_spawn_void_projectile_deferred",
		target_position,
		projectile_damage_value,
		projectile_speed_value
	)


func _spawn_void_projectile_deferred(
	target_position: Vector2,
	damage_amount: int,
	speed_amount: float
) -> void:
	if is_defeated or is_trapped:
		return

	var scene_root := get_tree().current_scene

	if scene_root == null:
		push_warning("[Boss] Current scene not found.")
		return

	var projectile := VOID_PROJECTILE_SCENE.instantiate()

	if not projectile.has_method("launch"):
		push_error("[Boss] Projectile has no launch() method.")
		projectile.queue_free()
		return

	scene_root.add_child(projectile)

	projectile.call(
		"launch",
		target_position,
		self,
		damage_amount,
		speed_amount,
		void_projectile_range
	)

	print(
		"[Boss] VOID PROJECTILE FIRED. Damage: ",
		damage_amount,
		" Speed: ",
		speed_amount
	)


func on_projectile_player_hit(
	target: Node2D,
	damage: int
) -> void:
	if not is_instance_valid(target):
		return

	player_hit.emit(
		target,
		damage,
		&"Void Projectile"
	)

	print(
		"[Boss] Void Projectile hit Aero. Damage: ",
		damage
	)


# ==================================================
# CRIMSON CHARGE
# ==================================================

func start_crimson_charge() -> void:
	if not is_instance_valid(player):
		return

	charge_direction = signf(
		player.global_position.x - global_position.x
	)

	if charge_direction == 0.0:
		charge_direction = (
			-1.0 if animated_sprite.flip_h else 1.0
		)

	animated_sprite.flip_h = charge_direction < 0.0

	state = BossState.CHARGE_WINDUP

	state_timer = (
		charge_windup
		if not phase_two
		else charge_windup * 0.85
	)

	charge_hit_done = false

	charge_cooldown_timer = (
		charge_cooldown
		if not phase_two
		else phase_two_charge_cooldown
	)

	last_attack_name = &"crimson_charge"

	velocity.x = 0.0

	animated_sprite.speed_scale = 1.0
	animated_sprite.modulate = get_visual_tint()

	play_animation("idle")

	print("[Boss] CRIMSON CHARGE PREPARING!")


func update_charge_windup(delta: float) -> void:
	state_timer -= delta

	velocity.x = move_toward(
		velocity.x,
		0.0,
		1000.0 * delta
	)

	var pulse := (
		0.70
		+ absf(sin(float(Time.get_ticks_msec()) / 100.0)) * 0.30
	)

	if phase_two:
		animated_sprite.modulate = Color(
			1.4,
			pulse * 0.6,
			1.2,
			1.0
		)
	else:
		animated_sprite.modulate = Color(
			1.0,
			pulse * 0.65,
			pulse * 0.65,
			1.0
		)

	if state_timer <= 0.0:
		state = BossState.CHARGE

		state_timer = charge_duration

		animated_sprite.modulate = get_visual_tint()

		animated_sprite.speed_scale = (
			1.15 if not phase_two else 1.5
		)

		play_animation("crimson_charge")

		print("[Boss] CRIMSON CHARGE!")


func update_charge(delta: float) -> void:
	state_timer -= delta

	var speed := charge_speed

	if phase_two:
		speed *= 1.25

	velocity.x = charge_direction * speed

	if state_timer <= 0.0:
		finish_attack()


func check_charge_hit() -> void:
	if charge_hit_done:
		return

	if not is_instance_valid(player):
		return

	var distance_x := absf(
		player.global_position.x - global_position.x
	)

	var distance_y := absf(
		player.global_position.y - global_position.y
	)

	if (
		distance_x <= charge_hit_range
		and distance_y <= 110.0
	):
		charge_hit_done = true

		damage_player(
			get_attack_damage(charge_damage),
			&"Crimson Charge"
		)


# ==================================================
# CRIMSON BLINK
# ==================================================

func start_blink() -> void:
	if not is_instance_valid(player):
		return

	state = BossState.BLINK

	velocity = Vector2.ZERO

	blink_elapsed = 0.0
	blink_has_moved = false

	blink_cooldown_timer = (
		blink_cooldown
		if not phase_two
		else phase_two_blink_cooldown
	)

	blink_target_position = calculate_blink_position()

	collision_shape.set_deferred("disabled", true)

	print("[Boss] CRIMSON BLINK!")


func calculate_blink_position() -> Vector2:
	var current_side := signf(
		global_position.x - player.global_position.x
	)

	if current_side == 0.0:
		current_side = (
			-1.0 if animated_sprite.flip_h else 1.0
		)

	var target_side := -current_side

	var target_x := (
		player.global_position.x
		+ target_side * blink_distance
	)

	var safe_margin := 80.0

	target_x = clampf(
		target_x,
		arena_left_x + safe_margin,
		arena_right_x - safe_margin
	)

	if absf(target_x - global_position.x) < 90.0:
		target_x = clampf(
			player.global_position.x + current_side * blink_distance,
			arena_left_x + safe_margin,
			arena_right_x - safe_margin
		)

	return Vector2(
		target_x,
		global_position.y
	)


func update_blink(delta: float) -> void:
	blink_elapsed += delta

	var tint := get_visual_tint()

	if not blink_has_moved:
		var fade_out := clampf(
			blink_elapsed / blink_out_duration,
			0.0,
			1.0
		)

		tint.a = 1.0 - fade_out

		animated_sprite.modulate = tint

		animated_sprite.scale = get_boss_visual_scale().lerp(
			get_boss_visual_scale() * 0.82,
			fade_out
		)

		if fade_out >= 1.0:
			global_position = blink_target_position
			velocity = Vector2.ZERO

			if is_instance_valid(player):
				animated_sprite.flip_h = (
					player.global_position.x < global_position.x
				)

			blink_has_moved = true
			blink_elapsed = 0.0

			print("[Boss] Crimson Sovereign reappeared!")
	else:
		var fade_in := clampf(
			blink_elapsed / blink_in_duration,
			0.0,
			1.0
		)

		tint.a = fade_in
		animated_sprite.modulate = tint

		animated_sprite.scale = (
			get_boss_visual_scale() * 0.82
		).lerp(
			get_boss_visual_scale(),
			fade_in
		)

		if fade_in >= 1.0:
			animated_sprite.modulate = get_visual_tint()
			animated_sprite.scale = get_boss_visual_scale()

			animated_sprite.position = base_sprite_position

			collision_shape.set_deferred("disabled", false)

			blink_elapsed = 0.0
			blink_has_moved = false

			state = BossState.IDLE

			print("[Boss] Blink completed.")


func get_boss_visual_scale() -> Vector2:
	if phase_two:
		return base_sprite_scale * 1.12

	return base_sprite_scale


# ==================================================
# SOVEREIGN RUPTURE
# Triggered once at each HP threshold.
# ==================================================

func queue_rupture_thresholds() -> void:
	while (
		next_rupture_health_threshold >= 10
		and health <= next_rupture_health_threshold
	):
		pending_ruptures += 1

		print(
			"[Boss] Rupture threshold reached: ",
			next_rupture_health_threshold,
			" HP"
		)

		next_rupture_health_threshold -= 10


func start_sovereign_rupture() -> void:
	if is_defeated or is_trapped:
		return

	if pending_ruptures <= 0:
		return

	pending_ruptures -= 1

	state = BossState.SOVEREIGN_RUPTURE

	state_timer = (
		slam_duration
		if not phase_two
		else slam_duration * 0.88
	)

	rupture_hit_done = false

	last_attack_name = &"sovereign_rupture"

	velocity.x = 0.0

	animated_sprite.speed_scale = (
		1.0 if not phase_two else 1.2
	)

	animated_sprite.modulate = get_visual_tint()

	play_animation("sovereign_rupture")

	print("[Boss] SOVEREIGN RUPTURE PREPARING!")


func update_sovereign_rupture(delta: float) -> void:
	state_timer -= delta

	velocity.x = move_toward(
		velocity.x,
		0.0,
		1200.0 * delta
	)

	var duration := (
		slam_duration
		if not phase_two
		else slam_duration * 0.88
	)

	var impact_time := (
		slam_impact_time
	)

	if phase_two:
		impact_time *= 0.85

	var elapsed := duration - state_timer

	if (
		not rupture_hit_done
		and elapsed >= impact_time
	):
		rupture_hit_done = true

		var shake_strength := slam_shake_strength

		if phase_two:
			shake_strength *= phase_two_shake_multiplier

		start_screen_shake(
			shake_strength,
			slam_shake_duration
		)

		# Damage area-wide: tidak memakai pemeriksaan jarak.
		# Satu-satunya pengecualian adalah Bubble Shield.
		damage_player(
			slam_damage,
			&"Sovereign Rupture",
			true
		)

		print("[Boss] SOVEREIGN RUPTURE IMPACT!")

	if state_timer <= 0.0:
		finish_attack()


# ==================================================
# CAMERA SHAKE
# ==================================================

func start_screen_shake(
	intensity: float,
	duration: float
) -> void:
	var camera := get_viewport().get_camera_2d()

	if not is_instance_valid(camera):
		push_warning("[Boss] Active Camera2D not found for screen shake.")
		return

	if screen_shake_tween and screen_shake_tween.is_running():
		screen_shake_tween.kill()

		if is_instance_valid(shake_camera):
			shake_camera.offset = camera_original_offset

	shake_camera = camera
	camera_original_offset = camera.offset

	screen_shake_tween = create_tween()

	var steps := 12
	var step_duration := duration / float(steps)

	for i in range(steps):
		var strength := intensity * (
			1.0 - float(i) / float(steps)
		)

		var random_offset := Vector2(
			randf_range(-strength, strength),
			randf_range(-strength, strength)
		)

		screen_shake_tween.tween_property(
			camera,
			"offset",
			camera_original_offset + random_offset,
			step_duration
		)

	screen_shake_tween.tween_property(
		camera,
		"offset",
		camera_original_offset,
		0.08
	)


func stop_screen_shake() -> void:
	if screen_shake_tween and screen_shake_tween.is_running():
		screen_shake_tween.kill()

	if is_instance_valid(shake_camera):
		shake_camera.offset = camera_original_offset

	shake_camera = null


# ==================================================
# ATTACK DAMAGE
# ==================================================

func get_attack_damage(base_damage: int) -> int:
	if phase_two:
		return base_damage + 1

	return base_damage


func damage_player(
	damage: int,
	attack_name: StringName,
	ignore_invulnerability: bool = false
) -> bool:
	if not is_instance_valid(player):
		print("[Boss] Damage failed: Player not found.")
		return false

	if not player.has_method("take_damage"):
		push_warning("[Boss] Player.take_damage() not found.")
		return false

	var shield_active := false
	var before_health := -1

	if _object_has_property(player, "is_shield_active"):
		shield_active = bool(player.get("is_shield_active"))

	# Bubble Shield tetap menjadi pengecualian Rupture.
	if shield_active:
		print(
			"[Boss] ",
			attack_name,
			" blocked by Bubble Shield."
		)
		return false

	if _object_has_property(player, "health"):
		before_health = int(player.get("health"))

	# Rupture mengabaikan invulnerability normal.
	# take_damage() akan memberikan invulnerability baru sesudah hit.
	if (
		ignore_invulnerability
		and _object_has_property(player, "invulnerability_timer")
	):
		player.set("invulnerability_timer", 0.0)

	player.call(
		"take_damage",
		damage,
		self
	)

	if (
		before_health >= 0
		and _object_has_property(player, "health")
	):
		var after_health := int(player.get("health"))

		if after_health < before_health:
			var actual_damage := before_health - after_health

			player_hit.emit(
				player,
				actual_damage,
				attack_name
			)

			print(
				"[Boss] ",
				attack_name,
				" successfully damaged Aero: ",
				actual_damage
			)

			return true

		print(
			"[Boss] ",
			attack_name,
			" did not reduce Player health."
		)

		return false

	player_hit.emit(
		player,
		damage,
		attack_name
	)

	return true


# ==================================================
# FINISH ATTACK / RECOVERY
# ==================================================

func finish_attack() -> void:
	if is_defeated or is_trapped:
		return

	state = BossState.RECOVERY

	recovery_timer = (
		phase_two_recovery_duration
		if phase_two
		else recovery_duration
	)

	velocity.x = 0.0

	animated_sprite.speed_scale = 1.0
	animated_sprite.modulate = get_visual_tint()

	animated_sprite.scale = get_boss_visual_scale()
	animated_sprite.position = base_sprite_position

	play_animation("idle")

	print("[Boss] Recovery: ", recovery_timer, " seconds.")


func update_recovery(delta: float) -> void:
	recovery_timer = maxf(
		recovery_timer - delta,
		0.0
	)

	velocity.x = move_toward(
		velocity.x,
		0.0,
		1200.0 * delta
	)

	play_animation("idle")

	if recovery_timer > 0.0:
		return

	# Prioritaskan Rupture yang menunggu.
	if pending_ruptures > 0:
		start_sovereign_rupture()
		return

	state = BossState.IDLE

	print("[Boss] Recovery finished.")


# ==================================================
# HURT
# ==================================================

func play_hurt_feedback() -> void:
	if not is_instance_valid(animated_sprite):
		return

	if hurt_flash_tween and hurt_flash_tween.is_running():
		hurt_flash_tween.kill()

	animated_sprite.modulate = Color(
		1.7,
		0.08,
		0.08,
		1.0
	)

	hurt_flash_tween = create_tween()

	hurt_flash_tween.tween_property(
		animated_sprite,
		"modulate",
		get_visual_tint(),
		0.17
	)


func update_hurt(delta: float) -> void:
	state_timer -= delta

	velocity.x = move_toward(
		velocity.x,
		0.0,
		600.0 * delta
	)

	if state_timer <= 0.0:
		state = BossState.IDLE

		animated_sprite.modulate = get_visual_tint()

		play_animation("idle")


# ==================================================
# BUBBLE DAMAGE
# ==================================================

func apply_bubble_damage(damage: int = 1) -> bool:
	if (
		state == BossState.DORMANT
		or state == BossState.AWAKENING
		or state == BossState.DEAD
		or state == BossState.BLINK
	):
		return false

	if is_defeated or is_trapped:
		return false

	if damage <= 0:
		return false

	health = maxi(
		health - damage,
		0
	)

	health_changed.emit(
		health,
		max_health
	)

	update_boss_health_ui()
	play_hurt_feedback()

	print(
		"[Boss] Bubble hit! HP: ",
		health,
		"/",
		max_health
	)

	# Kalau sudah kalah, langsung masuk bubble capture.
	if health <= 0:
		_begin_final_bubble_capture()
		return true

	# Catat setiap threshold 30, 20, dan 10.
	queue_rupture_thresholds()

	# Phase 2 aktif saat HP mencapai 20.
	check_phase_two()

	# Damage biasa tidak membatalkan serangan yang sedang berlangsung.
	if (
		state == BossState.IDLE
		or state == BossState.CHASE
		or state == BossState.RECOVERY
		or state == BossState.HURT
	):
		state = BossState.HURT
		state_timer = hurt_duration

		animated_sprite.speed_scale = 1.0
		play_animation("hurt")

	return false


# ==================================================
# PHASE TWO
# ==================================================

func check_phase_two() -> void:
	if phase_two:
		return

	if float(health) / float(max_health) <= 0.5:
		enter_phase_two()


func enter_phase_two() -> void:
	if phase_two:
		return

	phase_two = true

	phase_two_started.emit()

	print("===================================")
	print("[Boss] CRIMSON AWAKENING!")
	print("[Boss] PHASE TWO ACTIVATED!")
	print("===================================")

	if hurt_flash_tween and hurt_flash_tween.is_running():
		hurt_flash_tween.kill()

	if phase_transition_tween and phase_transition_tween.is_running():
		phase_transition_tween.kill()

	phase_transition_tween = create_tween()
	phase_transition_tween.set_parallel(true)

	phase_transition_tween.tween_property(
		animated_sprite,
		"scale",
		base_sprite_scale * 1.12,
		0.35
	).set_trans(
		Tween.TRANS_BACK
	).set_ease(
		Tween.EASE_OUT
	)

	phase_transition_tween.tween_property(
		animated_sprite,
		"modulate",
		Color(1.20, 0.72, 1.30, 1.0),
		0.35
	)

	animated_sprite.position = base_sprite_position + Vector2(0, -3.0)

	if is_instance_valid(phase_aura):
		phase_aura.visible = true
		phase_aura.scale = Vector2(2.6, 1.75)
		phase_aura.modulate = Color(1.15, 0.82, 1.25, 0.55)

	if is_instance_valid(boss_hp_fill_style):
		boss_hp_fill_style.bg_color = Color(1.0, 0.015, 0.30, 1.0)

	if is_instance_valid(boss_panel_style):
		boss_panel_style.border_color = Color(1.0, 0.08, 0.28, 1.0)

	if is_instance_valid(boss_phase_label):
		boss_phase_label.text = "PHASE II"

		boss_phase_label.add_theme_color_override(
			"font_color",
			Color(1.0, 0.25, 0.38, 1.0)
		)

	update_boss_health_ui()

	print("[Boss] Crimson Sovereign has awakened!")


func get_visual_tint() -> Color:
	if phase_two:
		return Color(1.12, 0.78, 1.18, 1.0)

	return Color.WHITE


# ==================================================
# FINAL BUBBLE CAPTURE
# ==================================================

func _begin_final_bubble_capture() -> void:
	if is_trapped or is_defeated:
		return

	is_trapped = true
	state = BossState.DEAD

	velocity = Vector2.ZERO

	set_physics_process(false)
	stop_screen_shake()

	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)

	if is_instance_valid(boss_panel):
		boss_panel.hide()

	if hurt_flash_tween and hurt_flash_tween.is_running():
		hurt_flash_tween.kill()

	if phase_transition_tween and phase_transition_tween.is_running():
		phase_transition_tween.kill()

	if capture_tween and capture_tween.is_running():
		capture_tween.kill()

	if is_instance_valid(phase_aura):
		phase_aura.visible = false

	if is_instance_valid(animated_sprite):
		capture_tween = create_tween()
		capture_tween.set_parallel(true)
		capture_tween.set_trans(Tween.TRANS_BACK)
		capture_tween.set_ease(Tween.EASE_OUT)

		capture_tween.tween_property(
			animated_sprite,
			"modulate",
			Color(0.4, 1.0, 1.0, 1.0),
			0.15
		)

		capture_tween.tween_property(
			animated_sprite,
			"scale",
			base_sprite_scale * 1.10,
			0.15
		)

	print("[Boss] Final bubble hit! Crimson Sovereign captured.")


# ==================================================
# BOSS DEFEAT
# ==================================================

func defeat_enemy() -> void:
	if is_defeated:
		return

	is_defeated = true
	is_trapped = true

	state = BossState.DEAD

	health = 0
	velocity = Vector2.ZERO

	set_physics_process(false)
	stop_screen_shake()

	if is_instance_valid(boss_ui_canvas):
		boss_ui_canvas.hide()

	if is_instance_valid(boss_panel):
		boss_panel.hide()

	if hurt_flash_tween and hurt_flash_tween.is_running():
		hurt_flash_tween.kill()

	if phase_transition_tween and phase_transition_tween.is_running():
		phase_transition_tween.kill()

	if capture_tween and capture_tween.is_running():
		capture_tween.kill()

	if is_instance_valid(phase_aura):
		phase_aura.visible = false

	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)

	animated_sprite.scale = base_sprite_scale
	animated_sprite.position = base_sprite_position
	animated_sprite.modulate = Color.WHITE
	animated_sprite.speed_scale = 1.0

	health_changed.emit(health, max_health)
	update_boss_health_ui(false)

	play_animation("death")

	boss_defeated.emit()

	print("===================================")
	print("[Boss] CRIMSON SOVEREIGN DEFEATED!")
	print("===================================")

	remove_after_death()


func remove_after_death() -> void:
	if (
		animated_sprite.sprite_frames != null
		and animated_sprite.sprite_frames.has_animation("death")
		and animated_sprite.sprite_frames.get_frame_count("death") > 0
	):
		if animated_sprite.animation != "death":
			animated_sprite.play("death")

		if animated_sprite.is_playing():
			await animated_sprite.animation_finished
	else:
		await get_tree().create_timer(1.0).timeout

	if is_instance_valid(self):
		queue_free()


# ==================================================
# PLAY ANIMATION
# ==================================================

func play_animation(animation_name: StringName) -> void:
	if animated_sprite.sprite_frames == null:
		return

	if not animated_sprite.sprite_frames.has_animation(animation_name):
		return

	if animated_sprite.animation == animation_name:
		return

	animated_sprite.play(animation_name)
