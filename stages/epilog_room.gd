extends Node2D

# ============================================================
# MINI-MAP KHUSUS EPILOG (epilog_room.tscn)
# ============================================================
# Ruangan kecil dan hening di balik ruang utama Lantai 5.
# Opus masuk sambil membawa Research Tag milik Octa & Obat / Formula,
# mengucapkan monolog EPI_TAG_01, lalu mendekati Kapsul Medis untuk
# 1x Press [E] Masukkan Obat -> Cutscene -> Hard Cut to Black (STOP).
# ============================================================

const PLAYER_SCENE: PackedScene = preload("res://player/player.tscn")
const EPILOG_CAPSULE_SCENE: PackedScene = preload("res://stages/epilog_capsule.tscn")
const HUD_SCENE: PackedScene = preload("res://ui/hud/hud.tscn")
const DIALOGUE_BOX_SCENE: PackedScene = preload("res://prologue/dialogue_box.tscn")

const ROOM_HALF_W: float = 420.0
const ROOM_HALF_H: float = 290.0

var _player: CharacterBody2D = null
var _hud: CanvasLayer = null
var _capsule: Area2D = null
var _fade_rect: ColorRect = null
var _elapsed: float = 0.0
var _motes: Array[Dictionary] = []


func _ready() -> void:
	# Suasana hening: hentikan BGM tempur, biarkan hanya ambience bawah air yang sangat lirih
	if is_instance_valid(BgmManager):
		BgmManager.stop_bgm()
		if BgmManager.has_method("set_ambience_enabled"):
			BgmManager.set_ambience_enabled(true)

	for i in range(26):
		_motes.append({
			"pos": Vector2(randf_range(-ROOM_HALF_W, ROOM_HALF_W), randf_range(-ROOM_HALF_H, ROOM_HALF_H)),
			"vy": randf_range(-16.0, -6.0),
			"r": randf_range(1.8, 4.0),
			"phase": randf_range(0.0, TAU),
		})

	_build_walls()
	_spawn_capsule()
	_spawn_player()
	_setup_hud_and_fade()
	queue_redraw()
	call_deferred("_play_entry_sequence")


func _build_walls() -> void:
	var walls := StaticBody2D.new()
	walls.name = "RoomWalls"
	walls.collision_layer = 1
	walls.collision_mask = 0
	add_child(walls)

	var thick := 48.0
	var defs := [
		[Vector2(0.0, -ROOM_HALF_H - thick * 0.5), Vector2(ROOM_HALF_W * 2.0 + thick * 2.0, thick)],
		[Vector2(0.0, ROOM_HALF_H + thick * 0.5), Vector2(ROOM_HALF_W * 2.0 + thick * 2.0, thick)],
		[Vector2(-ROOM_HALF_W - thick * 0.5, 0.0), Vector2(thick, ROOM_HALF_H * 2.0 + thick * 2.0)],
		[Vector2(ROOM_HALF_W + thick * 0.5, 0.0), Vector2(thick, ROOM_HALF_H * 2.0 + thick * 2.0)],
	]
	for d in defs:
		var cs := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = d[1]
		cs.shape = rect
		cs.position = d[0]
		walls.add_child(cs)


func _spawn_capsule() -> void:
	_capsule = EPILOG_CAPSULE_SCENE.instantiate() as Area2D
	if _capsule:
		_capsule.global_position = Vector2(0.0, -140.0)
		if _capsule.has_signal("epilog_completed"):
			_capsule.connect("epilog_completed", _on_epilog_completed, CONNECT_ONE_SHOT)
		add_child(_capsule)


func _spawn_player() -> void:
	_player = PLAYER_SCENE.instantiate() as CharacterBody2D
	if _player == null:
		return
	_player.global_position = Vector2(0.0, 200.0)
	if "can_shoot" in _player:
		_player.can_shoot = false
	if "can_dash" in _player:
		_player.can_dash = false
	if "enable_combat_slow" in _player:
		_player.enable_combat_slow = false
	if "lobby_speed_multiplier" in _player:
		_player.lobby_speed_multiplier = 0.82
	add_child(_player)

	if _player.has_method("set_weapon_equipped_visible"):
		_player.set_weapon_equipped_visible(false)

	var cam := _player.get_node_or_null("Camera2D") as Camera2D
	if cam:
		cam.limit_left = -720
		cam.limit_right = 720
		cam.limit_top = -460
		cam.limit_bottom = 460
		cam.limit_smoothed = true
		cam.position_smoothing_enabled = true


