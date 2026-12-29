class_name BossHudHelper
extends RefCounted

# ============================================================
# BOSS HUD & PHASE 2 CINEMATIC CUTSCENE HELPER
# ============================================================
# Menyeragamkan bar HP boss agar solid/tidak transparan,
# menampilkan angka HP, serta menangani animasi sinematik
# transisi Fase 2 (boss ke tengah, kamera zoom ke boss, dan
# player terkunci sementara tanpa efek kuning/IMMUNE).
# ============================================================


class Phase2CutsceneController extends Node:
	var boss: Node2D = null
	var center_pos: Vector2 = Vector2.ZERO
	var move_time: float = 0.85
	var hold_time: float = 0.95
	var return_time: float = 0.65
	var zoom_scale: float = 1.45
	var shake_intensity: float = 9.0
	var shake_duration: float = 0.38
	var on_peak: Callable = Callable()

	var _player: Node2D = null
	var _player_cam: Camera2D = null
	var _cutscene_cam: Camera2D = null
	var _start_zoom: Vector2 = Vector2.ONE
	var _locked_player: bool = false
	var _cleaned_up: bool = false
	var _shake_mag: float = 0.0
	var _shake_timer: float = 0.0
	var _shake_total: float = 0.0

	func _process(delta: float) -> void:
		if _cutscene_cam != null and is_instance_valid(_cutscene_cam) and _shake_timer > 0.0:
			_shake_timer = maxf(0.0, _shake_timer - delta)
			var decay := _shake_timer / maxf(0.001, _shake_total)
			var mag := _shake_mag * decay
			_cutscene_cam.offset = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
			if _shake_timer <= 0.0:
				_cutscene_cam.offset = Vector2.ZERO
				_shake_mag = 0.0

	func _exit_tree() -> void:
		_cleanup()

	func run_sequence() -> void:
		if boss == null or not is_instance_valid(boss) or not is_inside_tree():
			_cleanup()
			queue_free()
			return

		var tree := get_tree()
		var scene_root := tree.current_scene
		_player = tree.get_first_node_in_group("player") as Node2D

		# 1. Kunci kontrol & aksi player selama sesi animasi berlangsung
		if _player != null and is_instance_valid(_player) and _player.has_method("set_cutscene_lock"):
			_player.set_cutscene_lock(true)
			_locked_player = true

		# 2. Siapkan kamera sinematik mulai tepat dari posisi & zoom kamera player sekarang
		if _player != null and is_instance_valid(_player):
			_player_cam = _player.get_node_or_null("Camera2D") as Camera2D

		var start_pos := _player.global_position if (_player != null and is_instance_valid(_player)) else boss.global_position
		_start_zoom = Vector2.ONE
		if _player_cam != null and is_instance_valid(_player_cam):
			start_pos = _player_cam.get_screen_center_position()
			_start_zoom = _player_cam.zoom

		if scene_root != null:
			_cutscene_cam = Camera2D.new()
			_cutscene_cam.name = "BossPhase2CutsceneCamera"
			_cutscene_cam.position_smoothing_enabled = false
			_cutscene_cam.limit_smoothed = false
			if _player_cam != null and is_instance_valid(_player_cam):
				_cutscene_cam.limit_left = _player_cam.limit_left
				_cutscene_cam.limit_right = _player_cam.limit_right
				_cutscene_cam.limit_top = _player_cam.limit_top
				_cutscene_cam.limit_bottom = _player_cam.limit_bottom
			_cutscene_cam.global_position = start_pos
			_cutscene_cam.zoom = _start_zoom
			scene_root.add_child(_cutscene_cam)
			_cutscene_cam.make_current()

		var target_zoom := _start_zoom * maxf(1.05, zoom_scale)
		var vp_size := get_viewport().get_visible_rect().size if get_viewport() else Vector2(1280.0, 720.0)
		var cam_center_target := _compute_clamped_cam_pos(center_pos, _cutscene_cam, target_zoom, vp_size)

		# 3. Tahap 1: Boss bergerak ke tengah + kamera pan & zoom in ke boss
		var enter_dur := maxf(0.25, move_time)
		var enter_tw := create_tween()
		enter_tw.set_parallel(true)
		enter_tw.tween_property(boss, "global_position", center_pos, enter_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if _cutscene_cam != null and is_instance_valid(_cutscene_cam):
			enter_tw.tween_property(_cutscene_cam, "global_position", cam_center_target, enter_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			enter_tw.tween_property(_cutscene_cam, "zoom", target_zoom, enter_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

		await enter_tw.finished
		if not _is_still_active():
			_finish_and_free()
			return

		# 4. Tahap 2: Puncak animasi Fase 2 di tengah arena
		if is_instance_valid(SfxManager):
			SfxManager.play("boss_phase2", -7.0, 0.96, 1.04, 400)
		if shake_intensity > 0.0 and shake_duration > 0.0:
			_shake_mag = shake_intensity
			_shake_total = shake_duration
			_shake_timer = shake_duration
		if on_peak.is_valid():
			on_peak.call()

		if hold_time > 0.0:
			await get_tree().create_timer(hold_time, false).timeout
			if not _is_still_active():
				_finish_and_free()
				return

		# 5. Tahap 3: Kamera zoom out & kembali mulus ke posisi player
		if _cutscene_cam != null and is_instance_valid(_cutscene_cam):
			_cutscene_cam.offset = Vector2.ZERO
			_shake_timer = 0.0
			var return_pos := start_pos
			if _player != null and is_instance_valid(_player):
				return_pos = _compute_clamped_cam_pos(_player.global_position, _player_cam, _start_zoom, vp_size)
			var ret_dur := maxf(0.2, return_time)
			var ret_tw := create_tween()
			ret_tw.set_parallel(true)
			ret_tw.tween_property(_cutscene_cam, "global_position", return_pos, ret_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			ret_tw.tween_property(_cutscene_cam, "zoom", _start_zoom, ret_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			await ret_tw.finished

		_finish_and_free()

	func _is_still_active() -> bool:
		if not is_instance_valid(self) or not is_inside_tree():
			return false
		if boss == null or not is_instance_valid(boss) or not boss.is_inside_tree():
			return false
		if "_is_dying" in boss and bool(boss.get("_is_dying")):
			return false
		return true

	func _compute_clamped_cam_pos(world_pos: Vector2, ref_cam: Camera2D, cam_zoom: Vector2, vp_size: Vector2) -> Vector2:
		if ref_cam == null or not is_instance_valid(ref_cam):
			return world_pos
		var half_view := (vp_size * 0.5) / Vector2(maxf(0.01, cam_zoom.x), maxf(0.01, cam_zoom.y))
		var out := world_pos
		var span_x := float(ref_cam.limit_right - ref_cam.limit_left)
		if span_x > half_view.x * 2.0:
			out.x = clampf(out.x, float(ref_cam.limit_left) + half_view.x, float(ref_cam.limit_right) - half_view.x)
		elif span_x > 0.0:
			out.x = float(ref_cam.limit_left + ref_cam.limit_right) * 0.5

		var span_y := float(ref_cam.limit_bottom - ref_cam.limit_top)
		if span_y > half_view.y * 2.0:
			out.y = clampf(out.y, float(ref_cam.limit_top) + half_view.y, float(ref_cam.limit_bottom) - half_view.y)
		elif span_y > 0.0:
			out.y = float(ref_cam.limit_top + ref_cam.limit_bottom) * 0.5
		return out

	func _cleanup() -> void:
		if _cleaned_up:
			return
		_cleaned_up = true

		if _player_cam != null and is_instance_valid(_player_cam) and _player_cam.is_inside_tree():
			_player_cam.make_current()
			_player_cam.reset_smoothing()

		if _cutscene_cam != null and is_instance_valid(_cutscene_cam):
			_cutscene_cam.queue_free()
		_cutscene_cam = null

		if _locked_player and _player != null and is_instance_valid(_player) and _player.has_method("set_cutscene_lock"):
			_player.set_cutscene_lock(false)
		_locked_player = false

	func _finish_and_free() -> void:
		_cleanup()
		if is_instance_valid(self):
			queue_free()


static func play_phase2_cutscene(boss: Node2D, center_pos: Vector2, cfg: Dictionary = {}) -> void:
	if boss == null or not is_instance_valid(boss) or not boss.is_inside_tree():
		return
	var scene_root := boss.get_tree().current_scene
	if scene_root == null:
		return

	var ctrl := Phase2CutsceneController.new()
	ctrl.name = "Phase2CutsceneController"
	ctrl.boss = boss
	ctrl.center_pos = center_pos
	ctrl.move_time = float(cfg.get("move_time", 0.85))
	ctrl.hold_time = float(cfg.get("hold_time", 0.95))
	ctrl.return_time = float(cfg.get("return_time", 0.65))
	ctrl.zoom_scale = float(cfg.get("zoom_scale", 1.45))
	ctrl.shake_intensity = float(cfg.get("shake_intensity", 9.0))
	ctrl.shake_duration = float(cfg.get("shake_duration", 0.38))
	if cfg.has("on_peak") and cfg["on_peak"] is Callable:
		ctrl.on_peak = cfg["on_peak"]

	scene_root.add_child(ctrl)
	await ctrl.run_sequence()


static func style_boss_hud(
	boss: Node2D,
	health_bar: ProgressBar,
	title_label: Label,
	fill_color: Color = Color(0.92, 0.16, 0.24, 1.0)
) -> void:
	if health_bar == null:
		return

	var canvas := health_bar.get_parent() as CanvasLayer
	if canvas:
		canvas.layer = 6

	# Background bar yang solid & kontras (tidak transparan)
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.05, 0.07, 0.11, 0.97)
	bg_style.border_color = Color(0.86, 0.94, 1.0, 0.95)
	bg_style.set_border_width_all(3)
	bg_style.set_corner_radius_all(6)
	bg_style.shadow_color = Color(0.0, 0.0, 0.0, 0.72)
	bg_style.shadow_size = 6

	# Fill bar 100% opaque + highlight border
	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = Color(fill_color.r, fill_color.g, fill_color.b, 1.0)
	fill_style.border_color = Color(1.0, 1.0, 1.0, 0.35)
	fill_style.border_width_top = 2
	fill_style.set_corner_radius_all(4)

	health_bar.modulate = Color.WHITE
	health_bar.self_modulate = Color.WHITE
	health_bar.add_theme_stylebox_override("background", bg_style)
	health_bar.add_theme_stylebox_override("fill", fill_style)
	health_bar.set_meta("normal_fill_style", fill_style)

	# Pastikan teks HP tampil jelas di dalam bar
	var hp_lbl := health_bar.get_node_or_null("HpValueLabel") as Label
	if hp_lbl == null:
		hp_lbl = Label.new()
		hp_lbl.name = "HpValueLabel"
		hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_lbl.add_theme_font_size_override("font_size", 18)
		hp_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
		hp_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 1.0))
		hp_lbl.add_theme_constant_override("outline_size", 4)
		health_bar.add_child(hp_lbl)

	if title_label:
		title_label.add_theme_font_size_override("font_size", 22)
		title_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 1.0))
		title_label.add_theme_constant_override("outline_size", 5)

	update_health(health_bar, int(health_bar.value), int(health_bar.max_value))
	if boss:
		boss.set_meta("boss_hud_styled", true)


static func update_health(health_bar: ProgressBar, current_hp: int, max_hp: int, _unused_immune: bool = false) -> void:
	if health_bar == null:
		return
	health_bar.max_value = maxi(1, max_hp)
	health_bar.value = clampi(current_hp, 0, maxi(1, max_hp))
	var hp_lbl := health_bar.get_node_or_null("HpValueLabel") as Label
	if hp_lbl:
		hp_lbl.text = "%d / %d" % [maxi(0, current_hp), maxi(1, max_hp)]
