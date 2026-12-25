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


func _is_unlocked() -> bool:
	if is_instance_valid(GameState) and GameState.has_method("is_shop_unlocked"):
		return GameState.is_shop_unlocked()
	return true


func _refresh_prompt() -> void:
	if prompt_label == null:
		return
	if _is_unlocked():
		prompt_label.modulate = Color(0.62, 0.95, 1.0, 1.0)
		prompt_label.text = "[E] Finn — Upgrade Station"
	else:
		prompt_label.modulate = Color(1.0, 0.62, 0.42, 1.0)
		prompt_label.text = "Finn: Coba masuk Lift Lab [E] dulu — Upgrade terbuka setelah kembali!"


func _unhandled_input(event: InputEvent) -> void:
	if not _player_inside:
		return

	if event.is_action_pressed("interact"):
		if not _is_unlocked():
			if is_instance_valid(SfxManager):
				SfxManager.play("empty_click", -10.0, 0.92, 1.0)
			_refresh_prompt()
			return
		if _active_menu and is_instance_valid(_active_menu):
			_active_menu.queue_free()
			_active_menu = null
		elif upgrade_menu_scene:
			_active_menu = upgrade_menu_scene.instantiate()
			get_tree().current_scene.add_child(_active_menu)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_inside = true
		_refresh_prompt()
		if prompt_label:
			prompt_label.visible = true


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_inside = false
		if prompt_label:
			prompt_label.visible = false
		if _active_menu and is_instance_valid(_active_menu):
			_active_menu.queue_free()
			_active_menu = null
