class_name Whirlpool
extends Area2D

enum State {
	DORMANT,     # Sedang cooldown / tidak aktif (tidak terlihat & tidak menarik)
	SPAWNING,    # Muncul perlahan (fade-in & membesar)
	ACTIVE,      # Aktif penuh menarik player dan musuh
	DESPAWNING   # Menghilang perlahan (fade-out & mengecil)
}

@export var pull_radius: float = 180.0
@export var pull_strength: float = 120.0
@export var swirl_strength: float = 85.0
@export var rotation_speed: float = 2.6

@export_group("Dynamic Lifecycle")
@export var is_dynamic: bool = true
@export var active_duration_min: float = 6.0
@export var active_duration_max: float = 8.5
@export var cooldown_min: float = 4.5
@export var cooldown_max: float = 7.5
@export var spawn_fade_duration: float = 0.85
@export var despawn_fade_duration: float = 0.85
@export var min_distance_from_player: float = 160.0
@export var default_spawn_rect: Rect2 = Rect2(-350.0, -220.0, 700.0, 440.0)

var _state: State = State.DORMANT
var _state_timer: float = 0.0
var _current_visual_scale: float = 1.0
var _current_visual_alpha: float = 1.0
var _affected_bodies: Array[CharacterBody2D] = []
var _time: float = 0.0
var _redraw_timer: float = 0.0
var _hazard_disabled: bool = false

@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	add_to_group("whirlpool")
	add_to_group("stage_hazard")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	if collision_shape and collision_shape.shape is CircleShape2D:
		(collision_shape.shape as CircleShape2D).radius = pull_radius

	if is_dynamic:
		# Mode dinamis: sembunyikan pusaran awal dan beri delay acak/stagger
		_state = State.DORMANT
		monitoring = false
		monitorable = false
		visible = false
		_current_visual_scale = 0.0
		_current_visual_alpha = 0.0

		# Stagger berdasarkan urutan node di stage agar kedua pusaran air tidak muncul persis berbarengan
		var my_index := get_index()
		_state_timer = randf_range(1.5, 2.5) + float(my_index % 2) * 4.0
	else:
		_state = State.ACTIVE
		monitoring = true
		monitorable = true
		visible = true
		_current_visual_scale = 1.0
		_current_visual_alpha = 1.0


func deactivate() -> void:
	_hazard_disabled = true
	_state = State.DORMANT
	_affected_bodies.clear()
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	visible = false


func set_hazard_enabled(enabled: bool) -> void:
	if not enabled:
		deactivate()


func _process(delta: float) -> void:
	if _hazard_disabled:
		return
	_time += delta
	if is_dynamic:
		_process_lifecycle(delta)

	if visible:
		_redraw_timer += delta
		if _redraw_timer >= 0.042:
			_redraw_timer = 0.0
			queue_redraw()


func _process_lifecycle(delta: float) -> void:
	_state_timer -= delta

	match _state:
		State.DORMANT:
			if _state_timer <= 0.0:
				# Waktunya muncul di posisi acak baru
				global_position = _pick_random_arena_position()
				_state = State.SPAWNING
				_state_timer = spawn_fade_duration
				_current_visual_scale = 0.1
				_current_visual_alpha = 0.0
				visible = true

		State.SPAWNING:
			var progress := 1.0 - clampf(_state_timer / maxf(spawn_fade_duration, 0.001), 0.0, 1.0)
			_current_visual_scale = lerpf(0.1, 1.0, progress)
			_current_visual_alpha = lerpf(0.0, 1.0, progress)

			if _state_timer <= 0.0:
				_state = State.ACTIVE
				_current_visual_scale = 1.0
				_current_visual_alpha = 1.0
				monitoring = true
				monitorable = true
				_state_timer = randf_range(active_duration_min, active_duration_max)
				if is_instance_valid(SfxManager):
					SfxManager.play("hazard_whirlpool", -14.0, 0.92, 1.08, 600)
				# Daftarkan objek yang sudah berada di dalam area
				for b in get_overlapping_bodies():
					_on_body_entered(b)

		State.ACTIVE:
			_current_visual_scale = 1.0
			_current_visual_alpha = 1.0
			if _state_timer <= 0.0:
				# Masuk fase despawn (hilang kembali)
				_state = State.DESPAWNING
				_state_timer = despawn_fade_duration
				monitoring = false
				monitorable = false
				_affected_bodies.clear()

		State.DESPAWNING:
			var progress := clampf(_state_timer / maxf(despawn_fade_duration, 0.001), 0.0, 1.0)
			_current_visual_scale = lerpf(0.0, 1.0, progress)
			_current_visual_alpha = lerpf(0.0, 1.0, progress)

			if _state_timer <= 0.0:
				# Masuk cooldown
				_state = State.DORMANT
				visible = false
				_current_visual_scale = 0.0
				_current_visual_alpha = 0.0
				_state_timer = randf_range(cooldown_min, cooldown_max)


