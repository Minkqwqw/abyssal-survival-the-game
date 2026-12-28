extends Area2D

signal picked_up

# ============================================================
# PISTOL PICKUP — STEP 7B (REUSE MODEL PISTOL NAUTILUS EXISTING)
# ============================================================

const PISTOL_SHEET: Texture2D = preload("res://player/weapons/sprites/pistol_nautilus_sheet.png")

@onready var sprite: Sprite2D = $Sprite2D
@onready var prompt_label: Label = $PromptLabel

var _player_inside: bool = false
var _collected: bool = false
var _elapsed: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	if sprite and sprite.texture == null:
		var atlas := AtlasTexture.new()
		atlas.atlas = PISTOL_SHEET
		atlas.region = Rect2(0, 0, 256, 128)
		sprite.texture = atlas

	if prompt_label:
		prompt_label.visible = false


func _process(delta: float) -> void:
	if _collected:
		return
	_elapsed += delta
	if sprite:
		sprite.position.y = sin(_elapsed * 3.8) * 6.5
		sprite.rotation = sin(_elapsed * 2.2) * 0.08
	if prompt_label and prompt_label.visible:
		prompt_label.position.y = -76.0 + sin(_elapsed * 5.0) * 3.5
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _collected or not _player_inside:
		return
	if event.is_action_pressed("interact"):
		_collect()
		get_viewport().set_input_as_handled()


func _on_body_entered(body: Node2D) -> void:
	if _collected:
		return
	if body.is_in_group("player"):
		_player_inside = true
		if prompt_label:
			prompt_label.visible = true


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_inside = false
		if prompt_label:
			prompt_label.visible = false


func _collect() -> void:
	_collected = true
	if prompt_label:
		prompt_label.visible = false
	if is_instance_valid(SfxManager):
		SfxManager.play("supply_refill", -7.0, 1.0, 1.06)
	picked_up.emit()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector2(1.45, 1.45), 0.18).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 0.0, 0.22)
	tw.chain().tween_callback(queue_free)


func _draw() -> void:
	if _collected:
		return
	var pulse := 0.5 + 0.5 * sin(_elapsed * 4.5)
	var r := lerpf(42.0, 56.0, pulse)
	draw_circle(Vector2.ZERO, r * 0.85, Color(0.28, 0.92, 1.0, 0.14 + 0.08 * pulse))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(0.42, 0.98, 1.0, 0.65 + 0.25 * pulse), 2.8, true)
	draw_arc(Vector2.ZERO, r * 0.65, _elapsed * 1.6, _elapsed * 1.6 + PI * 1.25, 24, Color(1.0, 0.96, 0.68, 0.72), 2.2, true)
