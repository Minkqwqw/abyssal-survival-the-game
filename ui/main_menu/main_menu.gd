extends Control

const CONFIRM_DIALOG := preload("res://ui/common/confirm_dialog.gd")

@export var options_menu_scene: PackedScene = preload("res://ui/options_menu/options_menu.tscn")
@export var how_to_play_scene: PackedScene = preload("res://ui/how_to_play/how_to_play.tscn")

const TEX_CHECKBOX_OFF: Texture2D = preload("res://ui/main_menu/assets/checkbox_unchecked.png")
const TEX_CHECKBOX_ON: Texture2D = preload("res://ui/main_menu/assets/checkbox_checked.png")

@onready var bg_primary: TextureRect = $BgPrimary
@onready var bg_secondary: TextureRect = $BgSecondary
@onready var status_label: Label = $TopStatusBar/StatusLabel
@onready var theme_prev_btn: TextureButton = $ThemeSwitcherBar/ThemePrevBtn
@onready var theme_label: Label = $ThemeSwitcherBar/ThemeNameLabel
@onready var theme_next_btn: TextureButton = $ThemeSwitcherBar/ThemeNextBtn
@onready var bgm_prev_btn: TextureButton = get_node_or_null("BgmSwitcherBar/BgmPrevBtn")
@onready var bgm_label: Label = get_node_or_null("BgmSwitcherBar/BgmNameLabel")
@onready var bgm_next_btn: TextureButton = get_node_or_null("BgmSwitcherBar/BgmNextBtn")
@onready var god_mode_border: Line2D = $GodModeBar/GodModeBorder
@onready var god_mode_check_icon: TextureRect = $GodModeBar/GodModeCheckIcon
@onready var god_mode_label: Label = $GodModeBar/GodModeLabel
@onready var god_mode_toggle_btn: Button = $GodModeBar/GodModeToggleBtn

@onready var start_btn: TextureButton = $LeftMenuColumn/StartButton
@onready var how_to_play_btn: TextureButton = get_node_or_null("LeftMenuColumn/HowToPlayButton")
@onready var options_btn: TextureButton = $LeftMenuColumn/OptionsButton
@onready var credits_btn: TextureButton = $LeftMenuColumn/CreditsButton
@onready var quit_btn: TextureButton = $LeftMenuColumn/QuitButton

@onready var credits_modal: Control = $CreditsModal
@onready var credits_close_btn: TextureButton = $CreditsModal/CenterPanel/CloseCreditsBtn
@onready var fade_rect: ColorRect = $FadeRect

var _active_options_menu: Node = null
var _active_how_to_play: Node = null
var _active_confirm_dialog: Node = null
var _transitioning: bool = false


func _ready() -> void:
	_apply_menu_bgm()

	start_btn.pressed.connect(_on_start_pressed)
	if how_to_play_btn:
		how_to_play_btn.pressed.connect(_on_how_to_play_pressed)
	options_btn.pressed.connect(_on_options_pressed)
	credits_btn.pressed.connect(_on_credits_pressed)
	quit_btn.pressed.connect(_on_quit_pressed)

	if credits_close_btn:
		credits_close_btn.pressed.connect(func(): credits_modal.visible = false)

	if theme_prev_btn:
		theme_prev_btn.pressed.connect(func(): _cycle_bg_theme(-1))
	if theme_next_btn:
		theme_next_btn.pressed.connect(func(): _cycle_bg_theme(1))
	if bgm_prev_btn:
		bgm_prev_btn.pressed.connect(func(): _cycle_menu_bgm(-1))
	if bgm_next_btn:
		bgm_next_btn.pressed.connect(func(): _cycle_menu_bgm(1))
	if god_mode_toggle_btn:
		god_mode_toggle_btn.pressed.connect(_on_god_mode_pressed)

	if is_instance_valid(SaveManager):
		if not SaveManager.settings_changed.is_connected(_on_settings_changed):
			SaveManager.settings_changed.connect(_on_settings_changed)
		if SaveManager.has_signal("save_slots_changed") and not SaveManager.save_slots_changed.is_connected(_refresh_status):
			SaveManager.save_slots_changed.connect(_refresh_status)
	if is_instance_valid(GameState):
		if not GameState.currency_changed.is_connected(_on_currency_changed):
			GameState.currency_changed.connect(_on_currency_changed)
		if not GameState.difficulty_changed.is_connected(_on_difficulty_changed):
			GameState.difficulty_changed.connect(_on_difficulty_changed)
		if not GameState.god_mode_changed.is_connected(_on_god_mode_changed):
			GameState.god_mode_changed.connect(_on_god_mode_changed)

	_apply_bg_theme(false)
	_refresh_status()
	_refresh_god_mode_ui()

	if fade_rect:
		fade_rect.color.a = 1.0
		var tween := create_tween()
		tween.tween_property(fade_rect, "color:a", 0.0, 0.45)


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning or (_active_confirm_dialog and is_instance_valid(_active_confirm_dialog)):
		return
	if event.is_action_pressed("ui_cancel"):
		if credits_modal and credits_modal.visible:
			credits_modal.visible = false
			get_viewport().set_input_as_handled()


