# Global Achievement Manager & Toast Popup (Autoload: AchievementManager)
extends Node

signal achievement_unlocked(ach_id: String, tier: int)
signal achievements_changed

const SAVE_PATH: String = "user://achievements.cfg"

const CATEGORY_ORDER: Array[String] = [
	"all",
	"story",
	"combat",
	"hazard",
	"economy",
	"hardcore",
]

const CATEGORY_LABELS: Dictionary = {
	"all": "SEMUA",
	"story": "CERITA",
	"combat": "COMBAT",
	"hazard": "HAZARD",
	"economy": "ARMORY & EKONOMI",
	"hardcore": "TANTANGAN",
}

const ACHIEVEMENTS: Array[Dictionary] = [
	# ---- 1. CERITA & PROGRESI ----
	{
		"id": "tutorial_clear",
		"category": "story",
		"title": "Bangkit dari Reruntuhan",
		"desc": "Selesaikan Prolog & Map Tutorial serta selamatkan Finn.",
		"accent": Color(0.38, 0.94, 1.0, 1.0),
	},
	{
		"id": "boss_floor_1",
		"category": "story",
		"title": "Penyelam Bio-Lab",
		"desc": "Kalahkan Armored Crab Sovereign di Level 1.",
		"accent": Color(0.35, 0.92, 0.72, 1.0),
	},
	{
		"id": "boss_floor_2",
		"category": "story",
		"title": "Penakluk Arus Merah",
		"desc": "Kalahkan Duo Jellyfish Boss di Level 2.",
		"accent": Color(1.0, 0.45, 0.38, 1.0),
	},
	{
		"id": "boss_floor_3",
		"category": "story",
		"title": "Cahaya di Kegelapan",
		"desc": "Kalahkan The Light Deceiver di Level 3.",
		"accent": Color(0.78, 0.50, 1.0, 1.0),
	},
	{
		"id": "boss_floor_4",
		"category": "story",
		"title": "Pemburu Zona Toksik",
		"desc": "Kalahkan Abyssal Jaws di Level 4.",
		"accent": Color(0.42, 0.98, 0.48, 1.0),
	},
	{
		"id": "story_ending",
		"category": "story",
		"title": "Janji di Terumbu Karang",
		"desc": "Selesaikan Level 5, selamatkan Elena, dan tuntaskan Ending cerita.",
		"accent": Color(1.0, 0.74, 0.84, 1.0),
	},
	{
		"id": "lore_archivist",
		"category": "story",
		"title": "Arsiparis Abisal",
		"desc": "Kumpulkan dan serahkan seluruh 4 Boss Lore Item kepada Finn.",
		"target": 4,
		"counter": "delivered_lore_count",
		"accent": Color(0.48, 0.96, 1.0, 1.0),
	},

	# ---- 2. COMBAT MASTERY ----
	{
		"id": "no_hit_floor",
		"category": "combat",
		"title": "Et Tidak Kena!",
		"desc": "Selesaikan 1 Lantai penuh (Stage 1–3) tanpa terkena damage sama sekali.",
		"accent": Color(1.0, 0.86, 0.32, 1.0),
	},
	{
		"id": "speedrunner",
		"category": "combat",
		"title": "Speedrunner Laut",
		"desc": "Selesaikan 1 Lantai penuh (Stage 1–3) di bawah 4 menit.",
		"accent": Color(0.32, 0.96, 1.0, 1.0),
	},
	{
		"id": "dash_reflex",
		"category": "combat",
		"title": "Refleks Tentakel",
		"desc": "Hindari 25 serangan atau proyektil musuh menggunakan Dash [SPACE].",
		"target": 25,
		"counter": "dash_dodges",
		"accent": Color(0.45, 0.92, 1.0, 1.0),
	},
	{
		"id": "crit_master",
		"category": "combat",
		"title": "Pukulan Kritis!",
		"desc": "Lakukan 50 Critical Hit (menggunakan Precision Lens).",
		"target": 50,
		"counter": "crit_hits",
		"accent": Color(1.0, 0.78, 0.28, 1.0),
	},
	{
		"id": "clutch_boss",
		"category": "combat",
		"title": "Nyaris Gugur",
		"desc": "Kalahkan Boss saat sisa HP Opus tinggal 1 HP.",
		"accent": Color(1.0, 0.36, 0.42, 1.0),
	},
	{
		"id": "laser_triple",
		"category": "combat",
		"title": "Sinar Foton Penuh",
		"desc": "Kalahkan minimal 3 musuh sekaligus dengan 1 tembakan Full-Charge Laser.",
		"accent": Color(0.48, 1.0, 0.36, 1.0),
	},

	# ---- 3. HAZARD & LINGKUNGAN ----
	{
		"id": "hazard_whirlpool",
		"category": "hazard",
		"title": "Anti Pusaran",
		"desc": "Selesaikan Level 2 tanpa pernah terseret ke pusat Whirlpool.",
		"accent": Color(0.38, 0.88, 1.0, 1.0),
	},
	{
		"id": "angler_hunter",
		"category": "hazard",
		"title": "Pemburu dalam Gelap",
		"desc": "Kalahkan 20 Anglerfish di Level 3 dalam sorotan cahaya lentera.",
		"target": 20,
		"counter": "anglerfish_kills",
		"accent": Color(0.76, 0.52, 1.0, 1.0),
	},
	{
		"id": "hazard_acid",
		"category": "hazard",
		"title": "Anti Korosi",
		"desc": "Selesaikan Level 4 tanpa terkena damage dari Acid Pool.",
		"accent": Color(0.46, 0.98, 0.44, 1.0),
	},
	{
		"id": "hazard_flame",
		"category": "hazard",
		"title": "Kebal Bara Hadal",
		"desc": "Selesaikan Level 5 tanpa terkena semburan Thermal Flame Vent.",
		"accent": Color(1.0, 0.52, 0.22, 1.0),
	},

	# ---- 4. ARMORY, GEAR & EKONOMI ----
	{
		"id": "pearl_collector",
		"category": "economy",
		"title": "Kolektor Mutiara",
		"desc": "Kumpulkan Abyssal Pearls secara bertahap (1.000 → 3.000 → 7.000 → 10.000).",
		"tiers": [1000, 3000, 7000, 10000],
		"counter": "total_pearls",
		"accent": Color(1.0, 0.88, 0.34, 1.0),
	},
	{
		"id": "all_weapons",
		"category": "economy",
		"title": "Pelanggan Setia Shelly",
		"desc": "Miliki seluruh 6 senjata Opus Ocean-Tech di Battle Shop.",
		"target": 6,
		"counter": "max_weapons_owned",
		"accent": Color(0.42, 0.94, 1.0, 1.0),
	},
	{
		"id": "max_weapon",
		"category": "economy",
		"title": "Senjata Puncak",
		"desc": "Upgrade salah satu senjata hingga Level 5 (Maksimal).",
		"accent": Color(1.0, 0.72, 0.30, 1.0),
	},
	{
		"id": "gear_specialist",
		"category": "economy",
		"title": "Spesialis Perlengkapan",
		"desc": "Miliki minimal 10 Battle Gear berbeda dari Battle Shop.",
		"target": 10,
		"counter": "max_gears_owned",
		"accent": Color(0.55, 0.86, 1.0, 1.0),
	},
	{
		"id": "max_diver_upgrade",
		"category": "economy",
		"title": "Penyelam Sempurna",
		"desc": "Maksimalkan salah satu Core Diver Upgrade hingga Level 5.",
		"accent": Color(0.42, 1.0, 0.68, 1.0),
	},

	# ---- 5. TANTANGAN HARDCORE ----
	{
		"id": "pistol_only_floor",
		"category": "hardcore",
		"title": "Cukup Tinta Saja",
		"desc": "Selesaikan 1 Lantai penuh hanya menggunakan Abyssal Nautilus Pistol.",
		"accent": Color(0.36, 0.92, 1.0, 1.0),
	},
	{
		"id": "hard_clear_all",
		"category": "hardcore",
		"title": "Veteran Kedalaman",
		"desc": "Selesaikan seluruh 5 Lantai pada tingkat kesulitan HARD.",
		"target": 5,
		"counter": "hard_floors_count",
		"accent": Color(1.0, 0.62, 0.24, 1.0),
	},
	{
		"id": "nightmare_clear_all",
		"category": "hardcore",
		"title": "Penguasa Palung Hadal",
		"desc": "Selesaikan seluruh 5 Lantai pada tingkat kesulitan NIGHTMARE.",
		"target": 5,
		"counter": "nightmare_floors_count",
		"accent": Color(1.0, 0.28, 0.46, 1.0),
	},
]

