extends Area2D

# ============================================================
# PRISM VOID ORB
# ANIMATED PROJECTILE FOR PRISM WARDEN
# Godot 4.7.2
# ============================================================

const SPRITESHEET_PATH := "res://assets/projectiles/prism_void_orb.png"

const SHEET_COLUMNS: int = 4
const SHEET_ROWS: int = 2
const FRAME_COUNT: int = 8

@export_group("Projectile")
@export var damage: int = 2
@export var speed: float = 560.0
@export var max_distance: float = 1800.0
@export var collision_radius: float = 22.0
@export var visual_scale: float = 0.20
@export var animation_fps: float = 12.0

@export_flags_2d_physics
var projectile_collision_mask: int = 1

var direction: Vector2 = Vector2.RIGHT
var shooter: Node2D = null
var travelled_distance: float = 0.0
var lifetime: float = 0.0
var has_hit: bool = false

var animated_sprite: AnimatedSprite2D
var collision_shape: CollisionShape2D


func setup(
	new_direction: Vector2,
	new_shooter: Node2D,
	new_damage: int = 2,
	new_speed: float = 560.0,
	new_max_distance: float = 1800.0
) -> void:

	direction = new_direction.normalized()
	shooter = new_shooter
	damage = maxi(new_damage, 1)
	speed = maxf(new_speed, 1.0)
	max_distance = maxf(new_max_distance, 1.0)


func _ready() -> void:

	name = "PrismVoidOrb"
	collision_layer = 0
	collision_mask = projectile_collision_mask
	monitoring = true
	monitorable = false

	_setup_animation()
	_setup_collision()

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

	print("[Prism Void Orb] Initialized.")


func _setup_animation() -> void:

	animated_sprite = get_node_or_null(
		"AnimatedSprite2D"
	) as AnimatedSprite2D

	if animated_sprite == null:
		push_error("[Prism Void Orb] AnimatedSprite2D tidak ditemukan.")
		set_physics_process(false)
		return

	var texture := load(SPRITESHEET_PATH) as Texture2D

	if texture == null:
		push_error("[Prism Void Orb] Spritesheet tidak ditemukan: " + SPRITESHEET_PATH)
		set_physics_process(false)
		return

	var frames := SpriteFrames.new()

	if frames.has_animation("default"):
		frames.remove_animation("default")

	frames.add_animation("orb")
	frames.set_animation_speed("orb", animation_fps)
	frames.set_animation_loop("orb", true)

	for row in range(SHEET_ROWS):
		for column in range(SHEET_COLUMNS):

			var x_start := int(round(
				float(column * texture.get_width()) / float(SHEET_COLUMNS)
			))
			var x_end := int(round(
				float((column + 1) * texture.get_width()) / float(SHEET_COLUMNS)
			))
			var y_start := int(round(
				float(row * texture.get_height()) / float(SHEET_ROWS)
			))
			var y_end := int(round(
				float((row + 1) * texture.get_height()) / float(SHEET_ROWS)
			))

			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.filter_clip = true
			atlas.region = Rect2(
				x_start,
				y_start,
				x_end - x_start,
				y_end - y_start
			)
			frames.add_frame("orb", atlas)

	animated_sprite.sprite_frames = frames
	animated_sprite.centered = true
	animated_sprite.scale = Vector2.ONE * visual_scale
	animated_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	# The orb artwork's energy tail points left by default.
	# Flip it horizontally whenever the projectile travels left.
	animated_sprite.flip_h = direction.x < 0.0
	animated_sprite.play("orb")


func _setup_collision() -> void:

	collision_shape = get_node_or_null(
		"CollisionShape2D"
	) as CollisionShape2D

	if collision_shape == null:
		push_error("[Prism Void Orb] CollisionShape2D tidak ditemukan.")
		set_physics_process(false)
		return

	var circle := CircleShape2D.new()
	circle.radius = collision_radius
	collision_shape.shape = circle
	collision_shape.disabled = false


func _physics_process(delta: float) -> void:

	if has_hit:
		return

	var remaining_distance := maxf(
		max_distance - travelled_distance,
		0.0
	)
	var step := minf(speed * delta, remaining_distance)

	global_position += direction * step
	travelled_distance += step
	lifetime += delta

	if travelled_distance >= max_distance or lifetime >= 6.0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:

	if has_hit or not is_instance_valid(body):
		return

	if body == shooter:
		return

	if is_instance_valid(shooter) and shooter.is_ancestor_of(body):
		return

	if body.is_in_group("player"):

		has_hit = true

		if body.has_method("take_damage"):
			body.call("take_damage", damage, shooter)
			print("[Prism Void Orb] Player terkena projectile. Damage: ", damage)

		queue_free()
		return

	# Any wall, floor, or other physics body destroys the orb immediately.
	has_hit = true
	queue_free()
