class_name ComicCutsceneViewer
extends Control

# ============================================================
# ZZZ-STYLE MULTI-PANEL COMIC CUTSCENE VIEWER
# ============================================================
# Menampilkan cutscene bergaya komik per halaman & per panel:
#   - Latar belakang atmosferik bergambar + gradasi vignette + halftone komik + gelembung
#   - Panel muncul satu per satu (pop/slide + spring + border glow)
#   - Panel sebelumnya tetap terlihat sedikit meredup agar fokus ke panel aktif
#   - Mendukung beberapa baris dialog/narasi per panel + portrait speaker
#   - Efek dramatis per beat: screen shake, flash layar, dan SFX
# ============================================================

signal cutscene_completed
signal step_changed(page_idx: int, panel_idx: int, line_idx: int)

const DEFAULT_BG_ART: String = "res://ui/main_menu/assets/main_menu_bg_1.png"

const PORTRAIT_MAP: Dictionary = {
	"opus": "res://assets/sprites/npcs/portraits/opus_normal.png",
	"opus_normal": "res://assets/sprites/npcs/portraits/opus_normal.png",
	"opus_happy": "res://assets/sprites/npcs/portraits/opus_happy.png",
	"opus_angry": "res://assets/sprites/npcs/portraits/opus_angry.png",
	"opus_hurt": "res://assets/sprites/npcs/portraits/opus_hurt.png",
	"octa": "res://assets/sprites/npcs/portraits/octa_happy.png",
	"octa_happy": "res://assets/sprites/npcs/portraits/octa_happy.png",
	"octa_worried": "res://assets/sprites/npcs/portraits/octa_worried.png",
	"octa_tearful": "res://assets/sprites/npcs/portraits/octa_tearful.png",
	"elena": "res://assets/sprites/npcs/portraits/elena_neutral.png",
	"elena_happy": "res://assets/sprites/npcs/portraits/elena_happy.png",
	"elena_weak": "res://assets/sprites/npcs/portraits/elena_weak.png",
	"nereus": "res://assets/sprites/npcs/portraits/nereus_neutral.png",
	"nereus_angry": "res://assets/sprites/npcs/portraits/nereus_angry.png",
	"nereus_surprised": "res://assets/sprites/npcs/portraits/nereus_surprised.png",
	"nereus_thinking": "res://assets/sprites/npcs/portraits/nereus_thinking.png",
}

const SPEAKER_COLORS: Dictionary = {
	"Opus": Color(0.45, 0.94, 1.0, 1.0),
	"Octa": Color(0.86, 0.62, 1.0, 1.0),
	"Elena": Color(1.0, 0.68, 0.78, 1.0),
	"Dr. Nereus": Color(0.98, 0.42, 0.48, 1.0),
	"SISTEM": Color(0.38, 0.96, 0.76, 1.0),
	"NARASI": Color(0.98, 0.88, 0.56, 1.0),
}

const TEX_BTN_NORM: Texture2D = preload("res://ui/main_menu/assets/btn_normal.png")
const TEX_BTN_HOV: Texture2D = preload("res://ui/main_menu/assets/btn_hover.png")
const TEX_BTN_PRS: Texture2D = preload("res://ui/main_menu/assets/btn_pressed.png")


