extends Node

# ============================================================
# PROLOGUE MANAGER — STATE MACHINE STEP 1..10
# ============================================================
# Mengelola alur lengkap:
#   Fase 1 (Step 1-5 + Time Skip)  : prologue_cutscene.tscn
#   Fase 2 & 3 (Step 6-9C)         : tutorial_map.tscn
#   Step 10 (Transisi Lobby Utama) : res://hub/hub.tscn
# ============================================================

const CUTSCENE_SCENE: PackedScene = preload("res://prologue/prologue_cutscene.tscn")
const TUTORIAL_MAP_SCENE: PackedScene = preload("res://prologue/tutorial_map.tscn")

enum StageState {
	CUTSCENE_PHASE_1,
	TUTORIAL_PHASE_2_3,
	TRANSITION_TO_LOBBY,
}

var current_state: StageState = StageState.CUTSCENE_PHASE_1
var _active_child: Node = null
var _fade_layer: CanvasLayer = null
var _fade_rect: ColorRect = null


func _ready() -> void:
	_setup_fade_overlay()
	_start_phase_1_cutscene()


func _setup_fade_overlay() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade_rect)


func _start_phase_1_cutscene() -> void:
	current_state = StageState.CUTSCENE_PHASE_1
	_clear_active_child()

	var cut := CUTSCENE_SCENE.instantiate()
	cut.cutscene_finished.connect(_on_phase_1_finished)
	add_child(cut)
	_active_child = cut


func _on_phase_1_finished() -> void:
	_start_phase_2_3_tutorial()


func _start_phase_2_3_tutorial() -> void:
	current_state = StageState.TUTORIAL_PHASE_2_3
	_fade_rect.color.a = 1.0
	_clear_active_child()

	var tut := TUTORIAL_MAP_SCENE.instantiate()
	tut.tutorial_completed.connect(_on_tutorial_completed)
	add_child(tut)
	_active_child = tut

	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.25)


func _on_tutorial_completed() -> void:
	if current_state == StageState.TRANSITION_TO_LOBBY:
		return
	current_state = StageState.TRANSITION_TO_LOBBY

	# Step 10: Tandai Prologue selesai & simpan ke Save Slot aktif!
	if is_instance_valid(GameState):
		GameState.prologue_completed = true
		GameState.player_current_health = -1
		GameState.reset_weapon_combat_state()
	if is_instance_valid(AchievementManager):
		AchievementManager.on_tutorial_completed()
	if is_instance_valid(SaveManager):
		SaveManager.save_game()

	# Transisi fade halus ke Lobby Utama (res://hub/hub.tscn)
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.65)
	await tw.finished

	if is_instance_valid(StageManager):
		StageManager.return_to_lobby()
	else:
		get_tree().change_scene_to_file("res://hub/hub.tscn")


func _clear_active_child() -> void:
	if _active_child and is_instance_valid(_active_child):
		_active_child.queue_free()
	_active_child = null
