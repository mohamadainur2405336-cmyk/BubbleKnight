
extends Area2D

# ============================================================
# VOID BREATH PROJECTILE - PRISM WARDEN LEVEL 2
# Animated projectile using existing Void Breath SpriteFrames.
# Godot 4.7.2
# ============================================================

var direction: Vector2 = Vector2.RIGHT
var shooter: Node2D = null
var damage: int = 2
var speed: float = 360.0
var max_distance: float = 320.0
var hitbox_size: Vector2 = Vector2(88.0, 46.0)
var sprite_scale: Vector2 = Vector2(0.78, 0.78)

var travelled_distance: float = 0.0
var sprite_frames: SpriteFrames = null
var animated_sprite: AnimatedSprite2D = null
var has_hit: bool = false


func setup(
	frames: SpriteFrames,
	new_direction: Vector2,
	new_shooter: Node2D,
	new_damage: int,
	new_speed: float,
	new_max_distance: float,
	new_hitbox_size: Vector2,
	new_sprite_scale: Vector2
) -> void:

	sprite_frames = frames
	direction = new_direction.normalized()
	shooter = new_shooter

	damage = maxi(new_damage, 1)
	speed = maxf(new_speed, 1.0)
	max_distance = maxf(new_max_distance, 1.0)

	hitbox_size = new_hitbox_size
	sprite_scale = new_sprite_scale


func _ready() -> void:

	name = "VoidBreathProjectile"

	collision_layer = 0
	collision_mask = 1

	monitoring = true
	monitorable = false

	z_index = 20

	_create_visual()
	_create_collision()

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _create_visual() -> void:

	if sprite_frames == null:

		push_error(
			"[Void Breath] SpriteFrames belum diberikan."
		)

		queue_free()
		return

	animated_sprite = AnimatedSprite2D.new()

	animated_sprite.name = "VoidBreathSprite"
	animated_sprite.sprite_frames = sprite_frames
	animated_sprite.animation = &"breath"

	animated_sprite.centered = true

	animated_sprite.texture_filter = (
		CanvasItem.TEXTURE_FILTER_LINEAR
	)

	animated_sprite.scale = sprite_scale
	animated_sprite.flip_h = direction.x < 0.0

	add_child(animated_sprite)

	if animated_sprite.sprite_frames.has_animation(&"breath"):
		animated_sprite.play(&"breath")


func _create_collision() -> void:

	var collision := CollisionShape2D.new()
	collision.name = "CollisionShape2D"

	var rectangle := RectangleShape2D.new()
	rectangle.size = hitbox_size

	collision.shape = rectangle
	collision.position = Vector2.ZERO

	add_child(collision)


func _physics_process(delta: float) -> void:

	if has_hit:
		return

	var step := minf(
		speed * delta,
		max_distance - travelled_distance
	)

	global_position += direction * step
	travelled_distance += step

	if travelled_distance >= max_distance:
		queue_free()


func _on_body_entered(body: Node2D) -> void:

	if has_hit or not is_instance_valid(body):
		return

	# Jangan mengenai boss sendiri.
	if body == shooter:
		return

	if is_instance_valid(shooter) and shooter.is_ancestor_of(body):
		return

	# Damage hanya diberikan ke Aero.
	if body.is_in_group("player"):

		has_hit = true

		# Gunakan fungsi damage boss agar signal dan Output konsisten.
		if is_instance_valid(shooter) and shooter.has_method("damage_player"):

			shooter.call(
				"damage_player",
				body,
				damage,
				&"Void Breath"
			)

		elif body.has_method("take_damage"):

			body.call(
				"take_damage",
				damage,
				shooter
			)

		print(
			"[Void Breath] Projectile hit Player. Damage: ",
			damage
		)

		queue_free()
		return

	# Hilang bila mengenai dinding/platform atau objek selain penembaknya.
	queue_free()
