extends Area2D

@export var upgrade_menu_scene: PackedScene = preload("res://ui/upgrade_menu/upgrade_menu.tscn")

@onready var prompt_label: Label = get_node_or_null("PromptLabel")

var _player_inside: bool = false
var _active_menu: Node = null
var _bob_time: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if prompt_label:
		prompt_label.visible = false


func _process(delta: float) -> void:
	if prompt_label and prompt_label.visible:
		_bob_time += delta
		prompt_label.position.y = 86.0 + sin(_bob_time * 4.5) * 3.0


func _unhandled_input(event: InputEvent) -> void:
	if not _player_inside:
		return

	if event.is_action_pressed("interact"):
		var hub := get_tree().current_scene
		if hub and hub.has_method("is_any_modal_open") and hub.is_any_modal_open():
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


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_inside = true
		if prompt_label:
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
