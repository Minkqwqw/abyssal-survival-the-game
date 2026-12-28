extends Control

signal cutscene_finished

# ============================================================
# PROLOGUE FASE 1: CUTSCENE & INTRO (STEP 1-5 + TIME SKIP)
# ============================================================
# Jika ilustrasi 16:9 dari Artist sudah dimasukkan ke:
#   res://assets/cutscene/cutscene_01_reef.png
#   res://assets/cutscene/cutscene_02_kidnap.png
#   res://assets/cutscene/cutscene_03_lab.png
#   res://assets/cutscene/cutscene_04_explosion.png
#   res://assets/cutscene/cutscene_05_octa_taken.png
# sistem akan otomatis menampilkannya dengan efek pan/zoom sinematik.
# Jika belum ada, sistem menampilkan adegan storyboard in-engine memakai
# aset existing (Opus, Bio-Lab, puing reruntuhan, flash ledakan & SFX).
# ============================================================

const OPUS_SHEET: Texture2D = preload("res://player/opus_player_spritesheet.png")
const LAB_BG_TEX: Texture2D = preload("res://stages/floors/floor_1/floor_1_stage_1_map.jpg")
const REEF_BG_TEX: Texture2D = preload("res://stages/floors/floor_2/floor_2_stage_1_map.jpg")
const RUBBLE_1_TEX: Texture2D = preload("res://assets/sprites/props/lab_rubble_1.png")
const RUBBLE_2_TEX: Texture2D = preload("res://assets/sprites/props/lab_rubble_2.png")
const RUBBLE_3_TEX: Texture2D = preload("res://assets/sprites/props/lab_rubble_3.png")
const TEX_BTN_NORM: Texture2D = preload("res://ui/main_menu/assets/btn_normal.png")
const TEX_BTN_HOV: Texture2D = preload("res://ui/main_menu/assets/btn_hover.png")
const TEX_BTN_PRS: Texture2D = preload("res://ui/main_menu/assets/btn_pressed.png")
const MENU_BGM: AudioStream = preload("res://ui/main_menu/bgm_main_menu.ogg")

const SCENES: Array[Dictionary] = [
	{
		"step": 1,
		"tag": "ADEGAN 1 / 5  •  TERUMBU KARANG CERAH",
		"title": "HARI YANG DAMAI DI LAUT DANGKAL",
		"text": "Di perairan dangkal yang hangat dan penuh cahaya matahari, Opus dan saudaranya, Octa, berenang bebas di antara terumbu karang. Tawa mereka memenuhi arus laut yang tenang — tak pernah menyangka bayangan gelap mulai mendekat dari permukaan.",
		"art_path": "res://assets/cutscene/cutscene_01_reef.png",
		"bg_tint": Color(0.10, 0.44, 0.56, 1.0),
		"accent": Color(0.42, 0.96, 1.0, 1.0),
		"mode": "reef_intro",
	},
	{
		"step": 2,
		"tag": "ADEGAN 2 / 5  •  PENCULIKAN",
		"title": "BAYANGAN KAPAL SELAM",
		"text": "Tiba-tiba deru mesin memecah ketenangan! Sebuah kapal selam penelitian misterius menurunkan jaring besi raksasa. Sebelum sempat melarikan diri, Opus dan Octa terkurung di dalam peti perangkap besi berjaring dan ditarik paksa ke kedalaman gelap.",
		"art_path": "res://assets/cutscene/cutscene_02_kidnap.png",
		"bg_tint": Color(0.05, 0.12, 0.20, 1.0),
		"accent": Color(1.0, 0.72, 0.34, 1.0),
		"mode": "kidnap",
	},
	{
		"step": 3,
		"tag": "ADEGAN 3 / 5  •  FASILITAS PENELITIAN BAWAH LAUT",
		"title": "LABORATORIUM ABISAL",
		"text": "Mereka dibawa jauh ke bawah permukaan menuju fasilitas penelitian rahasia bawah laut. Di balik kaca tabung uji dan lampu peringatan yang berkedip, eksperimen berbahaya mulai dijalankan terhadap makhluk-makhluk laut hasil tangkapan.",
		"art_path": "res://assets/cutscene/cutscene_03_lab.png",
		"bg_tint": Color(0.06, 0.16, 0.18, 1.0),
		"accent": Color(0.35, 0.96, 0.78, 1.0),
		"mode": "research_lab",
	},
	{
		"step": 4,
		"tag": "ADEGAN 4 / 5  •  LEDAKAN LABORATORIUM",
		"title": "EKSPERIMEN GAGAL!",
		"text": "Tekanan reaktor melonjak tak terkendali! Ledakan dahsyat mengguncang seluruh fasilitas hingga dinding dan atap laboratorium runtuh seketika. Reruntuhan baja menghantam lantai, memisahkan Opus dari Octa — dan menimbun tubuh Opus hingga tak sadarkan diri...",
		"art_path": "res://assets/cutscene/cutscene_04_explosion.png",
		"bg_tint": Color(0.24, 0.06, 0.05, 1.0),
		"accent": Color(1.0, 0.42, 0.28, 1.0),
		"mode": "explosion",
	},
	{
		"step": 5,
		"tag": "ADEGAN 5 / 5  •  OCTA DIBAWA PERGI",
		"title": "JEJAK TERAKHIR OCTA",
		"text": "Di tengah kepulan asap dan alarm bahaya, sosok penjahat membawa Octa turun menuju fasilitas rahasia bawah tanah — satu-satunya sektor yang masih aman. Dalam pandangan yang memudar, Opus bersumpah akan bangkit dan menyelamatkan Octa.",
		"art_path": "res://assets/cutscene/cutscene_05_octa_taken.png",
		"bg_tint": Color(0.08, 0.04, 0.14, 1.0),
		"accent": Color(0.88, 0.45, 1.0, 1.0),
		"mode": "octa_taken",
	},
]

