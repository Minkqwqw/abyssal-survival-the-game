extends CanvasLayer

signal menu_closed

const PORTRAIT_TEX: Texture2D = preload("res://assets/sprites/player_idle_sheet.png")
const PEARL_TEX: Texture2D = preload("res://ui/main_menu/assets/pearl_orb.png")

@onready var close_btn: TextureButton = $CenterRoot/PanelBg/CloseButton
@onready var pearls_label: Label = $CenterRoot/PanelBg/HeaderPearlBar/PearlsLabel

# Left Column (Profile)
@onready var portrait_rect: TextureRect = $CenterRoot/PanelBg/BodySplit/LeftProfileCol/ProfileCard/ProfileHBox/PortraitFrame/PortraitRect
@onready var diver_rank_label: Label = $CenterRoot/PanelBg/BodySplit/LeftProfileCol/ProfileCard/ProfileHBox/DiverInfo/DiverRankLabel
@onready var progress_label: Label = $CenterRoot/PanelBg/BodySplit/LeftProfileCol/ProfileCard/ProfileHBox/DiverInfo/ProgressLabel
@onready var stats_label: Label = $CenterRoot/PanelBg/BodySplit/LeftProfileCol/StatsCard/StatsVBox/StatsLabel
@onready var primary_option: OptionButton = $CenterRoot/PanelBg/BodySplit/LeftProfileCol/LoadoutCard/LoadoutVBox/PrimaryOption
@onready var secondary_option: OptionButton = $CenterRoot/PanelBg/BodySplit/LeftProfileCol/LoadoutCard/LoadoutVBox/SecondaryOption
@onready var loadout_label: Label = $CenterRoot/PanelBg/BodySplit/LeftProfileCol/LoadoutCard/LoadoutVBox/LoadoutLabel
@onready var swap_weapon_btn: Button = $CenterRoot/PanelBg/BodySplit/LeftProfileCol/LoadoutCard/LoadoutVBox/SwapWeaponBtn

# Right Column (Inventory)
@onready var tab_weapons_btn: Button = $CenterRoot/PanelBg/BodySplit/RightInventoryCol/MainTabsRow/TabWeaponsBtn
@onready var tab_gear_btn: Button = $CenterRoot/PanelBg/BodySplit/RightInventoryCol/MainTabsRow/TabGearBtn
@onready var category_row: HBoxContainer = $CenterRoot/PanelBg/BodySplit/RightInventoryCol/CategoryFilterRow
@onready var inventory_list: VBoxContainer = $CenterRoot/PanelBg/BodySplit/RightInventoryCol/ScrollContainer/InventoryList
@onready var feedback_label: Label = $CenterRoot/PanelBg/FeedbackLabel

var _current_tab: String = "weapons"
var _weapon_cat_filter: String = "all"
var _cat_buttons: Dictionary = {}
var _paused_by_self: bool = false
var _primary_option_ids: Array[String] = []
var _secondary_option_ids: Array[String] = []
var _updating_dropdowns: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if is_instance_valid(StageManager) and StageManager.is_in_gameplay() and not get_tree().paused:
		get_tree().paused = true
		_paused_by_self = true

	if close_btn:
		close_btn.pressed.connect(_close)
		close_btn.mouse_entered.connect(func(): close_btn.modulate = Color(0.70, 0.72, 0.78, 1.0))
		close_btn.mouse_exited.connect(func(): close_btn.modulate = Color.WHITE)
		close_btn.button_down.connect(func(): close_btn.modulate = Color(0.52, 0.55, 0.62, 1.0))
		close_btn.button_up.connect(func(): close_btn.modulate = Color(0.70, 0.72, 0.78, 1.0))
	if swap_weapon_btn:
		swap_weapon_btn.pressed.connect(_on_swap_weapon_pressed)
	if primary_option:
		primary_option.item_selected.connect(_on_primary_option_selected)
		_style_option_btn(primary_option, Color(0.42, 0.96, 1.0, 1.0))
	if secondary_option:
		secondary_option.item_selected.connect(_on_secondary_option_selected)
		_style_option_btn(secondary_option, Color(1.0, 0.84, 0.42, 1.0))

	if tab_weapons_btn:
		tab_weapons_btn.pressed.connect(func(): _select_tab("weapons"))
	if tab_gear_btn:
		tab_gear_btn.pressed.connect(func(): _select_tab("gear"))

	if portrait_rect:
		var atlas := AtlasTexture.new()
		atlas.atlas = PORTRAIT_TEX
		atlas.region = Rect2(0, 0, 134, 130)
		portrait_rect.texture = atlas
		portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	if is_instance_valid(GameState):
		if not GameState.currency_changed.is_connected(_on_currency_changed):
			GameState.currency_changed.connect(_on_currency_changed)
		if not GameState.shop_inventory_changed.is_connected(_refresh_all):
			GameState.shop_inventory_changed.connect(_refresh_all)
		if GameState.has_signal("loadout_changed") and not GameState.loadout_changed.is_connected(_refresh_all):
			GameState.loadout_changed.connect(_refresh_all)

	_build_category_filters()
	_select_tab("weapons")


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_I:
		_close()
		get_viewport().set_input_as_handled()


