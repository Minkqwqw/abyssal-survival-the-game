class_name AcidPool
extends Area2D

@export var pool_radius: float = 55.0
@export var damage_per_tick: int = 1
@export var tick_interval: float = 1.0

var _targets_inside: Array[Node2D] = []
var _target_timers: Dictionary = {} # target -> float timer
var _time: float = 0.0

@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	if collision_shape and collision_shape.shape is CircleShape2D:
		(collision_shape.shape as CircleShape2D).radius = pool_radius


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _targets_inside.is_empty():
		return

	# Bersihkan instance yang sudah tidak valid
	var valid_targets: Array[Node2D] = []
	for t in _targets_inside:
		if is_instance_valid(t):
			valid_targets.append(t)
		else:
			_target_timers.erase(t)
	_targets_inside = valid_targets

	for body: Node2D in _targets_inside:
		if not is_instance_valid(body):
			continue

		var timer: float = float(_target_timers.get(body, 0.0)) + delta
		if timer >= tick_interval:
			timer = 0.0
			if body.has_method("take_damage"):
				body.take_damage(damage_per_tick)

		_target_timers[body] = timer


func _on_body_entered(body: Node2D) -> void:
	# Berpengaruh ke player maupun musuh yang punya take_damage
	if body.has_method("take_damage") and not _targets_inside.has(body):
		_targets_inside.append(body)
		# Beri damage pertama setelah jeda singkat (0.35s) agar tidak langsung instan jika hanya menyerempet
		_target_timers[body] = tick_interval - 0.35


func _on_body_exited(body: Node2D) -> void:
	_targets_inside.erase(body)
	_target_timers.erase(body)


func _draw() -> void:
	var center: Vector2 = Vector2.ZERO

	# Efek riak air asam
	var pulse: float = sin(_time * 3.0) * 2.0
	var current_radius: float = pool_radius + pulse

	# Cairan asam beracun dasar
	draw_circle(center, current_radius, Color(0.12, 0.62, 0.18, 0.55))
	draw_circle(center, current_radius * 0.75, Color(0.18, 0.78, 0.22, 0.65))

	# Border luar kolam asam
	draw_arc(center, current_radius, 0.0, TAU, 32, Color(0.38, 0.98, 0.32, 0.85), 2.5)

	# Gambar beberapa gelembung mendidih di permukaan asam
	for i in range(4):
		var angle: float = float(i) * (TAU / 4.0) + _time * 0.8
		var dist: float = (pool_radius * 0.45) + sin(_time * 2.5 + float(i)) * 10.0
		var bubble_pos: Vector2 = center + Vector2(cos(angle), sin(angle)) * dist
		var bubble_size: float = 3.5 + sin(_time * 4.0 + float(i) * 1.5) * 1.5
		if bubble_size > 1.5:
			draw_circle(bubble_pos, bubble_size, Color(0.65, 1.0, 0.4, 0.75))
