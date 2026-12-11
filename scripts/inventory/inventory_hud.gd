
extends CanvasLayer

const LIGHT_FRAGMENT_TEXTURE: Texture2D = preload(
	"res://assets/items/light_fragment.png"
)

const GUARDIAN_SIGIL_TEXTURE: Texture2D = preload(
	"res://assets/items/guardian_sigil.png"
)

const VOID_CORE_TEXTURE: Texture2D = preload(
	"res://assets/items/void_core.png"
)

const POPUP_CHECK_INTERVAL: float = 0.1

var inventory_root: Control
var inventory_list: VBoxContainer

var light_count_label: Label
var guardian_count_label: Label
var void_count_label: Label
var coins_count_label: Label

var player_node: Node = null
var last_player_coin_total: int = 0

var popup_check_timer: float = 0.0


func _ready() -> void:
	layer = 15

	# Tetap mengecek popup meskipun game sedang pause.
	process_mode = Node.PROCESS_MODE_ALWAYS

	build_inventory_hud()

	if not GameInventory.inventory_changed.is_connected(
		_refresh_inventory
	):
		GameInventory.inventory_changed.connect(_refresh_inventory)

	call_deferred("_connect_player_coins")

	_refresh_inventory()
	_update_inventory_visibility()


func _process(delta: float) -> void:
	popup_check_timer += delta

	if popup_check_timer >= POPUP_CHECK_INTERVAL:
		popup_check_timer = 0.0
		_update_inventory_visibility()


# ==================================================
# POPUP DETECTION
# ==================================================

func _update_inventory_visibility() -> void:
	if not is_instance_valid(inventory_root):
		return

	var scene_root := get_tree().current_scene

	if not is_instance_valid(scene_root):
		inventory_root.visible = true
		return

	var popup_active := _has_visible_popup(scene_root)

	inventory_root.visible = not popup_active


func _has_visible_popup(node: Node) -> bool:
	if not is_instance_valid(node):
		return false

	if _is_popup_node(node):
		if node is CanvasItem:
			if (node as CanvasItem).is_visible_in_tree():
				return true

		elif node is Window:
			if (node as Window).visible:
				return true

	# Periksa seluruh anak node.
	for child in node.get_children():
		if _has_visible_popup(child):
			return true

	return false


func _is_popup_node(node: Node) -> bool:
	# Popup yang menggunakan group.
	if node.is_in_group("popup") or \
		node.is_in_group("popups") or \
		node.is_in_group("game_popup") or \
		node.is_in_group("game_popups"):
		return true

	# Popup bawaan Godot.
	if node is PopupPanel or \
		node is PopupMenu or \
		node is AcceptDialog:
		return true

	# Pendeteksian berdasarkan nama node.
	var node_name := String(node.name).to_lower()
	node_name = node_name.replace("_", "")
	node_name = node_name.replace("-", "")
	node_name = node_name.replace(" ", "")

	if node_name.contains("popup"):
		return true

	var popup_names := [
		"pause",
		"pausemenu",
		"pausepanel",
		"pausescreen",
		"pauseoverlay",
		"pauseui",

		"gameover",
		"gameovermenu",
		"gameoverpanel",
		"gameoverscreen",
		"gameoverui",

		"levelcomplete",
		"levelcompleted",
		"levelcompletemenu",
		"levelcompletepanel",
		"levelcompletescreen",
		"levelcompletedui",

		"victory",
		"victorymenu",
		"victorypanel",
		"victoryscreen",

		"defeat",
		"defeatmenu",
		"defeatpanel",
		"defeatscreen"
	]

	if node_name in popup_names:
		return true

	return false


# ==================================================
# CONNECT PLAYER COINS
# ==================================================

func _connect_player_coins() -> void:
	var players := get_tree().get_nodes_in_group("player")

	if players.is_empty():
		push_warning(
			"[InventoryHUD] Player tidak ditemukan dalam group player."
		)
		return

	player_node = players[0]

	if player_node.has_signal("coins_changed"):
		var callback := Callable(
			self,
			"_on_player_coins_changed"
		)

		if not player_node.is_connected(
			"coins_changed",
			callback
		):
			player_node.connect(
				"coins_changed",
				callback
			)

	if player_node.has_method("get_coins"):
		last_player_coin_total = int(
			player_node.call("get_coins")
		)

	elif _player_has_property("coins"):
		last_player_coin_total = int(
			player_node.get("coins")
		)

	_refresh_inventory()

	print("[InventoryHUD] Player coin signal connected.")


# ==================================================
# PLAYER COIN UPDATE
# ==================================================