func _build_category_filters() -> void:
	if category_row == null:
		return
	for child in category_row.get_children():
		child.queue_free()
	_cat_buttons.clear()

	var filters: Array[Dictionary] = [
		{"id": "all", "label": "Semua"},
		{"id": "owned", "label": "Dimiliki"},
	]
	for cid in WeaponCatalog.CATEGORY_ORDER:
		filters.append({"id": cid, "label": WeaponCatalog.get_category_name(cid)})

	for f in filters:
		var cid: String = f["id"]
		var btn := Button.new()
		btn.text = f["label"]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 32)
		btn.add_theme_font_size_override("font_size", 12)
		btn.pressed.connect(func():
			_weapon_cat_filter = cid
			_refresh_inventory_list()
			_refresh_category_buttons()
		)
		category_row.add_child(btn)
		_cat_buttons[cid] = btn


func _select_tab(tab_name: String) -> void:
	_current_tab = tab_name
	if category_row:
		category_row.visible = (tab_name == "weapons")
	_refresh_all()


func _on_currency_changed(_val: int) -> void:
	_refresh_profile()


func _on_swap_weapon_pressed() -> void:
	if is_instance_valid(GameState):
		if GameState.swap_active_weapon():
			var stats := GameState.get_active_weapon_stats()
			_set_feedback("Senjata aktif ditukar ke %s!" % String(stats["name"]), Color(0.45, 1.0, 0.80, 1.0))
		else:
			_set_feedback("Pasang Senjata Secondary terlebih dahulu untuk menukar dengan [Q].", Color(1.0, 0.85, 0.42, 1.0))


func _on_primary_option_selected(idx: int) -> void:
	if _updating_dropdowns or not is_instance_valid(GameState):
		return
	if idx < 0 or idx >= _primary_option_ids.size():
		return
	var wid := _primary_option_ids[idx]
	if GameState.equip_primary_weapon(wid):
		var w := WeaponCatalog.get_weapon(wid)
		_set_feedback("%s dipilih sebagai Senjata Primary!" % String(w["name"]), Color(0.45, 1.0, 0.78, 1.0))


func _on_secondary_option_selected(idx: int) -> void:
	if _updating_dropdowns or not is_instance_valid(GameState):
		return
	if idx < 0 or idx >= _secondary_option_ids.size():
		return
	var wid := _secondary_option_ids[idx]
	if wid.is_empty():
		GameState.equip_secondary_weapon("")
		_set_feedback("Senjata Secondary dilepas.", Color(0.85, 0.92, 1.0, 1.0))
	elif GameState.equip_secondary_weapon(wid):
		var w := WeaponCatalog.get_weapon(wid)
		_set_feedback("%s dipilih sebagai Senjata Secondary (Tekan [Q] saat battle)!" % String(w["name"]), Color(0.45, 0.96, 1.0, 1.0))


