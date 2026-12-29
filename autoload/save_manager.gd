# Save Manager (Multi-Slot Save + Global Settings)
extends Node

signal settings_changed
signal save_slots_changed

const MAX_SLOTS: int = 3
const SETTINGS_PATH: String = "user://settings.cfg"
const LEGACY_SAVE_PATH: String = "user://save_data.cfg"

const MAIN_MENU_BGM_TRACKS: Array[Dictionary] = [
	{
		"name": "Pressure at Zero",
		"short_name": "BGM 1: Pressure at Zero",
		"path": "res://ui/main_menu/bgm_main_menu.ogg",
	},
	{
		"name": "Beneath the Heavy Tide",
		"short_name": "BGM 2: Heavy Tide",
		"path": "res://ui/main_menu/bgm_main_menu_2.ogg",
	},
	{
		"name": "Glass Bells in the Brine",
		"short_name": "BGM 3: Glass Bells",
		"path": "res://ui/main_menu/bgm_main_menu_3.ogg",
	},
]

const WINDOWED_RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1366, 768),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
]

var active_slot: int = -1

var master_volume: float = 0.85
var music_volume: float = 0.80
var sfx_volume: float = 0.90
var fullscreen_enabled: bool = true
var vsync_enabled: bool = true
var windowed_res_index: int = 0
var menu_bg_theme: int = 0
var menu_bgm_index: int = 0

var _settings_save_timer: Timer = null
var _slot_save_timer: Timer = null
var _settings_dirty: bool = false
var _slot_dirty: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_save_timers()
	_ensure_audio_buses()
	_migrate_legacy_save_if_needed()
	load_settings()
	apply_settings()


func _setup_save_timers() -> void:
	_settings_save_timer = Timer.new()
	_settings_save_timer.one_shot = true
	_settings_save_timer.wait_time = 0.35
	_settings_save_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_settings_save_timer.timeout.connect(_flush_settings_save)
	add_child(_settings_save_timer)

	_slot_save_timer = Timer.new()
	_slot_save_timer.one_shot = true
	_slot_save_timer.wait_time = 1.2
	_slot_save_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_slot_save_timer.timeout.connect(_flush_slot_save)
	add_child(_slot_save_timer)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		flush_pending_saves()


func flush_pending_saves() -> void:
	if _settings_dirty:
		_flush_settings_save()
	if _slot_dirty:
		_flush_slot_save()


func _flush_settings_save() -> void:
	_settings_dirty = false
	save_settings()


func _flush_slot_save() -> void:
	_slot_dirty = false
	if active_slot >= 1 and active_slot <= MAX_SLOTS:
		save_slot(active_slot)


func request_deferred_settings_save() -> void:
	_settings_dirty = true
	if _settings_save_timer:
		_settings_save_timer.start()


func request_deferred_save() -> void:
	_slot_dirty = true
	if _slot_save_timer:
		_slot_save_timer.start()


func _ensure_audio_buses() -> void:
	if AudioServer.get_bus_index("Music") == -1:
		var music_idx := AudioServer.bus_count
		AudioServer.add_bus(music_idx)
		AudioServer.set_bus_name(music_idx, "Music")
		AudioServer.set_bus_send(music_idx, "Master")
	if AudioServer.get_bus_index("SFX") == -1:
		var sfx_idx := AudioServer.bus_count
		AudioServer.add_bus(sfx_idx)
		AudioServer.set_bus_name(sfx_idx, "SFX")
		AudioServer.set_bus_send(sfx_idx, "Master")


