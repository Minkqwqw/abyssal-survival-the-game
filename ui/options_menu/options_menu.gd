extends CanvasLayer

signal menu_closed

const THEME_NAMES: Array[String] = [
	"Tema 1: Kraken Abyss",
	"Tema 2: Trench Canyon"
]

@onready var tex_unchecked: Texture2D = preload("res://ui/main_menu/assets/checkbox_unchecked.png")
@onready var tex_checked: Texture2D = preload("res://ui/main_menu/assets/checkbox_checked.png")
@onready var tex_arrow_left: Texture2D = preload("res://ui/main_menu/assets/arrow_left.png")
@onready var tex_arrow_right: Texture2D = preload("res://ui/main_menu/assets/arrow_right.png")

@onready var center_root: Control = $CenterRoot
@onready var panel_frame: TextureRect = $CenterRoot/PanelFrame
@onready var close_btn: TextureButton = $CenterRoot/PanelFrame/CloseButton
@onready var master_slider: HSlider = $CenterRoot/PanelFrame/MasterRow/MasterSlider
@onready var master_val_label: Label = $CenterRoot/PanelFrame/MasterRow/MasterValueLabel
@onready var music_slider: HSlider = $CenterRoot/PanelFrame/MusicRow/MusicSlider
@onready var music_val_label: Label = $CenterRoot/PanelFrame/MusicRow/MusicValueLabel
@onready var sfx_slider: HSlider = $CenterRoot/PanelFrame/SfxRow/SfxSlider
@onready var sfx_val_label: Label = $CenterRoot/PanelFrame/SfxRow/SfxValueLabel

@onready var fullscreen_check: TextureButton = $CenterRoot/PanelFrame/ToggleRow/FullscreenCheck
@onready var vsync_check: TextureButton = $CenterRoot/PanelFrame/ToggleRow/VsyncCheck

@onready var theme_row: Control = $CenterRoot/PanelFrame/ThemeRow
@onready var theme_prev_btn: TextureButton = $CenterRoot/PanelFrame/ThemeRow/ThemePrevButton
@onready var theme_value_label: Label = $CenterRoot/PanelFrame/ThemeRow/ThemeValueLabel
@onready var theme_next_btn: TextureButton = $CenterRoot/PanelFrame/ThemeRow/ThemeNextButton

@onready var bgm_row: Control = get_node_or_null("CenterRoot/PanelFrame/MenuBgmRow")
@onready var bgm_prev_btn: TextureButton = get_node_or_null("CenterRoot/PanelFrame/MenuBgmRow/BgmPrevButton")
@onready var bgm_value_label: Label = get_node_or_null("CenterRoot/PanelFrame/MenuBgmRow/BgmValueLabel")
@onready var bgm_next_btn: TextureButton = get_node_or_null("CenterRoot/PanelFrame/MenuBgmRow/BgmNextButton")

var _res_row: Control = null
var _res_prev_btn: TextureButton = null
var _res_value_label: Label = null
var _res_next_btn: TextureButton = null
var _opened_in_main_menu: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cur_scene := get_tree().current_scene if get_tree() else null
	_opened_in_main_menu = (cur_scene != null and cur_scene.scene_file_path.ends_with("main_menu.tscn"))

	_build_resolution_row()
	_apply_context_layout()

	close_btn.pressed.connect(_close)
	_bind_hover_glow(close_btn)

	master_slider.value_changed.connect(_on_master_changed)
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)

	fullscreen_check.pressed.connect(_on_fullscreen_toggled)
	vsync_check.pressed.connect(_on_vsync_toggled)
	_bind_hover_glow(fullscreen_check)
	_bind_hover_glow(vsync_check)

	theme_prev_btn.pressed.connect(func(): _cycle_theme(-1))
	theme_next_btn.pressed.connect(func(): _cycle_theme(1))
	_bind_hover_glow(theme_prev_btn)
	_bind_hover_glow(theme_next_btn)

	if bgm_prev_btn:
		bgm_prev_btn.pressed.connect(func(): _cycle_menu_bgm(-1))
		_bind_hover_glow(bgm_prev_btn)
	if bgm_next_btn:
		bgm_next_btn.pressed.connect(func(): _cycle_menu_bgm(1))
		_bind_hover_glow(bgm_next_btn)

	_sync_from_managers()


func _bind_hover_glow(btn: BaseButton) -> void:
	if btn == null:
		return
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.mouse_entered.connect(func():
		if not btn.disabled:
			btn.modulate = Color(1.18, 1.24, 1.28, 1.0)
	)
	btn.mouse_exited.connect(func(): btn.modulate = Color.WHITE)


