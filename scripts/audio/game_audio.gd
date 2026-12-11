extends Node

# ============================================================
# BUBBLE KNIGHT - CENTRAL GAME AUDIO
# Godot 4.x
# Add this script as an Autoload named: GameAudio
# ============================================================

const SFX_ULTIMATE_RELEASE: AudioStream = preload(
	"res://assets/audio/sfx/ultimate_release.wav"
)
const SFX_ULTIMATE_VOICE: AudioStream = preload(
	"res://assets/audio/sfx/ultimate_voice.wav"
)
const SFX_SHIELD_ACTIVATE: AudioStream = preload(
	"res://assets/audio/sfx/shield_activate.wav"
)
const SFX_BOSS_PHASE_TWO: AudioStream = preload(
	"res://assets/audio/sfx/boss_phase_two.wav"
)
const SFX_VICTORY: AudioStream = preload(
	"res://assets/audio/sfx/victory_sting.wav"
)

@export_group("Audio Volumes")
@export_range(-24.0, 0.0, 0.5)
var ultimate_release_volume_db: float = -4.0

@export_range(-18.0, 0.0, 0.5)
var ultimate_voice_volume_db: float = -1.5

@export_range(-24.0, 0.0, 0.5)
var shield_volume_db: float = -7.0

@export_range(-18.0, 0.0, 0.5)
var phase_two_volume_db: float = -3.5

@export_range(-18.0, 0.0, 0.5)
var victory_volume_db: float = -4.0

@export_group("Music Ducking")
@export var duck_music_during_voice: bool = true
@export var duck_music_during_phase_change: bool = true
@export var duck_music_during_victory: bool = true
@export_range(-30.0, -6.0, 0.5)
var ducked_music_volume_db: float = -17.0

var ultimate_release_player: AudioStreamPlayer
var ultimate_voice_player: AudioStreamPlayer
var shield_player: AudioStreamPlayer
var phase_two_player: AudioStreamPlayer
var victory_player: AudioStreamPlayer

var _current_scene_id: int = 0
var _player_id: int = 0
var _last_shield_active: bool = false

var _ultimate_controller_id: int = 0
var _last_ultimate_casting: bool = false
var _last_ultimate_released: bool = false

var _phase_two_seen: Dictionary = {}

var _has_seen_enemy: bool = false
var _victory_pending: bool = false
var _victory_played: bool = false
var _victory_timer: float = 0.0
const VICTORY_CONFIRM_DELAY: float = 1.85

var _bgm_duck_tween: Tween
var _ducked_bgm_id: int = 0
var _bgm_original_volume_db: float = -9.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_create_audio_players()
	print("[GameAudio] Central audio manager initialized.")


func _create_audio_players() -> void:
	ultimate_release_player = _create_player(
		"UltimateReleaseAudio",
		SFX_ULTIMATE_RELEASE,
		ultimate_release_volume_db
	)
	ultimate_voice_player = _create_player(
		"UltimateVoiceAudio",
		SFX_ULTIMATE_VOICE,
		ultimate_voice_volume_db
	)
	shield_player = _create_player(
		"ShieldActivateAudio",
		SFX_SHIELD_ACTIVATE,
		shield_volume_db
	)
	phase_two_player = _create_player(
		"BossPhaseTwoAudio",
		SFX_BOSS_PHASE_TWO,
		phase_two_volume_db
	)
	victory_player = _create_player(
		"VictoryStingAudio",
		SFX_VICTORY,
		victory_volume_db
	)


func _create_player(
	player_name: String,
	stream: AudioStream,
	volume_db: float
) -> AudioStreamPlayer:
	var audio_player := AudioStreamPlayer.new()
	audio_player.name = player_name
	audio_player.bus = &"Master"
	audio_player.stream = stream
	audio_player.volume_db = volume_db
	audio_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(audio_player)
	return audio_player


func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return

	_reset_for_new_scene(scene)
	_monitor_shield()
	_monitor_ultimate()
	_monitor_boss_phase()
	_monitor_victory(delta)


