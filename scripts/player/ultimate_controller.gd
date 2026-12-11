extends Node2D

# ============================================================
# BUBBLE KNIGHT - ARCANE BUBBLE STORM
# GODOT 4.x
# ============================================================

const STORM_SHEET: Texture2D = preload(
	"res://assets/ultimate/arcane_bubble_storm.png"
)


# ============================================================
# ULTIMATE CONFIGURATION
# ============================================================

@export_group("Ultimate Settings")

@export_range(1, 100, 1)
var energy_cost: int = 75

@export_range(1.0, 60.0, 0.5)
var ultimate_cooldown: float = 14.0

@export_range(1, 100, 1)
var ultimate_damage: int = 5

@export_range(100.0, 800.0, 10.0)
var ultimate_radius: float = 350.0

@export_range(0.5, 5.0, 0.1)
var ultimate_effect_scale: float = 1.5

const ENERGY_REWARD_PER_KILL: int = 7
const COIN_REWARD_PER_KILL: int = 20


# ============================================================
# ANIMATION SETTINGS
# ============================================================

@export_group("Animation Settings")

@export_range(1.0, 20.0, 1.0)
var cast_fps: float = 12.0

@export_range(1.0, 30.0, 1.0)
var effect_fps: float = 18.0

# Frame ke-7 merupakan momen pelepasan Ultimate.
const RELEASE_FRAME_INDEX: int = 6


# ============================================================
# VARIABLES
# ============================================================

var player: CharacterBody2D

var visual_root: Node2D
var base_sprite: AnimatedSprite2D

var cast_sprite: AnimatedSprite2D

var cast_frames: SpriteFrames
var storm_frames: SpriteFrames

var cooldown_timer: float = 0.0

var is_casting: bool = false
var effect_already_spawned: bool = false


# ============================================================
# READY
# ============================================================

func _ready() -> void:

	player = get_parent() as CharacterBody2D

	if player == null:

		push_error(
			"UltimateController harus menjadi child Player."
		)

		set_process(false)
		return

	visual_root = player.get_node_or_null(
		"Visual"
	) as Node2D

	base_sprite = player.get_node_or_null(
		"Visual/AnimatedSprite2D"
	) as AnimatedSprite2D

	if visual_root == null or base_sprite == null:

		push_error(
			"Visual atau AnimatedSprite2D Player tidak ditemukan."
		)

		set_process(false)
		return

	# Pastikan action tersedia.
	if not InputMap.has_action("special_skill"):

		InputMap.add_action("special_skill")

		var key_event := InputEventKey.new()

		key_event.physical_keycode = KEY_E
		key_event.keycode = KEY_E

		InputMap.action_add_event(
			"special_skill",
			key_event
		)

	# Jangan mengambil frame casting di sini.
	# Player belum tentu selesai memasang atlas Aero terbaru.
	cast_frames = null

	# Efek Arcane Bubble Storm tetap memakai spritesheet terpisah.
	storm_frames = _build_sprite_frames(
		STORM_SHEET,
		4,
		4,
		"storm",
		effect_fps
	)

	if storm_frames == null:

		push_error(
			"Efek Arcane Bubble Storm gagal dimuat."
		)

		set_process(false)
		return

	print("ARCANE BUBBLE STORM READY!")


# ============================================================
# BUILD SPRITE FRAMES
# ============================================================

func _build_sprite_frames(
	texture: Texture2D,
	columns: int,
	rows: int,
	animation_name: String,
	fps: float
) -> SpriteFrames:

	if texture == null:
		return null

	var frames := SpriteFrames.new()

	if frames.has_animation("default"):
		frames.remove_animation("default")

	frames.add_animation(animation_name)

	frames.set_animation_loop(
		animation_name,
		false
	)

	frames.set_animation_speed(
		animation_name,
		fps
	)

	var frame_width: float = (
		float(texture.get_width()) / float(columns)
	)

	var frame_height: float = (
		float(texture.get_height()) / float(rows)
	)

	for row in range(rows):

		for column in range(columns):

			var atlas := AtlasTexture.new()

			atlas.atlas = texture

			atlas.region = Rect2(
				float(column) * frame_width,
				float(row) * frame_height,
				frame_width,
				frame_height
			)

			atlas.filter_clip = true

			frames.add_frame(
				animation_name,
				atlas
			)

	return frames


# ============================================================
# BUILD CAST FRAMES FROM CURRENT AERO
# ============================================================

