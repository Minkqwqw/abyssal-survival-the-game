class_name WeaponCatalog
extends RefCounted

# ============================================================
# ABYSSAL SURVIVAL — OPUS OCEAN ARMORY & BATTLE GEAR CATALOG
# ============================================================

const CATEGORY_ORDER: Array[String] = [
	"pistol",
	"smg",
	"shotgun",
	"sniper",
	"bazooka",
	"lasergun",
]

const CATEGORY_META: Dictionary = {
	"pistol": {
		"name": "Pistol",
		"subtitle": "Sidearm satu tangan dengan semburan Water-Ink Plasma",
		"accent": Color(0.35, 0.92, 1.0, 1.0),
	},
	"smg": {
		"name": "SMG",
		"subtitle": "Micro bullpup bio-elektrik dengan fire rate sangat tinggi",
		"accent": Color(0.84, 0.45, 1.0, 1.0),
	},
	"shotgun": {
		"name": "Shotgun",
		"subtitle": "Pump-action berat penembak pecahan bulu babi & cangkang",
		"accent": Color(1.0, 0.68, 0.34, 1.0),
	},
	"sniper": {
		"name": "Sniper",
		"subtitle": "Cyber-railgun jarak jauh penembus berlapis berkecepatan tinggi",
		"accent": Color(0.32, 0.85, 1.0, 1.0),
	},
	"bazooka": {
		"name": "Bazooka",
		"subtitle": "Peluncur bahu penembak Shark-Fin Torpedo berledakan besar",
		"accent": Color(1.0, 0.50, 0.22, 1.0),
	},
	"lasergun": {
		"name": "Laser",
		"subtitle": "Meriam sinar foton bioluminesen instan penembus musuh",
		"accent": Color(0.45, 1.0, 0.38, 1.0),
	},
}

const WEAPON_MAX_LEVEL: int = 5

