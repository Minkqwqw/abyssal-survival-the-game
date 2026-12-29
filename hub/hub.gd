extends Node2D

# View-Box (Camera2D) limits matching the 2880 x 1620 scaled Lobby Map (1344x756 * 2.1429)
const VIEWBOX_LEFT: int = -1440
const VIEWBOX_RIGHT: int = 1440
const VIEWBOX_TOP: int = -810
const VIEWBOX_BOTTOM: int = 810

@export var shop_menu_scene: PackedScene = preload("res://ui/shop_menu/shop_menu.tscn")
@export var profile_menu_scene: PackedScene = preload("res://ui/profile_menu/profile_menu.tscn")
@export var pause_menu_scene: PackedScene = preload("res://ui/pause_menu/pause_menu.tscn")
@export var options_menu_scene: PackedScene = preload("res://ui/options_menu/options_menu.tscn")
@export var dialogue_box_scene: PackedScene = preload("res://prologue/dialogue_box.tscn")

@onready var spawn_point: Marker2D = get_node_or_null("SpawnPoint")
@onready var player: CharacterBody2D = get_node_or_null("Player")
@onready var hud: CanvasLayer = get_node_or_null("HUD")
@onready var checkpoint_label: Label = get_node_or_null("HUD/CheckpointLabel")
@onready var help_label: Label = get_node_or_null("HUD/HelpLabel")
@onready var menu_btn: TextureButton = get_node_or_null("HUD/MenuButton")
@onready var profile_btn: TextureButton = get_node_or_null("HUD/ProfileButton")
@onready var lab_door_area: Area2D = get_node_or_null("LabElevatorDoor")
@onready var lab_door_prompt: Label = get_node_or_null("LabElevatorDoor/PromptLabel")
@onready var reactor_area: Area2D = get_node_or_null("ReactorZone")
@onready var reactor_prompt: Label = get_node_or_null("ReactorZone/PromptLabel")
@onready var reactor_glow: Polygon2D = get_node_or_null("ReactorZone/ReactorPulseGlow")
@onready var upgrade_glow: Polygon2D = get_node_or_null("UpgradeStation/TechPulseGlow")
@onready var upgrade_station: Area2D = get_node_or_null("UpgradeStation")
@onready var npc_upgrade_spot: Marker2D = get_node_or_null("NPC_UpgradeSpot")
@onready var npc_shop_spot: Marker2D = get_node_or_null("NPC_ShopSpot")
@onready var finn_npc: Node2D = get_node_or_null("NPC_UpgradeSpot/FinnNPC")
@onready var shelly_npc: Node2D = get_node_or_null("NPC_ShopSpot/ShellyNPC")
@onready var shop_title_label: Label = get_node_or_null("ReactorZone/TitleLabel")

var _player_at_lab_door: bool = false
var _player_at_reactor: bool = false
var _entering_elevator: bool = false
var _intro_dialogue_active: bool = false
var _pulse_time: float = 0.0
var _active_shop_menu: Node = null
var _active_upgrade_menu: Node = null
var _active_profile_menu: Node = null
var _active_pause_menu: Node = null
var _active_options_menu: Node = null
var _active_dialogue_box: Node = null
var _modal_lock_applied: bool = false


