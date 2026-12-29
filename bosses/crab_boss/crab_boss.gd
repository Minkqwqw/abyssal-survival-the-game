extends CharacterBody2D

const BossFx := preload("res://bosses/boss_fx_helper.gd")

signal boss_died
signal health_changed(current: int, maximum: int)

enum State { IDLE, SCUTTLE, MELEE_SLASH, WINDUP, CHARGE, SHOOT, RADIAL_SKILL, STUNNED, PHASE_TRANSITION, DEAD }

const FACING_HYSTERESIS: float = 0.15
const MAX_ACTIVE_PROJECTILES: int = 28

# Batas aman arena (mengikuti poligon heksagonal/oktagonal MapBounds di Stage 3 agar boss tidak pernah keluar map)
const ARENA_MIN_X: float = -1105.0
const ARENA_MAX_X: float = 1105.0
const ARENA_MIN_Y: float = -530.0
const ARENA_MAX_Y: float = 585.0

@export var boss_title: String = "ARMORED CRAB SOVEREIGN"
@export var max_health: int = 1250
@export var scuttle_speed: float = 95.0
@export var charge_speed: float = 600.0
@export var contact_damage: int = 1
@export var melee_damage: int = 1
@export var damage_cooldown: float = 0.8
@export var knockback_resistance: float = 0.35
@export var currency_reward: int = 25
@export var bubble_scene: PackedScene

@export_group("Dash Charge")
@export var charge_damage: int = 2                 # damage ke player saat tertabrak dash
@export var charge_hit_radius: float = 95.0        # jarak (piksel) dari pusat boss yang dihitung kena dash
@export var charge_recoil: float = 320.0           # boss terpental ke belakang setelah menabrak player
@export var charge_cooldown: float = 5.5           # jeda cooldown sebelum boleh charge lagi

@export_group("Kontak Badan")
@export var contact_radius: float = 80.0           # cadangan kalau HitArea kecil/tidak mengenai player
@export var keep_distance: float = 90.0            # saat scuttle, boss tidak menempel lebih dekat dari ini

@export_group("Melee Claw Slash")
@export var melee_trigger_range: float = 195.0
@export var melee_slash_offset: float = 72.0       # titik pusat sabetan di depan boss (menghadap player)
@export var melee_slash_reach: float = 150.0       # radius sabetan dari titik pusat
@export var melee_cooldown: float = 2.2

@export_group("Bubble Barrage")
@export var barrage_duration: float = 2.2          # lama fase menembak (detik)
@export var barrage_cooldown: float = 6.5          # jeda cooldown sebelum barrage berikutnya
@export var fire_interval_min: float = 0.18        # jeda antar gelembung Phase 2 (detik)
@export var fire_interval_max: float = 0.22        # jeda antar gelembung Phase 1 (detik)
@export var aim_jitter_deg: float = 28.0           # sudut sapuan / penyimpangan dari arah player
@export var random_shot_chance: float = 0.0        # peluang gelembung ke arah acak total
@export var bubble_speed_min: float = 220.0
@export var bubble_speed_max: float = 420.0

@export_group("Ocean Sovereign Radial Skill")
@export var radial_blade_count: int = 8            # jumlah sabit energi (8 arah sesuai referensi)
@export var radial_waves_phase_1: int = 1
@export var radial_waves_phase_2: int = 2
@export var radial_blade_speed: float = 310.0
@export var radial_cooldown: float = 7.5           # jeda cooldown sebelum radial skill berikutnya

@export_group("Phase 2 Transition")
@export var phase_transition_duration: float = 2.5
@export var phase_move_to_center_time: float = 0.9

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")
@onready var anim: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var body_collider: CollisionShape2D = get_node_or_null("CollisionShape2D")
@onready var hit_area: Area2D = get_node_or_null("HitArea")
@onready var slash_area: Area2D = get_node_or_null("SlashArea") if get_node_or_null("SlashArea") else get_node_or_null("SlashAreaRight")
@onready var slash_area_left: Area2D = get_node_or_null("SlashAreaLeft")
@onready var slash_shape: CollisionShape2D = slash_area.get_node_or_null("CollisionShape2D") if slash_area else null
@onready var mouth: Marker2D = get_node_or_null("Mouth")
@onready var health_bar: ProgressBar = get_node_or_null("CanvasLayer/HealthBar")
@onready var boss_title_label: Label = get_node_or_null("CanvasLayer/BossTitleLabel")

var health: int
var player: Node2D = null
var state: State = State.IDLE
var phase: int = 1
var charge_dir: Vector2 = Vector2.ZERO
var scuttle_side: float = 1.0
var facing_dir: Vector2 = Vector2.DOWN
var face_left: bool = false
var knockback: Vector2 = Vector2.ZERO

var _base_visual_scale: Vector2 = Vector2(1.35, 1.35)
var _base_self_modulate: Color = Color.WHITE
var _phase_tint: Color = Color.WHITE
var _action_token: int = 0
var _hit_anim_token: int = 0
var _hit_anim_playing: bool = false
var _melee_cd: float = 0.0
var _charge_cd: float = 1.5
var _barrage_cd: float = 2.0
var _radial_cd: float = 3.0
var _damage_lock: float = 0.0        # jeda antar damage ke player (menggantikan can_damage)
var _charge_hit_done: bool = false   # dash hanya melukai sekali per serbuan
var _is_dying: bool = false
var _is_invulnerable: bool = false
var _is_phase_transitioning: bool = false
var _afterimage_timer: float = 0.0
var _telegraph_mode: String = ""       # "", "charge", "slash", "radial"
var _telegraph_timer: float = 0.0
var _telegraph_total: float = 0.5
var _telegraph_dir: Vector2 = Vector2.DOWN
var _vfx_time: float = 0.0
var _active_projectiles: Array[Node] = []


