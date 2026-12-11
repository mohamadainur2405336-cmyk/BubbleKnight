
extends Node2D

# ==================================================
# LEVEL 2 BACKGROUND PORTAL
# Interaksi berdasarkan jarak Aero, bukan collision.
# Godot 4.7.2
# ==================================================

signal portal_entered

@export_group("Destination")
@export var destination_scene: PackedScene

@export_group("Interaction")
@export var player_group: StringName = &"player"
@export var interaction_radius: float = 155.0
@export var vertical_tolerance: float = 180.0
@export var interaction_key: Key = KEY_F

var portal_active: bool = false
var nearby_player: Node2D = null
var is_transitioning: bool = false


func _ready() -> void:

	add_to_group("level2_exit_portal")

	print("[Level 2 Portal] Trigger initialized.")

	set_portal_active(false)


func _process(_delta: float) -> void:

	nearby_player = null

	var players := get_tree().get_nodes_in_group(
		player_group
	)

	for candidate in players:

		if not candidate is Node2D:
			continue

		var target := candidate as Node2D

		var distance_x := absf(
			target.global_position.x - global_position.x
		)

		var distance_y := absf(
			target.global_position.y - global_position.y
		)

		if (
			distance_x <= interaction_radius
			and distance_y <= vertical_tolerance
		):

			nearby_player = target
			break


func _input(event: InputEvent) -> void:

	if is_transitioning:
		return

	if not event is InputEventKey:
		return

	var key_event := event as InputEventKey

	if not key_event.pressed or key_event.echo:
		return

	if (
		key_event.keycode != interaction_key
		and key_event.physical_keycode != interaction_key
	):
		return

	if not is_instance_valid(nearby_player):
		return

	get_viewport().set_input_as_handled()

	if not portal_active:

		print(
			"[Level 2 Portal] MASIH TERKUNCI! "
			+ "Kalahkan Prism Warden terlebih dahulu."
		)

		return

	if destination_scene == null:

		push_warning(
			"[Level 2 Portal] Portal sudah terbuka, "
			+ "tetapi scene Level 3 belum dipasang."
		)

		return

	enter_level_three()


func set_portal_active(active: bool) -> void:

	portal_active = active

	is_transitioning = false

	if portal_active:

		print("[Level 2 Portal] PORTAL TERBUKA! Tekan F.")

	else:

		print("[Level 2 Portal] PORTAL TERKUNCI!")


func enter_level_three() -> void:

	if is_transitioning:
		return

	if destination_scene == null:
		return

	is_transitioning = true

	get_tree().paused = false

	portal_entered.emit()

	print("[Level 2 Portal] Menuju Level 3...")

	var result := get_tree().change_scene_to_packed(
		destination_scene
	)

	if result != OK:

		is_transitioning = false

		push_error(
			"[Level 2 Portal] Gagal berpindah ke Level 3."
		)
