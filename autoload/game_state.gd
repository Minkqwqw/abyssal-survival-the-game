# Global Game State
extends Node

signal currency_changed(new_currency: int)
signal upgrade_purchased(upgrade_id: String, new_level: int)
signal shop_inventory_changed
signal loadout_changed
signal floor_unlocked(new_max_floor: int)
signal difficulty_changed(new_difficulty: int)
signal god_mode_changed(enabled: bool)

enum Difficulty { NORMAL, HARD, NIGHTMARE }

const DIFFICULTY_META: Dictionary = {
	Difficulty.NORMAL: {
		"name": "NORMAL",
		"hp": 1.0,
		"damage": 1.0,
		"speed": 1.0,
		"count": 1.0,
		"currency": 1.0,
		"short_desc": "Seimbang • Hadiah Pearls 100%",
		"desc": "Mode standar untuk menjelajahi palung abisal. Status musuh & boss normal dengan perolehan Abyssal Pearls penuh (100%). Cocok untuk pemula maupun eksplorasi santai.",
	},
	Difficulty.HARD: {
		"name": "HARD",
		"hp": 1.5,
		"damage": 1.5,
		"speed": 1.15,
		"count": 1.25,
		"currency": 0.5,
		"short_desc": "Menantang • Musuh +50% HP/DMG • Pearls 50%",
		"desc": "Tantangan lebih berat bagi penyelam berpengalaman. Musuh lebih tebal (1.5x HP), pukulan lebih sakit (1.5x DMG), lebih cepat & ramai, dengan Pearls lebih langka (50%).",
	},
	Difficulty.NIGHTMARE: {
		"name": "NIGHTMARE",
		"hp": 2.0,
		"damage": 2.0,
		"speed": 1.3,
		"count": 1.5,
		"currency": 0.25,
		"short_desc": "Ekstrem • Musuh 2x HP/DMG • Pearls 25%",
		"desc": "Mode bertahan hidup ekstrem di kedalaman hadal. Musuh sangat agresif dengan 2x HP & Damage, 1.5x jumlah pasukan, dan sumber daya Pearls sangat terbatas (25%).",
	},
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

# Upgrade permanen karakter (Upgrade Station)
var upgrade_levels: Dictionary = {
	"max_health": 0,
	"dash_cooldown": 0,
	"attack_damage": 0,
	"move_speed": 0,
	"bullet_speed": 0,
	"pearl_greed": 0,
}

# Senjata yang dimiliki player (weapon_id -> level 1..5). Starter: MK-I Ink Pulse Carbine Lv 1
var owned_weapons: Dictionary = {
	"ink_carbine": 1,
}
var equipped_primary_weapon: String = "ink_carbine"
var equipped_secondary_weapon: String = ""
var active_weapon_slot: int = 0  # 0 = primary, 1 = secondary

# Alat / gear permanen dari Battle Shop (0 = belum dibeli, 1..5 = level di Upgrade Station)
var shop_gear: Dictionary = {
	"rapid_trigger": 0,
	"abyssal_flippers": 0,
	"dive_suit": 0,
	"sonar_magnet": 0,
}
# Gear yang sedang dipasang/aktif (diatur player di Profile & Inventory)
var equipped_gear: Array[String] = []

var _crosshair_texture: ImageTexture = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_crosshair_cursor()


func _apply_crosshair_cursor() -> void:
	_crosshair_texture = _build_crosshair_texture(36)
	if _crosshair_texture:
		var hotspot := Vector2(18.0, 18.0)
		Input.set_custom_mouse_cursor(_crosshair_texture, Input.CURSOR_ARROW, hotspot)
		Input.set_custom_mouse_cursor(_crosshair_texture, Input.CURSOR_POINTING_HAND, hotspot)


func _build_crosshair_texture(size_px: int = 36) -> ImageTexture:
	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := size_px >> 1
	var outline := Color(0.02, 0.06, 0.12, 0.95)
	var main_col := Color(0.42, 0.98, 1.0, 1.0)
	var core_col := Color(1.0, 0.98, 0.72, 1.0)

	# Helper gambar piksel dengan batas aman
	var put := func(x: int, y: int, col: Color):
		if x >= 0 and x < size_px and y >= 0 and y < size_px:
			img.set_pixel(x, y, col)

	# Cincin tipis luar radius 10
	for y in range(size_px):
		for x in range(size_px):
			var dx := float(x - c)
			var dy := float(y - c)
			var dist := sqrt(dx * dx + dy * dy)
			if dist >= 8.5 and dist <= 11.4:
				# Sisakan celah pada 4 sumbu agar tampak taktis
				if absf(dx) > 2.2 and absf(dy) > 2.2:
					if dist >= 9.3 and dist <= 10.6:
						put.call(x, y, main_col)
					else:
						put.call(x, y, outline)

	# 4 garis bidik utama (atas, bawah, kiri, kanan) dengan outline gelap
	for offset in range(5, 16):
		for t in range(-2, 3):
			var col := main_col if abs(t) <= 1 and offset >= 6 and offset <= 14 else outline
			# Kanan & Kiri
			put.call(c + offset, c + t, col)
			put.call(c - offset, c + t, col)
			# Bawah & Atas
			put.call(c + t, c + offset, col)
			put.call(c + t, c - offset, col)

	# Titik pusat terang dengan outline
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if abs(dx) <= 1 and abs(dy) <= 1:
				put.call(c + dx, c + dy, core_col)
			elif abs(dx) + abs(dy) <= 3:
				put.call(c + dx, c + dy, outline)

	return ImageTexture.create_from_image(img)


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


# ============================================================
# ECONOMY
# ============================================================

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


# ============================================================
# WEAPONS (BUY IN SHOP -> UPGRADE IN UPGRADE STATION -> EQUIP IN PROFILE)
# ============================================================

func owns_weapon(weapon_id: String) -> bool:
	return int(owned_weapons.get(weapon_id, 0)) >= 1


func get_weapon_level(weapon_id: String) -> int:
	return int(owned_weapons.get(weapon_id, 0))


func buy_weapon(weapon_id: String) -> bool:
	if owns_weapon(weapon_id):
		return false
	var w := WeaponCatalog.get_weapon(weapon_id)
	if String(w["id"]) != weapon_id:
		return false
	var cost := int(w["cost"])
	if not spend_currency(cost):
		return false
	owned_weapons[weapon_id] = 1
	# Jika slot sekunder masih kosong, otomatis pasang di slot sekunder agar mudah dipakai
	if equipped_secondary_weapon.is_empty() and equipped_primary_weapon != weapon_id:
		equipped_secondary_weapon = weapon_id
	shop_inventory_changed.emit()
	loadout_changed.emit()
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	return true


func upgrade_weapon(weapon_id: String) -> bool:
	var lvl := get_weapon_level(weapon_id)
	if lvl < 1 or lvl >= WeaponCatalog.WEAPON_MAX_LEVEL:
		return false
	var cost := WeaponCatalog.get_weapon_upgrade_cost(weapon_id, lvl)
	if not spend_currency(cost):
		return false
	owned_weapons[weapon_id] = lvl + 1
	upgrade_purchased.emit("weapon:" + weapon_id, lvl + 1)
	shop_inventory_changed.emit()
	loadout_changed.emit()
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	return true


func get_active_weapon_id() -> String:
	if active_weapon_slot == 1 and not equipped_secondary_weapon.is_empty() and owns_weapon(equipped_secondary_weapon):
		return equipped_secondary_weapon
	if owns_weapon(equipped_primary_weapon):
		return equipped_primary_weapon
	return "ink_carbine"


func get_active_weapon_stats() -> Dictionary:
	var wid := get_active_weapon_id()
	var lvl := maxi(1, get_weapon_level(wid))
	return WeaponCatalog.get_weapon_effective_stats(wid, lvl)


func equip_primary_weapon(weapon_id: String) -> bool:
	if not owns_weapon(weapon_id):
		return false
	if equipped_secondary_weapon == weapon_id:
		equipped_secondary_weapon = equipped_primary_weapon
	equipped_primary_weapon = weapon_id
	active_weapon_slot = 0
	loadout_changed.emit()
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	return true


func equip_secondary_weapon(weapon_id: String) -> bool:
	if weapon_id.is_empty():
		equipped_secondary_weapon = ""
		if active_weapon_slot == 1:
			active_weapon_slot = 0
		loadout_changed.emit()
		if is_instance_valid(SaveManager):
			SaveManager.save_game()
		return true
	if not owns_weapon(weapon_id):
		return false
	if equipped_primary_weapon == weapon_id:
		return false
	equipped_secondary_weapon = weapon_id
	loadout_changed.emit()
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	return true


func swap_active_weapon() -> bool:
	if equipped_secondary_weapon.is_empty() or not owns_weapon(equipped_secondary_weapon):
		return false
	active_weapon_slot = 1 if active_weapon_slot == 0 else 0
	loadout_changed.emit()
	return true


# ============================================================
# DIVER CORE UPGRADES
# ============================================================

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


# ============================================================
# BATTLE GEAR (BUY ONCE IN SHOP -> UPGRADE IN UPGRADE STATION -> EQUIP IN PROFILE)
# ============================================================

func get_gear_level(gear_id: String) -> int:
	return int(shop_gear.get(gear_id, 0))


func owns_gear(gear_id: String) -> bool:
	return get_gear_level(gear_id) >= 1


func is_gear_equipped(gear_id: String) -> bool:
	return owns_gear(gear_id) and equipped_gear.has(gear_id)


func get_active_gear_level(gear_id: String) -> int:
	return get_gear_level(gear_id) if is_gear_equipped(gear_id) else 0


func buy_gear(gear_id: String, cost: int, _max_level: int = 1) -> bool:
	if owns_gear(gear_id):
		return false
	if not spend_currency(cost):
		return false
	shop_gear[gear_id] = 1
	if not equipped_gear.has(gear_id):
		equipped_gear.append(gear_id)
	shop_inventory_changed.emit()
	loadout_changed.emit()
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	return true


func upgrade_gear(gear_id: String) -> bool:
	var lvl := get_gear_level(gear_id)
	if lvl < 1 or lvl >= WeaponCatalog.GEAR_MAX_LEVEL:
		return false
	var cost := WeaponCatalog.get_gear_upgrade_cost(gear_id, lvl)
	if not spend_currency(cost):
		return false
	shop_gear[gear_id] = lvl + 1
	upgrade_purchased.emit("gear:" + gear_id, lvl + 1)
	shop_inventory_changed.emit()
	loadout_changed.emit()
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	return true


func toggle_gear_equipped(gear_id: String) -> bool:
	if not owns_gear(gear_id):
		return false
	if equipped_gear.has(gear_id):
		equipped_gear.erase(gear_id)
	else:
		equipped_gear.append(gear_id)
	loadout_changed.emit()
	shop_inventory_changed.emit()
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	return equipped_gear.has(gear_id)


# ============================================================
# CALCULATED STAT BONUSES
# ============================================================

func get_max_health_bonus() -> int:
	var suit_lvl := get_active_gear_level("dive_suit")
	var suit_bonus := 0
	if suit_lvl >= 5:
		suit_bonus = 2
	elif suit_lvl >= 3:
		suit_bonus = 1
	return get_upgrade_level("max_health") * 1 + suit_bonus


func get_dash_cooldown_multiplier() -> float:
	var lvl := get_upgrade_level("dash_cooldown")
	return maxf(0.4, 1.0 - (lvl * 0.12))


func get_fire_rate_multiplier() -> float:
	var lvl := get_active_gear_level("rapid_trigger")
	return maxf(0.48, 1.0 - (lvl * 0.10))


func get_move_speed_bonus() -> float:
	return float(get_upgrade_level("move_speed")) * 20.0 + float(get_active_gear_level("abyssal_flippers")) * 22.0


func get_attack_damage_bonus() -> int:
	return get_upgrade_level("attack_damage")


func get_bullet_speed_bonus() -> float:
	return float(get_upgrade_level("bullet_speed")) * 120.0


func get_pearl_bonus_multiplier() -> float:
	return 1.0 + float(get_upgrade_level("pearl_greed")) * 0.20 + float(get_active_gear_level("sonar_magnet")) * 0.18


func get_hit_immunity_bonus() -> float:
	return float(get_active_gear_level("dive_suit")) * 0.30


# ============================================================
# DIFFICULTY & SCALING
# ============================================================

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


func get_difficulty_name(diff: int = -1) -> String:
	var target := difficulty if diff < 0 else clampi(diff, Difficulty.NORMAL, Difficulty.NIGHTMARE)
	return String(DIFFICULTY_META[target]["name"])


func get_difficulty_description(diff: int = -1) -> String:
	var target := difficulty if diff < 0 else clampi(diff, Difficulty.NORMAL, Difficulty.NIGHTMARE)
	return String(DIFFICULTY_META[target].get("desc", ""))


func get_difficulty_short_description(diff: int = -1) -> String:
	var target := difficulty if diff < 0 else clampi(diff, Difficulty.NORMAL, Difficulty.NIGHTMARE)
	return String(DIFFICULTY_META[target].get("short_desc", ""))


func get_difficulty_stats_summary(diff: int = -1) -> String:
	var target := difficulty if diff < 0 else clampi(diff, Difficulty.NORMAL, Difficulty.NIGHTMARE)
	var m: Dictionary = DIFFICULTY_META[target]
	return "Enemy HP x%s  |  DMG x%s  |  Speed x%s  |  Jumlah x%s  |  Pearls x%s" % [
		str(m["hp"]), str(m["damage"]), str(m["speed"]), str(m["count"]), str(m["currency"])
	]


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
	owned_weapons = {
		"ink_carbine": 1,
	}
	equipped_primary_weapon = "ink_carbine"
	equipped_secondary_weapon = ""
	active_weapon_slot = 0
	shop_gear = {
		"rapid_trigger": 0,
		"abyssal_flippers": 0,
		"dive_suit": 0,
		"sonar_magnet": 0,
	}
	equipped_gear = []
	currency_changed.emit(currency)
	shop_inventory_changed.emit()
	loadout_changed.emit()
	floor_unlocked.emit(unlocked_floors)
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
