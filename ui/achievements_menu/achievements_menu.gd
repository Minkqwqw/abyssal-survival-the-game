extends CanvasLayer

signal menu_closed

const TEX_CLOSE: Texture2D = preload("res://ui/main_menu/assets/btn_close.png")

var _active_category: String = "all"
var _tab_buttons: Dictionary = {}
var _summary_label: Label = null
var _summary_bar: ProgressBar = null
var _grid: GridContainer = null


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	if is_instance_valid(AchievementManager):
		if not AchievementManager.achievements_changed.is_connected(_refresh_all):
			AchievementManager.achievements_changed.connect(_refresh_all)
	_refresh_all()


func _exit_tree() -> void:
	if is_instance_valid(AchievementManager):
		if AchievementManager.achievements_changed.is_connected(_refresh_all):
			AchievementManager.achievements_changed.disconnect(_refresh_all)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_close", -12.0, 0.96, 1.04)
	menu_closed.emit()
	queue_free()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.025, 0.055, 0.84)
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1200, 800)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.022, 0.052, 0.095, 0.97)
	psb.border_color = Color(0.34, 0.88, 0.98, 0.85)
	psb.set_border_width_all(3)
	psb.set_corner_radius_all(14)
	psb.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	psb.shadow_size = 6
	psb.content_margin_left = 26
	psb.content_margin_right = 26
	psb.content_margin_top = 20
	psb.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", psb)
	center.add_child(panel)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 14)
	panel.add_child(main_vbox)

	# ---- HEADER ROW ----
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 16)
	main_vbox.add_child(header_row)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 4)
	header_row.add_child(title_col)

	var title_lbl := Label.new()
	title_lbl.text = "PENCAPAIAN"
	title_lbl.add_theme_font_size_override("font_size", 34)
	title_lbl.add_theme_color_override("font_color", Color(0.88, 0.98, 1.0, 1.0))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.12, 1.0))
	title_lbl.add_theme_constant_override("outline_size", 5)
	title_col.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "Selesaikan tantangan di seluruh kedalaman palung untuk meraih seluruh medali."
	sub_lbl.add_theme_font_size_override("font_size", 15)
	sub_lbl.add_theme_color_override("font_color", Color(0.64, 0.86, 0.94, 0.88))
	title_col.add_child(sub_lbl)

	# Progress summary box
	var sum_box := VBoxContainer.new()
	sum_box.custom_minimum_size = Vector2(280, 0)
	sum_box.alignment = BoxContainer.ALIGNMENT_CENTER
	sum_box.add_theme_constant_override("separation", 6)
	header_row.add_child(sum_box)

	_summary_label = Label.new()
	_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_summary_label.add_theme_font_size_override("font_size", 18)
	_summary_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42, 1.0))
	sum_box.add_child(_summary_label)

	_summary_bar = _create_progress_bar(Color(1.0, 0.84, 0.32, 1.0), 12.0)
	sum_box.add_child(_summary_bar)

	var close_btn := TextureButton.new()
	close_btn.custom_minimum_size = Vector2(54, 54)
	close_btn.texture_normal = TEX_CLOSE
	close_btn.texture_hover = TEX_CLOSE
	close_btn.texture_pressed = TEX_CLOSE
	close_btn.ignore_texture_size = true
	close_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_btn.mouse_entered.connect(func(): close_btn.modulate = Color(1.18, 1.24, 1.28, 1.0))
	close_btn.mouse_exited.connect(func(): close_btn.modulate = Color.WHITE)
	close_btn.pressed.connect(_close)
	header_row.add_child(close_btn)

	# ---- CATEGORY FILTER TABS ----
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	main_vbox.add_child(tab_row)

	var categories: Array[String] = AchievementManager.CATEGORY_ORDER if is_instance_valid(AchievementManager) else ["all"]
	for cat_id in categories:
		var btn := Button.new()
		btn.text = String(AchievementManager.CATEGORY_LABELS.get(cat_id, cat_id.to_upper())) if is_instance_valid(AchievementManager) else cat_id.to_upper()
		btn.custom_minimum_size = Vector2(0, 38)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.add_theme_font_size_override("font_size", 15)
		btn.pressed.connect(_on_category_selected.bind(cat_id))
		tab_row.add_child(btn)
		_tab_buttons[cat_id] = btn

	# ---- SCROLLABLE GRID ----
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_vbox.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_grid)

	# ---- FOOTER HINT ----
	var footer := Label.new()
	footer.text = "Progress Achievements tersimpan otomatis secara global  •  Tekan [ESC] untuk menutup"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 14)
	footer.add_theme_color_override("font_color", Color(0.58, 0.80, 0.88, 0.80))
	main_vbox.add_child(footer)


