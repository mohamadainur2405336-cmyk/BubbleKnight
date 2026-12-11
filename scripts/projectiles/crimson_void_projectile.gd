
extends Area2D

signal projectile_hit(target: Node2D, damage: int)

const PROJECTILE_SHEET: Texture2D = preload(
	"res://assets/projectiles/Crimson_Sovereign_Projectile_Godot.png"
)

const FRAME_WIDTH: int = 256
const FRAME_HEIGHT: int = 288
const GRID_COLUMNS: int = 6

@export_group("Projectile Settings")

@export var projectile_speed: float = 520.0
@export var max_distance: float = 820.0
@export var projectile_damage: int = 2
@export var projectile_scale: float = 0.42
@export var collision_radius: float = 30.0
@export var player_hit_distance: float = 85.0

var direction: Vector2 = Vector2.RIGHT
var distance_travelled: float = 0.0

var source_boss: Node2D = null

var has_impacted: bool = false
var is_launched: bool = false

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


# ==================================================
# READY
# ==================================================

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1

	monitoring = true
	monitorable = false

	setup_collision()
	setup_animations()

	animated_sprite.centered = true
	animated_sprite.scale = Vector2.ONE * projectile_scale
	animated_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	animated_sprite.play("flight")

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


# ==================================================
# COLLISION SETUP
# ==================================================

func setup_collision() -> void:
	var circle := CircleShape2D.new()

	circle.radius = collision_radius

	collision_shape.shape = circle
	collision_shape.position = Vector2.ZERO
	collision_shape.disabled = false


# ==================================================
# ANIMATION SETUP
# ==================================================

func setup_animations() -> void:
	if PROJECTILE_SHEET.get_width() != 1536:
		push_error("[Projectile] Sheet width must be 1536.")
		return

	if PROJECTILE_SHEET.get_height() != 576:
		push_error("[Projectile] Sheet height must be 576.")
		return

	var frames := SpriteFrames.new()

	if frames.has_animation("default"):
		frames.remove_animation("default")

	add_animation_row(frames, "flight", 0, 12.0, true)
	add_animation_row(frames, "impact", 1, 14.0, false)

	animated_sprite.sprite_frames = frames


func add_animation_row(
	frames: SpriteFrames,
	animation_name: StringName,
	row: int,
	fps: float,
	loop: bool
) -> void:
	frames.add_animation(animation_name)

	frames.set_animation_speed(animation_name, fps)
	frames.set_animation_loop(animation_name, loop)

	for column in range(GRID_COLUMNS):
		var atlas := AtlasTexture.new()

		atlas.atlas = PROJECTILE_SHEET

		atlas.region = Rect2(
			column * FRAME_WIDTH,
			row * FRAME_HEIGHT,
			FRAME_WIDTH,
			FRAME_HEIGHT
		)

		frames.add_frame(animation_name, atlas)


# ==================================================
# LAUNCH
# ==================================================

func launch(
	target_position: Vector2,
	boss: Node2D,
	damage_amount: int,
	speed_override: float = 520.0,
	range_override: float = 820.0
) -> void:
	source_boss = boss

	# Damage projectile selalu minimal 1 dan boss mengirim 2.
	projectile_damage = maxi(damage_amount, 1)

	projectile_speed = maxf(speed_override, 1.0)
	max_distance = maxf(range_override, 1.0)

	var facing_direction := signf(
		target_position.x - boss.global_position.x
	)

	if facing_direction == 0.0:
		facing_direction = 1.0

	global_position = boss.global_position + Vector2(
		facing_direction * 110.0,
		-75.0
	)

	direction = (
		target_position - global_position
	).normalized()

	if direction.length_squared() == 0.0:
		direction = Vector2.RIGHT

	animated_sprite.flip_h = direction.x < 0.0

	distance_travelled = 0.0
	is_launched = true

	print("[Projectile] Crimson Void Orb launched.")
	print("[Projectile] Damage: ", projectile_damage)
	print("[Projectile] Speed: ", projectile_speed)


# ==================================================
# MOVEMENT
# ==================================================

func _physics_process(delta: float) -> void:
	if has_impacted or not is_launched:
		return

	var movement := direction * projectile_speed * delta

	global_position += movement
	distance_travelled += movement.length()

	check_player_proximity()

	if has_impacted:
		return

	if distance_travelled >= max_distance:
		begin_impact()


# ==================================================
# DIRECT PLAYER DETECTION
# ==================================================

func check_player_proximity() -> void:
	var players := get_tree().get_nodes_in_group("player")

	for candidate in players:
		if not candidate is Node2D:
			continue

		var target := candidate as Node2D

		if target == source_boss:
			continue

		var distance := global_position.distance_to(
			target.global_position
		)

		if distance <= player_hit_distance:
			hit_player(target)
			return


# ==================================================
# BODY COLLISION
# ==================================================

func _on_body_entered(body: Node2D) -> void:
	if has_impacted or not is_launched:
		return

	if not is_instance_valid(body):
		return

	if body == source_boss:
		return

	if body.is_in_group("player"):
		hit_player(body)
		return

	print("[Projectile] Hit environment: ", body.name)

	begin_impact()


# ==================================================
# HIT PLAYER
# ==================================================

func hit_player(target: Node2D) -> void:
	if has_impacted:
		return

	if not is_instance_valid(target):
		return

	if not target.is_in_group("player"):
		return

	if not target.has_method("take_damage"):
		begin_impact()
		return

	var before_health := -1

	if _object_has_property(target, "health"):
		before_health = int(target.get("health"))

	var shield_active := false
	var invulnerability := 0.0

	if _object_has_property(target, "is_shield_active"):
		shield_active = bool(target.get("is_shield_active"))

	if _object_has_property(target, "invulnerability_timer"):
		invulnerability = float(
			target.get("invulnerability_timer")
		)

	target.call(
		"take_damage",
		projectile_damage,
		source_boss
	)

	if before_health >= 0 and _object_has_property(target, "health"):
		var after_health := int(target.get("health"))

		if after_health < before_health:
			var actual_damage := before_health - after_health

			projectile_hit.emit(
				target,
				actual_damage
			)

			if (
				is_instance_valid(source_boss)
				and source_boss.has_method("on_projectile_player_hit")
			):
				source_boss.call(
					"on_projectile_player_hit",
					target,
					actual_damage
				)

			print(
				"[Projectile] Player damaged: ",
				actual_damage
			)
		elif shield_active:
			print("[Projectile] Blocked by Bubble Shield.")
		elif invulnerability > 0.0:
			print("[Projectile] Blocked by invulnerability.")
		else:
			print("[Projectile] Player health did not decrease.")

	begin_impact()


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
# IMPACT
# ==================================================

func begin_impact() -> void:
	if has_impacted:
		return

	has_impacted = true
	is_launched = false

	set_physics_process(false)

	set_deferred("monitoring", false)
	collision_shape.set_deferred("disabled", true)

	if (
		animated_sprite.sprite_frames != null
		and animated_sprite.sprite_frames.has_animation("impact")
	):
		animated_sprite.speed_scale = 1.0
		animated_sprite.play("impact")

		await animated_sprite.animation_finished
	else:
		await get_tree().create_timer(0.3).timeout

	if is_instance_valid(self):
		queue_free()
