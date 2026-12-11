
extends Node

# ============================================================
# ENEMY HEALTH BAR - BLOOD MOON
# ============================================================

@export_group("Enemy Health Bar")

# Semua ukuran bisa diatur dari Inspector.
@export_range(40.0, 150.0, 1.0)
var bar_width: float = 58.0

# Sekarang bisa dibuat setipis 2 px.
@export_range(2.0, 18.0, 0.5)
var bar_height: float = 5.0

@export var bar_y: float = -58.0

@export var fallback_max_health: int = 3

@export var show_health_numbers: bool = false

@export var show_bar_when_full: bool = true


# ============================================================
# REFERENCES
# ============================================================

var enemy: Node2D
var health_bar: ProgressBar
var health_label: Label

var bar_glow: ColorRect
var highlight_line: ColorRect

var last_fill_color: Color = Color(-1, -1, -1, -1)


# ============================================================
# READY
# ============================================================

func _ready() -> void:
	call_deferred("_attach_to_enemy")


func _attach_to_enemy() -> void:

	await get_tree().process_frame

	if not is_inside_tree():
		return

	enemy = get_parent() as Node2D

	if enemy == null:
		push_warning("EnemyHealthBarSkin harus menjadi child Node2D.")
		return

	# Ambil ProgressBar milik HollowCrawler.
	var existing_bars := enemy.find_children(
		"*",
		"ProgressBar",
		true,
		false
	)

	if not existing_bars.is_empty():

		health_bar = existing_bars[0] as ProgressBar

	else:

		health_bar = ProgressBar.new()
		health_bar.name = "EnemyHealthBar"
		enemy.add_child(health_bar)

	# ========================================================
	# UKURAN UTAMA BAR
	# ========================================================

	health_bar.set_anchors_preset(Control.PRESET_TOP_LEFT)

	health_bar.position = Vector2(
		-bar_width * 0.5,
		bar_y
	)

	health_bar.size = Vector2(
		bar_width,
		bar_height
	)

	health_bar.custom_minimum_size = Vector2(
		bar_width,
		bar_height
	)

	health_bar.clip_contents = true
	health_bar.min_value = 0.0
	health_bar.show_percentage = false
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_bar.focus_mode = Control.FOCUS_NONE
	health_bar.z_index = 42

	var bar_parent := health_bar.get_parent()

	if bar_parent == null:
		return

	_create_glow_and_highlight(bar_parent)
	_style_health_bar()
	_create_health_label(bar_parent)

	_update_health_display()

	print(
		"Enemy Health Bar Size: ",
		health_bar.size
	)


# ============================================================
# GLOW AND HIGHLIGHT
# ============================================================

func _create_glow_and_highlight(bar_parent: Node) -> void:

	# Glow.
	bar_glow = bar_parent.get_node_or_null(
		"EnemyHealthBarGlow"
	) as ColorRect

	if bar_glow == null:

		bar_glow = ColorRect.new()
		bar_glow.name = "EnemyHealthBarGlow"
		bar_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE

		bar_parent.add_child(bar_glow)

	bar_glow.position = health_bar.position + Vector2(-2, -2)

	bar_glow.size = Vector2(
		bar_width + 4,
		bar_height + 4
	)

	bar_glow.color = Color(0.20, 0.65, 0.32, 0.22)
	bar_glow.z_index = 40


	# Highlight tipis.
	highlight_line = bar_parent.get_node_or_null(
		"EnemyHealthHighlight"
	) as ColorRect

	if highlight_line == null:

		highlight_line = ColorRect.new()
		highlight_line.name = "EnemyHealthHighlight"
		highlight_line.mouse_filter = Control.MOUSE_FILTER_IGNORE

		bar_parent.add_child(highlight_line)

	highlight_line.position = health_bar.position + Vector2(2, 1)

	highlight_line.size = Vector2(
		maxf(bar_width - 4, 0),
		1
	)

	highlight_line.color = Color(1, 1, 1, 0.32)
	highlight_line.z_index = 43


# ============================================================
# BAR STYLE
# ============================================================

func _style_health_bar() -> void:

	if not is_instance_valid(health_bar):
		return

	# Track gelap.
	var background := StyleBoxFlat.new()

	background.bg_color = Color(
		0.025,
		0.035,
		0.045,
		1.0
	)

	background.border_color = Color(
		0.30,
		0.25,
		0.35,
		0.95
	)

	background.set_border_width_all(0)
	background.set_corner_radius_all(3)
	background.anti_aliasing = true

	# Fill awal hijau.
	var fill := StyleBoxFlat.new()

	fill.bg_color = Color(
		0.25,
		0.85,
		0.38,
		1.0
	)

	fill.border_color = Color(
		0.55,
		1.0,
		0.62,
		1.0
	)

	fill.set_border_width_all(0)
	fill.set_corner_radius_all(3)

	fill.shadow_color = Color(
		0.18,
		0.85,
		0.30,
		0.48
	)

	fill.shadow_size = 2
	fill.anti_aliasing = true

	health_bar.add_theme_stylebox_override(
		"background",
		background
	)

	health_bar.add_theme_stylebox_override(
		"fill",
		fill
	)