func _on_currency_changed(_c) -> void:
	_refresh_status()


func _on_difficulty_changed(_d) -> void:
	_refresh_status()


func _exit_tree() -> void:
	if is_instance_valid(GameState):
		if GameState.currency_changed.is_connected(_on_currency_changed):
			GameState.currency_changed.disconnect(_on_currency_changed)
		if GameState.difficulty_changed.is_connected(_on_difficulty_changed):
			GameState.difficulty_changed.disconnect(_on_difficulty_changed)
		if GameState.god_mode_changed.is_connected(_on_god_mode_changed):
			GameState.god_mode_changed.disconnect(_on_god_mode_changed)
	if is_instance_valid(SaveManager):
		if SaveManager.settings_changed.is_connected(_on_settings_changed):
			SaveManager.settings_changed.disconnect(_on_settings_changed)
		if SaveManager.has_signal("save_slots_changed") and SaveManager.save_slots_changed.is_connected(_refresh_status):
			SaveManager.save_slots_changed.disconnect(_refresh_status)


func _refresh_status() -> void:
	if not status_label:
		return
	if is_instance_valid(SaveManager) and SaveManager.active_slot >= 1 and SaveManager.slot_exists(SaveManager.active_slot):
		var pearls := GameState.currency if is_instance_valid(GameState) else 0
		var max_lvl := StageManager.max_unlocked_level if is_instance_valid(StageManager) else 1
		var total_lvl := StageManager.TOTAL_LEVELS if is_instance_valid(StageManager) else 5
		var diff_name := GameState.get_difficulty_name() if is_instance_valid(GameState) else "NORMAL"
		status_label.text = "Slot %d  |  Pearls: %d  |  Level: %d/%d  |  %s" % [SaveManager.active_slot, pearls, max_lvl, total_lvl, diff_name]
	else:
		var occupied := SaveManager.get_occupied_slot_count() if is_instance_valid(SaveManager) else 0
		var max_slots := SaveManager.MAX_SLOTS if is_instance_valid(SaveManager) else 3
		status_label.text = "Slot Save: %d / %d Terisi   |   Pilih Mulai Game" % [occupied, max_slots]


func _cycle_bg_theme(step: int) -> void:
	if not is_instance_valid(SaveManager):
		return
	var next_idx := posmod(SaveManager.menu_bg_theme + step, 2)
	SaveManager.set_menu_bg_theme(next_idx)


func _cycle_menu_bgm(step: int) -> void:
	if not is_instance_valid(SaveManager):
		return
	var count := maxi(1, SaveManager.get_menu_bgm_count())
	var next_idx := posmod(SaveManager.menu_bgm_index + step, count)
	SaveManager.set_menu_bgm_index(next_idx)


func _on_settings_changed() -> void:
	_apply_bg_theme(true)
	_apply_menu_bgm()
	_refresh_status()