func _on_category_selected(cat_id: String) -> void:
	_active_category = cat_id
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_click", -14.0, 0.96, 1.06, 60)
	_refresh_all()


func _refresh_all() -> void:
	if not is_instance_valid(AchievementManager) or _grid == null:
		return

	# Update summary
	var summary := AchievementManager.get_summary()
	var comp := int(summary.get("completed", 0))
	var total := maxi(1, int(summary.get("total", 1)))
	if _summary_label:
		_summary_label.text = "TERBUKA: %d / %d (%d%%)" % [comp, total, roundi(float(comp) * 100.0 / float(total))]
	if _summary_bar:
		_summary_bar.max_value = float(total)
		_summary_bar.value = float(comp)

	# Style tabs
	for cat_id in _tab_buttons.keys():
		var btn: Button = _tab_buttons[cat_id]
		var active := (String(cat_id) == _active_category)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.10, 0.34, 0.48, 0.98) if active else Color(0.04, 0.10, 0.17, 0.90)
		sb.border_color = Color(0.45, 0.95, 1.0, 1.0) if active else Color(0.24, 0.54, 0.68, 0.55)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		btn.add_theme_stylebox_override("normal", sb)
		var hsb := sb.duplicate() as StyleBoxFlat
		hsb.bg_color = sb.bg_color.lightened(0.08)
		btn.add_theme_stylebox_override("hover", hsb)
		btn.add_theme_stylebox_override("pressed", hsb)
		btn.add_theme_color_override("font_color", Color(0.98, 1.0, 1.0, 1.0) if active else Color(0.72, 0.88, 0.96, 0.92))

	# Rebuild cards
	for c in _grid.get_children():
		c.queue_free()

	for def in AchievementManager.ACHIEVEMENTS:
		var cat := String(def.get("category", "story"))
		if _active_category != "all" and cat != _active_category:
			continue
		_grid.add_child(_create_achievement_card(def))