# Persistent state
var _unlocked: Dictionary = {}        # id -> bool
var _tiers_unlocked: Dictionary = {}  # id -> int (0..tiers.size())
var _counters: Dictionary = {
	"total_pearls": 0,
	"dash_dodges": 0,
	"crit_hits": 0,
	"anglerfish_kills": 0,
	"delivered_lore_count": 0,
	"max_weapons_owned": 1,
	"max_gears_owned": 0,
	"hard_floors_count": 0,
	"nightmare_floors_count": 0,
}
var _hard_cleared_floors: Array[int] = []
var _nightmare_cleared_floors: Array[int] = []

# Per-floor-run transient flags (reset saat mulai Level baru di Stage 1)
var _run_whirlpool_pulled: bool = false
var _run_acid_damaged: bool = false
var _run_flame_damaged: bool = false
var _run_used_non_pistol: bool = false
var _dash_dodge_cd_msec: int = 0

# Global Toast UI
var _toast_layer: CanvasLayer = null
var _toast_queue: Array[Dictionary] = []
var _showing_toast: bool = false
var _save_timer: Timer = null
var _save_dirty: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = 1.2
	_save_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_save_timer.timeout.connect(_flush_achievements_save)
	add_child(_save_timer)
	load_achievements()
	_setup_toast_layer()


