extends Area2D

const DAMAGE_NUMBER := preload("res://ui/damage_number/damage_number.gd")

@export_group("Bullet Settings")
@export var speed: float = 800.0
@export var lifetime: float = 2.0
@export var damage: int = 1
@export var pierce_remaining: int = 0
@export var splash_radius: float = 0.0
@export var bullet_tint: Color = Color.WHITE
@export var apply_catalog_tint: bool = true
@export var use_scene_scale: bool = false
@export var explosion_vfx_scene: PackedScene
@export var skip_hit_anim_on_explosion: bool = false

@export_group("Animation")
@export var fly_animation: StringName = &"ink"
@export var hit_animation: StringName = &"hit"

var bullet_sprite: AnimatedSprite2D
var _configured_externally: bool = false
var _hit_bodies: Array[int] = []
var _hit_rids: Array[RID] = []
var _is_hit: bool = false
var _is_destroyed: bool = false

# Distance-based damage scaling (Pistol, SMG, Shotgun)
var _close_range: float = 0.0
var _close_damage_mult: float = 1.0
var _falloff_start: float = 0.0
var _falloff_end: float = 0.0
var _min_damage_mult: float = 1.0
var _spawn_origin: Vector2 = Vector2.ZERO
var _has_spawn_origin: bool = false


class SplashWaveVFX extends Node2D:
	var max_radius: float = 100.0
	var tint: Color = Color(0.4, 1.0, 0.7, 1.0)
	var _elapsed: float = 0.0
	var _duration: float = 0.28

	func _ready() -> void:
		var mat := CanvasItemMaterial.new()
		mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material = mat

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= _duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_elapsed / _duration, 0.0, 1.0)
		var r := lerpf(16.0, max_radius, 1.0 - pow(1.0 - t, 2.0))
		var alpha := (1.0 - t)
		draw_circle(Vector2.ZERO, r, Color(tint.r, tint.g, tint.b, 0.24 * alpha))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 36, Color(tint.r, tint.g, tint.b, 0.92 * alpha), 4.0 * (1.0 - t * 0.5), true)
		draw_arc(Vector2.ZERO, r * 0.65, 0.0, TAU, 28, Color(1.0, 1.0, 1.0, 0.65 * alpha), 2.0, true)


func configure(cfg: Dictionary) -> void:
	_configured_externally = true
	damage = int(cfg.get("damage", damage))
	speed = float(cfg.get("speed", speed))
	lifetime = float(cfg.get("lifetime", lifetime))
	pierce_remaining = int(cfg.get("pierce", 0))
	splash_radius = float(cfg.get("splash_radius", 0.0))
	if splash_radius > 0.0:
		pierce_remaining = 0
	bullet_tint = cfg.get("color", Color.WHITE)
	_close_range = float(cfg.get("close_range", 0.0))
	_close_damage_mult = float(cfg.get("close_damage_mult", 1.0))
	_falloff_start = float(cfg.get("falloff_start", 0.0))
	_falloff_end = float(cfg.get("falloff_end", 0.0))
	_min_damage_mult = float(cfg.get("min_damage_mult", 1.0))
	if cfg.has("spawn_origin"):
		_spawn_origin = cfg["spawn_origin"] as Vector2
		_has_spawn_origin = true
	if not use_scene_scale:
		var sc := float(cfg.get("scale", 0.5))
		scale = Vector2(sc, sc)


func _ready() -> void:
	# Terapkan upgrade damage (%) & kecepatan peluru dari GameState.
	if is_instance_valid(GameState):
		if GameState.has_method("apply_damage_upgrade"):
			damage = GameState.apply_damage_upgrade(damage)
		if GameState.has_method("get_bullet_speed_bonus"):
			speed += GameState.get_bullet_speed_bonus()

	if splash_radius > 0.0:
		pierce_remaining = 0

	if not _has_spawn_origin:
		_spawn_origin = global_position
		_has_spawn_origin = true

	# Cari AnimatedSprite2D.
	bullet_sprite = _find_animated_sprite()

	if bullet_sprite == null:
		push_warning("Bullet: AnimatedSprite2D tidak ditemukan!")
		return

	if apply_catalog_tint:
		bullet_sprite.modulate = bullet_tint
	else:
		bullet_sprite.modulate = Color.WHITE

	# Animasi hit tidak boleh looping.
	var frames := bullet_sprite.sprite_frames
	if frames and frames.has_animation(hit_animation):
		frames.set_animation_loop(hit_animation, false)

	# Jalankan animasi peluru.
	_play(fly_animation)

	# Hubungkan signal tabrakan.
	body_entered.connect(_on_body_entered)

	# Hapus peluru jika melewati lifetime.
	get_tree().create_timer(lifetime, false).timeout.connect(_on_lifetime_timeout)


