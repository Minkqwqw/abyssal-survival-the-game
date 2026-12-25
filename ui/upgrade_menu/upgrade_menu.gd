extends CanvasLayer

signal menu_closed

const DIVER_UPGRADE_CATALOG: Array[Dictionary] = [
	{
		"id": "max_health",
		"name": "Reinforced Exosuit",
		"icon_path": "res://ui/icons/upg_max_health.png",
		"desc": "+1 Max HP / Lv",
		"base_cost": 15,
		"max_level": 5,
		"accent": Color(0.42, 1.0, 0.65, 1.0),
	},
	{
		"id": "attack_damage",
		"name": "Abyssal Ink Core",
		"icon_path": "res://ui/icons/upg_attack_damage.png",
		"desc": "+12% Bonus Damage / Lv",
		"base_cost": 25,
		"max_level": 5,
		"accent": Color(1.0, 0.52, 0.45, 1.0),
	},
	{
		"id": "dash_cooldown",
		"name": "Hydro Thrusters",
		"icon_path": "res://ui/icons/upg_dash_cooldown.png",
		"desc": "-12% Dash Cooldown / Lv",
		"base_cost": 20,
		"max_level": 5,
		"accent": Color(0.35, 0.92, 1.0, 1.0),
	},
	{
		"id": "move_speed",
		"name": "Streamlined Tentacles",
		"icon_path": "res://ui/icons/upg_move_speed.png",
		"desc": "+20 Move Speed / Lv",
		"base_cost": 18,
		"max_level": 5,
		"accent": Color(0.48, 0.96, 0.85, 1.0),
	},
	{
		"id": "bullet_speed",
		"name": "High-Pressure Nozzle",
		"icon_path": "res://ui/icons/upg_bullet_speed.png",
		"desc": "+120 Bullet Speed / Lv",
		"base_cost": 18,
		"max_level": 5,
		"accent": Color(0.65, 0.82, 1.0, 1.0),
	},
	{
		"id": "pearl_greed",
		"name": "Treasure Sonar",
		"icon_path": "res://ui/icons/upg_pearl_greed.png",
		"desc": "+20% Bonus Pearls / Lv",
		"base_cost": 22,
		"max_level": 5,
		"accent": Color(1.0, 0.88, 0.40, 1.0),
	},
]

@onready var close_btn: TextureButton = $CenterRoot/PanelFrame/CloseButton
@onready var currency_label: Label = $CenterRoot/PanelFrame/PearlBar/CurrencyLabel
@onready var tab_weapons_btn: Button = $CenterRoot/PanelFrame/TabsRow/TabWeaponsBtn
@onready var tab_gear_items_btn: Button = $CenterRoot/PanelFrame/TabsRow/TabGearItemsBtn
@onready var tab_diver_btn: Button = $CenterRoot/PanelFrame/TabsRow/TabDiverBtn
@onready var upgrade_list: VBoxContainer = $CenterRoot/PanelFrame/ScrollContainer/UpgradeList
@onready var feedback_label: Label = $CenterRoot/PanelFrame/FeedbackLabel

var _current_tab: String = "weapons"


func _ready() -> void:
	if close_btn:
		close_btn.pressed.connect(_close)
		close_btn.mouse_entered.connect(func(): close_btn.modulate = Color(0.70, 0.72, 0.78, 1.0))
		close_btn.mouse_exited.connect(func(): close_btn.modulate = Color.WHITE)
		close_btn.button_down.connect(func(): close_btn.modulate = Color(0.52, 0.55, 0.62, 1.0))
		close_btn.button_up.connect(func(): close_btn.modulate = Color(0.70, 0.72, 0.78, 1.0))
	if tab_weapons_btn:
		tab_weapons_btn.pressed.connect(func(): _select_tab("weapons"))
	if tab_gear_items_btn:
		tab_gear_items_btn.pressed.connect(func(): _select_tab("gear_items"))
	if tab_diver_btn:
		tab_diver_btn.pressed.connect(func(): _select_tab("diver"))

	if is_instance_valid(GameState):
		if not GameState.currency_changed.is_connected(_on_state_updated):
			GameState.currency_changed.connect(_on_state_updated)
		if not GameState.upgrade_purchased.is_connected(_on_upgrade_updated):
			GameState.upgrade_purchased.connect(_on_upgrade_updated)
		if GameState.has_signal("shop_inventory_changed") and not GameState.shop_inventory_changed.is_connected(_refresh_ui):
			GameState.shop_inventory_changed.connect(_refresh_ui)

	_select_tab("weapons")


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


