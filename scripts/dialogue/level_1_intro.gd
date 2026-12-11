
extends Node

# Penanda yang sama dengan OpeningCutscene.gd.
const OPENING_COMPLETED_META: StringName = &"bloodmoon_opening_cutscene_completed"

# ==================================================
# LEVEL SETTINGS
# ==================================================

@export_group("Level Settings")

@export_enum(
	"Bloodmoon Castle",
	"Haunted Ruins",
	"Crimson Keep"
)
var level_name: String = "Bloodmoon Castle"

@export var auto_play_intro: bool = true


# ==================================================
# NODE REFERENCES
# ==================================================

@export_group("Node References")

@export var learning_chest_path: NodePath
@export var boss_node_path: NodePath


# ==================================================
# DIALOGUE SETTINGS
# ==================================================

@export_group("Dialogue Settings")

@export_range(0.0, 5.0, 0.1)
var intro_delay: float = 0.5

@export_range(0.0, 5.0, 0.05)
var chest_dialogue_delay: float = 1.25


# ==================================================
# VARIABLES
# ==================================================

var dialogue_queue: Array = []
var dialogue_queue_running: bool = false


# ==================================================
# DIALOGUE LIBRARY
# ==================================================

const LEVEL_DIALOGUES: Dictionary = {

	# ==================================================
	# OPENING
	# ==================================================

	"Opening": [
		{
			"text": "Aku tidak tahu apa yang menungguku di balik perjalanan ini."
		},
		{
			"text": "Tempat-tempat yang akan kulewati dipenuhi penjaga dan berbagai tantangan."
		},
		{
			"text": "Aku harus bertahan, belajar dari setiap rintangan, dan menemukan jalan untuk terus maju."
		},
		{
			"text": "Baiklah... perjalanan ini dimulai sekarang."
		}
	],


	# ==================================================
	# LEVEL 1 - BLOODMOON CASTLE
	# ==================================================

	"Bloodmoon Castle": {

		"intro": [
			{
				"text": "Bloodmoon Castle... tempat ini terasa sunyi, tetapi aku yakin masih ada penjaga di sekitarnya."
			},
			{
				"text": "Aku harus memeriksa setiap jalan dan mencari cara untuk melewati kastil ini."
			},
			{
				"text": "Jangan sampai lengah. Aku harus tetap waspada."
			}
		],

		"chest": [
			{
				"text": "Private... ternyata aksesnya sangat dibatasi."
			},
			{
				"text": "Anggota yang bersifat Private hanya bisa diakses dari class tempat anggota itu dideklarasikan."
			},
			{
				"text": "Jadi, bagian tersebut tidak bisa diakses secara langsung dari luar class."
			},
			{
				"text": "Sekarang aku mulai memahami bagaimana aturan akses bekerja."
			}
		],

		"boss_awakened": [
			{
				"text": "Jadi, setelah semua penjaga kecil dikalahkan, masih ada satu penjaga yang menungguku."
			},
			{
				"text": "Crimson Dreadmaw... jadi kaulah penjaga terakhir Bloodmoon Castle."
			},
			{
				"text": "Aku sudah sampai sejauh ini. Aku tidak akan mundur!"
			}
		],

		"phase_two": [
			{
				"text": "Apa?! Kekuatannya meningkat!"
			},
			{
				"text": "Serangannya semakin berbahaya. Aku harus lebih berhati-hati."
			},
			{
				"text": "Cari celah... aku harus menemukan kesempatan untuk menyerang balik!"
			}
		],

		"boss_defeated": [
			{
				"text": "Akhirnya... Crimson Dreadmaw berhasil kukalahkan."
			},
			{
				"text": "Pertarungan di Bloodmoon Castle benar-benar menguras tenagaku."
			},
			{
				"text": "Aku harus melanjutkan perjalanan. Masih ada tempat lain yang menungguku."
			}
		]
	},


	# ==================================================
	# LEVEL 2 - HAUNTED RUINS
	# ==================================================

	"Haunted Ruins": {

		"intro": [
			{
				"text": "Haunted Ruins... reruntuhan ini terlihat sudah lama ditinggalkan."
			},
			{
				"text": "Namun, sepertinya tempat ini masih dijaga oleh sesuatu."
			},
			{
				"text": "Aku harus melanjutkan perjalanan dan mencari jalan menuju bagian terdalam reruntuhan."
			}
		],

		"chest": [
			{
				"text": "Protected... aturan aksesnya sedikit berbeda dari Private."
			},
			{
				"text": "Anggota Protected bisa diakses oleh class itu sendiri dan class turunannya."
			},
			{
				"text": "Artinya, aksesnya lebih terbuka daripada Private, tetapi tetap memiliki batasan."
			},
			{
				"text": "Aku harus mengingat perbedaan keduanya."
			}
		],

		"boss_awakened": [
			{
				"text": "Ada sesuatu yang bergerak di depan!"
			},
			{
				"text": "Prism Warden... jadi kaulah penjaga Haunted Ruins."
			},
			{
				"text": "Kalau ingin melanjutkan perjalanan, aku harus melewatimu!"
			}
		],

		"phase_two": [
			{
				"text": "Prism Warden menjadi semakin kuat!"
			},
			{
				"text": "Serangannya semakin sulit diprediksi."
			},
			{
				"text": "Aku harus memperhatikan setiap gerakannya dan mencari celah."
			}
		],

		"boss_defeated": [
			{
				"text": "Prism Warden akhirnya berhasil dikalahkan."
			},
			{
				"text": "Aku berhasil melewati penjaga Haunted Ruins."
			},
			{
				"text": "Sekarang saatnya menuju Crimson Keep."
			}
		]
	},


	# ==================================================
	# LEVEL 3 - CRIMSON KEEP
	# ==================================================

	"Crimson Keep": {

		"intro": [
			{
				"text": "Crimson Keep... akhirnya aku sampai di tempat ini."
			},
			{
				"text": "Setelah melewati Bloodmoon Castle dan Haunted Ruins, aku tidak boleh lengah sekarang."
			},
			{
				"text": "Aku harus menyelesaikan perjalanan ini, apa pun yang menungguku di depan."
			}
		],

		"chest": [
			{
				"text": "Public... berbeda dengan dua jenis sebelumnya."
			},
			{
				"text": "Anggota Public bisa diakses dari luar class tanpa batasan akses khusus."
			},
			{
				"text": "Jadi, Public merupakan tingkat akses yang paling terbuka."
			},
			{
				"text": "Sekarang aku sudah memahami Private, Protected, dan Public."
			}
		],

		"boss_awakened": [
			{
				"text": "Jadi, inilah penjaga yang menghalangi jalanku di Crimson Keep."
			},
			{
				"text": "Aku sudah melewati banyak rintangan untuk sampai ke sini."
			},
			{
				"text": "Aku harus memberikan segalanya dalam pertarungan ini!"
			}
		],

		"phase_two": [
			{
				"text": "Kekuatannya semakin besar!"
			},
			{
				"text": "Aku tidak boleh ceroboh. Satu serangan saja bisa menjadi penentu."
			},
			{
				"text": "Aku harus bertahan dan mencari kesempatan untuk menyerang!"
			}
		],

		"boss_defeated": [
			{
				"text": "Akhirnya... pertarungan ini telah usai."
			},
			{
				"text": "Bloodmoon Castle, Haunted Ruins, dan Crimson Keep... semuanya berhasil kulewati."
			},
			{
				"text": "Namun, aku ingin memastikan tidak ada lagi rintangan yang menghalangi perjalananku."
			}
		],

		"ending": [
			{
				"text": "Perjalanan yang panjang... akhirnya aku berhasil melewati semuanya."
			},
			{
				"text": "Setiap penjaga dan tantangan mengajarkanku sesuatu yang baru."
			},
			{
				"text": "Aku belajar bahwa kekuatan saja tidak cukup. Aku juga harus memahami keadaan dan menemukan cara yang tepat untuk menghadapinya."
			},
			{
				"text": "Bloodmoon Castle, Haunted Ruins, dan Crimson Keep... semua tempat itu menjadi bagian dari perjalananku."
			},
			{
				"text": "Sekarang, aku bisa melangkah maju dengan semua pengalaman yang telah kudapatkan."
			},
			{
				"text": "Perjalananku mungkin telah mencapai akhir, tetapi petualangan selalu punya awal yang baru."
			}
		]
	}
}


