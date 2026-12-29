class_name ThermalFlameVent
extends Area2D

enum State { DORMANT, WARNING, ERUPTING }

@export var stream_length: float = 460.0
@export var stream_width: float = 76.0
@export var nozzle_radius: float = 48.0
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
var _target_timers: Dictionary = {}
var _time: float = 0.0
var _hazard_disabled: bool = false
var _targets_inside: Array[Node2D] = []

# State khusus koordinator (vent pertama di grup) untuk mengatur giliran 1 per 1 secara acak
var _coord_timer: float = 0.0
var _coord_waiting_initial: bool = true
var _pick_queue: Array[ThermalFlameVent] = []
var _last_vent: ThermalFlameVent = null
var _outer_rock_poly: PackedVector2Array = PackedVector2Array()
var _mid_cone_poly: PackedVector2Array = PackedVector2Array()
var _crater_rim_poly: PackedVector2Array = PackedVector2Array()
var _side_boulders: Array[Dictionary] = []
var _vein_paths: Array[PackedVector2Array] = []
var _ambient_bubbles: Array[Dictionary] = []
var _redraw_accum: float = 0.0
var _static_base: Node2D = null

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var flame_particles: CPUParticles2D = get_node_or_null("FlameParticles")
@onready var smoke_particles: CPUParticles2D = get_node_or_null("SmokeParticles")
@onready var vent_light: PointLight2D = get_node_or_null("VentLight")


class VolcanoStaticBase extends Node2D:
	var nozzle_radius: float = 48.0
	var outer_rock_poly: PackedVector2Array = PackedVector2Array()
	var mid_cone_poly: PackedVector2Array = PackedVector2Array()
	var crater_rim_poly: PackedVector2Array = PackedVector2Array()
	var side_boulders: Array[Dictionary] = []

	func _draw() -> void:
		if outer_rock_poly.is_empty():
			return
		var r := nozzle_radius
		draw_circle(Vector2(-r * 0.10, 4.0), r * 1.32, Color(0.03, 0.02, 0.05, 0.70))

		for b in side_boulders:
			var bp: Vector2 = b["pos"]
			var br: float = float(b["rad"])
			draw_circle(bp + Vector2(2.0, 3.0), br, Color(0.04, 0.03, 0.06, 0.72))
			draw_circle(bp, br, Color(0.16, 0.12, 0.18, 0.98))
			draw_arc(bp, br, -2.3, 0.7, 8, Color(0.36, 0.26, 0.32, 0.85), 2.0, false)

		draw_colored_polygon(outer_rock_poly, Color(0.11, 0.08, 0.13, 0.98))
		var outer_outline := outer_rock_poly.duplicate()
		outer_outline.append(outer_rock_poly[0])
		draw_polyline(outer_outline, Color(0.30, 0.20, 0.24, 0.95), 3.0, false)

		draw_colored_polygon(mid_cone_poly, Color(0.18, 0.12, 0.16, 0.98))
		var mid_outline := mid_cone_poly.duplicate()
		mid_outline.append(mid_cone_poly[0])
		draw_polyline(mid_outline, Color(0.44, 0.25, 0.22, 0.90), 2.5, false)

		draw_colored_polygon(crater_rim_poly, Color(0.24, 0.13, 0.14, 0.98))
		var rim_outline := crater_rim_poly.duplicate()
		rim_outline.append(crater_rim_poly[0])
		draw_polyline(rim_outline, Color(0.54, 0.28, 0.20, 0.95), 3.0, false)


func _ready() -> void:
	add_to_group(VENT_GROUP)
	add_to_group("stage_hazard")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	_configure_stream_geometry()
	_build_volcano_geometry()
	_setup_static_volcano_base()

	# Matikan PointLight2D di arena terang Level 5 agar tidak memicu multi-pass 2D lighting setiap frame
	if vent_light:
		vent_light.enabled = false
		vent_light.visible = false

	_state_timer = 0.0
	_coord_timer = maxf(0.0, start_offset)
	_coord_waiting_initial = true
	_update_state_visuals()
	queue_redraw()


func _setup_static_volcano_base() -> void:
	if _static_base != null and is_instance_valid(_static_base):
		return
	var base := VolcanoStaticBase.new()
	base.name = "VolcanoStaticBase"
	base.z_index = -1
	base.nozzle_radius = nozzle_radius
	base.outer_rock_poly = _outer_rock_poly
	base.mid_cone_poly = _mid_cone_poly
	base.crater_rim_poly = _crater_rim_poly
	base.side_boulders = _side_boulders
	add_child(base)
	base.queue_redraw()
	_static_base = base


