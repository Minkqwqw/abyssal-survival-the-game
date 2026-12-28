class_name BaseStage
extends Node2D

signal arena_entered

const VIEWBOX_LEFT: int = -1486
const VIEWBOX_RIGHT: int = 1486
const VIEWBOX_TOP: int = -829
const VIEWBOX_BOTTOM: int = 829

@export_range(1, 5) var level_id_override: int = 0
@export_range(1, 3) var stage_id: int = 1
@export var stage_title: String = "Level 1 - Stage 1: Flooded Specimen Lab"
@export var background_color: Color = Color(0.03, 0.07, 0.06, 1.0)
@export var arena_floor_color: Color = Color(0.07, 0.15, 0.13, 1.0)
@export var border_color: Color = Color(0.25, 0.78, 0.48, 1.0)
@export var map_texture: Texture2D
@export var map_shader_material: Material
@export var boss_scene: PackedScene
@export var boss_spawn_point: Marker2D

@export_group("Trigger Line")
@export var trigger_line_y: float = 0.0
@export var show_trigger_line_visual: bool = true

@export_group("Background Music")
@export var floor_1_bgm: AudioStream
@export var floor_2_bgm: AudioStream
@export var floor_3_bgm: AudioStream
@export var floor_4_bgm: AudioStream
@export var floor_5_bgm: AudioStream

@export_group("Boss Background Music")
@export var boss_1_bgm: AudioStream
@export var boss_2_bgm: AudioStream
@export var boss_3_bgm: AudioStream
@export var boss_4_bgm: AudioStream
@export var boss_5_bgm: AudioStream

@export_group("Background Music Settings")
@export var bgm_volume_db: float = -15.0

@export_group("UI Menus")
@export var pause_menu_scene: PackedScene = preload("res://ui/pause_menu/pause_menu.tscn")
@export var options_menu_scene: PackedScene = preload("res://ui/options_menu/options_menu.tscn")
@export var death_screen_scene: PackedScene = preload("res://ui/death_screen/death_screen.tscn")
@export var level_win_popup_scene: PackedScene = preload("res://ui/win_popup/level_win_popup.tscn")

@onready var stage_bgm: AudioStreamPlayer = get_node_or_null("StageBGM") as AudioStreamPlayer
@onready var background: ColorRect = get_node_or_null("Background")
@onready var arena_floor: ColorRect = get_node_or_null("ArenaFloor")
@onready var map_sprite: Sprite2D = get_node_or_null("MapEnvironment/MapSprite")
@onready var shader_overlay: ColorRect = get_node_or_null("MapEnvironment/FloorShaderOverlay")
@onready var custom_props: Node2D = get_node_or_null("MapEnvironment/CustomAssetsContainer")
@onready var bounds_outline: Line2D = get_node_or_null("MapBounds/BoundsOutline")
@onready var spawn_point: Marker2D = get_node_or_null("SpawnPoint")
@onready var exit_portal: Area2D = get_node_or_null("ExitPortal")
@onready var player: CharacterBody2D = get_node_or_null("Player")
@onready var stage_hud: CanvasLayer = get_node_or_null("StageHUD")
@onready var stage_label: Label = get_node_or_null("StageHUD/StageTitleLabel")
@onready var health_label: Label = get_node_or_null("StageHUD/HealthLabel")
@onready var objective_label: Label = get_node_or_null("StageHUD/ObjectiveLabel")
@onready var options_btn: TextureButton = get_node_or_null("StageHUD/OptionsButton")
@onready var lobby_btn: TextureButton = get_node_or_null("StageHUD/LobbyButton")
@onready var menu_btn: TextureButton = get_node_or_null("StageHUD/MenuButton")

const STAGE_CLEAR_UI_PATH: String = "res://ui/stage_clear/stage_clear.tscn"
const BOSS_1_PATH: String = "res://bosses/crab_boss/crab_boss.tscn"
const BOSS_2_PATH: String = "res://bosses/jellyfish_boss/jellyfish_boss.tscn"
const BOSS_3_PATH: String = "res://bosses/anglerfish_boss/anglerfish_boss.tscn"
const BOSS_4_PATH: String = "res://bosses/walking_shark_boss/walking_shark_boss.tscn"
const BOSS_5_PATH: String = "res://bosses/boss_5/boss_5.tscn"

var boss_spawned: bool = false
var player_dead: bool = false
var combat_active: bool = false
var _trigger_neck_x: float = 96.0
var _trigger_line_node: Line2D = null
var _active_pause_menu: Node = null
var _pre_unlock_max_level: int = -1
var _active_options_menu: Node = null
var _active_win_popup: Node = null
var _local_elapsed_seconds: float = 0.0
var _last_displayed_second: int = -1


