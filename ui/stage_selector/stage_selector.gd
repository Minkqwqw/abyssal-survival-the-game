extends Control

const LEVEL_INFO: Array[Dictionary] = [
	{
		"level": 1,
		"name": "LEVEL 1",
		"subtitle": "Sunken Bio-Lab",
		"depth": "Kedalaman: -200m",
		"accent": Color(0.30, 0.88, 0.96, 1.0),
		"desc": "Laboratorium penelitian bawah laut yang tenggelam dengan tabung spesimen & kubah radar."
	},
	{
		"level": 2,
		"name": "LEVEL 2",
		"subtitle": "Crimson Reef",
		"depth": "Kedalaman: -450m",
		"accent": Color(0.95, 0.40, 0.42, 1.0),
		"desc": "Sektor baja berkarat yang ditumbuhi terumbu karang merah menyala dan anemon raksasa."
	},
	{
		"level": 3,
		"name": "LEVEL 3",
		"subtitle": "Amethyst Cavern",
		"depth": "Kedalaman: -800m",
		"accent": Color(0.72, 0.38, 1.0, 1.0),
		"desc": "Gua batu gelap yang diterangi gugusan kristal ungu bioluminesen di kedalaman laut."
	},
	{
		"level": 4,
		"name": "LEVEL 4",
		"subtitle": "Biohazard Dump",
		"depth": "Kedalaman: -1,250m",
		"accent": Color(0.32, 0.96, 0.38, 1.0),
		"desc": "Fasilitas limbah beracun penuh drum biohazard bocor, lumpur hijau neon, dan ventilasi asam."
	},
	{
		"level": 5,
		"name": "LEVEL 5",
		"subtitle": "Breached Abyssal Core",
		"depth": "Kedalaman: -2,000m",
		"accent": Color(0.92, 0.24, 0.62, 1.0),
		"desc": "Inti laboratorium terdalam yang jebol oleh tentakel raksasa, alarm merah, listrik liar, dan magma."
	}
]

@onready var main_frame: Control = $MainFrame
@onready var subtitle_info_label: Label = $MainFrame/HeaderSubLabel
@onready var preview_title_label: Label = $MainFrame/PreviewBox/PreviewTitleLabel
@onready var preview_desc_label: Label = $MainFrame/PreviewBox/PreviewDescLabel
@onready var back_button: Button = $MainFrame/BackToLobbyButton
@onready var cards_container: HBoxContainer = $MainFrame/CardsContainer

var _card_buttons: Dictionary = {}
var _active_warning_modal: CanvasLayer = null


func _ready() -> void:
	_style_flat_button(back_button, Color(0.06, 0.14, 0.22, 0.95), Color(0.35, 0.82, 0.96, 0.85))
	back_button.pressed.connect(_on_back_pressed)
	_setup_level_cards()
	_update_header()
	_update_preview(_get_unlocked_floor())
	_fit_main_frame_to_viewport()
	if get_viewport() and not get_viewport().size_changed.is_connected(_fit_main_frame_to_viewport):
		get_viewport().size_changed.connect(_fit_main_frame_to_viewport)


func _fit_main_frame_to_viewport() -> void:
	if main_frame == null or get_viewport() == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var s := minf(1.0, minf((vp.x - 32.0) / 1720.0, (vp.y - 32.0) / 940.0))
	main_frame.pivot_offset = main_frame.size * 0.5
	main_frame.scale = Vector2(s, s)


func _get_unlocked_floor() -> int:
	if is_instance_valid(LobbyProgressState):
		return clampi(LobbyProgressState.current_unlocked_floor, 1, 5)
	if is_instance_valid(StageManager):
		return clampi(StageManager.max_unlocked_level, 1, 5)
	return 1


func _style_flat_button(btn: Button, bg: Color, border: Color, disabled_bg: Color = Color(0.05, 0.07, 0.11, 0.7)) -> void:
	if btn == null:
		return
	var norm := StyleBoxFlat.new()
	norm.bg_color = bg
	norm.border_color = border
	norm.set_border_width_all(2)
	norm.set_corner_radius_all(7)

	var hov := norm.duplicate() as StyleBoxFlat
	hov.bg_color = bg.lightened(0.14)
	hov.border_color = border.lightened(0.2)

	var dis := norm.duplicate() as StyleBoxFlat
	dis.bg_color = disabled_bg
	dis.border_color = Color(0.28, 0.32, 0.38, 0.5)

	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", norm)
	btn.add_theme_stylebox_override("disabled", dis)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _active_warning_modal and is_instance_valid(_active_warning_modal):
			_close_warning_modal()
			get_viewport().set_input_as_handled()
			return
		_on_back_pressed()
		get_viewport().set_input_as_handled()


