
extends CharacterBody2D

signal health_changed(new_health: int)
signal died

const FACING_HYSTERESIS := 0.15
const BUBBLE_SHIELD_COOLDOWN := 60.0
const SHOCKWAVE_FINS_COOLDOWN := 3.5
const SHOCKWAVE_FINS_RADIUS := 90.0
const SHOCKWAVE_FINS_DAMAGE := 18


class ShockwaveRingVFX extends Node2D:
	var max_radius: float = 110.0
	var tint: Color = Color(0.35, 0.92, 1.0, 1.0)
	var _elapsed: float = 0.0
	var _duration: float = 0.28

	func _ready() -> void:
		z_index = 12

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= _duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_elapsed / _duration, 0.0, 1.0)
		var r := lerpf(20.0, max_radius, 1.0 - pow(1.0 - t, 2.0))
		var alpha := 1.0 - t
		draw_circle(Vector2.ZERO, r, Color(tint.r, tint.g, tint.b, 0.16 * alpha))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(tint.r, tint.g, tint.b, 0.85 * alpha), 3.5 * (1.0 - t * 0.5), true)
		draw_arc(Vector2.ZERO, r * 0.7, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.55 * alpha), 1.8, true)


class WaterBubbleVFX extends Node2D:
	var drift: Vector2 = Vector2(0.0, -32.0)
	var radius: float = 5.5
	var duration: float = 0.42
	var tint: Color = Color(0.55, 0.94, 1.0, 0.85)
	var _elapsed: float = 0.0

	func _ready() -> void:
		z_index = -1

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= duration:
			queue_free()
			return
		global_position += drift * delta
		queue_redraw()

	func _draw() -> void:
		var t: float = clampf(_elapsed / maxf(0.01, duration), 0.0, 1.0)
		var alpha: float = (1.0 - t) * tint.a
		var r: float = radius * (0.75 + 0.45 * t)
		draw_circle(Vector2.ZERO, r, Color(tint.r, tint.g, tint.b, alpha * 0.42))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 14, Color(1.0, 1.0, 1.0, alpha * 0.9), 1.4, false)

class BubbleShieldOverlay extends Node2D:
	var pulse_time: float = 0.0

	func _ready() -> void:
		z_index = 3

	func _draw() -> void:
		var pulse := 0.5 + 0.5 * sin(pulse_time * 3.8)
		var center := Vector2(0.0, -2.0)
		var shield_r := 56.0 + pulse * 2.5
		# Lapisan kubah gelembung transparan di depan karakter
		draw_circle(center, shield_r, Color(0.38, 0.92, 1.0, 0.11 + pulse * 0.05))
		draw_arc(center, shield_r, 0.0, TAU, 36, Color(0.55, 0.96, 1.0, 0.52 + pulse * 0.22), 2.4, true)
		# Kilau pantulan kaca gelembung di bagian atas-kiri & bawah-kanan
		draw_arc(center, shield_r - 6.0, -2.55, -1.55, 12, Color(1.0, 1.0, 1.0, 0.68), 2.4, true)
		draw_arc(center, shield_r - 6.0, 0.45, 0.95, 8, Color(0.75, 0.98, 1.0, 0.38), 1.6, true)


@export var speed: float = 250.0
@export var acceleration: float = 1800.0
@export var friction: float = 1400.0
@export var max_health: int = 5
@export var lobby_speed_multiplier: float = 1.0
@export var can_move: bool = true
@export var can_dash: bool = true
@export var can_shoot: bool = true

@export_group("Dash")
@export var dash_speed: float = 700.0
@export var dash_duration: float = 0.15
@export var dash_cooldown: float = 0.6

@export_group("Weapon")
@export var weapon_scene: PackedScene
@export var weapon_offset: Vector2 = Vector2(24, 0)

@export_group("Backpedal")
@export var enable_combat_slow: bool = true
@export_range(0.1, 1.0, 0.05) var backpedal_speed_multiplier: float = 0.55
@export var slow_only_while_shooting: bool = false
@export var reverse_walk_anim_when_backpedal: bool = true

@export_group("Animation")
@export var death_pause: float = 0.6

@export_group("Damage")
@export_range(0.0, 5.0, 0.05) var hit_immunity_duration: float = 1.0

@onready var weapon_pivot: Node2D = $WeaponPivot
@onready var dash_timer: Timer = $DashTimer
@onready var dash_cooldown_timer: Timer = $DashCooldown
@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var camera: Camera2D = get_node_or_null("Camera2D") as Camera2D