func _ready() -> void:
	var hub_bgm := get_node_or_null("HubBGM") as AudioStreamPlayer
	if hub_bgm and is_instance_valid(BgmManager):
		BgmManager.play_from_node(hub_bgm)

	if player:
		if "can_shoot" in player:
			player.can_shoot = false
		if "enable_combat_slow" in player:
			player.enable_combat_slow = false
		if "lobby_speed_multiplier" in player:
			player.lobby_speed_multiplier = 1.45
		if spawn_point:
			player.global_position = spawn_point.global_position
		_configure_player_viewbox()
		if player.has_signal("health_changed") and not player.health_changed.is_connected(_on_player_health_changed):
			player.health_changed.connect(_on_player_health_changed)

	if menu_btn:
		menu_btn.pressed.connect(_on_menu_pressed)
	if profile_btn:
		profile_btn.pressed.connect(_toggle_profile_menu)

	if lab_door_area:
		lab_door_area.body_entered.connect(_on_lab_door_body_entered)
		lab_door_area.body_exited.connect(_on_lab_door_body_exited)
	if lab_door_prompt:
		lab_door_prompt.visible = false

	if reactor_area:
		reactor_area.body_entered.connect(_on_reactor_body_entered)
		reactor_area.body_exited.connect(_on_reactor_body_exited)
	if reactor_prompt:
		reactor_prompt.visible = false

	# Sembunyikan label penanda area NPC secara otomatis bila sprite/scene NPC sudah dipasang di dalamnya
	for spot in [npc_upgrade_spot, npc_shop_spot]:
		if spot and spot.get_child_count() > 1:
			var badge := spot.get_node_or_null("SpotBadge") as CanvasItem
			if badge:
				badge.visible = false

	if is_instance_valid(StageManager):
		if not StageManager.stage_unlocked.is_connected(_on_progress_updated):
			StageManager.stage_unlocked.connect(_on_progress_updated)
		if StageManager.has_signal("level_unlocked") and not StageManager.level_unlocked.is_connected(_on_progress_updated):
			StageManager.level_unlocked.connect(_on_progress_updated)

	if is_instance_valid(GameState) and not GameState.currency_changed.is_connected(_on_currency_changed):
		GameState.currency_changed.connect(_on_currency_changed)
	if is_instance_valid(GameState) and not GameState.difficulty_changed.is_connected(_on_difficulty_changed):
		GameState.difficulty_changed.connect(_on_difficulty_changed)
	if is_instance_valid(LobbyProgressState):
		if not LobbyProgressState.floor_unlocked.is_connected(_on_progress_updated):
			LobbyProgressState.floor_unlocked.connect(_on_progress_updated)
		if not LobbyProgressState.lore_item_delivered.is_connected(_on_lore_delivered_updated):
			LobbyProgressState.lore_item_delivered.connect(_on_lore_delivered_updated)
		if not LobbyProgressState.lore_item_collected.is_connected(_on_lore_collected_updated):
			LobbyProgressState.lore_item_collected.connect(_on_lore_collected_updated)

	_apply_lobby_progression_state()
	_update_hud()
	_refresh_npc_ambient_quotes()

	if is_instance_valid(GameState) and GameState.first_stage_run_done and not GameState.shelly_introduced:
		call_deferred("_start_shelly_intro_event")


func _refresh_npc_ambient_quotes() -> void:
	var fl := 1
	if is_instance_valid(LobbyProgressState):
		fl = clampi(LobbyProgressState.current_unlocked_floor, 1, 5)
	elif is_instance_valid(StageManager):
		fl = clampi(StageManager.max_unlocked_level, 1, 5)

	var finn_quotes := {
		1: "Hati-hati di Sunken Bio-Lab, Opus! Aku siap membantumu bersiap.",
		2: "Crimson Reef punya arus aneh... bawa senjata terbaikmu!",
		3: "Amethyst Cavern sangat gelap. Waspadai serangan dari bayangan!",
		4: "Limbah hijau di Biohazard Dump mengikis logam... jaga jarak, Opus!",
		5: "Fasilitas utama ada di bawah sana... bawa pulang Octa dengan selamat!",
	}
	var shelly_quotes := {
		1: "Butuh perlengkapan tempur? Gudang ini siap mendukung penyelamanmu.",
		2: "Dua ubur-ubur besar? Pastikan perlengkapanmu cukup untuk menembus arusnya.",
		3: "Banyak makhluk tidak pernah kembali sama setelah masuk gua di bawah sana...",
		4: "Catatan penelitian itu makin mencurigakan. Persiapkan dirimu sebaik mungkin.",
		5: "Ini penyelaman terakhirmu, Opus. Ambil semua perlengkapan yang kau butuhkan!",
	}
	if finn_npc and finn_npc.has_method("set_ambient_quote"):
		finn_npc.call("set_ambient_quote", String(finn_quotes.get(fl, "")))
	if shelly_npc and shelly_npc.has_method("set_ambient_quote"):
		shelly_npc.call("set_ambient_quote", String(shelly_quotes.get(fl, "")))


func _process(delta: float) -> void:
	_pulse_time += delta
	if reactor_glow:
		reactor_glow.color.a = 0.14 + 0.06 * sin(_pulse_time * 2.4)
	if upgrade_glow:
		upgrade_glow.color.a = 0.12 + 0.06 * sin(_pulse_time * 3.0 + 1.2)
	if lab_door_prompt and lab_door_prompt.visible:
		lab_door_prompt.position.y = 66.0 + sin(_pulse_time * 4.5) * 3.0
	if reactor_prompt and reactor_prompt.visible:
		reactor_prompt.position.y = 116.0 + sin(_pulse_time * 4.5) * 3.0


func _configure_player_viewbox() -> void:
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