func _configure_stream_geometry() -> void:
	if collision_shape:
		var rect_shape := RectangleShape2D.new()
		rect_shape.size = Vector2(stream_length, stream_width * 0.82)
		collision_shape.shape = rect_shape
		collision_shape.position = Vector2(stream_length * 0.5, 0.0)

	if flame_particles:
		var life := maxf(0.35, flame_particles.lifetime)
		var base_speed := stream_length / life
		flame_particles.position = Vector2(20.0, 0.0)
		flame_particles.direction = Vector2(1.0, 0.0)
		flame_particles.gravity = Vector2.ZERO
		flame_particles.initial_velocity_min = base_speed * 0.82
		flame_particles.initial_velocity_max = base_speed * 1.12

	if smoke_particles:
		smoke_particles.position = Vector2(18.0, 0.0)
		smoke_particles.direction = Vector2(1.0, 0.0)
		smoke_particles.gravity = Vector2.ZERO


func _process(delta: float) -> void:
	if _hazard_disabled:
		return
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

	_update_ambient_bubbles(delta)

	# Throttle redraw: 12 FPS saat DORMANT (hemat CPU), 30 FPS saat WARNING/ERUPTING
	var target_interval := 0.083 if current_state == State.DORMANT else 0.033
	_redraw_accum += delta
	if _redraw_accum >= target_interval:
		_redraw_accum = 0.0
		if _static_base and is_instance_valid(_static_base):
			if current_state == State.WARNING:
				var intensity := lerpf(0.8, 3.4, clampf(_state_timer / maxf(0.1, warning_time), 0.0, 1.0))
				_static_base.position = Vector2(sin(_time * 48.0) * intensity, cos(_time * 54.0) * intensity) * 0.65
			elif current_state == State.ERUPTING:
				_static_base.position = Vector2(sin(_time * 62.0) * 1.6, cos(_time * 58.0) * 1.6)
			elif _static_base.position != Vector2.ZERO:
				_static_base.position = Vector2.ZERO
		queue_redraw()


func _build_volcano_geometry() -> void:
	var r := nozzle_radius
	_outer_rock_poly.clear()
	_mid_cone_poly.clear()
	_crater_rim_poly.clear()
	_side_boulders.clear()
	_vein_paths.clear()
	_ambient_bubbles.clear()

	# 1. Dasar batu basal vulkanik bergerigi (14 sisi tidak simetris agar tampak alami)
	var outer_mults: Array[float] = [1.08, 1.24, 1.12, 1.28, 1.18, 1.32, 1.16, 1.26, 1.10, 1.22, 1.15, 1.28, 1.12, 1.20]
	for i in range(outer_mults.size()):
		var ang := TAU * float(i) / float(outer_mults.size())
		var rad := r * outer_mults[i]
		# Sedikit memanjang ke belakang (-X) sehingga kawah terasa mencondong ke arah semburan (+X)
		var pt := Vector2(cos(ang) * rad - r * 0.14, sin(ang) * rad * 1.06)
		_outer_rock_poly.append(pt)

	# 2. Lereng kerucut tengah gunung api
	var mid_mults: Array[float] = [0.84, 0.92, 0.80, 0.94, 0.86, 0.90, 0.82, 0.92, 0.84, 0.88, 0.82, 0.90]
	for i in range(mid_mults.size()):
		var ang := TAU * float(i) / float(mid_mults.size()) + 0.12
		var rad := r * mid_mults[i]
		_mid_cone_poly.append(Vector2(cos(ang) * rad - r * 0.04, sin(ang) * rad * 0.98))

	# 3. Bibir kawah (caldera rim) bergerigi
	var rim_mults: Array[float] = [0.56, 0.62, 0.54, 0.60, 0.55, 0.63, 0.54, 0.59, 0.56, 0.61]
	for i in range(rim_mults.size()):
		var ang := TAU * float(i) / float(rim_mults.size())
		var rad := r * rim_mults[i]
		_crater_rim_poly.append(Vector2(cos(ang) * rad + r * 0.06, sin(ang) * rad * 0.88))

	# 4. Bongkahan batu vulkanik kecil di sekitar lereng
	var boulder_specs := [
		{"ang": -2.35, "dist": 1.18, "rad": 0.24},
		{"ang": 2.40, "dist": 1.14, "rad": 0.22},
		{"ang": -1.45, "dist": 1.20, "rad": 0.19},
		{"ang": 1.50, "dist": 1.22, "rad": 0.20},
		{"ang": -0.78, "dist": 1.08, "rad": 0.16},
		{"ang": 0.82, "dist": 1.08, "rad": 0.17},
	]
	for bs in boulder_specs:
		var a := float(bs["ang"])
		var d := r * float(bs["dist"])
		var br := r * float(bs["rad"])
		_side_boulders.append({
			"pos": Vector2(cos(a) * d - r * 0.10, sin(a) * d),
			"rad": br,
		})

	# 5. Retakan magma bercabang menuruni lereng gunung berapi
	var vein_angles := [-2.55, -1.70, -0.85, 0.0, 0.85, 1.75, 2.50]
	for i in range(vein_angles.size()):
		var ang := float(vein_angles[i])
		var jitter := 0.22 if (i % 2 == 0) else -0.22
		var p0 := Vector2(cos(ang) * r * 0.42 + r * 0.06, sin(ang) * r * 0.38)
		var p1 := Vector2(cos(ang + jitter * 0.6) * r * 0.72, sin(ang + jitter * 0.6) * r * 0.70)
		var p2 := Vector2(cos(ang - jitter * 0.4) * r * 1.02 - r * 0.06, sin(ang - jitter * 0.4) * r * 0.98)
		_vein_paths.append(PackedVector2Array([p0, p1, p2]))

	# 6. Gelembung hidrotermal bawah laut yang terus keluar dari kawah
	for i in range(5):
		_ambient_bubbles.append({
			"t": float(i) / 5.0,
			"speed": randf_range(0.55, 0.95),
			"lateral": randf_range(-0.42, 0.42) * r,
			"size": randf_range(2.8, 5.8),
			"reach": randf_range(0.95, 1.85) * r,
		})


