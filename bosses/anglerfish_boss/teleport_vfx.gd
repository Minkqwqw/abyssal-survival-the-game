class_name TeleportVFX
extends Node2D

# ============================================================
# TELEPORTATION INDICATOR (EFFECT KEMUNCULAN BOSS)
# ============================================================
# Efek kilatan cahaya, distorsi energi abyssal, dan gelembung
# yang muncul di lokasi target sebelum / saat boss muncul kembali.
# ============================================================

@onready var light: PointLight2D = $PointLight2D

var _radius: float = 10.0
var _max_radius: float = 110.0
var _alpha: float = 1.0


func _ready() -> void:
	z_index = 10
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "_radius", _max_radius, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "_alpha", 0.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if light:
		tween.tween_property(light, "energy", 0.0, 0.75)
		tween.tween_property(light, "scale", Vector2(1.8, 1.8), 0.65)
	
	tween.chain().tween_callback(queue_free)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	# Lingkaran energi abyssal berdenyut
	var ring_color := Color(0.85, 0.5, 1.0, _alpha * 0.85)
	var fill_color := Color(0.45, 0.15, 0.75, _alpha * 0.25)
	var core_color := Color(1.0, 0.95, 1.0, _alpha * 0.95)

	draw_circle(Vector2.ZERO, _radius * 0.45, fill_color)
	draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 32, ring_color, 4.0)
	draw_arc(Vector2.ZERO, _radius * 0.7, 0.0, TAU, 24, ring_color, 2.5)
	draw_circle(Vector2.ZERO, _radius * 0.2, core_color)
