class_name AnglerfishBoss
extends CharacterBody2D

const BossFx := preload("res://bosses/boss_fx_helper.gd")

# ============================================================
# ANGLERFISH BOSS — THE LIGHT DECEIVER (FLOOR 3 BOSS)
# ============================================================
# Boss penguasa kegelapan abisal lantai 3.
# Memiliki 2 fase perkembangan HP:
#   Phase 1 (> 50% HP)  : Normal - Serangan dasar (lunge, bite), lentera menyala normal
#   Phase 2 (<= 50% HP) : The Abyss - Jarak pandang player berkurang, teleport ke sisi lain map
#                         (cooldown 15 detik), dan 5 detik setelah teleport lentera mati selama 5 detik.
#
# Rules:
# 1. Serangan normal pemain tidak dapat mengenai boss di luar jarak pandang.
# 2. Teleportasi tidak terjadi saat boss sedang mengeksekusi serangan atau mati.
# 3. Boss memiliki jeda pasca-teleportasi agar pemain dapat bereaksi.
# 4. Pengurangan jarak pandang seimbang dan dipulihkan saat boss mati.
# 5. Transisi fase bersifat one-way latch (hanya aktif 1x saat HP <= 50%).
# ============================================================

signal boss_died
signal health_changed(current: int, maximum: int)

enum BossPhase {
	PHASE_1_NORMAL,
	PHASE_2_ABYSS
}

var is_anglerfish: bool = true
var hide_immune_text: bool = true

const ARENA_MIN_X: float = -920.0
const ARENA_MAX_X: float = 920.0
const ARENA_MIN_Y: float = -430.0
const ARENA_MAX_Y: float = 485.0

const LURE_OFFSET_LEFT := Vector2(-158.0, -29.0)
const LURE_OFFSET_RIGHT := Vector2(158.0, -29.0)
const BITE_OFFSET_LEFT := Vector2(-75.0, 15.0)
const BITE_OFFSET_RIGHT := Vector2(75.0, 15.0)
const MAX_ACTIVE_ORBS: int = 16


class AbyssalLureOrb extends Area2D:
	var speed: float = 285.0
	var damage: int = 1
	var lifetime: float = 2.6
	var radius: float = 13.0
	var sprite_texture: Texture2D = null
	var _elapsed: float = 0.0

	func _ready() -> void:
		z_index = 14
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
			var s := (radius * 2.7) / maxf(1.0, float(sprite_texture.get_width()))
			spr.scale = Vector2(s, s)
			add_child(spr)
		body_entered.connect(_on_body_entered)

	func _physics_process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= lifetime:
			queue_free()
			return
		global_position += Vector2.RIGHT.rotated(rotation) * speed * delta
		if global_position.x < -1080.0 or global_position.x > 1080.0 or global_position.y < -620.0 or global_position.y > 680.0:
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
		if body is StaticBody2D:
			queue_free()

@export_group("Boss Settings")
@export var boss_title: String = "THE LIGHT DECEIVER - ABYSSAL EMPEROR"
@export var max_health: int = 1400
@export var speed: float = 115.0
@export var contact_damage: int = 2
@export var damage_cooldown: float = 0.8
@export var currency_reward: int = 45

@export_group("Attack Timings")
@export var lunge_range: float = 260.0
@export var bite_range: float = 145.0
@export var lunge_cooldown: float = 5.5
@export var bite_cooldown: float = 2.0
@export var lure_orb_cooldown: float = 6.5
@export var lure_orb_speed: float = 285.0
@export var teleport_cooldown_time: float = 15.0
@export var light_off_delay_after_teleport: float = 5.0
@export var light_off_duration: float = 5.0

@export_group("Phase 2 Transition")
@export var phase_transition_duration: float = 2.5
@export var phase_move_to_center_time: float = 0.9
@export var abyss_vision_radius: float = 215.0

@export_group("Prefabs")
@export var teleport_vfx_scene: PackedScene = preload("res://bosses/anglerfish_boss/teleport_vfx.tscn")

@onready var anim: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")
@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D")
@onready var hit_area: Area2D = get_node_or_null("HitArea")
@onready var bite_area: Area2D = get_node_or_null("BiteArea")
@onready var lure_light: PointLight2D = get_node_or_null("LureLight")
@onready var health_bar: ProgressBar = get_node_or_null("CanvasLayer/HealthBar")
@onready var boss_title_label: Label = get_node_or_null("CanvasLayer/BossTitleLabel")

var health: int
var player: Node2D = null
var current_phase: BossPhase = BossPhase.PHASE_1_NORMAL

# One-way phase transition latch
var _phase_2_triggered: bool = false

# Combat states
var _is_dying: bool = false
var _is_invulnerable: bool = true
var _is_phase_transitioning: bool = false
var _is_attacking: bool = false
var _is_lunging: bool = false
var _is_hit: bool = false
var _is_teleport_recovering: bool = false
var _player_damage_lock: float = 0.0
var _hit_anim_token: int = 0
var _action_token: int = 0

