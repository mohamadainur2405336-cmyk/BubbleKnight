
extends CharacterBody2D

# ==================================================
# VIOLET CRYSTAL WRAITH
# HORIZONTAL MOVEMENT + LIMITED RANGED ATTACK
# BUBBLE DAMAGE + HEALTH BAR
# Godot 4.7.2
# ==================================================

signal health_changed(current_health: int, maximum_health: int)

# --------------------------------------------------
# HEALTH
# --------------------------------------------------

@export_range(1, 999, 1)
var max_health: int = 3

@export_range(40.0, 180.0, 1.0)
var health_bar_width: float = 48.0

var health: int = 3
var health_bar: ProgressBar
var health_fill_style: StyleBoxFlat

# --------------------------------------------------
# HORIZONTAL MOVEMENT
# --------------------------------------------------

@export_group("Movement")
@export_range(20.0, 200.0, 5.0)
var patrol_speed: float = 38.0

@export_range(30.0, 180.0, 5.0)
var chase_speed: float = 72.0

@export_range(40.0, 300.0, 5.0)
var patrol_distance: float = 125.0

@export_range(100.0, 500.0, 10.0)
var detection_range: float = 350.0

@export_range(80.0, 300.0, 10.0)
var preferred_distance: float = 175.0

@export_range(100.0, 350.0, 10.0)
var attack_range: float = 250.0

@export_range(40.0, 160.0, 5.0)
var minimum_attack_distance: float = 105.0

@export_range(40.0, 180.0, 10.0)
var attack_vertical_range: float = 115.0

const ACCELERATION: float = 360.0

# Posisi Y dikunci sesuai posisi awal Wraith.
var fixed_y: float = 0.0
var home_x: float = 0.0
var left_limit: float = 0.0
var right_limit: float = 0.0

var patrol_direction: int = 1
var facing_direction: int = 1

# --------------------------------------------------
# ATTACK
# --------------------------------------------------

@export_group("Ranged Attack")

@export_range(0.5, 6.0, 0.1)
var attack_cooldown: float = 2.6

@export_range(0.05, 1.0, 0.05)
var projectile_release_delay: float = 0.35

@export_range(100.0, 450.0, 10.0)
var projectile_max_distance: float = 285.0

@export var projectile_damage: int = 1
@export var projectile_speed: float = 320.0
@export var projectile_scene: PackedScene

var attack_timer: float = 0.0
var attack_elapsed: float = 0.0
var is_playing_attack: bool = false
var projectile_spawned: bool = false

# --------------------------------------------------
# SPRITESHEET
# --------------------------------------------------

const SPRITESHEET_PATH := "res://assets/enemies/violet_crystal_wraith_spritesheet.png"

const SHEET_COLUMNS: int = 6
const SHEET_ROWS: int = 5
const FRAMES_PER_ANIMATION: int = 6

@export_group("Visual")

@export_range(0.15, 0.60, 0.01)
var enemy_visual_scale: float = 0.30

@export_range(-20.0, 20.0, 0.5)
var visual_vertical_adjustment: float = 0.0

var source_frame_height: float = 205.0
var original_visual_scale: Vector2 = Vector2.ONE

# --------------------------------------------------
# STATE
# --------------------------------------------------

var is_trapped: bool = false
var is_defeated: bool = false
var is_playing_hurt: bool = false
var hurt_timer: float = 0.0

var player_node: Node2D = null
var player_collision_exception: PhysicsBody2D = null

var animated_sprite: AnimatedSprite2D = null
var collision_shape: CollisionShape2D = null

var hit_tween: Tween
var visual_tween: Tween

const CAPTURE_COLOR := Color(0.4, 1.0, 1.0, 1.0)
const HURT_COLOR := Color(2.0, 0.15, 1.0, 1.0)


# ==================================================
# READY
# ==================================================

func _ready() -> void:

	add_to_group("mobs")

	home_x = global_position.x
	fixed_y = global_position.y

	left_limit = home_x - patrol_distance
	right_limit = home_x + patrol_distance

	max_health = maxi(max_health, 1)
	health = max_health

	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	collision_layer = 1
	collision_mask = 1

	animated_sprite = get_node_or_null(
		"AnimatedSprite2D"
	) as AnimatedSprite2D

	collision_shape = get_node_or_null(
		"CollisionShape2D"
	) as CollisionShape2D

	if animated_sprite == null:

		push_error("[Violet Wraith] AnimatedSprite2D tidak ditemukan.")

		set_physics_process(false)
		return

	if collision_shape == null:

		push_error("[Violet Wraith] CollisionShape2D tidak ditemukan.")

		set_physics_process(false)
		return

	_setup_visual()
	_create_health_bar()
	_find_player()

	print("[Violet Wraith] Initialized.")
	print("[Violet Wraith] Patrol limits: ", left_limit, " to ", right_limit)