func _select_tab(tab_name: String) -> void:
	_current_tab = tab_name
	_refresh_ui()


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


func _style_tab(btn: Button, active: bool, accent: Color) -> void:
	if btn == null:
		return
	var base_bg := accent.darkened(0.38) if active else accent.darkened(0.68)
	base_bg.a = 0.98 if active else 0.92
	var hover_bg := base_bg.darkened(0.30)
	var pressed_bg := base_bg.darkened(0.46)
	var border_col := accent.lightened(0.18) if active else accent.darkened(0.15)
	border_col.a = 1.0 if active else 0.85

	btn.add_theme_stylebox_override("normal", _make_colored_box(base_bg, border_col, 7, 2))
	btn.add_theme_stylebox_override("hover", _make_colored_box(hover_bg, border_col.darkened(0.15), 7, 2))
	btn.add_theme_stylebox_override("pressed", _make_colored_box(pressed_bg, border_col.darkened(0.28), 7, 2))
	btn.add_theme_stylebox_override("focus", _make_colored_box(base_bg, border_col, 7, 2))
	btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0) if active else Color(0.88, 0.94, 1.0, 0.96))
	btn.add_theme_color_override("font_hover_color", Color(0.92, 0.96, 1.0, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(0.84, 0.90, 1.0, 1.0))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _style_upgrade_btn(btn: Button, accent: Color, is_maxed: bool, disabled_state: bool) -> void:
	var base_bg: Color
	var border_col: Color
	if is_maxed:
		base_bg = Color(0.08, 0.34, 0.24, 0.92)
		border_col = Color(0.32, 0.90, 0.62, 0.85)
	elif disabled_state:
		base_bg = Color(0.14, 0.16, 0.22, 0.88)
		border_col = Color(0.32, 0.35, 0.44, 0.65)
	else:
		base_bg = accent.darkened(0.34)
		base_bg.a = 0.98
		border_col = accent.lightened(0.20)

	var hover_bg := base_bg.darkened(0.32)
	var pressed_bg := base_bg.darkened(0.48)
	var dis_sb := _make_colored_box(base_bg, border_col, 8, 2)

	btn.add_theme_stylebox_override("normal", _make_colored_box(base_bg, border_col, 8, 2))
	btn.add_theme_stylebox_override("hover", _make_colored_box(hover_bg, border_col.darkened(0.15), 8, 2))
	btn.add_theme_stylebox_override("pressed", _make_colored_box(pressed_bg, border_col.darkened(0.30), 8, 2))
	btn.add_theme_stylebox_override("disabled", dis_sb)
	btn.add_theme_stylebox_override("focus", _make_colored_box(base_bg, border_col, 8, 2))
	btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(0.92, 0.98, 1.0, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.68, 0.98, 0.80, 0.95) if is_maxed else Color(0.64, 0.68, 0.76, 0.85))
	btn.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.12, 1.0))
	btn.add_theme_constant_override("outline_size", 3)
	btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled_state else Control.CURSOR_POINTING_HAND


func _on_state_updated(_val: int) -> void:
	_refresh_ui()


func _on_upgrade_updated(_id: String, _lvl: int) -> void:
	_refresh_ui()


func _refresh_ui() -> void:
	if not is_instance_valid(GameState):
		return

	var pearls := GameState.currency
	if currency_label:
		currency_label.text = "Abyssal Pearls: %d" % pearls

	_style_tab(tab_weapons_btn, _current_tab == "weapons", Color(0.45, 0.92, 1.0, 1.0))
	_style_tab(tab_gear_items_btn, _current_tab == "gear_items", Color(1.0, 0.84, 0.42, 1.0))
	_style_tab(tab_diver_btn, _current_tab == "diver", Color(0.68, 0.56, 1.0, 1.0))

	if upgrade_list == null:
		return
	for child in upgrade_list.get_children():
		child.queue_free()

	match _current_tab:
		"weapons":
			_populate_weapon_upgrades(pearls)
		"gear_items":
			_populate_gear_upgrades(pearls)
		"diver":
			_populate_diver_upgrades(pearls)


