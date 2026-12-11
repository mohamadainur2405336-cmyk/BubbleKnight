extends CharacterBody2D

signal health_changed(current_health: int, maximum_health: int)
signal boss_awakened
signal boss_defeated
signal phase_two_started
signal player_hit(target: Node2D, damage: int, attack_name: StringName)


# ==================================================
# SPRITE SHEET
# ==================================================

const BOSS_SHEET: Texture2D = preload(
	"res://assets/boss/crimson_dreadmaw.png"
)

const FRAME_WIDTH: int = 256
const FRAME_HEIGHT: int = 256
const GRID_COLUMNS: int = 8


# ==================================================
# STATE
# ==================================================

enum BossState {
	DORMANT,
	AWAKENING,
	IDLE,
	CHASE,
	CHARGE_WINDUP,
	CHARGE,
	BROODQUAKE,
	RECOVERY,
	HURT,
	DEAD
}

var state: BossState = BossState.DORMANT


# ==================================================
# BOSS STATISTICS
# ==================================================

@export_group("Boss Statistics")

@export var max_health: int = 20
@export var walk_speed: float = 85.0
@export var gravity: float = 1200.0


# ==================================================
# VISUAL ALIGNMENT
# ==================================================

@export_group("Visual Alignment")

@export var sprite_vertical_offset: float = -82.0
@export var hitbox_size: Vector2 = Vector2(170, 75)
@export var hitbox_offset: Vector2 = Vector2(0, -37.5)

var base_sprite_scale: Vector2 = Vector2.ONE
var hurt_flash_tween: Tween
var phase_transition_tween: Tween
var phase_aura_tween: Tween
var phase_aura: Sprite2D


# ==================================================
# ARENA BOUNDARIES
# ==================================================

@export_group("Arena Boundaries")

# Koordinat dunia berdasarkan jalur bawah Level 1.
@export var arena_left_world_x: float = 970.0
@export var arena_right_world_x: float = 2020.0

var arena_left_x: float = 970.0
var arena_right_x: float = 2020.0


# ==================================================
# BOSS AWAKENING
# ==================================================

@export_group("Boss Awakening")

@export var dormant_scan_interval: float = 0.25
@export var awakening_duration: float = 1.4
@export var dormant_animation_speed: float = 0.45

var dormant_scan_timer: float = 0.0
var has_seen_minions: bool = false
var last_minion_count: int = -1


# ==================================================
# PLAYER DETECTION
# ==================================================

@export_group("Player Detection")

@export var player_group: StringName = &"player"
@export var detection_range: float = 850.0
@export var stop_distance: float = 110.0
@export var detection_vertical_range: float = 180.0

var player: Node2D = null
var player_collision_exception: PhysicsBody2D = null


# ==================================================
# BOSS ATTACK COOLDOWNS
# ==================================================

@export_group("Attack Rhythm")

# Jeda minimal sebelum Boss boleh memakai skill lagi.
@export var attack_cooldown: float = 4.5
@export var phase_two_attack_cooldown: float = 3.5

# Jendela pemulihan: Boss berhenti mengejar setelah serangan.
# Ini memberi Aero waktu untuk menembak balik.
@export var recovery_duration: float = 2.5
@export var phase_two_recovery_duration: float = 1.6

var attack_cooldown_timer: float = 1.5
var recovery_timer: float = 0.0


# ==================================================
# CRIMSON CHARGE
# ==================================================

@export_group("Crimson Charge")

@export var charge_speed: float = 450.0
@export var charge_duration: float = 0.55
@export var charge_windup: float = 0.8
@export var charge_damage: int = 2
@export var charge_hit_range: float = 110.0


# ==================================================
# BROODQUAKE
# ==================================================

@export_group("Broodquake")

@export var slam_duration: float = 1.0
@export var slam_impact_time: float = 0.55
@export var slam_damage: int = 2
@export var slam_range: float = 210.0


# ==================================================
# HURT
# ==================================================

@export_group("Hurt")

@export var hurt_duration: float = 0.35


# ==================================================
# NODES
# ==================================================

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


# ==================================================
# VARIABLES
# ==================================================

var health: int = 20
var is_defeated: bool = false
var is_trapped: bool = false
var phase_two: bool = false

var state_timer: float = 0.0
var charge_direction: float = 1.0
var charge_hit_done: bool = false
var slam_hit_done: bool = false


# ==================================================
# BOSS HEALTH UI
# ==================================================

var boss_ui_canvas: CanvasLayer
var boss_ui_root: Control
var boss_panel: PanelContainer
var boss_title_label: Label
var boss_hp_label: Label
var boss_hp_bar: ProgressBar
var boss_hp_fill_style: StyleBoxFlat
var boss_panel_style: StyleBoxFlat
var boss_phase_label: Label
var boss_subtitle_label: Label
var boss_hp_tween: Tween
var capture_tween: Tween
var player_death_signal_connected: bool = false
var boss_ui_hidden_for_game_over: bool = false


