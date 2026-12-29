extends Area2D

# ============================================================
# ELECTRIC HAZARD AREA
# ============================================================
# Area berbahaya bermuatan listrik yang dihasilkan oleh Jellyfish Boss.
# Digunakan untuk:
#  1. Jejak listrik Jellyfish Merah (trail saat bergerak/rush).
#  2. Zona listrik acak Jellyfish Biru (electric strike / storm).
# ============================================================

const MAX_ACTIVE_HAZARDS: int = 10
const REDRAW_INTERVAL: float = 0.05

@export_group("Hazard Settings")
@export var damage: int = 1
@export var duration: float = 3.5
@export var radius: float = 45.0
@export var tick_interval: float = 0.6
@export var telegraph_time: float = 0.0 # Delay sebelum aktif (muncul indikator bahaya)
@export var hazard_color: Color = Color(0.2, 0.8, 1.0, 0.75) # Warna default (biru/listrik)

@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D")

var is_active: bool = false
var _elapsed_time: float = 0.0
var _tick_timer: float = 0.0
var _anim_time: float = 0.0
var _spawn_t: float = 0.0
var _bolt_reseed_timer: float = 0.0
var _redraw_timer: float = 0.0
var _fade_t: float = 1.0
var _circle_shape: CircleShape2D
var _targets_inside: Array[Node2D] = []
var _is_fading: bool = false
var _interior_bolts: Array[PackedVector2Array] = []
var _motes: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("electric_hazard")
	_enforce_hazard_cap()
	collision_layer = 16
	collision_mask = 2 # Hanya mendeteksi Player (layer 2)
	monitoring = true
	monitorable = false

	# Pastikan ada CollisionShape2D dengan CircleShape2D
	if collision_shape == null:
		collision_shape = CollisionShape2D.new()
		collision_shape.name = "CollisionShape2D"
		add_child(collision_shape)

	_circle_shape = CircleShape2D.new()
	_circle_shape.radius = radius
	collision_shape.shape = _circle_shape

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	_init_visual_particles()
	_rebuild_interior_bolts()

	if telegraph_time > 0.0:
		is_active = false
		monitoring = false
	else:
		is_active = true
		monitoring = true


func _enforce_hazard_cap() -> void:
	var active := get_tree().get_nodes_in_group("electric_hazard")
	var live: Array[Node] = []
	for h in active:
		if is_instance_valid(h) and h != self and not bool(h.get("_is_fading")):
			live.append(h)
	var excess := (live.size() + 1) - MAX_ACTIVE_HAZARDS
	for i in range(maxi(0, excess)):
		if i < live.size() and live[i].has_method("_fade_out_and_free"):
			live[i]._fade_out_and_free()


func _init_visual_particles() -> void:
	_motes.clear()
	for i in range(3):
		_motes.append({
			"ang": (TAU * float(i) / 3.0) + randf_range(-0.4, 0.4),
			"dist": randf_range(0.22, 0.80),
			"t": float(i) / 3.0,
			"spd": randf_range(0.55, 0.95),
			"sz": randf_range(2.2, 3.6),
		})


func _rebuild_interior_bolts() -> void:
	_interior_bolts.clear()
	var bolt_count := 2
	for i in range(bolt_count):
		var a0 := randf_range(0.0, TAU)
		var a1 := a0 + randf_range(1.6, 3.6)
		var p_start := Vector2(cos(a0), sin(a0)) * (radius * randf_range(0.70, 0.92))
		var p_end := Vector2(cos(a1), sin(a1)) * (radius * randf_range(0.55, 0.90))
		var delta_vec := p_end - p_start
		var perp := Vector2(-delta_vec.y, delta_vec.x).normalized()
		var pts := PackedVector2Array()
		var segs := 3
		for s in range(segs + 1):
			var frac := float(s) / float(segs)
			var jitter := 0.0 if (s == 0 or s == segs) else randf_range(-radius * 0.22, radius * 0.22)
			pts.append(p_start.lerp(p_end, frac) + perp * jitter)
		_interior_bolts.append(pts)


func setup(
	p_radius: float,
	p_damage: int,
	p_duration: float,
	p_color: Color,
	p_telegraph: float = 0.0
) -> void:
	radius = p_radius
	damage = p_damage
	duration = p_duration
	hazard_color = p_color
	telegraph_time = p_telegraph
	_elapsed_time = 0.0
	if telegraph_time > 0.0:
		is_active = false
		monitoring = false
	else:
		is_active = true
		monitoring = true

	if _circle_shape:
		_circle_shape.radius = radius
	_rebuild_interior_bolts()


func _process(delta: float) -> void:
	_anim_time += delta
	_spawn_t = minf(1.0, _spawn_t + delta * 4.5)
	for m in _motes:
		m["t"] = fmod(float(m["t"]) + delta * float(m["spd"]), 1.0)

	_bolt_reseed_timer += delta
	if _bolt_reseed_timer >= 0.15:
		_bolt_reseed_timer = 0.0
		_rebuild_interior_bolts()

	if _is_fading:
		_fade_t = maxf(0.0, _fade_t - delta * 2.8)

	_redraw_timer += delta
	if _redraw_timer >= REDRAW_INTERVAL:
		_redraw_timer = 0.0
		queue_redraw()

	if telegraph_time > 0.0:
		telegraph_time -= delta
		if telegraph_time <= 0.0:
			_activate_hazard()
		return

	if not is_active or _is_fading:
		return

	_elapsed_time += delta

	# Ticking damage ke target di dalam area
	_tick_timer += delta
	if _tick_timer >= tick_interval:
		_tick_timer = 0.0
		_deal_tick_damage()

	# Cek habis durasi
	if _elapsed_time >= duration:
		_fade_out_and_free()


