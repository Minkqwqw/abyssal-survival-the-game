extends Node2D

const DAMAGE_NUMBER := preload("res://ui/damage_number/damage_number.gd")

@export var weapon_id: String = ""
@export var bullet_scene: PackedScene
@export var fire_rate: float = 0.5
@export var spread_degrees: float = 0.1

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D
@onready var anim_sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
@onready var muzzle: Marker2D = get_node_or_null("Muzzle") as Marker2D
@onready var shoot_sound: AudioStreamPlayer2D = get_node_or_null("ShootSound") as AudioStreamPlayer2D

var can_shoot: bool = true
var _active_stats: Dictionary = {}
var _base_scale: Vector2 = Vector2(0.5, 0.5)
var _base_pos: Vector2 = Vector2(24, 0)

# Ammo & Reload state (non-laser weapons)
var mag_size: int = 0
var max_total_ammo: int = -1
var current_ammo: int = 0
var reserve_ammo: int = -1
var reload_duration: float = 1.2
var is_reloading: bool = false
var reload_time_left: float = 0.0

# Laser Charge state (laser weapons)
var is_charging: bool = false
var charge_time: float = 0.0
var max_charge_time: float = 2.0
var _vfx_pulse: float = 0.0
var _was_laser_overheated: bool = false
var _charge_sfx_player: AudioStreamPlayer = null


class MuzzleFlashVFX extends Node2D:
	var tint: Color = Color(0.45, 0.95, 1.0, 1.0)
	var radius: float = 16.0
	var _elapsed: float = 0.0
	var _duration: float = 0.075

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
		var alpha := 1.0 - t
		var r := lerpf(radius, radius * 1.45, t)
		# Glow luar
		draw_circle(Vector2.ZERO, r * 1.15, Color(tint.r, tint.g, tint.b, 0.35 * alpha))
		# Bintang kilatan moncong ke arah tembakan (+X lokal)
		var star := PackedVector2Array([
			Vector2(r * 1.9, 0.0),
			Vector2(r * 0.45, r * 0.42),
			Vector2(0.0, r * 0.95),
			Vector2(-r * 0.35, r * 0.25),
			Vector2(-r * 0.35, -r * 0.25),
			Vector2(0.0, -r * 0.95),
			Vector2(r * 0.45, -r * 0.42),
		])
		draw_colored_polygon(star, Color(tint.r, tint.g, tint.b, 0.92 * alpha))
		draw_circle(Vector2(r * 0.2, 0.0), r * 0.45 * (1.0 - t * 0.4), Color(1.0, 1.0, 1.0, 0.96 * alpha))


class LaserBeamVFX extends Node2D:
	var start_pos: Vector2 = Vector2.ZERO
	var end_pos: Vector2 = Vector2.ZERO
	var beam_width: float = 10.0
	var tint: Color = Color(0.45, 1.0, 0.35, 1.0)
	var impact_points: Array[Vector2] = []
	var _elapsed: float = 0.0
	var _duration: float = 0.22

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
		var alpha := 1.0 - t
		var width_scale := lerpf(1.22, 0.30, t)
		var p0 := to_local(start_pos)
		var p1 := to_local(end_pos)

		# Outer glow
		draw_line(p0, p1, Color(tint.r, tint.g, tint.b, 0.30 * alpha), beam_width * 2.35 * width_scale, true)
		# Main beam
		draw_line(p0, p1, Color(tint.r, tint.g, tint.b, 0.95 * alpha), beam_width * width_scale, true)
		# Bright white-lime core
		draw_line(p0, p1, Color(1.0, 1.0, 1.0, 0.97 * alpha), maxf(3.0, beam_width * 0.45 * width_scale), true)

		# Boiling cavitation energy rings along the beam
		var beam_vec := p1 - p0
		var beam_len := beam_vec.length()
		if beam_len > 60.0:
			var dir_n := beam_vec / beam_len
			var perp := Vector2(-dir_n.y, dir_n.x)
			var ring_step := 105.0
			var d := 60.0
			while d < beam_len - 30.0:
				var center := p0 + dir_n * d
				var ring_r := beam_width * (1.2 + 0.5 * t)
				draw_line(center - perp * ring_r, center + perp * ring_r, Color(tint.r, tint.g, tint.b, 0.58 * alpha), maxf(2.5, beam_width * 0.14), true)
				draw_arc(center, ring_r * 0.85, 0.0, TAU, 18, Color(0.88, 1.0, 0.92, 0.46 * alpha), 2.2, true)
				d += ring_step

		# Muzzle flash & endpoint flare
		draw_circle(p0, beam_width * 0.9 * alpha, Color(tint.r, tint.g, tint.b, 0.78 * alpha))
		draw_circle(p0, beam_width * 0.48 * alpha, Color(1.0, 1.0, 1.0, 0.95 * alpha))
		draw_circle(p1, beam_width * 1.05 * alpha, Color(tint.r, tint.g, tint.b, 0.88 * alpha))
		draw_circle(p1, beam_width * 0.50 * alpha, Color(1.0, 1.0, 1.0, 0.95 * alpha))

		# Hit sparks on pierced enemies
		for pt in impact_points:
			var lp := to_local(pt)
			draw_circle(lp, beam_width * 1.15 * alpha, Color(tint.r, tint.g, tint.b, 0.70 * alpha))
			draw_circle(lp, beam_width * 0.55 * alpha, Color(1.0, 1.0, 1.0, 0.95 * alpha))


