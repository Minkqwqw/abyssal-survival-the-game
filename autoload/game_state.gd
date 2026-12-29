# Global Game State
extends Node

signal currency_changed(new_currency: int)
signal upgrade_purchased(upgrade_id: String, new_level: int)
signal shop_inventory_changed
signal loadout_changed
signal ammo_changed
signal floor_unlocked(new_max_floor: int)
signal difficulty_changed(new_difficulty: int)

enum Difficulty { NORMAL, HARD, NIGHTMARE }

const DIFFICULTY_META: Dictionary = {
	Difficulty.NORMAL: {
		"name": "NORMAL",
		"hp": 1.0,
		"damage": 1.0,
		"speed": 1.0,
		"short_desc": "Seimbang • Status Musuh Standar",
		"desc": "Mode standar untuk menjelajahi palung abisal. Darah, damage, dan kecepatan musuh serta boss berada di tingkat normal. Cocok untuk pemula maupun eksplorasi santai.",
	},
	Difficulty.HARD: {
		"name": "HARD",
		"hp": 1.5,
		"damage": 1.5,
		"speed": 1.15,
		"short_desc": "Menantang • HP & DMG x1.5 • Speed x1.15",
		"desc": "Tantangan lebih berat bagi penyelam berpengalaman. Musuh dan boss memiliki darah lebih tebal (1.5x), damage lebih sakit (1.5x), serta gerakan lebih cepat (1.15x).",
	},
	Difficulty.NIGHTMARE: {
		"name": "NIGHTMARE",
		"hp": 2.0,
		"damage": 2.0,
		"speed": 1.3,
		"short_desc": "Ekstrem • HP & DMG x2.0 • Speed x1.3",
		"desc": "Mode bertahan hidup ekstrem di kedalaman hadal. Musuh dan boss sangat agresif dengan 2x darah, 2x damage, dan kecepatan gerak 1.3x lebih tinggi.",
	},
}

# Kenaikan HP musuh & boss per lantai: Lantai 1 = 1.0x, Lantai 2 = 1.35x, Lantai 3 = 1.70x, dst.
const FLOOR_HP_SCALE_PER_FLOOR: float = 0.35

# Supply pemulihan HP setiap menyelesaikan Stage 1 & 2 (peluru TIDAK di-reset / ditambah gratis)
const STAGE_CLEAR_HEAL_HP: int = 2
# Scaling drop Pearls kroco per lantai (Lantai 1 = 1.0x, Lantai 2 = 1.35x, ..., Lantai 5 = 2.40x)
const FLOOR_PEARL_SCALE_PER_FLOOR: float = 0.35

# Menyimpan HP player antar-stage
var player_current_health: int = -1
var current_floor: int = 1
var unlocked_floors: int = 1
var currency: int = 0
var difficulty: int = Difficulty.NORMAL
var default_difficulty: int = Difficulty.NORMAL
var difficulty_locked: bool = false
var prologue_completed: bool = false
var first_stage_run_done: bool = false
var shelly_introduced: bool = false
var first_run_outcome: String = ""  # "", "win", "lose"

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

# Alat / item pasif permanen dari Battle Shop (0 = belum dibeli, 1 = dimiliki; efek pasif tetap tanpa upgrade)
var shop_gear: Dictionary = {
	"ammo_belt": 0,
	"quick_loader": 0,
	"abyssal_amp": 0,
	"dive_suit": 0,
	"deep_lantern": 0,
	"abyssal_flippers": 0,
	"cryo_core": 0,
	"sonar_magnet": 0,
	"bubble_shield": 0,
	"anchor_boots": 0,
	"hazmat_coating": 0,
	"precision_lens": 0,
	"harpoon_tips": 0,
	"gyro_stabilizer": 0,
	"vampiric_barnacle": 0,
	"shockwave_fins": 0,
	"adrenaline_ink": 0,
	"scavenger_pack": 0,
}
# Gear yang sedang dipasang/aktif (maksimal 2 slot, diatur player di Profile & Inventory)
const MAX_EQUIPPED_GEAR: int = 2
const VAMPIRIC_KILLS_NEEDED: int = 25
var equipped_gear: Array[String] = []
var vampiric_kill_counter: int = 0

