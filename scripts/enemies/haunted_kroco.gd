
extends CharacterBody2D

# ==================================================
# HAUNTED KROCO
# Godot 4.7.2
# ==================================================

signal health_changed(current_health: int, maximum_health: int)

# --------------------------------------------------
# HEALTH
# --------------------------------------------------

@export_range(1, 999, 1)
var max_health: int = 3

@export_range(40.0, 180.0, 1.0)
var health_bar_width: float = 40.0

var health: int = 3
var health_bar: ProgressBar
var health_fill_style: StyleBoxFlat

# --------------------------------------------------
# PATROL
# --------------------------------------------------

const PATROL_SPEED: float = 35.0
const CHASE_SPEED: float = 58.0
const ACCELERATION: float = 350.0

@export_range(10.0, 300.0, 5.0)
var patrol_distance: float = 100.0

const DETECTION_RANGE: float = 260.0
const ATTACK_RANGE: float = 48.0
const ATTACK_HEIGHT: float = 55.0

# --------------------------------------------------
# COMBAT
# --------------------------------------------------

const ATTACK_DAMAGE: int = 1
const ATTACK_COOLDOWN: float = 1.25

const CAPTURE_COLOR := Color(0.4, 1.0, 1.0, 1.0)
const HURT_COLOR := Color(2.0, 0.06, 0.08, 1.0)

# --------------------------------------------------
# SPRITESHEET
# --------------------------------------------------

const SPRITESHEET_PATH := "res://assets/enemies/haunted_kroco_spritesheet.png"

const FRAME_WIDTH: float = 250.8
const FRAME_HEIGHT: float = 250.8
const FRAMES_PER_ANIMATION: int = 5

const ENEMY_SCALE := Vector2(0.22, 0.22)
const ENEMY_OFFSET := Vector2(0, -8)

# --------------------------------------------------
# STATE
# --------------------------------------------------

var is_trapped: bool = false
var is_defeated: bool = false

var is_playing_attack: bool = false
var is_playing_hurt: bool = false

# Timer pengaman animasi.
var attack_animation_timer: float = 0.0
var hurt_animation_timer: float = 0.0

const ATTACK_ANIMATION_FAILSAFE: float = 0.70
const HURT_ANIMATION_FAILSAFE: float = 0.80

var patrol_direction: int = 1
var blocked_chase_direction: int = 0

var home_x: float = 0.0
var attack_timer: float = 0.0

var gravity: float = float(
	ProjectSettings.get_setting(
        "physics/2d/default_gravity"
	)
)

var player_node: Node2D = null
var animated_sprite: AnimatedSprite2D = null
var ground_check: RayCast2D = null

var original_visual_scale := Vector2.ONE

var visual_tween: Tween
var hit_tween: Tween

# --------------------------------------------------
# NODE REFERENCES
# --------------------------------------------------

@onready var collision_shape: CollisionShape2D = (
	get_node_or_null("CollisionShape2D") as CollisionShape2D
)

@onready var visual_node: Node2D = (
	get_node_or_null("Visual") as Node2D
)

@onready var eyes_node: Polygon2D = (
	get_node_or_null("Visual/Eyes") as Polygon2D
)


# ==================================================
# READY
# ==================================================

func _ready() -> void:

	home_x = global_position.x

	max_health = maxi(max_health, 1)
	health = max_health

	_setup_visual()
	_setup_ground_check()
	_create_health_bar()
	_find_player()
	_update_health_bar()

	print(
		"HauntedKroco muncul! HP: ",
		health,
		"/",
		max_health
	)


# ==================================================
# SETUP VISUAL
# ==================================================