class StageAtmosphereVFX extends Node2D:
	var theme_color: Color = Color(0.35, 0.92, 1.0, 1.0)
	var accent_color: Color = Color(0.65, 1.0, 0.95, 1.0)
	var half_w: float = 1320.0
	var half_h: float = 720.0
	var _particles: Array[Dictionary] = []
	var _elapsed: float = 0.0
	var _redraw_accum: float = 0.0

	func _ready() -> void:
		z_index = 4
		for i in range(28):
			_particles.append({
				"pos": Vector2(randf_range(-half_w, half_w), randf_range(-half_h, half_h)),
				"vy": randf_range(-28.0, -11.0),
				"vx": randf_range(-8.0, 8.0),
				"r": randf_range(2.2, 6.2),
				"phase": randf_range(0.0, TAU),
				"is_bubble": (i % 2 == 0),
			})

	func _process(delta: float) -> void:
		_elapsed += delta
		for p in _particles:
			var pos: Vector2 = p["pos"]
			pos.x += (float(p["vx"]) + sin(_elapsed * 1.4 + float(p["phase"])) * 7.0) * delta
			pos.y += float(p["vy"]) * delta
			if pos.y < -half_h:
				pos.y = half_h
				pos.x = randf_range(-half_w, half_w)
			if pos.x < -half_w:
				pos.x = half_w
			elif pos.x > half_w:
				pos.x = -half_w
			p["pos"] = pos
		_redraw_accum += delta
		if _redraw_accum >= 0.04:
			_redraw_accum = 0.0
			queue_redraw()

	func _draw() -> void:
		for p in _particles:
			var pos: Vector2 = p["pos"]
			var r: float = float(p["r"])
			var pulse := 0.55 + 0.45 * sin(_elapsed * 2.2 + float(p["phase"]))
			if bool(p["is_bubble"]):
				draw_circle(pos, r, Color(theme_color.r, theme_color.g, theme_color.b, 0.14 * pulse))
				draw_arc(pos, r, 0.0, TAU, 12, Color(accent_color.r, accent_color.g, accent_color.b, 0.34 * pulse), 1.2, false)
			else:
				draw_circle(pos, r * 1.45, Color(theme_color.r, theme_color.g, theme_color.b, 0.10 * pulse))
				draw_circle(pos, r * 0.65, Color(accent_color.r, accent_color.g, accent_color.b, 0.38 * pulse))


class SupplyRefillVFX extends Node2D:
	var _elapsed: float = 0.0
	var _duration: float = 0.72

	func _ready() -> void:
		z_index = 25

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
		var r1 := lerpf(18.0, 118.0, ease_out)
		var r2 := lerpf(10.0, 82.0, ease_out)
		draw_circle(Vector2.ZERO, r2, Color(0.28, 1.0, 0.72, 0.16 * alpha))
		draw_arc(Vector2.ZERO, r1, 0.0, TAU, 40, Color(0.35, 1.0, 0.75, 0.92 * alpha), 4.0 * (1.0 - t * 0.5), true)
		draw_arc(Vector2.ZERO, r2, 0.0, TAU, 32, Color(0.42, 0.94, 1.0, 0.85 * alpha), 2.8 * (1.0 - t * 0.4), true)


