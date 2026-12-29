
extends BaseEnemy

# ============================================================
# JELLYFISH RED - MELEE ATTACKER
# ============================================================

@export_group("Red Jellyfish Settings")
@export var attack_range: float = 85.0
@export var attack_cooldown: float = 1.5

@export_group("Electric Attack Settings")
@export var electric_damage: int = 2


# ============================================================
# ANIMATION NAMES
# ============================================================

const ANIM_WALK: StringName = &"walk"
const ANIM_ATTACK: StringName = &"attack"
const ANIM_HIT: StringName = &"hit"
const ANIM_DEATH: StringName = &"death"


# ============================================================
# NODES
# ============================================================

@onready var jelly_sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var attack_area: Area2D = get_node_or_null("AttackArea")


# ============================================================
# STATES
# ============================================================

var _is_attacking: bool = false
var _is_dying: bool = false
var _hit_lock: bool = false
var _attack_active: bool = false

var _attack_cooldown_timer: float = 0.0
var _attack_token: int = 0
var _hit_token: int = 0
var _anim_time: float = 0.0
var _base_sprite_pos: Vector2 = Vector2.ZERO
var _base_sprite_scale: Vector2 = Vector2(0.76, 0.76)
var _shock_vfx: float = 0.0
var _windup_glow: float = 0.0
var _was_vfx_active: bool = false

# Mencegah satu target terkena damage berkali-kali.
var _damaged_targets: Dictionary = {}


# ============================================================
# READY
# ============================================================

func _ready() -> void:
	super._ready()
	move_sfx_key = "move_jellyfish"
	move_sfx_interval = 0.95
	move_sfx_volume_db = -21.5
	if is_instance_valid(GameState):
		electric_damage = GameState.scale_damage(electric_damage)

	if jelly_sprite == null:
		push_warning("JellyfishRed: AnimatedSprite2D tidak ditemukan!")
		return

	if attack_area == null:
		push_warning("JellyfishRed: AttackArea tidak ditemukan!")
	else:
		if not attack_area.body_entered.is_connected(_on_attack_area_body_entered):
			attack_area.body_entered.connect(_on_attack_area_body_entered)

		attack_area.monitoring = false

	# Hubungkan sinyal animasi selesai.
	if not jelly_sprite.animation_finished.is_connected(_on_animation_finished):
		jelly_sprite.animation_finished.connect(_on_animation_finished)

	_setup_animations()
	_base_sprite_pos = jelly_sprite.position
	_base_sprite_scale = jelly_sprite.scale
	_anim_time = randf_range(0.0, TAU)
	_play(ANIM_WALK)


func _setup_animations() -> void:
	if jelly_sprite == null or jelly_sprite.sprite_frames == null:
		return

	if _has_anim(ANIM_WALK):
		jelly_sprite.sprite_frames.set_animation_loop(ANIM_WALK, true)

	for anim_name in [ANIM_ATTACK, ANIM_HIT, ANIM_DEATH]:
		if _has_anim(anim_name):
			jelly_sprite.sprite_frames.set_animation_loop(anim_name, false)


# ============================================================
# PHYSICS
# ============================================================

func _physics_process(delta: float) -> void:
	if _is_dying:
		return

	super._physics_process(delta)

	if jelly_sprite == null:
		return

	_anim_time += delta

	if not is_aggro:
		if not _hit_lock and not _is_attacking:
			_play(ANIM_WALK)
		_update_procedural_anim(delta)
		_sync_vfx_redraw()
		return

	_attack_cooldown_timer = maxf(_attack_cooldown_timer - delta, 0.0)

	if _attack_active and not _hit_lock:
		_check_electric_attack_hit()

	if _hit_lock or _is_attacking:
		_update_procedural_anim(delta)
		_sync_vfx_redraw()
		return

	if _can_attack():
		_start_attack()
		_update_procedural_anim(delta)
		_sync_vfx_redraw()
		return

	_update_animation()
	_update_procedural_anim(delta)
	_sync_vfx_redraw()


func _sync_vfx_redraw() -> void:
	var active := _windup_glow > 0.02 or _shock_vfx > 0.02
	if active or _was_vfx_active:
		_was_vfx_active = active
		queue_redraw()


# ============================================================
# MOVEMENT
# ============================================================

func _move_behavior(_delta: float) -> void:
	if _is_dying or _is_attacking:
		velocity = Vector2.ZERO
		return
	if _hit_lock:
		velocity = knockback
		return

	if player == null or not is_instance_valid(player):
		velocity = Vector2.ZERO
		return

	var direction: Vector2 = global_position.direction_to(player.global_position)

	# Jellyfish merah mengejar player secara langsung.
	velocity = direction * get_effective_speed() + knockback


