
extends Area2D

const RESPAWN_DELAY: float = 60.0


@export_group("Item Settings")

@export_enum("light_fragment", "guardian_sigil", "void_core")
var item_id: String = "light_fragment"

@export var item_name: String = "Light Fragment"

@export_range(1, 99, 1)
var amount: int = 1


@export_group("Pickup Dialogue")

@export_multiline
var pickup_message: String = "Aku mendapatkan item baru!"


@export_group("Idle Animation")

@export var float_height: float = 5.0
@export var float_speed: float = 2.2
@export var sway_angle_degrees: float = 5.0

@export_range(0.0, 0.1, 0.005)
var pulse_strength: float = 0.04


@export_group("Glow Effect")

@export var glow_color: Color = Color(0.4, 0.75, 1.0, 1.0)

@export_range(0.0, 2.0, 0.05)
var glow_energy: float = 0.7

@export_range(0.5, 3.0, 0.1)
var glow_size: float = 1.3


var collected: bool = false
var animation_time: float = 0.0

var sprite_home_position: Vector2
var sprite_home_scale: Vector2
var sprite_home_rotation: float

var glow_light: PointLight2D
var sparkle_particles: CPUParticles2D

@onready var item_sprite: Sprite2D = (
	get_node_or_null("Sprite2D") as Sprite2D
)

@onready var collision_shape: CollisionShape2D = (
	get_node_or_null("CollisionShape2D") as CollisionShape2D
)


# ==================================================
# READY
# ==================================================

func _ready() -> void:

	if item_sprite != null:

		sprite_home_position = item_sprite.position
		sprite_home_scale = item_sprite.scale
		sprite_home_rotation = item_sprite.rotation

		item_sprite.texture_filter = (
			CanvasItem.TEXTURE_FILTER_NEAREST
		)

		create_glow_effect()
		create_sparkle_effect()

	if collision_shape != null:
		collision_shape.disabled = false

	monitoring = true

	if not body_entered.is_connected(_on_body_entered):

		body_entered.connect(_on_body_entered)


# ==================================================
# IDLE ANIMATION
# ==================================================

func _process(delta: float) -> void:

	if collected or item_sprite == null:
		return

	animation_time += delta

	# Floating naik dan turun.
	var float_motion: float = sin(
		animation_time * float_speed
	)

	item_sprite.position.y = (
		sprite_home_position.y
		- float_motion * float_height
	)

	# Rotasi kecil ke kiri dan kanan.
	item_sprite.rotation = (
		sprite_home_rotation
		+ sin(animation_time * float_speed * 0.65)
		* deg_to_rad(sway_angle_degrees)
	)

	# Efek pulse pada ukuran item.
	var pulse: float = sin(
		animation_time * float_speed * 1.2
	)

	item_sprite.scale = (
		sprite_home_scale
		* (1.0 + pulse * pulse_strength)
	)

	# Cahaya berdenyut perlahan.
	if glow_light != null:

		glow_light.energy = (
			glow_energy
			+ sin(animation_time * 2.0) * 0.15
		)


# ==================================================
# GLOW EFFECT
# ==================================================

func create_glow_effect() -> void:

	var gradient := Gradient.new()

	gradient.set_color(0, Color(1, 1, 1, 0.8))
	gradient.set_color(1, Color(1, 1, 1, 0.0))

	gradient.add_point(
		0.25,
		Color(1, 1, 1, 0.35)
	)

	var glow_texture := GradientTexture2D.new()

	glow_texture.gradient = gradient
	glow_texture.width = 128
	glow_texture.height = 128

	glow_texture.fill = (
		GradientTexture2D.FILL_RADIAL
	)

	glow_texture.fill_from = Vector2(0.5, 0.5)
	glow_texture.fill_to = Vector2(1.0, 0.5)

	glow_light = PointLight2D.new()

	glow_light.name = "CollectibleGlow"
	glow_light.texture = glow_texture
	glow_light.color = glow_color
	glow_light.energy = glow_energy
	glow_light.texture_scale = glow_size

	add_child(glow_light)


# ==================================================
# SPARKLE EFFECT
# ==================================================

