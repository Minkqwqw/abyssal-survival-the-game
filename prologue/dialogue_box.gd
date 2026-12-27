extends CanvasLayer

signal dialogue_finished

# ============================================================
# DIALOGUE BOX — STEP 9B (FINN) & STEP 9C (SHELLY)
# ============================================================
# Menggunakan portrait 1:1 asli dari assets/sprites/npcs/portraits/
# dan portrait Opus langsung dari opus_player_spritesheet.png.
# ============================================================

const OPUS_SHEET: Texture2D = preload("res://player/opus_player_spritesheet.png")

const PORTRAIT_PATHS: Dictionary = {
	"finn_normal": "res://assets/sprites/npcs/portraits/finn_normal.png",
	"finn_relieved": "res://assets/sprites/npcs/portraits/finn_relieved.png",
	"finn_surprised": "res://assets/sprites/npcs/portraits/finn_surprised.png",
	"finn_cheerful": "res://assets/sprites/npcs/portraits/finn_cheerful.png",
	"shelly_normal": "res://assets/sprites/npcs/portraits/shelly_normal.png",
	"shelly_happy": "res://assets/sprites/npcs/portraits/shelly_happy.png",
	"shelly_determined": "res://assets/sprites/npcs/portraits/shelly_determined.png",
	"shelly_worried": "res://assets/sprites/npcs/portraits/shelly_worried.png",
}

const SPEAKER_COLORS: Dictionary = {
	"Opus": Color(0.55, 0.94, 1.0, 1.0),
	"Finn": Color(1.0, 0.72, 0.36, 1.0),
	"Shelly": Color(0.52, 0.96, 0.82, 1.0),
	"REKAMAN": Color(1.0, 0.78, 0.42, 1.0),
	"CATATAN": Color(0.76, 0.86, 1.0, 1.0),
	"LAB TRACKING TAG": Color(0.46, 1.0, 0.64, 1.0),
	"TERMINAL": Color(0.42, 0.96, 0.68, 1.0),
	"SISTEM": Color(0.45, 0.96, 0.62, 1.0),
	"Sistem": Color(0.45, 0.96, 0.62, 1.0),
	"???": Color(1.0, 0.38, 0.48, 1.0),
	"Gurita Raksasa (???)": Color(0.92, 0.34, 0.66, 1.0),
	"Octa": Color(0.84, 0.56, 1.0, 1.0),
}

var _lines: Array[Dictionary] = []
var _idx: int = 0
var _full_text: String = ""
var _shown_chars: float = 0.0
var _is_typing: bool = false
var _active: bool = false
var _opus_portrait: AtlasTexture = null
var _procedural_portraits: Dictionary = {}

var _panel: PanelContainer
var _portrait_frame: PanelContainer
var _portrait_rect: TextureRect
var _name_lbl: Label
var _text_lbl: Label
var _hint_lbl: Label


func _ready() -> void:
	layer = 45
	_opus_portrait = AtlasTexture.new()
	_opus_portrait.atlas = OPUS_SHEET
	_opus_portrait.region = Rect2(0, 0, 256, 256)
	_build_ui()
	visible = false


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -620.0
	_panel.offset_right = 620.0
	_panel.offset_top = -270.0
	_panel.offset_bottom = -34.0

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.06, 0.11, 0.95)
	sb.border_color = Color(0.38, 0.90, 1.0, 0.92)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 24
	sb.content_margin_right = 28
	sb.content_margin_top = 20
	sb.content_margin_bottom = 18
	_panel.add_theme_stylebox_override("panel", sb)
	root.add_child(_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 24)
	_panel.add_child(hbox)

	_portrait_frame = PanelContainer.new()
	_portrait_frame.custom_minimum_size = Vector2(182, 182)
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.06, 0.14, 0.22, 0.96)
	psb.border_color = Color(0.45, 0.94, 1.0, 0.95)
	psb.set_border_width_all(3)
	psb.set_corner_radius_all(12)
	psb.content_margin_left = 6
	psb.content_margin_right = 6
	psb.content_margin_top = 6
	psb.content_margin_bottom = 6
	_portrait_frame.add_theme_stylebox_override("panel", psb)
	hbox.add_child(_portrait_frame)

	_portrait_rect = TextureRect.new()
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_frame.add_child(_portrait_rect)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	hbox.add_child(vbox)

	_name_lbl = Label.new()
	_name_lbl.add_theme_font_size_override("font_size", 26)
	_name_lbl.add_theme_color_override("font_outline_color", Color(0.01, 0.03, 0.06, 1.0))
	_name_lbl.add_theme_constant_override("outline_size", 5)
	vbox.add_child(_name_lbl)

	_text_lbl = Label.new()
	_text_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_lbl.add_theme_font_size_override("font_size", 22)
	_text_lbl.add_theme_color_override("font_color", Color(0.93, 0.98, 1.0, 1.0))
	vbox.add_child(_text_lbl)

	_hint_lbl = Label.new()
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_lbl.text = "[SPACE / E / KLIK] Lanjut  ▶"
	_hint_lbl.add_theme_font_size_override("font_size", 16)
	_hint_lbl.add_theme_color_override("font_color", Color(0.68, 0.88, 0.96, 0.90))
	vbox.add_child(_hint_lbl)


func start_dialogue(lines: Array[Dictionary]) -> void:
	if lines.is_empty():
		dialogue_finished.emit()
		return
	_lines = lines
	_idx = 0
	_active = true
	visible = true
	_show_line(0)