func _ready() -> void:
	_base_scale = scale
	_base_pos = position
	if anim_sprite and anim_sprite.sprite_frames:
		if anim_sprite.sprite_frames.has_animation(&"shoot"):
			anim_sprite.sprite_frames.set_animation_loop(&"shoot", false)
		if not anim_sprite.animation_finished.is_connected(_on_weapon_anim_finished):
			anim_sprite.animation_finished.connect(_on_weapon_anim_finished)
		if anim_sprite.sprite_frames.has_animation(&"idle"):
			anim_sprite.play(&"idle")
	if is_instance_valid(GameState):
		if GameState.has_signal("loadout_changed") and not GameState.loadout_changed.is_connected(_refresh_weapon_visuals):
			GameState.loadout_changed.connect(_refresh_weapon_visuals)
		if GameState.has_signal("ammo_changed") and not GameState.ammo_changed.is_connected(sync_ammo_from_state):
			GameState.ammo_changed.connect(sync_ammo_from_state)
	_refresh_weapon_visuals()
	var wid := _get_resolved_weapon_id()
	if is_instance_valid(GameState) and GameState.has_method("get_weapon_fire_cooldown"):
		var rem: float = float(GameState.get_weapon_fire_cooldown(wid))
		if rem > 0.0:
			can_shoot = false
			_resume_fire_cooldown(rem)


func _resume_fire_cooldown(rem: float) -> void:
	await get_tree().create_timer(rem, false).timeout
	if is_instance_valid(self):
		can_shoot = true


func _exit_tree() -> void:
	_stop_laser_charge_sfx()
	if is_charging and is_instance_valid(GameState):
		GameState.laser_is_charging = false


func _process(delta: float) -> void:
	_vfx_pulse += delta

	# Proses timer reload
	if is_reloading:
		reload_time_left -= delta
		if reload_time_left <= 0.0:
			is_reloading = false
			reload_time_left = 0.0
			if has_unlimited_reserve():
				current_ammo = mag_size
			else:
				var needed := maxi(0, mag_size - current_ammo)
				var loaded := mini(needed, maxi(0, reserve_ammo))
				current_ammo += loaded
				reserve_ammo = maxi(0, reserve_ammo - loaded)
			_sync_ammo_to_state()
			rotation = 0.0
			if is_instance_valid(SfxManager):
				SfxManager.play("reload_complete", -10.0, 0.96, 1.04)
		else:
			var prog := 1.0 - clampf(reload_time_left / maxf(0.05, reload_duration), 0.0, 1.0)
			rotation = -0.32 * sin(prog * PI)

	# Redraw efek visual charge / overheat laser di muzzle (termasuk 1x redraw bersih saat overheat selesai)
	if is_laser_weapon():
		var cur_overheated := is_instance_valid(GameState) and GameState.laser_overheated
		if is_charging or cur_overheated or _was_laser_overheated or _vfx_pulse < 0.5:
			queue_redraw()
		_was_laser_overheated = cur_overheated


func _draw() -> void:
	if not is_laser_weapon() or muzzle == null:
		return

	var mp := muzzle.position
	if is_charging:
		var ratio := get_charge_ratio()
		var pulse := 0.88 + 0.12 * sin(_vfx_pulse * (16.0 + ratio * 22.0))
		var r := lerpf(10.0, 42.0, ratio) * pulse
		var tint: Color = _active_stats.get("bullet_color", Color(0.45, 1.0, 0.35, 1.0))
		# Lingkaran fokus luar
		draw_arc(mp, r * 1.45, 0.0, TAU, 24, Color(tint.r, tint.g, tint.b, 0.55), 3.0, true)
		# Aura energi
		draw_circle(mp, r, Color(tint.r, tint.g, tint.b, 0.45 + 0.35 * ratio))
		# Inti terang putih-hijau
		draw_circle(mp, r * 0.52, Color(1.0, 1.0, 1.0, 0.95))
	elif is_instance_valid(GameState) and GameState.laser_overheated:
		# Indikator panas / uap merah-oranye saat overheat
		var blink := 0.45 + 0.55 * sin(_vfx_pulse * 10.0)
		draw_circle(mp, 16.0, Color(1.0, 0.25, 0.15, 0.45 * blink))
		draw_arc(mp, 24.0, 0.0, TAU, 16, Color(1.0, 0.45, 0.25, 0.65 * blink), 3.0, true)


