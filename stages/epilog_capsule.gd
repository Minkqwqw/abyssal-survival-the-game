class_name EpilogCapsule
extends Area2D

signal epilog_completed

const DIALOGUE_BOX_SCENE: PackedScene = preload("res://prologue/dialogue_box.tscn")
const ELENA_AWAKE_PATH: String = "res://assets/sprites/npcs/elena_npc.png"
const ELENA_WEAK_PATH: String = "res://assets/sprites/npcs/elena_weak_sprite.png"
const ELENA_WEAK_IDLE_SHEET_PATH: String = "res://assets/sprites/npcs/elena_weak_idle_spritesheet.png"
const OPUS_NPC_PATH: String = "res://assets/sprites/npcs/opus_npc.png"
const OCTA_TAG_PATH: String = "res://assets/sprites/npcs/octa_tag_011b.png"

@export var optional_video_path: String = "res://assets/cutscene/epilog_capsule.ogv"

@onready var prompt_label: Label = get_node_or_null("PromptLabel")

var _player_inside: bool = false
var _activated: bool = false
var _pulse_time: float = 0.0
var _beacon_light: PointLight2D = null
var _locked_player: Node = null
var _world_elena_tex: Texture2D = null


class EpilogCutsceneCanvas extends Control:
	var beat_index: int = 0
	var beat_elapsed: float = 0.0
	var eye_open: float = 0.0
	var _bubbles: Array[Dictionary] = []
	var _elena_weak_tex: Texture2D = null
	var _elena_awake_tex: Texture2D = null

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists(ELENA_WEAK_PATH):
			_elena_weak_tex = load(ELENA_WEAK_PATH) as Texture2D
		if ResourceLoader.exists(ELENA_AWAKE_PATH):
			_elena_awake_tex = load(ELENA_AWAKE_PATH) as Texture2D
		for i in range(28):
			_bubbles.append({
				"x": randf_range(-92.0, 92.0),
				"y": randf_range(-190.0, 190.0),
				"vy": randf_range(-58.0, -24.0),
				"r": randf_range(2.5, 6.5),
				"phase": randf_range(0.0, TAU),
			})

	func _process(delta: float) -> void:
		beat_elapsed += delta
		for b in _bubbles:
			var by: float = float(b["y"]) + float(b["vy"]) * delta * (1.45 if beat_index >= 1 else 0.35)
			if by < -190.0:
				by = 190.0
				b["x"] = randf_range(-92.0, 92.0)
			b["y"] = by
		if beat_index == 2:
			eye_open = clampf((beat_elapsed - 0.55) / 1.9, 0.0, 1.0)
		else:
			eye_open = 0.0
		queue_redraw()

	func _draw() -> void:
		var vp := get_viewport_rect().size
		var cx := vp.x * 0.5
		var cy := vp.y * 0.44
		var center := Vector2(cx, cy)

		# Deep dark chamber backdrop
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.015, 0.025, 0.045, 1.0), true)

		var glow_strength := 0.18 if beat_index == 0 else (0.65 if beat_index == 1 else 0.92)
		var fluid_col := Color(0.10, 0.52, 0.62, glow_strength * 0.52)
		if beat_index >= 2:
			fluid_col = Color(0.18, 0.76, 0.72, 0.58)

		# Radial chamber illumination behind capsule
		draw_circle(center, 310.0, Color(0.16, 0.72, 0.82, 0.08 * glow_strength))
		draw_circle(center, 210.0, Color(0.24, 0.88, 0.84, 0.13 * glow_strength))

		# Capsule metal pedestal & top cap
		var cap_w := 230.0
		var cap_h := 410.0
		var glass_rect := Rect2(cx - cap_w * 0.5, cy - cap_h * 0.5, cap_w, cap_h)
		draw_rect(Rect2(cx - cap_w * 0.58, cy - cap_h * 0.5 - 38.0, cap_w * 1.16, 42.0), Color(0.09, 0.14, 0.20, 1.0), true)
		draw_rect(Rect2(cx - cap_w * 0.62, cy + cap_h * 0.5 - 4.0, cap_w * 1.24, 52.0), Color(0.09, 0.14, 0.20, 1.0), true)
		draw_rect(glass_rect, Color(0.03, 0.08, 0.13, 0.96), true)
		draw_rect(glass_rect, fluid_col, true)

		# Side conduit pipes & formula flow
		var pipe_x := cx - cap_w * 0.5 - 88.0
		var port_y := cy + 75.0
		draw_rect(Rect2(pipe_x - 24.0, port_y - 36.0, 48.0, 88.0), Color(0.08, 0.13, 0.19, 1.0), true)
		draw_rect(Rect2(pipe_x - 24.0, port_y - 36.0, 48.0, 88.0), Color(0.28, 0.84, 0.92, 0.65), false, 2.5)
		var vial_progress := clampf(beat_elapsed / 1.4, 0.0, 1.0) if beat_index == 0 else 1.0
		var vial_y := lerpf(port_y - 76.0, port_y - 16.0, vial_progress)
		draw_rect(Rect2(pipe_x - 10.0, vial_y, 20.0, 42.0), Color(0.32, 0.98, 0.86, 0.92), true)
		draw_line(Vector2(pipe_x + 24.0, port_y), Vector2(cx - cap_w * 0.5, port_y), Color(0.16, 0.34, 0.42, 1.0), 10.0)
		if beat_index >= 1:
			var flow_pulse := 0.65 + 0.35 * sin(beat_elapsed * 6.0)
			draw_line(Vector2(pipe_x + 24.0, port_y), Vector2(cx - cap_w * 0.5, port_y), Color(0.35, 1.0, 0.85, flow_pulse), 5.0)

		# Elena (anak Dr. Nereus) di dalam kapsul medis
		var sil_y := cy + 16.0 + sin(beat_elapsed * 1.4) * 6.0
		if _elena_awake_tex or _elena_weak_tex:
			var base_tex: Texture2D = _elena_weak_tex if _elena_weak_tex else _elena_awake_tex
			var awake_tex: Texture2D = _elena_awake_tex if _elena_awake_tex else _elena_weak_tex
			var target_h := 228.0
			if beat_index < 2 or eye_open < 1.0:
				var bw := target_h * (float(base_tex.get_width()) / maxf(1.0, float(base_tex.get_height())))
				var b_rect := Rect2(cx - bw * 0.5, sil_y - target_h * 0.52, bw, target_h)
				var weak_alpha := 1.0 - eye_open if beat_index >= 2 else 1.0
				var weak_tint := Color(0.72, 0.88, 0.96, 0.90 * weak_alpha)
				draw_texture_rect(base_tex, b_rect, false, weak_tint)
			if beat_index >= 2 and eye_open > 0.01:
				var aw := target_h * (float(awake_tex.get_width()) / maxf(1.0, float(awake_tex.get_height())))
				var a_rect := Rect2(cx - aw * 0.5, sil_y - target_h * 0.52, aw, target_h)
				draw_circle(Vector2(cx, sil_y - 12.0), 108.0, Color(0.50, 0.98, 0.96, 0.14 * eye_open))
				var awake_tint := Color(0.92, 0.98, 1.0, clampf(eye_open * 1.15, 0.0, 1.0))
				draw_texture_rect(awake_tex, a_rect, false, awake_tint)
		else:
			var sil_col := Color(0.04, 0.07, 0.12, 0.92)
			draw_circle(Vector2(cx, sil_y - 54.0), 34.0, sil_col)
			var body_pts := PackedVector2Array([
				Vector2(cx - 28.0, sil_y - 22.0),
				Vector2(cx + 28.0, sil_y - 22.0),
				Vector2(cx + 38.0, sil_y + 72.0),
				Vector2(cx - 38.0, sil_y + 72.0),
			])
			draw_colored_polygon(body_pts, sil_col)
			if eye_open > 0.02:
				var eye_h := lerpf(1.2, 7.5, eye_open)
				var eye_w := 10.5
				var eye_col := Color(0.68, 0.98, 1.0, clampf(eye_open * 1.15, 0.0, 1.0))
				for ex in [cx - 13.0, cx + 13.0]:
					draw_circle(Vector2(ex, sil_y - 54.0), eye_w * 1.4, Color(0.45, 0.96, 1.0, 0.22 * eye_open))
					draw_set_transform(Vector2(ex, sil_y - 54.0), 0.0, Vector2(1.0, eye_h / eye_w))
					draw_circle(Vector2.ZERO, eye_w, eye_col)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Rising bubbles inside fluid
		for b in _bubbles:
			var bp := Vector2(cx + float(b["x"]), cy + float(b["y"]))
			var br: float = float(b["r"])
			draw_arc(bp, br, 0.0, TAU, 12, Color(0.62, 1.0, 0.96, 0.42 * glow_strength), 1.4, true)

		# Capsule glass frame & highlight
		draw_rect(glass_rect, Color(0.42, 0.94, 0.98, 0.78), false, 3.5)
		draw_line(Vector2(cx - cap_w * 0.38, cy - cap_h * 0.44), Vector2(cx - cap_w * 0.38, cy + cap_h * 0.44), Color(0.85, 0.98, 1.0, 0.22), 5.0)

		# Right-side Vital Monitor (ECG line)
		var mon_rect := Rect2(cx + cap_w * 0.5 + 48.0, cy - 90.0, 210.0, 118.0)
		draw_rect(mon_rect, Color(0.02, 0.06, 0.08, 0.96), true)
		draw_rect(mon_rect, Color(0.32, 0.94, 0.76, 0.85) if beat_index >= 2 else Color(0.75, 0.34, 0.36, 0.75), false, 2.5)
		var ecg_pts := PackedVector2Array()
		var steps := 36
		for i in range(steps + 1):
			var frac := float(i) / float(steps)
			var ex := mon_rect.position.x + 12.0 + frac * (mon_rect.size.x - 24.0)
			var mid_y := mon_rect.position.y + mon_rect.size.y * 0.54
			var wave := 0.0
			if beat_index >= 2:
				var phase := fmod(frac * 2.2 - beat_elapsed * 0.9 + 10.0, 1.0)
				if phase > 0.42 and phase < 0.48:
					wave = -32.0
				elif phase >= 0.48 and phase < 0.54:
					wave = 18.0
				elif phase >= 0.54 and phase < 0.62:
					wave = -10.0
			elif beat_index == 1:
				wave = sin(frac * 14.0 + beat_elapsed * 6.0) * 5.0
			else:
				wave = sin(frac * 9.0 + beat_elapsed * 2.0) * 1.5
			ecg_pts.append(Vector2(ex, mid_y + wave))
		draw_polyline(ecg_pts, Color(0.38, 1.0, 0.74, 0.95) if beat_index >= 2 else Color(0.95, 0.42, 0.44, 0.85), 2.6, true)


