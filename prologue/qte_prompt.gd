extends CanvasLayer

signal mash_tick(progress_ratio: float)
signal qte_completed

# ============================================================
# QTE PROMPT — REUSABLE MASH [SPACE] / [E] + PROGRESS BAR
# ============================================================

var _action_name: String = "dash"
var _key_label_text: String = "SPACE"
var _title_text: String = "TERTIMBUN RERUNTUHAN!"
var _instruction_text: String = "Tekan [SPACE] berkali-kali untuk menggeser reruntuhan!"
var _accent: Color = Color(0.38, 0.94, 1.0, 1.0)

var _progress: float = 0.0
var _step_gain: float = 13.5
var _decay_per_sec: float = 10.0
var _active: bool = false
var _pulse_time: float = 0.0
var _key_scale_vel: float = 0.0

var _panel: PanelContainer
var _title_lbl: Label
var _desc_lbl: Label
var _keycap_panel: PanelContainer
var _keycap_lbl: Label
var _bar: ProgressBar
var _pct_lbl: Label
var _base_panel_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	layer = 40
	_build_ui()
	visible = false


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -360.0
	_panel.offset_right = 360.0
	_panel.offset_top = -250.0
	_panel.offset_bottom = -54.0
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.07, 0.13, 0.94)
	sb.border_color = _accent
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	_panel.add_theme_stylebox_override("panel", sb)
	root.add_child(_panel)
	_base_panel_pos = Vector2(_panel.offset_left, _panel.offset_top)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 24)
	_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.48, 1.0))
	_title_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 1.0))
	_title_lbl.add_theme_constant_override("outline_size", 4)
	vbox.add_child(_title_lbl)

	var mid_row := HBoxContainer.new()
	mid_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mid_row.add_theme_constant_override("separation", 16)
	vbox.add_child(mid_row)

	_keycap_panel = PanelContainer.new()
	_keycap_panel.custom_minimum_size = Vector2(124, 52)
	var ksb := StyleBoxFlat.new()
	ksb.bg_color = Color(0.10, 0.24, 0.36, 0.98)
	ksb.border_color = Color(0.55, 0.98, 1.0, 1.0)
	ksb.set_border_width_all(3)
	ksb.border_width_bottom = 6
	ksb.set_corner_radius_all(10)
	ksb.content_margin_left = 16
	ksb.content_margin_right = 16
	_keycap_panel.add_theme_stylebox_override("panel", ksb)
	mid_row.add_child(_keycap_panel)

	_keycap_lbl = Label.new()
	_keycap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_keycap_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_keycap_lbl.add_theme_font_size_override("font_size", 24)
	_keycap_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	_keycap_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.12, 1.0))
	_keycap_lbl.add_theme_constant_override("outline_size", 4)
	_keycap_panel.add_child(_keycap_lbl)

	_desc_lbl = Label.new()
	_desc_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_desc_lbl.add_theme_font_size_override("font_size", 19)
	_desc_lbl.add_theme_color_override("font_color", Color(0.90, 0.96, 1.0, 1.0))
	mid_row.add_child(_desc_lbl)

	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 12)
	vbox.add_child(bar_row)

	_bar = ProgressBar.new()
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.custom_minimum_size = Vector2(0, 26)
	_bar.min_value = 0.0
	_bar.max_value = 100.0
	_bar.value = 0.0
	_bar.show_percentage = false

	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.05, 0.09, 0.14, 0.96)
	bar_bg.border_color = Color(0.28, 0.56, 0.72, 0.85)
	bar_bg.set_border_width_all(2)
	bar_bg.set_corner_radius_all(6)
	_bar.add_theme_stylebox_override("background", bar_bg)

	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color(0.32, 0.95, 0.86, 1.0)
	bar_fill.set_corner_radius_all(5)
	_bar.add_theme_stylebox_override("fill", bar_fill)
	bar_row.add_child(_bar)

	_pct_lbl = Label.new()
	_pct_lbl.custom_minimum_size = Vector2(64, 0)
	_pct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pct_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pct_lbl.text = "0%"
	_pct_lbl.add_theme_font_size_override("font_size", 20)
	_pct_lbl.add_theme_color_override("font_color", Color(0.55, 0.98, 1.0, 1.0))
	bar_row.add_child(_pct_lbl)


func start_qte(
	action_name: String,
	key_text: String,
	title: String,
	instruction: String,
	accent: Color = Color(0.38, 0.94, 1.0, 1.0),
	step_gain: float = 13.5,
	decay_rate: float = 9.0
) -> void:
	_action_name = action_name
	_key_label_text = key_text
	_title_text = title
	_instruction_text = instruction
	_accent = accent
	_step_gain = step_gain
	_decay_per_sec = decay_rate
	_progress = 0.0
	_active = true

	if _title_lbl:
		_title_lbl.text = _title_text
	if _desc_lbl:
		_desc_lbl.text = _instruction_text
	if _keycap_lbl:
		_keycap_lbl.text = _key_label_text
	if _panel:
		var sb := _panel.get_theme_stylebox("panel") as StyleBoxFlat
		if sb:
			sb.border_color = _accent
	if _bar:
		_bar.value = 0.0
		var fill := _bar.get_theme_stylebox("fill") as StyleBoxFlat
		if fill:
			fill.bg_color = _accent
	if _pct_lbl:
		_pct_lbl.text = "0%"
	visible = true


func stop_qte() -> void:
	_active = false
	visible = false


func _process(delta: float) -> void:
	if not _active:
		return
	_pulse_time += delta
	if _progress > 0.0:
		_progress = maxf(0.0, _progress - _decay_per_sec * delta)
	_sync_bar()

	if _keycap_panel:
		_keycap_panel.pivot_offset = _keycap_panel.size * 0.5
		var pulse := 1.0 + 0.07 * sin(_pulse_time * 10.0) + _key_scale_vel
		_keycap_panel.scale = Vector2(pulse, pulse)
		_key_scale_vel = move_toward(_key_scale_vel, 0.0, delta * 2.2)


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed(_action_name, false):
		_on_mash()
		get_viewport().set_input_as_handled()


func _on_mash() -> void:
	_progress = minf(100.0, _progress + _step_gain)
	_key_scale_vel = 0.22
	_sync_bar()

	if is_instance_valid(SfxManager):
		SfxManager.play("enemy_hit", -11.0, 0.72 + (_progress / 100.0) * 0.45, 0.78 + (_progress / 100.0) * 0.45)

	# Quick horizontal jolt on panel
	if _panel:
		var tw := create_tween()
		var jx := randf_range(-8.0, 8.0)
		var jy := randf_range(-4.0, 4.0)
		tw.tween_property(_panel, "offset_left", _base_panel_pos.x + jx, 0.03)
		tw.parallel().tween_property(_panel, "offset_top", _base_panel_pos.y + jy, 0.03)
		tw.tween_property(_panel, "offset_left", _base_panel_pos.x, 0.06)
		tw.parallel().tween_property(_panel, "offset_top", _base_panel_pos.y, 0.06)

	mash_tick.emit(_progress / 100.0)

	if _progress >= 100.0:
		_active = false
		if is_instance_valid(SfxManager):
			SfxManager.play("stage_clear", -9.0, 1.02, 1.08)
		visible = false
		qte_completed.emit()


func _sync_bar() -> void:
	if _bar:
		_bar.value = _progress
	if _pct_lbl:
		_pct_lbl.text = "%d%%" % roundi(_progress)