func _update_ambient_bubbles(delta: float) -> void:
	var rate_mult := 2.4 if current_state == State.WARNING else (3.6 if current_state == State.ERUPTING else 1.0)
	for b in _ambient_bubbles:
		b["t"] = float(b["t"]) + delta * float(b["speed"]) * rate_mult
		if float(b["t"]) >= 1.0:
			b["t"] = 0.0
			b["lateral"] = randf_range(-0.42, 0.42) * nozzle_radius
			b["size"] = randf_range(2.8, 6.2)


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


func deactivate() -> void:
	_hazard_disabled = true
	current_state = State.DORMANT
	_targets_inside.clear()
	_target_timers.clear()
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	if flame_particles:
		flame_particles.emitting = false
	if smoke_particles:
		smoke_particles.emitting = false
	if vent_light:
		vent_light.visible = false
	visible = false


func set_hazard_enabled(enabled: bool) -> void:
	if not enabled:
		deactivate()


func _physics_process(delta: float) -> void:
	if _hazard_disabled or current_state != State.ERUPTING or _targets_inside.is_empty():
		_target_timers.clear()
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
		if not is_instance_valid(body) or not body.has_method("take_damage"):
			continue
		var eff_interval := tick_interval
		if body.is_in_group("player") and is_instance_valid(GameState) and GameState.has_method("get_hazard_tick_interval_multiplier"):
			eff_interval *= GameState.get_hazard_tick_interval_multiplier()
		var t_val: float = float(_target_timers.get(body, 0.0)) + delta
		if t_val >= eff_interval:
			if body.is_in_group("player") and (body.get("_damage_immune") == true or body.get("is_dashing") == true):
				t_val = eff_interval
			else:
				t_val = 0.0
				var hp_before: int = int(body.get("health")) if (body.is_in_group("player") and "health" in body) else -1
				body.take_damage(damage_per_tick)
				if hp_before >= 0 and is_instance_valid(body) and int(body.get("health")) < hp_before and is_instance_valid(AchievementManager):
					AchievementManager.on_flame_damaged()
		_target_timers[body] = t_val


