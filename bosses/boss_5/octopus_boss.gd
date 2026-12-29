class_name OctopusBoss
extends CharacterBody2D

const BossFx := preload("res://bosses/boss_fx_helper.gd")

# ============================================================
# FINAL BOSS LEVEL 5 — GURITA RAKSASA (OCTA)
# ============================================================
# Memiliki 2 Fase (Phase 1 & Phase 2: Overdrive <= 50% HP) serta:
#   - Serangan Dasar (attack)  : Tentacle Lash + semburan Ink Bolts
#   - Skill 1 (skill_1)        : Tentacle Slam Roar (AoE slam + Tidal Shockwave Ring + radial orbs; Phase 2: Double Slam)
#   - Skill 2 (skill_2)        : Ink Storm / Overdrive (spiral Ink Bolts + zona Ink Cloud berbahaya)
# ============================================================

signal boss_died
signal boss_stunned_for_execution(boss_node: Node2D)
signal execution_triggered(boss_node: Node2D)
signal health_changed(current: int, maximum: int)

enum State {
	CHASE,
	ATTACK_WINDUP,
	ATTACK_STRIKE,
	SKILL1_WINDUP,
	SKILL1_SLAM,
	SKILL2_WINDUP,
	SKILL2_STORM,
	RECOVER,
	PHASE_TRANSITION,
	STUNNED,
	DEAD,
}

# Batas aman arena Level 5 Stage 3 (Kraken Rift Citadel)
const ARENA_MIN_X: float = -650.0
const ARENA_MAX_X: float = 650.0
const ARENA_MIN_Y: float = -325.0
const ARENA_MAX_Y: float = 365.0
const ARENA_CENTER := Vector2(0.0, 20.0)
const MAX_ACTIVE_BOLTS: int = 26
const MAX_ACTIVE_CLOUDS: int = 4

@export_group("Boss Settings")
@export var boss_title: String = "GURITA RAKSASA (???)"
@export var max_health: int = 1800
@export var speed: float = 130.0
@export var keep_distance: float = 185.0
@export var contact_damage: int = 1
@export var damage_cooldown: float = 0.85
@export var knockback_resistance: float = 0.20
@export var currency_reward: int = 75

@export_group("Basic Attack - Tentacle Lash")
@export var attack_trigger_range: float = 295.0
@export var attack_cooldown: float = 2.3
@export var attack_damage: int = 1
@export var attack_reach: float = 220.0
@export var bolt_damage: int = 1
@export var bolt_speed: float = 365.0

@export_group("Skill 1 - Abyssal Leap Slam & Tidal Wave")
@export var skill1_cooldown: float = 7.0
@export var skill1_crouch_time: float = 0.22
@export var skill1_air_time: float = 0.56
@export var skill1_slam_radius: float = 240.0
@export var skill1_damage: int = 2
@export var skill1_orb_speed: float = 305.0

@export_group("Skill 2 - Ink Storm Overdrive")
@export var skill2_cooldown: float = 8.5
@export var skill2_windup_time: float = 0.68
@export var skill2_damage: int = 1
@export var skill2_cloud_radius: float = 88.0
@export var skill2_cloud_duration: float = 4.0
@export var skill2_bolt_speed: float = 275.0

@export_group("Phase 2 Transition")
@export var phase_transition_duration: float = 2.5
@export var phase_move_to_center_time: float = 0.9

@onready var anim: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var hit_area: Area2D = get_node_or_null("HitArea")
@onready var health_bar: ProgressBar = get_node_or_null("CanvasLayer/HealthBar")
@onready var boss_title_label: Label = get_node_or_null("CanvasLayer/BossTitleLabel")

var health: int
var player: Node2D = null
var phase: int = 1
var current_state: State = State.CHASE
var knockback: Vector2 = Vector2.ZERO

var _is_dying: bool = false
var _is_stunned: bool = false
var _execution_started: bool = false
var _player_in_exec_range: bool = false
var _exec_area: Area2D = null
var _exec_prompt: Label = null
var _stun_pulse: float = 0.0
var _is_invulnerable: bool = false
var _is_phase_transitioning: bool = false
var _is_airborne: bool = false
var _hit_anim_playing: bool = false
var _hit_anim_token: int = 0
var _action_token: int = 0
var _damage_lock_timer: float = 0.0
var _attack_cd_timer: float = 1.4
var _skill1_cd_timer: float = 3.2
var _skill2_cd_timer: float = 5.5
var _strafe_sign: float = 1.0
var _strafe_timer: float = 2.0
var _base_visual_modulate: Color = Color.WHITE
var _base_anim_scale: Vector2 = Vector2(0.98, 0.98)
var _base_anim_pos_y: float = -22.0
var _float_time: float = 0.0

# Telegraph visual state
var _telegraph_mode: String = ""   # "", "lash", "slam", "storm"
var _telegraph_timer: float = 0.0
var _telegraph_total: float = 0.5
var _telegraph_dir: Vector2 = Vector2.DOWN
var _telegraph_radius: float = 225.0

var _active_bolts: Array[Node] = []
var _active_clouds: Array[Node] = []
var _active_rings: Array[Node] = []
var _active_leap_telegraph: Node2D = null
var _bolt_tex_cache: Dictionary = {}


# ============================================================
# INNER CLASSES: LEAP TELEGRAPH, PROJECTILES, SHOCKWAVE RING, INK CLOUD
# ============================================================

class LeapTargetTelegraph extends Node2D:
	var radius: float = 195.0
	var duration: float = 0.78
	var _elapsed: float = 0.0
	var _draw_accum: float = 0.0

	func _ready() -> void:
		z_index = 1
		queue_redraw()

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= duration:
			queue_free()
			return
		_draw_accum += delta
		if _draw_accum >= 0.033:
			_draw_accum = 0.0
			queue_redraw()

	func _draw() -> void:
		var prog: float = clampf(_elapsed / maxf(0.05, duration), 0.0, 1.0)
		var pulse: float = 0.85 + 0.15 * sin(_elapsed * 22.0)
		# Zona bahaya pendaratan merah-magenta + bayangan Octa yang membesar saat turun
		draw_circle(Vector2.ZERO, radius, Color(1.0, 0.14, 0.34, 0.16 * pulse))
		draw_circle(Vector2.ZERO, radius * prog, Color(1.0, 0.22, 0.48, 0.26))
		draw_circle(Vector2.ZERO, lerpf(24.0, radius * 0.45, prog), Color(0.04, 0.01, 0.08, 0.42 * prog))
		# Batas luar + cincin hitung mundur yang menyusut ke pusat saat akan mendarat
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 36, Color(1.0, 0.28, 0.50, 0.95), 4.0, false)
		var shrink_r: float = lerpf(radius * 1.12, 16.0, prog)
		draw_arc(Vector2.ZERO, shrink_r, 0.0, TAU, 32, Color(0.35, 0.96, 1.0, 0.92), 3.2, false)
		# Tanda bidik silang di titik pendaratan
		var cross: float = 24.0
		draw_line(Vector2(-cross, 0.0), Vector2(cross, 0.0), Color(1.0, 0.88, 0.92, 0.88), 2.5)
		draw_line(Vector2(0.0, -cross), Vector2(0.0, cross), Color(1.0, 0.88, 0.92, 0.88), 2.5)

