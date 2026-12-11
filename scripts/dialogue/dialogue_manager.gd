
extends CanvasLayer

# ==================================================
# CHARACTER PROFILE
# ==================================================

const CHARACTER_PROFILE: CharacterProfile = preload(
	"res://data/characters/aero_profile.tres"
)

# Atlas Aero Dark Fantasy.
const AERO_ATLAS_PATH := "res://assets/characters/aero/aero_dark_fantasy_atlas.png"

# Area kepala dan tubuh atas Aero dari frame idle pertama.
const AERO_PORTRAIT_RECT := Rect2(8, 4, 112, 98)


# ==================================================
# DIALOGUE SETTINGS
# ==================================================

@export_group("Dialogue Settings")

@export var typewriter_speed: float = 38.0

@export var panel_background_color: Color = Color(
	0.025,
	0.018,
	0.045,
	0.96
)

@export var accent_color: Color = Color(
	0.72,
	0.48,
	1.0,
	1.0
)

@export var dialogue_text_size: int = 19
@export var speaker_text_size: int = 16


# ==================================================
# TYPOGRAPHY
# Cinzel untuk nama pembicara.
# Marcellus untuk isi dialog.
# ==================================================

@export_group("Dialogue Typography")

@export var dialogue_title_font: Font
@export var dialogue_body_font: Font


# ==================================================
# DIALOGUE AUDIO
# ==================================================

@export_group("Dialogue Audio")

@export var dialogue_tick_volume_db: float = -22.0

@export_range(0.03, 0.30, 0.01)
var dialogue_tick_interval: float = 0.085

@export var dialogue_voice_volume_db: float = -3.0


# ==================================================
# VARIABLES
# ==================================================

var dialogue_lines: Array[Dictionary] = []

var current_line_index: int = 0

var current_text: String = ""
var visible_characters: int = 0

var typing: bool = false
var dialogue_active: bool = false

var previous_pause_state: bool = false
var pause_game_during_dialogue: bool = true

# Audio players.
var dialogue_tick_audio: AudioStreamPlayer = null
var dialogue_voice_audio: AudioStreamPlayer = null

var dialogue_tick_timer: float = 0.0

var dialogue_voice_cache: Dictionary = {}

# Cached Aero portrait atlas.
var aero_portrait_atlas: Texture2D = null

const DIALOGUE_TICK_SOUND: AudioStream = preload(
	"res://assets/audio/sfx/dialogue_tick.wav"
)


# ==================================================
# UI NODES
# ==================================================

var dialogue_root: Control
var background_overlay: ColorRect
var dialogue_panel: PanelContainer

var portrait_holder: Control
var portrait_texture: TextureRect
var portrait_placeholder: Label

var speaker_label: Label
var dialogue_text: Label
var continue_label: Label


# ==================================================
# READY
# ==================================================

func _ready() -> void:

	layer = 100

	# Dialogue tetap berjalan ketika game di-pause.
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Muat Cinzel dan Marcellus sebelum UI dibuat.
	_resolve_dialogue_fonts()

	setup_dialogue_audio()

	build_dialogue_ui()

	hide_dialogue()

	# Terapkan font ke InventoryHUD setelah scene siap.
	if not get_tree().scene_changed.is_connected(
		_on_inventory_scene_changed
	):
		get_tree().scene_changed.connect(
			_on_inventory_scene_changed
		)

	call_deferred("_apply_inventory_fonts")


# ==================================================
# FONT LOADER
# ==================================================

func _resolve_dialogue_fonts() -> void:

	if dialogue_title_font == null:

		dialogue_title_font = _find_project_font(
			"res://",
			"cinzel"
		)

	if dialogue_body_font == null:

		dialogue_body_font = _find_project_font(
			"res://",
			"marcellus"
		)

	# Fallback jika file font tidak ditemukan di dalam project.
	if dialogue_title_font == null:

		var title_fallback := SystemFont.new()

		title_fallback.font_names = PackedStringArray([
			"Cinzel",
			"Georgia",
			"Times New Roman"
		])

		title_fallback.allow_system_fallback = true
		title_fallback.font_weight = 700

		dialogue_title_font = title_fallback

	if dialogue_body_font == null:

		var body_fallback := SystemFont.new()

		body_fallback.font_names = PackedStringArray([
			"Marcellus",
			"Georgia",
			"Arial"
		])

		body_fallback.allow_system_fallback = true

		dialogue_body_font = body_fallback


