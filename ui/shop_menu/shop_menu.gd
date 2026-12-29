extends CanvasLayer

@onready var close_btn: TextureButton = $CenterRoot/PanelFrame/CloseButton
@onready var pearls_label: Label = $CenterRoot/PanelFrame/PearlBar/PearlsLabel
@onready var tab_weapons_btn: Button = $CenterRoot/PanelFrame/TabsRow/TabWeaponsBtn
@onready var tab_ammo_btn: Button = get_node_or_null("CenterRoot/PanelFrame/TabsRow/TabAmmoBtn") as Button
@onready var tab_gear_btn: Button = $CenterRoot/PanelFrame/TabsRow/TabGearBtn
@onready var category_row: HBoxContainer = $CenterRoot/PanelFrame/CategoryFilterRow
@onready var scroll_container: ScrollContainer = $CenterRoot/PanelFrame/ScrollContainer
@onready var content_vbox: VBoxContainer = $CenterRoot/PanelFrame/ScrollContainer/ContentVBox
@onready var feedback_label: Label = $CenterRoot/PanelFrame/FeedbackLabel

var _current_tab: String = "weapons"
var _weapon_cat: String = "all"
var _cat_buttons: Dictionary = {}
var _refresh_queued: bool = false


func _ready() -> void:
	if close_btn:
		close_btn.pressed.connect(func():
			if is_instance_valid(SfxManager):
				SfxManager.play("ui_close", -12.0, 0.97, 1.03, 120)
			queue_free()
		)
		close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		close_btn.mouse_entered.connect(func(): close_btn.modulate = Color(1.18, 1.24, 1.28, 1.0))
		close_btn.mouse_exited.connect(func(): close_btn.modulate = Color.WHITE)
		close_btn.button_down.connect(func(): close_btn.modulate = Color(0.86, 0.90, 0.95, 1.0))
		close_btn.button_up.connect(func(): close_btn.modulate = Color(1.18, 1.24, 1.28, 1.0))
	if tab_weapons_btn:
		tab_weapons_btn.pressed.connect(func(): _select_tab("weapons"))
	if tab_ammo_btn:
		tab_ammo_btn.pressed.connect(func(): _select_tab("ammo"))
	if tab_gear_btn:
		tab_gear_btn.pressed.connect(func(): _select_tab("gear"))

	if is_instance_valid(GameState):
		if not GameState.currency_changed.is_connected(_on_state_changed):
			GameState.currency_changed.connect(_on_state_changed)
		if GameState.has_signal("shop_inventory_changed") and not GameState.shop_inventory_changed.is_connected(_refresh_ui):
			GameState.shop_inventory_changed.connect(_refresh_ui)
		if GameState.has_signal("ammo_changed") and not GameState.ammo_changed.is_connected(_refresh_ui):
			GameState.ammo_changed.connect(_refresh_ui)

	_build_category_filters()
	_current_tab = "weapons"
	if category_row:
		category_row.visible = true
	_do_refresh_ui()
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_open", -12.0, 0.97, 1.03, 120)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if is_instance_valid(SfxManager):
			SfxManager.play("ui_close", -12.0, 0.97, 1.03, 120)
		queue_free()
		get_viewport().set_input_as_handled()


func _build_category_filters() -> void:
	if category_row == null:
		return
	for child in category_row.get_children():
		category_row.remove_child(child)
		child.queue_free()
	_cat_buttons.clear()

	var filters: Array[Dictionary] = [{"id": "all", "label": "Semua Senjata"}]
	for cid in WeaponCatalog.CATEGORY_ORDER:
		filters.append({"id": cid, "label": WeaponCatalog.get_category_name(cid)})

	for f in filters:
		var cid: String = f["id"]
		var btn := Button.new()
		btn.text = f["label"]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 38)
		btn.add_theme_font_size_override("font_size", 15)
		btn.pressed.connect(func():
			_weapon_cat = cid
			_refresh_ui()
		)
		category_row.add_child(btn)
		_cat_buttons[cid] = btn


func _select_tab(tab_name: String) -> void:
	_current_tab = tab_name
	var show_cats := (tab_name == "weapons")
	if category_row:
		category_row.visible = show_cats
	if scroll_container:
		scroll_container.offset_top = 216.0 if show_cats else 166.0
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


