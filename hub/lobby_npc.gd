class_name AbyssalNpc
extends Node2D

# ============================================================
# ABYSSAL NPC — 4-WAY DIRECTIONAL + STORY ANIMATION CONTROLLER
# ============================================================
# Dipakai oleh Finn (Ikan Badut) & Shelly (Penyu) di Lobby maupun Prologue.
# Struktur spritesheet 256x256 (10 baris x 6 kolom, selaras dengan Opus):
#   Row 0..3 : idle_down, idle_right, idle_left, idle_up (4 frame)
#   Row 4..7 : walk_down, walk_right, walk_left, walk_up (6 frame)
#   Row 8..9 : animasi khusus NPC:
#     - Finn   : trapped (4 frame), waving (4 frame)
#     - Shelly : trading (4 frame), retracted (4 frame)
# ============================================================

@export var npc_name: String = "NPC"
@export var npc_role: String = ""
@export var nameplate_color: Color = Color(1.0, 0.88, 0.56, 1.0)
@export var auto_face_player: bool = true
@export var greet_animation: String = ""
@export var greet_distance: float = 220.0
@export var face_distance: float = 420.0
@export var enable_float_bob: bool = true
@export var bob_amplitude: float = 3.0
@export var bob_speed: float = 2.6
@export var shadow_offset_y: float = 54.0
@export var shadow_radius: float = 32.0
@export var show_nameplate: bool = true

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var nameplate_label: Label = get_node_or_null("NameplateLabel")

var facing_dir: Vector2 = Vector2.DOWN
var _story_anim_override: String = ""
var _swim_target: Vector2 = Vector2.ZERO
var _is_swimming_to_target: bool = false
var _swim_speed: float = 160.0
var _bob_time: float = 0.0
var _base_anim_pos: Vector2 = Vector2.ZERO
var _cached_player: Node2D = null
var _alert_badge: Label = null
var _alert_active: bool = false
var _alert_base_y: float = -124.0
var _ambient_quote: String = ""
var _quote_panel: PanelContainer = null
var _quote_label: Label = null
var _quote_base_y: float = -166.0

signal arrived_at_target


func _ready() -> void:
	if anim:
		_base_anim_pos = anim.position
		if anim.sprite_frames:
			for anim_name in anim.sprite_frames.get_animation_names():
				anim.sprite_frames.set_animation_loop(anim_name, true)
	_refresh_nameplate()
	_play_idle()
	queue_redraw()


func _refresh_nameplate() -> void:
	if nameplate_label == null:
		return
	nameplate_label.visible = show_nameplate and not npc_name.is_empty()
	if not nameplate_label.visible:
		return
	if npc_role.is_empty():
		nameplate_label.text = npc_name
	else:
		nameplate_label.text = "%s\n%s" % [npc_name, npc_role]
	nameplate_label.add_theme_color_override("font_color", nameplate_color)


func _process(delta: float) -> void:
	_bob_time += delta
	if anim and enable_float_bob:
		anim.position.y = _base_anim_pos.y + sin(_bob_time * bob_speed) * bob_amplitude
	if _alert_active and _alert_badge:
		_alert_badge.position.y = _alert_base_y + sin(_bob_time * 5.2) * 5.0
	if _quote_panel and is_instance_valid(_quote_panel):
		_quote_panel.position.y = _quote_base_y + sin(_bob_time * 2.4) * 2.0

	if _is_swimming_to_target:
		_process_swim_to(delta)
		return

	if not _story_anim_override.is_empty():
		_play_anim(_story_anim_override)
		return

	if auto_face_player:
		_update_lobby_behavior()
	else:
		_play_idle()


func _process_swim_to(delta: float) -> void:
	var to_target := _swim_target - global_position
	var dist := to_target.length()
	if dist <= 6.0:
		global_position = _swim_target
		_is_swimming_to_target = false
		_play_idle()
		arrived_at_target.emit()
		return

	var step := minf(_swim_speed * delta, dist)
	var dir := to_target / dist
	global_position += dir * step
	facing_dir = _to_cardinal(dir)
	_play_walk()


func _update_lobby_behavior() -> void:
	if _cached_player == null or not is_instance_valid(_cached_player):
		_cached_player = get_tree().get_first_node_in_group("player") as Node2D
	if _cached_player == null or not is_instance_valid(_cached_player):
		facing_dir = Vector2.DOWN
		_play_idle()
		return

	var to_player := _cached_player.global_position - global_position
	var dist := to_player.length()

	if _quote_panel and is_instance_valid(_quote_panel):
		var show_q := not _ambient_quote.is_empty() and not _alert_active and dist <= greet_distance + 50.0
		var target_a := 1.0 if show_q else 0.0
		_quote_panel.modulate.a = move_toward(_quote_panel.modulate.a, target_a, 0.09)
		_quote_panel.visible = _quote_panel.modulate.a > 0.02

	if dist <= greet_distance and not greet_animation.is_empty() and _has_anim(greet_animation):
		facing_dir = Vector2.DOWN
		_play_anim(greet_animation)
		return

	if dist <= face_distance:
		facing_dir = _to_cardinal(to_player)
	else:
		facing_dir = Vector2.DOWN

	_play_idle()


