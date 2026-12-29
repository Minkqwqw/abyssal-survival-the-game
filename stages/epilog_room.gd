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
const NEREUS_SPRITE_PATH: String = "res://assets/sprites/npcs/nereus_npc.png"
const NEREUS_IDLE_SHEET_PATH: String = "res://assets/sprites/npcs/nereus_idle_spritesheet.png"
const ROOM_MAP_TEXTURE_PATH: String = "res://stages/floors/floor_1/floor_1_stage_1_map.jpg"
const RUBBLE_PATHS: Array[String] = [
	"res://assets/sprites/props/lab_rubble_1.png",
	"res://assets/sprites/props/lab_rubble_2.png",
	"res://assets/sprites/props/lab_rubble_3.png",
]

const MAP_SCALE: float = 0.72
const POLY_RATIO: float = MAP_SCALE / 1.08
const ROOM_HALF_W: float = 750.0
const ROOM_HALF_H: float = 380.0

var _player: CharacterBody2D = null
var _hud: CanvasLayer = null
var _capsule: Area2D = null
var _nereus_node: Node2D = null
var _nereus_base_y: float = -108.0
var _exit_door_area: Area2D = null
var _exit_door_title: Label = null
var _exit_door_status: Label = null
var _exit_door_prompt: Label = null
var _exit_door_unlocked: bool = false
var _exit_door_triggered: bool = false
var _player_at_exit_door: bool = false
var _door_open_progress: float = 0.0
var _door_tween: Tween = null
var _carry_capsule_node: Node2D = null
var _fade_rect: ColorRect = null
var _elapsed: float = 0.0
var _alarm_active: bool = true
var _motes: Array[Dictionary] = []
var _rubble_texs: Array[Texture2D] = []
var _debris: Array[Dictionary] = []
var _dust_puffs: Array[Dictionary] = []
var _collapse_wave_timer: float = 0.8
var _overlay_vfx: Node2D = null


class EpilogOverlayVFX extends Node2D:
	var owner_room: Node2D = null

	func _draw() -> void:
		if owner_room == null or not is_instance_valid(owner_room):
			return
		var elapsed: float = float(owner_room.get("_elapsed"))
		var alarm_active: bool = bool(owner_room.get("_alarm_active"))
		var dust_puffs: Array = owner_room.get("_dust_puffs")
		var debris: Array = owner_room.get("_debris")
		var motes: Array = owner_room.get("_motes")

		# Subtle red emergency alarm pulse across chamber (rendered above actors)
		if alarm_active:
			var alarm_pulse := 0.5 + 0.5 * sin(elapsed * 4.2)
			draw_rect(Rect2(-1200.0, -700.0, 2400.0, 1400.0), Color(0.78, 0.10, 0.14, 0.04 + 0.05 * alarm_pulse), true)

		# Kepulan debu & percikan saat bongkahan puing lab menghantam lantai
		for puff in dust_puffs:
			var frac := clampf(float(puff["t"]) / maxf(0.01, float(puff["dur"])), 0.0, 1.0)
			var r := lerpf(8.0, float(puff["max_r"]), frac)
			var pos: Vector2 = puff["pos"]
			draw_circle(pos, r, Color(0.46, 0.54, 0.60, (1.0 - frac) * 0.38))
			draw_arc(pos, r * 0.85, 0.0, TAU, 16, Color(0.66, 0.74, 0.80, (1.0 - frac) * 0.28), 2.0, true)
			if bool(puff.get("spark", false)) and frac < 0.4:
				draw_circle(pos, lerpf(12.0, 2.0, frac / 0.4), Color(1.0, 0.68, 0.30, (1.0 - frac / 0.4) * 0.75))

		# Bongkahan puing lab asli berjatuhan dari langit-langit
		if alarm_active:
			for d in debris:
				var dp: Vector2 = d["pos"]
				var scl: float = float(d["scale"])
				var rot: float = float(d["rot"])
				var tex: Texture2D = d["tex"]
				var dist_to_floor := maxf(0.0, float(d["target_y"]) - dp.y)
				var shadow_alpha := clampf(1.0 - dist_to_floor / 420.0, 0.0, 0.45)
				if shadow_alpha > 0.03:
					draw_circle(Vector2(dp.x, float(d["target_y"])), 24.0 * scl, Color(0.02, 0.04, 0.08, shadow_alpha))
				draw_set_transform(dp, rot, Vector2(scl, scl))
				if tex:
					var sz := tex.get_size()
					draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, Color(0.80, 0.84, 0.90, 0.96))
				else:
					draw_rect(Rect2(-12.0, -8.0, 24.0, 16.0), Color(0.28, 0.34, 0.40, 0.92), true)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Subtle drifting dust motes
		for m in motes:
			var p: Vector2 = m["pos"]
			var r: float = float(m["r"])
			var pulse := 0.45 + 0.55 * sin(elapsed * 1.8 + float(m["phase"]))
			draw_circle(p, r, Color(0.42, 0.92, 0.94, 0.28 * pulse))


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

	for p in RUBBLE_PATHS:
		if ResourceLoader.exists(p):
			var t := load(p) as Texture2D
			if t:
				_rubble_texs.append(t)

	_spawn_collapse_wave(4)

	_build_map_visual()
	_build_walls()
	_build_evacuation_exit_door()
	_spawn_capsule()
	_spawn_nereus()
	_spawn_player()
	_overlay_vfx = EpilogOverlayVFX.new()
	_overlay_vfx.name = "EpilogOverlayVFX"
	_overlay_vfx.z_index = 40
	_overlay_vfx.owner_room = self
	add_child(_overlay_vfx)
	_setup_hud_and_fade()
	queue_redraw()
	call_deferred("_play_entry_sequence")


