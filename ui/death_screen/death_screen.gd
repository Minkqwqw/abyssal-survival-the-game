extends CanvasLayer

@onready var root_ctrl: Control = $Root
@onready var dim_overlay: ColorRect = $Root/DimOverlay
@onready var center_root: Control = $Root/CenterContainer/CenterRoot
@onready var subtitle_label: Label = $Root/CenterContainer/CenterRoot/PanelBg/SubtitleLabel
@onready var summary_label: Label = $Root/CenterContainer/CenterRoot/PanelBg/SummaryBox/SummaryLabel
@onready var retry_btn: TextureButton = $Root/CenterContainer/CenterRoot/PanelBg/ButtonsRow/RetryButton
@onready var lobby_btn: TextureButton = $Root/CenterContainer/CenterRoot/PanelBg/ButtonsRow/LobbyButton

var _level_id: int = 1
var _stage_id: int = 1
var _elapsed_seconds: float = 0.0
var _transitioning: bool = false


func setup(level_id: int, stage_id: int, elapsed_seconds: float) -> void:
	_level_id = maxi(1, level_id)
	_stage_id = clampi(stage_id, 1, 3)
	_elapsed_seconds = maxf(0.0, elapsed_seconds)
	if is_node_ready():
		_refresh_summary()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true

	if root_ctrl:
		root_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if dim_overlay:
		dim_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	if retry_btn:
		retry_btn.pressed.connect(_on_retry_pressed)
		retry_btn.mouse_entered.connect(func(): retry_btn.modulate = Color(1.12, 1.16, 1.20, 1.0))
		retry_btn.mouse_exited.connect(func(): retry_btn.modulate = Color.WHITE)
	if lobby_btn:
		lobby_btn.pressed.connect(_on_lobby_pressed)
		lobby_btn.mouse_entered.connect(func(): lobby_btn.modulate = Color(1.12, 1.16, 1.20, 1.0))
		lobby_btn.mouse_exited.connect(func(): lobby_btn.modulate = Color.WHITE)

	_refresh_summary()
	if is_instance_valid(SfxManager):
		SfxManager.play("death_screen", -11.0, 1.0, 1.0)
	call_deferred("_play_intro_animation")


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning or not visible:
		return
	if event.is_action_pressed("ui_accept"):
		_on_retry_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		_on_lobby_pressed()
		get_viewport().set_input_as_handled()


func _refresh_summary() -> void:
	var lvl_title := StageManager.get_level_title(_level_id) if is_instance_valid(StageManager) else ("Level %d" % _level_id)
	var total_stg := StageManager.TOTAL_STAGES if is_instance_valid(StageManager) else 3
	var depth := StageManager.get_level_depth(_level_id) if is_instance_valid(StageManager) else 200
	var diff_name := GameState.get_difficulty_name() if is_instance_valid(GameState) else "NORMAL"
	var pearls := GameState.currency if is_instance_valid(GameState) else 0

	var total_sec := maxi(0, floori(_elapsed_seconds))
	var mins := floori(float(total_sec) / 60.0)
	var secs := total_sec % 60

	if subtitle_label:
		subtitle_label.text = "Gugur di %s — Stage %d / %d (Kedalaman -%dm)" % [lvl_title, _stage_id, total_stg, depth]

	if summary_label:
		summary_label.text = (
			"Waktu Bertahan: %02d:%02d    |    Kesulitan: %s\n"
			+ "Abyssal Pearls Tersimpan: %d\n"
			+ "Pilih untuk mengulang %s dari Stage 1 atau kembali ke Lobby untuk upgrade & persiapan."
		) % [mins, secs, diff_name, pearls, lvl_title]


func _play_intro_animation() -> void:
	if dim_overlay:
		dim_overlay.modulate.a = 0.0
	if center_root:
		center_root.modulate.a = 0.0
		center_root.scale = Vector2(0.92, 0.92)
		center_root.pivot_offset = center_root.size * 0.5

	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_parallel(true)
	if dim_overlay:
		tween.tween_property(dim_overlay, "modulate:a", 1.0, 0.45)
	if center_root:
		tween.tween_property(center_root, "modulate:a", 1.0, 0.45).set_delay(0.12)
		tween.tween_property(center_root, "scale", Vector2.ONE, 0.45).set_delay(0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_retry_pressed() -> void:
	if _transitioning:
		return
	_transitioning = true
	if is_instance_valid(GameState):
		GameState.player_current_health = -1
	get_tree().paused = false
	if is_instance_valid(StageManager):
		StageManager.start_level(_level_id)
	else:
		get_tree().reload_current_scene()


func _on_lobby_pressed() -> void:
	if _transitioning:
		return
	_transitioning = true
	if is_instance_valid(GameState):
		GameState.player_current_health = -1
	get_tree().paused = false
	if is_instance_valid(StageManager):
		StageManager.return_to_lobby()
	else:
		get_tree().change_scene_to_file("res://hub/hub.tscn")
