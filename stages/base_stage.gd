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

@export_group("Story Options")
@export var enable_optional_intercom_teasers: bool = true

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
const BOSS_DROP_ITEM_SCENE: PackedScene = preload("res://stages/boss_drop_item.tscn")
const STORY_EVENT_TRIGGER_SCENE: PackedScene = preload("res://stages/story_event_trigger.tscn")
const DIALOGUE_BOX_SCENE: PackedScene = preload("res://prologue/dialogue_box.tscn")
const EPILOG_CAPSULE_SCENE: PackedScene = preload("res://stages/epilog_capsule.tscn")
const F5_FLASHBACK_SCRIPT: Script = preload("res://stages/f5_flashback_cutscene.gd")
const BOSS_1_PATH: String = "res://bosses/crab_boss/crab_boss.tscn"
const BOSS_2_PATH: String = "res://bosses/jellyfish_boss/jellyfish_boss.tscn"
const BOSS_3_PATH: String = "res://bosses/anglerfish_boss/anglerfish_boss.tscn"
const BOSS_4_PATH: String = "res://bosses/walking_shark_boss/walking_shark_boss.tscn"
const BOSS_5_PATH: String = "res://bosses/boss_5/boss_5.tscn"
const NEREUS_IDLE_SHEET_PATH: String = "res://assets/sprites/npcs/nereus_idle_spritesheet.png"
const NEREUS_FALLBACK_PATH: String = "res://assets/sprites/npcs/nereus_npc.png"

var boss_spawned: bool = false
var player_dead: bool = false
var combat_active: bool = false
var _active_boss: Node2D = null
var _boss_last_pos: Vector2 = Vector2(0.0, -140.0)
var _boss_bark_stage: int = 0
var _bark_layer: CanvasLayer = null
var _cutscene_cam: Camera2D = null
var _f5_executed_boss: Node2D = null
var _f5_epilog_items_collected: int = 0
var _trigger_neck_x: float = 96.0
var _trigger_line_node: Line2D = null
var _active_pause_menu: Node = null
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
	_schedule_stage_intro_story_event(active_level)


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
	if _active_boss and is_instance_valid(_active_boss):
		_boss_last_pos = _active_boss.global_position
		_check_boss_midfight_bark()
	if not combat_active and player and is_instance_valid(player):
		if player.global_position.y <= trigger_line_y:
			start_combat()


func _get_boss_hp_ratio() -> float:
	if _active_boss == null or not is_instance_valid(_active_boss):
		return 1.0
	if "health" in _active_boss and "max_health" in _active_boss:
		var mh := float(_active_boss.get("max_health"))
		if mh > 0.0:
			return float(_active_boss.get("health")) / mh
	if "_active_bosses" in _active_boss:
		var list: Variant = _active_boss.get("_active_bosses")
		if list is Array and not (list as Array).is_empty():
			var cur := 0.0
			var tot := 0.0
			for b in list:
				if is_instance_valid(b) and "health" in b and "max_health" in b:
					cur += maxf(0.0, float(b.get("health")))
					tot += maxf(1.0, float(b.get("max_health")))
			if tot > 0.0:
				return cur / tot
	return 1.0


func _check_boss_midfight_bark() -> void:
	if _active_boss.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	var ratio := _get_boss_hp_ratio()
	var lvl := _get_active_level()
	if _boss_bark_stage == 0 and ratio <= 0.55 and ratio > 0.0:
		_boss_bark_stage = 1
		match lvl:
			1:
				show_story_bark("Opus", "Cangkangnya mulai retak! Aku hampir menembusnya!", Color(0.55, 0.94, 1.0, 1.0))
			2:
				show_story_bark("Opus", "Arus mereka semakin liar—tahan terus!", Color(0.55, 0.94, 1.0, 1.0))
			3:
				show_story_bark("Opus", "Cahayanya melemah! Sedikit lagi!", Color(0.55, 0.94, 1.0, 1.0))
			4:
				show_story_bark("Opus", "Gerakannya melambat... aku bisa mengalahkannya!", Color(0.55, 0.94, 1.0, 1.0))
			5:
				show_story_bark("Gurita Raksasa (???)", "...berhenti...", Color(0.92, 0.44, 0.78, 1.0), 3.4)
	elif lvl == 5 and _boss_bark_stage == 1 and ratio <= 0.25 and ratio > 0.0:
		_boss_bark_stage = 2
		show_story_bark("Gurita Raksasa (???)", "Ka... kak...?", Color(0.90, 0.52, 0.96, 1.0), 3.6)