func _build_cast_frames_from_player() -> SpriteFrames:

	if not is_instance_valid(base_sprite):

		push_error(
			"AnimatedSprite2D Aero tidak ditemukan untuk Ultimate."
		)

		return null

	if base_sprite.sprite_frames == null:

		push_error(
			"SpriteFrames Aero belum tersedia."
		)

		return null

	var source_frames: SpriteFrames = base_sprite.sprite_frames

	if not source_frames.has_animation("ultimate"):

		push_error(
			"Animasi 'ultimate' tidak ditemukan pada atlas Aero terbaru."
		)

		return null

	var source_frame_count: int = (
		source_frames.get_frame_count("ultimate")
	)

	if source_frame_count <= 0:

		push_error(
			"Animasi 'ultimate' Aero tidak memiliki frame."
		)

		return null

	var frames := SpriteFrames.new()

	if frames.has_animation("default"):
		frames.remove_animation("default")

	frames.add_animation("cast")

	frames.set_animation_loop(
		"cast",
		false
	)

	frames.set_animation_speed(
		"cast",
		cast_fps
	)

	for frame_index in range(source_frame_count):

		var frame_texture: Texture2D = (
			source_frames.get_frame_texture(
				"ultimate",
				frame_index
			)
		)

		if frame_texture == null:
			continue

		var frame_duration: float = (
			source_frames.get_frame_duration(
				"ultimate",
				frame_index
			)
		)

		frames.add_frame(
			"cast",
			frame_texture,
			frame_duration
		)

	if frames.get_frame_count("cast") <= 0:

		push_error(
			"Gagal menyalin frame animasi Ultimate Aero."
		)

		return null

	print(
		"Ultimate memakai atlas Aero terbaru: ",
		frames.get_frame_count("cast"),
		" frame."
	)

	return frames


# ============================================================
# PROCESS
# ============================================================

func _process(delta: float) -> void:

	if not is_instance_valid(player):
		return

	cooldown_timer = maxf(
		cooldown_timer - delta,
		0.0
	)

	# Jika Aero mati ketika casting.
	if is_casting:

		if bool(_player_value("is_dead", false)):

			_finish_cast()

		return

	if get_tree().paused:
		return

	if Input.is_action_just_pressed("special_skill"):

		activate_ultimate()


# ============================================================
# PLAYER PROPERTY
# ============================================================

func _player_value(
	property_name: String,
	fallback: Variant
) -> Variant:

	if not is_instance_valid(player):
		return fallback

	for info in player.get_property_list():

		if String(info.name) == property_name:

			return player.get(property_name)

	return fallback


# ============================================================
# REFRESH CURRENT AERO NODES
# ============================================================

func _refresh_player_visual_references() -> bool:

	if not is_instance_valid(player):
		return false

	visual_root = player.get_node_or_null(
		"Visual"
	) as Node2D

	# Ambil variabel sprite dari Player.gd.
	# Player sudah selesai memasang atlas ketika fungsi ini dipanggil.
	var current_player_sprite: Variant = _player_value(
		"sprite",
		null
	)

	if current_player_sprite is AnimatedSprite2D:

		base_sprite = current_player_sprite as AnimatedSprite2D

	else:

		base_sprite = player.get_node_or_null(
			"Visual/AnimatedSprite2D"
		) as AnimatedSprite2D

	if visual_root == null or base_sprite == null:

		push_error(
			"Visual atau AnimatedSprite2D Aero tidak ditemukan."
		)

		return false

	if base_sprite.sprite_frames == null:

		push_error(
			"SpriteFrames Aero belum terpasang."
		)

		return false

	return true


# ============================================================
# CAN USE ULTIMATE
# ============================================================

func can_use_ultimate() -> bool:

	if not is_instance_valid(player):
		return false

	if bool(_player_value("is_dead", false)):
		return false

	if is_casting:
		return false

	if cooldown_timer > 0.0:
		return false

	if bool(_player_value("is_shield_active", false)):
		return false

	var locked_animation := String(
		_player_value("locked_animation", "")
	)

	if locked_animation != "":
		return false

	if float(
		_player_value("landing_recovery_timer", 0.0)
	) > 0.0:
		return false

	if not player.is_on_floor():
		return false

	var current_energy := int(
		_player_value("energy", 0)
	)

	if current_energy < energy_cost:
		return false

	return true


# ============================================================
# ACTIVATE ULTIMATE
# ============================================================

