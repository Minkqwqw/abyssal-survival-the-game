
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

var _attack_hit_targets: Array[int] = []


# ============================================================
# READY
# ============================================================

func _ready() -> void:
	super._ready()

	# Simpan speed setelah scaling dari GameState.
	_base_speed = speed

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

	_update_lure(delta)
	_update_vision_visibility()
	_update_facing()

	# Periksa kondisi aggro.
	if not is_aggro:
		_check_aggro_conditions()

	# Belum aggro.
	if not is_aggro:
		velocity = knockback
		knockback = knockback.move_toward(Vector2.ZERO, 800.0 * delta)

		move_and_slide()

		if not _is_hit:
			_play_animation("idle")

		return

	# Sedang terkena hit.
	if _is_hit:
		velocity = knockback
		knockback = knockback.move_toward(Vector2.ZERO, 800.0 * delta)

		move_and_slide()
		return

	# Sedang melakukan telegraph.
	if _is_telegraphing:
		_process_telegraph(delta)
		return

	# Sedang melakukan lunge.
	if _is_lunging:
		_process_lunge(delta)
		return

	# Pergerakan normal.
	_process_movement(delta)


# ============================================================
# PLAYER VISION
# ============================================================

func is_in_player_vision() -> bool:
	if player == null or not is_instance_valid(player):
		return false

	var vision_radius: float = FloorDarkness.get_player_vision_radius()
	var distance: float = global_position.distance_to(player.global_position)

	return distance <= vision_radius


func _update_vision_visibility() -> void:
	if anim_sprite == null:
		return

	var target_alpha: float = visible_alpha

	if not is_in_player_vision():
		target_alpha = invisible_alpha

	var current_color: Color = anim_sprite.modulate
	current_color.a = target_alpha
	anim_sprite.modulate = current_color


# ============================================================
# MOVEMENT
# ============================================================

func _process_movement(delta: float) -> void:
	var distance: float = global_position.distance_to(player.global_position)

	# Kecepatan berbeda berdasarkan penglihatan player.
	var current_speed: float = _base_speed

	if is_in_player_vision():
		current_speed *= visible_speed_multiplier
	else:
		current_speed *= invisible_speed_multiplier

	# Mulai menyerang jika player berada dalam jangkauan.
	if distance <= lunge_range and _attack_cooldown_timer <= 0.0:
		_start_lunge()
		return

	var direction: Vector2 = global_position.direction_to(player.global_position)

	velocity = direction * current_speed + knockback

	knockback = knockback.move_toward(Vector2.ZERO, 800.0 * delta)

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

	_play_animation("attack")


func _process_lunge(delta: float) -> void:
	_lunge_timer -= delta

	velocity = _lunge_direction * (_base_speed * lunge_speed_multiplier)
	velocity += knockback

	knockback = knockback.move_toward(Vector2.ZERO, 800.0 * delta)

	move_and_slide()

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
	if not attack_area.monitoring:
		return

	for body in attack_area.get_overlapping_bodies():
		if not body.is_in_group("player"):
			continue

		if not body.has_method("take_damage"):
			continue

		var target_id: int = body.get_instance_id()

		# Setiap player hanya terkena satu kali per lunge.
		if _attack_hit_targets.has(target_id):
			continue

		_attack_hit_targets.append(target_id)
		body.take_damage(contact_damage)

	# Cadangan jika tabrakan badan terjadi saat lunge
	if player and is_instance_valid(player) and not _attack_hit_targets.has(player.get_instance_id()):
		if global_position.distance_to(player.global_position) <= 48.0:
			_attack_hit_targets.append(player.get_instance_id())
			if player.has_method("take_damage"):
				player.take_damage(contact_damage)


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

func take_damage(amount: int) -> void:
	if _is_dead:
		return

	# Anglerfish hanya bisa diserang ketika berada dalam vision (kecuali God Mode aktif).
	var god_mode_active := is_instance_valid(GameState) and GameState.god_mode
	if not god_mode_active and not is_in_player_vision():
		return

	if current_health <= 0:
		return

	# BaseEnemy mengurangi HP dan memanggil die() jika HP habis.
	super.take_damage(amount)

	# Jangan memainkan hit jika sudah mati.
	if _is_dead:
		return

	_is_hit = true
	_play_animation("hit")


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

	_play_animation("death")

	# Tunggu animasi death selesai.
	if anim_sprite.sprite_frames.has_animation("death"):
		await anim_sprite.animation_finished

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