class CoralReefEpilogCanvas extends Control:
	var _elapsed: float = 0.0
	var _opus_tex: Texture2D = null
	var _elena_tex: Texture2D = null
	var _tag_tex: Texture2D = null
	var _fish: Array[Dictionary] = []
	var _motes: Array[Dictionary] = []

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists(OPUS_NPC_PATH):
			_opus_tex = load(OPUS_NPC_PATH) as Texture2D
		if ResourceLoader.exists(ELENA_AWAKE_PATH):
			_elena_tex = load(ELENA_AWAKE_PATH) as Texture2D
		if ResourceLoader.exists(OCTA_TAG_PATH):
			_tag_tex = load(OCTA_TAG_PATH) as Texture2D
		for i in range(10):
			_fish.append({
				"x": randf_range(0.0, 1280.0),
				"y": randf_range(70.0, 340.0),
				"vx": randf_range(22.0, 56.0) * (1.0 if i % 2 == 0 else -1.0),
				"size": randf_range(5.0, 10.0),
				"col": Color(1.0, 0.78, 0.46, 0.65) if i % 3 == 0 else Color(0.58, 0.96, 1.0, 0.62),
			})
		for i in range(28):
			_motes.append({
				"x": randf_range(0.0, 1280.0),
				"y": randf_range(0.0, 720.0),
				"vy": randf_range(-20.0, -8.0),
				"r": randf_range(1.6, 3.6),
				"phase": randf_range(0.0, TAU),
			})

	func _process(delta: float) -> void:
		_elapsed += delta
		var vp := get_viewport_rect().size
		for f in _fish:
			var fx := float(f["x"]) + float(f["vx"]) * delta
			if fx > vp.x + 30.0:
				fx = -30.0
			elif fx < -30.0:
				fx = vp.x + 30.0
			f["x"] = fx
		for m in _motes:
			var my := float(m["y"]) + float(m["vy"]) * delta
			if my < -10.0:
				my = vp.y + 10.0
				m["x"] = randf_range(0.0, vp.x)
			m["y"] = my
		queue_redraw()

	func _draw() -> void:
		var vp := get_viewport_rect().size
		var cx := vp.x * 0.5
		var horizon_y := vp.y * 0.56

		# Peaceful sunlit coral reef ocean gradient
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.06, 0.28, 0.42, 1.0), true)
		draw_rect(Rect2(0.0, 0.0, vp.x, vp.y * 0.45), Color(0.10, 0.44, 0.58, 0.65), true)

		# Warm sunbeams filtering down through calm ocean water
		for i in range(6):
			var rx := vp.x * (0.12 + float(i) * 0.15) + sin(_elapsed * 0.55 + float(i)) * 22.0
			var ray := PackedVector2Array([
				Vector2(rx, 0.0),
				Vector2(rx + 78.0, 0.0),
				Vector2(rx + 185.0, vp.y * 0.85),
				Vector2(rx + 42.0, vp.y * 0.85),
			])
			draw_colored_polygon(ray, Color(0.76, 0.98, 1.0, 0.075))

		# Distant coral reef silhouettes
		for i in range(9):
			var bx := vp.x * (float(i) / 8.0)
			var bh := 95.0 + sin(float(i) * 1.9) * 38.0
			draw_circle(Vector2(bx, horizon_y + 42.0), bh, Color(0.05, 0.22, 0.34, 0.88))

		# Sandy reef floor
		draw_rect(Rect2(0.0, horizon_y + 24.0, vp.x, vp.y - horizon_y), Color(0.08, 0.24, 0.34, 0.96), true)
		draw_circle(Vector2(cx - 290.0, horizon_y + 62.0), 120.0, Color(0.12, 0.36, 0.44, 0.65))
		draw_circle(Vector2(cx + 310.0, horizon_y + 68.0), 135.0, Color(0.14, 0.38, 0.46, 0.62))

		# Swimming small reef fish
		for f in _fish:
			var fx := float(f["x"])
			var fy := float(f["y"]) + sin(_elapsed * 2.4 + fx * 0.02) * 5.0
			var sz := float(f["size"])
			var dir := 1.0 if float(f["vx"]) >= 0.0 else -1.0
			var col: Color = f["col"]
			draw_circle(Vector2(fx, fy), sz * 0.6, col)
			var tail := PackedVector2Array([
				Vector2(fx - dir * sz * 0.5, fy),
				Vector2(fx - dir * sz * 1.3, fy - sz * 0.55),
				Vector2(fx - dir * sz * 1.3, fy + sz * 0.55),
			])
			draw_colored_polygon(tail, col)

		# Opus resting peacefully on the left-center of the reef
		var bob_o := sin(_elapsed * 1.6) * 5.0
		if _opus_tex:
			var oh := 196.0
			var ow := oh * (float(_opus_tex.get_width()) / maxf(1.0, float(_opus_tex.get_height())))
			draw_circle(Vector2(cx - 125.0, horizon_y + 48.0), 68.0, Color(0.02, 0.09, 0.14, 0.35))
			draw_texture_rect(_opus_tex, Rect2(cx - 125.0 - ow * 0.5, horizon_y - 120.0 + bob_o, ow, oh), false, Color(0.96, 0.99, 1.0, 0.98))

		# Glowing Lab Tracking Tag 011-B (Octa's keepsake) floating gently near Opus
		if _tag_tex:
			var tag_pos := Vector2(cx - 14.0, horizon_y - 62.0 + sin(_elapsed * 2.2) * 6.0)
			draw_circle(tag_pos, 34.0, Color(1.0, 0.86, 0.42, 0.16 + 0.08 * sin(_elapsed * 2.8)))
			var th := 52.0
			var tw := th * (float(_tag_tex.get_width()) / maxf(1.0, float(_tag_tex.get_height())))
			draw_texture_rect(_tag_tex, Rect2(tag_pos.x - tw * 0.5, tag_pos.y - th * 0.5, tw, th), false, Color(1.0, 0.98, 0.90, 0.96))

		# Portable Medical Capsule containing Elena safely beside Opus
		var cap_x := cx + 140.0
		var cap_y := horizon_y - 38.0
		var cap_w := 124.0
		var cap_h := 198.0
		var glass_rect := Rect2(cap_x - cap_w * 0.5, cap_y - cap_h * 0.5, cap_w, cap_h)
		draw_circle(Vector2(cap_x, cap_y), 115.0, Color(0.32, 0.96, 0.90, 0.14))
		draw_rect(Rect2(cap_x - cap_w * 0.58, cap_y - cap_h * 0.5 - 18.0, cap_w * 1.16, 20.0), Color(0.12, 0.20, 0.28, 1.0), true)
		draw_rect(Rect2(cap_x - cap_w * 0.62, cap_y + cap_h * 0.5 - 2.0, cap_w * 1.24, 24.0), Color(0.12, 0.20, 0.28, 1.0), true)
		draw_rect(glass_rect, Color(0.08, 0.34, 0.44, 0.82), true)
		if _elena_tex:
			var eh := 134.0
			var ew := eh * (float(_elena_tex.get_width()) / maxf(1.0, float(_elena_tex.get_height())))
			var bob_e := sin(_elapsed * 1.8 + 1.0) * 4.5
			draw_texture_rect(_elena_tex, Rect2(cap_x - ew * 0.5, cap_y - eh * 0.48 + bob_e, ew, eh), false, Color(0.95, 1.0, 1.0, 0.96))
		draw_rect(glass_rect, Color(0.48, 0.98, 0.96, 0.88), false, 2.8)

		# Gentle rising light motes
		for m in _motes:
			var pulse := 0.45 + 0.55 * sin(_elapsed * 2.0 + float(m["phase"]))
			draw_circle(Vector2(float(m["x"]), float(m["y"])), float(m["r"]), Color(0.84, 0.99, 1.0, 0.34 * pulse))


