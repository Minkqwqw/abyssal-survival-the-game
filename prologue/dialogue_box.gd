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
	"opus": "res://assets/sprites/npcs/portraits/opus_normal.png",
	"opus_normal": "res://assets/sprites/npcs/portraits/opus_normal.png",
	"opus_angry": "res://assets/sprites/npcs/portraits/opus_angry.png",
	"opus_happy": "res://assets/sprites/npcs/portraits/opus_happy.png",
	"opus_hurt": "res://assets/sprites/npcs/portraits/opus_hurt.png",
	"octa": "res://assets/sprites/npcs/portraits/octa_worried.png",
	"octa_worried": "res://assets/sprites/npcs/portraits/octa_worried.png",
	"octa_tearful": "res://assets/sprites/npcs/portraits/octa_tearful.png",
	"octa_happy": "res://assets/sprites/npcs/portraits/octa_happy.png",
	"octa_determined": "res://assets/sprites/npcs/portraits/octa_determined.png",
	"octa_monster": "res://assets/sprites/npcs/portraits/octa_monster.png",
	"boss_unknown": "res://assets/sprites/npcs/portraits/octa_monster.png",
	"finn_normal": "res://assets/sprites/npcs/portraits/finn_normal.png",
	"finn_relieved": "res://assets/sprites/npcs/portraits/finn_relieved.png",
	"finn_surprised": "res://assets/sprites/npcs/portraits/finn_surprised.png",
	"finn_cheerful": "res://assets/sprites/npcs/portraits/finn_cheerful.png",
	"shelly_normal": "res://assets/sprites/npcs/portraits/shelly_normal.png",
	"shelly_happy": "res://assets/sprites/npcs/portraits/shelly_happy.png",
	"shelly_determined": "res://assets/sprites/npcs/portraits/shelly_determined.png",
	"shelly_worried": "res://assets/sprites/npcs/portraits/shelly_worried.png",
	"nereus_neutral": "res://assets/sprites/npcs/portraits/nereus_neutral.png",
	"nereus_suspicious": "res://assets/sprites/npcs/portraits/nereus_suspicious.png",
	"nereus_angry": "res://assets/sprites/npcs/portraits/nereus_angry.png",
	"nereus_thinking": "res://assets/sprites/npcs/portraits/nereus_thinking.png",
	"nereus_surprised": "res://assets/sprites/npcs/portraits/nereus_surprised.png",
	"elena_neutral": "res://assets/sprites/npcs/portraits/elena_neutral.png",
	"elena_weak": "res://assets/sprites/npcs/portraits/elena_weak.png",
	"elena_happy": "res://assets/sprites/npcs/portraits/elena_happy.png",
	"elena_curious": "res://assets/sprites/npcs/portraits/elena_curious.png",
	"elena_scared": "res://assets/sprites/npcs/portraits/elena_scared.png",
}

const SPEAKER_PITCHES: Dictionary = {
	"Opus": 1.04,
	"Octa": 1.32,
	"Finn": 1.28,
	"Shelly": 0.86,
	"Dr. Nereus": 0.72,
	"Elena": 1.38,
	"???": 0.74,
	"Gurita Raksasa (???)": 0.65,
	"TERMINAL": 1.15,
	"SISTEM": 1.12,
	"Sistem": 1.12,
	"EMERGENCY WARNING": 0.92,
	"REKAMAN": 0.95,
	"CATATAN": 1.0,
	"LAB TRACKING TAG": 1.15,
}

const SPEAKER_COLORS: Dictionary = {
	"Opus": Color(0.55, 0.94, 1.0, 1.0),
	"Finn": Color(1.0, 0.72, 0.36, 1.0),
	"Shelly": Color(0.52, 0.96, 0.82, 1.0),
	"Dr. Nereus": Color(0.96, 0.36, 0.44, 1.0),
	"Elena": Color(1.0, 0.66, 0.78, 1.0),
	"REKAMAN": Color(1.0, 0.78, 0.42, 1.0),
	"CATATAN": Color(0.76, 0.86, 1.0, 1.0),
	"LAB TRACKING TAG": Color(0.46, 1.0, 0.64, 1.0),
	"TERMINAL": Color(0.42, 0.96, 0.68, 1.0),
	"SISTEM": Color(0.45, 0.96, 0.62, 1.0),
	"Sistem": Color(0.45, 0.96, 0.62, 1.0),
	"EMERGENCY WARNING": Color(1.0, 0.28, 0.30, 1.0),
	"NARASI": Color(0.78, 0.88, 0.98, 1.0),
	"???": Color(1.0, 0.38, 0.48, 1.0),
	"Gurita Raksasa (???)": Color(0.92, 0.34, 0.66, 1.0),
	"Octa": Color(0.84, 0.56, 1.0, 1.0),
}