func _make_colored_box(bg: Color, border: Color, radius: int = 7, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


func _style_option_btn(opt: OptionButton, accent: Color) -> void:
	if opt == null:
		return
	var base_bg := accent.darkened(0.52)
	base_bg.a = 0.98
	var hover_bg := base_bg.darkened(0.32)
	var pressed_bg := base_bg.darkened(0.48)
	var dis_bg := Color(0.10, 0.14, 0.20, 0.85)
	var border_col := accent.lightened(0.12)

	opt.add_theme_stylebox_override("normal", _make_colored_box(base_bg, border_col, 7, 2))
	opt.add_theme_stylebox_override("hover", _make_colored_box(hover_bg, border_col.darkened(0.15), 7, 2))
	opt.add_theme_stylebox_override("pressed", _make_colored_box(pressed_bg, border_col.darkened(0.28), 7, 2))
	opt.add_theme_stylebox_override("disabled", _make_colored_box(dis_bg, Color(0.28, 0.34, 0.42, 0.6), 7, 2))
	opt.add_theme_stylebox_override("focus", _make_colored_box(base_bg, border_col, 7, 2))
	opt.add_theme_color_override("font_color", Color(0.98, 1.0, 1.0, 1.0))
	opt.add_theme_color_override("font_hover_color", Color(0.92, 0.98, 1.0, 1.0))
	opt.add_theme_color_override("font_disabled_color", Color(0.62, 0.68, 0.74, 0.85))
	opt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _refresh_all() -> void:
	_refresh_tab_buttons()
	_refresh_category_buttons()
	_refresh_profile()
	_refresh_inventory_list()


func _style_toggle_btn(btn: Button, active: bool, accent: Color = Color(0.42, 0.96, 1.0, 1.0)) -> void:
	if btn == null:
		return
	var base_bg := accent.darkened(0.36) if active else accent.darkened(0.66)
	base_bg.a = 0.98 if active else 0.92
	var hover_bg := base_bg.darkened(0.32)
	var pressed_bg := base_bg.darkened(0.48)
	var dis_bg := Color(0.12, 0.16, 0.22, 0.82) if not active else accent.darkened(0.44)
	var border_col := accent.lightened(0.18) if active else accent.darkened(0.14)
	border_col.a = 1.0 if active else 0.85

	btn.add_theme_stylebox_override("normal", _make_colored_box(base_bg, border_col, 7, 2))
	btn.add_theme_stylebox_override("hover", _make_colored_box(hover_bg, border_col.darkened(0.15), 7, 2))
	btn.add_theme_stylebox_override("pressed", _make_colored_box(pressed_bg, border_col.darkened(0.30), 7, 2))
	btn.add_theme_stylebox_override("disabled", _make_colored_box(dis_bg, border_col.darkened(0.25) if active else Color(0.28, 0.34, 0.42, 0.55), 7, 2))
	btn.add_theme_stylebox_override("focus", _make_colored_box(base_bg, border_col, 7, 2))
	btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0) if active else Color(0.90, 0.96, 1.0, 0.96))
	btn.add_theme_color_override("font_hover_color", Color(0.92, 0.98, 1.0, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.84, 1.0, 0.92, 0.96) if active else Color(0.58, 0.64, 0.72, 0.82))
	btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if btn.disabled else Control.CURSOR_POINTING_HAND


func _refresh_tab_buttons() -> void:
	_style_toggle_btn(tab_weapons_btn, _current_tab == "weapons", Color(0.38, 0.94, 1.0, 1.0))
	_style_toggle_btn(tab_gear_btn, _current_tab == "gear", Color(1.0, 0.84, 0.40, 1.0))


func _refresh_category_buttons() -> void:
	for cid in _cat_buttons:
		var c_accent: Color = Color(0.38, 0.94, 1.0, 1.0)
		if cid == "owned":
			c_accent = Color(0.36, 0.96, 0.68, 1.0)
		elif WeaponCatalog.CATEGORY_META.has(cid):
			c_accent = WeaponCatalog.CATEGORY_META[cid].get("accent", c_accent)
		_style_toggle_btn(_cat_buttons[cid], _weapon_cat_filter == cid, c_accent)