# Timers
var _lunge_cd: float = 0.0
var _bite_cd: float = 0.0
var _lure_orb_cd: float = 2.6
var _teleport_cd: float = 0.0
var _post_teleport_light_delay: float = 0.0
var _light_off_timer: float = 0.0
var _is_lamp_extinguished: bool = false

var _body_alpha: float = 0.0
var _time: float = 0.0
var _lunge_dir: Vector2 = Vector2.ZERO
var _base_anim_scale: Vector2 = Vector2.ONE
var _afterimage_timer: float = 0.0
var _lunge_telegraph_active: bool = false
var _lunge_telegraph_timer: float = 0.0
var _lunge_telegraph_total: float = 0.6
var _active_orbs: Array[Node] = []


func _ready() -> void:
	z_index = 2
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 3

	if anim and not anim.animation_finished.is_connected(_on_animation_finished):
		anim.animation_finished.connect(_on_animation_finished)

	if hit_area and not hit_area.body_entered.is_connected(_on_hit_area_body_entered):
		hit_area.body_entered.connect(_on_hit_area_body_entered)

	# BiteArea tidak lagi memberi damage kontak; damage hanya saat rahang menutup di _execute_bite_attack
	if bite_area:
		bite_area.monitoring = false

	if is_instance_valid(GameState):
		max_health = GameState.scale_enemy_hp(max_health)
		contact_damage = GameState.scale_damage(contact_damage)
		speed = GameState.scale_enemy_speed(speed)
		lure_orb_speed = GameState.scale_enemy_speed(lure_orb_speed)
		currency_reward = GameState.scale_currency(currency_reward)

	health = max_health

	add_to_group("enemy")
	add_to_group("boss")

	player = get_tree().get_first_node_in_group("player")

	if anim:
		_base_anim_scale = anim.scale
		_configure_animations()
		BossFx.attach_living_motion(self, anim, {
			"style": "angler_swim",
			"shadow_offset": Vector2(0.0, 138.0),
			"shadow_radius": 148.0,
			"shadow_ratio_y": 0.28,
			"aura_color": Color(0.68, 0.36, 1.0, 1.0),
			"aura_radius": 152.0,
		})
	BossFx.get_glow_orb_texture(Color(0.76, 0.34, 1.0, 1.0), Color(1.0, 0.92, 0.48, 1.0), 36)

	_init_boss_hud()
	_update_facing(-1.0)
	_play_anim("idle")
	_sync_darkness_state(true)


func _configure_animations() -> void:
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
		"idle": 6.5,
		"walk": 9.0,
		"attack": 10.0,
		"skill": 8.5,
		"hit": 11.0,
		"death": 6.5,
	})


func _exit_tree() -> void:
	_cleanup_orbs()


func _init_boss_hud() -> void:
	if health_bar:
		health_bar.max_value = max_health
		health_bar.value = health
	if boss_title_label:
		boss_title_label.text = boss_title
	BossHudHelper.style_boss_hud(self, health_bar, boss_title_label, Color(0.66, 0.28, 0.98, 1.0))
	BossHudHelper.update_health(health_bar, health, max_health, false)


# ---------- Helper Animasi ----------

func _has_anim(anim_name: String) -> bool:
	return anim != null and anim.sprite_frames != null and anim.sprite_frames.has_animation(anim_name)


func _play_anim(anim_name: String, force_restart: bool = false) -> void:
	if not _has_anim(anim_name):
		return
	if force_restart or anim.animation != anim_name or not anim.is_playing():
		anim.play(anim_name)


func _on_animation_finished() -> void:
	if _is_dying and anim:
		if anim.animation == "death":
			anim.pause()
			if anim.sprite_frames:
				anim.frame = anim.sprite_frames.get_frame_count("death") - 1
		return

	if anim and anim.animation == "hit":
		_is_hit = false


func _get_visual_node() -> CanvasItem:
	if anim != null:
		return anim
	if sprite != null:
		return sprite
	return null


func is_in_player_vision() -> bool:
	if FloorDarkness.active_instance == null or not is_instance_valid(FloorDarkness.active_instance):
		return true
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		if player == null or not is_instance_valid(player):
			return false
	var radius: float = FloorDarkness.get_player_light_reveal_radius()
	return global_position.distance_to(player.global_position) <= radius


func _sync_darkness_state(snap_alpha: bool = false) -> void:
	var god_mode_active: bool = is_instance_valid(GameState) and GameState.god_mode
	var in_vision: bool = is_in_player_vision()
	_is_invulnerable = _is_phase_transitioning or (not god_mode_active and not in_vision)
	if snap_alpha:
		_body_alpha = 1.0 if (in_vision or _is_phase_transitioning) else 0.0
		var visual := _get_visual_node()
		if visual:
			visual.modulate.a = _body_alpha


# ---------- Damage System ke Player ----------

