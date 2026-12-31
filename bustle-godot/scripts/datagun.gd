extends Node
## Экземпляр оружия: патроны, обвесы и история ствола.

@export var gun_name: String = ""
@export var ammo_in_mag: int = 0
@export var in_mag_max: int = 0
@export var holsted: bool = false
@export var edited: bool = false

var attachments: Dictionary = {} # слот -> id обвеса
var first_owner: String = ""
var kill_count: int = 0
var dirt_level: float = 0.0
var blood_level: float = 0.0


func to_dict() -> Dictionary:
	return {"ammo": ammo_in_mag, "attachments": attachments.duplicate(), "first_owner": first_owner,
		"kills": kill_count, "dirt": dirt_level, "blood": blood_level}


func from_dict(d: Dictionary) -> void:
	attachments = d.get("attachments", {}).duplicate()
	first_owner = d.get("first_owner", "")
	kill_count = d.get("kills", 0)
	dirt_level = d.get("dirt", 0.0)
	blood_level = d.get("blood", 0.0)
	in_mag_max = Catalog.weapon_stats(gun_name, attachments)["mag"]
	ammo_in_mag = d.get("ammo", in_mag_max)
	edited = true
