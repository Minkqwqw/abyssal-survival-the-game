extends Control

signal cutscene_finished

# ============================================================
# PROLOGUE FASE 1: ZZZ-STYLE COMIC CUTSCENE (5 PANEL • 2 HALAMAN)
# ============================================================
# Halaman 1:
#   Panel 1 (Atas Lebar)   : Hari yang Damai di Laut Dangkal (cutscene_01_reef.jpg)
#   Panel 2 (Bawah Kiri)   : Bayangan Kapal Selam (cutscene_02_kidnap.jpg)
#   Panel 3 (Bawah Kanan)  : Laboratorium Abisal (cutscene_03_lab.jpg)
# Halaman 2:
#   Panel 4 (Atas Lebar)   : Eksperimen Gagal! (cutscene_04_explosion.jpg)
#   Panel 5 (Bawah Offset) : Jejak Terakhir Octa (cutscene_05_octa_taken.jpg)
# Dilanjutkan dengan transisi Time Skip menuju tutorial_map.tscn.
# ============================================================

const COMIC_VIEWER_SCRIPT := preload("res://ui/comic_cutscene/comic_cutscene_viewer.gd")
const MENU_BGM: AudioStream = preload("res://ui/main_menu/bgm_main_menu.ogg")

var _viewer: Control = null
var _timeskip_overlay: Control = null
var _timeskip_bg: ColorRect = null
var _timeskip_center: VBoxContainer = null
var _timeskip_label: Label = null
var _timeskip_sub: Label = null
var _fade_rect: ColorRect = null
var _in_timeskip: bool = false
var _timeskip_tween: Tween = null
var _finished_emitted: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	if is_instance_valid(BgmManager) and MENU_BGM:
		BgmManager.play_bgm(MENU_BGM, -16.0, false)

	_viewer = COMIC_VIEWER_SCRIPT.new() as Control
	_viewer.setup(_build_prologue_pages(), {
		"allow_skip": true,
		"final_button_text": "MULAI ESCAPE  ▶",
	})
	_viewer.cutscene_completed.connect(_play_timeskip_and_finish, CONNECT_ONE_SHOT)
	add_child(_viewer)

	_build_timeskip_overlay()