func _damage_player(amount: int, lock_time: float = 0.6) -> bool:
	if player == null or not is_instance_valid(player) or not player.has_method("take_damage"):
		return false
	if _player_damage_lock > 0.0 or _is_dying or health <= 0:
		return false
	if player.get("is_dashing") == true:
		return false

	player.take_damage(amount)
	_player_damage_lock = lock_time
	return true


func _check_contact_damage() -> void:
	if _is_dying or health <= 0 or _player_damage_lock > 0.0:
		return

	# 1. Cek HitArea badan
	if hit_area:
		for body in hit_area.get_overlapping_bodies():
			if body.is_in_group("player"):
				_damage_player(contact_damage, damage_cooldown)
				return

	# 2. Cek jarak radius badan cadangan (~80px)
	if player and is_instance_valid(player):
		if global_position.distance_to(player.global_position) <= 80.0:
			_damage_player(contact_damage, damage_cooldown)


func _on_hit_area_body_entered(body: Node2D) -> void:
	if _is_phase_transitioning:
		return
	if body.is_in_group("player"):
		_check_contact_damage()


func _physics_process(delta: float) -> void:
	if _is_dying:
		velocity = Vector2.ZERO
		return

	# Sinkronkan status kebal agar bullet/laser/shockwave tidak bisa melukai boss di tempat gelap
	_sync_darkness_state(false)

	_time += delta
	if _player_damage_lock > 0.0:
		_player_damage_lock = maxf(_player_damage_lock - delta, 0.0)

	var is_busy := _is_attacking or _is_lunging or _is_teleport_recovering or _is_phase_transitioning
	if not is_busy:
		_lunge_cd = maxf(_lunge_cd - delta, 0.0)
		_bite_cd = maxf(_bite_cd - delta, 0.0)
		_lure_orb_cd = maxf(_lure_orb_cd - delta, 0.0)
	if not _is_phase_transitioning and not _is_teleport_recovering:
		_teleport_cd = maxf(_teleport_cd - delta, 0.0)
	if _lunge_telegraph_active:
		_lunge_telegraph_timer = maxf(_lunge_telegraph_timer - delta, 0.0)
		queue_redraw()
	if lure_light and lure_light.enabled and not _is_phase_transitioning and not _lunge_telegraph_active:
		lure_light.energy = 1.2 + 0.18 * sin(_time * 4.2)

	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		if player == null or not is_instance_valid(player):
			return

	# 1. Update visibilitas tubuh (halus dan responsif terhadap batas cahaya player)
	var in_vision := is_in_player_vision()
	var target_alpha := 1.0 if (in_vision or _is_phase_transitioning) else 0.0
	var fade_rate := 7.5 if target_alpha > _body_alpha else 5.0
	_body_alpha = move_toward(_body_alpha, target_alpha, delta * fade_rate)
	var visual := _get_visual_node()
	if visual:
		visual.modulate.a = _body_alpha

	if _is_phase_transitioning:
		velocity = Vector2.ZERO
		return

	# 2. Proses Kemampuan Berdasarkan Fase
	_process_phase_mechanics(delta)

	# 3. Handle Gerakan & Serangan
	if _is_teleport_recovering:
		# Rule 4: Boss memiliki jeda pemulihan setelah teleportasi agar pemain dapat bereaksi
		velocity = Vector2.ZERO
		if not _is_hit:
			_play_anim("idle")
		move_and_slide()
		_check_contact_damage()
		return

	if _is_lunging:
		var lunge_mult := 3.1 if current_phase == BossPhase.PHASE_2_ABYSS else 2.7
		velocity = _lunge_dir * (speed * lunge_mult)
		if not _is_hit:
			_play_anim("attack")
		_afterimage_timer += delta
		if _afterimage_timer >= 0.06:
			_afterimage_timer = 0.0
			BossFx.spawn_afterimage(anim, Color(0.72, 0.36, 1.0, 0.52 * maxf(_body_alpha, 0.35)), 0.24)
		move_and_slide()
		_clamp_to_arena()
		# Saat lunge dash menabrak player, berikan damage charge kuat
		if player and is_instance_valid(player):
			if global_position.distance_to(player.global_position) <= 90.0:
				_damage_player(contact_damage + 1, 0.7)
		_check_contact_damage()
		return

	if _is_attacking:
		velocity = Vector2.ZERO
		move_and_slide()
		_check_contact_damage()
		return

	# Pilih aksi serangan jika siap (Bite -> Lure Orb Pulse -> Lunge)
	var dist_to_player := global_position.distance_to(player.global_position)
	if dist_to_player <= bite_range and _bite_cd <= 0.0:
		_execute_bite_attack()
		return
	elif dist_to_player > bite_range * 0.9 and _lure_orb_cd <= 0.0:
		_execute_lure_orb_skill()
		return
	elif dist_to_player <= lunge_range and _lunge_cd <= 0.0:
		_execute_lunge_attack()
		return

	# Pergerakan normal mendekati player (lebih cepat di Phase 2)
	var dir := global_position.direction_to(player.global_position)
	var move_speed := speed * (1.2 if current_phase == BossPhase.PHASE_2_ABYSS else 1.0)
	velocity = dir * move_speed
	_update_facing(dir.x)
	move_and_slide()
	_clamp_to_arena()
	_check_contact_damage()

	# Update animasi gerakan jika tidak sedang terkena hit
	if not _is_hit:
		if velocity.length_squared() > 10.0:
			_play_anim("walk")
		else:
			_play_anim("idle")


