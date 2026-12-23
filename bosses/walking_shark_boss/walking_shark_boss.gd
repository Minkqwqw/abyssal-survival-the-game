class_name WalkingSharkBoss
extends CharacterBody2D

signal boss_died
signal health_changed(current: int, maximum: int)

const ARENA_MIN_X: float = -820.0
const ARENA_MAX_X: float = 820.0
const ARENA_MIN_Y: float = -395.0
const ARENA_MAX_Y: float = 435.0
const SKILL_DASH_COUNT: int = 5
const SKILL_DASH_COUNT_PHASE_2: int = 7

enum State { CHASE, BITE_WINDUP, BITE_DASH, SKILL_WINDUP, SKILL_DASH, RECOVER, PHASE_TRANSITION, DEAD }

@export_group("Boss Settings")
@export var boss_title: String = "ABYSSAL JAWS - WALKING SHARK"
@export var max_health: int = 1300
@export var speed: float = 135.0
@export var contact_damage: int = 1
@export var damage_cooldown: float = 0.8
@export var currency_reward: int = 50
@export var knockback_resistance: float = 0.25

@export_group("Bite Dash Attack")
@export var bite_trigger_range: float = 230.0
@export var bite_cooldown: float = 2.4
@export var bite_windup_time: float = 0.32
@export var bite_dash_speed: float = 580.0
@export var bite_dash_duration: float = 0.30
@export var bite_damage: int = 2

@export_group("5x Long Dash Skill")
@export var skill_cooldown: float = 6.5
@export var skill_first_windup: float = 0.85
@export var skill_chain_windup: float = 0.38
@export var skill_dash_distance: float = 520.0
@export var skill_dash_speed: float = 920.0
@export var skill_dash_width: float = 96.0
@export var skill_damage: int = 2

@export_group("Phase 2 Transition")
@export var phase_transition_duration: float = 2.5
@export var phase_move_to_center_time: float = 0.9

@onready var anim: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var hit_area: Area2D = get_node_or_null("HitArea")
@onready var attack_area: Area2D = get_node_or_null("AttackArea")
@onready var health_bar: ProgressBar = get_node_or_null("CanvasLayer/HealthBar")
@onready var boss_title_label: Label = get_node_or_null("CanvasLayer/BossTitleLabel")

var health: int
var player: Node2D = null
var phase: int = 1
var current_state: State = State.CHASE
var knockback: Vector2 = Vector2.ZERO

var _is_dying: bool = false
var _is_invulnerable: bool = false
var _is_phase_transitioning: bool = false
var _damage_lock_timer: float = 0.0
var _bite_cd_timer: float = 1.2
var _skill_cd_timer: float = 3.5
var _state_timer: float = 0.0
var _current_windup_total: float = 0.85
var _skill_dashes_remaining: int = 0
var _attack_dir: Vector2 = Vector2.LEFT
var _attack_hit_dealt: bool = false
var _telegraph_active: bool = false
var _base_visual_modulate: Color = Color.WHITE


func _ready() -> void:
	z_index = 2
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 3

	if is_instance_valid(GameState):
		max_health = GameState.scale_enemy_hp(max_health)
		contact_damage = GameState.scale_damage(contact_damage)
		bite_damage = GameState.scale_damage(bite_damage)
		skill_damage = GameState.scale_damage(skill_damage)
		speed = GameState.scale_enemy_speed(speed)
		currency_reward = GameState.scale_currency(currency_reward)

	health = max_health

	add_to_group("enemy")
	add_to_group("boss")

	player = get_tree().get_first_node_in_group("player")

	if hit_area:
		hit_area.collision_layer = 0
		hit_area.collision_mask = 2
		if not hit_area.body_entered.is_connected(_on_hit_area_body_entered):
			hit_area.body_entered.connect(_on_hit_area_body_entered)

	if attack_area:
		attack_area.collision_layer = 0
		attack_area.collision_mask = 2
		attack_area.monitoring = false
		if not attack_area.body_entered.is_connected(_on_attack_area_body_entered):
			attack_area.body_entered.connect(_on_attack_area_body_entered)

	if anim:
		_base_visual_modulate = anim.modulate
		_configure_animations()
		_play_anim(&"idle")

	_init_boss_hud()


func _init_boss_hud() -> void:
	if health_bar:
		health_bar.max_value = max_health
		health_bar.value = health
	if boss_title_label:
		boss_title_label.text = boss_title
	BossHudHelper.style_boss_hud(self, health_bar, boss_title_label, Color(0.95, 0.32, 0.16, 1.0))
	BossHudHelper.update_health(health_bar, health, max_health, false)


