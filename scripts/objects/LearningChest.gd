
extends Node2D

signal learning_completed


# ============================================================
# LEARNING MATERIAL
# ============================================================

@export_group("Learning Content")

@export var lesson_title: String = "PRIVATE ACCESS"

@export_multiline var lesson_description: String = "Encapsulation adalah konsep dalam pemrograman berorientasi objek yang membungkus data dan metode dalam sebuah class serta mengatur akses terhadap bagian-bagian tersebut.\n\nPrivate merupakan access modifier yang membatasi akses terhadap atribut atau metode agar hanya dapat diakses dari dalam class tempat anggota tersebut didefinisikan."

@export_multiline var code_example: String = "class Player {\n    private int health = 100;\n}"

@export_multiline var question_text: String = "Jika atribut health menggunakan access modifier private, pernyataan mana yang benar?"

@export var answer_options: Array[String] = [
	"A. Semua class dapat mengaksesnya secara langsung.",
	"B. Hanya class tempat atribut tersebut didefinisikan yang dapat mengaksesnya secara langsung.",
	"C. Atribut tersebut tidak dapat digunakan sama sekali."
]

@export_range(0, 2, 1) var correct_answer_index: int = 1

@export_multiline var hint_text: String = "Private membatasi akses dari luar class. Namun, atribut tersebut tetap bisa digunakan di dalam class pemiliknya."


# ============================================================
# TYPOGRAPHY
# ============================================================

@export_group("Typography")

# Isi dengan file font Cinzel (TTF/OTF) dari folder project.
@export var title_font: Font

# Isi dengan file font Marcellus (TTF/OTF) dari folder project.
@export var body_font: Font


# ============================================================
# INTERACTION
# ============================================================

@export_group("Interaction")

@export var interaction_key: Key = KEY_F


# ============================================================
# COLORS
# ============================================================

const CHEST_INACTIVE_TINT := Color(
	0.45, 0.45, 0.55, 1.0
)

const CHEST_ACTIVE_TINT := Color.WHITE


# ============================================================
# NODES
# ============================================================

@onready var chest_visual: AnimatedSprite2D = $ChestVisual

@onready var interaction_area: Area2D = $InteractionArea


# ============================================================
# STATE
# ============================================================

var available: bool = false
var is_completed: bool = false

var player_nearby: bool = false
var nearby_player: Node2D = null

var panel_open: bool = false
var chest_has_opened: bool = false

var visual_is_active: bool = false

var prompt: Label

var panel_layer: CanvasLayer
var panel_overlay: Control

var hint_label: Label
var hint_button: Button
var feedback_label: Label

var answer_buttons: Array[Button] = []


# ============================================================
# READY
# ============================================================

func _ready() -> void:

	process_mode = Node.PROCESS_MODE_ALWAYS

	add_to_group("learning_chests")

	interaction_area.monitoring = true

	_setup_animations()

	# Peti awalnya redup.
	chest_visual.modulate = CHEST_INACTIVE_TINT

	_create_prompt()

	_build_learning_panel()

	_apply_chest_fonts()

	update_prompt()

	print("[LearningChest] Initialized.")


# ============================================================
# ANIMATION SETUP
# ============================================================

func _setup_animations() -> void:

	if chest_visual.sprite_frames == null:

		push_error(
			"[LearningChest] SpriteFrames belum dipasang."
		)

		return

	var frames := chest_visual.sprite_frames

	if frames.has_animation("idle"):

		frames.set_animation_loop(
			"idle",
			true
		)

	else:

		push_warning("Animasi idle tidak ditemukan.")

	if frames.has_animation("open"):

		frames.set_animation_loop(
			"open",
			false
		)

	else:

		push_warning("Animasi open tidak ditemukan.")

	if frames.has_animation("complete"):

		frames.set_animation_loop(
			"complete",
			true
		)

	else:

		push_warning("Animasi complete tidak ditemukan.")

	chest_visual.play("idle")