# SFX
@onready var walk_sfx: AudioStreamPlayer = get_node_or_null("SFX/Walk") as AudioStreamPlayer
@onready var dash_sfx: AudioStreamPlayer = get_node_or_null("SFX/Dash") as AudioStreamPlayer
@onready var hit_sfx: AudioStreamPlayer = get_node_or_null("SFX/Hit") as AudioStreamPlayer

var health: int
var base_max_health: int
var base_dash_cooldown: float
var base_speed: float
var base_hit_immunity_duration: float
var weapon: Node2D = null
var _equipped_weapon_id: String = ""

var is_dashing: bool = false
var dash_direction: Vector2 = Vector2.ZERO
var aim_dir: Vector2 = Vector2.DOWN
var facing_dir: Vector2 = Vector2.DOWN

var _anim_backwards: bool = false
var _hit_lock: bool = false
var _hit_token: int = 0
var _damage_immune: bool = false
var _immunity_token: int = 0
var _is_dead: bool = false
var _buried_pose: bool = false
var _cutscene_lock_count: int = 0
var _shake_intensity: float = 0.0
var _shake_timer: float = 0.0
var _shake_duration: float = 0.0
var _base_anim_scale: Vector2 = Vector2(0.64, 0.64)
var _dash_afterimage_timer: float = 0.0
var _post_dash_grace_timer: float = 0.0
var _step_bubble_timer: float = 0.0
var _immune_blink_time: float = 0.0
var _squash_tween: Tween = null
var _bubble_shield_ready: bool = true
var _bubble_shield_cd: float = 0.0
var _bubble_pulse_time: float = 0.0
var _bubble_shield_overlay: BubbleShieldOverlay = null
var _shockwave_cd: float = 0.0

# Collision exception selama dash
var _dash_collision_exceptions: Array[CollisionObject2D] = []


func _ready() -> void:
	base_max_health = max_health
	base_dash_cooldown = dash_cooldown
	base_speed = speed
	base_hit_immunity_duration = hit_immunity_duration
	_apply_upgrades(true)
	add_to_group("player")

	# Suara langkah Opus (loop 4 langkah) lewat SfxManager; hapus blok ini untuk kembali ke suara langkah bawaan scene
	if walk_sfx != null and is_instance_valid(SfxManager):
		var walk_stream: AudioStream = SfxManager.get_stream("opus_walk")
		if walk_stream != null:
			if walk_stream is AudioStreamOggVorbis:
				(walk_stream as AudioStreamOggVorbis).loop = true
			walk_sfx.stream = walk_stream
			walk_sfx.bus = &"SFX"
			walk_sfx.volume_db = -23.5

	if is_instance_valid(GameState):
		if not GameState.upgrade_purchased.is_connected(_on_upgrade_purchased):
			GameState.upgrade_purchased.connect(_on_upgrade_purchased)
		if GameState.has_signal("shop_inventory_changed") and not GameState.shop_inventory_changed.is_connected(_on_shop_inventory_changed):
			GameState.shop_inventory_changed.connect(_on_shop_inventory_changed)
		if GameState.has_signal("loadout_changed") and not GameState.loadout_changed.is_connected(_on_shop_inventory_changed):
			GameState.loadout_changed.connect(_on_shop_inventory_changed)

	dash_timer.wait_time = dash_duration
	dash_timer.one_shot = true
	dash_timer.timeout.connect(_on_dash_finished)

	dash_cooldown_timer.wait_time = dash_cooldown
	dash_cooldown_timer.one_shot = true

	if anim:
		_base_anim_scale = anim.scale
	_bubble_shield_overlay = BubbleShieldOverlay.new()
	_bubble_shield_overlay.name = "BubbleShieldOverlay"
	_bubble_shield_overlay.visible = false
	add_child(_bubble_shield_overlay)
	if is_instance_valid(GameState) and GameState.bubble_shield_cd_remaining > 0.0:
		_bubble_shield_ready = false
		_bubble_shield_cd = GameState.bubble_shield_cd_remaining
	_configure_animation_loops()
	_sync_active_weapon_scene()
	_update_bubble_shield_visual()
	queue_redraw()


func _apply_upgrades(reset_hp: bool = false) -> void:
	if is_instance_valid(GameState):
		max_health = base_max_health + GameState.get_max_health_bonus()
		dash_cooldown = base_dash_cooldown * GameState.get_dash_cooldown_multiplier()
		speed = base_speed + GameState.get_move_speed_bonus()
		hit_immunity_duration = base_hit_immunity_duration + GameState.get_hit_immunity_bonus()

	if reset_hp:
		health = max_health
	else:
		health = mini(health + 1, max_health)

	if dash_cooldown_timer:
		dash_cooldown_timer.wait_time = dash_cooldown

	health_changed.emit(health)
	queue_redraw()