func _ready() -> void:
	if is_instance_valid(StageManager):
		StageManager.current_stage_id = stage_id
		if level_id_override >= 1 and level_id_override <= StageManager.TOTAL_LEVELS:
			StageManager.current_level_id = level_id_override

	var active_level: int = level_id_override if level_id_override > 0 else (StageManager.current_level_id if is_instance_valid(StageManager) else 1)

	# Atur BGM berdasarkan level
	_setup_stage_bgm(active_level)

	var floor_res: Resource = StageManager.get_floor_data(active_level) if is_instance_valid(StageManager) else null
	if floor_res:
		background_color = floor_res.get("background_color")
		arena_floor_color = floor_res.get("arena_floor_color")
		border_color = floor_res.get("border_color")

	# Load map texture sesuai (Level, Stage) jika belum di-assign secara eksplisit
	if map_texture == null:
		var auto_tex_path := "res://stages/floors/floor_%d/floor_%d_stage_%d_map.jpg" % [active_level, active_level, stage_id]
		if ResourceLoader.exists(auto_tex_path):
			map_texture = load(auto_tex_path)

	if map_sprite and map_texture:
		map_sprite.texture = map_texture
		map_sprite.visible = true
		if arena_floor:
			arena_floor.visible = false
	if map_sprite and map_shader_material:
		map_sprite.material = map_shader_material
	if shader_overlay and map_shader_material:
		shader_overlay.material = map_shader_material

	# ATURAN KETAT: BOS HANYA MUNCUL PADA STAGE 3 (Stage 1 & Stage 2 bebas bos)
	if stage_id == StageManager.TOTAL_STAGES:
		if boss_scene == null:
			if active_level == 1 and ResourceLoader.exists(BOSS_1_PATH):
				boss_scene = load(BOSS_1_PATH)
			elif active_level == 2 and ResourceLoader.exists(BOSS_2_PATH):
				boss_scene = load(BOSS_2_PATH)
			elif active_level == 3 and ResourceLoader.exists(BOSS_3_PATH):
				boss_scene = load(BOSS_3_PATH)
			elif active_level == 4 and ResourceLoader.exists(BOSS_4_PATH):
				boss_scene = load(BOSS_4_PATH)
			elif active_level == 5 and ResourceLoader.exists(BOSS_5_PATH):
				boss_scene = load(BOSS_5_PATH)
	else:
		boss_scene = null

	if background:
		background.color = background_color
	if arena_floor:
		arena_floor.color = arena_floor_color
	if bounds_outline:
		bounds_outline.default_color = border_color

	if exit_portal:
		exit_portal.portal_mode = exit_portal.PortalMode.STAGE_EXIT
		exit_portal.target_stage_id = stage_id
		if exit_portal.has_method("apply_level_theme"):
			exit_portal.apply_level_theme(active_level, stage_id >= StageManager.TOTAL_STAGES)
		if exit_portal.has_method("set_exit_unlocked"):
			exit_portal.set_exit_unlocked(false)
		else:
			exit_portal._update_visuals()

	_set_objective_text("", "default")

	if player:
		if spawn_point:
			player.global_position = spawn_point.global_position

	_configure_player_camera()

	# Restore HP dari stage sebelumnya
	if is_instance_valid(GameState):
		if GameState.player_current_health > 0:
			player.health = clampi(
				GameState.player_current_health,
				1,
				player.max_health
			)
		else:
			GameState.player_current_health = player.health
		# Reset panas laser antar-stage; peluru senjata TIDAK di-reset / ditambah otomatis
		if GameState.has_method("reset_laser_state"):
			GameState.reset_laser_state()

	if player and player.has_method("sync_speed_from_state"):
		player.sync_speed_from_state()

	if player and player.has_method("sync_equipped_weapon_ammo"):
		player.sync_equipped_weapon_ammo()

	if not player.health_changed.is_connected(_on_player_health_changed):
		player.health_changed.connect(_on_player_health_changed)

	if not player.died.is_connected(_on_player_died):
		player.died.connect(_on_player_died)

	if options_btn:
		options_btn.pressed.connect(_on_options_pressed)
	if lobby_btn:
		lobby_btn.pressed.connect(_on_lobby_pressed)
	if menu_btn:
		menu_btn.pressed.connect(_on_menu_pressed)

	if is_instance_valid(GameState):
		if not GameState.difficulty_changed.is_connected(_on_difficulty_changed):
			GameState.difficulty_changed.connect(_on_difficulty_changed)
		if not GameState.currency_changed.is_connected(_on_currency_changed):
			GameState.currency_changed.connect(_on_currency_changed)
		if not GameState.god_mode_changed.is_connected(_on_god_mode_changed):
			GameState.god_mode_changed.connect(_on_god_mode_changed)

	# Sinkronisasi HP, Pearls, Depth & Timer
	_on_player_health_changed(player.health)
	_on_currency_changed(GameState.currency if is_instance_valid(GameState) else 0)
	_update_depth_timer_hud(true)

	_update_stage_header(active_level)

	var spawner := get_node_or_null("EnemySpawner")
	if _is_boss_only_stage():
		if spawner:
			if arena_entered.is_connected(Callable(spawner, "_on_arena_entered")):
				arena_entered.disconnect(Callable(spawner, "_on_arena_entered"))
			spawner.set_process(false)
		_update_enemy_counter_hud(0, 0, false)
		_set_objective_text("Masuk arena Boss", "alert")
	elif spawner:
		# Jika spawner menggunakan enemy_scene_list (sistem baru), skip scaling lama
		var uses_new_system: bool = "enemy_scene_list" in spawner and not spawner.enemy_scene_list.is_empty()
		if not uses_new_system:
			if active_level > 1 and "enemy_count" in spawner:
				spawner.enemy_count += (active_level - 1) * 3
			if active_level > 1 and "max_enemies" in spawner:
				spawner.max_enemies += (active_level - 1) * 3
		if spawner.has_signal("enemy_count_changed") and not spawner.enemy_count_changed.is_connected(_on_enemy_count_changed):
			spawner.enemy_count_changed.connect(_on_enemy_count_changed)
		spawner.stage_cleared.connect(_on_waves_cleared)
		var init_total: int = spawner.get_total_enemies() if spawner.has_method("get_total_enemies") else 0
		if init_total > 0:
			_update_enemy_counter_hud(init_total, init_total, true)
			_set_objective_text("Masuk arena", "default")
		else:
			_update_enemy_counter_hud(0, 0, false)
	else:
		_update_enemy_counter_hud(0, 0, false)
		_on_waves_cleared()

	_setup_stage_atmosphere(active_level)
	_setup_trigger_line()
	if combat_active and _is_boss_only_stage() and not boss_spawned:
		_spawn_boss()


