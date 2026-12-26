extends CanvasLayer

signal modal_closed

# ============================================================
# TUTORIAL MODAL 2-PAGE (STEP 8A: SHOOT & STEP 8B: DASH)
# ============================================================
# Menggunakan Live Animated Demo berbasis sprite existing (Opus, Pistol,
# Kepiting, Peluru, Dash Afterimage) — 0 file video tambahan & 100% native
# Godot 4.7. Jika suatu saat file video .ogv (Ogg Theora) disediakan pada
# `shoot_video_path` / `dash_video_path`, sistem otomatis memutar via
# VideoStreamPlayer.
# ============================================================

@export var shoot_video_path: String = ""
@export var dash_video_path: String = ""

const OPUS_SHEET: Texture2D = preload("res://player/opus_player_spritesheet.png")
const PISTOL_SHEET: Texture2D = preload("res://player/weapons/sprites/pistol_nautilus_sheet.png")
const CRAB_SHEET: Texture2D = preload("res://enemies/crab/crab_spritesheet_full.png")
const TEX_ARROW_LEFT: Texture2D = preload("res://ui/main_menu/assets/arrow_left.png")
const TEX_ARROW_RIGHT: Texture2D = preload("res://ui/main_menu/assets/arrow_right.png")
const TEX_BTN_NORM: Texture2D = preload("res://ui/main_menu/assets/btn_normal.png")
const TEX_BTN_HOV: Texture2D = preload("res://ui/main_menu/assets/btn_hover.png")
const TEX_BTN_PRS: Texture2D = preload("res://ui/main_menu/assets/btn_pressed.png")

var _page: int = 0  # 0 = Step 8A (Shoot), 1 = Step 8B (Dash)
var _demo_time: float = 0.0
var _visited_page_2: bool = false

var _page_badge_lbl: Label
var _title_lbl: Label
var _desc_lbl: Label
var _tip_lbl: Label
var _prev_btn: TextureButton
var _next_btn: TextureButton
var _start_btn: TextureButton
var _demo_canvas: Control
var _video_player: VideoStreamPlayer

# Live demo actors (Shoot & Dash)
var _demo_opus: TextureRect
var _demo_pistol: TextureRect
var _demo_crab: TextureRect
var _demo_bullet: ColorRect
var _demo_muzzle: ColorRect
var _demo_ghost_1: TextureRect
var _demo_ghost_2: TextureRect
var _demo_key_badge: Label

var _tex_opus_right: AtlasTexture
var _tex_opus_dash_right: AtlasTexture
var _tex_pistol_idle: AtlasTexture
var _tex_pistol_shoot: AtlasTexture
var _tex_crab_idle: AtlasTexture


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_prepare_textures()
	_build_ui()
	_show_page(0)


