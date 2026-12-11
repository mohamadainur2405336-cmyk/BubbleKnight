
extends Node

# ==================================================
# BUBBLE KNIGHT - MENU AUDIO MANAGER
# Godot 4.7.2
# ==================================================

const MUSIC_PATH := "res://assets/audio/music/main_menu_theme.wav"

const HOVER_PATH := "res://assets/audio/sfx/ui_hover.ogg"
const CLICK_PATH := "res://assets/audio/sfx/ui_click.ogg"
const PAGE_PATH := "res://assets/audio/sfx/ui_page_open.ogg"
const LOCKED_PATH := "res://assets/audio/sfx/ui_locked.ogg"

const MUSIC_VOLUME := -14.0
const HOVER_VOLUME := -16.0
const CLICK_VOLUME := -10.0
const PAGE_VOLUME := -12.0
const LOCKED_VOLUME := -9.0

var menu_root: Node

var music_player: AudioStreamPlayer
var hover_player: AudioStreamPlayer
var click_player: AudioStreamPlayer
var page_player: AudioStreamPlayer
var locked_player: AudioStreamPlayer

var music_stream: AudioStream
var hover_stream: AudioStream
var click_stream: AudioStream
var page_stream: AudioStream
var locked_stream: AudioStream

var music_tween: Tween

var last_hover_time := 0


# ==================================================
# READY
# ==================================================

func _ready() -> void:

	process_mode = Node.PROCESS_MODE_ALWAYS

	# MenuAudio harus menjadi anak langsung MainMenu.
	menu_root = get_parent()

	_create_audio_players()
	_load_audio_assets()

	# Deteksi tombol yang dibuat secara dinamis.
	get_tree().node_added.connect(
		_on_node_added
	)

	call_deferred(
		"connect_existing_buttons"
	)

	# Start lobby music.
	call_deferred(
		"play_menu_music"
	)

	print("Bubble Knight Audio Manager Ready!")


# ==================================================
# CREATE AUDIO PLAYERS
# ==================================================

func _create_audio_players() -> void:

	music_player = _create_player(
		"MenuMusic",
		MUSIC_VOLUME
	)

	hover_player = _create_player(
		"HoverSound",
		HOVER_VOLUME
	)

	click_player = _create_player(
		"ClickSound",
		CLICK_VOLUME
	)

	page_player = _create_player(
		"PageSound",
		PAGE_VOLUME
	)

	locked_player = _create_player(
		"LockedSound",
		LOCKED_VOLUME
	)

	music_player.finished.connect(
		_on_music_finished
	)


func _create_player(
	player_name: String,
	volume: float
) -> AudioStreamPlayer:

	var player := AudioStreamPlayer.new()

	player.name = player_name

	player.volume_db = volume

	player.process_mode = Node.PROCESS_MODE_ALWAYS

	player.bus = "Master"

	player.max_polyphony = 1

	add_child(player)

	return player


# ==================================================
# LOAD AUDIO ASSETS
# ==================================================

func _load_stream(path: String) -> AudioStream:

	if not ResourceLoader.exists(path):

		push_warning(
			"Audio file belum ditemukan: " + path
		)

		return null

	var stream: AudioStream = load(path) as AudioStream

	if stream == null:

		push_warning(
			"Gagal memuat audio: " + path
		)

	return stream


func _load_audio_assets() -> void:

	music_stream = _load_stream(MUSIC_PATH)

	hover_stream = _load_stream(HOVER_PATH)

	click_stream = _load_stream(CLICK_PATH)

	page_stream = _load_stream(PAGE_PATH)

	locked_stream = _load_stream(LOCKED_PATH)

	# Enable seamless looping for Ogg Vorbis.
	if music_stream is AudioStreamOggVorbis:

		var ogg := (
			music_stream as AudioStreamOggVorbis
		).duplicate() as AudioStreamOggVorbis

		ogg.loop = true
		ogg.loop_offset = 0.0

		music_stream = ogg


# ==================================================
# BACKGROUND MUSIC
# ==================================================