func _build_map_visual() -> void:
	if ResourceLoader.exists(ROOM_MAP_TEXTURE_PATH):
		var map_spr := Sprite2D.new()
		map_spr.name = "RoomMapSprite"
		map_spr.texture = load(ROOM_MAP_TEXTURE_PATH) as Texture2D
		map_spr.scale = Vector2(MAP_SCALE, MAP_SCALE)
		map_spr.z_index = -10
		add_child(map_spr)


func _build_walls() -> void:
	var walls := StaticBody2D.new()
	walls.name = "RoomWalls"
	walls.collision_layer = 1
	walls.collision_mask = 0
	add_child(walls)

	# Poligon dinding oktagon mengikuti desain floor_1_stage_1_map.jpg
	var right_raw := PackedVector2Array([
		Vector2(0, -573.75), Vector2(128.25, -573.75), Vector2(128.25, -499.5),
		Vector2(945, -499.5), Vector2(1194.75, -249.75), Vector2(1194.75, 303.75),
		Vector2(938.25, 594), Vector2(135, 594), Vector2(135, 789.75),
		Vector2(0, 789.75), Vector2(0, 918), Vector2(1593, 918),
		Vector2(1593, -918), Vector2(0, -918),
	])
	var left_raw := PackedVector2Array([
		Vector2(0, 789.75), Vector2(-135, 789.75), Vector2(-135, 594),
		Vector2(-938.25, 594), Vector2(-1194.75, 303.75), Vector2(-1194.75, -249.75),
		Vector2(-945, -499.5), Vector2(-128.25, -499.5), Vector2(-128.25, -573.75),
		Vector2(0, -573.75), Vector2(0, -918), Vector2(-1593, -918),
		Vector2(-1593, 918), Vector2(0, 918),
	])
	for raw_poly in [right_raw, left_raw]:
		var scaled := PackedVector2Array()
		for pt in raw_poly:
			scaled.append(pt * POLY_RATIO)
		var cp := CollisionPolygon2D.new()
		cp.polygon = scaled
		walls.add_child(cp)


const EXIT_DOOR_POS := Vector2(0.0, -352.0)
const EXIT_DOOR_SIZE := Vector2(116.0, 88.0)