func _prepare_textures() -> void:
	_tex_opus_right = AtlasTexture.new()
	_tex_opus_right.atlas = OPUS_SHEET
	_tex_opus_right.region = Rect2(0, 256, 256, 256)

	_tex_opus_dash_right = AtlasTexture.new()
	_tex_opus_dash_right.atlas = OPUS_SHEET
	_tex_opus_dash_right.region = Rect2(256, 2304, 256, 256)

	_tex_pistol_idle = AtlasTexture.new()
	_tex_pistol_idle.atlas = PISTOL_SHEET
	_tex_pistol_idle.region = Rect2(0, 0, 256, 128)

	_tex_pistol_shoot = AtlasTexture.new()
	_tex_pistol_shoot.atlas = PISTOL_SHEET
	_tex_pistol_shoot.region = Rect2(256, 0, 256, 128)

	_tex_crab_idle = AtlasTexture.new()
	_tex_crab_idle.atlas = CRAB_SHEET
	_tex_crab_idle.region = Rect2(0, 1120, 320, 280)


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.03, 0.06, 0.78)
	add_child(dim)

	var frame := PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.offset_left = -490.0
	frame.offset_right = 490.0
	frame.offset_top = -355.0
	frame.offset_bottom = 355.0

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.08, 0.14, 0.98)
	sb.border_color = Color(0.38, 0.92, 1.0, 0.95)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 36
	sb.content_margin_right = 36
	sb.content_margin_top = 26
	sb.content_margin_bottom = 26
	frame.add_theme_stylebox_override("panel", sb)
	add_child(frame)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	frame.add_child(vbox)

	# Header Row
	var header_row := HBoxContainer.new()
	vbox.add_child(header_row)

	var tag := Label.new()
	tag.text = "PANDUAN PERTARUNGAN"
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag.add_theme_font_size_override("font_size", 18)
	tag.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0, 0.92))
	header_row.add_child(tag)

	_page_badge_lbl = Label.new()
	_page_badge_lbl.text = "HALAMAN 1 / 2"
	_page_badge_lbl.add_theme_font_size_override("font_size", 18)
	_page_badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.48, 1.0))
	header_row.add_child(_page_badge_lbl)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 32)
	_title_lbl.add_theme_color_override("font_color", Color(0.48, 0.98, 0.92, 1.0))
	_title_lbl.add_theme_color_override("font_outline_color", Color(0.01, 0.04, 0.08, 1.0))
	_title_lbl.add_theme_constant_override("outline_size", 5)
	vbox.add_child(_title_lbl)

	# Demo Box Container (tengah)
	var demo_row := HBoxContainer.new()
	demo_row.alignment = BoxContainer.ALIGNMENT_CENTER
	demo_row.add_theme_constant_override("separation", 18)
	vbox.add_child(demo_row)

	_prev_btn = TextureButton.new()
	_prev_btn.texture_normal = TEX_ARROW_LEFT
	_prev_btn.custom_minimum_size = Vector2(54, 54)
	_prev_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_prev_btn.ignore_texture_size = true
	_prev_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_prev_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_prev_btn.pressed.connect(func(): _show_page(0))
	demo_row.add_child(_prev_btn)

	var demo_frame := PanelContainer.new()
	demo_frame.custom_minimum_size = Vector2(740, 320)
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.02, 0.06, 0.10, 1.0)
	dsb.border_color = Color(0.28, 0.72, 0.88, 0.85)
	dsb.set_border_width_all(2)
	dsb.set_corner_radius_all(12)
	demo_frame.add_theme_stylebox_override("panel", dsb)
	demo_row.add_child(demo_frame)

	var demo_clip := Control.new()
	demo_clip.clip_contents = true
	demo_clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	demo_frame.add_child(demo_clip)

	# Optional future .ogv VideoStreamPlayer
	_video_player = VideoStreamPlayer.new()
	_video_player.set_anchors_preset(Control.PRESET_FULL_RECT)
	_video_player.expand = true
	_video_player.loop = true
	_video_player.visible = false
	demo_clip.add_child(_video_player)

	# Live Animated Demo Canvas (pakai sprite existing!)
	_demo_canvas = Control.new()
	_demo_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	demo_clip.add_child(_demo_canvas)
	_build_live_demo_actors()

	_next_btn = TextureButton.new()
	_next_btn.texture_normal = TEX_ARROW_RIGHT
	_next_btn.custom_minimum_size = Vector2(54, 54)
	_next_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_next_btn.ignore_texture_size = true
	_next_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_next_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_next_btn.pressed.connect(func(): _show_page(1))
	demo_row.add_child(_next_btn)

	_desc_lbl = Label.new()
	_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.add_theme_font_size_override("font_size", 22)
	_desc_lbl.add_theme_color_override("font_color", Color(0.94, 0.98, 1.0, 1.0))
	vbox.add_child(_desc_lbl)

	_tip_lbl = Label.new()
	_tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_lbl.add_theme_font_size_override("font_size", 17)
	_tip_lbl.add_theme_color_override("font_color", Color(0.68, 0.88, 0.96, 0.92))
	vbox.add_child(_tip_lbl)

	# Footer Action Button
	var btn_holder := HBoxContainer.new()
	btn_holder.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_holder)

	_start_btn = TextureButton.new()
	_start_btn.texture_normal = TEX_BTN_NORM
	_start_btn.texture_hover = TEX_BTN_HOV
	_start_btn.texture_pressed = TEX_BTN_PRS
	_start_btn.ignore_texture_size = true
	_start_btn.stretch_mode = TextureButton.STRETCH_SCALE
	_start_btn.custom_minimum_size = Vector2(340, 74)
	_start_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_start_btn.pressed.connect(_on_primary_btn_pressed)

	var slbl := Label.new()
	slbl.name = "BtnLabel"
	slbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	slbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slbl.add_theme_font_size_override("font_size", 21)
	slbl.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0, 1.0))
	slbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.12, 1.0))
	slbl.add_theme_constant_override("outline_size", 4)
	_start_btn.add_child(slbl)
	btn_holder.add_child(_start_btn)


