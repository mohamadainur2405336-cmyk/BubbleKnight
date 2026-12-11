
extends CharacterBody2D

# ============================================================
# PRISM WARDEN - LEVEL 2 BOSS
# Godot 4.7.2
# ============================================================

signal health_changed(current_health: int, maximum_health: int)
signal boss_awakened
signal boss_defeated
signal phase_two_started
signal player_hit(target: Node2D, damage: int, attack_name: StringName)

# ============================================================
# ANIMATION
# ============================================================

const SHEET_PATH := "res://assets/boss/prism_warden_spritesheet.png"
const FRAME_WIDTH := 256
const FRAME_HEIGHT := 256
const FRAME_COLUMNS := 8

const SPRITE_IDLE := "idle"
const SPRITE_TELEPORT := "teleport"
const SPRITE_ATTACK := "attack"
const SPRITE_HURT := "hurt"
const SPRITE_DEATH := "death"

# ============================================================
# BOSS STATE
# ============================================================

enum BossState {
	DORMANT,
	AWAKENING,
	IDLE,
	TELEPORT,
	VOID_BEAM_CHARGE,
	VOID_BEAM_ACTIVE,
	RECOVERY,
	HURT,
	DEAD
}

var state: int = BossState.DORMANT

# ============================================================
# BOSS SETTINGS
# ============================================================

@export_group("Boss Statistics")

@export var max_health: int = 30

@export_group("Exit Portal")
@export var next_level_scene: PackedScene

var health: int = 20

var is_defeated: bool = false
var is_trapped: bool = false
var phase_two: bool = false

# ============================================================
# ARENA
# ============================================================

@export_group("Arena Settings")

@export var arena_left_world_x: float = 1250.0
@export var arena_right_world_x: float = 1870.0

var hover_base_y: float = 0.0
var hover_clock: float = 0.0

# ============================================================
# PLAYER
# ============================================================

@export_group("Player Detection")

@export var player_group: StringName = &"player"

var player: Node2D = null
var player_collision_exception: PhysicsBody2D = null

@export_group("Boss Movement")
@export var chase_speed: float = 115.0
@export var stop_distance: float = 150.0

@export_group("Boss Flight Cycle")

@export_range(1.0, 12.0, 0.5)
var ground_phase_duration: float = 10.0

@export_range(1.0, 10.0, 0.5)
var flight_phase_duration: float = 3.0

@export_range(60.0, 260.0, 5.0)
var flight_height: float = 145.0

@export_range(60.0, 360.0, 5.0)
var flight_vertical_speed: float = 240.0

var is_flying: bool = false
var is_landing: bool = false
var flight_cycle_timer: float =65.0

# ============================================================
# ATTACK SETTINGS
# ============================================================

@export_group("Attack Rhythm")

@export var normal_attack_cooldown: float = 3.0
@export var phase_two_attack_cooldown: float = 3.0

@export var recovery_duration: float = 0.85
@export var phase_two_recovery_duration: float = 0.60

var attack_cooldown_timer: float = 2.0
var state_timer: float = 0.0
var attack_counter: int = 0

# ============================================================
# VOID BEAM / PRISM VOID ORB
# ============================================================

@export_group("Void Beam")

@export var beam_damage: int = 2
@export var beam_charge_duration: float = 0.28
@export var beam_active_duration: float = 0.16

@export var beam_max_range: float = 1800.0
@export var void_orb_projectile_speed: float = 500.0

# Phase II triple-shot spread.
@export_range(1.0, 20.0, 0.5)
var phase_two_spread_degrees: float = 8.0

const PRISM_VOID_ORB_SCENE: PackedScene = preload(
	"res://scenes/projectiles/prism_void_orb.tscn"
)

var void_orb_projectiles: Array[Node2D] = []

var beam_start: Vector2 = Vector2.ZERO
var beam_hit_done: bool = false

# ============================================================
# TELEPORT
# ============================================================

var teleport_target_x: float = 0.0
var teleport_moved: bool = false
var attacks_since_teleport: int = 0

const TELEPORT_DURATION: float = 0.42

# ============================================================
# AWAKENING
# ============================================================

@export_group("Boss Awakening")

@export var minion_scan_interval: float = 0.3
@export var awakening_duration: float = 1.5

var minion_scan_timer: float = 0.0
var has_seen_minions: bool = false

# ============================================================
# VISUAL
# ============================================================

var animated_sprite: AnimatedSprite2D
var collision_shape: CollisionShape2D

var original_sprite_scale: Vector2 = Vector2.ONE
var phase_aura: Polygon2D

var hurt_tween: Tween

# ============================================================
# BOSS UI
# ============================================================