func _migrate_legacy_save_if_needed() -> void:
	if not FileAccess.file_exists(LEGACY_SAVE_PATH):
		return
	var legacy := ConfigFile.new()
	if legacy.load(LEGACY_SAVE_PATH) != OK:
		return

	# Migrate global settings once if settings.cfg does not exist yet
	if not FileAccess.file_exists(SETTINGS_PATH) and legacy.has_section("settings"):
		var settings_cfg := ConfigFile.new()
		for key in legacy.get_section_keys("settings"):
			settings_cfg.set_value("settings", key, legacy.get_value("settings", key))
		settings_cfg.save(SETTINGS_PATH)

	# Migrate legacy progression to Slot 1 only if no slot files exist yet and there is actual progress
	if get_occupied_slot_count() == 0 and legacy.has_section("progression"):
		var cur_currency := int(legacy.get_value("economy", "currency", 0))
		var unlocked_f := int(legacy.get_value("progression", "unlocked_floors", 1))
		var unlocked_l := int(legacy.get_value("progression", "max_unlocked_level", 1))
		var weapons: Variant = legacy.get_value("armory", "owned_weapons", {})
		var has_weapons: bool = weapons is Dictionary and (weapons as Dictionary).size() > 1
		var has_progress: bool = cur_currency > 0 or unlocked_f > 1 or unlocked_l > 1 or has_weapons
		if has_progress:
			var slot_cfg := ConfigFile.new()
			for sec in ["progression", "economy", "upgrades", "shop", "armory"]:
				if legacy.has_section(sec):
					for k in legacy.get_section_keys(sec):
						slot_cfg.set_value(sec, k, legacy.get_value(sec, k))
			slot_cfg.set_value("meta", "last_saved", Time.get_datetime_string_from_system(false, true))
			if slot_cfg.save(get_slot_path(1)) == OK:
				DirAccess.rename_absolute(
					ProjectSettings.globalize_path(LEGACY_SAVE_PATH),
					ProjectSettings.globalize_path("user://save_data.cfg.migrated")
				)


# ============================================================
# AUDIO & DISPLAY SETTINGS (GLOBAL)
# ============================================================

func apply_settings() -> void:
	_ensure_audio_buses()
	_set_bus_linear("Master", master_volume)
	_set_bus_linear("Music", music_volume)
	_set_bus_linear("SFX", sfx_volume)

	var current_mode := DisplayServer.window_get_mode()
	if fullscreen_enabled:
		if current_mode != DisplayServer.WINDOW_MODE_FULLSCREEN and current_mode != DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		if current_mode != DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		apply_windowed_resolution()

	var target_vsync := DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != target_vsync:
		DisplayServer.window_set_vsync_mode(target_vsync)

	settings_changed.emit()


func apply_windowed_resolution() -> void:
	if fullscreen_enabled:
		return
	var target := get_windowed_resolution()
	var screen_idx := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(screen_idx)
	var max_w := maxi(640, usable.size.x - 40)
	var max_h := maxi(360, usable.size.y - 60)
	var win_size := Vector2i(
		maxi(640, mini(target.x, max_w)),
		maxi(360, mini(target.y, max_h))
	)
	DisplayServer.window_set_size(win_size)
	DisplayServer.window_set_position(usable.position + Vector2i(Vector2(usable.size - win_size) * 0.5))


func get_windowed_resolution(idx: int = -1) -> Vector2i:
	var target_idx := windowed_res_index if idx < 0 else idx
	var clamped := clampi(target_idx, 0, WINDOWED_RESOLUTIONS.size() - 1)
	return WINDOWED_RESOLUTIONS[clamped]


func get_windowed_resolution_label(idx: int = -1) -> String:
	var res := get_windowed_resolution(idx)
	return "%d x %d" % [res.x, res.y]


func set_windowed_res_index(idx: int) -> void:
	windowed_res_index = clampi(idx, 0, WINDOWED_RESOLUTIONS.size() - 1)
	if not fullscreen_enabled:
		apply_windowed_resolution()
	save_settings()
	settings_changed.emit()


func _set_bus_linear(bus_name: String, linear_val: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var clamped := clampf(linear_val, 0.0, 1.0)
	if clamped <= 0.005:
		AudioServer.set_bus_mute(idx, true)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, linear_to_db(clamped))


func set_master_volume(val: float) -> void:
	master_volume = clampf(val, 0.0, 1.0)
	_set_bus_linear("Master", master_volume)
	request_deferred_settings_save()
	settings_changed.emit()


func set_music_volume(val: float) -> void:
	music_volume = clampf(val, 0.0, 1.0)
	_set_bus_linear("Music", music_volume)
	request_deferred_settings_save()
	settings_changed.emit()


func set_sfx_volume(val: float) -> void:
	sfx_volume = clampf(val, 0.0, 1.0)
	_set_bus_linear("SFX", sfx_volume)
	request_deferred_settings_save()
	settings_changed.emit()


