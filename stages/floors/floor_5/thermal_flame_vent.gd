class_name ThermalFlameVent
extends Area2D

enum State { DORMANT, WARNING, ERUPTING }

@export var vent_radius: float = 52.0
@export var dormant_time: float = 3.2
@export var warning_time: float = 1.2
@export var eruption_time: float = 1.6
@export var start_offset: float = 0.0
@export var damage_per_tick: int = 1
@export var tick_interval: float = 0.5

var current_state: State = State.DORMANT
var _state_timer: float = 0.0
var _damage_timer: float = 0.0
var _time: float = 0.0
var _targets_inside: Array[Node2D] = []

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var flame_particles: CPUParticles2D = get_node_or_null("FlameParticles")
@onready var smoke_particles: CPUParticles2D = get_node_or_null("SmokeParticles")
@onready var vent_light: PointLight2D = get_node_or_null("VentLight")


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	if collision_shape and collision_shape.shape is CircleShape2D:
		(collision_shape.shape as CircleShape2D).radius = vent_radius

	# Offset waktu awal agar semburan di arena tidak terjadi secara bersamaan
	_state_timer = -start_offset
	_update_state_visuals()


func _process(delta: float) -> void:
	_time += delta
	_state_timer += delta

	match current_state:
		State.DORMANT:
			if _state_timer >= dormant_time:
				_change_state(State.WARNING)

		State.WARNING:
			if _state_timer >= warning_time:
				_change_state(State.ERUPTING)

		State.ERUPTING:
			if _state_timer >= eruption_time:
				_change_state(State.DORMANT)

	queue_redraw()


func _physics_process(delta: float) -> void:
	if current_state != State.ERUPTING or _targets_inside.is_empty():
		_damage_timer = 0.0
		return

	# Bersihkan instance yang sudah tidak valid
	var valid_targets: Array[Node2D] = []
	for t in _targets_inside:
		if is_instance_valid(t):
			valid_targets.append(t)
	_targets_inside = valid_targets

	_damage_timer += delta
	if _damage_timer >= tick_interval:
		_damage_timer = 0.0
		for body: Node2D in _targets_inside:
			if is_instance_valid(body) and body.has_method("take_damage"):
				body.take_damage(damage_per_tick)


func _change_state(new_state: State) -> void:
	current_state = new_state
	_state_timer = 0.0
	_update_state_visuals()

	# Jika baru masuk ke ERUPTING, beri damage langsung ke siapa pun yang sudah ada di atas vent
	if current_state == State.ERUPTING:
		_damage_timer = 0.0
		for body: Node2D in _targets_inside:
			if is_instance_valid(body) and body.has_method("take_damage"):
				body.take_damage(damage_per_tick)


func _update_state_visuals() -> void:
	match current_state:
		State.DORMANT:
			if flame_particles:
				flame_particles.emitting = false
			if smoke_particles:
				smoke_particles.emitting = false
			if vent_light:
				vent_light.energy = 0.2
				vent_light.color = Color(0.85, 0.35, 0.1, 0.4)

		State.WARNING:
			if flame_particles:
				flame_particles.emitting = false
			if smoke_particles:
				smoke_particles.emitting = true
			if vent_light:
				vent_light.energy = 0.7
				vent_light.color = Color(1.0, 0.45, 0.1, 0.7)

		State.ERUPTING:
			if flame_particles:
				flame_particles.emitting = true
			if smoke_particles:
				smoke_particles.emitting = true
			if vent_light:
				vent_light.energy = 1.6
				vent_light.color = Color(1.0, 0.65, 0.2, 1.0)


func _on_body_entered(body: Node2D) -> void:
	if body.has_method("take_damage") and not _targets_inside.has(body):
		_targets_inside.append(body)
		if current_state == State.ERUPTING:
			body.take_damage(damage_per_tick)


func _on_body_exited(body: Node2D) -> void:
	_targets_inside.erase(body)


func _draw() -> void:
	var center: Vector2 = Vector2.ZERO

	# Gambar dasar ventilasi magma / batu vulkanik hitam retak
	draw_circle(center, vent_radius, Color(0.12, 0.08, 0.08, 0.85))
	draw_arc(center, vent_radius, 0.0, TAU, 28, Color(0.28, 0.16, 0.12, 0.95), 3.0)

	match current_state:
		State.DORMANT:
			# Retakan magma redup
			_draw_cracks(center, Color(0.85, 0.28, 0.05, 0.45), 2.0)

		State.WARNING:
			# Berdenyut cepat sebagai peringatan
			var pulse: float = (sin(_time * 14.0) * 0.5 + 0.5)
			var warn_color: Color = Color(1.0, 0.35 + pulse * 0.4, 0.1, 0.85)
			draw_circle(center, vent_radius * (0.4 + pulse * 0.2), Color(0.9, 0.3, 0.05, 0.35))
			_draw_cracks(center, warn_color, 2.5 + pulse * 1.5)
			draw_arc(center, vent_radius, 0.0, TAU, 28, Color(1.0, 0.5, 0.1, 0.85), 3.5)

		State.ERUPTING:
			# Kobaran semburan api membara di tanah
			var fire_pulse: float = (sin(_time * 20.0) * 0.5 + 0.5)
			draw_circle(center, vent_radius * (0.85 + fire_pulse * 0.2), Color(1.0, 0.4, 0.05, 0.75))
			draw_circle(center, vent_radius * 0.55, Color(1.0, 0.85, 0.25, 0.9))
			draw_circle(center, vent_radius * 0.25, Color(1.0, 1.0, 0.85, 0.95))
			draw_arc(center, vent_radius * 1.05, 0.0, TAU, 28, Color(1.0, 0.8, 0.2, 0.95), 4.0)


func _draw_cracks(center: Vector2, color: Color, width: float) -> void:
	for i in range(4):
		var ang: float = float(i) * (TAU / 4.0) + 0.3
		var mid: Vector2 = center + Vector2(cos(ang), sin(ang)) * (vent_radius * 0.5)
		var end_pt: Vector2 = center + Vector2(cos(ang + 0.25), sin(ang + 0.25)) * (vent_radius * 0.85)
		draw_line(center, mid, color, width)
		draw_line(mid, end_pt, color, width * 0.75)
