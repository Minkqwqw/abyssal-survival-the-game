extends Control

@export var loading_duration: float = 3.4
@export var shaft_scroll_speed: float = 440.0

@onready var shaft_bg_a: TextureRect = $ShaftViewport/ShaftBgA
@onready var shaft_bg_b: TextureRect = $ShaftViewport/ShaftBgB
@onready var passing_beam_1: ColorRect = $ShaftViewport/PassingBeam1
@onready var passing_beam_2: ColorRect = $ShaftViewport/PassingBeam2
@onready var left_cable: ColorRect = $CabinLayer/LeftCable
@onready var right_cable: ColorRect = $CabinLayer/RightCable
@onready var cabin_root: Node2D = $CabinLayer/CabinRoot
@onready var player_sprite: AnimatedSprite2D = $CabinLayer/CabinRoot/PlayerStandSprite
@onready var depth_label: Label = $OverlayUI/TopBar/DepthLabel
@onready var status_label: Label = $OverlayUI/BottomBar/StatusLabel
@onready var progress_bar: ProgressBar = $OverlayUI/BottomBar/DescentProgressBar
@onready var fade_rect: ColorRect = $OverlayUI/FadeRect

var _elapsed: float = 0.0
var _transitioning: bool = false
var _shaft_height: float = 1080.0
var _base_cabin_pos: Vector2 = Vector2(960.0, 520.0)


func _ready() -> void:
	_sync_layout(true)
	if get_viewport() and not get_viewport().size_changed.is_connected(_on_viewport_size_changed):
		get_viewport().size_changed.connect(_on_viewport_size_changed)
	if player_sprite:
		player_sprite.play("idle")
	if is_instance_valid(SfxManager):
		SfxManager.play("elevator_descent", -8.0, 0.98, 1.02)

	if fade_rect:
		fade_rect.color.a = 1.0
		var tween := create_tween()
		tween.tween_property(fade_rect, "color:a", 0.0, 0.35)


func _on_viewport_size_changed() -> void:
	_sync_layout(false)


func _sync_layout(reset_scroll: bool) -> void:
	var vp_size := get_viewport_rect().size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return

	_shaft_height = maxf(1080.0, vp_size.y)
	if shaft_bg_a and shaft_bg_b:
		var top_a := 0.0 if reset_scroll else shaft_bg_a.offset_top
		var top_b := _shaft_height if reset_scroll else shaft_bg_b.offset_top
		if not reset_scroll:
			if top_a <= top_b:
				top_b = top_a + _shaft_height
			else:
				top_a = top_b + _shaft_height
		shaft_bg_a.offset_top = top_a
		shaft_bg_a.offset_bottom = top_a + _shaft_height
		shaft_bg_b.offset_top = top_b
		shaft_bg_b.offset_bottom = top_b + _shaft_height

	var center_x := vp_size.x * 0.5
	_base_cabin_pos = Vector2(center_x, vp_size.y * 0.48)
	if cabin_root:
		cabin_root.position = _base_cabin_pos

	var cable_bottom := maxf(320.0, _base_cabin_pos.y - 200.0)
	if left_cable:
		left_cable.offset_left = center_x - 320.0
		left_cable.offset_right = center_x - 308.0
		left_cable.offset_bottom = cable_bottom
	if right_cable:
		right_cable.offset_left = center_x + 308.0
		right_cable.offset_right = center_x + 320.0
		right_cable.offset_bottom = cable_bottom


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("dash") or event.is_action_pressed("ui_accept"):
		_finish_descent()


func _process(delta: float) -> void:
	if _transitioning:
		return

	_elapsed += delta
	var progress := clampf(_elapsed / loading_duration, 0.0, 1.0)

	if shaft_bg_a and shaft_bg_b:
		shaft_bg_a.position.y -= shaft_scroll_speed * delta
		shaft_bg_b.position.y -= shaft_scroll_speed * delta
		if shaft_bg_a.position.y <= -_shaft_height:
			shaft_bg_a.position.y = shaft_bg_b.position.y + _shaft_height
		if shaft_bg_b.position.y <= -_shaft_height:
			shaft_bg_b.position.y = shaft_bg_a.position.y + _shaft_height

	for beam in [passing_beam_1, passing_beam_2]:
		if beam:
			beam.position.y -= (shaft_scroll_speed * 1.45) * delta
			if beam.position.y < -80.0:
				beam.position.y += _shaft_height + 80.0

	if cabin_root:
		var bob_y := sin(_elapsed * 16.0) * 2.5
		var sway_x := cos(_elapsed * 9.0) * 1.2
		cabin_root.position = _base_cabin_pos + Vector2(sway_x, bob_y)

	if progress_bar:
		progress_bar.value = progress * 100.0
	if depth_label:
		var depth_meters := int(lerpf(120.0, 860.0, progress))
		depth_label.text = "LIFT LAB ABISAL  |  KEDALAMAN: -%d m" % depth_meters
	if status_label:
		var dots := ".".repeat(1 + (int(_elapsed * 3.0) % 3))
		status_label.text = "TURUN MENUJU PEMILIHAN SEKTOR%s   ([SPACE / E] Lewati)" % dots

	if _elapsed >= loading_duration:
		_finish_descent()


func _finish_descent() -> void:
	if _transitioning:
		return
	_transitioning = true

	if fade_rect:
		var tween := create_tween()
		tween.tween_property(fade_rect, "color:a", 1.0, 0.3)
		await tween.finished

	StageManager.open_stage_selector()