func _ready() -> void:
	z_index = 1
	# PENTING untuk game top-down: mode Grounded membuat boss "naik" ke player dan ikut
	# terbawa/menempel (dianggap lantai bergerak). Floating menghilangkan itu.
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	if is_instance_valid(GameState):
		max_health = GameState.scale_enemy_hp(max_health)
		contact_damage = GameState.scale_damage(contact_damage)
		melee_damage = GameState.scale_damage(melee_damage)
		charge_damage = GameState.scale_damage(charge_damage)
		scuttle_speed = GameState.scale_enemy_speed(scuttle_speed)
		charge_speed = GameState.scale_enemy_speed(charge_speed)
		bubble_speed_min = GameState.scale_enemy_speed(bubble_speed_min)
		bubble_speed_max = GameState.scale_enemy_speed(bubble_speed_max)
		radial_blade_speed = GameState.scale_enemy_speed(radial_blade_speed)
		currency_reward = GameState.scale_currency(currency_reward)
	health = max_health
	add_to_group("enemy")
	add_to_group("boss")
	player = get_tree().get_first_node_in_group("player")

	# Pastikan collision mask HitArea dan SlashArea aktif terhadap Player (layer 2)
	if hit_area:
		hit_area.collision_mask = 2
		if not hit_area.body_entered.is_connected(_on_hit_area_body_entered):
			hit_area.body_entered.connect(_on_hit_area_body_entered)

	if slash_area:
		slash_area.collision_mask = 2
		slash_area.monitoring = false
	if slash_area_left:
		slash_area_left.collision_mask = 2
		slash_area_left.monitoring = false
		slash_area.monitoring = false

	# Sinkronisasi skala & warna dari node AnimatedSprite2D / Sprite2D (kompatibel dengan Boss5)
	if anim:
		_base_visual_scale = anim.scale
		if sprite:
			_base_self_modulate = sprite.self_modulate
			var scale_ratio := sprite.scale / 3.0
			_base_visual_scale = anim.scale * scale_ratio
			sprite.visible = false
		anim.scale = _base_visual_scale
		anim.self_modulate = _base_self_modulate
		_configure_animation_loops()
		BossFx.attach_living_motion(self, anim, {
			"style": "crab_march",
			"shadow_offset": Vector2(0.0, 74.0),
			"shadow_radius": 134.0,
			"shadow_ratio_y": 0.30,
			"aura_color": Color(0.95, 0.34, 0.54, 1.0),
			"aura_radius": 136.0,
		})
		_play_anim("idle")
	elif sprite:
		_base_visual_scale = sprite.scale
		_base_self_modulate = sprite.self_modulate

	_phase_tint = _base_self_modulate

	if health_bar:
		health_bar.max_value = max_health
		health_bar.value = health
	if boss_title_label:
		boss_title_label.text = boss_title
	BossHudHelper.style_boss_hud(self, health_bar, boss_title_label, Color(0.94, 0.22, 0.42, 1.0))
	BossHudHelper.update_health(health_bar, health, max_health, false)

	_choose_next_action()


func _configure_animation_loops() -> void:
	if anim == null or anim.sprite_frames == null:
		return
	var frames := anim.sprite_frames
	for one_shot_anim in ["attack", "attack_left", "attack_right", "charge_windup", "charge_brake", "hit", "death", "dead"]:
		if frames.has_animation(one_shot_anim):
			frames.set_animation_loop(one_shot_anim, false)
	for loop_anim in ["idle", "walk", "move", "skill", "charge", "down", "left", "right", "up", "charge_left", "charge_right"]:
		if frames.has_animation(loop_anim):
			frames.set_animation_loop(loop_anim, true)
	BossFx.tune_animation_speeds(anim, {
		"idle": 4.2,
		"walk": 6.2,
		"attack": 10.5,
		"charge": 8.0,
		"charge_windup": 8.0,
		"charge_brake": 8.0,
		"skill": 5.8,
		"hit": 10.5,
		"death": 6.0,
	})


func _exit_tree() -> void:
	_cleanup_projectiles()