func _build_evacuation_exit_door() -> void:
	_exit_door_area = Area2D.new()
	_exit_door_area.name = "EvacuationExitDoor"
	_exit_door_area.position = EXIT_DOOR_POS
	_exit_door_area.z_index = 12
	_exit_door_area.collision_layer = 0
	_exit_door_area.collision_mask = 3
	add_child(_exit_door_area)

	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(170.0, 165.0)
	cs.shape = rect
	cs.position = Vector2(0.0, EXIT_DOOR_SIZE.y * 0.5 + 48.0)
	_exit_door_area.add_child(cs)

	_exit_door_title = Label.new()
	_exit_door_title.text = "PINTU EVAKUASI"
	_exit_door_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_exit_door_title.position = Vector2(-140.0, -EXIT_DOOR_SIZE.y * 0.5 - 30.0)
	_exit_door_title.size = Vector2(280.0, 26.0)
	_exit_door_title.add_theme_font_size_override("font_size", 16)
	_exit_door_title.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96, 0.92))
	_exit_door_title.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 1.0))
	_exit_door_title.add_theme_constant_override("outline_size", 4)
	_exit_door_area.add_child(_exit_door_title)

	_exit_door_status = Label.new()
	_exit_door_status.text = "TERKUNCI"
	_exit_door_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_exit_door_status.position = Vector2(-130.0, EXIT_DOOR_SIZE.y * 0.5 - 24.0)
	_exit_door_status.size = Vector2(260.0, 24.0)
	_exit_door_status.add_theme_font_size_override("font_size", 14)
	_exit_door_status.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45, 0.94))
	_exit_door_status.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 1.0))
	_exit_door_status.add_theme_constant_override("outline_size", 4)
	_exit_door_area.add_child(_exit_door_status)

	_exit_door_prompt = Label.new()
	_exit_door_prompt.text = "Lepaskan Kapsul Medis Dulu"
	_exit_door_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_exit_door_prompt.position = Vector2(-210.0, EXIT_DOOR_SIZE.y * 0.5 + 14.0)
	_exit_door_prompt.size = Vector2(420.0, 32.0)
	_exit_door_prompt.add_theme_font_size_override("font_size", 18)
	_exit_door_prompt.add_theme_color_override("font_color", Color(1.0, 0.50, 0.46, 1.0))
	_exit_door_prompt.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 1.0))
	_exit_door_prompt.add_theme_constant_override("outline_size", 4)
	_exit_door_prompt.visible = false
	_exit_door_area.add_child(_exit_door_prompt)

	_exit_door_area.body_entered.connect(_on_exit_door_body_entered)
	_exit_door_area.body_exited.connect(_on_exit_door_body_exited)


func _spawn_capsule() -> void:
	_capsule = EPILOG_CAPSULE_SCENE.instantiate() as Area2D
	if _capsule:
		_capsule.global_position = Vector2(0.0, -135.0)
		_capsule.set("defer_cutscene_to_exit_door", true)
		if _capsule.has_signal("capsule_evacuation_ready"):
			_capsule.connect("capsule_evacuation_ready", _on_capsule_evacuation_ready, CONNECT_ONE_SHOT)
		if _capsule.has_signal("epilog_completed"):
			_capsule.connect("epilog_completed", _on_epilog_completed, CONNECT_ONE_SHOT)
		add_child(_capsule)


func _on_capsule_evacuation_ready() -> void:
	_exit_door_unlocked = true
	if _exit_door_title:
		_exit_door_title.add_theme_color_override("font_color", Color(0.55, 1.0, 0.94, 1.0))
	if _exit_door_status:
		_exit_door_status.text = "TERBUKA — EVAKUASI"
		_exit_door_status.add_theme_color_override("font_color", Color(0.45, 1.0, 0.88, 1.0))
	if _exit_door_prompt:
		_exit_door_prompt.text = "[E] Keluar Bersama Kapsul Elena"
		_exit_door_prompt.add_theme_color_override("font_color", Color(0.95, 1.0, 0.98, 1.0))
		_exit_door_prompt.visible = _player_at_exit_door
	if is_instance_valid(SfxManager):
		SfxManager.play("portal_open", -8.0, 0.96, 1.04)
	if _door_tween and _door_tween.is_running():
		_door_tween.kill()
	_door_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_door_tween.tween_property(self, "_door_open_progress", 1.0, 0.55)

	_spawn_portable_capsule_follower()
	if _hud and _hud.has_method("set_objective"):
		_hud.set_objective("Kapsul Elena siap! Menuju Pintu Keluar Evakuasi di utara & tekan [E]!", "selected")