func set_fullscreen(enabled: bool) -> void:
	fullscreen_enabled = enabled
	apply_settings()
	save_settings()


func set_vsync(enabled: bool) -> void:
	vsync_enabled = enabled
	apply_settings()
	save_settings()


func set_menu_bg_theme(theme_idx: int) -> void:
	menu_bg_theme = clampi(theme_idx, 0, 1)
	save_settings()
	settings_changed.emit()


func set_menu_bgm_index(bgm_idx: int) -> void:
	menu_bgm_index = clampi(bgm_idx, 0, MAIN_MENU_BGM_TRACKS.size() - 1)
	save_settings()
	settings_changed.emit()


func get_menu_bgm_count() -> int:
	return MAIN_MENU_BGM_TRACKS.size()


func get_menu_bgm_path(idx: int = -1) -> String:
	var target_idx := menu_bgm_index if idx < 0 else idx
	var clamped := clampi(target_idx, 0, MAIN_MENU_BGM_TRACKS.size() - 1)
	return String(MAIN_MENU_BGM_TRACKS[clamped]["path"])


func get_menu_bgm_name(idx: int = -1, short_label: bool = false) -> String:
	var target_idx := menu_bgm_index if idx < 0 else idx
	var clamped := clampi(target_idx, 0, MAIN_MENU_BGM_TRACKS.size() - 1)
	var key := "short_name" if short_label else "name"
	return String(MAIN_MENU_BGM_TRACKS[clamped][key])


func save_settings() -> void:
	_settings_dirty = false
	if _settings_save_timer:
		_settings_save_timer.stop()
	var config := ConfigFile.new()
	config.set_value("settings", "master_volume", master_volume)
	config.set_value("settings", "music_volume", music_volume)
	config.set_value("settings", "sfx_volume", sfx_volume)
	config.set_value("settings", "fullscreen", fullscreen_enabled)
	config.set_value("settings", "vsync", vsync_enabled)
	config.set_value("settings", "windowed_res_index", windowed_res_index)
	config.set_value("settings", "menu_bg_theme", menu_bg_theme)
	config.set_value("settings", "menu_bgm_index", menu_bgm_index)
	config.save(SETTINGS_PATH)


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	master_volume = clampf(float(config.get_value("settings", "master_volume", 0.85)), 0.0, 1.0)
	music_volume = clampf(float(config.get_value("settings", "music_volume", 0.80)), 0.0, 1.0)
	sfx_volume = clampf(float(config.get_value("settings", "sfx_volume", 0.90)), 0.0, 1.0)
	fullscreen_enabled = bool(config.get_value("settings", "fullscreen", true))
	vsync_enabled = bool(config.get_value("settings", "vsync", true))
	windowed_res_index = clampi(int(config.get_value("settings", "windowed_res_index", 0)), 0, WINDOWED_RESOLUTIONS.size() - 1)
	menu_bg_theme = clampi(int(config.get_value("settings", "menu_bg_theme", 0)), 0, 1)
	menu_bgm_index = clampi(int(config.get_value("settings", "menu_bgm_index", 0)), 0, MAIN_MENU_BGM_TRACKS.size() - 1)


# ============================================================
# MULTI-SLOT SAVE MANAGEMENT
# ============================================================

func get_slot_path(slot_idx: int) -> String:
	var idx := clampi(slot_idx, 1, MAX_SLOTS)
	return "user://save_slot_%d.cfg" % idx


func slot_exists(slot_idx: int) -> bool:
	if slot_idx < 1 or slot_idx > MAX_SLOTS:
		return false
	return FileAccess.file_exists(get_slot_path(slot_idx))


func get_occupied_slot_count() -> int:
	var count := 0
	for i in range(1, MAX_SLOTS + 1):
		if slot_exists(i):
			count += 1
	return count