class ComicStaticBackdrop extends Control:
	var accent_color: Color = Color(0.35, 0.92, 1.0, 1.0)
	var tint_color: Color = Color(0.03, 0.07, 0.12, 0.72)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)

	func _draw() -> void:
		var vp := size
		if vp.x <= 1.0 or vp.y <= 1.0:
			return

		# Deep atmospheric tint over the scenic background art so panels stand out crisply
		draw_rect(Rect2(Vector2.ZERO, vp), tint_color, true)

		# Subtle radial spotlight glow at page center
		var center := Vector2(vp.x * 0.5, vp.y * 0.44)
		var glow_r := maxf(vp.x, vp.y) * 0.48
		draw_circle(center, glow_r, Color(accent_color.r, accent_color.g, accent_color.b, 0.085))
		draw_circle(center, glow_r * 0.55, Color(accent_color.r, accent_color.g, accent_color.b, 0.065))

		# Stylized ZZZ diagonal comic graphic strips
		var stripe_col := Color(accent_color.r, accent_color.g, accent_color.b, 0.055)
		for i in range(-2, 8):
			var x0 := float(i) * 300.0
			var poly := PackedVector2Array([
				Vector2(x0, 0.0),
				Vector2(x0 + 110.0, 0.0),
				Vector2(x0 - 170.0, vp.y),
				Vector2(x0 - 280.0, vp.y),
			])
			draw_colored_polygon(poly, stripe_col)

		# Edge vignette bands so corners frame the comic spread cleanly
		draw_rect(Rect2(0.0, 0.0, vp.x, 120.0), Color(0.01, 0.02, 0.04, 0.42), true)
		draw_rect(Rect2(0.0, vp.y - 250.0, vp.x, 250.0), Color(0.01, 0.02, 0.04, 0.55), true)

		# Static comic halftone dot pattern around screen margins (digambar SEKALI saja, bukan tiap frame!)
		var step := 34.0
		var cols := int(vp.x / step) + 1
		var rows := int(vp.y / step) + 1
		for r in range(rows):
			var y := float(r) * step
			for c in range(cols):
				var x := float(c) * step + (step * 0.5 if r % 2 == 1 else 0.0)
				var edge_dist := minf(minf(x, vp.x - x), minf(y, vp.y - y))
				if edge_dist < 175.0:
					var strength := clampf(1.0 - edge_dist / 175.0, 0.0, 1.0)
					var rad := lerpf(1.4, 4.4, strength)
					draw_circle(Vector2(x, y), rad, Color(accent_color.r, accent_color.g, accent_color.b, 0.14 * strength))


class ComicBubbleOverlay extends Control:
	var accent_color: Color = Color(0.35, 0.92, 1.0, 1.0)
	var _elapsed: float = 0.0
	var _redraw_accum: float = 0.0
	var _bubbles: Array[Dictionary] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for i in range(18):
			_bubbles.append({
				"x": randf(),
				"y": randf(),
				"vy": randf_range(0.015, 0.040),
				"r": randf_range(2.6, 6.4),
				"phase": randf_range(0.0, TAU),
				"ring": (i % 2 == 0),
			})

	func _process(delta: float) -> void:
		_elapsed += delta
		for b in _bubbles:
			var ny := float(b["y"]) - float(b["vy"]) * delta
			if ny < -0.04:
				ny = 1.04
				b["x"] = randf()
			b["y"] = ny
		# Throttled 24 FPS hanya untuk 18 gelembung ringan (tanpa menggambar ulang halftone statis)
		_redraw_accum += delta
		if _redraw_accum >= 0.042:
			_redraw_accum = 0.0
			queue_redraw()

	func _draw() -> void:
		var vp := size
		if vp.x <= 1.0 or vp.y <= 1.0:
			return
		for b in _bubbles:
			var bx := float(b["x"]) * vp.x + sin(_elapsed * 1.4 + float(b["phase"])) * 10.0
			var by := float(b["y"]) * vp.y
			var r := float(b["r"])
			var pulse := 0.55 + 0.45 * sin(_elapsed * 2.2 + float(b["phase"]))
			if bool(b["ring"]):
				draw_circle(Vector2(bx, by), r, Color(accent_color.r, accent_color.g, accent_color.b, 0.12 * pulse))
				draw_arc(Vector2(bx, by), r, 0.0, TAU, 10, Color(0.86, 0.98, 1.0, 0.34 * pulse), 1.3, false)
			else:
				draw_circle(Vector2(bx, by), r * 0.65, Color(accent_color.r, accent_color.g, accent_color.b, 0.36 * pulse))


var _pages: Array[Dictionary] = []
var _allow_skip: bool = true
var _final_button_text: String = "LANJUT  ▶"

var _page_idx: int = 0
var _panel_idx: int = 0
var _line_idx: int = 0
var _total_panels: int = 0
var _revealed_total_panel_num: int = 0

var _full_text: String = ""
var _shown_chars: float = 0.0
var _last_shown_count: int = -1
var _is_typing: bool = false
var _transitioning: bool = false
var _finished: bool = false
var was_skipped: bool = false
var _last_blip_char: int = 0
var _current_speaker: String = ""

var _shake_timer: float = 0.0
var _shake_duration: float = 0.65
var _shake_intensity: float = 0.0

var _stage_root: Control
var _base_fill: ColorRect
var _bg_art_rect: TextureRect
var _static_backdrop: ComicStaticBackdrop
var _bubble_overlay: ComicBubbleOverlay
var _page_board: Control
var _panel_nodes: Array[Dictionary] = []
var _reveal_tween: Tween = null
var _flash_rect: ColorRect
var _fade_rect: ColorRect

var _top_bar: ColorRect
var _top_tag_label: Label
var _page_badge_label: Label
var _skip_btn: TextureButton