func _physics_process(delta: float) -> void:
	if _is_dying or state == State.DEAD:
		velocity = Vector2.ZERO
		return

	if state == State.SCUTTLE:
		_melee_cd = maxf(_melee_cd - delta, 0.0)
		_charge_cd = maxf(_charge_cd - delta, 0.0)
		_barrage_cd = maxf(_barrage_cd - delta, 0.0)
		_radial_cd = maxf(_radial_cd - delta, 0.0)
	_damage_lock = maxf(_damage_lock - delta, 0.0)
	_vfx_time += delta
	knockback = knockback.move_toward(Vector2.ZERO, 900.0 * delta)
	if not _telegraph_mode.is_empty():
		_telegraph_timer = maxf(_telegraph_timer - delta, 0.0)
		queue_redraw()

	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		if player == null or not is_instance_valid(player):
			velocity = Vector2.ZERO
			_update_directional_animation()
			return

	if _is_phase_transitioning or state == State.PHASE_TRANSITION:
		velocity = Vector2.ZERO
		knockback = Vector2.ZERO
		return

	_update_facing_to_player()

	match state:
		State.SCUTTLE:
			_do_scuttle()
			# Bila player masuk jarak dekat saat scuttle dan melee siap, langsung sabet dengan capit!
			if _melee_cd <= 0.0 and global_position.distance_to(player.global_position) <= melee_trigger_range:
				_attack_melee_slash()
				return
		State.CHARGE:
			var active_charge_speed := charge_speed * (1.22 if phase == 2 else 1.0)
			velocity = charge_dir * active_charge_speed
			_afterimage_timer += delta
			if _afterimage_timer >= 0.11:
				_afterimage_timer = 0.0
				var tint := Color(0.95, 0.45, 0.55, 0.28) if phase == 2 else Color(0.75, 0.90, 0.96, 0.24)
				BossFx.spawn_afterimage(anim, tint, 0.16)
		_:
			# Diam total (pusing, windup, menembak). Tidak boleh akumulasi dengan knockback di bawah.
			velocity = Vector2.ZERO

	velocity += knockback
	move_and_slide()
	_clamp_within_arena_bounds()

	# Dash: cek apakah menabrak player (damage, lalu boss terpental dan pusing sebentar)
	if state == State.CHARGE:
		_check_charge_hit()

	# Kalau menabrak dinding arena saat charge, langsung pusing sebentar + impact shockwave
	if state == State.CHARGE and get_slide_collision_count() > 0:
		for i in get_slide_collision_count():
			var col := get_slide_collision(i)
			if col and not (col.get_collider() is CharacterBody2D):
				_on_charge_wall_impact()
				break

	_update_directional_animation()
	_check_contact_damage()


# ---------- Orientasi 4 Arah & Kiri/Kanan ----------

func _update_facing_to_player() -> void:
	if player == null or not is_instance_valid(player):
		return
	var to_player := player.global_position - global_position
	if to_player.length() <= 1.0:
		return

	if absf(to_player.x) > 6.0:
		face_left = to_player.x < 0.0

	var dir := to_player.normalized()
	var want_horizontal: bool
	if facing_dir.x != 0.0:
		want_horizontal = not (absf(dir.y) > absf(dir.x) + FACING_HYSTERESIS)
	else:
		want_horizontal = absf(dir.x) > absf(dir.y) + FACING_HYSTERESIS

	if want_horizontal:
		facing_dir = Vector2.RIGHT if dir.x >= 0.0 else Vector2.LEFT
	else:
		facing_dir = Vector2.DOWN if dir.y >= 0.0 else Vector2.UP

	# Posisikan titik Mouth tepat pada mulut kepiting (menyesuaikan arah flip_h) agar gelembung keluar persis dari mulut!
	if mouth:
		var mouth_x := -38.0 if face_left else 38.0
		mouth.position = Vector2(mouth_x, 8.0) + dir * 12.0


func _update_directional_animation() -> void:
	if _is_dying or state == State.DEAD:
		return
	if state in [State.MELEE_SLASH, State.WINDUP, State.CHARGE, State.SHOOT, State.RADIAL_SKILL]:
		return
	if _hit_anim_playing:
		return

	if state == State.STUNNED:
		_play_anim("hit" if _has_anim("hit") else "idle")
		return

	if velocity.length() < 12.0:
		_play_anim("idle")
		return

	if anim and _has_anim("walk"):
		anim.flip_h = face_left
		_play_anim("walk")
		return

	# Fallback animasi 4 arah (down, left, right, up) atau move menyamping
	match facing_dir:
		Vector2.UP:
			_play_anim("up" if _has_anim("up") else "move")
		Vector2.LEFT:
			_play_anim("left" if _has_anim("left") else "move")
		Vector2.RIGHT:
			_play_anim("right" if _has_anim("right") else "move")
		_:
			if absf(velocity.x) > absf(velocity.y) * 1.15 and _has_anim("move"):
				_play_anim("move")
			else:
				_play_anim("down" if _has_anim("down") else "idle")


func _clamp_within_arena_bounds() -> void:
	var clamped_x := clampf(global_position.x, ARENA_MIN_X, ARENA_MAX_X)
	var clamped_y := clampf(global_position.y, ARENA_MIN_Y, ARENA_MAX_Y)
	if clamped_x != global_position.x or clamped_y != global_position.y:
		global_position = Vector2(clamped_x, clamped_y)
		if state == State.CHARGE:
			_on_charge_wall_impact()


func _on_charge_wall_impact() -> void:
	var scene_root := get_tree().current_scene
	if scene_root:
		BossFx.spawn_impact_ring(scene_root, global_position, 155.0 if phase == 2 else 120.0, Color(1.0, 0.55, 0.28, 1.0), 8.0, 0.30)
	if is_instance_valid(GameState):
		GameState.shake_camera(9.5 if phase == 2 else 7.0, 0.24)
	if is_instance_valid(SfxManager):
		SfxManager.play("explosion", -8.0, 0.85, 0.96)
	BossFx.squash_stretch(_get_visual_node(), _get_phase_scale(), Vector2(1.22, 0.78), 0.06, 0.18)
	if phase == 2:
		_spawn_charge_burst_ring()
	_stun(0.75)


# ---------- Pengambilan Keputusan AI Boss ----------

