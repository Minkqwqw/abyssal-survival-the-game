class_name F5FlashbackCutscene
extends CanvasLayer

signal flashback_finished

const COMIC_VIEWER_SCRIPT := preload("res://ui/comic_cutscene/comic_cutscene_viewer.gd")

@export var optional_video_path: String = "res://assets/cutscene/f5_flashback.ogv"

var _finished: bool = false


func _ready() -> void:
	layer = 66
	call_deferred("_play_sequence")


func _play_sequence() -> void:
	if not optional_video_path.is_empty() and ResourceLoader.exists(optional_video_path):
		var video_stream := load(optional_video_path) as VideoStream
		if video_stream:
			var bg := ColorRect.new()
			bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			bg.color = Color.BLACK
			add_child(bg)
			var vp_player := VideoStreamPlayer.new()
			vp_player.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			vp_player.expand = true
			vp_player.stream = video_stream
			add_child(vp_player)
			vp_player.play()
			await vp_player.finished
			_finish()
			return

	var comic := COMIC_VIEWER_SCRIPT.new() as Control
	comic.call("setup", _build_flashback_pages(), {
		"allow_skip": false,
		"final_button_text": "LANJUT  ▶",
	})
	add_child(comic)
	if comic.has_signal("cutscene_completed"):
		await comic.cutscene_completed
	if is_instance_valid(comic):
		comic.queue_free()

	_finish()


func _build_flashback_pages() -> Array[Dictionary]:
	var slides: Array[Dictionary] = []
	if is_instance_valid(LoreDatabase):
		slides = LoreDatabase.get_event_dialogue("floor5_flashback")

	var line_0: Dictionary = slides[0] if slides.size() > 0 else {
		"speaker": "Opus",
		"portrait": "opus_happy",
		"text": "Di perairan yang hangat itu... kita pernah berjanji tidak akan pernah saling meninggalkan.",
	}
	var line_1: Dictionary = slides[1] if slides.size() > 1 else {
		"speaker": "Octa",
		"portrait": "octa_happy",
		"text": "\"Kak Opus, ayo berenang lebih jauh! Tunggu aku!\"",
	}
	var line_2: Dictionary = slides[2] if slides.size() > 2 else {
		"speaker": "Opus",
		"portrait": "opus_hurt",
		"text": "Sampai hari ketika bayangan besi itu memisahkan kita...",
	}

	var sep_art_path := "res://assets/cutscene/flashback_03_separation.jpg"
	if not ResourceLoader.exists(sep_art_path):
		sep_art_path = "res://assets/cutscene/cutscene_02_kidnap.jpg"

	return [
		{
			"page_tag": "KILAS BALIK  •  MASA LALU OPUS & OCTA",
			"bg_art_path": "res://ui/main_menu/assets/main_menu_bg_2.png",
			"bg_color": Color(0.032, 0.058, 0.095, 1.0),
			"accent": Color(1.0, 0.84, 0.48, 1.0),
			"panels": [
				{
					"art_path": "res://assets/cutscene/flashback_01_promise.jpg",
					"rect": Rect2(0.00, 0.00, 1.00, 0.48),
					"enter_offset": Vector2(0.0, -26.0),
					"title": "JANJI DI PERAIRAN HANGAT",
					"accent": Color(1.0, 0.86, 0.50, 1.0),
					"lines": [line_0],
				},
				{
					"art_path": "res://assets/cutscene/flashback_02_swim.jpg",
					"rect": Rect2(0.00, 0.51, 0.49, 0.49),
					"enter_offset": Vector2(-32.0, 20.0),
					"title": "TAWA YANG TAK TERLUPAKAN",
					"accent": Color(0.45, 0.96, 1.0, 1.0),
					"lines": [line_1],
				},
				{
					"art_path": sep_art_path,
					"rect": Rect2(0.51, 0.51, 0.49, 0.49),
					"enter_offset": Vector2(32.0, 20.0),
					"title": "HARI PERPISAHAN",
					"accent": Color(0.95, 0.36, 0.54, 1.0),
					"shake": 10.0,
					"shake_duration": 0.45,
					"flash": "red",
					"lines": [line_2],
				},
			],
		},
	]


func _finish() -> void:
	if _finished:
		return
	_finished = true
	flashback_finished.emit()
	queue_free()