func _physics_process(delta: float) -> void:
	if _hazard_disabled or _state != State.ACTIVE or _affected_bodies.is_empty():
		return

	# Bersihkan instance yang sudah tidak valid
	var valid_bodies: Array[CharacterBody2D] = []
	for b in _affected_bodies:
		if is_instance_valid(b):
			valid_bodies.append(b)
	_affected_bodies = valid_bodies

	for body: CharacterBody2D in _affected_bodies:
		if not is_instance_valid(body):
			continue
		if body.has_method("is_cutscene_locked") and body.is_cutscene_locked():
			continue
		if "_is_phase_transitioning" in body and bool(body.get("_is_phase_transitioning")):
			continue

		var offset: Vector2 = global_position - body.global_position
		var dist: float = offset.length()

		if dist > pull_radius:
			continue

		if dist < 38.0 and body.is_in_group("player") and is_instance_valid(AchievementManager):
			AchievementManager.on_whirlpool_pulled()

		if dist < 12.0:
			# Berada tepat di tengah, kurangi sedotan agar tidak jitter
			continue

		var dir_to_center: Vector2 = offset.normalized()
		# Gaya putar melingkar tegak lurus terhadap arah tengah (swirl)
		var tangent: Vector2 = Vector2(-dir_to_center.y, dir_to_center.x)

		# Sedotan semakin kuat sedikit saat mendekat ke inti
		var factor: float = clampf(1.0 - (dist / pull_radius) * 0.4, 0.6, 1.2)
		var move_step: Vector2 = (dir_to_center * pull_strength * factor + tangent * swirl_strength) * delta
		if body.is_in_group("player") and is_instance_valid(GameState) and GameState.has_method("get_whirlpool_pull_multiplier"):
			move_step *= GameState.get_whirlpool_pull_multiplier()

		if "is_dashing" in body and bool(body.get("is_dashing")):
			continue
		body.move_and_collide(move_step)


func _on_body_entered(body: Node2D) -> void:
	if _state != State.ACTIVE:
		return
	if body is CharacterBody2D and not _affected_bodies.has(body):
		_affected_bodies.append(body)
		if body.is_in_group("player") and is_instance_valid(SfxManager):
			SfxManager.play("hazard_whirlpool", -12.0, 0.96, 1.08, 900)


func _on_body_exited(body: Node2D) -> void:
	if body is CharacterBody2D:
		_affected_bodies.erase(body)


func _find_spawn_rect() -> Rect2:
	# Ambil batas arena dari EnemySpawner jika tersedia
	var parent_node := get_parent()
	if parent_node:
		var spawner := parent_node.get_node_or_null("EnemySpawner")
		if spawner and "default_area_rect" in spawner:
			var r: Rect2 = spawner.default_area_rect
			var pad_x: float = minf(pull_radius * 0.85, r.size.x * 0.22)
			var pad_y: float = minf(pull_radius * 0.85, r.size.y * 0.22)
			return Rect2(
				r.position.x + pad_x,
				r.position.y + pad_y,
				maxf(r.size.x - pad_x * 2.0, 100.0),
				maxf(r.size.y - pad_y * 2.0, 100.0)
			)
	return default_spawn_rect


