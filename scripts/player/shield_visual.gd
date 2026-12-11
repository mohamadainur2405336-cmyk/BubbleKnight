
extends Sprite2D

const BUBBLE_ATLAS_PATH: String = "res://assets/characters/default/Bubblebound_Default_Character_104_Frame_Atlas.png"

const BUBBLE_REGION: Rect2 = Rect2(
	640,
	1120,
	160,
	160
)

@export var bubble_scale: float = 2.0
@export var bubble_alpha: float = 0.82
@export var pulse_amount: float = 0.025
@export var pulse_speed: float = 2.2

var is_active: bool = false
var animation_time: float = 0.0


func _ready() -> void:

	texture = load(
		BUBBLE_ATLAS_PATH
	) as Texture2D

	if texture == null:

		push_error("Bubble atlas tidak ditemukan!")
		return

	region_enabled = true
	region_rect = BUBBLE_REGION

	centered = true

	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	position = Vector2(0, -13)

	z_index = -1

	scale = Vector2.ONE * bubble_scale

	modulate = Color(
		1.0,
		1.0,
		1.0,
		bubble_alpha
	)

	visible = false
	set_process(false)


func set_active(value: bool) -> void:

	is_active = value
	visible = value

	animation_time = 0.0

	scale = Vector2.ONE * bubble_scale

	modulate = Color(
		1.0,
		1.0,
		1.0,
		bubble_alpha
	)

	set_process(value)


func _process(delta: float) -> void:

	if not is_active:
		return

	animation_time += delta

	# Efek bubble bernapas secara halus.
	var pulse: float = 1.0 + (
		sin(animation_time * pulse_speed)
		* pulse_amount
	)

	scale = Vector2.ONE * bubble_scale * pulse

	# Perubahan opacity sangat kecil.
	var alpha: float = bubble_alpha + (
		sin(animation_time * pulse_speed)
		* 0.035
	)

	modulate = Color(
		1.0,
		1.0,
		1.0,
		alpha
	)
