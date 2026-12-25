class_name JellyfishBossRed
extends JellyfishBossBase

# ============================================================
# RED JELLYFISH BOSS - "CRIMSON VOLT JELLY"
# ============================================================
# Karakteristik & Mekanisme:
#  1. Pergerakan Cepat: Lincah dan agresif mengejar player.
#  2. Skill Electric Trail: Meninggalkan jejak area listrik di lantai
#     saat bergerak, terutama saat fase Overcharge Rush.
#  3. Serangan Area Luas (Mega Electric Burst): Meniru serangan
#     melee keroco merah, tetapi melepaskan ledakan listrik radial
#     dengan jangkauan area yang jauh lebih besar.
# ============================================================

enum State { CHASE, RUSH_WINDUP, RUSH_SKILL, BURST_ATTACK, STUNNED }

@export_group("Red Boss Specifics")
@export var rush_speed: float = 380.0
@export var rush_duration: float = 1.3
@export var rush_cooldown: float = 7.0
@export var trail_spawn_interval: float = 0.16 # Detik antar pembuatan jejak listrik
@export var trail_hazard_duration: float = 4.0
@export var trail_hazard_radius: float = 40.0
@export var trail_color: Color = Color(1.0, 0.28, 0.18, 0.85) # Merah neon membara

@export_group("Mega Burst Attack")
@export var burst_damage: int = 2
@export var burst_radius: float = 240.0 # Area sangat luas dibanding keroco (58px)
@export var burst_trigger_range: float = 170.0
@export var burst_cooldown: float = 4.5
@export var burst_windup_time: float = 0.55

@export_group("Hazard Prefab")
@export var hazard_scene: PackedScene = preload("res://bosses/jellyfish_boss/electric_hazard_area.tscn")
@export var nova_projectile_scene: PackedScene = preload("res://enemies/jellyfish/electric_projectile.tscn")

@onready var burst_area: Area2D = get_node_or_null("BurstArea")
@onready var burst_shape: CollisionShape2D = get_node_or_null("BurstArea/CollisionShape2D")

var current_state: State = State.CHASE
var _state_timer: float = 0.0
var _trail_timer: float = 0.0
var _rush_cd_timer: float = 3.0
var _burst_cd_timer: float = 1.5

var _rush_target_dir: Vector2 = Vector2.ZERO
var _rush_telegraph_active: bool = false
var _rush_telegraph_total: float = 0.42
var _afterimage_timer: float = 0.0
var _is_performing_burst: bool = false
var _burst_telegraph_active: bool = false
var _burst_telegraph_timer: float = 0.0
var _burst_current_windup: float = 0.55
var _cast_token: int = 0


func _ready() -> void:
	boss_title = "CRIMSON VOLT JELLYFISH"
	max_health = 1050
	speed = 195.0 # Gerak dasar cepat
	contact_damage = 1
	currency_reward = 40

	super._ready()

	_init_burst_area()


func _init_burst_area() -> void:
	if burst_area == null:
		burst_area = Area2D.new()
		burst_area.name = "BurstArea"
		burst_area.collision_layer = 0
		burst_area.collision_mask = 2
		burst_area.monitoring = false
		add_child(burst_area)

	if burst_shape == null:
		burst_shape = CollisionShape2D.new()
		burst_shape.name = "CollisionShape2D"
		var circle := CircleShape2D.new()
		circle.radius = burst_radius
		burst_shape.shape = circle
		burst_area.add_child(burst_shape)
	elif burst_shape.shape is CircleShape2D:
		(burst_shape.shape as CircleShape2D).radius = burst_radius


func _boss_physics_process(delta: float) -> void:
	_trail_timer += delta
	if current_state == State.CHASE:
		_rush_cd_timer = maxf(_rush_cd_timer - delta, 0.0)
		_burst_cd_timer = maxf(_burst_cd_timer - delta, 0.0)

	match current_state:
		State.CHASE:
			_process_chase(delta)
		State.RUSH_WINDUP:
			_process_rush_windup(delta)
		State.RUSH_SKILL:
			_process_rush(delta)
		State.BURST_ATTACK:
			velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
		State.STUNNED:
			velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)


func _can_play_hit_anim() -> bool:
	return current_state == State.CHASE