func set_ambient_quote(quote_text: String) -> void:
	_ambient_quote = quote_text
	if _ambient_quote.is_empty():
		if _quote_panel and is_instance_valid(_quote_panel):
			_quote_panel.visible = false
		return
	if _quote_panel == null or not is_instance_valid(_quote_panel):
		_quote_panel = PanelContainer.new()
		_quote_panel.z_index = 25
		_quote_panel.position = Vector2(-120.0, _quote_base_y)
		_quote_panel.size = Vector2(240.0, 46.0)
		_quote_panel.custom_minimum_size = Vector2(240.0, 0.0)
		_quote_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_quote_panel.modulate.a = 0.0
		_quote_panel.visible = false
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.07, 0.13, 0.90)
		sb.border_color = nameplate_color
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		_quote_panel.add_theme_stylebox_override("panel", sb)
		add_child(_quote_panel)

		_quote_label = Label.new()
		_quote_label.custom_minimum_size = Vector2(220.0, 0.0)
		_quote_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_quote_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_quote_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_quote_label.add_theme_font_size_override("font_size", 12)
		_quote_label.add_theme_color_override("font_color", Color(0.94, 0.98, 1.0, 1.0))
		_quote_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_quote_panel.add_child(_quote_label)
	if _quote_label:
		_quote_label.text = "\"%s\"" % _ambient_quote
		_quote_panel.reset_size()
		_quote_base_y = -118.0 - _quote_panel.size.y
		_quote_panel.position = Vector2(-_quote_panel.size.x * 0.5, _quote_base_y)


# ============================================================
# PUBLIC API (UNTUK PROLOGUE & CUTSCENE)
# ============================================================

func set_facing_dir(dir: Vector2) -> void:
	facing_dir = _to_cardinal(dir)
	if _story_anim_override.is_empty() and not _is_swimming_to_target:
		_play_idle()


func play_story_anim(anim_name: String) -> void:
	_story_anim_override = anim_name
	_is_swimming_to_target = false
	if anim_name.is_empty():
		_play_idle()
	elif _has_anim(anim_name):
		_play_anim(anim_name)


func clear_story_anim() -> void:
	_story_anim_override = ""
	_play_idle()


func set_alert_badge(active: bool, badge_text: String = "!") -> void:
	_alert_active = active
	if _alert_badge == null and active:
		_alert_badge = Label.new()
		_alert_badge.name = "AlertBadgeLabel"
		_alert_badge.z_index = 20
		_alert_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_alert_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_alert_badge.size = Vector2(64.0, 44.0)
		_alert_badge.position = Vector2(-32.0, _alert_base_y)
		_alert_badge.add_theme_font_size_override("font_size", 34)
		_alert_badge.add_theme_color_override("font_color", Color(1.0, 0.86, 0.22, 1.0))
		_alert_badge.add_theme_color_override("font_outline_color", Color(0.16, 0.05, 0.02, 1.0))
		_alert_badge.add_theme_constant_override("outline_size", 7)
		add_child(_alert_badge)
	if _alert_badge:
		_alert_badge.text = badge_text
		_alert_badge.visible = active


func swim_to(target_pos: Vector2, move_speed: float = 160.0) -> void:
	_story_anim_override = ""
	_swim_target = target_pos
	_swim_speed = maxf(20.0, move_speed)
	_is_swimming_to_target = true


# ============================================================
# ANIMATION HELPERS
# ============================================================

func _play_idle() -> void:
	var target := "idle_" + _dir_name(facing_dir)
	if _has_anim(target):
		_play_anim(target)
	elif _has_anim("idle_down"):
		_play_anim("idle_down")


func _play_walk() -> void:
	var target := "walk_" + _dir_name(facing_dir)
	if _has_anim(target):
		_play_anim(target)
	else:
		_play_idle()


func _has_anim(anim_name: String) -> bool:
	return anim != null and anim.sprite_frames != null and anim.sprite_frames.has_animation(anim_name)


func _play_anim(anim_name: String) -> void:
	if not _has_anim(anim_name):
		return
	if anim.animation != anim_name or not anim.is_playing():
		anim.play(anim_name)


func _to_cardinal(dir: Vector2) -> Vector2:
	if dir.length_squared() < 0.0001:
		return Vector2.DOWN
	if absf(dir.x) > absf(dir.y):
		return Vector2.RIGHT if dir.x >= 0.0 else Vector2.LEFT
	return Vector2.DOWN if dir.y >= 0.0 else Vector2.UP


func _dir_name(dir: Vector2) -> String:
	if dir == Vector2.UP:
		return "up"
	if dir == Vector2.LEFT:
		return "left"
	if dir == Vector2.RIGHT:
		return "right"
	return "down"


func _draw() -> void:
	var shadow_col := Color(0.03, 0.05, 0.12, 0.34)
	draw_set_transform(Vector2(0.0, shadow_offset_y), 0.0, Vector2(1.0, 0.38))
	draw_circle(Vector2.ZERO, shadow_radius, shadow_col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