func _update_facing(dir_x: float) -> void:
	if absf(dir_x) < 0.05:
		return
	var facing_right: bool = dir_x > 0.0
	if anim:
		anim.flip_h = facing_right
	if sprite:
		sprite.flip_h = facing_right
	if lure_light:
		lure_light.position = LURE_OFFSET_RIGHT if facing_right else LURE_OFFSET_LEFT
	if bite_area:
		bite_area.position = BITE_OFFSET_RIGHT if facing_right else BITE_OFFSET_LEFT


# ============================================================
# PHASE MECHANICS (FASE 1 - 2)
# ============================================================

func _check_phase_transitions() -> void:
	if health <= 0:
		return
	var hp_pct: float = float(health) / float(max_health)

	# Phase 2 — The Abyss (<= 50% HP)
	if hp_pct <= 0.50 and not _phase_2_triggered:
		_enter_phase_two()


func _enter_phase_two() -> void:
	_phase_2_triggered = true
	current_phase = BossPhase.PHASE_2_ABYSS
	_is_phase_transitioning = true
	_is_invulnerable = true
	_action_token += 1
	var token := _action_token

	_is_attacking = false
	_is_lunging = false
	_is_teleport_recovering = false
	_lunge_telegraph_active = false
	velocity = Vector2.ZERO
	queue_redraw()

	var stage_center := Vector2((ARENA_MIN_X + ARENA_MAX_X) * 0.5, (ARENA_MIN_Y + ARENA_MAX_Y) * 0.5)
	var to_center := stage_center - global_position
	if absf(to_center.x) > 4.0:
		_update_facing(to_center.x)
	_play_anim("walk", true)

	# Pasang cahaya lembut sementara agar boss terlihat jelas saat kamera zoom in di Floor 3 yang gelap
	var cutscene_light := _create_cutscene_light()
	if cutscene_light:
		var light_in := create_tween()
		light_in.tween_property(cutscene_light, "energy", 1.35, 0.55)

	if lure_light:
		lure_light.enabled = true
		lure_light.color = Color(0.82, 0.48, 1.0)
		lure_light.energy = 1.6

	var move_time := minf(phase_move_to_center_time, 0.85)
	var hold_time := maxf(0.75, phase_transition_duration - move_time - 0.65)
	var on_peak := func() -> void:
		if not is_instance_valid(self) or _is_dying:
			return
		_trigger_phase_banner("FASE 2: KEGELAPAN ABISAL")
		if FloorDarkness.active_instance and is_instance_valid(FloorDarkness.active_instance):
			FloorDarkness.active_instance.abyss_vision_radius = abyss_vision_radius
		FloorDarkness.set_abyss_vision_active(true, 1.8)
		_play_anim("skill", true)
		if anim:
			BossFx.squash_stretch(anim, _base_anim_scale, Vector2(1.18, 0.86), 0.10, 0.22)
		if lure_light:
			lure_light.enabled = true
			lure_light.energy = 2.2
			lure_light.color = Color(0.82, 0.48, 1.0)
		var scene_root := get_tree().current_scene
		if scene_root:
			BossFx.spawn_impact_ring(scene_root, global_position, 195.0, Color(0.74, 0.36, 1.0, 1.0), 9.0, 0.40)

	await BossHudHelper.play_phase2_cutscene(self, stage_center, {
		"move_time": move_time,
		"hold_time": hold_time,
		"return_time": 0.65,
		"zoom_scale": 1.40,
		"shake_intensity": 9.5,
		"shake_duration": 0.40,
		"on_peak": on_peak,
	})

	if cutscene_light and is_instance_valid(cutscene_light):
		var light_out := cutscene_light.create_tween()
		light_out.tween_property(cutscene_light, "energy", 0.0, 0.35)
		light_out.tween_callback(cutscene_light.queue_free)

	if not is_instance_valid(self) or _is_dying or token != _action_token:
		return

	if lure_light:
		lure_light.energy = 1.25
		lure_light.color = Color(0.78, 0.45, 1.0)

	_is_phase_transitioning = false
	_sync_darkness_state(true)
	# Jeda singkat sebelum teleportasi pertama di Phase 2
	_teleport_cd = 1.0


