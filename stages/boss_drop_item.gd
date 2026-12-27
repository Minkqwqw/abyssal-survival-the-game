class_name BossDropItem
extends Area2D

signal item_collected(item_id: String)

@export var item_id: String = ""
@export var auto_pickup: bool = false

@onready var prompt_label: Label = get_node_or_null("PromptLabel")

var _player_inside: bool = false
var _collected: bool = false
var _pulse_time: float = 0.0
var _accent_color: Color = Color(0.28, 0.92, 1.0, 1.0)
var _item_title: String = "Lore Item"
var _beacon_light: PointLight2D = null
var _spawn_anim_done: bool = false
var _light_base_energy: float = 1.55


func _ready() -> void:
	z_index = 18
	collision_layer = 0
	collision_mask = 3
	monitoring = true
	monitorable = false

	# Buat visual relic & prompt tetap menyala terang menembus CanvasModulate (Lantai 3 gelap)
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	_load_item_metadata()
	_setup_beacon_light()
	if prompt_label:
		prompt_label.material = unshaded
		prompt_label.visible = false
	_play_spawn_animation()
	queue_redraw()


func setup(p_item_id: String) -> void:
	item_id = p_item_id
	_load_item_metadata()
	if _beacon_light and is_instance_valid(_beacon_light):
		_beacon_light.color = _accent_color.lightened(0.18)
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
	grad.offsets = PackedFloat32Array([0.0, 0.38, 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(0.92, 0.92, 1.0, 0.80),
		Color(0.65, 0.70, 0.95, 0.30),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	tex.gradient = grad

	_beacon_light = PointLight2D.new()
	_beacon_light.name = "DropBeaconLight"
	_beacon_light.texture = tex
	_beacon_light.color = _accent_color.lightened(0.18)
	_beacon_light.energy = 0.0
	_beacon_light.scale = Vector2(0.4, 0.4)
	_beacon_light.shadow_enabled = false
	add_child(_beacon_light)


func _play_spawn_animation() -> void:
	_spawn_anim_done = false
	scale = Vector2(0.14, 0.14)
	modulate.a = 0.0

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector2.ONE, 0.75).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _beacon_light and is_instance_valid(_beacon_light):
		tw.tween_property(_beacon_light, "energy", _light_base_energy, 0.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_beacon_light, "scale", Vector2(2.75, 2.75), 0.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func(): _spawn_anim_done = true)


func _load_item_metadata() -> void:
	if item_id.is_empty():
		return
	if is_instance_valid(LoreDatabase):
		var data := LoreDatabase.get_item(item_id)
		if not data.is_empty():
			_item_title = String(data.get("title", item_id))
			var col_hex := String(data.get("accent_color", "#38e8ff"))
			_accent_color = Color.from_string(col_hex, Color(0.28, 0.92, 1.0, 1.0))
	if prompt_label:
		prompt_label.text = "[E] Ambil: %s" % _item_title
		prompt_label.add_theme_color_override("font_color", _accent_color.lightened(0.25))


func _process(delta: float) -> void:
	if _collected:
		return
	_pulse_time += delta
	if _spawn_anim_done and _beacon_light and is_instance_valid(_beacon_light):
		var breath := sin(_pulse_time * 3.1)
		_beacon_light.energy = _light_base_energy + breath * 0.18
		var sc := 2.75 + breath * 0.16
		_beacon_light.scale = Vector2(sc, sc)
	if prompt_label and prompt_label.visible:
		prompt_label.position.y = -88.0 + sin(_pulse_time * 4.6) * 3.5
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _collected or not _player_inside:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_collect()


func _on_body_entered(body: Node2D) -> void:
	if _collected or not body.is_in_group("player"):
		return
	_player_inside = true
	if auto_pickup:
		_collect()
		return
	if prompt_label:
		prompt_label.visible = true


func _on_body_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = false
	if prompt_label:
		prompt_label.visible = false


func _collect() -> void:
	if _collected:
		return
	_collected = true
	_player_inside = false
	monitoring = false
	if prompt_label:
		prompt_label.visible = false

	if is_instance_valid(LobbyProgressState) and not item_id.is_empty():
		LobbyProgressState.add_lore_item(item_id)

	if is_instance_valid(SfxManager):
		SfxManager.play("supply_refill", -6.0, 1.05, 1.12)

	_show_pickup_toast("[PLACEHOLDER] Item diperoleh: %s" % _item_title, _accent_color)
	item_collected.emit(item_id)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "global_position:y", global_position.y - 26.0, 0.44).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2(1.48, 1.48), 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 0.0, 0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	if _beacon_light and is_instance_valid(_beacon_light):
		var light_tw := create_tween()
		light_tw.tween_property(_beacon_light, "energy", 2.35, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		light_tw.tween_property(_beacon_light, "energy", 0.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(_beacon_light, "scale", Vector2(3.6, 3.6), 0.44).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(queue_free)


static func _show_pickup_toast(message: String, accent: Color) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return

	var toast_layer := CanvasLayer.new()
	toast_layer.name = "BossDropToastLayer"
	toast_layer.layer = 55

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_layer.add_child(root)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left = -360.0
	panel.offset_right = 360.0
	panel.offset_top = 112.0
	panel.offset_bottom = 172.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.08, 0.14, 0.94)
	sb.border_color = accent
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)

	var lbl := Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.text = message
	lbl.add_theme_font_size_override("font_size", 21)
	lbl.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.01, 0.03, 0.06, 1.0))
	lbl.add_theme_constant_override("outline_size", 4)
	panel.add_child(lbl)

	tree.current_scene.add_child(toast_layer)

	panel.modulate.a = 0.0
	var tw := toast_layer.create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.22)
	tw.tween_interval(2.6)
	tw.tween_property(panel, "modulate:a", 0.0, 0.45)
	tw.tween_callback(toast_layer.queue_free)