func _notification(what: int) -> void:
	if (what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE) and _save_dirty:
		_flush_achievements_save()


func _flush_achievements_save() -> void:
	_save_dirty = false
	save_achievements()


func request_deferred_save() -> void:
	_save_dirty = true
	if _save_timer:
		_save_timer.start()


func _setup_toast_layer() -> void:
	if _toast_layer != null:
		return
	_toast_layer = CanvasLayer.new()
	_toast_layer.name = "AchievementToastLayer"
	_toast_layer.layer = 120
	add_child(_toast_layer)


# ============================================================
# PERSISTENCE (GLOBAL: user://achievements.cfg)
# ============================================================

func save_achievements() -> void:
	_save_dirty = false
	if _save_timer:
		_save_timer.stop()
	var cfg := ConfigFile.new()
	for k in _unlocked.keys():
		cfg.set_value("unlocked", String(k), bool(_unlocked[k]))
	for k in _tiers_unlocked.keys():
		cfg.set_value("tiers", String(k), int(_tiers_unlocked[k]))
	for k in _counters.keys():
		cfg.set_value("counters", String(k), int(_counters[k]))
	cfg.set_value("clears", "hard_floors", _hard_cleared_floors)
	cfg.set_value("clears", "nightmare_floors", _nightmare_cleared_floors)
	cfg.save(SAVE_PATH)


func load_achievements() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	if cfg.has_section("unlocked"):
		for k in cfg.get_section_keys("unlocked"):
			_unlocked[String(k)] = bool(cfg.get_value("unlocked", k, false))
	if cfg.has_section("tiers"):
		for k in cfg.get_section_keys("tiers"):
			_tiers_unlocked[String(k)] = int(cfg.get_value("tiers", k, 0))
	if cfg.has_section("counters"):
		for k in cfg.get_section_keys("counters"):
			_counters[String(k)] = int(cfg.get_value("counters", k, 0))

	_hard_cleared_floors.clear()
	var hf: Variant = cfg.get_value("clears", "hard_floors", [])
	if hf is Array:
		for v in hf:
			var fl := int(v)
			if fl >= 1 and fl <= 5 and not _hard_cleared_floors.has(fl):
				_hard_cleared_floors.append(fl)
	_counters["hard_floors_count"] = _hard_cleared_floors.size()

	_nightmare_cleared_floors.clear()
	var nf: Variant = cfg.get_value("clears", "nightmare_floors", [])
	if nf is Array:
		for v in nf:
			var fl := int(v)
			if fl >= 1 and fl <= 5 and not _nightmare_cleared_floors.has(fl):
				_nightmare_cleared_floors.append(fl)
	_counters["nightmare_floors_count"] = _nightmare_cleared_floors.size()