func _setup_stage_atmosphere(active_level: int) -> void:
	var atmo := StageAtmosphereVFX.new()
	atmo.name = "StageAtmosphereVFX"
	match active_level:
		1:
			atmo.theme_color = Color(0.28, 0.90, 0.96, 1.0)
			atmo.accent_color = Color(0.75, 1.0, 0.98, 1.0)
		2:
			atmo.theme_color = Color(1.0, 0.38, 0.32, 1.0)
			atmo.accent_color = Color(1.0, 0.80, 0.58, 1.0)
		3:
			atmo.theme_color = Color(0.72, 0.40, 1.0, 1.0)
			atmo.accent_color = Color(0.92, 0.78, 1.0, 1.0)
		4:
			atmo.theme_color = Color(0.36, 0.98, 0.42, 1.0)
			atmo.accent_color = Color(0.86, 1.0, 0.58, 1.0)
		5:
			atmo.theme_color = Color(1.0, 0.28, 0.56, 1.0)
			atmo.accent_color = Color(1.0, 0.74, 0.32, 1.0)
	add_child(atmo)


func _process(delta: float) -> void:
	if player_dead:
		return
	if is_instance_valid(StageManager):
		StageManager.run_elapsed_seconds += delta
	else:
		_local_elapsed_seconds += delta
	_update_depth_timer_hud(false)


func _physics_process(_delta: float) -> void:
	if not combat_active and player and is_instance_valid(player):
		if player.global_position.y <= trigger_line_y:
			start_combat()


func _unhandled_input(event: InputEvent) -> void:
	if player_dead:
		return
	if event.is_action_pressed("ui_cancel"):
		if _active_win_popup and is_instance_valid(_active_win_popup):
			return
		if _active_options_menu and is_instance_valid(_active_options_menu):
			return
		if _active_pause_menu and is_instance_valid(_active_pause_menu):
			return
		_open_pause_menu()
		get_viewport().set_input_as_handled()


func _get_active_level() -> int:
	if level_id_override > 0:
		return level_id_override
	return StageManager.current_level_id if is_instance_valid(StageManager) else 1


func _update_stage_header(active_level: int = -1) -> void:
	var lvl := active_level if active_level > 0 else _get_active_level()
	var god_tag := "  •  God Mode" if (is_instance_valid(GameState) and GameState.god_mode) else ""
	var header_text := "Level %d • Stage %d/%d%s" % [lvl, stage_id, StageManager.TOTAL_STAGES, god_tag]
	if stage_hud and stage_hud.has_method("set_stage_info"):
		stage_hud.set_stage_info(header_text)
	elif stage_label:
		stage_label.text = header_text


func _update_depth_timer_hud(force: bool = false) -> void:
	if stage_hud == null or not stage_hud.has_method("set_depth_timer"):
		return
	var elapsed: float = StageManager.run_elapsed_seconds if is_instance_valid(StageManager) else _local_elapsed_seconds
	var whole_sec := int(floorf(elapsed))
	if not force and whole_sec == _last_displayed_second:
		return
	_last_displayed_second = whole_sec
	var lvl := _get_active_level()
	var depth := StageManager.get_level_depth(lvl) if is_instance_valid(StageManager) else 200
	stage_hud.set_depth_timer(elapsed, depth)


func _set_objective_text(text: String, state: String = "default") -> void:
	if stage_hud and stage_hud.has_method("set_objective"):
		stage_hud.set_objective(text, state)
	elif objective_label:
		objective_label.text = text
		objective_label.visible = not text.strip_edges().is_empty()
		match state:
			"alert":
				objective_label.modulate = Color(1.0, 0.55, 0.45)
			"selected":
				objective_label.modulate = Color(0.55, 1.0, 0.8)
			_:
				objective_label.modulate = Color.WHITE


func _on_difficulty_changed(_new_diff: int) -> void:
	_update_stage_header()


func _on_god_mode_changed(_enabled: bool) -> void:
	_update_stage_header()


func _on_currency_changed(new_currency: int) -> void:
	if stage_hud and stage_hud.has_method("set_pearls"):
		stage_hud.set_pearls(new_currency)
	if player:
		_on_player_health_changed(player.health)


func _on_menu_pressed() -> void:
	_open_pause_menu()


func _open_pause_menu() -> void:
	if _active_pause_menu and is_instance_valid(_active_pause_menu):
		return
	if _active_options_menu and is_instance_valid(_active_options_menu):
		_active_options_menu.queue_free()
		_active_options_menu = null
	if pause_menu_scene:
		_active_pause_menu = pause_menu_scene.instantiate()
		add_child(_active_pause_menu)


