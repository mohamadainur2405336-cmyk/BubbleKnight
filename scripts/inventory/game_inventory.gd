extends Node

signal inventory_changed
signal upgrades_changed

signal hp_restore_requested(amount: int)
signal energy_restore_requested(amount: int)

const SAVE_PATH: String = "user://bubble_knight_save.cfg"

# =====================================
# ATTRIBUTE LIMIT
# =====================================

const BASE_MAX_HP: int = 10
const BASE_MAX_ENERGY: int = 100

const MAX_MAX_HP: int = 10
const MAX_MAX_ENERGY: int = 150


# =====================================
# TRADE COST
# =====================================

const LIGHT_COST: int = 3
const GUARDIAN_COST: int = 3
const VOID_COST: int = 3


# =====================================
# UPGRADE AMOUNTS
# =====================================

const ENERGY_PER_TRADE: int = 10
const SHIELD_PER_TRADE: float = 1.0

const HP_RESTORE_PER_TRADE: int = 3
const ENERGY_RESTORE_PER_TRADE: int = 20


# =====================================
# MAXIMUM TRADES PER RUN
# =====================================

const MAX_LIGHT_TRADES: int = 5
const MAX_GUARDIAN_TRADES: int = 2
const MAX_VOID_TRADES: int = 3


# =====================================
# INVENTORY
# DATA INI TETAP DISIMPAN
# =====================================

var aether_coins: int = 0

var light_fragments: int = 0
var guardian_sigils: int = 0
var void_cores: int = 0


# =====================================
# TEMPORARY UPGRADE DATA
# HANYA BERLAKU SELAMA SATU RUN
# =====================================

var light_fragment_trades: int = 0
var guardian_sigils_trades: int = 0
var void_core_trades: int = 0

var max_energy_bonus: int = 0
var shield_duration_bonus: float = 0.0


# =====================================
# SCENE TRACKING
# =====================================

var _last_scene_path: String = ""


# =====================================
# READY
# =====================================

func _ready() -> void:

	process_mode = Node.PROCESS_MODE_ALWAYS

	# Muat hanya data inventaris.
	load_data()

	# Deteksi pergantian dan restart scene.
	var tree := get_tree()

	if not tree.scene_changed.is_connected(_on_scene_changed):
		tree.scene_changed.connect(_on_scene_changed)

	call_deferred("_remember_current_scene")

	print("GameInventory initialized.")


# =====================================
# INITIAL SCENE TRACKING
# =====================================

func _remember_current_scene() -> void:

	var current_scene := get_tree().current_scene

	if current_scene == null:
		return

	var path := current_scene.scene_file_path

	if not path.is_empty():
		_last_scene_path = path


# =====================================
# SCENE CHANGE DETECTION
# =====================================

func _on_scene_changed(scene: Node) -> void:

	if scene == null:
		return

	var new_scene_path := scene.scene_file_path

	if new_scene_path.is_empty():
		return

	var should_reset: bool = false

	if not _last_scene_path.is_empty():

		# Restart scene yang sama.
		if new_scene_path == _last_scene_path:

			should_reset = true

		# Kembali ke menu utama.
		elif _is_menu_scene(new_scene_path):

			should_reset = true

		# Memulai permainan baru dari menu.
		elif (
			_is_menu_scene(_last_scene_path)
			and not _is_menu_scene(new_scene_path)
		):

			should_reset = true

	if should_reset:

		print("Scene dimuat ulang. Upgrade altar direset.")

		reset_run_upgrades()

	_last_scene_path = new_scene_path


func _is_menu_scene(scene_path: String) -> bool:

	var path := scene_path.to_lower()

	return (
		path.contains("menu")
		or path.contains("select")
	)


# =====================================
# AETHER COINS
# =====================================

func add_coins(amount: int) -> void:

	if amount <= 0:
		return

	aether_coins += amount

	_commit_changes()


func spend_coins(amount: int) -> bool:

	if amount <= 0 or aether_coins < amount:
		return false

	aether_coins -= amount

	_commit_changes()

	return true


# =====================================
# ADD COLLECTIBLE
# =====================================

