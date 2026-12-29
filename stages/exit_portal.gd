extends Area2D

signal door_proximity_changed(is_near: bool)

enum PortalMode {
	STAGE_SELECT,
	STAGE_EXIT,
}

const LEVEL_THEMES: Dictionary = {
	1: {
		"frame": Color(0.11, 0.22, 0.28, 0.96),
		"frame_hi": Color(0.32, 0.66, 0.74, 0.95),
		"leaf": Color(0.14, 0.30, 0.36, 0.96),
		"leaf_trim": Color(0.24, 0.56, 0.62, 0.92),
		"accent": Color(0.22, 0.96, 0.86, 1.0),
		"core": Color(0.75, 1.0, 0.98, 1.0),
		"style": "lab",
	},
	2: {
		"frame": Color(0.25, 0.12, 0.14, 0.96),
		"frame_hi": Color(0.76, 0.30, 0.28, 0.95),
		"leaf": Color(0.34, 0.14, 0.16, 0.96),
		"leaf_trim": Color(0.84, 0.34, 0.28, 0.92),
		"accent": Color(1.0, 0.42, 0.30, 1.0),
		"core": Color(1.0, 0.86, 0.68, 1.0),
		"style": "reef",
	},
	3: {
		"frame": Color(0.17, 0.11, 0.27, 0.96),
		"frame_hi": Color(0.58, 0.36, 0.92, 0.95),
		"leaf": Color(0.22, 0.13, 0.36, 0.96),
		"leaf_trim": Color(0.64, 0.38, 1.0, 0.92),
		"accent": Color(0.76, 0.46, 1.0, 1.0),
		"core": Color(0.94, 0.84, 1.0, 1.0),
		"style": "cavern",
	},
	4: {
		"frame": Color(0.15, 0.19, 0.14, 0.96),
		"frame_hi": Color(0.78, 0.68, 0.18, 0.95),
		"leaf": Color(0.18, 0.24, 0.16, 0.96),
		"leaf_trim": Color(0.56, 0.72, 0.22, 0.92),
		"accent": Color(0.36, 0.98, 0.42, 1.0),
		"core": Color(0.86, 1.0, 0.65, 1.0),
		"style": "biohazard",
	},
	5: {
		"frame": Color(0.18, 0.09, 0.20, 0.96),
		"frame_hi": Color(0.86, 0.24, 0.54, 0.95),
		"leaf": Color(0.24, 0.11, 0.26, 0.96),
		"leaf_trim": Color(0.96, 0.26, 0.56, 0.92),
		"accent": Color(1.0, 0.30, 0.64, 1.0),
		"core": Color(0.50, 0.98, 1.0, 1.0),
		"style": "abyss",
	},
}

@export var portal_mode: PortalMode = PortalMode.STAGE_EXIT
@export_range(1, 3) var target_stage_id: int = 1
@export var auto_trigger: bool = false
@export var custom_title: String = ""
@export var exit_unlocked: bool = false
@export var door_size: Vector2 = Vector2(128.0, 104.0)

@export_group("Proximity Door Animation (2-5m)")
@export var meters_to_pixels: float = 80.0
@export_range(2.0, 5.0, 0.1) var proximity_open_meters: float = 3.8
@export_range(2.5, 6.0, 0.1) var proximity_close_meters: float = 4.8
@export var door_open_duration: float = 0.44

@onready var outer_frame: ColorRect = get_node_or_null("OuterFrame")
@onready var inner_glow: ColorRect = get_node_or_null("InnerGlow")
@onready var border_line: Line2D = get_node_or_null("BorderLine")
@onready var door_sprite: AnimatedSprite2D = get_node_or_null("DoorAnimatedSprite")
@onready var door_panels: Node2D = get_node_or_null("DoorPanels")
@onready var collider: CollisionShape2D = get_node_or_null("CollisionShape2D")
@onready var title_label: Label = get_node_or_null("TitleLabel")
@onready var status_label: Label = get_node_or_null("StatusLabel")
@onready var prompt_label: Label = get_node_or_null("PromptLabel")