func _on_weapon_anim_finished() -> void:
	if anim_sprite and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation(&"idle"):
		anim_sprite.play(&"idle")


func _get_resolved_weapon_id() -> String:
	if not weapon_id.is_empty():
		return weapon_id
	if is_instance_valid(GameState) and GameState.has_method("get_active_weapon_id"):
		return GameState.get_active_weapon_id()
	return "ink_carbine"


func _refresh_weapon_visuals() -> void:
	if is_queued_for_deletion():
		return
	if is_instance_valid(GameState) and not weapon_id.is_empty() and GameState.get_active_weapon_id() != weapon_id:
		return
	var wid := _get_resolved_weapon_id()
	var lvl := GameState.get_weapon_level(wid) if is_instance_valid(GameState) else 1
	_active_stats = WeaponCatalog.get_weapon_effective_stats(wid, maxi(1, lvl))

	if is_instance_valid(GameState) and GameState.has_method("get_effective_mag_size"):
		mag_size = GameState.get_effective_mag_size(wid)
		max_total_ammo = GameState.get_effective_max_ammo(wid)
	else:
		mag_size = int(_active_stats.get("mag_size", 0))
		max_total_ammo = int(_active_stats.get("max_ammo", -1))
	var reload_mult := GameState.get_reload_time_multiplier() if (is_instance_valid(GameState) and GameState.has_method("get_reload_time_multiplier")) else 1.0
	reload_duration = float(_active_stats.get("reload_time", 1.2)) * reload_mult
	max_charge_time = maxf(0.5, float(_active_stats.get("laser_max_charge_time", 2.0)))

	if mag_size > 0:
		if is_instance_valid(GameState) and GameState.has_method("get_weapon_ammo"):
			current_ammo = GameState.get_weapon_ammo(wid)
			reserve_ammo = GameState.get_weapon_reserve_ammo(wid)
		else:
			current_ammo = mag_size
			reserve_ammo = -1 if max_total_ammo < 0 else maxi(0, max_total_ammo - mag_size)
		var owner_p := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
		var in_combat := owner_p == null or (not ("can_shoot" in owner_p)) or bool(owner_p.get("can_shoot"))
		if in_combat and current_ammo <= 0 and not is_reloading and can_reload():
			start_reload()
	else:
		current_ammo = 0
		reserve_ammo = 0

	if sprite:
		sprite.modulate = Color.WHITE
	if anim_sprite:
		anim_sprite.modulate = Color.WHITE
	scale = _base_scale


func _sync_ammo_to_state() -> void:
	if mag_size <= 0 or not is_instance_valid(GameState):
		return
	var wid := _get_resolved_weapon_id()
	GameState.set_weapon_ammo(wid, current_ammo)
	if not has_unlimited_reserve():
		GameState.set_weapon_reserve_ammo(wid, reserve_ammo)


func has_unlimited_reserve() -> bool:
	return max_total_ammo < 0


func is_out_of_ammo() -> bool:
	if is_laser_weapon() or mag_size <= 0:
		return false
	return current_ammo <= 0 and (not has_unlimited_reserve()) and reserve_ammo <= 0


func can_reload() -> bool:
	if is_laser_weapon() or mag_size <= 0:
		return false
	if is_reloading or current_ammo >= mag_size:
		return false
	if not has_unlimited_reserve() and reserve_ammo <= 0:
		return false
	return true


func is_laser_weapon() -> bool:
	return bool(_active_stats.get("is_laser", false))


func get_charge_ratio() -> float:
	if not is_charging:
		return 0.0
	return clampf(charge_time / maxf(0.1, max_charge_time), 0.0, 1.0)


func get_move_speed_multiplier() -> float:
	if is_laser_weapon() and is_charging:
		var base_mult := float(_active_stats.get("laser_charge_move_speed_mult", 0.55))
		var gyro_bonus := GameState.get_laser_charge_move_bonus() if (is_instance_valid(GameState) and GameState.has_method("get_laser_charge_move_bonus")) else 0.0
		return clampf(base_mult + gyro_bonus, 0.15, 0.85)
	return 1.0