func _reset_for_new_scene(scene: Node) -> void:
	var scene_id := scene.get_instance_id()
	if scene_id == _current_scene_id:
		return

	_current_scene_id = scene_id
	_player_id = 0
	_last_shield_active = false
	_ultimate_controller_id = 0
	_last_ultimate_casting = false
	_last_ultimate_released = false
	_phase_two_seen.clear()
	_has_seen_enemy = false
	_victory_pending = false
	_victory_played = false
	_victory_timer = 0.0
	_restore_background_music()
	print("[GameAudio] Scene audio state reset.")


# ============================================================
# SHIELD DETECTION
# Player already exposes is_shield_active, so Player.gd does not
# need to be modified for this sound.
# ============================================================

func _monitor_shield() -> void:
	var player_node := get_tree().get_first_node_in_group("player")
	if player_node == null:
		_player_id = 0
		_last_shield_active = false
		return

	var current_id := player_node.get_instance_id()
	if current_id != _player_id:
		_player_id = current_id
		_last_shield_active = false

	var shield_active := bool(
		_read_property(player_node, "is_shield_active", false)
	)

	if shield_active and not _last_shield_active:
		_play_one_shot(shield_player)
		print("[GameAudio] Shield activation cue.")

	_last_shield_active = shield_active


# ============================================================
# ULTIMATE DETECTION
# Voice plays when casting starts. The magical release sound
# plays on the animation frame where effect_already_spawned flips.
# ============================================================

func _monitor_ultimate() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return

	var found_controller: Node = null
	var nodes := scene.find_children("*", "", true, false)

	for node in nodes:
		if (
			_has_property(node, "is_casting")
			and _has_property(node, "effect_already_spawned")
		):
			found_controller = node
			break

	if found_controller == null:
		_ultimate_controller_id = 0
		_last_ultimate_casting = false
		_last_ultimate_released = false
		return

	var controller_id := found_controller.get_instance_id()
	if controller_id != _ultimate_controller_id:
		_ultimate_controller_id = controller_id
		_last_ultimate_casting = false
		_last_ultimate_released = false

	var casting := bool(
		_read_property(found_controller, "is_casting", false)
	)
	var released := bool(
		_read_property(found_controller, "effect_already_spawned", false)
	)

	if casting and not _last_ultimate_casting:
		_play_one_shot(ultimate_voice_player)
		if duck_music_during_voice:
			_duck_background_music(1.25)
		print("[GameAudio] Aero voice: Arcane Bubble Storm!")

	if casting and released and not _last_ultimate_released:
		_play_one_shot(ultimate_release_player)
		print("[GameAudio] Ultimate release sound.")

	_last_ultimate_casting = casting
	_last_ultimate_released = released if casting else false


# ============================================================
# BOSS PHASE TWO DETECTION
# ============================================================

func _monitor_boss_phase() -> void:
	for boss in get_tree().get_nodes_in_group("bosses"):
		if not is_instance_valid(boss):
			continue
		if not _has_property(boss, "phase_two"):
			continue

		var boss_id := boss.get_instance_id()
		var in_phase_two := bool(_read_property(boss, "phase_two", false))

		if in_phase_two and not bool(_phase_two_seen.get(boss_id, false)):
			_phase_two_seen[boss_id] = true
			_play_one_shot(phase_two_player)
			if duck_music_during_phase_change:
				_duck_background_music(2.0)
			print("[GameAudio] Boss Phase II cue.")


# ============================================================
# VICTORY DETECTION
# Plays only after enemies that use apply_bubble_damage have
# all been defeated/captured. A delay lets the final bubble and
# death animation finish before the victory sting.
# ============================================================