func _spawn_portable_capsule_follower() -> void:
	if _carry_capsule_node and is_instance_valid(_carry_capsule_node):
		return
	_carry_capsule_node = Node2D.new()
	_carry_capsule_node.name = "PortableCapsuleFollower"
	_carry_capsule_node.z_index = 20
	if _player and is_instance_valid(_player):
		_carry_capsule_node.global_position = _player.global_position + Vector2(56.0, -16.0)
	add_child(_carry_capsule_node)

	var body_bg := ColorRect.new()
	body_bg.position = Vector2(-22.0, -34.0)
	body_bg.size = Vector2(44.0, 62.0)
	body_bg.color = Color(0.14, 0.72, 0.82, 0.52)
	_carry_capsule_node.add_child(body_bg)

	var cap_top := ColorRect.new()
	cap_top.position = Vector2(-26.0, -40.0)
	cap_top.size = Vector2(52.0, 8.0)
	cap_top.color = Color(0.18, 0.28, 0.36, 0.95)
	_carry_capsule_node.add_child(cap_top)

	var cap_bot := ColorRect.new()
	cap_bot.position = Vector2(-26.0, 26.0)
	cap_bot.size = Vector2(52.0, 9.0)
	cap_bot.color = Color(0.18, 0.28, 0.36, 0.95)
	_carry_capsule_node.add_child(cap_bot)

	var elena_path := "res://assets/sprites/npcs/elena_weak_sprite.png"
	if ResourceLoader.exists(elena_path):
		var spr := Sprite2D.new()
		spr.texture = load(elena_path) as Texture2D
		spr.scale = Vector2(0.18, 0.18)
		spr.position = Vector2(0.0, -4.0)
		_carry_capsule_node.add_child(spr)


func _on_exit_door_body_entered(body: Node2D) -> void:
	if _exit_door_triggered or not body.is_in_group("player"):
		return
	_player_at_exit_door = true
	if _exit_door_prompt:
		_exit_door_prompt.visible = true


func _on_exit_door_body_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_at_exit_door = false
	if _exit_door_prompt:
		_exit_door_prompt.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _exit_door_triggered or not _player_at_exit_door:
		return
	if event.is_action_pressed("interact"):
		if not _exit_door_unlocked:
			if is_instance_valid(SfxManager):
				SfxManager.play("ui_error", -10.0, 0.95, 1.05, 200)
			return
		_exit_door_triggered = true
		get_viewport().set_input_as_handled()
		if _exit_door_prompt:
			_exit_door_prompt.visible = false
		if is_instance_valid(SfxManager):
			SfxManager.play("portal_enter", -8.0, 0.98, 1.03)
		if _capsule and is_instance_valid(_capsule) and _capsule.has_method("start_epilog_sequence"):
			_capsule.call("start_epilog_sequence")
		else:
			_on_epilog_completed()


func _spawn_nereus() -> void:
	_nereus_node = Node2D.new()
	_nereus_node.name = "DrNereus"
	_nereus_node.position = Vector2(-168.0, _nereus_base_y)
	_nereus_node.z_index = 19
	add_child(_nereus_node)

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
			_nereus_node.add_child(anim_spr)
	elif ResourceLoader.exists(NEREUS_SPRITE_PATH):
		var tex := load(NEREUS_SPRITE_PATH) as Texture2D
		if tex:
			var spr := Sprite2D.new()
			spr.texture = tex
			spr.scale = Vector2(0.58, 0.58)
			_nereus_node.add_child(spr)

	var name_lbl := Label.new()
	name_lbl.text = "Dr. Nereus"
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.position = Vector2(-60.0, -104.0)
	name_lbl.size = Vector2(120.0, 22.0)
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", Color(0.96, 0.42, 0.48, 0.95))
	name_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 1.0))
	name_lbl.add_theme_constant_override("outline_size", 4)
	_nereus_node.add_child(name_lbl)


