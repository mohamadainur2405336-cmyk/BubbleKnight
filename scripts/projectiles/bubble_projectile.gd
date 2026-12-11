
extends Area2D

# ==================================================
# BUBBLE PROJECTILE - DAMAGE SYSTEM
# Godot 4.x
# ==================================================

const LAUNCH_SPEED: float = 460.0
const LAUNCH_ACCELERATION: float = 1500.0

# Jarak tembak dikurangi dari 850 menjadi 520.
const MAX_DISTANCE: float = 520.0

const EMERGE_DURATION: float = 0.30
const EMERGE_DISTANCE: float = 20.0

const INITIAL_SPEED: float = 70.0

const INITIAL_SCALE: float = 0.30
const FINAL_SCALE: float = 0.70
const CAPTURE_SCALE: float = 1.00

# Reward hanya diberikan saat musuh biasa mati.
const ENERGY_REWARD: int = 5
const COIN_REWARD: int = 20


enum ProjectileState {
	EMERGING,
	LAUNCHING,
	IMPACTING,
	CAPTURING
}

var state: int = ProjectileState.EMERGING

var direction: Vector2 = Vector2.RIGHT

var spawn_position: Vector2 = Vector2.ZERO

var shooter: Node2D = null

var trapped_enemy: Node2D = null

var emerge_timer: float = 0.0

var current_speed: float = INITIAL_SPEED

var distance_travelled: float = 0.0

var hit_processed: bool = false


@onready var visual: AnimatedSprite2D = $Visual

@onready var collision_shape: CollisionShape2D = $CollisionShape2D


# ==================================================
# READY
# ==================================================

func _ready() -> void:

	global_position = spawn_position

	monitoring = false

	collision_shape.disabled = true

	if visual.sprite_frames == null:

		push_error(
			"SpriteFrames projectile belum dipasang!"
		)

		return

	if visual.sprite_frames.has_animation(
		"bubble_projectile"
	):

		visual.sprite_frames.set_animation_loop(
			"bubble_projectile",
			true
		)

		visual.sprite_frames.set_animation_speed(
			"bubble_projectile",
			8.0
		)

		visual.play("bubble_projectile")

	visual.scale = Vector2(
		INITIAL_SCALE,
		INITIAL_SCALE
	)

	body_entered.connect(
		_on_body_entered
	)

	area_entered.connect(
		_on_area_entered
	)


# ==================================================
# PHYSICS
# ==================================================

func _physics_process(delta: float) -> void:

	match state:

		ProjectileState.EMERGING:

			handle_emergence(delta)

		ProjectileState.LAUNCHING:

			handle_launch(delta)

		ProjectileState.IMPACTING:

			pass

		ProjectileState.CAPTURING:

			pass


# ==================================================
# EMERGENCE
# ==================================================

func handle_emergence(delta: float) -> void:

	emerge_timer += delta

	var progress := clampf(
		emerge_timer / EMERGE_DURATION,
		0.0,
		1.0
	)

	var smooth_progress := (
		progress
		* progress
		* (3.0 - 2.0 * progress)
	)

	global_position = (
		spawn_position
		+ direction.normalized()
		* EMERGE_DISTANCE
		* smooth_progress
	)

	var bubble_scale := lerpf(
		INITIAL_SCALE,
		FINAL_SCALE,
		smooth_progress
	)

	visual.scale = Vector2(
		bubble_scale,
		bubble_scale
	)

	if progress >= 1.0:

		start_launch()


# ==================================================
# START LAUNCH
# ==================================================

func start_launch() -> void:

	state = ProjectileState.LAUNCHING

	current_speed = INITIAL_SPEED

	collision_shape.set_deferred(
		"disabled",
		false
	)

	set_deferred(
		"monitoring",
		true
	)


# ==================================================
# PROJECTILE MOVEMENT
# ==================================================

func handle_launch(delta: float) -> void:

	current_speed = move_toward(
		current_speed,
		LAUNCH_SPEED,
		LAUNCH_ACCELERATION * delta
	)

	var movement := (
		direction.normalized()
		* current_speed
		* delta
	)

	global_position += movement

	distance_travelled += movement.length()

	if distance_travelled >= MAX_DISTANCE:

		queue_free()


# ==================================================
# SHOOTER COLLISION
# ==================================================

func is_shooter_collision(node: Node) -> bool:

	if not is_instance_valid(shooter):
		return false

	if node == shooter:
		return true

	if shooter.is_ancestor_of(node):
		return true

	return false


