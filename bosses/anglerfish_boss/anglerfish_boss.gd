class_name AnglerfishBoss
extends CharacterBody2D

# ============================================================
# ANGLERFISH BOSS — THE LIGHT DECEIVER (FLOOR 3 BOSS)
# ============================================================
# Boss penguasa kegelapan abisal lantai 3.
# Memiliki 4 fase perkembangan HP:
#   Phase 1 (100-76% HP) : The Hunter  - Serangan dasar (lunge, bite), lentera menyala
#   Phase 2 (75-51% HP)  : The Deceiver- Light Extinction (lentera sesekali mati) & Fake Lure (lampu palsu)
#   Phase 3 (50-26% HP)  : The Abyss   - Vision Reduction (jarak pandang mengecil ke 165px)
#   Phase 4 (25-0% HP)   : The Predator- Abyssal Teleportation saat tidak terlihat + indikator visual
#
# Rules:
# 1. Serangan normal pemain tidak dapat mengenai boss di luar jarak pandang.
# 2. Lampu palsu tidak dapat menerima damage.
# 3. Teleportasi tidak terjadi saat boss diserang atau sedang mengeksekusi serangan.
# 4. Boss memiliki jeda pasca-teleportasi agar pemain dapat bereaksi.
# 5. Pengurangan jarak pandang seimbang.
# 6. Transisi fase bersifat one-way latch (hanya aktif 1x pada tiap ambang HP).
# ============================================================

signal boss_died
signal health_changed(current: int, maximum: int)

enum BossPhase {
	PHASE_1_HUNTER,
	PHASE_2_DECEIVER,
	PHASE_3_ABYSS,
	PHASE_4_PREDATOR
}

var is_anglerfish: bool = true

const ARENA_MIN_X: float = -680.0
const ARENA_MAX_X: float = 680.0
const ARENA_MIN_Y: float = -320.0
const ARENA_MAX_Y: float = 360.0

const LURE_OFFSET_LEFT := Vector2(-158.0, -29.0)
const LURE_OFFSET_RIGHT := Vector2(158.0, -29.0)
const BITE_OFFSET_LEFT := Vector2(-75.0, 15.0)
const BITE_OFFSET_RIGHT := Vector2(75.0, 15.0)

@export_group("Boss Settings")
@export var boss_title: String = "THE LIGHT DECEIVER - ABYSSAL EMPEROR"
@export var max_health: int = 75
@export var speed: float = 115.0
@export var contact_damage: int = 2
@export var damage_cooldown: float = 0.8
@export var currency_reward: int = 45

@export_group("Attack Timings")
@export var lunge_range: float = 260.0
@export var bite_range: float = 145.0
@export var lunge_cooldown: float = 4.2
@export var bite_cooldown: float = 1.5
@export var decoy_cooldown: float = 16.0
@export var decoy_count_min: int = 3
@export var decoy_count_max: int = 4
@export var teleport_cooldown_time: float = 7.0

@export_group("Prefabs")
@export var fake_lure_scene: PackedScene = preload("res://bosses/anglerfish_boss/fake_lure.tscn")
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
var current_phase: BossPhase = BossPhase.PHASE_1_HUNTER

# One-way phase transition latches (Rule 6)
var _phase_2_triggered: bool = false
var _phase_3_triggered: bool = false
var _phase_4_triggered: bool = false

# Combat states
var _is_dying: bool = false
var _is_attacking: bool = false
var _is_lunging: bool = false
var _is_skill_active: bool = false
var _is_hit: bool = false
var _is_teleport_recovering: bool = false
var _player_damage_lock: float = 0.0
var _hit_anim_token: int = 0

# Timers
var _lunge_cd: float = 0.0
var _bite_cd: float = 0.0
var _teleport_cd: float = 4.0
var _fake_lure_cd: float = 4.0
var _light_extinction_timer: float = 0.0
var _is_lamp_extinguished: bool = false

var _body_alpha: float = 0.0
var _time: float = 0.0
var _lunge_dir: Vector2 = Vector2.ZERO


