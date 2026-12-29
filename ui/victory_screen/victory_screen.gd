extends Control

# ============================================================
# ENDING / EPILOG SUMMARY SCREEN
# ============================================================
# Dipanggil otomatis oleh StageManager.open_victory_screen()
# setelah Bad Ending & Cutscene Epilog Kapsul Medis selesai.
# ============================================================

@onready var bg_secondary: TextureRect = $BgSecondary
@onready var main_frame: Control = $MainFrame
@onready var subtitle_label: Label = $MainFrame/SubtitleLabel
@onready var summary_label: Label = $MainFrame/SummaryBox/SummaryLabel
@onready var lobby_btn: TextureButton = $MainFrame/ButtonsRow/LobbyButton
@onready var main_menu_btn: TextureButton = $MainFrame/ButtonsRow/MainMenuButton
@onready var fade_rect: ColorRect = $FadeRect

var _transitioning: bool = false


func _ready() -> void:
	get_tree().paused = false
	var victory_bgm := get_node_or_null("VictoryBGM") as AudioStreamPlayer
	if victory_bgm and is_instance_valid(BgmManager):
		BgmManager.play_bgm(victory_bgm.stream, -20.0)
	_apply_bg_theme()
	_refresh_summary()

	if lobby_btn:
		lobby_btn.pressed.connect(_on_lobby_pressed)
		lobby_btn.mouse_entered.connect(func(): lobby_btn.modulate = Color(1.12, 1.16, 1.20, 1.0))
		lobby_btn.mouse_exited.connect(func(): lobby_btn.modulate = Color.WHITE)

	if main_menu_btn:
		main_menu_btn.pressed.connect(_on_main_menu_pressed)
		main_menu_btn.mouse_entered.connect(func(): main_menu_btn.modulate = Color(1.12, 1.16, 1.20, 1.0))
		main_menu_btn.mouse_exited.connect(func(): main_menu_btn.modulate = Color.WHITE)

	_play_intro_animation()
	if is_instance_valid(SfxManager):
		SfxManager.play("victory_fanfare", -6.5, 1.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning:
		return
	if event.is_action_pressed("ui_cancel"):
		_on_lobby_pressed()
		get_viewport().set_input_as_handled()


func _apply_bg_theme() -> void:
	var idx := SaveManager.menu_bg_theme if is_instance_valid(SaveManager) else 0
	if bg_secondary:
		bg_secondary.modulate.a = 1.0 if idx == 1 else 0.0


func _refresh_summary() -> void:
	var elapsed: float = 0.0
	if is_instance_valid(StageManager):
		elapsed = maxf(0.0, StageManager.last_completed_run_seconds)
	var total_sec := maxi(0, floori(elapsed))
	var mins := floori(float(total_sec) / 60.0)
	var secs := total_sec % 60

	var diff_name := GameState.get_difficulty_name() if is_instance_valid(GameState) else "NORMAL"
	var pearls := GameState.currency if is_instance_valid(GameState) else 0
	var slot_text := "Slot %d" % SaveManager.active_slot if (is_instance_valid(SaveManager) and SaveManager.active_slot >= 1) else "Demo / Direct Run"

	var weapon_count := 1
	var gear_count := 0
	if is_instance_valid(GameState):
		weapon_count = 0
		for wid in GameState.owned_weapons.keys():
			if int(GameState.owned_weapons[wid]) >= 1:
				weapon_count += 1
		weapon_count = maxi(1, weapon_count)

		for gid in GameState.shop_gear.keys():
			if int(GameState.shop_gear[gid]) >= 1:
				gear_count += 1

	if subtitle_label:
		subtitle_label.text = "Breached Abyssal Core (-2,000m)  •  Ending  •  [%s]" % diff_name

	if summary_label:
		var total_weapons := WeaponCatalog.WEAPONS.size()
		var total_gear := WeaponCatalog.BATTLE_GEAR.size()
		summary_label.text = (
			"Save: %s    |    Kesulitan: %s    |    Waktu Level 5: %02d:%02d\n"
			+ "Abyssal Pearls Tersimpan: %d    |    Senjata Dimiliki: %d / %d    |    Battle Gear: %d / %d"
		) % [slot_text, diff_name, mins, secs, pearls, weapon_count, total_weapons, gear_count, total_gear]


func _play_intro_animation() -> void:
	if fade_rect:
		fade_rect.color.a = 1.0
		var fade_tween := create_tween()
		fade_tween.tween_property(fade_rect, "color:a", 0.0, 0.45)

	if main_frame:
		main_frame.modulate.a = 0.0
		main_frame.scale = Vector2(0.95, 0.95)
		main_frame.pivot_offset = main_frame.size * 0.5
		var frame_tween := create_tween().set_parallel(true)
		frame_tween.tween_property(main_frame, "modulate:a", 1.0, 0.45).set_delay(0.1)
		frame_tween.tween_property(main_frame, "scale", Vector2.ONE, 0.45).set_delay(0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_lobby_pressed() -> void:
	if _transitioning:
		return
	_transitioning = true
	if is_instance_valid(BgmManager) and BgmManager.has_method("set_ambience_enabled"):
		BgmManager.set_ambience_enabled(true)
	await _fade_out()
	if is_instance_valid(StageManager):
		StageManager.return_to_lobby()
	else:
		get_tree().change_scene_to_file("res://hub/hub.tscn")


func _on_main_menu_pressed() -> void:
	if _transitioning:
		return
	_transitioning = true
	if is_instance_valid(BgmManager) and BgmManager.has_method("set_ambience_enabled"):
		BgmManager.set_ambience_enabled(true)
	await _fade_out()
	if is_instance_valid(StageManager):
		StageManager.open_main_menu()
	else:
		get_tree().change_scene_to_file("res://ui/main_menu/main_menu.tscn")


func _fade_out() -> void:
	if fade_rect:
		var tween := create_tween()
		tween.tween_property(fade_rect, "color:a", 1.0, 0.3)
		await tween.finished