func _create_cutscene_light() -> PointLight2D:
	var light := PointLight2D.new()
	light.name = "Phase2CutsceneLight"
	var tex := GradientTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 0.85, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(0.88, 0.78, 1.0, 0.82),
		Color(0.55, 0.35, 0.90, 0.32),
		Color(0.0, 0.0, 0.0, 0.0)
	])
	tex.gradient = grad
	light.texture = tex
	light.scale = Vector2(2.6, 2.6)
	light.energy = 0.0
	light.color = Color(0.82, 0.68, 1.0, 1.0)
	add_child(light)
	return light


func _process_phase_mechanics(delta: float) -> void:
	if current_phase != BossPhase.PHASE_2_ABYSS:
		return

	# 1. Timer mati lampu 5 detik setelah teleportasi (durasi mati: 5 detik)
	if _post_teleport_light_delay > 0.0:
		_post_teleport_light_delay = maxf(_post_teleport_light_delay - delta, 0.0)
		if _post_teleport_light_delay <= 0.0:
			_is_lamp_extinguished = true
			_light_off_timer = light_off_duration
			if lure_light:
				lure_light.enabled = false
			BossFx.spawn_callout(self, "LENTERA PADAM!", Color(0.76, 0.48, 1.0, 1.0))
			if is_instance_valid(SfxManager):
				SfxManager.play("boss_lamp_off", -9.5, 0.94, 1.04)
	elif _is_lamp_extinguished:
		_light_off_timer = maxf(_light_off_timer - delta, 0.0)
		if _light_off_timer <= 0.0:
			_is_lamp_extinguished = false
			if lure_light:
				lure_light.enabled = true

	# 2. Teleportasi ke sisi lain map (cooldown 15 detik)
	if _teleport_cd <= 0.0 and not _is_attacking and not _is_lunging and not _is_teleport_recovering:
		_execute_abyssal_teleport()


func _execute_abyssal_teleport() -> void:
	_teleport_cd = teleport_cooldown_time
	_play_anim("skill", true)

	# Munculkan VFX di posisi asal sebelum menghilang
	if teleport_vfx_scene:
		var leave_vfx := teleport_vfx_scene.instantiate() as Node2D
		if leave_vfx:
			leave_vfx.global_position = global_position
			get_parent().add_child(leave_vfx)

	# Pilih lokasi di sisi lain map
	var target_pos := _get_safe_teleport_point()

	# Munculkan indikator visual di lokasi target
	if teleport_vfx_scene:
		var arrive_vfx := teleport_vfx_scene.instantiate() as Node2D
		if arrive_vfx:
			arrive_vfx.global_position = target_pos
			get_parent().add_child(arrive_vfx)

	# Boss berpindah ke sisi lain map
	global_position = target_pos
	_clamp_to_arena()
	velocity = Vector2.ZERO
	_sync_darkness_state(true)

	var scene_root := get_tree().current_scene
	if scene_root:
		BossFx.spawn_impact_ring(scene_root, global_position, 130.0, Color(0.74, 0.38, 1.0, 1.0), 6.0, 0.30)
	if is_instance_valid(SfxManager):
		SfxManager.play("boss_teleport", -8.5, 0.95, 1.06)

	if player and is_instance_valid(player):
		_update_facing(global_position.direction_to(player.global_position).x)

	# Pastikan lampu menyala saat teleport, lalu padam 5 detik kemudian selama 5 detik
	_is_lamp_extinguished = false
	_light_off_timer = 0.0
	_post_teleport_light_delay = light_off_delay_after_teleport
	if lure_light:
		lure_light.enabled = true

	# Jeda singkat setelah teleportasi agar pemain dapat bereaksi, lalu lepaskan Lure Orbs
	_is_teleport_recovering = true
	_play_anim("idle", true)
	await get_tree().create_timer(1.0).timeout
	if is_instance_valid(self) and not _is_dying:
		_is_teleport_recovering = false
		if not _is_phase_transitioning and player and is_instance_valid(player):
			_fire_lure_orb_fan(3)


func _is_teleport_point_clear(pos: Vector2) -> bool:
	var space := get_world_2d().direct_space_state
	if space == null:
		return true
	var circle := CircleShape2D.new()
	circle.radius = 90.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = circle
	query.transform = Transform2D(0.0, pos)
	query.collision_mask = 1
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.exclude = [get_rid()]
	return space.intersect_shape(query, 1).is_empty()


func _get_safe_teleport_point() -> Vector2:
	for _i in range(12):
		var candidate := _get_opposite_side_arena_point()
		if _is_teleport_point_clear(candidate):
			return candidate
	# Cadangan: titik aman di dalam oktagon arena (X dipersempit)
	var ref_x := player.global_position.x if (player and is_instance_valid(player)) else global_position.x
	var fallback := Vector2(-600.0 if ref_x > 0.0 else 600.0, 20.0)
	for y in [20.0, -150.0, 200.0, 350.0, -300.0]:
		fallback.y = y
		if _is_teleport_point_clear(fallback):
			return fallback
	fallback.y = 20.0
	return fallback