func _setup_visual() -> void:

	var texture := load(
		SPRITESHEET_PATH
	) as Texture2D

	if texture == null:

		push_error(
            "Spritesheet HauntedKroco tidak ditemukan: "
			+ SPRITESHEET_PATH
		)

		_setup_legacy_visual()
		return

	if (
		texture.get_width() < FRAME_WIDTH * FRAMES_PER_ANIMATION
		or texture.get_height() < FRAME_HEIGHT * 5
	):

		push_error(
            "Ukuran spritesheet HauntedKroco tidak sesuai!"
		)

		_setup_legacy_visual()
		return

	animated_sprite = get_node_or_null(
        "AnimatedSprite2D"
	) as AnimatedSprite2D

	if animated_sprite == null:

		animated_sprite = AnimatedSprite2D.new()
		animated_sprite.name = "AnimatedSprite2D"
		add_child(animated_sprite)

	animated_sprite.position = ENEMY_OFFSET
	animated_sprite.scale = ENEMY_SCALE
	animated_sprite.centered = true

	animated_sprite.texture_filter = (
		CanvasItem.TEXTURE_FILTER_LINEAR
	)

	animated_sprite.sprite_frames = _build_sprite_frames(
		texture
	)

	if not animated_sprite.animation_finished.is_connected(
		_on_animation_finished
	):

		animated_sprite.animation_finished.connect(
			_on_animation_finished
		)

	if visual_node:
		visual_node.hide()

	original_visual_scale = animated_sprite.scale

	animated_sprite.play("idle")


# ==================================================
# BUILD ANIMATIONS
# ==================================================

func _build_sprite_frames(
	texture: Texture2D
) -> SpriteFrames:

	var frames := SpriteFrames.new()

	var animation_names: Array[String] = [
		"idle",
		"walk",
		"attack",
		"hurt",
        "death"
	]

	var animation_rows: Dictionary = {
		"idle": 0,
		"walk": 1,
		"attack": 2,
		"hurt": 3,
		"death": 4
	}

	var animation_speeds: Dictionary = {
		"idle": 5.0,
		"walk": 8.0,
		"attack": 8.0,
		"hurt": 8.0,
		"death": 7.0
	}

	for animation_name in animation_names:

		frames.add_animation(animation_name)

		frames.set_animation_speed(
			animation_name,
			float(animation_speeds[animation_name])
		)

		frames.set_animation_loop(
			animation_name,
			animation_name == "idle"
			or animation_name == "walk"
		)

		var row: int = int(
			animation_rows[animation_name]
		)

		for column in range(FRAMES_PER_ANIMATION):

			var atlas_frame := AtlasTexture.new()

			atlas_frame.atlas = texture

			atlas_frame.region = Rect2(
				column * FRAME_WIDTH,
				row * FRAME_HEIGHT,
				FRAME_WIDTH,
				FRAME_HEIGHT
			)

			frames.add_frame(
				animation_name,
				atlas_frame
			)

	return frames


# ==================================================
# LEGACY VISUAL
# ==================================================

func _setup_legacy_visual() -> void:

	if visual_node == null:
		return

	var body := visual_node as Polygon2D

	if body == null:
		return

	body.visible = true
	body.color = Color(0.38, 0.12, 0.58, 1.0)

	if body.polygon.is_empty():

		body.polygon = PackedVector2Array([
			Vector2(-18, 4),
			Vector2(-15, -7),
			Vector2(-9, -12),
			Vector2(-3, -10),
			Vector2(3, -15),
			Vector2(10, -11),
			Vector2(16, -6),
			Vector2(19, 3),
			Vector2(14, 10),
			Vector2(7, 14),
			Vector2(-4, 13),
			Vector2(-13, 10)
		])

	if eyes_node:

		eyes_node.visible = true
		eyes_node.color = Color(0.1, 1.0, 1.0, 1.0)

	original_visual_scale = visual_node.scale


# ==================================================
# CREATE HEALTH BAR
# ==================================================

func _create_health_bar() -> void:

	health_bar = ProgressBar.new()

	health_bar.name = "HealthBar"
	health_bar.min_value = 0
	health_bar.max_value = max_health
	health_bar.value = health

	health_bar.show_percentage = false

	health_bar.custom_minimum_size = Vector2(
		health_bar_width,
		5
	)

	health_bar.size = Vector2(
		health_bar_width,
		5
	)

	health_bar.position = Vector2(
		-health_bar_width * 0.5,
		-50
	)

	health_bar.z_index = 20
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_bar.focus_mode = Control.FOCUS_NONE

	var background_style := StyleBoxFlat.new()

	background_style.bg_color = Color(
		0.035,
		0.018,
		0.045,
		0.96
	)

	background_style.border_color = Color(
		0.65,
		0.48,
		0.72,
		0.95
	)

	background_style.set_border_width_all(1)
	background_style.set_corner_radius_all(4)

	health_bar.add_theme_stylebox_override(
		"background",
		background_style
	)

	health_fill_style = StyleBoxFlat.new()

	health_fill_style.bg_color = Color(
		0.30,
		0.92,
		0.43
	)

	health_fill_style.set_corner_radius_all(3)

	health_bar.add_theme_stylebox_override(
		"fill",
		health_fill_style
	)

	add_child(health_bar)
	health_bar.show()