func show_story_bark(speaker: String, text: String, accent: Color = Color(0.55, 0.94, 1.0, 1.0), duration: float = 3.0) -> void:
	if _bark_layer and is_instance_valid(_bark_layer):
		_bark_layer.queue_free()
	_bark_layer = CanvasLayer.new()
	_bark_layer.layer = 38
	add_child(_bark_layer)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -360.0
	panel.offset_right = 360.0
	panel.offset_top = -132.0
	panel.offset_bottom = -64.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.05, 0.10, 0.86)
	sb.border_color = accent
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	panel.modulate.a = 0.0
	_bark_layer.add_child(panel)

	var lbl := Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.text = "%s:  \"%s\"" % [speaker, text]
	lbl.add_theme_font_size_override("font_size", 19)
	lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0, 1.0))
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(lbl)

	var tw := create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.25)
	tw.tween_interval(duration)
	tw.tween_property(panel, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func():
		if is_instance_valid(_bark_layer):
			_bark_layer.queue_free()
			_bark_layer = null
	)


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
	var header_text := "Level %d • Stage %d/%d" % [lvl, stage_id, StageManager.TOTAL_STAGES]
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
	var target_boss_pos := boss_spawn_point.global_position if boss_spawn_point else Vector2(0, -162)
	# Set posisi sebelum add_child agar _ready() boss (seperti cek cahaya AnglerfishBoss) memakai posisi spawn asli
	if boss is Node2D:
		(boss as Node2D).position = target_boss_pos
	add_child(boss)
	if boss is Node2D:
		(boss as Node2D).global_position = target_boss_pos

	_active_boss = boss as Node2D
	_boss_last_pos = boss.global_position
	_boss_bark_stage = 0

	if boss.has_signal("boss_died"):
		boss.boss_died.connect(_on_boss_died)
	if boss.has_signal("boss_stunned_for_execution"):
		boss.connect("boss_stunned_for_execution", _on_boss5_stunned)
	if boss.has_signal("execution_triggered"):
		boss.connect("execution_triggered", _on_boss5_executed)

	# Putar dialog kemunculan Boss (Lantai 1-5) sebelum bertarung sambil membekukan Boss sementara
	var active_level := _get_active_level()
	var boss_intro_event := "floor%d_boss_intro" % active_level
	var has_intro_dialogue := is_instance_valid(LoreDatabase) and not LoreDatabase.get_event_dialogue(boss_intro_event).is_empty()
	if has_intro_dialogue:
		# Untuk Twin Boss (JellyfishBossDuo), biarkan _spawn_encounter() jalan dulu 1 frame lalu pause
		boss.call_deferred("set", "process_mode", Node.PROCESS_MODE_DISABLED)
		var started_intro := _run_story_event(boss_intro_event, func():
			if is_instance_valid(boss):
				boss.process_mode = Node.PROCESS_MODE_INHERIT
		, true)
		if not started_intro and is_instance_valid(boss):
			boss.process_mode = Node.PROCESS_MODE_INHERIT


func _on_boss5_stunned(_boss_node: Node2D) -> void:
	# Nonaktifkan hazard api di arena Lantai 5 agar pemain aman berjalan mendekati Boss untuk Eksekusi [E]
	for child in get_children():
		if String(child.name).begins_with("FlameVent"):
			child.set_process(false)
			child.set_physics_process(false)
			if child is CanvasItem:
				(child as CanvasItem).visible = false
	_set_objective_text("Dekati Gurita Raksasa (???) & tekan [E] untuk Eksekusi!", "alert")


func _on_boss5_executed(boss_node: Node2D) -> void:
	_active_boss = null
	_f5_executed_boss = boss_node
	if is_instance_valid(boss_node):
		_boss_last_pos = boss_node.global_position
	if is_instance_valid(GameState):
		GameState.run_bosses_killed += 1
		var lvl_mult: int = maxi(1, _get_active_level())
		GameState.add_currency(GameState.scale_currency(20 * stage_id * lvl_mult))
		if is_instance_valid(AchievementManager):
			var p_hp := int(player.health) if (player and is_instance_valid(player)) else GameState.player_current_health
			var elapsed: float = StageManager.run_elapsed_seconds if is_instance_valid(StageManager) else _local_elapsed_seconds
			AchievementManager.on_boss_defeated(lvl_mult, p_hp, GameState.run_damage_taken, elapsed, GameState.difficulty)

	if is_instance_valid(BgmManager):
		BgmManager.fade_volume(-26.0, 1.2)

	# Putar Movie / Cutscene Flashback (F5_FLASHBACK) tepat setelah eksekusi [E]
	if F5_FLASHBACK_SCRIPT:
		var fb := F5_FLASHBACK_SCRIPT.new() as CanvasLayer
		if fb:
			if fb.has_signal("flashback_finished"):
				fb.connect("flashback_finished", _on_f5_flashback_finished, CONNECT_ONE_SHOT)
			add_child(fb)
			return
	_on_f5_flashback_finished()


