extends Node
## Audio-only manager. No scene polling, no gameplay/state changes.
const SFX_ROOT := "res://assets/audio/sfx/"
const VOICE_ROOT := "res://assets/audio/voice/aero/"
@export_range(0.0, 1.0, 0.01) var sfx_volume := 0.85
@export_range(0.0, 1.0, 0.01) var voice_volume := 1.0
@export_range(1, 16, 1) var max_sfx_players := 8
var _players: Array[AudioStreamPlayer] = []
var _voice: AudioStreamPlayer

func _ready() -> void:
	for i in range(max_sfx_players):
		var p := AudioStreamPlayer.new()
		p.name = "SFX_%d" % i
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	_voice = AudioStreamPlayer.new()
	_voice.name = "AeroVoice"
	_voice.bus = "Master"
	add_child(_voice)

func play_sfx(sound_name: String, extra_db: float = 0.0) -> void:
	var path := SFX_ROOT + sound_name + ".wav"
	if not ResourceLoader.exists(path):
		push_warning("SFX tidak ditemukan: " + path)
		return
	var p := _get_player()
	p.stream = load(path)
	p.volume_db = linear_to_db(max(sfx_volume, 0.001)) + extra_db
	p.play()

func play_aero_voice(line_name: String, extra_db: float = 0.0) -> void:
	var path := VOICE_ROOT + line_name + ".wav"
	if not ResourceLoader.exists(path):
		push_warning("Voice Aero tidak ditemukan: " + path)
		return
	_voice.stop()
	_voice.stream = load(path)
	_voice.volume_db = linear_to_db(max(voice_volume, 0.001)) + extra_db
	_voice.play()

func stop_aero_voice() -> void:
	if is_instance_valid(_voice):
		_voice.stop()

func _get_player() -> AudioStreamPlayer:
	for p in _players:
		if not p.playing:
			return p
	_players[0].stop()
	return _players[0]