func _change_state(new_state: State) -> void:
	current_state = new_state
	_state_timer = 0.0
	_redraw_accum = 0.0
	_update_state_visuals()
	if current_state == State.DORMANT and _static_base and is_instance_valid(_static_base):
		_static_base.position = Vector2.ZERO
	queue_redraw()

	if current_state == State.WARNING:
		if is_instance_valid(SfxManager):
			SfxManager.play("hazard_vent_warning", -12.5, 0.95, 1.06, 200)
	# Jika baru masuk ke ERUPTING, beri damage langsung (atau jeda reaksi singkat bila pakai Hazmat Coating) + SFX & getaran kamera ringan
	elif current_state == State.ERUPTING:
		if is_instance_valid(SfxManager):
			SfxManager.play("hazard_vent_eruption", -9.5, 0.92, 1.06, 150)
		if is_instance_valid(GameState) and GameState.has_method("shake_camera"):
			GameState.shake_camera(4.2, 0.22)
		_target_timers.clear()
		for body: Node2D in _targets_inside:
			if is_instance_valid(body) and body.is_in_group("player") and body.has_method("take_damage"):
				if body.is_in_group("player") and is_instance_valid(GameState) and GameState.is_gear_equipped("hazmat_coating"):
					var eff_interval := tick_interval * GameState.get_hazard_tick_interval_multiplier()
					_target_timers[body] = maxf(0.0, eff_interval - 0.30)
				elif body.get("_damage_immune") == true or body.get("is_dashing") == true:
					var eff_interval := tick_interval
					if is_instance_valid(GameState) and GameState.has_method("get_hazard_tick_interval_multiplier"):
						eff_interval *= GameState.get_hazard_tick_interval_multiplier()
					_target_timers[body] = eff_interval
				else:
					var hp_before_e: int = int(body.get("health")) if ("health" in body) else -1
					body.take_damage(damage_per_tick)
					if hp_before_e >= 0 and is_instance_valid(body) and int(body.get("health")) < hp_before_e and is_instance_valid(AchievementManager):
						AchievementManager.on_flame_damaged()
					_target_timers[body] = 0.0


func _update_state_visuals() -> void:
	# PointLight2D tetap dinonaktifkan untuk menjaga FPS tetap tinggi; pendar api digambar ringan lewat _draw()
	if vent_light:
		vent_light.enabled = false
		vent_light.visible = false
	match current_state:
		State.DORMANT:
			if flame_particles:
				flame_particles.emitting = false
			if smoke_particles:
				smoke_particles.emitting = false

		State.WARNING:
			if flame_particles:
				flame_particles.emitting = false
			if smoke_particles:
				smoke_particles.emitting = true

		State.ERUPTING:
			if flame_particles:
				flame_particles.emitting = true
			if smoke_particles:
				smoke_particles.emitting = true


func _on_body_entered(body: Node2D) -> void:
	if _hazard_disabled or not body.is_in_group("player"):
		return
	if body.has_method("take_damage") and not _targets_inside.has(body):
		_targets_inside.append(body)
		if current_state == State.ERUPTING:
			if body.is_in_group("player") and is_instance_valid(GameState) and GameState.is_gear_equipped("hazmat_coating"):
				var eff_interval := tick_interval * GameState.get_hazard_tick_interval_multiplier()
				_target_timers[body] = maxf(0.0, eff_interval - 0.30)
			elif body.get("_damage_immune") == true or body.get("is_dashing") == true:
				var eff_interval := tick_interval
				if is_instance_valid(GameState) and GameState.has_method("get_hazard_tick_interval_multiplier"):
					eff_interval *= GameState.get_hazard_tick_interval_multiplier()
				_target_timers[body] = eff_interval
			else:
				var hp_before_enter: int = int(body.get("health")) if ("health" in body) else -1
				body.take_damage(damage_per_tick)
				if hp_before_enter >= 0 and is_instance_valid(body) and int(body.get("health")) < hp_before_enter and is_instance_valid(AchievementManager):
					AchievementManager.on_flame_damaged()
				_target_timers[body] = 0.0


