extends CanvasLayer

signal menu_closed

const PORTRAIT_TEX: Texture2D = preload("res://assets/sprites/player_idle_sheet.png")
const PEARL_TEX: Texture2D = preload("res://ui/main_menu/assets/pearl_orb.png")

@onready var center_root: Control = $CenterRoot
@onready var close_btn: TextureButton = $CenterRoot/PanelBg/CloseButton
@onready var pearls_label: Label = $CenterRoot/PanelBg/HeaderPearlBar/PearlsLabel

# Left Column (Profile)
@onready var portrait_rect: TextureRect = $CenterRoot/PanelBg/BodySplit/LeftProfileCol/ProfileCard/ProfileHBox/PortraitFrame/PortraitRect
@onready var diver_rank_label: Label = $CenterRoot/PanelBg/BodySplit/LeftProfileCol/ProfileCard/ProfileHBox/DiverInfo/DiverRankLabel
@onready var progress_label: Label = $CenterRoot/PanelBg/BodySplit/LeftProfileCol/ProfileCard/ProfileHBox/DiverInfo/ProgressLabel
@onready var stats_label: Label = $CenterRoot/PanelBg/BodySplit/LeftProfileCol/StatsCard/StatsVBox/StatsLabel
@onready var primary_option: OptionButton = $CenterRoot/PanelBg/BodySplit/LeftProfileCol/LoadoutCard/LoadoutVBox/PrimaryOption
@onready var secondary_option: OptionButton = $CenterRoot/PanelBg/BodySplit/LeftProfileCol/LoadoutCard/LoadoutVBox/SecondaryOption
@onready var loadout_vbox: VBoxContainer = $CenterRoot/PanelBg/BodySplit/LeftProfileCol/LoadoutCard/LoadoutVBox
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
var _visual_loadout_root: VBoxContainer = null
var _weapon_slots_row: HBoxContainer = null
var _gear_slots_title: Label = null
var _gear_slots_row: HBoxContainer = null
var _refresh_queued: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if is_instance_valid(StageManager) and StageManager.is_in_gameplay() and not get_tree().paused:
		get_tree().paused = true
		_paused_by_self = true

	if close_btn:
		close_btn.pressed.connect(_close)
		close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		close_btn.mouse_entered.connect(func(): close_btn.modulate = Color(1.18, 1.24, 1.28, 1.0))
		close_btn.mouse_exited.connect(func(): close_btn.modulate = Color.WHITE)
		close_btn.button_down.connect(func(): close_btn.modulate = Color(0.86, 0.90, 0.95, 1.0))
		close_btn.button_up.connect(func(): close_btn.modulate = Color(1.18, 1.24, 1.28, 1.0))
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
		if GameState.has_signal("ammo_changed") and not GameState.ammo_changed.is_connected(_refresh_all):
			GameState.ammo_changed.connect(_refresh_all)

	_setup_visual_loadout_ui()
	_build_category_filters()
	_select_tab("weapons")
	_fit_center_root_to_viewport()
	if get_viewport() and not get_viewport().size_changed.is_connected(_fit_center_root_to_viewport):
		get_viewport().size_changed.connect(_fit_center_root_to_viewport)
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_open", -12.0, 0.97, 1.03, 120)


func _fit_center_root_to_viewport() -> void:
	if center_root == null or get_viewport() == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var s := minf(1.0, minf((vp.x - 32.0) / 1400.0, (vp.y - 32.0) / 940.0))
	center_root.pivot_offset = center_root.size * 0.5
	center_root.scale = Vector2(s, s)


func _exit_tree() -> void:
	if _paused_by_self and get_tree():
		get_tree().paused = false
		_paused_by_self = false


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("inventory"):
		_close()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


func _build_category_filters() -> void:
	if category_row == null:
		return
	for child in category_row.get_children():
		category_row.remove_child(child)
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
		btn.custom_minimum_size = Vector2(0, 36)
		btn.add_theme_font_size_override("font_size", 13)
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
			if is_instance_valid(SfxManager):
				SfxManager.play("ui_error", -10.5, 0.96, 1.04, 150)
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
	opt.fit_to_longest_item = false
	opt.clip_text = true
	opt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	opt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var popup := opt.get_popup()
	if popup:
		popup.add_theme_font_size_override("font_size", 14)


func _refresh_all() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	call_deferred("_do_refresh_ui")


