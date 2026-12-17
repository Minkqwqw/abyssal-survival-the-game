extends CanvasLayer

const PILL_DEFAULT_TEX: Texture2D = preload("res://ui/hud/assets/pill_default.png")
const PILL_SELECTED_TEX: Texture2D = preload("res://ui/hud/assets/pill_selected.png")
const PILL_ALERT_TEX: Texture2D = preload("res://ui/hud/assets/pill_alert.png")
const HP_SEG_FULL_TEX: Texture2D = preload("res://ui/hud/assets/hp_segment_full.png")
const HP_SEG_EMPTY_TEX: Texture2D = preload("res://ui/hud/assets/hp_segment_empty.png")
const LOW_HP_SHADER: Shader = preload("res://ui/hud/low_health_vignette.gdshader")

const BG_PIXEL_SCALE: float = 1.4
const HP_SEGMENT_SIZE := Vector2(22.0, 22.0)
const HP_FRAME_BORDER_X: float = 10.0
const HP_FRAME_HEIGHT: float = 34.0
const HP_SEGMENT_GAP: float = 3.0

@onready var hp_widget: Control = get_node_or_null("TopLeftHUD/Row1/HealthBarWidget")
@onready var hp_frame: NinePatchRect = get_node_or_null("TopLeftHUD/Row1/HealthBarWidget/Frame")
@onready var hp_segments_box: HBoxContainer = get_node_or_null("TopLeftHUD/Row1/HealthBarWidget/Segments")

@onready var pearl_widget: Control = get_node_or_null("TopLeftHUD/Row1/PearlWidget")
@onready var pearl_bg: NinePatchRect = get_node_or_null("TopLeftHUD/Row1/PearlWidget/Background")
@onready var pearl_label: Label = get_node_or_null("TopLeftHUD/Row1/PearlWidget/PearlLabel")

@onready var depth_timer_widget: Control = get_node_or_null("TopLeftHUD/Row2/DepthTimerWidget")
@onready var depth_timer_bg: NinePatchRect = get_node_or_null("TopLeftHUD/Row2/DepthTimerWidget/Background")
@onready var timer_label: Label = get_node_or_null("TopLeftHUD/Row2/DepthTimerWidget/TextRow/TimerLabel")
@onready var depth_label: Label = get_node_or_null("TopLeftHUD/Row2/DepthTimerWidget/TextRow/DepthLabel")

@onready var stage_pill: Control = get_node_or_null("TopLeftHUD/Row2/StagePill")
@onready var stage_pill_bg: NinePatchRect = get_node_or_null("TopLeftHUD/Row2/StagePill/Background")
@onready var stage_title_label: Label = get_node_or_null("TopLeftHUD/Row2/StagePill/StageTitleLabel")

@onready var objective_pill: Control = get_node_or_null("TopLeftHUD/ObjectivePill")
@onready var objective_pill_bg: NinePatchRect = get_node_or_null("TopLeftHUD/ObjectivePill/Background")
@onready var objective_label: Label = get_node_or_null("TopLeftHUD/ObjectivePill/ObjectiveLabel")

var _current_hp: int = 5
var _max_hp: int = 5
var _low_hp_pulse_time: float = 0.0
var _segment_nodes: Array[TextureRect] = []

# Low-Health Red Aura Overlay & Warning Label
var _low_hp_vignette: ColorRect = null
var _low_hp_mat: ShaderMaterial = null
var _low_hp_warning_lbl: Label = null

# Bottom-left Loadout Strip (Active Weapon + Dash Cooldown)
var _loadout_bar: HBoxContainer = null
var _weapon_card_lbl: Label = null
var _dash_panel: PanelContainer = null
var _dash_bar: ProgressBar = null
var _dash_lbl: Label = null
var _dash_fill_ready: StyleBoxFlat = null
var _dash_fill_charging: StyleBoxFlat = null
var _dash_fill_active: StyleBoxFlat = null
var _dash_panel_style: StyleBoxFlat = null
var _cached_player: Node = null


func _ready() -> void:
	_setup_low_hp_aura()
	_setup_loadout_bar()
	_rebuild_hp_segments(_max_hp)
	_sync_all_backgrounds()

	if is_instance_valid(GameState):
		if GameState.has_signal("shop_inventory_changed") and not GameState.shop_inventory_changed.is_connected(_refresh_loadout_bar):
			GameState.shop_inventory_changed.connect(_refresh_loadout_bar)
		if GameState.has_signal("loadout_changed") and not GameState.loadout_changed.is_connected(_refresh_loadout_bar):
			GameState.loadout_changed.connect(_refresh_loadout_bar)
	_refresh_loadout_bar()