func _style_tab(btn: Button, active: bool, accent: Color = Color(0.35, 0.96, 0.90, 1.0)) -> void:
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
	btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0) if active else Color(0.88, 0.96, 1.0, 0.96))
	btn.add_theme_color_override("font_hover_color", Color(0.92, 0.98, 1.0, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(0.84, 0.94, 1.0, 1.0))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _style_action_btn(btn: Button, accent: Color, is_owned: bool, disabled_state: bool) -> void:
	var base_bg: Color
	var border_col: Color
	if is_owned:
		base_bg = Color(0.08, 0.34, 0.24, 0.92)
		border_col = Color(0.32, 0.88, 0.62, 0.85)
	elif disabled_state:
		base_bg = Color(0.14, 0.17, 0.22, 0.88)
		border_col = Color(0.32, 0.36, 0.44, 0.65)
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
	btn.add_theme_color_override("font_disabled_color", Color(0.68, 0.96, 0.80, 0.95) if is_owned else Color(0.62, 0.68, 0.74, 0.85))
	btn.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.12, 1.0))
	btn.add_theme_constant_override("outline_size", 3)
	btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled_state else Control.CURSOR_POINTING_HAND


func _on_state_changed(_val: int) -> void:
	_refresh_ui()


func _refresh_ui() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	call_deferred("_do_refresh_ui")


func _do_refresh_ui() -> void:
	_refresh_queued = false
	if not is_inside_tree():
		return
	var pearls := GameState.currency if is_instance_valid(GameState) else 0
	if pearls_label:
		pearls_label.text = "Abyssal Pearls: %d" % pearls

	_style_tab(tab_weapons_btn, _current_tab == "weapons", Color(0.38, 0.94, 1.0, 1.0))
	_style_tab(tab_ammo_btn, _current_tab == "ammo", Color(1.0, 0.64, 0.26, 1.0))
	_style_tab(tab_gear_btn, _current_tab == "gear", Color(1.0, 0.84, 0.40, 1.0))
	if tab_gear_btn:
		var rec_f3 := _is_deep_lantern_recommended()
		tab_gear_btn.text = "BATTLE GEAR  ★ LT. 3" if rec_f3 else "BATTLE GEAR"

	for cid in _cat_buttons:
		var c_accent: Color = Color(0.38, 0.94, 1.0, 1.0)
		if WeaponCatalog.CATEGORY_META.has(cid):
			c_accent = WeaponCatalog.CATEGORY_META[cid].get("accent", c_accent)
		_style_tab(_cat_buttons[cid], _weapon_cat == cid, c_accent)

	if content_vbox == null or not is_instance_valid(GameState):
		return
	for child in content_vbox.get_children():
		content_vbox.remove_child(child)
		child.queue_free()

	match _current_tab:
		"weapons":
			_populate_weapons(pearls)
		"ammo":
			_populate_ammo(pearls)
		"gear":
			_populate_gear(pearls)


func _create_card(icon_tex: Texture2D, accent: Color, title: String, subtitle: String, stats_text: String, status_text: String, btn_text: String, btn_disabled: bool, on_buy: Callable) -> PanelContainer:
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.03, 0.09, 0.16, 0.86)
	card_style.border_color = Color(accent.r, accent.g, accent.b, 0.62)
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(8)
	card_style.content_margin_left = 12
	card_style.content_margin_right = 12
	card_style.content_margin_top = 8
	card_style.content_margin_bottom = 8

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 96)
	panel.add_theme_stylebox_override("panel", card_style)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	panel.add_child(hbox)

	var icon_frame := WeaponCatalog.build_item_icon_frame(icon_tex, accent, true, Vector2(104, 68))
	hbox.add_child(icon_frame)

	var info_box := VBoxContainer.new()
	info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_box.alignment = BoxContainer.ALIGNMENT_CENTER
	info_box.add_theme_constant_override("separation", 4)
	hbox.add_child(info_box)

	var title_lbl := Label.new()
	title_lbl.text = title
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", Color(0.92, 0.99, 1.0, 1.0))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.07, 0.14, 1.0))
	title_lbl.add_theme_constant_override("outline_size", 3)
	info_box.add_child(title_lbl)

	if not subtitle.is_empty():
		var desc_lbl := Label.new()
		desc_lbl.text = subtitle
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 16)
		desc_lbl.add_theme_color_override("font_color", Color(0.68, 0.88, 0.95, 0.95))
		info_box.add_child(desc_lbl)

	if not stats_text.is_empty():
		var stat_lbl := Label.new()
		stat_lbl.text = stats_text
		stat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stat_lbl.add_theme_font_size_override("font_size", 16)
		stat_lbl.add_theme_color_override("font_color", accent)
		info_box.add_child(stat_lbl)

	var status_lbl := Label.new()
	status_lbl.custom_minimum_size = Vector2(142, 0)
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_lbl.text = status_text
	status_lbl.add_theme_font_size_override("font_size", 15)
	status_lbl.add_theme_color_override("font_color", Color(0.45, 0.98, 0.82, 1.0))
	status_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.07, 0.14, 1.0))
	status_lbl.add_theme_constant_override("outline_size", 3)
	hbox.add_child(status_lbl)

	var buy_btn := Button.new()
	buy_btn.custom_minimum_size = Vector2(176, 56)
	buy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy_btn.text = btn_text
	buy_btn.add_theme_font_size_override("font_size", 17)
	buy_btn.disabled = btn_disabled
	_style_action_btn(buy_btn, accent, btn_text.begins_with("DIMILIKI") or btn_text.begins_with("PENUH"), btn_disabled)
	if not btn_disabled:
		buy_btn.pressed.connect(on_buy)
	hbox.add_child(buy_btn)

	return panel