func _configure_animations() -> void:
	if anim == null or anim.sprite_frames == null:
		return
	var frames := anim.sprite_frames
	for one_shot in [&"attack", &"skill", &"ready", &"hit", &"death"]:
		if frames.has_animation(one_shot):
			frames.set_animation_loop(one_shot, false)
	for looping in [&"idle", &"walk"]:
		if frames.has_animation(looping):
			frames.set_animation_loop(looping, true)


func _physics_process(delta: float) -> void:
	if _is_dying or current_state == State.DEAD:
		velocity = Vector2.ZERO
		return

	if _is_phase_transitioning or current_state == State.PHASE_TRANSITION:
		velocity = Vector2.ZERO
		knockback = Vector2.ZERO
		return

	if _damage_lock_timer > 0.0:
		_damage_lock_timer = maxf(_damage_lock_timer - delta, 0.0)
	_bite_cd_timer = maxf(_bite_cd_timer - delta, 0.0)
	_skill_cd_timer = maxf(_skill_cd_timer - delta, 0.0)

	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")

	match current_state:
		State.CHASE:
			_process_chase(delta)
		State.BITE_WINDUP:
			_process_bite_windup(delta)
		State.BITE_DASH:
			_process_bite_dash(delta)
		State.SKILL_WINDUP:
			_process_skill_windup(delta)
		State.SKILL_DASH:
			_process_skill_dash(delta)
		State.RECOVER:
			_process_recover(delta)

	knockback = knockback.move_toward(Vector2.ZERO, 900.0 * delta)
	velocity += knockback
	move_and_slide()
	_clamp_to_arena()

	if current_state == State.CHASE:
		_check_contact_damage()
	elif current_state == State.BITE_DASH or current_state == State.SKILL_DASH:
		_check_attack_overlap()