func _monitor_victory(delta: float) -> void:
	if _victory_played:
		return

	if not _is_player_alive():
		_victory_pending = false
		_victory_timer = 0.0
		return

	var remaining := _count_living_enemies()

	if remaining > 0:
		_has_seen_enemy = true
		_victory_pending = false
		_victory_timer = 0.0
		return

	if not _has_seen_enemy:
		return

	if not _victory_pending:
		_victory_pending = true
		_victory_timer = VICTORY_CONFIRM_DELAY
		return

	_victory_timer = maxf(_victory_timer - delta, 0.0)
	if _victory_timer > 0.0:
		return

	# Periksa ulang untuk menghindari cue jika masih ada musuh.
	if _count_living_enemies() > 0:
		_victory_pending = false
		return

	if not _is_player_alive():
		_victory_pending = false
		return

	_victory_played = true
	_victory_pending = false
	_play_one_shot(victory_player)
	if duck_music_during_victory:
		_duck_background_music(3.0)
	print("[GameAudio] Victory sting.")


func _count_living_enemies() -> int:
	var scene := get_tree().current_scene
	if scene == null:
		return 0

	var count := 0
	var candidates := scene.find_children("*", "", true, false)

	for candidate in candidates:
		if not candidate.has_method("apply_bubble_damage"):
			continue
		if candidate.is_queued_for_deletion():
			continue
		if bool(_read_property(candidate, "is_defeated", false)):
			continue
		if bool(_read_property(candidate, "is_trapped", false)):
			continue
		if _has_property(candidate, "health"):
			if int(_read_property(candidate, "health", 1)) <= 0:
				continue
		count += 1

	return count


func _is_player_alive() -> bool:
	var player_node := get_tree().get_first_node_in_group("player")
	if player_node == null:
		return true
	return not bool(_read_property(player_node, "is_dead", false))


# ============================================================
# HELPERS
# ============================================================

func _has_property(object: Object, property_name: String) -> bool:
	if not is_instance_valid(object):
		return false
	for info in object.get_property_list():
		if String(info.name) == property_name:
			return true
	return false


func _read_property(
	object: Object,
	property_name: String,
	fallback: Variant
) -> Variant:
	if not _has_property(object, property_name):
		return fallback
	return object.get(property_name)


func _play_one_shot(audio_player: AudioStreamPlayer) -> void:
	if not is_instance_valid(audio_player):
		return
	audio_player.stop()
	audio_player.play()


# ============================================================
# BACKGROUND MUSIC DUCKING
# Briefly lowers InGameMusicPlayer so voice/cinematic cues are
# easier to hear, then restores the original music volume.
# ============================================================

func _duck_background_music(duration: float) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return

	var bgm := scene.find_child(
		"InGameMusicPlayer",
		true,
		false
	) as AudioStreamPlayer

	if bgm == null or not is_instance_valid(bgm):
		return

	var bgm_id := bgm.get_instance_id()
	if bgm_id != _ducked_bgm_id:
		_ducked_bgm_id = bgm_id
		_bgm_original_volume_db = bgm.volume_db

	if _bgm_duck_tween and _bgm_duck_tween.is_running():
		_bgm_duck_tween.kill()

	_bgm_duck_tween = create_tween()
	_bgm_duck_tween.tween_property(
		bgm,
		"volume_db",
		ducked_music_volume_db,
		0.16
	)
	_bgm_duck_tween.tween_interval(maxf(duration, 0.1))
	_bgm_duck_tween.tween_property(
		bgm,
		"volume_db",
		_bgm_original_volume_db,
		0.45
	)
	_bgm_duck_tween.tween_callback(
		Callable(self, "_clear_bgm_duck_state")
	)


func _restore_background_music() -> void:
	if _bgm_duck_tween and _bgm_duck_tween.is_running():
		_bgm_duck_tween.kill()

	var scene := get_tree().current_scene
	if scene != null and _ducked_bgm_id != 0:
		var bgm := scene.find_child(
			"InGameMusicPlayer",
			true,
			false
		) as AudioStreamPlayer
		if is_instance_valid(bgm) and bgm.get_instance_id() == _ducked_bgm_id:
			bgm.volume_db = _bgm_original_volume_db

	_clear_bgm_duck_state()


func _clear_bgm_duck_state() -> void:
	_ducked_bgm_id = 0
	_bgm_duck_tween = null