func _input(event: InputEvent) -> void:
	if _intro_dialogue_active or _is_finn_lore_dialogue_active():
		return
	if event.is_action_pressed("inventory"):
		if not (_active_pause_menu and is_instance_valid(_active_pause_menu)):
			_toggle_profile_menu()
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _intro_dialogue_active or _is_finn_lore_dialogue_active():
		return
	if event.is_action_pressed("ui_cancel"):
		if _active_profile_menu and is_instance_valid(_active_profile_menu) and not _active_profile_menu.is_queued_for_deletion():
			_close_profile_menu()
			get_viewport().set_input_as_handled()
			return
		if _active_shop_menu and is_instance_valid(_active_shop_menu) and not _active_shop_menu.is_queued_for_deletion():
			_close_shop_menu()
			get_viewport().set_input_as_handled()
			return
		if _active_upgrade_menu and is_instance_valid(_active_upgrade_menu) and not _active_upgrade_menu.is_queued_for_deletion():
			close_upgrade_menu()
			get_viewport().set_input_as_handled()
			return
		if _active_pause_menu and is_instance_valid(_active_pause_menu) and not _active_pause_menu.is_queued_for_deletion():
			return
		_open_lobby_menu()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("interact"):
		if is_any_modal_open():
			return
		if _player_at_lab_door and not _entering_elevator:
			_entering_elevator = true
			get_viewport().set_input_as_handled()
			StageManager.open_elevator_loading()
		elif _player_at_reactor:
			_toggle_shop_menu()
			get_viewport().set_input_as_handled()


func is_any_modal_open() -> bool:
	return (
		(_active_shop_menu != null and is_instance_valid(_active_shop_menu) and not _active_shop_menu.is_queued_for_deletion())
		or (_active_upgrade_menu != null and is_instance_valid(_active_upgrade_menu) and not _active_upgrade_menu.is_queued_for_deletion())
		or (_active_profile_menu != null and is_instance_valid(_active_profile_menu) and not _active_profile_menu.is_queued_for_deletion())
		or (_active_pause_menu != null and is_instance_valid(_active_pause_menu) and not _active_pause_menu.is_queued_for_deletion())
	)


func _sync_player_modal_lock() -> void:
	if not is_inside_tree():
		return
	var any_open := is_any_modal_open()
	if any_open == _modal_lock_applied:
		return
	_modal_lock_applied = any_open
	if player and is_instance_valid(player) and player.has_method("set_cutscene_lock"):
		player.set_cutscene_lock(any_open)


func register_upgrade_menu(menu: Node) -> void:
	_close_shop_menu()
	_close_profile_menu()
	if _active_upgrade_menu and is_instance_valid(_active_upgrade_menu) and _active_upgrade_menu != menu:
		_active_upgrade_menu.queue_free()
	_active_upgrade_menu = menu
	if menu and is_instance_valid(menu):
		menu.tree_exited.connect(func():
			if _active_upgrade_menu == menu:
				_active_upgrade_menu = null
			call_deferred("_sync_player_modal_lock")
		)
	_sync_player_modal_lock()


func close_upgrade_menu() -> void:
	if _active_upgrade_menu and is_instance_valid(_active_upgrade_menu):
		_active_upgrade_menu.queue_free()
	_active_upgrade_menu = null
	_sync_player_modal_lock()


func _on_menu_pressed() -> void:
	_open_lobby_menu()


func _open_lobby_menu() -> void:
	if _active_pause_menu and is_instance_valid(_active_pause_menu) and not _active_pause_menu.is_queued_for_deletion():
		return
	_close_shop_menu()
	_close_profile_menu()
	close_upgrade_menu()
	if _active_options_menu and is_instance_valid(_active_options_menu):
		_active_options_menu.queue_free()
		_active_options_menu = null
	if pause_menu_scene:
		var menu := pause_menu_scene.instantiate()
		_active_pause_menu = menu
		if "in_lobby" in menu:
			menu.in_lobby = true
		menu.tree_exited.connect(func():
			if _active_pause_menu == menu:
				_active_pause_menu = null
			call_deferred("_sync_player_modal_lock")
		)
		add_child(menu)
		_sync_player_modal_lock()


func _on_lab_door_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_at_lab_door = true
		if lab_door_prompt:
			lab_door_prompt.visible = true


func _on_lab_door_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_at_lab_door = false
		if lab_door_prompt:
			lab_door_prompt.visible = false


func _on_reactor_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_at_reactor = true
		if reactor_prompt:
			reactor_prompt.modulate = Color(1.0, 0.92, 0.52, 1.0)
			reactor_prompt.visible = true
		_update_reactor_prompt()