func _ready() -> void:
	z_index = 18
	collision_layer = 0
	collision_mask = 3
	monitoring = true
	monitorable = false

	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	if prompt_label:
		prompt_label.material = unshaded
		prompt_label.text = "[E] Evakuasi & Aktifkan Kapsul"
		prompt_label.visible = false

	# Perluas sedikit area interaksi [E] agar nyaman di luar kolisi fisik tabung
	var interact_shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if interact_shape and interact_shape.shape is CircleShape2D:
		(interact_shape.shape as CircleShape2D).radius = 158.0

	# Tambahkan kolisi fisik padat agar player tidak bisa menembus tabung kapsul medis
	_setup_solid_collider()

	if ResourceLoader.exists(ELENA_WEAK_IDLE_SHEET_PATH):
		var sheet := load(ELENA_WEAK_IDLE_SHEET_PATH) as Texture2D
		if sheet:
			var sf := SpriteFrames.new()
			sf.add_animation(&"idle")
			sf.set_animation_speed(&"idle", 5.0)
			sf.set_animation_loop(&"idle", true)
			var frame_count := maxi(1, int(sheet.get_width() / 256))
			for i in range(frame_count):
				var at := AtlasTexture.new()
				at.atlas = sheet
				at.region = Rect2(i * 256, 0, 256, 256)
				sf.add_frame(&"idle", at)
			var elena_anim := AnimatedSprite2D.new()
			elena_anim.name = "ElenaIdleSprite"
			elena_anim.sprite_frames = sf
			elena_anim.position = Vector2(0.0, -14.0)
			elena_anim.scale = Vector2(0.50, 0.50)
			elena_anim.modulate = Color(0.84, 0.96, 1.0, 0.95)
			elena_anim.z_index = 1
			elena_anim.play(&"idle")
			add_child(elena_anim)
			_world_elena_tex = null
	elif ResourceLoader.exists(ELENA_WEAK_PATH):
		_world_elena_tex = load(ELENA_WEAK_PATH) as Texture2D
	elif ResourceLoader.exists(ELENA_AWAKE_PATH):
		_world_elena_tex = load(ELENA_AWAKE_PATH) as Texture2D

	_setup_beacon_light()
	queue_redraw()


