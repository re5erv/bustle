extends Node
## Хаб баланса: все числа из res://almanac/balance.json. Правьте файл в редакторе и перезапустите игру.

const PATH := "res://almanac/balance.json"

var _data: Dictionary = {}
var _numbers := RegEx.create_from_string("-?\\d+(?:\\.\\d+)?")


func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary:
		_data = parsed
	else:
		push_error("balance.json не читается: проверьте запятые и кавычки")


func has_key(key: String) -> bool:
	return _data.has(key)


## "70%" -> 0.7, "55 px" -> 55, "30 мин" -> 1800, "1-2 мин" -> 60
func value(key: String, fallback: float = 0.0) -> float:
	if not _data.has(key):
		push_warning("Нет ключа в balance.json: " + key)
		return fallback
	var raw := str(_data[key]["value"])
	var found := _numbers.search(raw)
	return _convert(found.get_string().to_float(), raw) if found else fallback


## Для диапазонов "3-5": случайное значение внутри
func span(key: String, fallback: float = 0.0) -> float:
	var raw := str(_data.get(key, {}).get("value", ""))
	var parts := raw.split("-")
	if parts.size() != 2:
		return value(key, fallback)
	return _convert(randf_range(parts[0].to_float(), parts[1].to_float()), raw)


func _convert(number: float, raw: String) -> float:
	if raw.contains("%"):
		return number / 100.0
	if raw.contains("мин"):
		return number * 60.0
	return number