func _draw() -> void:
	var bob_y := sin(_pulse_time * 3.4) * 6.0
	var pulse := 0.55 + 0.45 * sin(_pulse_time * 4.2)

	# Ground shadow
	draw_set_transform(Vector2(0.0, 26.0), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 26.0, Color(0.02, 0.04, 0.08, 0.46))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Outer beacon aura & expanding ring
	var center := Vector2(0.0, bob_y)
	var ring_r := 30.0 + fmod(_pulse_time * 28.0, 26.0)
	var ring_alpha := clampf(1.0 - (ring_r - 30.0) / 26.0, 0.0, 1.0) * 0.65
	draw_circle(center, 28.0 + pulse * 6.0, Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.16))
	draw_arc(center, ring_r, 0.0, TAU, 36, Color(_accent_color.r, _accent_color.g, _accent_color.b, ring_alpha), 2.5, true)
	draw_arc(center, 22.0, 0.0, TAU, 32, Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.85), 2.2, true)

	# Relic diamond core
	var outer_pts := PackedVector2Array([
		center + Vector2(0.0, -18.0),
		center + Vector2(15.0, 0.0),
		center + Vector2(0.0, 18.0),
		center + Vector2(-15.0, 0.0),
	])
	var inner_pts := PackedVector2Array([
		center + Vector2(0.0, -9.0),
		center + Vector2(7.5, 0.0),
		center + Vector2(0.0, 9.0),
		center + Vector2(-7.5, 0.0),
	])
	draw_colored_polygon(outer_pts, Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.92))
	draw_colored_polygon(inner_pts, Color(0.95, 1.0, 1.0, 0.95))
	draw_polyline(PackedVector2Array([outer_pts[0], outer_pts[1], outer_pts[2], outer_pts[3], outer_pts[0]]), Color(1.0, 1.0, 1.0, 0.85), 2.0, true)