func _build_live_demo_actors() -> void:
	# Grid lantai lab halus sebagai latar box demo
	for i in range(1, 7):
		var vline := ColorRect.new()
		vline.position = Vector2(float(i) * 106.0, 0.0)
		vline.size = Vector2(2.0, 320.0)
		vline.color = Color(0.16, 0.36, 0.46, 0.18)
		_demo_canvas.add_child(vline)
	for j in range(1, 4):
		var hline := ColorRect.new()
		hline.position = Vector2(0.0, float(j) * 80.0)
		hline.size = Vector2(740.0, 2.0)
		hline.color = Color(0.16, 0.36, 0.46, 0.18)
		_demo_canvas.add_child(hline)

	# Dash afterimages
	_demo_ghost_1 = TextureRect.new()
	_demo_ghost_1.texture = _tex_opus_dash_right
	_demo_ghost_1.size = Vector2(140, 140)
	_demo_ghost_1.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_demo_ghost_1.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_demo_ghost_1.modulate = Color(0.35, 0.92, 1.0, 0.0)
	_demo_canvas.add_child(_demo_ghost_1)

	_demo_ghost_2 = TextureRect.new()
	_demo_ghost_2.texture = _tex_opus_dash_right
	_demo_ghost_2.size = Vector2(140, 140)
	_demo_ghost_2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_demo_ghost_2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_demo_ghost_2.modulate = Color(0.35, 0.92, 1.0, 0.0)
	_demo_canvas.add_child(_demo_ghost_2)

	# Target Crab
	_demo_crab = TextureRect.new()
	_demo_crab.texture = _tex_crab_idle
	_demo_crab.size = Vector2(138, 100)
	_demo_crab.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_demo_crab.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_demo_crab.position = Vector2(520, 120)
	_demo_canvas.add_child(_demo_crab)

	# Opus
	_demo_opus = TextureRect.new()
	_demo_opus.texture = _tex_opus_right
	_demo_opus.size = Vector2(140, 140)
	_demo_opus.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_demo_opus.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_demo_opus.position = Vector2(120, 96)
	_demo_canvas.add_child(_demo_opus)

	# Pistol
	_demo_pistol = TextureRect.new()
	_demo_pistol.texture = _tex_pistol_idle
	_demo_pistol.size = Vector2(88, 44)
	_demo_pistol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_demo_pistol.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_demo_pistol.position = Vector2(214, 152)
	_demo_canvas.add_child(_demo_pistol)

	# Muzzle flash + Plasma bullet
	_demo_muzzle = ColorRect.new()
	_demo_muzzle.size = Vector2(18, 18)
	_demo_muzzle.color = Color(0.65, 1.0, 1.0, 0.0)
	_demo_canvas.add_child(_demo_muzzle)

	_demo_bullet = ColorRect.new()
	_demo_bullet.size = Vector2(26, 10)
	_demo_bullet.color = Color(0.35, 0.96, 1.0, 1.0)
	_demo_canvas.add_child(_demo_bullet)

	# Floating input indicator pill inside demo box
	_demo_key_badge = Label.new()
	_demo_key_badge.position = Vector2(20, 268)
	_demo_key_badge.size = Vector2(700, 34)
	_demo_key_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_demo_key_badge.add_theme_font_size_override("font_size", 18)
	_demo_key_badge.add_theme_color_override("font_color", Color(1.0, 0.92, 0.52, 1.0))
	_demo_key_badge.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 1.0))
	_demo_key_badge.add_theme_constant_override("outline_size", 4)
	_demo_canvas.add_child(_demo_key_badge)


func _show_page(idx: int) -> void:
	_page = clampi(idx, 0, 1)
	_demo_time = 0.0
	if _page == 1:
		_visited_page_2 = true

	_page_badge_lbl.text = "HALAMAN %d / 2" % (_page + 1)
	_prev_btn.modulate.a = 0.30 if _page == 0 else 1.0
	_prev_btn.disabled = (_page == 0)
	_next_btn.modulate.a = 0.30 if _page == 1 else 1.0
	_next_btn.disabled = (_page == 1)

	var btn_lbl := _start_btn.get_node("BtnLabel") as Label
	if _page == 0:
		_title_lbl.text = "MENEMBAK MUSUH"
		_desc_lbl.text = "Arahkan kursor dan KLIK MOUSE KIRI untuk menembak!"
		_tip_lbl.text = "Tip: Pistol memiliki peluru cadangan tak terbatas (∞). Tekan [R] untuk reload cepat."
		btn_lbl.text = "LANJUT KE DASH  [→]"
		_try_load_video(shoot_video_path)
	else:
		_title_lbl.text = "HYDRO DASH (MENGHINDAR)"
		_desc_lbl.text = "Tekan [SPACEBAR] untuk melesat cepat & menembus serangan musuh!"
		_tip_lbl.text = "Tip: Saat Dash aktif, Opus kebal sesaat terhadap serangan dan bisa melewati musuh."
		btn_lbl.text = "MULAI BERTARUNG!"
		_try_load_video(dash_video_path)


func _try_load_video(vpath: String) -> void:
	if not vpath.is_empty() and ResourceLoader.exists(vpath):
		var stream := load(vpath) as VideoStream
		if stream:
			_video_player.stream = stream
			_video_player.visible = true
			_video_player.play()
			_demo_canvas.visible = false
			return
	_video_player.stop()
	_video_player.visible = false
	_demo_canvas.visible = true