func _build_resolution_row() -> void:
	if panel_frame == null:
		return
	_res_row = Control.new()
	_res_row.name = "WindowResRow"
	_res_row.offset_left = 72.0
	_res_row.offset_top = 414.0
	_res_row.offset_right = 708.0
	_res_row.offset_bottom = 476.0
	panel_frame.add_child(_res_row)

	var lbl := Label.new()
	lbl.text = "Resolusi Jendela"
	lbl.offset_top = 10.0
	lbl.offset_right = 210.0
	lbl.offset_bottom = 52.0
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", Color(0.78, 0.95, 1.0, 1.0))
	_res_row.add_child(lbl)

	_res_prev_btn = TextureButton.new()
	_res_prev_btn.offset_left = 220.0
	_res_prev_btn.offset_top = 2.0
	_res_prev_btn.offset_right = 266.0
	_res_prev_btn.offset_bottom = 60.0
	_res_prev_btn.texture_normal = tex_arrow_left
	_res_prev_btn.texture_hover = tex_arrow_left
	_res_prev_btn.texture_pressed = tex_arrow_left
	_res_prev_btn.ignore_texture_size = true
	_res_prev_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_res_prev_btn.pressed.connect(func(): _cycle_window_res(-1))
	_bind_hover_glow(_res_prev_btn)
	_res_row.add_child(_res_prev_btn)

	_res_value_label = Label.new()
	_res_value_label.offset_left = 272.0
	_res_value_label.offset_top = 10.0
	_res_value_label.offset_right = 574.0
	_res_value_label.offset_bottom = 52.0
	_res_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res_value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_res_value_label.add_theme_font_size_override("font_size", 21)
	_res_value_label.add_theme_color_override("font_color", Color(0.55, 0.98, 1.0, 1.0))
	_res_row.add_child(_res_value_label)

	_res_next_btn = TextureButton.new()
	_res_next_btn.offset_left = 580.0
	_res_next_btn.offset_top = 2.0
	_res_next_btn.offset_right = 626.0
	_res_next_btn.offset_bottom = 60.0
	_res_next_btn.texture_normal = tex_arrow_right
	_res_next_btn.texture_hover = tex_arrow_right
	_res_next_btn.texture_pressed = tex_arrow_right
	_res_next_btn.ignore_texture_size = true
	_res_next_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_res_next_btn.pressed.connect(func(): _cycle_window_res(1))
	_bind_hover_glow(_res_next_btn)
	_res_row.add_child(_res_next_btn)


func _apply_context_layout() -> void:
	if _opened_in_main_menu:
		if center_root:
			center_root.offset_top = -346.0
			center_root.offset_bottom = 346.0
		if _res_row:
			_res_row.offset_top = 414.0
			_res_row.offset_bottom = 476.0
		if theme_row:
			theme_row.visible = true
			theme_row.offset_top = 482.0
			theme_row.offset_bottom = 548.0
		if bgm_row:
			bgm_row.visible = true
			bgm_row.offset_top = 552.0
			bgm_row.offset_bottom = 618.0
	else:
		# Sembunyikan opsi Tema/BGM Menu Utama saat dibuka di tengah gameplay/Lobby
		if center_root:
			center_root.offset_top = -270.0
			center_root.offset_bottom = 270.0
		if _res_row:
			_res_row.offset_top = 418.0
			_res_row.offset_bottom = 484.0
		if theme_row:
			theme_row.visible = false
		if bgm_row:
			bgm_row.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


func _sync_from_managers() -> void:
	var master_v := SaveManager.master_volume if is_instance_valid(SaveManager) else 0.85
	var music_v := SaveManager.music_volume if is_instance_valid(SaveManager) else 0.80
	var sfx_v := SaveManager.sfx_volume if is_instance_valid(SaveManager) else 0.90

	master_slider.set_value_no_signal(master_v * 100.0)
	music_slider.set_value_no_signal(music_v * 100.0)
	sfx_slider.set_value_no_signal(sfx_v * 100.0)

	master_val_label.text = "%d%%" % roundi(master_v * 100.0)
	music_val_label.text = "%d%%" % roundi(music_v * 100.0)
	sfx_val_label.text = "%d%%" % roundi(sfx_v * 100.0)

	var fs_on := SaveManager.fullscreen_enabled if is_instance_valid(SaveManager) else true
	var vs_on := SaveManager.vsync_enabled if is_instance_valid(SaveManager) else true
	_update_checkbox_visual(fullscreen_check, fs_on)
	_update_checkbox_visual(vsync_check, vs_on)

	var theme_idx := SaveManager.menu_bg_theme if is_instance_valid(SaveManager) else 0
	theme_value_label.text = THEME_NAMES[clampi(theme_idx, 0, THEME_NAMES.size() - 1)]

	_refresh_window_res_ui()
	_refresh_menu_bgm_label()