# ==================================================
# READY
# ==================================================

func _ready() -> void:
	add_to_group("mobs")
	add_to_group("bosses")

	max_health = maxi(max_health, 1)
	health = max_health

	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	floor_snap_length = 12.0
	floor_stop_on_slope = true

	# Boss tetap bertabrakan dengan lantai.
	collision_layer = 1
	collision_mask = 1

	setup_sprite()
	setup_collision()
	setup_arena()
	setup_animations()
	setup_phase_aura()
	create_boss_health_ui()

	call_deferred("connect_player_game_over_signal")

	state = BossState.DORMANT
	animated_sprite.play("idle")
	animated_sprite.speed_scale = dormant_animation_speed
	animated_sprite.modulate = Color(0.60, 0.60, 0.68, 1.0)

	health_changed.emit(health, max_health)
	update_boss_health_ui()

	print("===================================")
	print("[Boss] Crimson Dreadmaw initialized.")
	print("[Boss] HP: ", health)
	print("[Boss] State: DORMANT")
	print("[Boss] Menunggu semua Kroco dikalahkan.")
	print("===================================")


# ==================================================
# SPRITE SETUP
# ==================================================

func setup_sprite() -> void:
	animated_sprite.centered = true
	animated_sprite.position = Vector2(0, sprite_vertical_offset)
	animated_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	base_sprite_scale = animated_sprite.scale


# ==================================================
# COLLISION SETUP
# ==================================================

func setup_collision() -> void:
	var rectangle := RectangleShape2D.new()
	rectangle.size = hitbox_size
	collision_shape.shape = rectangle
	collision_shape.position = hitbox_offset
	collision_shape.disabled = false


# ==================================================
# ARENA SETUP
# ==================================================

func setup_arena() -> void:
	arena_left_x = arena_left_world_x
	arena_right_x = arena_right_world_x

	if arena_left_x > arena_right_x:
		var temporary := arena_left_x
		arena_left_x = arena_right_x
		arena_right_x = temporary

	# Marker yang sudah dibuat tetap digunakan.
	var left_marker := get_node_or_null("BossArenaLeft") as Marker2D
	var right_marker := get_node_or_null("BossArenaRight") as Marker2D

	if left_marker != null:
		left_marker.global_position = Vector2(
			arena_left_x,
			global_position.y
		)

	if right_marker != null:
		right_marker.global_position = Vector2(
			arena_right_x,
			global_position.y
		)

	print(
		"[Boss] Arena boundaries: ",
		arena_left_x,
		" - ",
		arena_right_x
	)


# ==================================================
# ANIMATION SETUP
# ==================================================

func setup_animations() -> void:
	if BOSS_SHEET.get_width() != 2048:
		push_error("[Boss] Lebar sprite sheet harus 2048 px.")
		return

	if BOSS_SHEET.get_height() != 1280:
		push_error("[Boss] Tinggi sprite sheet harus 1280 px.")
		return

	var frames := SpriteFrames.new()

	if frames.has_animation("default"):
		frames.remove_animation("default")

	add_animation_row(frames, "idle", 0, 8.0, true)
	add_animation_row(frames, "walk", 1, 10.0, true)
	add_animation_row(frames, "attack", 2, 8.0, false)
	add_animation_row(frames, "hurt", 3, 10.0, false)
	add_animation_row(frames, "death", 4, 8.0, false)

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
		atlas.atlas = BOSS_SHEET
		atlas.region = Rect2(
			column * FRAME_WIDTH,
			row * FRAME_HEIGHT,
			FRAME_WIDTH,
			FRAME_HEIGHT
		)
		frames.add_frame(animation_name, atlas)


# ==================================================
# PHASE TWO AURA
# ==================================================

func setup_phase_aura() -> void:
	var image := Image.create(
		128,
		128,
		false,
		Image.FORMAT_RGBA8
	)

	var center := Vector2(63.5, 63.5)

	for y in range(128):
		for x in range(128):
			var distance := Vector2(x, y).distance_to(center) / 63.5
			var alpha := pow(maxf(0.0, 1.0 - distance), 2.0) * 0.65
			image.set_pixel(
				x,
				y,
				Color(1.0, 0.015, 0.06, alpha)
			)

	var aura_texture := ImageTexture.create_from_image(image)

	phase_aura = Sprite2D.new()
	phase_aura.name = "CrimsonPhaseAura"
	phase_aura.texture = aura_texture
	phase_aura.position = animated_sprite.position
	phase_aura.scale = Vector2(2.5, 1.65)
	phase_aura.z_index = -1
	phase_aura.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	var aura_material := CanvasItemMaterial.new()
	aura_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	phase_aura.material = aura_material

	phase_aura.modulate = Color(1.0, 0.12, 0.22, 0.0)
	phase_aura.visible = false
	add_child(phase_aura)