func _find_project_font(
	directory_path: String,
	font_keyword: String,
	depth: int = 0
) -> Font:

	if depth > 8:
		return null

	var directory := DirAccess.open(directory_path)

	if directory == null:
		return null

	directory.list_dir_begin()

	while true:

		var file_name := directory.get_next()

		if file_name.is_empty():
			break

		if file_name == "." or file_name == "..":
			continue

		var full_path := directory_path.path_join(file_name)

		if directory.current_is_dir():

			# Abaikan folder cache/editor.
			if file_name.begins_with("."):
				continue

			var nested_font := _find_project_font(
				full_path,
				font_keyword,
				depth + 1
			)

			if nested_font != null:

				directory.list_dir_end()

				return nested_font

		else:

			var extension := file_name.get_extension().to_lower()

			if (
				extension in ["ttf", "otf"]
				and file_name.to_lower().contains(font_keyword)
			):

				var loaded_resource: Resource = load(
					full_path
				)

				if loaded_resource is Font:

					directory.list_dir_end()

					return loaded_resource as Font

	directory.list_dir_end()

	return null


# ==================================================
# INVENTORY TYPOGRAPHY
# ==================================================

func _on_inventory_scene_changed(_scene: Node) -> void:

	call_deferred("_apply_inventory_fonts")


func _apply_inventory_fonts() -> void:

	var scene_root := get_tree().current_scene

	if scene_root == null:
		return

	var inventory_root := scene_root.find_child(
		"InventoryHUD",
		true,
		false
	)

	if inventory_root == null:
		return

	_apply_inventory_font_recursive(
		inventory_root
	)


func _apply_inventory_font_recursive(node: Node) -> void:

	if node is Label:

		var label := node as Label

		var label_identity := (
			String(label.name) + " " + label.text
		).to_lower()

		var is_heading := (
			label_identity.contains("title")
			or label_identity.contains("heading")
			or label_identity.contains("header")
			or label_identity.contains("section")
			or label_identity.contains("inventory title")
		)

		var selected_font: Font = dialogue_body_font

		if is_heading:
			selected_font = dialogue_title_font

		if selected_font != null:

			label.add_theme_font_override(
				"font",
				selected_font
			)

	elif node is Button:

		if dialogue_body_font != null:

			(node as Button).add_theme_font_override(
				"font",
				dialogue_body_font
			)

	elif node is RichTextLabel:

		if dialogue_body_font != null:

			(node as RichTextLabel).add_theme_font_override(
				"normal_font",
				dialogue_body_font
			)

	elif node is LineEdit:

		if dialogue_body_font != null:

			(node as LineEdit).add_theme_font_override(
				"font",
				dialogue_body_font
			)

	elif node is TextEdit:

		if dialogue_body_font != null:

			(node as TextEdit).add_theme_font_override(
				"font",
				dialogue_body_font
			)

	for child in node.get_children():

		_apply_inventory_font_recursive(child)


# ==================================================
# DIALOGUE AUDIO SETUP
# ==================================================

func setup_dialogue_audio() -> void:

	dialogue_tick_audio = AudioStreamPlayer.new()

	dialogue_tick_audio.name = "DialogueTickAudio"
	dialogue_tick_audio.bus = &"Master"

	dialogue_tick_audio.stream = DIALOGUE_TICK_SOUND

	dialogue_tick_audio.volume_db = dialogue_tick_volume_db

	dialogue_tick_audio.process_mode = Node.PROCESS_MODE_ALWAYS

	add_child(dialogue_tick_audio)


	dialogue_voice_audio = AudioStreamPlayer.new()

	dialogue_voice_audio.name = "DialogueVoiceAudio"
	dialogue_voice_audio.bus = &"Master"

	dialogue_voice_audio.volume_db = dialogue_voice_volume_db

	dialogue_voice_audio.process_mode = Node.PROCESS_MODE_ALWAYS

	add_child(dialogue_voice_audio)