var boss_canvas: CanvasLayer
var boss_panel: PanelContainer

var boss_title: Label
var boss_phase_label: Label
var boss_health_label: Label

var boss_hp_bar: ProgressBar
var boss_hp_fill_style: StyleBoxFlat
var boss_hp_tween: Tween


# ============================================================
# READY
# ============================================================

func _ready() -> void:

	add_to_group("mobs")
	add_to_group("bosses")

	max_health = maxi(max_health, 1)
	health = max_health

	hover_base_y = global_position.y
	flight_cycle_timer = ground_phase_duration
	is_flying = false
	is_landing = false

	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	collision_layer = 1
	collision_mask = 1

	animated_sprite = get_node_or_null(
		"AnimatedSprite2D"
	) as AnimatedSprite2D

	collision_shape = get_node_or_null(
		"CollisionShape2D"
	) as CollisionShape2D

	if animated_sprite == null:

		push_error(
			"[Prism Warden] AnimatedSprite2D tidak ditemukan."
		)

		set_physics_process(false)
		return

	if collision_shape == null:

		push_error(
			"[Prism Warden] CollisionShape2D tidak ditemukan."
		)

		set_physics_process(false)
		return

	if not setup_animations():

		set_physics_process(false)
		return

	setup_collision()
	setup_phase_aura()
	create_boss_health_ui()

	call_deferred("_lock_level_exit")

	animated_sprite.play(SPRITE_IDLE)
	animated_sprite.speed_scale = 0.8

	call_deferred("_find_player")

	print("====================================")
	print("[Prism Warden] Initialized.")
	print("[Prism Warden] HP: ", health)
	print("[Prism Warden] Waiting for minions.")
	print("====================================")


# ============================================================
# SETUP ANIMATIONS
# ============================================================

func setup_animations() -> bool:

	var texture: Texture2D = load(SHEET_PATH) as Texture2D

	if texture == null:
		push_error("Prism Warden spritesheet utama tidak ditemukan!")
		return false

	if texture.get_width() < FRAME_WIDTH * FRAME_COLUMNS or texture.get_height() < FRAME_HEIGHT * 5:
		push_error("Ukuran spritesheet utama tidak sesuai! Minimal 2048 x 1280.")
		return false

	var frames := SpriteFrames.new()

	if frames.has_animation("default"):
		frames.remove_animation("default")

	add_animation(frames, SPRITE_IDLE, 0, 8.0, true, texture)
	add_animation(frames, SPRITE_TELEPORT, 1, 10.0, false, texture)
	add_animation(frames, SPRITE_ATTACK, 2, 10.0, false, texture)
	add_animation(frames, SPRITE_HURT, 3, 10.0, false, texture)
	add_animation(frames, SPRITE_DEATH, 4, 8.0, false, texture)

	animated_sprite.sprite_frames = frames

	if not animated_sprite.animation_finished.is_connected(_on_animation_finished):
		animated_sprite.animation_finished.connect(_on_animation_finished)

	animated_sprite.centered = true
	animated_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	original_sprite_scale = animated_sprite.scale

	return true


func add_animation(
	frames: SpriteFrames,
	animation_name: StringName,
	row: int,
	fps: float,
	loop: bool,
	texture: Texture2D
) -> void:

	frames.add_animation(animation_name)

	frames.set_animation_speed(
		animation_name,
		fps
	)

	frames.set_animation_loop(
		animation_name,
		loop
	)

	for column in range(FRAME_COLUMNS):

		var atlas := AtlasTexture.new()

		atlas.atlas = texture
		atlas.filter_clip = true

		atlas.region = Rect2(
			column * FRAME_WIDTH,
			row * FRAME_HEIGHT,
			FRAME_WIDTH,
			FRAME_HEIGHT
		)

		frames.add_frame(
			animation_name,
			atlas
		)


# ============================================================
# SETUP COLLISION
# ============================================================

func setup_collision() -> void:

	if collision_shape.shape == null:

		var rectangle := RectangleShape2D.new()

		rectangle.size = Vector2(110.0, 100.0)

		collision_shape.shape = rectangle

	collision_shape.disabled = false


# ============================================================
# PHASE AURA
# ============================================================

func setup_phase_aura() -> void:

	phase_aura = Polygon2D.new()

	phase_aura.name = "PrismPhaseAura"

	var points := PackedVector2Array()

	for i in range(32):

		var angle := TAU * float(i) / 32.0

		var radius := (
			120.0 if i % 2 == 0
			else 95.0
		)

		points.append(
			Vector2(
				cos(angle) * radius,
				sin(angle) * radius
			)
		)

	phase_aura.polygon = points

	phase_aura.color = Color(
		0.55,
		0.08,
		1.0,
		0.25
	)

	phase_aura.position = Vector2(0, -40)
	phase_aura.z_index = -1
	phase_aura.visible = false

	add_child(phase_aura)