class OctaInkProjectile extends Area2D:
	var speed: float = 320.0
	var damage: int = 1
	var lifetime: float = 2.4
	var radius: float = 14.0
	var curve_rate: float = 0.0
	var sprite_texture: Texture2D = null
	var _elapsed: float = 0.0

	func _ready() -> void:
		z_index = 12
		collision_layer = 16
		collision_mask = 3
		monitorable = false
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = radius
		shape.shape = circle
		add_child(shape)
		if sprite_texture:
			var spr := Sprite2D.new()
			spr.texture = sprite_texture
			var s := (radius * 2.5) / maxf(1.0, float(sprite_texture.get_width()))
			spr.scale = Vector2(s, s)
			add_child(spr)
		body_entered.connect(_on_body_entered)

	func _physics_process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= lifetime:
			queue_free()
			return
		if absf(curve_rate) > 0.001:
			rotation += curve_rate * delta
		global_position += Vector2.RIGHT.rotated(rotation) * speed * delta
		if global_position.x < -900.0 or global_position.x > 900.0 or global_position.y < -560.0 or global_position.y > 780.0:
			queue_free()

	func _on_body_entered(body: Node2D) -> void:
		if body.is_in_group("enemy") or body.is_in_group("boss"):
			return
		if body.is_in_group("player") and body.has_method("take_damage"):
			if body.get("is_dashing") == true:
				return
			body.take_damage(damage)
			queue_free()
			return
		if body is StaticBody2D or body is TileMapLayer:
			queue_free()


class TidalShockwaveRing extends Node2D:
	var max_radius: float = 520.0
	var expand_speed: float = 370.0
	var ring_thickness: float = 26.0
	var damage: int = 1
	var _current_radius: float = 54.0
	var _hit_player: bool = false
	var _cached_player: Node2D = null
	var _draw_accum: float = 0.0

	func _ready() -> void:
		z_index = 10
		_cached_player = get_tree().get_first_node_in_group("player") as Node2D
		queue_redraw()

	func _physics_process(delta: float) -> void:
		_current_radius += expand_speed * delta
		if _current_radius >= max_radius:
			queue_free()
			return

		if not _hit_player:
			if _cached_player == null or not is_instance_valid(_cached_player):
				_cached_player = get_tree().get_first_node_in_group("player") as Node2D
			if _cached_player and is_instance_valid(_cached_player) and _cached_player.has_method("take_damage"):
				var dist := global_position.distance_to(_cached_player.global_position)
				if absf(dist - _current_radius) <= ring_thickness * 0.65:
					if _cached_player.get("is_dashing") != true:
						_cached_player.take_damage(damage)
						_hit_player = true

		_draw_accum += delta
		if _draw_accum >= 0.033:
			_draw_accum = 0.0
			queue_redraw()

	func _draw() -> void:
		var t := clampf(_current_radius / maxf(1.0, max_radius), 0.0, 1.0)
		var alpha := (1.0 - t) * 0.92
		draw_arc(Vector2.ZERO, _current_radius, 0.0, TAU, 36, Color(0.95, 0.25, 0.62, 0.35 * alpha), ring_thickness, false)
		draw_arc(Vector2.ZERO, _current_radius, 0.0, TAU, 36, Color(0.35, 0.96, 1.0, 0.95 * alpha), 6.0 * (1.0 - t * 0.4), false)


class InkStormHazard extends Node2D:
	var radius: float = 82.0
	var telegraph_time: float = 0.95
	var active_duration: float = 3.5
	var damage: int = 1
	var tick_interval: float = 0.90
	var _elapsed: float = 0.0
	var _active: bool = false
	var _tick_timer: float = 0.0
	var _draw_accum: float = 0.0
	var _cached_player: Node2D = null
	var _bubbles: Array[Dictionary] = []

	func _ready() -> void:
		z_index = 0
		_cached_player = get_tree().get_first_node_in_group("player") as Node2D
		for i in range(4):
			var ang := (TAU * float(i) / 4.0) + randf_range(-0.35, 0.35)
			var dist := randf_range(0.20, 0.68) * radius
			_bubbles.append({
				"pos": Vector2(cos(ang), sin(ang)) * dist,
				"phase": randf_range(0.0, TAU),
				"speed": randf_range(3.0, 4.8),
				"size": randf_range(6.0, 11.0),
			})
		queue_redraw()

	func _physics_process(delta: float) -> void:
		_elapsed += delta
		var total_life := telegraph_time + active_duration
		if _elapsed >= total_life:
			queue_free()
			return

		var state_changed := false
		if not _active and _elapsed >= telegraph_time:
			_active = true
			_tick_timer = tick_interval * 0.65
			state_changed = true

		if _active:
			_tick_timer += delta
			if _tick_timer >= tick_interval:
				if _cached_player == null or not is_instance_valid(_cached_player):
					_cached_player = get_tree().get_first_node_in_group("player") as Node2D
				if _cached_player and is_instance_valid(_cached_player) and _cached_player.has_method("take_damage"):
					if global_position.distance_to(_cached_player.global_position) <= radius * 0.92:
						if _cached_player.get("is_dashing") != true:
							_cached_player.take_damage(damage)
							_tick_timer = 0.0

		_draw_accum += delta
		if state_changed or _draw_accum >= 0.066:
			_draw_accum = 0.0
			queue_redraw()

	func _draw() -> void:
		if not _active:
			var prog := clampf(_elapsed / maxf(0.05, telegraph_time), 0.0, 1.0)
			draw_circle(Vector2.ZERO, radius, Color(0.55, 0.10, 0.42, 0.16))
			draw_circle(Vector2.ZERO, radius * prog, Color(0.85, 0.18, 0.56, 0.28))
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, Color(0.98, 0.36, 0.76, 0.85), 2.5, false)
			return

		var active_t := _elapsed - telegraph_time
		var fade_out := clampf((active_duration - active_t) / 0.55, 0.0, 1.0)
		var pulse := 0.95 + 0.05 * sin(_elapsed * 5.0)
		var r := radius * pulse

		draw_circle(Vector2.ZERO, r, Color(0.24, 0.04, 0.22, 0.68 * fade_out))
		draw_circle(Vector2.ZERO, r * 0.72, Color(0.46, 0.08, 0.38, 0.62 * fade_out))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, Color(0.95, 0.28, 0.68, 0.85 * fade_out), 3.0, false)
		draw_arc(Vector2.ZERO, r * 0.60, _elapsed * 1.8, _elapsed * 1.8 + PI * 1.4, 16, Color(0.35, 0.96, 1.0, 0.65 * fade_out), 2.2, false)

		for b in _bubbles:
			var bp: Vector2 = b["pos"]
			var cyc := 0.5 + 0.5 * sin(_elapsed * float(b["speed"]) + float(b["phase"]))
			var sz := float(b["size"]) * (0.45 + 0.55 * cyc)
			draw_circle(bp, sz, Color(0.86, 0.24, 0.62, 0.58 * fade_out))