func _on_options_pressed() -> void:
	if _active_options_menu and is_instance_valid(_active_options_menu):
		return
	if options_menu_scene:
		get_tree().paused = true
		_active_options_menu = options_menu_scene.instantiate()
		_active_options_menu.menu_closed.connect(func():
			if not (_active_pause_menu and is_instance_valid(_active_pause_menu)):
				get_tree().paused = false
		)
		add_child(_active_options_menu)


func _on_lobby_pressed() -> void:
	get_tree().paused = false
	if is_instance_valid(StageManager):
		StageManager.return_to_lobby()
	else:
		get_tree().change_scene_to_file("res://hub/hub.tscn")


func is_player_in_safe_zone() -> bool:
	if combat_active or player == null or not is_instance_valid(player):
		return false
	return player.global_position.y > trigger_line_y


func _is_boss_only_stage() -> bool:
	return stage_id == StageManager.TOTAL_STAGES and boss_scene != null


func start_combat() -> void:
	if combat_active:
		return
	combat_active = true
	arena_entered.emit()

	if _is_boss_only_stage():
		_spawn_boss()
	else:
		if is_instance_valid(SfxManager):
			SfxManager.play("combat_start", -10.0, 0.98, 1.03, 300)
		var spawner := get_node_or_null("EnemySpawner")
		if spawner and spawner.has_method("get_remaining_enemies") and spawner.has_method("get_total_enemies"):
			var rem: int = spawner.get_remaining_enemies()
			var tot: int = spawner.get_total_enemies()
			if tot > 0 and rem > 0 and not boss_spawned:
				_update_enemy_counter_hud(rem, tot, true)
				_set_objective_text("", "default")

	for enemy in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(enemy) and enemy.has_method("aggro"):
			enemy.aggro()

	if _trigger_line_node and is_instance_valid(_trigger_line_node):
		var tween := create_tween()
		tween.tween_property(_trigger_line_node, "modulate:a", 0.0, 0.4)
		tween.tween_callback(_trigger_line_node.queue_free)


func _setup_trigger_line() -> void:
	if spawn_point == null:
		combat_active = true
		return

	if is_zero_approx(trigger_line_y):
		var found_opening := false
		var collider := get_node_or_null("MapBounds/WallColliderRight") as CollisionPolygon2D
		if collider and collider.polygon.size() > 0:
			var min_y := 9999.0
			var found_x := 96.0
			for pt in collider.polygon:
				if pt.x >= 50.0 and pt.x <= 240.0 and pt.y > 300.0 and pt.y < spawn_point.position.y:
					if pt.y < min_y:
						min_y = pt.y
						found_x = pt.x
			if min_y < 9000.0:
				trigger_line_y = min_y
				_trigger_neck_x = found_x
				found_opening = true

		if not found_opening:
			trigger_line_y = spawn_point.position.y - 80.0
			_trigger_neck_x = 130.0

	if show_trigger_line_visual:
		_create_trigger_line_visual()


func _create_trigger_line_visual() -> void:
	if _trigger_line_node != null or combat_active:
		return
	_trigger_line_node = Line2D.new()
	_trigger_line_node.name = "TriggerLineVisual"
	_trigger_line_node.width = 5.0
	_trigger_line_node.default_color = Color(1.0, 0.86, 0.28, 0.92)
	var half_w := _trigger_neck_x + 12.0
	var pts := PackedVector2Array([
		Vector2(-half_w, trigger_line_y),
		Vector2(half_w, trigger_line_y)
	])
	_trigger_line_node.points = pts
	_trigger_line_node.z_index = 10

	var glow := Line2D.new()
	glow.width = 16.0
	glow.default_color = Color(1.0, 0.78, 0.20, 0.28)
	glow.points = pts
	glow.z_index = -1
	_trigger_line_node.add_child(glow)
	add_child(_trigger_line_node)


func _configure_player_camera() -> void:
	if not player:
		return
	var cam: Camera2D = player.get_node_or_null("Camera2D")
	if cam:
		cam.limit_left = VIEWBOX_LEFT
		cam.limit_right = VIEWBOX_RIGHT
		cam.limit_top = VIEWBOX_TOP
		cam.limit_bottom = VIEWBOX_BOTTOM
		cam.limit_smoothed = true
		cam.position_smoothing_enabled = true


func _update_enemy_counter_hud(remaining: int, total: int, show_counter: bool = true) -> void:
	if stage_hud and stage_hud.has_method("set_enemy_counter"):
		stage_hud.set_enemy_counter(remaining, total, show_counter)


func _on_enemy_count_changed(remaining: int, total: int) -> void:
	if boss_spawned:
		return
	_update_enemy_counter_hud(remaining, total, total > 0)
	if combat_active and remaining > 0:
		_set_objective_text("", "default")