func _physics_process(delta: float) -> void:
	if _is_hit or _is_destroyed:
		return

	var next_pos := global_position + Vector2.RIGHT.rotated(global_rotation) * speed * delta

	if speed > 900.0:
		var space := get_world_2d().direct_space_state
		if space:
			var seg_start := global_position
			var exclude_rids: Array[RID] = _hit_rids.duplicate()
			exclude_rids.append(get_rid())
			for _step in range(8):
				if seg_start.distance_squared_to(next_pos) < 0.25:
					break
				var query := PhysicsRayQueryParameters2D.create(seg_start, next_pos, 5)
				query.exclude = exclude_rids
				var hit := space.intersect_ray(query)
				if hit.is_empty():
					break
				var hit_rid: RID = hit.get("rid", RID())
				if hit_rid.is_valid() and not exclude_rids.has(hit_rid):
					exclude_rids.append(hit_rid)
				var collider: Object = hit.get("collider")
				if collider is Node2D:
					var col_node := collider as Node2D
					if col_node.is_in_group("enemy") and hit_rid.is_valid() and not _hit_rids.has(hit_rid):
						_hit_rids.append(hit_rid)
					global_position = hit["position"] as Vector2
					_on_body_entered(col_node)
					if _is_hit or _is_destroyed:
						return
					seg_start = hit["position"] as Vector2
				else:
					break

	# Gerakkan peluru berdasarkan arah rotasinya.
	global_position = next_pos


# =========================================================
# COLLISION
# =========================================================

func _on_body_entered(body: Node2D) -> void:
	if _is_hit or _is_destroyed:
		return

	# Jangan mengenai player sendiri.
	if body.is_in_group("player"):
		return

	# Hanya proses tabrakan dengan enemy.
	if body.is_in_group("enemy"):
		var bid := body.get_instance_id()
		if _hit_bodies.has(bid):
			return
		_hit_bodies.append(bid)

		var final_dmg := _compute_distance_damage(body.global_position)
		var direct_style := "heavy" if (final_dmg >= 70 or splash_radius > 0.0) else "normal"
		if is_instance_valid(GameState) and GameState.has_method("roll_crit_damage"):
			var crit_res: Dictionary = GameState.roll_crit_damage(final_dmg)
			final_dmg = int(crit_res.get("damage", final_dmg))
			if bool(crit_res.get("is_crit", false)):
				direct_style = "crit"
		_apply_damage_to_body(body, final_dmg, direct_style)

		if splash_radius > 0.0:
			_trigger_splash_explosion(body)

		if pierce_remaining > 0:
			pierce_remaining -= 1
			return

		_is_hit = true
		if skip_hit_anim_on_explosion and explosion_vfx_scene != null:
			_destroy()
		else:
			_play_hit()
		return

	# Jika mengenai dinding/objek lain dan punya splash, ledakkan dulu.
	if splash_radius > 0.0:
		_trigger_splash_explosion(null)

	_destroy()


func _compute_distance_damage(target_pos: Vector2) -> int:
	if _close_damage_mult == 1.0 and _min_damage_mult == 1.0:
		return damage
	var dist := _spawn_origin.distance_to(target_pos)
	var mult := 1.0
	if _close_range > 0.0 and _close_damage_mult > 1.0 and dist < _falloff_start:
		if dist <= _close_range:
			mult = _close_damage_mult
		elif _falloff_start > _close_range:
			var close_t := clampf((dist - _close_range) / (_falloff_start - _close_range), 0.0, 1.0)
			mult = lerpf(_close_damage_mult, 1.0, close_t)
	elif _falloff_start > 0.0 and _falloff_end > _falloff_start and _min_damage_mult < 1.0 and dist > _falloff_start:
		var far_t := clampf((dist - _falloff_start) / (_falloff_end - _falloff_start), 0.0, 1.0)
		mult = lerpf(1.0, _min_damage_mult, far_t)
	return maxi(1, roundi(float(damage) * mult))


func _apply_damage_to_body(body: Node2D, base_dmg: int, text_style: String = "normal") -> void:
	if body == null or not is_instance_valid(body) or not body.has_method("take_damage"):
		return
	var is_phase_transitioning := "_is_phase_transitioning" in body and bool(body.get("_is_phase_transitioning"))
	if is_phase_transitioning:
		return
	var is_immune := "_is_invulnerable" in body and bool(body.get("_is_invulnerable"))
	if not is_immune and body.has_method("is_in_player_vision") and not bool(body.call("is_in_player_vision")):
		is_immune = true
	if is_immune:
		DAMAGE_NUMBER.spawn_immune(body)
		if is_instance_valid(SfxManager):
			SfxManager.play("boss_immune", -11.0, 0.94, 1.08, 120)
		body.take_damage(base_dmg)
		return

	DAMAGE_NUMBER.spawn_damage(body, base_dmg, text_style)
	if is_instance_valid(SfxManager):
		SfxManager.play("enemy_hit", -14.0, 0.90, 1.12, 55)
	body.take_damage(base_dmg)