# Statistik hasil run untuk Level Win Pop-Up (reset tiap mulai Level baru)
var run_pearls_earned: int = 0
var run_enemies_killed: int = 0
var run_bosses_killed: int = 0
var run_damage_taken: int = 0

var _crosshair_texture: ImageTexture = null

# Runtime combat state per senjata (persists across Q weapon swaps & stages within a level)
var weapon_ammo: Dictionary = {}
var weapon_reserve_ammo: Dictionary = {}
var weapon_fire_cooldowns: Dictionary = {}
var laser_heat: float = 0.0
var laser_overheated: bool = false
var laser_overheat_timer: float = 0.0
var laser_overheat_duration: float = 5.5
var laser_is_charging: bool = false
var bubble_shield_cd_remaining: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_crosshair_cursor()


func _process(delta: float) -> void:
	if get_tree() and get_tree().paused:
		return
	if not weapon_fire_cooldowns.is_empty():
		for wid_key in weapon_fire_cooldowns.keys():
			var rem := float(weapon_fire_cooldowns[wid_key])
			if rem > 0.0:
				weapon_fire_cooldowns[wid_key] = maxf(0.0, rem - delta)
	if laser_overheated:
		laser_overheat_timer = maxf(0.0, laser_overheat_timer - delta)
		laser_heat = (laser_overheat_timer / maxf(0.1, laser_overheat_duration)) * 100.0
		if laser_overheat_timer <= 0.0:
			laser_overheated = false
			laser_heat = 0.0
	elif not laser_is_charging and laser_heat > 0.0:
		var cool_rate := float(WeaponCatalog.get_weapon("biolume_laser").get("laser_cool_rate", 20.0)) * get_laser_cool_multiplier()
		laser_heat = maxf(0.0, laser_heat - cool_rate * delta)
	if bubble_shield_cd_remaining > 0.0:
		bubble_shield_cd_remaining = maxf(0.0, bubble_shield_cd_remaining - delta)


func set_weapon_fire_cooldown(weapon_id: String, sec: float) -> void:
	weapon_fire_cooldowns[weapon_id] = maxf(0.0, sec)


func get_weapon_fire_cooldown(weapon_id: String) -> float:
	return maxf(0.0, float(weapon_fire_cooldowns.get(weapon_id, 0.0)))


func reset_laser_state() -> void:
	laser_heat = 0.0
	laser_overheated = false
	laser_overheat_timer = 0.0
	laser_is_charging = false


## Reset status tempur sementara (laser overheat, kill counter, & isi mag Pistol ∞) TANPA mereset peluru senjata lain
func reset_combat_transients() -> void:
	reset_laser_state()
	weapon_fire_cooldowns.clear()
	vampiric_kill_counter = 0
	bubble_shield_cd_remaining = 0.0
	for wid_key in owned_weapons.keys():
		var wid := String(wid_key)
		if owns_weapon(wid) and has_unlimited_reserve(wid):
			var eff_mag := get_effective_mag_size(wid)
			if eff_mag > 0:
				weapon_ammo[wid] = eff_mag


func reset_weapon_combat_state() -> void:
	reset_combat_transients()


func clamp_all_weapons_ammo_to_capacity() -> void:
	for w in WeaponCatalog.WEAPONS:
		var wid := String(w["id"])
		var eff_mag := get_effective_mag_size(wid)
		if eff_mag <= 0:
			continue
		if has_unlimited_reserve(wid):
			var cur_pistol_mag := int(weapon_ammo.get(wid, eff_mag))
			if not (is_instance_valid(StageManager) and StageManager.is_in_gameplay()):
				weapon_ammo[wid] = eff_mag
			else:
				weapon_ammo[wid] = clampi(cur_pistol_mag, 0, eff_mag)
			continue

		var eff_max := get_effective_max_ammo(wid)
		var max_res := get_weapon_max_reserve(wid)
		var cur_mag := maxi(0, int(weapon_ammo.get(wid, 0)))
		var cur_res := maxi(0, int(weapon_reserve_ammo.get(wid, 0)))
		var total := clampi(cur_mag + cur_res, 0, eff_max)
		var new_mag := mini(cur_mag, mini(eff_mag, total))
		var new_res := clampi(total - new_mag, 0, max_res)
		weapon_ammo[wid] = new_mag
		weapon_reserve_ammo[wid] = new_res