# ==================================================
# SETUP VISUAL / SPRITESHEET
# ==================================================

func _setup_visual() -> void:

	var texture := load(SPRITESHEET_PATH) as Texture2D

	if texture == null:

		push_error(
			"Spritesheet Violet Wraith tidak ditemukan: "
			+ SPRITESHEET_PATH
		)

		set_physics_process(false)
		return

	if texture.get_width() % SHEET_COLUMNS != 0:

		push_error(
			"Lebar spritesheet Violet Wraith tidak sesuai grid 6 kolom."
		)

		set_physics_process(false)
		return

	if texture.get_height() < SHEET_ROWS:

		push_error(
			"Tinggi spritesheet Violet Wraith tidak sesuai."
		)

		set_physics_process(false)
		return

	source_frame_height = (
		float(texture.get_height()) / float(SHEET_ROWS)
	)

	animated_sprite.centered = true

	animated_sprite.scale = (
		Vector2.ONE * enemy_visual_scale
	)

	animated_sprite.position = Vector2(
		0.0,
		visual_vertical_adjustment
	)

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

	original_visual_scale = animated_sprite.scale

	animated_sprite.play("idle")

	print("[Violet Wraith] SpriteFrames loaded: 6 columns x 5 rows.")


func _build_sprite_frames(texture: Texture2D) -> SpriteFrames:

	var frames := SpriteFrames.new()

	var frame_width: int = (
		texture.get_width() / SHEET_COLUMNS
	)

	var animation_names: Array[String] = [
		"idle",
		"fly",
		"attack",
		"hurt",
		"death"
	]

	var animation_rows: Dictionary = {
		"idle": 0,
		"fly": 1,
		"attack": 2,
		"hurt": 3,
		"death": 4
	}

	var animation_speeds: Dictionary = {
		"idle": 5.0,
		"fly": 7.0,
		"attack": 9.0,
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
			or animation_name == "fly"
		)

		var row: int = int(
			animation_rows[animation_name]
		)

		var row_y_start: int = int(round(
			float(row * texture.get_height())
			/ float(SHEET_ROWS)
		))

		var row_y_end: int = int(round(
			float((row + 1) * texture.get_height())
			/ float(SHEET_ROWS)
		))

		var frame_height: int = (
			row_y_end - row_y_start
		)

		for column in range(FRAMES_PER_ANIMATION):

			var atlas_frame := AtlasTexture.new()

			atlas_frame.atlas = texture

			atlas_frame.region = Rect2(
				column * frame_width,
				row_y_start,
				frame_width,
				frame_height
			)

			frames.add_frame(
				animation_name,
				atlas_frame
			)

	return frames


# ==================================================
# HEALTH BAR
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
		-48.0
	)

	health_bar.z_index = 20

	health_bar.mouse_filter = (
		Control.MOUSE_FILTER_IGNORE
	)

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
		0.62,
		0.12,
		0.95,
		1.0
	)

	health_fill_style.set_corner_radius_all(3)

	health_bar.add_theme_stylebox_override(
		"fill",
		health_fill_style
	)

	add_child(health_bar)


func _update_health_bar() -> void:

	if not is_instance_valid(health_bar):
		return

	health_bar.max_value = max_health
	health_bar.value = health

	var ratio := float(health) / float(max_health)

	if ratio > 0.67:

		health_fill_style.bg_color = Color(
			0.45,
			0.85,
			0.35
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
			0.25,
			0.35
		)


# ==================================================
# FIND PLAYER
# ==================================================

func _find_player() -> void:

	var found := get_tree().get_first_node_in_group(
		"player"
	)

	if found is Node2D:

		player_node = found as Node2D

		if player_node is PhysicsBody2D:

			var body := player_node as PhysicsBody2D

			if player_collision_exception != body:

				if is_instance_valid(player_collision_exception):
					remove_collision_exception_with(
						player_collision_exception
					)

				add_collision_exception_with(body)

				player_collision_exception = body


# ==================================================
# PHYSICS - HORIZONTAL ONLY
# ==================================================