var _lines: Array[Dictionary] = []
var _idx: int = 0
var _full_text: String = ""
var _shown_chars: float = 0.0
var _last_blip_char: int = 0
var _current_speaker: String = "Opus"
var _is_typing: bool = false
var _waiting_choice: bool = false
var _pending_choices: Array = []
var _active: bool = false
var _opus_portrait: AtlasTexture = null
var _procedural_portraits: Dictionary = {}
var _panel_shake_time: float = 0.0
var _panel_shake_strength: float = 0.0

var _flash_rect: ColorRect
var _debris_overlay: Control
var _choices_box: VBoxContainer
var _panel: PanelContainer
var _portrait_frame: PanelContainer
var _portrait_rect: TextureRect
var _name_lbl: Label
var _text_lbl: Label
var _hint_lbl: Label


func _ready() -> void:
	if layer == 1:
		layer = 45
	_opus_portrait = AtlasTexture.new()
	_opus_portrait.atlas = OPUS_SHEET
	_opus_portrait.region = Rect2(0, 0, 256, 256)
	_build_ui()
	visible = false


class DialogueDebrisFX extends Control:
	const RUBBLE_PATHS: Array[String] = [
		"res://assets/sprites/props/lab_rubble_1.png",
		"res://assets/sprites/props/lab_rubble_2.png",
		"res://assets/sprites/props/lab_rubble_3.png",
	]
	var _rubble_texs: Array[Texture2D] = []
	var _pieces: Array[Dictionary] = []

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for p in RUBBLE_PATHS:
			if ResourceLoader.exists(p):
				var t := load(p) as Texture2D
				if t:
					_rubble_texs.append(t)

	func spawn_burst(count: int = 12) -> void:
		var vp := get_viewport_rect().size
		if vp.x < 100.0:
			vp = Vector2(1280.0, 720.0)
		var chunk_count := mini(count, 14)
		for i in range(chunk_count):
			var tex: Texture2D = _rubble_texs[i % _rubble_texs.size()] if not _rubble_texs.is_empty() else null
			_pieces.append({
				"pos": Vector2(randf_range(60.0, vp.x - 60.0), randf_range(-240.0, -30.0)),
				"vx": randf_range(-75.0, 75.0),
				"vy": randf_range(360.0, 680.0),
				"scale": randf_range(0.32, 0.72),
				"rot": randf_range(0.0, TAU),
				"vrot": randf_range(-5.5, 5.5),
				"tex": tex,
			})
		set_process(true)

	func _process(delta: float) -> void:
		var vp_h := get_viewport_rect().size.y + 120.0
		for i in range(_pieces.size() - 1, -1, -1):
			var p: Dictionary = _pieces[i]
			var pos: Vector2 = p["pos"]
			pos.x += float(p["vx"]) * delta
			pos.y += float(p["vy"]) * delta
			p["vy"] = float(p["vy"]) + 980.0 * delta
			p["rot"] = float(p["rot"]) + float(p["vrot"]) * delta
			if pos.y > vp_h:
				_pieces.remove_at(i)
			else:
				p["pos"] = pos
		if _pieces.is_empty():
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		for p in _pieces:
			var pos: Vector2 = p["pos"]
			var scl: float = float(p["scale"])
			var tex: Texture2D = p["tex"]
			draw_set_transform(pos, float(p["rot"]), Vector2(scl, scl))
			if tex:
				var sz := tex.get_size()
				draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, Color(0.82, 0.86, 0.92, 0.94))
			else:
				draw_rect(Rect2(-14.0, -10.0, 28.0, 20.0), Color(0.28, 0.34, 0.40, 0.92), true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(1.0, 0.2, 0.2, 0.0)
	root.add_child(_flash_rect)

	_debris_overlay = DialogueDebrisFX.new()
	root.add_child(_debris_overlay)

	_choices_box = VBoxContainer.new()
	_choices_box.anchor_left = 0.5
	_choices_box.anchor_right = 0.5
	_choices_box.anchor_top = 1.0
	_choices_box.anchor_bottom = 1.0
	_choices_box.offset_left = -360.0
	_choices_box.offset_right = 360.0
	_choices_box.offset_top = -415.0
	_choices_box.offset_bottom = -286.0
	_choices_box.alignment = BoxContainer.ALIGNMENT_END
	_choices_box.add_theme_constant_override("separation", 10)
	_choices_box.visible = false
	root.add_child(_choices_box)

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
	var psb := StyleBoxEmpty.new()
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

	_current_speaker = speaker
	_waiting_choice = false
	_pending_choices = []
	if _choices_box:
		_choices_box.visible = false
		for child in _choices_box.get_children():
			child.queue_free()

	_name_lbl.text = speaker
	_name_lbl.add_theme_color_override("font_color", accent)

	var bsb := _panel.get_theme_stylebox("panel") as StyleBoxFlat
	if bsb:
		bsb.border_color = accent

	if portrait_key == "narration":
		_portrait_frame.visible = false
	else:
		_portrait_frame.visible = true
		if PORTRAIT_PATHS.has(portrait_key) and ResourceLoader.exists(String(PORTRAIT_PATHS[portrait_key])):
			_portrait_rect.texture = load(String(PORTRAIT_PATHS[portrait_key])) as Texture2D
		elif portrait_key == "opus":
			_portrait_rect.texture = _opus_portrait
		elif portrait_key in ["mystery", "system", "record", "note", "tag", "octa", "boss_unknown"]:
			_portrait_rect.texture = _get_procedural_portrait(portrait_key, accent)
		else:
			_portrait_rect.texture = _opus_portrait

	_apply_line_fx(line)

	var raw_choices: Variant = line.get("choices", [])
	if raw_choices is Array and not (raw_choices as Array).is_empty():
		_pending_choices = (raw_choices as Array).duplicate(true)

	_full_text = String(line.get("text", ""))
	_shown_chars = 0.0
	_last_blip_char = 0
	_text_lbl.text = ""
	_is_typing = true
	_hint_lbl.text = "[SPACE / E / KLIK] Selesai  ▶" if (_idx == _lines.size() - 1 and _pending_choices.is_empty()) else "[SPACE / E / KLIK] Lanjut (%d/%d)  ▶" % [_idx + 1, _lines.size()]


func _apply_line_fx(line: Dictionary) -> void:
	var sfx_name := String(line.get("sfx", ""))
	if not sfx_name.is_empty() and is_instance_valid(SfxManager):
		SfxManager.play(sfx_name, -8.0, 0.96, 1.04)

	var shake_val: Variant = line.get("shake", false)
	var shake_num := 0.0
	if shake_val is bool and shake_val:
		shake_num = 8.0
		_trigger_shake(shake_num)
	elif shake_val is float or shake_val is int:
		shake_num = float(shake_val)
		if shake_num > 0.0:
			_trigger_shake(shake_num)

	if (sfx_name == "explosion" or shake_num >= 8.0) and _debris_overlay and _debris_overlay.has_method("spawn_burst"):
		_debris_overlay.call("spawn_burst", 28)

	var flash_kind := String(line.get("flash", ""))
	if not flash_kind.is_empty() and _flash_rect:
		if flash_kind == "red":
			_flash_rect.color = Color(0.95, 0.14, 0.18, 0.36)
		elif flash_kind == "white":
			_flash_rect.color = Color(0.94, 0.98, 1.0, 0.34)
		elif flash_kind == "cyan":
			_flash_rect.color = Color(0.28, 0.96, 0.92, 0.26)
		var tw := create_tween()
		tw.tween_property(_flash_rect, "color:a", 0.0, 0.55)


func _trigger_shake(strength: float) -> void:
	_panel_shake_time = 0.36
	_panel_shake_strength = clampf(strength, 3.0, 14.0)
	if is_instance_valid(GameState) and GameState.has_method("shake_camera"):
		GameState.shake_camera(strength, 0.38)


func _show_choices_ui() -> void:
	if _pending_choices.is_empty() or _choices_box == null:
		return
	_waiting_choice = true
	for child in _choices_box.get_children():
		child.queue_free()
	for i in range(_pending_choices.size()):
		var ch: Variant = _pending_choices[i]
		if not (ch is Dictionary):
			continue
		var lbl_text := String((ch as Dictionary).get("label", "Lanjut"))
		var btn := Button.new()
		btn.text = "[%d]  %s" % [i + 1, lbl_text]
		btn.custom_minimum_size = Vector2(0, 48)
		btn.add_theme_font_size_override("font_size", 20)
		btn.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(0.55, 0.98, 1.0, 1.0))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.04, 0.11, 0.18, 0.95)
		sb.border_color = Color(0.42, 0.92, 1.0, 0.88)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		sb.content_margin_left = 20
		sb.content_margin_right = 20
		var sb_hover := sb.duplicate() as StyleBoxFlat
		sb_hover.bg_color = Color(0.08, 0.22, 0.32, 0.98)
		sb_hover.border_color = Color(0.68, 1.0, 0.96, 1.0)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb_hover)
		btn.add_theme_stylebox_override("pressed", sb_hover)
		btn.add_theme_stylebox_override("focus", sb_hover)
		var choice_idx := i
		btn.pressed.connect(func(): _select_choice(choice_idx))
		_choices_box.add_child(btn)
	_choices_box.visible = true
	_hint_lbl.text = "Pilih jawaban [1 / 2 atau KLIK]"