func _build_prologue_pages() -> Array[Dictionary]:
	return [
		{
			"page_tag": "PROLOG  •  AWAL KEJADIAN",
			"bg_art_path": "res://ui/main_menu/assets/main_menu_bg_2.png",
			"bg_color": Color(0.025, 0.068, 0.115, 1.0),
			"accent": Color(0.40, 0.94, 1.0, 1.0),
			"panels": [
				{
					"art_path": "res://assets/cutscene/cutscene_01_reef.jpg",
					"rect": Rect2(0.00, 0.00, 1.00, 0.48),
					"enter_offset": Vector2(0.0, -28.0),
					"badge": "PANEL 01  •  TERUMBU KARANG",
					"title": "HARI YANG DAMAI DI LAUT DANGKAL",
					"accent": Color(0.40, 0.96, 1.0, 1.0),
					"lines": [
						{
							"speaker": "NARASI",
							"text": "Di perairan dangkal yang hangat dan penuh cahaya matahari, Opus dan adiknya, Octa, berenang bebas di antara terumbu karang.",
						},
						{
							"speaker": "Octa",
							"portrait": "octa_happy",
							"text": "Kak Opus, cepat! Ikan-ikan di karang sebelah sana bersinar terang sekali!",
						},
						{
							"speaker": "Opus",
							"portrait": "opus_happy",
							"text": "Haha, jangan berenang terlalu jauh ya, Octa! Kita tetap bersama di sini.",
						},
					],
				},
				{
					"art_path": "res://assets/cutscene/cutscene_02_kidnap.jpg",
					"rect": Rect2(0.00, 0.51, 0.49, 0.49),
					"enter_offset": Vector2(-34.0, 18.0),
					"badge": "PANEL 02  •  PENCULIKAN",
					"title": "BAYANGAN KAPAL SELAM",
					"accent": Color(1.0, 0.74, 0.34, 1.0),
					"shake": 10.0,
					"shake_duration": 0.45,
					"sfx": "combat_start",
					"sfx_volume": -8.0,
					"lines": [
						{
							"speaker": "NARASI",
							"text": "Tiba-tiba deru mesin memecah ketenangan! Sebuah kapal selam penelitian misterius menurunkan kerangkeng besi raksasa dan menjebak mereka berdua.",
						},
						{
							"speaker": "Octa",
							"portrait": "octa_worried",
							"text": "Kak Opus!! Aku takut! Kita mau dibawa ke mana?!",
						},
					],
				},
				{
					"art_path": "res://assets/cutscene/cutscene_03_lab.jpg",
					"rect": Rect2(0.51, 0.51, 0.49, 0.49),
					"enter_offset": Vector2(34.0, 18.0),
					"badge": "PANEL 03  •  FASILITAS ABISAL",
					"title": "LABORATORIUM BAWAH LAUT",
					"accent": Color(0.36, 0.96, 0.80, 1.0),
					"sfx": "terminal_beep",
					"sfx_volume": -9.0,
					"lines": [
						{
							"speaker": "NARASI",
							"text": "Mereka dibawa jauh ke kedalaman gelap menuju laboratorium rahasia bawah laut. Di balik tabung kaca dan kalung pelacak, eksperimen berbahaya mulai dijalankan.",
						},
						{
							"speaker": "Opus",
							"portrait": "opus_angry",
							"text": "Octa! Bertahanlah di situ! Aku pasti akan mencari cara untuk mengeluarkan kita berdua!",
						},
					],
				},
			],
		},
		{
			"page_tag": "PROLOG  •  MALAPETAKA LABORATORIUM",
			"bg_art_path": "res://ui/main_menu/assets/main_menu_bg_1.png",
			"bg_color": Color(0.072, 0.024, 0.048, 1.0),
			"accent": Color(1.0, 0.42, 0.34, 1.0),
			"panels": [
				{
					"art_path": "res://assets/cutscene/cutscene_04_explosion.jpg",
					"rect": Rect2(0.00, 0.00, 0.95, 0.48),
					"enter_offset": Vector2(-24.0, -24.0),
					"badge": "PANEL 04  •  LEDAKAN REAKTOR",
					"title": "EKSPERIMEN GAGAL!",
					"accent": Color(1.0, 0.44, 0.28, 1.0),
					"shake": 22.0,
					"shake_duration": 0.85,
					"flash": "explosion",
					"sfx": "explosion",
					"sfx_volume": -4.0,
					"lines": [
						{
							"speaker": "NARASI",
							"text": "Tekanan reaktor melonjak tak terkendali! Ledakan dahsyat menghancurkan tabung spesimen dan meruntuhkan atap laboratorium, menimbun tubuh Opus hingga tak berdaya...",
						},
						{
							"speaker": "Opus",
							"portrait": "opus_hurt",
							"text": "Ugh...!! Tidak... Octa—!!",
						},
					],
				},
				{
					"art_path": "res://assets/cutscene/cutscene_05_octa_taken.jpg",
					"rect": Rect2(0.05, 0.51, 0.95, 0.49),
					"enter_offset": Vector2(28.0, 24.0),
					"badge": "PANEL 05  •  PERPISAHAN",
					"title": "JEJAK TERAKHIR OCTA",
					"accent": Color(0.88, 0.46, 1.0, 1.0),
					"flash": "red",
					"lines": [
						{
							"speaker": "NARASI",
							"text": "Di tengah asap dan alarm bahaya, sosok misterius membawa Octa turun menuju fasilitas rahasia terdalam.",
						},
						{
							"speaker": "Octa",
							"portrait": "octa_tearful",
							"text": "KAK OPUUUS!! TOLONG AKU!!",
						},
						{
							"speaker": "Opus",
							"portrait": "opus_hurt",
							"text": "Tunggu aku, Octa... Aku bersumpah akan bangkit dan membawamu pulang...",
						},
					],
				},
			],
		},
	]