func _show_line(index: int) -> void:
	_idx = index
	var line: Dictionary = _lines[_idx]
	var speaker := String(line.get("speaker", "Opus"))
	var portrait_key := String(line.get("portrait", "opus"))
	var accent: Color = SPEAKER_COLORS.get(speaker, Color(0.55, 0.94, 1.0, 1.0))

	_name_lbl.text = speaker
	_name_lbl.add_theme_color_override("font_color", accent)

	var psb := _portrait_frame.get_theme_stylebox("panel") as StyleBoxFlat
	if psb:
		psb.border_color = accent
	var bsb := _panel.get_theme_stylebox("panel") as StyleBoxFlat
	if bsb:
		bsb.border_color = accent

	if portrait_key == "opus":
		_portrait_rect.texture = _opus_portrait
	elif PORTRAIT_PATHS.has(portrait_key) and ResourceLoader.exists(String(PORTRAIT_PATHS[portrait_key])):
		_portrait_rect.texture = load(String(PORTRAIT_PATHS[portrait_key])) as Texture2D
	elif portrait_key in ["mystery", "system", "record", "note", "tag", "octa", "boss_unknown"]:
		_portrait_rect.texture = _get_procedural_portrait(portrait_key, accent)
	else:
		_portrait_rect.texture = _opus_portrait

	_full_text = String(line.get("text", ""))
	_shown_chars = 0.0
	_text_lbl.text = ""
	_is_typing = true
	_hint_lbl.text = "[SPACE / E / KLIK] Selesai  ▶" if _idx == _lines.size() - 1 else "[SPACE / E / KLIK] Lanjut (%d/%d)  ▶" % [_idx + 1, _lines.size()]


func _get_procedural_portrait(key: String, accent: Color) -> Texture2D:
	if _procedural_portraits.has(key):
		return _procedural_portraits[key] as Texture2D
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.05, 0.09, 0.14, 1.0))
	var center := Vector2(32.0, 32.0)
	for y in range(64):
		for x in range(64):
			var dist := Vector2(x, y).distance_to(center)
			if key == "mystery":
				if dist <= 18.0 and dist >= 13.0:
					img.set_pixel(x, y, accent)
				elif dist <= 7.0:
					img.set_pixel(x, y, Color(1.0, 0.25, 0.32, 1.0))
			elif key == "system" or key == "tag":
				if (y >= 16 and y <= 48 and x >= 12 and x <= 52) and (y % 8 < 2 or x == 12 or x == 52 or y == 16 or y == 48):
					img.set_pixel(x, y, accent)
			elif key == "record":
				# Audio waveform + cassette frame
				var in_frame := (y >= 14 and y <= 50 and x >= 10 and x <= 54)
				var is_border := in_frame and (x == 10 or x == 54 or y == 14 or y == 50)
				var wave_h := int(absf(sin(float(x) * 0.42)) * 12.0) + 3
				var is_wave := (x >= 16 and x <= 48 and (x % 4 < 2) and absi(y - 32) <= wave_h)
				if is_border or is_wave:
					img.set_pixel(x, y, accent)
			elif key == "note":
				var in_doc := (y >= 12 and y <= 52 and x >= 16 and x <= 48)
				var is_edge := in_doc and (x == 16 or x == 48 or y == 12 or y == 52)
				var is_line := (x >= 22 and x <= 42 and y >= 20 and y <= 44 and (y % 6 == 0))
				if is_edge or is_line:
					img.set_pixel(x, y, accent)
			elif key == "boss_unknown":
				if dist <= 17.0:
					img.set_pixel(x, y, accent.darkened(0.32))
				elif y > 36 and y < 56 and (absi(x - 20) <= 2 or absi(x - 32) <= 2 or absi(x - 44) <= 2):
					img.set_pixel(x, y, accent.darkened(0.45))
				if (absi(x - 26) <= 1 or absi(x - 38) <= 1) and absi(y - 30) <= 1:
					img.set_pixel(x, y, Color(1.0, 0.35, 0.62, 1.0))
			elif key == "octa":
				var soft_col := Color(0.95, 0.66, 0.94, 1.0)
				if dist <= 15.0:
					img.set_pixel(x, y, soft_col)
				elif y > 36 and y < 54 and (absi(x - 23) <= 2 or absi(x - 32) <= 2 or absi(x - 41) <= 2):
					img.set_pixel(x, y, soft_col.darkened(0.15))
				if (absi(x - 27) <= 1 or absi(x - 37) <= 1) and absi(y - 31) <= 1:
					img.set_pixel(x, y, Color(0.16, 0.08, 0.24, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_procedural_portraits[key] = tex
	return tex


func _process(delta: float) -> void:
	if not _active or not _is_typing:
		return
	_shown_chars += delta * 56.0
	var count := mini(_full_text.length(), int(_shown_chars))
	_text_lbl.text = _full_text.substr(0, count)
	if count >= _full_text.length():
		_is_typing = false


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	var is_left_click: bool = (event is InputEventMouseButton) and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	var advance: bool = (
		event.is_action_pressed("dash")
		or event.is_action_pressed("interact")
		or event.is_action_pressed("ui_accept")
		or is_left_click
	)
	if not advance:
		return
	get_viewport().set_input_as_handled()

	if _is_typing:
		_is_typing = false
		_text_lbl.text = _full_text
		return

	if is_instance_valid(SfxManager):
		SfxManager.play("ui_click", -14.0, 0.96, 1.05)

	if _idx + 1 < _lines.size():
		_show_line(_idx + 1)
	else:
		_active = false
		visible = false
		dialogue_finished.emit()
