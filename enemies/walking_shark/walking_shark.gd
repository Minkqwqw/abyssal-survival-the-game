class_name WalkingShark
extends BaseEnemy

enum State { CHASE, WINDUP, DASH, RECOVER, DEAD }

@export_group("Dash Attack")
@export var attack_trigger_range: float = 260.0
@export var attack_cooldown: float = 2.6
@export var windup_duration: float = 0.75
@export var dash_distance: float = 290.0
@export var dash_speed: float = 620.0
@export var dash_width: float = 64.0
@export var dash_damage: int = 2
@export var recover_duration: float = 0.4

@onready var anim: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var attack_area: Area2D = get_node_or_null("AttackArea")

var current_state: State = State.CHASE
var _attack_cd_timer: float = 0.8
var _windup_timer: float = 0.0
var _dash_timer: float = 0.0
var _recover_timer: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _dash_hit_dealt: bool = false
var _telegraph_active: bool = false
var _is_hit_anim: bool = false
var _hit_token: int = 0
var _base_modulate: Color = Color.WHITE
var _anim_time: float = 0.0
var _base_sprite_pos: Vector2 = Vector2(0.0, -4.0)
var _base_sprite_scale: Vector2 = Vector2(0.42, 0.42)
var _afterimage_timer: float = 0.0
var _recover_squash: float = 0.0


func _init() -> void:
	max_health = 120
	speed = 115.0
	contact_damage = 1
	knockback_strength = 42.0
	currency_reward = 4
	detection_range = 420.0


func _ready() -> void:
	super._ready()
	move_sfx_key = "move_walking_shark"
	move_sfx_interval = 0.62
	move_sfx_volume_db = -16.5

	if is_instance_valid(GameState):
		dash_damage = GameState.scale_damage(dash_damage)
		dash_speed = GameState.scale_enemy_speed(dash_speed)

	_configure_animations()

	if anim:
		_base_modulate = anim.modulate
		_base_sprite_pos = anim.position
		_base_sprite_scale = anim.scale
		_play_anim(&"idle")

	if attack_area:
		attack_area.collision_layer = 0
		attack_area.collision_mask = 2
		attack_area.monitoring = false
		if not attack_area.body_entered.is_connected(_on_attack_area_body_entered):
			attack_area.body_entered.connect(_on_attack_area_body_entered)


func _configure_animations() -> void:
	if anim == null or anim.sprite_frames == null:
		return
	var frames := anim.sprite_frames
	for one_shot in [&"ready", &"hit", &"death"]:
		if frames.has_animation(one_shot):
			frames.set_animation_loop(one_shot, false)
	for looping in [&"idle", &"walk", &"attack"]:
		if frames.has_animation(looping):
			frames.set_animation_loop(looping, true)


func _physics_process(delta: float) -> void:
	if current_state == State.DEAD:
		velocity = Vector2.ZERO
		return

	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		if player == null or not is_instance_valid(player):
			return

	if not is_aggro:
		_check_aggro_conditions()

	if not is_aggro:
		velocity = knockback
		knockback = knockback.move_toward(Vector2.ZERO, 1150.0 * delta)
		move_and_slide()
		_play_anim(&"idle")
		_update_procedural_anim(delta)
		return

	_attack_cd_timer = maxf(_attack_cd_timer - delta, 0.0)

	match current_state:
		State.CHASE:
			_process_chase(delta)
		State.WINDUP:
			_process_windup(delta)
		State.DASH:
			_process_dash(delta)
		State.RECOVER:
			_process_recover(delta)

	knockback = knockback.move_toward(Vector2.ZERO, 1150.0 * delta)
	move_and_slide()

	if current_state == State.CHASE:
		_check_contact_damage()
	elif current_state == State.DASH:
		_check_dash_hit()

	_update_procedural_anim(delta)


func _process_chase(_delta: float) -> void:
	var to_player := player.global_position - global_position
	var dist := to_player.length()
	var dir := to_player.normalized() if dist > 0.001 else Vector2.RIGHT

	_face_direction(dir)
	velocity = dir * get_effective_speed() + knockback

	if not _is_hit_anim:
		_play_anim(&"walk")

	if not _grace_active and _attack_cd_timer <= 0.0 and dist <= attack_trigger_range:
		_start_windup(dir)


func _start_windup(dir: Vector2) -> void:
	current_state = State.WINDUP
	_dash_dir = dir.normalized() if dir.length() > 0.001 else Vector2.RIGHT
	_windup_timer = windup_duration
	_telegraph_active = true
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO

	_face_direction(_dash_dir)
	_play_anim(&"ready", true)
	queue_redraw()


func _process_windup(delta: float) -> void:
	velocity = knockback * 0.25
	_windup_timer = maxf(_windup_timer - delta, 0.0)
	queue_redraw()

	if _windup_timer <= 0.0:
		_start_dash()