func _ready() -> void:
	z_index = 2
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 3

	if anim and not anim.animation_finished.is_connected(_on_animation_finished):
		anim.animation_finished.connect(_on_animation_finished)

	if hit_area and not hit_area.body_entered.is_connected(_on_hit_area_body_entered):
		hit_area.body_entered.connect(_on_hit_area_body_entered)

	if bite_area and not bite_area.body_entered.is_connected(_on_bite_area_body_entered):
		bite_area.body_entered.connect(_on_bite_area_body_entered)

	if is_instance_valid(GameState):
		max_health = GameState.scale_enemy_hp(max_health)
		contact_damage = GameState.scale_damage(contact_damage)
		speed = GameState.scale_enemy_speed(speed)
		currency_reward = GameState.scale_currency(currency_reward)

	health = max_health

	add_to_group("enemy")
	add_to_group("boss")

	player = get_tree().get_first_node_in_group("player")

	_init_boss_hud()
	_update_facing(-1.0)
	_play_anim("idle")


func _init_boss_hud() -> void:
	if health_bar:
		health_bar.max_value = max_health
		health_bar.value = health
	if boss_title_label:
		boss_title_label.text = boss_title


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
	if player == null or not is_instance_valid(player):
		return false
	var radius: float = FloorDarkness.get_player_vision_radius()
	return global_position.distance_to(player.global_position) <= radius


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
	if body.is_in_group("player"):
		_check_contact_damage()


func _on_bite_area_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and _is_attacking:
		_damage_player(contact_damage + 2, 0.6)


func _physics_process(delta: float) -> void:
	if _is_dying:
		velocity = Vector2.ZERO
		_play_anim("death")
		return

	_time += delta
	if _player_damage_lock > 0.0:
		_player_damage_lock = maxf(_player_damage_lock - delta, 0.0)

	_lunge_cd = maxf(_lunge_cd - delta, 0.0)
	_bite_cd = maxf(_bite_cd - delta, 0.0)
	_teleport_cd = maxf(_teleport_cd - delta, 0.0)
	_fake_lure_cd = maxf(_fake_lure_cd - delta, 0.0)

	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		if player == null or not is_instance_valid(player):
			return

	# 1. Update visibilitas tubuh (halus)
	var in_vision := is_in_player_vision()
	var target_alpha := 1.0 if in_vision else 0.0
	_body_alpha = move_toward(_body_alpha, target_alpha, delta * 3.0)
	var visual := _get_visual_node()
	if visual:
		visual.modulate.a = _body_alpha

	# 2. Proses Kemampuan Berdasarkan Fase
	_process_phase_mechanics(delta, in_vision)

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
		velocity = _lunge_dir * (speed * 2.8)
		if not _is_hit:
			_play_anim("attack")
		move_and_slide()
		# Saat lunge dash menabrak player, berikan damage charge kuat
		if player and is_instance_valid(player):
			if global_position.distance_to(player.global_position) <= 90.0:
				_damage_player(contact_damage + 2, 0.7)
		_check_contact_damage()
		return

	if _is_attacking:
		velocity = Vector2.ZERO
		move_and_slide()
		_check_contact_damage()
		return

	if _is_skill_active:
		velocity = Vector2.ZERO
		move_and_slide()
		_check_contact_damage()
		return

	# Pilih aksi serangan jika siap
	var dist_to_player := global_position.distance_to(player.global_position)
	if dist_to_player <= bite_range and _bite_cd <= 0.0:
		_execute_bite_attack()
		return
	elif dist_to_player <= lunge_range and _lunge_cd <= 0.0:
		_execute_lunge_attack()
		return

	# Pergerakan normal mendekati player
	var dir := global_position.direction_to(player.global_position)
	velocity = dir * speed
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
# PHASE MECHANICS (FASE 1 - 4)
# ============================================================

func _check_phase_transitions() -> void:
	var hp_pct: float = float(health) / float(max_health)

	# Phase 2 — The Deceiver (<= 75% HP)
	if hp_pct <= 0.75 and not _phase_2_triggered:
		_phase_2_triggered = true
		current_phase = BossPhase.PHASE_2_DECEIVER
		_trigger_phase_banner("PHASE 2: THE DECEIVER")
		_fake_lure_cd = decoy_cooldown
		_spawn_fake_lures()

	# Phase 3 — The Abyss (<= 50% HP)
	if hp_pct <= 0.50 and not _phase_3_triggered:
		_phase_3_triggered = true
		current_phase = BossPhase.PHASE_3_ABYSS
		_trigger_phase_banner("PHASE 3: THE ABYSS")
		# Rule 5: Pengurangan jarak pandang seimbang (ke ~165px)
		FloorDarkness.set_abyss_vision_active(true, 1.8)

	# Phase 4 — The Predator (<= 25% HP)
	if hp_pct <= 0.25 and not _phase_4_triggered:
		_phase_4_triggered = true
		current_phase = BossPhase.PHASE_4_PREDATOR
		_trigger_phase_banner("PHASE 4: THE PREDATOR")