func _refresh_profile() -> void:
	if not is_instance_valid(GameState):
		return
	if pearls_label:
		pearls_label.text = "Abyssal Pearls: %d" % GameState.currency

	var max_lvl := StageManager.max_unlocked_level if is_instance_valid(StageManager) else GameState.unlocked_floors
	var total_lvl := StageManager.TOTAL_LEVELS if is_instance_valid(StageManager) else 5
	var owned_w_count := GameState.owned_weapons.size()
	var rank_name := "Recruit Diver"
	if max_lvl >= 5 or owned_w_count >= 8:
		rank_name = "Hadal Sovereign"
	elif max_lvl >= 4 or owned_w_count >= 6:
		rank_name = "Abyssal Commander"
	elif max_lvl >= 3 or owned_w_count >= 4:
		rank_name = "Trench Specialist"
	elif max_lvl >= 2 or owned_w_count >= 2:
		rank_name = "Reef Vanguard"

	if diver_rank_label:
		diver_rank_label.text = "OPUS — %s" % rank_name
	if progress_label:
		progress_label.text = "Floor Terbuka: %d / %d\nDifficulty: %s\nSenjata Dimiliki: %d / %d" % [
			max_lvl,
			total_lvl,
			GameState.get_difficulty_name(),
			owned_w_count,
			WeaponCatalog.WEAPONS.size(),
		]

	var max_hp := 5 + GameState.get_max_health_bonus()
	var move_spd := 250.0 + GameState.get_move_speed_bonus()
	var dash_cd := 2.0 * GameState.get_dash_cooldown_multiplier()
	var hit_imm := 1.0 + GameState.get_hit_immunity_bonus()
	var pearl_pct := roundi((GameState.get_pearl_bonus_multiplier() - 1.0) * 100.0)
	var fire_bonus_pct := roundi((1.0 - GameState.get_fire_rate_multiplier()) * 100.0)
	var active_w := GameState.get_active_weapon_stats()
	var total_dmg := int(active_w["damage"]) + GameState.get_attack_damage_bonus()

	if stats_label:
		stats_label.text = (
			"Max HP: %d    |    Move Speed: %.0f\n"
			+ "Dash CD: %.2fs    |    Hit Immune: %.2fs\n"
			+ "Fire Rate Mod: +%d%%    |    Bonus Pearls: +%d%%\n"
			+ "Damage Aktif: %d%s    |    Peluru: %.0f px/s"
		) % [
			max_hp,
			move_spd,
			dash_cd,
			hit_imm,
			fire_bonus_pct,
			pearl_pct,
			total_dmg,
			(" x%d" % int(active_w["pellets"])) if int(active_w["pellets"]) > 1 else ((" x%d burst" % int(active_w["burst_count"])) if int(active_w["burst_count"]) > 1 else ""),
			float(active_w["bullet_speed"]) + GameState.get_bullet_speed_bonus(),
		]

	_refresh_weapon_dropdowns()

	if loadout_label:
		var active_slot_text := "Primary" if GameState.active_weapon_slot == 0 else "Secondary"
		var gear_names: Array[String] = []
		for gid in GameState.equipped_gear:
			if GameState.owns_gear(gid):
				var g := WeaponCatalog.get_gear(gid)
				gear_names.append("%s Lv.%d" % [String(g["name"]), GameState.get_gear_level(gid)])
		var gear_line := ", ".join(gear_names) if not gear_names.is_empty() else "Belum ada gear terpasang"
		var hint_line := "\nTip: Beli senjata baru di Battle Shop agar bisa dipilih di sini." if owned_w_count <= 1 else ""

		loadout_label.text = (
			"Slot Aktif: %s\n"
			+ "Gear Aktif: %s%s"
		) % [
			active_slot_text,
			gear_line,
			hint_line,
		]

	if swap_weapon_btn:
		var can_swap := not GameState.equipped_secondary_weapon.is_empty() and GameState.owns_weapon(GameState.equipped_secondary_weapon)
		swap_weapon_btn.disabled = not can_swap
		swap_weapon_btn.text = "Tukar Senjata Aktif [Q]" if can_swap else "Pasang Secondary untuk [Q]"
		_style_toggle_btn(swap_weapon_btn, can_swap, Color(0.45, 0.98, 0.78, 1.0))