func add_item(
	item_id: String,
	amount: int = 1
) -> void:

	if amount <= 0:
		return

	match item_id:

		"light_fragment":
			light_fragments += amount

		"guardian_sigil":
			guardian_sigils += amount

		"void_core":
			void_cores += amount

		_:
			push_warning("Item tidak dikenal: " + item_id)
			return

	_commit_changes()


# =====================================
# GET COLLECTIBLE
# =====================================

func get_item_count(item_id: String) -> int:

	match item_id:

		"light_fragment":
			return light_fragments

		"guardian_sigil":
			return guardian_sigils

		"void_core":
			return void_cores

		_:
			return 0


# =====================================
# GENERIC SPEND ITEM
# =====================================

func spend_item(
	item_id: String,
	amount: int = 1
) -> bool:

	if amount <= 0 or get_item_count(item_id) < amount:
		return false

	match item_id:

		"light_fragment":
			light_fragments -= amount

		"guardian_sigil":
			guardian_sigils -= amount

		"void_core":
			void_cores -= amount

		_:
			return false

	_commit_changes()

	return true


# =====================================
# LIGHT FRAGMENT
# 3 ITEM = ENERGY MAX +10
# MAX 5 TRANSACTIONS PER RUN
# =====================================

func can_trade_light_fragments() -> bool:

	return (
		light_fragment_trades < MAX_LIGHT_TRADES
		and light_fragments >= LIGHT_COST
	)


func trade_light_fragments() -> bool:

	if not can_trade_light_fragments():
		return false

	light_fragments -= LIGHT_COST
	light_fragment_trades += 1

	max_energy_bonus = mini(
		max_energy_bonus + ENERGY_PER_TRADE,
		MAX_MAX_ENERGY - BASE_MAX_ENERGY
	)

	_commit_changes(true)

	return true


# =====================================
# GUARDIAN SIGIL
# 3 ITEM = SHIELD +1 SECOND
# MAX 2 TRANSACTIONS PER RUN
# =====================================

func can_trade_guardian_sigils() -> bool:

	return (
		guardian_sigils_trades < MAX_GUARDIAN_TRADES
		and guardian_sigils >= GUARDIAN_COST
	)


func trade_guardian_sigils() -> bool:

	if not can_trade_guardian_sigils():
		return false

	guardian_sigils -= GUARDIAN_COST
	guardian_sigils_trades += 1

	shield_duration_bonus = minf(
		shield_duration_bonus + SHIELD_PER_TRADE,
		2.0
	)

	_commit_changes(true)

	return true


# =====================================
# VOID CORE
# 3 ITEM = HP +3 AND ENERGY +20
# MAX 3 TRANSACTIONS PER RUN
# =====================================

func can_trade_void_cores(
	current_hp: float,
	current_energy: float,
	current_max_energy: float
) -> bool:

	var hp_missing: bool = current_hp < MAX_MAX_HP

	var energy_missing: bool = (
		current_energy < current_max_energy
	)

	return (
		void_core_trades < MAX_VOID_TRADES
		and void_cores >= VOID_COST
		and (hp_missing or energy_missing)
	)


func trade_void_cores(
	current_hp: float,
	current_energy: float,
	current_max_energy: float
) -> bool:

	if not can_trade_void_cores(
		current_hp,
		current_energy,
		current_max_energy
	):
		return false

	void_cores -= VOID_COST
	void_core_trades += 1

	_commit_changes(true)

	# Pemulihan langsung ke Player.
	hp_restore_requested.emit(
		HP_RESTORE_PER_TRADE
	)

	energy_restore_requested.emit(
		ENERGY_RESTORE_PER_TRADE
	)

	return true


# =====================================
# GET ATTRIBUTE VALUES
# =====================================

func get_max_hp(
	base_hp: int = BASE_MAX_HP
) -> int:

	return mini(
		base_hp,
		MAX_MAX_HP
	)


func get_max_energy(
	base_energy: int = BASE_MAX_ENERGY
) -> int:

	return mini(
		base_energy + max_energy_bonus,
		MAX_MAX_ENERGY
	)


func get_shield_duration_bonus() -> float:

	return shield_duration_bonus


# =====================================
# GET REMAINING TRADES
# =====================================