func _spawn_player() -> void:
	_player = PLAYER_SCENE.instantiate() as CharacterBody2D
	if _player == null:
		return
	_player.global_position = Vector2(0.0, 290.0)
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
		cam.limit_left = -960
		cam.limit_right = 960
		cam.limit_top = -540
		cam.limit_bottom = 540
		cam.limit_smoothed = true
		cam.position_smoothing_enabled = true


func _setup_hud_and_fade() -> void:
	_hud = HUD_SCENE.instantiate()
	add_child(_hud)
	var menu_btn := _hud.get_node_or_null("MenuButton") as CanvasItem
	if menu_btn:
		menu_btn.visible = false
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

	var lines: Array[Dictionary] = LoreDatabase.get_event_dialogue("floor5_collapse") if is_instance_valid(LoreDatabase) else []
	if lines.is_empty() and is_instance_valid(LoreDatabase):
		lines = LoreDatabase.get_event_dialogue("epilog_monologue")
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
		_hud.set_objective("Dekati Kapsul Medis di depan & tekan [E] untuk melepaskan kapsul Elena", "selected")


func _on_epilog_completed() -> void:
	if is_instance_valid(LobbyProgressState):
		LobbyProgressState.mark_ending_completed()
	if is_instance_valid(StageManager):
		StageManager.save_progress()
		StageManager.open_victory_screen()
	else:
		get_tree().change_scene_to_file("res://ui/victory_screen/victory_screen.tscn")


func _spawn_collapse_wave(count: int) -> void:
	var cluster_x := randf_range(-ROOM_HALF_W * 0.72, ROOM_HALF_W * 0.72)
	for i in range(count):
		var tex: Texture2D = _rubble_texs[randi() % _rubble_texs.size()] if not _rubble_texs.is_empty() else null
		var target_y := randf_range(-ROOM_HALF_H * 0.55, ROOM_HALF_H * 0.75)
		_debris.append({
			"pos": Vector2(clampf(cluster_x + randf_range(-190.0, 190.0), -ROOM_HALF_W * 0.88, ROOM_HALF_W * 0.88), -ROOM_HALF_H - randf_range(80.0, 280.0)),
			"vx": randf_range(-42.0, 42.0),
			"vy": randf_range(180.0, 320.0),
			"target_y": target_y,
			"scale": randf_range(0.28, 0.62),
			"rot": randf_range(0.0, TAU),
			"vrot": randf_range(-5.0, 5.0),
			"tex": tex,
		})


func _process(delta: float) -> void:
	_elapsed += delta
	if _nereus_node and is_instance_valid(_nereus_node):
		_nereus_node.position.y = _nereus_base_y + sin(_elapsed * 2.1) * 3.0
	if _carry_capsule_node and is_instance_valid(_carry_capsule_node) and _player and is_instance_valid(_player):
		var target_carry := _player.global_position + Vector2(58.0, -18.0 + sin(_elapsed * 3.2) * 5.0)
		_carry_capsule_node.global_position = _carry_capsule_node.global_position.lerp(target_carry, minf(1.0, delta * 7.5))
	if _exit_door_prompt and _exit_door_prompt.visible:
		_exit_door_prompt.position.y = EXIT_DOOR_SIZE.y * 0.5 + 14.0 + sin(_elapsed * 4.8) * 3.0
	for m in _motes:
		var p: Vector2 = m["pos"]
		p.y += float(m["vy"]) * delta
		if p.y < -ROOM_HALF_H:
			p.y = ROOM_HALF_H
			p.x = randf_range(-ROOM_HALF_W, ROOM_HALF_W)
		m["pos"] = p

	if _alarm_active:
		_collapse_wave_timer -= delta
		if _collapse_wave_timer <= 0.0:
			_collapse_wave_timer = randf_range(1.4, 2.5)
			_spawn_collapse_wave(randi_range(3, 6))

		for i in range(_debris.size() - 1, -1, -1):
			var d: Dictionary = _debris[i]
			var dp: Vector2 = d["pos"]
			dp.x += float(d["vx"]) * delta
			dp.y += float(d["vy"]) * delta
			d["vy"] = float(d["vy"]) + 820.0 * delta
			d["rot"] = float(d["rot"]) + float(d["vrot"]) * delta
			if dp.y >= float(d["target_y"]):
				_dust_puffs.append({
					"pos": dp,
					"t": 0.0,
					"dur": randf_range(0.55, 0.90),
					"max_r": randf_range(26.0, 54.0),
					"spark": randf() < 0.45,
				})
				_debris.remove_at(i)
			else:
				d["pos"] = dp

	for i in range(_dust_puffs.size() - 1, -1, -1):
		var puff: Dictionary = _dust_puffs[i]
		puff["t"] = float(puff["t"]) + delta
		if float(puff["t"]) >= float(puff["dur"]):
			_dust_puffs.remove_at(i)

	queue_redraw()
	if _overlay_vfx and is_instance_valid(_overlay_vfx):
		_overlay_vfx.queue_redraw()