# ==================================================
# BUILD UI
# Semua komponen dibuat dari script.
# ==================================================

func build_dialogue_ui() -> void:

	dialogue_root = Control.new()

	dialogue_root.name = "DialogueRoot"

	dialogue_root.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	dialogue_root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	add_child(dialogue_root)


	# --------------------------------------------------
	# BACKGROUND OVERLAY
	# --------------------------------------------------

	background_overlay = ColorRect.new()

	background_overlay.color = Color(
		0.0,
		0.0,
		0.0,
		0.30
	)

	background_overlay.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	background_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE

	dialogue_root.add_child(background_overlay)


	# --------------------------------------------------
	# DIALOGUE PANEL
	# --------------------------------------------------

	dialogue_panel = PanelContainer.new()

	dialogue_panel.name = "DialoguePanel"

	dialogue_panel.anchor_left = 0.04
	dialogue_panel.anchor_right = 0.96

	dialogue_panel.anchor_top = 0.70
	dialogue_panel.anchor_bottom = 0.96

	dialogue_panel.custom_minimum_size = Vector2(
		0.0,
		190.0
	)

	var panel_style := StyleBoxFlat.new()

	panel_style.bg_color = panel_background_color

	panel_style.border_color = Color(
		0.78,
		0.61,
		0.34,
		1.0
	)

	panel_style.set_border_width_all(2)

	panel_style.set_corner_radius_all(12)

	panel_style.anti_aliasing = true

	panel_style.content_margin_left = 16.0
	panel_style.content_margin_right = 16.0

	panel_style.content_margin_top = 13.0
	panel_style.content_margin_bottom = 13.0

	panel_style.shadow_color = Color(
		0.24,
		0.08,
		0.42,
		0.72
	)

	panel_style.shadow_size = 10

	panel_style.shadow_offset = Vector2(0, 4)

	dialogue_panel.add_theme_stylebox_override(
		"panel",
		panel_style
	)

	dialogue_root.add_child(dialogue_panel)


	# --------------------------------------------------
	# HORIZONTAL LAYOUT
	# --------------------------------------------------

	var horizontal := HBoxContainer.new()

	horizontal.add_theme_constant_override(
		"separation",
		18
	)

	dialogue_panel.add_child(horizontal)


	# --------------------------------------------------
	# CHARACTER PORTRAIT HOLDER
	# --------------------------------------------------

	portrait_holder = Control.new()

	portrait_holder.custom_minimum_size = Vector2(
		132.0,
		132.0
	)

	portrait_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	horizontal.add_child(portrait_holder)


	# --------------------------------------------------
	# PORTRAIT BACKGROUND
	# --------------------------------------------------

	var portrait_background := PanelContainer.new()

	portrait_background.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	var portrait_style := StyleBoxFlat.new()

	portrait_style.bg_color = Color(
		0.09,
		0.045,
		0.13,
		1.0
	)

	portrait_style.border_color = Color(
		0.78,
		0.61,
		0.34,
		1.0
	)

	portrait_style.set_border_width_all(2)

	portrait_style.set_corner_radius_all(8)

	portrait_style.anti_aliasing = true

	portrait_style.shadow_color = Color(
		0.42,
		0.16,
		0.68,
		0.58
	)

	portrait_style.shadow_size = 5

	portrait_background.add_theme_stylebox_override(
		"panel",
		portrait_style
	)

	portrait_holder.add_child(portrait_background)


	# --------------------------------------------------
	# PORTRAIT IMAGE
	# --------------------------------------------------

	portrait_texture = TextureRect.new()

	portrait_texture.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	portrait_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE

	portrait_texture.stretch_mode = (
		TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	)

	portrait_texture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	portrait_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE

	portrait_holder.add_child(portrait_texture)


	# --------------------------------------------------
	# PORTRAIT PLACEHOLDER
	# --------------------------------------------------

	portrait_placeholder = Label.new()

	portrait_placeholder.text = "A"

	portrait_placeholder.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	portrait_placeholder.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	portrait_placeholder.vertical_alignment = (
		VERTICAL_ALIGNMENT_CENTER
	)

	portrait_placeholder.add_theme_font_size_override(
		"font_size",
		55
	)

	portrait_placeholder.add_theme_color_override(
		"font_color",
		Color(0.88, 0.72, 1.0, 1.0)
	)

	if dialogue_title_font != null:

		portrait_placeholder.add_theme_font_override(
			"font",
			dialogue_title_font
		)

	portrait_holder.add_child(portrait_placeholder)


	# --------------------------------------------------
	# RIGHT SIDE CONTENT
	# --------------------------------------------------

	var vertical := VBoxContainer.new()

	vertical.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	vertical.size_flags_vertical = Control.SIZE_EXPAND_FILL

	vertical.add_theme_constant_override(
		"separation",
		8
	)

	horizontal.add_child(vertical)


	# --------------------------------------------------
	# SPEAKER NAME
	# --------------------------------------------------

	speaker_label = Label.new()

	speaker_label.text = CHARACTER_PROFILE.character_name

	speaker_label.add_theme_font_size_override(
		"font_size",
		speaker_text_size
	)

	speaker_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.84, 0.55, 1.0)
	)

	speaker_label.add_theme_color_override(
		"font_outline_color",
		Color(0.025, 0.012, 0.045, 1.0)
	)

	speaker_label.add_theme_constant_override(
		"outline_size",
		2
	)

	if dialogue_title_font != null:

		speaker_label.add_theme_font_override(
			"font",
			dialogue_title_font
		)

	vertical.add_child(speaker_label)


	# --------------------------------------------------
	# DIALOGUE TEXT
	# --------------------------------------------------

	dialogue_text = Label.new()

	dialogue_text.text = ""

	dialogue_text.autowrap_mode = (
		TextServer.AUTOWRAP_WORD_SMART
	)

	dialogue_text.size_flags_horizontal = (
		Control.SIZE_EXPAND_FILL
	)

	dialogue_text.size_flags_vertical = (
		Control.SIZE_EXPAND_FILL
	)

	dialogue_text.custom_minimum_size = Vector2(
		0.0,
		75.0
	)

	dialogue_text.add_theme_font_size_override(
		"font_size",
		dialogue_text_size
	)

	dialogue_text.add_theme_color_override(
		"font_color",
		CHARACTER_PROFILE.default_text_color
	)

	dialogue_text.add_theme_color_override(
		"font_outline_color",
		Color(0.018, 0.008, 0.035, 0.95)
	)

	dialogue_text.add_theme_constant_override(
		"outline_size",
		1
	)

	dialogue_text.add_theme_constant_override(
		"line_spacing",
		5
	)

	if dialogue_body_font != null:

		dialogue_text.add_theme_font_override(
			"font",
			dialogue_body_font
		)

	vertical.add_child(dialogue_text)


	# --------------------------------------------------
	# CONTINUE INDICATOR
	# --------------------------------------------------

	continue_label = Label.new()

	continue_label.text = "ENTER  —  LANJUT"

	continue_label.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_RIGHT
	)

	continue_label.add_theme_font_size_override(
		"font_size",
		11
	)

	continue_label.add_theme_color_override(
		"font_color",
		Color(0.86, 0.76, 1.0, 1.0)
	)

	if dialogue_body_font != null:

		continue_label.add_theme_font_override(
			"font",
			dialogue_body_font
		)

	vertical.add_child(continue_label)