func _do_refresh_ui() -> void:
	_refresh_queued = false
	if not is_inside_tree():
		return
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
	if max_lvl >= 5 or owned_w_count >= 6:
		rank_name = "Hadal Sovereign"
	elif max_lvl >= 4 or owned_w_count >= 5:
		rank_name = "Abyssal Commander"
	elif max_lvl >= 3 or owned_w_count >= 4:
		rank_name = "Trench Specialist"
	elif max_lvl >= 2 or owned_w_count >= 2:
		rank_name = "Reef Vanguard"

	if diver_rank_label:
		diver_rank_label.text = "OPUS — %s" % rank_name
	if progress_label:
		progress_label.text = "Level Terbuka: %d / %d\nKesulitan: %s\nSenjata Dimiliki: %d / %d" % [
			max_lvl,
			total_lvl,
			GameState.get_difficulty_name(),
			owned_w_count,
			WeaponCatalog.WEAPONS.size(),
		]

	var max_hp := 5 + GameState.get_max_health_bonus()
	var move_spd := 250.0 + GameState.get_move_speed_bonus()
	var dash_cd := 1.50 * GameState.get_dash_cooldown_multiplier()
	var hit_imm := 1.0 + GameState.get_hit_immunity_bonus()
	var pearl_pct := roundi((GameState.get_pearl_bonus_multiplier() - 1.0) * 100.0)
	var reload_bonus_pct := roundi((1.0 - GameState.get_reload_time_multiplier()) * 100.0)
	var ammo_bonus_pct := roundi((GameState.get_ammo_capacity_multiplier() - 1.0) * 100.0)
	var vision_bonus := roundi(GameState.get_vision_radius_bonus())
	var active_w := GameState.get_active_weapon_stats()
	var total_dmg := GameState.apply_damage_upgrade(int(active_w["damage"]))
	var dmg_extra := ""
	if bool(active_w.get("is_laser", false)):
		dmg_extra = "–%d (Charge)" % roundi(float(total_dmg) * float(active_w.get("laser_max_damage_mult", 5.0)))
	elif int(active_w["pellets"]) > 1:
		dmg_extra = " x%d" % int(active_w["pellets"])
	elif int(active_w["burst_count"]) > 1:
		dmg_extra = " x%d burst" % int(active_w["burst_count"])
	var dmg_pct := roundi((GameState.get_attack_damage_multiplier() - 1.0) * 100.0)
	var vision_str := "  |  Pandang Lv.3: +%dpx" % vision_bonus if vision_bonus > 0 else ""

	if stats_label:
		stats_label.text = (
			"Max HP: %d  |  Move Speed: %.0f  |  Dash CD: %.2fs\n"
			+ "Hit Immune: %.2fs  |  Reload: +%d%%  |  Ammo: +%d%%\n"
			+ "DMG: +%d%%  |  Pearls: +%d%%%s\n"
			+ "DMG Aktif: %d%s  |  Peluru: %s"
		) % [
			max_hp,
			move_spd,
			dash_cd,
			hit_imm,
			reload_bonus_pct,
			ammo_bonus_pct,
			dmg_pct,
			pearl_pct,
			vision_str,
			total_dmg,
			dmg_extra,
			"Instan (Laser)" if bool(active_w.get("is_laser", false)) else ("%.0f px/s" % (float(active_w["bullet_speed"]) + GameState.get_bullet_speed_bonus())),
		]

	_refresh_weapon_dropdowns()
	_refresh_visual_loadout_ui()

	if loadout_label:
		loadout_label.visible = false

	if swap_weapon_btn:
		var can_swap := not GameState.equipped_secondary_weapon.is_empty() and GameState.owns_weapon(GameState.equipped_secondary_weapon)
		swap_weapon_btn.disabled = not can_swap
		swap_weapon_btn.text = "Tukar Senjata Aktif [Q]" if can_swap else "Pasang Secondary untuk [Q]"
		_style_toggle_btn(swap_weapon_btn, can_swap, Color(0.45, 0.98, 0.78, 1.0))