func _on_player_coins_changed(total: int) -> void:
	var current_total := maxi(total, 0)

	var coins_gained := maxi(
		current_total - last_player_coin_total,
		0
	)

	last_player_coin_total = current_total

	if coins_gained > 0:
		GameInventory.aether_coins += coins_gained
		GameInventory.inventory_changed.emit()

		_refresh_inventory()

		print(
			"[InventoryHUD] Aether Coins bertambah: +",
			coins_gained,
			" | Total: ",
			GameInventory.aether_coins
		)


func _player_has_property(property_name: String) -> bool:
	if not is_instance_valid(player_node):
		return false

	for info in player_node.get_property_list():
		if String(info.name) == property_name:
			return true

	return false


# ==================================================
# BUILD INVENTORY HUD
# ==================================================

func build_inventory_hud() -> void:
	var root := Control.new()
	root.name = "InventoryRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	add_child(root)

	# Simpan referensi agar bisa disembunyikan saat popup muncul.
	inventory_root = root

	var panel := PanelContainer.new()
	panel.name = "InventoryPanel"

	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0

	panel.offset_left = -300.0
	panel.offset_right = -100.0
	panel.offset_top = 15.0
	panel.offset_bottom = 204.0

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.025, 0.018, 0.065, 0.88)

	panel_style.border_width_left = 1
	panel_style.border_width_right = 1
	panel_style.border_width_top = 1
	panel_style.border_width_bottom = 1

	panel_style.border_color = Color(0.43, 0.30, 0.72, 0.95)

	panel_style.corner_radius_top_left = 10
	panel_style.corner_radius_top_right = 10
	panel_style.corner_radius_bottom_left = 10
	panel_style.corner_radius_bottom_right = 10

	panel_style.content_margin_left = 10
	panel_style.content_margin_right = 10
	panel_style.content_margin_top = 8
	panel_style.content_margin_bottom = 8

	panel.add_theme_stylebox_override("panel", panel_style)
	root.add_child(panel)

	inventory_list = VBoxContainer.new()
	inventory_list.add_theme_constant_override("separation", 4)
	panel.add_child(inventory_list)

	var title := Label.new()
	title.text = "AETHER INVENTORY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override(
		"font_color",
		Color(0.83, 0.72, 1.0)
	)

	inventory_list.add_child(title)

	var separator := HSeparator.new()
	inventory_list.add_child(separator)

	light_count_label = create_item_row(
		"Light Fragment",
		LIGHT_FRAGMENT_TEXTURE
	)

	guardian_count_label = create_item_row(
		"Guardian Sigil",
		GUARDIAN_SIGIL_TEXTURE
	)

	void_count_label = create_item_row(
		"Void Core",
		VOID_CORE_TEXTURE
	)

	var coin_separator := HSeparator.new()
	inventory_list.add_child(coin_separator)

	var coin_row := HBoxContainer.new()
	coin_row.custom_minimum_size = Vector2(0, 25)

	var coin_name := Label.new()
	coin_name.text = "AETHER COINS"
	coin_name.add_theme_font_size_override("font_size", 12)
	coin_name.add_theme_color_override(
		"font_color",
		Color(1.0, 0.79, 0.35)
	)
	coin_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	coin_row.add_child(coin_name)

	coins_count_label = Label.new()
	coins_count_label.text = "0"
	coins_count_label.add_theme_font_size_override("font_size", 13)
	coins_count_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.9, 0.65)
	)

	coin_row.add_child(coins_count_label)
	inventory_list.add_child(coin_row)


# ==================================================
# CREATE ITEM ROW
# ==================================================

func create_item_row(
	display_name: String,
	item_texture: Texture2D
) -> Label:

	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 30)

	var icon := TextureRect.new()
	icon.texture = item_texture
	icon.custom_minimum_size = Vector2(28, 28)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	row.add_child(icon)

	var name_label := Label.new()
	name_label.text = display_name
	name_label.add_theme_font_size_override("font_size", 12)
	name_label.add_theme_color_override(
		"font_color",
		Color(0.91, 0.89, 0.98)
	)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	row.add_child(name_label)

	var count_label := Label.new()
	count_label.text = "0"
	count_label.add_theme_font_size_override("font_size", 13)
	count_label.add_theme_color_override(
		"font_color",
		Color.WHITE
	)

	row.add_child(count_label)

	inventory_list.add_child(row)

	return count_label


# ==================================================
# REFRESH INVENTORY
# ==================================================

func _refresh_inventory() -> void:
	if light_count_label == null:
		return

	light_count_label.text = str(
		GameInventory.light_fragments
	)

	guardian_count_label.text = str(
		GameInventory.guardian_sigils
	)

	void_count_label.text = str(
		GameInventory.void_cores
	)

	coins_count_label.text = str(
		GameInventory.aether_coins
	)
