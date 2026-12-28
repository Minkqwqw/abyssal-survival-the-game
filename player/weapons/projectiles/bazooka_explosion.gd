extends Node2D

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D

var _elapsed: float = 0.0
var _flash_duration: float = 0.24


func _ready() -> void:
	z_index = 16
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat
	if anim:
		anim.material = mat
	if anim and anim.sprite_frames:
		if anim.sprite_frames.has_animation(&"explode"):
			anim.sprite_frames.set_animation_loop(&"explode", false)
		anim.animation_finished.connect(_on_explosion_finished)
		anim.play(&"explode")
	else:
		queue_free()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed <= _flash_duration:
		queue_redraw()


func _draw() -> void:
	if _elapsed > _flash_duration:
		return
	var t := clampf(_elapsed / _flash_duration, 0.0, 1.0)
	var alpha := 1.0 - t
	var r := lerpf(20.0, 100.0, 1.0 - pow(1.0 - t, 2.0))
	draw_circle(Vector2.ZERO, r * 0.65, Color(1.0, 0.72, 0.25, 0.22 * alpha))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(0.82, 0.98, 1.0, 0.85 * alpha), 6.0 * (1.0 - t * 0.6), true)
	draw_arc(Vector2.ZERO, r * 0.78, 0.0, TAU, 32, Color(1.0, 0.56, 0.18, 0.8 * alpha), 4.0 * alpha, true)


func _on_explosion_finished() -> void:
	queue_free()