func _process_phase_mechanics(delta: float, in_vision: bool) -> void:
	# Fase 2+: Light Extinction & Fake Lures
	if current_phase >= BossPhase.PHASE_2_DECEIVER:
		# 1. Light Extinction (Lentera antena sesekali mati)
		_light_extinction_timer += delta
		if not _is_lamp_extinguished and _light_extinction_timer >= 6.5:
			_is_lamp_extinguished = true
			_light_extinction_timer = 0.0
			if lure_light:
				lure_light.enabled = false
		elif _is_lamp_extinguished and _light_extinction_timer >= 3.5:
			_is_lamp_extinguished = false
			_light_extinction_timer = 0.0
			if lure_light:
				lure_light.enabled = true

		# 2. Fake Lure spawning
		if _fake_lure_cd <= 0.0 and not _is_attacking and not _is_lunging:
			_spawn_fake_lures()
			_fake_lure_cd = decoy_cooldown

	# Fase 4: Abyssal Teleportation
	if current_phase == BossPhase.PHASE_4_PREDATOR:
		# Rule 3: Teleportasi hanya ketika TIDAK terlihat, tidak sedang terkena hit, dan tidak sedang menyerang
		if not in_vision and _teleport_cd <= 0.0 and _player_damage_lock <= 0.0 and not _is_attacking and not _is_lunging:
			_execute_abyssal_teleport()


func _spawn_fake_lures() -> void:
	if fake_lure_scene == null:
		return

	# Jangan panggil _play_anim("skill") di sini — skill hanya untuk telegraph lunge
	# bukan untuk decoy spawn (agar tidak interrupt attack animation)
	var count := randi_range(decoy_count_min, decoy_count_max)
	for i in range(count):
		var lure := fake_lure_scene.instantiate() as Node2D
		if lure == null:
			continue
		# Setel kecepatan gerak decoy persis sama dengan kecepatan boss
		if "move_speed" in lure:
			lure.move_speed = speed
		# Tempatkan di lokasi acak dalam arena yang cukup jauh dari player (di luar jarak pandang)
		var spawn_pos := _get_random_arena_point(280.0)
		lure.global_position = spawn_pos
		get_parent().add_child(lure)


func _execute_abyssal_teleport() -> void:
	_teleport_cd = teleport_cooldown_time
	_play_anim("skill", true)

	# Pilih lokasi baru di arena yang tidak langsung mengenai pemain (min 280px dari pemain)
	var target_pos := _get_random_arena_point(300.0)

	# Munculkan indikator visual / audio di lokasi target (Teleportation Indicator)
	if teleport_vfx_scene:
		var vfx := teleport_vfx_scene.instantiate() as Node2D
		if vfx:
			vfx.global_position = target_pos
			get_parent().add_child(vfx)

	# Boss langsung berpindah ke lokasi tersebut
	global_position = target_pos
	_clamp_to_arena()

	# Rule 4: Boss memiliki jeda setelah teleportasi agar pemain dapat bereaksi
	_is_teleport_recovering = true
	_play_anim("idle", true)
	await get_tree().create_timer(1.2).timeout
	if is_instance_valid(self):
		_is_teleport_recovering = false


func _get_random_arena_point(min_distance_from_player: float = 240.0) -> Vector2:
	var candidate := Vector2.ZERO
	for attempt in range(12):
		candidate = Vector2(
			randf_range(ARENA_MIN_X, ARENA_MAX_X),
			randf_range(ARENA_MIN_Y, ARENA_MAX_Y)
		)
		if player and is_instance_valid(player):
			if candidate.distance_to(player.global_position) >= min_distance_from_player:
				return candidate
		else:
			return candidate
	return candidate