func _on_waves_cleared() -> void:
	if player_dead or not is_inside_tree():
		return

	# Bos HANYA muncul di Stage 3
	if stage_id == StageManager.TOTAL_STAGES and boss_scene != null:
		_spawn_boss()
	else:
		_unlock_exit_portal()


func _spawn_boss() -> void:
	if boss_spawned or player_dead or not is_inside_tree():
		return

	if stage_id != StageManager.TOTAL_STAGES or boss_scene == null:
		_unlock_exit_portal()
		return

	boss_spawned = true

	if is_instance_valid(SfxManager):
		var active_lvl := _get_active_level()
		if active_lvl >= StageManager.TOTAL_LEVELS:
			SfxManager.play("boss_spawn_final", -4.5, 0.98, 1.02)
		elif active_lvl >= 3:
			SfxManager.play("boss_spawn_predator", -5.5, 0.96, 1.04)
		else:
			SfxManager.play("boss_spawn_mini", -5.5, 0.96, 1.04)

	_update_enemy_counter_hud(0, 0, false)
	_set_objective_text("Kalahkan Boss!", "alert")

	var boss := boss_scene.instantiate()
	add_child(boss)

	if boss_spawn_point:
		boss.global_position = boss_spawn_point.global_position
	else:
		boss.global_position = Vector2(0, -162)

	if boss.has_signal("boss_died"):
		boss.boss_died.connect(_on_boss_died)


func _on_boss_died() -> void:
	if is_instance_valid(SfxManager):
		SfxManager.play("boss_death", -6.0, 0.98, 1.02)
	if is_instance_valid(GameState):
		GameState.run_bosses_killed += 1
		GameState.shake_camera(14.0, 0.55)
		var lvl_mult: int = maxi(1, StageManager.current_level_id if is_instance_valid(StageManager) else 1)
		GameState.add_currency(GameState.scale_currency(15 * stage_id * lvl_mult))
	# Buka level berikutnya segera setelah boss mati (popup tetap memakai nilai sebelum unlock)
	var _lvl := _get_active_level()
	if is_instance_valid(StageManager) and _lvl < StageManager.TOTAL_LEVELS:
		_pre_unlock_max_level = StageManager.max_unlocked_level
		StageManager.unlock_level(_lvl + 1)
	_unlock_exit_portal()


func show_level_win_popup() -> void:
	if _active_win_popup and is_instance_valid(_active_win_popup):
		return
	var active_lvl := _get_active_level()
	var total_lvls := StageManager.TOTAL_LEVELS if is_instance_valid(StageManager) else 5
	var newly_unlocked := 0
	if is_instance_valid(StageManager):
		if active_lvl < total_lvls:
			var prev_max: int = _pre_unlock_max_level if _pre_unlock_max_level >= 0 else StageManager.max_unlocked_level
			if active_lvl + 1 > prev_max:
				newly_unlocked = active_lvl + 1
			StageManager.unlock_level(active_lvl + 1)
		else:
			StageManager.save_progress()

	if is_instance_valid(BgmManager):
		BgmManager.fade_volume(-26.0, 0.35)
	if is_instance_valid(SfxManager):
		var win_key := "level_win_final" if active_lvl >= total_lvls else "level_win"
		SfxManager.play(win_key, -6.5, 1.0, 1.0)

	if level_win_popup_scene == null:
		if is_instance_valid(StageManager):
			StageManager.complete_stage(stage_id)
		return

	var elapsed: float = StageManager.run_elapsed_seconds if is_instance_valid(StageManager) else _local_elapsed_seconds
	var popup := level_win_popup_scene.instantiate()
	if popup.has_method("setup"):
		popup.setup({
			"level_id": active_lvl,
			"elapsed_seconds": elapsed,
			"pearls_earned": GameState.run_pearls_earned if is_instance_valid(GameState) else 0,
			"enemies_killed": GameState.run_enemies_killed if is_instance_valid(GameState) else 0,
			"bosses_killed": GameState.run_bosses_killed if is_instance_valid(GameState) else 1,
			"damage_taken": GameState.run_damage_taken if is_instance_valid(GameState) else 0,
			"current_hp": player.health if (player and is_instance_valid(player)) else 5,
			"max_hp": player.max_health if (player and is_instance_valid(player)) else 5,
			"newly_unlocked_level": newly_unlocked,
		})
	_active_win_popup = popup
	add_child(popup)