func _physics_process(delta: float) -> void:

	if is_trapped or is_defeated:
		return

	# Kunci posisi vertikal: Wraith tidak mengejar Aero ke atas/bawah.
	global_position.y = fixed_y
	velocity.y = 0.0

	if attack_timer > 0.0:

		attack_timer = maxf(
			attack_timer - delta,
			0.0
		)

	if is_playing_hurt:

		_update_hurt_timer(delta)

		velocity.x = move_toward(
			velocity.x,
			0.0,
			ACCELERATION * delta
		)

		move_and_slide()

		global_position.y = fixed_y
		return

	if is_playing_attack:

		_update_attack(delta)

	else:

		if not is_instance_valid(player_node):
			_find_player()

		if is_instance_valid(player_node):
			_update_player_detection(delta)
		else:
			_patrol(delta)

	move_and_slide()

	global_position.x = clampf(
		global_position.x,
		left_limit,
		right_limit
	)

	# Kunci ulang Y setelah collision processing.
	global_position.y = fixed_y
	velocity.y = 0.0

	_update_animation_state()

	if is_instance_valid(animated_sprite):
		animated_sprite.flip_h = facing_direction < 0


# ==================================================
# PLAYER DETECTION / LIMITED CHASE
# ==================================================

func _update_player_detection(delta: float) -> void:

	var difference := (
		player_node.global_position - global_position
	)

	var distance_x := absf(difference.x)
	var distance_y := absf(difference.y)

	if difference.x != 0.0:

		facing_direction = (
			1 if difference.x > 0.0
			else -1
		)

	# Jika Aero terlalu jauh atau terlalu tinggi/rendah,
	# Wraith tidak akan mengejar vertikal. Ia kembali patrol.
	if (
		distance_x > detection_range
		or distance_y > attack_vertical_range
	):

		_patrol(delta)
		return

	# Menembak hanya saat Aero masuk jangkauan serangan.
	if (
		distance_x <= attack_range
		and distance_x >= minimum_attack_distance
		and attack_timer <= 0.0
	):

		_start_attack()
		return

	# Jaga jarak horizontal dari Aero.
	var target_x := (
		player_node.global_position.x
		- float(facing_direction) * preferred_distance
	)

	target_x = clampf(
		target_x,
		left_limit,
		right_limit
	)

	var difference_to_target := target_x - global_position.x

	if absf(difference_to_target) <= 12.0:

		velocity.x = move_toward(
			velocity.x,
			0.0,
			ACCELERATION * delta
		)

	else:

		velocity.x = move_toward(
			velocity.x,
			signf(difference_to_target) * chase_speed,
			ACCELERATION * delta
		)

	# Batas gerak selalu mengikuti area patroli awal.
	if global_position.x <= left_limit and velocity.x < 0.0:
		velocity.x = 0.0

	elif global_position.x >= right_limit and velocity.x > 0.0:
		velocity.x = 0.0


# ==================================================
# PATROL - LIMITED HORIZONTAL RANGE
# ==================================================

func _patrol(delta: float) -> void:

	if global_position.x >= right_limit:
		patrol_direction = -1

	elif global_position.x <= left_limit:
		patrol_direction = 1

	facing_direction = patrol_direction

	velocity.x = move_toward(
		velocity.x,
		float(patrol_direction) * patrol_speed,
		ACCELERATION * delta
	)

	if global_position.x < left_limit:
		global_position.x = left_limit

	elif global_position.x > right_limit:
		global_position.x = right_limit


# ==================================================
# RANGED ATTACK
# ==================================================

func _start_attack() -> void:

	if is_playing_attack or is_playing_hurt or attack_timer > 0.0:
		return

	if not is_instance_valid(player_node):
		return

	is_playing_attack = true
	attack_elapsed = 0.0
	projectile_spawned = false

	attack_timer = attack_cooldown

	velocity.x = 0.0

	facing_direction = (
		1 if player_node.global_position.x >= global_position.x
		else -1
	)

	_play_animation("attack", true)

	print("[Violet Wraith] Preparing ranged attack.")


func _update_attack(delta: float) -> void:

	attack_elapsed += delta

	velocity.x = move_toward(
		velocity.x,
		0.0,
		ACCELERATION * delta
	)

	if (
		not projectile_spawned
		and attack_elapsed >= projectile_release_delay
	):

		projectile_spawned = true
		_spawn_projectile()

	var attack_duration := (
		_get_animation_duration("attack") + 0.12
	)

	if attack_elapsed >= attack_duration:

		is_playing_attack = false
		attack_elapsed = 0.0

		_update_animation_state()


func _spawn_projectile() -> void:

	if not is_instance_valid(player_node):
		return

	if projectile_scene == null:

		push_warning(
			"[Violet Wraith] Projectile Scene belum diatur pada Inspector."
		)

		return

	var projectile := projectile_scene.instantiate()

	if projectile == null:
		return

	var origin := global_position + Vector2(
		float(facing_direction) * 32.0,
		0.0
	)

	var direction := (
		player_node.global_position - origin
	).normalized()

	if projectile.has_method("setup"):

		projectile.call(
			"setup",
			direction,
			self,
			projectile_max_distance,
			projectile_speed,
			projectile_damage
		)

	var scene := get_tree().current_scene

	if scene == null:

		projectile.queue_free()
		return

	scene.add_child(projectile)

	if projectile is Node2D:

		(projectile as Node2D).global_position = origin

	print(
		"[Violet Wraith] Projectile launched. Max distance: ",
		projectile_max_distance
	)