# ==================================================
# SHOW DIALOGUE
# ==================================================

func show_dialogue(
	lines: Array,
	pause_game: bool = true
) -> void:

	if lines.is_empty():
		return

	dialogue_lines.clear()

	for line in lines:

		if line is Dictionary:

			dialogue_lines.append(line)

	if dialogue_lines.is_empty():
		return

	current_line_index = 0

	dialogue_active = true

	pause_game_during_dialogue = pause_game

	previous_pause_state = get_tree().paused

	if pause_game:

		get_tree().paused = true

	dialogue_root.show()

	background_overlay.show()

	dialogue_panel.show()

	show_current_line()

	print("[Dialogue] Dialogue started.")


# ==================================================
# SHOW CURRENT LINE
# ==================================================

func show_current_line() -> void:

	if current_line_index < 0:
		return

	if current_line_index >= dialogue_lines.size():
		return

	var line: Dictionary = dialogue_lines[
		current_line_index
	]

	var speaker := str(
		line.get(
			"speaker",
			CHARACTER_PROFILE.character_name
		)
	)

	current_text = str(
		line.get(
			"text",
			""
		)
	)

	speaker_label.text = speaker

	dialogue_text.text = current_text

	visible_characters = 0

	dialogue_text.visible_characters = 0

	typing = true

	dialogue_tick_timer = 0.0

	update_current_portrait(line)

	play_dialogue_voice(line)


