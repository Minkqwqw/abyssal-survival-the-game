extends Control

const CONFIRM_DIALOG := preload("res://ui/common/confirm_dialog.gd")
const TEX_BTN_NORM: Texture2D = preload("res://ui/main_menu/assets/btn_normal.png")
const TEX_BTN_HOV: Texture2D = preload("res://ui/main_menu/assets/btn_hover.png")
const TEX_BTN_PRS: Texture2D = preload("res://ui/main_menu/assets/btn_pressed.png")
const TEX_PEARL: Texture2D = preload("res://ui/main_menu/assets/pearl_orb.png")

const DIFFICULTY_LIST: Array[int] = [
	GameState.Difficulty.NORMAL,
	GameState.Difficulty.HARD,
	GameState.Difficulty.NIGHTMARE,
]

@onready var bg_secondary: TextureRect = $BgSecondary
@onready var main_frame: Control = $MainFrame
@onready var header_label: Label = $MainFrame/HeaderLabel
@onready var sub_header_label: Label = $MainFrame/SubHeaderLabel
@onready var back_button: Button = $MainFrame/BackButton
@onready var banner_border: Line2D = $MainFrame/StepBanner/BannerBorder
@onready var banner_label: Label = $MainFrame/StepBanner/BannerLabel
@onready var slot_cards_container: HBoxContainer = $MainFrame/SlotCardsContainer
@onready var difficulty_cards_container: HBoxContainer = $MainFrame/DifficultyCardsContainer
@onready var footer_notice_label: Label = $MainFrame/FooterNoticeLabel
@onready var fade_rect: ColorRect = $FadeRect

var _pending_new_slot: int = -1
var _active_confirm_dialog: Node = null
var _transitioning: bool = false


func _ready() -> void:
	var menu_bgm := get_node_or_null("MenuBGM") as AudioStreamPlayer
	if is_instance_valid(BgmManager):
		var bgm_path := SaveManager.get_menu_bgm_path() if (is_instance_valid(SaveManager) and SaveManager.has_method("get_menu_bgm_path")) else ""
		var vol_db := menu_bgm.volume_db if menu_bgm else -14.0
		if not bgm_path.is_empty() and ResourceLoader.exists(bgm_path):
			var stream := load(bgm_path) as AudioStream
			if stream != null:
				if menu_bgm:
					menu_bgm.stop()
				BgmManager.play_bgm(stream, vol_db)
			elif menu_bgm:
				BgmManager.play_from_node(menu_bgm)
		elif menu_bgm:
			BgmManager.play_from_node(menu_bgm)

	_apply_bg_theme()
	_style_flat_button(back_button, Color(0.06, 0.14, 0.22, 0.95), Color(0.35, 0.82, 0.96, 0.85))
	back_button.pressed.connect(_on_back_pressed)

	_show_slot_selection()
	_fit_main_frame_to_viewport()
	if get_viewport() and not get_viewport().size_changed.is_connected(_fit_main_frame_to_viewport):
		get_viewport().size_changed.connect(_fit_main_frame_to_viewport)

	if fade_rect:
		fade_rect.color.a = 1.0
		var tween := create_tween()
		tween.tween_property(fade_rect, "color:a", 0.0, 0.35)


func _fit_main_frame_to_viewport() -> void:
	if main_frame == null or get_viewport() == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var s := minf(1.0, minf((vp.x - 32.0) / 1720.0, (vp.y - 32.0) / 920.0))
	main_frame.pivot_offset = main_frame.size * 0.5
	main_frame.scale = Vector2(s, s)


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning or (_active_confirm_dialog and is_instance_valid(_active_confirm_dialog)):
		return
	if event.is_action_pressed("ui_cancel"):
		_on_back_pressed()
		get_viewport().set_input_as_handled()


func _apply_bg_theme() -> void:
	var idx := SaveManager.menu_bg_theme if is_instance_valid(SaveManager) else 0
	if bg_secondary:
		bg_secondary.modulate.a = 1.0 if idx == 1 else 0.0


func _get_difficulty_accent(diff: int) -> Color:
	match diff:
		GameState.Difficulty.HARD:
			return Color(1.0, 0.78, 0.32, 1.0)
		GameState.Difficulty.NIGHTMARE:
			return Color(1.0, 0.38, 0.38, 1.0)
		_:
			return Color(0.32, 0.92, 0.82, 1.0)