const WEAPONS: Array[Dictionary] = [
	# ---- 01. PISTOL ----
	{
		"id": "ink_carbine",
		"category": "pistol",
		"name": "Abyssal Nautilus Pistol",
		"icon_sheet": "res://player/weapons/sprites/pistol_nautilus_sheet.png",
		"icon_region": Rect2(0, 0, 256, 128),
		"desc": "Water-Ink Plasma • Mag 7 • Peluru ∞",
		"cost": 0,
		"starter": true,
		"mag_size": 7,
		"max_ammo": -1,
		"reload_time": 1.15,
		"damage": 18,
		"fire_rate": 0.34,
		"bullet_speed": 880.0,
		"pellets": 1,
		"burst_count": 1,
		"burst_delay": 0.0,
		"spread_deg": 2.0,
		"pierce": 0,
		"splash_radius": 0.0,
		"lifetime": 2.0,
		"bullet_scale": 0.42,
		"weapon_color": Color(0.55, 0.94, 1.0, 1.0),
		"bullet_color": Color(0.35, 0.92, 1.0, 1.0),
		"upgrade_base_cost": 44,
		"upgrade_dmg_per_lv": 4,
		"close_range": 0.0,
		"close_damage_mult": 1.0,
		"falloff_start": 260.0,
		"falloff_end": 760.0,
		"min_damage_mult": 0.82,
	},

	# ---- 02. SMG ----
	{
		"id": "abyss_vortex_smg",
		"category": "smg",
		"name": "Abyssal Jellyfish Shock SMG",
		"icon_sheet": "res://player/weapons/sprites/smg_jellyfish_sheet.png",
		"icon_region": Rect2(0, 0, 256, 128),
		"desc": "Rapid Bio-Electric • Mag 30–45 • Maks 240–270",
		"cost": 140,
		"starter": false,
		"mag_size": 30,
		"mag_levels": [30, 34, 38, 41, 45],
		"max_ammo": 240,
		"max_ammo_levels": [240, 248, 255, 262, 270],
		"ammo_pack_amount": 30,
		"ammo_pack_cost": 8,
		"ammo_pack_name": "Amunisi SMG (+30 Peluru)",
		"reload_time": 1.55,
		"damage": 15,
		"fire_rate": 0.14,
		"bullet_speed": 980.0,
		"pellets": 1,
		"burst_count": 1,
		"burst_delay": 0.0,
		"spread_deg": 6.5,
		"pierce": 0,
		"splash_radius": 0.0,
		"lifetime": 1.6,
		"bullet_scale": 0.40,
		"weapon_color": Color(0.84, 0.48, 1.0, 1.0),
		"bullet_color": Color(0.88, 0.42, 1.0, 1.0),
		"upgrade_base_cost": 60,
		"upgrade_dmg_per_lv": 5,
		"close_range": 0.0,
		"close_damage_mult": 1.0,
		"falloff_start": 220.0,
		"falloff_end": 680.0,
		"min_damage_mult": 0.78,
	},

	# ---- 03. SHOTGUN ----
	{
		"id": "barnacle_flak",
		"category": "shotgun",
		"name": "Abyssal Crustacean Flak Shotgun",
		"icon_sheet": "res://player/weapons/sprites/shotgun_crustacean_sheet.png",
		"icon_region": Rect2(0, 0, 256, 128),
		"desc": "6x Sea-Urchin Flak • Mag 8–12 • Maks 32–48",
		"cost": 190,
		"starter": false,
		"mag_size": 8,
		"mag_levels": [8, 9, 10, 11, 12],
		"max_ammo": 32,
		"max_ammo_levels": [32, 36, 40, 44, 48],
		"ammo_pack_amount": 8,
		"ammo_pack_cost": 11,
		"ammo_pack_name": "Amunisi Shotgun (+8 Peluru)",
		"reload_time": 1.85,
		"damage": 14,
		"fire_rate": 0.78,
		"bullet_speed": 720.0,
		"pellets": 6,
		"burst_count": 1,
		"burst_delay": 0.0,
		"spread_deg": 28.0,
		"pierce": 0,
		"splash_radius": 0.0,
		"lifetime": 0.85,
		"bullet_scale": 0.34,
		"weapon_color": Color(1.0, 0.68, 0.34, 1.0),
		"bullet_color": Color(0.45, 0.94, 1.0, 1.0),
		"upgrade_base_cost": 68,
		"upgrade_dmg_per_lv": 4,
		"close_range": 140.0,
		"close_damage_mult": 1.15,
		"falloff_start": 240.0,
		"falloff_end": 580.0,
		"min_damage_mult": 0.75,
	},

	# ---- 04. SNIPER ----
	{
		"id": "marlin_railgun",
		"category": "sniper",
		"name": "Cyber-Marlin Rail Sniper",
		"icon_sheet": "res://player/weapons/sprites/sniper_marlin_sheet.png",
		"icon_region": Rect2(0, 0, 256, 128),
		"desc": "Piercing Rail Lance • Mag 5–10 • Maks 30–40",
		"cost": 255,
		"starter": false,
		"mag_size": 5,
		"mag_levels": [5, 6, 7, 8, 10],
		"max_ammo": 30,
		"max_ammo_levels": [30, 32, 35, 37, 40],
		"ammo_pack_amount": 5,
		"ammo_pack_cost": 10,
		"ammo_pack_name": "Amunisi Sniper (+5 Peluru)",
		"reload_time": 2.0,
		"damage": 105,
		"fire_rate": 0.80,
		"bullet_speed": 1650.0,
		"pellets": 1,
		"burst_count": 1,
		"burst_delay": 0.0,
		"spread_deg": 0.2,
		"pierce": 3,
		"splash_radius": 0.0,
		"lifetime": 2.4,
		"bullet_scale": 0.52,
		"weapon_color": Color(0.32, 0.85, 1.0, 1.0),
		"bullet_color": Color(0.25, 0.92, 1.0, 1.0),
		"upgrade_base_cost": 80,
		"upgrade_dmg_per_lv": 28,
		"close_range": 0.0,
		"close_damage_mult": 1.0,
		"falloff_start": 0.0,
		"falloff_end": 0.0,
		"min_damage_mult": 1.0,
	},

	# ---- 05. BAZOOKA ----
	{
		"id": "thermal_torpedo",
		"category": "bazooka",
		"name": "Abyssal Shark-Jaw Bazooka",
		"icon_sheet": "res://player/weapons/sprites/bazooka_shark_sheet.png",
		"icon_region": Rect2(0, 0, 256, 128),
		"desc": "Shark Torpedo • Ledakan Besar • Mag 1 • Maks 12–18",
		"cost": 340,
		"starter": false,
		"mag_size": 1,
		"mag_levels": [1, 1, 1, 1, 1],
		"max_ammo": 12,
		"max_ammo_levels": [12, 13, 15, 16, 18],
		"ammo_pack_amount": 2,
		"ammo_pack_cost": 9,
		"ammo_pack_name": "Amunisi Bazooka (+2 Peluru)",
		"reload_time": 2.0,
		"damage": 195,
		"fire_rate": 1.08,
		"bullet_speed": 740.0,
		"pellets": 1,
		"burst_count": 1,
		"burst_delay": 0.0,
		"spread_deg": 1.2,
		"pierce": 0,
		"splash_radius": 190.0,
		"lifetime": 2.2,
		"bullet_scale": 0.55,
		"weapon_color": Color(1.0, 0.52, 0.22, 1.0),
		"bullet_color": Color(1.0, 0.50, 0.18, 1.0),
		"upgrade_base_cost": 92,
		"upgrade_dmg_per_lv": 50,
		"close_range": 0.0,
		"close_damage_mult": 1.0,
		"falloff_start": 0.0,
		"falloff_end": 0.0,
		"min_damage_mult": 1.0,
	},

	# ---- 06. LASERGUN ----
	{
		"id": "biolume_laser",
		"category": "lasergun",
		"name": "Abyssal Angler Photon Laser",
		"icon_sheet": "res://player/weapons/sprites/laser_angler_sheet.png",
		"icon_region": Rect2(0, 0, 256, 128),
		"desc": "Charge 2s (DMG & Area++) • Overheat 5.5s",
		"cost": 440,
		"starter": false,
		"is_laser": true,
		"mag_size": 0,
		"max_ammo": 0,
		"reload_time": 0.0,
		"laser_range": 1040.0,
		"beam_width": 10.0,
		"laser_max_beam_width": 44.0,
		"laser_max_charge_time": 2.0,
		"laser_min_damage_mult": 1.0,
		"laser_max_damage_mult": 3.6,
		"laser_charge_move_speed_mult": 0.55,
		"laser_heat_per_second": 19.0,
		"laser_shot_heat": 26.0,
		"laser_shot_heat_mult": 1.40,
		"laser_cool_rate": 20.0,
		"laser_overheat_cooldown": 5.5,
		"damage": 42,
		"fire_rate": 0.34,
		"bullet_speed": 2600.0,
		"pellets": 1,
		"burst_count": 1,
		"burst_delay": 0.0,
		"spread_deg": 0.0,
		"pierce": 3,
		"splash_radius": 0.0,
		"lifetime": 0.2,
		"bullet_scale": 0.5,
		"weapon_color": Color(0.45, 1.0, 0.36, 1.0),
		"bullet_color": Color(0.48, 1.0, 0.32, 1.0),
		"upgrade_base_cost": 108,
		"upgrade_dmg_per_lv": 12,
		"close_range": 0.0,
		"close_damage_mult": 1.0,
		"falloff_start": 0.0,
		"falloff_end": 0.0,
		"min_damage_mult": 1.0,
	},
]

