class_name ConfirmDialog
extends CanvasLayer

signal confirmed
signal cancelled

const TEX_BTN_NORM: Texture2D = preload("res://ui/main_menu/assets/btn_normal.png")
const TEX_BTN_HOV: Texture2D = preload("res://ui/main_menu/assets/btn_hover.png")
const TEX_BTN_PRS: Texture2D = preload("res://ui/main_menu/assets/btn_pressed.png")

var _title_text: String = "KONFIRMASI"
var _message_text: String = "Apakah kamu yakin?"
var _yes_text: String = "YA"
var _no_text: String = "TIDAK"
var _is_danger: bool = false

var _center_root: Control = null
var _dim_overlay: ColorRect = null
var _yes_btn: TextureButton = null
var _no_btn: TextureButton = null


static func show_dialog(
	parent: Node,
	title: String,
	message: String,
	on_confirm: Callable,
	yes_text: String = "YA",
	no_text: String = "TIDAK",
	is_danger: bool = false
) -> ConfirmDialog:
	var dlg := ConfirmDialog.new()
	dlg._title_text = title
	dlg._message_text = message
	dlg._yes_text = yes_text
	dlg._no_text = no_text
	dlg._is_danger = is_danger
	if on_confirm.is_valid():
		dlg.confirmed.connect(on_confirm)
	parent.add_child(dlg)
	return dlg


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	_build_ui()
	call_deferred("_play_intro")


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		_on_no_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		var focused := get_viewport().gui_get_focus_owner()
		if focused == _no_btn:
			_on_no_pressed()
		elif focused == _yes_btn or not _is_danger:
			_on_yes_pressed()
		else:
			_on_no_pressed()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	_dim_overlay = ColorRect.new()
	_dim_overlay.name = "DimOverlay"
	_dim_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim_overlay.color = Color(0.01, 0.03, 0.07, 0.78)
	_dim_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim_overlay)

	var center_box := CenterContainer.new()
	center_box.name = "CenterBox"
	center_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center_box)

	var accent := Color(1.0, 0.36, 0.36, 0.95) if _is_danger else Color(0.32, 0.88, 0.96, 0.92)
	var panel := PanelContainer.new()
	panel.name = "CenterRoot"
	panel.custom_minimum_size = Vector2(600, 290)
	_center_root = panel
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.025, 0.065, 0.115, 0.98)
	sb.border_color = accent
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.78)
	sb.shadow_size = 16
	sb.content_margin_left = 32
	sb.content_margin_right = 32
	sb.content_margin_top = 26
	sb.content_margin_bottom = 26
	panel.add_theme_stylebox_override("panel", sb)
	center_box.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(536, 0)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 18)
	panel.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.text = _title_text
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 28)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.72, 1.0) if _is_danger else Color(0.86, 0.98, 1.0, 1.0))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.14, 1.0))
	title_lbl.add_theme_constant_override("outline_size", 5)
	vbox.add_child(title_lbl)

	var msg_lbl := Label.new()
	msg_lbl.text = _message_text
	msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	msg_lbl.add_theme_font_size_override("font_size", 19)
	msg_lbl.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0, 0.96))
	vbox.add_child(msg_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 24)
	vbox.add_child(btn_row)

	var yes_color := Color(1.0, 0.80, 0.80, 1.0) if _is_danger else Color(0.88, 1.0, 0.94, 1.0)
	_yes_btn = _make_action_button(_yes_text, yes_color)
	_yes_btn.pressed.connect(_on_yes_pressed)
	btn_row.add_child(_yes_btn)

	_no_btn = _make_action_button(_no_text, Color(0.90, 0.96, 1.0, 1.0))
	_no_btn.pressed.connect(_on_no_pressed)
	btn_row.add_child(_no_btn)

	if _is_danger:
		_no_btn.call_deferred("grab_focus")
	else:
		_yes_btn.call_deferred("grab_focus")


func _make_action_button(label_text: String, text_color: Color) -> TextureButton:
	var btn := TextureButton.new()
	btn.texture_normal = TEX_BTN_NORM
	btn.texture_hover = TEX_BTN_HOV
	btn.texture_pressed = TEX_BTN_PRS
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_SCALE
	btn.custom_minimum_size = Vector2(216, 74)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var lbl := Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.text = label_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_color", text_color)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.16, 1.0))
	lbl.add_theme_constant_override("outline_size", 4)
	btn.add_child(lbl)
	return btn


func _play_intro() -> void:
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_dialog", -11.0, 0.98, 1.02)
	if _dim_overlay:
		_dim_overlay.modulate.a = 0.0
	if _center_root:
		_center_root.modulate.a = 0.0
		_center_root.scale = Vector2(0.92, 0.92)
		_center_root.pivot_offset = _center_root.size * 0.5

	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	if _dim_overlay:
		tw.tween_property(_dim_overlay, "modulate:a", 1.0, 0.16)
	if _center_root:
		tw.tween_property(_center_root, "modulate:a", 1.0, 0.16)
		tw.tween_property(_center_root, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_yes_pressed() -> void:
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_confirm", -10.5, 0.98, 1.04)
	confirmed.emit()
	queue_free()


func _on_no_pressed() -> void:
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_cancel", -12.0, 0.96, 1.04)
	cancelled.emit()
	queue_free()
