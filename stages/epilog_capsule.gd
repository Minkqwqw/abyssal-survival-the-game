class_name EpilogCapsule
extends Area2D

signal epilog_completed

@export var optional_video_path: String = "res://assets/cutscene/epilog_capsule.ogv"

@onready var prompt_label: Label = get_node_or_null("PromptLabel")

var _player_inside: bool = false
var _activated: bool = false
var _pulse_time: float = 0.0
var _beacon_light: PointLight2D = null
var _locked_player: Node = null


class EpilogCutsceneCanvas extends Control:
	var beat_index: int = 0
	var beat_elapsed: float = 0.0
	var eye_open: float = 0.0
	var _bubbles: Array[Dictionary] = []

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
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

		# Mysterious small silhouette inside capsule ([REDACTED] — no identity shown)
		var sil_y := cy + 16.0 + sin(beat_elapsed * 1.4) * 5.0
		var sil_col := Color(0.04, 0.07, 0.12, 0.92)
		draw_circle(Vector2(cx, sil_y - 54.0), 34.0, sil_col)
		var body_pts := PackedVector2Array([
			Vector2(cx - 28.0, sil_y - 22.0),
			Vector2(cx + 28.0, sil_y - 22.0),
			Vector2(cx + 38.0, sil_y + 72.0),
			Vector2(cx - 38.0, sil_y + 72.0),
		])
		draw_colored_polygon(body_pts, sil_col)

		# Soft luminous eyes slowly opening in Beat 2 (EPI_CUTSCENE_03)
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
		prompt_label.text = "[E] Masukkan Obat"
		prompt_label.visible = false

	_setup_beacon_light()
	queue_redraw()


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
		prompt_label.position.y = -114.0 + sin(_pulse_time * 4.4) * 3.5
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

	var caption_lbl := Label.new()
	caption_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption_lbl.add_theme_font_size_override("font_size", 24)
	caption_lbl.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0, 1.0))
	caption_panel.add_child(caption_lbl)

	var beats: Array[Dictionary] = []
	if is_instance_valid(LoreDatabase):
		beats = LoreDatabase.get_event_dialogue("epilog_cutscene")

	var beat_durations: Array[float] = [3.4, 3.4, 3.6]
	for i in range(3):
		canvas.beat_index = i
		canvas.beat_elapsed = 0.0
		if i < beats.size():
			caption_lbl.text = String(beats[i].get("text", ""))
		if i == 0 and is_instance_valid(SfxManager):
			SfxManager.play("terminal_beep", -9.0, 0.98, 1.02)
		elif i == 2 and is_instance_valid(SfxManager):
			SfxManager.play("heal", -9.0, 0.96, 1.0)
		await _wait_beat_or_skip(beat_durations[i])
		if not is_instance_valid(overlay):
			return

	await _execute_cut_to_black(overlay)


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
	# EPI_END: Instant hard Cut to Black + STOP audio (misteri dibiarkan terbuka)
	if is_instance_valid(BgmManager):
		BgmManager.stop_bgm()
		if BgmManager.has_method("set_ambience_enabled"):
			BgmManager.set_ambience_enabled(false)

	var black := ColorRect.new()
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.color = Color(0.0, 0.0, 0.0, 1.0)
	overlay.add_child(black)

	await get_tree().create_timer(2.4).timeout

	if is_instance_valid(overlay):
		overlay.queue_free()
	_lock_player(false)
	epilog_completed.emit()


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

	# Ground shadow
	draw_set_transform(Vector2(0.0, 44.0), 0.0, Vector2(1.0, 0.34))
	draw_circle(Vector2.ZERO, 48.0, Color(0.02, 0.04, 0.08, 0.55))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Soft bioluminescent aura
	draw_circle(Vector2.ZERO, 56.0 + pulse * 8.0, Color(0.28, 0.94, 0.86, 0.14))
	draw_arc(Vector2.ZERO, 48.0 + pulse * 6.0, 0.0, TAU, 36, Color(0.36, 0.96, 0.88, 0.45), 2.0, true)

	# Medical Capsule cylinder
	var body_rect := Rect2(-26.0, -48.0, 52.0, 82.0)
	draw_rect(Rect2(-32.0, -56.0, 64.0, 12.0), Color(0.14, 0.22, 0.30, 1.0), true)
	draw_rect(Rect2(-34.0, 32.0, 68.0, 14.0), Color(0.14, 0.22, 0.30, 1.0), true)
	draw_rect(body_rect, Color(0.06, 0.26, 0.34, 0.92), true)
	draw_rect(Rect2(-19.0, -40.0, 38.0, 66.0), Color(0.22, 0.82, 0.80, 0.36 + 0.14 * pulse), true)
	# Small faint mystery silhouette inside
	draw_circle(Vector2(0.0, -14.0), 9.0, Color(0.04, 0.10, 0.16, 0.85))
	draw_rect(Rect2(-8.0, -4.0, 16.0, 22.0), Color(0.04, 0.10, 0.16, 0.85), true)
	draw_rect(body_rect, Color(0.42, 0.96, 0.92, 0.92), false, 2.6)

	# Glowing Recovery Formula vial beside capsule
	draw_rect(Rect2(34.0, 10.0, 12.0, 24.0), Color(0.35, 1.0, 0.84, 0.95), true)
	draw_rect(Rect2(34.0, 10.0, 12.0, 24.0), Color(0.92, 1.0, 1.0, 0.90), false, 1.5)
	draw_circle(Vector2(40.0, 22.0), 14.0 + pulse * 3.0, Color(0.35, 1.0, 0.84, 0.18))
