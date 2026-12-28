class_name F5FlashbackCutscene
extends CanvasLayer

signal flashback_finished

const OPUS_SHEET: Texture2D = preload("res://player/opus_player_spritesheet.png")
const OPUS_NPC_PATH: String = "res://assets/sprites/npcs/opus_npc.png"
const OCTA_NPC_PATH: String = "res://assets/sprites/npcs/octa_npc.png"

@export var optional_video_path: String = "res://assets/cutscene/f5_flashback.ogv"

var _finished: bool = false


class FlashbackCanvas extends Control:
	var slide_index: int = 0
	var slide_elapsed: float = 0.0
	var _opus_tex: Texture2D = null
	var _octa_tex: Texture2D = null

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists(OPUS_NPC_PATH):
			_opus_tex = load(OPUS_NPC_PATH) as Texture2D
		else:
			var at_o := AtlasTexture.new()
			at_o.atlas = OPUS_SHEET
			at_o.region = Rect2(0, 0, 256, 256)
			_opus_tex = at_o
		if ResourceLoader.exists(OCTA_NPC_PATH):
			_octa_tex = load(OCTA_NPC_PATH) as Texture2D
		else:
			var at_c := AtlasTexture.new()
			at_c.atlas = OPUS_SHEET
			at_c.region = Rect2(512, 0, 256, 256)
			_octa_tex = at_c

	func _process(delta: float) -> void:
		slide_elapsed += delta
		queue_redraw()

	func _draw() -> void:
		var vp := get_viewport_rect().size
		var cx := vp.x * 0.5
		var cy := vp.y * 0.44

		# Warm nostalgic memory backdrop shifting into dark separation on slide 2
		var bg_col := Color(0.08, 0.28, 0.36, 1.0)
		var glow_col := Color(0.45, 0.92, 0.96, 0.16)
		if slide_index == 1:
			bg_col = Color(0.14, 0.26, 0.34, 1.0)
			glow_col = Color(1.0, 0.78, 0.55, 0.16)
		elif slide_index == 2:
			bg_col = Color(0.05, 0.04, 0.09, 1.0)
			glow_col = Color(0.88, 0.26, 0.48, 0.14)

		draw_rect(Rect2(Vector2.ZERO, vp), bg_col, true)
		draw_circle(Vector2(cx, cy - 40.0), 340.0, glow_col)
		draw_circle(Vector2(cx, cy - 40.0), 210.0, Color(glow_col.r, glow_col.g, glow_col.b, glow_col.a * 1.4))

		# Sunbeams / water rays on warm slides
		if slide_index < 2:
			for i in range(5):
				var rx := cx - 320.0 + float(i) * 160.0 + sin(slide_elapsed * 0.8 + float(i)) * 18.0
				var poly := PackedVector2Array([
					Vector2(rx, 0.0),
					Vector2(rx + 64.0, 0.0),
					Vector2(rx + 150.0, vp.y * 0.75),
					Vector2(rx + 40.0, vp.y * 0.75),
				])
				draw_colored_polygon(poly, Color(0.75, 0.98, 1.0, 0.055))

		# Draw Opus & younger sister Octa together (warm memory) or torn apart (slide 2)
		var bob_a := sin(slide_elapsed * 2.2) * 10.0
		var bob_b := sin(slide_elapsed * 2.2 + 1.1) * 10.0
		var sep := 135.0 if slide_index < 2 else lerpf(150.0, 310.0, clampf(slide_elapsed / 2.6, 0.0, 1.0))

		if _opus_tex:
			var oh := 220.0
			var ow := oh * (float(_opus_tex.get_width()) / maxf(1.0, float(_opus_tex.get_height())))
			draw_texture_rect(_opus_tex, Rect2(cx - sep - ow * 0.5, cy - oh * 0.5 + bob_a, ow, oh), false, Color(0.96, 0.98, 1.0, 0.98))
		if _octa_tex:
			var ch := 195.0
			var cw := ch * (float(_octa_tex.get_width()) / maxf(1.0, float(_octa_tex.get_height())))
			var octa_col := Color(1.0, 1.0, 1.0, 0.98) if slide_index < 2 else Color(0.86, 0.80, 0.96, 0.84)
			draw_texture_rect(_octa_tex, Rect2(cx + sep - cw * 0.5, cy - ch * 0.48 + bob_b, cw, ch), false, octa_col)

		# Dark iron bars descending over Octa on slide 2 (separation memory)
		if slide_index == 2:
			var cage_x := cx + sep - 105.0
			var cage_rect := Rect2(cage_x, cy - 115.0, 210.0, 230.0)
			draw_rect(cage_rect, Color(0.14, 0.16, 0.22, 0.88), false, 6.0)
			for b in range(1, 5):
				var bx := cage_x + float(b) * 42.0
				draw_line(Vector2(bx, cage_rect.position.y), Vector2(bx, cage_rect.end.y), Color(0.18, 0.20, 0.28, 0.85), 4.0)

		# Nostalgic letterbox bars & soft sepia border
		draw_rect(Rect2(0.0, 0.0, vp.x, 76.0), Color(0.0, 0.0, 0.0, 0.92), true)
		draw_rect(Rect2(0.0, vp.y - 76.0, vp.x, 76.0), Color(0.0, 0.0, 0.0, 0.92), true)


