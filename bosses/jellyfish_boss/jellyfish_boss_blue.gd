
class_name JellyfishBossBlue
extends JellyfishBossBase

# ============================================================
# ELECTRIC TELEGRAPH VISUAL
# ============================================================

class ElectricTelegraph extends Node2D:

	var warning_radius: float = 38.0
	var remaining_time: float = 1.5
	var total_time: float = 1.5
	var _elapsed: float = 0.0
	var _spark_timer: float = 0.0
	var _sparks: Array[PackedVector2Array] = []

	func _ready() -> void:
		z_index = 100
		set_process(true)
		_rebuild_pre_sparks()
		queue_redraw()

	func _rebuild_pre_sparks() -> void:
		_sparks.clear()
		for i in range(4):
			var ang := randf_range(0.0, TAU)
			var base := Vector2(cos(ang), sin(ang)) * randf_range(0.0, warning_radius * 0.72)
			var pts := PackedVector2Array([
				base,
				base + Vector2(randf_range(-8.0, 8.0), randf_range(-16.0, -8.0)),
				base + Vector2(randf_range(-10.0, 10.0), randf_range(-30.0, -18.0)),
			])
			_sparks.append(pts)

	func _process(delta: float) -> void:
		_elapsed += delta
		remaining_time = maxf(remaining_time - delta, 0.0)
		_spark_timer += delta
		if _spark_timer >= 0.075:
			_spark_timer = 0.0
			_rebuild_pre_sparks()
		queue_redraw()

	func _draw() -> void:
		var prog: float = 1.0 - (remaining_time / maxf(0.01, total_time))
		var rem_frac: float = clampf(1.0 - prog, 0.0, 1.0)
		var urgency: float = clampf((prog - 0.55) / 0.45, 0.0, 1.0)
		var pulse: float = 0.82 + sin(_elapsed * (10.0 + urgency * 14.0)) * 0.18

		# 1. Latar bahaya berlapis (merah-cyan badai) + lingkaran pengisi waktu dari pusat
		draw_circle(Vector2.ZERO, warning_radius, Color(0.95, 0.12, 0.24, (0.14 + 0.12 * urgency) * pulse))
		draw_circle(Vector2.ZERO, warning_radius * prog, Color(0.24, 0.85, 1.0, 0.18 + 0.16 * prog))

		# 2. Lingkaran batas luar + 4 braket sudut berputar semakin cepat menjelang sambaran
		draw_arc(Vector2.ZERO, warning_radius, 0.0, TAU, 32, Color(1.0, 0.24, 0.30, 0.92), 2.8, true)
		var spin := _elapsed * (2.4 + prog * 4.8)
		for i in range(4):
			var a0 := spin + (TAU * float(i) / 4.0)
			draw_arc(Vector2.ZERO, warning_radius + 4.0, a0, a0 + 0.65, 10, Color(0.45, 0.96, 1.0, 0.88), 2.6, true)

		# 3. Cincin bidik menyusut ke pusat (indikator timing akurat kapan petir jatuh)
		var shrink_r := lerpf(warning_radius * 1.18, 6.0, prog)
		draw_arc(Vector2.ZERO, shrink_r, 0.0, TAU, 28, Color(1.0, 1.0, 1.0, 0.55 + 0.40 * prog), 2.2, true)

		# 4. Arc hitung mundur cyan-putih di tepi luar
		if rem_frac > 0.0:
			draw_arc(Vector2.ZERO, warning_radius + 9.0, -PI / 2.0, -PI / 2.0 + (TAU * rem_frac), 32, Color(0.42, 0.94, 1.0, 0.96), 3.2, true)

		# 5. Bidikan silang pusat + inti listrik membesar menjelang sambaran
		var cross := warning_radius * 0.26
		draw_line(Vector2(-cross, 0.0), Vector2(cross, 0.0), Color(1.0, 0.88, 0.92, 0.85), 2.0, true)
		draw_line(Vector2(0.0, -cross), Vector2(0.0, cross), Color(1.0, 0.88, 0.92, 0.85), 2.0, true)
		draw_circle(Vector2.ZERO, lerpf(3.0, 10.0, prog), Color(0.55, 0.98, 1.0, 0.45 + 0.50 * prog))

		# 6. Percikan statis naik sebelum petir menyambar (35% akhir)
		if prog >= 0.55:
			var sa := clampf((prog - 0.55) / 0.45, 0.0, 1.0)
			for sp in _sparks:
				draw_polyline(sp, Color(0.40, 0.95, 1.0, 0.78 * sa), 2.8, true)
				draw_polyline(sp, Color(1.0, 1.0, 1.0, 0.95 * sa), 1.2, true)