func sync_speed_from_state() -> void:
	if is_instance_valid(GameState):
		speed = base_speed + GameState.get_move_speed_bonus()


func _on_upgrade_purchased(_upgrade_id: String, _new_level: int) -> void:
	_apply_upgrades(true)


func _on_shop_inventory_changed() -> void:
	var prev_max := max_health
	if is_instance_valid(GameState):
		max_health = base_max_health + GameState.get_max_health_bonus()
		dash_cooldown = base_dash_cooldown * GameState.get_dash_cooldown_multiplier()
		speed = base_speed + GameState.get_move_speed_bonus()
		hit_immunity_duration = base_hit_immunity_duration + GameState.get_hit_immunity_bonus()
	if dash_cooldown_timer:
		dash_cooldown_timer.wait_time = dash_cooldown
	if max_health > prev_max:
		health = mini(health + (max_health - prev_max), max_health)
		health_changed.emit(health)
	elif health > max_health:
		health = max_health
		health_changed.emit(health)
	sync_speed_from_state()
	_sync_active_weapon_scene()
	_update_bubble_shield_visual()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _is_dead or _buried_pose or is_cutscene_locked() or not is_instance_valid(GameState):
		return
	if can_shoot and event.is_action_pressed("change_weapon"):
		if weapon and weapon.has_method("cancel_charge"):
			weapon.cancel_charge()
		GameState.swap_active_weapon()
		get_viewport().set_input_as_handled()
	elif can_shoot and event.is_action_pressed("reload"):
		if weapon and weapon.has_method("start_reload"):
			weapon.start_reload()
		get_viewport().set_input_as_handled()


## Animasi sekali jalan tidak boleh looping.
func _configure_animation_loops() -> void:
	if anim == null or anim.sprite_frames == null:
		return

	var frames := anim.sprite_frames

	for anim_name in frames.get_animation_names():
		var n := String(anim_name)
		var one_shot := n.begins_with("hit") or n.begins_with("dash") or n == "dead" or n == "death"
		frames.set_animation_loop(anim_name, not one_shot)


func _process(delta: float) -> void:
	if camera != null and _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		var decay := _shake_timer / maxf(0.001, _shake_duration)
		var mag := _shake_intensity * decay
		camera.offset = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
		if _shake_timer <= 0.0:
			camera.offset = Vector2.ZERO
			_shake_intensity = 0.0

	# Cooldown item pasif Bubble Shield & Shockwave Fins
	if _shockwave_cd > 0.0:
		_shockwave_cd = maxf(0.0, _shockwave_cd - delta)
	if is_instance_valid(GameState) and GameState.is_gear_equipped("bubble_shield") and not _is_dead:
		_bubble_shield_cd = GameState.bubble_shield_cd_remaining
		if _bubble_shield_cd > 0.0:
			_bubble_shield_ready = false
			if _bubble_shield_overlay and _bubble_shield_overlay.visible:
				_bubble_shield_overlay.visible = false
		else:
			if not _bubble_shield_ready:
				_bubble_shield_ready = true
			_bubble_pulse_time += delta
			_update_bubble_shield_visual()
	elif _bubble_shield_overlay and _bubble_shield_overlay.visible:
		_bubble_shield_overlay.visible = false

	# Efek kedip i-frames halus saat kebal setelah terkena hit (tetap bisa jalan & animasi 4 arah!)
	if anim != null and not _is_dead:
		if _damage_immune:
			_immune_blink_time += delta * 24.0
			var pulse := 0.5 + 0.5 * sin(_immune_blink_time)
			anim.modulate = Color(1.0, 1.0, 1.0, lerpf(0.35, 1.0, pulse))
		elif anim.modulate != Color.WHITE:
			anim.modulate = Color.WHITE


func shake_camera(intensity: float, duration: float = 0.2) -> void:
	if camera == null or intensity <= 0.0 or duration <= 0.0:
		return
	if intensity >= _shake_intensity or _shake_timer <= 0.0:
		_shake_intensity = intensity
		_shake_duration = duration
		_shake_timer = duration


func heal(amount: int) -> int:
	if _is_dead or amount <= 0:
		return 0
	var prev_hp := health
	health = clampi(health + amount, 0, max_health)
	var gained := health - prev_hp
	if gained > 0:
		if is_instance_valid(GameState):
			GameState.player_current_health = maxi(health, 0)
			speed = base_speed + GameState.get_move_speed_bonus()
		health_changed.emit(health)
	return gained


func refill_equipped_weapon_ammo() -> void:
	if weapon and is_instance_valid(weapon) and weapon.has_method("refill_ammo"):
		weapon.refill_ammo()


func sync_equipped_weapon_ammo() -> void:
	if weapon and is_instance_valid(weapon) and weapon.has_method("sync_ammo_from_state"):
		weapon.sync_ammo_from_state()