class TentacleSlashVFX extends Node2D:
	var slash_dir: Vector2 = Vector2.DOWN
	var reach: float = 170.0
	var _elapsed: float = 0.0
	var _duration: float = 0.24

	func _ready() -> void:
		z_index = 14

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= _duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_elapsed / _duration, 0.0, 1.0)
		var alpha := 1.0 - t
		var base_ang := slash_dir.angle()
		var r := lerpf(reach * 0.65, reach * 1.08, t)
		draw_arc(Vector2.ZERO, r, base_ang - 0.95, base_ang + 0.95, 22, Color(0.96, 0.24, 0.62, 0.55 * alpha), 18.0 * alpha, false)
		draw_arc(Vector2.ZERO, r, base_ang - 0.85, base_ang + 0.85, 22, Color(0.38, 0.98, 1.0, 0.95 * alpha), 7.5 * alpha, false)


# ============================================================
# LIFECYCLE
# ============================================================

func _ready() -> void:
	z_index = 2
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 3

	if is_instance_valid(GameState):
		max_health = GameState.scale_enemy_hp(max_health)
		contact_damage = GameState.scale_damage(contact_damage)
		attack_damage = GameState.scale_damage(attack_damage)
		bolt_damage = GameState.scale_damage(bolt_damage)
		skill1_damage = GameState.scale_damage(skill1_damage)
		skill2_damage = GameState.scale_damage(skill2_damage)
		speed = GameState.scale_enemy_speed(speed)
		bolt_speed = GameState.scale_enemy_speed(bolt_speed)
		skill1_orb_speed = GameState.scale_enemy_speed(skill1_orb_speed)
		skill2_bolt_speed = GameState.scale_enemy_speed(skill2_bolt_speed)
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

	if anim:
		_base_visual_modulate = anim.modulate
		_base_anim_scale = anim.scale
		_base_anim_pos_y = anim.position.y
		_configure_animations()
		BossFx.attach_living_motion(self, anim, {
			"style": "kraken_glide",
			"shadow_offset": Vector2(0.0, 138.0),
			"shadow_radius": 208.0,
			"shadow_ratio_y": 0.30,
			"aura_color": Color(0.95, 0.28, 0.72, 1.0),
			"aura_radius": 212.0,
		})
		_play_anim(&"idle")

	# Pre-generate tekstur proyektil sekali saat spawn agar tidak ada spike di tengah pertarungan
	_get_bolt_texture(Color(0.95, 0.22, 0.62, 1.0), Color(0.35, 0.96, 1.0, 1.0))
	_get_bolt_texture(Color(0.28, 0.88, 1.0, 1.0), Color(1.0, 1.0, 1.0, 1.0))
	_get_bolt_texture(Color(0.88, 0.16, 0.62, 1.0), Color(0.45, 0.96, 1.0, 1.0))

	_init_boss_hud()


func _exit_tree() -> void:
	_cleanup_hazards()


func _init_boss_hud() -> void:
	if health_bar:
		health_bar.max_value = max_health
		health_bar.value = health
	if boss_title_label:
		boss_title_label.text = boss_title
	BossHudHelper.style_boss_hud(self, health_bar, boss_title_label, Color(0.95, 0.22, 0.56, 1.0))
	BossHudHelper.update_health(health_bar, health, max_health, false)


func _configure_animations() -> void:
	if anim == null or anim.sprite_frames == null:
		return
	var frames := anim.sprite_frames
	for one_shot in [&"attack", &"hit", &"death", &"skill_1", &"skill_2"]:
		if frames.has_animation(one_shot):
			frames.set_animation_loop(one_shot, false)
	for looping in [&"idle", &"walk"]:
		if frames.has_animation(looping):
			frames.set_animation_loop(looping, true)
	BossFx.tune_animation_speeds(anim, {
		"idle": 5.0,
		"walk": 6.0,
		"attack": 9.5,
		"skill_1": 7.5,
		"skill_2": 7.5,
		"hit": 11.0,
		"death": 5.5,
	})


func _physics_process(delta: float) -> void:
	if _is_dying or current_state == State.DEAD:
		velocity = Vector2.ZERO
		return

	if current_state == State.STUNNED:
		velocity = Vector2.ZERO
		knockback = Vector2.ZERO
		_stun_pulse += delta
		if anim:
			anim.position.x = sin(_stun_pulse * 18.0) * (1.8 if not _execution_started else 0.0)
			anim.position.y = _base_anim_pos_y + 10.0 + sin(_stun_pulse * 3.0) * 2.5
		if _exec_prompt and _exec_prompt.visible:
			_exec_prompt.position.y = -132.0 + sin(_stun_pulse * 5.2) * 4.0
		queue_redraw()
		return

	if _is_phase_transitioning or current_state == State.PHASE_TRANSITION:
		velocity = Vector2.ZERO
		knockback = Vector2.ZERO
		return

	_float_time += delta
	if anim and not _is_airborne:
		anim.position.y = _base_anim_pos_y

	if _damage_lock_timer > 0.0:
		_damage_lock_timer = maxf(_damage_lock_timer - delta, 0.0)
	if current_state == State.CHASE:
		_attack_cd_timer = maxf(_attack_cd_timer - delta, 0.0)
		_skill1_cd_timer = maxf(_skill1_cd_timer - delta, 0.0)
		_skill2_cd_timer = maxf(_skill2_cd_timer - delta, 0.0)

	if not _telegraph_mode.is_empty():
		_telegraph_timer = maxf(_telegraph_timer - delta, 0.0)
		queue_redraw()

	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		if player == null or not is_instance_valid(player):
			velocity = Vector2.ZERO
			_play_anim(&"idle")
			return

	match current_state:
		State.CHASE:
			_process_chase(delta)
		_:
			velocity = Vector2.ZERO

	knockback = knockback.move_toward(Vector2.ZERO, 920.0 * delta)
	velocity += knockback
	move_and_slide()
	_clamp_to_arena()
	_check_contact_damage()