# ============================================================
# FIND PLAYER
# ============================================================

func _find_player() -> void:

	var found: Node = get_tree().get_first_node_in_group(player_group)

	if found is Node2D:

		player = found as Node2D

		if player is PhysicsBody2D:

			var body: PhysicsBody2D = player as PhysicsBody2D

			if player_collision_exception != body:

				if is_instance_valid(player_collision_exception):
					remove_collision_exception_with(player_collision_exception)

				add_collision_exception_with(body)
				player_collision_exception = body


# ============================================================
# PROCESS
# ============================================================

func _process(_delta: float) -> void:

	if is_defeated:
		return

	if is_instance_valid(player) and _object_has_property(player, "is_dead"):

		if bool(player.get("is_dead")):

			if is_instance_valid(boss_canvas):
				boss_canvas.hide()

			elif is_instance_valid(boss_panel):
				boss_panel.hide()

			set_physics_process(false)
			return

	if phase_two and is_instance_valid(phase_aura):

		phase_aura.color.a = (
			0.22
			+ absf(sin(float(Time.get_ticks_msec()) / 350.0)) * 0.20
		)

	update_void_orb_projectile_references()


# ============================================================
# PHYSICS
# ============================================================

func _physics_process(delta: float) -> void:

	if is_defeated or is_trapped:
		return

	hover_clock += delta

	if (
		state != BossState.DORMANT
		and state != BossState.AWAKENING
		and state != BossState.DEAD
	):
		update_flight_cycle(delta)

	if not is_instance_valid(player):
		_find_player()

	match state:

		BossState.DORMANT:
			check_dormant_condition(delta)

		BossState.AWAKENING:
			update_awakening(delta)

		BossState.IDLE:
			update_idle(delta)

		BossState.TELEPORT:
			update_teleport(delta)

		BossState.VOID_BEAM_CHARGE:
			update_void_beam_charge(delta)

		BossState.VOID_BEAM_ACTIVE:
			update_void_beam_active(delta)

		BossState.RECOVERY:
			update_recovery(delta)

		BossState.HURT:
			update_hurt(delta)

		BossState.DEAD:
			velocity = Vector2.ZERO


# ============================================================
# TIMED GROUND / FLIGHT CYCLE
# ============================================================

func update_flight_cycle(delta: float) -> void:

	if not is_flying:

		global_position.y = move_toward(
			global_position.y,
			hover_base_y,
			flight_vertical_speed * delta
		)

		flight_cycle_timer -= delta

		if flight_cycle_timer <= 0.0:

			is_flying = true
			is_landing = false
			flight_cycle_timer = flight_phase_duration

			print("[Prism Warden] TAKEOFF! Boss is temporarily invulnerable.")

		return

	if not is_landing:

		flight_cycle_timer -= delta

		var flying_y := hover_base_y - flight_height

		global_position.y = move_toward(
			global_position.y,
			flying_y,
			flight_vertical_speed * delta
		)

		if flight_cycle_timer <= 0.0:

			is_landing = true

			print("[Prism Warden] LANDING! Preparing to become vulnerable.")

	else:

		global_position.y = move_toward(
			global_position.y,
			hover_base_y,
			flight_vertical_speed * delta
		)

		if absf(global_position.y - hover_base_y) <= 2.0:

			global_position.y = hover_base_y

			is_flying = false
			is_landing = false

			flight_cycle_timer = (
				ground_phase_duration * 0.8
				if phase_two
				else ground_phase_duration
			)

			print("[Prism Warden] LANDED! Boss is vulnerable to Aero's bubbles.")


# ============================================================
# COUNT LIVING MINIONS
# ============================================================

func count_alive_minions() -> int:

	var scene := get_tree().current_scene

	if scene == null:
		return 0

	var candidates := scene.find_children(
		"*",
		"CharacterBody2D",
		true,
		false
	)

	var count := 0

	for enemy in candidates:

		if enemy == self:
			continue

		if enemy.is_in_group("bosses"):
			continue

		if not enemy.has_method("apply_bubble_damage"):
			continue

		if _object_has_property(enemy, "is_trapped"):

			if bool(enemy.get("is_trapped")):
				continue

		if _object_has_property(enemy, "is_defeated"):

			if bool(enemy.get("is_defeated")):
				continue

		if _object_has_property(enemy, "health"):

			if int(enemy.get("health")) <= 0:
				continue

		count += 1

	return count