func _play_chest_animation(
	animation_name: String
) -> bool:

	if chest_visual.sprite_frames == null:
		return false

	if not chest_visual.sprite_frames.has_animation(
		animation_name
	):

		push_warning(
			"Animasi tidak ditemukan: " + animation_name
		)

		return false

	if chest_visual.sprite_frames.get_frame_count(
		animation_name
	) <= 0:

		return false

	chest_visual.play(animation_name)

	return true


# ============================================================
# CHEST VISUAL STATE
# ============================================================

func _update_chest_appearance() -> void:

	if not is_instance_valid(chest_visual):
		return

	var should_glow := available or is_completed

	if should_glow == visual_is_active:
		return

	visual_is_active = should_glow

	var target_color := CHEST_ACTIVE_TINT

	if not should_glow:
		target_color = CHEST_INACTIVE_TINT

	var tween := create_tween()

	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_OUT)

	tween.tween_property(
		chest_visual,
		"modulate",
		target_color,
		0.35
	)


# ============================================================
# AVAILABLE STATE
# DIPANGGIL OLEH DOOR.GD
# ============================================================

func set_available(value: bool) -> void:

	var old_value := available

	available = value and not is_completed

	_update_chest_appearance()

	update_prompt()

	if available and not old_value:

		print(
			"[LearningChest] Peti sekarang aktif."
		)


# ============================================================
# PHYSICS
# ============================================================

func _physics_process(_delta: float) -> void:

	if get_tree().paused:
		return

	if not is_instance_valid(interaction_area):
		return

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


# ============================================================
# INTERACTION PROMPT
# ============================================================