func _make_section_header(text: String, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.12, 1.0))
	lbl.add_theme_constant_override("outline_size", 3)
	return lbl


func _make_pips(cur: int, max_l: int) -> String:
	var out := ""
	for i in range(max_l):
		out += "■" if i < cur else "□"
	return out


func _create_upgrade_card(
	icon_tex: Texture2D,
	accent: Color,
	unlocked: bool,
	title: String,
	subtitle: String,
	detail_line: String,
	lvl_text: String,
	btn_text: String,
	btn_disabled: bool,
	on_upgrade: Callable
) -> PanelContainer:
	var card_style := StyleBoxFlat.new()
	if unlocked:
		card_style.bg_color = Color(0.04, 0.08, 0.16, 0.88)
		card_style.border_color = Color(accent.r, accent.g, accent.b, 0.65)
	else:
		card_style.bg_color = Color(0.02, 0.04, 0.08, 0.62)
		card_style.border_color = Color(0.24, 0.26, 0.34, 0.45)
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(8)
	card_style.content_margin_left = 12
	card_style.content_margin_right = 12
	card_style.content_margin_top = 8
	card_style.content_margin_bottom = 8

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 96)
	card.add_theme_stylebox_override("panel", card_style)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	card.add_child(hbox)

	var icon_frame := WeaponCatalog.build_item_icon_frame(icon_tex, accent, unlocked, Vector2(104, 68))
	hbox.add_child(icon_frame)

	var info_box := VBoxContainer.new()
	info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_box.alignment = BoxContainer.ALIGNMENT_CENTER
	info_box.add_theme_constant_override("separation", 4)
	hbox.add_child(info_box)

	var title_lbl := Label.new()
	title_lbl.text = title
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0, 1.0) if unlocked else Color(0.55, 0.60, 0.68, 0.82))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.14, 1.0))
	title_lbl.add_theme_constant_override("outline_size", 3)
	info_box.add_child(title_lbl)

	if not subtitle.is_empty():
		var desc_lbl := Label.new()
		desc_lbl.text = subtitle
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 16)
		desc_lbl.add_theme_color_override("font_color", Color(0.68, 0.86, 0.95, 0.95) if unlocked else Color(0.45, 0.50, 0.58, 0.78))
		info_box.add_child(desc_lbl)

	if not detail_line.is_empty():
		var det_lbl := Label.new()
		det_lbl.text = detail_line
		det_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		det_lbl.add_theme_font_size_override("font_size", 16)
		det_lbl.add_theme_color_override("font_color", accent if unlocked else Color(0.90, 0.68, 0.36, 0.88))
		info_box.add_child(det_lbl)

	var lvl_lbl := Label.new()
	lvl_lbl.custom_minimum_size = Vector2(142, 0)
	lvl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lvl_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lvl_lbl.text = lvl_text
	lvl_lbl.add_theme_font_size_override("font_size", 16)
	lvl_lbl.add_theme_color_override("font_color", Color(0.48, 0.98, 0.84, 1.0) if unlocked else Color(0.55, 0.58, 0.64, 0.8))
	lvl_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.14, 1.0))
	lvl_lbl.add_theme_constant_override("outline_size", 3)
	hbox.add_child(lvl_lbl)

	var upg_btn := Button.new()
	upg_btn.custom_minimum_size = Vector2(176, 56)
	upg_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	upg_btn.text = btn_text
	upg_btn.add_theme_font_size_override("font_size", 17)
	upg_btn.disabled = btn_disabled
	_style_upgrade_btn(upg_btn, accent, btn_text == "MAKSIMAL", btn_disabled)
	if not btn_disabled:
		upg_btn.pressed.connect(on_upgrade)
	hbox.add_child(upg_btn)

	return card