func _apply_menu_bgm() -> void:
	var menu_bgm := get_node_or_null("MenuBGM") as AudioStreamPlayer
	var vol_db := menu_bgm.volume_db if menu_bgm else -14.0
	if bgm_label:
		if is_instance_valid(SaveManager) and SaveManager.has_method("get_menu_bgm_name"):
			bgm_label.text = SaveManager.get_menu_bgm_name(-1, true)
		else:
			bgm_label.text = "BGM 1: Pressure at Zero"
	if not is_instance_valid(BgmManager):
		return
	var bgm_path := SaveManager.get_menu_bgm_path() if (is_instance_valid(SaveManager) and SaveManager.has_method("get_menu_bgm_path")) else ""
	if not bgm_path.is_empty() and ResourceLoader.exists(bgm_path):
		var stream := load(bgm_path) as AudioStream
		if stream != null:
			if menu_bgm:
				menu_bgm.stop()
			BgmManager.play_bgm(stream, vol_db)
			return
	if menu_bgm:
		BgmManager.play_from_node(menu_bgm)


func _apply_bg_theme(animate: bool) -> void:
	var idx := SaveManager.menu_bg_theme if is_instance_valid(SaveManager) else 0
	if theme_label:
		theme_label.text = "Tema 1: Kraken Abyss" if idx == 0 else "Tema 2: Trench Canyon"
	if not bg_secondary:
		return
	var target_alpha := 1.0 if idx == 1 else 0.0
	if animate:
		var tween := create_tween()
		tween.tween_property(bg_secondary, "modulate:a", target_alpha, 0.35)
	else:
		bg_secondary.modulate.a = target_alpha


func _on_start_pressed() -> void:
	if _transitioning:
		return
	_transitioning = true
	if fade_rect:
		var tween := create_tween()
		tween.tween_property(fade_rect, "color:a", 1.0, 0.3)
		await tween.finished
	if is_instance_valid(StageManager):
		StageManager.open_save_slot_menu()
	else:
		get_tree().change_scene_to_file("res://ui/save_slot_menu/save_slot_menu.tscn")


func _on_options_pressed() -> void:
	if _active_options_menu and is_instance_valid(_active_options_menu):
		return
	if credits_modal:
		credits_modal.visible = false
	if options_menu_scene:
		_active_options_menu = options_menu_scene.instantiate()
		add_child(_active_options_menu)


func _on_how_to_play_pressed() -> void:
	if _active_how_to_play and is_instance_valid(_active_how_to_play):
		return
	if credits_modal:
		credits_modal.visible = false
	if how_to_play_scene:
		_active_how_to_play = how_to_play_scene.instantiate()
		add_child(_active_how_to_play)


func _on_credits_pressed() -> void:
	if credits_modal:
		credits_modal.visible = not credits_modal.visible


func _on_quit_pressed() -> void:
	if _active_confirm_dialog and is_instance_valid(_active_confirm_dialog):
		return
	_active_confirm_dialog = CONFIRM_DIALOG.show_dialog(
		self,
		"KELUAR GAME",
		"Apakah kamu yakin ingin keluar?",
		func():
			if is_instance_valid(SaveManager):
				SaveManager.save_game()
			get_tree().quit(),
		"YA",
		"TIDAK",
		true
	)


func _on_god_mode_pressed() -> void:
	if is_instance_valid(GameState):
		GameState.toggle_god_mode()


func _on_god_mode_changed(_enabled: bool) -> void:
	_refresh_god_mode_ui()


func _refresh_god_mode_ui() -> void:
	var enabled := is_instance_valid(GameState) and GameState.god_mode
	if god_mode_check_icon:
		god_mode_check_icon.texture = TEX_CHECKBOX_ON if enabled else TEX_CHECKBOX_OFF
	if god_mode_label:
		god_mode_label.text = "God Mode: ON  [F1]" if enabled else "God Mode: OFF  [F1]"
		god_mode_label.add_theme_color_override(
			"font_color",
			Color(1.0, 0.9, 0.45, 1.0) if enabled else Color(0.72, 0.96, 1.0, 1.0)
		)
	if god_mode_border:
		god_mode_border.default_color = Color(1.0, 0.84, 0.28, 0.92) if enabled else Color(0.32, 0.85, 0.96, 0.72)