func _setup_solid_collider() -> void:
	if get_node_or_null("CapsuleSolidBody") != null:
		return
	var solid := StaticBody2D.new()
	solid.name = "CapsuleSolidBody"
	solid.collision_layer = 1
	solid.collision_mask = 0
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(118.0, 140.0)
	cs.shape = rect
	cs.position = Vector2(0.0, -4.0)
	solid.add_child(cs)
	add_child(solid)


func _setup_beacon_light() -> void:
	if _beacon_light and is_instance_valid(_beacon_light):
		return
	var tex := GradientTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(0.45, 0.98, 0.88, 0.62),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	tex.gradient = grad

	_beacon_light = PointLight2D.new()
	_beacon_light.name = "CapsuleBeaconLight"
	_beacon_light.texture = tex
	_beacon_light.color = Color(0.36, 0.96, 0.88, 1.0)
	_beacon_light.energy = 1.25
	_beacon_light.scale = Vector2(2.6, 2.6)
	add_child(_beacon_light)


func _process(delta: float) -> void:
	if _activated:
		return
	_pulse_time += delta
	if _beacon_light and is_instance_valid(_beacon_light):
		_beacon_light.energy = 1.25 + sin(_pulse_time * 2.8) * 0.16
	if prompt_label and prompt_label.visible:
		prompt_label.position.y = -142.0 + sin(_pulse_time * 4.4) * 3.5
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _activated or not _player_inside:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		activate_capsule()