# ==================================================
# BOSS HEALTH UI
# ==================================================

func create_boss_health_ui() -> void:
	boss_ui_canvas = CanvasLayer.new()
	boss_ui_canvas.name = "BossHealthCanvas"
	boss_ui_canvas.layer = 20
	add_child(boss_ui_canvas)

	boss_ui_root = Control.new()
	boss_ui_root.name = "BossHealthRoot"
	boss_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	boss_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_ui_canvas.add_child(boss_ui_root)

	# Panel berada di kanan atas agar tidak menutupi HP/Energy Aero.
	boss_panel = PanelContainer.new()
	boss_panel.name = "BossHealthPanel"
	boss_panel.anchor_left = 1.0
	boss_panel.anchor_right = 1.0
	boss_panel.anchor_top = 0.0
	boss_panel.anchor_bottom = 0.0
	boss_panel.offset_left = -510.0
	boss_panel.offset_right = -78.0
	boss_panel.offset_top = 76.0
	boss_panel.offset_bottom = 176.0
	boss_panel.custom_minimum_size = Vector2(432.0, 100.0)
	boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	boss_panel_style = StyleBoxFlat.new()
	boss_panel_style.bg_color = Color(0.025, 0.012, 0.035, 0.96)
	boss_panel_style.border_color = Color(0.55, 0.12, 0.24, 1.0)
	boss_panel_style.set_border_width_all(1)
	boss_panel_style.border_width_top = 3
	boss_panel_style.set_corner_radius_all(10)
	boss_panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	boss_panel_style.shadow_size = 7
	boss_panel_style.shadow_offset = Vector2(0, 3)
	boss_panel_style.content_margin_left = 13.0
	boss_panel_style.content_margin_right = 13.0
	boss_panel_style.content_margin_top = 9.0
	boss_panel_style.content_margin_bottom = 9.0
	boss_panel.add_theme_stylebox_override("panel", boss_panel_style)
	boss_ui_root.add_child(boss_panel)

	var vertical := VBoxContainer.new()
	vertical.add_theme_constant_override("separation", 5)
	boss_panel.add_child(vertical)

	# Baris judul.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vertical.add_child(header)

	var boss_tag := Label.new()
	boss_tag.text = "BOSS"
	boss_tag.custom_minimum_size = Vector2(42, 20)
	boss_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	boss_tag.add_theme_font_size_override("font_size", 10)
	boss_tag.add_theme_color_override("font_color", Color(1.0, 0.82, 0.86, 1.0))
	boss_tag.add_theme_color_override("font_outline_color", Color(0.15, 0.0, 0.025, 1.0))
	boss_tag.add_theme_constant_override("outline_size", 2)
	header.add_child(boss_tag)

	boss_title_label = Label.new()
	boss_title_label.text = "CRIMSON DREADMAW"
	boss_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	boss_title_label.add_theme_font_size_override("font_size", 16)
	boss_title_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.89, 1.0))
	boss_title_label.add_theme_color_override("font_outline_color", Color(0.10, 0.0, 0.025, 1.0))
	boss_title_label.add_theme_constant_override("outline_size", 3)
	header.add_child(boss_title_label)

	boss_phase_label = Label.new()
	boss_phase_label.text = "PHASE I"
	boss_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	boss_phase_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	boss_phase_label.add_theme_font_size_override("font_size", 10)
	boss_phase_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.62, 1.0))
	header.add_child(boss_phase_label)

	# Subtitle kecil untuk memberi identitas boss.
	boss_subtitle_label = Label.new()
	boss_subtitle_label.text = "THE ANCIENT BROOD TYRANT"
	boss_subtitle_label.add_theme_font_size_override("font_size", 9)
	boss_subtitle_label.add_theme_color_override("font_color", Color(0.70, 0.58, 0.66, 1.0))
	vertical.add_child(boss_subtitle_label)

	# Health bar.
	boss_hp_bar = ProgressBar.new()
	boss_hp_bar.name = "BossHPBar"
	boss_hp_bar.min_value = 0
	boss_hp_bar.max_value = max_health
	boss_hp_bar.value = health
	boss_hp_bar.show_percentage = false
	boss_hp_bar.custom_minimum_size = Vector2(400.0, 17.0)
	boss_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var background_style := StyleBoxFlat.new()
	background_style.bg_color = Color(0.105, 0.025, 0.045, 1.0)
	background_style.border_color = Color(0.35, 0.10, 0.17, 1.0)
	background_style.set_border_width_all(1)
	background_style.set_corner_radius_all(5)
	boss_hp_bar.add_theme_stylebox_override("background", background_style)

	boss_hp_fill_style = StyleBoxFlat.new()
	boss_hp_fill_style.bg_color = Color(0.88, 0.035, 0.15, 1.0)
	boss_hp_fill_style.set_corner_radius_all(5)
	boss_hp_fill_style.shadow_color = Color(0.9, 0.015, 0.10, 0.35)
	boss_hp_fill_style.shadow_size = 3
	boss_hp_bar.add_theme_stylebox_override("fill", boss_hp_fill_style)
	vertical.add_child(boss_hp_bar)

	boss_panel.hide()
	update_boss_health_ui(false)


