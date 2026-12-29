# Global Lobby & Story Progression State (Autoload: LobbyProgressState)
extends Node

signal lore_item_collected(item_id: String)
signal lore_item_delivered(item_id: String, unlocked_floor: int)
signal floor_unlocked(new_floor: int)
signal story_event_triggered(event_id: String)
signal ending_completed_changed(completed: bool)

const MAX_FLOOR: int = 5

var current_unlocked_floor: int = 1
var ending_completed: bool = false
var collected_lore_items: Array[String] = []
var delivered_lore_items: Array[String] = []
var triggered_events: Array[String] = []


func add_lore_item(item_id: String) -> bool:
	var clean_id := item_id.strip_edges()
	if clean_id.is_empty():
		return false
	if collected_lore_items.has(clean_id):
		return false

	collected_lore_items.append(clean_id)
	lore_item_collected.emit(clean_id)
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	return true


func has_collected_lore(item_id: String) -> bool:
	return collected_lore_items.has(item_id)


func is_lore_delivered(item_id: String) -> bool:
	return delivered_lore_items.has(item_id)


func _is_finn_deliverable_item(item_id: String) -> bool:
	if not is_instance_valid(LoreDatabase):
		return true
	var info := LoreDatabase.get_item(item_id)
	if info.is_empty():
		return false
	if bool(info.get("is_epilog_item", false)):
		return false
	var fl := int(info.get("floor", 1))
	return fl >= 1 and fl <= 4


func has_pending_lore_for_finn() -> bool:
	for item_id in collected_lore_items:
		if not delivered_lore_items.has(item_id) and _is_finn_deliverable_item(item_id):
			return true
	return false


func get_next_pending_lore_item() -> String:
	for item_id in collected_lore_items:
		if not delivered_lore_items.has(item_id) and _is_finn_deliverable_item(item_id):
			return item_id
	return ""


func mark_lore_delivered(item_id: String) -> bool:
	var clean_id := item_id.strip_edges()
	if clean_id.is_empty():
		return false
	if not collected_lore_items.has(clean_id):
		collected_lore_items.append(clean_id)
	if delivered_lore_items.has(clean_id):
		return false

	delivered_lore_items.append(clean_id)

	var next_floor := current_unlocked_floor
	if is_instance_valid(LoreDatabase):
		var db_next := LoreDatabase.get_next_floor(clean_id)
		if db_next > next_floor:
			next_floor = db_next

	lore_item_delivered.emit(clean_id, next_floor)
	if is_instance_valid(AchievementManager):
		var del_cnt := 0
		for iid in delivered_lore_items:
			if _is_finn_deliverable_item(iid):
				del_cnt += 1
		AchievementManager.on_lore_delivered(del_cnt)
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	return true


func unlock_floor(floor_num: int) -> void:
	var clamped := clampi(floor_num, 1, MAX_FLOOR)
	if clamped <= current_unlocked_floor:
		return

	current_unlocked_floor = clamped
	if is_instance_valid(GameState) and GameState.unlocked_floors < current_unlocked_floor:
		GameState.unlocked_floors = current_unlocked_floor
		GameState.floor_unlocked.emit(current_unlocked_floor)
	if is_instance_valid(StageManager) and StageManager.max_unlocked_level < current_unlocked_floor:
		StageManager.max_unlocked_level = current_unlocked_floor
		StageManager.level_unlocked.emit(current_unlocked_floor)

	floor_unlocked.emit(current_unlocked_floor)
	if is_instance_valid(SaveManager):
		SaveManager.save_game()


func has_triggered_event(event_id: String) -> bool:
	return triggered_events.has(event_id)


func mark_event_triggered(event_id: String) -> void:
	var clean_id := event_id.strip_edges()
	if clean_id.is_empty() or triggered_events.has(clean_id):
		return
	triggered_events.append(clean_id)
	story_event_triggered.emit(clean_id)
	if is_instance_valid(SaveManager):
		SaveManager.save_game()


func mark_ending_completed() -> void:
	if ending_completed:
		return
	ending_completed = true
	ending_completed_changed.emit(true)
	if is_instance_valid(AchievementManager):
		AchievementManager.on_ending_completed()
	if is_instance_valid(SaveManager):
		SaveManager.save_game()


func reset_progress() -> void:
	current_unlocked_floor = 1
	ending_completed = false
	collected_lore_items.clear()
	delivered_lore_items.clear()
	triggered_events.clear()


func to_save_dict() -> Dictionary:
	return {
		"current_unlocked_floor": current_unlocked_floor,
		"ending_completed": ending_completed,
		"collected_lore_items": collected_lore_items.duplicate(),
		"delivered_lore_items": delivered_lore_items.duplicate(),
		"triggered_events": triggered_events.duplicate(),
	}


func from_save_dict(data: Dictionary, fallback_unlocked_floor: int = 1) -> void:
	reset_progress()
	var saved_floor := int(data.get("current_unlocked_floor", fallback_unlocked_floor))
	current_unlocked_floor = clampi(maxi(saved_floor, fallback_unlocked_floor), 1, MAX_FLOOR)
	ending_completed = bool(data.get("ending_completed", false))

	var col_var: Variant = data.get("collected_lore_items", [])
	if col_var is Array:
		for v in col_var:
			var s := String(v).strip_edges()
			if not s.is_empty() and not collected_lore_items.has(s):
				collected_lore_items.append(s)

	var del_var: Variant = data.get("delivered_lore_items", [])
	if del_var is Array:
		for v in del_var:
			var s := String(v).strip_edges()
			if not s.is_empty() and not delivered_lore_items.has(s):
				delivered_lore_items.append(s)

	var evt_var: Variant = data.get("triggered_events", [])
	if evt_var is Array:
		for v in evt_var:
			var s := String(v).strip_edges()
			if not s.is_empty() and not triggered_events.has(s):
				triggered_events.append(s)