func _process_chase(delta: float) -> void:
	_strafe_timer -= delta
	if _strafe_timer <= 0.0:
		_strafe_timer = randf_range(1.6, 2.8)
		_strafe_sign = -_strafe_sign

	var to_player := player.global_position - global_position
	var dist := to_player.length()
	var dir := to_player.normalized() if dist > 0.001 else Vector2.DOWN
	var side := dir.orthogonal() * _strafe_sign

	var approach := 0.65 if dist > keep_distance else -0.30
	var move_spd := speed * (1.14 if phase == 2 else 1.0)
	velocity = (dir * approach + side * 0.55).normalized() * move_spd

	if anim and absf(dir.x) > 0.12:
		anim.flip_h = dir.x < 0.0

	if not _hit_anim_playing:
		_play_anim(&"walk" if velocity.length() > 12.0 else &"idle")

	# Prioritas keputusan aksi Boss: Skill 1 / Skill 2 / Basic Attack
	if _skill2_cd_timer <= 0.0 and (phase == 2 or randf() < 0.6):
		_execute_skill2_ink_storm()
	elif _skill1_cd_timer <= 0.0:
		_execute_skill1_tentacle_slam()
	elif _attack_cd_timer <= 0.0 and dist <= attack_trigger_range:
		_execute_basic_attack()


func _is_token_valid(token: int) -> bool:
	return is_instance_valid(self) and is_inside_tree() and not _is_dying and not _is_phase_transitioning and health > 0 and token == _action_token


# ============================================================
# SERANGAN DASAR: TENTACLE LASH + INK BOLT FAN (attack)
# ============================================================

func _execute_basic_attack() -> void:
	_action_token += 1
	var token := _action_token
	current_state = State.ATTACK_WINDUP
	velocity = Vector2.ZERO
	_attack_cd_timer = attack_cooldown * (0.85 if phase == 2 else 1.0)

	var dir := global_position.direction_to(player.global_position) if (player and is_instance_valid(player)) else Vector2.DOWN
	if anim and absf(dir.x) > 0.05:
		anim.flip_h = dir.x < 0.0

	_telegraph_mode = "lash"
	_telegraph_dir = dir
	_telegraph_total = 0.30 if phase == 2 else 0.35
	_telegraph_timer = _telegraph_total
	_play_anim(&"attack", true)
	if anim:
		BossFx.squash_stretch(anim, _base_anim_scale, Vector2(0.90, 1.12), 0.10, 0.16)
	queue_redraw()

	await get_tree().create_timer(_telegraph_total, false).timeout
	if not _is_token_valid(token):
		return

	_telegraph_mode = ""
	queue_redraw()
	current_state = State.ATTACK_STRIKE
	if anim:
		BossFx.squash_stretch(anim, _base_anim_scale, Vector2(1.16, 0.88), 0.06, 0.16)

	# Spawn efek tebasan tentakel + cek kena melee
	var scene_root := get_tree().current_scene
	if scene_root:
		var slash := TentacleSlashVFX.new()
		slash.global_position = global_position
		slash.slash_dir = dir
		slash.reach = attack_reach
		scene_root.add_child(slash)

	if is_instance_valid(SfxManager):
		SfxManager.play("boss_tentacle_lash", -8.5, 0.92, 1.04)

	if player and is_instance_valid(player):
		var to_p := player.global_position - global_position
		if to_p.length() <= attack_reach and (to_p.length() < 48.0 or to_p.normalized().dot(dir) >= 0.25):
			_damage_player(attack_damage, 0.55)

	# Semburan Ink Bolts ke arah player (Fase 1: 3 arah, Fase 2: 5 arah kipas tajam)
	var base_ang := dir.angle()
	var offsets: Array[float] = [-24.0, -12.0, 0.0, 12.0, 24.0]
	if phase != 2:
		offsets = [-16.0, 0.0, 16.0]
	for deg: float in offsets:
		_spawn_ink_bolt(base_ang + deg_to_rad(deg), bolt_speed * (1.12 if phase == 2 else 1.0), bolt_damage, 13.0, 0.0)

	await get_tree().create_timer(0.36 if phase == 2 else 0.42, false).timeout
	if not _is_token_valid(token):
		return

	_attack_cd_timer = attack_cooldown * (0.85 if phase == 2 else 1.0)
	current_state = State.CHASE


# ============================================================
# SKILL 1: ABYSSAL LEAP SLAM & TIDAL WAVE (Lompat ke Player -> Gelombang + Proyektil)
# ============================================================

