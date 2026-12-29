class_name AcidPool
extends Area2D

@export var pool_radius: float = 120.0
@export var puddle_scale: Vector2 = Vector2(1.28, 0.86)
@export var puddle_seed: int = 11
@export var contour_points: int = 36
@export var damage_per_tick: int = 1
@export var enemy_damage_per_tick: int = 8
@export_range(0.25, 1.0, 0.05) var enemy_slow_multiplier: float = 0.55
@export var tick_interval: float = 1.0

var _targets_inside: Array[Node2D] = []
var _target_timers: Dictionary = {} # target -> float timer
var _time: float = 0.0
var _hazard_disabled: bool = false
var _base_polygon: PackedVector2Array = PackedVector2Array()
var _droplets: Array[Dictionary] = []
var _bubbles: Array[Dictionary] = []

@onready var collision_polygon: CollisionPolygon2D = get_node_or_null("CollisionPolygon2D")
@onready var toxic_vapor: CPUParticles2D = get_node_or_null("ToxicVapor")


func _ready() -> void:
	add_to_group("stage_hazard")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	_rebuild_puddle_geometry()


func _rebuild_puddle_geometry() -> void:
	_base_polygon = _build_puddle_polygon(1.0, 0.0)
	if collision_polygon:
		collision_polygon.polygon = _base_polygon

	if toxic_vapor:
		toxic_vapor.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		toxic_vapor.emission_rect_extents = Vector2(
			pool_radius * puddle_scale.x * 0.72,
			pool_radius * puddle_scale.y * 0.68
		)

	# Generate small satellite splash droplets around the puddle for an organic spilled look
	_droplets.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = puddle_seed * 97 + 13
	for i in range(4):
		var angle := rng.randf_range(0.0, TAU)
		var base_r := _sample_puddle_radius(angle)
		var dist := base_r + rng.randf_range(12.0, 26.0)
		var pos := Vector2(cos(angle) * dist * puddle_scale.x, sin(angle) * dist * puddle_scale.y)
		var rx := rng.randf_range(8.0, 16.0)
		var ry := rng.randf_range(5.0, 11.0)
		var rot := rng.randf_range(0.0, TAU)
		_droplets.append({"pos": pos, "rx": rx, "ry": ry, "rot": rot})

	# Generate animated boiling bubble anchors inside the puddle
	_bubbles.clear()
	for i in range(8):
		var angle := (float(i) / 8.0) * TAU + rng.randf_range(-0.25, 0.25)
		var r_frac := rng.randf_range(0.18, 0.68)
		var r := _sample_puddle_radius(angle) * r_frac
		var pos := Vector2(cos(angle) * r * puddle_scale.x, sin(angle) * r * puddle_scale.y)
		_bubbles.append({
			"pos": pos,
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(2.2, 4.2),
			"size": rng.randf_range(3.5, 7.0),
		})


func _sample_puddle_radius(angle: float) -> float:
	var s := float(puddle_seed)
	var lobe_a := sin(angle * 2.0 + s * 0.73) * 0.16
	var lobe_b := sin(angle * 3.0 - s * 1.19) * 0.12
	var lobe_c := cos(angle * 4.0 + s * 2.07) * 0.06
	var lobe_d := sin(angle * 5.0 + s * 0.41) * 0.045
	return pool_radius * clampf(1.0 + lobe_a + lobe_b + lobe_c + lobe_d, 0.68, 1.32)


