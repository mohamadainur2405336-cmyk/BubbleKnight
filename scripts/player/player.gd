extends CharacterBody2D

signal health_changed(current_health: int, max_health: int)
signal energy_changed(current_energy: int, max_energy: int)
signal coins_changed(total_coins: int)
signal player_died
signal shield_state_changed(is_active: bool, cooldown_remaining: float)


# ==========================================
# MOVEMENT
# ==========================================

const WALK_SPEED: float = 180.0
const RUN_SPEED: float = 270.0

const ACCELERATION: float = 900.0
const FRICTION: float = 1100.0

const JUMP_VELOCITY: float = -420.0

const VISUAL_SCALE: float = 0.55
const VISUAL_OFFSET: Vector2 = Vector2(0, -13)

const JUMP_BUFFER_DURATION: float = 0.15
const COYOTE_TIME_DURATION: float = 0.12
const MAX_JUMPS: int = 2

const HEAVY_FALL_DISTANCE: float = 150.0
const HEAVY_LANDING_DURATION: float = 0.55


# ==========================================
# AERO NEW SPRITESHEET
# ==========================================

const AERO_SPRITESHEET_PATH := "res://assets/characters/aero/aero_dark_fantasy_atlas.png"

const AERO_FRAME_WIDTH: int = 128
const AERO_FRAME_HEIGHT: int = 128
const AERO_FRAME_COLUMNS: int = 8
const AERO_FRAME_ROWS: int = 12

@export var fall_death_y: float = 735.0

# Titik telapak tangan Aero pada frame shoot di atlas baru.
# Koordinat menggunakan satu frame 128x128 dengan titik tengah sprite (0, 0).
@export_group("Aero Shoot Alignment")
@export var shoot_hand_offset_in_frame: Vector2 = Vector2(23.0, -21.0)


# ==========================================
# HEALTH
# ==========================================

const MAX_HEALTH: int = 10

const INVULNERABILITY_DURATION: float = 0.8
const KNOCKBACK_FORCE: float = 180.0

var health: int = MAX_HEALTH
var invulnerability_timer: float = 0.0
var damage_flash_timer: float = 0.0

# Mencegah semua damage masuk selama animasi Ultimate berlangsung.
var is_ultimate_invulnerable: bool = false

var is_dead: bool = false
var game_over_emitted: bool = false


# ==========================================
# ENERGY
# ==========================================

const MAX_ENERGY: int = 100
const ENERGY_REGEN_PER_SECOND: float = 3.0

var energy: int = 100
var energy_regen_accumulator: float = 0.0


# ==========================================
# COINS
# ==========================================

var coins: int = 0


# ==========================================
# BUBBLE SHOOT
# ==========================================

const PROJECTILE_SCENE: PackedScene = preload(
	"res://scenes/projectiles/bubble_projectile.tscn"
)

const SHOOT_COOLDOWN: float = 0.85
const SHOOT_RELEASE_FRAME: int = 4

var shoot_cooldown_timer: float = 0.0
var shoot_pending: bool = false


# ==========================================
# BUBBLE SHIELD
# ==========================================

const SHIELD_ENERGY_COST: int = 25

const SHIELD_DURATION: float = 3.0
const SHIELD_COOLDOWN: float = 5.0

var is_shield_active: bool = false

var shield_duration_timer: float = 0.0
var shield_cooldown_timer: float = 0.0


# ==========================================
# SOUND EFFECTS
# ==========================================

const SFX_WALK: AudioStream = preload("res://assets/audio/sfx/walk.wav")
const SFX_RUN: AudioStream = preload("res://assets/audio/sfx/run.wav")
const SFX_JUMP: AudioStream = preload("res://assets/audio/sfx/jump.wav")
const SFX_FALL: AudioStream = preload("res://assets/audio/sfx/fall.wav")
const SFX_LAND: AudioStream = preload("res://assets/audio/sfx/land.wav")
const SFX_SHOOT: AudioStream = preload("res://assets/audio/sfx/shoot.wav")
const SFX_HURT: AudioStream = preload("res://assets/audio/sfx/hurt.wav")
const SFX_DEATH: AudioStream = preload("res://assets/audio/sfx/death.wav")

const WALK_STEP_INTERVAL: float = 0.46
const RUN_STEP_INTERVAL: float = 0.40

var footstep_timer: float = 0.0