func shake_camera(intensity: float, duration: float = 0.2) -> void:
	if get_tree() == null:
		return
	var p := get_tree().get_first_node_in_group("player")
	if p and is_instance_valid(p) and p.has_method("shake_camera"):
		p.shake_camera(intensity, duration)


func has_unlimited_reserve(weapon_id: String) -> bool:
	var w := WeaponCatalog.get_weapon(weapon_id)
	return int(w.get("max_ammo", -1)) < 0


func get_effective_mag_size(weapon_id: String, override_level: int = -1) -> int:
	var lvl := maxi(1, override_level if override_level > 0 else get_weapon_level(weapon_id))
	var eff := WeaponCatalog.get_weapon_effective_stats(weapon_id, lvl)
	var base_mag := int(eff.get("mag_size", 0))
	if base_mag <= 0:
		return 0
	return maxi(1, roundi(float(base_mag) * get_ammo_capacity_multiplier()))


func get_effective_max_ammo(weapon_id: String, override_level: int = -1) -> int:
	var lvl := maxi(1, override_level if override_level > 0 else get_weapon_level(weapon_id))
	var eff := WeaponCatalog.get_weapon_effective_stats(weapon_id, lvl)
	var base_max := int(eff.get("max_ammo", -1))
	if base_max < 0:
		return -1
	var eff_mag := get_effective_mag_size(weapon_id, lvl)
	return maxi(eff_mag, roundi(float(base_max) * get_ammo_capacity_multiplier()))


func get_weapon_max_reserve(weapon_id: String, override_level: int = -1) -> int:
	var max_total := get_effective_max_ammo(weapon_id, override_level)
	if max_total < 0:
		return -1
	var mag := get_effective_mag_size(weapon_id, override_level)
	if mag <= 0:
		return 0
	return maxi(0, max_total - mag)


func get_weapon_ammo(weapon_id: String) -> int:
	var mag := get_effective_mag_size(weapon_id)
	if mag <= 0:
		return 0
	if not weapon_ammo.has(weapon_id):
		# Pistol (peluru ∞) mulai dengan magasin penuh; senjata lain wajib beli peluru dulu (mulai dari 0)
		weapon_ammo[weapon_id] = mag if has_unlimited_reserve(weapon_id) else 0
	return clampi(int(weapon_ammo[weapon_id]), 0, mag)


func set_weapon_ammo(weapon_id: String, amount: int) -> void:
	var mag := get_effective_mag_size(weapon_id)
	if mag <= 0:
		return
	weapon_ammo[weapon_id] = clampi(amount, 0, mag)


func get_weapon_reserve_ammo(weapon_id: String) -> int:
	var max_res := get_weapon_max_reserve(weapon_id)
	if max_res < 0:
		return -1
	if not weapon_reserve_ammo.has(weapon_id):
		# Senjata berpeluru terbatas mulai dengan 0 cadangan sampai dibeli di Battle Shop
		weapon_reserve_ammo[weapon_id] = 0
	return clampi(int(weapon_reserve_ammo[weapon_id]), 0, max_res)


func set_weapon_reserve_ammo(weapon_id: String, amount: int) -> void:
	var max_res := get_weapon_max_reserve(weapon_id)
	if max_res < 0:
		return
	weapon_reserve_ammo[weapon_id] = clampi(amount, 0, max_res)


func get_weapon_total_ammo(weapon_id: String) -> int:
	if has_unlimited_reserve(weapon_id):
		return -1
	var w := WeaponCatalog.get_weapon(weapon_id)
	if bool(w.get("is_laser", false)):
		return 0
	return get_weapon_ammo(weapon_id) + get_weapon_reserve_ammo(weapon_id)


func get_ammo_refill_cost(weapon_id: String) -> int:
	if not owns_weapon(weapon_id) or not WeaponCatalog.requires_ammo_purchase(weapon_id):
		return 0
	var w := WeaponCatalog.get_weapon(weapon_id)
	var pack_amount := int(w.get("ammo_pack_amount", 0))
	var pack_cost := int(w.get("ammo_pack_cost", 0))
	if pack_amount <= 0 or pack_cost <= 0:
		return 0
	var max_cap := get_effective_max_ammo(weapon_id)
	var current_total := get_weapon_total_ammo(weapon_id)
	var room_left := max_cap - current_total
	if room_left <= 0:
		return 0
	var actual_gain := mini(pack_amount, room_left)
	if actual_gain >= pack_amount:
		return pack_cost
	return maxi(1, ceili(float(pack_cost) * float(actual_gain) / float(pack_amount)))


