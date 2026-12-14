class_name ThermalFlameVent
extends Area2D

enum State { DORMANT, WARNING, ERUPTING }

@export var stream_length: float = 460.0
@export var stream_width: float = 76.0
@export var nozzle_radius: float = 30.0
@export var initial_delay: float = 2.0
@export var cooldown_between_vents: float = 2.6
@export var warning_time: float = 1.4
@export var eruption_time: float = 1.65
@export var start_offset: float = 0.0
@export var damage_per_tick: int = 1
@export var tick_interval: float = 0.5

const VENT_GROUP := "thermal_flame_vents"

var current_state: State = State.DORMANT
var _state_timer: float = 0.0
var _damage_timer: float = 0.0
var _time: float = 0.0
var _targets_inside: Array[Node2D] = []

# State khusus koordinator (vent pertama di grup) untuk mengatur giliran 1 per 1 secara acak
var _coord_timer: float = 0.0
var _coord_waiting_initial: bool = true
var _pick_queue: Array[ThermalFlameVent] = []
var _last_vent: ThermalFlameVent = null

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var flame_particles: CPUParticles2D = get_node_or_null("FlameParticles")
@onready var smoke_particles: CPUParticles2D = get_node_or_null("SmokeParticles")
@onready var vent_light: PointLight2D = get_node_or_null("VentLight")


func _ready() -> void:
	add_to_group(VENT_GROUP)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	_configure_stream_geometry()

	_state_timer = 0.0
	_coord_timer = 0.0
	_coord_waiting_initial = true
	_update_state_visuals()


func _configure_stream_geometry() -> void:
	if collision_shape:
		var rect_shape := RectangleShape2D.new()
		rect_shape.size = Vector2(stream_length, stream_width * 0.82)
		collision_shape.shape = rect_shape
		collision_shape.position = Vector2(stream_length * 0.5, 0.0)

	if flame_particles:
		var life := maxf(0.35, flame_particles.lifetime)
		var base_speed := stream_length / life
		flame_particles.position = Vector2(14.0, 0.0)
		flame_particles.direction = Vector2(1.0, 0.0)
		flame_particles.gravity = Vector2.ZERO
		flame_particles.initial_velocity_min = base_speed * 0.82
		flame_particles.initial_velocity_max = base_speed * 1.12

	if smoke_particles:
		smoke_particles.position = Vector2(12.0, 0.0)
		smoke_particles.direction = Vector2(1.0, 0.0)
		smoke_particles.gravity = Vector2.ZERO


func _process(delta: float) -> void:
	_time += delta
	_state_timer += delta

	match current_state:
		State.DORMANT:
			pass

		State.WARNING:
			if _state_timer >= warning_time:
				_change_state(State.ERUPTING)

		State.ERUPTING:
			if _state_timer >= eruption_time:
				_change_state(State.DORMANT)

	if _is_coordinator():
		_process_coordinator(delta)

	queue_redraw()


func trigger_eruption() -> void:
	if current_state == State.DORMANT:
		_change_state(State.WARNING)


func _is_coordinator() -> bool:
	var vents := get_tree().get_nodes_in_group(VENT_GROUP)
	return not vents.is_empty() and vents[0] == self


func _process_coordinator(delta: float) -> void:
	var raw_vents := get_tree().get_nodes_in_group(VENT_GROUP)
	var vents: Array[ThermalFlameVent] = []
	for node in raw_vents:
		if is_instance_valid(node) and node is ThermalFlameVent:
			var v := node as ThermalFlameVent
			vents.append(v)
			# Jika masih ada satu vent yang WARNING atau ERUPTING, tunggu sampai selesai
			if v.current_state != State.DORMANT:
				_coord_timer = 0.0
				return

	if vents.is_empty():
		return

	_coord_timer += delta
	var required_wait := initial_delay if _coord_waiting_initial else cooldown_between_vents
	if _coord_timer < required_wait:
		return

	_coord_timer = 0.0
	_coord_waiting_initial = false

	var next_vent := _pop_next_random_vent(vents)
	if next_vent and is_instance_valid(next_vent):
		_last_vent = next_vent
		next_vent.trigger_eruption()