func _setup_visual_loadout_ui() -> void:
	if loadout_vbox == null or _visual_loadout_root != null:
		return
	if loadout_label:
		loadout_label.visible = false

	_visual_loadout_root = VBoxContainer.new()
	_visual_loadout_root.name = "VisualLoadoutSlots"
	_visual_loadout_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_visual_loadout_root.add_theme_constant_override("separation", 4)

	var w_title := Label.new()
	w_title.text = "SENJATA TERPASANG"
	w_title.add_theme_font_size_override("font_size", 14)
	w_title.add_theme_color_override("font_color", Color(0.58, 0.90, 1.0, 0.95))
	_visual_loadout_root.add_child(w_title)

	_weapon_slots_row = HBoxContainer.new()
	_weapon_slots_row.add_theme_constant_override("separation", 8)
	_visual_loadout_root.add_child(_weapon_slots_row)

	_gear_slots_title = Label.new()
	_gear_slots_title.text = "BATTLE GEAR AKTIF (0 / 2)"
	_gear_slots_title.add_theme_font_size_override("font_size", 14)
	_gear_slots_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45, 0.95))
	_visual_loadout_root.add_child(_gear_slots_title)

	_gear_slots_row = HBoxContainer.new()
	_gear_slots_row.add_theme_constant_override("separation", 8)
	_visual_loadout_root.add_child(_gear_slots_row)

	loadout_vbox.add_child(_visual_loadout_root)
	if swap_weapon_btn and swap_weapon_btn.get_parent() == loadout_vbox:
		loadout_vbox.move_child(_visual_loadout_root, swap_weapon_btn.get_index())


func _make_visual_slot_card(slot_tag: String, tex: Texture2D, item_name: String, badge_text: String, accent: Color, active_highlight: bool, on_click: Callable = Callable()) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 74)

	var sb := StyleBoxFlat.new()
	var filled := tex != null
	if filled and active_highlight:
		sb.bg_color = Color(accent.r * 0.16, accent.g * 0.20, accent.b * 0.24, 0.95)
		sb.border_color = accent.lightened(0.15)
	elif filled:
		sb.bg_color = Color(0.03, 0.08, 0.14, 0.92)
		sb.border_color = Color(accent.r, accent.g, accent.b, 0.72)
	else:
		sb.bg_color = Color(0.02, 0.05, 0.09, 0.72)
		sb.border_color = Color(0.26, 0.34, 0.44, 0.55)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	card.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 2)
	card.add_child(vbox)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 4)
	vbox.add_child(top_row)

	var tag_lbl := Label.new()
	tag_lbl.text = slot_tag
	tag_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag_lbl.add_theme_font_size_override("font_size", 11)
	tag_lbl.add_theme_color_override("font_color", accent if filled else Color(0.55, 0.64, 0.74, 0.85))
	top_row.add_child(tag_lbl)

	if not badge_text.is_empty():
		var b_lbl := Label.new()
		b_lbl.text = badge_text
		b_lbl.add_theme_font_size_override("font_size", 11)
		b_lbl.add_theme_color_override("font_color", Color(0.55, 1.0, 0.82, 1.0) if active_highlight else Color(0.84, 0.94, 1.0, 0.92))
		top_row.add_child(b_lbl)

	if filled:
		var icon := TextureRect.new()
		icon.texture = tex
		icon.custom_minimum_size = Vector2(0, 28)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		vbox.add_child(icon)

		var name_lbl := Label.new()
		name_lbl.text = item_name
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.clip_text = true
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_lbl.add_theme_font_size_override("font_size", 12)
		name_lbl.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0, 0.98))
		vbox.add_child(name_lbl)
	else:
		var empty_lbl := Label.new()
		empty_lbl.text = "— KOSONG —"
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty_lbl.custom_minimum_size = Vector2(0, 44)
		empty_lbl.add_theme_font_size_override("font_size", 13)
		empty_lbl.add_theme_color_override("font_color", Color(0.45, 0.54, 0.64, 0.78))
		vbox.add_child(empty_lbl)

	if filled and on_click.is_valid():
		var click_btn := Button.new()
		click_btn.flat = true
		click_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		click_btn.tooltip_text = "Klik untuk melepas %s" % item_name
		click_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		click_btn.pressed.connect(on_click)
		card.add_child(click_btn)

	return card