var _scene_idx: int = 0
var _full_text: String = ""
var _shown_chars: float = 0.0
var _is_typing: bool = false
var _transitioning: bool = false
var _in_timeskip: bool = false
var _shake_timer: float = 0.0
var _shake_intensity: float = 0.0
var _elapsed: float = 0.0

var _stage_container: Control
var _backdrop_rect: ColorRect
var _art_texture_rect: TextureRect
var _procedural_layer: Control
var _flash_rect: ColorRect
var _fade_rect: ColorRect
var _tag_label: Label
var _title_label: Label
var _body_label: Label
var _hint_label: Label
var _progress_dots: HBoxContainer
var _skip_btn: TextureButton
var _next_btn: Button
var _timeskip_overlay: Control
var _timeskip_label: Label
var _timeskip_sub: Label
var _ken_burns_tween: Tween = null


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if is_instance_valid(BgmManager) and MENU_BGM:
		BgmManager.play_bgm(MENU_BGM, -16.0, false)

	_build_ui()
	_show_scene(0)


func _build_ui() -> void:
	# Root stage container (bisa di-shake saat ledakan Step 4)
	_stage_container = Control.new()
	_stage_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_stage_container)

	_backdrop_rect = ColorRect.new()
	_backdrop_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop_rect.color = Color(0.03, 0.07, 0.12, 1.0)
	_stage_container.add_child(_backdrop_rect)

	_art_texture_rect = TextureRect.new()
	_art_texture_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art_texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art_texture_rect.pivot_offset = Vector2(960, 540)
	_stage_container.add_child(_art_texture_rect)

	_procedural_layer = Control.new()
	_procedural_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_procedural_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_container.add_child(_procedural_layer)

	# Cinematic top & bottom letterbox bars
	var top_bar := ColorRect.new()
	top_bar.anchor_right = 1.0
	top_bar.offset_bottom = 94.0
	top_bar.color = Color(0.01, 0.02, 0.05, 0.90)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_bar)

	var bottom_bar := PanelContainer.new()
	bottom_bar.anchor_top = 1.0
	bottom_bar.anchor_right = 1.0
	bottom_bar.anchor_bottom = 1.0
	bottom_bar.offset_top = -255.0
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.02, 0.05, 0.09, 0.94)
	bsb.border_color = Color(0.32, 0.84, 0.96, 0.78)
	bsb.border_width_top = 3
	bsb.content_margin_left = 88
	bsb.content_margin_right = 88
	bsb.content_margin_top = 24
	bsb.content_margin_bottom = 22
	bottom_bar.add_theme_stylebox_override("panel", bsb)
	add_child(bottom_bar)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	bottom_bar.add_child(vbox)

	var top_row := HBoxContainer.new()
	vbox.add_child(top_row)

	_title_label = Label.new()
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_size_override("font_size", 28)
	_title_label.add_theme_color_override("font_color", Color(0.45, 0.96, 1.0, 1.0))
	_title_label.add_theme_color_override("font_outline_color", Color(0.01, 0.04, 0.08, 1.0))
	_title_label.add_theme_constant_override("outline_size", 5)
	top_row.add_child(_title_label)

	_progress_dots = HBoxContainer.new()
	_progress_dots.add_theme_constant_override("separation", 10)
	_progress_dots.alignment = BoxContainer.ALIGNMENT_END
	top_row.add_child(_progress_dots)

	_body_label = Label.new()
	_body_label.custom_minimum_size = Vector2(0, 108)
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.add_theme_font_size_override("font_size", 23)
	_body_label.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0, 1.0))
	_body_label.add_theme_color_override("font_outline_color", Color(0.01, 0.03, 0.06, 1.0))
	_body_label.add_theme_constant_override("outline_size", 3)
	vbox.add_child(_body_label)

	var footer := HBoxContainer.new()
	vbox.add_child(footer)

	_hint_label = Label.new()
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_label.text = "[SPACE / E / KLIK] Lanjut"
	_hint_label.add_theme_font_size_override("font_size", 17)
	_hint_label.add_theme_color_override("font_color", Color(0.68, 0.88, 0.96, 0.92))
	footer.add_child(_hint_label)

	_next_btn = Button.new()
	_next_btn.text = "LANJUT  ▶"
	_next_btn.custom_minimum_size = Vector2(180, 44)
	_next_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_next_btn.add_theme_font_size_override("font_size", 19)
	var nsb := StyleBoxFlat.new()
	nsb.bg_color = Color(0.08, 0.28, 0.38, 0.95)
	nsb.border_color = Color(0.42, 0.95, 1.0, 0.92)
	nsb.set_border_width_all(2)
	nsb.set_corner_radius_all(8)
	_next_btn.add_theme_stylebox_override("normal", nsb)
	var hsb := nsb.duplicate() as StyleBoxFlat
	hsb.bg_color = Color(0.14, 0.42, 0.56, 0.98)
	_next_btn.add_theme_stylebox_override("hover", hsb)
	_next_btn.add_theme_stylebox_override("pressed", hsb)
	_next_btn.pressed.connect(_advance_or_finish_typing)
	footer.add_child(_next_btn)

	# Top bar tag + Skip button
	_tag_label = Label.new()
	_tag_label.position = Vector2(44, 24)
	_tag_label.size = Vector2(900, 46)
	_tag_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tag_label.add_theme_font_size_override("font_size", 20)
	_tag_label.add_theme_color_override("font_color", Color(0.84, 0.95, 1.0, 0.92))
	add_child(_tag_label)

	_skip_btn = TextureButton.new()
	_skip_btn.anchor_left = 1.0
	_skip_btn.anchor_right = 1.0
	_skip_btn.offset_left = -280.0
	_skip_btn.offset_top = 14.0
	_skip_btn.offset_right = -32.0
	_skip_btn.offset_bottom = 80.0
	_skip_btn.texture_normal = TEX_BTN_NORM
	_skip_btn.texture_hover = TEX_BTN_HOV
	_skip_btn.texture_pressed = TEX_BTN_PRS
	_skip_btn.ignore_texture_size = true
	_skip_btn.stretch_mode = TextureButton.STRETCH_SCALE
	_skip_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_skip_btn.pressed.connect(_skip_cutscene)
	var skip_lbl := Label.new()
	skip_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	skip_lbl.text = "LEWATI [ESC]"
	skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	skip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	skip_lbl.add_theme_font_size_override("font_size", 18)
	skip_lbl.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0, 1.0))
	skip_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.12, 1.0))
	skip_lbl.add_theme_constant_override("outline_size", 4)
	_skip_btn.add_child(skip_lbl)
	add_child(_skip_btn)

	# Flash overlay (ledakan Step 4)
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 0.92, 0.72, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_rect)

	# Time Skip Overlay
	_timeskip_overlay = Control.new()
	_timeskip_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_timeskip_overlay.visible = false
	add_child(_timeskip_overlay)

	var ts_bg := ColorRect.new()
	ts_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ts_bg.color = Color(0.01, 0.02, 0.04, 1.0)
	_timeskip_overlay.add_child(ts_bg)

	var ts_center := VBoxContainer.new()
	ts_center.set_anchors_preset(Control.PRESET_CENTER)
	ts_center.offset_left = -520.0
	ts_center.offset_right = 520.0
	ts_center.offset_top = -110.0
	ts_center.offset_bottom = 110.0
	ts_center.alignment = BoxContainer.ALIGNMENT_CENTER
	ts_center.add_theme_constant_override("separation", 18)
	_timeskip_overlay.add_child(ts_center)

	_timeskip_label = Label.new()
	_timeskip_label.text = "BEBERAPA SAAT KEMUDIAN..."
	_timeskip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timeskip_label.add_theme_font_size_override("font_size", 44)
	_timeskip_label.add_theme_color_override("font_color", Color(0.62, 0.96, 1.0, 1.0))
	_timeskip_label.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.14, 1.0))
	_timeskip_label.add_theme_constant_override("outline_size", 6)
	ts_center.add_child(_timeskip_label)

	_timeskip_sub = Label.new()
	_timeskip_sub.text = "Opus perlahan mulai tersadar di bawah timbunan reruntuhan laboratorium..."
	_timeskip_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timeskip_sub.add_theme_font_size_override("font_size", 22)
	_timeskip_sub.add_theme_color_override("font_color", Color(0.78, 0.88, 0.94, 0.90))
	ts_center.add_child(_timeskip_sub)

	# Fade rect
	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_rect)