func _populate_weapons(pearls: int) -> void:
	var weapons := WeaponCatalog.get_weapons_by_category(_weapon_cat)
	for w in weapons:
		var wid: String = w["id"]
		var owned := GameState.owns_weapon(wid)
		var lvl := GameState.get_weapon_level(wid)
		var cost := int(w["cost"])
		var cat_name := WeaponCatalog.get_category_name(w["category"])
		var cat_meta: Dictionary = WeaponCatalog.CATEGORY_META.get(w["category"], {})
		var accent: Color = cat_meta.get("accent", Color(0.35, 0.92, 1.0, 1.0))

		var eff_lvl := maxi(1, lvl)
		var eff := WeaponCatalog.get_weapon_effective_stats(wid, eff_lvl)
		var stats_parts: Array[String] = []
		if bool(w.get("is_laser", false)):
			var max_dmg := roundi(float(eff["damage"]) * float(eff.get("laser_max_damage_mult", 3.6)))
			stats_parts.append("DMG %d–%d" % [int(eff["damage"]), max_dmg])
			stats_parts.append("Charge %.0fs" % float(eff.get("laser_max_charge_time", 2.0)))
			stats_parts.append("Tembus %d+" % int(eff["pierce"]))
			stats_parts.append("Overheat %.1fs" % float(eff.get("laser_overheat_cooldown", 5.5)))
		else:
			stats_parts.append("DMG %d" % int(eff["damage"]))
			if int(eff.get("mag_size", 0)) > 0:
				var cur_mag := GameState.get_effective_mag_size(wid, eff_lvl)
				var cur_max := GameState.get_effective_max_ammo(wid, eff_lvl)
				if cur_max < 0:
					stats_parts.append("Mag %d (∞)" % cur_mag)
				elif not owned:
					var max_lv_mag := GameState.get_effective_mag_size(wid, WeaponCatalog.WEAPON_MAX_LEVEL)
					var max_lv_cap := GameState.get_effective_max_ammo(wid, WeaponCatalog.WEAPON_MAX_LEVEL)
					var mag_str := "%d–%d" % [cur_mag, max_lv_mag] if max_lv_mag > cur_mag else str(cur_mag)
					var cap_str := "%d–%d" % [cur_max, max_lv_cap] if max_lv_cap > cur_max else str(cur_max)
					stats_parts.append("Mag %s / Maks %s" % [mag_str, cap_str])
				else:
					stats_parts.append("Mag %d / Maks %d" % [cur_mag, cur_max])
			stats_parts.append("CD %.2fs" % float(eff["fire_rate"]))
			if int(eff["pellets"]) > 1:
				stats_parts.append("%dx Peluru" % int(eff["pellets"]))
			if int(eff["pierce"]) > 0:
				stats_parts.append("Tembus %d" % int(eff["pierce"]))
			if float(eff["splash_radius"]) > 0.0:
				stats_parts.append("AoE %.0fpx" % float(eff["splash_radius"]))
		var stats_line := "  •  ".join(stats_parts)

		var status_text := cat_name
		if owned:
			if WeaponCatalog.requires_ammo_purchase(wid):
				var cur_tot := GameState.get_weapon_total_ammo(wid)
				var max_tot := GameState.get_effective_max_ammo(wid)
				status_text = "DIMILIKI (Lv.%d)\nPeluru: %d/%d" % [lvl, cur_tot, max_tot]
			elif bool(w.get("is_laser", false)):
				status_text = "DIMILIKI (Lv.%d)\nSistem Charge" % lvl
			else:
				status_text = "DIMILIKI (Lv.%d)\nPeluru: ∞" % lvl
		var btn_text := "DIMILIKI ✓" if owned else ("BELI %d P" % cost)
		var btn_disabled := owned or (pearls < cost)

		var card := _create_card(
			WeaponCatalog.get_weapon_icon(wid),
			accent,
			"%s  [%s]" % [String(w["name"]), cat_name],
			"",
			stats_line,
			status_text,
			btn_text,
			btn_disabled,
			func(): _on_buy_weapon(w)
		)
		content_vbox.add_child(card)