func _choose_next_action() -> void:
	if _is_dying or health <= 0 or not is_inside_tree():
		return

	_action_token += 1
	var token := _action_token

	state = State.SCUTTLE
	scuttle_side = [-1.0, 1.0].pick_random()

	var wait := 1.55 if phase == 1 else 1.15
	await get_tree().create_timer(wait, false).timeout
	if not _is_token_valid(token):
		return

	if player and is_instance_valid(player) and global_position.distance_to(player.global_position) <= melee_trigger_range and _melee_cd <= 0.0:
		_attack_melee_slash()
		return

	var available_skills: Array[String] = []
	if _charge_cd <= 0.0:
		available_skills.append("charge")
	if _barrage_cd <= 0.0:
		available_skills.append("bubbles")
	if _radial_cd <= 0.0:
		available_skills.append("radial")

	if available_skills.is_empty():
		_choose_next_action()
		return

	var chosen: String = available_skills.pick_random()
	match chosen:
		"charge":
			_attack_charge()
		"bubbles":
			_attack_bubbles()
		_:
			_attack_radial_skill()


func _is_token_valid(token: int) -> bool:
	return is_instance_valid(self) and is_inside_tree() and not _is_dying and health > 0 and token == _action_token


# ---------- Gerakan Menyamping (Scuttle) ----------

func _do_scuttle() -> void:
	var to_player := global_position.direction_to(player.global_position)
	var dist := global_position.distance_to(player.global_position)
	var side := to_player.orthogonal() * scuttle_side
	var speed := scuttle_speed * (1.45 if phase == 2 else 1.0)

	# Jangan terus mendorong badan ke player: kalau sudah terlalu dekat, mundur sedikit sambil berputar
	var approach := 0.45 if dist > keep_distance else -0.35
	velocity = (side * 0.78 + to_player * approach).normalized() * speed


# ---------- Serangan 1: Melee Claw Slash (Sabetan Capit Sabit) ----------

func _attack_melee_slash() -> void:
	if _is_dying or health <= 0:
		return

	_action_token += 1
	var token := _action_token
	_melee_cd = melee_cooldown * (0.85 if phase == 2 else 1.0)

	state = State.MELEE_SLASH
	velocity = Vector2.ZERO
	_update_facing_to_player()

	var slash_anim := "attack_left" if face_left else "attack_right"
	if not _has_anim(slash_anim):
		slash_anim = "attack"
		if anim:
			anim.flip_h = face_left
	_play_anim(slash_anim, true)

	var slash_dir := global_position.direction_to(player.global_position) if (player and is_instance_valid(player)) else facing_dir
	_telegraph_mode = "slash"
	_telegraph_dir = slash_dir
	_telegraph_total = 0.28
	_telegraph_timer = 0.28
	queue_redraw()
	BossFx.squash_stretch(_get_visual_node(), _get_phase_scale(), Vector2(0.88, 1.14), 0.10, 0.16)

	# Frame windup singkat sebelum capit mengayun (0.28 detik)
	await get_tree().create_timer(0.28, false).timeout
	if not _is_token_valid(token):
		return

	_telegraph_mode = ""
	queue_redraw()
	BossFx.squash_stretch(_get_visual_node(), _get_phase_scale(), Vector2(1.18, 0.86), 0.06, 0.15)
	if is_instance_valid(SfxManager):
		SfxManager.play("enemy_claw_slash", -8.5, 0.76, 0.88)
	var scene_root := get_tree().current_scene
	if scene_root:
		BossFx.spawn_slash_arc(scene_root, global_position, slash_dir, melee_slash_reach, Color(1.0, 0.35, 0.45, 1.0), Color(1.0, 0.95, 0.72, 1.0), 0.95, 0.22)

	# Aktifkan hitbox sabetan sabit di depan boss (ke arah player)
	_trigger_slash_hitbox(slash_dir)
	# Tembakkan gelombang sabit energi ke arah player (Phase 2: 3-way fan sabit!)
	if player and is_instance_valid(player):
		var base_ang := (player.global_position - global_position).angle()
		if phase == 2:
			for offset_deg in [-18.0, 0.0, 18.0]:
				_spawn_projectile(base_ang + deg_to_rad(offset_deg), 420.0, "crescent")
		else:
			_spawn_projectile(base_ang, 370.0, "crescent")

	await get_tree().create_timer(0.38, false).timeout
	if not _is_token_valid(token):
		return

	_choose_next_action()


func _trigger_slash_hitbox(dir: Vector2) -> void:
	if player == null or not is_instance_valid(player):
		return

	# Titik pusat sabetan mengikuti arah ke player saat capit jatuh, bukan hanya kiri/kanan
	var hit_center := global_position + dir * melee_slash_offset

	var active_slash := slash_area_left if (face_left and slash_area_left != null) else slash_area
	if active_slash:
		active_slash.global_position = hit_center
		active_slash.monitoring = true

	if player.global_position.distance_to(hit_center) <= melee_slash_reach:
		_damage_player(melee_damage, 0.5)

	if active_slash:
		get_tree().create_timer(0.18, false).timeout.connect(func():
			if is_instance_valid(active_slash):
				active_slash.monitoring = false
		)


# ---------- Serangan 2: High-Speed Charge Dash ----------

