class_name FloorDarkness
extends Node2D

# ============================================================
# FLOOR 3 - ABYSSAL DARKNESS CONTROLLER
# ============================================================
# Mengatur kegelapan global lantai 3, radius penglihatan player,
# modulasi warna canvas, dan penyesuaian atmosfer pertempuran.
# ============================================================

static var active_instance: FloorDarkness = null

@export var ambient_darkness: Color = Color(0.04, 0.05, 0.09, 1.0)
@export var boss_defeat_ambient: Color = Color(0.16, 0.13, 0.25, 1.0)
@export var stage_clear_ambient: Color = Color(0.24, 0.19, 0.35, 1.0)
@export var boss_clear_ambient: Color = Color(0.38, 0.31, 0.52, 1.0)
@export var player_light_energy: float = 1.15
@export var normal_vision_radius: float = 250.0 # Radius penglihatan normal (rekomendasi: 250px)
@export var abyss_vision_radius: float = 165.0  # Radius penglihatan fase 3 (rekomendasi: 150-175px)
@export var enemy_detection_range_darkness: float = 220.0

var current_vision_radius: float = 250.0
var _player_light: PointLight2D = null
var _canvas_modulate: CanvasModulate = null
var _light_texture: GradientTexture2D = null
var _time: float = 0.0
var _base_light_scale: float = 1.953 # 250px / 128px
var _vision_tween: Tween = null
var _relief_tween: Tween = null
var _motes_vfx: Node2D = null


class BioluminescentMotesVFX extends Node2D:
	var _motes: Array[Dictionary] = []
	var _elapsed: float = 0.0
	var _redraw_accum: float = 0.0

	func _ready() -> void:
		z_index = 22
		var mat := CanvasItemMaterial.new()
		mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material = mat
		for i in range(36):
			_motes.append({
				"pos": Vector2(randf_range(-1080.0, 1080.0), randf_range(-680.0, 680.0)),
				"vy": randf_range(-24.0, -9.0),
				"vx": randf_range(-9.0, 9.0),
				"r": randf_range(2.2, 5.2),
				"phase": randf_range(0.0, TAU),
				"col": Color(0.78, 0.56, 1.0, 1.0) if (i % 3 != 0) else Color(0.45, 0.92, 1.0, 1.0),
			})

	func _process(delta: float) -> void:
		_elapsed += delta
		for m in _motes:
			var p: Vector2 = m["pos"]
			p.x += (float(m["vx"]) + sin(_elapsed * 1.15 + float(m["phase"])) * 8.0) * delta
			p.y += float(m["vy"]) * delta
			if p.y < -700.0:
				p.y = 700.0
				p.x = randf_range(-1080.0, 1080.0)
			if p.x < -1120.0:
				p.x = 1120.0
			elif p.x > 1120.0:
				p.x = -1120.0
			m["pos"] = p
		_redraw_accum += delta
		if _redraw_accum >= 0.033:
			_redraw_accum = 0.0
			queue_redraw()

	func _draw() -> void:
		for m in _motes:
			var p: Vector2 = m["pos"]
			var r: float = float(m["r"])
			var col: Color = m["col"]
			var pulse := 0.45 + 0.55 * sin(_elapsed * 2.1 + float(m["phase"]))
			draw_circle(p, r * 2.5, Color(col.r, col.g, col.b, 0.11 * pulse))
			draw_circle(p, r, Color(col.r, col.g, col.b, 0.42 * pulse))
			draw_circle(p, r * 0.45, Color(0.96, 0.92, 1.0, 0.80 * pulse))