func _on_reactor_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_at_reactor = false
		_close_shop_menu()
		if reactor_prompt:
			reactor_prompt.visible = false


func _is_shop_unlocked() -> bool:
	if is_instance_valid(GameState) and GameState.has_method("is_shop_unlocked"):
		return GameState.is_shop_unlocked()
	return true


func _apply_lobby_progression_state() -> void:
	var unlocked := _is_shop_unlocked()
	var shelly_present := unlocked or (is_instance_valid(GameState) and GameState.first_stage_run_done)

	if shelly_npc:
		shelly_npc.visible = shelly_present
	if reactor_glow:
		reactor_glow.visible = unlocked
	if upgrade_glow:
		upgrade_glow.visible = unlocked
	if shop_title_label:
		shop_title_label.text = "ABYSSAL BATTLE SHOP" if unlocked else "ABYSSAL BATTLE SHOP (TERKUNCI)"


func _start_shelly_intro_event() -> void:
	if _intro_dialogue_active or dialogue_box_scene == null:
		return
	_intro_dialogue_active = true
	if player:
		if player.has_method("set_cutscene_lock"):
			player.set_cutscene_lock(true)
		elif "can_move" in player:
			player.can_move = false

	if finn_npc and finn_npc.has_method("play_story_anim"):
		finn_npc.play_story_anim("waving")
	if shelly_npc:
		shelly_npc.visible = true
		if shelly_npc.has_method("play_story_anim"):
			shelly_npc.play_story_anim("trading")

	var outcome := GameState.first_run_outcome if is_instance_valid(GameState) else ""
	var outcome_event_id := "s1_first_win" if outcome == "win" else "s1_first_lose"

	var lines: Array[Dictionary] = []
	if is_instance_valid(LoreDatabase):
		lines.append_array(LoreDatabase.get_event_dialogue(outcome_event_id))
		lines.append_array(LoreDatabase.get_event_dialogue("lobby_shelly"))

	if lines.is_empty():
		_on_shelly_intro_finished()
		return

	_active_dialogue_box = dialogue_box_scene.instantiate()
	add_child(_active_dialogue_box)
	if _active_dialogue_box.has_signal("dialogue_finished"):
		_active_dialogue_box.dialogue_finished.connect(_on_shelly_intro_finished, CONNECT_ONE_SHOT)
	if _active_dialogue_box.has_method("start_dialogue"):
		_active_dialogue_box.start_dialogue(lines)


func _on_shelly_intro_finished() -> void:
	_intro_dialogue_active = false
	if _active_dialogue_box and is_instance_valid(_active_dialogue_box):
		_active_dialogue_box.queue_free()
	_active_dialogue_box = null

	if is_instance_valid(GameState):
		GameState.shelly_introduced = true
	if is_instance_valid(SaveManager):
		SaveManager.save_game()

	if finn_npc and finn_npc.has_method("clear_story_anim"):
		finn_npc.clear_story_anim()
	if shelly_npc and shelly_npc.has_method("clear_story_anim"):
		shelly_npc.clear_story_anim()
	if player:
		if player.has_method("set_cutscene_lock"):
			player.set_cutscene_lock(false)
		elif "can_move" in player:
			player.can_move = true
	if is_instance_valid(SfxManager):
		SfxManager.play("stage_clear", -9.0, 1.0, 1.06)

	_apply_lobby_progression_state()
	if upgrade_station and upgrade_station.has_method("refresh_finn_indicator"):
		upgrade_station.refresh_finn_indicator()
	if _player_at_reactor:
		_update_reactor_prompt()
	_update_hud()


func _update_reactor_prompt() -> void:
	if reactor_prompt == null:
		return
	if not _is_shop_unlocked():
		reactor_prompt.modulate = Color(1.0, 0.56, 0.42, 1.0)
		reactor_prompt.text = "Toko Terkunci — Masuk Lift Lab [E] & selesaikan Stage 1 dulu!"
		return
	reactor_prompt.modulate = Color(1.0, 0.92, 0.52, 1.0)
	var coins := GameState.currency if is_instance_valid(GameState) else 0
	reactor_prompt.text = "[E] Shelly — Abyssal Battle Shop  •  Pearls: %d" % coins