func _setup_low_hp_aura() -> void:
	if _low_hp_vignette != null:
		return
	_low_hp_vignette = ColorRect.new()
	_low_hp_vignette.name = "LowHealthRedAura"
	_low_hp_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_low_hp_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_low_hp_vignette.color = Color.WHITE
	_low_hp_mat = ShaderMaterial.new()
	_low_hp_mat.shader = LOW_HP_SHADER
	_low_hp_mat.set_shader_parameter("intensity", 0.0)
	_low_hp_mat.set_shader_parameter("pulse", 0.0)
	_low_hp_vignette.material = _low_hp_mat
	add_child(_low_hp_vignette)
	move_child(_low_hp_vignette, 0)

	_low_hp_warning_lbl = Label.new()
	_low_hp_warning_lbl.name = "LowHealthWarningLabel"
	_low_hp_warning_lbl.anchor_left = 0.5
	_low_hp_warning_lbl.anchor_right = 0.5
	_low_hp_warning_lbl.anchor_top = 1.0
	_low_hp_warning_lbl.anchor_bottom = 1.0
	_low_hp_warning_lbl.offset_left = -260.0
	_low_hp_warning_lbl.offset_top = -126.0
	_low_hp_warning_lbl.offset_right = 260.0
	_low_hp_warning_lbl.offset_bottom = -92.0
	_low_hp_warning_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_low_hp_warning_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_low_hp_warning_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_low_hp_warning_lbl.add_theme_font_size_override("font_size", 20)
	_low_hp_warning_lbl.add_theme_color_override("font_color", Color(1.0, 0.25, 0.28, 1.0))
	_low_hp_warning_lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.0, 0.02, 1.0))
	_low_hp_warning_lbl.add_theme_constant_override("outline_size", 5)
	_low_hp_warning_lbl.visible = false
	add_child(_low_hp_warning_lbl)


func _setup_loadout_bar() -> void:
	if _loadout_bar != null:
		return
	_loadout_bar = HBoxContainer.new()
	_loadout_bar.name = "BottomLoadoutBar"
	_loadout_bar.anchor_top = 1.0
	_loadout_bar.anchor_bottom = 1.0
	_loadout_bar.offset_left = 16.0
	_loadout_bar.offset_top = -74.0
	_loadout_bar.offset_right = 1120.0
	_loadout_bar.offset_bottom = -14.0
	_loadout_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loadout_bar.add_theme_constant_override("separation", 8)
	add_child(_loadout_bar)

	var weapon_panel := _make_hud_chip(Color(0.03, 0.08, 0.14, 0.88), Color(0.32, 0.88, 1.0, 0.78), Vector2(280, 56))
	_weapon_card_lbl = Label.new()
	_weapon_card_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weapon_card_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_weapon_card_lbl.add_theme_font_size_override("font_size", 13)
	_weapon_card_lbl.add_theme_color_override("font_color", Color(0.90, 0.98, 1.0, 1.0))
	_weapon_card_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.12, 1.0))
	_weapon_card_lbl.add_theme_constant_override("outline_size", 3)
	weapon_panel.add_child(_weapon_card_lbl)
	_loadout_bar.add_child(weapon_panel)

	# Indikator Cooldown Dash [SPACE]
	_dash_panel = _make_hud_chip(Color(0.03, 0.08, 0.14, 0.90), Color(0.35, 0.96, 0.90, 0.85), Vector2(162, 56))
	_dash_panel_style = _dash_panel.get_theme_stylebox("panel") as StyleBoxFlat
	var dash_vbox := VBoxContainer.new()
	dash_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dash_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	dash_vbox.add_theme_constant_override("separation", 4)
	_dash_panel.add_child(dash_vbox)

	_dash_lbl = Label.new()
	_dash_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dash_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dash_lbl.add_theme_font_size_override("font_size", 12)
	_dash_lbl.add_theme_color_override("font_color", Color(0.50, 1.0, 0.92, 1.0))
	_dash_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.12, 1.0))
	_dash_lbl.add_theme_constant_override("outline_size", 3)
	_dash_lbl.text = "DASH [SPACE] READY"
	dash_vbox.add_child(_dash_lbl)

	_dash_bar = ProgressBar.new()
	_dash_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dash_bar.custom_minimum_size = Vector2(0, 12)
	_dash_bar.min_value = 0.0
	_dash_bar.max_value = 100.0
	_dash_bar.value = 100.0
	_dash_bar.show_percentage = false

	var dash_bg := StyleBoxFlat.new()
	dash_bg.bg_color = Color(0.06, 0.10, 0.16, 0.95)
	dash_bg.border_color = Color(0.28, 0.52, 0.65, 0.75)
	dash_bg.set_border_width_all(1)
	dash_bg.set_corner_radius_all(4)
	_dash_bar.add_theme_stylebox_override("background", dash_bg)

	_dash_fill_ready = StyleBoxFlat.new()
	_dash_fill_ready.bg_color = Color(0.28, 0.96, 0.88, 1.0)
	_dash_fill_ready.set_corner_radius_all(3)

	_dash_fill_charging = StyleBoxFlat.new()
	_dash_fill_charging.bg_color = Color(1.0, 0.72, 0.24, 1.0)
	_dash_fill_charging.set_corner_radius_all(3)

	_dash_fill_active = StyleBoxFlat.new()
	_dash_fill_active.bg_color = Color(0.95, 1.0, 0.55, 1.0)
	_dash_fill_active.set_corner_radius_all(3)

	_dash_bar.add_theme_stylebox_override("fill", _dash_fill_ready)
	dash_vbox.add_child(_dash_bar)
	_loadout_bar.add_child(_dash_panel)