func _process(delta: float) -> void:
	_elapsed += delta
	if _is_typing:
		_shown_chars += delta * 54.0
		var count := mini(_full_text.length(), int(_shown_chars))
		_body_label.text = _full_text.substr(0, count)
		if count >= _full_text.length():
			_is_typing = false

	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		var decay := _shake_timer / 0.85
		var mag := _shake_intensity * clampf(decay, 0.0, 1.0)
		_stage_container.position = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
		if _shake_timer <= 0.0:
			_stage_container.position = Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning or _in_timeskip:
		return
	if event.is_action_pressed("ui_cancel"):
		_skip_cutscene()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("dash") or event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		_advance_or_finish_typing()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance_or_finish_typing()
		get_viewport().set_input_as_handled()


func _advance_or_finish_typing() -> void:
	if _transitioning or _in_timeskip:
		return
	if _is_typing:
		_is_typing = false
		_body_label.text = _full_text
		return
	if _scene_idx + 1 < SCENES.size():
		_transition_to_scene(_scene_idx + 1)
	else:
		_play_timeskip_and_finish()


func _skip_cutscene() -> void:
	if _transitioning or _in_timeskip:
		return
	_play_timeskip_and_finish()


func _transition_to_scene(next_idx: int) -> void:
	_transitioning = true
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.28)
	await tw.finished
	_show_scene(next_idx)
	_transitioning = false