func _update_checkbox_visual(btn: TextureButton, is_checked: bool) -> void:
	if not btn:
		return
	var tex := tex_checked if is_checked else tex_unchecked
	btn.texture_normal = tex
	btn.texture_hover = tex
	btn.texture_pressed = tex


func _on_master_changed(val: float) -> void:
	_slider_tick()
	var norm := clampf(val / 100.0, 0.0, 1.0)
	master_val_label.text = "%d%%" % roundi(val)
	if is_instance_valid(SaveManager):
		SaveManager.set_master_volume(norm)


func _on_music_changed(val: float) -> void:
	_slider_tick()
	var norm := clampf(val / 100.0, 0.0, 1.0)
	music_val_label.text = "%d%%" % roundi(val)
	if is_instance_valid(SaveManager):
		SaveManager.set_music_volume(norm)


func _on_sfx_changed(val: float) -> void:
	var norm := clampf(val / 100.0, 0.0, 1.0)
	sfx_val_label.text = "%d%%" % roundi(val)
	if is_instance_valid(SaveManager):
		SaveManager.set_sfx_volume(norm)
	_slider_tick()


func _slider_tick() -> void:
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_slider", -14.0, 0.95, 1.08, 70)


func _on_fullscreen_toggled() -> void:
	if not is_instance_valid(SaveManager):
		return
	var next_state := not SaveManager.fullscreen_enabled
	SaveManager.set_fullscreen(next_state)
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_toggle", -12.0, 0.96, 1.04)
	_update_checkbox_visual(fullscreen_check, next_state)
	_refresh_window_res_ui()


func _on_vsync_toggled() -> void:
	if not is_instance_valid(SaveManager):
		return
	var next_state := not SaveManager.vsync_enabled
	SaveManager.set_vsync(next_state)
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_toggle", -12.0, 0.96, 1.04)
	_update_checkbox_visual(vsync_check, next_state)


func _cycle_window_res(step: int) -> void:
	if not is_instance_valid(SaveManager) or SaveManager.fullscreen_enabled:
		return
	var count := maxi(1, SaveManager.WINDOWED_RESOLUTIONS.size())
	var next_idx := posmod(SaveManager.windowed_res_index + step, count)
	SaveManager.set_windowed_res_index(next_idx)
	_refresh_window_res_ui()


func _refresh_window_res_ui() -> void:
	if _res_value_label == null:
		return
	var fs_on := SaveManager.fullscreen_enabled if is_instance_valid(SaveManager) else true
	if fs_on:
		_res_value_label.text = "Otomatis (Layar Penuh)"
		_res_value_label.add_theme_color_override("font_color", Color(0.55, 0.70, 0.78, 0.75))
	else:
		var lbl_txt := SaveManager.get_windowed_resolution_label() if (is_instance_valid(SaveManager) and SaveManager.has_method("get_windowed_resolution_label")) else "1280 x 720"
		_res_value_label.text = lbl_txt
		_res_value_label.add_theme_color_override("font_color", Color(0.55, 0.98, 1.0, 1.0))
	if _res_prev_btn:
		_res_prev_btn.disabled = fs_on
		_res_prev_btn.modulate = Color(0.45, 0.55, 0.62, 0.50) if fs_on else Color.WHITE
	if _res_next_btn:
		_res_next_btn.disabled = fs_on
		_res_next_btn.modulate = Color(0.45, 0.55, 0.62, 0.50) if fs_on else Color.WHITE


func _cycle_theme(step: int) -> void:
	if not is_instance_valid(SaveManager):
		return
	var count := THEME_NAMES.size()
	var next_idx := posmod(SaveManager.menu_bg_theme + step, count)
	SaveManager.set_menu_bg_theme(next_idx)
	theme_value_label.text = THEME_NAMES[next_idx]


func _cycle_menu_bgm(step: int) -> void:
	if not is_instance_valid(SaveManager):
		return
	var count := maxi(1, SaveManager.get_menu_bgm_count())
	var next_idx := posmod(SaveManager.menu_bgm_index + step, count)
	SaveManager.set_menu_bgm_index(next_idx)
	_refresh_window_res_ui()
	_refresh_menu_bgm_label()


func _refresh_menu_bgm_label() -> void:
	if not bgm_value_label:
		return
	if is_instance_valid(SaveManager) and SaveManager.has_method("get_menu_bgm_name"):
		bgm_value_label.text = "%d. %s" % [SaveManager.menu_bgm_index + 1, SaveManager.get_menu_bgm_name()]
	else:
		bgm_value_label.text = "1. Pressure at Zero"


func _close() -> void:
	if is_instance_valid(SaveManager) and SaveManager.has_method("flush_pending_saves"):
		SaveManager.flush_pending_saves()
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_close", -12.0, 0.96, 1.04)
	menu_closed.emit()
	queue_free()