# ============================================================
# BLUE JELLYFISH BOSS - ABYSSAL STORM JELLY
# ============================================================

enum State {
	FLOAT_KITE,
	TRIPLE_SHOT,
	SUMMON_ZONES
}


# ============================================================
# BLUE BOSS SETTINGS
# ============================================================

@export_group("Blue Boss Specifics")
@export var preferred_distance: float = 280.0
@export var max_range: float = 550.0


# ============================================================
# TRIPLE SHOT ATTACK
# ============================================================

@export_group("Triple Shot Attack")
@export var projectile_scene: PackedScene = preload("res://enemies/jellyfish/electric_projectile.tscn")
@export var projectile_damage: int = 1
@export var spread_angle_deg: float = 22.0
@export var shoot_cooldown: float = 2.8


# ============================================================
# RANDOM ELECTRIC ZONES SKILL
# ============================================================

@export_group("Random Electric Zones Skill")
@export var hazard_scene: PackedScene = preload("res://bosses/jellyfish_boss/electric_hazard_area.tscn")

@export var zone_count: int = 6
@export var zone_radius: float = 38.0
@export var zone_duration: float = 3.5

@export var zone_telegraph_time: float = 1.5
@export var skill_cooldown: float = 8.0

@export var zone_color: Color = Color(0.25, 0.85, 1.0, 0.8)


# ============================================================
# NODES
# ============================================================

@onready var muzzle: Marker2D = get_node_or_null("Muzzle")


# ============================================================
# VARIABLES
# ============================================================

var current_state: State = State.FLOAT_KITE

var _shoot_cd_timer: float = 1.0
var _skill_cd_timer: float = 4.0

var _is_casting: bool = false
var _cast_token: int = 0
var _active_telegraphs: Array[Node] = []


# ============================================================
# READY
# ============================================================

func _ready() -> void:
	boss_title = "ABYSSAL STORM JELLYFISH"
	max_health = 900
	speed = 85.0
	contact_damage = 1
	currency_reward = 40

	super._ready()

	if muzzle == null:
		muzzle = Marker2D.new()
		muzzle.name = "Muzzle"
		muzzle.position = Vector2(0, 30)
		add_child(muzzle)


# ============================================================
# BOSS PHYSICS
# ============================================================

func _boss_physics_process(delta: float) -> void:
	if current_state == State.FLOAT_KITE:
		_shoot_cd_timer = maxf(_shoot_cd_timer - delta, 0.0)
		_skill_cd_timer = maxf(_skill_cd_timer - delta, 0.0)

	match current_state:

		State.FLOAT_KITE:
			_process_kiting(delta)

		State.TRIPLE_SHOT, State.SUMMON_ZONES:
			velocity = velocity.move_toward(
				Vector2.ZERO,
				400.0 * delta
			)


# ============================================================
# FLOAT & KITE
# ============================================================

