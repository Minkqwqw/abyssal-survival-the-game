class_name BaseEnemy
extends CharacterBody2D

@export var speed: float = 110.0
@export var max_health: int = 55
@export var contact_damage: int = 1
@export var damage_cooldown: float = 0.8
@export var knockback_strength: float = 42.0
@export var hit_stun_duration: float = 0.12
@export var hit_stun_cooldown: float = 0.55
@export var currency_reward: int = 2
@export var detection_range: float = 350.0
@export var hp_bar_offset_y: float = -44.0
@export var hp_bar_width: float = 52.0
@export var hp_bar_height: float = 7.0

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")
@onready var hit_area: Area2D = get_node_or_null("HitArea")

var current_health: int
var health: int:
	get:
		return current_health
	set(value):
		current_health = value

var player: Node2D = null
var knockback: Vector2 = Vector2.ZERO
var can_damage: bool = true
var is_aggro: bool = false
var _grace_active: bool = false
var _hp_bar_node: Node2D = null
var _hazard_slow_sources: Dictionary = {}
var _hit_stun_cd: float = 0.0
var _is_flashing: bool = false

# Suara gerak/langkah musuh (diisi tiap jenis musuh di _ready, kosong = tanpa suara)
var move_sfx_key: String = ""
var move_sfx_interval: float = 0.6
var move_sfx_volume_db: float = -16.0
var _move_sfx_timer: float = 0.0


class EnemyDeathVFX extends Node2D:
	var tint: Color = Color(0.45, 0.95, 1.0, 1.0)
	var _elapsed: float = 0.0
	var _duration: float = 0.42
	var _particles: Array[Dictionary] = []

	func _ready() -> void:
		z_index = 15
		for i in range(10):
			var ang := (TAU * float(i) / 10.0) + randf_range(-0.28, 0.28)
			var spd := randf_range(75.0, 185.0)
			var sz := randf_range(3.5, 8.0)
			_particles.append({
				"vel": Vector2(cos(ang), sin(ang)) * spd,
				"size": sz,
				"is_bubble": (i % 3 == 0),
			})

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= _duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_elapsed / _duration, 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - t, 2.0)
		var alpha := 1.0 - t

		# Gelombang pecah (death pop ring)
		var ring_r := lerpf(10.0, 56.0, ease_out)
		draw_circle(Vector2.ZERO, ring_r * 0.55, Color(tint.r, tint.g, tint.b, 0.24 * alpha))
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 28, Color(tint.r, tint.g, tint.b, 0.85 * alpha), 3.0 * (1.0 - t * 0.6), true)

		# Percikan partikel & gelembung laut
		for p in _particles:
			var vel: Vector2 = p["vel"]
			var pos := vel * (_duration * 0.72 * ease_out)
			var sz := float(p["size"]) * (1.0 - t * 0.55)
			if bool(p["is_bubble"]):
				draw_arc(pos, sz, 0.0, TAU, 12, Color(0.85, 0.98, 1.0, 0.90 * alpha), 1.8, true)
			else:
				draw_circle(pos, sz, Color(tint.r, tint.g, tint.b, 0.90 * alpha))


