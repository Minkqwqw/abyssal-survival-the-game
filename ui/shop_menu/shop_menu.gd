extends CanvasLayer

const BTN_NORM: Texture2D = preload("res://ui/main_menu/assets/btn_normal.png")
const BTN_HOV: Texture2D = preload("res://ui/main_menu/assets/btn_hover.png")
const BTN_PRS: Texture2D = preload("res://ui/main_menu/assets/btn_pressed.png")

const ITEM_CATALOG: Array[Dictionary] = [
	{
		"id": "medkit",
		"key": "[1]",
		"name": "Medkit Coral",
		"desc": "Pulihkan +2 HP saat battle",
		"cost": 15,
		"max_stack": 5,
	},
	{
		"id": "shield_cell",
		"key": "[2]",
		"name": "Abyssal Shield Cell",
		"desc": "Perisai kebal sementara selama 3.5 detik",
		"cost": 20,
		"max_stack": 5,
	},
	{
		"id": "speed_stim",
		"key": "[3]",
		"name": "Turbo Fin Stim",
		"desc": "Speed +35% & Fire Rate +30% selama 6 detik",
		"cost": 18,
		"max_stack": 5,
	},
]

const GEAR_CATALOG: Array[Dictionary] = [
	{
		"id": "rapid_trigger",
		"name": "Rapid Trigger Mod",
		"desc": "Kecepatan tembak senjata +12% permanen per level",
		"costs": [30, 50, 75],
		"max_level": 3,
	},
	{
		"id": "abyssal_flippers",
		"name": "Abyssal Flippers",
		"desc": "Kecepatan gerak +25 permanen per level",
		"costs": [25, 45, 70],
		"max_level": 3,
	},
	{
		"id": "dive_suit",
		"name": "Reinforced Dive Suit",
		"desc": "Durasi kebal hit +0.35s/lv (+1 Max HP di Lv 3)",
		"costs": [35, 60, 90],
		"max_level": 3,
	},
]

@onready var close_btn: TextureButton = $CenterRoot/PanelFrame/CloseButton
@onready var pearls_label: Label = $CenterRoot/PanelFrame/PearlBar/PearlsLabel
@onready var items_list: VBoxContainer = $CenterRoot/PanelFrame/ScrollContainer/ContentVBox/ItemsList
@onready var gear_list: VBoxContainer = $CenterRoot/PanelFrame/ScrollContainer/ContentVBox/GearList
@onready var feedback_label: Label = $CenterRoot/PanelFrame/FeedbackLabel

var _item_rows: Dictionary = {}
var _gear_rows: Dictionary = {}


func _ready() -> void:
	if close_btn:
		close_btn.pressed.connect(queue_free)

	if is_instance_valid(GameState):
		if not GameState.currency_changed.is_connected(_on_state_changed):
			GameState.currency_changed.connect(_on_state_changed)
		if GameState.has_signal("shop_inventory_changed") and not GameState.shop_inventory_changed.is_connected(_refresh_ui):
			GameState.shop_inventory_changed.connect(_refresh_ui)

	_build_rows()
	_refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		queue_free()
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

	for item in ITEM_CATALOG:
		var row := _create_shop_row(
			card_style,
			"%s %s" % [item["key"], item["name"]],
			item["desc"],
			func(): _on_buy_item(item)
		)
		items_list.add_child(row["root"])
		_item_rows[item["id"]] = row

	for gear in GEAR_CATALOG:
		var row := _create_shop_row(
			card_style,
			gear["name"],
			gear["desc"],
			func(): _on_buy_gear(gear)
		)
		gear_list.add_child(row["root"])
		_gear_rows[gear["id"]] = row


func _create_shop_row(card_style: StyleBoxFlat, title: String, desc: String, on_buy: Callable) -> Dictionary:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 66)
	panel.add_theme_stylebox_override("panel", card_style)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	panel.add_child(hbox)

	var info_box := VBoxContainer.new()
	info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_box.alignment = BoxContainer.ALIGNMENT_CENTER
	info_box.add_theme_constant_override("separation", 2)
	hbox.add_child(info_box)

	var title_lbl := Label.new()
	title_lbl.text = title
	title_lbl.add_theme_font_size_override("font_size", 15)
	title_lbl.add_theme_color_override("font_color", Color(0.88, 0.98, 1.0, 1.0))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.07, 0.14, 1.0))
	title_lbl.add_theme_constant_override("outline_size", 3)
	info_box.add_child(title_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = desc
	desc_lbl.add_theme_font_size_override("font_size", 12)
	desc_lbl.add_theme_color_override("font_color", Color(0.62, 0.86, 0.94, 0.95))
	info_box.add_child(desc_lbl)

	var status_lbl := Label.new()
	status_lbl.custom_minimum_size = Vector2(96, 0)
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_lbl.add_theme_font_size_override("font_size", 13)
	status_lbl.add_theme_color_override("font_color", Color(0.45, 0.98, 0.82, 1.0))
	status_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.07, 0.14, 1.0))
	status_lbl.add_theme_constant_override("outline_size", 3)
	hbox.add_child(status_lbl)

	var buy_btn := TextureButton.new()
	buy_btn.custom_minimum_size = Vector2(148, 58)
	buy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy_btn.texture_normal = BTN_NORM
	buy_btn.texture_hover = BTN_HOV
	buy_btn.texture_pressed = BTN_PRS
	buy_btn.ignore_texture_size = true
	buy_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	buy_btn.pressed.connect(on_buy)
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

	return {
		"root": panel,
		"status": status_lbl,
		"button": buy_btn,
		"btn_lbl": btn_lbl,
	}


