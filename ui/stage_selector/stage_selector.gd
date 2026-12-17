extends Control

const LEVEL_INFO: Array[Dictionary] = [
	{
		"level": 1,
		"name": "LEVEL 1",
		"subtitle": "Sunken Bio-Lab",
		"depth": "Depth: -200m",
		"accent": Color(0.30, 0.88, 0.96, 1.0),
		"desc": "Laboratorium penelitian bawah laut yang tenggelam dengan tabung spesimen & kubah radar."
	},
	{
		"level": 2,
		"name": "LEVEL 2",
		"subtitle": "Crimson Reef",
		"depth": "Depth: -450m",
		"accent": Color(0.95, 0.40, 0.42, 1.0),
		"desc": "Sektor baja berkarat yang ditumbuhi terumbu karang merah menyala dan anemon raksasa."
	},
	{
		"level": 3,
		"name": "LEVEL 3",
		"subtitle": "Amethyst Cavern",
		"depth": "Depth: -800m",
		"accent": Color(0.72, 0.38, 1.0, 1.0),
		"desc": "Gua batu gelap yang diterangi gugusan kristal ungu bioluminesen di kedalaman laut."
	},
	{
		"level": 4,
		"name": "LEVEL 4",
		"subtitle": "Biohazard Dump",
		"depth": "Depth: -1,250m",
		"accent": Color(0.32, 0.96, 0.38, 1.0),
		"desc": "Fasilitas limbah beracun penuh drum biohazard bocor, lumpur hijau neon, dan ventilasi asam."
	},
	{
		"level": 5,
		"name": "LEVEL 5",
		"subtitle": "Breached Abyssal Core",
		"depth": "Depth: -2,000m",
		"accent": Color(0.92, 0.24, 0.62, 1.0),
		"desc": "Inti laboratorium terdalam yang jebol oleh tentakel raksasa, alarm merah, listrik liar, dan magma."
	}
]

@onready var subtitle_info_label: Label = $MainFrame/HeaderSubLabel
@onready var preview_title_label: Label = $MainFrame/PreviewBox/PreviewTitleLabel
@onready var preview_desc_label: Label = $MainFrame/PreviewBox/PreviewDescLabel
@onready var back_button: Button = $MainFrame/BackToLobbyButton
@onready var cards_container: HBoxContainer = $MainFrame/CardsContainer
@onready var difficulty_desc_label: Label = get_node_or_null("MainFrame/DifficultyDescLabel")
@onready var difficulty_buttons: Dictionary = {
	GameState.Difficulty.NORMAL: $MainFrame/DifficultyRow/NormalButton,
	GameState.Difficulty.HARD: $MainFrame/DifficultyRow/HardButton,
	GameState.Difficulty.NIGHTMARE: $MainFrame/DifficultyRow/NightmareButton,
}

var _card_buttons: Dictionary = {}


func _ready() -> void:
	_style_flat_button(back_button, Color(0.06, 0.14, 0.22, 0.95), Color(0.35, 0.82, 0.96, 0.85))
	back_button.pressed.connect(_on_back_pressed)
	_setup_level_cards()
	_setup_difficulty_buttons()
	_update_header()
	_update_preview(StageManager.max_unlocked_level if is_instance_valid(StageManager) else 1)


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
	var max_lvl := StageManager.max_unlocked_level if is_instance_valid(StageManager) else 1
	var diff_name: String = GameState.get_difficulty_name() if is_instance_valid(GameState) else "NORMAL"
	subtitle_info_label.text = "Select Destination Floor (Level 1 - 5)   |   Unlocked: %d / 5   |   Abyssal Pearls: %d   |   Difficulty: %s" % [max_lvl, pearls, diff_name]


func _setup_level_cards() -> void:
	for info in LEVEL_INFO:
		var lvl: int = info["level"]
		var card: Panel = cards_container.get_node_or_null("LevelCard%d" % lvl)
		if not card:
			continue

		var unlocked: bool = StageManager.is_level_unlocked(lvl) if is_instance_valid(StageManager) else (lvl == 1)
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
				status_lbl.text = "UNLOCKED"
				status_lbl.modulate = Color(0.55, 1.0, 0.85, 1.0)
			if select_btn:
				select_btn.disabled = false
				select_btn.text = "DEPLOY"
				_style_flat_button(select_btn, Color(accent.r * 0.22, accent.g * 0.24, accent.b * 0.28, 0.95), accent)
		else:
			if top_bar:
				top_bar.color = Color(0.28, 0.3, 0.35, 0.8)
			if border:
				border.default_color = Color(0.35, 0.38, 0.44, 0.9)
			if level_lbl:
				level_lbl.modulate = Color(0.55, 0.58, 0.65, 1.0)
			if status_lbl:
				status_lbl.text = "LOCKED (Clear Lv.%d)" % (lvl - 1)
				status_lbl.modulate = Color(0.95, 0.45, 0.45, 0.9)
			if select_btn:
				select_btn.disabled = true
				select_btn.text = "LOCKED"
				_style_flat_button(select_btn, Color(0.05, 0.07, 0.11, 0.7), Color(0.3, 0.34, 0.4, 0.5))

		if select_btn:
			select_btn.mouse_entered.connect(func(): _update_preview(lvl))
			select_btn.focus_entered.connect(func(): _update_preview(lvl))
			select_btn.pressed.connect(func(): _on_level_selected(lvl))
			_card_buttons[lvl] = select_btn