func _toggle_shop_menu() -> void:
	if not _is_shop_unlocked():
		if is_instance_valid(SfxManager):
			SfxManager.play("empty_click", -10.0, 0.92, 1.0)
		_update_reactor_prompt()
		return
	if _active_shop_menu and is_instance_valid(_active_shop_menu) and not _active_shop_menu.is_queued_for_deletion():
		_close_shop_menu()
	elif shop_menu_scene:
		_close_profile_menu()
		close_upgrade_menu()
		var menu := shop_menu_scene.instantiate()
		_active_shop_menu = menu
		menu.tree_exited.connect(func():
			if _active_shop_menu == menu:
				_active_shop_menu = null
			call_deferred("_sync_player_modal_lock")
		)
		get_tree().current_scene.add_child(menu)
		_sync_player_modal_lock()

func _close_shop_menu() -> void:
	if _active_shop_menu and is_instance_valid(_active_shop_menu):
		_active_shop_menu.queue_free()
	_active_shop_menu = null
	_sync_player_modal_lock()


func _toggle_profile_menu() -> void:
	if _active_profile_menu and is_instance_valid(_active_profile_menu) and not _active_profile_menu.is_queued_for_deletion():
		_close_profile_menu()
	elif profile_menu_scene:
		_close_shop_menu()
		close_upgrade_menu()
		var menu := profile_menu_scene.instantiate()
		_active_profile_menu = menu
		menu.tree_exited.connect(func():
			if _active_profile_menu == menu:
				_active_profile_menu = null
			call_deferred("_sync_player_modal_lock")
		)
		add_child(menu)
		_sync_player_modal_lock()


func _close_profile_menu() -> void:
	if _active_profile_menu and is_instance_valid(_active_profile_menu):
		_active_profile_menu.queue_free()
	_active_profile_menu = null
	_sync_player_modal_lock()


func _on_difficulty_changed(_new_difficulty: int) -> void:
	if _player_at_reactor:
		_update_reactor_prompt()
	_update_hud()


func _on_player_health_changed(_new_health: int) -> void:
	_update_hud()


func _on_progress_updated(_val: int) -> void:
	_update_hud()


func _on_currency_changed(_new_currency: int) -> void:
	if _player_at_reactor:
		_update_reactor_prompt()
	_update_hud()


func _is_finn_lore_dialogue_active() -> bool:
	return upgrade_station != null and upgrade_station.has_method("is_lore_dialogue_active") and bool(upgrade_station.is_lore_dialogue_active())


func _on_lore_delivered_updated(_item_id: String, _unlocked_floor: int) -> void:
	_update_hud()
	_refresh_npc_ambient_quotes()


func _on_lore_collected_updated(_item_id: String) -> void:
	_update_hud()


func _update_hud() -> void:
	var coins := GameState.currency if is_instance_valid(GameState) else 0
	var max_lvl := LobbyProgressState.current_unlocked_floor if is_instance_valid(LobbyProgressState) else (StageManager.max_unlocked_level if "max_unlocked_level" in StageManager else StageManager.max_unlocked_stage)
	var total_lvl := StageManager.TOTAL_LEVELS if "TOTAL_LEVELS" in StageManager else StageManager.TOTAL_STAGES
	var diff_name := GameState.get_difficulty_name() if is_instance_valid(GameState) else "NORMAL"

	if hud and hud.has_method("set_health"):
		var cur_hp: int = int(player.get("health")) if player else 5
		var max_hp: int = int(player.get("max_health")) if player else 5
		hud.set_health(cur_hp, max_hp)
	if hud and hud.has_method("set_pearls"):
		hud.set_pearls(coins)
	if hud and hud.has_method("set_depth_timer"):
		hud.set_depth_timer(0.0, 0)
	if hud and hud.has_method("set_stage_info"):
		hud.set_stage_info("LOBBY • %s" % diff_name)
	if hud and hud.has_method("set_objective"):
		if _is_shop_unlocked() and is_instance_valid(LobbyProgressState) and LobbyProgressState.has_pending_lore_for_finn():
			hud.set_objective("TEMUI FINN (!) di Upgrade Station [E] untuk menyerahkan item clue Boss & buka Lantai berikutnya!", "alert")
		elif _is_shop_unlocked():
			hud.set_objective("[WASD] Gerak  •  [E] Interaksi (Lift / Shop Shelly / Upgrade Finn)  •  [TAB] Inventaris", "default")
		else:
			hud.set_objective("MISI PERTAMA: Dekati Lift Lab di utara & tekan [E] untuk masuk ke Stage 1! (Toko terbuka setelah kembali)", "alert")

	if checkpoint_label:
		checkpoint_label.text = "Progres: Level %d / %d Terbuka   |   Pearls: %d" % [
			max_lvl,
			total_lvl,
			coins
		]