func _refresh_weapon_dropdowns() -> void:
	if not is_instance_valid(GameState):
		return
	_updating_dropdowns = true

	var owned_list: Array[Dictionary] = []
	for w in WeaponCatalog.WEAPONS:
		if GameState.owns_weapon(String(w["id"])):
			owned_list.append(w)

	if primary_option:
		primary_option.clear()
		_primary_option_ids.clear()
		var sel_idx := 0
		for w in owned_list:
			var wid: String = w["id"]
			var lv := GameState.get_weapon_level(wid)
			var tag := " [AKTIF]" if (GameState.equipped_primary_weapon == wid and GameState.active_weapon_slot == 0) else ""
			primary_option.add_item("%s (Lv.%d)%s" % [String(w["name"]), lv, tag])
			_primary_option_ids.append(wid)
			if wid == GameState.equipped_primary_weapon:
				sel_idx = _primary_option_ids.size() - 1
		if _primary_option_ids.size() > 0:
			primary_option.select(sel_idx)
		primary_option.disabled = (_primary_option_ids.size() <= 1)

	if secondary_option:
		secondary_option.clear()
		_secondary_option_ids.clear()
		if owned_list.size() <= 1:
			secondary_option.add_item("— Beli senjata lain di Battle Shop —")
			_secondary_option_ids.append("")
			secondary_option.select(0)
			secondary_option.disabled = true
		else:
			secondary_option.disabled = false
			secondary_option.add_item("— Tidak Dipasang —")
			_secondary_option_ids.append("")
			var sec_sel := 0
			for w in owned_list:
				var wid: String = w["id"]
				if wid == GameState.equipped_primary_weapon:
					continue
				var lv := GameState.get_weapon_level(wid)
				var tag := " [AKTIF]" if (GameState.equipped_secondary_weapon == wid and GameState.active_weapon_slot == 1) else ""
				secondary_option.add_item("%s (Lv.%d)%s" % [String(w["name"]), lv, tag])
				_secondary_option_ids.append(wid)
				if wid == GameState.equipped_secondary_weapon:
					sec_sel = _secondary_option_ids.size() - 1
			secondary_option.select(sec_sel)

	_updating_dropdowns = false


func _refresh_inventory_list() -> void:
	if inventory_list == null or not is_instance_valid(GameState):
		return
	for child in inventory_list.get_children():
		child.queue_free()

	match _current_tab:
		"weapons":
			_populate_weapons_tab()
		"gear":
			_populate_gear_tab()


