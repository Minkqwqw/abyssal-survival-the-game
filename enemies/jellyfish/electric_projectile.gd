extends Area2D

# ============================================================
# ELECTRIC PROJECTILE (Bioluminescent Plasma Orb)
# ============================================================

@export_group("Projectile Settings")
@export var speed: float = 360.0
@export var damage: int = 1
@export var lifetime: float = 4.0

@onready var anim: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")

var direction: Vector2 = Vector2.ZERO
var _destroyed: bool = false
var _impacting: bool = false
var _age: float = 0.0
var _tint_color: Color = Color(0.32, 0.90, 1.0, 1.0)
var _base_sprite_scale: Vector2 = Vector2(0.76, 0.76)
var _trail_points: Array[Vector2] = []
var _trail_timer: float = 0.0
var _redraw_timer: float = 0.0
var _checked_initial_overlap: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if anim:
		_base_sprite_scale = anim.scale
		if anim.sprite_frames and anim.sprite_frames.has_animation(&"orb"):
			anim.play(&"orb")
	_trail_points.append(global_position)


# ============================================================
# SETUP
# ============================================================

func setup(
	shoot_direction: Vector2,
	projectile_damage: int,
	custom_speed: float = -1.0,
	tint: Color = Color.WHITE
) -> void:
	if shoot_direction.length_squared() > 0.0001:
		direction = shoot_direction.normalized()
		global_rotation = direction.angle()
	damage = maxi(1, projectile_damage)
	if custom_speed > 0.0:
		speed = custom_speed
	if tint != Color.WHITE:
		_tint_color = tint
		if anim:
			anim.modulate = tint


# ============================================================
# MOVEMENT & ANIMATION
# ============================================================

func _physics_process(delta: float) -> void:
	if _destroyed or _impacting:
		return

	_age += delta
	if _age >= lifetime:
		_trigger_impact()
		return

	if direction != Vector2.ZERO:
		global_position += direction * speed * delta

	# Cek overlap awal sekali agar tembakan jarak tempel tidak pernah terlewat
	if not _checked_initial_overlap:
		_checked_initial_overlap = true
		for body in get_overlapping_bodies():
			if _impacting or _destroyed:
				return
			_handle_body_hit(body)

	# Animasi denyut energi 60 FPS pada bola plasma
	if anim:
		var pulse := sin(_age * 22.0) * 0.07
		anim.scale = Vector2(_base_sprite_scale.x * (1.0 + pulse), _base_sprite_scale.y * (1.0 - pulse * 0.8))

	# Rekam jejak listrik untuk ekor plasma (dibatasi agar hemat CPU saat proyektil banyak)
	_trail_timer += delta
	if _trail_timer >= 0.04:
		_trail_timer = 0.0
		_trail_points.push_front(global_position)
		if _trail_points.size() > 4:
			_trail_points.pop_back()

	_redraw_timer += delta
	if _redraw_timer >= 0.033:
		_redraw_timer = 0.0
		queue_redraw()


# ============================================================
# COLLISION
# ============================================================

func _on_body_entered(body: Node2D) -> void:
	_handle_body_hit(body)


func _handle_body_hit(body: Node2D) -> void:
	if _destroyed or _impacting or body == null:
		return

	# Jangan mengenai sesama musuh.
	if body.is_in_group("enemy"):
		return

	# Player terkena proyektil (hargai i-frames saat Dash agar bisa menembus proyektil dengan bersih).
	if body.is_in_group("player"):
		if "is_dashing" in body and bool(body.get("is_dashing")):
			if is_instance_valid(AchievementManager):
				AchievementManager.on_dash_dodge()
			return
		if body.has_method("take_damage"):
			body.take_damage(damage)
		_trigger_impact()
		return

	# Beri grace sangat singkat (0.05s) terhadap dinding agar ubur-ubur dekat tembok tetap bisa menembak keluar
	if _age < 0.05:
		return

	# Proyektil mengenai tembok atau penghalang padat.
	_trigger_impact()


# ============================================================
# IMPACT ANIMATION & DESTROY
# ============================================================

func _trigger_impact() -> void:
	if _destroyed or _impacting:
		return
	_impacting = true
	_trail_points.clear()
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	queue_redraw()

	if anim and anim.sprite_frames and anim.sprite_frames.has_animation(&"impact"):
		anim.position = Vector2.ZERO
		anim.scale = _base_sprite_scale * 1.18
		anim.play(&"impact")
		await get_tree().create_timer(0.24, false).timeout
		if not is_instance_valid(self):
			return

	_destroy()


func _destroy() -> void:
	if _destroyed:
		return
	_destroyed = true
	queue_free()


func _draw() -> void:
	if _impacting or _destroyed:
		return

	# Aura glow lembut di pusat bola plasma
	var pulse := 0.5 + 0.5 * sin(_age * 24.0)
	draw_circle(Vector2.ZERO, 30.0 + pulse * 6.0, Color(_tint_color.r, _tint_color.g, _tint_color.b, 0.22))

	# Jejak listrik tipis mengikuti lintasan terbang orb (tanpa AA overhead)
	if _trail_points.size() >= 2:
		for i in range(_trail_points.size() - 1):
			var p0 := to_local(_trail_points[i])
			var p1 := to_local(_trail_points[i + 1])
			var frac := 1.0 - float(i) / float(_trail_points.size())
			draw_line(p0, p1, Color(_tint_color.r, _tint_color.g, _tint_color.b, 0.65 * frac), 8.0 * frac, false)