func _start_laser_charge_sfx() -> void:
	if not is_instance_valid(SfxManager) or not SfxManager.has_method("get_stream"):
		return
	var stream: AudioStream = SfxManager.get_stream("laser_charge")
	if stream == null:
		return
	if _charge_sfx_player == null:
		_charge_sfx_player = AudioStreamPlayer.new()
		_charge_sfx_player.name = "LaserChargeSFX"
		_charge_sfx_player.bus = &"SFX"
		_charge_sfx_player.volume_db = -10.5
		add_child(_charge_sfx_player)
	_charge_sfx_player.stream = stream
	_charge_sfx_player.pitch_scale = 1.0
	_charge_sfx_player.play()


func _stop_laser_charge_sfx() -> void:
	if _charge_sfx_player != null and is_instance_valid(_charge_sfx_player) and _charge_sfx_player.playing:
		_charge_sfx_player.stop()


func cancel_charge() -> void:
	_stop_laser_charge_sfx()
	if is_charging:
		is_charging = false
		charge_time = 0.0
		if is_instance_valid(GameState):
			GameState.laser_is_charging = false
		position = _base_pos
		queue_redraw()


func start_reload() -> void:
	if not can_reload():
		return
	is_reloading = true
	reload_time_left = reload_duration
	if is_instance_valid(SfxManager):
		# Suara reload khusus per kategori senjata (fallback ke "reload" umum)
		var reload_key := "reload_" + String(_active_stats.get("category", "pistol"))
		if SfxManager.get_stream(reload_key) == null:
			reload_key = "reload"
		SfxManager.play(reload_key, -9.0, 0.97, 1.03)


func refill_ammo() -> void:
	is_reloading = false
	reload_time_left = 0.0
	rotation = 0.0
	cancel_charge()
	if mag_size > 0:
		current_ammo = mag_size
		reserve_ammo = -1 if has_unlimited_reserve() else maxi(0, max_total_ammo - mag_size)
		_sync_ammo_to_state()


func sync_ammo_from_state() -> void:
	is_reloading = false
	reload_time_left = 0.0
	rotation = 0.0
	cancel_charge()
	var wid := _get_resolved_weapon_id()
	if is_instance_valid(GameState) and GameState.has_method("get_effective_mag_size"):
		mag_size = GameState.get_effective_mag_size(wid)
		max_total_ammo = GameState.get_effective_max_ammo(wid)
	if mag_size > 0:
		if is_instance_valid(GameState) and GameState.has_method("get_weapon_ammo"):
			current_ammo = GameState.get_weapon_ammo(wid)
			reserve_ammo = GameState.get_weapon_reserve_ammo(wid)
		else:
			current_ammo = mag_size
			reserve_ammo = -1 if has_unlimited_reserve() else maxi(0, max_total_ammo - mag_size)


func update_trigger(is_held: bool, delta: float) -> void:
	if _active_stats.is_empty():
		_refresh_weapon_visuals()

	if is_laser_weapon():
		_update_laser_trigger(is_held, delta)
	else:
		if is_held:
			shoot()


func _update_laser_trigger(is_held: bool, delta: float) -> void:
	var overheated := is_instance_valid(GameState) and GameState.laser_overheated
	if overheated:
		cancel_charge()
		return

	if is_held and can_shoot:
		if not is_charging:
			is_charging = true
			charge_time = 0.0
			if is_instance_valid(GameState):
				GameState.laser_is_charging = true
			_start_laser_charge_sfx()

		charge_time = minf(charge_time + delta, max_charge_time)
		var ratio := get_charge_ratio()

		# Getaran halus saat charge makin penuh
		var shake := 1.2 + ratio * 3.0
		position = _base_pos + Vector2(randf_range(-shake, shake), randf_range(-shake, shake))

		# Tambah panas terus menerus selama dipakai/charge
		var heat_rate := float(_active_stats.get("laser_heat_per_second", 16.0))
		var overheat_cd := float(_active_stats.get("laser_overheat_cooldown", 5.5))
		var triggered_overheat := false
		if is_instance_valid(GameState):
			triggered_overheat = GameState.add_laser_heat(heat_rate * delta, overheat_cd)

		queue_redraw()

		# Jika panas mencapai 100% saat sedang menahan charge, langsung tembakkan lalu masuk overheat!
		if triggered_overheat:
			_release_charged_laser(false)
	elif is_charging:
		_release_charged_laser(true)