func get_slot_summary(slot_idx: int) -> Dictionary:
	if not slot_exists(slot_idx):
		return {
			"slot": slot_idx,
			"exists": false,
		}

	var config := ConfigFile.new()
	if config.load(get_slot_path(slot_idx)) != OK:
		return {
			"slot": slot_idx,
			"exists": false,
		}

	var saved_diff := clampi(
		int(config.get_value("progression", "difficulty", GameState.Difficulty.NORMAL)),
		GameState.Difficulty.NORMAL,
		GameState.Difficulty.NIGHTMARE
	)
	var unlocked_f := int(config.get_value("progression", "unlocked_floors", 1))
	var unlocked_l := int(config.get_value("progression", "max_unlocked_level", unlocked_f))
	var max_floor := clampi(maxi(unlocked_f, unlocked_l), 1, 5)
	var saved_lobby: Variant = config.get_value("story", "lobby_progress", {})
	if saved_lobby is Dictionary and (saved_lobby as Dictionary).has("current_unlocked_floor"):
		max_floor = clampi(int((saved_lobby as Dictionary).get("current_unlocked_floor", max_floor)), 1, 5)
	var pearls := int(config.get_value("economy", "currency", 0))

	var weapon_count := 1
	var saved_weapons = config.get_value("armory", "owned_weapons", {})
	if saved_weapons is Dictionary and not saved_weapons.is_empty():
		weapon_count = 0
		for k in saved_weapons.keys():
			if WeaponCatalog.has_weapon(String(k)) and int(saved_weapons[k]) >= 1:
				weapon_count += 1
		weapon_count = maxi(1, weapon_count)

	var gear_count := 0
	var saved_gear = config.get_value("shop", "gear", {})
	if saved_gear is Dictionary:
		for k in saved_gear.keys():
			if int(saved_gear[k]) >= 1:
				gear_count += 1

	var last_saved := String(config.get_value("meta", "last_saved", "-"))
	var diff_name := GameState.get_difficulty_name(saved_diff) if is_instance_valid(GameState) else "NORMAL"

	return {
		"slot": slot_idx,
		"exists": true,
		"difficulty": saved_diff,
		"difficulty_name": diff_name,
		"unlocked_floors": max_floor,
		"currency": pearls,
		"weapon_count": weapon_count,
		"gear_count": gear_count,
		"last_saved": last_saved,
	}


func create_new_slot(slot_idx: int, chosen_difficulty: int) -> bool:
	if slot_idx < 1 or slot_idx > MAX_SLOTS:
		return false

	var target_diff := clampi(chosen_difficulty, GameState.Difficulty.NORMAL, GameState.Difficulty.NIGHTMARE)
	active_slot = slot_idx

	if is_instance_valid(StageManager):
		StageManager.max_unlocked_stage = 1
		StageManager.max_unlocked_level = 1
		StageManager.current_level_id = 1
		StageManager.current_stage_id = 0
		StageManager.run_elapsed_seconds = 0.0

	if is_instance_valid(LobbyProgressState):
		LobbyProgressState.reset_progress()

	if is_instance_valid(GameState):
		GameState.reset_state(false)
		GameState.prologue_completed = false
		GameState.first_stage_run_done = false
		GameState.shelly_introduced = false
		GameState.first_run_outcome = ""
		GameState.apply_slot_difficulty(target_diff)

	save_slot(active_slot)
	if is_instance_valid(StageManager):
		StageManager.level_unlocked.emit(StageManager.max_unlocked_level)
		StageManager.stage_unlocked.emit(StageManager.max_unlocked_stage)
	save_slots_changed.emit()
	return true


