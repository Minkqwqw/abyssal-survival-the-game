class_name WeaponCatalog
extends RefCounted

# ============================================================
# ABYSSAL SURVIVAL — MODERN OCEAN ARMORY, ITEMS & GEAR CATALOG
# ============================================================

const CATEGORY_ORDER: Array[String] = [
	"pulse_rifle",
	"hydro_shotgun",
	"harpoon_railgun",
	"depth_launcher",
]

const CATEGORY_META: Dictionary = {
	"pulse_rifle": {
		"name": "Pulse Rifle",
		"subtitle": "Senapan hidro otomatis & burst serba guna",
		"accent": Color(0.32, 0.92, 1.0, 1.0),
	},
	"hydro_shotgun": {
		"name": "Hydro Shotgun",
		"subtitle": "Tembakan menyebar tekanan tinggi jarak dekat",
		"accent": Color(1.0, 0.72, 0.30, 1.0),
	},
	"harpoon_railgun": {
		"name": "Harpoon Railgun",
		"subtitle": "Senapan tombak & railgun penembus jarak jauh",
		"accent": Color(0.45, 0.78, 1.0, 1.0),
	},
	"depth_launcher": {
		"name": "Depth Launcher",
		"subtitle": "Peluncur peledak & plasma AoE kedalaman laut",
		"accent": Color(0.45, 1.0, 0.65, 1.0),
	},
}

const WEAPON_MAX_LEVEL: int = 5
const GEAR_MAX_LEVEL: int = 5