func _release_charged_laser(add_shot_heat: bool) -> void:
	var ratio := get_charge_ratio()
	_stop_laser_charge_sfx()
	is_charging = false
	charge_time = 0.0
	position = _base_pos
	if is_instance_valid(GameState):
		GameState.laser_is_charging = false
	queue_redraw()

	if not can_shoot:
		return
	can_shoot = false

	if add_shot_heat and is_instance_valid(GameState):
		var max_heat_mult := float(_active_stats.get("laser_shot_heat_mult", 1.35))
		var shot_heat := float(_active_stats.get("laser_shot_heat", 22.0)) * lerpf(0.65, max_heat_mult, ratio)
		var overheat_cd := float(_active_stats.get("laser_overheat_cooldown", 5.5))
		GameState.add_laser_heat(shot_heat, overheat_cd)

	_fire_laser_beam(ratio)

	var effective_rate: float = maxf(0.12, float(_active_stats.get("fire_rate", fire_rate)))
	if is_instance_valid(GameState) and GameState.has_method("set_weapon_fire_cooldown"):
		GameState.set_weapon_fire_cooldown(_get_resolved_weapon_id(), effective_rate)

	if not is_inside_tree():
		return

	await get_tree().create_timer(effective_rate, false).timeout
	if is_instance_valid(self):
		can_shoot = true


func shoot() -> void:
	if not can_shoot or is_reloading:
		return

	if _active_stats.is_empty():
		_refresh_weapon_visuals()

	if is_laser_weapon():
		return

	if bullet_scene == null:
		return

	if mag_size > 0 and current_ammo <= 0:
		if can_reload():
			start_reload()
		elif is_instance_valid(SfxManager):
			SfxManager.play("empty_click", -12.0, 0.95, 1.05, 220)
		return

	can_shoot = false

	# Cooldown menembak murni sesuai fire_rate dasar senjata (tidak dipengaruhi item/upgrade)
	var effective_rate: float = maxf(0.07, float(_active_stats.get("fire_rate", fire_rate)))
	if is_instance_valid(GameState) and GameState.has_method("set_weapon_fire_cooldown"):
		GameState.set_weapon_fire_cooldown(_get_resolved_weapon_id(), effective_rate)

	# Kurangi peluru magasin sebelum tembakan agar supply refill saat stage clear tidak tertimpa
	if mag_size > 0:
		current_ammo = maxi(0, current_ammo - 1)
		_sync_ammo_to_state()

	var burst_count: int = maxi(1, int(_active_stats.get("burst_count", 1)))
	var burst_delay: float = float(_active_stats.get("burst_delay", 0.06))

	for b in range(burst_count):
		if not is_instance_valid(self) or not is_inside_tree():
			return
		_fire_volley()
		if b < burst_count - 1 and burst_delay > 0.0:
			await get_tree().create_timer(burst_delay, false).timeout

	if not is_instance_valid(self) or not is_inside_tree():
		return

	# Otomatis reload saat peluru magasin habis (jika masih ada cadangan)
	if mag_size > 0 and current_ammo <= 0 and can_reload():
		start_reload()

	if burst_count > 1 and is_instance_valid(GameState) and GameState.has_method("set_weapon_fire_cooldown"):
		GameState.set_weapon_fire_cooldown(_get_resolved_weapon_id(), effective_rate)

	await get_tree().create_timer(effective_rate, false).timeout
	if is_instance_valid(self):
		can_shoot = true