func buy_weapon_ammo(weapon_id: String) -> int:
	if not owns_weapon(weapon_id) or not WeaponCatalog.requires_ammo_purchase(weapon_id):
		return 0
	var w := WeaponCatalog.get_weapon(weapon_id)
	var pack_amount := int(w.get("ammo_pack_amount", 0))
	var cost := get_ammo_refill_cost(weapon_id)
	if pack_amount <= 0 or cost <= 0:
		return 0

	var eff_mag := get_effective_mag_size(weapon_id)
	var eff_max := get_effective_max_ammo(weapon_id)
	var max_res := get_weapon_max_reserve(weapon_id)
	var cur_total := get_weapon_total_ammo(weapon_id)
	if eff_max <= 0 or cur_total >= eff_max:
		return 0
	if not spend_currency(cost):
		return 0

	var new_total := mini(eff_max, cur_total + pack_amount)
	var added := maxi(0, new_total - cur_total)
	# Isi magasin terlebih dahulu agar langsung siap tembak saat masuk stage, sisanya masuk cadangan
	var new_mag := mini(eff_mag, new_total)
	var new_res := clampi(new_total - new_mag, 0, max_res)
	weapon_ammo[weapon_id] = new_mag
	weapon_reserve_ammo[weapon_id] = new_res

	ammo_changed.emit()
	shop_inventory_changed.emit()
	if is_instance_valid(SfxManager):
		SfxManager.play("supply_refill", -9.0, 0.98, 1.05)
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	return added


func add_laser_heat(amount: float, overheat_duration: float = 5.5) -> bool:
	if laser_overheated or amount <= 0.0:
		return laser_overheated
	laser_heat = minf(100.0, laser_heat + amount)
	if laser_heat >= 100.0:
		laser_overheated = true
		laser_overheat_duration = maxf(4.0, overheat_duration * get_laser_overheat_multiplier())
		laser_overheat_timer = laser_overheat_duration
		laser_is_charging = false
		if is_instance_valid(SfxManager):
			SfxManager.play("laser_overheat", -8.0, 0.96, 1.04)
		return true
	return false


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


# ============================================================
# ECONOMY
# ============================================================

func reset_run_stats() -> void:
	run_pearls_earned = 0
	run_enemies_killed = 0
	run_bosses_killed = 0
	run_damage_taken = 0


func add_currency(amount: int) -> void:
	if amount <= 0:
		return
	currency += amount
	if is_instance_valid(StageManager) and StageManager.is_in_gameplay():
		run_pearls_earned += amount
	currency_changed.emit(currency)
	if is_instance_valid(SfxManager):
		SfxManager.play("pearl_collect", -15.0, 0.95, 1.12, 140)
	if is_instance_valid(AchievementManager):
		AchievementManager.on_pearls_earned(amount)
	if is_instance_valid(SaveManager):
		if SaveManager.has_method("request_deferred_save"):
			SaveManager.request_deferred_save()
		else:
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
	if WeaponCatalog.requires_ammo_purchase(weapon_id):
		var max_total := get_effective_max_ammo(weapon_id)
		var eff_mag := get_effective_mag_size(weapon_id)
		var starter_total := maxi(0, roundi(float(max_total) * 0.5))
		var mag_fill := mini(eff_mag, starter_total)
		var res_fill := clampi(starter_total - mag_fill, 0, get_weapon_max_reserve(weapon_id))
		weapon_ammo[weapon_id] = mag_fill
		weapon_reserve_ammo[weapon_id] = res_fill
		ammo_changed.emit()
	# Jika slot sekunder masih kosong, otomatis pasang di slot sekunder agar mudah dipakai
	if equipped_secondary_weapon.is_empty() and equipped_primary_weapon != weapon_id:
		equipped_secondary_weapon = weapon_id
	shop_inventory_changed.emit()
	loadout_changed.emit()
	if is_instance_valid(SfxManager):
		SfxManager.play("buy_weapon", -8.0, 0.98, 1.03)
	if is_instance_valid(AchievementManager):
		AchievementManager.on_weapon_purchased(owned_weapons.size())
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
	clamp_all_weapons_ammo_to_capacity()
	upgrade_purchased.emit("weapon:" + weapon_id, lvl + 1)
	ammo_changed.emit()
	shop_inventory_changed.emit()
	loadout_changed.emit()
	if is_instance_valid(SfxManager):
		SfxManager.play("upgrade_max" if lvl + 1 >= WeaponCatalog.WEAPON_MAX_LEVEL else "upgrade_weapon", -8.0, 0.99, 1.02)
	if is_instance_valid(AchievementManager):
		AchievementManager.on_weapon_upgraded(lvl + 1)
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
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_equip", -10.5, 0.97, 1.05, 60)
	loadout_changed.emit()
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	return true