func _on_body_entered(body: Node2D) -> void:
	if _activated or not body.is_in_group("player"):
		return
	_player_inside = true
	if prompt_label:
		prompt_label.visible = true


func _on_body_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = false
	if prompt_label:
		prompt_label.visible = false


func activate_capsule() -> void:
	if _activated:
		return
	_activated = true
	_player_inside = false
	monitoring = false
	if prompt_label:
		prompt_label.visible = false

	_lock_player(true)
	if is_instance_valid(SfxManager):
		SfxManager.play("terminal_beep", -9.0, 0.98, 1.02)

	_run_epilog_cutscene()


func _run_epilog_cutscene() -> void:
	var host := get_tree().current_scene if get_tree() and get_tree().current_scene else self

	# 1) Dialog Evakuasi & Pengorbanan Dr. Nereus (PDF hal. 29-30)
	var evac_lines: Array[Dictionary] = LoreDatabase.get_event_dialogue("floor5_evacuation") if is_instance_valid(LoreDatabase) else []
	if not evac_lines.is_empty() and DIALOGUE_BOX_SCENE:
		var evac_dlg := DIALOGUE_BOX_SCENE.instantiate()
		host.add_child(evac_dlg)
		if evac_dlg is CanvasLayer:
			(evac_dlg as CanvasLayer).layer = 70
		if evac_dlg.has_method("start_dialogue"):
			evac_dlg.call("start_dialogue", evac_lines)
			if evac_dlg.has_signal("dialogue_finished"):
				await evac_dlg.dialogue_finished
		if is_instance_valid(evac_dlg):
			evac_dlg.queue_free()

	if not is_inside_tree():
		return

	var overlay := CanvasLayer.new()
	overlay.name = "EpilogCutsceneLayer"
	overlay.layer = 65
	host.add_child(overlay)

	if not optional_video_path.is_empty() and ResourceLoader.exists(optional_video_path):
		var video_stream := load(optional_video_path) as VideoStream
		if video_stream:
			var vp_player := VideoStreamPlayer.new()
			vp_player.set_anchors_preset(Control.PRESET_FULL_RECT)
			vp_player.expand = true
			vp_player.stream = video_stream
			overlay.add_child(vp_player)
			vp_player.play()
			await vp_player.finished
			await _play_epilog_monologue(host)
			await _execute_cut_to_black(overlay)
			return

	var canvas := EpilogCutsceneCanvas.new()
	overlay.add_child(canvas)

	var caption_panel := PanelContainer.new()
	caption_panel.anchor_left = 0.5
	caption_panel.anchor_right = 0.5
	caption_panel.anchor_top = 1.0
	caption_panel.anchor_bottom = 1.0
	caption_panel.offset_left = -580.0
	caption_panel.offset_right = 580.0
	caption_panel.offset_top = -170.0
	caption_panel.offset_bottom = -44.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.05, 0.09, 0.90)
	sb.border_color = Color(0.38, 0.94, 0.88, 0.82)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	caption_panel.add_theme_stylebox_override("panel", sb)
	overlay.add_child(caption_panel)

	var caption_vbox := VBoxContainer.new()
	caption_vbox.add_theme_constant_override("separation", 6)
	caption_panel.add_child(caption_vbox)

	var caption_lbl := Label.new()
	caption_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	caption_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption_lbl.add_theme_font_size_override("font_size", 24)
	caption_lbl.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0, 1.0))
	caption_vbox.add_child(caption_lbl)

	var beat_hint_lbl := Label.new()
	beat_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	beat_hint_lbl.add_theme_font_size_override("font_size", 15)
	beat_hint_lbl.add_theme_color_override("font_color", Color(0.62, 0.88, 0.94, 0.88))
	caption_vbox.add_child(beat_hint_lbl)

	var beats: Array[Dictionary] = []
	if is_instance_valid(LoreDatabase):
		beats = LoreDatabase.get_event_dialogue("epilog_cutscene")

	var beat_durations: Array[float] = [3.4, 3.4, 3.6]
	for i in range(3):
		canvas.beat_index = i
		canvas.beat_elapsed = 0.0
		if i < beats.size():
			caption_lbl.text = String(beats[i].get("text", ""))
		beat_hint_lbl.text = "[SPACE / E] Lanjut (%d/3)  ▶" % (i + 1)
		if i == 0 and is_instance_valid(SfxManager):
			SfxManager.play("terminal_beep", -9.0, 0.98, 1.02)
		elif i == 2 and is_instance_valid(SfxManager):
			SfxManager.play("heal", -9.0, 0.96, 1.0)
		await _wait_beat_or_skip(beat_durations[i])
		if not is_instance_valid(overlay):
			return

	# 3) Transisi ke Pemandangan Terumbu Karang + Monolog Epilog Lengkap (PDF hal. 31-32)
	caption_panel.visible = false
	var reef_fade := ColorRect.new()
	reef_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	reef_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reef_fade.color = Color(0.0, 0.0, 0.0, 0.0)
	overlay.add_child(reef_fade)
	var tw_dark := create_tween()
	tw_dark.tween_property(reef_fade, "color:a", 1.0, 0.65)
	await tw_dark.finished
	if not is_instance_valid(overlay):
		return

	canvas.visible = false
	var reef_canvas := CoralReefEpilogCanvas.new()
	overlay.add_child(reef_canvas)
	overlay.move_child(reef_canvas, 0)
	var tw_light := create_tween()
	tw_light.tween_property(reef_fade, "color:a", 0.0, 0.95)
	await tw_light.finished
	if not is_instance_valid(overlay):
		return

	await _play_epilog_monologue(host)
	if not is_instance_valid(overlay):
		return

	await _execute_cut_to_black(overlay)


