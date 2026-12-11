
extends Camera2D

const WORLD_WIDTH: float = 2048.0
const WORLD_HEIGHT: float = 768.0

const VIEW_WIDTH: float = 1280.0
const FOLLOW_START_X: float = 700.0
const PLAYER_SCREEN_X: float = 700.0

var player: CharacterBody2D


func _ready() -> void:
	# Kamera tetap menjadi anak Player,
	# tetapi pergerakannya diatur secara independen.
	top_level = true

	player = get_parent() as CharacterBody2D

	if player == null:
		push_error("CameraFollow: Player tidak ditemukan!")
		set_physics_process(false)
		return

	zoom = Vector2.ONE
	offset = Vector2.ZERO

	position_smoothing_enabled = false
	drag_horizontal_enabled = false
	drag_vertical_enabled = false

	limit_enabled = false

	global_position = Vector2(
		VIEW_WIDTH / 2.0,
		WORLD_HEIGHT / 2.0
	)

	make_current()


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(player):
		return

	var half_view_width: float = VIEW_WIDTH / (2.0 * zoom.x)

	var min_camera_x: float = half_view_width
	var max_camera_x: float = WORLD_WIDTH - half_view_width

	var target_x: float = min_camera_x

	if player.global_position.x > FOLLOW_START_X:
		target_x = (
			player.global_position.x
			+ half_view_width
			- PLAYER_SCREEN_X / zoom.x
		)

	target_x = clampf(
		target_x,
		min_camera_x,
		max_camera_x
	)

	global_position = Vector2(
		target_x,
		WORLD_HEIGHT / 2.0
	)
