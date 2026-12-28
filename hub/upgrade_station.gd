extends Area2D

const DIALOGUE_BOX_SCENE: PackedScene = preload("res://prologue/dialogue_box.tscn")

@export var upgrade_menu_scene: PackedScene = preload("res://ui/upgrade_menu/upgrade_menu.tscn")

@onready var prompt_label: Label = get_node_or_null("PromptLabel")

var _player_inside: bool = false
var _active_menu: Node = null
var _active_dialogue: Node = null
var _lore_dialogue_active: bool = false
var _locked_player: Node = null
var _finn_npc: Node2D = null
var _bob_time: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if prompt_label:
		prompt_label.visible = false
	if get_parent():
		_finn_npc = get_parent().get_node_or_null("NPC_UpgradeSpot/FinnNPC") as Node2D
	if is_instance_valid(LobbyProgressState):
		if not LobbyProgressState.lore_item_collected.is_connected(_on_lore_state_changed):
			LobbyProgressState.lore_item_collected.connect(_on_lore_state_changed)
		if not LobbyProgressState.lore_item_delivered.is_connected(_on_lore_delivered_changed):
			LobbyProgressState.lore_item_delivered.connect(_on_lore_delivered_changed)
	refresh_finn_indicator()


func _process(delta: float) -> void:
	if prompt_label and prompt_label.visible:
		_bob_time += delta
		prompt_label.position.y = 86.0 + sin(_bob_time * 4.5) * 3.0


func is_lore_dialogue_active() -> bool:
	return _lore_dialogue_active


func refresh_finn_indicator() -> void:
	var show_alert := _is_unlocked() and _has_pending_lore()
	if _finn_npc == null and get_parent():
		_finn_npc = get_parent().get_node_or_null("NPC_UpgradeSpot/FinnNPC") as Node2D
	if _finn_npc and _finn_npc.has_method("set_alert_badge"):
		_finn_npc.set_alert_badge(show_alert, "!")
	_refresh_prompt()


func _on_lore_state_changed(_item_id: String) -> void:
	refresh_finn_indicator()


func _on_lore_delivered_changed(_item_id: String, _unlocked_floor: int) -> void:
	refresh_finn_indicator()


func _is_unlocked() -> bool:
	if is_instance_valid(GameState) and GameState.has_method("is_shop_unlocked"):
		return GameState.is_shop_unlocked()
	return true


func _has_pending_lore() -> bool:
	return is_instance_valid(LobbyProgressState) and LobbyProgressState.has_pending_lore_for_finn()


func _refresh_prompt() -> void:
	if prompt_label == null:
		return
	if not _is_unlocked():
		prompt_label.modulate = Color(1.0, 0.62, 0.42, 1.0)
		prompt_label.text = "Finn: Coba masuk Lift Lab [E] dulu — Upgrade terbuka setelah kembali!"
		return
	if _has_pending_lore():
		var item_id := LobbyProgressState.get_next_pending_lore_item()
		var item_title := item_id
		if is_instance_valid(LoreDatabase):
			var info := LoreDatabase.get_item(item_id)
			item_title = String(info.get("title", item_id))
		prompt_label.modulate = Color(1.0, 0.88, 0.36, 1.0)
		prompt_label.text = "[E] Finn (!) — Serahkan %s" % item_title
	else:
		prompt_label.modulate = Color(0.62, 0.95, 1.0, 1.0)
		prompt_label.text = "[E] Finn — Upgrade Station"


func _unhandled_input(event: InputEvent) -> void:
	if not _player_inside or _lore_dialogue_active:
		return

	var parent_hub := get_parent()
	if parent_hub and "_intro_dialogue_active" in parent_hub and bool(parent_hub.get("_intro_dialogue_active")):
		return

	if event.is_action_pressed("interact"):
		var hub := get_tree().current_scene
		if hub and hub.has_method("is_any_modal_open") and hub.is_any_modal_open():
			return
		if not _is_unlocked():
			if is_instance_valid(SfxManager):
				SfxManager.play("empty_click", -10.0, 0.92, 1.0)
			_refresh_prompt()
			return
		if _has_pending_lore():
			get_viewport().set_input_as_handled()
			if _active_menu and is_instance_valid(_active_menu) and not _active_menu.is_queued_for_deletion():
				_active_menu.queue_free()
				_active_menu = null
			_start_finn_lore_delivery()
			return
		if _active_menu and is_instance_valid(_active_menu) and not _active_menu.is_queued_for_deletion():
			return
		if upgrade_menu_scene:
			var menu := upgrade_menu_scene.instantiate()
			_active_menu = menu
			menu.tree_exited.connect(func():
				if _active_menu == menu:
					_active_menu = null
			)
			if hub:
				hub.add_child(menu)
				if hub.has_method("register_upgrade_menu"):
					hub.register_upgrade_menu(menu)
			get_viewport().set_input_as_handled()