func _attack_charge() -> void:
	if _is_dying or health <= 0:
		return

	_action_token += 1
	var token := _action_token
	_charge_cd = charge_cooldown * (0.85 if phase == 2 else 1.0)
	state = State.WINDUP
	velocity = Vector2.ZERO
	_update_facing_to_player()

	# Kunci arah serbuan dan tampilkan jalur telegraph jelas di lantai
	if player and is_instance_valid(player):
		charge_dir = global_position.direction_to(player.global_position)
		face_left = charge_dir.x < 0.0
	else:
		charge_dir = Vector2.DOWN

	# Gunakan pose ancang-ancang dash merunduk (bukan angkat capit!)
	if anim:
		anim.flip_h = face_left
	var prep_anim: String = "charge_windup" if _has_anim("charge_windup") else "idle"
	_play_anim(prep_anim, true)

	var windup_dur := 0.46 if phase == 2 else 0.52
	_telegraph_mode = "charge"
	_telegraph_dir = charge_dir
	_telegraph_total = windup_dur
	_telegraph_timer = windup_dur
	queue_redraw()
	BossFx.squash_stretch(_get_visual_node(), _get_phase_scale(), Vector2(1.14, 0.86), 0.14, 0.20)

	# Peringatan singkat sebelum menyerbu (halus, tidak menyilaukan)
	var target_node: Node2D = _get_visual_node()
	if target_node != null:
		var tween := create_tween()
		tween.tween_property(target_node, "modulate", Color(1.0, 0.88, 0.82), windup_dur * 0.5)
		tween.tween_property(target_node, "modulate", Color.WHITE, windup_dur * 0.5)
		await tween.finished
	else:
		await get_tree().create_timer(windup_dur, false).timeout

	if not _is_token_valid(token):
		return

	_telegraph_mode = ""
	queue_redraw()
	_afterimage_timer = 0.0
	_charge_hit_done = false
	state = State.CHARGE
	if is_instance_valid(SfxManager):
		SfxManager.play("enemy_lunge", -8.5, 0.74, 0.86)
	BossFx.squash_stretch(_get_visual_node(), _get_phase_scale(), Vector2(1.14, 0.90), 0.06, 0.16)
	var charge_anim := "charge" if _has_anim("charge") else ("charge_left" if face_left else "charge_right")
	if not _has_anim(charge_anim):
		charge_anim = "walk"
	if anim:
		anim.flip_h = face_left
	_play_anim(charge_anim, true)

	var dash_time := 0.62 if phase == 1 else 0.70
	await get_tree().create_timer(dash_time, false).timeout
	if not _is_token_valid(token):
		return

	if state == State.CHARGE:
		if _has_anim("charge_brake"):
			_play_anim("charge_brake", true)
		if phase == 2:
			var scene_root := get_tree().current_scene
			if scene_root:
				BossFx.spawn_impact_ring(scene_root, global_position, 145.0, Color(1.0, 0.40, 0.65, 1.0), 7.0, 0.26)
			if is_instance_valid(GameState):
				GameState.shake_camera(7.5, 0.20)
			_spawn_charge_burst_ring()
		_stun(0.45 if phase == 2 else 0.55)


func _spawn_charge_burst_ring() -> void:
	var count := 6 if phase == 2 else 4
	for i in count:
		var ang := (TAU * float(i) / float(count)) + PI * 0.25
		_spawn_projectile(ang, bubble_speed_max * 0.88, "crescent")


## Dipanggil tiap frame saat CHARGE. Melukai player sekali per serbuan, lalu boss terpental.
func _check_charge_hit() -> void:
	if _charge_hit_done or player == null or not is_instance_valid(player):
		return

	var touched := false
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		if col and col.get_collider() == player:
			touched = true
			break

	# Cadangan: kalau HitArea/collider tidak sempat bersentuhan, pakai jarak
	if not touched and global_position.distance_to(player.global_position) <= charge_hit_radius:
		touched = true

	if not touched:
		return

	_charge_hit_done = true
	_damage_player(charge_damage, 0.6)
	if is_instance_valid(GameState):
		GameState.shake_camera(9.0, 0.22)
	if is_instance_valid(SfxManager):
		SfxManager.play("explosion", -8.0, 0.90, 1.02)

	# Terpental ke belakang supaya tidak menempel pada player
	knockback = -charge_dir * charge_recoil
	_stun(0.55)


func _stun(duration: float) -> void:
	if _is_dying or health <= 0:
		return

	_action_token += 1
	var token := _action_token

	state = State.STUNNED
	velocity = Vector2.ZERO
	_play_anim("hit" if _has_anim("hit") else "idle", true)

	await get_tree().create_timer(duration, false).timeout
	if _is_token_valid(token):
		_choose_next_action()


# ---------- Serangan 3: Bubble Barrage (Hujan Gelembung Abyssal) ----------

