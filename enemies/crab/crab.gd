
extends BaseEnemy

@export_group("Crab Attack")
@export var attack_range: float = 92.0
@export var attack_cooldown: float = 1.2
@export var face_deadzone: float = 6.0

# Nama animasi
const ANIM_IDLE := "idle"
const ANIM_LEFT := "left"
const ANIM_RIGHT := "right"
const ANIM_ATTACK_LEFT := "attack_left"
const ANIM_ATTACK_RIGHT := "attack_right"
const ANIM_HIT := "hit"
const ANIM_DEAD := "dead"

var crab_sprite: AnimatedSprite2D
@onready var attack_area_left: Area2D = get_node_or_null("AttackAreaLeft")
@onready var attack_area_right: Area2D = get_node_or_null("AttackAreaRight")

var _face_left: bool = false
var _is_attacking: bool = false
var _is_dying: bool = false
var _hit_lock: bool = false
var _attack_hit_dealt: bool = false
var _anim_time: float = 0.0
var _base_sprite_pos: Vector2 = Vector2(0.0, -14.0)
var _base_sprite_scale: Vector2 = Vector2(0.72, 0.72)
var _slash_vfx_timer: float = 0.0
var _slash_vfx_left: bool = false

var _attack_cd: float = 0.0

# Token untuk mencegah timer animasi lama mengganggu animasi baru.
var _hit_token: int = 0
var _attack_token: int = 0


# =========================================================
# READY
# =========================================================

func _ready() -> void:
	super._ready()
	move_sfx_key = "move_crab"
	move_sfx_interval = 0.78
	move_sfx_volume_db = -24.0

	if attack_area_left:
		attack_area_left.monitoring = false
	if attack_area_right:
		attack_area_right.monitoring = false

	crab_sprite = _find_animated_sprite()

	if crab_sprite == null:
		push_warning("Crab: AnimatedSprite2D tidak ditemukan!")
		return

	_base_sprite_pos = crab_sprite.position
	_base_sprite_scale = crab_sprite.scale

	# Animasi sekali jalan tidak boleh looping.
	var frames := crab_sprite.sprite_frames

	if frames:
		for anim_name in [ANIM_IDLE, ANIM_LEFT, ANIM_RIGHT]:
			if frames.has_animation(anim_name):
				frames.set_animation_loop(anim_name, true)

		for anim_name in [
			ANIM_ATTACK_LEFT,
			ANIM_ATTACK_RIGHT,
			ANIM_HIT,
			ANIM_DEAD
		]:
			if frames.has_animation(anim_name):
				frames.set_animation_loop(anim_name, false)

# =========================================================
# PHYSICS PROCESS
# =========================================================

func _physics_process(delta: float) -> void:
	if _is_dying:
		return

	# Movement, knockback, dan contact damage dari BaseEnemy.
	super._physics_process(delta)

	if crab_sprite == null:
		return

	_anim_time += delta
	var had_slash := _slash_vfx_timer > 0.0
	if _slash_vfx_timer > 0.0:
		_slash_vfx_timer = maxf(_slash_vfx_timer - delta, 0.0)
	if had_slash:
		queue_redraw()

	if not is_aggro:
		if not _hit_lock and not _is_attacking:
			_play(ANIM_IDLE)
		_update_procedural_anim(delta)
		return

	_attack_cd = maxf(_attack_cd - delta, 0.0)

	_update_facing()

	# Prioritas animasi: mati > hit > attack > movement.
	if _hit_lock or _is_attacking:
		_update_procedural_anim(delta)
		return

	if _can_attack():
		_start_attack()
		_update_procedural_anim(delta)
		return

	_update_animation()
	_update_procedural_anim(delta)


# =========================================================
# MOVEMENT
# =========================================================

func _move_behavior(_delta: float) -> void:
	# Berhenti saat menyerang, terkena hit, mati, atau belum aggro.
	if _is_dying or _hit_lock or _is_attacking or not is_aggro:
		velocity = knockback
		return

	if player == null or not is_instance_valid(player):
		velocity = knockback
		return

	# Bergerak menuju player tanpa memutar node Crab.
	var direction := global_position.direction_to(
		player.global_position
	)

	velocity = direction * get_effective_speed() + knockback


# =========================================================
# FACING
# =========================================================

func _update_facing() -> void:
	if player == null or not is_instance_valid(player):
		return

	var difference := player.global_position.x - global_position.x

	if absf(difference) <= face_deadzone:
		return

	_face_left = difference < 0.0


# =========================================================
# MOVEMENT ANIMATION
# =========================================================

func _update_animation() -> void:
	if _is_dying or _hit_lock or _is_attacking:
		return

	if velocity.length() < 10.0:
		_play(ANIM_IDLE)
	elif _face_left:
		_play(ANIM_LEFT)
	else:
		_play(ANIM_RIGHT)


# =========================================================
# ATTACK
# =========================================================