var _bottom_panel: PanelContainer
var _portrait_frame: PanelContainer
var _portrait_rect: TextureRect
var _speaker_badge: PanelContainer
var _speaker_label: Label
var _panel_title_label: Label
var _progress_dots: HBoxContainer
var _body_label: Label
var _hint_label: Label
var _next_btn: Button


func setup(pages: Array[Dictionary], options: Dictionary = {}) -> void:
	_pages = pages
	_allow_skip = bool(options.get("allow_skip", true))
	_final_button_text = String(options.get("final_button_text", "LANJUT  ▶"))
	_total_panels = 0
	for pg in _pages:
		var panels: Array = pg.get("panels", [])
		_total_panels += panels.size()


func _ready() -> void:
	_build_ui()
	if _skip_btn:
		_skip_btn.visible = _allow_skip
	if get_viewport() and not get_viewport().size_changed.is_connected(_layout_all):
		get_viewport().size_changed.connect(_layout_all)
	_layout_all()
	if not _pages.is_empty():
		call_deferred("_start_page", 0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_layout_all()


func _build_ui() -> void:
	_stage_root = Control.new()
	add_child(_stage_root)

	# 1. Solid deep-ocean base behind everything
	_base_fill = ColorRect.new()
	_base_fill.color = Color(0.02, 0.05, 0.09, 1.0)
	_base_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_root.add_child(_base_fill)

	# 2. Scenic atmospheric background illustration behind the comic panels
	_bg_art_rect = TextureRect.new()
	_bg_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_art_rect.modulate = Color(0.75, 0.85, 0.96, 0.58)
	_bg_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_root.add_child(_bg_art_rect)

	# 3. Static underwater tint, halftone comic dots & diagonal strips (drawn ONCE per page/resize)
	_static_backdrop = ComicStaticBackdrop.new()
	_stage_root.add_child(_static_backdrop)

	# 3b. Lightweight animated underwater bubble layer (24 FPS, 18 bubbles)
	_bubble_overlay = ComicBubbleOverlay.new()
	_stage_root.add_child(_bubble_overlay)

	# 4. Comic page canvas area (between top header & bottom dialogue strip)
	_page_board = Control.new()
	_page_board.name = "ComicPageBoard"
	_page_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_root.add_child(_page_board)

	# 5. Top bar
	_top_bar = ColorRect.new()
	_top_bar.color = Color(0.015, 0.028, 0.055, 0.90)
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top_bar)

	var top_border := ColorRect.new()
	top_border.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	top_border.offset_top = -2.0
	top_border.color = Color(0.35, 0.88, 0.98, 0.50)
	top_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(top_border)

	_top_tag_label = Label.new()
	_top_tag_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_top_tag_label.add_theme_font_size_override("font_size", 20)
	_top_tag_label.add_theme_color_override("font_color", Color(0.86, 0.96, 1.0, 0.95))
	_top_tag_label.add_theme_color_override("font_outline_color", Color(0.01, 0.03, 0.06, 1.0))
	_top_tag_label.add_theme_constant_override("outline_size", 4)
	_top_bar.add_child(_top_tag_label)

	_page_badge_label = Label.new()
	_page_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_page_badge_label.add_theme_font_size_override("font_size", 18)
	_page_badge_label.add_theme_color_override("font_color", Color(0.65, 0.92, 1.0, 0.92))
	_page_badge_label.add_theme_color_override("font_outline_color", Color(0.01, 0.03, 0.06, 1.0))
	_page_badge_label.add_theme_constant_override("outline_size", 3)
	_top_bar.add_child(_page_badge_label)

	_skip_btn = TextureButton.new()
	_skip_btn.texture_normal = TEX_BTN_NORM
	_skip_btn.texture_hover = TEX_BTN_HOV
	_skip_btn.texture_pressed = TEX_BTN_PRS
	_skip_btn.ignore_texture_size = true
	_skip_btn.stretch_mode = TextureButton.STRETCH_SCALE
	_skip_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_skip_btn.pressed.connect(_skip_all)
	var skip_lbl := Label.new()
	skip_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	skip_lbl.text = "LEWATI [ESC]"
	skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	skip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	skip_lbl.add_theme_font_size_override("font_size", 17)
	skip_lbl.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0, 1.0))
	skip_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.12, 1.0))
	skip_lbl.add_theme_constant_override("outline_size", 4)
	_skip_btn.add_child(skip_lbl)
	_top_bar.add_child(_skip_btn)

	# 6. Bottom ZZZ-style Dialogue / Caption Strip (positioned explicitly inside visible viewport by _layout_all)
	_bottom_panel = PanelContainer.new()
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.022, 0.044, 0.084, 0.96)
	bsb.border_color = Color(0.40, 0.92, 1.0, 0.90)
	bsb.set_border_width_all(3)
	bsb.set_corner_radius_all(12)
	bsb.shadow_color = Color(0.0, 0.0, 0.0, 0.62)
	bsb.shadow_size = 4
	bsb.shadow_offset = Vector2(0.0, 4.0)
	bsb.content_margin_left = 26
	bsb.content_margin_right = 26
	bsb.content_margin_top = 14
	bsb.content_margin_bottom = 14
	_bottom_panel.add_theme_stylebox_override("panel", bsb)
	add_child(_bottom_panel)

	var main_row := HBoxContainer.new()
	main_row.add_theme_constant_override("separation", 20)
	_bottom_panel.add_child(main_row)

	# Character Portrait Box (shown when a character speaks)
	_portrait_frame = PanelContainer.new()
	_portrait_frame.custom_minimum_size = Vector2(138, 138)
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.05, 0.10, 0.17, 0.95)
	psb.border_color = Color(0.88, 0.96, 1.0, 0.92)
	psb.set_border_width_all(3)
	psb.set_corner_radius_all(10)
	psb.content_margin_left = 6
	psb.content_margin_right = 6
	psb.content_margin_top = 6
	psb.content_margin_bottom = 6
	_portrait_frame.add_theme_stylebox_override("panel", psb)
	_portrait_frame.visible = false
	main_row.add_child(_portrait_frame)

	_portrait_rect = TextureRect.new()
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_frame.add_child(_portrait_rect)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 8)
	main_row.add_child(text_col)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 14)
	text_col.add_child(header_row)

	_speaker_badge = PanelContainer.new()
	var sbsb := StyleBoxFlat.new()
	sbsb.bg_color = Color(0.10, 0.24, 0.34, 0.96)
	sbsb.border_color = Color(0.45, 0.95, 1.0, 0.95)
	sbsb.set_border_width_all(2)
	sbsb.set_corner_radius_all(6)
	sbsb.content_margin_left = 14
	sbsb.content_margin_right = 14
	sbsb.content_margin_top = 3
	sbsb.content_margin_bottom = 3
	_speaker_badge.add_theme_stylebox_override("panel", sbsb)
	header_row.add_child(_speaker_badge)

	_speaker_label = Label.new()
	_speaker_label.add_theme_font_size_override("font_size", 19)
	_speaker_label.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0, 1.0))
	_speaker_badge.add_child(_speaker_label)

	_panel_title_label = Label.new()
	_panel_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_panel_title_label.add_theme_font_size_override("font_size", 20)
	_panel_title_label.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0, 1.0))
	_panel_title_label.add_theme_color_override("font_outline_color", Color(0.01, 0.03, 0.06, 1.0))
	_panel_title_label.add_theme_constant_override("outline_size", 4)
	header_row.add_child(_panel_title_label)

	_progress_dots = HBoxContainer.new()
	_progress_dots.add_theme_constant_override("separation", 8)
	_progress_dots.alignment = BoxContainer.ALIGNMENT_END
	header_row.add_child(_progress_dots)

	_body_label = Label.new()
	_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.add_theme_font_size_override("font_size", 22)
	_body_label.add_theme_color_override("font_color", Color(0.94, 0.98, 1.0, 1.0))
	_body_label.add_theme_color_override("font_outline_color", Color(0.01, 0.03, 0.06, 1.0))
	_body_label.add_theme_constant_override("outline_size", 3)
	text_col.add_child(_body_label)

	var footer_row := HBoxContainer.new()
	text_col.add_child(footer_row)

	_hint_label = Label.new()
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_label.text = "[SPACE / E / KLIK] Lanjut"
	_hint_label.add_theme_font_size_override("font_size", 16)
	_hint_label.add_theme_color_override("font_color", Color(0.68, 0.88, 0.96, 0.86))
	footer_row.add_child(_hint_label)

	_next_btn = Button.new()
	_next_btn.text = "LANJUT  ▶"
	_next_btn.custom_minimum_size = Vector2(185, 40)
	_next_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_next_btn.add_theme_font_size_override("font_size", 18)
	var nsb := StyleBoxFlat.new()
	nsb.bg_color = Color(0.08, 0.28, 0.40, 0.96)
	nsb.border_color = Color(0.45, 0.95, 1.0, 0.92)
	nsb.set_border_width_all(2)
	nsb.set_corner_radius_all(8)
	_next_btn.add_theme_stylebox_override("normal", nsb)
	var hsb := nsb.duplicate() as StyleBoxFlat
	hsb.bg_color = Color(0.14, 0.42, 0.58, 0.98)
	_next_btn.add_theme_stylebox_override("hover", hsb)
	_next_btn.add_theme_stylebox_override("pressed", hsb)
	_next_btn.pressed.connect(_advance_or_finish_typing)
	footer_row.add_child(_next_btn)

	# 7. Flash & Fade overlays
	_flash_rect = ColorRect.new()
	_flash_rect.color = Color(1.0, 0.92, 0.72, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_rect)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_rect)