func _make_card_style(owned: bool, highlighted: bool = false, accent: Color = Color(0.28, 0.72, 0.88, 0.65)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if highlighted:
		sb.bg_color = Color(0.06, 0.18, 0.26, 0.92)
		sb.border_color = accent
	elif owned:
		sb.bg_color = Color(0.03, 0.09, 0.16, 0.86)
		sb.border_color = Color(0.24, 0.66, 0.84, 0.65)
	else:
		sb.bg_color = Color(0.02, 0.05, 0.09, 0.65)
		sb.border_color = Color(0.22, 0.28, 0.34, 0.45)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _add_section_header(text: String, color: Color) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", color)
	inventory_list.add_child(lbl)


func _populate_weapons_tab() -> void:
	var raw_weapons: Array[Dictionary] = []
	if _weapon_cat_filter == "owned":
		for w in WeaponCatalog.WEAPONS:
			if GameState.owns_weapon(String(w["id"])):
				raw_weapons.append(w)
	else:
		raw_weapons = WeaponCatalog.get_weapons_by_category(_weapon_cat_filter)

	var owned_weapons_list: Array[Dictionary] = []
	var locked_weapons_list: Array[Dictionary] = []
	for w in raw_weapons:
		if GameState.owns_weapon(String(w["id"])):
			owned_weapons_list.append(w)
		else:
			locked_weapons_list.append(w)

	if not owned_weapons_list.is_empty():
		_add_section_header("SENJATA DIMILIKI — SIAP DIPILIH (%d)" % owned_weapons_list.size(), Color(0.45, 0.98, 0.80, 1.0))
		for w in owned_weapons_list:
			_add_weapon_card(w, true)

	if not locked_weapons_list.is_empty():
		_add_section_header("TERKUNCI — BELI DI BATTLE SHOP (%d)" % locked_weapons_list.size(), Color(1.0, 0.80, 0.45, 0.95))
		for w in locked_weapons_list:
			_add_weapon_card(w, false)


func _add_weapon_card(w: Dictionary, owned: bool) -> void:
	var wid: String = w["id"]
	var lvl := GameState.get_weapon_level(wid)
	var is_primary := (GameState.equipped_primary_weapon == wid)
	var is_secondary := (GameState.equipped_secondary_weapon == wid)
	var cat_meta: Dictionary = WeaponCatalog.CATEGORY_META.get(w["category"], {})
	var accent: Color = cat_meta.get("accent", Color(0.35, 0.92, 1.0, 1.0))

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_card_style(owned, is_primary or is_secondary, accent))

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	card.add_child(hbox)

	# Color indicator bar
	var stripe := ColorRect.new()
	stripe.custom_minimum_size = Vector2(6, 0)
	stripe.color = w["weapon_color"] if owned else Color(0.3, 0.35, 0.4, 0.6)
	hbox.add_child(stripe)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	hbox.add_child(info)

	var eff := WeaponCatalog.get_weapon_effective_stats(wid, maxi(1, lvl))
	var title_lbl := Label.new()
	var lv_tag := "  [Lv %d / %d]" % [lvl, WeaponCatalog.WEAPON_MAX_LEVEL] if owned else "  [TERKUNCI]"
	title_lbl.text = "%s  (%s)%s" % [String(w["name"]), WeaponCatalog.get_category_name(w["category"]), lv_tag]
	title_lbl.add_theme_font_size_override("font_size", 15)
	title_lbl.add_theme_color_override("font_color", Color(0.92, 0.99, 1.0, 1.0) if owned else Color(0.55, 0.62, 0.68, 0.85))
	info.add_child(title_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = String(w["desc"])
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 12)
	desc_lbl.add_theme_color_override("font_color", Color(0.68, 0.86, 0.94, 0.95) if owned else Color(0.45, 0.52, 0.58, 0.8))
	info.add_child(desc_lbl)

	var specials: Array[String] = []
	if int(eff["pellets"]) > 1:
		specials.append("%d Peluru" % int(eff["pellets"]))
	if int(eff["burst_count"]) > 1:
		specials.append("%dx Burst" % int(eff["burst_count"]))
	if int(eff["pierce"]) > 0:
		specials.append("Tembus %d" % int(eff["pierce"]))
	if float(eff["splash_radius"]) > 0.0:
		specials.append("AoE %.0fpx" % float(eff["splash_radius"]))
	var spec_str := "  |  " + ", ".join(specials) if not specials.is_empty() else ""

	var stat_lbl := Label.new()
	stat_lbl.text = "DMG: %d  |  Cooldown: %.2fs  |  Speed: %.0f%s" % [
		int(eff["damage"]),
		float(eff["fire_rate"]),
		float(eff["bullet_speed"]),
		spec_str,
	]
	stat_lbl.add_theme_font_size_override("font_size", 12)
	stat_lbl.add_theme_color_override("font_color", accent if owned else Color(0.42, 0.48, 0.55, 0.75))
	info.add_child(stat_lbl)

	var actions := VBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.custom_minimum_size = Vector2(162, 0)
	actions.add_theme_constant_override("separation", 5)
	hbox.add_child(actions)

	if owned:
		var p_btn := Button.new()
		p_btn.text = "✓ PRIMARY" if is_primary else "PILIH PRIMARY"
		p_btn.disabled = is_primary
		p_btn.custom_minimum_size = Vector2(158, 32)
		p_btn.add_theme_font_size_override("font_size", 12)
		_style_toggle_btn(p_btn, is_primary, Color(0.38, 0.96, 1.0, 1.0))
		p_btn.pressed.connect(func():
			if GameState.equip_primary_weapon(wid):
				_set_feedback("%s dipasang sebagai Senjata Primary!" % String(w["name"]), Color(0.45, 1.0, 0.75, 1.0))
		)
		actions.add_child(p_btn)

		var s_btn := Button.new()
		s_btn.text = "✓ SECONDARY (Lepas)" if is_secondary else "PILIH SECONDARY"
		s_btn.disabled = is_primary
		s_btn.custom_minimum_size = Vector2(158, 32)
		s_btn.add_theme_font_size_override("font_size", 12)
		_style_toggle_btn(s_btn, is_secondary, Color(1.0, 0.84, 0.42, 1.0))
		s_btn.pressed.connect(func():
			if is_secondary:
				GameState.equip_secondary_weapon("")
				_set_feedback("Senjata Secondary dilepas.", Color(0.85, 0.92, 1.0, 1.0))
			elif GameState.equip_secondary_weapon(wid):
				_set_feedback("%s dipasang sebagai Secondary (Tekan [Q] untuk ganti)!" % String(w["name"]), Color(0.45, 0.95, 1.0, 1.0))
		)
		actions.add_child(s_btn)
	else:
		var lock_lbl := Label.new()
		lock_lbl.text = "TERKUNCI\nBeli di Battle Shop\n(%d Pearls)" % int(w["cost"])
		lock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock_lbl.add_theme_font_size_override("font_size", 12)
		lock_lbl.add_theme_color_override("font_color", Color(0.95, 0.75, 0.42, 0.9))
		actions.add_child(lock_lbl)

	inventory_list.add_child(card)