func check_dormant_condition(delta: float) -> void:

	minion_scan_timer += delta

	if minion_scan_timer < minion_scan_interval:
		return

	minion_scan_timer = 0.0

	var remaining := count_alive_minions()

	if remaining > 0:

		has_seen_minions = true
		return

	if has_seen_minions:

		awaken_boss()


# ============================================================
# AWAKENING
# ============================================================

func awaken_boss() -> void:

	if state != BossState.DORMANT:
		return

	state = BossState.AWAKENING
	state_timer = awakening_duration
	attack_cooldown_timer = 0.8

	is_flying = false
	is_landing = false
	global_position.y = hover_base_y
	flight_cycle_timer = ground_phase_duration

	animated_sprite.speed_scale = 1.0
	animated_sprite.modulate = Color.WHITE

	play_animation(SPRITE_IDLE, true)

	if is_instance_valid(boss_canvas):
		boss_canvas.show()

	if is_instance_valid(boss_panel):
		boss_panel.show()

	update_boss_health_ui(false)
	boss_awakened.emit()

	print("====================================")
	print("[Prism Warden] THE CRYSTAL AWAKENS!")
	print("[Prism Warden] BOSS BATTLE STARTED!")
	print("====================================")


func update_awakening(delta: float) -> void:

	state_timer -= delta

	var pulse := (
		0.7
		+ absf(sin(float(Time.get_ticks_msec()) / 110.0)) * 0.3
	)

	animated_sprite.modulate = Color(
		pulse,
		0.65,
		1.0,
		1.0
	)

	play_animation(SPRITE_IDLE)

	if state_timer <= 0.0:

		state = BossState.IDLE

		animated_sprite.modulate = Color.WHITE

		attack_cooldown_timer = 0.8

		print("[Prism Warden] Ready to fight!")


# ============================================================
# IDLE AND ATTACK SELECTION
# ============================================================

func update_idle(delta: float) -> void:

	if not is_instance_valid(player):

		play_animation(SPRITE_IDLE)
		return

	update_facing_direction()
	move_toward_player(delta)

	if attack_cooldown_timer > 0.0:

		attack_cooldown_timer = maxf(
			attack_cooldown_timer - delta,
			0.0
		)

		play_animation(SPRITE_IDLE)
		return

	select_next_attack()


func move_toward_player(delta: float) -> void:

	if not is_instance_valid(player):
		return

	var distance_x: float = (
		player.global_position.x - global_position.x
	)

	if absf(distance_x) <= stop_distance:
		return

	var direction: float = signf(distance_x)

	var target_x: float = (
		player.global_position.x - direction * stop_distance
	)

	global_position.x = move_toward(
		global_position.x,
		target_x,
		chase_speed * delta
	)


func select_next_attack() -> void:

	# Tidak ada lagi serangan dari lantai atau Prism Shield.
	# Serangan utama boss adalah Prism Void Orb.

	var blink_interval: int = 1 if phase_two else 2

	if attacks_since_teleport >= blink_interval:

		attacks_since_teleport = 0
		start_teleport()
		return

	attacks_since_teleport += 1
	attack_counter += 1

	start_void_beam()


func update_facing_direction() -> void:

	if not is_instance_valid(player):
		return

	animated_sprite.flip_h = (
		player.global_position.x < global_position.x
	)


# ============================================================
# TELEPORT
# ============================================================

func start_teleport() -> void:

	state = BossState.TELEPORT
	state_timer = TELEPORT_DURATION
	teleport_moved = false

	if is_instance_valid(player):

		var direction: float = signf(
			player.global_position.x - global_position.x
		)

		if is_zero_approx(direction):
			direction = -1.0 if animated_sprite.flip_h else 1.0

		teleport_target_x = (
			player.global_position.x - direction * 130.0
		)

	else:

		teleport_target_x = global_position.x

	play_animation(SPRITE_TELEPORT, true)

	print("[Prism Warden] TELEPORT!")


func update_teleport(delta: float) -> void:

	state_timer -= delta

	if not teleport_moved:

		if state_timer <= TELEPORT_DURATION * 0.5:

			animated_sprite.modulate.a = 0.0

			global_position.x = teleport_target_x

			teleport_moved = true

	else:

		animated_sprite.modulate.a = move_toward(
			animated_sprite.modulate.a,
			1.0,
			delta * 10.0
		)

	if state_timer <= 0.0:

		animated_sprite.modulate = get_visual_tint()

		_finish_attack()


# ============================================================
# VOID ORB ATTACK
# ============================================================