func _style_flat_button(btn: Button, bg: Color, border: Color) -> void:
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

	var prs := norm.duplicate() as StyleBoxFlat
	prs.bg_color = bg.darkened(0.1)

	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", prs)
	btn.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0, 1.0))


func _create_textured_action_button(label_text: String, font_size: int = 20) -> TextureButton:
	var btn := TextureButton.new()
	btn.texture_normal = TEX_BTN_NORM
	btn.texture_hover = TEX_BTN_HOV
	btn.texture_pressed = TEX_BTN_PRS
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_SCALE
	btn.custom_minimum_size = Vector2(360, 86)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var lbl := Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.text = label_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", Color(0.94, 0.99, 1.0, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.16, 1.0))
	lbl.add_theme_constant_override("outline_size", 5)
	btn.add_child(lbl)
	return btn


# ============================================================
# STEP 1: SAVE SLOT SELECTION
# ============================================================

func _show_slot_selection() -> void:
	_pending_new_slot = -1

	header_label.text = "PILIH SAVE SLOT"
	sub_header_label.text = "Pilih slot penyimpanan untuk melanjutkan progres atau memulai petualangan baru"
	back_button.text = "Kembali ke Menu [ESC]"
	banner_label.text = "LANGKAH 1 / 2  •  Pilih Save Slot (3 Slot Tersedia)"
	banner_label.add_theme_color_override("font_color", Color(0.8, 0.96, 1.0, 0.96))
	banner_border.default_color = Color(0.25, 0.62, 0.88, 0.72)
	footer_notice_label.text = "Difficulty dipilih saat membuat save file baru dan terkunci permanen untuk slot tersebut. Untuk mengganti difficulty, buat save file baru."

	slot_cards_container.visible = true
	difficulty_cards_container.visible = false
	_rebuild_slot_cards()


func _rebuild_slot_cards() -> void:
	for child in slot_cards_container.get_children():
		child.queue_free()

	var max_slots := SaveManager.MAX_SLOTS if is_instance_valid(SaveManager) else 3
	for slot_idx in range(1, max_slots + 1):
		var summary: Dictionary = SaveManager.get_slot_summary(slot_idx) if is_instance_valid(SaveManager) else {"slot": slot_idx, "exists": false}
		slot_cards_container.add_child(_build_slot_card(slot_idx, summary))