func _process(delta: float) -> void:
	if not _demo_canvas.visible:
		return
	_demo_time += delta
	if _page == 0:
		_animate_shoot_demo()
	else:
		_animate_dash_demo()


func _animate_shoot_demo() -> void:
	var cycle := fmod(_demo_time, 1.35)
	_demo_opus.texture = _tex_opus_right
	_demo_opus.position = Vector2(124.0, 94.0 + sin(_demo_time * 4.0) * 4.0)
	_demo_ghost_1.modulate.a = 0.0
	_demo_ghost_2.modulate.a = 0.0
	_demo_pistol.visible = true
	_demo_crab.position = Vector2(530.0, 126.0 + sin(_demo_time * 3.0) * 3.0)

	var firing := cycle < 0.16
	var recoil := -9.0 if firing else 0.0
	_demo_pistol.texture = _tex_pistol_shoot if firing else _tex_pistol_idle
	_demo_pistol.position = Vector2(222.0 + recoil, 148.0 + sin(_demo_time * 4.0) * 4.0)

	if cycle < 0.72:
		var t := cycle / 0.72
		_demo_bullet.visible = true
		_demo_bullet.position = Vector2(lerpf(298.0, 540.0, t), 160.0)
		_demo_muzzle.color.a = 0.95 if cycle < 0.10 else 0.0
		_demo_muzzle.position = Vector2(296.0, 155.0)
		_demo_crab.modulate = Color.WHITE
	elif cycle < 0.94:
		_demo_bullet.visible = false
		_demo_muzzle.color.a = 0.0
		_demo_crab.modulate = Color(1.0, 0.35, 0.35, 1.0)
		_demo_crab.position.x = 538.0
	else:
		_demo_bullet.visible = false
		_demo_muzzle.color.a = 0.0
		_demo_crab.modulate = Color.WHITE

	_demo_key_badge.text = "[ KLIK KIRI ]  Tembak Plasma  •  Arahkan Mouse untuk Membidik"


func _animate_dash_demo() -> void:
	var cycle := fmod(_demo_time, 1.85)
	_demo_bullet.visible = false
	_demo_muzzle.color.a = 0.0
	_demo_pistol.visible = false
	_demo_crab.modulate = Color.WHITE
	_demo_crab.position = Vector2(315.0, 124.0 + sin(_demo_time * 4.5) * 4.0)

	if cycle < 0.55:
		# Siap-siap di kiri kepiting
		_demo_opus.texture = _tex_opus_right
		_demo_opus.position = Vector2(100.0, 96.0 + sin(_demo_time * 5.0) * 3.0)
		_demo_ghost_1.modulate.a = 0.0
		_demo_ghost_2.modulate.a = 0.0
		_demo_key_badge.text = "Musuh di depan! Siap tekan [ SPACEBAR ]..."
	elif cycle < 0.98:
		# Melesat menembus kepiting dengan afterimage!
		var t := (cycle - 0.55) / 0.43
		var ease_t := 1.0 - pow(1.0 - t, 2.0)
		var x := lerpf(100.0, 520.0, ease_t)
		_demo_opus.texture = _tex_opus_dash_right
		_demo_opus.position = Vector2(x, 96.0)
		_demo_ghost_1.position = Vector2(maxf(100.0, x - 58.0), 96.0)
		_demo_ghost_1.modulate.a = 0.52 * (1.0 - t * 0.4)
		_demo_ghost_2.position = Vector2(maxf(100.0, x - 114.0), 96.0)
		_demo_ghost_2.modulate.a = 0.28 * (1.0 - t * 0.4)
		_demo_key_badge.text = "[ SPACEBAR ]  HYDRO DASH! Kebal & Menembus Musuh!"
	else:
		# Mendarat aman di kanan
		var fade_t := clampf((cycle - 0.98) / 0.35, 0.0, 1.0)
		_demo_opus.texture = _tex_opus_right
		_demo_opus.position = Vector2(520.0, 96.0 + sin(_demo_time * 5.0) * 3.0)
		_demo_ghost_1.modulate.a = maxf(0.0, 0.32 * (1.0 - fade_t))
		_demo_ghost_2.modulate.a = maxf(0.0, 0.16 * (1.0 - fade_t))
		_demo_key_badge.text = "Aman di belakang musuh — siap balas menembak!"


func _on_primary_btn_pressed() -> void:
	if _page == 0:
		_show_page(1)
	else:
		_close()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_right") and _page == 0:
		_show_page(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_left") and _page == 1:
		_show_page(0)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):
		_on_primary_btn_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and _visited_page_2:
		_close()
		get_viewport().set_input_as_handled()


func _close() -> void:
	get_tree().paused = false
	modal_closed.emit()
	queue_free()