class EnemyHealthBar extends Node2D:
	var owner_enemy: BaseEnemy = null
	var bar_width: float = 52.0
	var bar_height: float = 7.0
	var offset_y: float = -44.0
	var _trail_ratio: float = 1.0
	var _last_ratio: float = 1.0

	func _ready() -> void:
		top_level = true
		z_index = 20

	func _process(delta: float) -> void:
		if owner_enemy == null or not is_instance_valid(owner_enemy):
			queue_free()
			return

		var max_hp := maxi(1, owner_enemy.max_health)
		var cur_hp := maxi(0, owner_enemy.current_health)
		var ratio := clampf(float(cur_hp) / float(max_hp), 0.0, 1.0)

		# Hanya tampil setelah musuh kena hit pertama & selama masih hidup
		var should_show := cur_hp > 0 and cur_hp < max_hp and owner_enemy.visible
		visible = should_show
		if not should_show:
			_last_ratio = ratio
			_trail_ratio = ratio
			return

		global_position = owner_enemy.global_position + Vector2(0.0, offset_y)
		modulate.a = clampf(owner_enemy.modulate.a, 0.0, 1.0)

		var prev_trail := _trail_ratio
		if _trail_ratio > ratio:
			_trail_ratio = move_toward(_trail_ratio, ratio, 0.9 * delta)
		else:
			_trail_ratio = ratio

		if not is_equal_approx(_last_ratio, ratio) or not is_equal_approx(prev_trail, _trail_ratio):
			_last_ratio = ratio
			queue_redraw()

	func _draw() -> void:
		var half_w := bar_width * 0.5
		var bg_rect := Rect2(-half_w - 1.5, -bar_height * 0.5 - 1.5, bar_width + 3.0, bar_height + 3.0)
		var inner_rect := Rect2(-half_w, -bar_height * 0.5, bar_width, bar_height)

		# Frame & background gelap
		draw_rect(bg_rect, Color(0.02, 0.04, 0.08, 0.88), true)
		draw_rect(inner_rect, Color(0.14, 0.06, 0.08, 0.92), true)

		# Delayed white damage drain bar
		if _trail_ratio > 0.0:
			draw_rect(Rect2(-half_w, -bar_height * 0.5, bar_width * _trail_ratio, bar_height), Color(1.0, 0.92, 0.72, 0.88), true)

		# Main HP fill (hijau-kuning-merah sesuai persentase darah)
		var cur_ratio := clampf(float(maxi(0, owner_enemy.current_health)) / float(maxi(1, owner_enemy.max_health)), 0.0, 1.0)
		if cur_ratio > 0.0:
			var fill_col := Color(0.96, 0.24, 0.26, 1.0)
			if cur_ratio > 0.55:
				fill_col = Color(0.98, 0.34, 0.28, 1.0)
			elif cur_ratio <= 0.25:
				fill_col = Color(1.0, 0.16, 0.18, 1.0)
			draw_rect(Rect2(-half_w, -bar_height * 0.5, bar_width * cur_ratio, bar_height), fill_col, true)
			# Subtle top highlight
			draw_rect(Rect2(-half_w, -bar_height * 0.5, bar_width * cur_ratio, 2.0), Color(1.0, 0.75, 0.72, 0.45), true)

		draw_rect(bg_rect, Color(0.0, 0.0, 0.0, 0.95), false, 1.2)


func _ready() -> void:
	z_index = 1
	if is_instance_valid(GameState):
		max_health = GameState.scale_enemy_hp(max_health)
		contact_damage = GameState.scale_damage(contact_damage)
		speed = GameState.scale_enemy_speed(speed)
		currency_reward = GameState.scale_enemy_currency(currency_reward)
	current_health = max_health
	add_to_group("enemy")
	player = get_tree().get_first_node_in_group("player")

	var stage = get_tree().current_scene
	if stage and "combat_active" in stage and stage.combat_active:
		is_aggro = true

	_setup_health_bar()


func _setup_health_bar() -> void:
	if _hp_bar_node != null:
		return
	var bar := EnemyHealthBar.new()
	bar.name = "EnemyHealthBar"
	bar.owner_enemy = self
	bar.bar_width = hp_bar_width
	bar.bar_height = hp_bar_height
	bar.offset_y = hp_bar_offset_y
	add_child(bar)
	_hp_bar_node = bar


func aggro() -> void:
	if is_aggro:
		return
	is_aggro = true
	var stage = get_tree().current_scene
	if stage and stage.has_method("start_combat"):
		stage.start_combat()


func _process(delta: float) -> void:
	_update_move_sfx(delta)


## Memutar suara gerak berkala selama musuh bergerak. Makin jauh dari player makin pelan.
func _update_move_sfx(delta: float) -> void:
	if move_sfx_key.is_empty() or not is_aggro or current_health <= 0:
		return
	if velocity.length() < 25.0:
		_move_sfx_timer = minf(_move_sfx_timer, 0.12)
		return
	_move_sfx_timer -= delta
	if _move_sfx_timer > 0.0:
		return
	_move_sfx_timer = move_sfx_interval * randf_range(0.92, 1.12)
	if player == null or not is_instance_valid(player) or not is_instance_valid(SfxManager):
		return
	var dist := global_position.distance_to(player.global_position)
	if dist > 900.0:
		return
	SfxManager.play(move_sfx_key, move_sfx_volume_db - clampf(dist / 900.0, 0.0, 1.0) * 14.0, 0.95, 1.06, 150)


func _physics_process(delta: float) -> void:
	if _hit_stun_cd > 0.0:
		_hit_stun_cd = maxf(_hit_stun_cd - delta, 0.0)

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
		return

	_move_behavior(delta)
	knockback = knockback.move_toward(Vector2.ZERO, 1150.0 * delta)
	move_and_slide()
	_check_contact_damage()