func load_slot(slot_idx: int) -> bool:
	if not slot_exists(slot_idx):
		return false

	var config := ConfigFile.new()
	if config.load(get_slot_path(slot_idx)) != OK:
		return false

	active_slot = slot_idx

	var saved_floors := int(config.get_value("progression", "unlocked_floors", 1))
	var saved_levels := int(config.get_value("progression", "max_unlocked_level", saved_floors))
	var max_floor := clampi(maxi(saved_floors, saved_levels), 1, 5)
	var saved_lobby: Variant = config.get_value("story", "lobby_progress", {})
	if is_instance_valid(LobbyProgressState):
		if saved_lobby is Dictionary and not (saved_lobby as Dictionary).is_empty():
			LobbyProgressState.from_save_dict(saved_lobby as Dictionary, 1)
		else:
			LobbyProgressState.from_save_dict({}, max_floor)
		max_floor = LobbyProgressState.current_unlocked_floor
	var cur_level := clampi(
		int(config.get_value("progression", "current_level_id", config.get_value("progression", "current_floor", 1))),
		1,
		5
	)
	var max_stage := clampi(int(config.get_value("progression", "max_unlocked_stage", 1)), 1, 3)

	if is_instance_valid(GameState):
		GameState.reset_state(false)
		GameState.current_floor = cur_level
		GameState.unlocked_floors = max_floor
		GameState.currency = int(config.get_value("economy", "currency", 0))
		GameState.prologue_completed = bool(config.get_value("story", "prologue_completed", true))
		GameState.first_stage_run_done = bool(config.get_value("story", "first_stage_run_done", true))
		GameState.shelly_introduced = bool(config.get_value("story", "shelly_introduced", true))
		GameState.first_run_outcome = String(config.get_value("story", "first_run_outcome", ""))

		var saved_difficulty := int(config.get_value("progression", "difficulty", GameState.Difficulty.NORMAL))
		GameState.apply_slot_difficulty(saved_difficulty)

		var saved_upgrades = config.get_value("upgrades", "levels", {})
		if saved_upgrades is Dictionary:
			for key in saved_upgrades.keys():
				GameState.upgrade_levels[key] = int(saved_upgrades[key])

		var saved_gear = config.get_value("shop", "gear", {})
		if saved_gear is Dictionary:
			for key in saved_gear.keys():
				var gid := String(key)
				if gid == "rapid_trigger":
					gid = "quick_loader"
				if WeaponCatalog.has_gear(gid):
					var owned_flag := 1 if int(saved_gear[key]) >= 1 else 0
					GameState.shop_gear[gid] = maxi(int(GameState.shop_gear.get(gid, 0)), owned_flag)

		var saved_weapons = config.get_value("armory", "owned_weapons", {})
		if saved_weapons is Dictionary:
			for key in saved_weapons.keys():
				var wid := String(key)
				var wlvl := int(saved_weapons[key])
				if WeaponCatalog.has_weapon(wid) and wlvl >= 1:
					GameState.owned_weapons[wid] = wlvl
		if not GameState.owns_weapon("ink_carbine"):
			GameState.owned_weapons["ink_carbine"] = 1

		var prim := String(config.get_value("armory", "primary_weapon", "ink_carbine"))
		GameState.equipped_primary_weapon = prim if GameState.owns_weapon(prim) else "ink_carbine"
		var sec := String(config.get_value("armory", "secondary_weapon", ""))
		GameState.equipped_secondary_weapon = sec if (not sec.is_empty() and GameState.owns_weapon(sec) and sec != GameState.equipped_primary_weapon) else ""

		if config.has_section_key("armory", "equipped_gear"):
			var saved_eq_gear = config.get_value("armory", "equipped_gear", [])
			if saved_eq_gear is Array:
				GameState.equipped_gear.clear()
				for g in saved_eq_gear:
					var gid := String(g)
					if gid == "rapid_trigger":
						gid = "quick_loader"
					if WeaponCatalog.has_gear(gid) and GameState.owns_gear(gid) and not GameState.equipped_gear.has(gid) and GameState.equipped_gear.size() < GameState.MAX_EQUIPPED_GEAR:
						GameState.equipped_gear.append(gid)
		else:
			GameState.equipped_gear.clear()
			for gid in GameState.shop_gear.keys():
				if GameState.owns_gear(String(gid)) and GameState.equipped_gear.size() < GameState.MAX_EQUIPPED_GEAR:
					GameState.equipped_gear.append(String(gid))

		GameState.weapon_ammo.clear()
		GameState.weapon_reserve_ammo.clear()
		var saved_w_ammo = config.get_value("armory", "weapon_ammo", {})
		if saved_w_ammo is Dictionary:
			for k in saved_w_ammo.keys():
				var wid := String(k)
				if WeaponCatalog.has_weapon(wid):
					GameState.weapon_ammo[wid] = maxi(0, int(saved_w_ammo[k]))
		var saved_w_res = config.get_value("armory", "weapon_reserve_ammo", {})
		if saved_w_res is Dictionary:
			for k in saved_w_res.keys():
				var wid := String(k)
				if WeaponCatalog.has_weapon(wid):
					GameState.weapon_reserve_ammo[wid] = maxi(0, int(saved_w_res[k]))
		GameState.clamp_all_weapons_ammo_to_capacity()

		GameState.currency_changed.emit(GameState.currency)
		GameState.ammo_changed.emit()
		GameState.shop_inventory_changed.emit()
		GameState.loadout_changed.emit()
		GameState.floor_unlocked.emit(GameState.unlocked_floors)

	if is_instance_valid(StageManager):
		StageManager.max_unlocked_stage = max_stage
		StageManager.max_unlocked_level = max_floor
		StageManager.current_level_id = cur_level
		StageManager.current_stage_id = 0
		StageManager.run_elapsed_seconds = 0.0
		StageManager.level_unlocked.emit(StageManager.max_unlocked_level)
		StageManager.stage_unlocked.emit(StageManager.max_unlocked_stage)

	if is_instance_valid(AchievementManager):
		AchievementManager.sync_from_current_slot()

	return true


