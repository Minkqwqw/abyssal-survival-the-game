# Global Game State
extends Node

signal currency_changed(new_currency: int)
signal upgrade_purchased(upgrade_id: String, new_level: int)
signal shop_inventory_changed
signal floor_unlocked(new_max_floor: int)
signal difficulty_changed(new_difficulty: int)
signal god_mode_changed(enabled: bool)

enum Difficulty { NORMAL, HARD, NIGHTMARE }

const DIFFICULTY_META: Dictionary = {
	Difficulty.NORMAL:    {"name": "NORMAL",    "hp": 1.0, "damage": 1.0, "speed": 1.0,  "count": 1.0,  "currency": 1.0},
	Difficulty.HARD:      {"name": "HARD",      "hp": 1.5, "damage": 1.5, "speed": 1.15, "count": 1.25, "currency": 0.5},
	Difficulty.NIGHTMARE: {"name": "NIGHTMARE", "hp": 2.0, "damage": 2.0, "speed": 1.3,  "count": 1.5,  "currency": 0.25},
}

# Kenaikan HP musuh & boss per lantai: Lantai 1 = 1.0x, Lantai 2 = 1.35x, Lantai 3 = 1.70x, dst.
const FLOOR_HP_SCALE_PER_FLOOR: float = 0.35

# Menyimpan HP player antar-stage
var player_current_health: int = -1
var current_floor: int = 1
var unlocked_floors: int = 1
var currency: int = 0
var difficulty: int = Difficulty.NORMAL
var default_difficulty: int = Difficulty.NORMAL
var god_mode: bool = false

var upgrade_levels: Dictionary = {
	"max_health": 0,
	"dash_cooldown": 0,
	"attack_damage": 0,
	"move_speed": 0,
	"bullet_speed": 0,
	"pearl_greed": 0,
}

# Item consumable dari Battle Shop (dipakai saat battle via [1], [2], [3])
var shop_items: Dictionary = {
	"medkit": 0,
	"shield_cell": 0,
	"speed_stim": 0,
}

