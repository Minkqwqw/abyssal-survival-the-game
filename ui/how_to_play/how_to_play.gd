extends CanvasLayer

signal menu_closed

const PAGES: Array[Dictionary] = [
	{
		"tab": "KONTROL",
		"title": "KONTROL DASAR",
		"sections": [
			{
				"head": "Gerak & Menghindar",
				"body": "• [W A S D] — Bergerak 4 arah.\n• [SPACE] — Hydro Dash (kebal serangan & menembus musuh).",
			},
			{
				"head": "Bidikan & Senjata",
				"body": "• [Mouse + Klik Kiri] — Bidik & tembak (Laser: tahan klik hingga 3 detik).\n• [R] — Reload manual   •   [Q] — Tukar Primary / Secondary.",
			},
			{
				"head": "Interaksi & Menu",
				"body": "• [E] — Interaksi Lift, Battle Shop, Upgrade Station, & Pintu Keluar.\n• [TAB] — Profile & Inventory (di Lobby)   •   [ESC] — Pause / Tutup menu.",
			},
		],
	},
	{
		"tab": "SENJATA",
		"title": "PELURU & SENJATA",
		"sections": [
			{
				"head": "Sistem Amunisi & Upgrade Kapasitas Peluru",
				"body": "• Pistol: Mag 7 — Peluru cadangan ∞ (gratis).\n• SMG: +30 peluru/beli (Mag 30→45 | Maks 240→270 di Lv.5).\n• Shotgun: +8 peluru/beli (Mag 8→12 | Maks 32→48 di Lv.5).\n• Sniper: +5 peluru/beli (Mag 5→10 | Maks 30→40 di Lv.5).\n• Bazooka: +1 peluru/beli (Mag 1 | Maks 12→18 di Lv.5).",
			},
			{
				"head": "Photon Laser (Charge & Overheat)",
				"body": "• Tidak memakai peluru. Tahan klik hingga 3 detik untuk damage & lebar sinar lebih besar.\n• Dipakai terus-menerus memicu Overheat (cooldown 12 detik).",
			},
			{
				"head": "Peluru Tidak Reset Antar-Stage",
				"body": "• Wajib beli peluru terlebih dahulu di Battle Shop sebelum masuk Stage!\n• Saat selesai Stage atau kembali ke Lobby, peluru TIDAK reset/terisi gratis — jumlahnya tersisa murni sesuai pemakaianmu.",
			},
		],
	},
	{
		"tab": "BATTLE",
		"title": "STAGE, MUSUH & BOSS",
		"sections": [
			{
				"head": "5 Level Kedalaman (-200m s/d -2.000m)",
				"body": "• Masuk Lift di utara Lobby untuk memilih Level.\n• Tiap Level berisi 3 Stage: Stage 1–2 wave musuh, Stage 3 Boss Fight.",
			},
			{
				"head": "HP Kritis & Damage",
				"body": "• Tepi layar menyala merah berdenyut saat HP kritis (1 HP atau ≤ 30%).\n• Musuh menampilkan HP bar serta angka damage saat terkena serangan.",
			},
			{
				"head": "Boss Fase 2 (ENRAGE)",
				"body": "• Di 50% HP (atau saat 1 Twin Boss tumbang), Boss masuk Fase 2 lewat cutscene transisi singkat.\n• Boss bergerak lebih cepat dengan pola serangan lebih ganas — tetap jaga jarak dan manfaatkan Hydro Dash.",
			},
		],
	},
	{
		"tab": "SHOP & GEAR",
		"title": "SHOP, INVENTORY & UPGRADE",
		"sections": [
			{
				"head": "1. Battle Shop (Kanan Lobby)",
				"body": "• Koleksi 6 senjata unik (1 gratis + 5 di Shop), stok Amunisi Peluru (Shotgun/SMG/Sniper/Bazooka), serta Item Pasif (Battle Gear) memakai Abyssal Pearls.",
			},
			{
				"head": "2. Profile & Inventory [TAB]",
				"body": "• Atur Senjata Primary & Secondary, lalu pasang maksimal 2 Item Pasif aktif.",
			},
			{
				"head": "3. Upgrade Station (Kiri Lobby)",
				"body": "• Tingkatkan level Senjata (menambah Damage, ukuran Magasin, & Maks Peluru) dan status karakter hingga Lv 5.",
			},
		],
	},
	{
		"tab": "DIFFICULTY",
		"title": "TINGKAT KESULITAN",
		"sections": [
			{
				"head": "Pilihan Mode",
				"body": "• NORMAL — HP x1.0  |  DMG x1.0  |  Speed x1.0 (Seimbang).\n• HARD — HP x1.5  |  DMG x1.5  |  Speed x1.15 (Menantang).\n• NIGHTMARE — HP x2.0  |  DMG x2.0  |  Speed x1.3 (Ekstrem).",
			},
			{
				"head": "Terkunci Per Save Slot",
				"body": "• Difficulty dipilih saat membuat Save Slot baru dan tidak bisa diubah.\n• Buat Save Slot baru jika ingin bermain di tingkat kesulitan lain.",
			},
		],
	},
]