const BATTLE_GEAR: Array[Dictionary] = [
	{
		"id": "ammo_belt",
		"name": "Abyssal Ammo Belt",
		"icon_path": "",
		"desc": "Pasif: +12% Kapasitas Mag & Total Peluru",
		"cost": 95,
		"accent": Color(1.0, 0.78, 0.30, 1.0),
	},
	{
		"id": "quick_loader",
		"name": "Fast Reload",
		"icon_path": "",
		"desc": "Pasif: +10% Kecepatan Reload & -10% Overheat Laser",
		"cost": 100,
		"accent": Color(0.35, 0.96, 0.68, 1.0),
	},
	{
		"id": "abyssal_amp",
		"name": "Abyssal Damage Core",
		"icon_path": "",
		"desc": "Pasif: +6% Bonus Damage Senjata",
		"cost": 120,
		"accent": Color(1.0, 0.42, 0.36, 1.0),
	},
	{
		"id": "dive_suit",
		"name": "Reinforced Dive Suit",
		"icon_path": "res://ui/icons/gear_dive_suit.png",
		"desc": "Pasif: +1 Max HP  •  +0.12s Kebal Hit",
		"cost": 125,
		"accent": Color(0.55, 0.82, 1.0, 1.0),
	},
	{
		"id": "deep_lantern",
		"name": "Abyssal Flashlight",
		"icon_path": "",
		"desc": "Pasif: +120px Jarak Pandang & Cahaya Lebih Terang (Efektif di Level 3)",
		"cost": 75,
		"accent": Color(1.0, 0.94, 0.48, 1.0),
	},
	{
		"id": "abyssal_flippers",
		"name": "Abyssal Flippers",
		"icon_path": "res://ui/icons/gear_abyssal_flippers.png",
		"desc": "Pasif: +15 Move Speed",
		"cost": 95,
		"accent": Color(0.38, 0.95, 0.85, 1.0),
	},
	{
		"id": "cryo_core",
		"name": "Swift Thruster",
		"icon_path": "",
		"desc": "Pasif: -8% Dash Cooldown & +12% Pendinginan Laser",
		"cost": 105,
		"accent": Color(0.45, 0.88, 1.0, 1.0),
	},
	{
		"id": "sonar_magnet",
		"name": "Sonar Pearl Collector",
		"icon_path": "res://ui/icons/gear_sonar_magnet.png",
		"desc": "Pasif: +12% Bonus Abyssal Pearls",
		"cost": 115,
		"accent": Color(1.0, 0.90, 0.45, 1.0),
	},
	{
		"id": "bubble_shield",
		"name": "Bubble Shield",
		"icon_path": "",
		"desc": "Pasif: Menyerap 1 serangan penuh (pulih setiap 60 detik)",
		"cost": 130,
		"accent": Color(0.42, 0.94, 1.0, 1.0),
	},
	{
		"id": "anchor_boots",
		"name": "Anchor Boots",
		"icon_path": "",
		"desc": "Pasif: -25% Tarikan Pusaran Air (Lv.2) & +8% Gerak Mundur",
		"cost": 85,
		"accent": Color(0.58, 0.72, 0.88, 1.0),
	},
	{
		"id": "hazmat_coating",
		"name": "Hazmat Coating",
		"icon_path": "",
		"desc": "Pasif: +25% Jeda Damage Kolam Asam (Lv.4) & Api (Lv.5)",
		"cost": 95,
		"accent": Color(0.52, 0.98, 0.44, 1.0),
	},
	{
		"id": "precision_lens",
		"name": "Precision Lens",
		"icon_path": "",
		"desc": "Pasif: 18% Peluang Critical Hit (1.45x Damage)",
		"cost": 120,
		"accent": Color(1.0, 0.86, 0.32, 1.0),
	},
	{
		"id": "harpoon_tips",
		"name": "Harpoon Tips",
		"icon_path": "",
		"desc": "Pasif: +1 Tembus Peluru (Pierce) & +40 Kecepatan Peluru",
		"cost": 110,
		"accent": Color(0.66, 0.88, 1.0, 1.0),
	},
	{
		"id": "gyro_stabilizer",
		"name": "Gyro Stabilizer",
		"icon_path": "",
		"desc": "Pasif: -15% Sebaran Peluru & +6% Gerak Saat Charge Laser",
		"cost": 90,
		"accent": Color(0.76, 0.62, 1.0, 1.0),
	},
	{
		"id": "vampiric_barnacle",
		"name": "Vampiric Barnacle",
		"icon_path": "",
		"desc": "Pasif: Pulihkan +1 HP setiap mengalahkan 25 musuh",
		"cost": 120,
		"accent": Color(0.96, 0.36, 0.56, 1.0),
	},
	{
		"id": "shockwave_fins",
		"name": "Shockwave Fins",
		"icon_path": "",
		"desc": "Pasif: Dash memicu riak air (18+ DMG sesuai Attack + dorong kuat, CD 3.5s)",
		"cost": 100,
		"accent": Color(0.32, 0.88, 1.0, 1.0),
	},
	{
		"id": "adrenaline_ink",
		"name": "Adrenaline Ink",
		"icon_path": "",
		"desc": "Pasif: Saat HP Kritis (≤30%): +8% Damage & +15 Move Speed",
		"cost": 105,
		"accent": Color(1.0, 0.36, 0.32, 1.0),
	},
	{
		"id": "scavenger_pack",
		"name": "Scavenger Pack",
		"icon_path": "",
		"desc": "Pasif: Pemulihan Stage Clear +1 HP ekstra",
		"cost": 90,
		"accent": Color(0.45, 0.96, 0.64, 1.0),
	},
]