# ==================================================
# FIND ENEMY
# ==================================================

func _find_enemy_target(node: Node) -> Node2D:

	var current: Node = node

	while current != null:

		if (
			current is Node2D
			and current.has_method("apply_bubble_damage")
		):

			return current as Node2D

		current = current.get_parent()

	return null


# ==================================================
# HIT ENEMY
# ==================================================

func capture_enemy(enemy: Node2D) -> void:

	if state != ProjectileState.LAUNCHING:
		return

	if hit_processed:
		return

	if not is_instance_valid(enemy):
		return

	if not enemy.has_method("apply_bubble_damage"):

		queue_free()

		return

	hit_processed = true

	# Satu Bubble Shoot memberikan satu damage.
	var final_hit := bool(
		enemy.call(
			"apply_bubble_damage",
			1
		)
	)

	if final_hit:

		# Musuh biasa yang kalah masuk proses capture.
		_begin_final_capture(enemy)

	else:

		# Boss selalu memakai normal hit.
		# Boss tidak dimasukkan ke dalam bubble.
		_begin_normal_hit(enemy)


# ==================================================
# NORMAL HIT
# ==================================================

func _begin_normal_hit(enemy: Node2D) -> void:

	state = ProjectileState.IMPACTING

	global_position = enemy.global_position

	collision_shape.set_deferred(
		"disabled",
		true
	)

	set_deferred(
		"monitoring",
		false
	)

	var tween := create_tween()

	tween.set_trans(Tween.TRANS_BACK)

	tween.set_ease(Tween.EASE_IN)

	tween.tween_property(
		visual,
		"scale",
		Vector2(0.04, 0.04),
		0.14
	)

	tween.parallel().tween_property(
		visual,
		"modulate:a",
		0.0,
		0.14
	)

	tween.tween_callback(
		Callable(self, "queue_free")
	)

	print("Bubble memberikan damage biasa.")


# ==================================================
# FINAL CAPTURE
# ==================================================

func _begin_final_capture(enemy: Node2D) -> void:

	state = ProjectileState.CAPTURING

	trapped_enemy = enemy

	global_position = enemy.global_position

	collision_shape.set_deferred(
		"disabled",
		true
	)

	set_deferred(
		"monitoring",
		false
	)

	visual.modulate = Color.WHITE

	var tween := create_tween()

	tween.tween_property(
		visual,
		"scale",
		Vector2(CAPTURE_SCALE, CAPTURE_SCALE),
		0.35
	).set_trans(
		Tween.TRANS_BACK
	).set_ease(
		Tween.EASE_OUT
	)

	tween.tween_interval(0.20)

	tween.tween_property(
		visual,
		"scale",
		Vector2(0.05, 0.05),
		0.13
	).set_trans(
		Tween.TRANS_BACK
	).set_ease(
		Tween.EASE_IN
	)

	tween.parallel().tween_property(
		visual,
		"modulate:a",
		0.0,
		0.13
	)

	tween.tween_callback(
		Callable(self, "_finish_capture")
	)

	print("Final bubble capture!")


# ==================================================
# FINISH CAPTURE
# ==================================================

func _finish_capture() -> void:

	if state != ProjectileState.CAPTURING:
		return

	if is_instance_valid(shooter):

		if shooter.has_method("add_energy"):

			shooter.call(
				"add_energy",
				ENERGY_REWARD
			)

		if shooter.has_method("add_coins"):

			shooter.call(
				"add_coins",
				COIN_REWARD
			)

	if is_instance_valid(trapped_enemy):

		if trapped_enemy.has_method("defeat_enemy"):

			trapped_enemy.call(
				"defeat_enemy"
			)

	print(
		"Musuh berhasil dikalahkan! Reward diberikan."
	)

	queue_free()


# ==================================================
# BODY COLLISION
# ==================================================

func _on_body_entered(body: Node2D) -> void:

	if state != ProjectileState.LAUNCHING:
		return

	if is_shooter_collision(body):
		return

	var enemy := _find_enemy_target(body)

	if enemy != null:

		capture_enemy(enemy)

	else:

		queue_free()


# ==================================================
# AREA COLLISION
# ==================================================

func _on_area_entered(area: Area2D) -> void:

	if state != ProjectileState.LAUNCHING:
		return

	if is_shooter_collision(area):
		return

	var enemy := _find_enemy_target(area)

	if enemy != null:

		capture_enemy(enemy)