func _build_slot_card(slot_idx: int, summary: Dictionary) -> Panel:
	var exists: bool = bool(summary.get("exists", false))
	var diff: int = int(summary.get("difficulty", GameState.Difficulty.NORMAL))
	var accent: Color = _get_difficulty_accent(diff) if exists else Color(0.32, 0.66, 0.82, 0.85)

	var card := Panel.new()
	card.custom_minimum_size = Vector2(480, 580)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.06, 0.11, 0.96)
	card.add_child(bg)

	var accent_bar := ColorRect.new()
	accent_bar.position = Vector2(4, 4)
	accent_bar.size = Vector2(472, 14)
	accent_bar.color = accent
	card.add_child(accent_bar)

	var border := Line2D.new()
	border.points = PackedVector2Array([Vector2(2, 2), Vector2(478, 2), Vector2(478, 578), Vector2(2, 578)])
	border.closed = true
	border.width = 3.0
	border.default_color = accent
	card.add_child(border)

	var slot_title := Label.new()
	slot_title.position = Vector2(24, 34)
	slot_title.size = Vector2(432, 44)
	slot_title.text = "SAVE SLOT %d" % slot_idx
	slot_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slot_title.add_theme_font_size_override("font_size", 32)
	slot_title.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0, 1.0))
	slot_title.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.16, 1.0))
	slot_title.add_theme_constant_override("outline_size", 4)
	card.add_child(slot_title)

	var badge_box := PanelContainer.new()
	badge_box.position = Vector2(36, 90)
	badge_box.size = Vector2(408, 46)
	var badge_sb := StyleBoxFlat.new()
	badge_sb.bg_color = Color(accent.r * 0.18, accent.g * 0.18, accent.b * 0.22, 0.92) if exists else Color(0.05, 0.10, 0.16, 0.9)
	badge_sb.border_color = accent
	badge_sb.set_border_width_all(2)
	badge_sb.set_corner_radius_all(6)
	badge_box.add_theme_stylebox_override("panel", badge_sb)
	card.add_child(badge_box)

	var badge_lbl := Label.new()
	badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_lbl.add_theme_font_size_override("font_size", 18)
	if exists:
		var d_name := String(summary.get("difficulty_name", "NORMAL"))
		badge_lbl.text = "KESULITAN: %s  [TERKUNCI]" % d_name
		badge_lbl.add_theme_color_override("font_color", accent)
	else:
		badge_lbl.text = "SLOT KOSONG"
		badge_lbl.add_theme_color_override("font_color", Color(0.68, 0.86, 0.96, 0.92))
	badge_box.add_child(badge_lbl)

	# Content area
	var info_box := PanelContainer.new()
	info_box.position = Vector2(32, 154)
	info_box.size = Vector2(416, 232)
	var info_sb := StyleBoxFlat.new()
	info_sb.bg_color = Color(0.02, 0.05, 0.09, 0.88)
	info_sb.border_color = Color(0.22, 0.52, 0.72, 0.52)
	info_sb.set_border_width_all(1)
	info_sb.set_corner_radius_all(8)
	info_sb.content_margin_left = 20
	info_sb.content_margin_right = 20
	info_sb.content_margin_top = 18
	info_sb.content_margin_bottom = 18
	info_box.add_theme_stylebox_override("panel", info_sb)
	card.add_child(info_box)

	if exists:
		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 14)
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		info_box.add_child(vbox)

		var total_lvls := StageManager.TOTAL_LEVELS if is_instance_valid(StageManager) else 5
		var floor_lbl := Label.new()
		floor_lbl.text = "Level Terbuka:  %d / %d" % [int(summary.get("unlocked_floors", 1)), total_lvls]
		floor_lbl.add_theme_font_size_override("font_size", 21)
		floor_lbl.add_theme_color_override("font_color", Color(0.86, 0.96, 1.0, 1.0))
		vbox.add_child(floor_lbl)

		var pearl_row := HBoxContainer.new()
		pearl_row.add_theme_constant_override("separation", 10)
		var pearl_icon := TextureRect.new()
		pearl_icon.texture = TEX_PEARL
		pearl_icon.custom_minimum_size = Vector2(28, 28)
		pearl_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pearl_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pearl_row.add_child(pearl_icon)

		var pearl_lbl := Label.new()
		pearl_lbl.text = "Abyssal Pearls:  %d" % int(summary.get("currency", 0))
		pearl_lbl.add_theme_font_size_override("font_size", 21)
		pearl_lbl.add_theme_color_override("font_color", Color(0.55, 0.98, 1.0, 1.0))
		pearl_row.add_child(pearl_lbl)
		vbox.add_child(pearl_row)

		var arsenal_lbl := Label.new()
		arsenal_lbl.text = "Senjata: %d   |   Battle Gear: %d" % [
			int(summary.get("weapon_count", 1)),
			int(summary.get("gear_count", 0))
		]
		arsenal_lbl.add_theme_font_size_override("font_size", 19)
		arsenal_lbl.add_theme_color_override("font_color", Color(0.76, 0.90, 0.98, 0.95))
		vbox.add_child(arsenal_lbl)

		var saved_lbl := Label.new()
		saved_lbl.text = "Terakhir Disimpan:\n%s" % String(summary.get("last_saved", "-"))
		saved_lbl.add_theme_font_size_override("font_size", 16)
		saved_lbl.add_theme_color_override("font_color", Color(0.56, 0.74, 0.86, 0.9))
		vbox.add_child(saved_lbl)

		# Primary button: LANJUTKAN
		var load_btn := _create_textured_action_button("LANJUTKAN", 24)
		load_btn.position = Vector2(60, 408)
		load_btn.size = Vector2(360, 86)
		load_btn.pressed.connect(_on_load_slot_pressed.bind(slot_idx))
		card.add_child(load_btn)

		# Secondary button: HAPUS SAVE (via ConfirmDialog)
		var del_btn := Button.new()
		del_btn.position = Vector2(90, 506)
		del_btn.size = Vector2(300, 46)
		del_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		del_btn.text = "HAPUS SAVE"
		del_btn.add_theme_font_size_override("font_size", 18)
		_style_flat_button(
			del_btn,
			Color(0.14, 0.06, 0.08, 0.88),
			Color(0.76, 0.30, 0.34, 0.72)
		)
		del_btn.pressed.connect(_on_delete_slot_pressed.bind(slot_idx))
		card.add_child(del_btn)
	else:
		var empty_lbl := Label.new()
		empty_lbl.text = "Belum ada progres tersimpan.\n\nKlik tombol di bawah untuk\nmemilih tingkat kesulitan dan\nmemulai petualangan baru."
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", 20)
		empty_lbl.add_theme_color_override("font_color", Color(0.72, 0.88, 0.96, 0.9))
		info_box.add_child(empty_lbl)

		var new_btn := _create_textured_action_button("BUAT SAVE BARU", 24)
		new_btn.position = Vector2(60, 426)
		new_btn.size = Vector2(360, 92)
		new_btn.pressed.connect(_on_new_slot_pressed.bind(slot_idx))
		card.add_child(new_btn)

	return card