func _execute_skill1_tentacle_slam() -> void:
	_action_token += 1
	var token := _action_token
	_skill1_cd_timer = skill1_cooldown * (0.84 if phase == 2 else 1.0)

	var slams := 2 if phase == 2 else 1
	for slam_idx in range(slams):
		if not _is_token_valid(token):
			return

		current_state = State.SKILL1_WINDUP
		velocity = Vector2.ZERO

		var active_radius: float = skill1_slam_radius * (1.10 if phase == 2 else 1.0)
		var crouch_time: float = skill1_crouch_time * (0.85 if phase == 2 else 1.0)
		var air_time: float = skill1_air_time * (0.86 if phase == 2 else 1.0)

		# 1. Kunci titik pendaratan pada posisi player & munculkan indikator bahaya di lantai
		var target_pos: Vector2 = global_position
		if player and is_instance_valid(player):
			target_pos = player.global_position
			if anim and absf(target_pos.x - global_position.x) > 8.0:
				anim.flip_h = target_pos.x < global_position.x
		target_pos.x = clampf(target_pos.x, ARENA_MIN_X + 20.0, ARENA_MAX_X - 20.0)
		target_pos.y = clampf(target_pos.y, ARENA_MIN_Y + 20.0, ARENA_MAX_Y - 20.0)

		_clear_leap_telegraph()
		var scene_root := get_tree().current_scene
		if scene_root:
			var tele := LeapTargetTelegraph.new()
			tele.global_position = target_pos
			tele.radius = active_radius
			tele.duration = crouch_time + air_time
			scene_root.add_child(tele)
			_active_leap_telegraph = tele

		# 2. Ancang-ancang menekuk sebelum melompat tinggi
		_play_anim(&"skill_1", true)
		if anim:
			BossFx.squash_stretch(anim, _base_anim_scale, Vector2(1.22, 0.76), crouch_time * 0.7, 0.10)
		if is_instance_valid(SfxManager):
			SfxManager.play("laser", -12.0, 0.62, 0.74)

		await get_tree().create_timer(crouch_time, false).timeout
		if not _is_token_valid(token):
			_clear_leap_telegraph()
			return

		# 3. Melompat melengkung tinggi ke arah target_pos!
		_is_airborne = true
		BossFx.spawn_afterimage(anim, Color(0.95, 0.28, 0.68, 0.60), 0.30)
		if is_instance_valid(SfxManager):
			SfxManager.play("enemy_lunge", -8.5, 0.74, 0.86)

		_leap_pos_tween = create_tween()
		_leap_pos_tween.tween_property(self, "global_position", target_pos, air_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

		if anim:
			_leap_arc_tween = create_tween()
			_leap_arc_tween.tween_property(anim, "position:y", _base_anim_pos_y - 155.0, air_time * 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_leap_arc_tween.tween_property(anim, "position:y", _base_anim_pos_y, air_time * 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			_leap_scale_tween = create_tween()
			_leap_scale_tween.tween_property(anim, "scale", _base_anim_scale * 1.14, air_time * 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_leap_scale_tween.tween_property(anim, "scale", _base_anim_scale, air_time * 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

		await get_tree().create_timer(air_time * 0.5, false).timeout
		if not _is_token_valid(token):
			_end_airborne_state()
			return
		BossFx.spawn_afterimage(anim, Color(0.35, 0.94, 1.0, 0.48), 0.24)

		await get_tree().create_timer(air_time * 0.5, false).timeout
		if not _is_token_valid(token):
			_end_airborne_state()
			return

		# 4. HANTAMAN PENDARATAN: AoE Damage + Gelombang Tidal Shockwave + Cincin Proyektil!
		_end_airborne_state()
		_clamp_to_arena()
		current_state = State.SKILL1_SLAM
		if anim:
			BossFx.squash_stretch(anim, _base_anim_scale, Vector2(1.32, 0.72), 0.06, 0.22)

		if is_instance_valid(GameState):
			GameState.shake_camera(12.0, 0.30)
		if is_instance_valid(SfxManager):
			SfxManager.play("boss_leap_slam", -5.5, 0.94, 1.04)

		scene_root = get_tree().current_scene
		if scene_root:
			BossFx.spawn_impact_ring(scene_root, global_position, active_radius, Color(0.96, 0.24, 0.62, 1.0), 10.0, 0.32)

		# Damage langsung jika player masih berada di zona pendaratan
		if player and is_instance_valid(player):
			if global_position.distance_to(player.global_position) <= active_radius:
				_damage_player(skill1_damage, 0.70)

		# Lepaskan Gelombang Tidal Shockwave yang melukai player (bisa ditembus dengan Dash [SPACE])
		if scene_root:
			var ring := TidalShockwaveRing.new()
			ring.global_position = global_position
			ring.max_radius = 740.0 if phase == 2 else 650.0
			ring.expand_speed = 385.0 if phase == 2 else 340.0
			ring.ring_thickness = 30.0
			ring.damage = bolt_damage
			scene_root.add_child(ring)
			_prune_node_array(_active_rings)
			_active_rings.append(ring)

		# Cincin proyektil radial keluar setelah pendaratan (P1: 8 orb; P2: 8 + 10 orb)
		var is_final_slam := (slam_idx == slams - 1)
		var orb_count := (10 if is_final_slam else 8) if phase == 2 else 8
		var offset_ang := (PI / float(orb_count)) * float(slam_idx)
		for i in range(orb_count):
			var ang := offset_ang + (TAU * float(i) / float(orb_count))
			_spawn_ink_bolt(
				ang,
				skill1_orb_speed * (1.12 if phase == 2 else 1.0),
				bolt_damage,
				13.0,
				0.0,
				Color(0.28, 0.88, 1.0, 1.0),
				Color(1.0, 1.0, 1.0, 1.0)
			)

		await get_tree().create_timer(0.46 if slam_idx < slams - 1 else 0.48, false).timeout

	if not _is_token_valid(token):
		return

	_skill1_cd_timer = skill1_cooldown * (0.85 if phase == 2 else 1.0)
	_skill2_cd_timer = maxf(_skill2_cd_timer, 2.2)
	_attack_cd_timer = maxf(_attack_cd_timer, 1.0)
	current_state = State.RECOVER
	_play_anim(&"idle")
	await get_tree().create_timer(0.55 if phase == 2 else 0.60, false).timeout
	if _is_token_valid(token):
		current_state = State.CHASE


func _clear_leap_telegraph() -> void:
	if _active_leap_telegraph and is_instance_valid(_active_leap_telegraph):
		_active_leap_telegraph.queue_free()
	_active_leap_telegraph = null


var _leap_pos_tween: Tween = null
var _leap_arc_tween: Tween = null
var _leap_scale_tween: Tween = null


func _kill_leap_tweens() -> void:
	for tw in [_leap_pos_tween, _leap_arc_tween, _leap_scale_tween]:
		if tw != null and tw.is_valid():
			tw.kill()
	_leap_pos_tween = null
	_leap_arc_tween = null
	_leap_scale_tween = null


func _end_airborne_state() -> void:
	_kill_leap_tweens()
	_is_airborne = false
	_clear_leap_telegraph()
	if anim:
		anim.position.y = _base_anim_pos_y
		anim.scale = _base_anim_scale


# ============================================================
# SKILL 2: INK STORM / OVERDRIVE (Spiral Bolts + Ink Clouds)
# ============================================================

func _execute_skill2_ink_storm() -> void:
	_action_token += 1
	var token := _action_token
	_skill2_cd_timer = skill2_cooldown * (0.84 if phase == 2 else 1.0)

	current_state = State.SKILL2_WINDUP
	velocity = Vector2.ZERO

	var windup := skill2_windup_time * (0.85 if phase == 2 else 1.0)
	_telegraph_mode = "storm"
	_telegraph_radius = 155.0
	_telegraph_total = windup
	_telegraph_timer = windup
	_play_anim(&"skill_2", true)
	if anim:
		BossFx.squash_stretch(anim, _base_anim_scale, Vector2(0.88, 1.16), 0.16, 0.24)
	queue_redraw()

	await get_tree().create_timer(windup, false).timeout
	if not _is_token_valid(token):
		return

	_telegraph_mode = ""
	queue_redraw()
	current_state = State.SKILL2_STORM
	if anim:
		BossFx.squash_stretch(anim, _base_anim_scale, Vector2(1.20, 0.84), 0.08, 0.20)
	var storm_root := get_tree().current_scene
	if storm_root:
		BossFx.spawn_impact_ring(storm_root, global_position, 185.0, Color(0.88, 0.24, 0.78, 1.0), 8.5, 0.30)

	if is_instance_valid(GameState):
		GameState.shake_camera(9.5, 0.28)
	if is_instance_valid(SfxManager):
		SfxManager.play("boss_phase2", -8.0, 1.05, 1.15)

	# 1. Munculkan zona Ink Cloud (awan tinta beracun) — P1: 2 zona, P2: 3 zona
	var cloud_count := 3 if phase == 2 else 2
	_spawn_ink_storm_clouds(cloud_count)

	# 2. Tembakkan gelombang spiral proyektil tinta melengkung (ringan dengan Sprite2D cache!)
	var waves := 2
	var bolts_per_wave := 10 if phase == 2 else 7
	for w in range(waves):
		if not _is_token_valid(token):
			return
		var spin_dir := 1.0 if (w % 2 == 0) else -1.0
		var base_ang := float(w) * 0.45
		for i in range(bolts_per_wave):
			var ang := base_ang + (TAU * float(i) / float(bolts_per_wave))
			_spawn_ink_bolt(
				ang,
				skill2_bolt_speed * (1.12 if phase == 2 else 1.0),
				skill2_damage,
				13.0,
				0.24 * spin_dir,
				Color(0.88, 0.16, 0.62, 1.0),
				Color(0.45, 0.96, 1.0, 1.0)
			)
		await get_tree().create_timer(0.44 if phase == 2 else 0.50, false).timeout

	if not _is_token_valid(token):
		return

	_skill2_cd_timer = skill2_cooldown * (0.85 if phase == 2 else 1.0)
	_skill1_cd_timer = maxf(_skill1_cd_timer, 2.2)
	_attack_cd_timer = maxf(_attack_cd_timer, 1.0)
	current_state = State.RECOVER
	_play_anim(&"idle")
	await get_tree().create_timer(0.55 if phase == 2 else 0.62, false).timeout
	if _is_token_valid(token):
		current_state = State.CHASE


func _spawn_ink_storm_clouds(count: int) -> void:
	var scene_root := get_tree().current_scene
	if scene_root == null:
		return

	var placed: Array[Vector2] = []
	for i in range(count):
		var pos := Vector2.ZERO
		if i == 0 and player and is_instance_valid(player):
			# Awan pertama menarget area sekitar player (tetap ada waktu telegraph 0.65s untuk menghindar)
			pos = player.global_position + Vector2(randf_range(-40.0, 40.0), randf_range(-40.0, 40.0))
		else:
			for _attempt in range(14):
				var cand := Vector2(
					randf_range(ARENA_MIN_X + 60.0, ARENA_MAX_X - 60.0),
					randf_range(ARENA_MIN_Y + 50.0, ARENA_MAX_Y - 50.0)
				)
				var far_enough := true
				for prev in placed:
					if cand.distance_to(prev) < skill2_cloud_radius * 1.9:
						far_enough = false
						break
				if far_enough:
					pos = cand
					break
				pos = cand

		pos.x = clampf(pos.x, ARENA_MIN_X + 45.0, ARENA_MAX_X - 45.0)
		pos.y = clampf(pos.y, ARENA_MIN_Y + 45.0, ARENA_MAX_Y - 45.0)
		placed.append(pos)

		_prune_node_array(_active_clouds)
		while _active_clouds.size() >= MAX_ACTIVE_CLOUDS:
			var oldest_cloud: Node = _active_clouds.pop_front()
			if is_instance_valid(oldest_cloud):
				oldest_cloud.queue_free()

		var cloud := InkStormHazard.new()
		cloud.global_position = pos
		cloud.radius = skill2_cloud_radius * (1.05 if phase == 2 else 1.0)
		cloud.active_duration = skill2_cloud_duration
		cloud.damage = skill2_damage
		scene_root.add_child(cloud)
		_active_clouds.append(cloud)


func _get_bolt_texture(prim_col: Color, core_col: Color) -> Texture2D:
	var key := "%s_%s" % [prim_col.to_html(false), core_col.to_html(false)]
	if _bolt_tex_cache.has(key):
		return _bolt_tex_cache[key] as Texture2D

	var sz := 36
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center := Vector2(sz * 0.5, sz * 0.5)
	var max_r := sz * 0.46
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(center) / max_r
			if d > 1.0:
				continue
			var col: Color
			if d <= 0.36:
				var k := clampf(1.0 - (d / 0.36), 0.0, 1.0)
				col = core_col.lerp(Color.WHITE, k * 0.45)
				col.a = 1.0
			elif d <= 0.72:
				var rim := 1.0 if d > 0.64 else 0.0
				col = prim_col.lerp(Color(1.0, 0.90, 0.96, 1.0), rim * 0.45)
				col.a = 0.96
			else:
				var falloff := clampf(1.0 - ((d - 0.72) / 0.28), 0.0, 1.0)
				col = Color(prim_col.r, prim_col.g, prim_col.b, falloff * 0.42)
			img.set_pixel(x, y, col)

	var tex := ImageTexture.create_from_image(img)
	_bolt_tex_cache[key] = tex
	return tex


func _prune_node_array(arr: Array[Node]) -> void:
	for idx in range(arr.size() - 1, -1, -1):
		if not is_instance_valid(arr[idx]):
			arr.remove_at(idx)


func _spawn_ink_bolt(
	angle: float,
	proj_speed: float,
	dmg: int,
	proj_radius: float = 13.0,
	curve: float = 0.0,
	prim_col: Color = Color(0.95, 0.22, 0.62, 1.0),
	core_col: Color = Color(0.35, 0.96, 1.0, 1.0)
) -> void:
	var scene_root := get_tree().current_scene
	if scene_root == null:
		return

	_prune_node_array(_active_bolts)
	while _active_bolts.size() >= MAX_ACTIVE_BOLTS:
		var oldest_bolt: Node = _active_bolts.pop_front()
		if is_instance_valid(oldest_bolt):
			oldest_bolt.queue_free()

	var bolt := OctaInkProjectile.new()
	bolt.speed = proj_speed
	bolt.damage = maxi(1, dmg)
	bolt.radius = proj_radius
	bolt.curve_rate = curve
	bolt.sprite_texture = _get_bolt_texture(prim_col, core_col)
	scene_root.add_child(bolt)
	bolt.global_position = global_position + Vector2.RIGHT.rotated(angle) * 68.0
	bolt.global_rotation = angle
	_active_bolts.append(bolt)


# ============================================================
# DAMAGE, PHASE 2 OVERDRIVE, & DEATH (AWAKENED)
# ============================================================

func _damage_player(amount: int, lock_time: float) -> bool:
	if player == null or not is_instance_valid(player) or not player.has_method("take_damage"):
		return false
	if _damage_lock_timer > 0.0 or _is_dying:
		return false
	if player.get("is_dashing") == true:
		return false
	player.take_damage(amount)
	_damage_lock_timer = lock_time
	return true


func _check_contact_damage() -> void:
	if _damage_lock_timer > 0.0 or _is_dying or _is_airborne or hit_area == null:
		return
	for body in hit_area.get_overlapping_bodies():
		if body.is_in_group("player"):
			_damage_player(contact_damage, damage_cooldown)
			break


func _on_hit_area_body_entered(body: Node2D) -> void:
	if _damage_lock_timer > 0.0 or _is_dying or _is_phase_transitioning or _is_airborne:
		return
	if body.is_in_group("player"):
		_damage_player(contact_damage, damage_cooldown)


func take_damage(amount: int) -> void:
	if _is_dying or health <= 0 or amount <= 0:
		return
	if _is_invulnerable or _is_phase_transitioning:
		return

	health = maxi(0, health - amount)
	health_changed.emit(health, max_health)
	BossHudHelper.update_health(health_bar, health, max_health)

	if player and is_instance_valid(player) and current_state == State.CHASE:
		knockback = player.global_position.direction_to(global_position) * (110.0 * knockback_resistance)

	if health <= 0:
		if is_instance_valid(LobbyProgressState) and LobbyProgressState.ending_completed:
			die()
		else:
			_enter_stunned_state()
	elif phase == 1 and health <= int(max_health * 0.5):
		_enter_phase_two()
	else:
		_flash_hit()
		_play_hit_reaction()


func _unhandled_input(event: InputEvent) -> void:
	if current_state != State.STUNNED or _execution_started or not _player_in_exec_range:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		execute_boss()


func _enter_stunned_state() -> void:
	if _is_stunned or _is_dying:
		return
	_is_stunned = true
	_is_invulnerable = true
	_action_token += 1
	current_state = State.STUNNED
	_end_airborne_state()
	_telegraph_mode = ""
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	_cleanup_hazards()

	if hit_area:
		hit_area.set_deferred("monitoring", false)
	remove_from_group("enemy")

	if boss_title_label:
		boss_title_label.text = "%s — TERKULAI" % boss_title
		boss_title_label.modulate = Color(1.0, 0.72, 0.84, 1.0)
	if health_bar:
		health_bar.value = 0

	if anim:
		anim.modulate = Color(0.80, 0.68, 0.90, 1.0)
		if _has_anim(&"hit"):
			_play_anim(&"hit", true)
		else:
			_play_anim(&"idle")

	if is_instance_valid(SfxManager):
		SfxManager.play("boss_phase2", -8.0, 0.72, 0.78)
	if is_instance_valid(GameState):
		GameState.shake_camera(10.0, 0.35)

	call_deferred("_setup_execution_zone")
	boss_stunned_for_execution.emit(self)
	queue_redraw()


func _setup_execution_zone() -> void:
	if _exec_area and is_instance_valid(_exec_area):
		return
	_exec_area = Area2D.new()
	_exec_area.name = "ExecutionArea"
	_exec_area.collision_layer = 0
	_exec_area.collision_mask = 3
	var cs := CollisionShape2D.new()
	var circ := CircleShape2D.new()
	circ.radius = 210.0
	cs.shape = circ
	_exec_area.add_child(cs)
	_exec_area.body_entered.connect(_on_exec_area_entered)
	_exec_area.body_exited.connect(_on_exec_area_exited)
	add_child(_exec_area)

	_exec_prompt = Label.new()
	_exec_prompt.name = "ExecutionPromptLabel"
	_exec_prompt.z_index = 25
	_exec_prompt.text = "[E] Eksekusi"
	_exec_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_exec_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_exec_prompt.position = Vector2(-150.0, -132.0)
	_exec_prompt.size = Vector2(300.0, 40.0)
	_exec_prompt.add_theme_font_size_override("font_size", 26)
	_exec_prompt.add_theme_color_override("font_color", Color(1.0, 0.36, 0.48, 1.0))
	_exec_prompt.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.05, 1.0))
	_exec_prompt.add_theme_constant_override("outline_size", 6)
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_exec_prompt.material = unshaded
	_exec_prompt.visible = false
	add_child(_exec_prompt)

	# Jika player sudah berdiri dekat saat boss stunned, langsung tampilkan prompt
	if player and is_instance_valid(player) and global_position.distance_to(player.global_position) <= 210.0:
		_player_in_exec_range = true
		_exec_prompt.visible = true


func _on_exec_area_entered(body: Node2D) -> void:
	if _execution_started or not body.is_in_group("player"):
		return
	_player_in_exec_range = true
	if _exec_prompt:
		_exec_prompt.visible = true


func _on_exec_area_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_in_exec_range = false
	if _exec_prompt:
		_exec_prompt.visible = false


func execute_boss() -> void:
	if _execution_started or _is_dying:
		return
	_execution_started = true
	_is_dying = true
	current_state = State.DEAD
	if _exec_prompt:
		_exec_prompt.visible = false
	if _exec_area:
		_exec_area.set_deferred("monitoring", false)

	for child in get_children():
		if child is CollisionShape2D:
			child.set_deferred("disabled", true)

	if is_instance_valid(GameState) and currency_reward > 0:
		GameState.add_currency(currency_reward)
	if is_instance_valid(SfxManager):
		SfxManager.play("boss_death", -5.0, 0.90, 0.96)
	if is_instance_valid(GameState):
		GameState.shake_camera(16.0, 0.50)

	var canvas := get_node_or_null("CanvasLayer")
	if canvas:
		canvas.visible = false

	if player and is_instance_valid(player) and player.has_method("set_cutscene_lock"):
		player.set_cutscene_lock(true)

	if anim:
		anim.position.x = 0.0
		anim.modulate = Color(1.0, 0.52, 0.64, 1.0)
		var ftw := create_tween()
		ftw.tween_property(anim, "modulate", Color(0.88, 0.80, 0.94, 1.0), 0.35)
		if _has_anim(&"death"):
			_play_anim(&"death", true)
			await anim.animation_finished
			await get_tree().create_timer(0.32, false).timeout

	execution_triggered.emit(self)


func finish_final_fade() -> void:
	if not is_instance_valid(self):
		return
	var fade_tw := create_tween()
	fade_tw.tween_property(self, "modulate:a", 0.0, 0.65)
	await fade_tw.finished
	if is_instance_valid(self):
		queue_free()


func _enter_phase_two() -> void:
	phase = 2
	_is_phase_transitioning = true
	_is_invulnerable = true
	_action_token += 1
	var token := _action_token

	current_state = State.PHASE_TRANSITION
	_end_airborne_state()
	_telegraph_mode = ""
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	queue_redraw()

	var to_center := ARENA_CENTER - global_position
	if anim and absf(to_center.x) > 8.0:
		anim.flip_h = to_center.x < 0.0
	_play_anim(&"walk", true)

	_base_visual_modulate = Color(1.12, 0.88, 1.06, 1.0)
	var move_time := minf(phase_move_to_center_time, 0.85)
	var hold_time := maxf(0.75, phase_transition_duration - move_time - 0.65)
	var on_peak := func() -> void:
		if not is_instance_valid(self) or _is_dying:
			return
		if boss_title_label:
			boss_title_label.text = "%s (FASE 2: OVERDRIVE)" % boss_title
			boss_title_label.modulate = Color(1.0, 0.50, 0.82, 1.0)
		_play_anim(&"skill_2", true)
		if anim:
			var tint_tw := create_tween()
			tint_tw.tween_property(anim, "modulate", _base_visual_modulate, 0.30)
			BossFx.squash_stretch(anim, _base_anim_scale, Vector2(1.20, 0.84), 0.10, 0.22)
		var scene_root := get_tree().current_scene
		if scene_root:
			BossFx.spawn_impact_ring(scene_root, global_position, 240.0, Color(0.95, 0.26, 0.68, 1.0), 10.0, 0.42)

	await BossHudHelper.play_phase2_cutscene(self, ARENA_CENTER, {
		"move_time": move_time,
		"hold_time": hold_time,
		"return_time": 0.65,
		"zoom_scale": 1.32,
		"shake_intensity": 11.0,
		"shake_duration": 0.44,
		"on_peak": on_peak,
	})
	if not is_instance_valid(self) or _is_dying or token != _action_token:
		return

	if anim:
		anim.modulate = _base_visual_modulate

	_is_phase_transitioning = false
	_is_invulnerable = false
	current_state = State.CHASE
	_skill1_cd_timer = 1.2
	_skill2_cd_timer = 2.6


func _play_hit_reaction() -> void:
	if _is_dying or current_state != State.CHASE or not _has_anim(&"hit"):
		return
	_hit_anim_token += 1
	var token := _hit_anim_token
	_hit_anim_playing = true
	_play_anim(&"hit", true)
	await get_tree().create_timer(0.24, false).timeout
	if is_instance_valid(self) and not _is_dying and token == _hit_anim_token:
		_hit_anim_playing = false


func _flash_hit() -> void:
	if anim == null:
		return
	anim.modulate = Color(1.0, 0.55, 0.72, 1.0)
	var tw := create_tween()
	tw.tween_property(anim, "modulate", _base_visual_modulate, 0.12)


func _cleanup_hazards() -> void:
	_clear_leap_telegraph()
	for arr in [_active_bolts, _active_clouds, _active_rings]:
		for h in arr:
			if is_instance_valid(h):
				h.queue_free()
		arr.clear()


func die() -> void:
	if _is_dying:
		return
	_is_dying = true
	_action_token += 1
	current_state = State.DEAD
	_end_airborne_state()
	_telegraph_mode = ""
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	queue_redraw()
	_cleanup_hazards()

	for child in get_children():
		if child is CollisionShape2D:
			child.set_deferred("disabled", true)
	if hit_area:
		hit_area.set_deferred("monitoring", false)

	if is_instance_valid(GameState) and currency_reward > 0:
		GameState.add_currency(currency_reward)

	var canvas := get_node_or_null("CanvasLayer")
	if canvas:
		canvas.visible = false

	# Mainkan animasi death (Awakened / Dying)
	if anim and _has_anim(&"death"):
		anim.modulate = Color.WHITE
		_play_anim(&"death", true)
		await anim.animation_finished
		await get_tree().create_timer(0.35, false).timeout

	boss_died.emit()
	if is_instance_valid(self):
		var fade_tw := create_tween()
		fade_tw.tween_property(self, "modulate:a", 0.0, 0.45)
		await fade_tw.finished
		if is_instance_valid(self):
			queue_free()


func _clamp_to_arena() -> void:
	global_position.x = clampf(global_position.x, ARENA_MIN_X, ARENA_MAX_X)
	global_position.y = clampf(global_position.y, ARENA_MIN_Y, ARENA_MAX_Y)


func _has_anim(anim_name: StringName) -> bool:
	return anim != null and anim.sprite_frames != null and anim.sprite_frames.has_animation(anim_name)


func _play_anim(anim_name: StringName, force_restart: bool = false) -> void:
	if not _has_anim(anim_name):
		return
	if not force_restart and anim.animation == anim_name and anim.is_playing():
		return
	anim.play(anim_name)


# ============================================================
# TELEGRAPH DRAW (Skill 1 Slam Circle, Skill 2 Storm Aura, Basic Lash Cone)
# ============================================================

func _draw() -> void:
	if current_state == State.STUNNED and not _execution_started:
		var pulse := 0.5 + 0.5 * sin(_stun_pulse * 4.5)
		draw_circle(Vector2(0.0, 20.0), 155.0 + pulse * 14.0, Color(1.0, 0.22, 0.42, 0.10))
		draw_arc(Vector2(0.0, 20.0), 150.0 + pulse * 10.0, 0.0, TAU, 28, Color(1.0, 0.34, 0.50, 0.58 + 0.25 * pulse), 3.0, false)
		return
	if _telegraph_mode.is_empty() or _telegraph_total <= 0.0:
		return

	var progress := clampf(1.0 - (_telegraph_timer / _telegraph_total), 0.0, 1.0)
	match _telegraph_mode:
		"slam":
			var r := _telegraph_radius
			draw_circle(Vector2.ZERO, r, Color(1.0, 0.16, 0.36, 0.14))
			draw_circle(Vector2.ZERO, r * progress, Color(0.32, 0.94, 1.0, 0.24))
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(1.0, 0.32, 0.56, 0.92), 4.0, false)
			draw_arc(Vector2.ZERO, r * progress, 0.0, TAU, 28, Color(0.45, 0.98, 1.0, 0.90), 3.0, false)
		"storm":
			var r := lerpf(70.0, _telegraph_radius, progress)
			draw_circle(Vector2.ZERO, r, Color(0.75, 0.14, 0.65, 0.18 * progress))
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(0.96, 0.32, 0.88, 0.90), 3.5, false)
			draw_arc(Vector2.ZERO, r * 0.72, progress * TAU, progress * TAU + PI * 1.3, 24, Color(0.35, 0.96, 1.0, 0.92), 3.0, false)
		"lash":
			var ang := _telegraph_dir.angle()
			draw_arc(Vector2.ZERO, attack_reach * progress, ang - 0.75, ang + 0.75, 18, Color(1.0, 0.35, 0.62, 0.75), 5.0, false)