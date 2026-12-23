class_name BaseStage
extends Node2D

signal arena_entered

const VIEWBOX_LEFT: int = -1101
const VIEWBOX_RIGHT: int = 1101
const VIEWBOX_TOP: int = -614
const VIEWBOX_BOTTOM: int = 614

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

@export_group("Background Music Settings")
@export var bgm_volume_db: float = -15.0

@export_group("UI Menus")
@export var pause_menu_scene: PackedScene = preload("res://ui/pause_menu/pause_menu.tscn")
@export var options_menu_scene: PackedScene = preload("res://ui/options_menu/options_menu.tscn")
@export var death_screen_scene: PackedScene = preload("res://ui/death_screen/death_screen.tscn")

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
var _active_options_menu: Node = null
var _local_elapsed_seconds: float = 0.0
var _last_displayed_second: int = -1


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
		if exit_portal.has_method("set_exit_unlocked"):
			exit_portal.set_exit_unlocked(false)
		else:
			exit_portal._update_visuals()

	_set_objective_text("Defeat all enemies in the area!", "default")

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
	if spawner:
		# Jika spawner menggunakan enemy_scene_list (sistem baru), skip scaling lama
		var uses_new_system: bool = "enemy_scene_list" in spawner and not spawner.enemy_scene_list.is_empty()
		if not uses_new_system:
			if active_level > 1 and "enemy_count" in spawner:
				spawner.enemy_count += (active_level - 1) * 3
			if active_level > 1 and "max_enemies" in spawner:
				spawner.max_enemies += (active_level - 1) * 3
		spawner.stage_cleared.connect(_on_waves_cleared)
	else:
		_on_waves_cleared()

	_setup_trigger_line()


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
	var lvl_title := StageManager.get_level_title(lvl) if is_instance_valid(StageManager) else ("Level %d" % lvl)
	var diff_name: String = GameState.get_difficulty_name() if is_instance_valid(GameState) else "NORMAL"
	var god_tag := "  [GOD MODE]" if (is_instance_valid(GameState) and GameState.god_mode) else ""
	var header_text := "%s  —  Stage %d / %d  [%s]%s" % [lvl_title, stage_id, StageManager.TOTAL_STAGES, diff_name, god_tag]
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


func start_combat() -> void:
	if combat_active:
		return
	combat_active = true
	arena_entered.emit()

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
				if pt.x >= 40.0 and pt.x <= 180.0 and pt.y > 250.0 and pt.y < spawn_point.position.y:
					if pt.y < min_y:
						min_y = pt.y
						found_x = pt.x
			if min_y < 9000.0:
				trigger_line_y = min_y
				_trigger_neck_x = found_x
				found_opening = true

		if not found_opening:
			trigger_line_y = spawn_point.position.y - 60.0
			_trigger_neck_x = 96.0

	if show_trigger_line_visual:
		_create_trigger_line_visual()


func _create_trigger_line_visual() -> void:
	if _trigger_line_node != null or combat_active:
		return
	_trigger_line_node = Line2D.new()
	_trigger_line_node.name = "TriggerLineVisual"
	_trigger_line_node.width = 4.0
	_trigger_line_node.default_color = Color(1.0, 0.82, 0.25, 0.85)
	var half_w := _trigger_neck_x + 10.0
	_trigger_line_node.points = PackedVector2Array([
		Vector2(-half_w, trigger_line_y),
		Vector2(half_w, trigger_line_y)
	])
	_trigger_line_node.z_index = 10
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

	_set_objective_text("WARNING: Stage 3 Boss Approaching! Defeat the Boss!", "alert")

	var boss := boss_scene.instantiate()
	add_child(boss)

	if boss_spawn_point:
		boss.global_position = boss_spawn_point.global_position
	else:
		boss.global_position = Vector2(0, -120)

	if boss.has_signal("boss_died"):
		boss.boss_died.connect(_on_boss_died)


func _on_boss_died() -> void:
	if is_instance_valid(GameState):
		var lvl_mult: int = maxi(1, StageManager.current_level_id if is_instance_valid(StageManager) else 1)
		GameState.add_currency(GameState.scale_currency(15 * stage_id * lvl_mult))
	_unlock_exit_portal()


func _unlock_exit_portal() -> void:
	if exit_portal and exit_portal.has_method("set_exit_unlocked"):
		exit_portal.set_exit_unlocked(true)

	var clear_msg := ""
	if stage_id < StageManager.TOTAL_STAGES:
		clear_msg = "Stage Cleared! Approach North Exit Door (2-5m) & Press [E] to Stage %d" % (stage_id + 1)
	elif _get_active_level() >= StageManager.TOTAL_LEVELS:
		clear_msg = "Final Boss Defeated! Approach North Exit Door (2-5m) & Press [E] to Finish Expedition"
	else:
		clear_msg = "Level Complete! Approach North Exit Door (2-5m) & Press [E] to Return to Lobby"
	_set_objective_text(clear_msg, "selected")

	if ResourceLoader.exists(STAGE_CLEAR_UI_PATH):
		var clear_scene := load(STAGE_CLEAR_UI_PATH) as PackedScene
		if clear_scene:
			var clear_ui := clear_scene.instantiate()
			add_child(clear_ui)


func _on_player_health_changed(new_health: int) -> void:

	# Simpan HP terbaru ke GameState
	if is_instance_valid(GameState):
		GameState.player_current_health = maxi(new_health, 0)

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

	if stage_bgm and stage_bgm.playing:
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
	if stage_bgm == null:
		push_warning("BaseStage: Node StageBGM tidak ditemukan!")
		return

	# Hentikan musik sebelumnya.
	stage_bgm.stop()

	var selected_bgm: AudioStream = null

	# Pilih musik berdasarkan Level.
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

	# Atur dan mainkan musik.
	stage_bgm.stream = selected_bgm
	stage_bgm.bus = &"Music"
	stage_bgm.volume_db = bgm_volume_db
	stage_bgm.play()

	print("Playing BGM: Level ", active_level)