func _show_scene(idx: int) -> void:
	_scene_idx = clampi(idx, 0, SCENES.size() - 1)
	var data: Dictionary = SCENES[_scene_idx]
	var accent: Color = data.get("accent", Color(0.42, 0.96, 1.0, 1.0))

	_tag_label.text = String(data.get("tag", ""))
	_title_label.text = String(data.get("title", ""))
	_title_label.add_theme_color_override("font_color", accent)
	_full_text = String(data.get("text", ""))
	_shown_chars = 0.0
	_body_label.text = ""
	_is_typing = true
	_next_btn.text = "MULAI ESCAPE  ▶" if _scene_idx == SCENES.size() - 1 else "LANJUT  ▶"

	_rebuild_progress_dots(accent)
	_render_scene_visual(data)

	_fade_rect.color.a = 1.0
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.40)

	if String(data.get("mode", "")) == "explosion":
		_trigger_explosion_fx()


func _rebuild_progress_dots(accent: Color) -> void:
	for c in _progress_dots.get_children():
		c.queue_free()
	for i in range(SCENES.size()):
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(28 if i == _scene_idx else 14, 10)
		dot.color = accent if i == _scene_idx else (Color(accent.r, accent.g, accent.b, 0.35) if i < _scene_idx else Color(0.32, 0.42, 0.52, 0.45))
		_progress_dots.add_child(dot)