# ============================================================
# QUERY HELPERS (UNTUK ACHIEVEMENTS MENU)
# ============================================================

func get_achievement_def(ach_id: String) -> Dictionary:
	for a in ACHIEVEMENTS:
		if String(a["id"]) == ach_id:
			return a
	return {}


func is_unlocked(ach_id: String) -> bool:
	var def := get_achievement_def(ach_id)
	if def.has("tiers"):
		var tiers: Array = def["tiers"]
		return int(_tiers_unlocked.get(ach_id, 0)) >= tiers.size()
	return bool(_unlocked.get(ach_id, false))


func get_unlocked_tier(ach_id: String) -> int:
	return int(_tiers_unlocked.get(ach_id, 0))


func get_counter(counter_key: String) -> int:
	return int(_counters.get(counter_key, 0))


func get_achievement_progress(ach_id: String) -> Dictionary:
	var def := get_achievement_def(ach_id)
	if def.is_empty():
		return {}

	if def.has("tiers"):
		var tiers: Array = def["tiers"]
		var cur_val := get_counter(String(def.get("counter", "")))
		var cur_tier := get_unlocked_tier(ach_id)
		var max_tier := tiers.size()
		var fully_done := cur_tier >= max_tier
		var next_target := int(tiers[mini(cur_tier, max_tier - 1)])
		return {
			"is_tiered": true,
			"tier": cur_tier,
			"max_tier": max_tier,
			"tiers": tiers,
			"current": cur_val,
			"target": next_target,
			"unlocked": cur_tier > 0,
			"completed": fully_done,
		}

	var done := bool(_unlocked.get(ach_id, false))
	var target := int(def.get("target", 1))
	var counter_key := String(def.get("counter", ""))
	var cur := target if done else (mini(target, get_counter(counter_key)) if not counter_key.is_empty() else 0)
	return {
		"is_tiered": false,
		"tier": 1 if done else 0,
		"max_tier": 1,
		"current": cur,
		"target": target,
		"unlocked": done,
		"completed": done,
	}


func get_summary() -> Dictionary:
	var total := ACHIEVEMENTS.size()
	var completed := 0
	var partial := 0
	for a in ACHIEVEMENTS:
		var prog := get_achievement_progress(String(a["id"]))
		if bool(prog.get("completed", false)):
			completed += 1
		elif bool(prog.get("unlocked", false)):
			partial += 1
	return {
		"completed": completed,
		"partial": partial,
		"total": total,
	}


# ============================================================
# UNLOCK & PROGRESS CORE
# ============================================================

func _unlock(ach_id: String, show_toast: bool = true) -> void:
	if bool(_unlocked.get(ach_id, false)):
		return
	var def := get_achievement_def(ach_id)
	if def.is_empty():
		return

	_unlocked[ach_id] = true
	save_achievements()

	achievement_unlocked.emit(ach_id, 1)
	achievements_changed.emit()

	if show_toast:
		_enqueue_toast(
			String(def["title"]),
			String(def["desc"]),
			def.get("accent", Color(1.0, 0.86, 0.34, 1.0))
		)