const WEAPONS: Array[Dictionary] = [
	# ---- 1. PULSE RIFLE ----
	{
		"id": "ink_carbine",
		"category": "pulse_rifle",
		"name": "MK-I Ink Pulse Carbine",
		"desc": "Senapan serbu hidro standar penembak tinta bertekanan tinggi. Seimbang dan akurat.",
		"cost": 0,
		"starter": true,
		"damage": 1,
		"fire_rate": 0.34,
		"bullet_speed": 860.0,
		"pellets": 1,
		"burst_count": 1,
		"burst_delay": 0.0,
		"spread_deg": 2.0,
		"pierce": 0,
		"splash_radius": 0.0,
		"lifetime": 2.0,
		"bullet_scale": 0.52,
		"weapon_color": Color(0.75, 0.96, 1.0, 1.0),
		"bullet_color": Color(0.35, 0.92, 1.0, 1.0),
		"upgrade_base_cost": 20,
		"upgrade_dmg_per_lv": 1,
		"upgrade_rate_mult": 0.06,
		"upgrade_speed_per_lv": 45.0,
	},
	{
		"id": "coral_burst_rifle",
		"category": "pulse_rifle",
		"name": "Reef-3 Coral Burst Rifle",
		"desc": "Senapan taktis 3-peluru beruntun dengan amunisi bio-coral berkecepatan tinggi.",
		"cost": 45,
		"starter": false,
		"damage": 1,
		"fire_rate": 0.48,
		"bullet_speed": 950.0,
		"pellets": 1,
		"burst_count": 3,
		"burst_delay": 0.065,
		"spread_deg": 3.5,
		"pierce": 0,
		"splash_radius": 0.0,
		"lifetime": 2.0,
		"bullet_scale": 0.48,
		"weapon_color": Color(1.0, 0.62, 0.56, 1.0),
		"bullet_color": Color(1.0, 0.50, 0.42, 1.0),
		"upgrade_base_cost": 26,
		"upgrade_dmg_per_lv": 1,
		"upgrade_rate_mult": 0.055,
		"upgrade_speed_per_lv": 50.0,
	},
	{
		"id": "abyss_vortex_smg",
		"category": "pulse_rifle",
		"name": "Nautilus-X Vortex SMG",
		"desc": "SMG modern bawah laut berkecepatan tembak sangat tinggi dengan proyektil plasma arus deras.",
		"cost": 85,
		"starter": false,
		"damage": 1,
		"fire_rate": 0.14,
		"bullet_speed": 980.0,
		"pellets": 1,
		"burst_count": 1,
		"burst_delay": 0.0,
		"spread_deg": 7.5,
		"pierce": 0,
		"splash_radius": 0.0,
		"lifetime": 1.6,
		"bullet_scale": 0.42,
		"weapon_color": Color(0.35, 1.0, 0.88, 1.0),
		"bullet_color": Color(0.25, 1.0, 0.90, 1.0),
		"upgrade_base_cost": 32,
		"upgrade_dmg_per_lv": 1,
		"upgrade_rate_mult": 0.05,
		"upgrade_speed_per_lv": 55.0,
	},

	# ---- 2. HYDRO SHOTGUN ----
	{
		"id": "tidal_scattergun",
		"category": "hydro_shotgun",
		"name": "Tidal-6 Scattergun",
		"desc": "Shotgun hidrolik penembak 5 proyektil air bertekanan menyebar untuk pertarungan jarak dekat.",
		"cost": 40,
		"starter": false,
		"damage": 1,
		"fire_rate": 0.72,
		"bullet_speed": 740.0,
		"pellets": 5,
		"burst_count": 1,
		"burst_delay": 0.0,
		"spread_deg": 24.0,
		"pierce": 0,
		"splash_radius": 0.0,
		"lifetime": 0.95,
		"bullet_scale": 0.44,
		"weapon_color": Color(0.45, 0.85, 1.0, 1.0),
		"bullet_color": Color(0.55, 0.92, 1.0, 1.0),
		"upgrade_base_cost": 24,
		"upgrade_dmg_per_lv": 1,
		"upgrade_rate_mult": 0.055,
		"upgrade_speed_per_lv": 40.0,
	},
	{
		"id": "barnacle_flak",
		"category": "hydro_shotgun",
		"name": "Barnacle-12 Flak Cannon",
		"desc": "Shotgun flak pecahan cangkang logam laut — 7 proyektil menyebar luas dengan daya hancur masif.",
		"cost": 75,
		"starter": false,
		"damage": 1,
		"fire_rate": 0.84,
		"bullet_speed": 690.0,
		"pellets": 7,
		"burst_count": 1,
		"burst_delay": 0.0,
		"spread_deg": 32.0,
		"pierce": 0,
		"splash_radius": 0.0,
		"lifetime": 0.78,
		"bullet_scale": 0.46,
		"weapon_color": Color(1.0, 0.80, 0.38, 1.0),
		"bullet_color": Color(1.0, 0.76, 0.25, 1.0),
		"upgrade_base_cost": 30,
		"upgrade_dmg_per_lv": 1,
		"upgrade_rate_mult": 0.055,
		"upgrade_speed_per_lv": 45.0,
	},
	{
		"id": "kraken_breacher",
		"category": "hydro_shotgun",
		"name": "Kraken-S Plasma Breacher",
		"desc": "Shotgun plasma laut dalam 6 proyektil energi tinggi yang mampu menembus 1 musuh.",
		"cost": 120,
		"starter": false,
		"damage": 2,
		"fire_rate": 0.88,
		"bullet_speed": 830.0,
		"pellets": 6,
		"burst_count": 1,
		"burst_delay": 0.0,
		"spread_deg": 22.0,
		"pierce": 1,
		"splash_radius": 0.0,
		"lifetime": 1.05,
		"bullet_scale": 0.50,
		"weapon_color": Color(0.84, 0.45, 1.0, 1.0),
		"bullet_color": Color(0.88, 0.42, 1.0, 1.0),
		"upgrade_base_cost": 38,
		"upgrade_dmg_per_lv": 1,
		"upgrade_rate_mult": 0.055,
		"upgrade_speed_per_lv": 50.0,
	},

	# ---- 3. HARPOON RAILGUN ----
	{
		"id": "trident_harpoon",
		"category": "harpoon_railgun",
		"name": "Trident-V Harpoon Rifle",
		"desc": "Senapan tombak hidrolik modern berkecepatan tinggi, presisi tajam, dan menembus 1 musuh.",
		"cost": 50,
		"starter": false,
		"damage": 3,
		"fire_rate": 0.68,
		"bullet_speed": 1350.0,
		"pellets": 1,
		"burst_count": 1,
		"burst_delay": 0.0,
		"spread_deg": 0.5,
		"pierce": 1,
		"splash_radius": 0.0,
		"lifetime": 2.2,
		"bullet_scale": 0.58,
		"weapon_color": Color(0.65, 0.88, 1.0, 1.0),
		"bullet_color": Color(0.70, 0.96, 1.0, 1.0),
		"upgrade_base_cost": 26,
		"upgrade_dmg_per_lv": 1,
		"upgrade_rate_mult": 0.06,
		"upgrade_speed_per_lv": 75.0,
	},
	{
		"id": "marlin_railgun",
		"category": "harpoon_railgun",
		"name": "Marlin-90 Hydro Railgun",
		"desc": "Railgun elektromagnetik bawah laut; tembakan super cepat yang menembus hingga 3 musuh sekaligus.",
		"cost": 95,
		"starter": false,
		"damage": 5,
		"fire_rate": 0.92,
		"bullet_speed": 1620.0,
		"pellets": 1,
		"burst_count": 1,
		"burst_delay": 0.0,
		"spread_deg": 0.2,
		"pierce": 3,
		"splash_radius": 0.0,
		"lifetime": 2.4,
		"bullet_scale": 0.64,
		"weapon_color": Color(0.28, 0.68, 1.0, 1.0),
		"bullet_color": Color(0.20, 0.82, 1.0, 1.0),
		"upgrade_base_cost": 34,
		"upgrade_dmg_per_lv": 2,
		"upgrade_rate_mult": 0.055,
		"upgrade_speed_per_lv": 85.0,
	},
	{
		"id": "leviathan_lance",
		"category": "harpoon_railgun",
		"name": "Leviathan-Z Ion Lance",
		"desc": "Meriam tombak ion generasi hadal dengan damage masif yang menembus hingga 4 musuh lurus.",
		"cost": 145,
		"starter": false,
		"damage": 7,
		"fire_rate": 1.12,
		"bullet_speed": 1820.0,
		"pellets": 1,
		"burst_count": 1,
		"burst_delay": 0.0,
		"spread_deg": 0.0,
		"pierce": 4,
		"splash_radius": 0.0,
		"lifetime": 2.5,
		"bullet_scale": 0.72,
		"weapon_color": Color(1.0, 0.90, 0.42, 1.0),
		"bullet_color": Color(1.0, 0.94, 0.45, 1.0),
		"upgrade_base_cost": 44,
		"upgrade_dmg_per_lv": 2,
		"upgrade_rate_mult": 0.055,
		"upgrade_speed_per_lv": 90.0,
	},

	# ---- 4. DEPTH LAUNCHER ----
	{
		"id": "urchin_mortar",
		"category": "depth_launcher",
		"name": "Urchin-4 Depth Launcher",
		"desc": "Peluncur granat bulu babi modern yang meledak dan melukai semua musuh di area ledakan.",
		"cost": 60,
		"starter": false,
		"damage": 3,
		"fire_rate": 0.86,
		"bullet_speed": 670.0,
		"pellets": 1,
		"burst_count": 1,
		"burst_delay": 0.0,
		"spread_deg": 2.5,
		"pierce": 0,
		"splash_radius": 100.0,
		"lifetime": 1.8,
		"bullet_scale": 0.66,
		"weapon_color": Color(0.40, 0.98, 0.58, 1.0),
		"bullet_color": Color(0.32, 1.0, 0.52, 1.0),
		"upgrade_base_cost": 28,
		"upgrade_dmg_per_lv": 1,
		"upgrade_rate_mult": 0.055,
		"upgrade_speed_per_lv": 40.0,
	},
	{
		"id": "thermal_torpedo",
		"category": "depth_launcher",
		"name": "Hydro-Vent Torpedo Pod",
		"desc": "Peluncur torpedo mikro hidrotermal dengan ledakan panas area luas yang menghancurkan kerumunan.",
		"cost": 105,
		"starter": false,
		"damage": 5,
		"fire_rate": 1.04,
		"bullet_speed": 760.0,
		"pellets": 1,
		"burst_count": 1,
		"burst_delay": 0.0,
		"spread_deg": 1.5,
		"pierce": 0,
		"splash_radius": 135.0,
		"lifetime": 2.0,
		"bullet_scale": 0.74,
		"weapon_color": Color(1.0, 0.56, 0.24, 1.0),
		"bullet_color": Color(1.0, 0.48, 0.18, 1.0),
		"upgrade_base_cost": 36,
		"upgrade_dmg_per_lv": 2,
		"upgrade_rate_mult": 0.05,
		"upgrade_speed_per_lv": 45.0,
	},
	{
		"id": "tsunami_plasma_cannon",
		"category": "depth_launcher",
		"name": "Abyssal Maelstrom Cannon",
		"desc": "Meriam plasma kedalaman hadal; menembakkan bola energi masif berledakan luas & menembus ringan.",
		"cost": 160,
		"starter": false,
		"damage": 7,
		"fire_rate": 1.24,
		"bullet_speed": 710.0,
		"pellets": 1,
		"burst_count": 1,
		"burst_delay": 0.0,
		"spread_deg": 1.0,
		"pierce": 1,
		"splash_radius": 165.0,
		"lifetime": 2.2,
		"bullet_scale": 0.85,
		"weapon_color": Color(0.45, 0.90, 1.0, 1.0),
		"bullet_color": Color(0.95, 0.40, 1.0, 1.0),
		"upgrade_base_cost": 46,
		"upgrade_dmg_per_lv": 2,
		"upgrade_rate_mult": 0.05,
		"upgrade_speed_per_lv": 50.0,
	},
]

