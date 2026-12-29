
class_name AnglerfishKeroco
extends BaseEnemy

# ============================================================
# ANGLERFISH KEROCO
# ============================================================

@export_group("Movement Settings")
@export var visible_speed_multiplier: float = 0.8
@export var invisible_speed_multiplier: float = 1.3

@export_group("Lunge Attack Settings")
@export var lunge_range: float = 135.0
@export var lunge_telegraph_duration: float = 0.55
@export var lunge_duration: float = 0.32
@export var lunge_speed_multiplier: float = 3.2
@export var lunge_cooldown: float = 1.4

@export_group("Vision Settings")
@export var visible_alpha: float = 1.0
@export var invisible_alpha: float = 0.35
@export var face_deadzone: float = 6.0

@export_group("Lure Settings")
@export var lure_pulse_speed: float = 3.0
@export var lure_min_energy: float = 0.6
@export var lure_max_energy: float = 1.4


# ============================================================
# NODES
# ============================================================

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var lure_light: PointLight2D = $LureLight
@onready var attack_area: Area2D = $AttackArea
@onready var attack_collision: CollisionShape2D = $AttackArea/CollisionShape2D


# ============================================================
# VARIABLES
# ============================================================

var _base_speed: float = 110.0

var _is_telegraphing: bool = false
var _is_lunging: bool = false
var _is_hit: bool = false
var _is_dead: bool = false

var _telegraph_timer: float = 0.0
var _lunge_timer: float = 0.0
var _attack_cooldown_timer: float = 0.0

var _lunge_direction: Vector2 = Vector2.ZERO

var _facing_right: bool = false
var _lure_time: float = 0.0
var _is_invulnerable: bool = false
var hide_immune_text: bool = true
var _hit_token: int = 0
var _lure_base_x: float = -148.0
var _lure_base_y: float = -54.0
var _anim_time: float = 0.0
var _base_sprite_pos: Vector2 = Vector2.ZERO
var _base_sprite_scale: Vector2 = Vector2(1.02, 1.02)
var _afterimage_timer: float = 0.0

var _attack_hit_targets: Array[int] = []


# ============================================================
# READY
# ============================================================

func _ready() -> void:
	super._ready()
	move_sfx_key = "move_anglerfish"
	move_sfx_interval = 1.1
	move_sfx_volume_db = -21.0

	# Simpan speed setelah scaling dari GameState.
	_base_speed = speed
	if lure_light:
		_lure_base_x = lure_light.position.x
		_lure_base_y = lure_light.position.y
	if anim_sprite:
		_base_sprite_pos = anim_sprite.position
		_base_sprite_scale = anim_sprite.scale
	_anim_time = randf_range(0.0, TAU)

	# Hubungkan signal animasi.
	if not anim_sprite.animation_finished.is_connected(_on_animation_finished):
		anim_sprite.animation_finished.connect(_on_animation_finished)

	if hit_area and not hit_area.body_entered.is_connected(_on_hit_area_body_entered):
		hit_area.body_entered.connect(_on_hit_area_body_entered)

	if attack_area and not attack_area.body_entered.is_connected(_on_attack_area_body_entered):
		attack_area.body_entered.connect(_on_attack_area_body_entered)

	# AttackArea hanya aktif ketika melakukan lunge.
	attack_area.monitoring = false
	attack_collision.set_deferred("disabled", true)

	# Default kebal jika berada di lantai gelap hingga posisi & jarak ke cahaya player terverifikasi
	if FloorDarkness.active_instance != null and is_instance_valid(FloorDarkness.active_instance):
		_is_invulnerable = true

	# Animasi awal.
	_play_animation("idle")

	_update_facing()
	_update_vision_visibility()


# ============================================================
# PHYSICS PROCESS
# ============================================================