func _process_kiting(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		velocity = Vector2.ZERO
		return

	var dist: float = global_position.distance_to(player.global_position)
	var dir: Vector2 = global_position.direction_to(player.global_position)

	# Player terlalu dekat: mundur.
	if dist < preferred_distance:
		velocity = -dir * speed

	# Player terlalu jauh: mendekat.
	elif dist > max_range:
		velocity = dir * speed

	# Jarak ideal: bergerak menyamping.
	else:
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		velocity = perp * (speed * 0.7)

	if not _hit_anim_playing:
		_play_anim(&"walk")

	# Prioritas skill electric zones.
	if _skill_cd_timer <= 0.0:
		_start_summon_electric_zones()
		return

	# Triple shot.
	if _shoot_cd_timer <= 0.0 and dist <= max_range + 50.0:
		_start_triple_shot()
		return


func _can_play_hit_anim() -> bool:
	return current_state == State.FLOAT_KITE and not _is_casting


func _exit_tree() -> void:
	_clear_active_telegraphs()


func _clear_active_telegraphs() -> void:
	for warning in _active_telegraphs:
		if is_instance_valid(warning):
			warning.queue_free()
	_active_telegraphs.clear()


func _on_phase_two_transition_start() -> void:
	_cast_token += 1
	_is_casting = false
	current_state = State.FLOAT_KITE
	_clear_active_telegraphs()
	if anim:
		anim.modulate = _base_visual_modulate


func _on_phase_two_started() -> void:
	_shoot_cd_timer = 0.5
	_skill_cd_timer = 1.2


# ============================================================
# TRIPLE ELECTRIC ORB SHOT (PHASE 2: PENTA SHOT + DOUBLE BURST)
# ============================================================

func _start_triple_shot() -> void:
	if _is_casting or _is_phase_transitioning:
		return

	_is_casting = true
	_cast_token += 1
	var token := _cast_token
	current_state = State.TRIPLE_SHOT

	_shoot_cd_timer = shoot_cooldown * (0.85 if phase == 2 else 1.0)
	velocity = Vector2.ZERO

	_play_anim(&"attack", true)
	if anim:
		BossFx.squash_stretch(anim, _base_anim_scale, Vector2(0.88, 1.15), 0.08, 0.16)

	await get_tree().create_timer(0.25).timeout

	if not is_instance_valid(self) or _is_dying or token != _cast_token:
		return

	_fire_triple_projectiles()

	# Combo burst di Phase 2 (2 volley beruntun dengan jeda jelas)
	if phase == 2:
		await get_tree().create_timer(0.34).timeout

		if not is_instance_valid(self) or _is_dying or token != _cast_token:
			return

		_play_anim(&"attack", true)
		_fire_triple_projectiles()

	await get_tree().create_timer(0.32 if phase == 2 else 0.35).timeout

	if not is_instance_valid(self) or _is_dying or token != _cast_token:
		return

	_is_casting = false
	_shoot_cd_timer = shoot_cooldown * (0.85 if phase == 2 else 1.0)
	current_state = State.FLOAT_KITE

	_play_anim(&"idle")


func _fire_triple_projectiles() -> void:
	if projectile_scene == null:
		return

	if player == null or not is_instance_valid(player):
		return

	var spawn_pos: Vector2 = muzzle.global_position if muzzle else global_position

	var base_dir: Vector2 = spawn_pos.direction_to(
		player.global_position
	)

	var angles: Array[float]
	if phase == 2:
		var s := deg_to_rad(spread_angle_deg * 0.85)
		angles = [-1.5 * s, -0.5 * s, 0.5 * s, 1.5 * s]
	else:
		angles = [
			0.0,
			deg_to_rad(-spread_angle_deg),
			deg_to_rad(spread_angle_deg)
		]

	if is_instance_valid(SfxManager):
		SfxManager.play("laser", -13.0, 1.05, 1.18)
	if anim:
		BossFx.squash_stretch(anim, _base_anim_scale, Vector2(1.16, 0.86), 0.06, 0.14)
	var fx_root := get_tree().current_scene
	if fx_root:
		BossFx.spawn_impact_ring(fx_root, spawn_pos, 56.0 if phase == 2 else 44.0, Color(0.35, 0.94, 1.0, 1.0), 5.0, 0.20)

	var scaled_dmg: int = projectile_damage

	if is_instance_valid(GameState):
		scaled_dmg = GameState.scale_damage(projectile_damage)

	for angle in angles:
		var shoot_dir: Vector2 = base_dir.rotated(angle)

		var proj: Node = projectile_scene.instantiate()

		if not proj is Node2D:
			proj.free()
			continue

		proj.global_position = spawn_pos + shoot_dir * 20.0
		get_tree().current_scene.add_child(proj)

		if proj.has_method("setup"):
			proj.setup(shoot_dir, scaled_dmg)


# ============================================================
# SUMMON ELECTRIC ZONES
# ============================================================

func _start_summon_electric_zones() -> void:
	if _is_casting or _is_phase_transitioning:
		return

	_is_casting = true
	_cast_token += 1
	var token := _cast_token
	current_state = State.SUMMON_ZONES

	_skill_cd_timer = skill_cooldown * (0.85 if phase == 2 else 1.0)
	velocity = Vector2.ZERO

	# Efek visual ketika boss merapal skill (animasi skill + pusaran petir di sekitar boss!)
	var charge_dur := (0.4 if phase == 2 else 0.5) + (zone_telegraph_time * (0.85 if phase == 2 else 1.0))
	if anim:
		_play_anim(&"skill" if _has_anim(&"skill") else &"attack", true)
		anim.modulate = Color(0.45, 1.25, 1.55, 1.0)
		BossFx.squash_stretch(anim, _base_anim_scale, Vector2(0.86, 1.18), 0.14, 0.22)
	BossFx.spawn_electric_charge_aura(self, Color(0.28, 0.94, 1.0, 1.0), 150.0, minf(charge_dur, 1.45))
	if is_instance_valid(SfxManager):
		SfxManager.play("laser", -12.0, 0.72, 0.84)

	await get_tree().create_timer(0.4 if phase == 2 else 0.5).timeout

	if not is_instance_valid(self) or _is_dying or token != _cast_token:
		return

	# Panggil zona listrik dengan telegraph.
	await _spawn_random_electric_zones(token)

	if not is_instance_valid(self) or _is_dying or token != _cast_token:
		return

	await get_tree().create_timer(0.5 if phase == 2 else 0.6).timeout

	if anim:
		anim.modulate = _base_visual_modulate

	if not is_instance_valid(self) or _is_dying or token != _cast_token:
		return

	_is_casting = false
	_skill_cd_timer = skill_cooldown * (0.85 if phase == 2 else 1.0)
	_shoot_cd_timer = maxf(_shoot_cd_timer, 1.2)
	current_state = State.FLOAT_KITE

	_play_anim(&"idle")


# ============================================================
# RANDOM ELECTRIC ZONES + RED WARNING TIMER
# ============================================================

func _spawn_random_electric_zones(token: int) -> void:
	if hazard_scene == null:
		return

	var active_zone_count := zone_count + (2 if phase == 2 else 0)
	var active_zone_radius := zone_radius * (1.22 if phase == 2 else 1.0)
	var active_telegraph_time := zone_telegraph_time * (0.85 if phase == 2 else 1.0)
	var active_zone_duration := zone_duration * (1.15 if phase == 2 else 1.0)

	var positions: Array[Vector2] = []

	# --------------------------------------------------------
	# 1. TENTUKAN LOKASI ZONA (Fase 2: Pola Cross Storm taktis + arena)
	# --------------------------------------------------------

	for i in range(active_zone_count):
		var rand_pos: Vector2 = _get_random_arena_point()

		if phase == 2 and i < 4 and player != null and is_instance_valid(player):
			var cross_ang := (TAU * float(i) / 4.0) + (PI * 0.25 if randf() < 0.5 else 0.0)
			rand_pos = player.global_position + Vector2.RIGHT.rotated(cross_ang) * 130.0
		# Zona pertama: dekat player.
		elif i == 0 and player != null and is_instance_valid(player):
			rand_pos = player.global_position + Vector2(
				randf_range(-80.0, 80.0),
				randf_range(-80.0, 80.0)
			)

		# Zona kedua: prediksi arah gerak player.
		elif i == 1 and player != null and is_instance_valid(player):
			if "velocity" in player:
				rand_pos = player.global_position + (
					player.velocity.normalized() * 120.0
				)

		# Pastikan lokasi berada dalam arena.
		rand_pos.x = clampf(
			rand_pos.x,
			ARENA_MIN_X + 60.0,
			ARENA_MAX_X - 60.0
		)

		rand_pos.y = clampf(
			rand_pos.y,
			ARENA_MIN_Y + 60.0,
			ARENA_MAX_Y - 60.0
		)

		positions.append(rand_pos)


	# --------------------------------------------------------
	# 2. TAMPILKAN RED WARNING DI SEMUA LOKASI
	# --------------------------------------------------------

	var telegraphs: Array[ElectricTelegraph] = []

	var scene_root: Node = get_tree().current_scene

	if scene_root == null:
		return

	for pos in positions:
		var warning := ElectricTelegraph.new()

		warning.warning_radius = active_zone_radius + 10.0
		warning.remaining_time = active_telegraph_time
		warning.total_time = active_telegraph_time

		scene_root.add_child(warning)
		warning.global_position = pos

		telegraphs.append(warning)
		_active_telegraphs.append(warning)


	# --------------------------------------------------------
	# 3. TUNGGU COUNTDOWN SELESAI
	# --------------------------------------------------------

	await get_tree().create_timer(active_telegraph_time).timeout

	# Boss mati atau masuk transisi fase ketika sedang merapal skill.
	if not is_instance_valid(self) or _is_dying or token != _cast_token:
		for warning in telegraphs:
			_active_telegraphs.erase(warning)
			if is_instance_valid(warning):
				warning.queue_free()

		return


	# --------------------------------------------------------
	# 4. HILANGKAN SEMUA WARNING
	# --------------------------------------------------------

	for warning in telegraphs:
		_active_telegraphs.erase(warning)
		if is_instance_valid(warning):
			warning.queue_free()


	# --------------------------------------------------------
	# 5. SPAWN AREA LISTRIK PADA LOKASI YANG SAMA
	# --------------------------------------------------------

	var scaled_dmg: int = contact_damage

	if is_instance_valid(GameState):
		scaled_dmg = GameState.scale_damage(contact_damage)

	if is_instance_valid(SfxManager):
		SfxManager.play("explosion", -9.0, 1.24, 1.38)
	if is_instance_valid(GameState):
		GameState.shake_camera(7.0, 0.22)

	var crown_origin := global_position + Vector2(0.0, -56.0)
	BossFx.spawn_impact_ring(scene_root, crown_origin, 118.0, Color(0.38, 0.95, 1.0, 1.0), 6.0, 0.28)
	var arc_links := 0
	var prev_pos := Vector2.ZERO
	var has_prev := false

	for pos in positions:
		BossFx.spawn_lightning_pillar(scene_root, pos, zone_color, active_zone_radius * 0.84, 0.38)
		if arc_links < (4 if phase == 2 else 3):
			BossFx.spawn_electric_arc_chain(scene_root, crown_origin, pos, Color(0.38, 0.96, 1.0, 1.0), 4.5, 0.28)
			arc_links += 1
		if phase == 2 and has_prev and prev_pos.distance_to(pos) <= 460.0:
			BossFx.spawn_electric_arc_chain(scene_root, prev_pos, pos, Color(0.25, 0.86, 1.0, 1.0), 3.2, 0.24)
		prev_pos = pos
		has_prev = true
		var hazard: Node = hazard_scene.instantiate()

		if not hazard is Node2D:
			hazard.free()
			continue

		scene_root.add_child(hazard)
		hazard.global_position = pos

		if hazard.has_method("setup"):
			hazard.setup(
				active_zone_radius,
				scaled_dmg,
				active_zone_duration,
				zone_color,
				0.0
			)


# ============================================================
# RANDOM ARENA POSITION
# ============================================================

func _get_random_arena_point() -> Vector2:
	return Vector2(
		randf_range(ARENA_MIN_X + 80.0, ARENA_MAX_X - 80.0),
		randf_range(ARENA_MIN_Y + 80.0, ARENA_MAX_Y - 80.0)
	)