func activate_ultimate() -> bool:

	if not can_use_ultimate():
		return false

	# Ambil ulang referensi Aero setelah Player selesai _ready().
	if not _refresh_player_visual_references():
		return false

	# PENTING:
	# Frame casting dibuat saat Ultimate diaktifkan,
	# bukan saat _ready() controller.
	cast_frames = _build_cast_frames_from_player()

	if cast_frames == null:

		push_error(
			"Ultimate dibatalkan: animasi Aero Dark Fantasy tidak tersedia."
		)

		return false

	# Kurangi energy.
	var current_energy := int(
		_player_value("energy", 0)
	)

	var maximum_energy := 100

	if player.has_method("get_max_energy"):

		maximum_energy = int(
			player.call("get_max_energy")
		)

	current_energy = maxi(
		current_energy - energy_cost,
		0
	)

	player.set(
		"energy",
		current_energy
	)

	# Reset sisa pecahan regenerasi.
	for info in player.get_property_list():

		if String(info.name) == "energy_regen_accumulator":

			player.set(
				"energy_regen_accumulator",
				0.0
			)

			break

	if player.has_signal("energy_changed"):

		player.emit_signal(
			"energy_changed",
			current_energy,
			maximum_energy
		)

	# Mulai cooldown.
	cooldown_timer = ultimate_cooldown

	is_casting = true
	effect_already_spawned = false

	# Kebal damage selama Ultimate berlangsung.
	if _player_has_property("is_ultimate_invulnerable"):

		player.set(
			"is_ultimate_invulnerable",
			true
		)

	# Hentikan gerakan sementara.
	player.velocity = Vector2.ZERO

	# Batalkan tembakan yang belum dilepaskan.
	if _player_has_property("shoot_pending"):

		player.set(
			"shoot_pending",
			false
		)

	player.set_physics_process(false)

	# Stop langkah kaki.
	var footstep_audio := player.get_node_or_null(
		"FootstepAudio"
	) as AudioStreamPlayer2D

	if footstep_audio != null:
		footstep_audio.stop()

	_start_cast_animation()

	print("ARCANE BUBBLE STORM ACTIVATED!")

	return true


func _player_has_property(property_name: String) -> bool:

	for info in player.get_property_list():

		if String(info.name) == property_name:
			return true

	return false


# ============================================================
# AERO CAST ANIMATION
# ============================================================

func _start_cast_animation() -> void:

	if not _refresh_player_visual_references():

		_finish_cast()
		return

	if cast_frames == null:

		cast_frames = _build_cast_frames_from_player()

	if cast_frames == null or not cast_frames.has_animation("cast"):

		_finish_cast()
		return

	if cast_frames.get_frame_count("cast") <= 0:

		_finish_cast()
		return

	# Sembunyikan sprite normal.
	base_sprite.visible = false

	cast_sprite = AnimatedSprite2D.new()

	cast_sprite.name = "UltimateCastAnimation"

	cast_sprite.sprite_frames = cast_frames
	cast_sprite.animation = "cast"

	cast_sprite.position = base_sprite.position

	# Gunakan skala sprite Aero yang sekarang.
	cast_sprite.scale = base_sprite.scale

	cast_sprite.flip_h = base_sprite.flip_h
	cast_sprite.centered = true

	cast_sprite.texture_filter = (
		CanvasItem.TEXTURE_FILTER_LINEAR
	)

	cast_sprite.z_index = 8

	visual_root.add_child(cast_sprite)

	cast_sprite.frame_changed.connect(
		_on_cast_frame_changed
	)

	cast_sprite.animation_finished.connect(
		_on_cast_animation_finished
	)

	cast_sprite.play("cast")


# ============================================================
# RELEASE FRAME
# ============================================================

func _on_cast_frame_changed() -> void:

	if not is_instance_valid(cast_sprite):
		return

	if effect_already_spawned:
		return

	if cast_sprite.frame == RELEASE_FRAME_INDEX:

		effect_already_spawned = true

		_spawn_ultimate_effect()

		_damage_enemies_in_radius()


# ============================================================
# SPAWN ULTIMATE EFFECT
# ============================================================

func _spawn_ultimate_effect() -> void:

	var scene_root := get_tree().current_scene

	if scene_root == null:
		return

	if storm_frames.get_frame_count("storm") <= 0:
		return

	var effect := AnimatedSprite2D.new()

	effect.name = "ArcaneBubbleStorm"

	effect.sprite_frames = storm_frames
	effect.animation = "storm"

	effect.centered = true

	effect.texture_filter = (
		CanvasItem.TEXTURE_FILTER_LINEAR
	)

	effect.scale = Vector2.ONE * ultimate_effect_scale

	# Efek berada di belakang Aero.
	effect.z_as_relative = false
	effect.z_index = 6

	scene_root.add_child(effect)

	effect.global_position = (
		player.global_position + Vector2(0, -25)
	)

	effect.animation_finished.connect(
		effect.queue_free
	)

	effect.play("storm")

	print("ULTIMATE EXPLOSION!")