func _on_f5_flashback_finished() -> void:
	# Lanjutkan ke dialog F5_BAD_ENDING dengan kemunculan & kepergian fisik Dr. Nereus melalui pintu utara
	_play_floor5_ending_with_nereus()


func _create_nereus_cutscene_actor(pos: Vector2) -> Node2D:
	var actor := Node2D.new()
	actor.name = "DrNereusCutscene"
	actor.global_position = pos
	actor.z_index = 22
	add_child(actor)

	if ResourceLoader.exists(NEREUS_IDLE_SHEET_PATH):
		var sheet := load(NEREUS_IDLE_SHEET_PATH) as Texture2D
		if sheet:
			var sf := SpriteFrames.new()
			sf.add_animation(&"idle")
			sf.set_animation_speed(&"idle", 6.5)
			sf.set_animation_loop(&"idle", true)
			var frame_count := maxi(1, int(float(sheet.get_width()) / 256.0))
			for i in range(frame_count):
				var at := AtlasTexture.new()
				at.atlas = sheet
				at.region = Rect2(i * 256, 0, 256, 256)
				sf.add_frame(&"idle", at)
			var anim_spr := AnimatedSprite2D.new()
			anim_spr.sprite_frames = sf
			anim_spr.scale = Vector2(0.64, 0.64)
			anim_spr.play(&"idle")
			actor.add_child(anim_spr)
	elif ResourceLoader.exists(NEREUS_FALLBACK_PATH):
		var tex := load(NEREUS_FALLBACK_PATH) as Texture2D
		if tex:
			var spr := Sprite2D.new()
			spr.texture = tex
			spr.scale = Vector2(0.58, 0.58)
			actor.add_child(spr)

	var name_lbl := Label.new()
	name_lbl.text = "Dr. Nereus"
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.position = Vector2(-70.0, -104.0)
	name_lbl.size = Vector2(140.0, 24.0)
	name_lbl.add_theme_font_size_override("font_size", 16)
	name_lbl.add_theme_color_override("font_color", Color(0.96, 0.42, 0.48, 0.96))
	name_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 1.0))
	name_lbl.add_theme_constant_override("outline_size", 4)
	actor.add_child(name_lbl)
	return actor