func _update_header() -> void:
	var pearls := GameState.currency if is_instance_valid(GameState) else 0
	var max_lvl := _get_unlocked_floor()
	var diff_name: String = GameState.get_difficulty_name() if is_instance_valid(GameState) else "NORMAL"
	var total_lvls := StageManager.TOTAL_LEVELS if is_instance_valid(StageManager) else 5
	subtitle_info_label.text = "Pilih Tujuan Kedalaman (Level 1 - %d)   |   Terbuka: %d / %d   |   Abyssal Pearls: %d   |   Kesulitan: %s" % [total_lvls, max_lvl, total_lvls, pearls, diff_name]


func _setup_level_cards() -> void:
	var unlocked_floor := _get_unlocked_floor()
	var has_pending_finn := is_instance_valid(LobbyProgressState) and LobbyProgressState.has_pending_lore_for_finn()
	for info in LEVEL_INFO:
		var lvl: int = info["level"]
		var card: Panel = cards_container.get_node_or_null("LevelCard%d" % lvl)
		if not card:
			continue

		var unlocked: bool = lvl <= unlocked_floor
		var accent: Color = info["accent"]

		var border: Line2D = card.get_node_or_null("CardBorder")
		var top_bar: ColorRect = card.get_node_or_null("AccentBar")
		var depth_lbl: Label = card.get_node_or_null("DepthLabel")
		var level_lbl: Label = card.get_node_or_null("LevelLabel")
		var zone_lbl: Label = card.get_node_or_null("ZoneLabel")
		var status_lbl: Label = card.get_node_or_null("StatusLabel")
		var select_btn: Button = card.get_node_or_null("SelectButton")

		if depth_lbl:
			depth_lbl.text = info["depth"]
		if level_lbl:
			level_lbl.text = info["name"]
		if zone_lbl:
			zone_lbl.text = info["subtitle"]

		if unlocked:
			if top_bar:
				top_bar.color = accent
			if border:
				border.default_color = accent
			if level_lbl:
				level_lbl.modulate = Color(1.0, 1.0, 1.0, 1.0)
			if status_lbl:
				status_lbl.text = "TERBUKA"
				status_lbl.modulate = Color(0.55, 1.0, 0.85, 1.0)
			if select_btn:
				select_btn.disabled = false
				select_btn.text = "MULAI MISI"
				_style_flat_button(select_btn, Color(accent.r * 0.22, accent.g * 0.24, accent.b * 0.28, 0.95), accent)
		else:
			if top_bar:
				top_bar.color = Color(0.28, 0.3, 0.35, 0.8)
			if border:
				border.default_color = Color(0.35, 0.38, 0.44, 0.9)
			if level_lbl:
				level_lbl.modulate = Color(0.55, 0.58, 0.65, 1.0)
			if status_lbl:
				if lvl == unlocked_floor + 1 and has_pending_finn:
					status_lbl.text = "SERAHKAN CLUE KE FINN"
					status_lbl.modulate = Color(1.0, 0.86, 0.36, 1.0)
				else:
					status_lbl.text = "TERKUNCI (Buka via Finn Lv.%d)" % (lvl - 1)
					status_lbl.modulate = Color(0.95, 0.45, 0.45, 0.9)
			if select_btn:
				select_btn.disabled = true
				select_btn.text = "TERKUNCI"
				_style_flat_button(select_btn, Color(0.05, 0.07, 0.11, 0.7), Color(0.3, 0.34, 0.4, 0.5))

		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_entered.connect(func(): _update_preview(lvl))
		if select_btn:
			select_btn.mouse_entered.connect(func(): _update_preview(lvl))
			select_btn.focus_entered.connect(func(): _update_preview(lvl))
			select_btn.pressed.connect(func(): _on_level_selected(lvl))
			_card_buttons[lvl] = select_btn


func _update_preview(lvl: int) -> void:
	var idx := clampi(lvl - 1, 0, LEVEL_INFO.size() - 1)
	var info: Dictionary = LEVEL_INFO[idx]
	var unlocked: bool = lvl <= _get_unlocked_floor()
	var status_tag := "SIAP DIJELAJAHI" if unlocked else "SEKTOR TERKUNCI"
	if preview_title_label:
		preview_title_label.text = "%s — %s  [%s]" % [info["name"].to_upper(), info["subtitle"], status_tag]
		preview_title_label.modulate = info["accent"] if unlocked else Color(0.7, 0.72, 0.78, 1.0)
	if preview_desc_label:
		preview_desc_label.text = "%s   |   %s" % [info["depth"], info["desc"]]


func _on_level_selected(lvl: int) -> void:
	if not (is_instance_valid(StageManager) and StageManager.is_level_unlocked(lvl)):
		return
	if lvl == 3 and is_instance_valid(GameState):
		var owns_lantern: bool = GameState.owns_gear("deep_lantern")
		var equipped_lantern: bool = GameState.is_gear_equipped("deep_lantern")
		if not owns_lantern:
			_show_floor3_lantern_modal(false)
			return
		if not equipped_lantern:
			_show_floor3_lantern_modal(true)
			return
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_confirm", -9.0, 1.0, 1.0)
	StageManager.start_level(lvl)


