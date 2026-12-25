class_name JellyfishBossBase
extends CharacterBody2D

const BossFx := preload("res://bosses/boss_fx_helper.gd")

# ============================================================
# JELLYFISH BOSS - BASE CLASS
# ============================================================
# Kelas dasar untuk Jellyfish Boss (Merah & Biru).
# Menangani UI bar HP, sistem damage, batas arena, integrasi GameState,
# animasi dasar, dan alur kematian boss.
# ============================================================

signal boss_died
signal health_changed(current: int, maximum: int)

# Batas arena agar boss tidak pernah keluar dari viewbox pertempuran
const ARENA_MIN_X: float = -1105.0
const ARENA_MAX_X: float = 1105.0
const ARENA_MIN_Y: float = -530.0
const ARENA_MAX_Y: float = 585.0

@export_group("Base Boss Settings")
@export var boss_title: String = "JELLYFISH EMPEROR"
@export var max_health: int = 900
@export var speed: float = 120.0
@export var contact_damage: int = 1
@export var damage_cooldown: float = 0.8
@export var currency_reward: int = 35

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
var _is_dying: bool = false
var _is_invulnerable: bool = false
var _is_phase_transitioning: bool = false
var _damage_lock_timer: float = 0.0
var _base_visual_modulate: Color = Color.WHITE
var _base_anim_scale: Vector2 = Vector2.ONE
var _base_anim_pos_y: float = 0.0
var _float_time: float = 0.0
var _hit_anim_playing: bool = false
var _hit_anim_token: int = 0
var _is_enraged: bool = false


func _ready() -> void:
	z_index = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 3

	if is_instance_valid(GameState):
		max_health = GameState.scale_enemy_hp(max_health)
		contact_damage = GameState.scale_damage(contact_damage)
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

	if anim:
		_base_visual_modulate = anim.modulate
		_base_anim_scale = anim.scale
		_base_anim_pos_y = anim.position.y
		_float_time = randf_range(0.0, TAU)
		_setup_animations()
		_play_anim(&"idle")

	_init_boss_hud()


func _init_boss_hud() -> void:
	if health_bar:
		health_bar.max_value = max_health
		health_bar.value = health
	if boss_title_label:
		boss_title_label.text = boss_title
	var bar_col := Color(0.18, 0.72, 1.0, 1.0) if boss_title.to_lower().contains("storm") else Color(0.95, 0.24, 0.22, 1.0)
	BossHudHelper.style_boss_hud(self, health_bar, boss_title_label, bar_col)
	BossHudHelper.update_health(health_bar, health, max_health, false)


func _setup_animations() -> void:
	if anim == null or anim.sprite_frames == null:
		return
	var frames := anim.sprite_frames
	for one_shot in [&"attack", &"skill", &"hit", &"death"]:
		if frames.has_animation(one_shot):
			frames.set_animation_loop(one_shot, false)
	for looping in [&"idle", &"walk"]:
		if frames.has_animation(looping):
			frames.set_animation_loop(looping, true)
	BossFx.tune_animation_speeds(anim, {
		"idle": 5.5,
		"walk": 7.5,
		"attack": 8.5,
		"skill": 7.5,
		"hit": 10.0,
		"death": 4.5,
	})


func _physics_process(delta: float) -> void:
	if _is_dying or _is_phase_transitioning:
		velocity = Vector2.ZERO
		return

	_float_time += delta
	if anim:
		anim.position.y = _base_anim_pos_y + sin(_float_time * 3.4) * 5.0

	if _damage_lock_timer > 0.0:
		_damage_lock_timer = maxf(_damage_lock_timer - delta, 0.0)

	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")

	_boss_physics_process(delta)

	move_and_slide()
	_clamp_to_arena()
	_check_contact_damage()


## Virtual method untuk di-override oleh child class (Red / Blue)
func _boss_physics_process(_delta: float) -> void:
	pass


func _clamp_to_arena() -> void:
	global_position.x = clampf(global_position.x, ARENA_MIN_X, ARENA_MAX_X)
	global_position.y = clampf(global_position.y, ARENA_MIN_Y, ARENA_MAX_Y)


func _check_contact_damage() -> void:
	if _damage_lock_timer > 0.0 or _is_dying:
		return

	if hit_area != null:
		for body in hit_area.get_overlapping_bodies():
			if body.is_in_group("player") and body.has_method("take_damage"):
				if body.get("is_dashing") == true:
					continue
				body.take_damage(contact_damage)
				_damage_lock_timer = damage_cooldown
				break


func _on_hit_area_body_entered(body: Node2D) -> void:
	if _damage_lock_timer > 0.0 or _is_dying or _is_phase_transitioning:
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		if body.get("is_dashing") == true:
			return
		body.take_damage(contact_damage)
		_damage_lock_timer = damage_cooldown


# ============================================================
# DAMAGE & DEATH
# ============================================================

func take_damage(amount: int) -> void:
	if _is_dying or health <= 0 or amount <= 0:
		return
	if _is_invulnerable or _is_phase_transitioning:
		_flash_invulnerable()
		return

	health = maxi(0, health - amount)
	health_changed.emit(health, max_health)
	BossHudHelper.update_health(health_bar, health, max_health, _is_invulnerable)

	if health <= 0:
		die()
	else:
		_on_health_damaged()
		if phase == 1 and health <= int(max_health * 0.5):
			_enter_phase_two()
		else:
			_flash_hit()
			_play_hit_reaction()


func _can_play_hit_anim() -> bool:
	return true


