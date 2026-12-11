
extends Node2D

signal door_opened
signal door_locked
signal level_completed(next_scene: PackedScene)


# ==================================================
# DOOR SETTINGS
# ==================================================

@export_group("Door Settings")

@export var locked_on_start: bool = false

@export var require_all_enemies_defeated: bool = true

@export var enemy_check_interval: float = 0.25

@export_file("*.tscn") var next_scene_path: String = ""


# ==================================================
# DOOR SOUND
# ==================================================

@export_group("Door Sound")

@export var open_sfx: AudioStream

@export var locked_sfx: AudioStream


# ==================================================
# NODES
# ==================================================

@onready var interaction_area: Area2D = $InteractionArea

@onready var blocker_shape: CollisionShape2D = (
	$DoorBlocker/CollisionShape2D
)

@onready var door_visual: AnimatedSprite2D = $DoorVisual


# ==================================================
# STATE
# ==================================================

var is_locked: bool = false

var is_opened: bool = false

var is_opening: bool = false

var player_nearby: bool = false

var nearby_player: Node2D = null

var is_showing_locked_message: bool = false

var manual_lock_active: bool = false

var remaining_enemy_count: int = 0

var enemy_check_timer: float = 0.0

var prompt: Label

var audio_player: AudioStreamPlayer2D


# ==================================================
# READY
# ==================================================

func _ready() -> void:

	add_to_group("doors")

	manual_lock_active = (
		locked_on_start
		and not require_all_enemies_defeated
	)

	is_locked = manual_lock_active

	interaction_area.monitoring = true

	if blocker_shape != null:

		blocker_shape.disabled = false

	if door_visual.sprite_frames != null:

		if door_visual.sprite_frames.has_animation("default"):

			door_visual.play("default")

		if door_visual.sprite_frames.has_animation("open"):

			door_visual.sprite_frames.set_animation_loop(
				"open",
				false
			)

	create_prompt()

	create_audio_player()

	refresh_enemy_gate_state(true)

	update_prompt()

	print("[Door] Door system initialized.")


# ==================================================
# COUNT ALL LIVING ENEMIES
# ==================================================

func count_remaining_enemies() -> int:

	var scene_root := get_tree().current_scene

	if scene_root == null:
		return 0

	var candidates := scene_root.find_children(
		"*",
		"Node2D",
		true,
		false
	)

	var count: int = 0

	for enemy in candidates:

		if enemy == self:
			continue

		if enemy.is_queued_for_deletion():
			continue

		# Hanya karakter yang punya sistem Bubble Damage.
		if not enemy.has_method("apply_bubble_damage"):
			continue

		# Abaikan musuh yang sudah kalah.
		if _object_has_property(enemy, "is_defeated"):

			if bool(enemy.get("is_defeated")):
				continue

		if _object_has_property(enemy, "is_trapped"):

			if bool(enemy.get("is_trapped")):
				continue

		if _object_has_property(enemy, "health"):

			if int(enemy.get("health")) <= 0:
				continue

		count += 1

	return count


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
# REFRESH ENEMY GATE
# ==================================================

func refresh_enemy_gate_state(force: bool = false) -> void:

	if not require_all_enemies_defeated:

		remaining_enemy_count = 0

		var manual_status := manual_lock_active

		if is_locked != manual_status:

			is_locked = manual_status

			update_prompt()

		return

	remaining_enemy_count = count_remaining_enemies()

	var should_lock := (
		remaining_enemy_count > 0
		or manual_lock_active
	)

	if is_locked != should_lock or force:

		is_locked = should_lock

		update_prompt()

		if is_locked:

			print(
				"[Door] Masih ada ",
				remaining_enemy_count,
				" musuh hidup."
			)

		else:

			print(
				"[Door] Semua musuh dikalahkan. Pintu terbuka!"
			)


# ==================================================
# PHYSICS
# ==================================================

func _physics_process(delta: float) -> void:

	if is_opened or is_opening:
		return

	# Periksa status musuh secara berkala.
	enemy_check_timer += delta

	if enemy_check_timer >= enemy_check_interval:

		enemy_check_timer = 0.0

		refresh_enemy_gate_state()

	# Deteksi Player.
	var detected_player: Node2D = null

	for body in interaction_area.get_overlapping_bodies():

		if body is Node2D and body.is_in_group("player"):

			detected_player = body

			break

	if detected_player != nearby_player:

		nearby_player = detected_player

		player_nearby = is_instance_valid(
			nearby_player
		)

		update_prompt()


# ==================================================
# PROMPT
# ==================================================

