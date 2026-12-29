extends Control

const CONFIRM_DIALOG := preload("res://ui/common/confirm_dialog.gd")

@export var options_menu_scene: PackedScene = preload("res://ui/options_menu/options_menu.tscn")
@export var how_to_play_scene: PackedScene = preload("res://ui/how_to_play/how_to_play.tscn")
@export var achievements_menu_scene: PackedScene = preload("res://ui/achievements_menu/achievements_menu.tscn")

const THEME_AUTO_SWITCH_INTERVAL: float = 30.0

@onready var bg_primary: TextureRect = $BgPrimary
@onready var bg_secondary: TextureRect = $BgSecondary
@onready var status_label: Label = $TopStatusBar/StatusLabel
@onready var bgm_prev_btn: TextureButton = get_node_or_null("BgmSwitcherBar/BgmPrevBtn")
@onready var bgm_label: Label = get_node_or_null("BgmSwitcherBar/BgmNameLabel")
@onready var bgm_next_btn: TextureButton = get_node_or_null("BgmSwitcherBar/BgmNextBtn")

@onready var start_btn: TextureButton = $LeftMenuColumn/StartButton
@onready var achievements_btn: TextureButton = get_node_or_null("LeftMenuColumn/AchievementsButton")
@onready var how_to_play_btn: TextureButton = get_node_or_null("LeftMenuColumn/HowToPlayButton")
@onready var options_btn: TextureButton = $LeftMenuColumn/OptionsButton
@onready var credits_btn: TextureButton = $LeftMenuColumn/CreditsButton
@onready var quit_btn: TextureButton = $LeftMenuColumn/QuitButton

@onready var credits_modal: Control = $CreditsModal
@onready var credits_close_btn: TextureButton = $CreditsModal/CenterPanel/CloseCreditsBtn
@onready var credits_content: VBoxContainer = get_node_or_null("CreditsModal/CenterPanel/CreditsContent")
@onready var fade_rect: ColorRect = $FadeRect

var _active_options_menu: Node = null
var _active_how_to_play: Node = null
var _active_achievements_menu: Node = null
var _active_confirm_dialog: Node = null
var _transitioning: bool = false
var _current_bg_theme: int = 0
var _theme_timer: Timer = null


func _ready() -> void:
	_apply_menu_bgm()

	start_btn.pressed.connect(_on_start_pressed)
	if achievements_btn:
		achievements_btn.pressed.connect(_on_achievements_pressed)
	if how_to_play_btn:
		how_to_play_btn.pressed.connect(_on_how_to_play_pressed)
	options_btn.pressed.connect(_on_options_pressed)
	credits_btn.pressed.connect(_on_credits_pressed)
	quit_btn.pressed.connect(_on_quit_pressed)

	if credits_close_btn:
		credits_close_btn.pressed.connect(func(): credits_modal.visible = false)
		_bind_hover_glow(credits_close_btn)

	if bgm_prev_btn:
		bgm_prev_btn.pressed.connect(func(): _cycle_menu_bgm(-1))
		_bind_hover_glow(bgm_prev_btn)
	if bgm_next_btn:
		bgm_next_btn.pressed.connect(func(): _cycle_menu_bgm(1))
		_bind_hover_glow(bgm_next_btn)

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

	_current_bg_theme = SaveManager.menu_bg_theme if is_instance_valid(SaveManager) else 0
	_apply_bg_theme(false)
	_setup_theme_auto_cycle()
	_build_credits_content()
	_refresh_status()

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


func _setup_theme_auto_cycle() -> void:
	_theme_timer = Timer.new()
	_theme_timer.wait_time = THEME_AUTO_SWITCH_INTERVAL
	_theme_timer.one_shot = false
	_theme_timer.autostart = true
	_theme_timer.timeout.connect(_on_theme_auto_cycle_timeout)
	add_child(_theme_timer)


func _bind_hover_glow(btn: BaseButton) -> void:
	if btn == null:
		return
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.mouse_entered.connect(func(): btn.modulate = Color(1.18, 1.24, 1.28, 1.0))
	btn.mouse_exited.connect(func(): btn.modulate = Color.WHITE)


func _on_theme_auto_cycle_timeout() -> void:
	# Putar tema secara visual di Menu Utama tanpa menimpa preferensi yang disimpan pemain di Pengaturan
	_current_bg_theme = posmod(_current_bg_theme + 1, 2)
	_apply_bg_theme(true)


func _cycle_menu_bgm(step: int) -> void:
	if not is_instance_valid(SaveManager):
		return
	var count := maxi(1, SaveManager.get_menu_bgm_count())
	var next_idx := posmod(SaveManager.menu_bgm_index + step, count)
	SaveManager.set_menu_bgm_index(next_idx)


func _on_settings_changed() -> void:
	if is_instance_valid(SaveManager):
		_current_bg_theme = SaveManager.menu_bg_theme
	_apply_bg_theme(true)
	if _theme_timer:
		_theme_timer.start()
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
	if not bg_secondary:
		return
	var target_alpha := 1.0 if _current_bg_theme == 1 else 0.0
	if animate:
		var tween := create_tween()
		tween.tween_property(bg_secondary, "modulate:a", target_alpha, 0.9)
	else:
		bg_secondary.modulate.a = target_alpha