func _render_scene_visual(data: Dictionary) -> void:
	for c in _procedural_layer.get_children():
		c.queue_free()
	if _ken_burns_tween and _ken_burns_tween.is_valid():
		_ken_burns_tween.kill()

	_backdrop_rect.color = data.get("bg_tint", Color(0.04, 0.09, 0.14, 1.0))

	var art_path := String(data.get("art_path", ""))
	if not art_path.is_empty() and ResourceLoader.exists(art_path):
		_art_texture_rect.texture = load(art_path) as Texture2D
		_art_texture_rect.modulate = Color.WHITE
		_art_texture_rect.visible = true
		_start_ken_burns(_art_texture_rect)
		return

	# In-engine storyboard composition memakai aset existing (0 aset baru!)
	var mode := String(data.get("mode", "reef_intro"))
	_art_texture_rect.visible = true
	_art_texture_rect.scale = Vector2.ONE
	_art_texture_rect.position = Vector2.ZERO

	match mode:
		"reef_intro":
			_art_texture_rect.texture = REEF_BG_TEX
			_art_texture_rect.modulate = Color(0.65, 1.05, 1.15, 0.55)
			_start_ken_burns(_art_texture_rect)
			# Cahaya matahari laut dangkal (god rays)
			for i in range(4):
				var ray := Polygon2D.new()
				var bx := 260.0 + float(i) * 420.0
				ray.polygon = PackedVector2Array([Vector2(bx, 0), Vector2(bx + 150, 0), Vector2(bx - 120, 860), Vector2(bx - 280, 860)])
				ray.color = Color(0.55, 0.96, 1.0, 0.08)
				_procedural_layer.add_child(ray)
			# Opus & Octa (saudara kembar berwarna coral/pink-ungu cerah) tertawa bersama
			var opus := _make_opus_frame_sprite(Rect2(512, 0, 256, 256), Vector2(810, 480), Vector2(1.25, 1.25))
			var octa := _make_opus_frame_sprite(Rect2(512, 0, 256, 256), Vector2(1110, 465), Vector2(1.18, 1.18), Color(1.0, 0.62, 0.88, 1.0))
			octa.flip_h = true
			_procedural_layer.add_child(opus)
			_procedural_layer.add_child(octa)
			_bob_control(opus, 10.0, 1.6)
			_bob_control(octa, 12.0, 1.9)

		"kidnap":
			_art_texture_rect.texture = REEF_BG_TEX
			_art_texture_rect.modulate = Color(0.24, 0.34, 0.48, 0.45)
			_start_ken_burns(_art_texture_rect)
			# Siluet kapal selam gelap di atas
			var sub_body := ColorRect.new()
			sub_body.position = Vector2(460, 110)
			sub_body.size = Vector2(1000, 130)
			sub_body.color = Color(0.06, 0.09, 0.14, 0.96)
			_procedural_layer.add_child(sub_body)
			# Lampu sorot kuning dari kapal selam
			var beam := Polygon2D.new()
			beam.polygon = PackedVector2Array([Vector2(860, 230), Vector2(1060, 230), Vector2(1380, 820), Vector2(540, 820)])
			beam.color = Color(1.0, 0.86, 0.42, 0.14)
			_procedural_layer.add_child(beam)
			# Opus & Octa terperangkap dalam peti besi berjaring
			var opus := _make_opus_frame_sprite(Rect2(0, 3072, 256, 256), Vector2(855, 515), Vector2(1.05, 1.05))
			var octa := _make_opus_frame_sprite(Rect2(0, 3072, 256, 256), Vector2(1065, 515), Vector2(1.02, 1.02), Color(1.0, 0.62, 0.88, 1.0))
			_procedural_layer.add_child(opus)
			_procedural_layer.add_child(octa)
			_add_iron_cage_overlay(Vector2(690, 355), Vector2(540, 320))

		"research_lab":
			_art_texture_rect.texture = LAB_BG_TEX
			_art_texture_rect.modulate = Color(0.65, 0.85, 0.88, 0.72)
			_start_ken_burns(_art_texture_rect)
			# Dua tabung eksperimen kaca bercahaya cyan
			_add_lab_tube(Vector2(670, 250), Vector2(220, 440), Color(0.32, 0.92, 1.0, 0.22))
			_add_lab_tube(Vector2(1030, 250), Vector2(220, 440), Color(0.95, 0.36, 0.72, 0.22))
			var opus := _make_opus_frame_sprite(Rect2(0, 0, 256, 256), Vector2(780, 490), Vector2(1.0, 1.0))
			var octa := _make_opus_frame_sprite(Rect2(0, 0, 256, 256), Vector2(1140, 490), Vector2(1.0, 1.0), Color(1.0, 0.62, 0.88, 1.0))
			_procedural_layer.add_child(opus)
			_procedural_layer.add_child(octa)
			_bob_control(opus, 6.0, 2.0)
			_bob_control(octa, 6.0, 2.3)

		"explosion":
			_art_texture_rect.texture = LAB_BG_TEX
			_art_texture_rect.modulate = Color(1.1, 0.42, 0.32, 0.68)
			_start_ken_burns(_art_texture_rect)
			# Opus terbaring/tertimbun di bawah puing reruntuhan lab
			var opus := _make_opus_frame_sprite(Rect2(1024, 4096, 256, 256), Vector2(960, 565), Vector2(1.25, 1.25))
			_procedural_layer.add_child(opus)
			_add_rubble_sprite(RUBBLE_1_TEX, Vector2(880, 540), Vector2(1.2, 1.2), -14.0)
			_add_rubble_sprite(RUBBLE_2_TEX, Vector2(1040, 505), Vector2(1.15, 1.15), 18.0)
			_add_rubble_sprite(RUBBLE_3_TEX, Vector2(960, 610), Vector2(1.05, 1.05), 8.0)

		"octa_taken":
			_art_texture_rect.texture = LAB_BG_TEX
			_art_texture_rect.modulate = Color(0.32, 0.22, 0.48, 0.52)
			_start_ken_burns(_art_texture_rect)
			# Lorong gelap menuju fasilitas bawah tanah + siluet penjahat membawa Octa
			var vignette := ColorRect.new()
			vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
			vignette.color = Color(0.02, 0.01, 0.06, 0.55)
			_procedural_layer.add_child(vignette)
			var villain_cloak := Polygon2D.new()
			villain_cloak.polygon = PackedVector2Array([Vector2(900, 250), Vector2(1020, 250), Vector2(1090, 660), Vector2(830, 660)])
			villain_cloak.color = Color(0.07, 0.05, 0.12, 0.96)
			_procedural_layer.add_child(villain_cloak)
			# Visor merah menyala sosok misterius ([REDACTED])
			var visor := ColorRect.new()
			visor.position = Vector2(930, 290)
			visor.size = Vector2(60, 14)
			visor.color = Color(1.0, 0.25, 0.36, 0.95)
			_procedural_layer.add_child(visor)
			var octa := _make_opus_frame_sprite(Rect2(0, 3072, 256, 256), Vector2(1060, 490), Vector2(0.95, 0.95), Color(1.0, 0.62, 0.88, 0.92))
			_procedural_layer.add_child(octa)
			_add_iron_cage_overlay(Vector2(950, 385), Vector2(220, 210))