func get_remaining_trades(item_id: String) -> int:

	match item_id:

		"light_fragment":
			return MAX_LIGHT_TRADES - light_fragment_trades

		"guardian_sigil":
			return MAX_GUARDIAN_TRADES - guardian_sigils_trades

		"void_core":
			return MAX_VOID_TRADES - void_core_trades

		_:
			return 0


# =====================================
# RESET TEMPORARY UPGRADES
# =====================================

func reset_run_upgrades(
	emit_change: bool = true
) -> void:

	var had_upgrades: bool = (
		light_fragment_trades > 0
		or guardian_sigils_trades > 0
		or void_core_trades > 0
		or max_energy_bonus > 0
		or shield_duration_bonus > 0.0
	)

	# Reset jumlah transaksi.
	light_fragment_trades = 0
	guardian_sigils_trades = 0
	void_core_trades = 0

	# Reset bonus atribut.
	max_energy_bonus = 0
	shield_duration_bonus = 0.0

	if emit_change and had_upgrades:

		upgrades_changed.emit()

	print("Temporary altar upgrades reset.")


# =====================================
# SAVE DATA
# HANYA INVENTORY YANG DISIMPAN
# =====================================

func save_data() -> void:

	var config := ConfigFile.new()

	# Aether Coins.
	config.set_value(
		"inventory",
		"aether_coins",
		aether_coins
	)

	# Collectible items.
	config.set_value(
		"inventory",
		"light_fragments",
		light_fragments
	)

	config.set_value(
		"inventory",
		"guardian_sigils",
		guardian_sigils
	)

	config.set_value(
		"inventory",
		"void_cores",
		void_cores
	)

	# Tidak ada data upgrade yang disimpan.
	var error := config.save(SAVE_PATH)

	if error != OK:

		push_error(
			"Gagal menyimpan data Bubble Knight: "
			+ str(error)
		)


# =====================================
# LOAD DATA
# HANYA INVENTORY YANG DIMUAT
# =====================================

func load_data() -> void:

	# Pastikan seluruh bonus kembali ke awal.
	reset_run_upgrades(false)

	var config := ConfigFile.new()

	var error := config.load(SAVE_PATH)

	if error == ERR_FILE_NOT_FOUND:

		print("Save belum ditemukan. Inventory dimulai dari awal.")

		return

	if error != OK:

		push_error("Gagal membaca save data Bubble Knight.")

		return

	# AETHER COINS
	aether_coins = maxi(
		0,
		int(
			config.get_value(
				"inventory",
				"aether_coins",
				0
			)
		)
	)

	# LIGHT FRAGMENT
	light_fragments = maxi(
		0,
		int(
			config.get_value(
				"inventory",
				"light_fragments",
				0
			)
		)
	)

	# GUARDIAN SIGIL
	guardian_sigils = maxi(
		0,
		int(
			config.get_value(
				"inventory",
				"guardian_sigils",
				0
			)
		)
	)

	# VOID CORE
	void_cores = maxi(
		0,
		int(
			config.get_value(
				"inventory",
				"void_cores",
				0
			)
		)
	)

	# Data upgrade dari save lama sengaja diabaikan.
	# Seluruh bonus dan transaksi dimulai dari 0.

	print("Inventory Bubble Knight berhasil dimuat.")
	print("Upgrade altar dimulai dari kondisi awal.")


# =====================================
# COMMIT CHANGES
# =====================================

func _commit_changes(
	upgrade_changed: bool = false
) -> void:

	save_data()

	inventory_changed.emit()

	if upgrade_changed:

		upgrades_changed.emit()


# =====================================
# RESET INVENTORY SAJA
# =====================================

func reset_inventory() -> void:

	aether_coins = 0

	light_fragments = 0
	guardian_sigils = 0
	void_cores = 0

	_commit_changes()


# =====================================
# RESET SELURUH PROGRESS
# =====================================

func reset_all_progress() -> void:

	aether_coins = 0

	light_fragments = 0
	guardian_sigils = 0
	void_cores = 0

	reset_run_upgrades(false)

	_commit_changes(true)

	print("Seluruh progress Bubble Knight direset.")