func equip_secondary_weapon(weapon_id: String) -> bool:
	if weapon_id.is_empty():
		equipped_secondary_weapon = ""
		if active_weapon_slot == 1:
			active_weapon_slot = 0
		if is_instance_valid(SfxManager):
			SfxManager.play("ui_close", -12.0, 0.95, 1.03, 60)
		loadout_changed.emit()
		if is_instance_valid(SaveManager):
			SaveManager.save_game()
		return true
	if not owns_weapon(weapon_id):
		return false
	if equipped_primary_weapon == weapon_id:
		return false
	equipped_secondary_weapon = weapon_id
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_equip", -10.5, 0.97, 1.05, 60)
	loadout_changed.emit()
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	return true


func swap_active_weapon() -> bool:
	if equipped_secondary_weapon.is_empty() or not owns_weapon(equipped_secondary_weapon):
		return false
	active_weapon_slot = 1 if active_weapon_slot == 0 else 0
	if is_instance_valid(SfxManager):
		SfxManager.play("weapon_swap", -11.0, 0.96, 1.06)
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
	if is_instance_valid(SfxManager):
		SfxManager.play("upgrade_max" if current_lvl + 1 >= max_level else "upgrade_char", -8.0, 0.99, 1.02)
	if is_instance_valid(AchievementManager):
		AchievementManager.on_diver_upgrade_purchased(current_lvl + 1, max_level)
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	return true


# ============================================================
# BATTLE GEAR (PASSIVE ITEMS: BUY ONCE IN SHOP -> EQUIP IN PROFILE)
# ============================================================

func owns_gear(gear_id: String) -> bool:
	return int(shop_gear.get(gear_id, 0)) >= 1


func is_gear_equipped(gear_id: String) -> bool:
	return owns_gear(gear_id) and equipped_gear.has(gear_id)


func can_equip_more_gear() -> bool:
	return equipped_gear.size() < MAX_EQUIPPED_GEAR


func buy_gear(gear_id: String, cost: int, _max_level: int = 1) -> bool:
	if owns_gear(gear_id):
		return false
	if not spend_currency(cost):
		return false
	shop_gear[gear_id] = 1
	if not equipped_gear.has(gear_id) and equipped_gear.size() < MAX_EQUIPPED_GEAR:
		equipped_gear.append(gear_id)
	clamp_all_weapons_ammo_to_capacity()
	ammo_changed.emit()
	shop_inventory_changed.emit()
	loadout_changed.emit()
	if is_instance_valid(SfxManager):
		SfxManager.play("buy_gear", -8.0, 0.98, 1.03)
	if is_instance_valid(AchievementManager):
		var owned_g := 0
		for gv in shop_gear.values():
			if int(gv) >= 1:
				owned_g += 1
		AchievementManager.on_gear_purchased(owned_g)
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	return true


func toggle_gear_equipped(gear_id: String) -> bool:
	if not owns_gear(gear_id):
		return false
	if equipped_gear.has(gear_id):
		equipped_gear.erase(gear_id)
		if is_instance_valid(SfxManager):
			SfxManager.play("ui_close", -12.0, 0.95, 1.03, 60)
	else:
		if equipped_gear.size() >= MAX_EQUIPPED_GEAR:
			if is_instance_valid(SfxManager):
				SfxManager.play("ui_error", -11.0, 0.96, 1.04, 120)
			return false
		equipped_gear.append(gear_id)
		if is_instance_valid(SfxManager):
			SfxManager.play("ui_equip", -10.5, 0.98, 1.06, 60)
	clamp_all_weapons_ammo_to_capacity()
	ammo_changed.emit()
	loadout_changed.emit()
	shop_inventory_changed.emit()
	if is_instance_valid(SaveManager):
		SaveManager.save_game()
	return equipped_gear.has(gear_id)