func create_sparkle_effect() -> void:

	var particle_gradient := Gradient.new()

	particle_gradient.set_color(0, Color.WHITE)

	particle_gradient.set_color(
		1,
		Color(1, 1, 1, 0)
	)

	var particle_texture := GradientTexture2D.new()

	particle_texture.gradient = particle_gradient
	particle_texture.width = 16
	particle_texture.height = 16

	particle_texture.fill = (
		GradientTexture2D.FILL_RADIAL
	)

	particle_texture.fill_from = Vector2(0.5, 0.5)
	particle_texture.fill_to = Vector2(1.0, 0.5)

	sparkle_particles = CPUParticles2D.new()

	sparkle_particles.name = "SparkleParticles"

	sparkle_particles.texture = particle_texture

	sparkle_particles.amount = 8
	sparkle_particles.lifetime = 1.3
	sparkle_particles.preprocess = 1.3

	sparkle_particles.explosiveness = 0.0
	sparkle_particles.randomness = 0.8

	# Partikel muncul di sekitar item.
	sparkle_particles.emission_shape = (
		CPUParticles2D.EMISSION_SHAPE_SPHERE
	)

	sparkle_particles.emission_sphere_radius = 10.0

	# Partikel bergerak ke berbagai arah.
	sparkle_particles.direction = Vector2(0, -1)
	sparkle_particles.spread = 180.0

	sparkle_particles.initial_velocity_min = 6.0
	sparkle_particles.initial_velocity_max = 13.0

	# Gerakan partikel perlahan ke atas.
	sparkle_particles.gravity = Vector2(0, -4.0)

	sparkle_particles.scale_amount_min = 0.18
	sparkle_particles.scale_amount_max = 0.45

	sparkle_particles.color = glow_color

	var fade_gradient := Gradient.new()

	fade_gradient.set_color(
		0,
		Color(1, 1, 1, 0.9)
	)

	fade_gradient.set_color(
		1,
		Color(1, 1, 1, 0.0)
	)

	sparkle_particles.color_ramp = fade_gradient

	sparkle_particles.local_coords = true
	sparkle_particles.z_index = 1
	sparkle_particles.emitting = true

	add_child(sparkle_particles)


# ==================================================
# PICKUP
# ==================================================

func _on_body_entered(body: Node2D) -> void:

	if collected:
		return

	if not body.is_in_group("player"):
		return

	collected = true

	# Nonaktifkan collision sementara.
	set_deferred(
		"monitoring",
		false
	)

	if collision_shape != null:

		collision_shape.set_deferred(
			"disabled",
			true
		)

	# Masukkan item ke Inventory.
	GameInventory.add_item(
		item_id,
		amount
	)

	print(
		item_name,
		" berhasil dikumpulkan. Total: ",
		GameInventory.get_item_count(item_id)
	)

	# Hilangkan item dari permainan.
	hide()

	# Mulai hitung waktu respawn.
	_respawn_after_delay()

	# Tampilkan dialog Aero.
	DialogueManager.show_dialogue([
		{
			"speaker": "Aero",
			"text": pickup_message
		}
	])


# ==================================================
# RESPAWN ITEM
# ==================================================

func _respawn_after_delay() -> void:

	print(
		item_name,
        " akan muncul kembali dalam 60 detik."
	)

	# Timer berhenti sementara ketika game di-pause.
	await get_tree().create_timer(
		RESPAWN_DELAY,
		false
	).timeout

	if not is_inside_tree():
		return

	# Reset status item.
	collected = false
	animation_time = 0.0

	# Kembalikan posisi dan ukuran sprite.
	if item_sprite != null:

		item_sprite.position = sprite_home_position
		item_sprite.scale = sprite_home_scale
		item_sprite.rotation = sprite_home_rotation

	# Tampilkan kembali seluruh visual item.
	show()

	# Aktifkan kembali collision.
	if collision_shape != null:

		collision_shape.set_deferred(
			"disabled",
			false
		)

	set_deferred(
		"monitoring",
		true
	)

	print(
		item_name,
        " berhasil muncul kembali!"
	)