func _can_attack() -> bool:
	if not is_aggro or _is_dying or _is_attacking or _hit_lock or _grace_active:
		return false

	if _attack_cd > 0.0:
		return false

	if player == null or not is_instance_valid(player):
		return false

	if hit_area != null:
		for body in hit_area.get_overlapping_bodies():
			if body.is_in_group("player"):
				return true

	return global_position.distance_to(player.global_position) <= attack_range


func _start_attack() -> void:
	if _is_dying or _is_attacking or _hit_lock:
		return

	_attack_cd = attack_cooldown
	_is_attacking = true
	_attack_hit_dealt = false

	velocity = Vector2.ZERO

	var selected_animation: String

	if _face_left:
		selected_animation = ANIM_ATTACK_LEFT
	else:
		selected_animation = ANIM_ATTACK_RIGHT

	if not _has_anim(selected_animation):
		push_warning("Crab: Animasi tidak ditemukan: " + selected_animation)
		_is_attacking = false
		return

	_attack_token += 1
	var token := _attack_token

	var active_area: Area2D = attack_area_left if _face_left else attack_area_right
	var total_dur := _anim_length(selected_animation)
	var windup_dur := clampf(total_dur * 0.30, 0.12, 0.30)
	var strike_dur := maxf(0.14, total_dur * 0.35)
	var recover_dur := maxf(0.05, total_dur - windup_dur - strike_dur)

	crab_sprite.play(selected_animation)

	await get_tree().create_timer(windup_dur, false).timeout
	if not is_instance_valid(self) or _is_dying or token != _attack_token:
		return

	# Aktifkan area capit saat momen jepitan berlangsung (mencakup semua sudut)
	_slash_vfx_left = _face_left
	_slash_vfx_timer = 0.22
	if is_instance_valid(SfxManager):
		SfxManager.play("enemy_claw_slash", -14.5, 0.92, 1.12, 110)
	if active_area:
		active_area.monitoring = true
	_try_deal_claw_damage(active_area)

	var strike_elapsed := 0.0
	while strike_elapsed < strike_dur:
		await get_tree().physics_frame
		if not is_instance_valid(self) or _is_dying or token != _attack_token:
			if active_area and is_instance_valid(active_area):
				active_area.monitoring = false
			return
		strike_elapsed += get_physics_process_delta_time()
		if not _attack_hit_dealt:
			_try_deal_claw_damage(active_area)

	if active_area:
		active_area.monitoring = false

	if recover_dur > 0.0:
		await get_tree().create_timer(recover_dur, false).timeout
		if not is_instance_valid(self) or _is_dying or token != _attack_token:
			return

	_is_attacking = false
	_update_animation()


func _try_deal_claw_damage(active_area: Area2D) -> void:
	if _attack_hit_dealt or _is_dying or _grace_active:
		return
	if player == null or not is_instance_valid(player) or not player.has_method("take_damage"):
		return

	var hit := false
	if active_area and active_area.monitoring:
		for body in active_area.get_overlapping_bodies():
			if body.is_in_group("player"):
				hit = true
				break

	if not hit and hit_area != null:
		for body in hit_area.get_overlapping_bodies():
			if body.is_in_group("player"):
				hit = true
				break

	# Cek jangkauan jepitan 360° yang memperhitungkan kapsul tinggi player (atas/bawah/diagonal/samping)
	if not hit:
		var rel := player.global_position - global_position
		var rx := 86.0
		var ry := 96.0
		if (rel.x * rel.x) / (rx * rx) + (rel.y * rel.y) / (ry * ry) <= 1.0:
			hit = true

	if hit:
		_attack_hit_dealt = true
		player.take_damage(contact_damage)


# =========================================================
# TAKE DAMAGE
# =========================================================

func take_damage(amount: int) -> void:
	if _is_dying:
		return

	# Jalankan sistem damage dari BaseEnemy.
	super.take_damage(amount)

	# Jika damage membunuh Crab, jangan memainkan animasi hit.
	if _is_dying or crab_sprite == null:
		return

	_play_hit()


# =========================================================
# HIT ANIMATION
# =========================================================

func _play_hit() -> void:
	if _is_dying or _is_attacking:
		return

	if not consume_hit_stun():
		return

	if not _has_anim(ANIM_HIT):
		return

	# Token baru membatalkan timer hit sebelumnya.
	_hit_token += 1
	var token := _hit_token

	_hit_lock = true
	velocity = knockback

	crab_sprite.play(ANIM_HIT)

	await get_tree().create_timer(
		minf(hit_stun_duration, _anim_length(ANIM_HIT)), false
	).timeout

	if not is_instance_valid(self) or _is_dying:
		return

	# Abaikan timer hit lama.
	if token == _hit_token:
		_hit_lock = false
		_update_animation()


# =========================================================
# DEATH
# =========================================================

func die() -> void:
	if _is_dying:
		return

	_is_dying = true
	_is_attacking = false
	_hit_lock = false

	_attack_token += 1
	_hit_token += 1

	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	speed = 0.0

	_disable_collisions()

	if crab_sprite != null and _has_anim(ANIM_DEAD):
		crab_sprite.position = _base_sprite_pos
		crab_sprite.scale = _base_sprite_scale
		crab_sprite.rotation = 0.0
		crab_sprite.play(ANIM_DEAD)

		await get_tree().create_timer(
			_anim_length(ANIM_DEAD), false
		).timeout

		if not is_instance_valid(self):
			return

	# Berikan reward dan hapus enemy melalui BaseEnemy.
	super.die()