func _pop_next_random_vent(vents: Array[ThermalFlameVent]) -> ThermalFlameVent:
	# Bersihkan antrean dari instance yang tidak valid
	var cleaned: Array[ThermalFlameVent] = []
	for v in _pick_queue:
		if is_instance_valid(v) and vents.has(v):
			cleaned.append(v)
	_pick_queue = cleaned

	if _pick_queue.is_empty():
		_pick_queue = vents.duplicate()
		if _pick_queue.size() > 1:
			# Acak sampai tidak sama persis dengan urutan asli (1 -> 2 -> 3 -> 4)
			for _attempt in range(8):
				_pick_queue.shuffle()
				if _pick_queue != vents and _pick_queue[0] != _last_vent:
					break
			# Pastikan vent pertama tidak sama dengan vent terakhir yang baru menyembur
			if _pick_queue[0] == _last_vent:
				var swap_idx := randi_range(1, _pick_queue.size() - 1)
				var tmp := _pick_queue[0]
				_pick_queue[0] = _pick_queue[swap_idx]
				_pick_queue[swap_idx] = tmp

	return _pick_queue.pop_front()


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

	# Jika baru masuk ke ERUPTING, beri damage langsung ke siapa pun yang sudah ada di jalur semburan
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
				vent_light.position = Vector2(18.0, 0.0)
				vent_light.scale = Vector2(1.4, 1.4)
				vent_light.energy = 0.25
				vent_light.color = Color(0.85, 0.35, 0.1, 0.45)

		State.WARNING:
			if flame_particles:
				flame_particles.emitting = false
			if smoke_particles:
				smoke_particles.emitting = true
			if vent_light:
				vent_light.position = Vector2(stream_length * 0.35, 0.0)
				vent_light.scale = Vector2(stream_length / 130.0, 1.5)
				vent_light.energy = 0.75
				vent_light.color = Color(1.0, 0.45, 0.1, 0.75)

		State.ERUPTING:
			if flame_particles:
				flame_particles.emitting = true
			if smoke_particles:
				smoke_particles.emitting = true
			if vent_light:
				vent_light.position = Vector2(stream_length * 0.48, 0.0)
				vent_light.scale = Vector2(stream_length / 105.0, 1.9)
				vent_light.energy = 1.65
				vent_light.color = Color(1.0, 0.65, 0.2, 1.0)


func _on_body_entered(body: Node2D) -> void:
	if body.has_method("take_damage") and not _targets_inside.has(body):
		_targets_inside.append(body)
		if current_state == State.ERUPTING:
			body.take_damage(damage_per_tick)


func _on_body_exited(body: Node2D) -> void:
	_targets_inside.erase(body)


func _draw() -> void:
	var half_w := stream_width * 0.5

	# 1. Gambar jalur peringatan atau semburan api memanjang dari sisi map ke tengah map (+X lokal)
	match current_state:
		State.WARNING:
			var pulse: float = sin(_time * 14.0) * 0.5 + 0.5
			var warn_poly := _build_stream_polygon(stream_length, half_w * 0.58, half_w * 0.96, 0.0)
			draw_colored_polygon(warn_poly, Color(1.0, 0.32, 0.06, 0.16 + pulse * 0.18))

			var border_pts := warn_poly.duplicate()
			border_pts.append(warn_poly[0])
			draw_polyline(border_pts, Color(1.0, 0.52, 0.12, 0.55 + pulse * 0.35), 2.5, true)

			# Panah arah semburan bergerak dari sisi map menuju tengah
			var chevron_count := maxi(3, int(stream_length / 85.0))
			var scroll := fmod(_time * 220.0, 85.0)
			for i in range(chevron_count):
				var cx := 36.0 + float(i) * 85.0 + scroll
				if cx > stream_length - 24.0:
					continue
				var chev_h := lerpf(half_w * 0.32, half_w * 0.52, cx / stream_length)
				var pts := PackedVector2Array([
					Vector2(cx - 14.0, -chev_h),
					Vector2(cx + 10.0, 0.0),
					Vector2(cx - 14.0, chev_h),
				])
				draw_polyline(pts, Color(1.0, 0.78, 0.25, 0.45 + pulse * 0.4), 3.0, true)

		State.ERUPTING:
			# Animasi keluar cepat dari mulut gunung api ke tengah map
			var extend_t := clampf(_state_timer / 0.16, 0.0, 1.0)
			var retract_t := clampf((eruption_time - _state_timer) / 0.14, 0.0, 1.0)
			var len_factor := minf(extend_t, retract_t)
			var cur_len := maxf(32.0, stream_length * len_factor)

			# Lapisan luar api merah-oranye bergelombang
			var outer_flame := _build_stream_polygon(cur_len, half_w * 0.52, half_w * 1.08, 6.5)
			draw_colored_polygon(outer_flame, Color(0.98, 0.28, 0.04, 0.82))

			# Lapisan tengah api oranye-kuning terang
			var mid_flame := _build_stream_polygon(cur_len * 0.92, half_w * 0.34, half_w * 0.72, 4.5)
			draw_colored_polygon(mid_flame, Color(1.0, 0.68, 0.12, 0.9))

			# Inti api putih-kuning pijar
			var core_flame := _build_stream_polygon(cur_len * 0.78, half_w * 0.18, half_w * 0.36, 2.5)
			draw_colored_polygon(core_flame, Color(1.0, 0.96, 0.72, 0.95))

			# Garis pijar tepi semburan
			var edge := outer_flame.duplicate()
			edge.append(outer_flame[0])
			draw_polyline(edge, Color(1.0, 0.78, 0.22, 0.85), 2.5, true)

	# 2. Mulut kawah / ventilasi gunung api di sisi dinding map (0, 0)
	_draw_nozzle()