func _make_opus_frame_sprite(region: Rect2, pos: Vector2, scl: Vector2, tint: Color = Color.WHITE) -> TextureRect:
	var atlas := AtlasTexture.new()
	atlas.atlas = OPUS_SHEET
	atlas.region = region
	var tr := TextureRect.new()
	tr.texture = atlas
	tr.size = Vector2(256, 256)
	tr.pivot_offset = Vector2(128, 128)
	tr.position = pos - Vector2(128, 128)
	tr.scale = scl
	tr.modulate = tint
	return tr


func _add_rubble_sprite(tex: Texture2D, pos: Vector2, scl: Vector2, rot_deg: float) -> void:
	var tr := TextureRect.new()
	tr.texture = tex
	tr.size = tex.get_size()
	tr.pivot_offset = tr.size * 0.5
	tr.position = pos - tr.size * 0.5
	tr.scale = scl
	tr.rotation_degrees = rot_deg
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_procedural_layer.add_child(tr)


func _add_iron_cage_overlay(pos: Vector2, sz: Vector2) -> void:
	var frame := Panel.new()
	frame.position = pos
	frame.size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.12, 0.22)
	sb.border_color = Color(0.56, 0.64, 0.72, 0.95)
	sb.set_border_width_all(6)
	frame.add_theme_stylebox_override("panel", sb)
	_procedural_layer.add_child(frame)
	# Jeruji besi vertikal & horizontal
	var cols := 6
	for i in range(1, cols):
		var bar := ColorRect.new()
		bar.position = Vector2(sz.x * float(i) / float(cols) - 3.0, 0.0)
		bar.size = Vector2(6.0, sz.y)
		bar.color = Color(0.45, 0.52, 0.60, 0.88)
		frame.add_child(bar)
	for j in range(1, 4):
		var hbar := ColorRect.new()
		hbar.position = Vector2(0.0, sz.y * float(j) / 4.0 - 2.0)
		hbar.size = Vector2(sz.x, 4.0)
		hbar.color = Color(0.45, 0.52, 0.60, 0.72)
		frame.add_child(hbar)