func _draw() -> void:
	# North Evacuation Exit Door visual (locked red -> glowing cyan hydraulic opening)
	var dw := EXIT_DOOR_SIZE.x
	var dh := EXIT_DOOR_SIZE.y
	var dpos := EXIT_DOOR_POS
	var d_rect := Rect2(dpos.x - dw * 0.5, dpos.y - dh * 0.5, dw, dh)
	var accent := Color(0.28, 0.96, 0.88, 1.0) if _exit_door_unlocked else Color(0.95, 0.28, 0.32, 1.0)
	if _exit_door_unlocked:
		var spill_poly := PackedVector2Array([
			Vector2(dpos.x - dw * 0.42, dpos.y + dh * 0.5),
			Vector2(dpos.x + dw * 0.42, dpos.y + dh * 0.5),
			Vector2(dpos.x + dw * 0.68, dpos.y + dh * 0.5 + 56.0),
			Vector2(dpos.x - dw * 0.68, dpos.y + dh * 0.5 + 56.0),
		])
		draw_colored_polygon(spill_poly, Color(accent.r, accent.g, accent.b, 0.28 * _door_open_progress))
	draw_rect(d_rect, Color(0.08, 0.15, 0.21, 0.96), true)
	draw_rect(d_rect, accent, false, 3.0)
	var inner_d := Rect2(d_rect.position + Vector2(7.0, 7.0), d_rect.size - Vector2(14.0, 14.0))
	draw_rect(inner_d, Color(0.10, 0.46, 0.52, 0.95) if _exit_door_unlocked else Color(0.03, 0.05, 0.08, 0.96), true)
	var leaf_w := (inner_d.size.x * 0.5) * (1.0 - _door_open_progress * 0.90)
	if leaf_w > 2.0:
		draw_rect(Rect2(inner_d.position.x, inner_d.position.y, leaf_w, inner_d.size.y), Color(0.14, 0.24, 0.32, 0.96), true)
		draw_rect(Rect2(inner_d.end.x - leaf_w, inner_d.position.y, leaf_w, inner_d.size.y), Color(0.14, 0.24, 0.32, 0.96), true)
	if not _exit_door_unlocked:
		var lock_blink := 0.72 + 0.28 * sin(_elapsed * 3.8)
		draw_circle(dpos, 12.0, Color(0.95, 0.22, 0.26, 0.28 * lock_blink))
		draw_arc(dpos, 12.0, 0.0, TAU, 18, Color(1.0, 0.30, 0.32, 0.95 * lock_blink), 2.8, true)

	# Capsule platform glow on the lab floor
	draw_circle(Vector2(0.0, -135.0), 124.0, Color(0.08, 0.24, 0.30, 0.42))
	draw_arc(Vector2(0.0, -135.0), 124.0, 0.0, TAU, 44, Color(0.34, 0.92, 0.88, 0.46), 2.5, true)