func _trigger_phase_banner(phase_name: String) -> void:
	if boss_title_label:
		boss_title_label.text = "%s  —  %s" % [boss_title, phase_name]
		var orig_mod := boss_title_label.modulate
		boss_title_label.modulate = Color(1.0, 0.9, 0.4, 1.0)
		var tween := create_tween()
		tween.tween_property(boss_title_label, "modulate", orig_mod, 1.5)


# ============================================================
# ATTACK SEQUENCES (LUNGE & BITE)
# ============================================================

func _execute_lunge_attack() -> void:
	_is_attacking = true
	_lunge_cd = lunge_cooldown
	_lunge_dir = global_position.direction_to(player.global_position)
	_update_facing(_lunge_dir.x)
	velocity = Vector2.ZERO

	# Telegraph: animasi skill (windup) + lentera berkedip terang sebagai peringatan
	_play_anim("skill", true)
	if lure_light:
		lure_light.energy = 2.2
		lure_light.color = Color(1.0, 0.85, 0.3)

	await get_tree().create_timer(0.6).timeout
	if not is_instance_valid(self) or _is_dying:
		return

	# Lunge forward — animasi attack saat melesat
	_is_attacking = false
	_is_lunging = true
	_play_anim("attack")

	if lure_light:
		lure_light.energy = 1.3
		lure_light.color = Color(0.78, 0.45, 1.0)

	await get_tree().create_timer(0.38).timeout
	if not is_instance_valid(self):
		return

	_is_lunging = false


func _execute_bite_attack() -> void:
	_is_attacking = true
	_bite_cd = bite_cooldown
	var dir := global_position.direction_to(player.global_position)
	_update_facing(dir.x)
	velocity = Vector2.ZERO

	_play_anim("attack", true)

	# Jeda windup rahang terbuka
	await get_tree().create_timer(0.25).timeout
	if not is_instance_valid(self) or _is_dying:
		return

	# Cek gigitan: via BiteArea
	var hit := false
	if bite_area:
		for body in bite_area.get_overlapping_bodies():
			if body.is_in_group("player"):
				_damage_player(contact_damage + 2, 0.6)
				hit = true
				break

	# Cadangan jika player berada dekat di depan mulut boss
	if not hit and player and is_instance_valid(player):
		var bite_pos := bite_area.global_position if bite_area else global_position
		if bite_pos.distance_to(player.global_position) <= 95.0 or global_position.distance_to(player.global_position) <= 105.0:
			_damage_player(contact_damage + 2, 0.6)

	await get_tree().create_timer(0.35).timeout
	if is_instance_valid(self):
		_is_attacking = false


func _clamp_to_arena() -> void:
	global_position.x = clampf(global_position.x, ARENA_MIN_X, ARENA_MAX_X)
	global_position.y = clampf(global_position.y, ARENA_MIN_Y, ARENA_MAX_Y)


# ============================================================
# DAMAGE & DEATH
# ============================================================

func take_damage(amount: int) -> void:
	if _is_dying or health <= 0:
		return

	# Rule 1: Serangan normal pemain tidak dapat mengenai boss di luar jarak pandang (kecuali God Mode aktif)
	var god_mode_active := is_instance_valid(GameState) and GameState.god_mode
	if not god_mode_active and not is_in_player_vision():
		_deflect_effect()
		return

	health = maxi(health - amount, 0)
	health_changed.emit(health, max_health)

	if health_bar:
		health_bar.value = health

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
	_is_attacking = false
	_is_lunging = false
	_is_skill_active = false
	_is_hit = false

	velocity = Vector2.ZERO

	# Nonaktifkan area dan tabrakan
	if hit_area:
		hit_area.set_deferred("monitoring", false)
	if bite_area:
		bite_area.set_deferred("monitoring", false)
	if collision_shape:
		collision_shape.set_deferred("disabled", true)

	_play_anim("death", true)

	# Pulihkan radius penglihatan saat boss mati
	FloorDarkness.set_abyss_vision_active(false, 1.5)

	if is_instance_valid(GameState) and currency_reward > 0:
		GameState.add_currency(currency_reward)

	boss_died.emit()

	# Efek kematian (tunggu animasi death berjalan lalu fade out dan queue_free)
	await get_tree().create_timer(0.9).timeout
	if is_instance_valid(self):
		var tween := create_tween()
		tween.tween_property(self, "modulate:a", 0.0, 1.0)
		tween.tween_callback(queue_free)
