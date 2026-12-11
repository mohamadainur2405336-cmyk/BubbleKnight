
extends Resource
class_name CharacterProfile

@export_group("Character Information")

@export var character_name: String = "Aero"

@export_group("Character Portrait")

@export var portrait: Texture2D
@export var echo_portrait: Texture2D

@export_group("Dialogue Settings")

@export var default_text_color: Color = Color.WHITE
