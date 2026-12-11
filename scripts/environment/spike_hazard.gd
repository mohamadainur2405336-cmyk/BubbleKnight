
extends Area2D

@export_range(1, 5, 1) var damage_amount: int = 1


func _ready() -> void:
	monitoring = true

	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:

	# Hanya Player yang menerima damage.
	if not body.is_in_group("player"):
		return

	print("Player menyentuh Spike Hazard!")

	# Memanggil sistem damage milik Player.
	if body.has_method("take_damage"):

		body.call(
			"take_damage",
			damage_amount,
			self
		)

	else:

		push_warning(
            "Player tidak memiliki fungsi take_damage()."
		)
