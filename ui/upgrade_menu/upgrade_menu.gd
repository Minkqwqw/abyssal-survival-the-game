extends CanvasLayer

signal menu_closed

const BTN_NORM: Texture2D = preload("res://ui/main_menu/assets/btn_normal.png")
const BTN_HOV: Texture2D = preload("res://ui/main_menu/assets/btn_hover.png")
const BTN_PRS: Texture2D = preload("res://ui/main_menu/assets/btn_pressed.png")

const UPGRADE_CATALOG: Array[Dictionary] = [
	{
		"id": "max_health",
		"name": "Reinforced Exosuit",
		"desc": "+1 Max HP permanen per level",
		"base_cost": 15,
		"max_level": 5,
	},
	{
		"id": "attack_damage",
		"name": "Abyssal Ink Core",
		"desc": "+1 Damage peluru per level",
		"base_cost": 25,
		"max_level": 5,
	},
	{
		"id": "dash_cooldown",
		"name": "Hydro Thrusters",
		"desc": "-12% cooldown Dash per level",
		"base_cost": 20,
		"max_level": 5,
	},
	{
		"id": "move_speed",
		"name": "Streamlined Tentacles",
		"desc": "+20 kecepatan gerak permanen per level",
		"base_cost": 18,
		"max_level": 5,
	},
	{
		"id": "bullet_speed",
		"name": "High-Pressure Nozzle",
		"desc": "+120 kecepatan peluru per level",
		"base_cost": 18,
		"max_level": 5,
	},
	{
		"id": "pearl_greed",
		"name": "Treasure Sonar",
		"desc": "+20% bonus Pearls dari musuh & boss per level",
		"base_cost": 22,
		"max_level": 5,
	},
]

@onready var close_btn: TextureButton = $CenterRoot/PanelFrame/CloseButton
@onready var currency_label: Label = $CenterRoot/PanelFrame/PearlBar/CurrencyLabel
@onready var upgrade_list: VBoxContainer = $CenterRoot/PanelFrame/ScrollContainer/UpgradeList
@onready var feedback_label: Label = $CenterRoot/PanelFrame/FeedbackLabel

var _rows: Dictionary = {}


func _ready() -> void:
	if close_btn:
		close_btn.pressed.connect(_close)

	if is_instance_valid(GameState):
		if not GameState.currency_changed.is_connected(_on_state_updated):
			GameState.currency_changed.connect(_on_state_updated)
		if not GameState.upgrade_purchased.is_connected(_on_upgrade_updated):
			GameState.upgrade_purchased.connect(_on_upgrade_updated)

	_build_rows()
	_refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


func _build_rows() -> void:
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.03, 0.09, 0.16, 0.78)
	card_style.border_color = Color(0.24, 0.68, 0.85, 0.55)
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(8)
	card_style.content_margin_left = 14
	card_style.content_margin_right = 12
	card_style.content_margin_top = 6
	card_style.content_margin_bottom = 6

	for entry in UPGRADE_CATALOG:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(0, 72)
		card.add_theme_stylebox_override("panel", card_style)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		card.add_child(hbox)

		var info_box := VBoxContainer.new()
		info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_box.alignment = BoxContainer.ALIGNMENT_CENTER
		info_box.add_theme_constant_override("separation", 2)
		hbox.add_child(info_box)

		var title_lbl := Label.new()
		title_lbl.text = entry["name"]
		title_lbl.add_theme_font_size_override("font_size", 16)
		title_lbl.add_theme_color_override("font_color", Color(0.88, 0.98, 1.0, 1.0))
		title_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.07, 0.14, 1.0))
		title_lbl.add_theme_constant_override("outline_size", 3)
		info_box.add_child(title_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = entry["desc"]
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", Color(0.62, 0.86, 0.94, 0.95))
		info_box.add_child(desc_lbl)

		var lvl_lbl := Label.new()
		lvl_lbl.custom_minimum_size = Vector2(110, 0)
		lvl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lvl_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lvl_lbl.add_theme_font_size_override("font_size", 13)
		lvl_lbl.add_theme_color_override("font_color", Color(0.45, 0.98, 0.82, 1.0))
		lvl_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.07, 0.14, 1.0))
		lvl_lbl.add_theme_constant_override("outline_size", 3)
		hbox.add_child(lvl_lbl)

		var buy_btn := TextureButton.new()
		buy_btn.custom_minimum_size = Vector2(148, 60)
		buy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buy_btn.texture_normal = BTN_NORM
		buy_btn.texture_hover = BTN_HOV
		buy_btn.texture_pressed = BTN_PRS
		buy_btn.ignore_texture_size = true
		buy_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		buy_btn.pressed.connect(func(): _on_purchase(entry))
		hbox.add_child(buy_btn)

		var btn_lbl := Label.new()
		btn_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		btn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		btn_lbl.add_theme_font_size_override("font_size", 13)
		btn_lbl.add_theme_color_override("font_color", Color(0.92, 0.99, 1.0, 1.0))
		btn_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.16, 1.0))
		btn_lbl.add_theme_constant_override("outline_size", 3)
		buy_btn.add_child(btn_lbl)

		upgrade_list.add_child(card)
		_rows[entry["id"]] = {
			"lvl_lbl": lvl_lbl,
			"btn": buy_btn,
			"btn_lbl": btn_lbl,
		}