func _populate_gear_tab() -> void:
	for gear in WeaponCatalog.BATTLE_GEAR:
		var gid: String = gear["id"]
		var owned := GameState.owns_gear(gid)
		var lvl := GameState.get_gear_level(gid)
		var equipped := GameState.is_gear_equipped(gid)
		var accent: Color = gear.get("accent", Color(1.0, 0.85, 0.4, 1.0))

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_card_style(owned, equipped, accent))

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		card.add_child(hbox)

		var stripe := ColorRect.new()
		stripe.custom_minimum_size = Vector2(6, 0)
		stripe.color = accent if owned else Color(0.3, 0.35, 0.4, 0.6)
		hbox.add_child(stripe)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 3)
		hbox.add_child(info)

		var title_lbl := Label.new()
		var status_tag := "  [Lv %d / %d]" % [lvl, int(gear["max_level"])] if owned else "  [TERKUNCI]"
		title_lbl.text = "%s%s" % [String(gear["name"]), status_tag]
		title_lbl.add_theme_font_size_override("font_size", 15)
		title_lbl.add_theme_color_override("font_color", Color(0.92, 0.99, 1.0, 1.0) if owned else Color(0.55, 0.62, 0.68, 0.85))
		info.add_child(title_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = String(gear["desc"])
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", Color(0.68, 0.86, 0.94, 0.95) if owned else Color(0.45, 0.52, 0.58, 0.8))
		info.add_child(desc_lbl)

		var action_box := VBoxContainer.new()
		action_box.alignment = BoxContainer.ALIGNMENT_CENTER
		action_box.custom_minimum_size = Vector2(158, 0)
		hbox.add_child(action_box)

		if owned:
			var toggle_btn := Button.new()
			toggle_btn.text = "TERPASANG ✓" if equipped else "PASANG GEAR"
			toggle_btn.custom_minimum_size = Vector2(150, 38)
			toggle_btn.add_theme_font_size_override("font_size", 13)
			_style_toggle_btn(toggle_btn, equipped, accent)
			toggle_btn.pressed.connect(func():
				var now_on := GameState.toggle_gear_equipped(gid)
				_set_feedback(
					"%s %s!" % [String(gear["name"]), "dipasang" if now_on else "dilepas"],
					Color(0.45, 1.0, 0.78, 1.0) if now_on else Color(0.85, 0.90, 0.95, 1.0)
				)
			)
			action_box.add_child(toggle_btn)
		else:
			var lock_lbl := Label.new()
			lock_lbl.text = "Beli di\nBattle Shop\n(%d Pearls)" % int(gear["cost"])
			lock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lock_lbl.add_theme_font_size_override("font_size", 12)
			lock_lbl.add_theme_color_override("font_color", Color(0.95, 0.75, 0.42, 0.9))
			action_box.add_child(lock_lbl)

		inventory_list.add_child(card)


func _set_feedback(msg: String, color: Color) -> void:
	if feedback_label:
		feedback_label.text = msg
		feedback_label.modulate = color


func _close() -> void:
	if _paused_by_self:
		get_tree().paused = false
		_paused_by_self = false
	menu_closed.emit()
	queue_free()