func _get_visible_vp_size() -> Vector2:
	var vp := get_viewport_rect().size
	if vp.x >= 100.0 and vp.y >= 100.0:
		return vp
	if size.x >= 100.0 and size.y >= 100.0:
		return size
	return Vector2(1920.0, 1080.0)


func _layout_all() -> void:
	if _stage_root == null:
		return
	if _reveal_tween and _reveal_tween.is_valid():
		_reveal_tween.kill()
		_reveal_tween = null
		for entry in _panel_nodes:
			var h := entry.get("holder") as Control
			if h and h.visible:
				h.scale = Vector2.ONE
				h.modulate.a = 1.0
	var vp := _get_visible_vp_size()

	# Explicitly size root & full-rect layers so they always cover the visible viewport
	# even when parented under a plain Node or CanvasLayer.
	position = Vector2.ZERO
	size = vp
	_stage_root.position = Vector2.ZERO
	_stage_root.size = vp
	_base_fill.position = Vector2.ZERO
	_base_fill.size = vp
	_bg_art_rect.position = Vector2.ZERO
	_bg_art_rect.size = vp
	_static_backdrop.position = Vector2.ZERO
	_static_backdrop.size = vp
	_static_backdrop.queue_redraw()
	_bubble_overlay.position = Vector2.ZERO
	_bubble_overlay.size = vp
	_bubble_overlay.queue_redraw()
	_flash_rect.position = Vector2.ZERO
	_flash_rect.size = vp
	_fade_rect.position = Vector2.ZERO
	_fade_rect.size = vp

	# Top bar
	var top_h := 64.0
	_top_bar.position = Vector2.ZERO
	_top_bar.size = Vector2(vp.x, top_h)
	_top_tag_label.position = Vector2(32.0, 10.0)
	_top_tag_label.size = Vector2(minf(720.0, vp.x * 0.42), 44.0)
	_page_badge_label.position = Vector2((vp.x - 320.0) * 0.5, 10.0)
	_page_badge_label.size = Vector2(320.0, 44.0)
	_skip_btn.position = Vector2(vp.x - 236.0, 8.0)
	_skip_btn.size = Vector2(212.0, 48.0)

	# Bottom dialogue strip (always comfortably inside bottom visible area)
	var margin_x := clampf(vp.x * 0.035, 28.0, 64.0)
	var bottom_h := clampf(vp.y * 0.21, 178.0, 212.0)
	var bottom_margin := 16.0
	_bottom_panel.position = Vector2(margin_x, vp.y - bottom_h - bottom_margin)
	_bottom_panel.size = Vector2(vp.x - margin_x * 2.0, bottom_h)

	# Comic page board safely centered between top bar & bottom dialogue strip
	var board_top := top_h + 14.0
	var board_bottom := _bottom_panel.position.y - 14.0
	var avail_h := maxf(200.0, board_bottom - board_top)
	var avail_w := maxf(360.0, vp.x - margin_x * 2.0)
	var board_w := minf(avail_w, avail_h * 2.04)
	var board_h := avail_h
	_page_board.position = Vector2((vp.x - board_w) * 0.5, board_top)
	_page_board.size = Vector2(board_w, board_h)

	for entry in _panel_nodes:
		var holder := entry["holder"] as Control
		var norm_rect: Rect2 = entry["rect"]
		if holder and is_instance_valid(holder):
			var px := norm_rect.position.x * board_w
			var py := norm_rect.position.y * board_h
			var pw := norm_rect.size.x * board_w
			var ph := norm_rect.size.y * board_h
			holder.position = Vector2(px, py)
			holder.size = Vector2(pw, ph)
			holder.pivot_offset = holder.size * 0.5


