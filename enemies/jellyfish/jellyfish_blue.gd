
extends BaseEnemy

# ============================================================
# JELLYFISH BLUE - RANGED ATTACKER
# ============================================================

@export_group("Blue Jellyfish Settings")
@export var attack_range: float = 300.0
@export var preferred_distance: float = 180.0
@export var attack_cooldown: float = 2.0

@export_group("Projectile Settings")
@export var projectile_scene: PackedScene
@export var projectile_damage: int = 1

@export_group("Animation Settings")
@export var animation_fallback_duration: float = 0.5


# ============================================================
# ANIMATION NAMES
# ============================================================

const ANIM_IDLE: StringName = &"idle"
const ANIM_WALK: StringName = &"walk"
const ANIM_ATTACK: StringName = &"attack"
const ANIM_HIT: StringName = &"hit"
const ANIM_DEATH: StringName = &"death"


# ============================================================
# NODES
# ============================================================

@onready var jelly_sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var muzzle: Marker2D = get_node_or_null("Muzzle")


# ============================================================
# STATES
# ============================================================

var _is_attacking: bool = false
var _is_dying: bool = false
var _hit_lock: bool = false

var _attack_cooldown_timer: float = 0.0

var _attack_token: int = 0
var _hit_token: int = 0
var _anim_time: float = 0.0
var _base_sprite_pos: Vector2 = Vector2.ZERO
var _base_sprite_scale: Vector2 = Vector2(0.76, 0.76)
var _charge_glow: float = 0.0
var _was_glowing: bool = false


# ============================================================
# READY
# ============================================================

const DEFAULT_PROJECTILE_PATH := "res://enemies/jellyfish/electric_projectile.tscn"


func _ready() -> void:
	super._ready()
	move_sfx_key = "move_jellyfish"
	move_sfx_interval = 1.05
	move_sfx_volume_db = -22.5
	if is_instance_valid(GameState):
		projectile_damage = GameState.scale_damage(projectile_damage)
	if projectile_scene == null and ResourceLoader.exists(DEFAULT_PROJECTILE_PATH):
		projectile_scene = load(DEFAULT_PROJECTILE_PATH) as PackedScene

	if jelly_sprite == null:
		push_warning("JellyFishBlue: AnimatedSprite2D tidak ditemukan!")
		return

	_base_sprite_pos = jelly_sprite.position
	_base_sprite_scale = jelly_sprite.scale
	_anim_time = randf_range(0.0, TAU)

	_setup_animations()
	_play(ANIM_IDLE)


func _setup_animations() -> void:
	if jelly_sprite.sprite_frames == null:
		push_warning("JellyFishBlue: SpriteFrames belum diatur!")
		return

	# Animasi berulang.
	for anim_name in [ANIM_IDLE, ANIM_WALK]:
		if _has_anim(anim_name):
			jelly_sprite.sprite_frames.set_animation_loop(anim_name, true)

	# Animasi satu kali.
	for anim_name in [ANIM_ATTACK, ANIM_HIT, ANIM_DEATH]:
		if _has_anim(anim_name):
			jelly_sprite.sprite_frames.set_animation_loop(anim_name, false)


# ============================================================
# PHYSICS PROCESS
# ============================================================

func _physics_process(delta: float) -> void:
	if _is_dying:
		return

	# Menjalankan movement, knockback, dan contact damage
	# dari BaseEnemy.
	super._physics_process(delta)

	if jelly_sprite == null:
		return

	_anim_time += delta

	if not is_aggro:
		if not _hit_lock and not _is_attacking:
			_play(ANIM_IDLE)
		_update_procedural_anim(delta)
		_sync_vfx_redraw()
		return

	_attack_cooldown_timer = maxf(
		_attack_cooldown_timer - delta,
		0.0
	)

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


func _is_hidden_in_darkness() -> bool:
	if FloorDarkness.active_instance == null or not is_instance_valid(FloorDarkness.active_instance):
		return false
	if player == null or not is_instance_valid(player):
		return true
	return global_position.distance_to(player.global_position) > FloorDarkness.get_player_light_reveal_radius()