func _check_tiered_achievement(ach_id: String, show_toast: bool = true) -> void:
	var def := get_achievement_def(ach_id)
	if def.is_empty() or not def.has("tiers"):
		return
	var tiers: Array = def["tiers"]
	var cur_val := get_counter(String(def.get("counter", "")))
	var cur_tier := int(_tiers_unlocked.get(ach_id, 0))
	var changed := false

	while cur_tier < tiers.size() and cur_val >= int(tiers[cur_tier]):
		cur_tier += 1
		_tiers_unlocked[ach_id] = cur_tier
		changed = true
		var tier_target := int(tiers[cur_tier - 1])
		achievement_unlocked.emit(ach_id, cur_tier)
		if show_toast:
			var roman_tiers: PackedStringArray = PackedStringArray(["I", "II", "III", "IV"])
			var roman: String = roman_tiers[clampi(cur_tier - 1, 0, roman_tiers.size() - 1)]
			_enqueue_toast(
				"%s — TIER %s" % [String(def["title"]), roman],
				"Berhasil mengumpulkan total %s Abyssal Pearls!" % _format_number(tier_target),
				def.get("accent", Color(1.0, 0.88, 0.34, 1.0))
			)

	if cur_tier >= tiers.size():
		_unlocked[ach_id] = true

	if changed:
		save_achievements()
		achievements_changed.emit()


func _format_number(n: int) -> String:
	var s := str(n)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "." + out
		out = s[i] + out
		count += 1
	return out


func _set_max_counter(counter_key: String, val: int) -> bool:
	var prev := int(_counters.get(counter_key, 0))
	if val > prev:
		_counters[counter_key] = val
		return true
	return false


func _add_counter(counter_key: String, delta: int) -> int:
	var next_val := maxi(0, int(_counters.get(counter_key, 0)) + delta)
	_counters[counter_key] = next_val
	return next_val


# ============================================================
# GAMEPLAY HOOKS
# ============================================================

func sync_from_current_slot() -> void:
	var changed := false
	if is_instance_valid(GameState):
		if GameState.prologue_completed and not bool(_unlocked.get("tutorial_clear", false)):
			_unlock("tutorial_clear", false)
		if _set_max_counter("total_pearls", GameState.currency):
			changed = true
			_check_tiered_achievement("pearl_collector", false)
		var owned_w := GameState.owned_weapons.size()
		if _set_max_counter("max_weapons_owned", owned_w):
			changed = true
		if owned_w >= WeaponCatalog.WEAPONS.size():
			_unlock("all_weapons", false)
		for lvl_v in GameState.owned_weapons.values():
			if int(lvl_v) >= WeaponCatalog.WEAPON_MAX_LEVEL:
				_unlock("max_weapon", false)
				break
		var owned_g := 0
		for gv in GameState.shop_gear.values():
			if int(gv) >= 1:
				owned_g += 1
		if _set_max_counter("max_gears_owned", owned_g):
			changed = true
		if owned_g >= 10:
			_unlock("gear_specialist", false)
		for uv in GameState.upgrade_levels.values():
			if int(uv) >= 5:
				_unlock("max_diver_upgrade", false)
				break
	if is_instance_valid(LobbyProgressState):
		var del_cnt := 0
		for item_id in LobbyProgressState.delivered_lore_items:
			if LobbyProgressState._is_finn_deliverable_item(item_id):
				del_cnt += 1
		if _set_max_counter("delivered_lore_count", del_cnt):
			changed = true
		if del_cnt >= 4:
			_unlock("lore_archivist", false)
		if LobbyProgressState.ending_completed:
			_unlock("story_ending", false)
		var unlocked_fl := LobbyProgressState.current_unlocked_floor
		for fl_i in range(1, mini(unlocked_fl, 5)):
			_unlock("boss_floor_%d" % fl_i, false)
	if changed:
		save_achievements()
		achievements_changed.emit()


func on_tutorial_completed() -> void:
	_unlock("tutorial_clear", true)


func on_pearls_earned(amount: int) -> void:
	if amount <= 0:
		return
	_add_counter("total_pearls", amount)
	_check_tiered_achievement("pearl_collector", true)
	request_deferred_save()
	achievements_changed.emit()


func on_weapon_purchased(owned_count: int) -> void:
	if _set_max_counter("max_weapons_owned", owned_count):
		save_achievements()
		achievements_changed.emit()
	if owned_count >= WeaponCatalog.WEAPONS.size():
		_unlock("all_weapons", true)


func on_weapon_upgraded(new_level: int) -> void:
	if new_level >= WeaponCatalog.WEAPON_MAX_LEVEL:
		_unlock("max_weapon", true)