func _process(delta: float) -> void:
	if _is_typing:
		_shown_chars += delta * 56.0
		var count := mini(_full_text.length(), int(_shown_chars))
		if count != _last_shown_count:
			_last_shown_count = count
			_body_label.text = _full_text.substr(0, count)
			if count - _last_blip_char >= 4 and count < _full_text.length():
				_last_blip_char = count
				var ch := _full_text.substr(count - 1, 1)
				if ch != " " and ch != "." and ch != "," and is_instance_valid(SfxManager):
					var blip_key := "terminal_beep" if _current_speaker in ["SISTEM", "TERMINAL"] else "ui_click"
					SfxManager.play(blip_key, -25.0, 0.94, 1.08, 45)
		if count >= _full_text.length():
			_is_typing = false

	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		var decay := clampf(_shake_timer / maxf(0.05, _shake_duration), 0.0, 1.0)
		var mag := _shake_intensity * decay
		_stage_root.position = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
		if _shake_timer <= 0.0:
			_stage_root.position = Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if _finished or _transitioning:
		return
	if _allow_skip and event.is_action_pressed("ui_cancel"):
		_skip_all()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("dash") or event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		_advance_or_finish_typing()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance_or_finish_typing()
		get_viewport().set_input_as_handled()


func _advance_or_finish_typing() -> void:
	if _finished or _transitioning:
		return
	if _is_typing:
		_is_typing = false
		_body_label.text = _full_text
		return

	var page: Dictionary = _pages[_page_idx]
	var panels: Array = page.get("panels", [])
	var panel: Dictionary = panels[_panel_idx]
	var lines: Array = panel.get("lines", [])

	if _line_idx + 1 < lines.size():
		_line_idx += 1
		_display_current_line()
		return

	if _panel_idx + 1 < panels.size():
		_panel_idx += 1
		_line_idx = 0
		_reveal_panel(_panel_idx)
		_display_current_line()
		return

	if _page_idx + 1 < _pages.size():
		_transition_to_page(_page_idx + 1)
	else:
		_complete_cutscene()