func _build_timeskip_overlay() -> void:
	_timeskip_overlay = Control.new()
	_timeskip_overlay.visible = false
	_timeskip_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_timeskip_overlay)

	_timeskip_bg = ColorRect.new()
	_timeskip_bg.color = Color(0.01, 0.02, 0.04, 1.0)
	_timeskip_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timeskip_overlay.add_child(_timeskip_bg)

	_timeskip_center = VBoxContainer.new()
	_timeskip_center.alignment = BoxContainer.ALIGNMENT_CENTER
	_timeskip_center.add_theme_constant_override("separation", 16)
	_timeskip_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timeskip_overlay.add_child(_timeskip_center)

	_timeskip_label = Label.new()
	_timeskip_label.text = "BEBERAPA SAAT KEMUDIAN..."
	_timeskip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timeskip_label.add_theme_font_size_override("font_size", 44)
	_timeskip_label.add_theme_color_override("font_color", Color(0.62, 0.96, 1.0, 1.0))
	_timeskip_label.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.14, 1.0))
	_timeskip_label.add_theme_constant_override("outline_size", 6)
	_timeskip_center.add_child(_timeskip_label)

	_timeskip_sub = Label.new()
	_timeskip_sub.text = "Opus perlahan mulai tersadar di bawah timbunan reruntuhan laboratorium..."
	_timeskip_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timeskip_sub.add_theme_font_size_override("font_size", 22)
	_timeskip_sub.add_theme_color_override("font_color", Color(0.78, 0.88, 0.94, 0.90))
	_timeskip_center.add_child(_timeskip_sub)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_rect)

	_layout_timeskip()


func _layout_timeskip() -> void:
	var vp := get_viewport_rect().size
	if vp.x < 100.0 or vp.y < 100.0:
		vp = Vector2(1920.0, 1080.0)
	position = Vector2.ZERO
	size = vp
	if _timeskip_overlay:
		_timeskip_overlay.position = Vector2.ZERO
		_timeskip_overlay.size = vp
	if _timeskip_bg:
		_timeskip_bg.position = Vector2.ZERO
		_timeskip_bg.size = vp
	if _timeskip_center:
		var cw := minf(1080.0, vp.x - 80.0)
		var ch := 180.0
		_timeskip_center.position = Vector2((vp.x - cw) * 0.5, (vp.y - ch) * 0.5)
		_timeskip_center.size = Vector2(cw, ch)
	if _fade_rect:
		_fade_rect.position = Vector2.ZERO
		_fade_rect.size = vp


func _unhandled_input(event: InputEvent) -> void:
	if not _in_timeskip or _finished_emitted:
		return
	if (
		event.is_action_pressed("ui_cancel")
		or event.is_action_pressed("ui_accept")
		or event.is_action_pressed("dash")
		or event.is_action_pressed("interact")
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	):
		get_viewport().set_input_as_handled()
		_finish_immediately()


func _finish_immediately() -> void:
	if _finished_emitted:
		return
	_finished_emitted = true
	if _timeskip_tween and _timeskip_tween.is_running():
		_timeskip_tween.kill()
	cutscene_finished.emit()


func _play_timeskip_and_finish() -> void:
	if _in_timeskip or _finished_emitted:
		return
	_in_timeskip = true

	# Jika player menekan Lewati [ESC], langsung masuk tutorial tanpa jeda time skip
	if _viewer and ("was_skipped" in _viewer) and bool(_viewer.get("was_skipped")):
		_finish_immediately()
		return

	_layout_timeskip()
	if _viewer:
		_viewer.visible = false
	_timeskip_overlay.visible = true
	_timeskip_label.modulate.a = 0.0
	_timeskip_sub.modulate.a = 0.0
	_fade_rect.color.a = 0.0

	_timeskip_tween = create_tween()
	_timeskip_tween.set_parallel(true)
	_timeskip_tween.tween_property(_timeskip_label, "modulate:a", 1.0, 0.25)
	_timeskip_tween.tween_property(_timeskip_sub, "modulate:a", 1.0, 0.30)
	_timeskip_tween.chain().tween_interval(0.75)
	_timeskip_tween.tween_property(_fade_rect, "color:a", 1.0, 0.22)
	await _timeskip_tween.finished

	_finish_immediately()