@onready var close_btn: TextureButton = $CenterRoot/PanelFrame/CloseButton
@onready var tabs_row: HBoxContainer = $CenterRoot/PanelFrame/TabsRow
@onready var page_title_lbl: Label = $CenterRoot/PanelFrame/PageTitleLabel
@onready var sections_box: VBoxContainer = $CenterRoot/PanelFrame/ScrollContainer/SectionsBox
@onready var prev_btn: Button = $CenterRoot/PanelFrame/FooterRow/PrevButton
@onready var page_indicator_lbl: Label = $CenterRoot/PanelFrame/FooterRow/PageIndicatorLabel
@onready var next_btn: Button = $CenterRoot/PanelFrame/FooterRow/NextButton

var _current_page: int = 0
var _tab_buttons: Array[Button] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if close_btn:
		close_btn.pressed.connect(_close)
		close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		close_btn.mouse_entered.connect(func(): close_btn.modulate = Color(1.18, 1.24, 1.28, 1.0))
		close_btn.mouse_exited.connect(func(): close_btn.modulate = Color.WHITE)
		close_btn.button_down.connect(func(): close_btn.modulate = Color(0.86, 0.90, 0.95, 1.0))
		close_btn.button_up.connect(func(): close_btn.modulate = Color(1.18, 1.24, 1.28, 1.0))
	if prev_btn:
		prev_btn.pressed.connect(func(): _show_page(posmod(_current_page - 1, PAGES.size())))
		_style_nav_btn(prev_btn)
	if next_btn:
		next_btn.pressed.connect(func(): _show_page(posmod(_current_page + 1, PAGES.size())))
		_style_nav_btn(next_btn)

	_build_tabs()
	_show_page(0)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_left"):
		_show_page(posmod(_current_page - 1, PAGES.size()))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		_show_page(posmod(_current_page + 1, PAGES.size()))
		get_viewport().set_input_as_handled()


func _style_nav_btn(btn: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.06, 0.19, 0.28, 0.95)
	normal.border_color = Color(0.36, 0.86, 0.96, 0.85)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(8)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.10, 0.30, 0.42, 0.98)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", normal)
	btn.add_theme_color_override("font_color", Color(0.94, 0.99, 1.0, 1.0))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _build_tabs() -> void:
	if tabs_row == null:
		return
	for child in tabs_row.get_children():
		child.queue_free()
	_tab_buttons.clear()

	for i in range(PAGES.size()):
		var btn := Button.new()
		btn.text = String(PAGES[i]["tab"])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 48)
		btn.add_theme_font_size_override("font_size", 18)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(_show_page.bind(i))
		tabs_row.add_child(btn)
		_tab_buttons.append(btn)


func _show_page(idx: int) -> void:
	_current_page = clampi(idx, 0, PAGES.size() - 1)
	var page: Dictionary = PAGES[_current_page]

	if page_title_lbl:
		page_title_lbl.text = String(page["title"])
	if page_indicator_lbl:
		page_indicator_lbl.text = "Halaman %d / %d" % [_current_page + 1, PAGES.size()]

	for i in range(_tab_buttons.size()):
		var b := _tab_buttons[i]
		var active := (i == _current_page)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.10, 0.36, 0.48, 0.96) if active else Color(0.04, 0.11, 0.19, 0.88)
		sb.border_color = Color(0.45, 0.96, 1.0, 1.0) if active else Color(0.22, 0.56, 0.72, 0.65)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		var sb_hover := sb.duplicate() as StyleBoxFlat
		if not active:
			sb_hover.bg_color = Color(0.08, 0.22, 0.34, 0.94)
			sb_hover.border_color = Color(0.38, 0.84, 0.96, 0.90)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb_hover)
		b.add_theme_stylebox_override("pressed", sb_hover)
		b.add_theme_stylebox_override("focus", sb)
		b.add_theme_color_override("font_color", Color(0.98, 1.0, 1.0, 1.0) if active else Color(0.72, 0.88, 0.96, 0.92))
		b.add_theme_color_override("font_hover_color", Color(0.98, 1.0, 1.0, 1.0))

	if sections_box == null:
		return
	for child in sections_box.get_children():
		child.queue_free()

	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.03, 0.09, 0.16, 0.90)
	card_style.border_color = Color(0.26, 0.72, 0.88, 0.72)
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(10)
	card_style.content_margin_left = 20
	card_style.content_margin_right = 20
	card_style.content_margin_top = 14
	card_style.content_margin_bottom = 14

	var sections: Array = page["sections"]
	for sec in sections:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", card_style)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 8)
		card.add_child(vbox)

		var head := Label.new()
		head.text = String(sec["head"])
		head.add_theme_font_size_override("font_size", 22)
		head.add_theme_color_override("font_color", Color(0.46, 0.98, 0.92, 1.0))
		head.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.12, 1.0))
		head.add_theme_constant_override("outline_size", 4)
		vbox.add_child(head)

		var body := Label.new()
		body.text = String(sec["body"])
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_font_size_override("font_size", 18)
		body.add_theme_color_override("font_color", Color(0.88, 0.96, 1.0, 0.98))
		vbox.add_child(body)

		sections_box.add_child(card)


func _close() -> void:
	if is_instance_valid(SfxManager):
		SfxManager.play("ui_close", -12.0, 0.96, 1.04)
	menu_closed.emit()
	queue_free()