func _sync_vfx_redraw() -> void:
	var glowing := _charge_glow > 0.02 and not _is_hidden_in_darkness()
	if glowing or _was_glowing:
		_was_glowing = glowing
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

	var distance := global_position.distance_to(
		player.global_position
	)

	var direction := global_position.direction_to(
		player.global_position
	)

	var eff_speed := get_effective_speed()

	# Player terlalu dekat: Jellyfish menjauh.
	if distance < preferred_distance:
		velocity = -direction * eff_speed + knockback

	# Player terlalu jauh: Jellyfish mendekat.
	elif distance > attack_range:
		velocity = direction * eff_speed + knockback

	# Jarak ideal: Jellyfish diam dan bersiap menembak.
	else:
		velocity = knockback


# ============================================================
# ATTACK CHECK
# ============================================================

func _can_attack() -> bool:
	if not is_aggro or _is_dying or _is_attacking or _hit_lock or _grace_active:
		return false

	if _attack_cooldown_timer > 0.0:
		return false

	if player == null or not is_instance_valid(player):
		return false

	var distance := global_position.distance_to(
		player.global_position
	)

	# Tetap bisa menembak selama player berada dalam jangkauan serangan.
	return distance <= attack_range


# ============================================================
# ATTACK
# ============================================================

func _start_attack() -> void:
	if not _has_anim(ANIM_ATTACK):
		return

	_is_attacking = true
	_attack_cooldown_timer = attack_cooldown

	_attack_token += 1
	var token := _attack_token

	velocity = Vector2.ZERO

	# Windup charge glow singkat sebelum menembakkan proyektil (dimatikan jika di tempat gelap Level 3)
	if jelly_sprite != null and not _is_hidden_in_darkness():
		jelly_sprite.self_modulate = Color(0.82, 1.15, 1.25, 1.0)
	await get_tree().create_timer(0.22, false).timeout

	if not is_instance_valid(self) or _is_dying or token != _attack_token:
		return

	if jelly_sprite != null:
		jelly_sprite.self_modulate = Color.WHITE
	jelly_sprite.play(ANIM_ATTACK)

	# Menembakkan bola listrik.
	_shoot_projectile()

	await get_tree().create_timer(
		_get_animation_duration(ANIM_ATTACK),
		false
	).timeout

	if not is_instance_valid(self) or _is_dying:
		return

	if token != _attack_token:
		return

	_is_attacking = false
	_update_animation()


# ============================================================
# SHOOT PROJECTILE
# ============================================================

func _shoot_projectile() -> void:
	if projectile_scene == null:
		push_warning(
			"JellyFishBlue: Projectile Scene belum diatur di Inspector!"
		)
		return

	if player == null or not is_instance_valid(player):
		return

	var projectile := projectile_scene.instantiate()

	if not projectile is Node2D:
		push_warning(
			"JellyFishBlue: Projectile harus menggunakan Node2D atau turunannya!"
		)
		projectile.free()
		return

	var spawn_position := global_position

	if muzzle != null:
		spawn_position = muzzle.global_position

	var direction := spawn_position.direction_to(
		player.global_position
	)

	projectile.global_position = spawn_position + direction * 16.0
	get_tree().current_scene.add_child(projectile)

	if projectile.has_method("setup"):
		projectile.setup(direction, projectile_damage)
	if is_instance_valid(SfxManager):
		SfxManager.play("enemy_electric_zap", -15.0, 1.02, 1.18, 110)


# ============================================================
# ANIMATION CONTROL
# ============================================================

func _update_animation() -> void:
	if _is_dying or _hit_lock or _is_attacking:
		return

	if velocity.length() > 10.0:
		_play(ANIM_WALK)
	else:
		_play(ANIM_IDLE)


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


func _get_animation_duration(anim_name: StringName) -> float:
	if not _has_anim(anim_name):
		return animation_fallback_duration

	var frames: int = jelly_sprite.sprite_frames.get_frame_count(
		anim_name
	)

	var fps: float = jelly_sprite.sprite_frames.get_animation_speed(
		anim_name
	)

	if fps <= 0.0:
		return animation_fallback_duration

	var playback_speed := absf(jelly_sprite.speed_scale)

	if playback_speed <= 0.0:
		return animation_fallback_duration

	return maxf(
		float(frames) / (fps * playback_speed),
		0.1
	)


# ============================================================
# HIT
# ============================================================