var _level_id: int = 1
var _is_boss_exit: bool = false
var _theme: Dictionary = LEVEL_THEMES[1]
var _player_inside: bool = false
var _player_near_door: bool = false
var _door_anim_open: bool = false
var _door_open_progress: float = 0.0
var _cutscene_door_override: bool = false
var _triggered: bool = false
var _door_tween: Tween = null
var _pulse_time: float = 0.0
var _prompt_base_y: float = 72.0
var _door_light: PointLight2D = null
var _door_light_tween: Tween = null
var _light_base_energy: float = 0.55
var _light_base_scale: float = 1.6
var _light_base_color: Color = Color(0.95, 0.28, 0.36, 1.0)


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	if is_instance_valid(StageManager) and not StageManager.stage_unlocked.is_connected(_on_stage_unlocked):
		StageManager.stage_unlocked.connect(_on_stage_unlocked)

	# Sembunyikan node placeholder lama agar visual kustom per-level tampil bersih & presisi
	for legacy in [outer_frame, inner_glow, border_line, door_sprite, door_panels]:
		if legacy:
			legacy.visible = false

	if prompt_label:
		prompt_label.visible = false

	_sync_layout()
	_update_visuals()


func apply_level_theme(level_id: int, is_boss_exit: bool = false) -> void:
	_level_id = clampi(level_id, 1, 5)
	_is_boss_exit = is_boss_exit
	_theme = LEVEL_THEMES.get(_level_id, LEVEL_THEMES[1]).duplicate()
	if _level_id == 5 and _is_boss_exit:
		# Gerbang akhir ekspedisi di Level 5 Stage 3: aksen cyan-emas epik
		_theme["accent"] = Color(0.32, 0.96, 1.0, 1.0)
		_theme["frame_hi"] = Color(0.95, 0.72, 0.34, 0.96)
		_theme["core"] = Color(1.0, 0.96, 0.78, 1.0)
	_ensure_level3_light()
	_sync_layout()
	_update_visuals()
	queue_redraw()


func _ensure_level3_light() -> void:
	if _level_id != 3:
		if _door_light and is_instance_valid(_door_light):
			_door_light.queue_free()
			_door_light = null
		return
	if _door_light != null and is_instance_valid(_door_light):
		return
	var tex := GradientTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(0.85, 0.70, 1.0, 0.55),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	tex.gradient = grad

	_door_light = PointLight2D.new()
	_door_light.name = "DoorBeaconLight"
	_door_light.texture = tex
	_light_base_scale = 1.6
	_light_base_energy = 0.55
	_light_base_color = Color(0.95, 0.28, 0.36, 1.0)
	_door_light.scale = Vector2(_light_base_scale, _light_base_scale)
	_door_light.energy = _light_base_energy
	_door_light.color = _light_base_color
	_door_light.position = Vector2(0.0, 18.0)
	add_child(_door_light)

	# Pastikan label pintu tetap terbaca jelas di kegelapan Lantai 3
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	for lbl in [title_label, status_label, prompt_label]:
		if lbl:
			lbl.material = unshaded