func _build_credits_content() -> void:
	if credits_content == null:
		return
	for c in credits_content.get_children():
		c.queue_free()

	# Header judul & tim
	var hdr_box := VBoxContainer.new()
	hdr_box.add_theme_constant_override("separation", 3)
	credits_content.add_child(hdr_box)

	var game_lbl := Label.new()
	game_lbl.text = "ABYSSAL SURVIVAL"
	game_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_lbl.add_theme_font_size_override("font_size", 24)
	game_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 1.0, 1.0))
	game_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.16, 1.0))
	game_lbl.add_theme_constant_override("outline_size", 4)
	hdr_box.add_child(game_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "Mata Kuliah Pemrograman Game  •  Tim \"Sesuai Deskripsi\""
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 14)
	sub_lbl.add_theme_color_override("font_color", Color(0.72, 0.88, 0.96, 0.88))
	hdr_box.add_child(sub_lbl)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0, 2)
	divider.color = Color(0.32, 0.85, 0.96, 0.35)
	credits_content.add_child(divider)

	# Daftar Tim Pengembang (rapi dengan kartu & hierarki jelas)
	var devs: Array[Dictionary] = [
		{"name": "Nizar Kurnia Alfaizi", "nim": "0110223107", "role": "Project Manager / Game Designer"},
		{"name": "Muhammad Amir Al-Aqwa", "nim": "0110223032", "role": "Programmer (Gameplay & Systems)"},
		{"name": "Muhammad Faisal Rosyid", "nim": "0110223311", "role": "Artist 2D (Pixel Art & Environment)"},
		{"name": "Muhammad Syahril Rizky Fauzan", "nim": "0110223110", "role": "Sound Designer (BGM & SFX)"},
		{"name": "Indri Rachma", "nim": "0110223101", "role": "Game Writer / QA-Tester"},
	]

	var dev_list := VBoxContainer.new()
	dev_list.add_theme_constant_override("separation", 8)
	credits_content.add_child(dev_list)

	for d in devs:
		var card := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.032, 0.088, 0.152, 0.90)
		sb.border_color = Color(0.28, 0.78, 0.92, 0.55)
		sb.border_width_left = 4
		sb.border_width_top = 1
		sb.border_width_right = 1
		sb.border_width_bottom = 1
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 7
		sb.content_margin_bottom = 7
		card.add_theme_stylebox_override("panel", sb)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 2)
		card.add_child(cv)

		var top_row := HBoxContainer.new()
		top_row.add_theme_constant_override("separation", 8)
		cv.add_child(top_row)

		var name_lbl := Label.new()
		name_lbl.text = String(d["name"])
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 17)
		name_lbl.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0, 1.0))
		top_row.add_child(name_lbl)

		var nim_lbl := Label.new()
		nim_lbl.text = String(d["nim"])
		nim_lbl.add_theme_font_size_override("font_size", 14)
		nim_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.56, 0.92))
		top_row.add_child(nim_lbl)

		var role_lbl := Label.new()
		role_lbl.text = String(d["role"])
		role_lbl.add_theme_font_size_override("font_size", 13)
		role_lbl.add_theme_color_override("font_color", Color(0.54, 0.88, 0.96, 0.90))
		cv.add_child(role_lbl)

		dev_list.add_child(card)

	# Kartu SFX & Audio Assets (Freesound & Pixabay)
	var sfx_card := PanelContainer.new()
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = Color(0.06, 0.095, 0.145, 0.92)
	ssb.border_color = Color(1.0, 0.84, 0.34, 0.72)
	ssb.border_width_left = 4
	ssb.border_width_top = 1
	ssb.border_width_right = 1
	ssb.border_width_bottom = 1
	ssb.set_corner_radius_all(8)
	ssb.content_margin_left = 14
	ssb.content_margin_right = 14
	ssb.content_margin_top = 8
	ssb.content_margin_bottom = 8
	sfx_card.add_theme_stylebox_override("panel", ssb)

	var sfx_row := HBoxContainer.new()
	sfx_row.add_theme_constant_override("separation", 10)
	sfx_card.add_child(sfx_row)

	var sfx_tag := Label.new()
	sfx_tag.text = "SFX & AUDIO ASSETS"
	sfx_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfx_tag.add_theme_font_size_override("font_size", 14)
	sfx_tag.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45, 0.96))
	sfx_row.add_child(sfx_tag)

	var sfx_val := Label.new()
	sfx_val.text = "Freesound & Pixabay"
	sfx_val.add_theme_font_size_override("font_size", 16)
	sfx_val.add_theme_color_override("font_color", Color(0.98, 0.96, 0.88, 1.0))
	sfx_row.add_child(sfx_val)

	credits_content.add_child(sfx_card)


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


func _on_achievements_pressed() -> void:
	if _active_achievements_menu and is_instance_valid(_active_achievements_menu):
		return
	if credits_modal:
		credits_modal.visible = false
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_open", -12.0, 0.96, 1.04)
	if achievements_menu_scene:
		_active_achievements_menu = achievements_menu_scene.instantiate()
		add_child(_active_achievements_menu)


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
