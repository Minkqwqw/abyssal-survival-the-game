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
const OPUS_NPC_PATH: String = "res://assets/sprites/npcs/opus_npc.png"
const OCTA_NPC_PATH: String = "res://assets/sprites/npcs/octa_npc.png"
const NEREUS_NPC_PATH: String = "res://assets/sprites/npcs/nereus_npc.png"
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

	# In-engine storyboard composition memakai aset karakter asli & koordinat responsif viewport
	var mode := String(data.get("mode", "reef_intro"))
	var vp := get_viewport_rect().size
	if vp.x < 100.0 or vp.y < 100.0:
		vp = Vector2(1280.0, 720.0)
	var cx := vp.x * 0.5
	var cy := (vp.y - 255.0) * 0.5 + 48.0
	var unit := clampf(vp.y / 720.0, 0.72, 1.35)

	_art_texture_rect.pivot_offset = vp * 0.5
	_art_texture_rect.visible = true
	_art_texture_rect.scale = Vector2.ONE
	_art_texture_rect.position = Vector2.ZERO

	match mode:
		"reef_intro":
			_art_texture_rect.texture = REEF_BG_TEX
			_art_texture_rect.modulate = Color(0.65, 1.08, 1.18, 0.58)
			_start_ken_burns(_art_texture_rect)
			# Cahaya matahari laut dangkal (god rays) bergoyang lembut
			for i in range(4):
				var ray := Polygon2D.new()
				var bx := vp.x * (0.16 + float(i) * 0.22)
				ray.polygon = PackedVector2Array([
					Vector2(bx, 0),
					Vector2(bx + 110.0 * unit, 0),
					Vector2(bx - 80.0 * unit, vp.y * 0.85),
					Vector2(bx - 200.0 * unit, vp.y * 0.85),
				])
				ray.color = Color(0.62, 0.98, 1.0, 0.085)
				_procedural_layer.add_child(ray)
				var rtw := ray.create_tween().set_loops()
				rtw.tween_property(ray, "position:x", 18.0, 2.8 + float(i) * 0.35).set_trans(Tween.TRANS_SINE)
				rtw.tween_property(ray, "position:x", -18.0, 2.8 + float(i) * 0.35).set_trans(Tween.TRANS_SINE)
			# Opus & Octa (sprite asli!) berenang bahagia bersama
			var opus := _make_char_sprite(OPUS_NPC_PATH, Vector2(cx - 125.0 * unit, cy + 10.0 * unit), 195.0 * unit)
			var octa := _make_char_sprite(OCTA_NPC_PATH, Vector2(cx + 125.0 * unit, cy - 4.0 * unit), 178.0 * unit)
			octa.flip_h = true
			_procedural_layer.add_child(opus)
			_procedural_layer.add_child(octa)
			_bob_control(opus, 10.0 * unit, 1.55)
			_bob_control(octa, 12.0 * unit, 1.85)
			_sway_control(opus, 4.0, 2.1)
			_sway_control(octa, -5.0, 1.9)

		"kidnap":
			_art_texture_rect.texture = REEF_BG_TEX
			_art_texture_rect.modulate = Color(0.22, 0.32, 0.46, 0.46)
			_start_ken_burns(_art_texture_rect)
			# Siluet kapal selam gelap turun dari atas
			var sub_w := 680.0 * unit
			var sub_h := 96.0 * unit
			var sub_body := ColorRect.new()
			sub_body.position = Vector2(cx - sub_w * 0.5, 42.0 * unit)
			sub_body.size = Vector2(sub_w, sub_h)
			sub_body.color = Color(0.05, 0.08, 0.13, 0.96)
			_procedural_layer.add_child(sub_body)
			var sub_tw := sub_body.create_tween()
			sub_tw.tween_property(sub_body, "position:y", 86.0 * unit, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			# Lampu sorot kuning dari kapal selam berdenyut
			var beam := Polygon2D.new()
			beam.polygon = PackedVector2Array([
				Vector2(cx - 75.0 * unit, 165.0 * unit),
				Vector2(cx + 75.0 * unit, 165.0 * unit),
				Vector2(cx + 300.0 * unit, vp.y * 0.82),
				Vector2(cx - 300.0 * unit, vp.y * 0.82),
			])
			beam.color = Color(1.0, 0.86, 0.42, 0.15)
			_procedural_layer.add_child(beam)
			var btw := beam.create_tween().set_loops()
			btw.tween_property(beam, "color:a", 0.22, 1.1)
			btw.tween_property(beam, "color:a", 0.10, 1.1)
			# Opus & Octa terperangkap dalam kerangkeng besi yang turun dari atas
			var opus := _make_char_sprite(OPUS_NPC_PATH, Vector2(cx - 78.0 * unit, cy + 28.0 * unit), 165.0 * unit)
			var octa := _make_char_sprite(OCTA_NPC_PATH, Vector2(cx + 78.0 * unit, cy + 32.0 * unit), 152.0 * unit)
			_procedural_layer.add_child(opus)
			_procedural_layer.add_child(octa)
			_tremble_control(opus, 3.0)
			_tremble_control(octa, 3.5)
			var cage_sz := Vector2(360.0 * unit, 235.0 * unit)
			var cage_target := Vector2(cx - cage_sz.x * 0.5, cy - cage_sz.y * 0.44)
			var cage := _add_iron_cage_overlay(Vector2(cage_target.x, -cage_sz.y), cage_sz)
			var ctw := cage.create_tween()
			ctw.tween_property(cage, "position:y", cage_target.y, 0.65).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

		"research_lab":
			_art_texture_rect.texture = LAB_BG_TEX
			_art_texture_rect.modulate = Color(0.65, 0.85, 0.88, 0.72)
			_start_ken_burns(_art_texture_rect)
			# Dua tabung eksperimen kaca bercahaya cyan & ungu
			var tube_sz := Vector2(180.0 * unit, 290.0 * unit)
			_add_lab_tube(Vector2(cx - 210.0 * unit, cy - tube_sz.y * 0.5), tube_sz, Color(0.28, 0.90, 1.0, 0.22))
			_add_lab_tube(Vector2(cx + 30.0 * unit, cy - tube_sz.y * 0.5), tube_sz, Color(0.92, 0.40, 0.82, 0.22))
			var opus := _make_char_sprite(OPUS_NPC_PATH, Vector2(cx - 120.0 * unit, cy + 8.0 * unit), 164.0 * unit)
			var octa := _make_char_sprite(OCTA_NPC_PATH, Vector2(cx + 120.0 * unit, cy + 8.0 * unit), 152.0 * unit)
			_procedural_layer.add_child(opus)
			_procedural_layer.add_child(octa)
			_bob_control(opus, 7.0 * unit, 1.9)
			_bob_control(octa, 7.0 * unit, 2.2)
			# Denyut lampu alarm merah lab
			var alarm_tint := ColorRect.new()
			alarm_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
			alarm_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
			alarm_tint.color = Color(0.95, 0.16, 0.22, 0.0)
			_procedural_layer.add_child(alarm_tint)
			var atw := alarm_tint.create_tween().set_loops()
			atw.tween_property(alarm_tint, "color:a", 0.12, 0.9)
			atw.tween_property(alarm_tint, "color:a", 0.0, 0.9)

		"explosion":
			_art_texture_rect.texture = LAB_BG_TEX
			_art_texture_rect.modulate = Color(1.12, 0.42, 0.30, 0.70)
			_start_ken_burns(_art_texture_rect)
			# Opus terjatuh miring tertimbun puing reruntuhan lab yang jatuh dari atas
			var opus := _make_char_sprite(OPUS_NPC_PATH, Vector2(cx, cy + 36.0 * unit), 182.0 * unit)
			opus.rotation_degrees = -22.0
			opus.modulate = Color(0.84, 0.82, 0.92, 1.0)
			_procedural_layer.add_child(opus)
			var r1 := _add_rubble_sprite(RUBBLE_1_TEX, Vector2(cx - 66.0 * unit, cy + 28.0 * unit), Vector2(0.92 * unit, 0.92 * unit), -14.0)
			var r2 := _add_rubble_sprite(RUBBLE_2_TEX, Vector2(cx + 68.0 * unit, cy + 8.0 * unit), Vector2(0.88 * unit, 0.88 * unit), 18.0)
			var r3 := _add_rubble_sprite(RUBBLE_3_TEX, Vector2(cx + 4.0 * unit, cy + 68.0 * unit), Vector2(0.84 * unit, 0.84 * unit), 8.0)
			for r_idx in range(3):
				var rb: TextureRect = [r1, r2, r3][r_idx]
				var end_y := rb.position.y
				rb.position.y = end_y - 240.0 * unit
				var rtw := rb.create_tween()
				rtw.tween_property(rb, "position:y", end_y, 0.42 + float(r_idx) * 0.1).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

		"octa_taken":
			_art_texture_rect.texture = LAB_BG_TEX
			_art_texture_rect.modulate = Color(0.32, 0.22, 0.48, 0.54)
			_start_ken_burns(_art_texture_rect)
			var vignette := ColorRect.new()
			vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
			vignette.color = Color(0.02, 0.01, 0.06, 0.52)
			_procedural_layer.add_child(vignette)
			# Siluet gelap misterius (identitas pelaku belum diungkap!) membawa Octa pergi ke kedalaman
			var group := Control.new()
			group.set_anchors_preset(Control.PRESET_FULL_RECT)
			group.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_procedural_layer.add_child(group)

			var mystery_shadow := _make_char_sprite(NEREUS_NPC_PATH, Vector2(cx - 72.0 * unit, cy + 10.0 * unit), 215.0 * unit, Color(0.02, 0.02, 0.04, 0.96))
			var octa := _make_char_sprite(OCTA_NPC_PATH, Vector2(cx + 96.0 * unit, cy + 22.0 * unit), 148.0 * unit, Color(0.92, 0.86, 1.0, 0.94))
			group.add_child(mystery_shadow)
			group.add_child(octa)
			_bob_control(mystery_shadow, 6.0 * unit, 1.8)
			_tremble_control(octa, 2.5)
			var cage := _add_iron_cage_overlay(Vector2(cx + 12.0 * unit, cy - 68.0 * unit), Vector2(170.0 * unit, 178.0 * unit), group)
			cage.modulate = Color(0.88, 0.82, 1.0, 0.92)
			# Perlahan bergerak menjauh ke kedalaman
			var drift := group.create_tween().set_parallel(true)
			drift.tween_property(group, "position:x", 48.0 * unit, 5.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			drift.tween_property(group, "modulate:a", 0.80, 5.5)


func _make_char_sprite(tex_path: String, center_pos: Vector2, target_height: float, tint: Color = Color.WHITE) -> TextureRect:
	var tex_rect := TextureRect.new()
	var tex: Texture2D = null
	if not tex_path.is_empty() and ResourceLoader.exists(tex_path):
		tex = load(tex_path) as Texture2D
	if tex == null:
		var atlas := AtlasTexture.new()
		atlas.atlas = OPUS_SHEET
		atlas.region = Rect2(0, 0, 256, 256)
		tex = atlas
	var aspect := float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
	var sz := Vector2(target_height * aspect, target_height)
	tex_rect.texture = tex
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_rect.size = sz
	tex_rect.pivot_offset = sz * 0.5
	tex_rect.position = center_pos - sz * 0.5
	tex_rect.modulate = tint
	return tex_rect


func _add_rubble_sprite(tex: Texture2D, pos: Vector2, scl: Vector2, rot_deg: float) -> TextureRect:
	var tex_rect := TextureRect.new()
	tex_rect.texture = tex
	tex_rect.size = tex.get_size()
	tex_rect.pivot_offset = tex_rect.size * 0.5
	tex_rect.position = pos - tex_rect.size * 0.5
	tex_rect.scale = scl
	tex_rect.rotation_degrees = rot_deg
	tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_procedural_layer.add_child(tex_rect)
	return tex_rect


func _add_iron_cage_overlay(pos: Vector2, sz: Vector2, parent_node: Control = null) -> Panel:
	var frame := Panel.new()
	frame.position = pos
	frame.size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.12, 0.22)
	sb.border_color = Color(0.56, 0.64, 0.72, 0.95)
	sb.set_border_width_all(6)
	frame.add_theme_stylebox_override("panel", sb)
	var target_parent: Control = parent_node if parent_node else _procedural_layer
	target_parent.add_child(frame)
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
	return frame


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


func _sway_control(ctrl: Control, deg: float, dur: float) -> void:
	var tw := ctrl.create_tween().set_loops()
	tw.tween_property(ctrl, "rotation_degrees", deg, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(ctrl, "rotation_degrees", -deg, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _tremble_control(ctrl: Control, amp: float) -> void:
	var base_x := ctrl.position.x
	var tw := ctrl.create_tween().set_loops()
	tw.tween_property(ctrl, "position:x", base_x - amp, 0.07)
	tw.tween_property(ctrl, "position:x", base_x + amp, 0.07)


func _start_ken_burns(tex_rect: TextureRect) -> void:
	tex_rect.scale = Vector2(1.03, 1.03)
	_ken_burns_tween = create_tween()
	_ken_burns_tween.tween_property(tex_rect, "scale", Vector2(1.11, 1.11), 8.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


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