func _pick_random_arena_position() -> Vector2:
	var r := _find_spawn_rect()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var other_whirlpools := get_tree().get_nodes_in_group("whirlpool")
	var best_candidate := Vector2(
		randf_range(r.position.x, r.position.x + r.size.x),
		randf_range(r.position.y, r.position.y + r.size.y)
	)

	for attempt in range(16):
		var candidate := Vector2(
			randf_range(r.position.x, r.position.x + r.size.x),
			randf_range(r.position.y, r.position.y + r.size.y)
		)

		# Jangan muncul tepat di badan player
		if player and is_instance_valid(player):
			if candidate.distance_to(player.global_position) < min_distance_from_player:
				continue

		# Jangan menumpuk dengan pusaran air lain yang sedang aktif / muncul
		var overlaps_other := false
		for other in other_whirlpools:
			if other != self and is_instance_valid(other) and other is Node2D:
				if other.visible and candidate.distance_to(other.global_position) < pull_radius * 1.8:
					overlaps_other = true
					break
		if overlaps_other:
			continue

		return candidate

	return best_candidate


func _draw() -> void:
	var current_r: float = pull_radius * _current_visual_scale
	var a_mult: float = _current_visual_alpha

	if current_r <= 1.5 or a_mult <= 0.01:
		return

	var center: Vector2 = Vector2.ZERO

	# 1. Lingkaran dasar air laut berputar (kontras terlihat di atas lantai)
	draw_circle(center, current_r, Color(0.04, 0.22, 0.45, 0.38 * a_mult))
	draw_circle(center, current_r * 0.7, Color(0.06, 0.35, 0.65, 0.45 * a_mult))
	draw_circle(center, current_r * 0.4, Color(0.08, 0.45, 0.8, 0.55 * a_mult))

	# 2. Border lingkaran luar berdenyut
	var outer_pulse: float = (sin(_time * 3.0) * 0.5 + 0.5) * 3.0 * _current_visual_scale
	draw_arc(center, current_r + outer_pulse, 0.0, TAU, 24, Color(0.3, 0.8, 1.0, 0.65 * a_mult), 2.5, false)

	# 3. Efek gelombang air menyedot ke dalam (Inward Collapsing Ripples)
	for i in range(2):
		var phase: float = fposmod(_time * 0.45 + float(i) * 0.5, 1.0)
		var r: float = (1.0 - phase) * current_r
		var alpha: float = sin(phase * PI) * 0.6 * a_mult
		if r > 16.0 * _current_visual_scale:
			draw_arc(center, r, 0.0, TAU, 18, Color(0.4, 0.9, 1.0, alpha), 2.0, false)

	# 4. Spiral lengan berputar utama (warna cyan-putih terang berbusa)
	_draw_spiral(center, 3, current_r * 0.96, _time * rotation_speed, Color(0.3, 0.88, 1.0, 0.85 * a_mult), 3.4)
	# Spiral lengan sekunder (lebih cepat, di bagian dalam)
	_draw_spiral(center, 3, current_r * 0.68, _time * (rotation_speed * 1.5) + PI * 0.25, Color(0.7, 0.95, 1.0, 0.88 * a_mult), 2.6)

	# 5. Mata pusaran air di tengah (Lubang pusaran yang pekat)
	var core_pulse: float = (sin(_time * 5.0) * 0.5 + 0.5) * 3.0 * _current_visual_scale
	draw_circle(center, (24.0 + core_pulse) * _current_visual_scale, Color(0.02, 0.1, 0.22, 0.85 * a_mult))
	draw_arc(center, (24.0 + core_pulse) * _current_visual_scale, 0.0, TAU, 14, Color(0.8, 1.0, 1.0, 0.8 * a_mult), 2.0, false)
	draw_circle(center, 12.0 * _current_visual_scale, Color(0.01, 0.04, 0.12, 0.98 * a_mult))


func _draw_spiral(center: Vector2, arms: int, max_r: float, base_angle: float, color: Color, width: float) -> void:
	for a in range(arms):
		var arm_angle: float = base_angle + float(a) * (TAU / float(arms))
		var points: PackedVector2Array = PackedVector2Array()
		var steps: int = 12
		points.resize(steps + 1)
		for s in range(steps + 1):
			var t: float = float(s) / float(steps)
			var r: float = t * max_r
			var theta: float = arm_angle + t * 2.5
			points[s] = center + Vector2(cos(theta), sin(theta)) * r
		draw_polyline(points, color, width, false)