# ============================================================
# ATTACK
# ============================================================

func _can_attack() -> bool:
	if not is_aggro or _is_dying or _is_attacking or _hit_lock or _grace_active:
		return false

	if _attack_cooldown_timer > 0.0:
		return false

	if player == null or not is_instance_valid(player):
		return false

	if hit_area != null:
		for body in hit_area.get_overlapping_bodies():
			if body.is_in_group("player"):
				return true

	var distance: float = global_position.distance_to(player.global_position)

	return distance <= attack_range


func _start_attack() -> void:
	if not _has_anim(ANIM_ATTACK):
		return

	if attack_area == null:
		push_warning("JellyfishRed: AttackArea belum tersedia!")
		return

	_is_attacking = true
	_attack_active = false
	_attack_token += 1
	var token := _attack_token

	_attack_cooldown_timer = attack_cooldown

	_damaged_targets.clear()
	velocity = Vector2.ZERO
	attack_area.monitoring = false

	# Windup telegraph singkat sebelum sengatan listrik aktif (agar tidak instant frame-0)
	await get_tree().create_timer(0.30, false).timeout
	if not is_instance_valid(self) or _is_dying or token != _attack_token or not _is_attacking:
		return

	_attack_active = true
	if jelly_sprite != null:
		jelly_sprite.self_modulate = Color.WHITE

	# Aktifkan area serangan.
	attack_area.monitoring = true

	# Mulai attack dari frame pertama.
	jelly_sprite.stop()
	jelly_sprite.play(ANIM_ATTACK)
	jelly_sprite.frame = 0
	if is_instance_valid(SfxManager):
		SfxManager.play("jellyfish_red_shock", -11.5, 0.94, 1.08, 120)

	# Cek langsung jika player sudah berada di dalam jangkauan
	_check_electric_attack_hit()

	# Failsafe timer agar tidak pernah macet di state attacking
	await get_tree().create_timer(_get_anim_duration(ANIM_ATTACK) + 0.15, false).timeout
	if is_instance_valid(self) and not _is_dying and token == _attack_token and _is_attacking:
		_finish_attack()


func _finish_attack() -> void:
	_attack_active = false
	_is_attacking = false
	_windup_glow = 0.0
	if attack_area != null:
		attack_area.set_deferred("monitoring", false)
	if jelly_sprite != null:
		jelly_sprite.self_modulate = Color.WHITE
	if jelly_sprite != null and not _is_dying and not _hit_lock:
		jelly_sprite.stop()
		jelly_sprite.play(ANIM_WALK)
		jelly_sprite.frame = 0


# ============================================================
# ANIMATION FINISHED
# ============================================================

func _on_animation_finished() -> void:
	if jelly_sprite == null:
		return

	match jelly_sprite.animation:

		# ----------------------------------------------------
		# ATTACK FINISHED
		# ----------------------------------------------------
		ANIM_ATTACK:
			if _is_dying or not _is_attacking:
				return

			_finish_attack()


		# ----------------------------------------------------
		# HIT FINISHED
		# ----------------------------------------------------
		ANIM_HIT:
			if _is_dying or not _hit_lock:
				return

			_hit_lock = false

			# Kembali ke walk.
			jelly_sprite.stop()
			jelly_sprite.play(ANIM_WALK)
			jelly_sprite.frame = 0


		# ----------------------------------------------------
		# DEATH FINISHED
		# ----------------------------------------------------
		ANIM_DEATH:
			if not _is_dying:
				return

			# Animasi death selesai.
			# Hapus enemy melalui BaseEnemy.
			super.die()


# ============================================================
# ELECTRIC DAMAGE
# ============================================================

func _on_attack_area_body_entered(body: Node2D) -> void:
	_try_damage_electric_target(body)


func _check_electric_attack_hit() -> void:
	if not _attack_active or _is_dying or _grace_active:
		return
	if attack_area != null and attack_area.monitoring:
		for body in attack_area.get_overlapping_bodies():
			_try_damage_electric_target(body)
	if hit_area != null:
		for body in hit_area.get_overlapping_bodies():
			_try_damage_electric_target(body)


func _try_damage_electric_target(body: Node2D) -> void:
	if not _attack_active or _is_dying or _grace_active or body == null:
		return

	if not body.is_in_group("player"):
		return

	var target_id: int = body.get_instance_id()

	if _damaged_targets.has(target_id):
		return

	_damaged_targets[target_id] = true

	if body.has_method("take_damage"):
		body.take_damage(electric_damage)