class BioluminescentWaveVFX extends Node2D:
	var wave_color: Color = Color(0.76, 0.50, 1.0, 1.0)
	var max_radius: float = 920.0
	var duration: float = 2.1
	var _elapsed: float = 0.0

	func _ready() -> void:
		z_index = 24
		var mat := CanvasItemMaterial.new()
		mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material = mat

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_elapsed / duration, 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - t, 3.0)
		var fade := sin(t * PI) * (1.0 - t * 0.35)
		var r1 := lerpf(28.0, max_radius, ease_out)
		var r2 := lerpf(16.0, max_radius * 0.72, ease_out)
		draw_arc(Vector2.ZERO, r1, 0.0, TAU, 64, Color(wave_color.r, wave_color.g, wave_color.b, 0.48 * fade), lerpf(7.0, 2.0, t), true)
		draw_arc(Vector2.ZERO, r2, 0.0, TAU, 56, Color(0.92, 0.84, 1.0, 0.28 * fade), lerpf(3.5, 1.2, t), true)
		draw_circle(Vector2.ZERO, r2 * 0.45, Color(wave_color.r, wave_color.g, wave_color.b, 0.07 * fade))


static func get_player_vision_radius() -> float:
	if active_instance and is_instance_valid(active_instance):
		return active_instance.current_vision_radius
	var bonus := GameState.get_vision_radius_bonus() if (is_instance_valid(GameState) and GameState.has_method("get_vision_radius_bonus")) else 0.0
	return 250.0 + bonus


## Radius area yang benar-benar tersorot terang oleh lampu player (bukan tepi gradient gelap 80-100%)
static func get_player_light_reveal_radius() -> float:
	return get_player_vision_radius() * 0.78


static func set_abyss_vision_active(active: bool, duration: float = 1.5) -> void:
	if active_instance and is_instance_valid(active_instance):
		var target_r: float = active_instance._get_effective_abyss_radius() if active else active_instance._get_effective_normal_radius()
		active_instance.set_vision_radius(target_r, duration)


static func trigger_boss_defeat_relief_global(focus_pos: Vector2 = Vector2.ZERO) -> void:
	if active_instance and is_instance_valid(active_instance):
		active_instance.trigger_boss_defeat_relief(focus_pos)


static func trigger_stage_clear_relief_global(is_boss_stage: bool = false, exit_pos: Vector2 = Vector2.ZERO) -> void:
	if active_instance and is_instance_valid(active_instance):
		active_instance.trigger_stage_clear_relief(is_boss_stage, exit_pos)


func _get_vision_bonus() -> float:
	if is_instance_valid(GameState) and GameState.has_method("get_vision_radius_bonus"):
		return GameState.get_vision_radius_bonus()
	return 0.0


func _get_effective_normal_radius() -> float:
	return normal_vision_radius + _get_vision_bonus()


func _get_effective_abyss_radius() -> float:
	return abyss_vision_radius + _get_vision_bonus() * 0.75


func _ready() -> void:
	active_instance = self
	var eff_radius := _get_effective_normal_radius()
	current_vision_radius = eff_radius
	_base_light_scale = eff_radius / 128.0
	if is_instance_valid(GameState) and GameState.has_method("is_gear_equipped"):
		if GameState.is_gear_equipped("deep_lantern"):
			player_light_energy += 0.14
	z_index = 50

	# Buat modulasi kegelapan global
	_canvas_modulate = CanvasModulate.new()
	_canvas_modulate.name = "AbyssalDarknessModulate"
	_canvas_modulate.color = ambient_darkness
	add_child(_canvas_modulate)

	# Generate tekstur cahaya bulat halus (radial gradient)
	_light_texture = _generate_radial_light_texture()

	# Pasang cahaya pada player
	call_deferred("_setup_player_light")

	# Pantau musuh yang muncul di Floor 3
	get_tree().node_added.connect(_on_node_added)
	_setup_existing_enemies()


func _exit_tree() -> void:
	if active_instance == self:
		active_instance = null
	if is_inside_tree() and get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	if _player_light and is_instance_valid(_player_light):
		_player_light.queue_free()


func _process(delta: float) -> void:
	_time += delta
	if _player_light and is_instance_valid(_player_light):
		# Efek breathing lembut senter/lentera bawah air
		_player_light.energy = player_light_energy + sin(_time * 3.5) * 0.04


