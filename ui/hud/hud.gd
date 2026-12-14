extends CanvasLayer

const PILL_DEFAULT_TEX: Texture2D = preload("res://ui/hud/assets/pill_default.png")
const PILL_SELECTED_TEX: Texture2D = preload("res://ui/hud/assets/pill_selected.png")
const PILL_ALERT_TEX: Texture2D = preload("res://ui/hud/assets/pill_alert.png")
const HP_SEG_FULL_TEX: Texture2D = preload("res://ui/hud/assets/hp_segment_full.png")
const HP_SEG_EMPTY_TEX: Texture2D = preload("res://ui/hud/assets/hp_segment_empty.png")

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


func _ready() -> void:
	_rebuild_hp_segments(_max_hp)
	_sync_all_backgrounds()


func _process(delta: float) -> void:
	if hp_frame == null:
		return
	if _max_hp > 0 and _current_hp > 0 and _current_hp <= 1:
		_low_hp_pulse_time += delta * 6.0
		var pulse := 0.5 + 0.5 * sin(_low_hp_pulse_time)
		hp_frame.modulate = Color(1.0, lerpf(0.55, 1.0, pulse), lerpf(0.55, 1.0, pulse), 1.0)
	else:
		_low_hp_pulse_time = 0.0
		if hp_frame.modulate != Color.WHITE:
			hp_frame.modulate = Color.WHITE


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