func set_weapon_equipped_visible(vis: bool) -> void:
	if weapon_pivot:
		weapon_pivot.visible = vis
	if not vis and weapon and weapon.has_method("cancel_charge"):
		weapon.cancel_charge()


func set_buried_pose(buried: bool) -> void:
	_buried_pose = buried
	if buried:
		velocity = Vector2.ZERO
		is_dashing = false
		_stop_walk_sfx()
		if anim and _has_anim("death"):
			anim.play("death")
			anim.frame = maxi(0, anim.sprite_frames.get_frame_count("death") - 2)
			anim.pause()
	else:
		if anim:
			anim.scale = _base_anim_scale
			_play_idle()
	queue_redraw()


func is_cutscene_locked() -> bool:
	return _cutscene_lock_count > 0


func set_cutscene_lock(locked: bool) -> void:
	if locked:
		_cutscene_lock_count += 1
		velocity = Vector2.ZERO
		_stop_walk_sfx()
		if is_dashing:
			is_dashing = false
			if dash_timer:
				dash_timer.stop()
			_disable_dash_collision_exceptions()
		_post_dash_grace_timer = 0.0
		if weapon and is_instance_valid(weapon) and weapon.has_method("cancel_charge"):
			weapon.cancel_charge()
		if not _is_dead:
			_play_idle()
	else:
		_cutscene_lock_count = maxi(0, _cutscene_lock_count - 1)


func _physics_process(delta: float) -> void:
	if _is_dead or _buried_pose:
		velocity = Vector2.ZERO
		return

	if _post_dash_grace_timer > 0.0:
		_post_dash_grace_timer = maxf(0.0, _post_dash_grace_timer - delta)

	if is_cutscene_locked():
		velocity = Vector2.ZERO
		_stop_walk_sfx()
		if not _hit_lock:
			_play_idle()
		return

	if not can_move:
		velocity = Vector2.ZERO
		move_and_slide()
		_stop_walk_sfx()
		_update_aim()
		_aim_weapon()
		_update_animation()
		return

	_update_aim()

	if is_dashing:
		velocity = dash_direction * dash_speed
		_dash_afterimage_timer += delta
		if _dash_afterimage_timer >= 0.032:
			_dash_afterimage_timer = 0.0
			_spawn_dash_afterimage()
	else:
		_handle_movement(delta)

		if can_dash and Input.is_action_just_pressed("dash"):
			_start_dash()

	move_and_slide()
	_update_walk_sfx()
	_update_footstep_bubbles(delta)

	_aim_weapon()
	_update_animation()

	if weapon:
		var holding_fire := can_shoot and Input.is_action_pressed("shoot") and not is_dashing
		if weapon.has_method("update_trigger"):
			weapon.update_trigger(holding_fire, delta)
		elif holding_fire:
			weapon.shoot()


# ---------- Bidikan ----------

func _update_aim() -> void:
	var to_mouse := get_global_mouse_position() - global_position

	if to_mouse.length() > 1.0:
		aim_dir = to_mouse.normalized()

	var want_horizontal: bool

	if facing_dir.x != 0.0:
		want_horizontal = not (absf(aim_dir.y) > absf(aim_dir.x) + FACING_HYSTERESIS)
	else:
		want_horizontal = absf(aim_dir.x) > absf(aim_dir.y) + FACING_HYSTERESIS

	if want_horizontal:
		facing_dir = Vector2.RIGHT if aim_dir.x >= 0.0 else Vector2.LEFT
	else:
		facing_dir = Vector2.DOWN if aim_dir.y >= 0.0 else Vector2.UP


func _aim_weapon() -> void:
	var angle := (get_global_mouse_position() - global_position).angle()
	weapon_pivot.rotation = angle
	weapon_pivot.scale.y = -1.0 if absf(angle) > PI / 2.0 else 1.0
	# Sort kedalaman senjata agar berada di belakang badan saat membidik ke atas
	if facing_dir == Vector2.UP:
		weapon_pivot.z_index = -1
		weapon_pivot.position = Vector2(0.0, 12.0)
	else:
		weapon_pivot.z_index = 1
		weapon_pivot.position = Vector2(0.0, 22.0)


# ---------- Senjata ----------

func _sync_active_weapon_scene() -> void:
	var target_id := GameState.get_active_weapon_id() if (is_instance_valid(GameState) and GameState.has_method("get_active_weapon_id")) else "ink_carbine"
	if target_id == _equipped_weapon_id and is_instance_valid(weapon):
		return

	var target_scene: PackedScene = weapon_scene
	var scene_path := WeaponCatalog.get_weapon_scene_path(target_id)
	if not scene_path.is_empty() and ResourceLoader.exists(scene_path):
		var loaded := load(scene_path) as PackedScene
		if loaded:
			target_scene = loaded

	_equipped_weapon_id = target_id
	_equip_weapon(target_scene)