func _skip_all() -> void:
	if _finished or _transitioning or not _allow_skip:
		return
	was_skipped = true
	_complete_cutscene()


func _complete_cutscene() -> void:
	if _finished:
		return
	_finished = true
	_transitioning = true
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.20)
	await tw.finished
	cutscene_completed.emit()


func _transition_to_page(next_page_idx: int) -> void:
	_transitioning = true
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_open", -12.0, 0.94, 1.04)

	var slide_out := create_tween().set_parallel(true)
	slide_out.tween_property(_page_board, "modulate:a", 0.0, 0.24)
	slide_out.tween_property(_page_board, "position:x", _page_board.position.x - 42.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await slide_out.finished
	if not is_inside_tree():
		return

	_start_page(next_page_idx)
	_transitioning = false


func _start_page(page_idx: int) -> void:
	_page_idx = clampi(page_idx, 0, _pages.size() - 1)
	_panel_idx = 0
	_line_idx = 0

	for c in _page_board.get_children():
		c.queue_free()
	_panel_nodes.clear()

	var page: Dictionary = _pages[_page_idx]
	var accent: Color = page.get("accent", Color(0.42, 0.95, 1.0, 1.0))
	var bg_col: Color = page.get("bg_color", Color(0.024, 0.055, 0.095, 1.0))

	_base_fill.color = bg_col
	_static_backdrop.accent_color = accent
	_static_backdrop.tint_color = Color(bg_col.r, bg_col.g, bg_col.b, 0.68)
	_static_backdrop.queue_redraw()
	_bubble_overlay.accent_color = accent
	_bubble_overlay.queue_redraw()

	# Load scenic atmospheric background art behind the comic page
	var bg_art_path := String(page.get("bg_art_path", DEFAULT_BG_ART))
	if bg_art_path.is_empty() or not ResourceLoader.exists(bg_art_path):
		bg_art_path = DEFAULT_BG_ART
	if ResourceLoader.exists(bg_art_path):
		_bg_art_rect.texture = load(bg_art_path) as Texture2D
		_bg_art_rect.visible = true
	else:
		_bg_art_rect.visible = false

	_top_tag_label.text = String(page.get("page_tag", ""))
	_page_badge_label.text = "HALAMAN %d / %d" % [_page_idx + 1, _pages.size()]

	var panels: Array = page.get("panels", [])
	for i in range(panels.size()):
		var pdata: Dictionary = panels[i]
		var entry := _create_comic_panel_node(pdata, i)
		_panel_nodes.append(entry)
		_page_board.add_child(entry["holder"])

	_page_board.modulate.a = 1.0
	_layout_all()

	if _fade_rect.color.a > 0.01:
		var tw := create_tween()
		tw.tween_property(_fade_rect, "color:a", 0.0, 0.38)

	_reveal_panel(0)
	_display_current_line()


func _create_comic_panel_node(pdata: Dictionary, local_idx: int) -> Dictionary:
	var holder := Control.new()
	holder.name = "ComicPanel_%d" % local_idx
	holder.visible = false
	holder.modulate.a = 0.0
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Outer Comic Card Frame (crisp white comic edge + deep shadow)
	var outer := PanelContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var osb := StyleBoxFlat.new()
	osb.bg_color = Color(0.95, 0.97, 1.0, 1.0)
	osb.border_color = Color(0.06, 0.08, 0.12, 1.0)
	osb.set_border_width_all(3)
	osb.set_corner_radius_all(5)
	osb.shadow_color = Color(0.0, 0.0, 0.0, 0.72)
	osb.shadow_size = 4
	osb.shadow_offset = Vector2(6.0, 7.0)
	osb.content_margin_left = 7
	osb.content_margin_right = 7
	osb.content_margin_top = 7
	osb.content_margin_bottom = 7
	outer.add_theme_stylebox_override("panel", osb)
	holder.add_child(outer)

	# Dark Ink Inner Frame + Clipped Artwork
	var inner := PanelContainer.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.clip_contents = true
	var isb := StyleBoxFlat.new()
	isb.bg_color = Color(0.03, 0.05, 0.09, 1.0)
	isb.border_color = Color(0.04, 0.05, 0.08, 1.0)
	isb.set_border_width_all(3)
	isb.set_corner_radius_all(2)
	isb.content_margin_left = 0
	isb.content_margin_right = 0
	isb.content_margin_top = 0
	isb.content_margin_bottom = 0
	inner.add_theme_stylebox_override("panel", isb)
	outer.add_child(inner)

	var art_clip := Control.new()
	art_clip.clip_contents = true
	art_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(art_clip)

	var tex_rect := TextureRect.new()
	tex_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art_path := String(pdata.get("art_path", ""))
	if not art_path.is_empty() and ResourceLoader.exists(art_path):
		tex_rect.texture = load(art_path) as Texture2D
	art_clip.add_child(tex_rect)

	# Subtle dim overlay for inactive (already-read) panels on the same page
	var dim_overlay := ColorRect.new()
	dim_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim_overlay.color = Color(0.02, 0.04, 0.08, 0.0)
	dim_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_clip.add_child(dim_overlay)

	return {
		"holder": holder,
		"outer": outer,
		"outer_style": osb,
		"tex_rect": tex_rect,
		"dim": dim_overlay,
		"rect": pdata.get("rect", Rect2(0.0, 0.0, 1.0, 1.0)),
		"accent": pdata.get("accent", Color(0.45, 0.95, 1.0, 1.0)),
		"enter_offset": pdata.get("enter_offset", Vector2(0.0, 26.0)),
	}


func _reveal_panel(idx: int) -> void:
	_revealed_total_panel_num = 0
	for p in range(_page_idx):
		_revealed_total_panel_num += (_pages[p].get("panels", []) as Array).size()
	_revealed_total_panel_num += idx + 1

	for i in range(_panel_nodes.size()):
		var entry: Dictionary = _panel_nodes[i]
		var holder := entry["holder"] as Control
		var osb := entry["outer_style"] as StyleBoxFlat
		var dim := entry["dim"] as ColorRect
		var accent: Color = entry["accent"]

		if i < idx:
			holder.visible = true
			holder.modulate.a = 1.0
			holder.z_index = 1
			osb.bg_color = Color(0.76, 0.80, 0.86, 0.95)
			osb.border_color = Color(0.06, 0.08, 0.12, 1.0)
			var dim_tw := create_tween()
			dim_tw.tween_property(dim, "color:a", 0.42, 0.25)
		elif i == idx:
			holder.visible = true
			holder.z_index = 5
			osb.bg_color = accent.lerp(Color.WHITE, 0.52)
			osb.border_color = accent
			dim.color.a = 0.0

			var target_pos := holder.position
			var offset: Vector2 = entry["enter_offset"]
			holder.position = target_pos + offset
			holder.scale = Vector2(0.92, 0.92)
			holder.modulate.a = 0.0

			if _reveal_tween and _reveal_tween.is_valid():
				_reveal_tween.kill()
			var tw := create_tween().set_parallel(true)
			_reveal_tween = tw
			tw.tween_property(holder, "position", target_pos, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(holder, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(holder, "modulate:a", 1.0, 0.24)

			if is_instance_valid(SfxManager):
				SfxManager.play("ui_dialog", -13.0, 0.96, 1.06, 80)

			var pdata: Dictionary = (_pages[_page_idx].get("panels", []) as Array)[idx]
			_trigger_fx(pdata)
		else:
			holder.visible = false


func _display_current_line() -> void:
	var page: Dictionary = _pages[_page_idx]
	var panels: Array = page.get("panels", [])
	var panel: Dictionary = panels[_panel_idx]
	var lines: Array = panel.get("lines", [])
	var line: Dictionary = lines[_line_idx] if _line_idx < lines.size() else {}

	var accent: Color = panel.get("accent", page.get("accent", Color(0.45, 0.95, 1.0, 1.0)))
	var speaker := String(line.get("speaker", "NARASI"))
	var portrait_key := String(line.get("portrait", ""))
	_current_speaker = speaker

	var bsb := _bottom_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if bsb:
		bsb.border_color = accent

	var sp_col: Color = SPEAKER_COLORS.get(speaker, accent)
	_speaker_label.text = speaker.to_upper()
	_speaker_label.add_theme_color_override("font_color", sp_col)
	var sbsb := _speaker_badge.get_theme_stylebox("panel") as StyleBoxFlat
	if sbsb:
		sbsb.border_color = sp_col

	var ppath := String(PORTRAIT_MAP.get(portrait_key, ""))
	if not ppath.is_empty() and ResourceLoader.exists(ppath):
		_portrait_rect.texture = load(ppath) as Texture2D
		_portrait_frame.visible = true
		var psb := _portrait_frame.get_theme_stylebox("panel") as StyleBoxFlat
		if psb:
			psb.border_color = sp_col
	else:
		_portrait_frame.visible = false

	_panel_title_label.text = String(panel.get("title", ""))
	_panel_title_label.add_theme_color_override("font_color", accent)

	_full_text = String(line.get("text", ""))
	_shown_chars = 0.0
	_last_shown_count = -1
	_last_blip_char = 0
	_body_label.text = ""
	_is_typing = true

	var is_last_step := (
		_page_idx == _pages.size() - 1
		and _panel_idx == panels.size() - 1
		and _line_idx == lines.size() - 1
	)
	_next_btn.text = _final_button_text if is_last_step else "LANJUT  ▶"

	_rebuild_progress_dots(accent)
	_trigger_fx(line)
	step_changed.emit(_page_idx, _panel_idx, _line_idx)


func _rebuild_progress_dots(accent: Color) -> void:
	for c in _progress_dots.get_children():
		c.queue_free()
	var total := maxi(1, _total_panels)
	for i in range(total):
		var dot := ColorRect.new()
		var is_cur := (i + 1 == _revealed_total_panel_num)
		dot.custom_minimum_size = Vector2(26 if is_cur else 12, 9)
		if is_cur:
			dot.color = accent
		elif i + 1 < _revealed_total_panel_num:
			dot.color = Color(accent.r, accent.g, accent.b, 0.38)
		else:
			dot.color = Color(0.32, 0.42, 0.54, 0.42)
		_progress_dots.add_child(dot)


func _trigger_fx(data: Dictionary) -> void:
	var sfx_key := String(data.get("sfx", ""))
	if not sfx_key.is_empty() and is_instance_valid(SfxManager):
		var vol := float(data.get("sfx_volume", -8.0))
		SfxManager.play(sfx_key, vol, 0.94, 1.04)

	var shake_val := float(data.get("shake", 0.0))
	if shake_val > 0.0:
		_shake_intensity = shake_val
		_shake_duration = float(data.get("shake_duration", 0.72))
		_shake_timer = _shake_duration

	var flash_kind := String(data.get("flash", ""))
	if not flash_kind.is_empty():
		match flash_kind:
			"explosion":
				_flash_rect.color = Color(1.0, 0.88, 0.58, 0.92)
			"red":
				_flash_rect.color = Color(1.0, 0.22, 0.26, 0.52)
			"cyan":
				_flash_rect.color = Color(0.42, 0.98, 0.94, 0.58)
			_:
				_flash_rect.color = Color(1.0, 1.0, 1.0, 0.72)
		var tw := create_tween()
		tw.tween_property(_flash_rect, "color:a", 0.0, 0.65).set_ease(Tween.EASE_OUT)