func _attack_bubbles() -> void:
	if _is_dying or health <= 0:
		return

	_action_token += 1
	var token := _action_token
	_barrage_cd = barrage_cooldown * (0.85 if phase == 2 else 1.0)

	state = State.SHOOT
	velocity = Vector2.ZERO

	if bubble_scene == null:
		push_warning("Bubble Scene di CrabBoss belum diisi")
		_choose_next_action()
		return

	_update_facing_to_player()
	if anim:
		anim.flip_h = face_left
	_play_anim("skill", true)

	var target_node: Node2D = _get_visual_node()
	if target_node:
		var tween := create_tween()
		tween.tween_property(target_node, "scale", _get_phase_scale() * 1.06, 0.16)
		tween.tween_property(target_node, "scale", _get_phase_scale(), 0.16)
		await tween.finished
	else:
		await get_tree().create_timer(0.32, false).timeout

	if not _is_token_valid(token):
		return

	var duration := barrage_duration * (1.18 if phase == 2 else 1.0)
	var step_interval := maxf(0.06, fire_interval_min if phase == 2 else fire_interval_max)
	var elapsed := 0.0
	var sweep_idx := 0

	while elapsed < duration:
		if not _is_token_valid(token):
			return
		if player == null or not is_instance_valid(player):
			break

		_fire_sweeping_bubble(sweep_idx)
		sweep_idx += 1

		await get_tree().create_timer(step_interval, false).timeout
		elapsed += step_interval

	if not _is_token_valid(token):
		return

	await get_tree().create_timer(0.65, false).timeout
	if _is_token_valid(token):
		_choose_next_action()


func _fire_sweeping_bubble(step_idx: int) -> void:
	if anim:
		anim.flip_h = face_left
	var origin := mouth.global_position if mouth else global_position
	var to_player := (player.global_position - origin).angle()
	# Pola menyapu terarah kiri-kanan langsung dari mulut kepiting
	var sweep_offset := sin(float(step_idx) * 0.85) * deg_to_rad(aim_jitter_deg)
	var angle := randf_range(-PI, PI) if (random_shot_chance > 0.0 and randf() < random_shot_chance) else (to_player + sweep_offset)
	var spd := randf_range(bubble_speed_min, bubble_speed_max * 0.92) * (1.08 if phase == 2 else 1.0)
	var mode := "crescent" if (phase == 2 and step_idx % 3 == 0) else "bubble"
	_spawn_projectile(angle, spd, mode)
	if phase == 2 and step_idx % 2 == 0:
		_spawn_projectile(to_player - sweep_offset * 0.75, spd * 0.94, "bubble")
	if is_instance_valid(SfxManager):
		SfxManager.play("boss_bubble", -12.5, 0.86, 1.12, 100)


# ---------- Serangan 4: Ocean Sovereign Radial Skill (8-Way Crescent Ring) ----------

func _attack_radial_skill() -> void:
	if _is_dying or health <= 0:
		return

	_action_token += 1
	var token := _action_token
	_radial_cd = radial_cooldown * (0.85 if phase == 2 else 1.0)

	state = State.RADIAL_SKILL
	velocity = Vector2.ZERO

	if bubble_scene == null:
		_choose_next_action()
		return

	_update_facing_to_player()
	if anim:
		anim.flip_h = face_left
	_play_anim("skill", true)

	# Efek aura merah muda menyala + lingkaran sihir telegraph saat memanggil skill radial
	_telegraph_mode = "radial"
	_telegraph_total = 0.50
	_telegraph_timer = 0.50
	queue_redraw()
	BossFx.squash_stretch(_get_visual_node(), _get_phase_scale(), Vector2(1.14, 0.88), 0.16, 0.22)
	var target_node: Node2D = _get_visual_node()
	if target_node:
		var tween := create_tween()
		tween.tween_property(target_node, "modulate", Color(1.0, 0.55, 0.75), 0.28)
		tween.tween_property(target_node, "modulate", Color.WHITE, 0.22)
		await tween.finished
	else:
		await get_tree().create_timer(0.5, false).timeout

	if not _is_token_valid(token):
		return

	_telegraph_mode = ""
	queue_redraw()

	var waves := radial_waves_phase_2 if phase == 2 else radial_waves_phase_1
	var blade_count := radial_blade_count + (2 if phase == 2 else 0)
	var base_angle := 0.0
	if player and is_instance_valid(player):
		base_angle = (player.global_position - global_position).angle()

	var scene_root := get_tree().current_scene
	for w in waves:
		if not _is_token_valid(token):
			return
		if scene_root:
			BossFx.spawn_impact_ring(scene_root, global_position, 150.0, Color(1.0, 0.35, 0.68, 1.0), 6.0, 0.24)
		if is_instance_valid(SfxManager):
			SfxManager.play("laser", -11.0, 0.82, 0.94)
		if is_instance_valid(GameState):
			GameState.shake_camera(5.5, 0.16)
		var offset_angle := base_angle + (w * (PI / float(blade_count)))
		for i in blade_count:
			var ang := offset_angle + (TAU * float(i) / float(blade_count))
			_spawn_projectile(ang, radial_blade_speed * (1.14 if phase == 2 else 1.0), "crescent")
		await get_tree().create_timer(0.42 if phase == 2 else 0.45, false).timeout

	if not _is_token_valid(token):
		return

	await get_tree().create_timer(0.55, false).timeout
	if _is_token_valid(token):
		_choose_next_action()


func _spawn_projectile(angle: float, proj_speed: float, mode: String = "bubble") -> void:
	if bubble_scene == null or not is_inside_tree():
		return

	for idx in range(_active_projectiles.size() - 1, -1, -1):
		if not is_instance_valid(_active_projectiles[idx]):
			_active_projectiles.remove_at(idx)
	while _active_projectiles.size() >= MAX_ACTIVE_PROJECTILES:
		var oldest: Node = _active_projectiles.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()

	var proj := bubble_scene.instantiate()
	proj.speed = proj_speed
	if "damage" in proj and is_instance_valid(GameState):
		proj.damage = GameState.scale_damage(proj.damage)
	if proj.has_method("set_visual_mode"):
		proj.set_visual_mode(mode)
	elif "visual_mode" in proj:
		proj.visual_mode = mode

	var scene_root := get_tree().current_scene if get_tree().current_scene else get_parent()
	scene_root.add_child(proj)
	proj.global_position = mouth.global_position if mouth else global_position
	proj.global_rotation = angle
	_active_projectiles.append(proj)