func _get_opposite_side_arena_point() -> Vector2:
	var center_x := (ARENA_MIN_X + ARENA_MAX_X) * 0.5
	var center_y := (ARENA_MIN_Y + ARENA_MAX_Y) * 0.5
	var ref_pos := player.global_position if (player and is_instance_valid(player)) else global_position

	# Pilih sisi horizontal yang berlawanan di map
	var target_x_min: float
	var target_x_max: float
	if ref_pos.x <= center_x:
		target_x_min = lerpf(center_x, ARENA_MAX_X, 0.45)
		target_x_max = ARENA_MAX_X
	else:
		target_x_min = ARENA_MIN_X
		target_x_max = lerpf(center_x, ARENA_MIN_X, 0.45)

	# Pilih sisi vertikal yang berlawanan agar posisi benar-benar di seberang map
	var target_y_min: float = ARENA_MIN_Y
	var target_y_max: float = ARENA_MAX_Y
	if ref_pos.y <= center_y:
		target_y_min = center_y
	else:
		target_y_max = center_y

	return Vector2(
		randf_range(target_x_min, target_x_max),
		randf_range(target_y_min, target_y_max)
	)


func _trigger_phase_banner(phase_name: String) -> void:
	if boss_title_label:
		boss_title_label.text = "%s  —  %s" % [boss_title, phase_name]
		var orig_mod := boss_title_label.modulate
		boss_title_label.modulate = Color(0.84, 0.56, 1.0, 1.0)
		var tween := create_tween()
		tween.tween_property(boss_title_label, "modulate", orig_mod, 1.5)


# ============================================================
# ATTACK & SKILL SEQUENCES (LUNGE, BITE, ABYSSAL LURE ORBS)
# ============================================================

func _execute_lure_orb_skill() -> void:
	_is_attacking = true
	_action_token += 1
	var token := _action_token
	var is_p2 := current_phase == BossPhase.PHASE_2_ABYSS
	_lure_orb_cd = lure_orb_cooldown * (0.85 if is_p2 else 1.0)
	if player and is_instance_valid(player):
		_update_facing(global_position.direction_to(player.global_position).x)
	velocity = Vector2.ZERO

	_play_anim("skill", true)
	if anim:
		BossFx.squash_stretch(anim, _base_anim_scale, Vector2(0.86, 1.16), 0.12, 0.20)
	if lure_light:
		lure_light.energy = 2.4
		lure_light.color = Color(1.0, 0.88, 0.42)

	await get_tree().create_timer(0.45 if is_p2 else 0.52).timeout
	if not is_instance_valid(self) or _is_dying or token != _action_token:
		return

	_fire_lure_orb_fan(5 if is_p2 else 3)
	if anim:
		BossFx.squash_stretch(anim, _base_anim_scale, Vector2(1.16, 0.88), 0.06, 0.16)
	if lure_light:
		lure_light.energy = 1.25
		lure_light.color = Color(0.78, 0.45, 1.0)

	await get_tree().create_timer(0.38).timeout
	if is_instance_valid(self) and token == _action_token:
		_lure_orb_cd = lure_orb_cooldown * (0.85 if is_p2 else 1.0)
		_lunge_cd = maxf(_lunge_cd, 1.3)
		_is_attacking = false


func _fire_lure_orb_fan(count: int) -> void:
	var scene_root := get_tree().current_scene
	if scene_root == null or player == null or not is_instance_valid(player):
		return

	var origin := lure_light.global_position if lure_light else global_position
	var base_ang := (player.global_position - origin).angle()
	var spread_step := deg_to_rad(18.0 if count >= 5 else 20.0)
	var half := float(count - 1) * 0.5
	var orb_tex := BossFx.get_glow_orb_texture(Color(0.76, 0.34, 1.0, 1.0), Color(1.0, 0.92, 0.48, 1.0), 36)
	var dmg := GameState.scale_damage(1) if is_instance_valid(GameState) else 1

	for idx in range(_active_orbs.size() - 1, -1, -1):
		if not is_instance_valid(_active_orbs[idx]):
			_active_orbs.remove_at(idx)

	for i in range(count):
		while _active_orbs.size() >= MAX_ACTIVE_ORBS:
			var oldest: Node = _active_orbs.pop_front()
			if is_instance_valid(oldest):
				oldest.queue_free()
		var ang := base_ang + (float(i) - half) * spread_step
		var orb := AbyssalLureOrb.new()
		orb.speed = lure_orb_speed * (1.10 if current_phase == BossPhase.PHASE_2_ABYSS else 1.0)
		orb.damage = dmg
		orb.sprite_texture = orb_tex
		scene_root.add_child(orb)
		orb.global_position = origin
		orb.global_rotation = ang
		_active_orbs.append(orb)

	BossFx.spawn_impact_ring(scene_root, origin, 78.0, Color(0.86, 0.52, 1.0, 1.0), 5.0, 0.24)
	if is_instance_valid(SfxManager):
		SfxManager.play("laser", -11.0, 0.88, 1.02)