func _equip_weapon(scene: PackedScene) -> void:
	if weapon:
		weapon.queue_free()
		weapon = null

	if scene == null:
		return

	weapon = scene.instantiate()
	weapon.position = weapon_offset
	weapon_pivot.add_child(weapon)
	_squash_stretch(Vector2(1.08, 0.93), 0.06, 0.12)


# ---------- Gerakan ----------

func _handle_movement(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var speed_mult := lobby_speed_multiplier
	if enable_combat_slow and weapon and weapon.has_method("get_move_speed_multiplier"):
		speed_mult *= weapon.get_move_speed_multiplier()

	if input_dir != Vector2.ZERO:
		var target_speed := speed * speed_mult * _get_backpedal_factor(input_dir)
		velocity = velocity.move_toward(input_dir * target_speed, acceleration * speed_mult * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * speed_mult * delta)


func _get_backpedal_factor(input_dir: Vector2) -> float:
	if not enable_combat_slow:
		return 1.0
	if slow_only_while_shooting and not Input.is_action_pressed("shoot"):
		return 1.0

	var dot := input_dir.normalized().dot(aim_dir)
	var backward_amount := clampf(-dot, 0.0, 1.0)
	var backpedal_bonus := GameState.get_backpedal_speed_bonus() if (is_instance_valid(GameState) and GameState.has_method("get_backpedal_speed_bonus")) else 0.0
	var eff_backpedal := clampf(backpedal_speed_multiplier + backpedal_bonus, 0.1, 0.90)

	return lerpf(1.0, eff_backpedal, backward_amount)


func _update_walk_sfx() -> void:
	if walk_sfx == null:
		return

	var should_play := velocity.length() >= 10.0 and not is_dashing and not _hit_lock and not _is_dead

	if should_play:
		if not walk_sfx.playing:
			walk_sfx.play()
	else:
		_stop_walk_sfx()


func _stop_walk_sfx() -> void:
	if walk_sfx != null and walk_sfx.playing:
		walk_sfx.stop()


# ---------- Dash ----------

func _enable_dash_collision_exceptions() -> void:
	_dash_collision_exceptions.clear()

	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy is CollisionObject2D and is_instance_valid(enemy):
			add_collision_exception_with(enemy)
			_dash_collision_exceptions.append(enemy)


func _disable_dash_collision_exceptions() -> void:
	for enemy in _dash_collision_exceptions:
		if is_instance_valid(enemy):
			remove_collision_exception_with(enemy)

	_dash_collision_exceptions.clear()


func _start_dash() -> void:
	if not dash_cooldown_timer.is_stopped():
		return

	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")

	if input_dir == Vector2.ZERO:
		dash_direction = aim_dir
	else:
		dash_direction = input_dir.normalized()

	# Abaikan collision fisik dengan musuh selama dash.
	_enable_dash_collision_exceptions()

	if weapon and weapon.has_method("cancel_charge"):
		weapon.cancel_charge()

	is_dashing = true
	_dash_afterimage_timer = 0.0
	_stop_walk_sfx()

	if dash_sfx != null:
		dash_sfx.play()

	dash_timer.start()
	dash_cooldown_timer.start()

	_hit_token += 1
	_hit_lock = false
	_spawn_dash_burst_bubbles()
	_spawn_dash_afterimage()
	_trigger_shockwave_fins()
	_squash_stretch(Vector2(1.22, 0.82), 0.05, 0.14)
	_play_dash_anim()
	queue_redraw()


func _on_dash_finished() -> void:
	is_dashing = false
	velocity = velocity.limit_length(speed)
	_post_dash_grace_timer = 0.10
	_disable_dash_collision_exceptions()
	_squash_stretch(Vector2(0.90, 1.12), 0.05, 0.12)
	queue_redraw()


func _play_dash_anim() -> void:
	var dash_anim := _dir_anim("dash", _to_cardinal(dash_direction))

	if dash_anim == "":
		return

	var scale_factor := 1.0

	if dash_duration > 0.0:
		scale_factor = _anim_length(dash_anim) / dash_duration

	_play_anim(dash_anim, false, scale_factor, true)


# ---------- Animasi ----------

func _update_animation() -> void:
	if _is_dead or is_dashing or _hit_lock:
		return

	if velocity.length() < 10.0:
		_play_idle()
		return

	var backwards := false

	if enable_combat_slow and reverse_walk_anim_when_backpedal:
		backwards = velocity.normalized().dot(aim_dir) < -0.5

	var walk_anim := _walk_anim_name(_dir_name(facing_dir))

	if walk_anim != "":
		var walk_speed_scale := 1.0
		if backwards:
			walk_speed_scale *= 0.85
		_play_anim(walk_anim, backwards, walk_speed_scale)


func _play_idle() -> void:
	var directional := "idle_" + _dir_name(facing_dir)

	if _has_anim(directional):
		_play_anim(directional)
	elif _has_anim("idle"):
		_play_anim("idle")


func _walk_anim_name(dir_name: String) -> String:
	if _has_anim("walk_" + dir_name):
		return "walk_" + dir_name

	if _has_anim(dir_name):
		return dir_name

	return ""


func _dir_anim(prefix: String, dir: Vector2) -> String:
	var directional := prefix + "_" + _dir_name(dir)

	if _has_anim(directional):
		return directional

	if _has_anim(prefix):
		return prefix

	return ""


func _dir_name(dir: Vector2) -> String:
	if dir == Vector2.UP:
		return "up"

	if dir == Vector2.DOWN:
		return "down"

	if dir == Vector2.LEFT:
		return "left"

	return "right"


func _to_cardinal(dir: Vector2) -> Vector2:
	if absf(dir.x) >= absf(dir.y):
		return Vector2.RIGHT if dir.x >= 0.0 else Vector2.LEFT

	return Vector2.DOWN if dir.y >= 0.0 else Vector2.UP


func _has_anim(anim_name: String) -> bool:
	return anim != null and anim.sprite_frames != null and anim.sprite_frames.has_animation(anim_name)


func _anim_length(anim_name: String) -> float:
	if not _has_anim(anim_name):
		return 0.4

	var frames := anim.sprite_frames
	var fps := frames.get_animation_speed(anim_name)

	if fps <= 0.0:
		return 0.4

	var total := 0.0

	for i in frames.get_frame_count(anim_name):
		total += frames.get_frame_duration(anim_name, i)

	return total / fps


func _play_anim(anim_name: String, backwards: bool = false, speed_factor: float = 1.0, force_restart: bool = false) -> void:
	if not _has_anim(anim_name):
		return

	if not force_restart and anim.animation == anim_name and anim.is_playing() and _anim_backwards == backwards:
		anim.speed_scale = speed_factor
		return

	_anim_backwards = backwards
	anim.speed_scale = speed_factor

	if backwards:
		anim.play_backwards(anim_name)
	else:
		anim.play(anim_name)


# ---------- Damage ----------

func take_damage(amount: int) -> void:
	if is_cutscene_locked():
		return

	if amount <= 0 or health <= 0 or _is_dead:
		return

	if is_dashing or _post_dash_grace_timer > 0.0:
		if is_instance_valid(AchievementManager):
			AchievementManager.on_dash_dodge()
		return

	if _damage_immune:
		return

	# Item pasif Bubble Shield: serap 1 serangan penuh lalu cooldown 60 detik (persisten antar-stage)
	if is_instance_valid(GameState) and GameState.is_gear_equipped("bubble_shield") and _bubble_shield_ready:
		_bubble_shield_ready = false
		_bubble_shield_cd = BUBBLE_SHIELD_COOLDOWN
		GameState.bubble_shield_cd_remaining = BUBBLE_SHIELD_COOLDOWN
		_damage_immune = true
		_immunity_token += 1
		_start_damage_immunity(_immunity_token, 0.55)
		DamageNumber.spawn_shield_block(self)
		_spawn_shockwave_ring(76.0, Color(0.45, 0.96, 1.0, 1.0))
		if dash_sfx != null:
			dash_sfx.play()
		shake_camera(4.0, 0.14)
		_update_bubble_shield_visual()
		return

	_damage_immune = true
	_immunity_token += 1
	_start_damage_immunity(_immunity_token)

	health = maxi(0, health - amount)
	if is_instance_valid(GameState):
		GameState.run_damage_taken += amount
		GameState.player_current_health = health
		speed = base_speed + GameState.get_move_speed_bonus()

	if hit_sfx != null:
		hit_sfx.play()
	shake_camera(8.5, 0.22)

	health_changed.emit(health)

	if health <= 0:
		_die()
	else:
		_play_hit_anim()


func _start_damage_immunity(token: int, duration_override: float = -1.0) -> void:
	_immune_blink_time = 0.0
	var wait_sec := duration_override if duration_override > 0.0 else hit_immunity_duration
	await get_tree().create_timer(wait_sec, false).timeout

	if not is_instance_valid(self):
		return

	if token == _immunity_token and not _is_dead:
		_damage_immune = false
		if anim:
			anim.modulate = Color.WHITE


func _play_hit_anim() -> void:
	var hit_anim := _dir_anim("hit", facing_dir)

	if hit_anim == "":
		return

	_hit_token += 1
	var token := _hit_token

	_hit_lock = true
	_squash_stretch(Vector2(1.18, 0.84), 0.05, 0.14)
	_play_anim(hit_anim, false, 1.0, true)

	await get_tree().create_timer(_anim_length(hit_anim), false).timeout

	if is_instance_valid(self) and not _is_dead and token == _hit_token:
		_hit_lock = false


func _die() -> void:
	_is_dead = true
	_stop_walk_sfx()
	if is_instance_valid(SfxManager):
		SfxManager.play("player_death", -6.0, 0.96, 1.04)

	is_dashing = false
	_post_dash_grace_timer = 0.0
	_disable_dash_collision_exceptions()

	_hit_lock = false
	velocity = Vector2.ZERO
	dash_timer.stop()

	if weapon and weapon.has_method("cancel_charge"):
		weapon.cancel_charge()

	if weapon_pivot:
		weapon_pivot.visible = false

	for child in get_children():
		if child is CollisionShape2D:
			child.set_deferred("disabled", true)

	var death_anim := "death" if _has_anim("death") else ("dead" if _has_anim("dead") else "")
	if anim:
		anim.modulate = Color.WHITE
		anim.scale = _base_anim_scale
	_update_bubble_shield_visual()
	queue_redraw()
	if death_anim != "":
		_play_anim(death_anim, false, 1.0, true)
		await get_tree().create_timer(_anim_length(death_anim) + death_pause, false).timeout
	else:
		await get_tree().create_timer(death_pause, false).timeout

	if not is_instance_valid(self):
		return

	var has_stage_listener := died.get_connections().size() > 0
	died.emit()

	if not has_stage_listener:
		StageManager.return_to_lobby()

	queue_free()


# ---------- Visual Juice: Shadow, Dash Afterimage, Bubbles, Squash-Stretch ----------

func _squash_stretch(mult: Vector2, in_time: float = 0.06, out_time: float = 0.14) -> void:
	if anim == null or not is_instance_valid(anim):
		return
	if _squash_tween and _squash_tween.is_valid():
		_squash_tween.kill()
	_squash_tween = create_tween()
	var stretched := Vector2(_base_anim_scale.x * mult.x, _base_anim_scale.y * mult.y)
	_squash_tween.tween_property(anim, "scale", stretched, in_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_squash_tween.tween_property(anim, "scale", _base_anim_scale, out_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _spawn_dash_afterimage() -> void:
	if anim == null or anim.sprite_frames == null:
		return
	if not anim.sprite_frames.has_animation(anim.animation):
		return
	var tex := anim.sprite_frames.get_frame_texture(anim.animation, anim.frame)
	if tex == null:
		return
	var scene_root := get_tree().current_scene
	if scene_root == null:
		return

	var ghost := Sprite2D.new()
	ghost.texture = tex
	ghost.global_position = anim.global_position
	ghost.global_scale = anim.global_scale
	ghost.flip_h = anim.flip_h
	ghost.z_index = z_index - 1
	ghost.modulate = Color(0.38, 0.92, 1.0, 0.52)
	scene_root.add_child(ghost)

	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.22).set_ease(Tween.EASE_OUT)
	tw.tween_callback(ghost.queue_free)


func _spawn_dash_burst_bubbles() -> void:
	var scene_root := get_tree().current_scene
	if scene_root == null:
		return
	for i in range(6):
		var b := WaterBubbleVFX.new()
		var spread_ang: float = dash_direction.angle() + PI + randf_range(-0.75, 0.75)
		b.global_position = global_position + Vector2(randf_range(-14.0, 14.0), randf_range(12.0, 38.0))
		b.drift = Vector2.RIGHT.rotated(spread_ang) * randf_range(55.0, 120.0) + Vector2(0.0, -25.0)
		b.radius = randf_range(4.5, 8.5)
		b.duration = randf_range(0.32, 0.50)
		scene_root.add_child(b)


func _update_footstep_bubbles(delta: float) -> void:
	if _is_dead or is_dashing or velocity.length() < 40.0:
		return
	_step_bubble_timer += delta
	if _step_bubble_timer < 0.16:
		return
	_step_bubble_timer = 0.0
	var scene_root := get_tree().current_scene
	if scene_root == null:
		return
	var b := WaterBubbleVFX.new()
	b.global_position = global_position + Vector2(randf_range(-16.0, 16.0), 46.0)
	b.drift = -velocity.normalized() * 24.0 + Vector2(randf_range(-12.0, 12.0), -28.0)
	b.radius = randf_range(3.0, 5.2)
	b.duration = 0.36
	b.tint = Color(0.62, 0.94, 1.0, 0.58)
	scene_root.add_child(b)


func _spawn_shockwave_ring(radius_px: float, tint: Color) -> void:
	var scene_root := get_tree().current_scene
	if scene_root == null:
		return
	var ring := ShockwaveRingVFX.new()
	ring.max_radius = radius_px
	ring.tint = tint
	ring.global_position = global_position
	scene_root.add_child(ring)


func _trigger_shockwave_fins() -> void:
	if not can_shoot or _shockwave_cd > 0.0:
		return
	if not (is_instance_valid(GameState) and GameState.is_gear_equipped("shockwave_fins")):
		return
	_shockwave_cd = SHOCKWAVE_FINS_COOLDOWN
	_spawn_shockwave_ring(SHOCKWAVE_FINS_RADIUS, Color(0.32, 0.90, 1.0, 1.0))

	var dmg_mult: float = GameState.get_attack_damage_multiplier() if (is_instance_valid(GameState) and GameState.has_method("get_attack_damage_multiplier")) else 1.0
	var shockwave_dmg: int = maxi(1, roundi(float(SHOCKWAVE_FINS_DAMAGE) * dmg_mult))

	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(enemy) or not (enemy is Node2D):
			continue
		if ("_is_dying" in enemy and bool(enemy.get("_is_dying"))) or ("_is_dead" in enemy and bool(enemy.get("_is_dead"))):
			continue
		if "current_health" in enemy and int(enemy.get("current_health")) <= 0:
			continue
		var enemy_node := enemy as Node2D
		var enemy_hit_radius := _estimate_enemy_hit_radius(enemy_node)
		if enemy_node.global_position.distance_to(global_position) > SHOCKWAVE_FINS_RADIUS + enemy_hit_radius:
			continue
		var is_phase_tr := "_is_phase_transitioning" in enemy_node and bool(enemy_node.get("_is_phase_transitioning"))
		if is_phase_tr:
			continue
		var is_imm := "_is_invulnerable" in enemy_node and bool(enemy_node.get("_is_invulnerable"))
		if not is_imm and enemy_node.has_method("is_in_player_vision") and not bool(enemy_node.call("is_in_player_vision")):
			is_imm = true
		if is_imm:
			DamageNumber.spawn_immune(enemy_node)
			continue
		if enemy_node.has_method("take_damage"):
			DamageNumber.spawn_damage(enemy_node, shockwave_dmg, "normal")
			enemy_node.take_damage(shockwave_dmg)
		if is_instance_valid(enemy_node) and not enemy_node.is_in_group("boss") and ("knockback" in enemy_node):
			var push_dir := global_position.direction_to(enemy_node.global_position)
			enemy_node.knockback = push_dir * 260.0


func _estimate_enemy_hit_radius(enemy_node: Node2D) -> float:
	if enemy_node == null or not is_instance_valid(enemy_node):
		return 0.0
	var cs := enemy_node.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs == null or cs.shape == null:
		return 36.0 if enemy_node.is_in_group("boss") else 14.0
	var s := cs.global_scale.abs()
	var max_s := maxf(s.x, s.y)
	if cs.shape is CircleShape2D:
		return (cs.shape as CircleShape2D).radius * max_s
	if cs.shape is CapsuleShape2D:
		var cap := cs.shape as CapsuleShape2D
		return maxf(cap.radius, cap.height * 0.5) * max_s
	if cs.shape is RectangleShape2D:
		var sz := (cs.shape as RectangleShape2D).size
		return maxf(sz.x, sz.y) * 0.5 * max_s
	return 24.0


func _update_bubble_shield_visual() -> void:
	if _bubble_shield_overlay == null or not is_instance_valid(_bubble_shield_overlay):
		return
	var show_shield := (
		not _is_dead
		and _bubble_shield_ready
		and is_instance_valid(GameState)
		and GameState.is_gear_equipped("bubble_shield")
	)
	_bubble_shield_overlay.visible = show_shield
	if show_shield:
		_bubble_shield_overlay.pulse_time = _bubble_pulse_time
		_bubble_shield_overlay.queue_redraw()


func _draw() -> void:
	if _is_dead:
		return
	# Bayangan lantai oval lembut di bawah tentakel Opus
	var sx: float = 0.85 if is_dashing else 1.0
	var sy: float = 0.34 if is_dashing else 0.38
	var shadow_col := Color(0.03, 0.05, 0.12, 0.36)
	draw_set_transform(Vector2(0.0, 58.0), 0.0, Vector2(sx, sy))
	draw_circle(Vector2.ZERO, 38.0, shadow_col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