func _cleanup_projectiles() -> void:
	for p in _active_projectiles:
		if is_instance_valid(p):
			p.queue_free()
	_active_projectiles.clear()


# ---------- Damage ke Player ----------

## Satu pintu untuk semua damage boss ke player (kontak, dash, sabetan).
## lock_time = jeda sebelum boss boleh melukai lagi (supaya tidak kena beruntun dalam 1 frame).
func _damage_player(amount: int, lock_time: float) -> bool:
	if player == null or not is_instance_valid(player) or not player.has_method("take_damage"):
		return false
	if _damage_lock > 0.0:
		return false
	# Player yang sedang dash kebal: jangan buang jeda damage
	if player.get("is_dashing") == true:
		return false

	player.take_damage(amount)
	_damage_lock = lock_time
	return true


func _on_hit_area_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_check_contact_damage()


func _check_contact_damage() -> void:
	if _is_dying or health <= 0 or _damage_lock > 0.0:
		return
	# Dash punya damage sendiri (_check_charge_hit)
	if state == State.CHARGE:
		return

	var touching := false
	if hit_area:
		for body in hit_area.get_overlapping_bodies():
			if body.is_in_group("player"):
				touching = true
				break

	# Cadangan: HitArea yang lebih kecil dari collider boss tidak akan pernah menyentuh player
	if not touching and player and is_instance_valid(player):
		touching = global_position.distance_to(player.global_position) <= contact_radius

	if touching:
		_damage_player(contact_damage, damage_cooldown)


# ---------- Menerima Damage ----------

func take_damage(amount: int) -> void:
	if _is_dying or health <= 0:
		return
	if _is_invulnerable or _is_phase_transitioning:
		return

	health = maxi(health - amount, 0)
	BossHudHelper.update_health(health_bar, health, max_health)
	health_changed.emit(health, max_health)

	if player and is_instance_valid(player) and state == State.SCUTTLE:
		knockback = player.global_position.direction_to(global_position) * (140.0 * knockback_resistance)

	_flash()
	_play_hit_reaction()

	if phase == 1 and health > 0 and health <= int(max_health / 2.0):
		_enter_phase_two()

	if health <= 0:
		die()


func _play_hit_reaction() -> void:
	# Jangan memutus animasi serangan/skill utama, hanya mainkan animasi hurt saat sedang scuttle/idle
	if _is_dying or state not in [State.IDLE, State.SCUTTLE] or not _has_anim("hit"):
		return

	_hit_anim_token += 1
	var token := _hit_anim_token
	_hit_anim_playing = true
	_play_anim("hit", true)

	await get_tree().create_timer(0.28, false).timeout
	if is_instance_valid(self) and not _is_dying and token == _hit_anim_token:
		_hit_anim_playing = false