# ==================================================
# UPDATE HEALTH BAR
# ==================================================

func _update_health_bar() -> void:

	if not is_instance_valid(health_bar):
		return

	health_bar.max_value = max_health
	health_bar.value = health

	var ratio := (
		float(health) / float(max_health)
	)

	if ratio > 0.67:

		health_fill_style.bg_color = Color(
			0.25,
			0.85,
			0.38
		)

	elif ratio > 0.34:

		health_fill_style.bg_color = Color(
			1.0,
			0.55,
			0.12
		)

	else:

		health_fill_style.bg_color = Color(
			1.0,
			0.82,
			0.18
		)


# ==================================================
# DAMAGE FROM BUBBLE
# ==================================================

func apply_bubble_damage(
	damage: int = 1
) -> bool:

	if is_trapped or is_defeated:
		return false

	if health <= 0:
		return false

	var damage_amount := maxi(damage, 1)

	health = maxi(
		health - damage_amount,
		0
	)

	_update_health_bar()

	health_changed.emit(
		health,
		max_health
	)

	print(
		"HauntedKroco menerima damage! HP: ",
		health,
		"/",
		max_health
	)

	if health > 0:

		_play_hurt_feedback()
		return false

	_begin_final_bubble_capture()

	return true


# ==================================================
# HURT FEEDBACK
# ==================================================

func _play_hurt_feedback() -> void:

	is_playing_attack = false

	is_playing_hurt = _play_animation(
		"hurt",
		true
	)

	attack_animation_timer = 0.0

	hurt_animation_timer = (
		HURT_ANIMATION_FAILSAFE
		if is_playing_hurt
		else 0.0
	)

	var target: CanvasItem = null

	if is_instance_valid(animated_sprite):

		target = animated_sprite

	elif is_instance_valid(visual_node):

		target = visual_node

	if target == null:
		return

	if hit_tween and hit_tween.is_running():
		hit_tween.kill()

	target.modulate = Color.WHITE

	hit_tween = create_tween()

	hit_tween.tween_property(
		target,
		"modulate",
		HURT_COLOR,
		0.045
	)

	hit_tween.tween_property(
		target,
		"modulate",
		Color.WHITE,
		0.18
	)

	if not is_playing_hurt:
		_update_animation_state()


# ==================================================
# FINAL HIT: BUBBLE CAPTURE
# ==================================================

func _begin_final_bubble_capture() -> void:

	is_trapped = true

	is_playing_attack = false
	is_playing_hurt = false

	attack_animation_timer = 0.0
	hurt_animation_timer = 0.0

	velocity = Vector2.ZERO

	set_physics_process(false)

	if collision_shape:

		collision_shape.set_deferred(
			"disabled",
			true
		)

	if health_bar:
		health_bar.hide()

	if hit_tween and hit_tween.is_running():
		hit_tween.kill()

	if is_instance_valid(animated_sprite):

		if visual_tween and visual_tween.is_running():
			visual_tween.kill()

		visual_tween = create_tween()

		visual_tween.set_parallel(true)
		visual_tween.set_trans(Tween.TRANS_BACK)
		visual_tween.set_ease(Tween.EASE_OUT)

		visual_tween.tween_property(
			animated_sprite,
			"modulate",
			CAPTURE_COLOR,
			0.15
		)

		visual_tween.tween_property(
			animated_sprite,
			"scale",
			original_visual_scale * 1.10,
			0.15
		)

	elif visual_node:

		visual_node.modulate = CAPTURE_COLOR

	print("HauntedKroco terkena bubble terakhir dan tertangkap!")


# ==================================================
# BACKWARD COMPATIBILITY
# ==================================================

func trap_by_bubble() -> bool:

	return apply_bubble_damage(1)


# ==================================================
# ANIMATION
# ==================================================

func _play_animation(
	animation_name: String,
	restart: bool = false
) -> bool:

	if not is_instance_valid(animated_sprite):
		return false

	if animated_sprite.sprite_frames == null:
		return false

	if not animated_sprite.sprite_frames.has_animation(
		animation_name
	):
		return false

	if (
		animated_sprite.animation != animation_name
		or restart
		or not animated_sprite.is_playing()
	):

		animated_sprite.play(animation_name)

	return true