func start_void_beam() -> void:

	if not is_instance_valid(player):
		return

	update_facing_direction()

	var distance_to_player: float = global_position.distance_to(
		player.global_position
	)

	if distance_to_player > beam_max_range:

		state = BossState.IDLE
		attack_cooldown_timer = 0.18

		print("[Prism Warden] Aero is out of orb range. Continuing pursuit.")

		return

	state = BossState.VOID_BEAM_CHARGE
	state_timer = beam_charge_duration
	beam_hit_done = false

	update_facing_direction()

	play_animation(SPRITE_ATTACK, true)

	print("[Prism Warden] PRISM VOID ORB CHARGING!")


func update_void_beam_charge(delta: float) -> void:

	if is_instance_valid(player):
		update_facing_direction()

	state_timer -= delta

	if state_timer <= 0.0:

		fire_void_beam()

		state = BossState.VOID_BEAM_ACTIVE
		state_timer = beam_active_duration


func fire_void_beam() -> void:

	if not is_instance_valid(player) or beam_hit_done:
		return

	update_facing_direction()

	var direction_x: float = (
		-1.0 if player.global_position.x < global_position.x
		else 1.0
	)

	beam_start = global_position + Vector2(
		direction_x * 58.0,
		-55.0
	)

	var target_position: Vector2 = (
		player.global_position + Vector2(0.0, -20.0)
	)

	var base_direction: Vector2 = (
		target_position - beam_start
	).normalized()

	if base_direction.length_squared() < 0.0001:
		base_direction = Vector2(direction_x, 0.0)

	var projectile_damage: int = (
		beam_damage + (1 if phase_two else 0)
	)

	# Phase I: satu tembakan.
	# Phase II: tiga tembakan dengan sedikit sebaran arah.
	if phase_two:

		var spread_angle: float = deg_to_rad(
			phase_two_spread_degrees
		)

		var spread_directions: Array[float] = [
			-spread_angle,
			0.0,
			spread_angle
		]

		for angle_offset in spread_directions:

			_spawn_prism_void_orb(
				base_direction.rotated(angle_offset),
				projectile_damage
			)

		print("[Prism Warden] PHASE II: TRIPLE PRISM VOID ORB RELEASED!")

	else:

		_spawn_prism_void_orb(
			base_direction,
			projectile_damage
		)

		print("[Prism Warden] PRISM VOID ORB RELEASED!")

	beam_hit_done = true


func _spawn_prism_void_orb(
	direction: Vector2,
	projectile_damage: int
) -> void:

	var scene: Node = get_tree().current_scene

	if scene == null:
		return

	var projectile: Node = PRISM_VOID_ORB_SCENE.instantiate()

	if projectile == null:

		push_error("[Prism Warden] Gagal membuat Prism Void Orb.")
		return

	if not projectile.has_method("setup"):

		push_error(
			"[Prism Warden] PrismVoidOrb tidak memiliki fungsi setup()."
		)

		projectile.queue_free()
		return

	projectile.call(
		"setup",
		direction,
		self,
		projectile_damage,
		void_orb_projectile_speed,
		beam_max_range
	)

	scene.add_child(projectile)

	if projectile is Node2D:

		var orb := projectile as Node2D

		orb.global_position = beam_start

		void_orb_projectiles.append(orb)

	print(
		"[Prism Warden] Orb fired. Direction: ",
		direction,
		" | Damage: ",
		projectile_damage,
		" | Range: ",
		beam_max_range
	)


func update_void_orb_projectile_references() -> void:

	for index in range(void_orb_projectiles.size() - 1, -1, -1):

		if not is_instance_valid(void_orb_projectiles[index]):
			void_orb_projectiles.remove_at(index)


func update_void_beam_active(delta: float) -> void:

	state_timer -= delta

	if state_timer <= 0.0:
		_finish_attack()


# ============================================================
# RECOVERY
# ============================================================

func _finish_attack() -> void:

	if is_defeated or is_trapped:
		return

	state = BossState.RECOVERY

	state_timer = (
		phase_two_recovery_duration
		if phase_two
		else recovery_duration
	)

	animated_sprite.speed_scale = 1.0
	animated_sprite.modulate = get_visual_tint()

	play_animation(SPRITE_IDLE, true)

	attack_cooldown_timer = (
		phase_two_attack_cooldown
		if phase_two
		else normal_attack_cooldown
	)


func update_recovery(delta: float) -> void:

	if is_instance_valid(player):
		move_toward_player(delta)

	state_timer -= delta

	if state_timer <= 0.0:

		state = BossState.IDLE

		play_animation(SPRITE_IDLE)

		print("[Prism Warden] Ready for next attack.")