func _enter_phase_two() -> void:
	phase = 2
	_is_phase_transitioning = true
	_is_invulnerable = true
	_action_token += 1
	var token := _action_token

	state = State.PHASE_TRANSITION
	_telegraph_mode = ""
	queue_redraw()
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	if slash_area:
		slash_area.monitoring = false

	_phase_tint = Color(
		clampf(_base_self_modulate.r * 1.08, 0.0, 1.0),
		clampf(_base_self_modulate.g * 0.72, 0.0, 1.0),
		clampf(_base_self_modulate.b * 0.78, 0.0, 1.0),
		1.0
	)

	var stage_center := Vector2((ARENA_MIN_X + ARENA_MAX_X) * 0.5, (ARENA_MIN_Y + ARENA_MAX_Y) * 0.5)
	var to_center := stage_center - global_position
	if anim and absf(to_center.x) > 8.0:
		anim.flip_h = to_center.x < 0.0
	_play_anim("walk" if _has_anim("walk") else "idle", true)

	var target_node: Node2D = _get_visual_node()
	if target_node:
		target_node.modulate = Color.WHITE

	var move_time := minf(phase_move_to_center_time, 0.85)
	var hold_time := maxf(0.75, phase_transition_duration - move_time - 0.65)
	var on_peak := func() -> void:
		if not is_instance_valid(self) or _is_dying:
			return
		if boss_title_label:
			boss_title_label.text = "%s (FASE 2: AMUKAN)" % boss_title
			boss_title_label.modulate = Color(1.0, 0.55, 0.68)
		_play_anim("skill" if _has_anim("skill") else "idle", true)
		var v_node: Node2D = _get_visual_node()
		if v_node:
			v_node.self_modulate = _phase_tint
			v_node.modulate = Color.WHITE
			var scale_tw := create_tween()
			scale_tw.tween_property(v_node, "scale", _get_phase_scale(), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var scene_root := get_tree().current_scene
		if scene_root:
			BossFx.spawn_impact_ring(scene_root, global_position, 190.0, Color(0.96, 0.30, 0.52, 1.0), 9.0, 0.40)

	await BossHudHelper.play_phase2_cutscene(self, stage_center, {
		"move_time": move_time,
		"hold_time": hold_time,
		"return_time": 0.65,
		"zoom_scale": 1.48,
		"shake_intensity": 9.5,
		"shake_duration": 0.40,
		"on_peak": on_peak,
	})
	if not _is_token_valid(token):
		return

	if target_node and is_instance_valid(target_node):
		target_node.modulate = Color.WHITE

	_is_phase_transitioning = false
	_is_invulnerable = false
	_charge_cd = 1.0
	_barrage_cd = 2.0
	_radial_cd = 2.5
	_choose_next_action()


func _get_phase_scale() -> Vector2:
	return _base_visual_scale * (1.12 if phase == 2 else 1.0)


func _flash() -> void:
	var target_node: Node2D = _get_visual_node()
	if target_node == null:
		return
	target_node.modulate = Color(1.0, 0.35, 0.45)
	await get_tree().create_timer(0.08, false).timeout
	if is_instance_valid(self) and target_node and state != State.WINDUP and not _is_phase_transitioning:
		target_node.modulate = Color.WHITE


# ---------- Kematian Boss (Defeat Animation) ----------

func die() -> void:
	if _is_dying:
		return

	_is_dying = true
	_action_token += 1   # Batalkan seluruh coroutine serangan yang sedang menunggu timer
	state = State.DEAD
	_telegraph_mode = ""
	queue_redraw()
	_cleanup_projectiles()
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	_damage_lock = 9999.0   # boss yang sedang kalah tidak boleh melukai player

	# Matikan seluruh collider agar tidak melukai player saat animasi kalah diputar
	if body_collider:
		body_collider.set_deferred("disabled", true)
	if hit_area:
		hit_area.set_deferred("monitoring", false)
	if slash_area:
		slash_area.set_deferred("monitoring", false)

	var target_node: Node2D = _get_visual_node()
	if target_node:
		target_node.modulate = Color.WHITE
		target_node.self_modulate = _base_self_modulate

	var death_anim := "death" if _has_anim("death") else "dead"
	if anim and _has_anim(death_anim):
		_play_anim(death_anim, true)
		await get_tree().create_timer(_anim_length(death_anim) + 0.35, false).timeout

	if not is_instance_valid(self):
		return

	if is_instance_valid(GameState) and currency_reward > 0:
		GameState.add_currency(currency_reward)

	boss_died.emit()
	if health_bar and health_bar.get_parent():
		health_bar.get_parent().queue_free()
	queue_free()


# Mengambil node visual aktif dengan tipe bersama yang jelas.
# AnimatedSprite2D dan Sprite2D sama-sama turunan Node2D.
func _get_visual_node() -> Node2D:
	if anim != null:
		return anim
	if sprite != null:
		return sprite
	return null


# ---------- Helper Animasi ----------

func _has_anim(anim_name: String) -> bool:
	return anim != null and anim.sprite_frames != null and anim.sprite_frames.has_animation(anim_name)


func _play_anim(anim_name: String, force_restart: bool = false) -> void:
	if not _has_anim(anim_name):
		return
	if force_restart or anim.animation != anim_name or not anim.is_playing():
		anim.play(anim_name)

func _anim_length(anim_name: String) -> float:
	if not _has_anim(anim_name):
		return 0.6
	var frames := anim.sprite_frames
	var fps := frames.get_animation_speed(anim_name)
	if fps <= 0.0:
		return 0.6
	var total := 0.0
	for i in frames.get_frame_count(anim_name):
		total += frames.get_frame_duration(anim_name, i)
	return total / fps


# ---------- Visual Telegraph (_draw) ----------

func _draw() -> void:
	if _telegraph_mode.is_empty() or _telegraph_total <= 0.0:
		return
	var prog := clampf(1.0 - (_telegraph_timer / _telegraph_total), 0.0, 1.0)
	match _telegraph_mode:
		"charge":
			var fwd := _telegraph_dir.normalized()
			var perp := Vector2(-fwd.y, fwd.x)
			var dist := 400.0 if phase == 2 else 340.0
			var half_w := 38.0
			var cur_w := lerpf(10.0, half_w, prog)
			var outer := PackedVector2Array([perp * half_w, fwd * dist + perp * half_w, fwd * dist - perp * half_w, -perp * half_w])
			var inner := PackedVector2Array([perp * cur_w, fwd * dist + perp * cur_w, fwd * dist - perp * cur_w, -perp * cur_w])
			draw_colored_polygon(outer, Color(1.0, 0.32, 0.30, 0.10))
			draw_colored_polygon(inner, Color(1.0, 0.38, 0.32, 0.18 + 0.08 * prog))
			draw_polyline(PackedVector2Array([outer[0], outer[1], outer[2], outer[3], outer[0]]), Color(1.0, 0.55, 0.45, 0.62), 2.2, true)
		"slash":
			var ang := _telegraph_dir.angle()
			draw_arc(Vector2.ZERO, melee_slash_reach * prog, ang - 0.80, ang + 0.80, 20, Color(1.0, 0.42, 0.55, 0.65), 4.0, true)
		"radial":
			var r := lerpf(56.0, 128.0, prog)
			draw_circle(Vector2.ZERO, r, Color(1.0, 0.35, 0.58, 0.10 * prog))
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(1.0, 0.50, 0.72, 0.68), 2.5, true)
