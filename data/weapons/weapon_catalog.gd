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
const GEAR_MAX_LEVEL: int = 5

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
		"damage": 20,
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
		"upgrade_base_cost": 20,
		"upgrade_dmg_per_lv": 5,
		"upgrade_rate_mult": 0.06,
		"upgrade_speed_per_lv": 45.0,
	},

	# ---- 02. SMG ----
	{
		"id": "abyss_vortex_smg",
		"category": "smg",
		"name": "Abyssal Jellyfish Shock SMG",
		"icon_sheet": "res://player/weapons/sprites/smg_jellyfish_sheet.png",
		"icon_region": Rect2(0, 0, 256, 128),
		"desc": "Rapid Bio-Electric • Mag 30 • Maks 240",
		"cost": 55,
		"starter": false,
		"mag_size": 30,
		"max_ammo": 240,
		"reload_time": 1.55,
		"damage": 10,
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
		"upgrade_base_cost": 28,
		"upgrade_dmg_per_lv": 3,
		"upgrade_rate_mult": 0.05,
		"upgrade_speed_per_lv": 55.0,
	},

	# ---- 03. SHOTGUN ----
	{
		"id": "barnacle_flak",
		"category": "shotgun",
		"name": "Abyssal Crustacean Flak Shotgun",
		"icon_sheet": "res://player/weapons/sprites/shotgun_crustacean_sheet.png",
		"icon_region": Rect2(0, 0, 256, 128),
		"desc": "6x Sea-Urchin Flak • Mag 8 • Maks 60",
		"cost": 70,
		"starter": false,
		"mag_size": 8,
		"max_ammo": 60,
		"reload_time": 1.85,
		"damage": 11,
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
		"upgrade_base_cost": 30,
		"upgrade_dmg_per_lv": 3,
		"upgrade_rate_mult": 0.055,
		"upgrade_speed_per_lv": 45.0,
	},

	# ---- 04. SNIPER ----
	{
		"id": "marlin_railgun",
		"category": "sniper",
		"name": "Cyber-Marlin Rail Sniper",
		"icon_sheet": "res://player/weapons/sprites/sniper_marlin_sheet.png",
		"icon_region": Rect2(0, 0, 256, 128),
		"desc": "Piercing Rail Lance • Mag 5 • Maks 30",
		"cost": 95,
		"starter": false,
		"mag_size": 5,
		"max_ammo": 30,
		"reload_time": 2.0,
		"damage": 75,
		"fire_rate": 0.90,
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
		"upgrade_base_cost": 34,
		"upgrade_dmg_per_lv": 20,
		"upgrade_rate_mult": 0.055,
		"upgrade_speed_per_lv": 85.0,
	},

	# ---- 05. BAZOOKA ----
	{
		"id": "thermal_torpedo",
		"category": "bazooka",
		"name": "Abyssal Shark-Jaw Bazooka",
		"icon_sheet": "res://player/weapons/sprites/bazooka_shark_sheet.png",
		"icon_region": Rect2(0, 0, 256, 128),
		"desc": "Shark Torpedo • Ledakan Besar • Mag 1 • Maks 12",
		"cost": 125,
		"starter": false,
		"mag_size": 1,
		"max_ammo": 12,
		"reload_time": 2.2,
		"damage": 120,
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
		"upgrade_base_cost": 38,
		"upgrade_dmg_per_lv": 35,
		"upgrade_rate_mult": 0.05,
		"upgrade_speed_per_lv": 45.0,
	},

	# ---- 06. LASERGUN ----
	{
		"id": "biolume_laser",
		"category": "lasergun",
		"name": "Abyssal Angler Photon Laser",
		"icon_sheet": "res://player/weapons/sprites/laser_angler_sheet.png",
		"icon_region": Rect2(0, 0, 256, 128),
		"desc": "Charge 3s (DMG & Area++) • Overheat 12s",
		"cost": 150,
		"starter": false,
		"is_laser": true,
		"mag_size": 0,
		"max_ammo": 0,
		"reload_time": 0.0,
		"laser_range": 1040.0,
		"beam_width": 10.0,
		"laser_max_beam_width": 44.0,
		"laser_max_charge_time": 3.0,
		"laser_min_damage_mult": 1.0,
		"laser_max_damage_mult": 5.0,
		"laser_charge_move_speed_mult": 0.28,
		"laser_heat_per_second": 24.0,
		"laser_shot_heat": 22.0,
		"laser_cool_rate": 16.0,
		"laser_overheat_cooldown": 12.0,
		"damage": 35,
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
		"upgrade_base_cost": 42,
		"upgrade_dmg_per_lv": 10,
		"upgrade_rate_mult": 0.05,
		"upgrade_speed_per_lv": 0.0,
	},
]