func _on_buy_item(item: Dictionary) -> void:
	if not is_instance_valid(GameState):
		return
	var ok := GameState.buy_item(item["id"], int(item["cost"]), int(item["max_stack"]))
	if ok:
		_set_feedback("Berhasil membeli %s! Gunakan %s saat battle." % [item["name"], item["key"]], Color(0.45, 1.0, 0.72, 1.0))
	else:
		var cur := GameState.get_item_count(item["id"])
		if cur >= int(item["max_stack"]):
			_set_feedback("Stok %s sudah penuh!" % item["name"], Color(1.0, 0.85, 0.4, 1.0))
		else:
			_set_feedback("Pearls tidak cukup untuk membeli %s!" % item["name"], Color(1.0, 0.45, 0.45, 1.0))
	_refresh_ui()


func _on_buy_gear(gear: Dictionary) -> void:
	if not is_instance_valid(GameState):
		return
	var lvl := GameState.get_gear_level(gear["id"])
	var max_lvl := int(gear["max_level"])
	if lvl >= max_lvl:
		_set_feedback("%s sudah level maksimal!" % gear["name"], Color(1.0, 0.85, 0.4, 1.0))
		return
	var costs: Array = gear["costs"]
	var cost := int(costs[mini(lvl, costs.size() - 1)])
	var ok := GameState.buy_gear(gear["id"], cost, max_lvl)
	if ok:
		_set_feedback("%s ditingkatkan ke Lv %d!" % [gear["name"], lvl + 1], Color(0.45, 1.0, 0.72, 1.0))
	else:
		_set_feedback("Pearls tidak cukup untuk %s!" % gear["name"], Color(1.0, 0.45, 0.45, 1.0))
	_refresh_ui()


func _set_feedback(msg: String, color: Color) -> void:
	if feedback_label:
		feedback_label.text = msg
		feedback_label.modulate = color


func _on_state_changed(_val: int) -> void:
	_refresh_ui()


func _refresh_ui() -> void:
	var pearls := GameState.currency if is_instance_valid(GameState) else 0
	if pearls_label:
		pearls_label.text = "Abyssal Pearls: %d" % pearls

	for item in ITEM_CATALOG:
		var id: String = item["id"]
		var row: Dictionary = _item_rows.get(id, {})
		if row.is_empty():
			continue
		var cur := GameState.get_item_count(id) if is_instance_valid(GameState) else 0
		var max_s := int(item["max_stack"])
		var cost := int(item["cost"])
		var status_lbl: Label = row["status"]
		var btn: TextureButton = row["button"]
		var btn_lbl: Label = row["btn_lbl"]
		status_lbl.text = "Stok: %d / %d" % [cur, max_s]
		if cur >= max_s:
			btn.disabled = true
			btn.modulate = Color(0.6, 0.7, 0.75, 0.7)
			btn_lbl.text = "FULL"
		else:
			var can_afford := pearls >= cost
			btn.disabled = not can_afford
			btn.modulate = Color.WHITE if can_afford else Color(0.55, 0.6, 0.65, 0.75)
			btn_lbl.text = "%d PEARLS" % cost

	for gear in GEAR_CATALOG:
		var id: String = gear["id"]
		var row: Dictionary = _gear_rows.get(id, {})
		if row.is_empty():
			continue
		var lvl := GameState.get_gear_level(id) if is_instance_valid(GameState) else 0
		var max_l := int(gear["max_level"])
		var costs: Array = gear["costs"]
		var status_lbl: Label = row["status"]
		var btn: TextureButton = row["button"]
		var btn_lbl: Label = row["btn_lbl"]
		status_lbl.text = "Lv %d / %d" % [lvl, max_l]
		if lvl >= max_l:
			btn.disabled = true
			btn.modulate = Color(0.6, 0.7, 0.75, 0.7)
			btn_lbl.text = "MAXED"
		else:
			var cost := int(costs[mini(lvl, costs.size() - 1)])
			var can_afford := pearls >= cost
			btn.disabled = not can_afford
			btn.modulate = Color.WHITE if can_afford else Color(0.55, 0.6, 0.65, 0.75)
			btn_lbl.text = "%d PEARLS" % cost