# ============================================================
# HEALTH NUMBER
# ============================================================

func _create_health_label(bar_parent: Node) -> void:

	health_label = bar_parent.get_node_or_null(
		"EnemyHealthValue"
	) as Label

	if not show_health_numbers:

		if is_instance_valid(health_label):
			health_label.hide()

		return

	if health_label == null:

		health_label = Label.new()
		health_label.name = "EnemyHealthValue"

		bar_parent.add_child(health_label)

	health_label.position = health_bar.position + Vector2(0, -15)

	health_label.size = Vector2(
		bar_width,
		13
	)

	health_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	health_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	health_label.add_theme_font_size_override(
		"font_size",
		9
	)

	health_label.add_theme_color_override(
		"font_color",
		Color(1, 0.90, 0.70, 1)
	)

	health_label.add_theme_color_override(
		"font_outline_color",
		Color(0.025, 0.01, 0.04, 1)
	)

	health_label.add_theme_constant_override(
		"outline_size",
		3
	)

	health_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_label.z_index = 44


# ============================================================
# READ ENEMY HEALTH
# ============================================================

func _has_property(object: Object, property_name: String) -> bool:

	if object == null or not is_instance_valid(object):
		return false

	for property_info in object.get_property_list():

		if String(property_info.name) == property_name:
			return true

	return false


func _read_int(property_name: String, fallback: int) -> int:

	if _has_property(enemy, property_name):
		return int(enemy.get(property_name))

	return fallback


func _process(_delta: float) -> void:

	if not is_instance_valid(enemy):
		return

	if not is_instance_valid(health_bar):
		return

	_update_health_display()


# ============================================================
# COLOR BASED ON HEALTH
# ============================================================

func _get_health_color(ratio: float) -> Color:

	# 67% - 100% : HIJAU.
	if ratio > 0.67:

		return Color(
			0.25,
			0.85,
			0.38,
			1.0
		)

	# 34% - 67% : OREN.
	elif ratio > 0.34:

		return Color(
			1.0,
			0.55,
			0.12,
			1.0
		)

	# 0% - 34% : KUNING.
	else:

		return Color(
			1.0,
			0.82,
			0.18,
			1.0
		)


# ============================================================
# UPDATE DISPLAY
# ============================================================

func _update_health_display() -> void:

	if not is_instance_valid(enemy):
		return

	if not is_instance_valid(health_bar):
		return

	var current_health := _read_int(
		"health",
		fallback_max_health
	)

	var maximum_health := maxi(
		_read_int("max_health", fallback_max_health),
		1
	)

	var health_ratio := clampf(
		float(current_health) / float(maximum_health),
		0.0,
		1.0
	)

	health_bar.max_value = float(maximum_health)

	health_bar.value = clampf(
		float(current_health),
		0.0,
		float(maximum_health)
	)

	# Status musuh.
	var hidden := current_health <= 0

	if _has_property(enemy, "is_trapped"):

		hidden = hidden or bool(
			enemy.get("is_trapped")
		)

	if _has_property(enemy, "is_defeated"):

		hidden = hidden or bool(
			enemy.get("is_defeated")
		)

	if not show_bar_when_full and current_health >= maximum_health:

		hidden = true

	health_bar.visible = not hidden

	if is_instance_valid(health_label):

		health_label.visible = (
			not hidden and show_health_numbers
		)

		if show_health_numbers:

			health_label.text = "%d / %d" % [
				current_health,
				maximum_health
			]

	if is_instance_valid(bar_glow):
		bar_glow.visible = not hidden

	if is_instance_valid(highlight_line):
		highlight_line.visible = not hidden

	# ========================================================
	# COLOR UPDATE
	# ========================================================

	var fill_color := _get_health_color(health_ratio)

	if fill_color != last_fill_color:

		last_fill_color = fill_color

		var fill := StyleBoxFlat.new()

		fill.bg_color = fill_color
		fill.border_color = fill_color.lightened(0.28)

		fill.set_border_width_all(0)
		fill.set_corner_radius_all(3)

		fill.shadow_color = Color(
			fill_color.r,
			fill_color.g,
			fill_color.b,
			0.50
		)

		fill.shadow_size = 2
		fill.anti_aliasing = true

		health_bar.add_theme_stylebox_override(
			"fill",
			fill
		)

		if is_instance_valid(bar_glow):

			bar_glow.color = Color(
				fill_color.r,
				fill_color.g,
				fill_color.b,
				0.22
			)