func _cleanup_orbs() -> void:
	for o in _active_orbs:
		if is_instance_valid(o):
			o.queue_free()
	_active_orbs.clear()


func _execute_lunge_attack() -> void:
	_is_attacking = true
	_action_token += 1
	var token := _action_token
	var is_p2 := current_phase == BossPhase.PHASE_2_ABYSS
	_lunge_cd = lunge_cooldown * (0.82 if is_p2 else 1.0)
	_lunge_dir = global_position.direction_to(player.global_position)
	_update_facing(_lunge_dir.x)
	velocity = Vector2.ZERO

	# Telegraph: animasi skill + garis incaran menyala + lentera terang
	var windup := 0.52 if is_p2 else 0.62
	_lunge_telegraph_active = true
	_lunge_telegraph_total = windup
	_lunge_telegraph_timer = windup
	queue_redraw()
	_play_anim("skill", true)
	if anim:
		BossFx.squash_stretch(anim, _base_anim_scale, Vector2(0.86, 1.15), 0.14, 0.22)
	if lure_light:
		lure_light.energy = 2.4
		lure_light.color = Color(1.0, 0.85, 0.3)

	await get_tree().create_timer(windup).timeout
	if not is_instance_valid(self) or _is_dying or token != _action_token:
		return

	_lunge_telegraph_active = false
	queue_redraw()

	# Lunge forward — animasi attack + afterimage + SFX saat melesat
	_is_attacking = false
	_is_lunging = true
	_afterimage_timer = 0.0
	_play_anim("attack", true)
	if anim:
		BossFx.squash_stretch(anim, _base_anim_scale, Vector2(1.22, 0.84), 0.06, 0.16)
	if is_instance_valid(SfxManager):
		SfxManager.play("enemy_lunge", -9.5, 0.82, 0.94)
	if is_instance_valid(GameState):
		GameState.shake_camera(5.5, 0.18)

	if lure_light:
		lure_light.energy = 1.3
		lure_light.color = Color(0.78, 0.45, 1.0)

	await get_tree().create_timer(0.42 if is_p2 else 0.38).timeout
	if not is_instance_valid(self) or token != _action_token:
		return

	_lunge_cd = lunge_cooldown * (0.85 if is_p2 else 1.0)
	_lure_orb_cd = maxf(_lure_orb_cd, 1.3)
	_bite_cd = maxf(_bite_cd, 1.0)
	_is_lunging = false


func _execute_bite_attack() -> void:
	_is_attacking = true
	_action_token += 1
	var token := _action_token
	var is_p2 := current_phase == BossPhase.PHASE_2_ABYSS
	_bite_cd = bite_cooldown * (0.85 if is_p2 else 1.0)
	var dir := global_position.direction_to(player.global_position)
	_update_facing(dir.x)
	velocity = Vector2.ZERO

	_play_anim("attack", true)
	if anim:
		BossFx.squash_stretch(anim, _base_anim_scale, Vector2(0.90, 1.14), 0.08, 0.14)

	# Jeda windup rahang terbuka
	await get_tree().create_timer(0.24 if is_p2 else 0.26).timeout
	if not is_instance_valid(self) or _is_dying or token != _action_token:
		return

	var bite_pos := bite_area.global_position if bite_area else (global_position + dir * 70.0)
	var scene_root := get_tree().current_scene
	if scene_root:
		BossFx.spawn_jaw_chomp(scene_root, bite_pos, dir, 72.0, Color(0.82, 0.36, 1.0, 1.0))
	if anim:
		BossFx.squash_stretch(anim, _base_anim_scale, Vector2(1.20, 0.86), 0.05, 0.15)
	if is_instance_valid(SfxManager):
		SfxManager.play("boss_bite", -8.5, 0.92, 1.04)
	if is_instance_valid(GameState):
		GameState.shake_camera(6.0, 0.16)

	# Damage gigitan hanya saat rahang menutup (cek jarak ke mulut boss)
	if player and is_instance_valid(player):
		if bite_pos.distance_to(player.global_position) <= 95.0 or global_position.distance_to(player.global_position) <= 105.0:
			_damage_player(contact_damage + 1, 0.6)

	await get_tree().create_timer(0.32 if is_p2 else 0.35).timeout
	if is_instance_valid(self) and token == _action_token:
		_bite_cd = bite_cooldown * (0.85 if is_p2 else 1.0)
		_lunge_cd = maxf(_lunge_cd, 1.0)
		_is_attacking = false


func _clamp_to_arena() -> void:
	global_position.x = clampf(global_position.x, ARENA_MIN_X, ARENA_MAX_X)
	global_position.y = clampf(global_position.y, ARENA_MIN_Y, ARENA_MAX_Y)


# ============================================================
# DAMAGE & DEATH
# ============================================================

func take_hazard_damage(amount: int) -> void:
	if _is_dying or health <= 0 or _is_phase_transitioning:
		return
	var god_mode_active := is_instance_valid(GameState) and GameState.god_mode
	if not god_mode_active and not is_in_player_vision():
		return
	take_damage(amount)