func _on_new_slot_pressed(slot_idx: int) -> void:
	if _transitioning:
		return
	_show_difficulty_selection(slot_idx)


func _on_load_slot_pressed(slot_idx: int) -> void:
	if _transitioning:
		return
	if is_instance_valid(SaveManager) and SaveManager.load_slot(slot_idx):
		_enter_game()


func _on_delete_slot_pressed(slot_idx: int) -> void:
	if _transitioning or (_active_confirm_dialog and is_instance_valid(_active_confirm_dialog)):
		return
	_active_confirm_dialog = CONFIRM_DIALOG.show_dialog(
		self,
		"HAPUS SAVE SLOT %d?" % slot_idx,
		"Seluruh progres, senjata, dan Abyssal Pearls pada Save Slot %d akan dihapus permanen.\nApakah kamu yakin?" % slot_idx,
		func():
			if is_instance_valid(SaveManager):
				SaveManager.delete_slot(slot_idx)
			_rebuild_slot_cards(),
		"HAPUS",
		"BATAL",
		true
	)


# ============================================================
# STEP 2: DIFFICULTY SELECTION (NEW SAVE ONLY)
# ============================================================

func _show_difficulty_selection(slot_idx: int) -> void:
	_pending_new_slot = slot_idx

	header_label.text = "PILIH TINGKAT KESULITAN"
	sub_header_label.text = "Menyiapkan Save Slot %d  •  Tentukan tingkat kesulitan petualanganmu" % slot_idx
	back_button.text = "Kembali ke Slot [ESC]"
	banner_label.text = "LANGKAH 2 / 2  •  PERHATIAN: Tingkat kesulitan akan TERKUNCI PERMANEN pada Save Slot %d!" % slot_idx
	banner_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.48, 1.0))
	banner_border.default_color = Color(1.0, 0.76, 0.30, 0.88)
	footer_notice_label.text = "Pemain tidak dapat mengubah tingkat kesulitan setelah dipilih. Untuk menggantinya di kemudian hari, buat save file baru dan mulai progres dari awal."

	slot_cards_container.visible = false
	difficulty_cards_container.visible = true
	_rebuild_difficulty_cards()


func _rebuild_difficulty_cards() -> void:
	for child in difficulty_cards_container.get_children():
		child.queue_free()

	for diff in DIFFICULTY_LIST:
		difficulty_cards_container.add_child(_build_difficulty_card(diff))