func _on_body_exited(body: Node2D) -> void:
	_targets_inside.erase(body)
	_target_timers.erase(body)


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
			draw_polyline(border_pts, Color(1.0, 0.52, 0.12, 0.55 + pulse * 0.35), 2.5, false)

			# Panah arah semburan bergerak dari sisi map menuju tengah
			var chevron_count := maxi(3, int(stream_length / 95.0))
			var scroll := fmod(_time * 220.0, 95.0)
			for i in range(chevron_count):
				var cx := 36.0 + float(i) * 95.0 + scroll
				if cx > stream_length - 24.0:
					continue
				var chev_h := lerpf(half_w * 0.32, half_w * 0.52, cx / stream_length)
				var pts := PackedVector2Array([
					Vector2(cx - 14.0, -chev_h),
					Vector2(cx + 10.0, 0.0),
					Vector2(cx - 14.0, chev_h),
				])
				draw_polyline(pts, Color(1.0, 0.78, 0.25, 0.45 + pulse * 0.4), 3.0, false)

		State.ERUPTING:
			# Animasi keluar cepat dari mulut gunung api ke tengah map
			var extend_t := clampf(_state_timer / 0.16, 0.0, 1.0)
			var retract_t := clampf((eruption_time - _state_timer) / 0.14, 0.0, 1.0)
			var len_factor := minf(extend_t, retract_t)
			var cur_len := maxf(36.0, stream_length * len_factor)

			# Halo uap panas bawah laut di luar semburan
			var steam_halo := _build_stream_polygon(cur_len * 1.04, half_w * 0.68, half_w * 1.28, 7.5)
			draw_colored_polygon(steam_halo, Color(1.0, 0.32, 0.08, 0.24))

			# Lapisan luar api magma merah-oranye bergelombang
			var outer_flame := _build_stream_polygon(cur_len, half_w * 0.54, half_w * 1.06, 6.0)
			draw_colored_polygon(outer_flame, Color(0.98, 0.26, 0.04, 0.85))

			# Lapisan tengah api oranye-emas terang
			var mid_flame := _build_stream_polygon(cur_len * 0.92, half_w * 0.36, half_w * 0.72, 4.0)
			draw_colored_polygon(mid_flame, Color(1.0, 0.66, 0.10, 0.92))

			# Inti api putih-kuning pijar
			var core_flame := _build_stream_polygon(cur_len * 0.78, half_w * 0.18, half_w * 0.36, 2.2)
			draw_colored_polygon(core_flame, Color(1.0, 0.97, 0.76, 0.96))

			# Cincin gelombang kavitasi bawah laut melesat sepanjang semburan
			var ring_spacing := 125.0
			var ring_scroll := fmod(_time * 420.0, ring_spacing)
			var rx := 42.0 + ring_scroll
			while rx < cur_len - 28.0:
				var rt := clampf(rx / maxf(1.0, stream_length), 0.0, 1.0)
				var rh := lerpf(half_w * 0.45, half_w * 0.92, sqrt(rt))
				var ra := (1.0 - rt * 0.55) * 0.68
				draw_line(Vector2(rx, -rh), Vector2(rx + 8.0, 0.0), Color(1.0, 0.92, 0.55, ra), 2.8, false)
				draw_line(Vector2(rx + 8.0, 0.0), Vector2(rx, rh), Color(1.0, 0.92, 0.55, ra), 2.8, false)
				draw_circle(Vector2(rx - 6.0, -rh * 0.85), 4.0, Color(0.75, 0.96, 1.0, ra * 0.65))
				draw_circle(Vector2(rx - 6.0, rh * 0.85), 4.0, Color(0.75, 0.96, 1.0, ra * 0.65))
				rx += ring_spacing

			# Garis pijar tepi semburan
			var edge := outer_flame.duplicate()
			edge.append(outer_flame[0])
			draw_polyline(edge, Color(1.0, 0.78, 0.22, 0.85), 2.5, false)

	# 2. Lapisan dinamis kawah (retakan magma berpendar, kolam magma, & gelembung)
	_draw_nozzle()