func _update_animation_state() -> void:

	if not is_instance_valid(animated_sprite):
		return

	if is_trapped or is_defeated:
		return

	if is_playing_attack or is_playing_hurt:
		return

	if absf(velocity.x) > 6.0:

		_play_animation("walk")

	else:

		_play_animation("idle")

	if absf(velocity.x) > 1.0:

		animated_sprite.flip_h = velocity.x < 0.0


func _on_animation_finished() -> void:

	if not is_instance_valid(animated_sprite):
		return

	var finished_animation := String(
		animated_sprite.animation
	)

	match finished_animation:

		"attack":

			is_playing_attack = false
			attack_animation_timer = 0.0

			_update_animation_state()

		"hurt":

			is_playing_hurt = false
			hurt_animation_timer = 0.0

			_update_animation_state()

		"death":

			queue_free()


# ==================================================
# GROUND CHECK
# ==================================================

func _setup_ground_check() -> void:

	ground_check = RayCast2D.new()

	ground_check.name = "GroundCheck"
	ground_check.enabled = true
	ground_check.exclude_parent = true
	ground_check.collide_with_bodies = true
	ground_check.collide_with_areas = false

	ground_check.collision_mask = collision_mask

	if ground_check.collision_mask == 0:
		ground_check.collision_mask = 1

	add_child(ground_check)


func _get_collision_half_width() -> float:

	if collision_shape == null:
		return 22.0

	var shape := collision_shape.shape

	if shape is RectangleShape2D:

		return (
			shape.size.x
			* 0.5
			* absf(collision_shape.scale.x)
		)

	if shape is CapsuleShape2D:

		return (
			shape.radius
			* absf(collision_shape.scale.x)
		)

	if shape is CircleShape2D:

		return (
			shape.radius
			* absf(collision_shape.scale.x)
		)

	return 22.0


func _get_collision_half_height() -> float:

	if collision_shape == null:
		return 22.0

	var shape := collision_shape.shape

	if shape is RectangleShape2D:

		return (
			shape.size.y
			* 0.5
			* absf(collision_shape.scale.y)
		)

	if shape is CapsuleShape2D:

		return (
			shape.height
			* 0.5
			* absf(collision_shape.scale.y)
		)

	if shape is CircleShape2D:

		return (
			shape.radius
			* absf(collision_shape.scale.y)
		)

	return 22.0


func _has_ground_ahead(direction: int) -> bool:

	if ground_check == null:
		return true

	if direction == 0:
		return true

	var half_width := _get_collision_half_width()
	var half_height := _get_collision_half_height()

	var shape_center := Vector2.ZERO

	if collision_shape:
		shape_center = collision_shape.position

	ground_check.position = Vector2(
		shape_center.x + direction * (half_width + 5.0),
		shape_center.y
	)

	ground_check.target_position = Vector2(
		0,
		half_height + 14.0
	)

	ground_check.force_raycast_update()

	if not ground_check.is_colliding():
		return false

	var collider := ground_check.get_collider()

	if collider is CharacterBody2D:
		return false

	return collider != null


# ==================================================
# FIND PLAYER
# ==================================================

func _find_player() -> void:

	var found_player := get_tree().get_first_node_in_group(
        "player"
	)

	if found_player is Node2D:
		player_node = found_player


# ==================================================
# PHYSICS
# ==================================================

func _physics_process(delta: float) -> void:

	if is_trapped or is_defeated:
		return

	if not is_on_floor():

		velocity.y += gravity * delta

	else:

		if velocity.y > 0.0:
			velocity.y = 0.0

	if not is_instance_valid(player_node):
		_find_player()

	if attack_timer > 0.0:

		attack_timer = maxf(
			attack_timer - delta,
			0.0
		)

	# Failsafe animasi attack.
	if attack_animation_timer > 0.0:

		attack_animation_timer = maxf(
			attack_animation_timer - delta,
			0.0
		)

		if attack_animation_timer <= 0.0:
			is_playing_attack = false

	# Failsafe animasi hurt.
	if hurt_animation_timer > 0.0:

		hurt_animation_timer = maxf(
			hurt_animation_timer - delta,
			0.0
		)

		if hurt_animation_timer <= 0.0:
			is_playing_hurt = false

	if is_instance_valid(player_node):

		_update_player_detection(delta)

	else:

		_patrol(delta)

	move_and_slide()

	_update_animation_state()


