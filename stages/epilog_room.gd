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

const MAP_SCALE: float = 0.68
const POLY_RATIO: float = MAP_SCALE / 1.08
const ROOM_HALF_W: float = 750.0
const ROOM_HALF_H: float = 380.0

var _player: CharacterBody2D = null
var _hud: CanvasLayer = null
var _capsule: Area2D = null
var _nereus_node: Node2D = null
var _nereus_base_y: float = -108.0
var _fade_rect: ColorRect = null
var _elapsed: float = 0.0
var _alarm_active: bool = true
var _motes: Array[Dictionary] = []
var _rubble_texs: Array[Texture2D] = []
var _debris: Array[Dictionary] = []
var _dust_puffs: Array[Dictionary] = []
var _collapse_wave_timer: float = 0.8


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
	_spawn_capsule()
	_spawn_nereus()
	_spawn_player()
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


func _spawn_capsule() -> void:
	_capsule = EPILOG_CAPSULE_SCENE.instantiate() as Area2D
	if _capsule:
		_capsule.global_position = Vector2(0.0, -135.0)
		if _capsule.has_signal("epilog_completed"):
			_capsule.connect("epilog_completed", _on_epilog_completed, CONNECT_ONE_SHOT)
		add_child(_capsule)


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
			var frame_count := maxi(1, int(sheet.get_width() / 256))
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
		cam.limit_left = -1020
		cam.limit_right = 1020
		cam.limit_top = -575
		cam.limit_bottom = 575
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
		_hud.set_objective("Dekati Kapsul Medis di depan & tekan [E] untuk mengevakuasi kapsul", "selected")


func _on_epilog_completed() -> void:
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


func _draw() -> void:
	# Capsule platform glow on the lab floor
	draw_circle(Vector2(0.0, -135.0), 124.0, Color(0.08, 0.24, 0.30, 0.42))
	draw_arc(Vector2(0.0, -135.0), 124.0, 0.0, TAU, 44, Color(0.34, 0.92, 0.88, 0.46), 2.5, true)

	# Subtle red emergency alarm pulse across chamber
	if _alarm_active:
		var alarm_pulse := 0.5 + 0.5 * sin(_elapsed * 4.2)
		draw_rect(Rect2(-1200.0, -700.0, 2400.0, 1400.0), Color(0.78, 0.10, 0.14, 0.04 + 0.05 * alarm_pulse), true)

	# Kepulan debu & percikan saat bongkahan puing lab menghantam lantai
	for puff in _dust_puffs:
		var frac := clampf(float(puff["t"]) / maxf(0.01, float(puff["dur"])), 0.0, 1.0)
		var r := lerpf(8.0, float(puff["max_r"]), frac)
		var pos: Vector2 = puff["pos"]
		draw_circle(pos, r, Color(0.46, 0.54, 0.60, (1.0 - frac) * 0.38))
		draw_arc(pos, r * 0.85, 0.0, TAU, 16, Color(0.66, 0.74, 0.80, (1.0 - frac) * 0.28), 2.0, true)
		if bool(puff.get("spark", false)) and frac < 0.4:
			draw_circle(pos, lerpf(12.0, 2.0, frac / 0.4), Color(1.0, 0.68, 0.30, (1.0 - frac / 0.4) * 0.75))

	# Bongkahan puing lab asli berjatuhan dari langit-langit
	if _alarm_active:
		for d in _debris:
			var dp: Vector2 = d["pos"]
			var scl: float = float(d["scale"])
			var rot: float = float(d["rot"])
			var tex: Texture2D = d["tex"]
			# Bayangan target jatuh di lantai sebagai peringatan visual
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
	for m in _motes:
		var p: Vector2 = m["pos"]
		var r: float = float(m["r"])
		var pulse := 0.45 + 0.55 * sin(_elapsed * 1.8 + float(m["phase"]))
		draw_circle(p, r, Color(0.42, 0.92, 0.94, 0.28 * pulse))