func _select_choice(choice_idx: int) -> void:
	if not _waiting_choice or choice_idx < 0 or choice_idx >= _pending_choices.size():
		return
	var chosen: Dictionary = _pending_choices[choice_idx] as Dictionary
	_waiting_choice = false
	_pending_choices = []
	if _choices_box:
		_choices_box.visible = false
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_click", -12.0, 1.0, 1.08)

	var resp: Variant = chosen.get("response", null)
	if resp is Dictionary and not (resp as Dictionary).is_empty():
		_lines.insert(_idx + 1, (resp as Dictionary).duplicate(true))
	if _idx + 1 < _lines.size():
		_show_line(_idx + 1)
	else:
		_active = false
		visible = false
		dialogue_finished.emit()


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
	if _panel_shake_time > 0.0 and _panel:
		_panel_shake_time = maxf(0.0, _panel_shake_time - delta)
		if _panel_shake_time > 0.0:
			var decay := _panel_shake_time / 0.36
			var ox := randf_range(-_panel_shake_strength, _panel_shake_strength) * decay
			var oy := randf_range(-_panel_shake_strength, _panel_shake_strength) * decay * 0.6
			_panel.offset_left = -620.0 + ox
			_panel.offset_right = 620.0 + ox
			_panel.offset_top = -270.0 + oy
			_panel.offset_bottom = -34.0 + oy
		else:
			_panel.offset_left = -620.0
			_panel.offset_right = 620.0
			_panel.offset_top = -270.0
			_panel.offset_bottom = -34.0

	if not _active or not _is_typing:
		return
	_shown_chars += delta * 56.0
	var count := mini(_full_text.length(), int(_shown_chars))
	_text_lbl.text = _full_text.substr(0, count)

	if count - _last_blip_char >= 3 and count < _full_text.length():
		_last_blip_char = count
		var ch := _full_text.substr(count - 1, 1)
		if ch != " " and ch != "." and ch != "," and is_instance_valid(SfxManager):
			if SPEAKER_PITCHES.has(_current_speaker):
				var p: float = float(SPEAKER_PITCHES[_current_speaker])
				var sfx_id := "terminal_beep" if _current_speaker in ["TERMINAL", "SISTEM", "Sistem", "EMERGENCY WARNING"] else "ui_click"
				SfxManager.play(sfx_id, -24.0, p - 0.04, p + 0.04)

	if count >= _full_text.length():
		_is_typing = false
		if not _pending_choices.is_empty():
			_show_choices_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if _waiting_choice:
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var kc := (event as InputEventKey).keycode
			if kc == KEY_1:
				get_viewport().set_input_as_handled()
				_select_choice(0)
			elif kc == KEY_2 and _pending_choices.size() >= 2:
				get_viewport().set_input_as_handled()
				_select_choice(1)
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
		if not _pending_choices.is_empty():
			_show_choices_ui()
		return

	if is_instance_valid(SfxManager):
		SfxManager.play("ui_click", -14.0, 0.96, 1.05)

	if _idx + 1 < _lines.size():
		_show_line(_idx + 1)
	else:
		_active = false
		visible = false
		dialogue_finished.emit()