const BATTLE_GEAR: Array[Dictionary] = [
	{
		"id": "rapid_trigger",
		"name": "Rapid Trigger Mod",
		"icon_path": "res://ui/icons/gear_rapid_trigger.png",
		"desc": "+10% Fire Rate / Lv",
		"cost": 35,
		"upgrade_base_cost": 30,
		"max_level": GEAR_MAX_LEVEL,
		"accent": Color(1.0, 0.72, 0.35, 1.0),
	},
	{
		"id": "abyssal_flippers",
		"name": "Abyssal Flippers",
		"icon_path": "res://ui/icons/gear_abyssal_flippers.png",
		"desc": "+22 Move Speed / Lv",
		"cost": 30,
		"upgrade_base_cost": 28,
		"max_level": GEAR_MAX_LEVEL,
		"accent": Color(0.38, 0.95, 0.85, 1.0),
	},
	{
		"id": "dive_suit",
		"name": "Reinforced Dive Suit",
		"icon_path": "res://ui/icons/gear_dive_suit.png",
		"desc": "+0.3s Kebal Hit / Lv  •  +1 HP (Lv 3 & 5)",
		"cost": 40,
		"upgrade_base_cost": 34,
		"max_level": GEAR_MAX_LEVEL,
		"accent": Color(0.55, 0.82, 1.0, 1.0),
	},
	{
		"id": "sonar_magnet",
		"name": "Sonar Pearl Collector",
		"icon_path": "res://ui/icons/gear_sonar_magnet.png",
		"desc": "+18% Bonus Pearls / Lv",
		"cost": 45,
		"upgrade_base_cost": 32,
		"max_level": GEAR_MAX_LEVEL,
		"accent": Color(1.0, 0.90, 0.45, 1.0),
	},
]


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
	var dmg: int = int(base["damage"]) + extra_lvl * int(base.get("upgrade_dmg_per_lv", 1))
	var rate_mult: float = maxf(0.55, 1.0 - float(extra_lvl) * float(base.get("upgrade_rate_mult", 0.05)))
	var rate: float = maxf(0.08, float(base["fire_rate"]) * rate_mult)
	var spd: float = float(base["bullet_speed"]) + float(extra_lvl) * float(base.get("upgrade_speed_per_lv", 45.0))
	var splash: float = float(base["splash_radius"])
	if splash > 0.0:
		splash += float(extra_lvl) * 18.0
	var pierce: int = int(base["pierce"])
	if pierce > 0 and lvl >= 4:
		pierce += 1
	var is_laser: bool = bool(base.get("is_laser", false))
	var laser_range: float = float(base.get("laser_range", 0.0))
	if is_laser and laser_range > 0.0:
		laser_range += float(extra_lvl) * 65.0
	var beam_width: float = float(base.get("beam_width", 10.0))
	var max_beam_width: float = float(base.get("laser_max_beam_width", 44.0))
	if is_laser:
		beam_width += float(extra_lvl) * 1.5
		max_beam_width += float(extra_lvl) * 3.5
	return {
		"id": base["id"],
		"name": base["name"],
		"category": base["category"],
		"scene_path": get_weapon_scene_path(String(base["id"])),
		"level": lvl,
		"mag_size": int(base.get("mag_size", 0)),
		"max_ammo": int(base.get("max_ammo", -1)),
		"reload_time": float(base.get("reload_time", 1.2)),
		"is_laser": is_laser,
		"laser_range": laser_range,
		"beam_width": beam_width,
		"laser_max_beam_width": max_beam_width,
		"laser_max_charge_time": float(base.get("laser_max_charge_time", 3.0)),
		"laser_min_damage_mult": float(base.get("laser_min_damage_mult", 1.0)),
		"laser_max_damage_mult": float(base.get("laser_max_damage_mult", 4.0)),
		"laser_charge_move_speed_mult": float(base.get("laser_charge_move_speed_mult", 0.28)),
		"laser_heat_per_second": float(base.get("laser_heat_per_second", 24.0)),
		"laser_shot_heat": float(base.get("laser_shot_heat", 22.0)),
		"laser_cool_rate": float(base.get("laser_cool_rate", 16.0)),
		"laser_overheat_cooldown": float(base.get("laser_overheat_cooldown", 12.0)),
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


static func get_gear_icon(gear_id: String) -> Texture2D:
	var g := get_gear(gear_id)
	var path := String(g.get("icon_path", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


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