func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	# Cari player jika belum ditemukan.
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")

		if player == null:
			return

	if _attack_cooldown_timer > 0.0:
		_attack_cooldown_timer -= delta
	if _hit_stun_cd > 0.0:
		_hit_stun_cd = maxf(_hit_stun_cd - delta, 0.0)
	_anim_time += delta

	_update_lure(delta)
	_update_vision_visibility()
	_update_facing()

	# Periksa kondisi aggro.
	if not is_aggro:
		_check_aggro_conditions()

	# Belum aggro.
	if not is_aggro:
		velocity = knockback
		knockback = knockback.move_toward(Vector2.ZERO, 1150.0 * delta)

		move_and_slide()

		if not _is_hit:
			_play_animation("idle")

		_update_procedural_anim(delta)
		return

	# Sedang terkena hit.
	if _is_hit:
		velocity = knockback
		knockback = knockback.move_toward(Vector2.ZERO, 1150.0 * delta)

		move_and_slide()
		_update_procedural_anim(delta)
		return

	# Sedang melakukan telegraph.
	if _is_telegraphing:
		_process_telegraph(delta)
		_update_procedural_anim(delta)
		return

	# Sedang melakukan lunge.
	if _is_lunging:
		_process_lunge(delta)
		_update_procedural_anim(delta)
		return

	# Pergerakan normal.
	_process_movement(delta)
	_update_procedural_anim(delta)


# ============================================================
# PLAYER VISION
# ============================================================

func is_in_player_vision() -> bool:
	# Jika tidak ada FloorDarkness aktif di stage ini, musuh selalu terlihat
	if FloorDarkness.active_instance == null or not is_instance_valid(FloorDarkness.active_instance):
		return true
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		if player == null or not is_instance_valid(player):
			return false

	# Gunakan radius cahaya visual efektif agar anglerfish benar-benar tersorot cahaya sebelum bisa dilukai
	var reveal_radius: float = FloorDarkness.get_player_light_reveal_radius()
	var distance: float = global_position.distance_to(player.global_position)

	return distance <= reveal_radius


func _update_vision_visibility() -> void:
	var in_vision := is_in_player_vision()
	var god_mode_active := is_instance_valid(GameState) and GameState.god_mode
	_is_invulnerable = (not god_mode_active) and (not in_vision)

	if anim_sprite == null:
		return

	var target_alpha: float = visible_alpha if in_vision else invisible_alpha

	var current_color: Color = anim_sprite.modulate
	if not is_equal_approx(current_color.a, target_alpha):
		current_color.a = target_alpha
		anim_sprite.modulate = current_color
		queue_redraw()


# ============================================================
# MOVEMENT
# ============================================================

func _process_movement(delta: float) -> void:
	var distance: float = global_position.distance_to(player.global_position)

	# Kecepatan berbeda berdasarkan penglihatan player + slow hazard.
	var current_speed: float = get_effective_speed(_base_speed)

	if is_in_player_vision():
		current_speed *= visible_speed_multiplier
	else:
		current_speed *= invisible_speed_multiplier

	# Mulai menyerang jika player berada dalam jangkauan.
	if not _grace_active and distance <= lunge_range and _attack_cooldown_timer <= 0.0:
		_start_lunge()
		return

	var direction: Vector2 = global_position.direction_to(player.global_position)

	velocity = direction * current_speed + knockback

	knockback = knockback.move_toward(Vector2.ZERO, 1150.0 * delta)

	move_and_slide()

	_check_contact_damage()

	_play_animation("walk")


# ============================================================
# LUNGE ATTACK
# ============================================================

func _start_lunge() -> void:
	if _is_dead or _is_telegraphing or _is_lunging:
		return

	_is_telegraphing = true
	_telegraph_timer = lunge_telegraph_duration

	# Simpan arah serangan ketika telegraph dimulai.
	_lunge_direction = global_position.direction_to(player.global_position)

	# Hadapkan sprite ke arah player.
	_update_facing()

	velocity = Vector2.ZERO

	_play_animation("attack")


func _process_telegraph(delta: float) -> void:
	velocity = Vector2.ZERO

	_telegraph_timer -= delta

	if _telegraph_timer <= 0.0:
		_start_lunge_movement()