func _update_preview(lvl: int) -> void:
	var idx := clampi(lvl - 1, 0, LEVEL_INFO.size() - 1)
	var info: Dictionary = LEVEL_INFO[idx]
	var unlocked: bool = StageManager.is_level_unlocked(lvl) if is_instance_valid(StageManager) else (lvl == 1)
	var status_tag := "READY FOR DEPLOYMENT" if unlocked else "SECTOR LOCKED"
	if preview_title_label:
		preview_title_label.text = "%s — %s  [%s]" % [info["name"].to_upper(), info["subtitle"], status_tag]
		preview_title_label.modulate = info["accent"] if unlocked else Color(0.7, 0.72, 0.78, 1.0)
	if preview_desc_label:
		preview_desc_label.text = "%s   |   %s" % [info["depth"], info["desc"]]


func _on_level_selected(lvl: int) -> void:
	if is_instance_valid(StageManager) and StageManager.is_level_unlocked(lvl):
		StageManager.start_level(lvl)


func _setup_difficulty_buttons() -> void:
	for diff in difficulty_buttons:
		var btn: Button = difficulty_buttons[diff]
		if btn:
			btn.pressed.connect(_on_difficulty_selected.bind(diff))
			btn.mouse_entered.connect(_update_difficulty_desc.bind(diff))
			btn.mouse_exited.connect(func(): _update_difficulty_desc(-1))
	if is_instance_valid(GameState) and not GameState.difficulty_changed.is_connected(_on_difficulty_changed):
		GameState.difficulty_changed.connect(_on_difficulty_changed)
	_refresh_difficulty_buttons()
	_update_difficulty_desc(-1)


func _update_difficulty_desc(preview_diff: int = -1) -> void:
	if difficulty_desc_label == null or not is_instance_valid(GameState):
		return
	var target := GameState.difficulty if preview_diff < 0 else preview_diff
	var d_name := GameState.get_difficulty_name(target)
	var d_stats := GameState.get_difficulty_stats_summary(target)
	var d_desc := GameState.get_difficulty_description(target)
	difficulty_desc_label.text = "[%s]  %s\n%s" % [d_name, d_stats, d_desc]
	match target:
		GameState.Difficulty.HARD:
			difficulty_desc_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.48, 1.0))
		GameState.Difficulty.NIGHTMARE:
			difficulty_desc_label.add_theme_color_override("font_color", Color(1.0, 0.52, 0.52, 1.0))
		_:
			difficulty_desc_label.add_theme_color_override("font_color", Color(0.65, 0.96, 1.0, 1.0))


func _refresh_difficulty_buttons() -> void:
	if not is_instance_valid(GameState):
		return
	for diff in difficulty_buttons:
		var btn: Button = difficulty_buttons[diff]
		if btn == null:
			continue
		var active: bool = GameState.difficulty == diff
		var col := Color(0.32, 0.92, 0.82, 1.0) if diff == GameState.Difficulty.NORMAL else (Color(1.0, 0.78, 0.32, 1.0) if diff == GameState.Difficulty.HARD else Color(1.0, 0.38, 0.38, 1.0))
		_style_flat_button(
			btn,
			Color(col.r * 0.24, col.g * 0.24, col.b * 0.28, 0.96) if active else Color(0.04, 0.08, 0.14, 0.88),
			col if active else Color(0.24, 0.48, 0.65, 0.6)
		)
		btn.modulate = Color.WHITE if active else Color(0.78, 0.86, 0.92, 0.9)
	_update_difficulty_desc(-1)


func _on_difficulty_selected(diff: int) -> void:
	if is_instance_valid(GameState):
		GameState.set_difficulty(diff, false)


func _on_difficulty_changed(_new_difficulty: int) -> void:
	_refresh_difficulty_buttons()
	_update_header()


func _on_back_pressed() -> void:
	if is_instance_valid(StageManager):
		StageManager.return_to_lobby()
	else:
		get_tree().change_scene_to_file("res://hub/hub.tscn")