func _play_epilog_monologue(host: Node) -> void:
	var mono_lines: Array[Dictionary] = LoreDatabase.get_event_dialogue("epilog_monologue") if is_instance_valid(LoreDatabase) else []
	if mono_lines.is_empty() or DIALOGUE_BOX_SCENE == null:
		return
	var dlg := DIALOGUE_BOX_SCENE.instantiate()
	host.add_child(dlg)
	if dlg is CanvasLayer:
		(dlg as CanvasLayer).layer = 70
	if dlg.has_method("start_dialogue"):
		dlg.call("start_dialogue", mono_lines)
		if dlg.has_signal("dialogue_finished"):
			await dlg.dialogue_finished
	if is_instance_valid(dlg):
		dlg.queue_free()


func _wait_beat_or_skip(duration: float) -> void:
	var elapsed := 0.0
	var min_lock := 0.6
	while elapsed < duration and is_inside_tree():
		await get_tree().process_frame
		if not is_inside_tree():
			return
		elapsed += get_process_delta_time()
		if elapsed >= min_lock and (Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("dash") or Input.is_action_just_pressed("ui_accept")):
			break


func _execute_cut_to_black(overlay: CanvasLayer) -> void:
	# EPI_END: Fade to Black -> Layar "TAMAT" -> Credit Developer -> Victory Screen
	if is_instance_valid(BgmManager):
		BgmManager.stop_bgm()
		if BgmManager.has_method("set_ambience_enabled"):
			BgmManager.set_ambience_enabled(false)

	var black := ColorRect.new()
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.color = Color(0.0, 0.0, 0.0, 0.0)
	overlay.add_child(black)
	var tw_fade := create_tween()
	tw_fade.tween_property(black, "color:a", 1.0, 1.0)
	await tw_fade.finished
	if not is_inside_tree() or not is_instance_valid(overlay):
		return

	# 1) Layar "TAMAT"
	var tamat_box := VBoxContainer.new()
	tamat_box.set_anchors_preset(Control.PRESET_CENTER)
	tamat_box.offset_left = -460.0
	tamat_box.offset_right = 460.0
	tamat_box.offset_top = -90.0
	tamat_box.offset_bottom = 90.0
	tamat_box.alignment = BoxContainer.ALIGNMENT_CENTER
	tamat_box.add_theme_constant_override("separation", 16)
	tamat_box.modulate.a = 0.0
	overlay.add_child(tamat_box)

	var tamat_lbl := Label.new()
	tamat_lbl.text = "— TAMAT —"
	tamat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tamat_lbl.add_theme_font_size_override("font_size", 68)
	tamat_lbl.add_theme_color_override("font_color", Color(0.76, 0.96, 1.0, 1.0))
	tamat_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.18, 0.28, 1.0))
	tamat_lbl.add_theme_constant_override("outline_size", 8)
	tamat_box.add_child(tamat_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "Abyssal Survival  •  Akhir Perjalanan Opus"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 22)
	sub_lbl.add_theme_color_override("font_color", Color(0.70, 0.86, 0.94, 0.90))
	tamat_box.add_child(sub_lbl)

	var tw_tamat_in := create_tween()
	tw_tamat_in.tween_property(tamat_box, "modulate:a", 1.0, 1.0)
	await tw_tamat_in.finished
	await _wait_beat_or_skip(2.6)
	if not is_inside_tree() or not is_instance_valid(overlay):
		return
	var tw_tamat_out := create_tween()
	tw_tamat_out.tween_property(tamat_box, "modulate:a", 0.0, 0.7)
	await tw_tamat_out.finished
	if is_instance_valid(tamat_box):
		tamat_box.queue_free()

	# 2) Credit Developer (scroll halus ke atas, bisa dilewati dengan SPACE / E / ESC)
	await _play_developer_credits(overlay)

	if is_instance_valid(overlay):
		overlay.queue_free()
	_lock_player(false)
	epilog_completed.emit()