func _populate_weapon_upgrades(pearls: int) -> void:
	# Tampilkan senjata yang SUDAH DIMILIKI di atas, yang belum dibeli di bawah
	var owned_list: Array[Dictionary] = []
	var locked_list: Array[Dictionary] = []
	for w in WeaponCatalog.WEAPONS:
		if GameState.owns_weapon(String(w["id"])):
			owned_list.append(w)
		else:
			locked_list.append(w)

	upgrade_list.add_child(_make_section_header("SENJATA DIMILIKI (Siap di-Upgrade Lv 1 → %d)" % WeaponCatalog.WEAPON_MAX_LEVEL, Color(0.45, 0.96, 1.0, 1.0)))

	for w in owned_list:
		var wid: String = w["id"]
		var lvl := GameState.get_weapon_level(wid)
		var max_l := WeaponCatalog.WEAPON_MAX_LEVEL
		var maxed := lvl >= max_l
		var cost := WeaponCatalog.get_weapon_upgrade_cost(wid, lvl)
		var eff := WeaponCatalog.get_weapon_effective_stats(wid, lvl)
		var cat_meta: Dictionary = WeaponCatalog.CATEGORY_META.get(w["category"], {})
		var accent: Color = cat_meta.get("accent", Color(0.4, 0.92, 1.0, 1.0))

		var detail := ""
		var is_laser := bool(eff.get("is_laser", false))
		if maxed:
			if is_laser:
				var max_l_dmg := roundi(float(eff["damage"]) * float(eff.get("laser_max_damage_mult", 5.0)))
				detail = "MAX  •  DMG %d–%d  •  Charge %.0fs  •  Overheat %.0fs" % [
					int(eff["damage"]), max_l_dmg,
					float(eff.get("laser_max_charge_time", 3.0)),
					float(eff.get("laser_overheat_cooldown", 12.0)),
				]
			else:
				var eff_mag := GameState.get_effective_mag_size(wid)
				var eff_max := GameState.get_effective_max_ammo(wid)
				var ammo_txt := "Mag %d (∞)" % eff_mag if eff_max < 0 else "Mag %d / Maks %d" % [eff_mag, eff_max]
				detail = "MAX  •  DMG %d  •  %s" % [int(eff["damage"]), ammo_txt]
		else:
			var next_eff := WeaponCatalog.get_weapon_effective_stats(wid, lvl + 1)
			var dmg_gain := int(next_eff["damage"]) - int(eff["damage"])
			if is_laser:
				var cur_max := roundi(float(eff["damage"]) * float(eff.get("laser_max_damage_mult", 5.0)))
				var nxt_max := roundi(float(next_eff["damage"]) * float(next_eff.get("laser_max_damage_mult", 5.0)))
				detail = "DMG %d → %d  (Charge %d → %d)" % [
					int(eff["damage"]), int(next_eff["damage"]),
					cur_max, nxt_max,
				]
			else:
				detail = "DMG %d → %d  (+%d Damage)" % [
					int(eff["damage"]), int(next_eff["damage"]),
					dmg_gain,
				]

		var card := _create_upgrade_card(
			WeaponCatalog.get_weapon_icon(wid),
			accent,
			true,
			"%s  [%s]" % [String(w["name"]), WeaponCatalog.get_category_name(w["category"])],
			"",
			detail,
			"%s\nLv %d / %d" % [_make_pips(lvl, max_l), lvl, max_l],
			"MAKSIMAL" if maxed else ("NAIK %d P" % cost),
			maxed or (pearls < cost),
			func(): _on_upgrade_weapon(w)
		)
		upgrade_list.add_child(card)

	if not locked_list.is_empty():
		upgrade_list.add_child(_make_section_header("TERKUNCI — BELI DI BATTLE SHOP", Color(0.75, 0.70, 0.52, 0.9)))
		for w in locked_list:
			var wid: String = w["id"]
			var card := _create_upgrade_card(
				WeaponCatalog.get_weapon_icon(wid),
				Color(0.4, 0.45, 0.55, 1.0),
				false,
				"%s  [%s]" % [String(w["name"]), WeaponCatalog.get_category_name(w["category"])],
				"",
				"Beli di Battle Shop (%d P)" % int(w["cost"]),
				"TERKUNCI",
				"BELI DI SHOP",
				true,
				Callable()
			)
			upgrade_list.add_child(card)