const BATTLE_GEAR: Array[Dictionary] = [
	{
		"id": "rapid_trigger",
		"name": "Rapid Trigger Mod",
		"desc": "Kecepatan tembak semua senjata +10% per level (aktif saat dipakai)",
		"cost": 35,
		"upgrade_base_cost": 30,
		"max_level": GEAR_MAX_LEVEL,
		"accent": Color(1.0, 0.72, 0.35, 1.0),
	},
	{
		"id": "abyssal_flippers",
		"name": "Abyssal Flippers",
		"desc": "Kecepatan gerak +22 per level (aktif saat dipakai)",
		"cost": 30,
		"upgrade_base_cost": 28,
		"max_level": GEAR_MAX_LEVEL,
		"accent": Color(0.38, 0.95, 0.85, 1.0),
	},
	{
		"id": "dive_suit",
		"name": "Reinforced Dive Suit",
		"desc": "Durasi kebal hit +0.30d/lv (+1 Max HP di Lv 3 & Lv 5)",
		"cost": 40,
		"upgrade_base_cost": 34,
		"max_level": GEAR_MAX_LEVEL,
		"accent": Color(0.55, 0.82, 1.0, 1.0),
	},
	{
		"id": "sonar_magnet",
		"name": "Sonar Pearl Collector",
		"desc": "Bonus +18% Abyssal Pearls dari musuh & boss per level",
		"cost": 45,
		"upgrade_base_cost": 32,
		"max_level": GEAR_MAX_LEVEL,
		"accent": Color(1.0, 0.90, 0.45, 1.0),
	},
]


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