func _create_prompt() -> void:

	prompt = Label.new()

	prompt.name = "ChestPrompt"

	# Posisi tepat di atas peti.
	prompt.position = Vector2(-120, -140)

	prompt.size = Vector2(240, 45)

	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	prompt.text = "[F] BUKA PETI"

	prompt.add_theme_font_size_override(
		"font_size",
		14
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
	prompt.z_as_relative = true

	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE

	prompt.visible = false

	# Kembalikan ke parent yang sebelumnya berhasil.
	interaction_area.add_child(prompt)


func update_prompt() -> void:

	if prompt == null:
		return

	if not player_nearby or panel_open or is_completed:

		prompt.hide()
		return

	if available:

		if chest_has_opened:

			prompt.text = "[F] LANJUTKAN MATERI"

		else:

			prompt.text = "[F] BUKA PETI"

		prompt.show()

	else:

		prompt.hide()


# ============================================================
# INPUT
# ============================================================

func _input(event: InputEvent) -> void:

	if get_tree().paused:
		return

	if not player_nearby:
		return

	if not available or is_completed or panel_open:
		return

	if event is InputEventKey:

		var key_event := event as InputEventKey

		var pressed_interaction := (
			key_event.keycode == interaction_key
			or key_event.physical_keycode == interaction_key
		)

		if (
			key_event.pressed
			and not key_event.echo
			and pressed_interaction
		):

			open_learning_panel()

			get_viewport().set_input_as_handled()


# ============================================================
# OPEN LEARNING PANEL
# ============================================================

func open_learning_panel() -> void:

	if not available:
		return

	if is_completed or panel_open:
		return

	panel_open = true

	# Reset tampilan Hint dan feedback.
	hint_label.hide()
	hint_button.text = "LIHAT HINT"
	feedback_label.text = ""

	update_prompt()

	# Pause gameplay.
	get_tree().paused = true

	# Animasi Open hanya dimainkan pertama kali.
	if not chest_has_opened:

		chest_has_opened = true

		var animation_exists := _play_chest_animation(
			"open"
		)

		if animation_exists:

			await chest_visual.animation_finished

			if not is_inside_tree():
				return

	# Tampilkan panel setelah animasi selesai.
	panel_overlay.show()

	print("[LearningChest] Learning panel opened.")


# ============================================================
# BUILD LEARNING PANEL
# ============================================================

func _build_learning_panel() -> void:

	panel_layer = CanvasLayer.new()

	panel_layer.name = "LearningPanelLayer"

	panel_layer.layer = 100

	panel_layer.process_mode = Node.PROCESS_MODE_ALWAYS

	add_child(panel_layer)

	panel_overlay = Control.new()

	panel_overlay.name = "LearningPanel"

	panel_overlay.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	panel_overlay.mouse_filter = Control.MOUSE_FILTER_STOP

	panel_layer.add_child(panel_overlay)

	# ========================================================
	# DARK BACKGROUND
	# ========================================================

	var shade := ColorRect.new()

	shade.name = "DarkBackground"

	shade.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	shade.color = Color(
		0.012, 0.006, 0.028, 0.88
	)

	shade.mouse_filter = Control.MOUSE_FILTER_STOP

	panel_overlay.add_child(shade)

	# ========================================================
	# CENTER CONTAINER
	# ========================================================

	var center := CenterContainer.new()

	center.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	center.mouse_filter = Control.MOUSE_FILTER_IGNORE

	panel_overlay.add_child(center)

	# ========================================================
	# MAIN PANEL
	# ========================================================

	var main_panel := PanelContainer.new()

	main_panel.name = "LearningArtwork"

	main_panel.custom_minimum_size = Vector2(880, 620)

	main_panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var main_style := StyleBoxFlat.new()

	# Bloodmoon Castle theme.
	main_style.bg_color = Color(
		0.075, 0.018, 0.035, 0.99
	)

	main_style.border_color = Color(
		0.76, 0.35, 0.30, 1.0
	)

	main_style.set_border_width_all(3)

	main_style.set_corner_radius_all(15)

	main_style.anti_aliasing = true

	main_panel.add_theme_stylebox_override(
		"panel",
		main_style
	)

	center.add_child(main_panel)

	# ========================================================
	# PANEL MARGIN
	# ========================================================

	var margin := MarginContainer.new()

	margin.add_theme_constant_override(
		"margin_left",
		24
	)

	margin.add_theme_constant_override(
		"margin_right",
		24
	)

	margin.add_theme_constant_override(
		"margin_top",
		18
	)

	margin.add_theme_constant_override(
		"margin_bottom",
		18
	)

	main_panel.add_child(margin)

	# ========================================================
	# MAIN LAYOUT
	# ========================================================

	var main_column := VBoxContainer.new()

	main_column.add_theme_constant_override(
		"separation",
		9
	)

	margin.add_child(main_column)

	# ========================================================
	# HEADER
	# ========================================================

	var heading := _make_label(
		"AETHER KNOWLEDGE",
		25,
		Color(1.0, 0.83, 0.48)
	)

	heading.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	main_column.add_child(heading)

	var subtitle := _make_label(
		"BLOODMOON CASTLE  |  " + lesson_title,
		14,
		Color(0.88, 0.62, 0.59)
	)

	subtitle.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	main_column.add_child(subtitle)

	main_column.add_child(HSeparator.new())

	# ========================================================
	# SCROLLABLE CONTENT
	# ========================================================

	var scroll := ScrollContainer.new()

	scroll.name = "LearningContent"

	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL

	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	scroll.horizontal_scroll_mode = (
		ScrollContainer.SCROLL_MODE_DISABLED
	)

	main_column.add_child(scroll)

	var content := VBoxContainer.new()

	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	content.add_theme_constant_override(
		"separation",
		9
	)

	scroll.add_child(content)

	# ========================================================
	# MATERIAL
	# ========================================================

	content.add_child(
		_make_label(
			"MATERI SINGKAT",
			16,
			Color(1.0, 0.84, 0.55)
		)
	)

	var description := _make_label(
		lesson_description,
		15,
		Color(0.96, 0.91, 0.90)
	)

	description.custom_minimum_size = Vector2(0, 80)

	content.add_child(description)

	# ========================================================
	# CODE HEADING
	# ========================================================

	content.add_child(
		_make_label(
			"CONTOH KODE",
			16,
			Color(1.0, 0.84, 0.55)
		)
	)

	# ========================================================
	# CODE PANEL
	# ========================================================

	var code_panel := PanelContainer.new()

	var code_style := StyleBoxFlat.new()

	code_style.bg_color = Color(
		0.018, 0.008, 0.018, 1.0
	)

	code_style.border_color = Color(
		0.48, 0.20, 0.24, 1.0
	)

	code_style.set_border_width_all(1)

	code_style.set_corner_radius_all(7)

	code_panel.add_theme_stylebox_override(
		"panel",
		code_style
	)

	content.add_child(code_panel)

	var code_margin := MarginContainer.new()

	code_margin.add_theme_constant_override(
		"margin_left",
		13
	)

	code_margin.add_theme_constant_override(
		"margin_right",
		13
	)

	code_margin.add_theme_constant_override(
		"margin_top",
		10
	)

	code_margin.add_theme_constant_override(
		"margin_bottom",
		10
	)

	code_panel.add_child(code_margin)

	var code_label := Label.new()

	code_label.text = code_example

	code_label.add_theme_font_size_override(
		"font_size",
		15
	)

	code_label.add_theme_color_override(
		"font_color",
		Color(0.85, 0.92, 0.78)
	)

	code_label.autowrap_mode = TextServer.AUTOWRAP_OFF

	code_margin.add_child(code_label)

	# ========================================================
	# QUESTION
	# ========================================================

	content.add_child(
		_make_label(
			"PERTANYAAN",
			17,
			Color(1.0, 0.84, 0.55)
		)
	)

	var question_label := _make_label(
		question_text,
		15,
		Color(0.97, 0.93, 0.92)
	)

	content.add_child(question_label)

	# ========================================================
	# ANSWER OPTIONS
	# ========================================================

	var options_container := VBoxContainer.new()

	options_container.add_theme_constant_override(
		"separation",
		7
	)

	content.add_child(options_container)

	answer_buttons.clear()

	for i in range(answer_options.size()):

		var answer_button := Button.new()

		answer_button.text = answer_options[i]

		answer_button.custom_minimum_size = Vector2(0, 43)

		answer_button.size_flags_horizontal = (
			Control.SIZE_EXPAND_FILL
		)

		answer_button.focus_mode = Control.FOCUS_NONE

		answer_button.add_theme_font_size_override(
			"font_size",
			14
		)

		answer_button.add_theme_color_override(
			"font_color",
			Color(0.96, 0.93, 0.92)
		)

		answer_button.add_theme_stylebox_override(
			"normal",
			_make_option_style(
				Color(0.14, 0.035, 0.055)
			)
		)

		answer_button.add_theme_stylebox_override(
			"hover",
			_make_option_style(
				Color(0.27, 0.07, 0.09)
			)
		)

		answer_button.add_theme_stylebox_override(
			"pressed",
			_make_option_style(
				Color(0.40, 0.12, 0.15)
			)
		)

		answer_button.pressed.connect(
			_on_answer_selected.bind(i)
		)

		options_container.add_child(answer_button)

		answer_buttons.append(answer_button)

	# ========================================================
	# HINT BUTTON
	# ========================================================

	hint_button = Button.new()

	hint_button.text = "LIHAT HINT"

	hint_button.custom_minimum_size = Vector2(150, 38)

	hint_button.focus_mode = Control.FOCUS_NONE

	hint_button.pressed.connect(
		_on_hint_pressed
	)

	content.add_child(hint_button)

	# ========================================================
	# HINT TEXT
	# ========================================================

	hint_label = _make_label(
		"HINT: " + hint_text,
		14,
		Color(1.0, 0.86, 0.50)
	)

	hint_label.hide()

	content.add_child(hint_label)

	# ========================================================
	# ANSWER FEEDBACK
	# ========================================================

	feedback_label = _make_label(
		"",
		15,
		Color(0.95, 0.95, 1.0)
	)

	content.add_child(feedback_label)

	# ========================================================
	# FOOTER
	# ========================================================

	main_column.add_child(HSeparator.new())

	var footer := HBoxContainer.new()

	main_column.add_child(footer)

	var footer_note := _make_label(
		"Jawab pertanyaan dengan benar untuk membuka gerbang.",
		12,
		Color(0.80, 0.65, 0.65)
	)

	footer_note.size_flags_horizontal = (
		Control.SIZE_EXPAND_FILL
	)

	footer.add_child(footer_note)

	var close_button := Button.new()

	close_button.text = "TUTUP"

	close_button.custom_minimum_size = Vector2(110, 40)

	close_button.focus_mode = Control.FOCUS_NONE

	close_button.pressed.connect(
		_close_learning_panel
	)

	footer.add_child(close_button)

	panel_overlay.hide()


# ============================================================
# TYPOGRAPHY HELPERS
# ============================================================

func _apply_chest_fonts() -> void:

	# Teks prompt di atas peti memakai Marcellus.
	if is_instance_valid(prompt) and body_font != null:

		prompt.add_theme_font_override(
			"font",
			body_font
		)

	# Seluruh teks di panel diproses setelah semua node UI dibuat.
	if is_instance_valid(panel_overlay):

		_apply_font_recursive(panel_overlay)


func _apply_font_recursive(node: Node) -> void:

	if node is Label:

		var label := node as Label

		if _is_chest_heading(label.text):

			if title_font != null:

				label.add_theme_font_override(
					"font",
					title_font
				)

		elif body_font != null:

			label.add_theme_font_override(
				"font",
				body_font
			)

	elif node is Button:

		if body_font != null:

			(node as Button).add_theme_font_override(
				"font",
				body_font
			)

	elif node is RichTextLabel:

		if body_font != null:

			(node as RichTextLabel).add_theme_font_override(
				"normal_font",
				body_font
			)

	for child in node.get_children():

		_apply_font_recursive(child)


func _is_chest_heading(value: String) -> bool:

	var normalized := value.strip_edges().to_upper()

	return (
		normalized == "AETHER KNOWLEDGE"
		or normalized.begins_with("BLOODMOON CASTLE")
		or normalized == "MATERI SINGKAT"
		or normalized == "CONTOH KODE"
		or normalized == "PERTANYAAN"
	)


# ============================================================
# UI HELPERS
# ============================================================

func _make_label(
	value: String,
	font_size: int,
	color: Color
) -> Label:

	var label := Label.new()

	label.text = value

	label.add_theme_font_size_override(
		"font_size",
		font_size
	)

	label.add_theme_color_override(
		"font_color",
		color
	)

	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	return label


func _make_option_style(
	background_color: Color
) -> StyleBoxFlat:

	var style := StyleBoxFlat.new()

	style.bg_color = background_color

	style.border_color = Color(
		0.72, 0.39, 0.29, 1.0
	)

	style.set_border_width_all(1)

	style.set_corner_radius_all(7)

	return style


# ============================================================
# HINT
# ============================================================

func _on_hint_pressed() -> void:

	if hint_label.visible:

		hint_label.hide()

		hint_button.text = "LIHAT HINT"

	else:

		hint_label.show()

		hint_button.text = "SEMBUNYIKAN HINT"


# ============================================================
# ANSWER CHECKER
# ============================================================

func _on_answer_selected(index: int) -> void:

	if is_completed:
		return

	if index < 0 or index >= answer_options.size():
		return

	if index == correct_answer_index:

		is_completed = true

		available = false

		for button in answer_buttons:
			button.disabled = true

		feedback_label.text = (
			"BENAR! Segel pengetahuan berhasil dibuka."
		)

		feedback_label.add_theme_color_override(
			"font_color",
			Color(0.45, 1.0, 0.62)
		)

		print("[LearningChest] Jawaban benar.")

		# Mainkan animasi peti berhasil.
		_play_chest_animation("complete")

		# Peti tetap terlihat terang.
		_update_chest_appearance()

		# Beri tahu Door bahwa pembelajaran selesai.
		learning_completed.emit()

		update_prompt()

		await get_tree().create_timer(
			1.2,
			true
		).timeout

		if not is_inside_tree():
			return

		if panel_open:
			_close_learning_panel()

	else:

		feedback_label.text = (
			"JAWABAN BELUM TEPAT! Coba pelajari kembali materinya."
		)

		feedback_label.add_theme_color_override(
			"font_color",
			Color(1.0, 0.42, 0.42)
		)

		print("[LearningChest] Jawaban salah.")


# ============================================================
# CLOSE PANEL
# ============================================================

func _close_learning_panel() -> void:

	if not panel_open:
		return

	panel_open = false

	if is_instance_valid(panel_overlay):
		panel_overlay.hide()

	get_tree().paused = false

	update_prompt()

	print("[LearningChest] Learning panel closed.")