func take_damage(amount: int) -> void:
	if _is_dying or health <= 0:
		return
	if _is_phase_transitioning:
		return

	# Rule 1: Serangan normal pemain tidak dapat mengenai boss di luar sorotan cahaya (kecuali God Mode aktif)
	var god_mode_active := is_instance_valid(GameState) and GameState.god_mode
	var in_vision := is_in_player_vision()
	_is_invulnerable = (not god_mode_active) and (not in_vision)
	if _is_invulnerable:
		_deflect_effect()
		return

	health = maxi(health - amount, 0)
	health_changed.emit(health, max_health)
	BossHudHelper.update_health(health_bar, health, max_health)

	_flash()
	_check_phase_transitions()

	if health <= 0:
		die()
	else:
		_trigger_hit_anim()


func _trigger_hit_anim() -> void:
	if _is_dying or _is_attacking or _is_lunging:
		return

	_is_hit = true
	_play_anim("hit", true)
	var my_token := _hit_anim_token + 1
	_hit_anim_token = my_token
	get_tree().create_timer(0.28).timeout.connect(func():
		if _hit_anim_token == my_token and not _is_dying:
			_is_hit = false
	)


func _flash() -> void:
	var visual := _get_visual_node()
	if visual == null:
		return
	visual.modulate = Color(1.0, 0.4, 0.4, _body_alpha)
	await get_tree().create_timer(0.08).timeout
	if is_instance_valid(self):
		var v := _get_visual_node()
		if v:
			v.modulate = Color(1.0, 1.0, 1.0, _body_alpha)


func _deflect_effect() -> void:
	if is_instance_valid(SfxManager):
		SfxManager.play("boss_immune", -11.0, 0.92, 1.08, 120)
	if lure_light:
		var orig_col := lure_light.color
		lure_light.color = Color(0.5, 0.1, 0.8)
		await get_tree().create_timer(0.09).timeout
		if is_instance_valid(self) and lure_light:
			lure_light.color = orig_col


func die() -> void:
	if _is_dying:
		return
	_is_dying = true
	_action_token += 1
	_is_attacking = false
	_is_lunging = false
	_is_teleport_recovering = false
	_lunge_telegraph_active = false
	_is_hit = false
	_post_teleport_light_delay = 0.0
	_light_off_timer = 0.0
	_is_lamp_extinguished = false

	velocity = Vector2.ZERO
	queue_redraw()
	_cleanup_orbs()

	# Nonaktifkan area dan tabrakan
	if hit_area:
		hit_area.set_deferred("monitoring", false)
	if bite_area:
		bite_area.set_deferred("monitoring", false)
	if collision_shape:
		collision_shape.set_deferred("disabled", true)

	var canvas := get_node_or_null("CanvasLayer")
	if canvas:
		canvas.visible = false

	# Pulihkan radius penglihatan saat boss mati
	FloorDarkness.set_abyss_vision_active(false, 1.5)

	if is_instance_valid(GameState) and currency_reward > 0:
		GameState.add_currency(currency_reward)

	var visual := _get_visual_node()
	if visual:
		visual.modulate = Color.WHITE
	if anim and _has_anim("death"):
		_play_anim("death", true)
		await anim.animation_finished
		if not is_instance_valid(self) or not is_inside_tree():
			return
		await get_tree().create_timer(0.25).timeout

	if not is_instance_valid(self) or not is_inside_tree():
		return
	boss_died.emit()

	if is_instance_valid(self):
		var tween := create_tween()
		tween.tween_property(self, "modulate:a", 0.0, 0.55)
		tween.tween_callback(queue_free)


func _draw() -> void:
	if not _lunge_telegraph_active or _lunge_telegraph_total <= 0.0:
		return
	var prog := clampf(1.0 - (_lunge_telegraph_timer / _lunge_telegraph_total), 0.0, 1.0)
	var fwd := _lunge_dir.normalized()
	var perp := Vector2(-fwd.y, fwd.x)
	var dist := 300.0 if current_phase == BossPhase.PHASE_2_ABYSS else 255.0
	var half_w := 38.0
	var cur_w := lerpf(8.0, half_w, prog)
	var outer := PackedVector2Array([perp * half_w, fwd * dist + perp * half_w, fwd * dist - perp * half_w, -perp * half_w])
	var inner := PackedVector2Array([perp * cur_w, fwd * dist + perp * cur_w, fwd * dist - perp * cur_w, -perp * cur_w])
	draw_colored_polygon(outer, Color(0.74, 0.30, 1.0, 0.16))
	draw_colored_polygon(inner, Color(1.0, 0.85, 0.35, 0.30))
	draw_polyline(PackedVector2Array([outer[0], outer[1], outer[2], outer[3], outer[0]]), Color(0.95, 0.78, 1.0, 0.90), 3.0)
