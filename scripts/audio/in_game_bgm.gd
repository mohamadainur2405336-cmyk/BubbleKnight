
extends Node

const INGAME_MUSIC: AudioStream = preload(
	"res://assets/audio/music/blood_moon_ingame_theme.ogg"
)

@export_range(-30.0, 0.0, 0.5)
var music_volume_db: float = -9.0

var music_player: AudioStreamPlayer


func _ready() -> void:

	music_player = AudioStreamPlayer.new()
	music_player.name = "InGameMusicPlayer"
	music_player.bus = &"Master"
	music_player.volume_db = music_volume_db

	var loop_stream: AudioStream = INGAME_MUSIC.duplicate() as AudioStream

	if loop_stream is AudioStreamOggVorbis:
		var ogg_stream := loop_stream as AudioStreamOggVorbis
		ogg_stream.loop = true

	music_player.stream = loop_stream

	add_child(music_player)
	music_player.play()


func set_music_volume(value_db: float) -> void:

	music_volume_db = clampf(value_db, -30.0, 0.0)

	if is_instance_valid(music_player):
		music_player.volume_db = music_volume_db


func stop_music() -> void:

	if is_instance_valid(music_player):
		music_player.stop()


func resume_music() -> void:

	if is_instance_valid(music_player) and not music_player.playing:
		music_player.play()