const AMMO_SHOP_ORDER: Array[String] = [
	"barnacle_flak",
	"abyss_vortex_smg",
	"marlin_railgun",
	"thermal_torpedo",
]

static var _proc_gear_icon_cache: Dictionary = {}
static var _proc_ammo_icon_cache: Dictionary = {}


static func has_weapon(weapon_id: String) -> bool:
	for w in WEAPONS:
		if String(w["id"]) == weapon_id:
			return true
	return false


static func get_weapon(weapon_id: String) -> Dictionary:
	for w in WEAPONS:
		if String(w["id"]) == weapon_id:
			return w
	return WEAPONS[0]


static func get_weapons_by_category(cat_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for w in WEAPONS:
		if cat_id == "all" or String(w["category"]) == cat_id:
			out.append(w)
	return out


static func get_category_name(cat_id: String) -> String:
	var meta: Dictionary = CATEGORY_META.get(cat_id, {})
	return String(meta.get("name", cat_id.capitalize()))


static func get_weapon_scene_path(weapon_id: String) -> String:
	var w := get_weapon(weapon_id)
	var explicit_path := String(w.get("scene_path", ""))
	if not explicit_path.is_empty():
		return explicit_path
	return "res://player/weapons/%s.tscn" % String(w["id"])


static func get_weapon_effective_stats(weapon_id: String, level: int) -> Dictionary:
	var base := get_weapon(weapon_id)
	var lvl := clampi(level, 1, WEAPON_MAX_LEVEL)
	var extra_lvl := lvl - 1
	# Upgrade senjata menaikkan Damage serta Kapasitas Magasin & Total Maks Peluru (sesuai jenis senjata)
	var dmg: int = int(base["damage"]) + extra_lvl * int(base.get("upgrade_dmg_per_lv", 1))
	var lvl_mag: int = int(base.get("mag_size", 0))
	if base.has("mag_levels"):
		var mag_arr: Array = base["mag_levels"]
		if not mag_arr.is_empty():
			lvl_mag = int(mag_arr[clampi(extra_lvl, 0, mag_arr.size() - 1)])
	var lvl_max_ammo: int = int(base.get("max_ammo", -1))
	if base.has("max_ammo_levels"):
		var max_arr: Array = base["max_ammo_levels"]
		if not max_arr.is_empty():
			lvl_max_ammo = int(max_arr[clampi(extra_lvl, 0, max_arr.size() - 1)])

	var rate: float = float(base["fire_rate"])
	var spd: float = float(base["bullet_speed"])
	var splash: float = float(base["splash_radius"])
	var pierce: int = int(base["pierce"])
	var is_laser: bool = bool(base.get("is_laser", false))
	var laser_range: float = float(base.get("laser_range", 0.0))
	var beam_width: float = float(base.get("beam_width", 10.0))
	var max_beam_width: float = float(base.get("laser_max_beam_width", 44.0))
	return {
		"id": base["id"],
		"name": base["name"],
		"category": base["category"],
		"scene_path": get_weapon_scene_path(String(base["id"])),
		"level": lvl,
		"mag_size": lvl_mag,
		"max_ammo": lvl_max_ammo,
		"reload_time": float(base.get("reload_time", 1.2)),
		"is_laser": is_laser,
		"laser_range": laser_range,
		"beam_width": beam_width,
		"laser_max_beam_width": max_beam_width,
		"laser_max_charge_time": float(base.get("laser_max_charge_time", 2.0)),
		"laser_min_damage_mult": float(base.get("laser_min_damage_mult", 1.0)),
		"laser_max_damage_mult": float(base.get("laser_max_damage_mult", 3.6)),
		"laser_charge_move_speed_mult": float(base.get("laser_charge_move_speed_mult", 0.55)),
		"laser_heat_per_second": float(base.get("laser_heat_per_second", 16.0)),
		"laser_shot_heat": float(base.get("laser_shot_heat", 22.0)),
		"laser_shot_heat_mult": float(base.get("laser_shot_heat_mult", 1.35)),
		"laser_cool_rate": float(base.get("laser_cool_rate", 20.0)),
		"laser_overheat_cooldown": float(base.get("laser_overheat_cooldown", 5.5)),
		"damage": dmg,
		"fire_rate": rate,
		"bullet_speed": spd,
		"pellets": int(base["pellets"]),
		"burst_count": int(base["burst_count"]),
		"burst_delay": float(base["burst_delay"]),
		"spread_deg": float(base["spread_deg"]),
		"pierce": pierce,
		"splash_radius": splash,
		"lifetime": float(base["lifetime"]),
		"bullet_scale": float(base["bullet_scale"]),
		"close_range": float(base.get("close_range", 0.0)),
		"close_damage_mult": float(base.get("close_damage_mult", 1.0)),
		"falloff_start": float(base.get("falloff_start", 0.0)),
		"falloff_end": float(base.get("falloff_end", 0.0)),
		"min_damage_mult": float(base.get("min_damage_mult", 1.0)),
		"weapon_color": base["weapon_color"],
		"bullet_color": base["bullet_color"],
	}


static func get_weapon_upgrade_cost(weapon_id: String, current_level: int) -> int:
	var w := get_weapon(weapon_id)
	var base_cost := int(w.get("upgrade_base_cost", 25))
	return base_cost * maxi(1, current_level)


static func has_gear(gear_id: String) -> bool:
	for g in BATTLE_GEAR:
		if String(g["id"]) == gear_id:
			return true
	return false


static func get_gear(gear_id: String) -> Dictionary:
	for g in BATTLE_GEAR:
		if String(g["id"]) == gear_id:
			return g
	return BATTLE_GEAR[0]


static func get_weapon_icon(weapon_id: String) -> Texture2D:
	var w := get_weapon(weapon_id)
	var sheet_path := String(w.get("icon_sheet", ""))
	if sheet_path.is_empty() or not ResourceLoader.exists(sheet_path):
		return null
	var sheet_tex := load(sheet_path) as Texture2D
	if sheet_tex == null:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet_tex
	atlas.region = w.get("icon_region", Rect2(0, 0, 256, 128))
	return atlas


static func get_purchasable_ammo_weapons() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for wid in AMMO_SHOP_ORDER:
		if has_weapon(wid):
			var w := get_weapon(wid)
			if int(w.get("ammo_pack_amount", 0)) > 0:
				out.append(w)
	return out


static func requires_ammo_purchase(weapon_id: String) -> bool:
	if not has_weapon(weapon_id):
		return false
	var w := get_weapon(weapon_id)
	return (not bool(w.get("is_laser", false))) and int(w.get("max_ammo", -1)) > 0 and int(w.get("ammo_pack_amount", 0)) > 0


static func get_ammo_pack_icon(weapon_id: String) -> Texture2D:
	if _proc_ammo_icon_cache.has(weapon_id):
		return _proc_ammo_icon_cache[weapon_id] as Texture2D
	var w := get_weapon(weapon_id)
	var cat_meta: Dictionary = CATEGORY_META.get(String(w.get("category", "")), {})
	var accent: Color = cat_meta.get("accent", Color(0.45, 0.92, 1.0, 1.0))
	var tex := _build_procedural_ammo_icon(String(w.get("category", "")), accent)
	_proc_ammo_icon_cache[weapon_id] = tex
	return tex


static func _build_procedural_ammo_icon(category: String, accent: Color) -> ImageTexture:
	const SZ: int = 32
	var img := Image.create(SZ, SZ, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var dark := Color(0.05, 0.09, 0.16, 1.0)
	var bright := accent.lightened(0.48)
	var mid := accent
	var shade := accent.darkened(0.35)
	var brass := Color(0.92, 0.76, 0.32, 1.0)
	var metal := Color(0.70, 0.80, 0.90, 1.0)

	var put := func(x: int, y: int, col: Color):
		if x >= 0 and x < SZ and y >= 0 and y < SZ:
			img.set_pixel(x, y, col)

	var fill_rect := func(x0: int, y0: int, w: int, h: int, col: Color):
		for yy in range(y0, y0 + h):
			for xx in range(x0, x0 + w):
				put.call(xx, yy, col)

	match category:
		"shotgun":
			# 2 selongsong peluru Shotgun tebal berdiri berdampingan
			for sx in [7, 17]:
				fill_rect.call(sx, 6, 8, 21, dark)
				fill_rect.call(sx + 1, 7, 6, 14, mid)
				fill_rect.call(sx + 1, 7, 2, 14, bright)
				fill_rect.call(sx + 1, 21, 6, 5, brass)
				fill_rect.call(sx, 25, 8, 2, brass.lightened(0.25))
		"smg":
			# Magasin energi SMG lengkung dengan barisan peluru bio-elektrik
			fill_rect.call(9, 4, 14, 24, dark)
			fill_rect.call(10, 5, 12, 22, Color(0.16, 0.22, 0.32, 1.0))
			for row_y in [7, 12, 17, 22]:
				fill_rect.call(12, row_y, 8, 3, mid)
				fill_rect.call(12, row_y, 3, 2, bright)
			fill_rect.call(8, 25, 16, 3, metal)
		"sniper":
			# 3 peluru kaliber panjang runcing Cyber-Railgun
			for bx in [6, 13, 20]:
				fill_rect.call(bx + 2, 4, 2, 3, bright)
				fill_rect.call(bx + 1, 7, 4, 5, mid)
				fill_rect.call(bx, 12, 6, 15, dark)
				fill_rect.call(bx + 1, 12, 4, 12, metal)
				fill_rect.call(bx + 1, 12, 1, 12, bright)
				fill_rect.call(bx + 1, 24, 4, 3, brass)
		"bazooka":
			# Hulu ledak Shark-Fin Torpedo besar dengan sirip belakang
			fill_rect.call(13, 3, 6, 4, bright)
			fill_rect.call(11, 7, 10, 6, mid)
			fill_rect.call(10, 13, 12, 11, dark)
			fill_rect.call(11, 13, 10, 10, shade)
			fill_rect.call(12, 14, 3, 9, mid)
			fill_rect.call(11, 17, 10, 2, brass)
			# Sirip torpedo kiri & kanan
			fill_rect.call(6, 20, 5, 7, mid)
			fill_rect.call(21, 20, 5, 7, mid)
			fill_rect.call(12, 24, 8, 4, metal)
		_:
			fill_rect.call(8, 8, 16, 16, mid)

	return ImageTexture.create_from_image(img)


static func get_gear_icon(gear_id: String) -> Texture2D:
	var g := get_gear(gear_id)
	var path := String(g.get("icon_path", ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		return load(path) as Texture2D
	if _proc_gear_icon_cache.has(gear_id):
		return _proc_gear_icon_cache[gear_id] as Texture2D
	var tex := _build_procedural_gear_icon(gear_id, g.get("accent", Color(0.45, 0.92, 1.0, 1.0)))
	_proc_gear_icon_cache[gear_id] = tex
	return tex


static func _build_procedural_gear_icon(gear_id: String, accent: Color) -> ImageTexture:
	const SZ: int = 32
	var img := Image.create(SZ, SZ, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var dark := Color(0.05, 0.09, 0.16, 1.0)
	var bright := accent.lightened(0.45)
	var mid := accent
	var shade := accent.darkened(0.32)
	var metal := Color(0.68, 0.78, 0.88, 1.0)

	var put := func(x: int, y: int, col: Color):
		if x >= 0 and x < SZ and y >= 0 and y < SZ:
			img.set_pixel(x, y, col)

	var fill_rect := func(x0: int, y0: int, w: int, h: int, col: Color):
		for yy in range(y0, y0 + h):
			for xx in range(x0, x0 + w):
				put.call(xx, yy, col)

	var fill_circle := func(cx: float, cy: float, r: float, col: Color):
		for yy in range(SZ):
			for xx in range(SZ):
				var dx := float(xx) - cx
				var dy := float(yy) - cy
				if dx * dx + dy * dy <= r * r:
					put.call(xx, yy, col)

	match gear_id:
		"ammo_belt":
			# Sabuk peluru taktis (3 peluru emas-kuning dengan strap gelap)
			fill_rect.call(2, 14, 28, 8, dark)
			fill_rect.call(3, 15, 26, 6, Color(0.18, 0.28, 0.38, 1.0))
			for bx in [6, 14, 22]:
				fill_rect.call(bx, 10, 5, 16, dark)
				fill_rect.call(bx + 1, 11, 3, 14, mid)
				fill_rect.call(bx + 1, 11, 1, 14, bright)
				fill_rect.call(bx + 1, 7, 3, 4, shade)
				put.call(bx + 2, 6, bright)
				fill_rect.call(bx + 1, 22, 3, 3, metal)
		"quick_loader":
			# Panah melingkar reload cepat berwarna hijau-cyan menyala
			for yy in range(SZ):
				for xx in range(SZ):
					var dx := float(xx) - 15.5
					var dy := float(yy) - 15.5
					var d := sqrt(dx * dx + dy * dy)
					if d >= 7.0 and d <= 11.8:
						var ang := atan2(dy, dx)
						if not (ang > -0.55 and ang < 0.45):
							put.call(xx, yy, mid if d >= 8.2 and d <= 10.6 else dark)
			# Kepala panah kanan atas
			fill_rect.call(21, 7, 6, 3, bright)
			fill_rect.call(23, 5, 3, 7, bright)
			# Petir cepat di tengah
			fill_rect.call(15, 11, 3, 5, bright)
			fill_rect.call(13, 15, 6, 2, bright)
			fill_rect.call(14, 17, 3, 5, mid)
		"abyssal_amp":
			# Inti energi berlian merah-oranye menyala
			fill_circle.call(15.5, 15.5, 12.0, Color(mid.r, mid.g, mid.b, 0.25))
			for yy in range(4, 28):
				for xx in range(4, 28):
					var md := absi(xx - 16) + absi(yy - 16)
					if md <= 11:
						var col := bright if md <= 4 else (mid if md <= 8 else (shade if md <= 10 else dark))
						put.call(xx, yy, col)
			fill_rect.call(14, 14, 4, 4, Color(1.0, 0.98, 0.88, 1.0))
		"deep_lantern":
			# Lampu sorot penyelam dengan berkas cahaya kuning-putih
			for yy in range(5, 27):
				for xx in range(14, 30):
					var spread := float(xx - 13) * 0.58 + 3.5
					if absf(float(yy) - 15.5) <= spread:
						var fade := clampf(1.0 - float(xx - 14) / 18.0, 0.22, 0.92)
						put.call(xx, yy, Color(bright.r, bright.g, bright.b, fade * 0.85))
			fill_rect.call(4, 10, 11, 12, dark)
			fill_rect.call(5, 11, 9, 10, metal)
			fill_rect.call(6, 12, 5, 8, Color(0.24, 0.34, 0.46, 1.0))
			fill_rect.call(12, 11, 3, 10, bright)
			fill_rect.call(2, 14, 3, 4, shade)
		"cryo_core":
			# Kristal es cryo-coolant biru muda
			fill_circle.call(15.5, 15.5, 11.5, Color(mid.r, mid.g, mid.b, 0.22))
			fill_rect.call(14, 4, 4, 24, mid)
			fill_rect.call(4, 14, 24, 4, mid)
			for i in range(-8, 9):
				put.call(15 + i, 15 + i, mid)
				put.call(16 + i, 15 + i, bright)
				put.call(15 + i, 16 - i, mid)
				put.call(16 + i, 16 - i, bright)
			fill_circle.call(15.5, 15.5, 4.5, bright)
			fill_circle.call(15.5, 15.5, 2.2, Color(1.0, 1.0, 1.0, 1.0))
		"bubble_shield":
			# Gelembung perisai transparan dengan kilau putih
			fill_circle.call(15.5, 15.5, 12.0, Color(mid.r, mid.g, mid.b, 0.25))
			for yy in range(SZ):
				for xx in range(SZ):
					var dx := float(xx) - 15.5
					var dy := float(yy) - 15.5
					var d := sqrt(dx * dx + dy * dy)
					if d >= 9.6 and d <= 12.2:
						put.call(xx, yy, bright if d <= 11.0 else dark)
			fill_circle.call(11.5, 11.0, 2.6, Color(1.0, 1.0, 1.0, 0.92))
			fill_rect.call(14, 9, 2, 2, bright)
		"anchor_boots":
			# Jangkar baja laut biru keabu-abuan
			fill_circle.call(15.5, 7.5, 3.2, metal)
			fill_circle.call(15.5, 7.5, 1.3, dark)
			fill_rect.call(14, 10, 4, 16, metal)
			fill_rect.call(9, 12, 14, 3, bright)
			for yy in range(18, 28):
				for xx in range(5, 27):
					var dx := float(xx) - 15.5
					var dy := float(yy) - 18.0
					var d := sqrt(dx * dx + dy * dy)
					if d >= 7.0 and d <= 10.0 and dy >= 1.0:
						put.call(xx, yy, mid if d <= 8.8 else dark)
			fill_rect.call(6, 17, 4, 4, bright)
			fill_rect.call(22, 17, 4, 4, bright)
		"hazmat_coating":
			# Perisai pelindung anti-asam & api berwarna hijau neon
			for yy in range(5, 27):
				var half_w := 10 if yy < 16 else maxi(1, 10 - (yy - 16))
				fill_rect.call(16 - half_w, yy, half_w * 2, 1, dark)
				if half_w > 2:
					fill_rect.call(16 - half_w + 1, yy, half_w * 2 - 2, 1, shade if yy > 16 else mid)
			fill_rect.call(14, 9, 4, 12, bright)
			fill_rect.call(10, 13, 12, 4, bright)
		"precision_lens":
			# Lensa bidik crosshair emas terang
			for yy in range(SZ):
				for xx in range(SZ):
					var dx := float(xx) - 15.5
					var dy := float(yy) - 15.5
					var d := sqrt(dx * dx + dy * dy)
					if d >= 8.5 and d <= 11.8:
						put.call(xx, yy, mid if d <= 10.6 else dark)
			fill_rect.call(15, 3, 2, 7, bright)
			fill_rect.call(15, 22, 2, 7, bright)
			fill_rect.call(3, 15, 7, 2, bright)
			fill_rect.call(22, 15, 7, 2, bright)
			fill_circle.call(15.5, 15.5, 2.5, Color(1.0, 0.35, 0.25, 1.0))
		"harpoon_tips":
			# Mata tombak harpun diagonal tajam
			for i in range(6, 25):
				fill_rect.call(i, 30 - i, 3, 3, metal)
				put.call(i, 29 - i, bright)
			# Ujung runcing kanan atas & kait
			fill_rect.call(19, 5, 8, 3, bright)
			fill_rect.call(24, 5, 3, 8, bright)
			fill_rect.call(17, 10, 4, 2, mid)
			fill_rect.call(20, 12, 2, 4, mid)
		"gyro_stabilizer":
			# Cincin giroskop ungu-cyan dengan poros pusat
			for yy in range(SZ):
				for xx in range(SZ):
					var dx := float(xx) - 15.5
					var dy := float(yy) - 15.5
					var d := sqrt(dx * dx + dy * dy)
					if d >= 9.5 and d <= 12.0:
						put.call(xx, yy, mid)
					elif absf(dy) <= 2.2 and absf(dx) <= 10.0:
						put.call(xx, yy, bright)
			fill_circle.call(15.5, 15.5, 4.2, dark)
			fill_circle.call(15.5, 15.5, 2.6, Color(1.0, 1.0, 1.0, 1.0))
		"vampiric_barnacle":
			# Tetesan energi merah muda / hati laut penyedot nyawa
			fill_circle.call(11.5, 12.5, 5.2, mid)
			fill_circle.call(20.5, 12.5, 5.2, mid)
			for yy in range(13, 26):
				var w := maxi(1, 10 - (yy - 13))
				fill_rect.call(16 - w, yy, w * 2, 1, mid if yy < 21 else shade)
			fill_circle.call(10.5, 11.0, 2.0, bright)
			fill_rect.call(15, 12, 2, 7, Color(1.0, 0.94, 0.96, 0.95))
			fill_rect.call(13, 14, 6, 2, Color(1.0, 0.94, 0.96, 0.95))
		"shockwave_fins":
			# Riak gelombang kejut konsentris biru cyan
			for yy in range(SZ):
				for xx in range(SZ):
					var dx := float(xx) - 15.5
					var dy := float(yy) - 15.5
					var d := sqrt(dx * dx + dy * dy)
					if (d >= 10.2 and d <= 12.2) or (d >= 6.0 and d <= 7.8):
						put.call(xx, yy, mid if d > 9.0 else bright)
			fill_circle.call(15.5, 15.5, 3.0, Color(1.0, 1.0, 1.0, 0.96))
		"adrenaline_ink":
			# Botol serum / kilat adrenalin merah menyala
			fill_rect.call(12, 4, 8, 4, metal)
			fill_rect.call(9, 8, 14, 19, dark)
			fill_rect.call(10, 9, 12, 17, shade)
			fill_rect.call(10, 14, 12, 12, mid)
			fill_rect.call(15, 11, 3, 6, bright)
			fill_rect.call(13, 16, 6, 2, bright)
			fill_rect.call(14, 18, 3, 6, Color(1.0, 0.95, 0.72, 1.0))
		"scavenger_pack":
			# Ransel supply hijau medis + tanda tambah
			fill_rect.call(6, 8, 20, 19, dark)
			fill_rect.call(7, 9, 18, 17, shade)
			fill_rect.call(7, 9, 18, 6, mid)
			fill_rect.call(12, 5, 8, 4, metal)
			fill_rect.call(14, 15, 4, 9, bright)
			fill_rect.call(11, 18, 10, 3, bright)
		_:
			fill_circle.call(15.5, 15.5, 10.0, mid)
			fill_circle.call(15.5, 15.5, 6.0, bright)

	return ImageTexture.create_from_image(img)


static func build_item_icon_frame(
	tex: Texture2D,
	accent: Color,
	unlocked: bool = true,
	frame_size: Vector2 = Vector2(96, 62)
) -> PanelContainer:
	var box := PanelContainer.new()
	box.custom_minimum_size = frame_size
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var sb := StyleBoxFlat.new()
	if unlocked:
		sb.bg_color = Color(0.02, 0.06, 0.12, 0.94)
		sb.border_color = Color(accent.r, accent.g, accent.b, 0.72)
	else:
		sb.bg_color = Color(0.015, 0.03, 0.06, 0.85)
		sb.border_color = Color(0.28, 0.32, 0.40, 0.50)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	box.add_theme_stylebox_override("panel", sb)

	var icon := TextureRect.new()
	icon.texture = tex
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.modulate = Color.WHITE if unlocked else Color(0.45, 0.48, 0.56, 0.72)
	box.add_child(icon)
	return box