func _setup_hud_and_fade() -> void:
	_hud = HUD_SCENE.instantiate()
	add_child(_hud)
	if _hud.has_method("set_stage_info"):
		_hud.set_stage_info("EPILOG — RUANG KAPSUL MEDIS")
	if _hud.has_method("set_pearls") and is_instance_valid(GameState):
		_hud.set_pearls(GameState.currency)
	if _hud.has_method("set_depth_timer"):
		_hud.set_depth_timer(0.0, 2000)
	if _hud.has_method("set_health") and _player:
		_hud.set_health(int(_player.get("health")), int(_player.get("max_health")))
	if _hud.has_method("set_objective"):
		_hud.set_objective("", "default")

	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 50
	add_child(fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	fade_layer.add_child(_fade_rect)


func _play_entry_sequence() -> void:
	if _player and _player.has_method("set_cutscene_lock"):
		_player.set_cutscene_lock(true)

	if _fade_rect:
		var tw := create_tween()
		tw.tween_property(_fade_rect, "color:a", 0.0, 0.85)
		await tw.finished

	var lines: Array[Dictionary] = LoreDatabase.get_event_dialogue("epilog_monologue") if is_instance_valid(LoreDatabase) else []
	if not lines.is_empty() and DIALOGUE_BOX_SCENE:
		var dlg := DIALOGUE_BOX_SCENE.instantiate()
		add_child(dlg)
		if dlg.has_signal("dialogue_finished"):
			dlg.connect("dialogue_finished", func():
				if is_instance_valid(dlg):
					dlg.queue_free()
				_unlock_epilog_walk()
			, CONNECT_ONE_SHOT)
		if dlg.has_method("start_dialogue"):
			dlg.call("start_dialogue", lines)
			return

	_unlock_epilog_walk()


func _unlock_epilog_walk() -> void:
	if _player and _player.has_method("set_cutscene_lock"):
		_player.set_cutscene_lock(false)
	if _hud and _hud.has_method("set_objective"):
		_hud.set_objective("Dekati Kapsul Medis di depan & tekan [E] Masukkan Obat", "selected")


func _on_epilog_completed() -> void:
	if is_instance_valid(StageManager):
		StageManager.save_progress()
		StageManager.open_victory_screen()
	else:
		get_tree().change_scene_to_file("res://ui/victory_screen/victory_screen.tscn")


func _process(delta: float) -> void:
	_elapsed += delta
	for m in _motes:
		var p: Vector2 = m["pos"]
		p.y += float(m["vy"]) * delta
		if p.y < -ROOM_HALF_H:
			p.y = ROOM_HALF_H
			p.x = randf_range(-ROOM_HALF_W, ROOM_HALF_W)
		m["pos"] = p
	queue_redraw()


func _draw() -> void:
	# Deep abyssal void outside chamber
	draw_rect(Rect2(-1200.0, -800.0, 2400.0, 1600.0), Color(0.012, 0.018, 0.032, 1.0), true)

	# Quiet sterile steel chamber floor
	var floor_rect := Rect2(-ROOM_HALF_W, -ROOM_HALF_H, ROOM_HALF_W * 2.0, ROOM_HALF_H * 2.0)
	draw_rect(floor_rect, Color(0.038, 0.062, 0.095, 1.0), true)

	# Subtle floor tile grid & central illuminated walkway leading straight to Medical Capsule
	for gx in range(-360, 420, 60):
		draw_line(Vector2(gx, -ROOM_HALF_H), Vector2(gx, ROOM_HALF_H), Color(0.08, 0.14, 0.20, 0.45), 1.5)
	for gy in range(-240, 300, 60):
		draw_line(Vector2(-ROOM_HALF_W, gy), Vector2(ROOM_HALF_W, gy), Color(0.08, 0.14, 0.20, 0.45), 1.5)

	var walkway := Rect2(-74.0, -170.0, 148.0, 440.0)
	draw_rect(walkway, Color(0.06, 0.13, 0.18, 0.85), true)
	draw_rect(walkway, Color(0.24, 0.72, 0.76, 0.32), false, 2.0)

	# Capsule platform dais at north-center
	draw_circle(Vector2(0.0, -140.0), 112.0, Color(0.07, 0.18, 0.24, 0.85))
	draw_arc(Vector2(0.0, -140.0), 112.0, 0.0, TAU, 40, Color(0.32, 0.90, 0.86, 0.48), 2.5, true)

	# Chamber outer walls
	draw_rect(floor_rect, Color(0.20, 0.46, 0.56, 0.85), false, 5.0)

	# Subtle drifting dust motes
	for m in _motes:
		var p: Vector2 = m["pos"]
		var r: float = float(m["r"])
		var pulse := 0.45 + 0.55 * sin(_elapsed * 1.8 + float(m["phase"]))
		draw_circle(p, r, Color(0.42, 0.92, 0.94, 0.26 * pulse))