func _grant_stage_clear_supply_reward(play_sfx: bool = true) -> int:
	var heal_amount: int = (GameState.STAGE_CLEAR_HEAL_HP + GameState.get_stage_clear_heal_bonus()) if is_instance_valid(GameState) else 2
	var healed_hp := 0
	if player and is_instance_valid(player):
		if player.has_method("heal"):
			healed_hp = player.heal(heal_amount)
		else:
			var prev_hp: int = player.health
			player.health = clampi(player.health + heal_amount, 0, player.max_health)
			healed_hp = maxi(0, player.health - prev_hp)
			_on_player_health_changed(player.health)
		if is_instance_valid(GameState):
			GameState.player_current_health = player.health

	# Peluru TIDAK di-reset atau ditambah saat selesai stage (tersisa murni sesuai pemakaian)
	if is_instance_valid(GameState) and GameState.has_method("reset_laser_state"):
		GameState.reset_laser_state()
	if is_instance_valid(SaveManager):
		SaveManager.save_game()

	if play_sfx and is_instance_valid(SfxManager):
		SfxManager.play("supply_refill", -7.0, 0.98, 1.03)

	if player and is_instance_valid(player):
		var vfx := SupplyRefillVFX.new()
		vfx.global_position = player.global_position
		add_child(vfx)
		_spawn_supply_popup(player.global_position, healed_hp)

	return healed_hp


func _spawn_supply_popup(world_pos: Vector2, healed_hp: int) -> void:
	var holder := Node2D.new()
	holder.z_index = 45
	holder.global_position = world_pos + Vector2(0.0, -76.0)

	var hp_text := "+%d HP!" % healed_hp if healed_hp > 0 else "HP PENUH!"

	var lbl := Label.new()
	lbl.text = hp_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(-210.0, -20.0)
	lbl.size = Vector2(420.0, 40.0)
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.78, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.08, 1.0))
	lbl.add_theme_constant_override("outline_size", 5)
	holder.add_child(lbl)
	add_child(holder)

	var tw := holder.create_tween()
	tw.set_parallel(true)
	tw.tween_property(holder, "global_position:y", holder.global_position.y - 54.0, 1.45).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "modulate:a", 0.0, 0.55).set_delay(0.95)
	tw.chain().tween_callback(holder.queue_free)


func _unlock_exit_portal() -> void:
	for hz in get_tree().get_nodes_in_group("stage_hazard"):
		if is_instance_valid(hz):
			if hz.has_method("deactivate"):
				hz.deactivate()
			elif hz.has_method("set_hazard_enabled"):
				hz.set_hazard_enabled(false)
	if exit_portal and exit_portal.has_method("set_exit_unlocked"):
		exit_portal.set_exit_unlocked(true)

	if is_instance_valid(SfxManager):
		SfxManager.play("stage_clear", -7.5, 0.98, 1.03, 400)

	# Berikan pemulihan HP setelah Stage 1 & 2 (peluru tetap tersisa sesuai pemakaian)
	if stage_id < StageManager.TOTAL_STAGES:
		_grant_stage_clear_supply_reward(true)

	var supply_hp := (GameState.STAGE_CLEAR_HEAL_HP + GameState.get_stage_clear_heal_bonus()) if is_instance_valid(GameState) else 2
	var clear_msg := ""
	var banner_title := "=== STAGE %d SELESAI! ===" % stage_id
	var banner_sub := "Pemulihan Diterima: +%d HP! — Menuju Utara [E]" % supply_hp
	if stage_id < StageManager.TOTAL_STAGES:
		var next_stage := stage_id + 1
		clear_msg = "Pintu terbuka [E]"
		if next_stage == StageManager.TOTAL_STAGES:
			banner_sub = "Persiapan Boss: +%d HP! — Menuju Utara [E]" % supply_hp
	elif _get_active_level() >= StageManager.TOTAL_LEVELS:
		clear_msg = "Pintu akhir [E]"
		banner_title = "=== BOSS TERAKHIR DIKALAHKAN! ==="
		banner_sub = "Pintu Akhir TERBUKA — Menuju Utara [E]"
	else:
		clear_msg = "Ke Lobby [E]"
		banner_title = "=== LEVEL SELESAI! ==="
		banner_sub = "Pintu ke Lobby TERBUKA — Menuju Utara [E]"
	_set_objective_text(clear_msg, "selected")

	if ResourceLoader.exists(STAGE_CLEAR_UI_PATH):
		var clear_scene := load(STAGE_CLEAR_UI_PATH) as PackedScene
		if clear_scene:
			var clear_ui := clear_scene.instantiate()
			if clear_ui.has_method("setup"):
				clear_ui.setup(banner_title, banner_sub)
			add_child(clear_ui)


func _on_player_health_changed(new_health: int) -> void:

	# Simpan HP terbaru ke GameState
	if is_instance_valid(GameState):
		GameState.player_current_health = maxi(new_health, 0)
	if player and player.has_method("sync_speed_from_state"):
		player.sync_speed_from_state()

	# Update HUD
	if player:
		var clamped_hp := maxi(new_health, 0)
		var coins := GameState.currency if is_instance_valid(GameState) else 0
		if stage_hud and stage_hud.has_method("set_health"):
			stage_hud.set_health(clamped_hp, player.max_health)
		if stage_hud and stage_hud.has_method("set_pearls"):
			stage_hud.set_pearls(coins)
		if health_label:
			health_label.text = "HP: %d / %d   |   Pearls: %d" % [
				clamped_hp,
				player.max_health,
				coins
			]


