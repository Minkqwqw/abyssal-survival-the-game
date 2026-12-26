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

@onready var subtitle_info_label: Label = $MainFrame/HeaderSubLabel
@onready var preview_title_label: Label = $MainFrame/PreviewBox/PreviewTitleLabel
@onready var preview_desc_label: Label = $MainFrame/PreviewBox/PreviewDescLabel
@onready var back_button: Button = $MainFrame/BackToLobbyButton
@onready var cards_container: HBoxContainer = $MainFrame/CardsContainer

var _card_buttons: Dictionary = {}


func _ready() -> void:
	_style_flat_button(back_button, Color(0.06, 0.14, 0.22, 0.95), Color(0.35, 0.82, 0.96, 0.85))
	back_button.pressed.connect(_on_back_pressed)
	_setup_level_cards()
	_update_header()
	_update_preview(_get_unlocked_floor())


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
		_on_back_pressed()
		get_viewport().set_input_as_handled()


func _update_header() -> void:
	var pearls := GameState.currency if is_instance_valid(GameState) else 0
	var max_lvl := _get_unlocked_floor()
	var diff_name: String = GameState.get_difficulty_name() if is_instance_valid(GameState) else "NORMAL"
	subtitle_info_label.text = "Pilih Tujuan Kedalaman (Level 1 - 5)   |   Terbuka: %d / 5   |   Abyssal Pearls: %d   |   Kesulitan: %s" % [max_lvl, pearls, diff_name]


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
	if is_instance_valid(StageManager) and StageManager.is_level_unlocked(lvl):
		StageManager.start_level(lvl)


func _on_back_pressed() -> void:
	if is_instance_valid(StageManager):
		StageManager.return_to_lobby()
	else:
		get_tree().change_scene_to_file("res://hub/hub.tscn")