func _play_hit_reaction() -> void:
	if _is_dying or _is_phase_transitioning or not _can_play_hit_anim() or not _has_anim(&"hit"):
		return
	_hit_anim_token += 1
	var token := _hit_anim_token
	_hit_anim_playing = true
	_play_anim(&"hit", true)
	await get_tree().create_timer(0.24).timeout
	if is_instance_valid(self) and not _is_dying and token == _hit_anim_token:
		_hit_anim_playing = false


func trigger_enrage() -> void:
	if _is_enraged or _is_dying:
		return
	_is_enraged = true
	speed *= 1.18
	_base_visual_modulate = Color(1.24, 0.82, 0.82, 1.0)
	if anim:
		anim.modulate = _base_visual_modulate
		BossFx.squash_stretch(anim, _base_anim_scale, Vector2(1.20, 0.85), 0.10, 0.22)
	if boss_title_label:
		var suffix := " (FASE 2 • AMUKAN)" if phase == 2 else " (AMUKAN KEMBAR)"
		boss_title_label.text = "%s%s" % [boss_title, suffix]
		boss_title_label.modulate = Color(1.0, 0.45, 0.35, 1.0)
	BossFx.spawn_callout(self, "AMUKAN KEMBAR!", Color(1.0, 0.48, 0.32, 1.0))
	var scene_root := get_tree().current_scene
	if scene_root:
		BossFx.spawn_impact_ring(scene_root, global_position, 175.0, Color(1.0, 0.38, 0.28, 1.0), 8.0, 0.35)
	if is_instance_valid(SfxManager):
		SfxManager.play("boss_phase2", -7.0, 1.04, 1.12)
	if is_instance_valid(GameState):
		GameState.shake_camera(9.0, 0.30)


func _on_health_damaged() -> void:
	pass


func _enter_phase_two() -> void:
	phase = 2
	_is_phase_transitioning = true
	_is_invulnerable = true
	velocity = Vector2.ZERO

	_on_phase_two_transition_start()

	if boss_title_label:
		var suffix := " (FASE 2 • AMUKAN)" if _is_enraged else " (FASE 2)"
		boss_title_label.text = "%s%s" % [boss_title, suffix]
		boss_title_label.modulate = Color(1.0, 0.85, 0.35, 1.0)
	BossHudHelper.set_phase2_immune(self, health_bar, true, 130.0, health, max_health)

	_play_anim(&"skill" if _has_anim(&"skill") else &"idle", true)

	# Bergerak ke tengah stage saat proses masuk fase 2 (kebal)
	var stage_center := Vector2((ARENA_MIN_X + ARENA_MAX_X) * 0.5, (ARENA_MIN_Y + ARENA_MAX_Y) * 0.5)
	var move_time := minf(phase_move_to_center_time, phase_transition_duration * 0.5)
	var move_tween := create_tween()
	move_tween.tween_property(self, "global_position", stage_center, move_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	if anim:
		var glow_tween := create_tween()
		glow_tween.tween_property(anim, "modulate", Color(1.35, 1.15, 0.55, 1.0), 0.3)

	await get_tree().create_timer(phase_transition_duration).timeout
	if not is_instance_valid(self) or _is_dying:
		return

	if anim:
		anim.modulate = _base_visual_modulate

	_is_phase_transitioning = false
	_is_invulnerable = false
	BossHudHelper.set_phase2_immune(self, health_bar, false, 130.0, health, max_health)
	_on_phase_two_started()


## Virtual hook saat boss mulai masuk transisi fase 2 (untuk membatalkan skill aktif)
func _on_phase_two_transition_start() -> void:
	pass


## Virtual hook setelah transisi fase 2 selesai dan boss kembali bertarung
func _on_phase_two_started() -> void:
	pass


func _flash_invulnerable() -> void:
	BossHudHelper.spawn_immune_popup(self, "IMMUNE!")
	if anim == null:
		return
	anim.modulate = Color(1.0, 0.95, 0.45, 1.0)
	var tween := create_tween()
	var target_col := Color(1.35, 1.15, 0.55, 1.0) if _is_phase_transitioning else _base_visual_modulate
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
	velocity = Vector2.ZERO

	# Matikan tabrakan
	for child in get_children():
		if child is CollisionShape2D:
			child.set_deferred("disabled", true)

	if hit_area:
		hit_area.set_deferred("monitoring", false)

	# Berikan reward koin/pearls
	if is_instance_valid(GameState) and currency_reward > 0:
		GameState.add_currency(currency_reward)

	# Sembunyikan HUD boss
	var canvas := get_node_or_null("CanvasLayer")
	if canvas:
		canvas.visible = false

	# Animasi kematian
	if _has_anim(&"death"):
		anim.play(&"death")
		await anim.animation_finished
	else:
		var fade_tween := create_tween()
		fade_tween.tween_property(self, "modulate:a", 0.0, 0.6)
		await fade_tween.finished

	boss_died.emit()
	queue_free()


# ============================================================
# ANIMATION HELPERS
# ============================================================

func _play_anim(anim_name: StringName, force_restart: bool = false) -> void:
	if anim == null or not _has_anim(anim_name):
		return
	if force_restart or anim.animation != anim_name or not anim.is_playing():
		anim.play(anim_name)


func _has_anim(anim_name: StringName) -> bool:
	return (
		anim != null
		and anim.sprite_frames != null
		and anim.sprite_frames.has_animation(anim_name)
	)


func _get_animation_duration(anim_name: StringName, fallback: float = 0.5) -> float:
	if not _has_anim(anim_name):
		return fallback
	var frames: int = anim.sprite_frames.get_frame_count(anim_name)
	var fps: float = anim.sprite_frames.get_animation_speed(anim_name)
	if fps <= 0.0:
		return fallback
	var playback_speed := absf(anim.speed_scale)
	if playback_speed <= 0.0:
		return fallback
	return maxf(float(frames) / (fps * playback_speed), 0.1)