func _transition_door_light(unlocked: bool, near_open: bool, duration: float = 1.6) -> void:
	if _door_light == null or not is_instance_valid(_door_light):
		return
	if _door_light_tween and _door_light_tween.is_running():
		_door_light_tween.kill()

	var accent: Color = _theme.get("accent", Color(0.76, 0.46, 1.0, 1.0))
	var target_col := accent.lightened(0.14) if unlocked else Color(0.95, 0.26, 0.34, 1.0)
	var target_energy := (1.75 if near_open else 1.48) if unlocked else 0.55
	var target_scale := (4.1 if near_open else 3.4) if unlocked else 1.6

	_door_light_tween = create_tween()
	_door_light_tween.set_parallel(true)
	_door_light_tween.tween_property(self, "_light_base_color", target_col, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_door_light_tween.tween_property(self, "_light_base_energy", target_energy, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_door_light_tween.tween_property(self, "_light_base_scale", target_scale, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _sync_layout() -> void:
	var half_h := door_size.y * 0.5
	var interact_w := maxf(184.0, door_size.x + 44.0)
	var interact_h := 185.0

	if collider:
		# Posisikan zona interaksi di lantai tepat di depan ambang pintu agar selalu mudah dijangkau player
		collider.position = Vector2(0.0, half_h + 70.0)
		var rect_shape := RectangleShape2D.new()
		rect_shape.size = Vector2(interact_w, interact_h)
		collider.shape = rect_shape

	if title_label:
		title_label.z_index = 6
		title_label.offset_left = -160.0
		title_label.offset_right = 160.0
		title_label.offset_top = -half_h - 32.0
		title_label.offset_bottom = -half_h - 4.0
		title_label.add_theme_font_size_override("font_size", 17)

	if status_label:
		status_label.z_index = 6
		status_label.offset_left = -140.0
		status_label.offset_right = 140.0
		status_label.offset_top = half_h - 28.0
		status_label.offset_bottom = half_h - 2.0
		status_label.add_theme_font_size_override("font_size", 15)

	if prompt_label:
		prompt_label.z_index = 8
		_prompt_base_y = half_h + 14.0
		prompt_label.offset_left = -200.0
		prompt_label.offset_right = 200.0
		prompt_label.offset_top = _prompt_base_y
		prompt_label.offset_bottom = _prompt_base_y + 34.0
		prompt_label.add_theme_font_size_override("font_size", 19)


func _physics_process(delta: float) -> void:
	_pulse_time += delta
	var unlocked := is_portal_active()

	if _door_light and is_instance_valid(_door_light):
		var breath_amp := 0.14 if unlocked else 0.06
		var breath_spd := 3.2 if unlocked else 2.2
		_door_light.color = _light_base_color
		_door_light.energy = _light_base_energy + breath_amp * sin(_pulse_time * breath_spd)
		var sc := _light_base_scale + (0.14 if unlocked else 0.04) * sin(_pulse_time * breath_spd)
		_door_light.scale = Vector2(sc, sc)

	if prompt_label and prompt_label.visible:
		var bob := sin(_pulse_time * 5.0) * 3.0
		prompt_label.offset_top = _prompt_base_y + bob
		prompt_label.offset_bottom = _prompt_base_y + 34.0 + bob

	if _cutscene_door_override:
		queue_redraw()
		return

	if not unlocked:
		if _door_anim_open or _player_near_door:
			_player_near_door = false
			_animate_door(false)
		queue_redraw()
		return

	# Cek jarak player terhadap ambang pintu (2 - 5 meter)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and is_instance_valid(player):
		var threshold_pos := global_position + Vector2(0.0, door_size.y * 0.5)
		var dist_px := threshold_pos.distance_to(player.global_position)
		var open_px := proximity_open_meters * meters_to_pixels
		var close_px := maxf(open_px + 36.0, proximity_close_meters * meters_to_pixels)

		if not _player_near_door and dist_px <= open_px:
			_player_near_door = true
			_animate_door(true)
			_transition_door_light(true, true, 0.75)
			door_proximity_changed.emit(true)
			_update_visuals()
		elif _player_near_door and dist_px > close_px:
			_player_near_door = false
			_animate_door(false)
			_transition_door_light(true, false, 0.85)
			door_proximity_changed.emit(false)
			_update_visuals()

	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not _player_inside or _triggered:
		return

	if event.is_action_pressed("interact"):
		_try_activate_portal()


func set_exit_unlocked(unlocked: bool) -> void:
	var changed := (exit_unlocked != unlocked)
	exit_unlocked = unlocked
	if not unlocked:
		_player_near_door = false
		_animate_door(false)
		_transition_door_light(false, false, 0.6)
	elif changed:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player and is_instance_valid(player):
			var threshold_pos := global_position + Vector2(0.0, door_size.y * 0.5)
			var dist_px := threshold_pos.distance_to(player.global_position)
			if dist_px <= proximity_open_meters * meters_to_pixels:
				_player_near_door = true
				_animate_door(true)
			else:
				_animate_door(false)
		_transition_door_light(true, _player_near_door, 1.8)
	_update_visuals()
	queue_redraw()


func is_portal_active() -> bool:
	if portal_mode == PortalMode.STAGE_EXIT:
		return exit_unlocked
	return StageManager.is_stage_unlocked(target_stage_id)


func _is_final_stage_exit() -> bool:
	return (
		portal_mode == PortalMode.STAGE_EXIT
		and is_instance_valid(StageManager)
		and target_stage_id >= StageManager.TOTAL_STAGES
		and StageManager.current_level_id >= StageManager.TOTAL_LEVELS
	)


func _should_go_to_epilog_room() -> bool:
	if not _is_final_stage_exit():
		return false
	if is_instance_valid(LobbyProgressState) and LobbyProgressState.ending_completed:
		return false
	return true


func set_cutscene_door_open(open_state: bool) -> void:
	_cutscene_door_override = open_state
	_door_anim_open = open_state
	if _door_tween and _door_tween.is_running():
		_door_tween.kill()
	var target_open := 1.0 if open_state else 0.0
	_door_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_door_tween.tween_property(self, "_door_open_progress", target_open, door_open_duration)
	queue_redraw()


func _animate_door(open_state: bool) -> void:
	var was_open := _door_anim_open
	_door_anim_open = open_state

	if open_state and not was_open and is_portal_active() and is_instance_valid(SfxManager):
		SfxManager.play("portal_open", -10.0, 0.96, 1.04, 300)

	if _door_tween and _door_tween.is_running():
		_door_tween.kill()

	var target_open := 1.0 if (is_portal_active() and open_state) else 0.0
	_door_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_door_tween.tween_property(self, "_door_open_progress", target_open, door_open_duration)


func _update_visuals() -> void:
	if not is_inside_tree():
		return

	var unlocked := is_portal_active()
	var accent: Color = _theme.get("accent", Color(0.30, 0.96, 0.88, 1.0))

	if portal_mode == PortalMode.STAGE_EXIT:
		if title_label:
			title_label.text = custom_title if custom_title != "" else "PINTU KELUAR"
			title_label.modulate = accent.lightened(0.35) if unlocked else Color(0.84, 0.88, 0.94, 0.88)
		if status_label:
			if unlocked:
				if _door_anim_open:
					if target_stage_id < StageManager.TOTAL_STAGES:
						status_label.text = "TERBUKA"
					elif _should_go_to_epilog_room():
						status_label.text = "RUANG EPILOG"
					else:
						status_label.text = "KE LOBBY"
					status_label.modulate = accent.lightened(0.35)
				else:
					status_label.text = "TERBUKA (DEKATI)"
					status_label.modulate = Color(1.0, 0.94, 0.55)
			else:
				status_label.text = "TERKUNCI"
				status_label.modulate = Color(1.0, 0.45, 0.45, 0.92)
	else:
		if title_label:
			title_label.text = custom_title if custom_title != "" else ("STAGE %d" % target_stage_id)
		if status_label:
			status_label.text = "TERBUKA" if unlocked else "TERKUNCI"
			status_label.modulate = accent.lightened(0.3) if unlocked else Color(0.75, 0.75, 0.8)

	_update_prompt()
	queue_redraw()


func _update_prompt() -> void:
	if not prompt_label:
		return
	if not _player_inside:
		prompt_label.visible = false
		return

	prompt_label.visible = true
	if is_portal_active():
		if target_stage_id < StageManager.TOTAL_STAGES:
			prompt_label.text = "[E] Lanjut ke Stage Berikutnya"
		elif _should_go_to_epilog_room():
			prompt_label.text = "[E] Masuk ke Ruang Epilog"
		else:
			prompt_label.text = "[E] Kembali ke Lobby"
		prompt_label.modulate = Color(1.0, 1.0, 1.0)
	elif portal_mode == PortalMode.STAGE_EXIT:
		prompt_label.text = "Terkunci (Selesaikan Stage Dulu)"
		prompt_label.modulate = Color(1.0, 0.45, 0.45)
	else:
		prompt_label.text = "Terkunci (Selesaikan Stage %d)" % (target_stage_id - 1)
		prompt_label.modulate = Color(1.0, 0.45, 0.45)


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return

	_player_inside = true
	if is_portal_active() and not _door_anim_open:
		_player_near_door = true
		_animate_door(true)
	_update_visuals()

	if auto_trigger and is_portal_active():
		_try_activate_portal()


func _on_body_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return

	_player_inside = false
	_update_prompt()


func _on_stage_unlocked(_new_max_stage: int) -> void:
	_update_visuals()


func _try_activate_portal() -> void:
	if _triggered:
		return
	if not is_portal_active():
		if is_instance_valid(SfxManager):
			SfxManager.play("ui_error", -10.5, 0.95, 1.05, 200)
		return
	var _p := get_tree().get_first_node_in_group("player")
	if _p == null or not is_instance_valid(_p):
		return
	if "_is_dead" in _p and bool(_p.get("_is_dead")):
		return

	_triggered = true
	if is_instance_valid(SfxManager):
		SfxManager.play("portal_enter", -8.0, 0.98, 1.03)
	if portal_mode == PortalMode.STAGE_EXIT:
		var stage_root := get_tree().current_scene
		if target_stage_id >= StageManager.TOTAL_STAGES and not _should_go_to_epilog_room() and stage_root and stage_root.has_method("show_level_win_popup"):
			stage_root.show_level_win_popup()
		else:
			StageManager.complete_stage(target_stage_id)
	else:
		StageManager.load_stage(target_stage_id)


# ============================================================
# CUSTOM THEMED DOOR RENDERING (PER-LEVEL HYDRAULIC PORTAL)
# ============================================================

func _draw() -> void:
	var w := door_size.x
	var h := door_size.y
	var hw := w * 0.5
	var hh := h * 0.5
	var frame_t := 9.0
	var inner_w := maxf(24.0, w - frame_t * 2.0)
	var inner_h := maxf(24.0, h - frame_t * 2.0)
	var ihw := inner_w * 0.5
	var ihh := inner_h * 0.5

	var unlocked := is_portal_active()
	var open_p := clampf(_door_open_progress, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(_pulse_time * 4.2)

	var col_frame: Color = _theme.get("frame", Color(0.11, 0.22, 0.28, 0.96))
	var col_frame_hi: Color = _theme.get("frame_hi", Color(0.32, 0.66, 0.74, 0.95))
	var col_leaf: Color = _theme.get("leaf", Color(0.14, 0.30, 0.36, 0.96))
	var col_leaf_trim: Color = _theme.get("leaf_trim", Color(0.24, 0.56, 0.62, 0.92))
	var col_accent: Color = _theme.get("accent", Color(0.22, 0.96, 0.86, 1.0))
	var col_core: Color = _theme.get("core", Color(0.78, 1.0, 0.98, 1.0))
	var style_name: String = String(_theme.get("style", "lab"))

	# 1. Cahaya tumpah ke lantai di depan ambang pintu saat pintu terbuka/unlocked
	if unlocked:
		var spill_alpha := lerpf(0.16, 0.38, open_p) * (0.85 + 0.15 * pulse)
		var spill_h := lerpf(28.0, 62.0, open_p)
		var spill_poly := PackedVector2Array([
			Vector2(-ihw, hh),
			Vector2(ihw, hh),
			Vector2(ihw + 26.0, hh + spill_h),
			Vector2(-ihw - 26.0, hh + spill_h),
		])
		draw_colored_polygon(spill_poly, Color(col_accent.r, col_accent.g, col_accent.b, spill_alpha))
		# Garis ambang menyala
		draw_line(Vector2(-ihw, hh + 1.0), Vector2(ihw, hh + 1.0), Color(col_core.r, col_core.g, col_core.b, 0.55 + 0.35 * open_p), 3.0)

	# 2. Bayangan & bingkai luar logam berat
	draw_rect(Rect2(-hw - 3.0, -hh - 3.0, w + 6.0, h + 6.0), Color(0.02, 0.03, 0.06, 0.78), true)
	draw_rect(Rect2(-hw, -hh, w, h), col_frame, true)
	draw_rect(Rect2(-hw, -hh, w, h), col_frame_hi if unlocked else col_frame_hi.darkened(0.35), false, 2.5)

	# 3. Interior Portal Energi (terlihat saat daun pintu mulai bergeser membuka)
	var inner_rect := Rect2(-ihw, -ihh, inner_w, inner_h)
	if unlocked:
		var bg_portal := col_accent.darkened(0.55)
		bg_portal.a = 0.95
		draw_rect(inner_rect, bg_portal, true)
		var glow_a := lerpf(0.35, 0.85, open_p)
		draw_rect(Rect2(-ihw * 0.78, -ihh + 4.0, inner_w * 0.78, inner_h - 8.0), Color(col_accent.r, col_accent.g, col_accent.b, glow_a * 0.55), true)
		# Cincin energi portal berdenyut
		if open_p > 0.08:
			var max_r := minf(ihw, ihh) * 0.92
			for i in range(3):
				var phase_r := fmod(_pulse_time * 0.85 + float(i) * 0.33, 1.0)
				var rr := max_r * phase_r
				var ra := (1.0 - phase_r) * open_p * 0.88
				draw_arc(Vector2.ZERO, rr, 0.0, TAU, 24, Color(col_core.r, col_core.g, col_core.b, ra), 2.4, true)
			# Inti portal terang di tengah
			draw_circle(Vector2.ZERO, max_r * 0.26 * (0.9 + 0.1 * pulse), Color(col_core.r, col_core.g, col_core.b, 0.65 * open_p))
	else:
		draw_rect(inner_rect, Color(0.04, 0.05, 0.09, 0.95), true)

	# 4. Daun Pintu Kiri & Kanan yang bergeser rapi ke dalam saku dinding
	var visible_leaf_w := ihw * (1.0 - open_p * 0.92)
	if visible_leaf_w > 2.5:
		var left_rect := Rect2(-ihw, -ihh, visible_leaf_w, inner_h)
		var right_rect := Rect2(ihw - visible_leaf_w, -ihh, visible_leaf_w, inner_h)

		# Badan daun pintu
		draw_rect(left_rect, col_leaf, true)
		draw_rect(right_rect, col_leaf, true)

		# Panel bevel dalam pada tiap daun pintu
		if visible_leaf_w > 14.0:
			var pad := 6.0
			var l_inset := Rect2(left_rect.position.x + pad, left_rect.position.y + pad, visible_leaf_w - pad * 1.6, inner_h - pad * 2.0)
			var r_inset := Rect2(right_rect.position.x + pad * 0.6, right_rect.position.y + pad, visible_leaf_w - pad * 1.6, inner_h - pad * 2.0)
			var panel_dark := col_leaf.darkened(0.24)
			draw_rect(l_inset, panel_dark, true)
			draw_rect(r_inset, panel_dark, true)
			draw_rect(l_inset, col_leaf_trim, false, 1.6)
			draw_rect(r_inset, col_leaf_trim, false, 1.6)

			# Detail garis gaya khusus per level
			if style_name == "biohazard":
				# Garis diagonal peringatan kuning-gelap pada daun pintu Level 4
				var stripe_col := Color(0.95, 0.78, 0.16, 0.45)
				for s in range(-1, 2):
					var sy := float(s) * 20.0
					draw_line(Vector2(l_inset.position.x + 3.0, sy - 8.0), Vector2(l_inset.end.x - 3.0, sy + 8.0), stripe_col, 3.0)
					draw_line(Vector2(r_inset.position.x + 3.0, sy + 8.0), Vector2(r_inset.end.x - 3.0, sy - 8.0), stripe_col, 3.0)
			elif style_name == "cavern" or style_name == "abyss":
				# Alur energi kristal/rift vertikal pada daun pintu Level 3 & 5
				var seam_col := Color(col_accent.r, col_accent.g, col_accent.b, 0.55 if unlocked else 0.25)
				var lx := l_inset.position.x + l_inset.size.x * 0.5
				var rx := r_inset.position.x + r_inset.size.x * 0.5
				draw_line(Vector2(lx, l_inset.position.y + 6.0), Vector2(lx, l_inset.end.y - 6.0), seam_col, 2.2)
				draw_line(Vector2(rx, r_inset.position.y + 6.0), Vector2(rx, r_inset.end.y - 6.0), seam_col, 2.2)
			else:
				# Garis panel hidrolik horizontal (Lab & Reef)
				var bar_col := Color(col_frame_hi.r, col_frame_hi.g, col_frame_hi.b, 0.45)
				for sy in [-inner_h * 0.16, inner_h * 0.16]:
					draw_line(Vector2(l_inset.position.x + 4.0, sy), Vector2(l_inset.end.x - 4.0, sy), bar_col, 2.0)
					draw_line(Vector2(r_inset.position.x + 4.0, sy), Vector2(r_inset.end.x - 4.0, sy), bar_col, 2.0)

		# Tepian pertemuan tengah (menyala sesuai tema saat unlocked)
		var edge_col := Color(col_accent.r, col_accent.g, col_accent.b, 0.88) if unlocked else Color(0.06, 0.08, 0.12, 0.95)
		draw_line(Vector2(left_rect.end.x, -ihh), Vector2(left_rect.end.x, ihh), edge_col, 2.5)
		draw_line(Vector2(right_rect.position.x, -ihh), Vector2(right_rect.position.x, ihh), edge_col, 2.5)

	# 5. Segel Kunci Merah di tengah saat TERKUNCI
	if not unlocked:
		var lock_r := 14.0
		var blink := 0.72 + 0.28 * sin(_pulse_time * 3.6)
		draw_circle(Vector2.ZERO, lock_r + 3.0, Color(0.05, 0.04, 0.08, 0.92))
		draw_circle(Vector2.ZERO, lock_r, Color(0.95, 0.20, 0.24, 0.25 * blink))
		draw_arc(Vector2.ZERO, lock_r, 0.0, TAU, 20, Color(1.0, 0.26, 0.28, 0.95 * blink), 3.0, true)
		draw_circle(Vector2.ZERO, 5.0, Color(1.0, 0.34, 0.32, 0.95 * blink))
	elif open_p < 0.25:
		# Cincin kunci menyala hijau/tema saat sudah terbuka tapi belum didekati
		var ready_r := 13.0
		var fade := 1.0 - (open_p / 0.25)
		draw_circle(Vector2.ZERO, ready_r + 2.0, Color(0.04, 0.08, 0.12, 0.85 * fade))
		draw_arc(Vector2.ZERO, ready_r, 0.0, TAU, 20, Color(col_accent.r, col_accent.g, col_accent.b, 0.95 * fade), 3.0, true)
		draw_circle(Vector2.ZERO, 4.5, Color(col_core.r, col_core.g, col_core.b, 0.95 * fade))

	# 6. Aksen Lintel Atas (Hazard stripes khusus Level 4 + Lampu Indikator Status)
	if style_name == "biohazard":
		var stripe_w := 10.0
		var sx := -hw + 6.0
		while sx < hw - 12.0:
			draw_rect(Rect2(sx, -hh + 1.5, 5.0, 5.5), Color(0.96, 0.80, 0.16, 0.85), true)
			sx += stripe_w

	var lamp_w := minf(48.0, w * 0.36)
	var lamp_rect := Rect2(-lamp_w * 0.5, -hh + 2.0, lamp_w, 5.5)
	var lamp_col := col_accent if unlocked else Color(1.0, 0.24, 0.24, 0.92)
	draw_rect(Rect2(lamp_rect.position.x - 1.5, lamp_rect.position.y - 1.0, lamp_rect.size.x + 3.0, lamp_rect.size.y + 2.0), Color(0.02, 0.03, 0.05, 0.95), true)
	draw_rect(lamp_rect, lamp_col, true)

	# 7. Baut sudut bingkai
	var bolt_col := col_frame_hi.lightened(0.25)
	for corner in [
		Vector2(-hw + 4.5, -hh + 4.5),
		Vector2(hw - 4.5, -hh + 4.5),
		Vector2(-hw + 4.5, hh - 4.5),
		Vector2(hw - 4.5, hh - 4.5),
	]:
		draw_circle(corner, 2.2, bolt_col)