func _on_purchase(entry: Dictionary) -> void:
	if not is_instance_valid(GameState):
		return
	var id: String = entry["id"]
	var lvl := GameState.get_upgrade_level(id)
	var max_lvl := int(entry["max_level"])
	if lvl >= max_lvl:
		_set_feedback("%s sudah mencapai level maksimal!" % entry["name"], Color(1.0, 0.85, 0.4, 1.0))
		return
	var cost := int(entry["base_cost"]) * (lvl + 1)
	if GameState.purchase_upgrade(id, cost, max_lvl):
		_set_feedback("%s ditingkatkan ke Lv %d!" % [entry["name"], lvl + 1], Color(0.45, 1.0, 0.72, 1.0))
	else:
		_set_feedback("Pearls tidak cukup untuk %s!" % entry["name"], Color(1.0, 0.45, 0.45, 1.0))
	_refresh_ui()


func _on_state_updated(_val: int) -> void:
	_refresh_ui()


func _on_upgrade_updated(_id: String, _lvl: int) -> void:
	_refresh_ui()


func _set_feedback(msg: String, color: Color) -> void:
	if feedback_label:
		feedback_label.text = msg
		feedback_label.modulate = color


func _refresh_ui() -> void:
	if not is_instance_valid(GameState):
		return

	var pearls := GameState.currency
	if currency_label:
		currency_label.text = "Abyssal Pearls: %d" % pearls

	for entry in UPGRADE_CATALOG:
		var id: String = entry["id"]
		var row: Dictionary = _rows.get(id, {})
		if row.is_empty():
			continue
		var lvl := GameState.get_upgrade_level(id)
		var max_lvl := int(entry["max_level"])
		var cost := int(entry["base_cost"]) * (lvl + 1)

		var pips := ""
		for i in range(max_lvl):
			pips += "■" if i < lvl else "□"

		var lvl_lbl: Label = row["lvl_lbl"]
		var btn: TextureButton = row["btn"]
		var btn_lbl: Label = row["btn_lbl"]

		lvl_lbl.text = "%s\nLv %d / %d" % [pips, lvl, max_lvl]
		if lvl >= max_lvl:
			btn.disabled = true
			btn.modulate = Color(0.6, 0.7, 0.75, 0.7)
			btn_lbl.text = "MAXED"
		else:
			var can_afford := pearls >= cost
			btn.disabled = not can_afford
			btn.modulate = Color.WHITE if can_afford else Color(0.55, 0.6, 0.65, 0.75)
			btn_lbl.text = "%d PEARLS" % cost


func _close() -> void:
	menu_closed.emit()
	queue_free()