func update_hurt(delta: float) -> void:

	state_timer -= delta

	if state_timer <= 0.0:

		state = BossState.IDLE

		animated_sprite.modulate = get_visual_tint()

		play_animation(SPRITE_IDLE)


func play_hurt_feedback() -> void:

	if not is_instance_valid(animated_sprite):
		return

	if hurt_tween and hurt_tween.is_running():
		hurt_tween.kill()

	animated_sprite.modulate = Color(
		1.8,
		0.3,
		2.0,
		1.0
	)

	hurt_tween = create_tween()

	hurt_tween.tween_property(
		animated_sprite,
		"modulate",
		get_visual_tint(),
		0.18
	)


# ============================================================
# BUBBLE DAMAGE
# ============================================================

func apply_bubble_damage(damage: int = 1) -> bool:

	if (
		state == BossState.DORMANT
		or state == BossState.AWAKENING
		or state == BossState.DEAD
		or is_defeated
		or is_trapped
	):
		return false

	if damage <= 0:
		return false

	# Boss hanya bisa diserang ketika sudah benar-benar mendarat.
	if is_flying:

		print("[Prism Warden] Invulnerable while flying.")
		return false

	health = maxi(health - damage, 0)

	health_changed.emit(health, max_health)

	update_boss_health_ui()

	print(
		"[Prism Warden] Hit! HP: ",
		health,
		"/",
		max_health
	)

	if health <= 0:

		defeat_enemy()
		return true

	check_phase_two()

	# Damage tidak membatalkan serangan yang sedang berlangsung.
	if state == BossState.IDLE or state == BossState.RECOVERY:

		state = BossState.HURT
		state_timer = 0.3

		play_animation(SPRITE_HURT, true)

	play_hurt_feedback()

	return false


func trap_by_bubble() -> bool:

	return apply_bubble_damage(1)


# ============================================================
# FINAL BUBBLE CAPTURE
# ============================================================

func _begin_final_bubble_capture() -> void:

	defeat_enemy()


# ============================================================
# PHASE TWO
# ============================================================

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

	animated_sprite.scale = (
		original_sprite_scale * 1.15
	)

	animated_sprite.modulate = Color(
		0.95,
		0.72,
		1.0,
		1.0
	)

	phase_aura.visible = true

	update_boss_health_ui()

	print("====================================")
	print("[Prism Warden] PRISM AWAKENING!")
	print("[Prism Warden] PHASE II ACTIVATED!")
	print("====================================")


func get_visual_tint() -> Color:

	if phase_two:

		return Color(
			0.95,
			0.72,
			1.0,
			1.0
		)

	return Color.WHITE


# ============================================================
# PLAYER DAMAGE
# ============================================================

func damage_player(
	target: Node2D,
	damage: int,
	attack_name: StringName
) -> void:

	if not is_instance_valid(target):
		return

	if not target.is_in_group("player"):
		return

	if not target.has_method("take_damage"):
		return

	target.call(
		"take_damage",
		damage,
		self
	)

	player_hit.emit(
		target,
		damage,
		attack_name
	)

	print(
		"[Prism Warden] Player terkena ",
		attack_name,
		" damage: ",
		damage
	)


# ============================================================
# CLEAR PROJECTILES
# ============================================================

func clear_beams() -> void:

	for orb in void_orb_projectiles:

		if is_instance_valid(orb):
			orb.queue_free()

	void_orb_projectiles.clear()


func clear_all_attack_visuals() -> void:

	clear_beams()


# ============================================================
# BOSS ANIMATION
# ============================================================

func play_animation(
	animation_name: StringName,
	restart: bool = false
) -> void:

	if animated_sprite.sprite_frames == null:
		return

	if not animated_sprite.sprite_frames.has_animation(
		animation_name
	):
		return

	if (
		animated_sprite.animation != animation_name
		or restart
		or not animated_sprite.is_playing()
	):

		animated_sprite.play(animation_name)


func _on_animation_finished() -> void:

	if not is_instance_valid(animated_sprite):
		return

	if (
		animated_sprite.animation == SPRITE_DEATH
		and is_defeated
	):

		queue_free()


# ============================================================
# ANIMATION HELPERS
# ============================================================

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


# ============================================================
# BOSS DEFEAT
# ============================================================