func _play_developer_credits(overlay: CanvasLayer) -> void:
	if not is_inside_tree() or not is_instance_valid(overlay):
		return
	var vp := get_viewport().get_visible_rect().size
	var credit_root := Control.new()
	credit_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	credit_root.clip_contents = true
	overlay.add_child(credit_root)

	var scroll_box := VBoxContainer.new()
	scroll_box.position = Vector2(vp.x * 0.5 - 420.0, vp.y + 30.0)
	scroll_box.size = Vector2(840.0, 1100.0)
	scroll_box.add_theme_constant_override("separation", 18)
	credit_root.add_child(scroll_box)

	var entries: Array[Array] = [
		["ABYSSAL SURVIVAL", 42, Color(0.45, 0.96, 1.0, 1.0)],
		["CREDITS", 24, Color(0.78, 0.90, 0.98, 0.90)],
		["", 16, Color.WHITE],
		["GAME DESIGN & STORY", 18, Color(0.45, 0.94, 0.88, 1.0)],
		["Tim Pengembang Abyssal Survival", 24, Color(0.95, 0.98, 1.0, 1.0)],
		["", 10, Color.WHITE],
		["PROGRAMMING & GAMEPLAY", 18, Color(0.45, 0.94, 0.88, 1.0)],
		["Tim Pengembang Abyssal Survival", 24, Color(0.95, 0.98, 1.0, 1.0)],
		["", 10, Color.WHITE],
		["CHARACTER & ENVIRONMENT ART", 18, Color(0.45, 0.94, 0.88, 1.0)],
		["Tim Pengembang Abyssal Survival", 24, Color(0.95, 0.98, 1.0, 1.0)],
		["", 10, Color.WHITE],
		["AUDIO, BGM & SFX", 18, Color(0.45, 0.94, 0.88, 1.0)],
		["Tim Pengembang Abyssal Survival", 24, Color(0.95, 0.98, 1.0, 1.0)],
		["", 10, Color.WHITE],
		["ENGINE & TOOLS", 18, Color(0.45, 0.94, 0.88, 1.0)],
		["Godot Engine 4", 24, Color(0.95, 0.98, 1.0, 1.0)],
		["", 24, Color.WHITE],
		["TERIMA KASIH TELAH BERMAIN!", 30, Color(1.0, 0.88, 0.56, 1.0)],
		["\"Menjaga kehidupan yang telah dipercayakan Octa.\"", 20, Color(0.84, 0.74, 1.0, 0.92)],
	]
	for e in entries:
		var lbl := Label.new()
		lbl.text = String(e[0])
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", int(e[1]))
		lbl.add_theme_color_override("font_color", e[2])
		scroll_box.add_child(lbl)

	var skip_hint := Label.new()
	skip_hint.anchor_left = 1.0
	skip_hint.anchor_right = 1.0
	skip_hint.anchor_top = 1.0
	skip_hint.anchor_bottom = 1.0
	skip_hint.offset_left = -360.0
	skip_hint.offset_right = -28.0
	skip_hint.offset_top = -48.0
	skip_hint.offset_bottom = -18.0
	skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	skip_hint.text = "[SPACE / E / ESC] Lanjut ke Ringkasan  ▶"
	skip_hint.add_theme_font_size_override("font_size", 16)
	skip_hint.add_theme_color_override("font_color", Color(0.68, 0.86, 0.94, 0.78))
	credit_root.add_child(skip_hint)

	var scroll_speed := 72.0
	var min_lock := 0.8
	var elapsed := 0.0
	var end_y := -880.0
	while is_inside_tree() and is_instance_valid(credit_root) and scroll_box.position.y > end_y:
		await get_tree().process_frame
		if not is_inside_tree() or not is_instance_valid(credit_root):
			return
		var dt := get_process_delta_time()
		elapsed += dt
		scroll_box.position.y -= scroll_speed * dt
		if elapsed >= min_lock and (
			Input.is_action_just_pressed("interact")
			or Input.is_action_just_pressed("dash")
			or Input.is_action_just_pressed("ui_accept")
			or Input.is_action_just_pressed("ui_cancel")
		):
			break

	if is_instance_valid(credit_root):
		var tw_end := create_tween()
		tw_end.tween_property(credit_root, "modulate:a", 0.0, 0.45)
		await tw_end.finished
		if is_instance_valid(credit_root):
			credit_root.queue_free()