func _process_chase(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		velocity = Vector2.ZERO
		_play_anim(&"idle")
		return

	var to_player := player.global_position - global_position
	var dist := to_player.length()
	var dir := to_player.normalized() if dist > 0.001 else Vector2.LEFT

	_face_direction(dir)
	velocity = dir * (speed * (1.2 if phase == 2 else 1.0))
	_play_anim(&"walk")

	if _skill_cd_timer <= 0.0:
		_start_skill_sequence()
	elif _bite_cd_timer <= 0.0 and dist <= bite_trigger_range:
		_start_bite_windup(dir)


# ============================================================
# ATTACK: DASH & BITE FORWARD
# ============================================================

func _start_bite_windup(dir: Vector2) -> void:
	current_state = State.BITE_WINDUP
	_attack_dir = dir.normalized() if dir.length() > 0.001 else Vector2.LEFT
	_state_timer = bite_windup_time * (0.75 if phase == 2 else 1.0)
	_bite_cd_timer = bite_cooldown * (0.75 if phase == 2 else 1.0)
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	_face_direction(_attack_dir)
	_play_anim(&"ready", true)


func _process_bite_windup(delta: float) -> void:
	velocity = Vector2.ZERO
	_state_timer -= delta
	if _state_timer <= 0.0:
		_start_bite_dash()


func _start_bite_dash() -> void:
	current_state = State.BITE_DASH
	_state_timer = bite_dash_duration
	_attack_hit_dealt = false
	_face_direction(_attack_dir)
	_play_anim(&"attack", true)

	if attack_area:
		attack_area.position = _attack_dir * 68.0
		attack_area.monitoring = true


func _process_bite_dash(delta: float) -> void:
	velocity = _attack_dir * (bite_dash_speed * (1.2 if phase == 2 else 1.0))
	_state_timer -= delta
	if _state_timer <= 0.0:
		_end_attack_to_recover(0.28 if phase == 2 else 0.35)


# ============================================================
# SKILL: ANCANG-ANCANG -> 5x (PHASE 2: 7x) LONG DASH + RED TELEGRAPH
# ============================================================

func _get_active_skill_dash_distance() -> float:
	return skill_dash_distance * (1.15 if phase == 2 else 1.0)


func _get_active_skill_dash_speed() -> float:
	return skill_dash_speed * (1.2 if phase == 2 else 1.0)


func _get_active_skill_dash_width() -> float:
	return skill_dash_width * (1.25 if phase == 2 else 1.0)


func _start_skill_sequence() -> void:
	_skill_cd_timer = skill_cooldown * (0.75 if phase == 2 else 1.0)
	_skill_dashes_remaining = SKILL_DASH_COUNT_PHASE_2 if phase == 2 else SKILL_DASH_COUNT
	_begin_next_skill_windup(skill_first_windup * (0.8 if phase == 2 else 1.0))


func _begin_next_skill_windup(windup_time: float) -> void:
	current_state = State.SKILL_WINDUP
	_current_windup_total = windup_time
	_state_timer = windup_time
	_telegraph_active = true
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO

	if player and is_instance_valid(player):
		var to_player := player.global_position - global_position
		if to_player.length() > 1.0:
			_attack_dir = to_player.normalized()

	_face_direction(_attack_dir)
	_play_anim(&"ready", true)
	queue_redraw()


func _process_skill_windup(delta: float) -> void:
	velocity = Vector2.ZERO
	_state_timer = maxf(_state_timer - delta, 0.0)
	queue_redraw()
	if _state_timer <= 0.0:
		_start_skill_dash()


func _start_skill_dash() -> void:
	current_state = State.SKILL_DASH
	_telegraph_active = false
	_attack_hit_dealt = false
	_state_timer = _get_active_skill_dash_distance() / maxf(_get_active_skill_dash_speed(), 1.0)
	_skill_dashes_remaining -= 1
	queue_redraw()

	_face_direction(_attack_dir)
	_play_anim(&"skill", true)

	if attack_area:
		attack_area.position = _attack_dir * 68.0
		attack_area.monitoring = true


func _process_skill_dash(delta: float) -> void:
	velocity = _attack_dir * _get_active_skill_dash_speed()
	_state_timer -= delta
	if _state_timer <= 0.0:
		if attack_area:
			attack_area.monitoring = false
		if _skill_dashes_remaining > 0:
			_begin_next_skill_windup(skill_chain_windup * (0.75 if phase == 2 else 1.0))
		else:
			_end_attack_to_recover(0.55 if phase == 2 else 0.75)


func _end_attack_to_recover(recover_time: float) -> void:
	current_state = State.RECOVER
	_state_timer = recover_time
	_telegraph_active = false
	velocity = Vector2.ZERO
	if attack_area:
		attack_area.monitoring = false
	queue_redraw()
	_play_anim(&"idle")


func _process_recover(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
	_state_timer -= delta
	if _state_timer <= 0.0:
		current_state = State.CHASE


# ============================================================
# DAMAGE & COLLISION
# ============================================================

func _check_contact_damage() -> void:
	if _damage_lock_timer > 0.0 or _is_dying or hit_area == null:
		return
	for body in hit_area.get_overlapping_bodies():
		if body.is_in_group("player") and body.has_method("take_damage"):
			body.take_damage(contact_damage)
			_damage_lock_timer = damage_cooldown
			break


func _on_hit_area_body_entered(body: Node2D) -> void:
	if _damage_lock_timer > 0.0 or _is_dying or _is_phase_transitioning:
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(contact_damage)
		_damage_lock_timer = damage_cooldown


func _check_attack_overlap() -> void:
	if _attack_hit_dealt or _is_dying or attack_area == null:
		return
	for body in attack_area.get_overlapping_bodies():
		if body.is_in_group("player") and body.has_method("take_damage"):
			var dmg := skill_damage if current_state == State.SKILL_DASH else bite_damage
			body.take_damage(dmg)
			_attack_hit_dealt = true
			_damage_lock_timer = damage_cooldown
			break


func _on_attack_area_body_entered(body: Node2D) -> void:
	if _attack_hit_dealt or _is_dying:
		return
	if current_state != State.BITE_DASH and current_state != State.SKILL_DASH:
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		var dmg := skill_damage if current_state == State.SKILL_DASH else bite_damage
		body.take_damage(dmg)
		_attack_hit_dealt = true
		_damage_lock_timer = damage_cooldown


func take_damage(amount: int) -> void:
	if _is_dying or health <= 0 or amount <= 0:
		return
	if _is_invulnerable or _is_phase_transitioning:
		_flash_invulnerable()
		return

	health = maxi(0, health - amount)
	health_changed.emit(health, max_health)
	BossHudHelper.update_health(health_bar, health, max_health, _is_invulnerable)

	if player and is_instance_valid(player) and current_state == State.CHASE:
		knockback = player.global_position.direction_to(global_position) * (120.0 * knockback_resistance)

	if health <= 0:
		die()
	elif phase == 1 and health <= int(max_health * 0.5):
		_enter_phase_two()
	else:
		_flash_hit()


func _enter_phase_two() -> void:
	phase = 2
	_is_phase_transitioning = true
	_is_invulnerable = true
	current_state = State.PHASE_TRANSITION
	_telegraph_active = false
	_skill_dashes_remaining = 0
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	if attack_area:
		attack_area.monitoring = false
	queue_redraw()

	if boss_title_label:
		boss_title_label.text = "%s (PHASE 2)" % boss_title
		boss_title_label.modulate = Color(1.0, 0.55, 0.35, 1.0)
	BossHudHelper.set_phase2_immune(self, health_bar, true, 125.0, health, max_health)

	_play_anim(&"ready", true)

	# Bergerak ke tengah stage saat proses masuk fase 2 (kebal)
	var stage_center := Vector2((ARENA_MIN_X + ARENA_MAX_X) * 0.5, (ARENA_MIN_Y + ARENA_MAX_Y) * 0.5)
	var move_time := minf(phase_move_to_center_time, phase_transition_duration * 0.5)
	var move_tween := create_tween()
	move_tween.tween_property(self, "global_position", stage_center, move_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	_base_visual_modulate = Color(1.12, 0.85, 0.85, 1.0)
	if anim:
		var glow_tween := create_tween()
		glow_tween.tween_property(anim, "modulate", Color(1.35, 1.15, 0.45, 1.0), 0.3)

	await get_tree().create_timer(phase_transition_duration).timeout
	if not is_instance_valid(self) or _is_dying:
		return

	if anim:
		anim.modulate = _base_visual_modulate

	_is_phase_transitioning = false
	_is_invulnerable = false
	BossHudHelper.set_phase2_immune(self, health_bar, false, 125.0, health, max_health)
	current_state = State.CHASE
	_skill_cd_timer = 1.0


func _flash_invulnerable() -> void:
	BossHudHelper.spawn_immune_popup(self, "IMMUNE!")
	if anim == null:
		return
	anim.modulate = Color(1.0, 0.95, 0.45, 1.0)
	var tween := create_tween()
	var target_col := Color(1.35, 1.15, 0.45, 1.0) if _is_phase_transitioning else _base_visual_modulate
	tween.tween_property(anim, "modulate", target_col, 0.12)


func _flash_hit() -> void:
	if anim == null:
		return
	anim.modulate = Color(1.0, 0.35, 0.35, 1.0)
	var tween := create_tween()
	tween.tween_property(anim, "modulate", _base_visual_modulate, 0.12)


func die() -> void:
	if _is_dying:
		return
	_is_dying = true
	current_state = State.DEAD
	_telegraph_active = false
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	queue_redraw()

	for child in get_children():
		if child is CollisionShape2D:
			child.set_deferred("disabled", true)
	if hit_area:
		hit_area.set_deferred("monitoring", false)
	if attack_area:
		attack_area.set_deferred("monitoring", false)

	if is_instance_valid(GameState) and currency_reward > 0:
		GameState.add_currency(currency_reward)

	var canvas := get_node_or_null("CanvasLayer")
	if canvas:
		canvas.visible = false

	if anim and anim.sprite_frames and anim.sprite_frames.has_animation(&"death"):
		_play_anim(&"death", true)
		await anim.animation_finished

	boss_died.emit()
	if is_instance_valid(self):
		queue_free()


func _clamp_to_arena() -> void:
	global_position.x = clampf(global_position.x, ARENA_MIN_X, ARENA_MAX_X)
	global_position.y = clampf(global_position.y, ARENA_MIN_Y, ARENA_MAX_Y)


func _face_direction(dir: Vector2) -> void:
	if anim and absf(dir.x) > 0.05:
		# Sprite Boss WalkingShark menghadap KIRI secara default
		anim.flip_h = dir.x > 0.0


func _play_anim(anim_name: StringName, force_restart: bool = false) -> void:
	if anim == null or anim.sprite_frames == null:
		return
	if not anim.sprite_frames.has_animation(anim_name):
		return
	if not force_restart and anim.animation == anim_name and anim.is_playing():
		return
	anim.play(anim_name)


# ============================================================
# VISUAL DRAW (Red Dash Area + Widening Timing Telegraph)
# ============================================================

func _draw() -> void:
	if not _telegraph_active or _current_windup_total <= 0.0:
		return

	var progress := clampf(1.0 - (_state_timer / _current_windup_total), 0.0, 1.0)
	var forward := _attack_dir.normalized()
	var perp := Vector2(-forward.y, forward.x)

	var active_dist := _get_active_skill_dash_distance()
	var half_w := _get_active_skill_dash_width() * 0.5
	var curr_half_w := lerpf(10.0, half_w, progress)

	# Area serang dash panjang (merah redup + garis tepi merah terang)
	var outer_pts := PackedVector2Array([
		perp * half_w,
		forward * active_dist + perp * half_w,
		forward * active_dist - perp * half_w,
		-perp * half_w,
	])
	draw_colored_polygon(outer_pts, Color(1.0, 0.16, 0.12, 0.14))

	# Indikator waktu serang yang melebar hingga menyentuh batas merah
	var inner_pts := PackedVector2Array([
		perp * curr_half_w,
		forward * active_dist + perp * curr_half_w,
		forward * active_dist - perp * curr_half_w,
		-perp * curr_half_w,
	])
	draw_colored_polygon(inner_pts, Color(1.0, 0.25, 0.15, 0.32))

	var outline_pts := PackedVector2Array([
		outer_pts[0], outer_pts[1], outer_pts[2], outer_pts[3], outer_pts[0]
	])
	draw_polyline(outline_pts, Color(1.0, 0.35, 0.2, 0.9), 3.5)