static func get_weapon_effective_stats(weapon_id: String, level: int) -> Dictionary:
	var base := get_weapon(weapon_id)
	var lvl := clampi(level, 1, WEAPON_MAX_LEVEL)
	var extra_lvl := lvl - 1
	var dmg: int = int(base["damage"]) + extra_lvl * int(base.get("upgrade_dmg_per_lv", 1))
	var rate_mult: float = maxf(0.55, 1.0 - float(extra_lvl) * float(base.get("upgrade_rate_mult", 0.05)))
	var rate: float = maxf(0.08, float(base["fire_rate"]) * rate_mult)
	var spd: float = float(base["bullet_speed"]) + float(extra_lvl) * float(base.get("upgrade_speed_per_lv", 45.0))
	var splash: float = float(base["splash_radius"])
	if splash > 0.0:
		splash += float(extra_lvl) * 14.0
	var pierce: int = int(base["pierce"])
	if pierce > 0 and lvl >= 4:
		pierce += 1
	return {
		"id": base["id"],
		"name": base["name"],
		"category": base["category"],
		"level": lvl,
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
		"weapon_color": base["weapon_color"],
		"bullet_color": base["bullet_color"],
	}


static func get_weapon_upgrade_cost(weapon_id: String, current_level: int) -> int:
	var w := get_weapon(weapon_id)
	var base_cost := int(w.get("upgrade_base_cost", 25))
	return base_cost * maxi(1, current_level)


static func get_gear(gear_id: String) -> Dictionary:
	for g in BATTLE_GEAR:
		if String(g["id"]) == gear_id:
			return g
	return BATTLE_GEAR[0]


static func get_gear_upgrade_cost(gear_id: String, current_level: int) -> int:
	var g := get_gear(gear_id)
	var base_cost := int(g.get("upgrade_base_cost", 30))
	return base_cost * maxi(1, current_level)