func _refresh_visual_loadout_ui() -> void:
	if not is_instance_valid(GameState) or _weapon_slots_row == null or _gear_slots_row == null:
		return

	for c in _weapon_slots_row.get_children():
		_weapon_slots_row.remove_child(c)
		c.queue_free()
	for c in _gear_slots_row.get_children():
		_gear_slots_row.remove_child(c)
		c.queue_free()

	# 2 Visual Weapon Slots (Primary & Secondary)
	var prim_id := GameState.equipped_primary_weapon
	var prim_w := WeaponCatalog.get_weapon(prim_id)
	var prim_cat: Dictionary = WeaponCatalog.CATEGORY_META.get(prim_w["category"], {})
	var prim_accent: Color = prim_cat.get("accent", Color(0.38, 0.96, 1.0, 1.0))
	var prim_ammo_tag := ""
	if WeaponCatalog.requires_ammo_purchase(prim_id):
		prim_ammo_tag = " • %d" % GameState.get_weapon_total_ammo(prim_id)
	elif not bool(prim_w.get("is_laser", false)):
		prim_ammo_tag = " • ∞"
	var prim_badge := "Lv.%d%s%s" % [GameState.get_weapon_level(prim_id), prim_ammo_tag, " ★" if GameState.active_weapon_slot == 0 else ""]
	_weapon_slots_row.add_child(_make_visual_slot_card(
		"PRIMARY",
		WeaponCatalog.get_weapon_icon(prim_id),
		String(prim_w["name"]),
		prim_badge,
		prim_accent,
		GameState.active_weapon_slot == 0
	))

	var sec_id := GameState.equipped_secondary_weapon
	var has_sec := not sec_id.is_empty() and GameState.owns_weapon(sec_id)
	if has_sec:
		var sec_w := WeaponCatalog.get_weapon(sec_id)
		var sec_cat: Dictionary = WeaponCatalog.CATEGORY_META.get(sec_w["category"], {})
		var sec_accent: Color = sec_cat.get("accent", Color(1.0, 0.84, 0.42, 1.0))
		var sec_ammo_tag := ""
		if WeaponCatalog.requires_ammo_purchase(sec_id):
			sec_ammo_tag = " • %d" % GameState.get_weapon_total_ammo(sec_id)
		elif not bool(sec_w.get("is_laser", false)):
			sec_ammo_tag = " • ∞"
		var sec_badge := "Lv.%d%s%s" % [GameState.get_weapon_level(sec_id), sec_ammo_tag, " ★" if GameState.active_weapon_slot == 1 else ""]
		_weapon_slots_row.add_child(_make_visual_slot_card(
			"SECONDARY [Q]",
			WeaponCatalog.get_weapon_icon(sec_id),
			String(sec_w["name"]),
			sec_badge,
			sec_accent,
			GameState.active_weapon_slot == 1
		))
	else:
		_weapon_slots_row.add_child(_make_visual_slot_card(
			"SECONDARY [Q]",
			null,
			"",
			"",
			Color(1.0, 0.84, 0.42, 1.0),
			false
		))

	# 2 Visual Battle Gear Slots (Max 2!)
	var valid_gear: Array[String] = []
	for gid in GameState.equipped_gear:
		if GameState.owns_gear(gid) and valid_gear.size() < GameState.MAX_EQUIPPED_GEAR:
			valid_gear.append(gid)

	if _gear_slots_title:
		_gear_slots_title.text = "BATTLE GEAR AKTIF  (%d / %d)  •  Klik slot untuk lepas" % [valid_gear.size(), GameState.MAX_EQUIPPED_GEAR]

	for i in range(GameState.MAX_EQUIPPED_GEAR):
		if i < valid_gear.size():
			var gid := valid_gear[i]
			var g := WeaponCatalog.get_gear(gid)
			var g_accent: Color = g.get("accent", Color(1.0, 0.85, 0.40, 1.0))
			_gear_slots_row.add_child(_make_visual_slot_card(
				"GEAR %d" % (i + 1),
				WeaponCatalog.get_gear_icon(gid),
				String(g["name"]),
				"PASIF ✕",
				g_accent,
				true,
				func():
					GameState.toggle_gear_equipped(gid)
					_set_feedback("%s dilepas dari slot gear." % String(g["name"]), Color(0.85, 0.92, 1.0, 1.0))
			))
		else:
			_gear_slots_row.add_child(_make_visual_slot_card(
				"GEAR %d" % (i + 1),
				null,
				"",
				"",
				Color(1.0, 0.85, 0.40, 1.0),
				false
			))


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
		inventory_list.remove_child(child)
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
	lbl.add_theme_font_size_override("font_size", 17)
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

	# Weapon sprite thumbnail
	var icon_frame := WeaponCatalog.build_item_icon_frame(WeaponCatalog.get_weapon_icon(wid), accent, owned, Vector2(104, 68))
	hbox.add_child(icon_frame)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 4)
	hbox.add_child(info)

	var eff := WeaponCatalog.get_weapon_effective_stats(wid, maxi(1, lvl))
	var title_lbl := Label.new()
	var lv_tag := "  [Lv.%d]" % lvl if owned else "  [TERKUNCI]"
	title_lbl.text = "%s  (%s)%s" % [String(w["name"]), WeaponCatalog.get_category_name(w["category"]), lv_tag]
	title_lbl.custom_minimum_size = Vector2(360, 0)
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", Color(0.92, 0.99, 1.0, 1.0) if owned else Color(0.55, 0.62, 0.68, 0.85))
	info.add_child(title_lbl)

	var stat_parts: Array[String] = []
	if bool(eff.get("is_laser", false)):
		var max_dmg := roundi(float(eff["damage"]) * float(eff.get("laser_max_damage_mult", 4.0)))
		stat_parts.append("DMG %d–%d" % [int(eff["damage"]), max_dmg])
		stat_parts.append("Charge %.0fs" % float(eff.get("laser_max_charge_time", 3.0)))
		stat_parts.append("Tembus %d+" % int(eff["pierce"]))
		stat_parts.append("Overheat %.0fs" % float(eff.get("laser_overheat_cooldown", 12.0)))
	else:
		stat_parts.append("DMG %d" % int(eff["damage"]))
		if int(eff.get("mag_size", 0)) > 0:
			var eff_mag := GameState.get_effective_mag_size(wid)
			var eff_max := GameState.get_effective_max_ammo(wid)
			if eff_max < 0:
				stat_parts.append("Mag %d (∞)" % eff_mag)
			elif owned:
				stat_parts.append("Peluru %d/%d (Mag %d)" % [GameState.get_weapon_total_ammo(wid), eff_max, eff_mag])
			else:
				var max_lv_mag := GameState.get_effective_mag_size(wid, WeaponCatalog.WEAPON_MAX_LEVEL)
				var max_lv_cap := GameState.get_effective_max_ammo(wid, WeaponCatalog.WEAPON_MAX_LEVEL)
				var mag_str := "%d–%d" % [eff_mag, max_lv_mag] if max_lv_mag > eff_mag else str(eff_mag)
				var cap_str := "%d–%d" % [eff_max, max_lv_cap] if max_lv_cap > eff_max else str(eff_max)
				stat_parts.append("Mag %s / Maks %s" % [mag_str, cap_str])
		stat_parts.append("CD %.2fs" % float(eff["fire_rate"]))
		if int(eff["pellets"]) > 1:
			stat_parts.append("%dx Peluru" % int(eff["pellets"]))
		if int(eff["pierce"]) > 0:
			stat_parts.append("Tembus %d" % int(eff["pierce"]))
		if float(eff["splash_radius"]) > 0.0:
			stat_parts.append("AoE %.0fpx" % float(eff["splash_radius"]))

	var stat_lbl := Label.new()
	stat_lbl.text = "  •  ".join(stat_parts)
	stat_lbl.custom_minimum_size = Vector2(360, 0)
	stat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stat_lbl.add_theme_font_size_override("font_size", 15)
	stat_lbl.add_theme_color_override("font_color", accent if owned else Color(0.45, 0.50, 0.58, 0.78))
	info.add_child(stat_lbl)

	var actions := VBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.custom_minimum_size = Vector2(194, 0)
	actions.add_theme_constant_override("separation", 6)
	hbox.add_child(actions)

	if owned:
		var p_btn := Button.new()
		p_btn.text = "✓ PRIMARY" if is_primary else "PILIH PRIMARY"
		p_btn.disabled = is_primary
		p_btn.custom_minimum_size = Vector2(190, 36)
		p_btn.add_theme_font_size_override("font_size", 13)
		_style_toggle_btn(p_btn, is_primary, Color(0.38, 0.96, 1.0, 1.0))
		p_btn.pressed.connect(func():
			if GameState.equip_primary_weapon(wid):
				_set_feedback("%s dipasang sebagai Senjata Primary!" % String(w["name"]), Color(0.45, 1.0, 0.75, 1.0))
		)
		actions.add_child(p_btn)

		var s_btn := Button.new()
		s_btn.text = "✓ SECONDARY (Lepas)" if is_secondary else "PILIH SECONDARY"
		s_btn.disabled = is_primary
		s_btn.custom_minimum_size = Vector2(190, 36)
		s_btn.add_theme_font_size_override("font_size", 13)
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
		lock_lbl.add_theme_font_size_override("font_size", 14)
		lock_lbl.add_theme_color_override("font_color", Color(0.95, 0.75, 0.42, 0.9))
		actions.add_child(lock_lbl)

	inventory_list.add_child(card)