# ==================================================
# PLAY VOICE FOR CURRENT DIALOGUE LINE
# ==================================================

func play_dialogue_voice(line: Dictionary) -> void:

	if not is_instance_valid(dialogue_voice_audio):
		return

	dialogue_voice_audio.stop()

	var voice_value: Variant = line.get("voice", null)

	if voice_value == null:
		return

	var voice_stream: AudioStream = null

	if voice_value is AudioStream:

		voice_stream = voice_value as AudioStream

	elif voice_value is String or voice_value is StringName:

		var voice_path: String = String(
			voice_value
		).strip_edges()

		if voice_path.is_empty():
			return

		if dialogue_voice_cache.has(voice_path):

			voice_stream = dialogue_voice_cache[
				voice_path
			] as AudioStream

		else:

			if not ResourceLoader.exists(voice_path):

				push_warning(
					"[Dialogue] Voice file tidak ditemukan: "
					+ voice_path
				)

				return

			var loaded_resource: Resource = load(
				voice_path
			)

			if loaded_resource is AudioStream:

				voice_stream = loaded_resource as AudioStream

				dialogue_voice_cache[voice_path] = voice_stream

	if voice_stream == null:

		push_warning(
			"[Dialogue] Isi key 'voice' harus AudioStream atau path audio."
		)

		return

	dialogue_voice_audio.stream = voice_stream

	dialogue_voice_audio.volume_db = dialogue_voice_volume_db

	dialogue_voice_audio.play()


# ==================================================
# GET AERO PORTRAIT
# ==================================================

func get_aero_portrait() -> Texture2D:

	if aero_portrait_atlas == null:

		if not ResourceLoader.exists(AERO_ATLAS_PATH):

			push_warning(
				"Atlas portrait Aero tidak ditemukan: "
				+ AERO_ATLAS_PATH
			)

			return CHARACTER_PROFILE.portrait

		aero_portrait_atlas = load(
			AERO_ATLAS_PATH
		) as Texture2D

	if aero_portrait_atlas == null:

		return CHARACTER_PROFILE.portrait

	var atlas_texture := AtlasTexture.new()

	atlas_texture.atlas = aero_portrait_atlas

	atlas_texture.region = AERO_PORTRAIT_RECT

	atlas_texture.filter_clip = true

	return atlas_texture


# ==================================================
# UPDATE PORTRAIT
# ==================================================

func update_current_portrait(line: Dictionary) -> void:

	# Default portrait menggunakan Aero Dark Fantasy.
	var selected_portrait: Texture2D = get_aero_portrait()

	var speaker := str(
		line.get("speaker", "")
	)

	# Echo / Gauntlet tetap menggunakan portrait khusus lama.
	if (
		speaker.to_lower().contains("echo")
		or speaker.to_lower().contains("gauntlet")
	):

		if CHARACTER_PROFILE.echo_portrait != null:

			selected_portrait = CHARACTER_PROFILE.echo_portrait

	# Portrait khusus dari Dictionary dialog tetap didukung.
	var custom_portrait: Variant = line.get(
		"portrait",
		null
	)

	if custom_portrait is Texture2D:

		selected_portrait = custom_portrait

	portrait_texture.texture = selected_portrait

	portrait_texture.visible = selected_portrait != null

	portrait_placeholder.visible = selected_portrait == null

	portrait_placeholder.text = (
		CHARACTER_PROFILE.character_name.substr(0, 1)
	)