func _get_anim_duration(anim_name: StringName) -> float:
	if not _has_anim(anim_name):
		return 0.5
	var frames := jelly_sprite.sprite_frames
	var fps := frames.get_animation_speed(anim_name)
	if fps <= 0.0:
		return 0.5
	return maxf(float(frames.get_frame_count(anim_name)) / fps, 0.15)


# ============================================================
# ANIMATION
# ============================================================

func _update_animation() -> void:
	if _is_dying or _hit_lock or _is_attacking:
		return

	_play(ANIM_WALK)


func _play(anim_name: StringName) -> void:
	if jelly_sprite == null:
		return

	if not _has_anim(anim_name):
		return

	if jelly_sprite.animation != anim_name:
		jelly_sprite.play(anim_name)


func _has_anim(anim_name: StringName) -> bool:
	return (
		jelly_sprite != null
		and jelly_sprite.sprite_frames != null
		and jelly_sprite.sprite_frames.has_animation(anim_name)
	)


# ============================================================
# HIT
# ============================================================

func take_damage(amount: int) -> void:
	if _is_dying:
		return

	# Proses damage melalui BaseEnemy.
	super.take_damage(amount)

	# Jika damage menyebabkan kematian,
	# jangan memainkan animasi hit.
	if _is_dying or jelly_sprite == null:
		return

	_play_hit()


func _play_hit() -> void:
	if _is_dying or _is_attacking or not _has_anim(ANIM_HIT):
		return

	if not consume_hit_stun():
		return

	_hit_token += 1
	var token := _hit_token
	_hit_lock = true
	velocity = knockback

	# Mulai hit dari frame pertama.
	jelly_sprite.stop()
	jelly_sprite.play(ANIM_HIT)
	jelly_sprite.frame = 0

	# Stun singkat saja agar tidak diam lama saat terkena tembakan beruntun
	await get_tree().create_timer(minf(hit_stun_duration, _get_anim_duration(ANIM_HIT)), false).timeout
	if is_instance_valid(self) and not _is_dying and token == _hit_token and _hit_lock:
		_hit_lock = false
		_play(ANIM_WALK)


# ============================================================
# DEATH
# ============================================================

func die() -> void:
	if _is_dying:
		return

	_is_dying = true
	_attack_token += 1
	_hit_token += 1

	_is_attacking = false
	_attack_active = false
	_hit_lock = false
	_windup_glow = 0.0
	if jelly_sprite != null:
		jelly_sprite.self_modulate = Color.WHITE

	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	speed = 0.0

	# Matikan semua collision.
	_disable_collisions()

	# Mainkan animasi death.
	if _has_anim(ANIM_DEATH):
		jelly_sprite.position = _base_sprite_pos
		jelly_sprite.scale = _base_sprite_scale
		jelly_sprite.rotation = 0.0
		jelly_sprite.stop()
		jelly_sprite.play(ANIM_DEATH)
		jelly_sprite.frame = 0
		# Failsafe agar enemy pasti terhapus meski sinyal animasi terlewat
		await get_tree().create_timer(_get_anim_duration(ANIM_DEATH) + 0.25, false).timeout
		if is_instance_valid(self) and not is_queued_for_deletion():
			super.die()
	else:
		# Jika animasi death tidak tersedia,
		# langsung hapus enemy.
		super.die()


# ============================================================
# COLLISION
# ============================================================