# ==================================================
# ANIMATION HELPERS
# ==================================================

func _get_animation_duration(animation_name: StringName) -> float:

	if not is_instance_valid(animated_sprite):
		return 0.7

	var frames := animated_sprite.sprite_frames

	if frames == null or not frames.has_animation(animation_name):
		return 0.7

	var count := frames.get_frame_count(animation_name)
	var fps := frames.get_animation_speed(animation_name)

	if fps <= 0.0:
		return 0.7

	return float(count) / fps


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

	if is_trapped or is_defeated:
		return

	if is_playing_attack or is_playing_hurt:
		return

	if not is_instance_valid(animated_sprite):
		return

	if absf(velocity.x) > 5.0:
		_play_animation("fly")
	else:
		_play_animation("idle")


func _on_animation_finished() -> void:

	if not is_instance_valid(animated_sprite):
		return

	match String(animated_sprite.animation):

		"hurt":

			is_playing_hurt = false
			hurt_timer = 0.0

			_update_animation_state()

		"death":

			queue_free()


# ==================================================
# HURT
# ==================================================

func _update_hurt_timer(delta: float) -> void:

	hurt_timer = maxf(
		hurt_timer - delta,
		0.0
	)

	if hurt_timer <= 0.0:

		is_playing_hurt = false

		_update_animation_state()


func _play_hurt_feedback() -> void:

	is_playing_attack = false
	attack_elapsed = 0.0
	projectile_spawned = true

	is_playing_hurt = _play_animation(
		"hurt",
		true
	)

	hurt_timer = (
		_get_animation_duration("hurt") + 0.15
	)

	if hit_tween and hit_tween.is_running():
		hit_tween.kill()

	animated_sprite.modulate = Color.WHITE

	hit_tween = create_tween()

	hit_tween.tween_property(
		animated_sprite,
		"modulate",
		HURT_COLOR,
		0.05
	)

	hit_tween.tween_property(
		animated_sprite,
		"modulate",
		Color.WHITE,
		0.18
	)


# ==================================================
# BUBBLE DAMAGE
# ==================================================

func apply_bubble_damage(damage: int = 1) -> bool:

	if is_trapped or is_defeated or health <= 0:
		return false

	health = maxi(
		health - maxi(damage, 1),
		0
	)

	_update_health_bar()

	health_changed.emit(
		health,
		max_health
	)

	print(
		"[Violet Wraith] HP: ",
		health,
		"/",
		max_health
	)

	if health > 0:

		_play_hurt_feedback()
		return false

	_begin_final_bubble_capture()
	return true


func trap_by_bubble() -> bool:

	return apply_bubble_damage(1)


# ==================================================
# FINAL BUBBLE CAPTURE
# ==================================================

func _begin_final_bubble_capture() -> void:

	is_trapped = true
	is_playing_attack = false
	is_playing_hurt = false

	velocity = Vector2.ZERO

	set_physics_process(false)

	if collision_shape:
		collision_shape.set_deferred("disabled", true)

	if health_bar:
		health_bar.hide()

	if hit_tween and hit_tween.is_running():
		hit_tween.kill()

	if visual_tween and visual_tween.is_running():
		visual_tween.kill()

	animated_sprite.modulate = Color.WHITE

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

	print("[Violet Wraith] Captured by final bubble!")


# ==================================================
# DEFEAT
# ==================================================

func defeat_enemy() -> void:

	if is_defeated:
		return

	is_defeated = true
	is_trapped = true

	is_playing_attack = false
	is_playing_hurt = false

	velocity = Vector2.ZERO

	set_physics_process(false)

	if collision_shape:
		collision_shape.set_deferred("disabled", true)

	if health_bar:
		health_bar.hide()

	if hit_tween and hit_tween.is_running():
		hit_tween.kill()

	if visual_tween and visual_tween.is_running():
		visual_tween.kill()

	animated_sprite.modulate = Color.WHITE
	animated_sprite.scale = original_visual_scale
	animated_sprite.speed_scale = 1.0

	_play_animation("death", true)

	print("[Violet Wraith] Defeated!")


# ==================================================
# CLEANUP
# ==================================================

func _exit_tree() -> void:

	if hit_tween and hit_tween.is_running():
		hit_tween.kill()

	if visual_tween and visual_tween.is_running():
		visual_tween.kill()
