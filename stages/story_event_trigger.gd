class_name StoryEventTrigger
extends Area2D

signal event_finished(event_id: String)

const DIALOGUE_BOX_SCENE: PackedScene = preload("res://prologue/dialogue_box.tscn")

@export var event_id: String = ""
@export var trigger_once: bool = true
@export var auto_trigger_on_enter: bool = true

var _is_playing: bool = false
var _active_dialogue: Node = null
var _locked_player: Node = null


func _ready() -> void:
	collision_layer = 0
	collision_mask = 3
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if not auto_trigger_on_enter or _is_playing:
		return
	if body.is_in_group("player"):
		trigger_event()


func trigger_event(override_event_id: String = "") -> bool:
	if _is_playing:
		return false

	var eid := override_event_id.strip_edges() if not override_event_id.strip_edges().is_empty() else event_id.strip_edges()
	if eid.is_empty():
		return false

	if trigger_once and is_instance_valid(LobbyProgressState) and LobbyProgressState.has_triggered_event(eid):
		return false

	if not is_instance_valid(LoreDatabase):
		return false

	var lines := LoreDatabase.get_event_dialogue(eid)
	if lines.is_empty():
		push_warning("StoryEventTrigger: Tidak ada dialog di story_events.json untuk event '%s'" % eid)
		return false

	_is_playing = true
	_lock_player(true)

	if is_instance_valid(SfxManager):
		if eid.contains("camera") or eid.contains("comms"):
			SfxManager.play("cctv_static", -9.0, 0.96, 1.04)
		elif eid == "floor5_ending":
			SfxManager.play("alarm_siren", -10.0, 0.96, 1.02)
		elif eid == "floor5_intro" or eid.contains("terminal"):
			SfxManager.play("terminal_beep", -9.0, 0.98, 1.04)

	var host := get_tree().current_scene if get_tree() and get_tree().current_scene else self
	_active_dialogue = DIALOGUE_BOX_SCENE.instantiate()
	host.add_child(_active_dialogue)

	if _active_dialogue.has_signal("dialogue_finished"):
		_active_dialogue.dialogue_finished.connect(_on_dialogue_finished.bind(eid), CONNECT_ONE_SHOT)
	if _active_dialogue.has_method("start_dialogue"):
		_active_dialogue.start_dialogue(lines)
	else:
		_on_dialogue_finished(eid)
	return true


func _on_dialogue_finished(eid: String) -> void:
	if _active_dialogue and is_instance_valid(_active_dialogue):
		_active_dialogue.queue_free()
	_active_dialogue = null

	_is_playing = false
	_lock_player(false)

	if is_instance_valid(LobbyProgressState):
		LobbyProgressState.mark_event_triggered(eid)

	event_finished.emit(eid)


func _lock_player(locked: bool) -> void:
	if locked:
		_locked_player = get_tree().get_first_node_in_group("player") if get_tree() else null
	if _locked_player == null or not is_instance_valid(_locked_player):
		return
	if _locked_player.has_method("set_cutscene_lock"):
		_locked_player.set_cutscene_lock(locked)
	else:
		if "can_move" in _locked_player:
			_locked_player.can_move = not locked
		if "can_shoot" in _locked_player:
			_locked_player.can_shoot = not locked
	if not locked:
		_locked_player = null