func on_gear_purchased(owned_count: int) -> void:
	if _set_max_counter("max_gears_owned", owned_count):
		save_achievements()
		achievements_changed.emit()
	if owned_count >= 10:
		_unlock("gear_specialist", true)


func on_diver_upgrade_purchased(new_level: int, max_level: int = 5) -> void:
	if new_level >= max_level:
		_unlock("max_diver_upgrade", true)


func on_lore_delivered(delivered_count: int) -> void:
	if _set_max_counter("delivered_lore_count", delivered_count):
		save_achievements()
		achievements_changed.emit()
	if delivered_count >= 4:
		_unlock("lore_archivist", true)


func on_ending_completed() -> void:
	_unlock("story_ending", true)


func on_floor_run_started(_level_id: int) -> void:
	_run_whirlpool_pulled = false
	_run_acid_damaged = false
	_run_flame_damaged = false
	_run_used_non_pistol = false


func on_weapon_fired(weapon_id: String) -> void:
	if not weapon_id.is_empty() and weapon_id != "ink_carbine":
		_run_used_non_pistol = true


func on_dash_dodge() -> void:
	var now := Time.get_ticks_msec()
	if now - _dash_dodge_cd_msec < 260:
		return
	_dash_dodge_cd_msec = now
	var total := _add_counter("dash_dodges", 1)
	if total >= 25:
		_unlock("dash_reflex", true)
	else:
		request_deferred_save()
		achievements_changed.emit()


func on_crit_hit() -> void:
	var total := _add_counter("crit_hits", 1)
	if total >= 50:
		_unlock("crit_master", true)
	elif total % 5 == 0:
		request_deferred_save()
		achievements_changed.emit()


func on_anglerfish_killed() -> void:
	var total := _add_counter("anglerfish_kills", 1)
	if total >= 20:
		_unlock("angler_hunter", true)
	else:
		request_deferred_save()
		achievements_changed.emit()


func on_full_charge_laser_kills(kill_count: int) -> void:
	if kill_count >= 3:
		_unlock("laser_triple", true)


func on_whirlpool_pulled() -> void:
	_run_whirlpool_pulled = true


func on_acid_damaged() -> void:
	_run_acid_damaged = true


func on_flame_damaged() -> void:
	_run_flame_damaged = true


func on_boss_defeated(level_id: int, player_hp: int, damage_taken: int, elapsed_sec: float, difficulty: int) -> void:
	match level_id:
		1:
			_unlock("boss_floor_1", true)
		2:
			_unlock("boss_floor_2", true)
			if not _run_whirlpool_pulled:
				_unlock("hazard_whirlpool", true)
		3:
			_unlock("boss_floor_3", true)
		4:
			_unlock("boss_floor_4", true)
			if not _run_acid_damaged:
				_unlock("hazard_acid", true)
		5:
			if not _run_flame_damaged:
				_unlock("hazard_flame", true)

	if damage_taken <= 0:
		_unlock("no_hit_floor", true)
	if elapsed_sec > 1.0 and elapsed_sec < 240.0:
		_unlock("speedrunner", true)
	if player_hp == 1:
		_unlock("clutch_boss", true)
	if not _run_used_non_pistol:
		_unlock("pistol_only_floor", true)

	if difficulty >= GameState.Difficulty.HARD and level_id >= 1 and level_id <= 5:
		if not _hard_cleared_floors.has(level_id):
			_hard_cleared_floors.append(level_id)
			_counters["hard_floors_count"] = _hard_cleared_floors.size()
			save_achievements()
			achievements_changed.emit()
		if _hard_cleared_floors.size() >= 5:
			_unlock("hard_clear_all", true)

	if difficulty >= GameState.Difficulty.NIGHTMARE and level_id >= 1 and level_id <= 5:
		if not _nightmare_cleared_floors.has(level_id):
			_nightmare_cleared_floors.append(level_id)
			_counters["nightmare_floors_count"] = _nightmare_cleared_floors.size()
			save_achievements()
			achievements_changed.emit()
		if _nightmare_cleared_floors.size() >= 5:
			_unlock("nightmare_clear_all", true)