func _draw_nozzle() -> void:
	if _outer_rock_poly.is_empty():
		_build_volcano_geometry()

	var r := nozzle_radius
	var shake := Vector2.ZERO
	if current_state == State.WARNING:
		var intensity := lerpf(0.8, 3.4, clampf(_state_timer / maxf(0.1, warning_time), 0.0, 1.0))
		shake = Vector2(sin(_time * 48.0) * intensity, cos(_time * 54.0) * intensity)
	elif current_state == State.ERUPTING:
		shake = Vector2(sin(_time * 62.0) * 2.2, cos(_time * 58.0) * 2.2)

	var crater_center := Vector2(r * 0.06, 0.0) + shake

	# A. Aura panas bawah laut di sekitar kawah (pengganti ringan PointLight2D)
	var aura_col := Color(0.95, 0.26, 0.06, 0.14)
	if current_state == State.WARNING:
		var wp := 0.5 + 0.5 * sin(_time * 14.0)
		aura_col = Color(1.0, 0.42, 0.08, 0.22 + wp * 0.20)
	elif current_state == State.ERUPTING:
		aura_col = Color(1.0, 0.52, 0.12, 0.38)
	draw_circle(Vector2(-r * 0.08, 0.0), r * 1.48, aura_col)

	# B. Retakan magma bercabang menuruni lereng
	var vein_col := Color(0.92, 0.30, 0.06, 0.65)
	var vein_core := Color(1.0, 0.62, 0.14, 0.55)
	var vein_w := 3.2
	if current_state == State.WARNING:
		var pulse := 0.5 + 0.5 * sin(_time * 14.0)
		vein_col = Color(1.0, 0.44 + pulse * 0.26, 0.08, 0.95)
		vein_core = Color(1.0, 0.90, 0.45, 0.75 + pulse * 0.25)
		vein_w = 4.2
	elif current_state == State.ERUPTING:
		vein_col = Color(1.0, 0.56, 0.10, 1.0)
		vein_core = Color(1.0, 0.96, 0.68, 0.95)
		vein_w = 4.8

	for vp in _vein_paths:
		var svp := _offset_poly(vp, shake * 0.7) if shake != Vector2.ZERO else vp
		draw_polyline(svp, vein_col, vein_w, false)
		draw_polyline(svp, vein_core, vein_w * 0.45, false)

	# C. Kolam magma mendidih di pusat kawah
	var throat_r := r * 0.42
	draw_circle(crater_center, throat_r, Color(0.08, 0.02, 0.03, 0.98))

	match current_state:
		State.DORMANT:
			var simmer := 0.5 + 0.5 * sin(_time * 3.8)
			draw_circle(crater_center, throat_r * (0.76 + simmer * 0.08), Color(0.88, 0.26, 0.05, 0.85))
			draw_circle(crater_center + Vector2(2.0, 0.0), throat_r * 0.42, Color(1.0, 0.66, 0.16, 0.80))
		State.WARNING:
			var wp := 0.5 + 0.5 * sin(_time * 16.0)
			draw_circle(crater_center, throat_r * (0.88 + wp * 0.18), Color(1.0, 0.42, 0.06, 0.95))
			draw_circle(crater_center + Vector2(3.0, 0.0), throat_r * (0.52 + wp * 0.14), Color(1.0, 0.92, 0.46, 0.95))
			# Cincin tekanan meluas dari kawah
			var ring_t := fmod(_time * 2.2, 1.0)
			draw_arc(crater_center, lerpf(throat_r, r * 1.45, ring_t), 0.0, TAU, 20, Color(1.0, 0.68, 0.18, (1.0 - ring_t) * 0.85), 3.0, false)
		State.ERUPTING:
			var fp := 0.5 + 0.5 * sin(_time * 24.0)
			draw_circle(crater_center, throat_r * (1.05 + fp * 0.18), Color(1.0, 0.50, 0.08, 0.98))
			draw_circle(crater_center + Vector2(8.0, 0.0), throat_r * 0.65, Color(1.0, 0.97, 0.72, 0.98))
			draw_arc(crater_center, r * 0.78, -1.2, 1.2, 14, Color(1.0, 0.88, 0.35, 0.92), 4.0, false)

	# D. Gelembung hidrotermal bawah laut keluar dari mulut kawah
	for b in _ambient_bubbles:
		var bt := float(b["t"])
		var bx := lerpf(r * 0.18, float(b["reach"]), bt)
		var by := float(b["lateral"]) * (0.35 + bt * 0.95) + sin(_time * 5.0 + bt * 6.0) * 3.5
		var br := float(b["size"]) * (0.65 + 0.55 * bt)
		var ba := sin(bt * PI) * (0.82 if current_state != State.DORMANT else 0.52)
		var bpos := crater_center + Vector2(bx, by)
		var bfill := Color(1.0, 0.65, 0.28, ba * 0.40) if current_state != State.DORMANT else Color(0.55, 0.88, 1.0, ba * 0.30)
		var brim := Color(1.0, 0.92, 0.65, ba * 0.90) if current_state != State.DORMANT else Color(0.78, 0.96, 1.0, ba * 0.78)
		draw_circle(bpos, br, bfill)
		draw_arc(bpos, br, 0.0, TAU, 10, brim, 1.4, false)


func _offset_poly(src: PackedVector2Array, delta_v: Vector2) -> PackedVector2Array:
	if delta_v == Vector2.ZERO:
		return src
	var res := PackedVector2Array()
	res.resize(src.size())
	for i in range(src.size()):
		res[i] = src[i] + delta_v
	return res


func _build_stream_polygon(length: float, start_half_w: float, end_half_w: float, wave_amp: float) -> PackedVector2Array:
	var segments := 10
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