func _pan_camera_to_pos(target_world_pos: Vector2, duration: float = 1.05, zoom_mult: float = 1.45) -> void:
	if player == null or not is_instance_valid(player):
		return
	var player_cam := player.get_node_or_null("Camera2D") as Camera2D
	if player_cam == null:
		return

	if _cutscene_cam == null or not is_instance_valid(_cutscene_cam):
		_cutscene_cam = Camera2D.new()
		_cutscene_cam.name = "CutsceneCamera2D"
		_cutscene_cam.limit_left = player_cam.limit_left
		_cutscene_cam.limit_right = player_cam.limit_right
		_cutscene_cam.limit_top = player_cam.limit_top
		_cutscene_cam.limit_bottom = player_cam.limit_bottom
		_cutscene_cam.limit_smoothed = true
		_cutscene_cam.position_smoothing_enabled = false
		_cutscene_cam.global_position = player_cam.get_screen_center_position()
		_cutscene_cam.zoom = player_cam.zoom
		add_child(_cutscene_cam)
		_cutscene_cam.make_current()

	var target_zoom := player_cam.zoom * clampf(zoom_mult, 1.0, 2.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_cutscene_cam, "global_position", target_world_pos, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_cutscene_cam, "zoom", target_zoom, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw.finished


func _restore_camera_to_player(duration: float = 0.85) -> void:
	if player == null or not is_instance_valid(player):
		return
	var player_cam := player.get_node_or_null("Camera2D") as Camera2D
	if _cutscene_cam and is_instance_valid(_cutscene_cam):
		var target_pos := player.global_position
		var target_zoom := player_cam.zoom if player_cam else Vector2.ONE
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_cutscene_cam, "global_position", target_pos, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(_cutscene_cam, "zoom", target_zoom, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		await tw.finished
		if player_cam and is_instance_valid(player_cam):
			player_cam.make_current()
		if is_instance_valid(_cutscene_cam):
			_cutscene_cam.queue_free()
		_cutscene_cam = null
	elif player_cam:
		player_cam.offset = Vector2.ZERO
		player_cam.make_current()


func _play_dialogue_await(lines: Array[Dictionary]) -> void:
	if lines.is_empty() or DIALOGUE_BOX_SCENE == null:
		return
	var dlg := DIALOGUE_BOX_SCENE.instantiate()
	add_child(dlg)
	if dlg.has_method("start_dialogue"):
		dlg.call("start_dialogue", lines)
		if dlg.has_signal("dialogue_finished"):
			await dlg.dialogue_finished
	if is_instance_valid(dlg):
		dlg.queue_free()


func _play_floor5_stage1_nereus_intro() -> void:
	if not is_inside_tree() or player_dead:
		return
	var lines: Array[Dictionary] = LoreDatabase.get_event_dialogue("floor5_intro") if is_instance_valid(LoreDatabase) else []
	if lines.is_empty():
		return
	if is_instance_valid(LobbyProgressState):
		LobbyProgressState.mark_event_triggered("floor5_intro")

	if player and is_instance_valid(player):
		if player.has_method("set_cutscene_lock"):
			player.set_cutscene_lock(true)
		elif "can_move" in player:
			player.can_move = false

	var door_pos: Vector2 = exit_portal.global_position if exit_portal else Vector2(0.0, -520.0)
	var stand_pos: Vector2 = door_pos + Vector2(0.0, 140.0)
	var nereus := _create_nereus_cutscene_actor(stand_pos)

	# Fokus kamera (zoom sinematik ala film) ke Dr. Nereus sambil tetap dalam batas map
	await _pan_camera_to_pos(stand_pos, 1.1, 1.48)
	if not is_inside_tree():
		return
	await get_tree().create_timer(0.45).timeout
	if not is_inside_tree():
		return

	# Putar dialog Dr. Nereus di Lantai 5 Stage 1
	await _play_dialogue_await(lines)
	if not is_inside_tree():
		return

	# Dr. Nereus membuka pintu utara, berjalan masuk, lalu pintu tertutup kembali
	if is_instance_valid(nereus):
		if is_instance_valid(SfxManager):
			SfxManager.play("terminal_beep", -9.0, 0.96, 1.04)
		if exit_portal and exit_portal.has_method("set_cutscene_door_open"):
			exit_portal.call("set_cutscene_door_open", true)
			await get_tree().create_timer(0.46).timeout
			if not is_inside_tree():
				return
		var tw_exit := create_tween().set_parallel(true)
		tw_exit.tween_property(nereus, "global_position", door_pos, 0.90).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw_exit.tween_property(nereus, "modulate:a", 0.0, 0.72).set_delay(0.18)
		if _cutscene_cam and is_instance_valid(_cutscene_cam):
			tw_exit.tween_property(_cutscene_cam, "global_position", door_pos + Vector2(0.0, 80.0), 0.90).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await tw_exit.finished
		if is_instance_valid(nereus):
			nereus.queue_free()
		if exit_portal and exit_portal.has_method("set_cutscene_door_open"):
			exit_portal.call("set_cutscene_door_open", false)
			await get_tree().create_timer(0.46).timeout

	if not is_inside_tree():
		return
	await _restore_camera_to_player(0.9)
	if not is_inside_tree():
		return

	if player and is_instance_valid(player):
		if player.has_method("set_cutscene_lock"):
			player.set_cutscene_lock(false)
		elif "can_move" in player:
			player.can_move = true


func _play_floor5_ending_with_nereus() -> void:
	var all_lines: Array[Dictionary] = LoreDatabase.get_event_dialogue("floor5_ending") if is_instance_valid(LoreDatabase) else []
	if all_lines.is_empty():
		_spawn_floor5_epilog_drops()
		return

	if player and is_instance_valid(player):
		if player.has_method("set_cutscene_lock"):
			player.set_cutscene_lock(true)
		elif "can_move" in player:
			player.can_move = false

	# Pisahkan dialog menjadi sebelum & sesudah kemunculan Dr. Nereus (F5_NER_01)
	var part_a: Array[Dictionary] = []
	var part_b: Array[Dictionary] = []
	var found_nereus := false
	for line in all_lines:
		if String(line.get("line_id", "")) == "F5_NER_01":
			found_nereus = true
		if found_nereus:
			part_b.append(line)
		else:
			part_a.append(line)

	# 1) Dialog Opus & Octa sebelum Dr. Nereus masuk
	if not part_a.is_empty():
		await _play_dialogue_await(part_a)
		if not is_inside_tree():
			return

	# 2) Pintu utara terbuka -> Dr. Nereus keluar -> pintu tertutup
	var door_pos: Vector2 = exit_portal.global_position if exit_portal else Vector2(0.0, -534.6)
	var stand_pos: Vector2 = door_pos + Vector2(0.0, 150.0)
	var nereus: Node2D = null
	if not part_b.is_empty():
		await _pan_camera_to_pos(stand_pos, 0.85)
		if not is_inside_tree():
			return
		if is_instance_valid(SfxManager):
			SfxManager.play("terminal_beep", -9.0, 0.96, 1.04)
		if exit_portal and exit_portal.has_method("set_cutscene_door_open"):
			exit_portal.call("set_cutscene_door_open", true)
			await get_tree().create_timer(0.46).timeout
			if not is_inside_tree():
				return
		nereus = _create_nereus_cutscene_actor(door_pos)
		nereus.modulate.a = 0.0
		var tw_enter := create_tween().set_parallel(true)
		tw_enter.tween_property(nereus, "global_position", stand_pos, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw_enter.tween_property(nereus, "modulate:a", 1.0, 0.55)
		await tw_enter.finished
		if not is_inside_tree():
			return
		if exit_portal and exit_portal.has_method("set_cutscene_door_open"):
			exit_portal.call("set_cutscene_door_open", false)
		await get_tree().create_timer(0.35).timeout
		if not is_inside_tree():
			return

		# 3) Dialog konfrontasi Dr. Nereus & pesan terakhir Octa
		await _play_dialogue_await(part_b)
		if not is_inside_tree():
			return

		# 4) Setelah selesai dialog, pintu terbuka -> Dr. Nereus masuk kembali -> pintu tertutup
		if is_instance_valid(nereus):
			if is_instance_valid(SfxManager):
				SfxManager.play("terminal_beep", -9.0, 0.96, 1.04)
			if exit_portal and exit_portal.has_method("set_cutscene_door_open"):
				exit_portal.call("set_cutscene_door_open", true)
				await get_tree().create_timer(0.46).timeout
				if not is_inside_tree():
					return
			var tw_leave := create_tween().set_parallel(true)
			tw_leave.tween_property(nereus, "global_position", door_pos, 0.90).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			tw_leave.tween_property(nereus, "modulate:a", 0.0, 0.72).set_delay(0.18)
			await tw_leave.finished
			if is_instance_valid(nereus):
				nereus.queue_free()
			if exit_portal and exit_portal.has_method("set_cutscene_door_open"):
				exit_portal.call("set_cutscene_door_open", false)
				await get_tree().create_timer(0.46).timeout

		if not is_inside_tree():
			return
		await _restore_camera_to_player(0.8)
		if not is_inside_tree():
			return

	if player and is_instance_valid(player):
		if player.has_method("set_cutscene_lock"):
			player.set_cutscene_lock(false)
		elif "can_move" in player:
			player.can_move = true

	if is_instance_valid(LobbyProgressState):
		LobbyProgressState.mark_event_triggered("floor5_ending")

	_spawn_floor5_epilog_drops()


func _spawn_floor5_epilog_drops() -> void:
	if player and is_instance_valid(player):
		if player.has_method("set_cutscene_lock"):
			player.set_cutscene_lock(false)
			while "_cutscene_lock_count" in player and int(player.get("_cutscene_lock_count")) > 0:
				player.set_cutscene_lock(false)
		if "can_move" in player:
			player.can_move = true
	if _f5_executed_boss and is_instance_valid(_f5_executed_boss) and _f5_executed_boss.has_method("finish_final_fade"):
		_f5_executed_boss.call("finish_final_fade")
	_f5_executed_boss = null

	_f5_epilog_items_collected = 0
	var base_pos := _get_safe_drop_position()
	var epilog_drops := [
		["octa_tag_05", base_pos + Vector2(-84.0, 0.0)],
		["recovery_formula_05", base_pos + Vector2(84.0, 0.0)],
	]
	if BOSS_DROP_ITEM_SCENE:
		for entry in epilog_drops:
			var drop: Area2D = BOSS_DROP_ITEM_SCENE.instantiate() as Area2D
			if drop:
				drop.global_position = entry[1]
				if drop.has_method("setup"):
					drop.call("setup", String(entry[0]))
				if drop.has_signal("item_collected"):
					drop.connect("item_collected", _on_floor5_epilog_item_collected, CONNECT_ONE_SHOT)
				call_deferred("add_child", drop)
		_set_objective_text("Ambil Research Tag (Octa) & Obat / Formula [E] (0/2)", "selected")
	else:
		_unlock_exit_portal()


func _on_floor5_epilog_item_collected(_item_id: String) -> void:
	_f5_epilog_items_collected += 1
	if _f5_epilog_items_collected < 2:
		_set_objective_text("Ambil Research Tag (Octa) & Obat / Formula [E] (%d/2)" % _f5_epilog_items_collected, "selected")
		return
	if exit_portal:
		exit_portal.visible = true
		exit_portal.set("custom_title", "MENUJU RUANG EPILOG")
		if exit_portal.has_method("set_exit_unlocked"):
			exit_portal.set_exit_unlocked(true)
	_set_objective_text("Maju ke pintu utara & tekan [E] menuju Ruang Epilog", "selected")


func _on_boss_died() -> void:
	if is_instance_valid(SfxManager):
		SfxManager.play("boss_death", -6.0, 0.98, 1.02)
	if is_instance_valid(GameState):
		GameState.run_bosses_killed += 1
		GameState.shake_camera(14.0, 0.55)
		var lvl_mult: int = maxi(1, StageManager.current_level_id if is_instance_valid(StageManager) else 1)
		GameState.add_currency(GameState.scale_currency(20 * stage_id * lvl_mult))
		if is_instance_valid(AchievementManager):
			var p_hp := int(player.health) if (player and is_instance_valid(player)) else GameState.player_current_health
			var elapsed: float = StageManager.run_elapsed_seconds if is_instance_valid(StageManager) else _local_elapsed_seconds
			AchievementManager.on_boss_defeated(lvl_mult, p_hp, GameState.run_damage_taken, elapsed, GameState.difficulty)

	_active_boss = null
	var active_level := _get_active_level()

	# Lantai 5: replay setelah pernah tamat langsung buka pintu keluar (menuju Win Pop-Up); pertama kali putar Flashback + Ending
	if is_instance_valid(StageManager) and active_level >= StageManager.TOTAL_LEVELS:
		if is_instance_valid(LobbyProgressState) and LobbyProgressState.ending_completed:
			_unlock_exit_portal()
		else:
			_on_boss5_stunned(null)
			_on_f5_flashback_finished()
		return

	# Lantai 1-4 Boss: Putar dialog setelah mengalahkan Boss sebelum spawn item drop / membuka Exit Portal
	var boss_defeat_event := "floor%d_boss_defeat" % active_level
	if is_instance_valid(LoreDatabase) and not LoreDatabase.get_event_dialogue(boss_defeat_event).is_empty():
		if _run_story_event(boss_defeat_event, func(): _finalize_boss_defeat_rewards(active_level), true):
			return

	_finalize_boss_defeat_rewards(active_level)


func _finalize_boss_defeat_rewards(active_level: int) -> void:
	# Lantai 1-4 Boss: Spawn BossDropItem jika lore item lantai ini belum pernah diambil
	var item_id := LoreDatabase.get_item_id_for_floor(active_level) if is_instance_valid(LoreDatabase) else ""
	var already_collected := is_instance_valid(LobbyProgressState) and LobbyProgressState.has_collected_lore(item_id)

	if not item_id.is_empty() and not already_collected and BOSS_DROP_ITEM_SCENE:
		var drop: Area2D = BOSS_DROP_ITEM_SCENE.instantiate() as Area2D
		if drop:
			var drop_pos := _get_safe_drop_position()
			drop.global_position = drop_pos
			if drop.has_method("setup"):
				drop.call("setup", item_id)
			if drop.has_signal("item_collected"):
				drop.connect("item_collected", _on_boss_drop_collected.bind(active_level), CONNECT_ONE_SHOT)
			call_deferred("add_child", drop)
			var darkness := get_node_or_null("FloorDarkness")
			if darkness and darkness.has_method("trigger_boss_defeat_relief"):
				darkness.call("trigger_boss_defeat_relief", drop_pos)
			_set_objective_text("Ambil item drop Boss [E] sebelum kembali ke Lobby!", "selected")
			return

	# Jika item sudah diambil sebelumnya (replay lantai): cek event interkom opsional Lantai 4 lalu buka Exit Portal
	if active_level == 4 and enable_optional_intercom_teasers and _run_story_event("floor4_camera_2", _unlock_exit_portal):
		return
	_unlock_exit_portal()


func _get_safe_drop_position() -> Vector2:
	var raw_pos := _boss_last_pos
	if boss_spawn_point and raw_pos.length() > 640.0:
		raw_pos = boss_spawn_point.global_position
	return Vector2(
		clampf(raw_pos.x, -420.0, 420.0),
		clampf(raw_pos.y, -260.0, 220.0)
	)


func _on_boss_drop_collected(item_id: String, active_level: int) -> void:
	var pickup_lines: Array[Dictionary] = LoreDatabase.get_pickup_dialogue(item_id) if is_instance_valid(LoreDatabase) else []
	if not pickup_lines.is_empty():
		_play_inline_dialogue(pickup_lines, func(): _after_boss_drop_reaction(active_level))
		return
	_after_boss_drop_reaction(active_level)


func _after_boss_drop_reaction(active_level: int) -> void:
	if active_level == 4 and enable_optional_intercom_teasers and _run_story_event("floor4_camera_2", _unlock_exit_portal):
		return
	_unlock_exit_portal()


func _start_floor5_epilog_sequence() -> void:
	if exit_portal:
		exit_portal.visible = false
		if exit_portal.has_method("set_exit_unlocked"):
			exit_portal.set_exit_unlocked(false)

	var capsule: Area2D = EPILOG_CAPSULE_SCENE.instantiate() as Area2D if EPILOG_CAPSULE_SCENE else null
	if capsule:
		capsule.global_position = Vector2(0.0, -210.0)
		if capsule.has_signal("epilog_completed"):
			capsule.connect("epilog_completed", _on_floor5_ending_finished, CONNECT_ONE_SHOT)
		add_child(capsule)
	else:
		_on_floor5_ending_finished()
		return

	var epilog_lines: Array[Dictionary] = LoreDatabase.get_event_dialogue("epilog_monologue") if is_instance_valid(LoreDatabase) else []
	if not epilog_lines.is_empty():
		_play_inline_dialogue(epilog_lines, func():
			_set_objective_text("Dekati Kapsul Medis & tekan [E] Masukkan Obat", "selected")
		)
	else:
		_set_objective_text("Dekati Kapsul Medis & tekan [E] Masukkan Obat", "selected")


func _play_inline_dialogue(lines: Array[Dictionary], on_finished: Callable = Callable()) -> void:
	if lines.is_empty() or DIALOGUE_BOX_SCENE == null:
		if on_finished.is_valid():
			on_finished.call()
		return
	if player and is_instance_valid(player):
		if player.has_method("set_cutscene_lock"):
			player.set_cutscene_lock(true)
		elif "can_move" in player:
			player.can_move = false
	var dlg := DIALOGUE_BOX_SCENE.instantiate()
	add_child(dlg)
	if dlg.has_signal("dialogue_finished"):
		dlg.connect("dialogue_finished", func():
			if is_instance_valid(dlg):
				dlg.queue_free()
			if player and is_instance_valid(player):
				if player.has_method("set_cutscene_lock"):
					player.set_cutscene_lock(false)
				elif "can_move" in player:
					player.can_move = true
			if on_finished.is_valid():
				on_finished.call()
		, CONNECT_ONE_SHOT)
	if dlg.has_method("start_dialogue"):
		dlg.call("start_dialogue", lines)
	else:
		dlg.queue_free()
		if on_finished.is_valid():
			on_finished.call()


func _on_floor5_ending_finished() -> void:
	if is_instance_valid(LobbyProgressState):
		LobbyProgressState.mark_ending_completed()
	if is_instance_valid(StageManager):
		StageManager.save_progress()
		StageManager.open_victory_screen()
	else:
		_unlock_exit_portal()


func _schedule_stage_intro_story_event(active_level: int) -> void:
	if stage_id != 1:
		return
	var event_id := ""
	if active_level == 2:
		event_id = "floor2_intro"
	elif active_level == 3 and enable_optional_intercom_teasers:
		event_id = "floor3_camera_1"
	elif active_level == 4:
		event_id = "floor4_intro"
	elif active_level == 5:
		event_id = "floor5_intro"
	if event_id.is_empty():
		return
	if is_instance_valid(LobbyProgressState) and LobbyProgressState.has_triggered_event(event_id):
		return

	var timer := get_tree().create_timer(0.45)
	timer.timeout.connect(func():
		if is_inside_tree() and not player_dead:
			if event_id == "floor5_intro":
				_play_floor5_stage1_nereus_intro()
			else:
				_run_story_event(event_id)
	)


func _run_story_event(event_id: String, on_finished: Callable = Callable(), force_play: bool = false) -> bool:
	if event_id.is_empty() or STORY_EVENT_TRIGGER_SCENE == null:
		return false
	if not force_play and is_instance_valid(LobbyProgressState) and LobbyProgressState.has_triggered_event(event_id):
		return false

	var trigger: Area2D = STORY_EVENT_TRIGGER_SCENE.instantiate() as Area2D
	if trigger == null:
		return false
	trigger.set("event_id", event_id)
	trigger.set("trigger_once", not force_play)
	trigger.set("auto_trigger_on_enter", false)
	add_child(trigger)

	if trigger.has_signal("event_finished"):
		trigger.connect("event_finished", func(_eid: String):
			if is_instance_valid(trigger):
				trigger.queue_free()
			if on_finished.is_valid():
				on_finished.call()
		, CONNECT_ONE_SHOT)

	var started: bool = trigger.has_method("trigger_event") and bool(trigger.call("trigger_event", event_id))
	if not started:
		trigger.queue_free()
		return false
	return true


func show_level_win_popup() -> void:
	if _active_win_popup and is_instance_valid(_active_win_popup):
		return
	var active_lvl := _get_active_level()
	var total_lvls := StageManager.TOTAL_LEVELS if is_instance_valid(StageManager) else 5

	# Lantai 5 pertama kali langsung menuju Ruang Epilog -> Cutscene Ending -> TAMAT -> Credits -> Victory Screen.
	# Setelah pernah melihat ending (ending_completed == true), replay Lantai 5 menampilkan Win Pop-Up biasa.
	var has_completed_ending := is_instance_valid(LobbyProgressState) and LobbyProgressState.ending_completed
	if active_lvl >= total_lvls and not has_completed_ending:
		if is_instance_valid(StageManager):
			StageManager.complete_stage(stage_id)
		return

	# Lantai 2-5 hanya terbuka setelah menyerahkan item clue Boss ke Finn di Lobby
	if is_instance_valid(StageManager):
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
	var needs_finn_delivery := is_instance_valid(LobbyProgressState) and LobbyProgressState.has_pending_lore_for_finn()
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
			"needs_finn_delivery": needs_finn_delivery,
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

	# Relief cahaya sinematik untuk Lantai 3 (Amethyst Cavern) saat ancaman selesai & pintu terbuka
	var darkness := get_node_or_null("FloorDarkness")
	if darkness and darkness.has_method("trigger_stage_clear_relief"):
		var exit_pos := exit_portal.global_position if exit_portal else Vector2(0.0, -650.0)
		darkness.call("trigger_stage_clear_relief", stage_id >= StageManager.TOTAL_STAGES, exit_pos)

	# Berikan pemulihan HP & bonus Stage Clear Pearls setelah Stage 1 & 2
	var stage_pearl_bonus := 0
	if stage_id < StageManager.TOTAL_STAGES:
		_grant_stage_clear_supply_reward(true)
		if is_instance_valid(GameState):
			var active_lvl := _get_active_level()
			var base_clear_pearls := (25 if stage_id == 1 else 35) * active_lvl
			stage_pearl_bonus = GameState.scale_currency(base_clear_pearls)
			GameState.add_currency(stage_pearl_bonus)

	var supply_hp := (GameState.STAGE_CLEAR_HEAL_HP + GameState.get_stage_clear_heal_bonus()) if is_instance_valid(GameState) else 2
	var clear_msg := ""
	var banner_title := "=== STAGE %d SELESAI! ===" % stage_id
	var banner_sub := "Bonus Clear: +%d HP & +%d Pearls! — Menuju Utara [E]" % [supply_hp, stage_pearl_bonus]
	if stage_id < StageManager.TOTAL_STAGES:
		var next_stage := stage_id + 1
		clear_msg = "Pintu terbuka [E]"
		if next_stage == StageManager.TOTAL_STAGES:
			banner_sub = "Persiapan Boss: +%d HP & +%d Pearls! — Menuju Utara [E]" % [supply_hp, stage_pearl_bonus]
	elif _get_active_level() >= StageManager.TOTAL_LEVELS:
		var has_ended := is_instance_valid(LobbyProgressState) and LobbyProgressState.ending_completed
		if has_ended:
			clear_msg = "Ke Lobby [E]"
			banner_title = "=== LEVEL 5 SELESAI! ==="
			banner_sub = "Pintu ke Lobby TERBUKA — Menuju Utara [E]"
		else:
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

	# Catat percobaan pertama Stage 1 selesai (kalah) agar saat kembali ke Lobby langsung dikenalkan Shelly oleh Finn
	if is_instance_valid(GameState) and not GameState.first_stage_run_done:
		GameState.mark_first_stage_run_done("lose")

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