func defeat_enemy() -> void:

	if is_defeated:
		return

	is_defeated = true
	is_trapped = true

	state = BossState.DEAD

	is_flying = false
	is_landing = false

	velocity = Vector2.ZERO

	set_physics_process(false)

	clear_all_attack_visuals()

	if is_instance_valid(collision_shape):
		collision_shape.set_deferred("disabled", true)

	if is_instance_valid(boss_panel):
		boss_panel.hide()

	if is_instance_valid(boss_canvas):
		boss_canvas.hide()

	if hurt_tween != null and hurt_tween.is_running():
		hurt_tween.kill()

	if is_instance_valid(phase_aura):
		phase_aura.visible = false

	if is_instance_valid(animated_sprite):

		animated_sprite.scale = original_sprite_scale
		animated_sprite.modulate = Color.WHITE
		animated_sprite.speed_scale = 1.0

	_unlock_level_exit()

	boss_defeated.emit()

	print("====================================")
	print("[Prism Warden] DEFEATED!")
	print("[Prism Warden] EXIT PORTAL UNLOCKED!")
	print("====================================")

	if (
		is_instance_valid(animated_sprite)
		and animated_sprite.sprite_frames != null
		and animated_sprite.sprite_frames.has_animation(SPRITE_DEATH)
		and animated_sprite.sprite_frames.get_frame_count(SPRITE_DEATH) > 0
	):

		play_animation(SPRITE_DEATH, true)

	else:

		queue_free()


# ============================================================
# BOSS HEALTH UI
# ============================================================

func create_boss_health_ui() -> void:

	boss_canvas = CanvasLayer.new()
	boss_canvas.name = "PrismWardenHealthCanvas"
	boss_canvas.layer = 20

	add_child(boss_canvas)

	var root := Control.new()
	root.name = "PrismWardenHealthRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	boss_canvas.add_child(root)

	boss_panel = PanelContainer.new()
	boss_panel.name = "PrismWardenHealthPanel"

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

	var panel_style := StyleBoxFlat.new()

	panel_style.bg_color = Color(0.025, 0.012, 0.035, 0.96)
	panel_style.border_color = Color(0.55, 0.12, 0.75, 1.0)

	panel_style.set_border_width_all(1)
	panel_style.border_width_top = 3
	panel_style.set_corner_radius_all(10)

	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	panel_style.shadow_size = 7
	panel_style.shadow_offset = Vector2(0.0, 3.0)

	panel_style.content_margin_left = 13.0
	panel_style.content_margin_right = 13.0
	panel_style.content_margin_top = 9.0
	panel_style.content_margin_bottom = 9.0

	boss_panel.add_theme_stylebox_override(
		"panel",
		panel_style
	)

	root.add_child(boss_panel)

	var vertical := VBoxContainer.new()
	vertical.add_theme_constant_override("separation", 5)

	boss_panel.add_child(vertical)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)

	vertical.add_child(header)

	var boss_tag := Label.new()

	boss_tag.text = "BOSS"
	boss_tag.custom_minimum_size = Vector2(42.0, 20.0)

	boss_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	boss_tag.add_theme_font_size_override("font_size", 10)

	boss_tag.add_theme_color_override(
		"font_color",
		Color(0.92, 0.82, 1.0, 1.0)
	)

	boss_tag.add_theme_color_override(
		"font_outline_color",
		Color(0.08, 0.0, 0.12, 1.0)
	)

	boss_tag.add_theme_constant_override("outline_size", 2)

	header.add_child(boss_tag)

	boss_title = Label.new()

	boss_title.text = "PRISM WARDEN"
	boss_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	boss_title.add_theme_font_size_override("font_size", 16)

	boss_title.add_theme_color_override(
		"font_color",
		Color(0.92, 0.82, 1.0, 1.0)
	)

	boss_title.add_theme_color_override(
		"font_outline_color",
		Color(0.10, 0.0, 0.16, 1.0)
	)

	boss_title.add_theme_constant_override("outline_size", 3)

	header.add_child(boss_title)

	boss_phase_label = Label.new()

	boss_phase_label.text = "PHASE I"
	boss_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	boss_phase_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	boss_phase_label.add_theme_font_size_override("font_size", 10)

	boss_phase_label.add_theme_color_override(
		"font_color",
		Color(0.77, 0.52, 1.0, 1.0)
	)

	header.add_child(boss_phase_label)

	var subtitle := Label.new()

	subtitle.text = "THE CRYSTAL GUARDIAN"

	subtitle.add_theme_font_size_override("font_size", 9)

	subtitle.add_theme_color_override(
		"font_color",
		Color(0.70, 0.58, 0.78, 1.0)
	)

	vertical.add_child(subtitle)

	boss_hp_bar = ProgressBar.new()

	boss_hp_bar.name = "BossHPBar"
	boss_hp_bar.min_value = 0.0
	boss_hp_bar.max_value = max_health
	boss_hp_bar.value = health

	boss_hp_bar.show_percentage = false

	boss_hp_bar.custom_minimum_size = Vector2(400.0, 17.0)
	boss_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var background_style := StyleBoxFlat.new()

	background_style.bg_color = Color(0.105, 0.025, 0.12, 1.0)
	background_style.border_color = Color(0.35, 0.10, 0.42, 1.0)

	background_style.set_border_width_all(1)
	background_style.set_corner_radius_all(5)

	boss_hp_bar.add_theme_stylebox_override(
		"background",
		background_style
	)

	boss_hp_fill_style = StyleBoxFlat.new()

	boss_hp_fill_style.bg_color = Color(0.62, 0.12, 0.95, 1.0)
	boss_hp_fill_style.set_corner_radius_all(5)

	boss_hp_fill_style.shadow_color = Color(0.42, 0.025, 0.72, 0.75)
	boss_hp_fill_style.shadow_size = 3

	boss_hp_bar.add_theme_stylebox_override(
		"fill",
		boss_hp_fill_style
	)

	vertical.add_child(boss_hp_bar)

	boss_health_label = Label.new()

	boss_health_label.text = "%d / %d" % [health, max_health]
	boss_health_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	boss_health_label.add_theme_font_size_override("font_size", 10)

	boss_health_label.add_theme_color_override(
		"font_color",
		Color(0.82, 0.75, 0.90, 1.0)
	)

	vertical.add_child(boss_health_label)

	boss_panel.hide()

	update_boss_health_ui(false)