# ==================================================
# PLAYER DETECTION
# ==================================================

func _update_player_detection(delta: float) -> void:

	var distance_x := absf(
		player_node.global_position.x
		- global_position.x
	)

	var distance_y := absf(
		player_node.global_position.y
		- global_position.y
	)

	if (
		distance_x > DETECTION_RANGE
		or distance_y > ATTACK_HEIGHT
	):

		blocked_chase_direction = 0
		_patrol(delta)
		return

	var direction := int(signf(
		player_node.global_position.x
		- global_position.x
	))

	if direction == 0:

		velocity.x = move_toward(
			velocity.x,
			0.0,
			ACCELERATION * delta
		)

		_attack_player()
		return

	if blocked_chase_direction != 0:

		if direction == blocked_chase_direction:

			_patrol(delta)
			return

		else:

			blocked_chase_direction = 0

	if distance_x <= ATTACK_RANGE:

		velocity.x = move_toward(
			velocity.x,
			0.0,
			ACCELERATION * delta
		)

		if animated_sprite:
			animated_sprite.flip_h = direction < 0

		_attack_player()
		return

	if is_on_floor() and not _has_ground_ahead(direction):

		blocked_chase_direction = direction
		patrol_direction = -direction

		_patrol(delta)
		return

	velocity.x = direction * CHASE_SPEED


# ==================================================
# PATROL
# ==================================================

func _patrol(delta: float) -> void:

	var left_limit := home_x - patrol_distance
	var right_limit := home_x + patrol_distance

	if global_position.x >= right_limit:

		patrol_direction = -1

	elif global_position.x <= left_limit:

		patrol_direction = 1

	if is_on_floor():

		if not _has_ground_ahead(patrol_direction):
			patrol_direction *= -1

	velocity.x = move_toward(
		velocity.x,
		float(patrol_direction) * PATROL_SPEED,
		ACCELERATION * delta
	)


# ==================================================
# ATTACK PLAYER
# ==================================================

func _attack_player() -> void:

	if attack_timer > 0.0:
		return

	if not is_instance_valid(player_node):
		return

	if not player_node.has_method("take_damage"):
		return

	attack_timer = ATTACK_COOLDOWN

	is_playing_hurt = false
	hurt_animation_timer = 0.0

	is_playing_attack = _play_animation(
		"attack",
		true
	)

	attack_animation_timer = (
		ATTACK_ANIMATION_FAILSAFE
		if is_playing_attack
		else 0.0
	)

	player_node.call(
		"take_damage",
		ATTACK_DAMAGE,
		self
	)

	print("HauntedKroco menyerang Player!")


# ==================================================
# DEFEAT ENEMY
# ==================================================

func defeat_enemy() -> void:

	if is_defeated:
		return

	is_defeated = true
	is_trapped = true

	is_playing_attack = false
	is_playing_hurt = false

	attack_animation_timer = 0.0
	hurt_animation_timer = 0.0

	velocity = Vector2.ZERO

	set_physics_process(false)

	if collision_shape:

		collision_shape.set_deferred(
			"disabled",
			true
		)

	if health_bar:
		health_bar.hide()

	if hit_tween and hit_tween.is_running():
		hit_tween.kill()

	if visual_tween and visual_tween.is_running():
		visual_tween.kill()

	if is_instance_valid(animated_sprite):

		animated_sprite.modulate = Color.WHITE
		animated_sprite.scale = original_visual_scale
		animated_sprite.speed_scale = 1.0

		var played := _play_animation(
			"death",
			true
		)

		if not played:
			queue_free()

	elif visual_node:

		visual_tween = create_tween()

		visual_tween.set_parallel(true)
		visual_tween.set_trans(Tween.TRANS_BACK)
		visual_tween.set_ease(Tween.EASE_IN)

		visual_tween.tween_property(
			visual_node,
			"scale",
			Vector2.ZERO,
			0.25
		)

		visual_tween.tween_property(
			visual_node,
			"modulate:a",
			0.0,
			0.25
		)

		visual_tween.chain().tween_callback(
			Callable(self, "queue_free")
		)

	else:

		queue_free()

	print("HauntedKroco berhasil dikalahkan!")