func _build_puddle_polygon(radius_mult: float, ripple_amp: float, offset: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var count := maxi(16, contour_points)
	pts.resize(count)
	for i in range(count):
		var angle := (float(i) / float(count)) * TAU
		var r := _sample_puddle_radius(angle) * radius_mult
		if ripple_amp > 0.0:
			r += sin(angle * 3.0 + _time * 2.4 + float(puddle_seed)) * ripple_amp
			r += cos(angle * 2.0 - _time * 1.7) * (ripple_amp * 0.5)
		pts[i] = offset + Vector2(cos(angle) * r * puddle_scale.x, sin(angle) * r * puddle_scale.y)
	return pts


func deactivate() -> void:
	_hazard_disabled = true
	var pool_id := get_instance_id()
	for body in _targets_inside:
		if is_instance_valid(body) and body.has_method("clear_hazard_slow"):
			body.clear_hazard_slow(pool_id)
	_targets_inside.clear()
	_target_timers.clear()
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	if toxic_vapor:
		toxic_vapor.emitting = false
	visible = false


func set_hazard_enabled(enabled: bool) -> void:
	if not enabled:
		deactivate()


func _process(delta: float) -> void:
	if _hazard_disabled:
		return
	_time += delta
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _hazard_disabled or _targets_inside.is_empty():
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
		if not is_instance_valid(body) or _is_immune_to_acid(body):
			continue

		var eff_interval := tick_interval
		if body.is_in_group("player") and is_instance_valid(GameState) and GameState.has_method("get_hazard_tick_interval_multiplier"):
			eff_interval *= GameState.get_hazard_tick_interval_multiplier()

		var timer: float = float(_target_timers.get(body, 0.0)) + delta
		if timer >= eff_interval:
			if body.is_in_group("player") and (body.get("_damage_immune") == true or body.get("is_dashing") == true):
				timer = eff_interval
			else:
				timer = 0.0
				_apply_acid_damage(body)

		_target_timers[body] = timer


func _exit_tree() -> void:
	var pool_id := get_instance_id()
	for body in _targets_inside:
		if is_instance_valid(body) and body.has_method("clear_hazard_slow"):
			body.clear_hazard_slow(pool_id)
	_targets_inside.clear()
	_target_timers.clear()


func _is_immune_to_acid(body: Node2D) -> bool:
	# Walking Shark & Boss Walking Shark kebal terhadap cairan asam
	return body is WalkingShark or body is WalkingSharkBoss


func _apply_acid_damage(body: Node2D) -> void:
	if body == null or not is_instance_valid(body):
		return

	# Musuh (selain Shark) menerima damage asam tanpa efek hit-stun / animasi hit / knockback
	if body.is_in_group("enemy"):
		if ("_is_dying" in body and bool(body.get("_is_dying"))) or ("_is_dead" in body and bool(body.get("_is_dead"))):
			return
		if "current_health" in body and int(body.get("current_health")) <= 0:
			return
		var dmg := maxi(1, enemy_damage_per_tick)
		DamageNumber.spawn_damage(body, dmg, "acid")
		if is_instance_valid(SfxManager):
			SfxManager.play("hazard_acid_sizzle", -16.5, 0.90, 1.12, 260)
		if body.has_method("take_hazard_damage"):
			body.take_hazard_damage(dmg)
		elif body.has_method("take_damage"):
			var prev_kb: Vector2 = body.knockback if ("knockback" in body) else Vector2.ZERO
			body.take_damage(dmg)
			if is_instance_valid(body) and ("knockback" in body):
				body.knockback = prev_kb
		return

	if body.has_method("take_damage"):
		var hp_before: int = int(body.get("health")) if (body.is_in_group("player") and "health" in body) else -1
		if is_instance_valid(SfxManager):
			SfxManager.play("hazard_acid_sizzle", -11.5, 0.94, 1.08, 220)
		body.take_damage(damage_per_tick)
		if hp_before >= 0 and is_instance_valid(body) and int(body.get("health")) < hp_before and is_instance_valid(AchievementManager):
			AchievementManager.on_acid_damaged()


func _on_body_entered(body: Node2D) -> void:
	if _hazard_disabled or _is_immune_to_acid(body):
		return
	# Berpengaruh ke player maupun musuh yang punya take_damage
	if body.has_method("take_damage") and not _targets_inside.has(body):
		_targets_inside.append(body)
		# Beri damage pertama setelah jeda singkat (0.35s, atau 0.55s jika memakai Hazmat Coating)
		var eff_interval := tick_interval
		var entry_grace := 0.35
		if body.is_in_group("player") and is_instance_valid(GameState) and GameState.is_gear_equipped("hazmat_coating"):
			eff_interval *= GameState.get_hazard_tick_interval_multiplier()
			entry_grace = 0.55
		_target_timers[body] = maxf(0.0, eff_interval - entry_grace)
		# Terapkan efek slow ke musuh selama berada di kolam asam (tanpa stun/knockback)
		if body.is_in_group("enemy") and body.has_method("set_hazard_slow"):
			body.set_hazard_slow(get_instance_id(), enemy_slow_multiplier)


func _on_body_exited(body: Node2D) -> void:
	_targets_inside.erase(body)
	_target_timers.erase(body)
	if is_instance_valid(body) and body.has_method("clear_hazard_slow"):
		body.clear_hazard_slow(get_instance_id())


func _draw() -> void:
	# 1. Tepi basah gelap di luar genangan
	var wet_rim := _build_puddle_polygon(1.06, 1.8)
	draw_colored_polygon(wet_rim, Color(0.05, 0.28, 0.08, 0.42))

	# 2. Genangan asam utama
	var outer_poly := _build_puddle_polygon(1.0, 2.4)
	draw_colored_polygon(outer_poly, Color(0.11, 0.64, 0.16, 0.62))

	# 3. Inti cairan asam lebih terang di bagian dalam
	var mid_poly := _build_puddle_polygon(0.76, 1.8, Vector2(-4.0, -3.0))
	draw_colored_polygon(mid_poly, Color(0.22, 0.84, 0.24, 0.68))

	# 4. Kilau permukaan cairan asam (highlight genangan)
	var sheen_poly := _build_puddle_polygon(0.42, 1.2, Vector2(-pool_radius * 0.22, -pool_radius * 0.14))
	draw_colored_polygon(sheen_poly, Color(0.55, 1.0, 0.38, 0.32))

	# 5. Garis tepi genangan bercahaya
	var outline := outer_poly.duplicate()
	if outline.size() > 0:
		outline.append(outline[0])
		draw_polyline(outline, Color(0.42, 1.0, 0.34, 0.88), 3.0, true)

	# 6. Tetesan kecil / cipratan di sekitar genangan
	for d in _droplets:
		var d_pos: Vector2 = d["pos"]
		var rx: float = d["rx"]
		var ry: float = d["ry"]
		var rot: float = d["rot"]
		var drop_pts := PackedVector2Array()
		for k in range(12):
			var a := (float(k) / 12.0) * TAU
			var local_pt := Vector2(cos(a) * rx, sin(a) * ry).rotated(rot)
			drop_pts.append(d_pos + local_pt)
		draw_colored_polygon(drop_pts, Color(0.18, 0.78, 0.22, 0.62))
		drop_pts.append(drop_pts[0])
		draw_polyline(drop_pts, Color(0.45, 1.0, 0.36, 0.8), 1.5, true)

	# 7. Gelembung mendidih di permukaan genangan
	for b in _bubbles:
		var b_pos: Vector2 = b["pos"]
		var phase: float = b["phase"]
		var speed: float = b["speed"]
		var max_sz: float = b["size"]
		var cycle := sin(_time * speed + phase)
		if cycle > -0.2:
			var cur_sz := max_sz * ((cycle + 0.2) / 1.2)
			var wobble := Vector2(cos(_time * 1.8 + phase), sin(_time * 2.1 + phase)) * 4.0
			draw_circle(b_pos + wobble, cur_sz, Color(0.62, 1.0, 0.42, 0.72))
			draw_arc(b_pos + wobble, cur_sz, 0.0, TAU, 12, Color(0.85, 1.0, 0.65, 0.85), 1.2)
