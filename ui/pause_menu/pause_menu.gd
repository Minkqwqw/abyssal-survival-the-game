extends CanvasLayer

signal menu_closed

const CONFIRM_DIALOG := preload("res://ui/common/confirm_dialog.gd")

@export var options_menu_scene: PackedScene = preload("res://ui/options_menu/options_menu.tscn")
@export var how_to_play_scene: PackedScene = preload("res://ui/how_to_play/how_to_play.tscn")
@export var in_lobby: bool = false
@export var in_tutorial: bool = false

@onready var header_label: Label = $CenterRoot/PanelFrame/HeaderLabel
@onready var close_btn: TextureButton = $CenterRoot/PanelFrame/CloseButton
@onready var status_label: Label = $CenterRoot/PanelFrame/StatusLabel
@onready var resume_btn: TextureButton = $CenterRoot/PanelFrame/ButtonColumn/ResumeButton
@onready var how_to_play_btn: TextureButton = get_node_or_null("CenterRoot/PanelFrame/ButtonColumn/HowToPlayButton")
@onready var settings_btn: TextureButton = $CenterRoot/PanelFrame/ButtonColumn/SettingsButton
@onready var lobby_btn: TextureButton = $CenterRoot/PanelFrame/ButtonColumn/LobbyButton
@onready var main_menu_btn: TextureButton = $CenterRoot/PanelFrame/ButtonColumn/MainMenuButton

var _active_options_menu: Node = null
var _active_how_to_play: Node = null
var _active_confirm_dialog: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true

	if header_label and in_lobby:
		header_label.text = "MENU LOBBY"
	elif header_label and in_tutorial:
		header_label.text = "MENU PROLOGUE"
	if lobby_btn and (in_lobby or in_tutorial):
		lobby_btn.visible = false

	if close_btn:
		close_btn.pressed.connect(_on_resume_pressed)
		close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		close_btn.mouse_entered.connect(func(): close_btn.modulate = Color(1.18, 1.24, 1.28, 1.0))
		close_btn.mouse_exited.connect(func(): close_btn.modulate = Color.WHITE)
	if resume_btn:
		resume_btn.pressed.connect(_on_resume_pressed)
	if how_to_play_btn:
		how_to_play_btn.pressed.connect(_on_how_to_play_pressed)
	if settings_btn:
		settings_btn.pressed.connect(_on_settings_pressed)
	if lobby_btn:
		lobby_btn.pressed.connect(_on_lobby_pressed)
	if main_menu_btn:
		main_menu_btn.pressed.connect(_on_main_menu_pressed)

	if is_instance_valid(GameState):
		if not GameState.difficulty_changed.is_connected(_on_state_updated):
			GameState.difficulty_changed.connect(_on_state_updated)
		if not GameState.currency_changed.is_connected(_on_state_updated):
			GameState.currency_changed.connect(_on_state_updated)

	_refresh_status()
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_open", -12.0, 0.97, 1.03, 120)


func _unhandled_input(event: InputEvent) -> void:
	if (_active_confirm_dialog and is_instance_valid(_active_confirm_dialog)) or (_active_options_menu and is_instance_valid(_active_options_menu)) or (_active_how_to_play and is_instance_valid(_active_how_to_play)):
		return
	if visible and event.is_action_pressed("ui_cancel"):
		_on_resume_pressed()
		get_viewport().set_input_as_handled()


func _on_state_updated(_val: int) -> void:
	_refresh_status()


func _refresh_status() -> void:
	if not status_label:
		return
	var diff_name := GameState.get_difficulty_name() if is_instance_valid(GameState) else "NORMAL"
	var pearls := GameState.currency if is_instance_valid(GameState) else 0
	if in_lobby:
		status_label.text = "LOBBY (ZONA AMAN)  |  %s  |  Pearls: %d" % [diff_name, pearls]
		return
	if in_tutorial:
		status_label.text = "PROLOGUE / TUTORIAL  |  %s" % diff_name
		return
	var lvl := StageManager.current_level_id if is_instance_valid(StageManager) else 1
	var stg := maxi(1, StageManager.current_stage_id) if is_instance_valid(StageManager) else 1
	var total_stg := StageManager.TOTAL_STAGES if is_instance_valid(StageManager) else 3
	status_label.text = "Level %d  |  Stage %d / %d  |  %s  |  Pearls: %d" % [lvl, stg, total_stg, diff_name, pearls]


func _on_resume_pressed() -> void:
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_close", -12.0, 0.97, 1.03, 120)
	get_tree().paused = false
	menu_closed.emit()
	queue_free()


func _on_settings_pressed() -> void:
	if _active_options_menu and is_instance_valid(_active_options_menu):
		return
	if options_menu_scene:
		_active_options_menu = options_menu_scene.instantiate()
		add_child(_active_options_menu)


func _on_how_to_play_pressed() -> void:
	if _active_how_to_play and is_instance_valid(_active_how_to_play):
		return
	if how_to_play_scene:
		_active_how_to_play = how_to_play_scene.instantiate()
		add_child(_active_how_to_play)


func _on_lobby_pressed() -> void:
	if _active_confirm_dialog and is_instance_valid(_active_confirm_dialog):
		return
	_active_confirm_dialog = CONFIRM_DIALOG.show_dialog(
		self,
		"KEMBALI KE LOBBY?",
		"Pertempuran pada stage saat ini akan dihentikan.\nApakah kamu yakin ingin kembali ke Lobby?",
		func():
			get_tree().paused = false
			if is_instance_valid(StageManager):
				StageManager.return_to_lobby()
			else:
				get_tree().change_scene_to_file("res://hub/hub.tscn"),
		"YA",
		"TIDAK",
		false
	)


func _on_main_menu_pressed() -> void:
	if _active_confirm_dialog and is_instance_valid(_active_confirm_dialog):
		return
	var msg := (
		"Progres pada Lobby sudah tersimpan.\nApakah kamu yakin ingin kembali ke Menu Utama?"
		if in_lobby
		else "Pertempuran pada stage saat ini akan dihentikan.\nApakah kamu yakin ingin kembali ke Menu Utama?"
	)
	_active_confirm_dialog = CONFIRM_DIALOG.show_dialog(
		self,
		"KEMBALI KE MENU UTAMA?",
		msg,
		func():
			get_tree().paused = false
			if is_instance_valid(StageManager):
				StageManager.open_main_menu()
			else:
				get_tree().change_scene_to_file("res://ui/main_menu/main_menu.tscn"),
		"YA",
		"TIDAK",
		false
	)