func _fire_laser_beam(charge_ratio: float = 0.0) -> void:
	var scene_root := get_tree().current_scene
	if scene_root == null or muzzle == null:
		return

	var visual_start := muzzle.global_position
	var pivot := get_parent() as Node2D
	var ray_origin := pivot.global_position if (pivot and is_instance_valid(pivot)) else visual_start
	var dir := Vector2.RIGHT.rotated(muzzle.global_rotation).normalized()
	var max_range := maxf(200.0, float(_active_stats.get("laser_range", 1040.0)))
	var min_w := maxf(6.0, float(_active_stats.get("beam_width", 10.0)))
	var max_w := maxf(min_w, float(_active_stats.get("laser_max_beam_width", 44.0)))
	var beam_width := lerpf(min_w, max_w, charge_ratio)

	var bonus_pierce := GameState.get_bonus_pierce() if (is_instance_valid(GameState) and GameState.has_method("get_bonus_pierce")) else 0
	var base_pierce := int(_active_stats.get("pierce", 2)) + bonus_pierce
	var pierce_limit := maxi(1, base_pierce + 1 + roundi(charge_ratio * 4.0))
	var beam_color: Color = _active_stats.get("bullet_color", Color(0.45, 1.0, 0.35, 1.0))

	var min_mult := float(_active_stats.get("laser_min_damage_mult", 1.0))
	var max_mult := float(_active_stats.get("laser_max_damage_mult", 3.6))
	var dmg_mult := lerpf(min_mult, max_mult, charge_ratio)
	var base_dmg := maxi(1, roundi(float(_active_stats.get("damage", 35)) * dmg_mult))
	if is_instance_valid(GameState) and GameState.has_method("apply_damage_upgrade"):
		base_dmg = GameState.apply_damage_upgrade(base_dmg)

	# Raycast dari pangkal badan/pivot ke ujung jangkauan agar tidak tembus dinding & akurat di jarak tempel
	var end_pos := visual_start + dir * max_range
	var space := get_world_2d().direct_space_state
	if space:
		var wall_query := PhysicsRayQueryParameters2D.create(ray_origin, end_pos, 1)
		var wall_hit := space.intersect_ray(wall_query)
		if not wall_hit.is_empty():
			end_pos = wall_hit["position"] as Vector2

	var beam_len := maxf(0.0, (end_pos - ray_origin).dot(dir))

	# Cari musuh di sepanjang garis laser mulai dari tubuh player (point-blank) hingga ujung laser
	var candidates: Array[Dictionary] = []
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(enemy) or not (enemy is Node2D):
			continue
		if ("_is_dying" in enemy and bool(enemy.get("_is_dying"))) or ("_is_dead" in enemy and bool(enemy.get("_is_dead"))):
			continue
		if "current_health" in enemy and int(enemy.get("current_health")) <= 0:
			continue

		var enemy_node := enemy as Node2D
		var hit_info := _get_enemy_hit_circle(enemy_node)
		var enemy_center: Vector2 = hit_info["center"]
		var enemy_radius: float = float(hit_info["radius"])

		var rel := enemy_center - ray_origin
		var proj := rel.dot(dir)
		var min_proj := -maxf(28.0, enemy_radius * 0.70)
		if proj < min_proj or proj > beam_len + enemy_radius:
			continue

		var closest_pt := ray_origin + dir * clampf(proj, 0.0, beam_len)
		var perp_dist := enemy_center.distance_to(closest_pt)
		var hit_radius := (beam_width * 0.65) + enemy_radius + 14.0
		if perp_dist <= hit_radius:
			candidates.append({
				"node": enemy_node,
				"dist": proj,
				"hit_pt": closest_pt,
			})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["dist"]) < float(b["dist"])
	)

	if is_instance_valid(AchievementManager):
		AchievementManager.on_weapon_fired(_get_resolved_weapon_id())

	var impact_pts: Array[Vector2] = []
	var hits_done := 0
	var kills_done := 0
	for item in candidates:
		if hits_done >= pierce_limit:
			break
		var enemy_node := item["node"] as Node2D
		if not is_instance_valid(enemy_node) or not enemy_node.has_method("take_damage"):
			continue
		var hit_pt := item["hit_pt"] as Vector2
		var hit_dmg := base_dmg
		var hit_style := "heavy" if charge_ratio >= 0.6 else "normal"
		if is_instance_valid(GameState) and GameState.has_method("roll_crit_damage"):
			var crit_res: Dictionary = GameState.roll_crit_damage(base_dmg)
			hit_dmg = int(crit_res.get("damage", base_dmg))
			if bool(crit_res.get("is_crit", false)):
				hit_style = "crit"
		var was_alive := not (("_is_dying" in enemy_node and bool(enemy_node.get("_is_dying"))) or ("_is_dead" in enemy_node and bool(enemy_node.get("_is_dead"))))
		_apply_laser_damage(enemy_node, hit_dmg, hit_style)
		if was_alive:
			var now_dead := (not is_instance_valid(enemy_node)) or ("_is_dying" in enemy_node and bool(enemy_node.get("_is_dying"))) or ("_is_dead" in enemy_node and bool(enemy_node.get("_is_dead"))) or ("current_health" in enemy_node and int(enemy_node.get("current_health")) <= 0)
			if now_dead:
				kills_done += 1
		impact_pts.append(hit_pt)
		hits_done += 1
		if hits_done >= pierce_limit:
			end_pos = hit_pt
			break

	if charge_ratio >= 0.92 and kills_done >= 3 and is_instance_valid(AchievementManager):
		AchievementManager.on_full_charge_laser_kills(kills_done)

	# Jika tembakan berakhir sangat dekat (point-blank / menempel dinding), mulai sinar dari pivot agar visual tetap menghadap depan
	var vfx_start := visual_start
	if (end_pos - visual_start).dot(dir) < 12.0:
		vfx_start = ray_origin

	# Spawn visual sinar laser (durasi sedikit lebih lama saat full charge)
	var vfx := LaserBeamVFX.new()
	vfx.start_pos = vfx_start
	vfx.end_pos = end_pos
	vfx.beam_width = beam_width
	vfx.tint = beam_color
	vfx.impact_points = impact_pts
	vfx._duration = lerpf(0.18, 0.34, charge_ratio)
	vfx.z_index = 14
	scene_root.add_child(vfx)

	if is_instance_valid(GameState) and GameState.has_method("shake_camera"):
		GameState.shake_camera(lerpf(3.0, 12.5, charge_ratio), lerpf(0.12, 0.30, charge_ratio))

	# Bedakan SFX tembakan laser biasa (tap/charge ringan) vs laser charged (BFG blast)
	var laser_pitch := lerpf(1.04, 0.90, charge_ratio)
	if shoot_sound != null and is_instance_valid(SfxManager) and SfxManager.has_method("get_stream"):
		if charge_ratio >= 0.35:
			var charged_stream: AudioStream = SfxManager.get_stream("laser_charged")
			if charged_stream != null:
				shoot_sound.stream = charged_stream
			shoot_sound.volume_db = lerpf(-11.0, -6.5, (charge_ratio - 0.35) / 0.65)
			laser_pitch = lerpf(1.04, 0.90, (charge_ratio - 0.35) / 0.65)
		else:
			var normal_stream: AudioStream = SfxManager.get_stream("laser_normal")
			if normal_stream != null:
				shoot_sound.stream = normal_stream
			shoot_sound.volume_db = -12.0
			laser_pitch = randf_range(0.96, 1.06)

	_play_recoil_and_sfx(laser_pitch, false)