func _is_deep_lantern_recommended() -> bool:
	if not is_instance_valid(GameState) or GameState.owns_gear("deep_lantern"):
		return false
	var unlocked_fl := LobbyProgressState.current_unlocked_floor if is_instance_valid(LobbyProgressState) else (StageManager.max_unlocked_level if is_instance_valid(StageManager) else 1)
	return unlocked_fl == 3


func _populate_ammo(pearls: int) -> void:
	var note_panel := PanelContainer.new()
	var note_sb := _make_colored_box(Color(0.05, 0.14, 0.22, 0.92), Color(1.0, 0.68, 0.28, 0.72), 8, 2)
	note_sb.content_margin_top = 8
	note_sb.content_margin_bottom = 8
	note_panel.add_theme_stylebox_override("panel", note_sb)
	var note_lbl := Label.new()
	note_lbl.text = "⚠ Peluru TIDAK di-reset saat masuk atau selesai Stage — sisa peluru tersimpan sesuai pemakaian.\nPistol memiliki peluru ∞ (gratis) & Photon Laser menggunakan sistem Charge/Overheat tanpa peluru."
	note_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_lbl.add_theme_font_size_override("font_size", 15)
	note_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.62, 0.98))
	note_panel.add_child(note_lbl)
	content_vbox.add_child(note_panel)

	var ammo_weapons := WeaponCatalog.get_purchasable_ammo_weapons()
	for w in ammo_weapons:
		var wid: String = w["id"]
		var owned := GameState.owns_weapon(wid)
		var cat_name := WeaponCatalog.get_category_name(w["category"])
		var cat_meta: Dictionary = WeaponCatalog.CATEGORY_META.get(w["category"], {})
		var accent: Color = cat_meta.get("accent", Color(1.0, 0.68, 0.34, 1.0))

		var pack_amount := int(w.get("ammo_pack_amount", 1))
		var pack_title := String(w.get("ammo_pack_name", "Amunisi %s (+%d Peluru)" % [cat_name, pack_amount]))
		var eff_mag := GameState.get_effective_mag_size(wid)
		var eff_max := GameState.get_effective_max_ammo(wid)
		var cur_total := GameState.get_weapon_total_ammo(wid)
		var room_left := maxi(0, eff_max - cur_total)
		var actual_gain := mini(pack_amount, room_left)

		var subtitle := "Untuk: %s  [%s]" % [String(w["name"]), cat_name]
		var stats_line := "Isi Paket: +%d Peluru  •  Mag %d  •  Kapasitas Maks: %d Peluru" % [pack_amount, eff_mag, eff_max]

		var status_text := ""
		var btn_text := ""
		var btn_disabled := false

		if not owned:
			status_text = "SENJATA\nBELUM DIBELI"
			btn_text = "TERKUNCI"
			btn_disabled = true
		elif room_left <= 0:
			status_text = "Peluru:\n%d / %d" % [cur_total, eff_max]
			btn_text = "PENUH ✓"
			btn_disabled = true
		else:
			var refill_cost := GameState.get_ammo_refill_cost(wid)
			status_text = "Peluru:\n%d / %d" % [cur_total, eff_max]
			btn_text = "BELI +%d (%d P)" % [actual_gain, refill_cost]
			btn_disabled = (pearls < refill_cost)

		var card := _create_card(
			WeaponCatalog.get_ammo_pack_icon(wid),
			accent,
			pack_title,
			subtitle,
			stats_line,
			status_text,
			btn_text,
			btn_disabled,
			func(): _on_buy_ammo(w)
		)
		content_vbox.add_child(card)


func _on_buy_ammo(w: Dictionary) -> void:
	if not is_instance_valid(GameState):
		return
	var wid: String = w["id"]
	var added := GameState.buy_weapon_ammo(wid)
	if added > 0:
		var cur_tot := GameState.get_weapon_total_ammo(wid)
		var eff_max := GameState.get_effective_max_ammo(wid)
		_set_feedback("+%d Peluru ditambahkan untuk %s! (Total: %d / %d)" % [added, String(w["name"]), cur_tot, eff_max], Color(0.45, 1.0, 0.78, 1.0))
	elif not GameState.owns_weapon(wid):
		if is_instance_valid(SfxManager):
			SfxManager.play("ui_error", -10.5, 0.96, 1.04, 150)
		_set_feedback("Beli senjata %s terlebih dahulu di tab SENJATA!" % String(w["name"]), Color(1.0, 0.82, 0.42, 1.0))
	elif GameState.get_weapon_total_ammo(wid) >= GameState.get_effective_max_ammo(wid):
		if is_instance_valid(SfxManager):
			SfxManager.play("ui_error", -10.5, 0.96, 1.04, 150)
		_set_feedback("Peluru %s sudah penuh!" % String(w["name"]), Color(1.0, 0.85, 0.42, 1.0))
	else:
		if is_instance_valid(SfxManager):
			SfxManager.play("ui_error", -10.5, 0.96, 1.04, 150)
		_set_feedback("Pearls tidak cukup untuk membeli amunisi %s!" % String(w["name"]), Color(1.0, 0.45, 0.45, 1.0))
	_refresh_ui()