func play_menu_music() -> void:

	if music_stream == null:
		return

	if music_player.playing:
		return

	music_player.stream = music_stream

	# Start softly.
	music_player.volume_db = -35.0

	music_player.play()

	# Fade in.
	if music_tween and music_tween.is_running():
		music_tween.kill()

	music_tween = create_tween()

	music_tween.set_trans(
		Tween.TRANS_SINE
	)

	music_tween.set_ease(
		Tween.EASE_OUT
	)

	music_tween.tween_property(
		music_player,
		"volume_db",
		MUSIC_VOLUME,
		2.5
	)


func stop_menu_music() -> void:

	if music_tween and music_tween.is_running():
		music_tween.kill()

	music_player.stop()


func _on_music_finished() -> void:

	# Fallback loop if the imported stream
	# does not have its own loop enabled.
	if music_stream != null and not music_player.playing:

		music_player.play()


# ==================================================
# PLAY SOUND
# ==================================================

func _play_sound(
	player: AudioStreamPlayer,
	stream: AudioStream
) -> void:

	if player == null or stream == null:
		return

	player.stop()

	player.stream = stream

	player.play()


# ==================================================
# BUTTON HOVER
# ==================================================

func play_hover() -> void:

	var now := Time.get_ticks_msec()

	# Avoid excessive repeated sounds.
	if now - last_hover_time < 80:
		return

	last_hover_time = now

	_play_sound(
		hover_player,
		hover_stream
	)


# ==================================================
# BUTTON CLICK
# ==================================================

func play_click() -> void:

	_play_sound(
		click_player,
		click_stream
	)


# ==================================================
# PAGE TRANSITION
# ==================================================

func play_page() -> void:

	_play_sound(
		page_player,
		page_stream
	)


# ==================================================
# LOCKED ITEM
# ==================================================

func play_locked() -> void:

	_play_sound(
		locked_player,
		locked_stream
	)


# ==================================================
# AUTO DETECT MENU BUTTONS
# ==================================================

func _on_node_added(node: Node) -> void:

	if not node is Button:
		return

	if not _belongs_to_menu(node):
		return

	_connect_menu_button(node as Button)


func _belongs_to_menu(node: Node) -> bool:

	var current: Node = node

	while current != null:

		if current == menu_root:
			return true

		current = current.get_parent()

	return false


func connect_existing_buttons() -> void:

	if not is_instance_valid(menu_root):
		return

	_scan_buttons(menu_root)


func _scan_buttons(parent: Node) -> void:

	for child in parent.get_children():

		if child is Button:

			_connect_menu_button(
				child as Button
			)

		_scan_buttons(child)


func _connect_menu_button(button: Button) -> void:

	if button.has_meta("menu_audio_connected"):
		return

	button.set_meta(
		"menu_audio_connected",
		true
	)

	# Mouse enters.
	button.mouse_entered.connect(
		play_hover
	)

	# Mouse presses.
	button.button_down.connect(
		play_click
	)

	# Button is activated.
	button.pressed.connect(
		_on_menu_button_pressed.bind(
			String(button.name)
		)
	)


# ==================================================
# BUTTON ACTION AUDIO
# ==================================================

func _on_menu_button_pressed(button_name: String) -> void:

	match button_name:

		# Opening and closing pages.
		"Play", \
		"LevelSelect", \
		"Character", \
		"Shop", \
		"Controls", \
		"LevelBack", \
		"CharacterBack", \
		"ShopBack", \
		"ControlsBack":

			play_page()

		# Locked levels and characters.
		"Level02", \
		"Level03", \
		"Character02", \
		"Character03", \
		"CharacterPrevious", \
		"CharacterNext", \
		"MoonlightArmor", \
		"CrimsonBubble", \
		"VioletTrail":

			play_locked()

		_:
			pass


# ==================================================
# CLEANUP
# ==================================================

func _exit_tree() -> void:

	if get_tree().node_added.is_connected(
		_on_node_added
	):

		get_tree().node_added.disconnect(
			_on_node_added
		)