func delete_slot(slot_idx: int) -> bool:
	if slot_idx < 1 or slot_idx > MAX_SLOTS:
		return false

	var filename := "save_slot_%d.cfg" % slot_idx
	var dir := DirAccess.open("user://")
	if dir and dir.file_exists(filename):
		dir.remove(filename)

	if active_slot == slot_idx:
		active_slot = -1
		if is_instance_valid(GameState):
			GameState.reset_state(false)
			GameState.difficulty_locked = false
		if is_instance_valid(LobbyProgressState):
			LobbyProgressState.reset_progress()
		if is_instance_valid(StageManager):
			StageManager.max_unlocked_level = 1
			StageManager.max_unlocked_stage = 1

	save_slots_changed.emit()
	return true


func save_slot(slot_idx: int) -> void:
	if slot_idx < 1 or slot_idx > MAX_SLOTS:
		return
	if slot_idx == active_slot:
		_slot_dirty = false
		if _slot_save_timer:
			_slot_save_timer.stop()
	var config := ConfigFile.new()
	if is_instance_valid(StageManager):
		config.set_value("progression", "max_unlocked_stage", StageManager.max_unlocked_stage)
		config.set_value("progression", "max_unlocked_level", StageManager.max_unlocked_level)
		config.set_value("progression", "current_level_id", StageManager.current_level_id)
	if is_instance_valid(GameState):
		config.set_value("progression", "current_floor", GameState.current_floor)
		config.set_value("progression", "unlocked_floors", GameState.unlocked_floors)
		config.set_value("progression", "difficulty", GameState.difficulty)
		config.set_value("story", "prologue_completed", GameState.prologue_completed)
		config.set_value("story", "first_stage_run_done", GameState.first_stage_run_done)
		config.set_value("story", "shelly_introduced", GameState.shelly_introduced)
		config.set_value("story", "first_run_outcome", GameState.first_run_outcome)
		config.set_value("economy", "currency", GameState.currency)
		config.set_value("upgrades", "levels", GameState.upgrade_levels)
		config.set_value("shop", "gear", GameState.shop_gear)
		config.set_value("armory", "owned_weapons", GameState.owned_weapons)
		config.set_value("armory", "primary_weapon", GameState.equipped_primary_weapon)
		config.set_value("armory", "secondary_weapon", GameState.equipped_secondary_weapon)
		config.set_value("armory", "equipped_gear", GameState.equipped_gear)
		config.set_value("armory", "weapon_ammo", GameState.weapon_ammo)
		config.set_value("armory", "weapon_reserve_ammo", GameState.weapon_reserve_ammo)
	if is_instance_valid(LobbyProgressState):
		config.set_value("story", "lobby_progress", LobbyProgressState.to_save_dict())

	config.set_value("meta", "last_saved", Time.get_datetime_string_from_system(false, true))
	config.save(get_slot_path(slot_idx))


func save_game() -> void:
	save_settings()
	if active_slot >= 1 and active_slot <= MAX_SLOTS:
		save_slot(active_slot)


func load_game() -> void:
	load_settings()
	if active_slot >= 1 and active_slot <= MAX_SLOTS and slot_exists(active_slot):
		load_slot(active_slot)