# Alat / gear permanen dari Battle Shop
var shop_gear: Dictionary = {
	"rapid_trigger": 0,
	"abyssal_flippers": 0,
	"dive_suit": 0,
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		toggle_god_mode()
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()


func set_god_mode(enabled: bool) -> void:
	if god_mode == enabled:
		return
	god_mode = enabled
	god_mode_changed.emit(god_mode)


func toggle_god_mode() -> void:
	set_god_mode(not god_mode)


func add_currency(amount: int) -> void:
	if amount <= 0:
		return
	currency += amount
	currency_changed.emit(currency)
	if is_instance_valid(SaveManager):
		SaveManager.save_game()


func spend_currency(amount: int) -> bool:
	if amount < 0 or currency < amount:
		return false
	currency -= amount
	currency_changed.emit(currency)
	return true


func get_upgrade_level(upgrade_id: String) -> int:
	return int(upgrade_levels.get(upgrade_id, 0))


func purchase_upgrade(upgrade_id: String, cost: int, max_level: int = 5) -> bool:
	var current_lvl := get_upgrade_level(upgrade_id)
	if current_lvl >= max_level:
		return false
	if not spend_currency(cost):
		return false

	upgrade_levels[upgrade_id] = current_lvl + 1
	upgrade_purchased.emit(upgrade_id, current_lvl + 1)
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	return true


func get_max_health_bonus() -> int:
	var suit_bonus := 1 if get_gear_level("dive_suit") >= 3 else 0
	return get_upgrade_level("max_health") * 1 + suit_bonus


func get_dash_cooldown_multiplier() -> float:
	var lvl := get_upgrade_level("dash_cooldown")
	return maxf(0.4, 1.0 - (lvl * 0.12))


func get_item_count(item_id: String) -> int:
	return int(shop_items.get(item_id, 0))


func buy_item(item_id: String, cost: int, max_stack: int = 5) -> bool:
	var cur := get_item_count(item_id)
	if cur >= max_stack:
		return false
	if not spend_currency(cost):
		return false
	shop_items[item_id] = cur + 1
	shop_inventory_changed.emit()
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	return true


func consume_item(item_id: String) -> bool:
	var cur := get_item_count(item_id)
	if cur <= 0:
		return false
	shop_items[item_id] = cur - 1
	shop_inventory_changed.emit()
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	return true


func get_gear_level(gear_id: String) -> int:
	return int(shop_gear.get(gear_id, 0))


func buy_gear(gear_id: String, cost: int, max_level: int = 3) -> bool:
	var cur := get_gear_level(gear_id)
	if cur >= max_level:
		return false
	if not spend_currency(cost):
		return false
	shop_gear[gear_id] = cur + 1
	shop_inventory_changed.emit()
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	return true


func get_fire_rate_multiplier() -> float:
	var lvl := get_gear_level("rapid_trigger")
	return maxf(0.55, 1.0 - (lvl * 0.12))


func get_move_speed_bonus() -> float:
	return float(get_upgrade_level("move_speed")) * 20.0 + float(get_gear_level("abyssal_flippers")) * 25.0


func get_attack_damage_bonus() -> int:
	return get_upgrade_level("attack_damage")


func get_bullet_speed_bonus() -> float:
	return float(get_upgrade_level("bullet_speed")) * 120.0


func get_pearl_bonus_multiplier() -> float:
	return 1.0 + float(get_upgrade_level("pearl_greed")) * 0.20


func get_hit_immunity_bonus() -> float:
	return float(get_gear_level("dive_suit")) * 0.35


func set_difficulty(diff: int, persist: bool) -> void:
	var target_diff := clampi(diff, Difficulty.NORMAL, Difficulty.NIGHTMARE)
	if is_instance_valid(StageManager) and StageManager.has_method("is_in_gameplay") and StageManager.is_in_gameplay():
		push_warning("Tidak dapat mengubah difficulty saat sudah berada di dalam gameplay!")
		return
	difficulty = target_diff
	if persist:
		default_difficulty = difficulty
		if is_instance_valid(SaveManager):
			SaveManager.save_game()
	difficulty_changed.emit(difficulty)


func get_difficulty_name() -> String:
	return DIFFICULTY_META[difficulty]["name"]


func _mult(key: String) -> float:
	return float(DIFFICULTY_META[difficulty].get(key, 1.0))


func get_active_floor() -> int:
	var scene := get_tree().current_scene if get_tree() else null
	if scene and "level_id_override" in scene and int(scene.level_id_override) >= 1:
		return int(scene.level_id_override)
	if is_instance_valid(StageManager) and StageManager.current_level_id >= 1:
		return StageManager.current_level_id
	return maxi(1, current_floor)


func get_floor_hp_multiplier(floor_num: int = -1) -> float:
	var active_floor := floor_num if floor_num >= 1 else get_active_floor()
	return 1.0 + float(maxi(1, active_floor) - 1) * FLOOR_HP_SCALE_PER_FLOOR


func scale_enemy_hp(base: int) -> int:
	return maxi(1, roundi(base * _mult("hp") * get_floor_hp_multiplier()))


func scale_damage(base: int) -> int:
	return maxi(1, roundi(base * _mult("damage")))


func scale_enemy_speed(base: float) -> float:
	return base * _mult("speed")


func scale_enemy_count(base: int) -> int:
	return maxi(1, roundi(base * _mult("count")))


func scale_currency(base: int) -> int:
	if base <= 0:
		return 0
	return maxi(1, roundi(base * _mult("currency") * get_pearl_bonus_multiplier()))


func unlock_floor(floor_num: int) -> void:
	if floor_num > unlocked_floors:
		unlocked_floors = floor_num
		floor_unlocked.emit(unlocked_floors)
		if is_instance_valid(SaveManager):
			SaveManager.save_game()


func reset_state() -> void:
	current_floor = 1
	unlocked_floors = 1
	currency = 0
	upgrade_levels = {
		"max_health": 0,
		"dash_cooldown": 0,
		"attack_damage": 0,
		"move_speed": 0,
		"bullet_speed": 0,
		"pearl_greed": 0,
	}
	shop_items = {
		"medkit": 0,
		"shield_cell": 0,
		"speed_stim": 0,
	}
	shop_gear = {
		"rapid_trigger": 0,
		"abyssal_flippers": 0,
		"dive_suit": 0,
	}
	currency_changed.emit(currency)
	shop_inventory_changed.emit()
	floor_unlocked.emit(unlocked_floors)
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