func update_boss_health_ui(animate: bool = true) -> void:
	if not is_instance_valid(boss_hp_bar):
		return

	boss_hp_bar.max_value = max_health
	boss_hp_label_update()

	if boss_hp_tween and boss_hp_tween.is_running():
		boss_hp_tween.kill()

	if animate:
		boss_hp_tween = create_tween()
		boss_hp_tween.tween_property(
			boss_hp_bar,
			"value",
			float(health),
			0.18
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		boss_hp_bar.value = health

	if is_instance_valid(boss_phase_label):
		boss_phase_label.text = "PHASE II" if phase_two else "PHASE I"

	if is_instance_valid(boss_hp_fill_style):
		boss_hp_fill_style.bg_color = (
			Color(1.0, 0.015, 0.30, 1.0)
			if phase_two
			else Color(0.88, 0.035, 0.15, 1.0)
		)


func boss_hp_label_update() -> void:
	if is_instance_valid(boss_hp_label):
		boss_hp_label.text = str(health) + " / " + str(max_health)


func connect_player_game_over_signal() -> void:
	var found_player := get_tree().get_first_node_in_group("player")
	if not is_instance_valid(found_player):
		return

	player = found_player as Node2D

	if found_player.has_signal("player_died"):
		var callback := Callable(self, "_on_player_game_over")
		if not found_player.is_connected("player_died", callback):
			found_player.connect("player_died", callback)
		player_death_signal_connected = true

	if _object_has_property(found_player, "is_dead"):
		if bool(found_player.get("is_dead")):
			_on_player_game_over()


func _process(_delta: float) -> void:
	# Fallback ini menyembunyikan bar segera saat Player mulai Game Over,
	# tidak perlu menunggu animasi death selesai dan signal dipancarkan.
	if boss_ui_hidden_for_game_over:
		return

	if not is_instance_valid(player):
		connect_player_game_over_signal()
		return

	if _object_has_property(player, "is_dead"):
		if bool(player.get("is_dead")):
			_on_player_game_over()


func _on_player_game_over() -> void:
	if boss_ui_hidden_for_game_over:
		return

	boss_ui_hidden_for_game_over = true

	if is_instance_valid(boss_ui_canvas):
		boss_ui_canvas.hide()

	if is_instance_valid(boss_panel):
		boss_panel.hide()

	# Hentikan serangan Boss ketika layar Game Over muncul.
	velocity = Vector2.ZERO
	set_physics_process(false)

	print("[Boss] Health bar disembunyikan karena Player Game Over.")


# ==================================================
# PHYSICS PROCESS
# ==================================================

func _physics_process(delta: float) -> void:
	if is_defeated:
		return

	# Gravitasi tetap aktif, termasuk saat tidur dan recovery.
	if not is_on_floor():
		velocity.y += gravity * delta
	elif velocity.y > 0.0:
		velocity.y = 0.0

	# Boss tidur sampai Kroco benar-benar habis.
	if state == BossState.DORMANT:
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
		move_and_slide()
		apply_arena_bounds()
		check_dormant_condition(delta)
		return

	# Animasi bangkit.
	if state == BossState.AWAKENING:
		velocity.x = 0.0
		update_awakening(delta)
		move_and_slide()
		apply_arena_bounds()
		return

	# Skill cooldown tetap berjalan di luar mode tidur/bangkit.
	attack_cooldown_timer = maxf(
		attack_cooldown_timer - delta,
		0.0
	)

	player = find_player()

	if is_instance_valid(player):
		update_facing_direction()

	match state:
		BossState.IDLE, BossState.CHASE:
			update_neutral_state(delta)

		BossState.CHARGE_WINDUP:
			update_charge_windup(delta)

		BossState.CHARGE:
			update_charge(delta)

		BossState.BROODQUAKE:
			update_broodquake(delta)

		BossState.RECOVERY:
			update_recovery(delta)

		BossState.HURT:
			update_hurt(delta)

		BossState.DEAD:
			velocity = Vector2.ZERO

	move_and_slide()

	var touched_boundary := apply_arena_bounds()

	if state == BossState.CHARGE:
		check_charge_hit()
		if touched_boundary or is_on_wall():
			finish_attack()


# ==================================================
# COUNT LIVING MINIONS
# ==================================================

func count_alive_minions() -> int:
	var scene_root := get_tree().current_scene

	if scene_root == null:
		return 0

	var candidates := scene_root.find_children(
		"*",
		"Node2D",
		true,
		false
	)

	var alive_count: int = 0

	for enemy in candidates:
		if enemy == self:
			continue

		if enemy.is_in_group("bosses"):
			continue

		if enemy.is_queued_for_deletion():
			continue

		if not enemy.has_method("apply_bubble_damage"):
			continue

		if _object_has_property(enemy, "is_defeated"):
			if bool(enemy.get("is_defeated")):
				continue

		if _object_has_property(enemy, "is_trapped"):
			if bool(enemy.get("is_trapped")):
				continue

		if _object_has_property(enemy, "health"):
			if int(enemy.get("health")) <= 0:
				continue

		alive_count += 1

	return alive_count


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
# DORMANT CONDITION
# ==================================================

func check_dormant_condition(delta: float) -> void:
	dormant_scan_timer += delta

	if dormant_scan_timer < dormant_scan_interval:
		return

	dormant_scan_timer = 0.0

	var remaining := count_alive_minions()

	if remaining > 0:
		has_seen_minions = true

		if remaining != last_minion_count:
			last_minion_count = remaining
			print("[Boss] Kroco tersisa: ", remaining)

		return

	# Mencegah Boss bangun jika tidak menemukan Kroco sejak awal.
	if has_seen_minions:
		awaken_boss()
	else:
		if last_minion_count != 0:
			print("[Boss] Menunggu Kroco terdeteksi.")
			last_minion_count = 0


# ==================================================
# AWAKEN BOSS
# ==================================================

func awaken_boss() -> void:
	if state != BossState.DORMANT:
		return

	state = BossState.AWAKENING
	state_timer = awakening_duration
	attack_cooldown_timer = 2.0

	animated_sprite.speed_scale = 1.0
	animated_sprite.modulate = Color.WHITE
	animated_sprite.play("idle")

	if is_instance_valid(boss_panel):
		boss_panel.show()

	update_boss_health_ui()
	boss_awakened.emit()

	print("===================================")
	print("[Boss] CRIMSON DREADMAW AWAKENED!")
	print("[Boss] BOSS BATTLE STARTED!")
	print("===================================")


func update_awakening(delta: float) -> void:
	state_timer -= delta
	play_animation("idle")

	var pulse := (
		0.75
		+ absf(sin(float(Time.get_ticks_msec()) / 130.0)) * 0.25
	)

	animated_sprite.modulate = Color(1.0, pulse, pulse, 1.0)

	if state_timer <= 0.0:
		state = BossState.IDLE
		attack_cooldown_timer = 1.8
		animated_sprite.modulate = Color.WHITE
		print("[Boss] Crimson Dreadmaw ready to fight!")


# ==================================================
# ARENA BOUNDARIES
# ==================================================

func apply_arena_bounds() -> bool:
	var previous_x := global_position.x

	global_position.x = clampf(
		global_position.x,
		arena_left_x,
		arena_right_x
	)

	var touched_boundary := not is_equal_approx(
		previous_x,
		global_position.x
	)

	if touched_boundary:
		velocity.x = 0.0

	return touched_boundary


# ==================================================
# FIND PLAYER AND PASS-THROUGH
# ==================================================

func find_player() -> Node2D:
	if is_instance_valid(player):
		register_player_collision_exception(player)
		return player

	for candidate in get_tree().get_nodes_in_group(player_group):
		if candidate is Node2D:
			player = candidate as Node2D
			register_player_collision_exception(player)
			return player

	return null


func register_player_collision_exception(target: Node2D) -> void:
	if not target is PhysicsBody2D:
		return

	var target_body := target as PhysicsBody2D

	if player_collision_exception == target_body:
		return

	if is_instance_valid(player_collision_exception):
		remove_collision_exception_with(player_collision_exception)

	add_collision_exception_with(target_body)
	player_collision_exception = target_body


func update_facing_direction() -> void:
	if not is_instance_valid(player):
		return

	animated_sprite.flip_h = (
		player.global_position.x < global_position.x
	)


# ==================================================
# IDLE / CHASE / ATTACK SELECTION
# ==================================================

func update_neutral_state(delta: float) -> void:
	if not is_instance_valid(player):
		state = BossState.IDLE
		velocity.x = move_toward(velocity.x, 0.0, walk_speed * delta)
		play_animation("idle")
		return

	# Boss tidak mengejar Player ke luar arena.
	if (
		player.global_position.x < arena_left_x
		or player.global_position.x > arena_right_x
	):
		state = BossState.IDLE
		velocity.x = 0.0
		play_animation("idle")
		return

	var distance_y := absf(
		player.global_position.y - global_position.y
	)

	if distance_y > detection_vertical_range:
		state = BossState.IDLE
		velocity.x = 0.0
		play_animation("idle")
		return

	var distance_x := absf(
		player.global_position.x - global_position.x
	)

	if distance_x > detection_range:
		state = BossState.IDLE
		velocity.x = 0.0
		play_animation("idle")
		return

	# Boss hanya menyerang ketika cooldown selesai.
	if attack_cooldown_timer <= 0.0 and is_on_floor():
		if distance_x <= slam_range:
			start_broodquake()
			return
		elif distance_x <= 600.0:
			start_crimson_charge()
			return

	# Selama cooldown biasa, Boss boleh mengejar dengan kecepatan normal.
	if distance_x > stop_distance:
		state = BossState.CHASE

		var direction := signf(
			player.global_position.x - global_position.x
		)

		var speed := walk_speed
		if phase_two:
			speed *= 1.35

		velocity.x = direction * speed
		play_animation("walk")
	else:
		state = BossState.IDLE
		velocity.x = move_toward(
			velocity.x,
			0.0,
			walk_speed * 4.0 * delta
		)
		play_animation("idle")


# ==================================================
# CRIMSON CHARGE
# ==================================================

func start_crimson_charge() -> void:
	if not is_instance_valid(player):
		return

	charge_direction = signf(
		player.global_position.x - global_position.x
	)

	if charge_direction == 0.0:
		return

	state = BossState.CHARGE_WINDUP
	state_timer = charge_windup
	charge_hit_done = false
	velocity.x = 0.0
	animated_sprite.speed_scale = 1.0
	animated_sprite.modulate = get_visual_tint()
	play_animation("idle")

	print("[Boss] Crimson Charge preparing!")


func update_charge_windup(delta: float) -> void:
	state_timer -= delta

	velocity.x = move_toward(
		velocity.x,
		0.0,
		900.0 * delta
	)

	var pulse := (
		0.75
		+ absf(sin(float(Time.get_ticks_msec()) / 100.0)) * 0.25
	)

	animated_sprite.modulate = Color(
		1.0,
		pulse * 0.65,
		pulse * 0.65,
		1.0
	)

	if state_timer <= 0.0:
		state = BossState.CHARGE
		state_timer = charge_duration
		animated_sprite.modulate = get_visual_tint()
		animated_sprite.speed_scale = (
			2.0 if not phase_two else 2.6
		)
		play_animation("walk")
		print("[Boss] CRIMSON CHARGE!")


func update_charge(delta: float) -> void:
	state_timer -= delta

	var speed := charge_speed
	if phase_two:
		speed *= 1.3

	velocity.x = charge_direction * speed

	if state_timer <= 0.0:
		finish_attack()


func check_charge_hit() -> void:
	if charge_hit_done:
		return

	if not is_instance_valid(player):
		return

	var distance_x := absf(
		player.global_position.x - global_position.x
	)

	var distance_y := absf(
		player.global_position.y - global_position.y
	)

	if distance_x <= charge_hit_range and distance_y <= 110.0:
		charge_hit_done = true

		var damage := charge_damage
		if phase_two:
			damage += 1

		damage_player(damage, &"Crimson Charge")


# ==================================================
# BROODQUAKE
# ==================================================

func start_broodquake() -> void:
	state = BossState.BROODQUAKE
	state_timer = slam_duration
	slam_hit_done = false
	velocity.x = 0.0
	animated_sprite.speed_scale = (
		1.0 if not phase_two else 1.2
	)
	play_animation("attack")

	print("[Boss] BROODQUAKE PREPARING!")


func update_broodquake(delta: float) -> void:
	state_timer -= delta

	velocity.x = move_toward(
		velocity.x,
		0.0,
		1200.0 * delta
	)

	if not slam_hit_done:
		if state_timer <= (slam_duration - slam_impact_time):
			slam_hit_done = true

			if is_instance_valid(player):
				var distance_x := absf(
					player.global_position.x - global_position.x
				)

				var distance_y := absf(
					player.global_position.y - global_position.y
				)

				if distance_x <= slam_range and distance_y <= 140.0:
					var damage := slam_damage
					if phase_two:
						damage += 1
					damage_player(damage, &"Broodquake")

			print("[Boss] BROODQUAKE IMPACT!")

	if state_timer <= 0.0:
		finish_attack()


# ==================================================
# ATTACK RECOVERY WINDOW
# ==================================================

func finish_attack() -> void:
	if is_defeated:
		return

	state = BossState.RECOVERY

	recovery_timer = (
		phase_two_recovery_duration
		if phase_two
		else recovery_duration
	)

	attack_cooldown_timer = (
		phase_two_attack_cooldown
		if phase_two
		else attack_cooldown
	)

	velocity.x = 0.0
	animated_sprite.speed_scale = 1.0
	animated_sprite.modulate = get_visual_tint()
	play_animation("idle")

	print(
		"[Boss] Recovery window: ",
		recovery_timer,
		" detik."
	)


func update_recovery(delta: float) -> void:
	# Selama recovery Boss benar-benar berhenti.
	# Dia tidak mengejar, tidak bergerak, dan tidak mengeluarkan skill.
	recovery_timer = maxf(
		recovery_timer - delta,
		0.0
	)

	velocity.x = move_toward(
		velocity.x,
		0.0,
		1200.0 * delta
	)

	play_animation("idle")

	if recovery_timer <= 0.0:
		state = BossState.IDLE
		print("[Boss] Recovery selesai. Boss kembali aktif.")


# ==================================================
# PLAYER DAMAGE
# ==================================================

func damage_player(
	damage: int,
	attack_name: StringName
) -> void:
	if not is_instance_valid(player):
		return

	if not player.has_method("take_damage"):
		push_warning("[Boss] Player.take_damage() tidak ditemukan.")
		return

	player.call(
		"take_damage",
		damage,
		self
	)

	player_hit.emit(
		player,
		damage,
		attack_name
	)

	print(
		"[Boss] Player terkena ",
		attack_name,
		" damage: ",
		damage
	)


# ==================================================
# HURT FLASH - BOSS RED HIT EFFECT
# ==================================================

func play_hurt_feedback() -> void:
	if not is_instance_valid(animated_sprite):
		return

	if hurt_flash_tween and hurt_flash_tween.is_running():
		hurt_flash_tween.kill()

	animated_sprite.modulate = Color(1.7, 0.08, 0.08, 1.0)

	hurt_flash_tween = create_tween()
	hurt_flash_tween.tween_property(
		animated_sprite,
		"modulate",
		get_visual_tint(),
		0.17
	)


# ==================================================
# HURT STATE
# ==================================================

func update_hurt(delta: float) -> void:
	state_timer -= delta

	velocity.x = move_toward(
		velocity.x,
		0.0,
		600.0 * delta
	)

	if state_timer <= 0.0:
		state = BossState.IDLE
		animated_sprite.modulate = get_visual_tint()
		play_animation("idle")


# ==================================================
# BUBBLE DAMAGE
# Boss never enters the normal bubble-capture state.
# ==================================================

func apply_bubble_damage(damage: int = 1) -> bool:
	if (
		state == BossState.DORMANT
		or state == BossState.AWAKENING
		or state == BossState.DEAD
	):
		return false

	if is_defeated or is_trapped:
		return false

	if damage <= 0:
		return false

	health = maxi(
		health - damage,
		0
	)

	health_changed.emit(
		health,
		max_health
	)

	update_boss_health_ui()
	play_hurt_feedback()

	print(
		"[Boss] Bubble Hit! HP: ",
		health,
		"/",
		max_health
	)

	# Hit terakhir harus mengembalikan TRUE agar BubbleProjectile
	# menjalankan capture effect yang sama seperti HollowCrawler.
	if health <= 0:
		_begin_final_bubble_capture()
		return true

	check_phase_two()

	if (
		state != BossState.CHARGE
		and state != BossState.CHARGE_WINDUP
		and state != BossState.BROODQUAKE
		and state != BossState.AWAKENING
		and state != BossState.RECOVERY
	):
		state = BossState.HURT
		state_timer = hurt_duration
		animated_sprite.speed_scale = 1.0
		play_animation("hurt")

	return false


# ==================================================
# FINAL HIT: BOSS BUBBLE CAPTURE
# Meniru mekanisme final hit HollowCrawler.
# BubbleProjectile akan memanggil defeat_enemy() setelah bubble pecah.
# ==================================================

func _begin_final_bubble_capture() -> void:
	if is_trapped or is_defeated:
		return

	is_trapped = true
	state = BossState.DEAD
	velocity = Vector2.ZERO
	set_physics_process(false)

	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)

	# Hilangkan bar saat Boss sudah tertangkap dan HP mencapai nol.
	if is_instance_valid(boss_panel):
		boss_panel.hide()

	if hurt_flash_tween and hurt_flash_tween.is_running():
		hurt_flash_tween.kill()

	if phase_aura_tween and phase_aura_tween.is_running():
		phase_aura_tween.kill()

	if capture_tween and capture_tween.is_running():
		capture_tween.kill()

	if is_instance_valid(phase_aura):
		phase_aura.visible = false

	# Efek cyan dan membesar seperti HollowCrawler.
	if is_instance_valid(animated_sprite):
		capture_tween = create_tween()
		capture_tween.set_parallel(true)
		capture_tween.set_trans(Tween.TRANS_BACK)
		capture_tween.set_ease(Tween.EASE_OUT)

		capture_tween.tween_property(
			animated_sprite,
			"modulate",
			Color(0.4, 1.0, 1.0, 1.0),
			0.15
		)

		capture_tween.tween_property(
			animated_sprite,
			"scale",
			base_sprite_scale * 1.10,
			0.15
		)

	print("[Boss] Final Bubble Hit! Crimson Dreadmaw tertangkap!")


