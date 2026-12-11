
extends Area2D

# ==================================================
# VIOLET CRYSTAL PROJECTILE
# LIMITED TRAVEL DISTANCE
# Godot 4.7.2
# ==================================================

const SPRITESHEET_PATH := "res://assets/enemies/violet_crystal_wraith_spritesheet.png"
const PROJECTILE_REGION := Rect2(170.0, 0.0, 60.0, 85.0)

@export var damage: int = 1
@export var speed: float = 320.0
@export var max_distance: float = 285.0

var direction: Vector2 = Vector2.RIGHT
var shooter: Node2D = null

var travelled_distance: float = 0.0
var lifetime: float = 0.0
var has_hit: bool = false

var visual: Sprite2D
var collision_shape: CollisionShape2D


func setup(
	new_direction: Vector2,
	new_shooter: Node2D,
	new_max_distance: float = 285.0,
	new_speed: float = 320.0,
	new_damage: int = 1
) -> void:

	direction = new_direction.normalized()
	shooter = new_shooter
	max_distance = maxf(new_max_distance, 1.0)
	speed = maxf(new_speed, 1.0)
	damage = maxi(new_damage, 1)


func _ready() -> void:

	name = "VioletCrystalProjectile"

	collision_layer = 0
	collision_mask = 1

	monitoring = true
	monitorable = false

	visual = get_node_or_null("Visual") as Sprite2D

	if visual == null:

		visual = Sprite2D.new()
		visual.name = "Visual"
		add_child(visual)

	var texture := load(
		SPRITESHEET_PATH
	) as Texture2D

	if texture == null:

		push_error(
			"[Violet Projectile] Spritesheet tidak ditemukan."
		)

		queue_free()
		return

	var atlas := AtlasTexture.new()

	atlas.atlas = texture
	atlas.region = PROJECTILE_REGION

	visual.texture = atlas
	visual.scale = Vector2(0.55, 0.55)
	visual.rotation = direction.angle()

	collision_shape = get_node_or_null(
		"CollisionShape2D"
	) as CollisionShape2D

	if collision_shape == null:

		collision_shape = CollisionShape2D.new()
		collision_shape.name = "CollisionShape2D"
		add_child(collision_shape)

	var circle := CircleShape2D.new()
	circle.radius = 12.0

	collision_shape.shape = circle

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:

	if has_hit:
		return

	var remaining := maxf(
		max_distance - travelled_distance,
		0.0
	)

	var step := minf(
		speed * delta,
		remaining
	)

	global_position += direction * step

	travelled_distance += step
	lifetime += delta

	if travelled_distance >= max_distance or lifetime >= 3.0:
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

			body.call(
				"take_damage",
				damage,
				shooter
			)

		print(
			"[Violet Projectile] Player terkena proyektil. Damage: ",
			damage
		)

		queue_free()
		return

	# Hilang saat mengenai platform atau dinding.
	queue_free()