func _generate_radial_light_texture() -> GradientTexture2D:
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)

	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 0.85, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(0.85, 0.95, 1.0, 0.85),
		Color(0.4, 0.7, 0.9, 0.35),
		Color(0.0, 0.0, 0.0, 0.0)
	])
	tex.gradient = grad
	return tex


func _setup_player_light() -> void:
	var player: Node2D = get_tree().get_first_node_in_group("player")
	if player == null or not is_instance_valid(player):
		return

	if player.has_node("AbyssalPlayerLight"):
		_player_light = player.get_node("AbyssalPlayerLight") as PointLight2D
		return

	_player_light = PointLight2D.new()
	_player_light.name = "AbyssalPlayerLight"
	_player_light.texture = _light_texture
	_player_light.scale = Vector2(_base_light_scale, _base_light_scale)
	_player_light.energy = player_light_energy
	_player_light.color = Color(0.92, 0.96, 1.0, 1.0)
	_player_light.shadow_enabled = false
	player.add_child(_player_light)
	_player_light.position = Vector2.ZERO


## Mengubah radius penglihatan (misal untuk Fase 3 Boss The Abyss)
func set_vision_radius(target_radius: float, duration: float = 1.5) -> void:
	var target_scale_val := target_radius / 128.0
	if _vision_tween and _vision_tween.is_running():
		_vision_tween.kill()
	_vision_tween = create_tween()
	_vision_tween.set_parallel(true)
	_vision_tween.tween_property(self, "current_vision_radius", target_radius, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if _player_light and is_instance_valid(_player_light):
		_vision_tween.tween_property(_player_light, "scale", Vector2(target_scale_val, target_scale_val), duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Tahap 1 Relief Sinematik: Saat Boss Lantai 3 kalah (sebelum ambil BossDropItem)
func trigger_boss_defeat_relief(focus_pos: Vector2 = Vector2.ZERO) -> void:
	_transition_ambient(boss_defeat_ambient, 1.8)
	set_vision_radius(_get_effective_normal_radius() + 75.0, 1.8)
	_spawn_bioluminescent_wave(focus_pos, Color(0.76, 0.48, 1.0, 1.0), 680.0, 1.85)


## Tahap 2 Relief Sinematik: Saat Exit Portal terbuka (Amethyst Cavern Awakening)
func trigger_stage_clear_relief(is_boss_stage: bool = false, exit_pos: Vector2 = Vector2.ZERO) -> void:
	var target_ambient := boss_clear_ambient if is_boss_stage else stage_clear_ambient
	var duration := 2.6 if is_boss_stage else 2.0
	var extra_vision := 145.0 if is_boss_stage else 85.0

	_transition_ambient(target_ambient, duration)
	set_vision_radius(_get_effective_normal_radius() + extra_vision, duration)

	if is_boss_stage:
		_ensure_motes_vfx(2.4)
		_spawn_bioluminescent_wave(exit_pos, Color(0.84, 0.62, 1.0, 1.0), 1180.0, 2.4)
		if _player_light and is_instance_valid(_player_light):
			var warm_tw := create_tween()
			warm_tw.set_parallel(true)
			warm_tw.tween_property(self, "player_light_energy", player_light_energy + 0.16, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			warm_tw.tween_property(_player_light, "color", Color(0.95, 0.90, 1.0, 1.0), 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		_spawn_bioluminescent_wave(exit_pos, Color(0.72, 0.48, 1.0, 1.0), 760.0, 1.8)


func _transition_ambient(target_color: Color, duration: float) -> void:
	if _canvas_modulate == null or not is_instance_valid(_canvas_modulate):
		return
	if _relief_tween and _relief_tween.is_running():
		_relief_tween.kill()
	_relief_tween = create_tween()
	_relief_tween.tween_property(_canvas_modulate, "color", target_color, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _ensure_motes_vfx(fade_in_duration: float) -> void:
	if _motes_vfx and is_instance_valid(_motes_vfx):
		return
	_motes_vfx = BioluminescentMotesVFX.new()
	_motes_vfx.name = "BioluminescentMotesVFX"
	_motes_vfx.modulate.a = 0.0
	add_child(_motes_vfx)
	var tw := create_tween()
	tw.tween_property(_motes_vfx, "modulate:a", 1.0, fade_in_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _spawn_bioluminescent_wave(world_pos: Vector2, wave_col: Color, radius: float, duration: float) -> void:
	var wave := BioluminescentWaveVFX.new()
	wave.global_position = world_pos
	wave.wave_color = wave_col
	wave.max_radius = radius
	wave.duration = duration
	add_child(wave)


func _setup_existing_enemies() -> void:
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not enemy.is_in_group("boss"):
			_apply_darkness_to_enemy(enemy)
	for boss in get_tree().get_nodes_in_group("boss"):
		_apply_darkness_to_boss(boss)


func _on_node_added(node: Node) -> void:
	# Group ditambahkan di _ready node, jadi cek ditunda sampai frame berikutnya
	call_deferred("_check_added_node", node)


func _check_added_node(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if node.is_in_group("boss"):
		_apply_darkness_to_boss(node)
	elif node.is_in_group("enemy"):
		_apply_darkness_to_enemy(node)


func _apply_darkness_to_enemy(enemy: Node) -> void:
	if not is_instance_valid(enemy):
		return

	# Jika musuh adalah Anglerfish khusus yang sudah memiliki lenteranya sendiri, abaikan penambahan generic light
	if "is_anglerfish" in enemy and enemy.is_anglerfish:
		return
	if enemy.has_node("LureLight") or enemy.has_node("BossBiolight"):
		return

	# Kurangi jarak deteksi musuh biasa di kegelapan
	if "detection_range" in enemy:
		enemy.detection_range = minf(enemy.detection_range, enemy_detection_range_darkness)

	# Blue Jellyfish tidak memancarkan cahaya di tempat gelap
	var script_path := String(enemy.get_script().resource_path) if enemy.get_script() != null else ""
	var lower_name := enemy.name.to_lower()
	var is_blue_jelly := lower_name.contains("jellyfishblue") or lower_name.contains("jelly_blue") or script_path.contains("jellyfish_blue")
	if is_blue_jelly:
		var old_light := enemy.get_node_or_null("AnglerBiolight")
		if old_light:
			old_light.queue_free()
		return

	# Beri pendar bioluminescent yang sangat redup agar kroco tetap terselimuti zona gelap sampai masuk cahaya player
	if not enemy.has_node("AnglerBiolight"):
		var is_jelly := lower_name.contains("jelly") or script_path.contains("jellyfish")
		var light: PointLight2D = PointLight2D.new()
		light.name = "AnglerBiolight"
		light.texture = _light_texture
		light.scale = Vector2(0.24, 0.24) if is_jelly else Vector2(0.18, 0.18)
		light.energy = 0.22 if is_jelly else 0.15
		light.color = Color(0.24, 0.68, 0.62, 1.0) if is_jelly else Color(0.18, 0.45, 0.44, 1.0)
		enemy.add_child(light)
		light.position = Vector2(0, -12)


func _apply_darkness_to_boss(boss: Node) -> void:
	if not is_instance_valid(boss):
		return
	if "is_anglerfish" in boss and boss.is_anglerfish:
		return
	if boss.has_node("BossBiolight") or boss.has_node("LureLight"):
		return

	var light: PointLight2D = PointLight2D.new()
	light.name = "BossBiolight"
	light.texture = _light_texture
	light.scale = Vector2(1.8, 1.8)
	light.energy = 1.2
	light.color = Color(0.75, 0.45, 1.0, 1.0)
	boss.add_child(light)
	light.position = Vector2.ZERO