func _get_enemy_hit_circle(enemy: Node2D) -> Dictionary:
	var center := enemy.global_position
	var radius := 28.0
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
		"radius": clampf(radius, 22.0, 95.0),
	}


func _apply_laser_damage(body: Node2D, base_dmg: int, text_style: String = "normal") -> void:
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
		SfxManager.play("enemy_hit", -14.0, 0.92, 1.10, 55)
	body.take_damage(base_dmg)


func _fire_volley() -> void:
	var pellets: int = maxi(1, int(_active_stats.get("pellets", 1)))
	var spread_mult := GameState.get_spread_multiplier() if (is_instance_valid(GameState) and GameState.has_method("get_spread_multiplier")) else 1.0
	var spread_deg: float = float(_active_stats.get("spread_deg", spread_degrees)) * spread_mult
	var bonus_pierce := GameState.get_bonus_pierce() if (is_instance_valid(GameState) and GameState.has_method("get_bonus_pierce")) else 0
	var base_dmg: int = int(_active_stats.get("damage", 1))

	var scene_root := get_tree().current_scene
	if scene_root == null or muzzle == null:
		return

	var shooter := get_tree().get_first_node_in_group("player") as Node2D
	var origin_pos := shooter.global_position if (shooter and is_instance_valid(shooter)) else muzzle.global_position

	var bullet_cfg := {
		"damage": base_dmg,
		"speed": float(_active_stats.get("bullet_speed", 850.0)),
		"lifetime": float(_active_stats.get("lifetime", 2.0)),
		"pierce": int(_active_stats.get("pierce", 0)) + bonus_pierce,
		"splash_radius": float(_active_stats.get("splash_radius", 0.0)),
		"color": _active_stats.get("bullet_color", Color.WHITE),
		"scale": float(_active_stats.get("bullet_scale", 0.5)),
		"close_range": float(_active_stats.get("close_range", 0.0)),
		"close_damage_mult": float(_active_stats.get("close_damage_mult", 1.0)),
		"falloff_start": float(_active_stats.get("falloff_start", 0.0)),
		"falloff_end": float(_active_stats.get("falloff_end", 0.0)),
		"min_damage_mult": float(_active_stats.get("min_damage_mult", 1.0)),
		"spawn_origin": origin_pos,
	}

	var pivot := get_parent() as Node2D
	var pivot_pos := pivot.global_position if (pivot and is_instance_valid(pivot)) else global_position
	var spawn_pos := muzzle.global_position
	var muzzle_vec := spawn_pos - pivot_pos
	var muzzle_dist := muzzle_vec.length()
	if muzzle_dist > 1.0:
		var dir := muzzle_vec / muzzle_dist
		var space := get_world_2d().direct_space_state
		if space:
			var wall_query := PhysicsRayQueryParameters2D.create(pivot_pos, spawn_pos, 1)
			var wall_hit := space.intersect_ray(wall_query)
			if not wall_hit.is_empty():
				var hit_pos := wall_hit["position"] as Vector2
				spawn_pos = hit_pos - dir * 6.0
			else:
				var enemy_query := PhysicsRayQueryParameters2D.create(pivot_pos, spawn_pos, 4)
				enemy_query.hit_from_inside = true
				var enemy_hit := space.intersect_ray(enemy_query)
				if not enemy_hit.is_empty():
					spawn_pos = pivot_pos + dir * minf(10.0, muzzle_dist)

	for i in range(pellets):
		var bullet := bullet_scene.instantiate()
		if bullet.has_method("configure"):
			bullet.configure(bullet_cfg)

		var angle_offset_deg := 0.0
		if pellets > 1:
			var t := float(i) / float(pellets - 1) - 0.5
			angle_offset_deg = t * spread_deg + randf_range(-2.5, 2.5)
		else:
			angle_offset_deg = randf_range(-spread_deg, spread_deg)

		scene_root.add_child(bullet)
		bullet.global_position = spawn_pos
		bullet.global_rotation = muzzle.global_rotation + deg_to_rad(angle_offset_deg)

	if is_instance_valid(AchievementManager):
		AchievementManager.on_weapon_fired(_get_resolved_weapon_id())

	_play_recoil_and_sfx()