var footstep_audio: AudioStreamPlayer2D
var jump_audio: AudioStreamPlayer2D
var fall_audio: AudioStreamPlayer2D
var land_audio: AudioStreamPlayer2D
var shoot_audio: AudioStreamPlayer2D
var hurt_audio: AudioStreamPlayer2D
var death_audio: AudioStreamPlayer2D


# ==========================================
# CHARACTER
# ==========================================

var gravity: float = float(
	ProjectSettings.get_setting(
		"physics/2d/default_gravity"
	)
)

var facing_direction: int = 1
var locked_animation: String = ""

var sprite: AnimatedSprite2D = null

@onready var visual_root: Node2D = $Visual

@onready var shoot_point: Marker2D = (
	$Visual/ShootPoint
)

@onready var shield_visual: Sprite2D = (
	$Visual/ShieldVisual
)


# ==========================================
# JUMP STATE
# ==========================================

var jump_buffer_timer: float = 0.0
var coyote_timer: float = 0.0
var jumps_used: int = 0

var is_falling_from_ledge: bool = false
var fall_start_y: float = 0.0

var landing_recovery_timer: float = 0.0


# ==========================================
# FIND PLAYER SPRITE
# ==========================================

func find_animated_sprite(
	node: Node
) -> AnimatedSprite2D:

	for child in node.get_children():

		if child is AnimatedSprite2D:
			return child as AnimatedSprite2D

		var found := find_animated_sprite(child)

		if found != null:
			return found

	return null


# ==========================================
# READY
# ==========================================

func _ready() -> void:

	add_to_group("player")

	setup_sfx_players()

	sprite = find_animated_sprite(self)

	if sprite == null:

		push_error("AnimatedSprite2D tidak ditemukan!")
		set_physics_process(false)
		return

	# Install atlas Aero baru.
	# SpriteFrames lama tetap menjadi fallback jika atlas tidak ditemukan.

	var atlas_installed := _install_aero_sprite_frames()

	if not atlas_installed and sprite.sprite_frames == null:

		push_error(
			"SpriteFrames Aero tidak tersedia. Periksa path atlas."
		)

		set_physics_process(false)
		return

	sprite.scale = Vector2.ONE * VISUAL_SCALE
	sprite.position = VISUAL_OFFSET
	sprite.speed_scale = 1.0

	sprite.centered = true

	# Atlas Aero baru memiliki ukuran frame dan posisi tangan berbeda
	# dari spritesheet lama. Sinkronkan ShootPoint dengan telapak tangan
	# pada frame pelepasan bubble agar projectile muncul dari tangan Aero.
	if atlas_installed and is_instance_valid(shoot_point):
		shoot_point.global_position = sprite.to_global(
			shoot_hand_offset_in_frame
		)

	# Artwork anime lebih cocok menggunakan Linear Filtering.
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	shield_visual.set_active(false)

	setup_animations()

	if not sprite.animation_finished.is_connected(
		_on_animation_finished
	):

		sprite.animation_finished.connect(
			_on_animation_finished
		)

	play_animation("idle")

	health_changed.emit(health, MAX_HEALTH)
	energy_changed.emit(energy, MAX_ENERGY)
	coins_changed.emit(coins)

	shield_state_changed.emit(false, 0.0)

	print("Player Dark Fantasy Aero initialized.")


# ==========================================
# SFX PLAYER SETUP
# ==========================================

func create_sfx_player(
	player_name: String
) -> AudioStreamPlayer2D:

	var audio_player := AudioStreamPlayer2D.new()

	audio_player.name = player_name
	audio_player.bus = &"Master"

	add_child(audio_player)

	return audio_player


func setup_sfx_players() -> void:

	footstep_audio = create_sfx_player("FootstepAudio")
	jump_audio = create_sfx_player("JumpAudio")
	fall_audio = create_sfx_player("FallAudio")
	land_audio = create_sfx_player("LandAudio")
	shoot_audio = create_sfx_player("ShootAudio")
	hurt_audio = create_sfx_player("HurtAudio")
	death_audio = create_sfx_player("DeathAudio")

	footstep_audio.volume_db = -8.0
	jump_audio.volume_db = -3.0
	fall_audio.volume_db = -5.0
	land_audio.volume_db = -5.0
	shoot_audio.volume_db = -3.0
	hurt_audio.volume_db = -3.0
	death_audio.volume_db = -2.0