# ============================================================
# ACHIEVEMENT TOAST POPUP
# ============================================================

func _enqueue_toast(title: String, desc: String, accent: Color) -> void:
	_toast_queue.append({
		"title": title,
		"desc": desc,
		"accent": accent,
	})
	if not _showing_toast:
		_show_next_toast()


func _show_next_toast() -> void:
	if _toast_queue.is_empty() or _toast_layer == null or not is_instance_valid(_toast_layer):
		_showing_toast = false
		return
	_showing_toast = true
	var item: Dictionary = _toast_queue.pop_front()
	var gold_accent := Color(1.0, 0.84, 0.28, 1.0)
	var title_font := Color(1.0, 0.94, 0.64, 1.0)
	var desc_font := Color(0.98, 0.92, 0.72, 0.95)
	var font_outline := Color(0.02, 0.08, 0.16, 1.0)

	if is_instance_valid(SfxManager):
		SfxManager.play("achievement_unlock", -5.0, 1.0, 1.0, 120)

	var toast_w := 396.0
	var toast_min_h := 84.0
	var text_col_w := toast_w - 28.0 - 12.0 - 40.0

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size = Vector2(toast_w, toast_min_h)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.024, 0.058, 0.105, 0.96)
	sb.border_color = gold_accent
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.60)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0.0, 3.0)
	panel.add_theme_stylebox_override("panel", sb)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)

	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(40, 40)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(gold_accent.r, gold_accent.g, gold_accent.b, 0.22)
	bsb.border_color = gold_accent
	bsb.set_border_width_all(2)
	bsb.set_corner_radius_all(20)
	badge.add_theme_stylebox_override("panel", bsb)
	var icon_lbl := Label.new()
	icon_lbl.text = "★"
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon_lbl.add_theme_font_size_override("font_size", 21)
	icon_lbl.add_theme_color_override("font_color", title_font)
	icon_lbl.add_theme_color_override("font_outline_color", font_outline)
	icon_lbl.add_theme_constant_override("outline_size", 2)
	icon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(icon_lbl)
	row.add_child(badge)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 1)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)

	var header := Label.new()
	header.text = "PENCAPAIAN TERBUKA!"
	header.add_theme_font_size_override("font_size", 11)
	header.add_theme_color_override("font_color", gold_accent)
	header.add_theme_color_override("font_outline_color", font_outline)
	header.add_theme_constant_override("outline_size", 2)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(header)

	var title_lbl := Label.new()
	title_lbl.text = String(item["title"])
	title_lbl.custom_minimum_size = Vector2(text_col_w, 0.0)
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.add_theme_font_size_override("font_size", 16)
	title_lbl.add_theme_color_override("font_color", title_font)
	title_lbl.add_theme_color_override("font_outline_color", font_outline)
	title_lbl.add_theme_constant_override("outline_size", 3)
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(title_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = String(item["desc"])
	desc_lbl.custom_minimum_size = Vector2(text_col_w, 0.0)
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_constant_override("line_spacing", 1)
	desc_lbl.add_theme_font_size_override("font_size", 12)
	desc_lbl.add_theme_color_override("font_color", desc_font)
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(desc_lbl)

	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_top = 20.0
	panel.offset_left = 40.0
	panel.offset_right = 40.0 + toast_w
	panel.modulate.a = 0.0
	_toast_layer.add_child(panel)
	panel.reset_size()
	panel.offset_bottom = panel.offset_top + maxf(toast_min_h, panel.get_combined_minimum_size().y)

	var target_left := -toast_w - 22.0
	var target_right := -22.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(panel, "offset_left", target_left, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(panel, "offset_right", target_right, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(panel, "modulate:a", 1.0, 0.24)
	tw.tween_interval(3.0)
	tw.tween_property(panel, "offset_left", 40.0, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(panel, "offset_right", 40.0 + toast_w, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(panel, "modulate:a", 0.0, 0.26)
	await tw.finished

	if is_instance_valid(panel):
		panel.queue_free()
	_show_next_toast()