func _play_recoil_and_sfx(pitch_override: float = -1.0, spawn_muzzle_flash: bool = true) -> void:
	if anim_sprite and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation(&"shoot"):
		anim_sprite.stop()
		anim_sprite.play(&"shoot")

	var cat := String(_active_stats.get("category", "pistol"))

	# Muzzle flash VFX pada ujung moncong senjata
	if spawn_muzzle_flash and muzzle != null:
		var scene_root := get_tree().current_scene
		if scene_root:
			var flash := MuzzleFlashVFX.new()
			flash.tint = _active_stats.get("bullet_color", Color(0.45, 0.95, 1.0, 1.0))
			match cat:
				"bazooka":
					flash.radius = 24.0
				"shotgun", "sniper":
					flash.radius = 19.0
				"smg":
					flash.radius = 12.0
				_:
					flash.radius = 14.0
			flash.z_index = 13
			scene_root.add_child(flash)
			flash.global_position = muzzle.global_position
			flash.global_rotation = muzzle.global_rotation

	# Screen shake ringan sesuai bobot senjata
	if is_instance_valid(GameState) and GameState.has_method("shake_camera"):
		match cat:
			"bazooka":
				GameState.shake_camera(5.6, 0.16)
			"sniper":
				GameState.shake_camera(4.6, 0.14)
			"shotgun":
				GameState.shake_camera(3.6, 0.11)
			"smg":
				GameState.shake_camera(1.1, 0.05)
			"pistol":
				GameState.shake_camera(1.4, 0.06)

	# Recoil halus pada senjata
	var recoil_px := 10.0 if cat in ["bazooka", "shotgun", "sniper"] else 6.0
	position = _base_pos - Vector2(recoil_px, 0.0)
	var recoil_tween := create_tween()
	recoil_tween.tween_property(self, "position", _base_pos, 0.09)

	# Memainkan sound efek tembakan unik per kategori dengan variasi pitch natural
	if shoot_sound and shoot_sound.stream:
		if pitch_override > 0.0:
			shoot_sound.pitch_scale = pitch_override
		else:
			shoot_sound.pitch_scale = randf_range(0.94, 1.06)
		shoot_sound.play()


func get_hud_status() -> Dictionary:
	if is_laser_weapon():
		var ratio := get_charge_ratio()
		var min_mult := float(_active_stats.get("laser_min_damage_mult", 1.0))
		var max_mult := float(_active_stats.get("laser_max_damage_mult", 3.6))
		return {
			"mode": "laser",
			"is_charging": is_charging,
			"charge_time": charge_time,
			"max_charge_time": max_charge_time,
			"charge_ratio": ratio,
			"damage_mult": lerpf(min_mult, max_mult, ratio),
			"heat": GameState.laser_heat if is_instance_valid(GameState) else 0.0,
			"overheated": GameState.laser_overheated if is_instance_valid(GameState) else false,
			"overheat_left": GameState.laser_overheat_timer if is_instance_valid(GameState) else 0.0,
			"overheat_duration": GameState.laser_overheat_duration if is_instance_valid(GameState) else 5.5,
		}
	return {
		"mode": "ammo",
		"ammo": current_ammo,
		"mag_size": mag_size,
		"reserve_ammo": reserve_ammo,
		"max_ammo": max_total_ammo,
		"unlimited_reserve": has_unlimited_reserve(),
		"out_of_ammo": is_out_of_ammo(),
		"is_reloading": is_reloading,
		"reload_left": reload_time_left,
		"reload_duration": reload_duration,
	}