func _close_warning_modal() -> void:
	if _active_warning_modal and is_instance_valid(_active_warning_modal):
		if is_instance_valid(SfxManager):
			SfxManager.play("ui_close", -12.0, 0.96, 1.04)
		_active_warning_modal.queue_free()
	_active_warning_modal = null


func _show_floor3_lantern_modal(already_owned_unequipped: bool) -> void:
	if _active_warning_modal and is_instance_valid(_active_warning_modal):
		_active_warning_modal.queue_free()

	if is_instance_valid(SfxManager):
		SfxManager.play("ui_error", -11.0, 0.96, 1.02)

	var modal := CanvasLayer.new()
	modal.name = "Floor3LanternWarningModal"
	modal.layer = 60
	_active_warning_modal = modal

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.02, 0.05, 0.78)
	modal.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(740, 340)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.04, 0.06, 0.12, 0.97)
	psb.border_color = Color(0.76, 0.44, 1.0, 0.95)
	psb.set_border_width_all(3)
	psb.set_corner_radius_all(14)
	psb.content_margin_left = 34
	psb.content_margin_right = 34
	psb.content_margin_top = 26
	psb.content_margin_bottom = 26
	panel.add_theme_stylebox_override("panel", psb)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vbox)

	# Badge: HIGHLY RECOMMENDED
	var badge_center := CenterContainer.new()
	vbox.add_child(badge_center)
	var badge_panel := PanelContainer.new()
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.34, 0.24, 0.05, 0.96)
	bsb.border_color = Color(1.0, 0.84, 0.28, 1.0)
	bsb.set_border_width_all(2)
	bsb.set_corner_radius_all(8)
	bsb.content_margin_left = 18
	bsb.content_margin_right = 18
	bsb.content_margin_top = 5
	bsb.content_margin_bottom = 5
	badge_panel.add_theme_stylebox_override("panel", bsb)
	badge_center.add_child(badge_panel)

	var badge_lbl := Label.new()
	badge_lbl.text = "★  SANGAT DISARANKAN  ★"
	badge_lbl.add_theme_font_size_override("font_size", 16)
	badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42, 1.0))
	badge_panel.add_child(badge_lbl)

	# Title
	var title_lbl := Label.new()
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.text = "PERINGATAN: AREA SANGAT GELAP"
	title_lbl.add_theme_font_size_override("font_size", 28)
	title_lbl.add_theme_color_override("font_color", Color(0.86, 0.66, 1.0, 1.0))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.06, 1.0))
	title_lbl.add_theme_constant_override("outline_size", 5)
	vbox.add_child(title_lbl)

	# Body text
	var body_lbl := Label.new()
	body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.add_theme_font_size_override("font_size", 20)
	body_lbl.add_theme_color_override("font_color", Color(0.90, 0.95, 1.0, 0.96))
	if already_owned_unequipped:
		body_lbl.text = "Kamu sudah punya Deep Lantern! Jangan lupa pasang lewat Inventory [TAB] sebelum turun ke Lantai 3."
	else:
		body_lbl.text = "Lantai 3 (Amethyst Cavern) memiliki visibilitas sangat terbatas. Sangat direkomendasikan membeli Deep Lantern (Senter) di gudang persenjataan Shelly terlebih dahulu."
	vbox.add_child(body_lbl)

	# Buttons row
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 24)
	vbox.add_child(btn_row)

	var back_hub_btn := Button.new()
	back_hub_btn.custom_minimum_size = Vector2(290, 56)
	back_hub_btn.text = "Kembali & Pasang" if already_owned_unequipped else "Kembali ke Lobby"
	back_hub_btn.add_theme_font_size_override("font_size", 19)
	back_hub_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_flat_button(back_hub_btn, Color(0.14, 0.28, 0.38, 0.96), Color(0.45, 0.94, 1.0, 0.95))
	back_hub_btn.pressed.connect(func():
		_close_warning_modal()
		_on_back_pressed()
	)
	btn_row.add_child(back_hub_btn)

	var proceed_btn := Button.new()
	proceed_btn.custom_minimum_size = Vector2(240, 56)
	proceed_btn.text = "Tetap Lanjut"
	proceed_btn.add_theme_font_size_override("font_size", 19)
	proceed_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_flat_button(proceed_btn, Color(0.24, 0.14, 0.34, 0.95), Color(0.76, 0.44, 1.0, 0.90))
	proceed_btn.pressed.connect(func():
		if _active_warning_modal and is_instance_valid(_active_warning_modal):
			_active_warning_modal.queue_free()
		_active_warning_modal = null
		if is_instance_valid(SfxManager):
			SfxManager.play("ui_confirm", -9.0, 1.0, 1.0)
		if is_instance_valid(StageManager):
			StageManager.start_level(3)
	)
	btn_row.add_child(proceed_btn)

	add_child(modal)


func _on_back_pressed() -> void:
	if is_instance_valid(StageManager):
		StageManager.return_to_lobby()
	else:
		get_tree().change_scene_to_file("res://hub/hub.tscn")