func _make_hud_chip(bg: Color, border: Color, min_sz: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = min_sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)
	return p


func _refresh_loadout_bar() -> void:
	if not is_instance_valid(GameState):
		return
	if _weapon_card_lbl:
		var stats := GameState.get_active_weapon_stats()
		var w_name := String(stats.get("name", "MK-I Ink Pulse Carbine"))
		var w_lvl := int(stats.get("level", 1))
		var has_sec := not GameState.equipped_secondary_weapon.is_empty() and GameState.owns_weapon(GameState.equipped_secondary_weapon)
		var swap_hint := "  |  [Q] Ganti" if has_sec else ""
		_weapon_card_lbl.text = "SENJATA: %s (Lv.%d)\nDMG %d%s" % [
			w_name,
			w_lvl,
			int(stats.get("damage", 1)) + GameState.get_attack_damage_bonus(),
			swap_hint
		]


func _process(delta: float) -> void:
	_update_dash_cooldown_ui()

	var hp_ratio := float(_current_hp) / float(maxi(1, _max_hp))
	var is_critical := _max_hp > 0 and _current_hp > 0 and (_current_hp <= 1 or hp_ratio <= 0.30)

	if is_critical:
		var severe := _current_hp <= 1
		var pulse_speed := 7.5 if severe else 4.8
		_low_hp_pulse_time += delta * pulse_speed
		var pulse := 0.5 + 0.5 * sin(_low_hp_pulse_time)

		if hp_frame:
			hp_frame.modulate = Color(1.0, lerpf(0.42, 1.0, pulse), lerpf(0.42, 1.0, pulse), 1.0)

		if _low_hp_mat:
			var target_intensity := 0.92 if severe else 0.55
			_low_hp_mat.set_shader_parameter("intensity", target_intensity)
			_low_hp_mat.set_shader_parameter("pulse", pulse)

		if _low_hp_warning_lbl:
			_low_hp_warning_lbl.visible = true
			_low_hp_warning_lbl.modulate = Color(1.0, 1.0, 1.0, lerpf(0.55, 1.0, pulse))
			_low_hp_warning_lbl.text = _get_low_hp_warning_text(severe)
	else:
		_low_hp_pulse_time = 0.0
		if hp_frame and hp_frame.modulate != Color.WHITE:
			hp_frame.modulate = Color.WHITE
		if _low_hp_mat:
			_low_hp_mat.set_shader_parameter("intensity", 0.0)
			_low_hp_mat.set_shader_parameter("pulse", 0.0)
		if _low_hp_warning_lbl and _low_hp_warning_lbl.visible:
			_low_hp_warning_lbl.visible = false