func _lock_player(locked: bool) -> void:
	if locked:
		_locked_player = get_tree().get_first_node_in_group("player") if get_tree() else null
	if _locked_player == null or not is_instance_valid(_locked_player):
		return
	if _locked_player.has_method("set_cutscene_lock"):
		_locked_player.set_cutscene_lock(locked)
	elif "can_move" in _locked_player:
		_locked_player.can_move = not locked
	if not locked:
		_locked_player = null


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_pulse_time * 3.0)
	var warn_blink := 0.4 + 0.6 * (0.5 + 0.5 * sin(_pulse_time * 6.5))

	# Bayangan alas pedestal kapsul
	draw_set_transform(Vector2(0.0, 74.0), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 82.0, Color(0.01, 0.03, 0.06, 0.62))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Pendar cahaya bioluminesen di lantai
	draw_circle(Vector2(0.0, -8.0), 96.0 + pulse * 8.0, Color(0.26, 0.94, 0.88, 0.14))
	draw_arc(Vector2(0.0, -8.0), 84.0 + pulse * 5.0, 0.0, TAU, 44, Color(0.36, 0.96, 0.88, 0.42), 2.0, true)

	# Pipa penghubung kiri & kanan ke konsol medis
	draw_line(Vector2(-60.0, -54.0), Vector2(-60.0, 44.0), Color(0.18, 0.30, 0.38, 1.0), 8.0)
	draw_line(Vector2(-60.0, 26.0), Vector2(-50.0, 26.0), Color(0.24, 0.42, 0.50, 1.0), 7.0)
	draw_line(Vector2(50.0, 30.0), Vector2(66.0, 30.0), Color(0.20, 0.46, 0.52, 1.0), 7.0)
	draw_line(Vector2(50.0, 30.0), Vector2(66.0, 30.0), Color(0.36, 1.0, 0.86, 0.55 + 0.35 * pulse), 2.8)

	# Tutup atas & pedestal bawah metalik bertingkat (diperbesar setara skala Opus/Elena)
	var body_rect := Rect2(-52.0, -86.0, 104.0, 144.0)
	draw_rect(Rect2(-62.0, -100.0, 124.0, 16.0), Color(0.11, 0.18, 0.25, 1.0), true)
	draw_rect(Rect2(-62.0, -100.0, 124.0, 16.0), Color(0.32, 0.62, 0.72, 0.85), false, 2.2)
	draw_rect(Rect2(-34.0, -110.0, 68.0, 12.0), Color(0.16, 0.25, 0.34, 1.0), true)

	draw_rect(Rect2(-66.0, 56.0, 132.0, 22.0), Color(0.10, 0.16, 0.23, 1.0), true)
	draw_rect(Rect2(-66.0, 56.0, 132.0, 22.0), Color(0.32, 0.62, 0.72, 0.85), false, 2.2)
	draw_rect(Rect2(-56.0, 48.0, 112.0, 10.0), Color(0.16, 0.26, 0.36, 1.0), true)
	# Lampu indikator LED status di pedestal bawah
	draw_circle(Vector2(-38.0, 67.0), 4.2, Color(1.0, 0.28, 0.32, warn_blink))
	draw_circle(Vector2(-20.0, 67.0), 4.2, Color(0.32, 0.98, 0.86, 0.85))
	draw_rect(Rect2(6.0, 62.0, 42.0, 10.0), Color(0.04, 0.14, 0.20, 1.0), true)
	draw_line(Vector2(10.0, 67.0), Vector2(44.0, 67.0), Color(0.38, 1.0, 0.82, 0.85), 2.2)

	# Badan tabung kaca + cairan penunjang kehidupan
	draw_rect(body_rect, Color(0.05, 0.22, 0.32, 0.92), true)
	draw_rect(Rect2(-44.0, -78.0, 88.0, 126.0), Color(0.20, 0.78, 0.82, 0.32 + 0.12 * pulse), true)

	# Gelembung halus naik di dalam cairan tabung
	for bi in range(5):
		var by := 40.0 - fmod(_pulse_time * (20.0 + float(bi) * 4.0) + float(bi) * 24.0, 110.0)
		var bx := -32.0 + float(bi) * 16.0 + sin(_pulse_time * 2.5 + float(bi)) * 3.0
		draw_arc(Vector2(bx, by), 2.8 + float(bi % 2), 0.0, TAU, 10, Color(0.70, 1.0, 0.98, 0.55), 1.3, true)

	# Elena (anak Dr. Nereus) mengambang lemah di dalam kapsul (fallback jika AnimatedSprite2D tidak ada)
	if get_node_or_null("ElenaIdleSprite") == null:
		if _world_elena_tex:
			var eh := 112.0
			var ew := eh * (float(_world_elena_tex.get_width()) / maxf(1.0, float(_world_elena_tex.get_height())))
			var bob := sin(_pulse_time * 2.0) * 2.5
			draw_texture_rect(_world_elena_tex, Rect2(-ew * 0.5, -66.0 + bob, ew, eh), false, Color(0.76, 0.92, 0.98, 0.92))
		else:
			draw_circle(Vector2(0.0, -14.0), 9.0, Color(0.04, 0.10, 0.16, 0.85))
			draw_rect(Rect2(-8.0, -4.0, 16.0, 22.0), Color(0.04, 0.10, 0.16, 0.85), true)

	# Bingkai kaca luar & kilau refleksi kaca
	draw_rect(body_rect, Color(0.45, 0.96, 0.96, 0.92), false, 3.2)
	draw_line(Vector2(-38.0, -74.0), Vector2(-38.0, 44.0), Color(0.88, 1.0, 1.0, 0.28), 4.5)
	draw_line(Vector2(38.0, -70.0), Vector2(38.0, 38.0), Color(0.88, 1.0, 1.0, 0.14), 2.2)

	# Konsol vial Recovery Formula di sisi kanan kapsul
	draw_rect(Rect2(64.0, 10.0, 26.0, 44.0), Color(0.10, 0.18, 0.26, 1.0), true)
	draw_rect(Rect2(64.0, 10.0, 26.0, 44.0), Color(0.34, 0.88, 0.92, 0.80), false, 2.0)
	draw_rect(Rect2(70.0, 17.0, 14.0, 28.0), Color(0.35, 1.0, 0.84, 0.95), true)
	draw_circle(Vector2(77.0, 31.0), 17.0 + pulse * 3.0, Color(0.35, 1.0, 0.84, 0.18))