# ============================================================
# DAMAGE ALL ENEMIES IN RADIUS
# ============================================================

func _damage_enemies_in_radius() -> void:

	var scene_root := get_tree().current_scene

	if scene_root == null:
		return

	var candidates := scene_root.find_children(
		"*",
		"Node2D",
		true,
		false
	)

	var hit_count: int = 0
	var defeated_count: int = 0

	for candidate in candidates:

		if candidate == player:
			continue

		if player.is_ancestor_of(candidate):
			continue

		if not candidate.has_method("apply_bubble_damage"):
			continue

		var enemy := candidate as Node2D

		if enemy == null:
			continue

		if not is_instance_valid(enemy):
			continue

		if _object_has_property(enemy, "is_trapped"):

			if bool(enemy.get("is_trapped")):
				continue

		if _object_has_property(enemy, "is_defeated"):

			if bool(enemy.get("is_defeated")):
				continue

		var distance := player.global_position.distance_to(
			enemy.global_position
		)

		if distance > ultimate_radius:
			continue

		# Damage melalui sistem HollowCrawler.
		var damage_result: Variant = enemy.call(
			"apply_bubble_damage",
			ultimate_damage
		)

		hit_count += 1

		var defeated := bool(damage_result)

		if _object_has_property(enemy, "health"):

			defeated = int(enemy.get("health")) <= 0

		if defeated:

			_grant_ultimate_kill_rewards()

			_defeat_ultimate_enemy(enemy)

			defeated_count += 1

	print(
		"Arcane Bubble Storm mengenai ",
		hit_count,
		" musuh."
	)

	print(
		"Musuh dikalahkan: ",
		defeated_count
	)


# ============================================================
# PROPERTY CHECK
# ============================================================

func _object_has_property(
	object: Object,
	property_name: String
) -> bool:

	if not is_instance_valid(object):
		return false

	for property_info in object.get_property_list():

		if String(property_info.name) == property_name:
			return true

	return false


# ============================================================
# ULTIMATE KILL REWARDS
# ============================================================

func _grant_ultimate_kill_rewards() -> void:

	if not is_instance_valid(player):
		return

	if player.has_method("add_energy"):

		player.call(
			"add_energy",
			ENERGY_REWARD_PER_KILL
		)

	if player.has_method("add_coins"):

		player.call(
			"add_coins",
			COIN_REWARD_PER_KILL
		)

	print(
		"Ultimate kill reward: +",
		ENERGY_REWARD_PER_KILL,
		" Energy, +",
		COIN_REWARD_PER_KILL,
		" Aether Coins."
	)


# ============================================================
# DEFEAT ENEMY + SAFETY REMOVAL
# ============================================================

func _defeat_ultimate_enemy(enemy: Node2D) -> void:

	if not is_instance_valid(enemy):
		return

	# Utamakan animasi death bawaan HollowCrawler.
	if enemy.has_method("defeat_enemy"):

		enemy.call("defeat_enemy")

		# Pengaman agar musuh tetap terhapus jika animasi death macet.
		_force_remove_enemy_after_delay(enemy)

	else:

		enemy.queue_free()


func _force_remove_enemy_after_delay(enemy: Node2D) -> void:

	await get_tree().create_timer(1.5).timeout

	if is_instance_valid(enemy):

		print(
			"Enemy death fallback: menghapus ",
			enemy.name
		)

		enemy.queue_free()


# ============================================================
# ANIMATION FINISHED
# ============================================================

func _on_cast_animation_finished() -> void:

	_finish_cast()


# ============================================================
# FINISH CAST
# ============================================================

func _finish_cast() -> void:

	if is_instance_valid(cast_sprite):

		cast_sprite.queue_free()

		cast_sprite = null

	# Tampilkan sprite Aero asli kembali.
	if is_instance_valid(base_sprite):

		base_sprite.visible = true

	# Matikan kekebalan setelah Ultimate selesai.
	if is_instance_valid(player):

		if _player_has_property("is_ultimate_invulnerable"):

			player.set(
				"is_ultimate_invulnerable",
				false
			)

		# Jangan aktifkan physics kembali jika Aero mati.
		if not bool(_player_value("is_dead", false)):

			player.velocity = Vector2.ZERO

			player.set_physics_process(true)

	is_casting = false

	print("ULTIMATE FINISHED!")