func _update_dash_cooldown_ui() -> void:
	if _dash_bar == null or _dash_lbl == null:
		return

	if _cached_player == null or not is_instance_valid(_cached_player):
		_cached_player = get_tree().get_first_node_in_group("player")
	if _cached_player == null or not is_instance_valid(_cached_player):
		return

	var is_dashing_now: bool = bool(_cached_player.get("is_dashing")) if "is_dashing" in _cached_player else false
	var cd_timer := _cached_player.get_node_or_null("DashCooldown") as Timer
	var total_cd: float = maxf(0.05, cd_timer.wait_time if cd_timer else float(_cached_player.get("dash_cooldown")))
	var left: float = cd_timer.time_left if (cd_timer and not cd_timer.is_stopped()) else 0.0

	if is_dashing_now:
		_dash_bar.value = 100.0
		_dash_bar.add_theme_stylebox_override("fill", _dash_fill_active)
		_dash_lbl.text = "DASHING!"
		_dash_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.55, 1.0))
		if _dash_panel_style:
			_dash_panel_style.border_color = Color(1.0, 0.92, 0.40, 0.95)
	elif left > 0.0:
		var pct := clampf((1.0 - (left / total_cd)) * 100.0, 0.0, 100.0)
		_dash_bar.value = pct
		_dash_bar.add_theme_stylebox_override("fill", _dash_fill_charging)
		_dash_lbl.text = "DASH [SPACE]  %.1fs" % left
		_dash_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.45, 1.0))
		if _dash_panel_style:
			_dash_panel_style.border_color = Color(0.95, 0.65, 0.25, 0.82)
	else:
		_dash_bar.value = 100.0
		_dash_bar.add_theme_stylebox_override("fill", _dash_fill_ready)
		_dash_lbl.text = "DASH [SPACE]  READY"
		_dash_lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.90, 1.0))
		if _dash_panel_style:
			_dash_panel_style.border_color = Color(0.35, 0.96, 0.90, 0.88)


func _get_low_hp_warning_text(severe: bool) -> String:
	if severe:
		return "⚠ DARAH SEKARAT (1 HP)! HINDARI SERANGAN!"
	return "⚠ HP KRITIS! PERHATIKAN DARAHMU!"


func set_health(current_hp: int, max_hp: int) -> void:
	var clamped_max := maxi(1, max_hp)
	var clamped_hp := clampi(current_hp, 0, clamped_max)
	var max_changed := clamped_max != _max_hp or _segment_nodes.size() != clamped_max
	_current_hp = clamped_hp
	_max_hp = clamped_max

	if max_changed:
		_rebuild_hp_segments(clamped_max)

	for i in _segment_nodes.size():
		var seg := _segment_nodes[i]
		if is_instance_valid(seg):
			seg.texture = HP_SEG_FULL_TEX if i < _current_hp else HP_SEG_EMPTY_TEX


func set_pearls(amount: int) -> void:
	if pearl_label:
		pearl_label.text = str(maxi(0, amount))
	_resize_pill_to_label(pearl_widget, pearl_bg, pearl_label, 44.0, 14.0, 122.0, 40.0)


func set_depth_timer(elapsed_seconds: float, depth_meters: int) -> void:
	var total_sec: int = maxi(0, floori(elapsed_seconds))
	var mins: int = floori(float(total_sec) / 60.0)
	var secs: int = total_sec % 60

	if timer_label:
		timer_label.text = "%02d:%02d" % [mins, secs]

	if depth_label:
		depth_label.text = "%dm" % maxi(0, depth_meters)

	if depth_timer_widget and depth_timer_bg:
		var text_row := depth_timer_widget.get_node_or_null("TextRow") as Control
		var content_w := 140.0

		if text_row:
			content_w = text_row.get_combined_minimum_size().x

		var target_w := maxf(210.0, 54.0 + content_w + 16.0)
		depth_timer_widget.custom_minimum_size = Vector2(target_w, 48.0)
		depth_timer_widget.size = depth_timer_widget.custom_minimum_size
		if text_row:
			text_row.offset_left = 54.0
			text_row.offset_right = target_w - 14.0
			text_row.offset_bottom = 48.0
		_sync_ninepatch(depth_timer_bg, depth_timer_widget.size)


func set_stage_info(text: String) -> void:
	if stage_title_label:
		stage_title_label.text = text
	_resize_pill_to_label(stage_pill, stage_pill_bg, stage_title_label, 16.0, 16.0, 190.0, 36.0)