func _create_achievement_card(def: Dictionary) -> Control:
	var ach_id := String(def["id"])
	var prog := AchievementManager.get_achievement_progress(ach_id)
	var is_tiered := bool(prog.get("is_tiered", false))
	var unlocked := bool(prog.get("unlocked", false))
	var completed := bool(prog.get("completed", false))
	var accent: Color = def.get("accent", Color(0.42, 0.94, 1.0, 1.0))

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var csb := StyleBoxFlat.new()
	if completed:
		csb.bg_color = Color(0.055, 0.125, 0.185, 0.96)
		csb.border_color = accent
	elif unlocked:
		csb.bg_color = Color(0.045, 0.105, 0.165, 0.95)
		csb.border_color = Color(accent.r, accent.g, accent.b, 0.72)
	else:
		csb.bg_color = Color(0.028, 0.055, 0.095, 0.88)
		csb.border_color = Color(0.20, 0.34, 0.44, 0.45)
	csb.set_border_width_all(2)
	csb.set_corner_radius_all(10)
	csb.content_margin_left = 14
	csb.content_margin_right = 14
	csb.content_margin_top = 12
	csb.content_margin_bottom = 12
	card.add_theme_stylebox_override("panel", csb)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)

	# Medal Icon
	var medal := PanelContainer.new()
	medal.custom_minimum_size = Vector2(56, 56)
	medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var msb := StyleBoxFlat.new()
	msb.bg_color = Color(accent.r, accent.g, accent.b, 0.22 if completed else (0.14 if unlocked else 0.06))
	msb.border_color = accent if unlocked else Color(0.32, 0.44, 0.54, 0.45)
	msb.set_border_width_all(2)
	msb.set_corner_radius_all(28)
	medal.add_theme_stylebox_override("panel", msb)
	var icon_lbl := Label.new()
	icon_lbl.text = "★" if unlocked else "◇"
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon_lbl.add_theme_font_size_override("font_size", 28 if unlocked else 24)
	icon_lbl.add_theme_color_override("font_color", accent if unlocked else Color(0.42, 0.54, 0.64, 0.65))
	medal.add_child(icon_lbl)
	row.add_child(medal)

	# Content column
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 5)
	row.add_child(col)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	col.add_child(top_row)

	var title_lbl := Label.new()
	title_lbl.text = String(def["title"])
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.add_theme_font_size_override("font_size", 19)
	title_lbl.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0, 1.0) if unlocked else Color(0.76, 0.85, 0.92, 0.88))
	top_row.add_child(title_lbl)

	# Status / reward pill
	var status_lbl := Label.new()
	status_lbl.add_theme_font_size_override("font_size", 13)
	if is_tiered:
		var t_cur := int(prog.get("tier", 0))
		var t_max := int(prog.get("max_tier", 4))
		status_lbl.text = "SELESAI (TIER %d/%d) ✓" % [t_cur, t_max] if completed else "TIER %d / %d" % [t_cur, t_max]
		status_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.36, 1.0) if completed else accent)
	elif completed:
		status_lbl.text = "TERBUKA ✓"
		status_lbl.add_theme_color_override("font_color", Color(0.42, 1.0, 0.68, 1.0))
	else:
		status_lbl.text = "TERKUNCI"
		status_lbl.add_theme_color_override("font_color", Color(0.56, 0.68, 0.78, 0.80))
	top_row.add_child(status_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = String(def["desc"])
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 14)
	desc_lbl.add_theme_color_override("font_color", Color(0.78, 0.91, 0.96, 0.92) if unlocked else Color(0.58, 0.72, 0.80, 0.86))
	col.add_child(desc_lbl)

	# Tiered progress UI (Kolektor Mutiara: 1.000 -> 3.000 -> 7.000 -> 10.000)
	if is_tiered:
		var tiers: Array = prog.get("tiers", [])
		var cur_val := int(prog.get("current", 0))
		var target_val := maxi(1, int(prog.get("target", 1000)))
		var tier_cur := int(prog.get("tier", 0))

		var bar := _create_progress_bar(accent, 10.0)
		bar.max_value = float(target_val)
		bar.value = float(mini(cur_val, target_val))
		col.add_child(bar)

		var meta_row := HBoxContainer.new()
		meta_row.add_theme_constant_override("separation", 6)
		col.add_child(meta_row)

		var prog_lbl := Label.new()
		prog_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		prog_lbl.text = "%s / %s Pearls" % [_fmt_num(cur_val), _fmt_num(target_val)]
		prog_lbl.add_theme_font_size_override("font_size", 13)
		prog_lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.70, 0.95))
		meta_row.add_child(prog_lbl)

		for i in range(tiers.size()):
			var chip := Label.new()
			var done_t := (i < tier_cur)
			var val_k := int(tiers[i])
			chip.text = ("%s✓" % _fmt_num(val_k)) if done_t else _fmt_num(val_k)
			chip.add_theme_font_size_override("font_size", 12)
			chip.add_theme_color_override("font_color", Color(1.0, 0.90, 0.36, 1.0) if done_t else Color(0.52, 0.66, 0.76, 0.80))
			meta_row.add_child(chip)
	else:
		var target := int(prog.get("target", 1))
		if target > 1:
			var cur := int(prog.get("current", 0))
			var bar := _create_progress_bar(accent if completed else Color(0.36, 0.82, 0.96, 0.90), 8.0)
			bar.max_value = float(target)
			bar.value = float(mini(cur, target))
			col.add_child(bar)

			var p_lbl := Label.new()
			p_lbl.text = "Progress: %d / %d" % [mini(cur, target), target]
			p_lbl.add_theme_font_size_override("font_size", 13)
			p_lbl.add_theme_color_override("font_color", Color(0.74, 0.92, 0.98, 0.90))
			col.add_child(p_lbl)

	return card


func _create_progress_bar(fill_col: Color, bar_h: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, bar_h)
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.12, 0.19, 0.95)
	bg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _fmt_num(n: int) -> String:
	var s := str(n)
	var out := ""
	var cnt := 0
	for i in range(s.length() - 1, -1, -1):
		if cnt > 0 and cnt % 3 == 0:
			out = "." + out
		out = s[i] + out
		cnt += 1
	return out