# ============================================================
# CALCULATED STAT BONUSES
# ============================================================

func get_max_health_bonus() -> int:
	return get_upgrade_level("max_health") + (1 if is_gear_equipped("dive_suit") else 0)


func is_player_critical_hp() -> bool:
	if player_current_health <= 0:
		return false
	var eff_max_hp := maxi(1, 5 + get_max_health_bonus())
	return player_current_health <= 1 or (float(player_current_health) / float(eff_max_hp)) <= 0.30


func get_dash_cooldown_multiplier() -> float:
	var upg_lvl := get_upgrade_level("dash_cooldown")
	var swift_bonus := 0.08 if is_gear_equipped("cryo_core") else 0.0
	return maxf(0.35, 1.0 - (upg_lvl * 0.12) - swift_bonus)


func get_fire_rate_multiplier() -> float:
	# Tidak ada item atau upgrade yang mempengaruhi fire rate senjata
	return 1.0


func get_ammo_capacity_multiplier() -> float:
	return 1.0 + (0.12 if is_gear_equipped("ammo_belt") else 0.0)


func get_reload_time_multiplier() -> float:
	return 0.90 if is_gear_equipped("quick_loader") else 1.0


func get_laser_overheat_multiplier() -> float:
	return 0.90 if is_gear_equipped("quick_loader") else 1.0


func get_vision_radius_bonus() -> float:
	return 120.0 if is_gear_equipped("deep_lantern") else 0.0


func get_laser_cool_multiplier() -> float:
	return 1.0 + (0.12 if is_gear_equipped("cryo_core") else 0.0)


func get_move_speed_bonus() -> float:
	var bonus := float(get_upgrade_level("move_speed")) * 20.0
	if is_gear_equipped("abyssal_flippers"):
		bonus += 15.0
	if is_gear_equipped("adrenaline_ink") and is_player_critical_hp():
		bonus += 15.0
	return bonus


func get_attack_damage_multiplier() -> float:
	var mult := 1.0 + float(get_upgrade_level("attack_damage")) * 0.12
	if is_gear_equipped("abyssal_amp"):
		mult += 0.06
	if is_gear_equipped("adrenaline_ink") and is_player_critical_hp():
		mult += 0.08
	return mult


func apply_damage_upgrade(base_damage: int) -> int:
	return maxi(1, roundi(float(base_damage) * get_attack_damage_multiplier()))


func get_attack_damage_bonus() -> int:
	return roundi((get_attack_damage_multiplier() - 1.0) * 100.0)


func get_bullet_speed_bonus() -> float:
	return float(get_upgrade_level("bullet_speed")) * 120.0 + (40.0 if is_gear_equipped("harpoon_tips") else 0.0)


func get_pearl_bonus_multiplier() -> float:
	return 1.0 + float(get_upgrade_level("pearl_greed")) * 0.20 + (0.12 if is_gear_equipped("sonar_magnet") else 0.0)


func get_hit_immunity_bonus() -> float:
	return 0.12 if is_gear_equipped("dive_suit") else 0.0


func get_whirlpool_pull_multiplier() -> float:
	return 0.75 if is_gear_equipped("anchor_boots") else 1.0


func get_backpedal_speed_bonus() -> float:
	return 0.08 if is_gear_equipped("anchor_boots") else 0.0


func get_hazard_tick_interval_multiplier() -> float:
	return 1.25 if is_gear_equipped("hazmat_coating") else 1.0


func roll_crit_damage(base_damage: int) -> Dictionary:
	if is_gear_equipped("precision_lens") and randf() < 0.18:
		if is_instance_valid(AchievementManager):
			AchievementManager.on_crit_hit()
		return {
			"damage": maxi(base_damage + 1, roundi(float(base_damage) * 1.45)),
			"is_crit": true,
		}
	return {
		"damage": base_damage,
		"is_crit": false,
	}


func get_bonus_pierce() -> int:
	return 1 if is_gear_equipped("harpoon_tips") else 0


func get_spread_multiplier() -> float:
	return 0.85 if is_gear_equipped("gyro_stabilizer") else 1.0