func set_objective(text: String, state: String = "default") -> void:
	if objective_label:
		objective_label.text = text
		match state:
			"alert":
				objective_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.92, 1.0))
			"selected":
				objective_label.add_theme_color_override("font_color", Color(0.88, 0.99, 1.0, 1.0))
			_:
				objective_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 1.0))

	if objective_pill_bg:
		match state:
			"alert":
				objective_pill_bg.texture = PILL_ALERT_TEX
				objective_pill_bg.patch_margin_left = 10
				objective_pill_bg.patch_margin_top = 8
				objective_pill_bg.patch_margin_right = 10
				objective_pill_bg.patch_margin_bottom = 8
			"selected":
				objective_pill_bg.texture = PILL_SELECTED_TEX
				objective_pill_bg.patch_margin_left = 14
				objective_pill_bg.patch_margin_top = 11
				objective_pill_bg.patch_margin_right = 14
				objective_pill_bg.patch_margin_bottom = 11
			_:
				objective_pill_bg.texture = PILL_DEFAULT_TEX
				objective_pill_bg.patch_margin_left = 10
				objective_pill_bg.patch_margin_top = 8
				objective_pill_bg.patch_margin_right = 10
				objective_pill_bg.patch_margin_bottom = 8

	var pad_x := 20.0 if state == "selected" else 16.0
	var pill_h := 38.0 if state == "selected" else 34.0
	_resize_pill_to_label(objective_pill, objective_pill_bg, objective_label, pad_x, pad_x, 200.0, pill_h)


func _rebuild_hp_segments(count: int) -> void:
	if hp_segments_box == null or hp_widget == null:
		return

	for child in hp_segments_box.get_children():
		hp_segments_box.remove_child(child)
		child.queue_free()
	_segment_nodes.clear()

	# Jika max_health sangat besar (>10), perkecil lebar segmen agar tetap ringkas
	var seg_w := HP_SEGMENT_SIZE.x if count <= 10 else maxf(14.0, 220.0 / float(count))
	var seg_size := Vector2(seg_w, HP_SEGMENT_SIZE.y)

	for i in count:
		var seg := TextureRect.new()
		seg.name = "Segment_%d" % i
		seg.custom_minimum_size = seg_size
		seg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		seg.stretch_mode = TextureRect.STRETCH_SCALE
		seg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		seg.texture = HP_SEG_FULL_TEX if i < _current_hp else HP_SEG_EMPTY_TEX
		hp_segments_box.add_child(seg)
		_segment_nodes.append(seg)

	var total_seg_w := float(count) * seg_w + float(maxi(0, count - 1)) * HP_SEGMENT_GAP
	var total_w := HP_FRAME_BORDER_X * 2.0 + total_seg_w
	hp_widget.custom_minimum_size = Vector2(total_w, HP_FRAME_HEIGHT)
	hp_widget.size = hp_widget.custom_minimum_size
	hp_segments_box.add_theme_constant_override("separation", int(HP_SEGMENT_GAP))
	var pad_y := (HP_FRAME_HEIGHT - HP_SEGMENT_SIZE.y) * 0.5
	hp_segments_box.offset_left = HP_FRAME_BORDER_X
	hp_segments_box.offset_top = pad_y
	hp_segments_box.offset_right = total_w - HP_FRAME_BORDER_X
	hp_segments_box.offset_bottom = HP_FRAME_HEIGHT - pad_y
	_sync_ninepatch(hp_frame, hp_widget.size)


func _resize_pill_to_label(
	container: Control,
	bg: NinePatchRect,
	lbl: Label,
	pad_left: float,
	pad_right: float,
	min_w: float,
	height_px: float
) -> void:
	if container == null or bg == null or lbl == null:
		return
	var text_w := lbl.get_minimum_size().x
	var target_w := maxf(min_w, pad_left + text_w + pad_right)
	container.custom_minimum_size = Vector2(target_w, height_px)
	container.size = container.custom_minimum_size
	lbl.offset_left = pad_left
	lbl.offset_right = target_w - pad_right
	lbl.offset_top = 0.0
	lbl.offset_bottom = height_px
	_sync_ninepatch(bg, container.size)


func _sync_ninepatch(bg: NinePatchRect, target_size: Vector2) -> void:
	if bg == null:
		return
	bg.scale = Vector2(BG_PIXEL_SCALE, BG_PIXEL_SCALE)
	bg.size = target_size / BG_PIXEL_SCALE


func _sync_all_backgrounds() -> void:
	_sync_ninepatch(hp_frame, hp_widget.size if hp_widget else Vector2(142, HP_FRAME_HEIGHT))
	set_pearls(0)
	set_depth_timer(0.0, 200)
	if stage_title_label:
		set_stage_info(stage_title_label.text)
	if objective_label:
		set_objective(objective_label.text, "default")