func _start_lunge_movement() -> void:
	_is_telegraphing = false
	_is_lunging = true

	_lunge_timer = lunge_duration
	_attack_hit_targets.clear()

	# Aktifkan hitbox serangan.
	attack_area.rotation = _lunge_direction.angle()
	attack_collision.set_deferred("disabled", false)
	attack_area.set_deferred("monitoring", true)
	if is_instance_valid(SfxManager):
		SfxManager.play("enemy_lunge", -14.0, 0.95, 1.10, 120)

	_play_animation("attack")


func _process_lunge(delta: float) -> void:
	_lunge_timer -= delta

	velocity = _lunge_direction * (get_effective_speed(_base_speed) * lunge_speed_multiplier)
	velocity += knockback

	knockback = knockback.move_toward(Vector2.ZERO, 1150.0 * delta)

	move_and_slide()

	_afterimage_timer += delta
	if _afterimage_timer >= 0.04:
		_afterimage_timer = 0.0
		_spawn_lunge_afterimage()

	_check_lunge_damage()

	if _lunge_timer <= 0.0:
		_finish_lunge()


func _finish_lunge() -> void:
	_is_lunging = false

	velocity = Vector2.ZERO
	_attack_cooldown_timer = lunge_cooldown

	# Matikan hitbox serangan.
	attack_area.set_deferred("monitoring", false)
	attack_collision.set_deferred("disabled", true)

	_attack_hit_targets.clear()

	if not _is_hit and not _is_dead:
		_play_animation("idle")


# ============================================================
# LUNGE DAMAGE
# ============================================================

func _check_lunge_damage() -> void:
	if _grace_active or _is_dead:
		return

	if attack_area.monitoring:
		for body in attack_area.get_overlapping_bodies():
			_try_deal_lunge_hit(body)

	if hit_area != null:
		for body in hit_area.get_overlapping_bodies():
			_try_deal_lunge_hit(body)

	# Cadangan jika tabrakan badan terjadi saat lunge (memperhitungkan kapsul tinggi player)
	if player and is_instance_valid(player) and not _attack_hit_targets.has(player.get_instance_id()):
		if global_position.distance_to(player.global_position) <= 68.0:
			_try_deal_lunge_hit(player)


func _try_deal_lunge_hit(body: Node2D) -> void:
	if body == null or not body.is_in_group("player") or not body.has_method("take_damage"):
		return
	var target_id: int = body.get_instance_id()
	if _attack_hit_targets.has(target_id):
		return
	_attack_hit_targets.append(target_id)
	body.take_damage(contact_damage)


# ============================================================
# CONTACT DAMAGE
# ============================================================

func _check_contact_damage() -> void:
	# Ketika lunge, damage ditangani AttackArea.
	if _is_lunging or _is_telegraphing:
		return

	super._check_contact_damage()

	# Cadangan jika collider fisik menyentuh player
	if can_damage and not _grace_active and player and is_instance_valid(player):
		if global_position.distance_to(player.global_position) <= 45.0:
			if player.has_method("take_damage"):
				player.take_damage(contact_damage)
				can_damage = false
				await get_tree().create_timer(damage_cooldown).timeout
				if is_instance_valid(self):
					can_damage = true


func _on_hit_area_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_check_contact_damage()


func _on_attack_area_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and _is_lunging:
		_check_lunge_damage()


# ============================================================
# FACING DIRECTION
# ============================================================

func _update_facing() -> void:
	if player == null or not is_instance_valid(player):
		return

	var direction_x: float = player.global_position.x - global_position.x

	if abs(direction_x) <= face_deadzone:
		return

	# Sprite default menghadap kiri.
	# Player di kanan = flip_h true.
	_facing_right = direction_x > 0.0

	anim_sprite.flip_h = _facing_right
	if lure_light:
		lure_light.position.x = absf(_lure_base_x) if _facing_right else -absf(_lure_base_x)


# ============================================================
# ANIMATION
# ============================================================

