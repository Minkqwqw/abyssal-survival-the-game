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


func _ready() -> void:
	max_health = 120
	speed = 115.0
	contact_damage = 1
	knockback_strength = 120.0
	currency_reward = 4
	detection_range = 420.0

	super._ready()

	if is_instance_valid(GameState):
		dash_damage = GameState.scale_damage(dash_damage)

	_configure_animations()

	if anim:
		_base_modulate = anim.modulate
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
	for one_shot in [&"ready", &"attack", &"hit", &"death"]:
		if frames.has_animation(one_shot):
			frames.set_animation_loop(one_shot, false)
	for looping in [&"idle", &"walk"]:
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
		knockback = knockback.move_toward(Vector2.ZERO, 800.0 * delta)
		move_and_slide()
		_play_anim(&"idle")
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

	knockback = knockback.move_toward(Vector2.ZERO, 800.0 * delta)
	move_and_slide()

	if current_state == State.CHASE:
		_check_contact_damage()
	elif current_state == State.DASH:
		_check_dash_hit()


func _process_chase(_delta: float) -> void:
	var to_player := player.global_position - global_position
	var dist := to_player.length()
	var dir := to_player.normalized() if dist > 0.001 else Vector2.RIGHT

	_face_direction(dir)
	velocity = dir * speed + knockback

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

	if attack_area:
		attack_area.position = _dash_dir * 26.0
		attack_area.monitoring = true


func _process_dash(delta: float) -> void:
	velocity = _dash_dir * dash_speed
	_dash_timer -= delta
	if _dash_timer <= 0.0:
		_start_recover()


func _start_recover() -> void:
	current_state = State.RECOVER
	_recover_timer = recover_duration
	_attack_cd_timer = attack_cooldown
	velocity = Vector2.ZERO
	if attack_area:
		attack_area.monitoring = false
	_play_anim(&"idle")


func _process_recover(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
	_recover_timer -= delta
	if _recover_timer <= 0.0:
		current_state = State.CHASE


func _check_dash_hit() -> void:
	if _dash_hit_dealt or _grace_active or attack_area == null:
		return
	for body in attack_area.get_overlapping_bodies():
		if body.is_in_group("player") and body.has_method("take_damage"):
			body.take_damage(dash_damage)
			_dash_hit_dealt = true
			break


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
	anim.modulate = Color(1.0, 0.35, 0.35, 1.0)
	var tween := create_tween()
	tween.tween_property(anim, "modulate", _base_modulate, 0.1)


func _play_hit_brief() -> void:
	_hit_token += 1
	var token := _hit_token
	_is_hit_anim = true
	_play_anim(&"hit", true)
	await get_tree().create_timer(0.25).timeout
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

	if is_instance_valid(GameState) and currency_reward > 0:
		GameState.add_currency(currency_reward)

	if anim and anim.sprite_frames and anim.sprite_frames.has_animation(&"death"):
		_play_anim(&"death", true)
		await anim.animation_finished

	if is_instance_valid(self):
		_spawn_death_fx()
		queue_free()


func _draw() -> void:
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
