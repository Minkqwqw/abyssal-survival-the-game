# External JSON Lore & Story Event Database (Autoload: LoreDatabase)
extends Node

const LORE_ITEMS_PATH: String = "res://data/lore_items.json"
const STORY_EVENTS_PATH: String = "res://data/story_events.json"

var _items: Dictionary = {}
var _events: Dictionary = {}
var _floor_to_item_id: Dictionary = {}


func _ready() -> void:
	reload_databases()


func reload_databases() -> void:
	_items.clear()
	_events.clear()
	_floor_to_item_id.clear()

	var lore_data := _load_json_dict(LORE_ITEMS_PATH)
	var items_var: Variant = lore_data.get("items", {})
	if items_var is Dictionary:
		_items = items_var
		for item_id in _items.keys():
			var entry: Variant = _items[item_id]
			if entry is Dictionary:
				var fl := int((entry as Dictionary).get("floor", 0))
				if fl >= 1:
					_floor_to_item_id[fl] = String(item_id)

	var event_data := _load_json_dict(STORY_EVENTS_PATH)
	var events_var: Variant = event_data.get("events", {})
	if events_var is Dictionary:
		_events = events_var


func _load_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("LoreDatabase: File JSON tidak ditemukan: %s" % path)
		return {}
	var raw := FileAccess.get_file_as_string(path)
	if raw.is_empty():
		push_warning("LoreDatabase: File JSON kosong: %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		return parsed as Dictionary
	push_error("LoreDatabase: Gagal parse JSON pada %s" % path)
	return {}


func get_item(item_id: String) -> Dictionary:
	var entry: Variant = _items.get(item_id, {})
	return entry.duplicate(true) if entry is Dictionary else {}


func get_item_id_for_floor(floor_num: int) -> String:
	return String(_floor_to_item_id.get(floor_num, ""))


func get_finn_dialogue(item_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var item := get_item(item_id)
	var raw_lines: Variant = item.get("finn_dialogue", [])
	if raw_lines is Array:
		for line in raw_lines:
			if line is Dictionary:
				result.append((line as Dictionary).duplicate(true))
	return result


func get_pickup_dialogue(item_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var item := get_item(item_id)
	var raw_lines: Variant = item.get("pickup_dialogue", [])
	if raw_lines is Array:
		for line in raw_lines:
			if line is Dictionary:
				result.append((line as Dictionary).duplicate(true))
	return result


func get_next_floor(item_id: String) -> int:
	var item := get_item(item_id)
	return clampi(int(item.get("next_floor", 1)), 1, 5)


func get_event(event_id: String) -> Dictionary:
	var entry: Variant = _events.get(event_id, {})
	return entry.duplicate(true) if entry is Dictionary else {}


func get_event_dialogue(event_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var ev := get_event(event_id)
	var raw_lines: Variant = ev.get("dialogue", [])
	if raw_lines is Array:
		for line in raw_lines:
			if line is Dictionary:
				result.append((line as Dictionary).duplicate(true))
	return result