func _populate_gear_upgrades(pearls: int) -> void:
	upgrade_list.add_child(_make_section_header("UPGRADE BATTLE GEAR", Color(1.0, 0.86, 0.42, 1.0)))

	for gear in WeaponCatalog.BATTLE_GEAR:
		var gid: String = gear["id"]
		var owned := GameState.owns_gear(gid)
		var lvl := GameState.get_gear_level(gid)
		var max_l := int(gear["max_level"])
		var maxed := lvl >= max_l
		var cost := WeaponCatalog.get_gear_upgrade_cost(gid, lvl)
		var accent: Color = gear.get("accent", Color(1.0, 0.84, 0.40, 1.0))

		var card := _create_upgrade_card(
			WeaponCatalog.get_gear_icon(gid),
			accent,
			owned,
			String(gear["name"]),
			"",
			String(gear["desc"]) if owned else ("Beli di Battle Shop (%d P)" % int(gear["cost"])),
			("%s\nLv %d / %d" % [_make_pips(lvl, max_l), lvl, max_l]) if owned else "TERKUNCI",
			("MAKSIMAL" if maxed else ("NAIK %d P" % cost)) if owned else "BELI DI SHOP",
			(not owned) or maxed or (pearls < cost),
			func(): _on_upgrade_gear(gear)
		)
		upgrade_list.add_child(card)


func _populate_diver_upgrades(pearls: int) -> void:
	upgrade_list.add_child(_make_section_header("UPGRADE KARAKTER (EXOSUIT CORE)", Color(0.72, 0.62, 1.0, 1.0)))

	for entry in DIVER_UPGRADE_CATALOG:
		var id: String = entry["id"]
		var lvl := GameState.get_upgrade_level(id)
		var max_l := int(entry["max_level"])
		var maxed := lvl >= max_l
		var cost := int(entry["base_cost"]) * (lvl + 1)
		var accent: Color = entry.get("accent", Color(0.65, 0.58, 1.0, 1.0))
		var icon_path := String(entry.get("icon_path", ""))
		var icon_tex: Texture2D = load(icon_path) as Texture2D if (not icon_path.is_empty() and ResourceLoader.exists(icon_path)) else null

		var card := _create_upgrade_card(
			icon_tex,
			accent,
			true,
			String(entry["name"]),
			"",
			String(entry["desc"]),
			"%s\nLv %d / %d" % [_make_pips(lvl, max_l), lvl, max_l],
			"MAKSIMAL" if maxed else ("%d P" % cost),
			maxed or (pearls < cost),
			func(): _on_purchase_diver_upgrade(entry)
		)
		upgrade_list.add_child(card)


func _on_upgrade_weapon(w: Dictionary) -> void:
	if not is_instance_valid(GameState):
		return
	var wid: String = w["id"]
	if GameState.upgrade_weapon(wid):
		_set_feedback("%s ditingkatkan ke Lv %d!" % [String(w["name"]), GameState.get_weapon_level(wid)], Color(0.45, 1.0, 0.78, 1.0))
	else:
		_set_feedback("Pearls tidak cukup untuk meng-upgrade %s!" % String(w["name"]), Color(1.0, 0.45, 0.45, 1.0))
	_refresh_ui()


func _on_upgrade_gear(gear: Dictionary) -> void:
	if not is_instance_valid(GameState):
		return
	var gid: String = gear["id"]
	if GameState.upgrade_gear(gid):
		_set_feedback("%s ditingkatkan ke Lv %d!" % [String(gear["name"]), GameState.get_gear_level(gid)], Color(0.45, 1.0, 0.78, 1.0))
	else:
		_set_feedback("Pearls tidak cukup untuk meng-upgrade %s!" % String(gear["name"]), Color(1.0, 0.45, 0.45, 1.0))
	_refresh_ui()


func _on_purchase_diver_upgrade(entry: Dictionary) -> void:
	if not is_instance_valid(GameState):
		return
	var id: String = entry["id"]
	var lvl := GameState.get_upgrade_level(id)
	var max_lvl := int(entry["max_level"])
	if lvl >= max_lvl:
		_set_feedback("%s sudah mencapai level maksimal!" % String(entry["name"]), Color(1.0, 0.85, 0.4, 1.0))
		return
	var cost := int(entry["base_cost"]) * (lvl + 1)
	if GameState.purchase_upgrade(id, cost, max_lvl):
		_set_feedback("%s ditingkatkan ke Lv %d!" % [String(entry["name"]), lvl + 1], Color(0.45, 1.0, 0.72, 1.0))
	else:
		_set_feedback("Pearls tidak cukup untuk %s!" % String(entry["name"]), Color(1.0, 0.45, 0.45, 1.0))
	_refresh_ui()


func _set_feedback(msg: String, color: Color) -> void:
	if feedback_label:
		feedback_label.text = msg
		feedback_label.modulate = color


func _close() -> void:
	menu_closed.emit()
	queue_free()