func _check_aggro_conditions() -> void:
	var stage = get_tree().current_scene
	if stage and "combat_active" in stage:
		if stage.combat_active:
			aggro()
			return
		if stage.has_method("is_player_in_safe_zone") and stage.is_player_in_safe_zone():
			return

	if player and is_instance_valid(player):
		if global_position.distance_to(player.global_position) <= detection_range:
			aggro()


func _move_behavior(_delta: float) -> void:
	var direction := global_position.direction_to(player.global_position)
	velocity = direction * get_effective_speed() + knockback
	look_at(player.global_position)


func set_hazard_slow(source_id: int, speed_mult: float) -> void:
	_hazard_slow_sources[source_id] = clampf(speed_mult, 0.2, 1.0)
	_update_hazard_visual_tint()


func clear_hazard_slow(source_id: int) -> void:
	_hazard_slow_sources.erase(source_id)
	_update_hazard_visual_tint()


func get_hazard_slow_multiplier() -> float:
	if _hazard_slow_sources.is_empty():
		return 1.0
	var lowest := 1.0
	for mult in _hazard_slow_sources.values():
		lowest = minf(lowest, float(mult))
	return lowest


func get_effective_speed(base_spd: float = -1.0) -> float:
	var spd := speed if base_spd < 0.0 else base_spd
	return spd * get_hazard_slow_multiplier()


func consume_hit_stun() -> bool:
	if _hit_stun_cd > 0.0:
		return false
	_hit_stun_cd = hit_stun_cooldown
	return true


func _update_hazard_visual_tint() -> void:
	if _is_flashing:
		return
	var target: CanvasItem = sprite
	if target == null:
		target = get_node_or_null("AnimatedSprite2D") as CanvasItem
	if target == null:
		return
	var cur_a := target.modulate.a
	if not _hazard_slow_sources.is_empty():
		target.modulate = Color(0.66, 1.0, 0.58, cur_a)
	else:
		target.modulate = Color(1.0, 1.0, 1.0, cur_a)


func _check_contact_damage() -> void:
	# Grace period aktif → musuh belum bisa melukai player
	if not can_damage or _grace_active or hit_area == null:
		return

	for body in hit_area.get_overlapping_bodies():
		if body.is_in_group("player") and body.has_method("take_damage"):
			body.take_damage(contact_damage)
			can_damage = false
			await get_tree().create_timer(damage_cooldown, false).timeout
			if is_instance_valid(self):
				can_damage = true
			break


## Dipanggil spawner saat wave 2 muncul.
## Selama [duration] detik musuh bergerak tapi tidak bisa melukai player.
func apply_grace_period(duration: float) -> void:
	_grace_active = true
	await get_tree().create_timer(duration, false).timeout
	if is_instance_valid(self):
		_grace_active = false


## Damage lingkungan (seperti kolam asam): mengurangi HP tanpa efek hit-stun, animasi hit, maupun knockback.
func take_hazard_damage(amount: int) -> void:
	if current_health <= 0 or amount <= 0:
		return

	current_health -= amount

	if current_health <= 0:
		die()


func take_damage(amount: int) -> void:
	if current_health <= 0:
		return

	if not is_aggro:
		aggro()

	current_health -= amount

	if player and is_instance_valid(player):
		knockback = player.global_position.direction_to(global_position) * knockback_strength

	_flash()

	if current_health <= 0:
		die()


func _flash() -> void:
	var target: CanvasItem = sprite
	if target == null:
		target = get_node_or_null("AnimatedSprite2D") as CanvasItem
	if target == null:
		return
	_is_flashing = true
	var cur_a := target.modulate.a
	target.modulate = Color(1.0, 0.3, 0.3, cur_a)
	await get_tree().create_timer(0.08, false).timeout
	if is_instance_valid(self):
		_is_flashing = false
		_update_hazard_visual_tint()


func _spawn_death_fx() -> void:
	if is_instance_valid(SfxManager):
		SfxManager.play("enemy_death", -13.0, 0.92, 1.10, 85)
	var scene_root := get_tree().current_scene if get_tree() else null
	if scene_root:
		var vfx := EnemyDeathVFX.new()
		vfx.global_position = global_position
		if sprite and sprite.modulate != Color.WHITE:
			vfx.tint = sprite.modulate
		else:
			vfx.tint = Color(0.42, 0.94, 1.0, 1.0)
		scene_root.add_child(vfx)


func die() -> void:
	_spawn_death_fx()
	if is_instance_valid(GameState):
		if currency_reward > 0:
			GameState.add_currency(currency_reward)
		if GameState.has_method("on_enemy_killed"):
			GameState.on_enemy_killed()
	queue_free()