func _update_procedural_anim(delta: float) -> void:
	if jelly_sprite == null or _is_dying:
		return

	var moving := velocity.length() > 15.0
	var bob_speed := 3.2 if moving else 2.1
	var pulse := sin(_anim_time * bob_speed)
	var target_pos := _base_sprite_pos + Vector2(0.0, pulse * (8.5 if moving else 5.5))
	var target_scale := Vector2(
		_base_sprite_scale.x * (1.0 + pulse * 0.05),
		_base_sprite_scale.y * (1.0 - pulse * 0.045)
	)
	var target_rot := clampf(velocity.x / 240.0, -0.22, 0.22)

	if _is_attacking and not _attack_active:
		_windup_glow = move_toward(_windup_glow, 1.0, delta * 9.0)
		_shock_vfx = move_toward(_shock_vfx, 0.0, delta * 5.0)
		var charge_pulse := 0.5 + 0.5 * sin(_anim_time * 32.0)
		target_scale = Vector2(
			_base_sprite_scale.x * (0.94 + charge_pulse * 0.08),
			_base_sprite_scale.y * (1.08 - charge_pulse * 0.06)
		)
		jelly_sprite.self_modulate = Color(1.0 + 0.45 * charge_pulse, 0.72 + 0.18 * charge_pulse, 0.86 + 0.14 * charge_pulse, 1.0)
	elif _attack_active:
		_windup_glow = move_toward(_windup_glow, 0.0, delta * 10.0)
		_shock_vfx = move_toward(_shock_vfx, 1.0, delta * 8.0)
		var buzz := sin(_anim_time * 28.0)
		target_scale = Vector2(_base_sprite_scale.x * (1.14 + buzz * 0.06), _base_sprite_scale.y * (0.92 - buzz * 0.05))
		target_pos += Vector2(cos(_anim_time * 36.0) * 3.0, sin(_anim_time * 32.0) * 3.0)
		jelly_sprite.self_modulate = Color.WHITE
	else:
		_windup_glow = move_toward(_windup_glow, 0.0, delta * 8.0)
		_shock_vfx = move_toward(_shock_vfx, 0.0, delta * 5.0)
		jelly_sprite.self_modulate = Color.WHITE

	jelly_sprite.position = jelly_sprite.position.lerp(target_pos, clampf(delta * 9.0, 0.0, 1.0))
	jelly_sprite.scale = jelly_sprite.scale.lerp(target_scale, clampf(delta * 9.0, 0.0, 1.0))
	jelly_sprite.rotation = lerpf(jelly_sprite.rotation, target_rot, clampf(delta * 7.0, 0.0, 1.0))


func _draw() -> void:
	if _is_dying:
		return

	# Bayangan melayang halus di dasar air
	var hover_t := clampf((jelly_sprite.position.y - _base_sprite_pos.y) / 13.0, -1.0, 1.0) if jelly_sprite else 0.0
	var sh_scale := 1.0 + hover_t * 0.14
	draw_set_transform(Vector2(0.0, 118.0), 0.0, Vector2(sh_scale, 0.28 * sh_scale))
	draw_circle(Vector2.ZERO, 66.0, Color(0.06, 0.02, 0.08, 0.34))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Telegraph peringatan singkat sebelum sengatan listrik aktif
	if _windup_glow > 0.02:
		var wp := 0.5 + 0.5 * sin(_anim_time * 32.0)
		var tele_r := lerpf(60.0, 165.0, _windup_glow)
		draw_circle(Vector2.ZERO, tele_r, Color(1.0, 0.25, 0.45, (0.08 + wp * 0.06) * _windup_glow))
		draw_arc(Vector2.ZERO, 165.0, 0.0, TAU, 24, Color(1.0, 0.48, 0.72, (0.45 + wp * 0.35) * _windup_glow), 3.0, false)

	# Gelombang sengatan listrik merah-ungu 360° sesuai radius AttackArea (165px lokal)
	if _shock_vfx > 0.02:
		var pulse := 0.5 + 0.5 * sin(_anim_time * 26.0)
		var ring_r := lerpf(95.0, 165.0, _shock_vfx)
		draw_circle(Vector2.ZERO, ring_r, Color(1.0, 0.22, 0.45, 0.16 * _shock_vfx))
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 24, Color(1.0, 0.45, 0.72, (0.65 + pulse * 0.3) * _shock_vfx), 6.0, false)
		draw_arc(Vector2.ZERO, ring_r * 0.78, 0.0, TAU, 20, Color(1.0, 0.88, 0.96, 0.75 * _shock_vfx), 3.0, false)
		for i in range(8):
			var a := (TAU * float(i) / 8.0) + _anim_time * 4.5
			var p0 := Vector2(cos(a), sin(a)) * (ring_r * 0.55)
			var pm := Vector2(cos(a + 0.16), sin(a + 0.16)) * (ring_r * 0.80)
			var p1 := Vector2(cos(a - 0.08), sin(a - 0.08)) * ring_r
			draw_polyline(PackedVector2Array([p0, pm, p1]), Color(1.0, 0.82, 0.95, 0.88 * _shock_vfx), 3.5, false)


func _disable_collisions() -> void:

	# CollisionShape2D utama.
	for child in get_children():
		if child is CollisionShape2D:
			child.set_deferred("disabled", true)

	# HitArea dari BaseEnemy.
	if hit_area != null and hit_area is Area2D:
		hit_area.set_deferred("monitoring", false)

		for child in hit_area.get_children():
			if child is CollisionShape2D:
				child.set_deferred("disabled", true)

	# AttackArea.
	if attack_area != null:
		attack_area.set_deferred("monitoring", false)

		for child in attack_area.get_children():
			if child is CollisionShape2D:
				child.set_deferred("disabled", true)
