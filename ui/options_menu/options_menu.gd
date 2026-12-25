extends CanvasLayer

signal menu_closed

const THEME_NAMES: Array[String] = [
	"Tema 1: Kraken Abyss",
	"Tema 2: Trench Canyon"
]

@onready var tex_unchecked: Texture2D = preload("res://ui/main_menu/assets/checkbox_unchecked.png")
@onready var tex_checked: Texture2D = preload("res://ui/main_menu/assets/checkbox_checked.png")

@onready var close_btn: TextureButton = $CenterRoot/PanelFrame/CloseButton
@onready var master_slider: HSlider = $CenterRoot/PanelFrame/MasterRow/MasterSlider
@onready var master_val_label: Label = $CenterRoot/PanelFrame/MasterRow/MasterValueLabel
@onready var music_slider: HSlider = $CenterRoot/PanelFrame/MusicRow/MusicSlider
@onready var music_val_label: Label = $CenterRoot/PanelFrame/MusicRow/MusicValueLabel
@onready var sfx_slider: HSlider = $CenterRoot/PanelFrame/SfxRow/SfxSlider
@onready var sfx_val_label: Label = $CenterRoot/PanelFrame/SfxRow/SfxValueLabel

@onready var fullscreen_check: TextureButton = $CenterRoot/PanelFrame/ToggleRow/FullscreenCheck
@onready var vsync_check: TextureButton = $CenterRoot/PanelFrame/ToggleRow/VsyncCheck

@onready var theme_prev_btn: TextureButton = $CenterRoot/PanelFrame/ThemeRow/ThemePrevButton
@onready var theme_value_label: Label = $CenterRoot/PanelFrame/ThemeRow/ThemeValueLabel
@onready var theme_next_btn: TextureButton = $CenterRoot/PanelFrame/ThemeRow/ThemeNextButton

@onready var reset_save_btn: TextureButton = $CenterRoot/PanelFrame/BottomRow/ResetSaveButton
@onready var reset_btn_label: Label = $CenterRoot/PanelFrame/BottomRow/ResetSaveButton/BtnLabel

var _confirming_reset: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	close_btn.pressed.connect(_close)

	master_slider.value_changed.connect(_on_master_changed)
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)

	fullscreen_check.pressed.connect(_on_fullscreen_toggled)
	vsync_check.pressed.connect(_on_vsync_toggled)

	theme_prev_btn.pressed.connect(func(): _cycle_theme(-1))
	theme_next_btn.pressed.connect(func(): _cycle_theme(1))

	reset_save_btn.pressed.connect(_on_reset_save_pressed)

	_sync_from_managers()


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

	var has_active_slot := is_instance_valid(SaveManager) and SaveManager.active_slot >= 1
	if reset_save_btn:
		reset_save_btn.disabled = not has_active_slot
		reset_save_btn.modulate = Color.WHITE if has_active_slot else Color(0.55, 0.60, 0.66, 0.55)
	if reset_btn_label and not _confirming_reset:
		reset_btn_label.text = "RESET SLOT %d" % SaveManager.active_slot if has_active_slot else "TIDAK ADA SLOT AKTIF"
		reset_btn_label.modulate = Color.WHITE


func _update_checkbox_visual(btn: TextureButton, is_checked: bool) -> void:
	if not btn:
		return
	var tex := tex_checked if is_checked else tex_unchecked
	btn.texture_normal = tex
	btn.texture_hover = tex
	btn.texture_pressed = tex


func _on_master_changed(val: float) -> void:
	var norm := clampf(val / 100.0, 0.0, 1.0)
	master_val_label.text = "%d%%" % roundi(val)
	if is_instance_valid(SaveManager):
		SaveManager.set_master_volume(norm)


func _on_music_changed(val: float) -> void:
	var norm := clampf(val / 100.0, 0.0, 1.0)
	music_val_label.text = "%d%%" % roundi(val)
	if is_instance_valid(SaveManager):
		SaveManager.set_music_volume(norm)


func _on_sfx_changed(val: float) -> void:
	var norm := clampf(val / 100.0, 0.0, 1.0)
	sfx_val_label.text = "%d%%" % roundi(val)
	if is_instance_valid(SaveManager):
		SaveManager.set_sfx_volume(norm)


func _on_fullscreen_toggled() -> void:
	if not is_instance_valid(SaveManager):
		return
	var next_state := not SaveManager.fullscreen_enabled
	SaveManager.set_fullscreen(next_state)
	_update_checkbox_visual(fullscreen_check, next_state)


func _on_vsync_toggled() -> void:
	if not is_instance_valid(SaveManager):
		return
	var next_state := not SaveManager.vsync_enabled
	SaveManager.set_vsync(next_state)
	_update_checkbox_visual(vsync_check, next_state)


func _cycle_theme(step: int) -> void:
	if not is_instance_valid(SaveManager):
		return
	var count := THEME_NAMES.size()
	var next_idx := posmod(SaveManager.menu_bg_theme + step, count)
	SaveManager.set_menu_bg_theme(next_idx)
	theme_value_label.text = THEME_NAMES[next_idx]


func _on_reset_save_pressed() -> void:
	if not is_instance_valid(SaveManager) or SaveManager.active_slot < 1:
		return
	if not _confirming_reset:
		_confirming_reset = true
		if reset_btn_label:
			reset_btn_label.text = "KONFIRMASI RESET?"
			reset_btn_label.modulate = Color(1.0, 0.55, 0.55, 1.0)
		return

	_confirming_reset = false
	if is_instance_valid(StageManager):
		StageManager.reset_progress()
	if reset_btn_label:
		reset_btn_label.text = "PROGRES DIRESET!"
		reset_btn_label.modulate = Color(0.55, 1.0, 0.85, 1.0)


func _close() -> void:
	menu_closed.emit()
	queue_free()