func _draw_nozzle() -> void:
	var center := Vector2.ZERO
	draw_circle(center, nozzle_radius, Color(0.14, 0.08, 0.09, 0.95))
	draw_arc(center, nozzle_radius, 0.0, TAU, 24, Color(0.36, 0.18, 0.14, 0.95), 3.5)

	match current_state:
		State.DORMANT:
			_draw_cracks(center, Color(0.9, 0.32, 0.08, 0.55), 2.0)

		State.WARNING:
			var pulse: float = sin(_time * 14.0) * 0.5 + 0.5
			draw_circle(center, nozzle_radius * (0.45 + pulse * 0.22), Color(1.0, 0.38, 0.08, 0.55))
			_draw_cracks(center, Color(1.0, 0.52 + pulse * 0.35, 0.12, 0.95), 2.8)
			draw_arc(center, nozzle_radius, 0.0, TAU, 24, Color(1.0, 0.55, 0.15, 0.9), 3.5)

		State.ERUPTING:
			var fire_pulse: float = sin(_time * 22.0) * 0.5 + 0.5
			draw_circle(center, nozzle_radius * (0.78 + fire_pulse * 0.15), Color(1.0, 0.45, 0.08, 0.9))
			draw_circle(center + Vector2(6.0, 0.0), nozzle_radius * 0.45, Color(1.0, 0.92, 0.45, 0.95))
			draw_arc(center, nozzle_radius * 1.05, 0.0, TAU, 24, Color(1.0, 0.8, 0.22, 0.95), 4.0)


func _build_stream_polygon(length: float, start_half_w: float, end_half_w: float, wave_amp: float) -> PackedVector2Array:
	var segments := 14
	var top_pts: Array[Vector2] = []
	var bot_pts: Array[Vector2] = []

	for i in range(segments + 1):
		var t := float(i) / float(segments)
		var x := lerpf(10.0, length, t)
		# Melebar dari mulut kawah lalu sedikit meruncing di ujung api
		var width_profile := lerpf(start_half_w, end_half_w, sqrt(t))
		if t > 0.82:
			var tip_t := (t - 0.82) / 0.18
			width_profile *= lerpf(1.0, 0.32, tip_t * tip_t)

		var wave_top := 0.0
		var wave_bot := 0.0
		if wave_amp > 0.0 and i > 0:
			wave_top = sin(t * 14.0 - _time * 24.0) * wave_amp * t
			wave_bot = cos(t * 13.0 - _time * 22.0) * wave_amp * t

		top_pts.append(Vector2(x, -width_profile + wave_top))
		bot_pts.append(Vector2(x, width_profile + wave_bot))

	var poly := PackedVector2Array()
	for p in top_pts:
		poly.append(p)
	# Ujung lidah api yang sedikit bergoyang
	var tip_y := sin(_time * 28.0) * (wave_amp * 0.65)
	poly.append(Vector2(length + 14.0, tip_y))
	for i in range(bot_pts.size() - 1, -1, -1):
		poly.append(bot_pts[i])
	return poly


func _draw_cracks(center: Vector2, color: Color, width: float) -> void:
	for i in range(4):
		var ang: float = float(i) * (TAU / 4.0) + 0.35
		var mid: Vector2 = center + Vector2(cos(ang), sin(ang)) * (nozzle_radius * 0.5)
		var end_pt: Vector2 = center + Vector2(cos(ang + 0.25), sin(ang + 0.25)) * (nozzle_radius * 0.85)
		draw_line(center, mid, color, width)
		draw_line(mid, end_pt, color, width * 0.75)