func _build_difficulty_card(diff: int) -> Panel:
	var accent := _get_difficulty_accent(diff)
	var meta: Dictionary = GameState.DIFFICULTY_META.get(diff, {})
	var d_name := String(meta.get("name", "NORMAL"))
	var d_short := String(meta.get("short_desc", ""))
	var d_desc := String(meta.get("desc", ""))

	var card := Panel.new()
	card.custom_minimum_size = Vector2(480, 580)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.06, 0.11, 0.96)
	card.add_child(bg)

	var accent_bar := ColorRect.new()
	accent_bar.position = Vector2(4, 4)
	accent_bar.size = Vector2(472, 14)
	accent_bar.color = accent
	card.add_child(accent_bar)

	var border := Line2D.new()
	border.points = PackedVector2Array([Vector2(2, 2), Vector2(478, 2), Vector2(478, 578), Vector2(2, 578)])
	border.closed = true
	border.width = 3.0
	border.default_color = accent
	card.add_child(border)

	var title_lbl := Label.new()
	title_lbl.position = Vector2(24, 34)
	title_lbl.size = Vector2(432, 48)
	title_lbl.text = d_name
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 36)
	title_lbl.add_theme_color_override("font_color", accent)
	title_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.16, 1.0))
	title_lbl.add_theme_constant_override("outline_size", 5)
	card.add_child(title_lbl)

	var short_lbl := Label.new()
	short_lbl.position = Vector2(24, 86)
	short_lbl.size = Vector2(432, 32)
	short_lbl.text = d_short
	short_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	short_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	short_lbl.add_theme_font_size_override("font_size", 17)
	short_lbl.add_theme_color_override("font_color", Color(0.86, 0.96, 1.0, 0.96))
	card.add_child(short_lbl)

	# Stats box
	var stats_box := PanelContainer.new()
	stats_box.position = Vector2(32, 136)
	stats_box.size = Vector2(416, 124)
	var stats_sb := StyleBoxFlat.new()
	stats_sb.bg_color = Color(0.02, 0.05, 0.09, 0.9)
	stats_sb.border_color = Color(accent.r, accent.g, accent.b, 0.55)
	stats_sb.set_border_width_all(1)
	stats_sb.set_corner_radius_all(8)
	stats_sb.content_margin_left = 20
	stats_sb.content_margin_right = 20
	stats_sb.content_margin_top = 14
	stats_sb.content_margin_bottom = 14
	stats_box.add_theme_stylebox_override("panel", stats_sb)
	card.add_child(stats_box)

	var stats_lbl := Label.new()
	stats_lbl.text = (
		"Darah (HP) Musuh & Boss:  x%s\n"
		+ "Damage Musuh & Boss:      x%s\n"
		+ "Kecepatan Musuh & Boss:   x%s"
	) % [
		str(meta.get("hp", 1.0)),
		str(meta.get("damage", 1.0)),
		str(meta.get("speed", 1.0)),
	]
	stats_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stats_lbl.add_theme_font_size_override("font_size", 19)
	stats_lbl.add_theme_color_override("font_color", Color(0.84, 0.95, 1.0, 0.98))
	stats_box.add_child(stats_lbl)

	# Description label
	var desc_lbl := Label.new()
	desc_lbl.position = Vector2(34, 282)
	desc_lbl.size = Vector2(412, 146)
	desc_lbl.text = d_desc
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 18)
	desc_lbl.add_theme_color_override("font_color", Color(0.76, 0.90, 0.98, 0.92))
	card.add_child(desc_lbl)

	var start_btn := _create_textured_action_button("MULAI (%s)" % d_name, 23)
	start_btn.position = Vector2(60, 452)
	start_btn.size = Vector2(360, 92)
	start_btn.pressed.connect(_on_difficulty_confirmed.bind(diff))
	card.add_child(start_btn)

	return card


func _on_difficulty_confirmed(diff: int) -> void:
	if _transitioning or _pending_new_slot < 1:
		return
	if is_instance_valid(SaveManager) and SaveManager.create_new_slot(_pending_new_slot, diff):
		_enter_game()


# ============================================================
# NAVIGATION
# ============================================================

func _on_back_pressed() -> void:
	if _transitioning:
		return
	if _pending_new_slot >= 1:
		_show_slot_selection()
		return
	_transitioning = true
	if fade_rect:
		var tween := create_tween()
		tween.tween_property(fade_rect, "color:a", 1.0, 0.25)
		await tween.finished
	if is_instance_valid(StageManager):
		StageManager.open_main_menu()
	else:
		get_tree().change_scene_to_file("res://ui/main_menu/main_menu.tscn")


func _enter_game() -> void:
	if _transitioning:
		return
	_transitioning = true
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_confirm", -9.0, 1.0, 1.0)
	if fade_rect:
		var tween := create_tween()
		tween.tween_property(fade_rect, "color:a", 1.0, 0.3)
		await tween.finished
	if is_instance_valid(StageManager):
		if is_instance_valid(GameState) and not GameState.prologue_completed and StageManager.has_method("open_prologue"):
			StageManager.open_prologue()
		else:
			StageManager.return_to_lobby()
	else:
		get_tree().change_scene_to_file("res://hub/hub.tscn")