func _start_finn_lore_delivery() -> void:
	if _lore_dialogue_active or not is_instance_valid(LobbyProgressState):
		return
	var item_id := LobbyProgressState.get_next_pending_lore_item()
	if item_id.is_empty():
		return

	var lines: Array[Dictionary] = []
	if is_instance_valid(LoreDatabase):
		lines = LoreDatabase.get_finn_dialogue(item_id)

	if lines.is_empty():
		_complete_lore_delivery(item_id)
		return

	_lore_dialogue_active = true
	if prompt_label:
		prompt_label.visible = false
	_lock_player(true)

	if _finn_npc and _finn_npc.has_method("play_story_anim"):
		_finn_npc.play_story_anim("waving")

	_active_dialogue = DIALOGUE_BOX_SCENE.instantiate()
	var host := get_tree().current_scene if get_tree() and get_tree().current_scene else self
	host.add_child(_active_dialogue)
	if _active_dialogue.has_signal("dialogue_finished"):
		_active_dialogue.dialogue_finished.connect(_on_lore_dialogue_finished.bind(item_id), CONNECT_ONE_SHOT)
	if _active_dialogue.has_method("start_dialogue"):
		_active_dialogue.start_dialogue(lines)
	else:
		_on_lore_dialogue_finished(item_id)


func _on_lore_dialogue_finished(item_id: String) -> void:
	if _active_dialogue and is_instance_valid(_active_dialogue):
		_active_dialogue.queue_free()
	_active_dialogue = null

	_lore_dialogue_active = false
	_lock_player(false)
	if _finn_npc and _finn_npc.has_method("clear_story_anim"):
		_finn_npc.clear_story_anim()

	_complete_lore_delivery(item_id)


func _complete_lore_delivery(item_id: String) -> void:
	if not is_instance_valid(LobbyProgressState):
		return
	var next_floor := LobbyProgressState.current_unlocked_floor
	if is_instance_valid(LoreDatabase):
		next_floor = LoreDatabase.get_next_floor(item_id)

	LobbyProgressState.mark_lore_delivered(item_id)
	LobbyProgressState.unlock_floor(next_floor)

	if is_instance_valid(SfxManager):
		SfxManager.play("stage_clear", -8.0, 1.0, 1.06)

	_show_unlock_toast("Akses Lantai %d terbuka!" % next_floor)
	refresh_finn_indicator()
	if prompt_label and _player_inside:
		prompt_label.visible = true


func _lock_player(locked: bool) -> void:
	if locked:
		_locked_player = get_tree().get_first_node_in_group("player") if get_tree() else null
	if _locked_player == null or not is_instance_valid(_locked_player):
		return
	if _locked_player.has_method("set_cutscene_lock"):
		_locked_player.set_cutscene_lock(locked)
	elif "can_move" in _locked_player:
		_locked_player.can_move = not locked
	if not locked:
		_locked_player = null


func _show_unlock_toast(message: String) -> void:
	var host := get_tree().current_scene if get_tree() and get_tree().current_scene else self
	var toast_layer := CanvasLayer.new()
	toast_layer.name = "FloorUnlockToastLayer"
	toast_layer.layer = 55

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_layer.add_child(root)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left = -310.0
	panel.offset_right = 310.0
	panel.offset_top = 112.0
	panel.offset_bottom = 172.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.11, 0.16, 0.95)
	sb.border_color = Color(1.0, 0.86, 0.34, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)

	var lbl := Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.text = message
	lbl.add_theme_font_size_override("font_size", 23)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.08, 1.0))
	lbl.add_theme_constant_override("outline_size", 4)
	panel.add_child(lbl)

	host.add_child(toast_layer)

	panel.modulate.a = 0.0
	var tw := toast_layer.create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.22)
	tw.tween_interval(2.6)
	tw.tween_property(panel, "modulate:a", 0.0, 0.45)
	tw.tween_callback(toast_layer.queue_free)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_inside = true
		_refresh_prompt()
		if prompt_label and not _lore_dialogue_active:
			prompt_label.visible = true


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_inside = false
		if prompt_label:
			prompt_label.visible = false
		var hub := get_tree().current_scene
		if hub and hub.has_method("close_upgrade_menu"):
			hub.close_upgrade_menu()
		elif _active_menu and is_instance_valid(_active_menu):
			_active_menu.queue_free()
		_active_menu = null