func _start_dash() -> void:
	current_state = State.DASH
	_telegraph_active = false
	_dash_hit_dealt = false
	_dash_timer = dash_distance / maxf(dash_speed, 1.0)
	knockback = Vector2.ZERO
	queue_redraw()

	_face_direction(_dash_dir)
	_play_anim(&"attack", true)
	if is_instance_valid(SfxManager):
		SfxManager.play("enemy_lunge", -12.5, 0.80, 0.94, 120)

	if attack_area:
		attack_area.position = _dash_dir * 26.0
		attack_area.monitoring = true


func _process_dash(delta: float) -> void:
	velocity = _dash_dir * dash_speed
	_dash_timer -= delta
	_afterimage_timer += delta
	if _afterimage_timer >= 0.038:
		_afterimage_timer = 0.0
		_spawn_dash_afterimage()
	if _dash_timer <= 0.0:
		_start_recover()


func _start_recover() -> void:
	current_state = State.RECOVER
	_recover_timer = recover_duration
	_recover_squash = 1.0
	_attack_cd_timer = attack_cooldown
	velocity = Vector2.ZERO
	if attack_area:
		attack_area.monitoring = false
	_play_anim(&"idle")


func _update_procedural_anim(delta: float) -> void:
	if anim == null or current_state == State.DEAD:
		return
	_anim_time += delta
	_recover_squash = maxf(_recover_squash - delta * 4.5, 0.0)

	var target_pos := _base_sprite_pos
	var target_scale := _base_sprite_scale
	var target_rot := 0.0

	if not is_aggro:
		var breath := sin(_anim_time * 3.8)
		target_scale = Vector2(_base_sprite_scale.x * (1.0 + breath * 0.025), _base_sprite_scale.y * (1.0 - breath * 0.025))
		target_pos.y += breath * 1.8
	elif current_state == State.WINDUP:
		var prog := clampf(1.0 - (_windup_timer / maxf(0.05, windup_duration)), 0.0, 1.0)
		var tremor := sin(_anim_time * 55.0) * (1.5 + prog * 2.5)
		target_scale = Vector2(_base_sprite_scale.x * lerpf(0.95, 0.86, prog), _base_sprite_scale.y * lerpf(1.04, 1.14, prog))
		target_pos += Vector2(tremor, 4.5 * prog)
	elif current_state == State.DASH:
		target_scale = Vector2(_base_sprite_scale.x * 1.18, _base_sprite_scale.y * 0.86)
		var pitch := clampf(_dash_dir.y * 0.24, -0.24, 0.24)
		target_rot = -pitch if anim.flip_h else pitch
		target_pos.y -= 3.0
	elif current_state == State.RECOVER:
		var sq := _recover_squash
		target_scale = Vector2(_base_sprite_scale.x * (1.0 + sq * 0.14), _base_sprite_scale.y * (1.0 - sq * 0.12))
		target_pos.y += sq * 4.0
	else:
		# CHASE: langkah lari quadruped ritmis dengan ayunan tubuh dan kemiringan arah
		var spd_ratio := clampf(velocity.length() / maxf(1.0, speed), 0.0, 1.4)
		var stride := sin(_anim_time * 11.5)
		var bounce := absf(stride) * 6.5 * spd_ratio
		target_pos.y -= bounce
		target_scale = Vector2(
			_base_sprite_scale.x * (1.0 + stride * 0.045 * spd_ratio),
			_base_sprite_scale.y * (1.0 - stride * 0.035 * spd_ratio)
		)
		var tilt := clampf(velocity.y / maxf(1.0, speed), -1.0, 1.0) * 0.12 * spd_ratio
		target_rot = (-tilt if anim.flip_h else tilt) + cos(_anim_time * 11.5) * 0.04 * spd_ratio

	anim.position = anim.position.lerp(target_pos, clampf(delta * 18.0, 0.0, 1.0))
	anim.scale = anim.scale.lerp(target_scale, clampf(delta * 16.0, 0.0, 1.0))
	anim.rotation = lerpf(anim.rotation, target_rot, clampf(delta * 14.0, 0.0, 1.0))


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
	ghost.global_rotation = anim.global_rotation
	ghost.flip_h = anim.flip_h
	ghost.z_index = z_index - 1
	ghost.modulate = Color(0.32, 1.0, 0.48, 0.45)
	scene_root.add_child(ghost)
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.22).set_ease(Tween.EASE_OUT)
	tw.tween_callback(ghost.queue_free)