func _populate_gear_tab() -> void:
	var eq_count := GameState.equipped_gear.size()
	var max_eq := GameState.MAX_EQUIPPED_GEAR
	_add_section_header("BATTLE GEAR TERPASANG: %d / %d (MAKSIMAL %d SLOT)" % [eq_count, max_eq, max_eq], Color(1.0, 0.86, 0.42, 1.0))

	for gear in WeaponCatalog.BATTLE_GEAR:
		var gid: String = gear["id"]
		var owned := GameState.owns_gear(gid)
		var equipped := GameState.is_gear_equipped(gid)
		var accent: Color = gear.get("accent", Color(1.0, 0.85, 0.4, 1.0))

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_card_style(owned, equipped, accent))

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		card.add_child(hbox)

		var icon_frame := WeaponCatalog.build_item_icon_frame(WeaponCatalog.get_gear_icon(gid), accent, owned, Vector2(104, 68))
		hbox.add_child(icon_frame)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		info.add_theme_constant_override("separation", 4)
		hbox.add_child(info)

		var title_lbl := Label.new()
		var status_tag := "  [TERPASANG]" if equipped else ("  [PASIF]" if owned else "  [TERKUNCI]")
		title_lbl.text = "%s%s" % [String(gear["name"]), status_tag]
		title_lbl.custom_minimum_size = Vector2(360, 0)
		title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title_lbl.add_theme_font_size_override("font_size", 18)
		title_lbl.add_theme_color_override("font_color", Color(0.92, 0.99, 1.0, 1.0) if owned else Color(0.55, 0.62, 0.68, 0.85))
		info.add_child(title_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = String(gear["desc"])
		desc_lbl.custom_minimum_size = Vector2(360, 0)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 15)
		desc_lbl.add_theme_color_override("font_color", accent if owned else Color(0.45, 0.52, 0.58, 0.8))
		info.add_child(desc_lbl)

		var action_box := VBoxContainer.new()
		action_box.alignment = BoxContainer.ALIGNMENT_CENTER
		action_box.custom_minimum_size = Vector2(182, 0)
		hbox.add_child(action_box)

		if owned:
			var slots_full := (not equipped) and (GameState.equipped_gear.size() >= GameState.MAX_EQUIPPED_GEAR)
			var toggle_btn := Button.new()
			if equipped:
				toggle_btn.text = "TERPASANG ✓"
			elif slots_full:
				toggle_btn.text = "SLOT PENUH (2/2)"
			else:
				toggle_btn.text = "PASANG GEAR"
			toggle_btn.custom_minimum_size = Vector2(178, 42)
			toggle_btn.add_theme_font_size_override("font_size", 15)
			_style_toggle_btn(toggle_btn, equipped, Color(0.55, 0.58, 0.65, 1.0) if slots_full else accent)
			toggle_btn.pressed.connect(func():
				if slots_full:
					if is_instance_valid(SfxManager):
						SfxManager.play("ui_error", -10.5, 0.96, 1.04, 150)
					_set_feedback("Maksimal %d Battle Gear! Lepas salah satu gear terlebih dahulu." % GameState.MAX_EQUIPPED_GEAR, Color(1.0, 0.72, 0.35, 1.0))
					return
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
			lock_lbl.add_theme_font_size_override("font_size", 14)
			lock_lbl.add_theme_color_override("font_color", Color(0.95, 0.75, 0.42, 0.9))
			action_box.add_child(lock_lbl)

		inventory_list.add_child(card)


func _set_feedback(msg: String, color: Color) -> void:
	if feedback_label:
		feedback_label.text = msg
		feedback_label.modulate = color


func _close() -> void:
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_close", -12.0, 0.97, 1.03, 120)
	if _paused_by_self:
		get_tree().paused = false
		_paused_by_self = false
	menu_closed.emit()
	queue_free()