func _trigger_splash_explosion(direct_body: Node2D) -> void:
	if is_instance_valid(SfxManager):
		SfxManager.play("bazooka_explosion", -5.0, 0.95, 1.05, 60)
	if is_instance_valid(GameState) and GameState.has_method("shake_camera"):
		GameState.shake_camera(11.5, 0.28)
	var scene_root := get_tree().current_scene
	if scene_root:
		if explosion_vfx_scene != null:
			var exp_vfx := explosion_vfx_scene.instantiate()
			scene_root.add_child(exp_vfx)
			if exp_vfx is Node2D:
				(exp_vfx as Node2D).global_position = global_position
				var radius_ratio := clampf(splash_radius / 145.0, 0.85, 2.2)
				(exp_vfx as Node2D).scale *= radius_ratio
		else:
			var vfx := SplashWaveVFX.new()
			vfx.max_radius = splash_radius
			vfx.tint = bullet_tint
			vfx.z_index = 12
			scene_root.add_child(vfx)
			vfx.global_position = global_position

	var splash_dmg := maxi(1, roundi(float(damage) * 0.75))
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(enemy) or not (enemy is Node2D):
			continue
		if enemy == direct_body:
			continue
		if ("_is_dying" in enemy and bool(enemy.get("_is_dying"))) or ("_is_dead" in enemy and bool(enemy.get("_is_dead"))):
			continue
		if "current_health" in enemy and int(enemy.get("current_health")) <= 0:
			continue
		var enemy_node := enemy as Node2D
		var hit_info := _get_enemy_hit_circle(enemy_node)
		var enemy_center: Vector2 = hit_info["center"]
		var enemy_radius: float = float(hit_info["radius"])
		if enemy_center.distance_to(global_position) <= splash_radius + enemy_radius:
			var final_splash_dmg := splash_dmg
			var splash_style := "splash"
			if is_instance_valid(GameState) and GameState.has_method("roll_crit_damage"):
				var crit_res: Dictionary = GameState.roll_crit_damage(splash_dmg)
				final_splash_dmg = int(crit_res.get("damage", splash_dmg))
				if bool(crit_res.get("is_crit", false)):
					splash_style = "crit"
			_apply_damage_to_body(enemy_node, final_splash_dmg, splash_style)


func _get_enemy_hit_circle(enemy: Node2D) -> Dictionary:
	var center := enemy.global_position
	var radius := 0.0
	var col := enemy.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col != null and col.shape != null:
		center = col.global_position
		var gscale := col.global_scale.abs()
		var s := maxf(gscale.x, gscale.y)
		if col.shape is CircleShape2D:
			radius = (col.shape as CircleShape2D).radius * s
		elif col.shape is CapsuleShape2D:
			var cap := col.shape as CapsuleShape2D
			radius = maxf(cap.radius, cap.height * 0.42) * s
		elif col.shape is RectangleShape2D:
			var rect := col.shape as RectangleShape2D
			radius = maxf(rect.size.x, rect.size.y) * 0.45 * s
	return {
		"center": center,
		"radius": clampf(radius, 0.0, 95.0),
	}


# =========================================================
# HIT ANIMATION
# =========================================================

func _play_hit() -> void:
	if not _has_anim(hit_animation):
		_destroy()
		return

	# Hentikan collision agar tidak mengenai objek lain.
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)

	# Jalankan animasi hit.
	bullet_sprite.play(hit_animation)

	# Tunggu animasi selesai.
	await bullet_sprite.animation_finished

	if not is_instance_valid(self):
		return

	_destroy()


# =========================================================
# LIFETIME
# =========================================================

func _on_lifetime_timeout() -> void:
	if not is_instance_valid(self) or _is_destroyed:
		return

	# Jika sedang memainkan animasi hit, jangan ganggu.
	if _is_hit:
		return

	_destroy()


# =========================================================
# DESTROY
# =========================================================

func _destroy() -> void:
	if _is_destroyed:
		return

	_is_destroyed = true
	queue_free()


# =========================================================
# ANIMATION HELPERS
# =========================================================

func _play(anim_name: StringName) -> void:
	if not _has_anim(anim_name):
		push_warning("Bullet: Animasi tidak ditemukan: " + str(anim_name))
		return

	bullet_sprite.play(anim_name)


func _has_anim(anim_name: StringName) -> bool:
	return (
		bullet_sprite != null
		and bullet_sprite.sprite_frames != null
		and bullet_sprite.sprite_frames.has_animation(anim_name)
	)


func _find_animated_sprite() -> AnimatedSprite2D:
	for child in get_children():
		if child is AnimatedSprite2D:
			return child

	return null
