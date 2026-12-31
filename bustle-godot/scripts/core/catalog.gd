extends Node
## Описания предметов из res://data/catalog.json. Числа берутся из Balance.

const PATH := "res://data/catalog.json"

var data: Dictionary = {}


func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary:
		data = parsed
	else:
		push_error("catalog.json не читается")


func entry(section: String, id: String) -> Dictionary:
	return data.get(section, {}).get(id, {})


func title(id: String) -> String:
	for section in data:
		if data[section].has(id):
			return data[section][id]["name"]
	return id


func price(id: String) -> int:
	return int(Balance.value("price_" + id))


## Итоговые характеристики оружия с учётом обвесов
func weapon_stats(id: String, attachments: Dictionary = {}) -> Dictionary:
	var info := entry("weapons", id)
	var p := "w_%s_" % id
	var s := {
		"id": id, "class": info.get("class", ""), "caliber": info.get("caliber", "light"),
		"explosive": info.get("explosive", false), "damage": Balance.value(p + "damage"),
		"rate": Balance.value(p + "rate", 0.2), "spread": deg_to_rad(Balance.value(p + "spread")),
		"mag": int(Balance.value(p + "mag")), "reload": Balance.value(p + "reload"),
		"pen": Balance.value(p + "pen"), "speed": Balance.value(p + "speed", 1.0),
		"range": Balance.value("max_bullet_range", 250.0) * Balance.value(p + "range", 1.0),
		"blast": Balance.value(p + "blast") if info.get("explosive", false) else 0.0,
		"prone_spread": 1.0, "cam_dist": 40.0, "cam_lerp": 8.0, "volume": 0.0,
		"melee": 0.0, "laser": false, "silent": false,
	}
	for att in attachments.values():
		var a := "att_%s_" % att
		for mod in ["spread", "mag", "speed", "range", "prone_spread"]:
			if Balance.has_key(a + mod):
				s[mod] *= Balance.value(a + mod)
		for mod in ["cam_dist", "cam_lerp", "volume", "melee"]:
			if Balance.has_key(a + mod):
				s[mod] = Balance.value(a + mod)
		if att == "laser":
			s["laser"] = true
		if att == "suppressor":
			s["silent"] = true
	s["mag"] = int(s["mag"])
	return s


## Тег ботов нельзя вписать в свой ник
func sanitize_nick(nick: String) -> String:
	return nick.replace("[БОТ]", "").replace("[BOT]", "").strip_edges()