func _add_lab_tube(pos: Vector2, sz: Vector2, tint: Color) -> void:
	var tube := Panel.new()
	tube.position = pos
	tube.size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = tint
	sb.border_color = Color(0.65, 0.96, 1.0, 0.85)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(18)
	tube.add_theme_stylebox_override("panel", sb)
	_procedural_layer.add_child(tube)


func _bob_control(ctrl: Control, amp: float, dur: float) -> void:
	var base_y := ctrl.position.y
	var tw := ctrl.create_tween().set_loops()
	tw.tween_property(ctrl, "position:y", base_y - amp, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(ctrl, "position:y", base_y + amp, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _start_ken_burns(tr: TextureRect) -> void:
	tr.scale = Vector2(1.03, 1.03)
	_ken_burns_tween = create_tween()
	_ken_burns_tween.tween_property(tr, "scale", Vector2(1.11, 1.11), 8.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _trigger_explosion_fx() -> void:
	_shake_intensity = 22.0
	_shake_timer = 0.85
	if is_instance_valid(SfxManager):
		SfxManager.play("explosion", -4.0, 0.82, 0.92)
	_flash_rect.color = Color(1.0, 0.88, 0.62, 0.92)
	var tw := create_tween()
	tw.tween_property(_flash_rect, "color:a", 0.0, 0.75).set_ease(Tween.EASE_OUT)


func _play_timeskip_and_finish() -> void:
	if _in_timeskip:
		return
	_in_timeskip = true
	_transitioning = true

	var tw_out := create_tween()
	tw_out.tween_property(_fade_rect, "color:a", 1.0, 0.45)
	await tw_out.finished

	_timeskip_overlay.visible = true
	_timeskip_label.modulate.a = 0.0
	_timeskip_sub.modulate.a = 0.0

	var tw_in := create_tween()
	tw_in.tween_property(_fade_rect, "color:a", 0.0, 0.35)
	tw_in.tween_property(_timeskip_label, "modulate:a", 1.0, 0.55)
	tw_in.tween_property(_timeskip_sub, "modulate:a", 1.0, 0.50)
	tw_in.tween_interval(1.45)
	tw_in.tween_property(_fade_rect, "color:a", 1.0, 0.50)
	await tw_in.finished

	cutscene_finished.emit()