func play_sfx(
	audio_player: AudioStreamPlayer2D,
	sound: AudioStream
) -> void:

	if audio_player == null or sound == null:
		return

	audio_player.stream = sound
	audio_player.play()


func update_footstep_sfx(delta: float) -> void:

	var can_play_steps: bool = (
		is_on_floor()
		and absf(velocity.x) > 35.0
		and landing_recovery_timer <= 0.0
		and locked_animation != "land"
	)

	if not can_play_steps:

		footstep_timer = 0.0

		if footstep_audio != null and footstep_audio.playing:
			footstep_audio.stop()

		return

	footstep_timer = maxf(
		footstep_timer - delta,
		0.0
	)

	if footstep_timer > 0.0:
		return

	var is_running: bool = Input.is_action_pressed("run")

	if is_running:

		play_sfx(footstep_audio, SFX_RUN)
		footstep_timer = RUN_STEP_INTERVAL

	else:

		play_sfx(footstep_audio, SFX_WALK)
		footstep_timer = WALK_STEP_INTERVAL


# ==========================================
# PUBLIC DATA
# ==========================================

func get_max_health() -> int:
	return MAX_HEALTH


func get_max_energy() -> int:
	return MAX_ENERGY


func get_coins() -> int:
	return coins


# ==========================================
# REWARD FROM DEFEATING ENEMIES
# ==========================================

func add_energy(amount: int) -> void:

	if is_dead or amount <= 0:
		return

	var previous_energy := energy

	energy = mini(
		energy + amount,
		MAX_ENERGY
	)

	if energy != previous_energy:

		energy_changed.emit(
			energy,
			MAX_ENERGY
		)

		print(
			"Energy bertambah: +",
			energy - previous_energy,
			" (", energy, "/", MAX_ENERGY, ")"
		)


func add_coins(amount: int) -> void:

	if amount <= 0:
		return

	coins += amount

	coins_changed.emit(coins)

	print(
		"Coin bertambah: +",
		amount,
		" (Total: ", coins, ")"
	)


func get_shield_duration_remaining() -> float:
	return shield_duration_timer


func get_shield_cooldown_remaining() -> float:
	return shield_cooldown_timer


func can_use_shield() -> bool:

	return (
		not is_dead
		and not is_shield_active
		and shield_cooldown_timer <= 0.0
		and energy >= SHIELD_ENERGY_COST
	)


# ==========================================
# BUILD AERO SPRITEFRAMES FROM ATLAS
# ==========================================

func _install_aero_sprite_frames() -> bool:

	if not ResourceLoader.exists(AERO_SPRITESHEET_PATH):

		push_warning(
			"Atlas Aero tidak ditemukan: " + AERO_SPRITESHEET_PATH
		)

		return false

	var texture := load(AERO_SPRITESHEET_PATH) as Texture2D

	if texture == null:
		push_error("Gagal memuat atlas Aero.")
		return false

	if (
		texture.get_width() != AERO_FRAME_WIDTH * AERO_FRAME_COLUMNS
		or texture.get_height() != AERO_FRAME_HEIGHT * AERO_FRAME_ROWS
	):

		push_error("Ukuran atlas Aero tidak sesuai!")
		return false

	var frames := SpriteFrames.new()

	if frames.has_animation("default"):
		frames.remove_animation("default")

	_add_aero_animation(frames, "idle", 0, 7.0, true, texture)
	_add_aero_animation(frames, "walk", 1, 8.0, true, texture)
	_add_aero_animation(frames, "run", 2, 10.0, true, texture)
	_add_aero_animation(frames, "jump", 3, 10.0, false, texture)
	_add_aero_animation(frames, "fall", 4, 8.0, true, texture)
	_add_aero_animation(frames, "land", 5, 12.0, false, texture)

	# SHOOT hanya mengambil 2 frame pertama.
	_add_aero_animation(
	frames,
	"shoot",
	6,
	9.0,
	false,
	texture,
	5
	)

	_add_aero_animation(frames, "ultimate", 7, 12.0, false, texture)
	_add_aero_animation(frames, "hurt", 8, 10.0, false, texture)
	_add_aero_animation(frames, "death", 9, 8.0, false, texture)
	_add_aero_animation(frames, "victory", 10, 8.0, false, texture)
	_add_aero_animation(frames, "shield", 11, 8.0, true, texture)

	sprite.sprite_frames = frames
	sprite.animation = "idle"
	sprite.frame = 0
	sprite.speed_scale = 1.0
	sprite.centered = true

	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	print("Aero Dark Fantasy atlas loaded successfully.")

	return true