func _on_phase_two_transition_start() -> void:
	_cast_token += 1
	_is_performing_burst = false
	_burst_telegraph_active = false
	_rush_telegraph_active = false
	current_state = State.CHASE
	if burst_area:
		burst_area.monitoring = false
	queue_redraw()


func _on_phase_two_started() -> void:
	if burst_shape and burst_shape.shape is CircleShape2D:
		(burst_shape.shape as CircleShape2D).radius = _get_active_burst_radius()
	_rush_cd_timer = 1.0
	_burst_cd_timer = 1.2


func _get_active_burst_radius() -> float:
	return burst_radius * (1.3 if phase == 2 else 1.0)


# ============================================================
# STATE: CHASE (Pengejaran Cepat & Peletakan Jejak Listrik)
# ============================================================

func _process_chase(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		velocity = Vector2.ZERO
		return

	var distance := global_position.distance_to(player.global_position)
	var dir := global_position.direction_to(player.global_position)

	# Bergerak cepat mengejar player (lebih agresif di Phase 2)
	velocity = dir * (speed * (1.16 if phase == 2 else 1.0))

	if not _hit_anim_playing:
		_play_anim(&"walk")

	# Tinggalkan jejak listrik saat bergerak di fase chase
	var chase_trail_interval := trail_spawn_interval * (1.25 if phase == 2 else 1.8)
	if _trail_timer >= chase_trail_interval:
		_trail_timer = 0.0
		_spawn_electric_trail()

	# Cek apakah dapat melancarkan Mega Burst Attack (Jarak dekat)
	var active_burst_trigger := burst_trigger_range * (1.2 if phase == 2 else 1.0)
	if distance <= active_burst_trigger and _burst_cd_timer <= 0.0:
		_start_burst_attack()
		return

	# Cek apakah dapat melancarkan Rush Skill (Serbuan cepat berlistrik)
	if distance > 260.0 and _rush_cd_timer <= 0.0:
		_start_rush_skill()
		return


# ============================================================
# STATE: RUSH SKILL (Serbuan Cepat Meninggalkan Jejak Listrik Padat)
# ============================================================

func _start_rush_skill() -> void:
	current_state = State.RUSH_WINDUP
	_rush_cd_timer = rush_cooldown * (0.82 if phase == 2 else 1.0)
	_rush_telegraph_total = 0.36 if phase == 2 else 0.44
	_state_timer = _rush_telegraph_total
	_rush_telegraph_active = true
	velocity = Vector2.ZERO

	if player and is_instance_valid(player):
		_rush_target_dir = global_position.direction_to(player.global_position)
	else:
		_rush_target_dir = Vector2.RIGHT.rotated(randf() * TAU)

	if anim:
		anim.modulate = Color(1.35, 0.52, 0.30, 1.0)
		BossFx.squash_stretch(anim, _base_anim_scale, Vector2(0.84, 1.18), 0.12, 0.18)

	_play_anim(&"skill", true)
	queue_redraw()


func _process_rush_windup(delta: float) -> void:
	velocity = Vector2.ZERO
	_state_timer = maxf(_state_timer - delta, 0.0)
	queue_redraw()
	if _state_timer <= 0.0:
		_rush_telegraph_active = false
		queue_redraw()
		current_state = State.RUSH_SKILL
		_state_timer = rush_duration * (1.15 if phase == 2 else 1.0)
		_afterimage_timer = 0.0
		if is_instance_valid(SfxManager):
			SfxManager.play("laser", -11.0, 0.85, 0.98)
		if anim:
			BossFx.squash_stretch(anim, _base_anim_scale, Vector2(1.22, 0.82), 0.06, 0.14)
		_play_anim(&"skill", true)


func _process_rush(delta: float) -> void:
	_state_timer -= delta
	velocity = _rush_target_dir * (rush_speed * (1.18 if phase == 2 else 1.0))

	_afterimage_timer += delta
	if _afterimage_timer >= 0.065:
		_afterimage_timer = 0.0
		BossFx.spawn_afterimage(anim, Color(1.0, 0.32, 0.20, 0.55), 0.22)

	# Spawn jejak listrik secara rapat saat melesat cepat (lebih rapat di Phase 2)
	var active_interval := trail_spawn_interval * (0.80 if phase == 2 else 1.0)
	if _trail_timer >= active_interval:
		_trail_timer = 0.0
		_spawn_electric_trail()

	if _state_timer <= 0.0:
		_end_rush_skill()


func _end_rush_skill() -> void:
	if anim:
		anim.modulate = _base_visual_modulate
	_rush_cd_timer = rush_cooldown * (0.85 if phase == 2 else 1.0)
	_burst_cd_timer = maxf(_burst_cd_timer, 1.2)
	current_state = State.CHASE


# ============================================================
# SKILL: SPAWN ELECTRIC TRAIL
# ============================================================

func _spawn_electric_trail() -> void:
	if hazard_scene == null:
		return

	var hazard := hazard_scene.instantiate()
	if not hazard is Node2D:
		hazard.free()
		return

	get_tree().current_scene.add_child(hazard)
	hazard.global_position = global_position

	if hazard.has_method("setup"):
		hazard.setup(
			trail_hazard_radius * (1.25 if phase == 2 else 1.0),
			GameState.scale_damage(contact_damage) if is_instance_valid(GameState) else contact_damage,
			trail_hazard_duration * (1.2 if phase == 2 else 1.0),
			trail_color,
			0.0
		)


# ============================================================
# ATTACK: MEGA ELECTRIC BURST (Serangan Area Luas)
# ============================================================

func _start_burst_attack() -> void:
	if _is_performing_burst or _is_phase_transitioning:
		return

	current_state = State.BURST_ATTACK
	_is_performing_burst = true
	_cast_token += 1
	var token := _cast_token
	_burst_cd_timer = burst_cooldown * (0.85 if phase == 2 else 1.0)
	velocity = Vector2.ZERO

	# Animasi & Telegraph peringatan ledakan area
	_burst_current_windup = burst_windup_time * (0.8 if phase == 2 else 1.0)
	_burst_telegraph_active = true
	_burst_telegraph_timer = _burst_current_windup

	if anim:
		anim.play(&"attack")
		BossFx.squash_stretch(anim, _base_anim_scale, Vector2(0.84, 1.18), 0.14, 0.22)
	queue_redraw()

	# Tunggu jeda windup telegraph
	await get_tree().create_timer(_burst_current_windup).timeout

	if _is_dying or not is_instance_valid(self) or token != _cast_token:
		return

	# Ledakkan area burst
	_burst_telegraph_active = false
	queue_redraw()
	_execute_burst_explosion()

	# Tinggalkan medan listrik besar di pusat ledakan (+ cincin tambahan di Phase 2)
	_spawn_large_burst_hazard()

	# Jeda pemulihan setelah ledakan
	await get_tree().create_timer(0.35 if phase == 2 else 0.4).timeout

	if _is_dying or not is_instance_valid(self) or token != _cast_token:
		return

	_is_performing_burst = false
	_burst_cd_timer = burst_cooldown * (0.85 if phase == 2 else 1.0)
	_rush_cd_timer = maxf(_rush_cd_timer, 1.4)
	current_state = State.CHASE
	_play_anim(&"idle")


func _execute_burst_explosion() -> void:
	if burst_area == null:
		return

	var active_rad := _get_active_burst_radius()
	var scene_root := get_tree().current_scene
	if scene_root:
		BossFx.spawn_impact_ring(scene_root, global_position, active_rad, Color(1.0, 0.28, 0.18, 1.0), 9.0, 0.32)
	if is_instance_valid(SfxManager):
		SfxManager.play("explosion", -7.0, 1.04, 1.16)
	if is_instance_valid(GameState):
		GameState.shake_camera(9.0, 0.26)
	if anim:
		BossFx.squash_stretch(anim, _base_anim_scale, Vector2(1.24, 0.80), 0.06, 0.18)

	burst_area.monitoring = true
	# Berikan damage ke semua player di dalam area jangkauan luas (hargai Dash player)
	for body in burst_area.get_overlapping_bodies():
		if body.is_in_group("player") and body.has_method("take_damage"):
			if body.get("is_dashing") == true:
				continue
			var dmg := GameState.scale_damage(burst_damage) if is_instance_valid(GameState) else burst_damage
			body.take_damage(dmg)

	# Skill Upgrade Fase 2 (Volt Nova): 4 bola listrik melesat diagonal saat meledak!
	if phase == 2 and nova_projectile_scene != null and scene_root != null:
		var scaled_bolt_dmg := GameState.scale_damage(1) if is_instance_valid(GameState) else 1
		for i in range(4):
			var ang := PI * 0.25 + (TAU * float(i) / 4.0)
			var proj := nova_projectile_scene.instantiate()
			if proj is Node2D:
				scene_root.add_child(proj)
				proj.global_position = global_position
				if proj.has_method("setup"):
					proj.setup(Vector2.RIGHT.rotated(ang), scaled_bolt_dmg)

	await get_tree().create_timer(0.1).timeout
	if is_instance_valid(burst_area):
		burst_area.monitoring = false


func _spawn_large_burst_hazard() -> void:
	if hazard_scene == null:
		return

	var active_rad := _get_active_burst_radius()
	var dmg := GameState.scale_damage(contact_damage) if is_instance_valid(GameState) else contact_damage
	var hazard := hazard_scene.instantiate()
	if hazard is Node2D:
		get_tree().current_scene.add_child(hazard)
		hazard.global_position = global_position
		if hazard.has_method("setup"):
			hazard.setup(
				active_rad * 0.75,
				dmg,
				trail_hazard_duration * 0.8,
				Color(1.0, 0.2, 0.1, 0.9),
				0.0
			)

	# Phase 2: tambahkan 4 medan listrik satelit di sekitar ledakan
	if phase == 2:
		for i in 4:
			var ang := TAU * float(i) / 4.0
			var offset := Vector2.RIGHT.rotated(ang) * (active_rad * 0.85)
			var sat := hazard_scene.instantiate()
			if sat is Node2D:
				get_tree().current_scene.add_child(sat)
				sat.global_position = Vector2(
					clampf(global_position.x + offset.x, ARENA_MIN_X + 40.0, ARENA_MAX_X - 40.0),
					clampf(global_position.y + offset.y, ARENA_MIN_Y + 40.0, ARENA_MAX_Y - 40.0)
				)
				if sat.has_method("setup"):
					sat.setup(trail_hazard_radius * 1.15, dmg, trail_hazard_duration * 0.75, trail_color, 0.0)


# ============================================================
# VISUAL DRAW (Warning Indicator untuk Serangan Area Luas)
# ============================================================

func _process(delta: float) -> void:
	if _burst_telegraph_active:
		_burst_telegraph_timer = maxf(_burst_telegraph_timer - delta, 0.0)
		queue_redraw()


func _draw() -> void:
	if _rush_telegraph_active and _rush_telegraph_total > 0.0:
		var prog := clampf(1.0 - (_state_timer / _rush_telegraph_total), 0.0, 1.0)
		var fwd := _rush_target_dir.normalized()
		var perp := Vector2(-fwd.y, fwd.x)
		var dist := 340.0 if phase == 2 else 290.0
		var half_w := 34.0
		var cur_w := lerpf(8.0, half_w, prog)
		var outer := PackedVector2Array([perp * half_w, fwd * dist + perp * half_w, fwd * dist - perp * half_w, -perp * half_w])
		var inner := PackedVector2Array([perp * cur_w, fwd * dist + perp * cur_w, fwd * dist - perp * cur_w, -perp * cur_w])
		draw_colored_polygon(outer, Color(1.0, 0.22, 0.14, 0.15))
		draw_colored_polygon(inner, Color(1.0, 0.35, 0.18, 0.32))
		draw_polyline(PackedVector2Array([outer[0], outer[1], outer[2], outer[3], outer[0]]), Color(1.0, 0.45, 0.25, 0.90), 2.5)
	if _burst_telegraph_active:
		var active_rad := _get_active_burst_radius()
		var progress: float = 1.0 - (_burst_telegraph_timer / maxf(_burst_current_windup, 0.01))
		var curr_rad: float = lerpf(30.0, active_rad, progress)
		draw_circle(Vector2.ZERO, curr_rad, Color(1.0, 0.25, 0.15, 0.22))
		draw_arc(Vector2.ZERO, active_rad, 0.0, TAU, 32, Color(1.0, 0.4, 0.2, 0.85), 3.0, false)