func _populate_gear(pearls: int) -> void:
	var rec_lantern := _is_deep_lantern_recommended()
	for gear in WeaponCatalog.BATTLE_GEAR:
		var gid: String = gear["id"]
		var owned := GameState.owns_gear(gid)
		var cost := int(gear["cost"])
		var accent: Color = gear.get("accent", Color(1.0, 0.84, 0.40, 1.0))
		var highlight_f3 := (gid == "deep_lantern" and rec_lantern)

		var title_str := "%s   [★ REKOMENDASI LT. 3]" % String(gear["name"]) if highlight_f3 else String(gear["name"])
		var status_text := "DIMILIKI\nEfek Pasif" if owned else ("★ REKOMENDASI\nLT. 3" if highlight_f3 else "Efek Pasif")
		var btn_text := "DIMILIKI ✓" if owned else ("BELI %d P" % cost)
		var btn_disabled := owned or (pearls < cost)

		var card := _create_card(
			WeaponCatalog.get_gear_icon(gid),
			Color(1.0, 0.86, 0.28, 1.0) if highlight_f3 else accent,
			title_str,
			"",
			String(gear["desc"]),
			status_text,
			btn_text,
			btn_disabled,
			func(): _on_buy_gear(gear)
		)
		if highlight_f3:
			var hl_sb := card.get_theme_stylebox("panel") as StyleBoxFlat
			if hl_sb:
				hl_sb = hl_sb.duplicate() as StyleBoxFlat
				hl_sb.bg_color = Color(0.11, 0.08, 0.20, 0.95)
				hl_sb.border_color = Color(1.0, 0.86, 0.28, 1.0)
				hl_sb.set_border_width_all(3)
				card.add_theme_stylebox_override("panel", hl_sb)
		content_vbox.add_child(card)


func _on_buy_weapon(w: Dictionary) -> void:
	if not is_instance_valid(GameState):
		return
	var wid: String = w["id"]
	if GameState.buy_weapon(wid):
		if WeaponCatalog.requires_ammo_purchase(wid):
			_set_feedback("Berhasil membeli %s! Beli pelurunya dulu di tab AMUNISI (PELURU) sebelum masuk Stage." % String(w["name"]), Color(1.0, 0.88, 0.42, 1.0))
		else:
			_set_feedback("Berhasil membeli %s! Atur di Profile & Inventory [TAB], atau upgrade di Upgrade Station." % String(w["name"]), Color(0.45, 1.0, 0.75, 1.0))
	else:
		if is_instance_valid(SfxManager):
			SfxManager.play("ui_error", -10.5, 0.96, 1.04, 150)
		_set_feedback("Pearls tidak cukup untuk membeli %s!" % String(w["name"]), Color(1.0, 0.45, 0.45, 1.0))
	_refresh_ui()


func _on_buy_gear(gear: Dictionary) -> void:
	if not is_instance_valid(GameState):
		return
	var gid: String = gear["id"]
	var ok := GameState.buy_gear(gid, int(gear["cost"]), 1)
	if ok:
		if GameState.is_gear_equipped(gid):
			_set_feedback("%s dibeli & langsung terpasang!" % String(gear["name"]), Color(0.45, 1.0, 0.72, 1.0))
		else:
			_set_feedback("%s dibeli! Slot gear penuh (maks 2), atur di Inventory [TAB]." % String(gear["name"]), Color(1.0, 0.85, 0.42, 1.0))
	else:
		if is_instance_valid(SfxManager):
			SfxManager.play("ui_error", -10.5, 0.96, 1.04, 150)
		_set_feedback("Pearls tidak cukup untuk membeli %s!" % String(gear["name"]), Color(1.0, 0.45, 0.45, 1.0))
	_refresh_ui()


func _set_feedback(msg: String, color: Color) -> void:
	if feedback_label:
		feedback_label.text = msg
		feedback_label.modulate = color
