
extends Area2D

enum TrapPhase {
	WARNING,
	ACTIVE,
	COOLDOWN
}

@export_range(1, 5, 1) var damage_amount: int = 1

@export var warning_duration: float = 1.0
@export var active_duration: float = 0.8
@export var cooldown_duration: float = 1.5

@onready var flame: AnimatedSprite2D = $Flame
@onready var hitbox: CollisionShape2D = $Hitbox
@onready var cycle_timer: Timer = $CycleTimer

var current_phase: TrapPhase = TrapPhase.WARNING
var hit_players_this_cycle: Dictionary = {}


func _ready() -> void:

	collision_layer = 0
	collision_mask = 1

	monitoring = true
	monitorable = true

	cycle_timer.one_shot = true

	cycle_timer.timeout.connect(
		_on_cycle_timer_timeout
	)

	body_entered.connect(
		_on_body_entered
	)

	if flame.sprite_frames == null:
		push_error("FireTrap: SpriteFrames belum dipasang!")
		return

	if not flame.sprite_frames.has_animation("burn"):
		push_error("FireTrap: Animasi burn tidak ditemukan!")
		return

	flame.sprite_frames.set_animation_speed(
		"burn",
		6.0
	)

	flame.sprite_frames.set_animation_loop(
		"burn",
		true
	)

	flame.play("burn")

	_enter_warning()


func _enter_warning() -> void:

	current_phase = TrapPhase.WARNING

	hit_players_this_cycle.clear()

	hitbox.set_deferred("disabled", true)

	flame.visible = true
	flame.modulate = Color(
		0.85,
		0.78,
		1.0,
		0.85
	)

	flame.play("burn")

	cycle_timer.start(warning_duration)

	print("Fire Trap: WARNING")


func _enter_active() -> void:

	current_phase = TrapPhase.ACTIVE

	hitbox.set_deferred("disabled", false)

	flame.visible = true
	flame.modulate = Color.WHITE

	flame.play("burn")

	cycle_timer.start(active_duration)

	print("Fire Trap: ACTIVE")

	_check_overlapping_players()


func _enter_cooldown() -> void:

	current_phase = TrapPhase.COOLDOWN

	hitbox.set_deferred("disabled", true)

	flame.visible = false
	flame.stop()

	cycle_timer.start(cooldown_duration)

	print("Fire Trap: COOLDOWN")


func _on_cycle_timer_timeout() -> void:

	match current_phase:

		TrapPhase.WARNING:
			_enter_active()

		TrapPhase.ACTIVE:
			_enter_cooldown()

		TrapPhase.COOLDOWN:
			_enter_warning()


func _on_body_entered(body: Node2D) -> void:

	_try_damage_player(body)


func _check_overlapping_players() -> void:

	await get_tree().physics_frame

	if current_phase != TrapPhase.ACTIVE:
		return

	for body in get_overlapping_bodies():
		_try_damage_player(body)


func _try_damage_player(body: Node2D) -> void:

	if current_phase != TrapPhase.ACTIVE:
		return

	if not body.is_in_group("player"):
		return

	var body_id = body.get_instance_id()

	if hit_players_this_cycle.has(body_id):
		return

	hit_players_this_cycle[body_id] = true

	if body.has_method("take_damage"):

		body.call(
			"take_damage",
			damage_amount,
			self
		)

		print("Player terkena Fire Trap!")

	else:

		push_warning(
			"Player tidak memiliki fungsi take_damage()."
		)