func update_boss_health_ui(animate: bool = true) -> void:

	if not is_instance_valid(boss_hp_bar):
		return

	boss_hp_bar.max_value = max_health

	if boss_hp_tween != null and boss_hp_tween.is_running():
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

	if is_instance_valid(boss_health_label):
		boss_health_label.text = "%d / %d" % [health, max_health]

	if is_instance_valid(boss_phase_label):
		boss_phase_label.text = "PHASE II" if phase_two else "PHASE I"

	if is_instance_valid(boss_hp_fill_style):

		boss_hp_fill_style.bg_color = (
			Color(0.94, 0.10, 0.95, 1.0)
			if phase_two
			else Color(0.62, 0.12, 0.95, 1.0)
		)


# ============================================================
# EXIT PORTAL
# ============================================================

func _get_exit_doors() -> Array[Node]:

	var doors: Array[Node] = get_tree().get_nodes_in_group("doors")

	if doors.is_empty():

		var scene: Node = get_tree().current_scene

		if scene != null:

			var found_door: Node = scene.find_child(
				"Door",
				true,
				false
			)

			if found_door != null:
				doors.append(found_door)

	return doors


func _lock_level_exit() -> void:

	var doors: Array[Node] = _get_exit_doors()

	if doors.is_empty():

		push_warning(
			"[Prism Warden] Door exit tidak ditemukan di Level 2."
		)

		return

	for door in doors:

		if door.has_method("lock_door"):
			door.call("lock_door")

		if _object_has_property(door, "next_scene") and next_level_scene != null:
			door.set("next_scene", next_level_scene)

		if door is CanvasItem:
			(door as CanvasItem).hide()

		var interaction_area: Area2D = (
			door.get_node_or_null("InteractionArea") as Area2D
		)

		if interaction_area != null:
			interaction_area.set_deferred("monitoring", false)

	print("[Prism Warden] Exit portal locked until boss is defeated.")


func _unlock_level_exit() -> void:

	var doors: Array[Node] = _get_exit_doors()

	if doors.is_empty():

		push_warning(
			"[Prism Warden] Boss clear, tetapi Door exit Level 2 tidak ditemukan."
		)

		return

	for door in doors:

		if _object_has_property(door, "next_scene") and next_level_scene != null:
			door.set("next_scene", next_level_scene)

		if door is CanvasItem:
			(door as CanvasItem).show()

		var interaction_area: Area2D = (
			door.get_node_or_null("InteractionArea") as Area2D
		)

		if interaction_area != null:
			interaction_area.set_deferred("monitoring", true)

		if door.has_method("unlock_door"):
			door.call("unlock_door")

		if _object_has_property(door, "next_scene"):

			var destination: Variant = door.get("next_scene")

			if destination == null:
				push_warning(
					"[Prism Warden] Atur Next Scene pada node Door ke scene Level 3."
				)

	print("[Prism Warden] Exit portal unlocked. Press F near the door.")


# ============================================================
# CLEANUP
# ============================================================

func _exit_tree() -> void:

	clear_all_attack_visuals()

	if boss_hp_tween != null and boss_hp_tween.is_running():
		boss_hp_tween.kill()

	if hurt_tween != null and hurt_tween.is_running():
		hurt_tween.kill()