func take_damage(amount: int) -> void:
	if _is_dying:
		return

	super.take_damage(amount)

	# BaseEnemy bisa memanggil die() jika HP habis.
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

	jelly_sprite.play(ANIM_HIT)

	await get_tree().create_timer(
		minf(hit_stun_duration, _get_animation_duration(ANIM_HIT)), false
	).timeout

	if not is_instance_valid(self) or _is_dying:
		return

	if token == _hit_token:
		_hit_lock = false
		_update_animation()


# ============================================================
# DEATH
# ============================================================

func die() -> void:
	if _is_dying:
		return

	_is_dying = true

	_is_attacking = false
	_hit_lock = false
	if jelly_sprite != null:
		jelly_sprite.self_modulate = Color.WHITE

	_attack_token += 1
	_hit_token += 1

	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	speed = 0.0

	_disable_collisions()

	if _has_anim(ANIM_DEATH):
		jelly_sprite.position = _base_sprite_pos
		jelly_sprite.scale = _base_sprite_scale
		jelly_sprite.rotation = 0.0
		jelly_sprite.play(ANIM_DEATH)

		await get_tree().create_timer(
			_get_animation_duration(ANIM_DEATH), false
		).timeout

		if not is_instance_valid(self):
			return

	# Reward dan queue_free tetap ditangani BaseEnemy.
	super.die()


# ============================================================
# DISABLE COLLISIONS
# ============================================================

func _update_procedural_anim(delta: float) -> void:
	if jelly_sprite == null or _is_dying:
		return

	var bob_speed := 2.8 if velocity.length() > 15.0 else 1.9
	var pulse := sin(_anim_time * bob_speed)
	var target_pos := _base_sprite_pos + Vector2(0.0, pulse * 8.0)
	var target_scale := Vector2(
		_base_sprite_scale.x * (1.0 + pulse * 0.045),
		_base_sprite_scale.y * (1.0 - pulse * 0.04)
	)
	var target_rot := clampf(velocity.x / 200.0, -0.18, 0.18)

	if _is_attacking:
		_charge_glow = move_toward(_charge_glow, 1.0, delta * 6.0)
		var z := sin(_anim_time * 18.0) * 0.05
		target_scale = Vector2(_base_sprite_scale.x * (1.10 + z), _base_sprite_scale.y * (0.94 - z))
	else:
		_charge_glow = move_toward(_charge_glow, 0.0, delta * 4.0)

	jelly_sprite.position = jelly_sprite.position.lerp(target_pos, clampf(delta * 8.5, 0.0, 1.0))
	jelly_sprite.scale = jelly_sprite.scale.lerp(target_scale, clampf(delta * 8.5, 0.0, 1.0))
	jelly_sprite.rotation = lerpf(jelly_sprite.rotation, target_rot, clampf(delta * 6.5, 0.0, 1.0))


func _draw() -> void:
	if _is_dying:
		return

	# Bayangan melayang halus di dasar air (membesar/mengecil sesuai tinggi melayang)
	var hover_t := clampf((jelly_sprite.position.y - _base_sprite_pos.y) / 14.0, -1.0, 1.0) if jelly_sprite else 0.0
	var sh_scale := 1.0 + hover_t * 0.14
	draw_set_transform(Vector2(0.0, 118.0), 0.0, Vector2(sh_scale, 0.28 * sh_scale))
	draw_circle(Vector2.ZERO, 66.0, Color(0.02, 0.08, 0.14, 0.30))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Aura listrik biru saat menembakkan bola petir (tidak memancarkan cahaya di tempat gelap Level 3)
	if _charge_glow > 0.02 and not _is_hidden_in_darkness():
		var r := lerpf(72.0, 128.0, _charge_glow)
		draw_circle(Vector2.ZERO, r * 0.72, Color(0.28, 0.90, 1.0, 0.16 * _charge_glow))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, Color(0.55, 0.96, 1.0, 0.75 * _charge_glow), 4.5, false)


func _disable_collisions() -> void:
	# CollisionShape2D utama.
	for child in get_children():
		if child is CollisionShape2D:
			child.set_deferred("disabled", true)

	# Menggunakan hit_area bawaan BaseEnemy.
	if hit_area is Area2D:
		hit_area.set_deferred("monitoring", false)
		hit_area.set_deferred("monitorable", false)

		for child in hit_area.get_children():
			if child is CollisionShape2D:
				child.set_deferred("disabled", true)