func _play_animation(animation_name: String) -> void:
	if anim_sprite == null:
		return

	if not anim_sprite.sprite_frames.has_animation(animation_name):
		return

	if anim_sprite.animation == animation_name and anim_sprite.is_playing():
		return

	anim_sprite.play(animation_name)


func _on_animation_finished() -> void:
	if _is_dead:
		return

	if _is_hit:
		_is_hit = false

		if _is_lunging or _is_telegraphing:
			_play_animation("attack")
		elif is_aggro:
			_play_animation("walk")
		else:
			_play_animation("idle")


# ============================================================
# TAKE DAMAGE
# ============================================================

func take_hazard_damage(amount: int) -> void:
	if _is_dead:
		return
	var god_mode_active := is_instance_valid(GameState) and GameState.god_mode
	if not god_mode_active and not is_in_player_vision():
		return
	super.take_hazard_damage(amount)


func take_damage(amount: int) -> void:
	if _is_dead:
		return

	# Anglerfish hanya bisa diserang ketika berada dalam sorotan cahaya player (kecuali God Mode aktif).
	var god_mode_active := is_instance_valid(GameState) and GameState.god_mode
	var in_vision := is_in_player_vision()
	_is_invulnerable = (not god_mode_active) and (not in_vision)
	if _is_invulnerable:
		return

	if current_health <= 0:
		return

	# BaseEnemy mengurangi HP dan memanggil die() jika HP habis.
	super.take_damage(amount)

	# Jangan memainkan hit jika sudah mati atau sedang lunge/telegraph.
	if _is_dead or _is_lunging or _is_telegraphing:
		return

	if not consume_hit_stun():
		return

	_hit_token += 1
	var token := _hit_token
	_is_hit = true
	if anim_sprite and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("hit"):
		anim_sprite.stop()
		anim_sprite.play("hit")
		anim_sprite.frame = 0

	# Stun singkat saja agar tidak diam lama saat terkena serangan beruntun
	await get_tree().create_timer(hit_stun_duration).timeout
	if is_instance_valid(self) and not _is_dead and token == _hit_token and _is_hit:
		_is_hit = false
		_play_animation("walk" if is_aggro else "idle")


func _flash() -> void:
	# Menggantikan flash Sprite2D dari BaseEnemy.
	if anim_sprite == null:
		return

	var alpha: float = anim_sprite.modulate.a

	anim_sprite.modulate = Color(1.0, 0.3, 0.3, alpha)

	await get_tree().create_timer(0.08).timeout

	if not is_instance_valid(self) or _is_dead:
		return

	alpha = visible_alpha

	if not is_in_player_vision():
		alpha = invisible_alpha

	anim_sprite.modulate = Color(1.0, 1.0, 1.0, alpha)


# ============================================================
# DEATH
# ============================================================

func die() -> void:
	if _is_dead:
		return

	_is_dead = true

	_is_hit = false
	_is_lunging = false
	_is_telegraphing = false

	velocity = Vector2.ZERO

	# Matikan semua hitbox.
	attack_area.set_deferred("monitoring", false)
	attack_collision.set_deferred("disabled", true)

	if hit_area != null:
		hit_area.set_deferred("monitoring", false)

	if has_node("CollisionShape2D"):
		$CollisionShape2D.set_deferred("disabled", true)

	if anim_sprite:
		anim_sprite.position = _base_sprite_pos
		anim_sprite.scale = _base_sprite_scale
		anim_sprite.rotation = 0.0
	_play_animation("death")

	# Tunggu durasi animasi death (bounded timer agar tidak pernah deadlock).
	if anim_sprite and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("death"):
		var fps := anim_sprite.sprite_frames.get_animation_speed("death")
		var fcnt := anim_sprite.sprite_frames.get_frame_count("death")
		var dur := (float(fcnt) / fps) if fps > 0.0 else 0.6
		await get_tree().create_timer(clampf(dur, 0.2, 1.5)).timeout

	if is_instance_valid(self):
		super.die()