func _ready() -> void:
	layer = 66
	call_deferred("_play_sequence")


func _play_sequence() -> void:
	if not optional_video_path.is_empty() and ResourceLoader.exists(optional_video_path):
		var video_stream := load(optional_video_path) as VideoStream
		if video_stream:
			var bg := ColorRect.new()
			bg.set_anchors_preset(Control.PRESET_FULL_RECT)
			bg.color = Color.BLACK
			add_child(bg)
			var vp_player := VideoStreamPlayer.new()
			vp_player.set_anchors_preset(Control.PRESET_FULL_RECT)
			vp_player.expand = true
			vp_player.stream = video_stream
			add_child(vp_player)
			vp_player.play()
			await vp_player.finished
			_finish()
			return

	var canvas := FlashbackCanvas.new()
	add_child(canvas)

	var tag_lbl := Label.new()
	tag_lbl.anchor_left = 0.5
	tag_lbl.anchor_right = 0.5
	tag_lbl.anchor_top = 0.0
	tag_lbl.offset_left = -360.0
	tag_lbl.offset_right = 360.0
	tag_lbl.offset_top = 20.0
	tag_lbl.offset_bottom = 56.0
	tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_lbl.text = "— KILAS BALIK: OPUS & OCTA —"
	tag_lbl.add_theme_font_size_override("font_size", 22)
	tag_lbl.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0, 0.92))
	add_child(tag_lbl)

	var caption_panel := PanelContainer.new()
	caption_panel.anchor_left = 0.5
	caption_panel.anchor_right = 0.5
	caption_panel.anchor_top = 1.0
	caption_panel.anchor_bottom = 1.0
	caption_panel.offset_left = -560.0
	caption_panel.offset_right = 560.0
	caption_panel.offset_top = -182.0
	caption_panel.offset_bottom = -86.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.04, 0.08, 0.86)
	sb.border_color = Color(0.74, 0.88, 1.0, 0.65)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	caption_panel.add_theme_stylebox_override("panel", sb)
	add_child(caption_panel)

	var caption_lbl := Label.new()
	caption_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption_lbl.add_theme_font_size_override("font_size", 23)
	caption_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 1.0))
	caption_panel.add_child(caption_lbl)

	var fade := ColorRect.new()
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.color = Color(0.0, 0.0, 0.0, 1.0)
	add_child(fade)

	var slides: Array[Dictionary] = []
	if is_instance_valid(LoreDatabase):
		slides = LoreDatabase.get_event_dialogue("floor5_flashback")

	var slide_count := maxi(3, slides.size())
	for i in range(slide_count):
		canvas.slide_index = mini(i, 2)
		canvas.slide_elapsed = 0.0
		if i < slides.size():
			caption_lbl.text = String(slides[i].get("text", ""))
		var tw_in := create_tween()
		tw_in.tween_property(fade, "color:a", 0.0, 0.55)
		await tw_in.finished
		await _wait_or_skip(2.8)
		if not is_inside_tree():
			return
		var tw_out := create_tween()
		tw_out.tween_property(fade, "color:a", 1.0, 0.45)
		await tw_out.finished

	_finish()


func _wait_or_skip(duration: float) -> void:
	var elapsed := 0.0
	var min_lock := 0.55
	while elapsed < duration and is_inside_tree():
		await get_tree().process_frame
		if not is_inside_tree():
			return
		elapsed += get_process_delta_time()
		if elapsed >= min_lock and (Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("dash") or Input.is_action_just_pressed("ui_accept")):
			break


func _finish() -> void:
	if _finished:
		return
	_finished = true
	flashback_finished.emit()
	queue_free()