# ==================================================
# PHASE TWO
# ==================================================

func check_phase_two() -> void:
	if phase_two:
		return

	if float(health) / float(max_health) <= 0.5:
		enter_phase_two()


func enter_phase_two() -> void:
	if phase_two:
		return

	phase_two = true
	phase_two_started.emit()

	print("===================================")
	print("[Boss] CRIMSON AWAKENING!")
	print("[Boss] PHASE TWO ACTIVATED!")
	print("===================================")

	if phase_transition_tween and phase_transition_tween.is_running():
		phase_transition_tween.kill()

	phase_transition_tween = create_tween()
	phase_transition_tween.set_parallel(true)

	phase_transition_tween.tween_property(
		animated_sprite,
		"scale",
		base_sprite_scale * 1.12,
		0.35
	).set_trans(
		Tween.TRANS_BACK
	).set_ease(
		Tween.EASE_OUT
	)

	phase_transition_tween.tween_property(
		animated_sprite,
		"modulate",
		Color(1.45, 0.28, 0.38, 1.0),
		0.35
	)

	animated_sprite.position.y = sprite_vertical_offset - 3.0

	if is_instance_valid(phase_aura):
		phase_aura.visible = true
		phase_aura.modulate.a = 0.35

		if phase_aura_tween and phase_aura_tween.is_running():
			phase_aura_tween.kill()

		phase_aura_tween = create_tween()
		phase_aura_tween.set_loops()

		phase_aura_tween.tween_property(
			phase_aura,
			"modulate:a",
			0.95,
			0.35
		)

		phase_aura_tween.tween_property(
			phase_aura,
			"modulate:a",
			0.38,
			0.35
		)

	if is_instance_valid(boss_hp_fill_style):
		boss_hp_fill_style.bg_color = Color(
			1.0,
			0.015,
			0.30,
			1.0
		)

	if is_instance_valid(boss_panel_style):
		boss_panel_style.border_color = Color(
			1.0,
			0.08,
			0.28,
			1.0
		)

	if is_instance_valid(boss_phase_label):
		boss_phase_label.text = "PHASE II"
		boss_phase_label.add_theme_color_override(
			"font_color",
			Color(1.0, 0.25, 0.38, 1.0)
		)

	update_boss_health_ui()