func get_laser_charge_move_bonus() -> float:
	return 0.06 if is_gear_equipped("gyro_stabilizer") else 0.0


func get_stage_clear_heal_bonus() -> int:
	return 1 if is_gear_equipped("scavenger_pack") else 0


func on_enemy_killed() -> void:
	run_enemies_killed += 1
	if not is_gear_equipped("vampiric_barnacle"):
		return
	vampiric_kill_counter += 1
	if vampiric_kill_counter < VAMPIRIC_KILLS_NEEDED:
		return
	vampiric_kill_counter = 0
	if get_tree() == null:
		return
	var p := get_tree().get_first_node_in_group("player")
	if p and is_instance_valid(p) and p.has_method("heal"):
		var healed: int = p.heal(1)
		if healed > 0 and p is Node2D:
			DamageNumber.spawn_heal(p as Node2D, healed)


# ============================================================
# DIFFICULTY & SCALING
# ============================================================

func apply_slot_difficulty(diff: int) -> void:
	var target_diff := clampi(diff, Difficulty.NORMAL, Difficulty.NIGHTMARE)
	difficulty = target_diff
	default_difficulty = target_diff
	difficulty_locked = true
	difficulty_changed.emit(difficulty)


func set_difficulty(diff: int, persist: bool = false) -> void:
	if difficulty_locked:
		push_warning("Difficulty terkunci untuk save file ini! Buat save file baru untuk mengganti difficulty.")
		return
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
	return "Enemy HP x%s  |  DMG x%s  |  Speed x%s" % [
		str(m["hp"]), str(m["damage"]), str(m["speed"])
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
	return maxi(1, base)


func get_floor_pearl_multiplier(floor_num: int = -1) -> float:
	var active_floor := floor_num if floor_num >= 1 else get_active_floor()
	return 1.0 + float(maxi(1, active_floor) - 1) * FLOOR_PEARL_SCALE_PER_FLOOR


func scale_currency(base: int) -> int:
	if base <= 0:
		return 0
	return maxi(1, roundi(base * get_pearl_bonus_multiplier()))


func scale_enemy_currency(base: int) -> int:
	if base <= 0:
		return 0
	return maxi(1, roundi(float(base) * get_floor_pearl_multiplier() * get_pearl_bonus_multiplier()))


func unlock_floor(floor_num: int) -> void:
	if floor_num > unlocked_floors:
		unlocked_floors = floor_num
		floor_unlocked.emit(unlocked_floors)
		if is_instance_valid(SaveManager):
			SaveManager.save_game()


func is_shop_unlocked() -> bool:
	if is_instance_valid(SaveManager) and SaveManager.active_slot < 1:
		return true
	return shelly_introduced


func mark_first_stage_run_done(outcome: String) -> void:
	if first_stage_run_done:
		return
	first_stage_run_done = true
	first_run_outcome = outcome
	if is_instance_valid(SaveManager):
		SaveManager.save_game()


func reset_state(save_after: bool = true) -> void:
	player_current_health = -1
	current_floor = 1
	unlocked_floors = 1
	currency = 0
	prologue_completed = false
	first_stage_run_done = false
	shelly_introduced = false
	first_run_outcome = ""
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
		"ammo_belt": 0,
		"quick_loader": 0,
		"abyssal_amp": 0,
		"dive_suit": 0,
		"deep_lantern": 0,
		"abyssal_flippers": 0,
		"cryo_core": 0,
		"sonar_magnet": 0,
		"bubble_shield": 0,
		"anchor_boots": 0,
		"hazmat_coating": 0,
		"precision_lens": 0,
		"harpoon_tips": 0,
		"gyro_stabilizer": 0,
		"vampiric_barnacle": 0,
		"shockwave_fins": 0,
		"adrenaline_ink": 0,
		"scavenger_pack": 0,
	}
	equipped_gear = []
	vampiric_kill_counter = 0
	weapon_ammo.clear()
	weapon_reserve_ammo.clear()
	weapon_fire_cooldowns.clear()
	reset_run_stats()
	reset_combat_transients()
	ammo_changed.emit()
	currency_changed.emit(currency)
	shop_inventory_changed.emit()
	loadout_changed.emit()
	floor_unlocked.emit(unlocked_floors)
	if save_after and is_instance_valid(SaveManager):
		SaveManager.save_game()