# ==================================================
# PROCESS
# Hanya menjalankan animasi typewriter.
# ==================================================

func _process(delta: float) -> void:

	if not dialogue_active:
		return

	update_typewriter(delta)


# ==================================================
# DIALOGUE INPUT - ENTER ONLY
#
# Enter = menyelesaikan teks / lanjut dialog.
# Numpad Enter = fungsi yang sama.
# F dan interact tidak bisa skip dialog.
# ==================================================

func _input(event: InputEvent) -> void:

	if not dialogue_active:
		return

	if not event is InputEventKey:
		return

	var key_event := event as InputEventKey

	if not key_event.pressed:
		return

	if key_event.echo:
		return

	var enter_pressed := (
		key_event.keycode == KEY_ENTER
		or key_event.keycode == KEY_KP_ENTER
		or key_event.physical_keycode == KEY_ENTER
		or key_event.physical_keycode == KEY_KP_ENTER
	)

	if not enter_pressed:
		return

	advance_dialogue()

	get_viewport().set_input_as_handled()


# ==================================================
# TYPEWRITER
# ==================================================

func update_typewriter(delta: float) -> void:

	if not typing:
		return

	dialogue_tick_timer = maxf(
		dialogue_tick_timer - delta,
		0.0
	)

	var previous_visible: int = visible_characters

	var characters_to_show: int = maxi(
		1,
		int(typewriter_speed * delta)
	)

	visible_characters = mini(
		visible_characters + characters_to_show,
		current_text.length()
	)

	dialogue_text.visible_characters = visible_characters

	# Mainkan efek ketikan saat karakter baru muncul.
	if visible_characters > previous_visible:

		play_dialogue_tick()

	if visible_characters >= current_text.length():

		typing = false


# ==================================================
# PLAY DIALOGUE TICK
# ==================================================

func play_dialogue_tick() -> void:

	if dialogue_tick_timer > 0.0:
		return

	if not is_instance_valid(dialogue_tick_audio):
		return

	if (
		visible_characters <= 0
		or visible_characters > current_text.length()
	):

		return

	var typed_character: String = current_text.substr(
		visible_characters - 1,
		1
	)

	# Jangan bunyikan efek untuk spasi atau tanda baca.
	if typed_character.strip_edges().is_empty():

		return

	if typed_character in [
		".",
		",",
		"!",
		"?",
		":",
		";",
		"-",
		"—",
		"\"",
		"'"
	]:

		return

	dialogue_tick_audio.stop()

	dialogue_tick_audio.play()

	dialogue_tick_timer = dialogue_tick_interval


# ==================================================
# ADVANCE DIALOGUE
# ==================================================

func advance_dialogue() -> void:

	# Enter pertama menyelesaikan teks yang sedang diketik.
	if typing:

		dialogue_text.visible_characters = -1

		typing = false

		return

	# Enter berikutnya melanjutkan dialog.
	current_line_index += 1

	if current_line_index >= dialogue_lines.size():

		close_dialogue()

		return

	show_current_line()


# ==================================================
# CLOSE DIALOGUE
# ==================================================

func close_dialogue() -> void:

	dialogue_active = false

	typing = false

	if is_instance_valid(dialogue_voice_audio):

		dialogue_voice_audio.stop()

	if is_instance_valid(dialogue_tick_audio):

		dialogue_tick_audio.stop()

	hide_dialogue()

	if pause_game_during_dialogue:

		get_tree().paused = previous_pause_state

	print("[Dialogue] Dialogue finished.")


# ==================================================
# HIDE DIALOGUE
# ==================================================

func hide_dialogue() -> void:

	if is_instance_valid(dialogue_root):

		dialogue_root.hide()


# ==================================================
# CHECK STATUS
# ==================================================

func is_dialogue_active() -> bool:

	return dialogue_active