func _add_aero_animation(
	frames: SpriteFrames,
	animation_name: StringName,
	row: int,
	fps: float,
	loop: bool,
	texture: Texture2D,
	frame_count: int = AERO_FRAME_COLUMNS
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

	var source_image: Image = texture.get_image()

	if source_image == null:
		push_error("Gagal membaca atlas Aero.")
		return

	var total_frames := mini(
		frame_count,
		AERO_FRAME_COLUMNS
	)

	for column in range(total_frames):

		var frame_region := Rect2i(
			column * AERO_FRAME_WIDTH,
			row * AERO_FRAME_HEIGHT,
			AERO_FRAME_WIDTH,
			AERO_FRAME_HEIGHT
		)

		var frame_image: Image = source_image.get_region(
			frame_region
		)

		# Hapus bola bawaan spritesheet khusus frame Shoot.
		if animation_name == "shoot":
			_remove_baked_shoot_bubble(
				frame_image,
				column
			)

		var frame_texture := ImageTexture.create_from_image(
			frame_image
		)

		frames.add_frame(
			animation_name,
			frame_texture
		)


# ==================================================
# REMOVE BAKED BUBBLE FROM SHOOT FRAMES
# ==================================================

func _remove_baked_shoot_bubble(
	frame_image: Image,
	frame_index: int
) -> void:

	# Frame 0 dan 1 tidak memiliki bola.
	# Frame 2, 3, dan 4 memiliki bola bawaan.
	if frame_index < 2 or frame_index > 4:
		return

	# Hapus area efek bola pada tangan Aero.
	# Bagian tubuh dan sebagian besar lengan tetap dipertahankan.
	frame_image.fill_rect(
		Rect2i(100, 14, 28, 66),
		Color(0, 0, 0, 0)
	)


# ==========================================
# ANIMATION SETUP
# ==========================================

func setup_animations() -> void:

	if sprite == null or sprite.sprite_frames == null:
		return

	var frames: SpriteFrames = sprite.sprite_frames

	var looping_animations: Array[String] = [
		"idle",
		"walk",
		"run",
		"jump",
		"fall",
		"shield"
	]

	var one_shot_animations: Array[String] = [
		"land",
		"shoot",
		"ultimate",
		"hurt",
		"death",
		"victory"
	]

	for anim in looping_animations:

		if frames.has_animation(anim):

			frames.set_animation_loop(
				anim,
				true
			)

	for anim in one_shot_animations:

		if frames.has_animation(anim):

			frames.set_animation_loop(
				anim,
				false
			)

	var animation_speeds: Dictionary = {
		"idle": 7.0,
		"walk": 8.0,
		"run": 10.0,
		"jump": 10.0,
		"fall": 8.0,
		"land": 12.0,
		"shoot": 9.0,
		"ultimate": 12.0,
		"hurt": 10.0,
		"death": 8.0,
		"victory": 8.0,
		"shield": 8.0
	}

	for anim in animation_speeds.keys():

		if frames.has_animation(anim):

			frames.set_animation_speed(
				anim,
				animation_speeds[anim]
			)


# ==========================================
# PHYSICS PROCESS
# ==========================================

func _physics_process(delta: float) -> void:

	if is_dead:
		return

	var was_on_floor: bool = is_on_floor()

	update_timers(delta, was_on_floor)
	update_shield_timers(delta)

	handle_gravity(delta)
	handle_movement(delta)

	var jump_started: bool = handle_jump()

	handle_shield_input()
	handle_shoot()

	move_and_slide()

	if global_position.y >= fall_death_y:

		die()
		return

	handle_landing(
		was_on_floor,
		jump_started
	)

	update_shoot_release()
	update_animation()
	update_footstep_sfx(delta)


# ==========================================
# TIMERS
# ==========================================

func update_timers(
	delta: float,
	was_on_floor: bool
) -> void:

	invulnerability_timer = maxf(
		invulnerability_timer - delta,
		0.0
	)

	shoot_cooldown_timer = maxf(
		shoot_cooldown_timer - delta,
		0.0
	)

	landing_recovery_timer = maxf(
		landing_recovery_timer - delta,
		0.0
	)

	if was_on_floor:

		coyote_timer = COYOTE_TIME_DURATION

	else:

		coyote_timer = maxf(
			coyote_timer - delta,
			0.0
		)

	if Input.is_action_just_pressed("jump"):

		jump_buffer_timer = JUMP_BUFFER_DURATION

	else:

		jump_buffer_timer = maxf(
			jump_buffer_timer - delta,
			0.0
		)


# ==========================================
# SHIELD TIMER
# ==========================================

func update_shield_timers(delta: float) -> void:

	if shield_cooldown_timer > 0.0:

		shield_cooldown_timer = maxf(
			shield_cooldown_timer - delta,
			0.0
		)

		if shield_cooldown_timer == 0.0:

			print("Bubble Shield siap digunakan!")

			shield_state_changed.emit(
				is_shield_active,
				0.0
			)

	if is_shield_active:

		shield_duration_timer = maxf(
			shield_duration_timer - delta,
			0.0
		)

		if shield_duration_timer <= 0.0:

			deactivate_shield()


# ==========================================
# ENERGY REGENERATION
# ==========================================

func update_energy_regeneration(delta: float) -> void:

	if is_dead:

		energy_regen_accumulator = 0.0
		return

	if is_shield_active:

		energy_regen_accumulator = 0.0
		return

	if energy >= MAX_ENERGY:

		energy_regen_accumulator = 0.0
		return

	energy_regen_accumulator += (
		ENERGY_REGEN_PER_SECOND * delta
	)

	var energy_to_restore := int(
		floor(energy_regen_accumulator)
	)

	if energy_to_restore <= 0:
		return

	var previous_energy := energy

	energy = mini(
		energy + energy_to_restore,
		MAX_ENERGY
	)

	energy_regen_accumulator -= float(
		energy - previous_energy
	)

	if energy >= MAX_ENERGY:
		energy_regen_accumulator = 0.0

	if energy != previous_energy:

		energy_changed.emit(
			energy,
			MAX_ENERGY
		)


# ==========================================
# SHIELD INPUT
# ==========================================

func handle_shield_input() -> void:

	if Input.is_action_just_pressed("shield"):
		activate_shield()


# ==========================================
# ACTIVATE SHIELD
# ==========================================

func activate_shield() -> void:

	if is_dead:
		return

	if is_shield_active:
		return

	if locked_animation == "hurt":
		return

	if locked_animation == "shoot":
		return

	if landing_recovery_timer > 0.0:
		return

	if shield_cooldown_timer > 0.0:
		return

	if energy < SHIELD_ENERGY_COST:

		print("Energy tidak cukup!")
		return

	energy -= SHIELD_ENERGY_COST

	energy_changed.emit(
		energy,
		MAX_ENERGY
	)

	is_shield_active = true

	shield_duration_timer = SHIELD_DURATION
	shield_cooldown_timer = SHIELD_COOLDOWN

	shoot_pending = false

	shield_visual.set_active(true)

	shield_state_changed.emit(
		true,
		shield_cooldown_timer
	)

	print("BUBBLE SHIELD AKTIF!")


# ==========================================
# DEACTIVATE SHIELD
# ==========================================

func deactivate_shield() -> void:

	if not is_shield_active:
		return

	is_shield_active = false
	shield_duration_timer = 0.0

	shield_visual.set_active(false)

	shield_state_changed.emit(
		false,
		shield_cooldown_timer
	)

	print("Bubble Shield berakhir.")


# ==========================================
# LANDING
# ==========================================

func handle_landing(
	was_on_floor: bool,
	jump_started_this_frame: bool
) -> void:

	var on_floor_now: bool = is_on_floor()

	if was_on_floor and not on_floor_now:

		if jump_started_this_frame:

			is_falling_from_ledge = false

		else:

			# Berjalan jatuh dari tepi platform dianggap sudah
			# memakai satu jatah lompatan. Aero masih punya satu
			# lompatan udara untuk menyelamatkan diri.
			jumps_used = maxi(jumps_used, 1)

			is_falling_from_ledge = true
			fall_start_y = global_position.y

			play_sfx(fall_audio, SFX_FALL)

	elif not was_on_floor and on_floor_now:

		# Reset jatah double jump setelah benar-benar mendarat.
		jumps_used = 0

		play_sfx(land_audio, SFX_LAND)

		if is_falling_from_ledge:

			var fall_distance: float = maxf(
				global_position.y - fall_start_y,
				0.0
			)

			if fall_distance >= HEAVY_FALL_DISTANCE:

				start_heavy_landing(fall_distance)

		is_falling_from_ledge = false


# ==========================================
# HEAVY LANDING
# ==========================================

func start_heavy_landing(
	fall_distance: float
) -> void:

	landing_recovery_timer = HEAVY_LANDING_DURATION
	velocity.x = 0.0

	play_locked_animation("land")

	print(
		"HEAVY LANDING: ",
		fall_distance,
		" px"
	)


# ==========================================
# DAMAGE FLASH
# ==========================================

func _process(delta: float) -> void:

	update_energy_regeneration(delta)

	if sprite == null:
		return

	damage_flash_timer = maxf(
		damage_flash_timer - delta,
		0.0
	)

	if damage_flash_timer > 0.0:

		sprite.modulate = Color(
			1.0,
			0.4,
			0.4,
			1.0
		)

	else:

		sprite.modulate = Color.WHITE


# ==========================================
# HEALTH
# ==========================================

func take_damage(
	amount: int,
	attacker: Node2D = null
) -> void:

	if is_dead or amount <= 0:
		return

	# Aero kebal terhadap damage selama proses casting Ultimate.
	if is_ultimate_invulnerable:
		print("Damage diblokir selama Ultimate!")
		return

	if is_shield_active:

		print("Damage diblokir oleh Bubble Shield!")
		return

	if invulnerability_timer > 0.0:
		return

	health = maxi(
		health - amount,
		0
	)

	invulnerability_timer = INVULNERABILITY_DURATION
	damage_flash_timer = 0.18

	shoot_pending = false
	locked_animation = ""

	landing_recovery_timer = 0.0

	var knockback_direction: float = -float(
		facing_direction
	)

	if is_instance_valid(attacker):

		if attacker.global_position.x < global_position.x:
			knockback_direction = 1.0
		else:
			knockback_direction = -1.0

	velocity.x = (
		knockback_direction * KNOCKBACK_FORCE
	)

	health_changed.emit(
		health,
		MAX_HEALTH
	)

	print("Player Health: ", health, "/", MAX_HEALTH)

	if health > 0:

		play_sfx(hurt_audio, SFX_HURT)
		play_locked_animation("hurt")

	else:

		die()


# ==========================================
# DEATH
# ==========================================

func die() -> void:

	if is_dead:
		return

	is_dead = true
	is_shield_active = false
	shield_duration_timer = 0.0

	shield_visual.set_active(false)

	shoot_pending = false
	locked_animation = ""

	velocity = Vector2.ZERO

	if footstep_audio != null:
		footstep_audio.stop()

	play_sfx(death_audio, SFX_DEATH)

	set_physics_process(false)

	print("PLAYER DEFEATED - GAME OVER")

	shield_state_changed.emit(
		false,
		shield_cooldown_timer
	)

	if (
		sprite.sprite_frames.has_animation("death")
		and sprite.sprite_frames.get_frame_count("death") > 0
	):

		play_animation("death")

	else:

		emit_player_died()


func emit_player_died() -> void:

	if game_over_emitted:
		return

	game_over_emitted = true

	player_died.emit()


# ==========================================
# GRAVITY
# ==========================================

func handle_gravity(delta: float) -> void:

	if not is_on_floor():

		velocity.y += gravity * delta

	elif velocity.y > 0.0:

		velocity.y = 0.0


# ==========================================
# MOVEMENT
# ==========================================

func handle_movement(delta: float) -> void:

	if landing_recovery_timer > 0.0:

		velocity.x = 0.0
		return

	if locked_animation == "land":

		velocity.x = 0.0
		return

	# Saat animasi hurt berjalan, input kiri/kanan dan run tetap aktif.
	# Animasi hurt tetap dipertahankan oleh update_animation().
	var direction: float = Input.get_axis(
		"move_left",
		"move_right"
	)

	var current_speed: float = WALK_SPEED

	if Input.is_action_pressed("run"):
		current_speed = RUN_SPEED

	if direction != 0.0:

		velocity.x = move_toward(
			velocity.x,
			direction * current_speed,
			ACCELERATION * delta
		)

		facing_direction = (
			1 if direction > 0.0 else -1
		)

		sprite.flip_h = facing_direction < 0

	else:

		velocity.x = move_toward(
			velocity.x,
			0.0,
			FRICTION * delta
		)


# ==========================================
# JUMP
# ==========================================

func handle_jump() -> bool:

	if landing_recovery_timer > 0.0:
		return false

	if locked_animation == "hurt":
		return false

	if locked_animation == "shoot":
		return false

	if jump_buffer_timer <= 0.0:
		return false

	var can_use_first_jump: bool = (
		is_on_floor() or coyote_timer > 0.0
	) and jumps_used == 0

	if can_use_first_jump:

		jumps_used = 1

	elif jumps_used < MAX_JUMPS:

		# Lompatan kedua dilakukan ketika Aero masih di udara.
		jumps_used += 1

	else:

		return false

	jump_buffer_timer = 0.0
	coyote_timer = 0.0

	is_falling_from_ledge = false
	locked_animation = ""

	velocity.y = JUMP_VELOCITY

	play_sfx(jump_audio, SFX_JUMP)

	# Restart animasi agar lompatan kedua juga terlihat jelas.
	play_animation("jump", true)

	print("Aero jump ", jumps_used, "/", MAX_JUMPS)

	return true


# ==========================================
# BUBBLE SHOOT
# ==========================================

func handle_shoot() -> void:

	if not Input.is_action_just_pressed("shoot"):
		return

	if landing_recovery_timer > 0.0:
		return

	if locked_animation != "":
		return

	if shoot_cooldown_timer > 0.0:
		return

	shoot_pending = true
	shoot_cooldown_timer = SHOOT_COOLDOWN

	play_locked_animation("shoot")


func update_shoot_release() -> void:

	if not shoot_pending:
		return

	if sprite.animation != "shoot":
		return

	if sprite.frame >= SHOOT_RELEASE_FRAME:

		spawn_projectile()
		shoot_pending = false


func spawn_projectile() -> void:

	var projectile = PROJECTILE_SCENE.instantiate()

	if projectile == null:
		return

	var local_origin: Vector2 = shoot_point.position

	local_origin.x = (
		absf(local_origin.x)
		* float(facing_direction)
	)

	var hand_position: Vector2 = visual_root.to_global(
		local_origin
	)

	projectile.set(
		"direction",
		Vector2(facing_direction, 0)
	)

	projectile.set(
		"spawn_position",
		hand_position
	)

	projectile.set(
		"shooter",
		self
	)

	var scene_root: Node = get_tree().current_scene

	if scene_root == null:

		projectile.free()
		return

	scene_root.add_child(projectile)

	play_sfx(shoot_audio, SFX_SHOOT)


# ==========================================
# ANIMATION CONTROLLER
# ==========================================

func update_animation() -> void:

	if sprite == null or is_dead:
		return

	if landing_recovery_timer > 0.0:
		return

	if locked_animation != "":

		if (
			sprite.animation == locked_animation
			and sprite.is_playing()
		):

			return

		locked_animation = ""

	var target_animation: String = "idle"

	if not is_on_floor():

		if velocity.y < 0.0:
			target_animation = "jump"
		else:
			target_animation = "fall"

	else:

		if is_shield_active and absf(velocity.x) <= 15.0:

			target_animation = "shield"

		elif absf(velocity.x) > 15.0:

			if Input.is_action_pressed("run"):
				target_animation = "run"
			else:
				target_animation = "walk"

		else:

			target_animation = "idle"

	play_animation(target_animation)


func play_animation(
	animation_name: String,
	restart: bool = false
) -> void:

	if sprite == null:
		return

	if not sprite.sprite_frames.has_animation(animation_name):
		return

	if (
		sprite.animation != animation_name
		or restart
		or not sprite.is_playing()
	):

		sprite.play(animation_name)


func play_locked_animation(animation_name: String) -> void:

	if sprite == null:
		return

	if not sprite.sprite_frames.has_animation(animation_name):
		return

	locked_animation = animation_name

	sprite.play(animation_name)


# ==========================================
# ANIMATION FINISHED
# ==========================================

func _on_animation_finished() -> void:

	if is_dead and sprite.animation == "death":

		emit_player_died()
		return

	if locked_animation == "":
		return

	if sprite.animation == locked_animation:

		locked_animation = ""