# ==================================================
# READY
# ==================================================

func _ready() -> void:

	process_mode = Node.PROCESS_MODE_ALWAYS

	# Tunggu sampai semua node level selesai siap.
	await get_tree().process_frame

	# Hubungkan peti.
	await connect_learning_chests()

	# Hubungkan boss.
	connect_boss()

	# Opening dan intro level.
	# Pada retry Bloodmoon Castle, dialog pembuka tidak diputar ulang.
	var is_bloodmoon_retry := (
		level_name == "Bloodmoon Castle"
		and get_tree().has_meta(OPENING_COMPLETED_META)
	)

	if auto_play_intro and not is_bloodmoon_retry:

		await get_tree().create_timer(
			intro_delay,
			true
		).timeout

		if level_name == "Bloodmoon Castle":

			await play_sequence("Opening")

		await play_sequence("intro")


# ==================================================
# CONNECT LEARNING CHESTS
# ==================================================

func connect_learning_chests() -> void:

	var chest_nodes: Array[Node] = []

	# Prioritaskan NodePath dari Inspector.
	if not learning_chest_path.is_empty():

		var assigned_chest := get_node_or_null(
			learning_chest_path
		)

		if (
			assigned_chest != null
			and assigned_chest.has_signal("learning_completed")
		):
			chest_nodes.append(assigned_chest)

	# Jika belum ditemukan, cari melalui grup.
	if chest_nodes.is_empty():

		for attempt in range(60):

			chest_nodes = get_tree().get_nodes_in_group(
				"learning_chests"
			)

			if not chest_nodes.is_empty():
				break

			await get_tree().process_frame

	if chest_nodes.is_empty():

		push_warning(
			"[LevelIntro] Learning Chest tidak ditemukan!"
		)

		return

	# Hubungkan semua peti.
	for chest in chest_nodes:

		if not chest.has_signal("learning_completed"):
			continue

		var callback := Callable(
			self,
			"_on_learning_completed"
		)

		if not chest.is_connected(
			"learning_completed",
			callback
		):

			chest.connect(
				"learning_completed",
				callback
			)

		print(
			"[LevelIntro] Learning Chest connected: ",
			chest.name
		)