# ============================================================
# LURE LIGHT
# ============================================================

func _update_lure(delta: float) -> void:
	if lure_light == null:
		return

	_lure_time += delta * lure_pulse_speed

	var pulse: float = (sin(_lure_time) + 1.0) * 0.5

	lure_light.energy = lerpf(
		lure_min_energy,
		lure_max_energy,
		pulse
	)


func _update_procedural_anim(delta: float) -> void:
	if anim_sprite == null or _is_dead:
		return

	var target_pos := _base_sprite_pos
	var target_scale := _base_sprite_scale
	var target_rot := 0.0

	if _is_telegraphing:
		var prog := clampf(1.0 - (_telegraph_timer / maxf(0.05, lunge_telegraph_duration)), 0.0, 1.0)
		var tremor := sin(_anim_time * 52.0) * (4.0 + prog * 4.0)
		target_scale = Vector2(_base_sprite_scale.x * lerpf(0.95, 0.84, prog), _base_sprite_scale.y * lerpf(1.04, 1.16, prog))
		target_pos += Vector2(tremor, 0.0)
	elif _is_lunging:
		target_scale = Vector2(_base_sprite_scale.x * 1.24, _base_sprite_scale.y * 0.84)
		var pitch := clampf(_lunge_direction.y * 0.28, -0.28, 0.28)
		target_rot = pitch if _facing_right else -pitch
	else:
		var moving := velocity.length() > 12.0
		var swim_spd := 5.8 if moving else 3.2
		var wave := sin(_anim_time * swim_spd)
		target_pos.y += wave * (14.0 if moving else 9.0)
		target_scale = Vector2(
			_base_sprite_scale.x * (1.0 + wave * 0.05),
			_base_sprite_scale.y * (1.0 - wave * 0.04)
		)
		if moving:
			var pitch := clampf(velocity.y / maxf(1.0, _base_speed), -1.0, 1.0) * 0.18
			target_rot = (pitch if _facing_right else -pitch) + cos(_anim_time * swim_spd) * 0.05

	anim_sprite.position = anim_sprite.position.lerp(target_pos, clampf(delta * 16.0, 0.0, 1.0))
	anim_sprite.scale = anim_sprite.scale.lerp(target_scale, clampf(delta * 16.0, 0.0, 1.0))
	anim_sprite.rotation = lerpf(anim_sprite.rotation, target_rot, clampf(delta * 12.0, 0.0, 1.0))
	if lure_light:
		lure_light.position.y = _lure_base_y + (anim_sprite.position.y - _base_sprite_pos.y)


func _spawn_lunge_afterimage() -> void:
	if anim_sprite == null or anim_sprite.sprite_frames == null:
		return
	if not anim_sprite.sprite_frames.has_animation(anim_sprite.animation):
		return
	var tex := anim_sprite.sprite_frames.get_frame_texture(anim_sprite.animation, anim_sprite.frame)
	if tex == null:
		return
	var scene_root := get_tree().current_scene
	if scene_root == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = tex
	ghost.global_position = anim_sprite.global_position
	ghost.global_scale = anim_sprite.global_scale
	ghost.global_rotation = anim_sprite.global_rotation
	ghost.flip_h = anim_sprite.flip_h
	ghost.z_index = z_index - 1
	ghost.modulate = Color(0.28, 0.85, 0.92, 0.42 * anim_sprite.modulate.a)
	scene_root.add_child(ghost)
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.22).set_ease(Tween.EASE_OUT)
	tw.tween_callback(ghost.queue_free)


func _draw() -> void:
	if _is_dead:
		return
	# Bayangan lantai lembut di dasar laut
	var alpha := 0.34 * (anim_sprite.modulate.a if anim_sprite else 1.0)
	draw_set_transform(Vector2(0.0, 138.0), 0.0, Vector2(1.0, 0.28))
	draw_circle(Vector2.ZERO, 128.0, Color(0.02, 0.02, 0.08, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