func _process_recover(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
	_recover_timer -= delta
	if _recover_timer <= 0.0:
		current_state = State.CHASE


func _check_dash_hit() -> void:
	if _dash_hit_dealt or _grace_active:
		return
	if attack_area != null:
		for body in attack_area.get_overlapping_bodies():
			if body.is_in_group("player") and body.has_method("take_damage"):
				body.take_damage(dash_damage)
				_dash_hit_dealt = true
				return
	if hit_area != null:
		for body in hit_area.get_overlapping_bodies():
			if body.is_in_group("player") and body.has_method("take_damage"):
				body.take_damage(dash_damage)
				_dash_hit_dealt = true
				return


func _on_attack_area_body_entered(body: Node2D) -> void:
	if current_state != State.DASH or _dash_hit_dealt or _grace_active:
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(dash_damage)
		_dash_hit_dealt = true


func _face_direction(dir: Vector2) -> void:
	if anim and absf(dir.x) > 0.05:
		# Sprite WalkingShark menghadap KANAN secara default
		anim.flip_h = dir.x < 0.0


func _play_anim(anim_name: StringName, force_restart: bool = false) -> void:
	if anim == null or anim.sprite_frames == null:
		return
	if not anim.sprite_frames.has_animation(anim_name):
		return
	if not force_restart and anim.animation == anim_name and anim.is_playing():
		return
	anim.play(anim_name)


func take_damage(amount: int) -> void:
	if current_state == State.DEAD or current_health <= 0:
		return

	if not is_aggro:
		aggro()

	current_health -= amount

	if player and is_instance_valid(player) and current_state == State.CHASE:
		knockback = player.global_position.direction_to(global_position) * knockback_strength

	_flash_shark()

	if current_health <= 0:
		die()
	elif current_state == State.CHASE:
		_play_hit_brief()


func _flash_shark() -> void:
	if anim == null:
		return
	_is_flashing = true
	var cur_a := anim.modulate.a
	anim.modulate = Color(1.0, 0.35, 0.35, cur_a)
	await get_tree().create_timer(0.1, false).timeout
	if is_instance_valid(self):
		_is_flashing = false
		_update_hazard_visual_tint()


func _play_hit_brief() -> void:
	_hit_token += 1
	var token := _hit_token
	_is_hit_anim = true
	_play_anim(&"hit", true)
	await get_tree().create_timer(0.12, false).timeout
	if is_instance_valid(self) and token == _hit_token:
		_is_hit_anim = false


func die() -> void:
	if current_state == State.DEAD:
		return
	current_state = State.DEAD
	_telegraph_active = false
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	queue_redraw()

	if attack_area:
		attack_area.set_deferred("monitoring", false)
	if hit_area:
		hit_area.set_deferred("monitoring", false)
	for child in get_children():
		if child is CollisionShape2D:
			child.set_deferred("disabled", true)

	if is_instance_valid(GameState):
		if currency_reward > 0:
			GameState.add_currency(currency_reward)
		if GameState.has_method("on_enemy_killed"):
			GameState.on_enemy_killed()

	if anim and anim.sprite_frames and anim.sprite_frames.has_animation(&"death"):
		anim.position = _base_sprite_pos
		anim.scale = _base_sprite_scale
		anim.rotation = 0.0
		_play_anim(&"death", true)
		var fps := anim.sprite_frames.get_animation_speed(&"death")
		var fcnt := anim.sprite_frames.get_frame_count(&"death")
		var dur := (float(fcnt) / fps) if fps > 0.0 else 0.7
		await get_tree().create_timer(clampf(dur, 0.25, 1.6), false).timeout

	if is_instance_valid(self):
		_spawn_death_fx()
		queue_free()


func _draw() -> void:
	if current_state != State.DEAD:
		# Bayangan oval memanjang di bawah tubuh Walking Shark
		var lift := clampf((_base_sprite_pos.y - (anim.position.y if anim else 0.0)) * 0.02, -0.1, 0.2)
		draw_set_transform(Vector2(0.0, 32.0), 0.0, Vector2(1.0 - lift * 0.4, 0.26))
		draw_circle(Vector2.ZERO, 76.0, Color(0.02, 0.05, 0.10, 0.36))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if not _telegraph_active or windup_duration <= 0.0:
		return

	var progress := clampf(1.0 - (_windup_timer / windup_duration), 0.0, 1.0)
	var forward := _dash_dir.normalized()
	var perp := Vector2(-forward.y, forward.x)

	var half_w := dash_width * 0.5
	var curr_half_w := lerpf(6.0, half_w, progress)

	# Area target serangan dash penuh (garis tepi merah)
	var outer_pts := PackedVector2Array([
		perp * half_w,
		forward * dash_distance + perp * half_w,
		forward * dash_distance - perp * half_w,
		-perp * half_w,
	])
	draw_colored_polygon(outer_pts, Color(1.0, 0.18, 0.12, 0.14))

	# Indikator timing serangan yang melebar hingga menyentuh batas merah
	var inner_pts := PackedVector2Array([
		perp * curr_half_w,
		forward * dash_distance + perp * curr_half_w,
		forward * dash_distance - perp * curr_half_w,
		-perp * curr_half_w,
	])
	draw_colored_polygon(inner_pts, Color(1.0, 0.25, 0.15, 0.30))

	var outline_pts := PackedVector2Array([
		outer_pts[0], outer_pts[1], outer_pts[2], outer_pts[3], outer_pts[0]
	])
	draw_polyline(outline_pts, Color(1.0, 0.35, 0.2, 0.9), 3.0)