func create_prompt() -> void:

	prompt = Label.new()

	prompt.name = "InteractionPrompt"

	prompt.position = Vector2(-100, -20)

	prompt.size = Vector2(240, 45)

	prompt.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	prompt.vertical_alignment = (
		VERTICAL_ALIGNMENT_CENTER
	)

	prompt.text = "[F] BUKA PINTU"

	prompt.add_theme_font_size_override(
		"font_size",
		18
	)

	prompt.add_theme_color_override(
		"font_color",
		Color(1.0, 0.85, 0.55)
	)

	prompt.add_theme_color_override(
		"font_outline_color",
		Color(0.08, 0.03, 0.15)
	)

	prompt.add_theme_constant_override(
		"outline_size",
		6
	)

	prompt.z_index = 100

	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE

	prompt.visible = false

	interaction_area.add_child(prompt)


# ==================================================
# AUDIO
# ==================================================

func create_audio_player() -> void:

	audio_player = AudioStreamPlayer2D.new()

	audio_player.name = "DoorAudio"

	audio_player.bus = &"Master"

	add_child(audio_player)


func play_door_sound(sound: AudioStream) -> void:

	if sound == null:
		return

	audio_player.stream = sound

	audio_player.play()


# ==================================================
# INPUT
# ==================================================

func _input(event: InputEvent) -> void:

	if not player_nearby:
		return

	if is_opened or is_opening:
		return

	if event is InputEventKey:

		var key_event := event as InputEventKey

		var pressed_f := (
			key_event.keycode == KEY_F
			or key_event.physical_keycode == KEY_F
		)

		if (
			key_event.pressed
			and not key_event.echo
			and pressed_f
		):

			interact()

			get_viewport().set_input_as_handled()


# ==================================================
# INTERACTION
# ==================================================

func interact() -> void:

	# Periksa ulang tepat ketika Player menekan F.
	refresh_enemy_gate_state()

	if is_locked:

		show_locked_message()

	else:

		open_door()


func show_locked_message() -> void:

	if is_showing_locked_message:
		return

	is_showing_locked_message = true

	if remaining_enemy_count > 0:

		prompt.text = (
			"[F] KALAHKAN SEMUA MUSUH"
		)

	else:

		prompt.text = (
			"[F] PINTU TERKUNCI"
		)

	play_door_sound(locked_sfx)

	door_locked.emit()

	await get_tree().create_timer(1.2).timeout

	if not is_inside_tree():
		return

	is_showing_locked_message = false

	update_prompt()


# ==================================================
# OPEN DOOR
# ==================================================

func open_door() -> void:

	if is_opened or is_opening:
		return

	# Validasi terakhir agar pintu tidak bisa dibuka
	# sebelum semua musuh benar-benar kalah.
	refresh_enemy_gate_state()

	if is_locked:

		show_locked_message()

		return

	# Muat tujuan hanya saat pintu benar-benar dibuka.
	var target_scene: PackedScene = null

	if not next_scene_path.is_empty():

		if not ResourceLoader.exists(next_scene_path):

			push_error(
				"[Door] Scene tujuan tidak ditemukan: "
				+ next_scene_path
			)

			return

		target_scene = load(next_scene_path) as PackedScene

	is_opening = true

	update_prompt()

	play_door_sound(open_sfx)

	door_opened.emit()

	print("[Door] Opening door...")

	var has_open_animation := (
		door_visual.sprite_frames != null
		and door_visual.sprite_frames.has_animation("open")
		and door_visual.sprite_frames.get_frame_count("open") > 0
	)

	if has_open_animation:

		door_visual.sprite_frames.set_animation_loop(
			"open",
			false
		)

		door_visual.play("open")

		await door_visual.animation_finished

	else:

		push_warning(
			"Animasi open tidak ditemukan."
		)

	if not is_inside_tree():
		return

	if blocker_shape != null:

		blocker_shape.set_deferred(
			"disabled",
			true
		)

	is_opened = true

	is_opening = false

	print("[Door] Level completed!")

	level_completed.emit(target_scene)


# ==================================================
# LOCK / UNLOCK
# ==================================================

func unlock_door() -> void:

	manual_lock_active = false

	refresh_enemy_gate_state(true)

	print("[Door] Manual lock released.")


func lock_door() -> void:

	manual_lock_active = true

	refresh_enemy_gate_state(true)

	print("[Door] Manual lock activated.")


# ==================================================
# PROMPT UPDATE
# ==================================================

func update_prompt() -> void:

	if prompt == null:
		return

	if not player_nearby or is_opened or is_opening:

		prompt.visible = false

		return

	prompt.visible = true

	if is_locked:

		if remaining_enemy_count > 0:

			prompt.text = (
				"[F] KALAHKAN SEMUA MUSUH"
			)

		else:

			prompt.text = (
				"[F] PINTU TERKUNCI"
			)

	else:

		prompt.text = (
			"[F] BUKA PINTU"
		)