func get_visual_tint() -> Color:
	if phase_two:
		return Color(1.45, 0.28, 0.38, 1.0)

	return Color.WHITE


# ==================================================
# BOSS DEFEAT
# ==================================================

func defeat_enemy() -> void:
	if is_defeated:
		return

	is_defeated = true
	is_trapped = true
	state = BossState.DEAD
	health = 0
	velocity = Vector2.ZERO
	set_physics_process(false)

	if is_instance_valid(boss_ui_canvas):
		boss_ui_canvas.hide()

	if is_instance_valid(boss_panel):
		boss_panel.hide()

	if hurt_flash_tween and hurt_flash_tween.is_running():
		hurt_flash_tween.kill()

	if phase_transition_tween and phase_transition_tween.is_running():
		phase_transition_tween.kill()

	if phase_aura_tween and phase_aura_tween.is_running():
		phase_aura_tween.kill()

	if capture_tween and capture_tween.is_running():
		capture_tween.kill()

	if is_instance_valid(phase_aura):
		phase_aura.visible = false

	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)

	animated_sprite.scale = base_sprite_scale
	animated_sprite.position = Vector2(0, sprite_vertical_offset)
	animated_sprite.modulate = Color.WHITE
	animated_sprite.speed_scale = 1.0

	health_changed.emit(health, max_health)
	update_boss_health_ui()

	play_animation("death")
	boss_defeated.emit()

	print("===================================")
	print("[Boss] CRIMSON DREADMAW DEFEATED!")
	print("===================================")

	remove_after_death()


func remove_after_death() -> void:
	if (
		animated_sprite.sprite_frames != null
		and animated_sprite.sprite_frames.has_animation("death")
		and animated_sprite.sprite_frames.get_frame_count("death") > 0
	):
		animated_sprite.play("death")
		await animated_sprite.animation_finished
	else:
		await get_tree().create_timer(1.0).timeout

	if is_instance_valid(self):
		queue_free()


# ==================================================
# PLAY ANIMATION
# ==================================================

func play_animation(animation_name: StringName) -> void:
	if animated_sprite.sprite_frames == null:
		return

	if not animated_sprite.sprite_frames.has_animation(animation_name):
		return

	if animated_sprite.animation == animation_name:
		if animated_sprite.is_playing():
			return

	animated_sprite.play(animation_name)