# ==================================================
# LEARNING CHEST CALLBACK
# ==================================================

func _on_learning_completed() -> void:

	print("[LevelIntro] Learning Chest completed.")

	# Tunggu sampai panel peti tertutup.
	await get_tree().create_timer(
		chest_dialogue_delay,
		true
	).timeout

	await play_sequence("chest")


# ==================================================
# CONNECT BOSS
# ==================================================

func connect_boss() -> void:

	var boss: Node = null

	# Prioritaskan NodePath Inspector.
	if not boss_node_path.is_empty():

		boss = get_node_or_null(
			boss_node_path
		)

	# Jika kosong, cari melalui grup.
	if boss == null:

		var boss_nodes := get_tree().get_nodes_in_group(
			"bosses"
		)

		if boss_nodes.size() == 1:

			boss = boss_nodes[0]

		elif boss_nodes.size() > 1:

			push_warning(
				"[LevelIntro] Ada lebih dari satu boss. Atur Boss Node Path."
			)

			return

	if boss == null:

		print(
			"[LevelIntro] Boss tidak ditemukan."
		)

		return

	connect_boss_signal(
		boss,
		&"boss_awakened",
		Callable(self, "_on_boss_awakened")
	)

	connect_boss_signal(
		boss,
		&"phase_two_started",
		Callable(self, "_on_boss_phase_two")
	)

	connect_boss_signal(
		boss,
		&"boss_defeated",
		Callable(self, "_on_boss_defeated")
	)

	print(
		"[LevelIntro] Boss connected: ",
		boss.name
	)


# ==================================================
# CONNECT BOSS SIGNAL
# ==================================================

func connect_boss_signal(
	boss: Node,
	signal_name: StringName,
	callback: Callable
) -> void:

	if not boss.has_signal(signal_name):

		push_warning(
			"[LevelIntro] Boss tidak memiliki signal: ",
			signal_name
		)

		return

	if not boss.is_connected(
		signal_name,
		callback
	):

		boss.connect(
			signal_name,
			callback
		)


# ==================================================
# BOSS CALLBACKS
# ==================================================

func _on_boss_awakened() -> void:

	await play_sequence("boss_awakened")


func _on_boss_phase_two() -> void:

	await play_sequence("phase_two")


func _on_boss_defeated() -> void:

	await play_sequence("boss_defeated")

	# Ending hanya untuk level terakhir.
	if level_name == "Crimson Keep":

		await play_sequence("ending")


# ==================================================
# PLAY DIALOGUE SEQUENCE
# ==================================================

func play_sequence(sequence_name: String) -> void:

	var lines: Array = []

	# Opening berada di luar data per-level.
	if sequence_name == "Opening":

		lines = LEVEL_DIALOGUES.get(
			"Opening",
			[]
		)

	else:

		var level_data: Dictionary = LEVEL_DIALOGUES.get(
			level_name,
			{}
		)

		if level_data.is_empty():

			push_warning(
				"[LevelIntro] Level tidak terdaftar: "
				+ level_name
			)

			return

		lines = level_data.get(
			sequence_name,
			[]
		)

	if lines.is_empty():
		return

	# Masukkan dialog ke antrean.
	dialogue_queue.append(
		lines.duplicate(true)
	)

	# Jika antrean sedang berjalan, biarkan diproses.
	if dialogue_queue_running:
		return

	dialogue_queue_running = true

	while not dialogue_queue.is_empty():

		# Tunggu dialog lain selesai.
		while DialogueManager.is_dialogue_active():

			await get_tree().create_timer(
				0.1,
				true
			).timeout

		var next_lines: Array = dialogue_queue.pop_front()

		DialogueManager.show_dialogue(
			next_lines
		)

		print(
			"[LevelIntro] Playing: ",
			level_name,
			" / ",
			sequence_name
		)

		# Tunggu sampai pemain menyelesaikan dialog.
		while DialogueManager.is_dialogue_active():

			await get_tree().create_timer(
				0.1,
				true
			).timeout

	dialogue_queue_running = false