func _disable_collisions() -> void:
	for child in get_children():
		if child is CollisionShape2D:
			child.set_deferred("disabled", true)

	if hit_area is Area2D:
		hit_area.set_deferred("monitoring", false)
		hit_area.set_deferred("monitorable", false)

		for child in hit_area.get_children():
			if child is CollisionShape2D:
				child.set_deferred("disabled", true)

	for area in [attack_area_left, attack_area_right]:
		if area is Area2D:
			area.set_deferred("monitoring", false)
			area.set_deferred("monitorable", false)
			for child in area.get_children():
				if child is CollisionShape2D:
					child.set_deferred("disabled", true)


# =========================================================
# HELPER
# =========================================================

func _has_anim(anim_name: String) -> bool:
	return (
		crab_sprite != null
		and crab_sprite.sprite_frames != null
		and crab_sprite.sprite_frames.has_animation(anim_name)
	)


func _play(anim_name: String) -> void:
	if not _has_anim(anim_name):
		return

	if (
		crab_sprite.animation != anim_name
		or not crab_sprite.is_playing()
	):
		crab_sprite.play(anim_name)


func _anim_length(anim_name: String) -> float:
	if not _has_anim(anim_name):
		return 0.5

	var frames := crab_sprite.sprite_frames
	var fps := frames.get_animation_speed(anim_name)

	if fps <= 0.0:
		return 0.5

	var total := 0.0

	for i in range(frames.get_frame_count(anim_name)):
		total += frames.get_frame_duration(anim_name, i)

	return total / fps


func _update_procedural_anim(delta: float) -> void:
	if crab_sprite == null or _is_dying:
		return

	var target_pos := _base_sprite_pos
	var target_scale := _base_sprite_scale
	var target_rot := 0.0

	if _is_attacking:
		var lunge_x := -16.0 if _face_left else 16.0
		if _slash_vfx_timer > 0.0:
			target_pos += Vector2(lunge_x, -4.0)
			target_scale = Vector2(_base_sprite_scale.x * 1.14, _base_sprite_scale.y * 0.90)
			target_rot = -0.10 if _face_left else 0.10
		else:
			target_pos += Vector2(-lunge_x * 0.35, 3.0)
			target_scale = Vector2(_base_sprite_scale.x * 0.94, _base_sprite_scale.y * 1.07)
	elif velocity.length() >= 12.0:
		# Gerak menyamping kepiting menapak lantai (tanpa loncat naik-turun, biarkan animasi kaki yang menonjol)
		var scuttle := sin(_anim_time * 7.5)
		target_pos.x += scuttle * 2.0
		target_rot = scuttle * 0.025
		target_scale = Vector2(
			_base_sprite_scale.x * (1.0 + scuttle * 0.018),
			_base_sprite_scale.y * (1.0 - scuttle * 0.012)
		)
	else:
		var breath := sin(_anim_time * 3.2)
		target_scale = Vector2(
			_base_sprite_scale.x * (1.0 + breath * 0.018),
			_base_sprite_scale.y * (1.0 - breath * 0.018)
		)

	crab_sprite.position = crab_sprite.position.lerp(target_pos, clampf(delta * 12.0, 0.0, 1.0))
	crab_sprite.scale = crab_sprite.scale.lerp(target_scale, clampf(delta * 12.0, 0.0, 1.0))
	crab_sprite.rotation = lerpf(crab_sprite.rotation, target_rot, clampf(delta * 12.0, 0.0, 1.0))


func _draw() -> void:
	if _is_dying:
		return

	# Bayangan lantai oval lembut di bawah kepiting
	draw_set_transform(Vector2(0.0, 36.0), 0.0, Vector2(1.0, 0.34))
	draw_circle(Vector2.ZERO, 76.0, Color(0.02, 0.04, 0.08, 0.36))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Kilatan tebasan capit beracun saat momen serangan
	if _slash_vfx_timer > 0.0:
		var alpha := clampf(_slash_vfx_timer / 0.22, 0.0, 1.0)
		var center := Vector2(-56.0 if _slash_vfx_left else 56.0, 0.0)
		var start_ang := PI * 0.55 if _slash_vfx_left else -PI * 0.55
		var end_ang := PI * 1.45 if _slash_vfx_left else PI * 0.45
		draw_arc(center, 66.0, start_ang, end_ang, 14, Color(0.45, 1.0, 0.30, 0.78 * alpha), 9.0 * alpha, false)
		draw_arc(center, 58.0, start_ang, end_ang, 14, Color(0.92, 1.0, 0.75, 0.90 * alpha), 4.0 * alpha, false)


func _find_animated_sprite() -> AnimatedSprite2D:
	for child in get_children():
		if child is AnimatedSprite2D:
			return child

	return null