func _activate_hazard() -> void:
	is_active = true
	monitoring = true
	_spawn_t = 0.0
	_rebuild_interior_bolts()
	# Cek apakah ada player yang sudah berada di dalam area
	for body in get_overlapping_bodies():
		if body.is_in_group("player") and not _targets_inside.has(body):
			_targets_inside.append(body)
	_deal_tick_damage()


func _deal_tick_damage() -> void:
	for body in _targets_inside.duplicate():
		if is_instance_valid(body) and body.has_method("take_damage"):
			if body.get("is_dashing") == true:
				continue
			body.take_damage(damage)
		else:
			_targets_inside.erase(body)


func _on_body_entered(body: Node2D) -> void:
	if not is_active:
		return
	if body.is_in_group("player") and not _targets_inside.has(body):
		_targets_inside.append(body)
		if body.has_method("take_damage") and body.get("is_dashing") != true:
			body.take_damage(damage)


func _on_body_exited(body: Node2D) -> void:
	_targets_inside.erase(body)


func _fade_out_and_free() -> void:
	if _is_fading:
		return
	_is_fading = true
	monitoring = false
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.36)
	tween.tween_callback(queue_free)


func _draw() -> void:
	# Jika masih tahap telegraph (peringatan)
	if telegraph_time > 0.0:
		var warn_pulse: float = 0.45 + 0.35 * sin(_anim_time * 14.0)
		var warn_color := Color(hazard_color.r, hazard_color.g, hazard_color.b, warn_pulse * 0.36)
		draw_circle(Vector2.ZERO, radius, warn_color)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 18, Color(hazard_color.r, hazard_color.g, hazard_color.b, 0.92), 2.8, false)
		var spin_t := _anim_time * 3.6
		for i in range(2):
			var a0 := spin_t + (PI * float(i))
			draw_arc(Vector2.ZERO, radius * 0.82, a0, a0 + 0.9, 6, Color(1.0, 1.0, 1.0, 0.78), 2.0, false)
		return

	# Pop-in surge saat zona baru muncul + shrink halus saat memudar
	var pop_ease := 1.0 - pow(1.0 - _spawn_t, 3.0)
	var cur_r := radius * lerpf(0.42, 1.0, pop_ease) * (0.72 + 0.28 * _fade_t)
	var surge_flash := clampf(1.0 - _spawn_t * 2.5, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(_anim_time * 9.5)

	# 1. Dasar zona listrik kontras tinggi (ringan: 3 lingkaran tanpa overdraw berlapis)
	draw_circle(Vector2.ZERO, cur_r, Color(hazard_color.r * 0.16, hazard_color.g * 0.18, hazard_color.b * 0.24, 0.42))
	draw_circle(Vector2.ZERO, cur_r * 0.86, Color(hazard_color.r, hazard_color.g, hazard_color.b, 0.24 + pulse * 0.10))
	draw_circle(Vector2.ZERO, cur_r * 0.22, Color(1.0, 1.0, 1.0, 0.48 + pulse * 0.22))

	# 2. Cincin Tesla berputar (tanpa antialiased CPU feathering)
	var cw := _anim_time * 2.8
	draw_arc(Vector2.ZERO, cur_r, 0.0, TAU, 18, Color(hazard_color.r, hazard_color.g, hazard_color.b, 0.88), 3.0, false)
	for i in range(2):
		var a_out := cw + (PI * float(i))
		draw_arc(Vector2.ZERO, cur_r * 1.04, a_out, a_out + 0.95, 6, Color(1.0, 1.0, 1.0, 0.76), 2.0, false)

	# 3. Sambaran petir hidup zig-zag di dalam zona (hindari alokasi array saat ukuran stabil)
	var bolt_scale := cur_r / maxf(1.0, radius)
	var needs_scale := absf(bolt_scale - 1.0) > 0.025
	var col_outer := Color(hazard_color.r, hazard_color.g, hazard_color.b, 0.88)
	var col_core := Color(1.0, 1.0, 1.0, 0.94)
	for bolt in _interior_bolts:
		var pts := bolt
		if needs_scale:
			pts = PackedVector2Array()
			pts.resize(bolt.size())
			for j in range(bolt.size()):
				pts[j] = bolt[j] * bolt_scale
		draw_polyline(pts, col_outer, 3.0, false)
		draw_polyline(pts, col_core, 1.2, false)

	# 4. Partikel percikan listrik naik halus di dalam area
	for m in _motes:
		var mt := float(m["t"])
		var ang := float(m["ang"]) + _anim_time * 1.2
		var d := cur_r * float(m["dist"])
		var mp := Vector2(cos(ang) * d, sin(ang) * d - mt * 16.0)
		var ma := sin(mt * PI) * 0.85
		var sz := float(m["sz"]) * (1.0 - mt * 0.35)
		draw_circle(mp, sz, Color(hazard_color.r, hazard_color.g, hazard_color.b, ma))

	# 5. Kilatan aktifasi saat zona baru muncul
	if surge_flash > 0.01:
		draw_arc(Vector2.ZERO, cur_r * (1.0 + 0.45 * (1.0 - surge_flash)), 0.0, TAU, 16, Color(1.0, 1.0, 1.0, 0.82 * surge_flash), 3.6 * surge_flash, false)