func _on_player_died() -> void:
	if player_dead:
		return
	player_dead = true
	if is_instance_valid(SaveManager):
		SaveManager.save_game()

	# Pertahankan posisi kamera tetap di tengah layar setelah node Player dihapus (queue_free)
	var death_cam := Camera2D.new()
	death_cam.name = "DeathCamera"
	death_cam.process_mode = Node.PROCESS_MODE_ALWAYS
	death_cam.position_smoothing_enabled = false
	var player_cam: Camera2D = player.get_node_or_null("Camera2D") if is_instance_valid(player) else null
	if player_cam:
		death_cam.global_position = player_cam.get_screen_center_position()
		death_cam.zoom = player_cam.zoom
		death_cam.limit_left = player_cam.limit_left
		death_cam.limit_right = player_cam.limit_right
		death_cam.limit_top = player_cam.limit_top
		death_cam.limit_bottom = player_cam.limit_bottom
	else:
		death_cam.global_position = Vector2.ZERO
	add_child(death_cam)
	death_cam.make_current()

	if _active_pause_menu and is_instance_valid(_active_pause_menu):
		_active_pause_menu.queue_free()
		_active_pause_menu = null
	if _active_options_menu and is_instance_valid(_active_options_menu):
		_active_options_menu.queue_free()
		_active_options_menu = null

	if is_instance_valid(BgmManager):
		BgmManager.fade_volume(-28.0, 0.6)
	elif stage_bgm and stage_bgm.playing:
		var bgm_tween := create_tween()
		bgm_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		bgm_tween.tween_property(stage_bgm, "volume_db", -28.0, 0.6)

	if death_screen_scene:
		var death_ui := death_screen_scene.instantiate()
		var active_lvl := _get_active_level()
		var elapsed: float = StageManager.run_elapsed_seconds if is_instance_valid(StageManager) else _local_elapsed_seconds
		if death_ui.has_method("setup"):
			death_ui.setup(active_lvl, stage_id, elapsed)
		add_child(death_ui)
	else:
		StageManager.return_to_lobby()


# ============================================================
# BACKGROUND MUSIC
# ============================================================

func _setup_stage_bgm(active_level: int) -> void:
	# Hentikan node lokal agar tidak bertabrakan dengan BgmManager persisten
	if stage_bgm != null:
		stage_bgm.stop()

	var selected_bgm: AudioStream = null
	var is_boss_stage: bool = (stage_id == StageManager.TOTAL_STAGES)

	# Pilih musik Boss khusus di Stage 3; fallback ke BGM lantai normal jika belum di-assign.
	if is_boss_stage:
		match active_level:
			1:
				selected_bgm = boss_1_bgm
			2:
				selected_bgm = boss_2_bgm
			3:
				selected_bgm = boss_3_bgm
			4:
				selected_bgm = boss_4_bgm
			5:
				selected_bgm = boss_5_bgm
		if selected_bgm == null and active_level >= 1 and active_level <= 5:
			var auto_boss_bgm_path := "res://stages/floors/floor_%d/bgm_boss_%d.ogg" % [active_level, active_level]
			if ResourceLoader.exists(auto_boss_bgm_path):
				selected_bgm = load(auto_boss_bgm_path) as AudioStream

	# Pilih musik berdasarkan Level (Stage 1 & 2, atau fallback Stage 3).
	if selected_bgm == null:
		match active_level:
			1:
				selected_bgm = floor_1_bgm

			2:
				selected_bgm = floor_2_bgm

			3:
				selected_bgm = floor_3_bgm

			4:
				selected_bgm = floor_4_bgm

			5:
				selected_bgm = floor_5_bgm

			_:
				push_warning("BaseStage: Level %d tidak memiliki konfigurasi BGM!" % active_level)
				return

	# Periksa apakah musik sudah dimasukkan.
	if selected_bgm == null:
		push_warning("BaseStage: BGM untuk Level %d belum di-assign!" % active_level)
		return

	# Putar lewat BgmManager agar lagu tetap berlanjut mulus dari Stage 1 -> 2 -> 3 dan loop otomatis.
	if is_instance_valid(BgmManager):
		BgmManager.play_bgm(selected_bgm, bgm_volume_db)
	elif stage_bgm != null:
		stage_bgm.stream = selected_bgm
		stage_bgm.bus = &"Music"
		stage_bgm.volume_db = bgm_volume_db
		stage_bgm.play()
