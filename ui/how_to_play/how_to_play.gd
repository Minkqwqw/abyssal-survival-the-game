extends CanvasLayer

signal menu_closed

const PAGES: Array[Dictionary] = [
	{
		"tab": "KONTROL",
		"title": "KONTROL DASAR PENYELAM",
		"sections": [
			{"head": "Pergerakan & Menghindar", "body": "• [W A S D] — Bergerak ke 4 arah di arena bawah laut.\n• [SPACE] — Hydro Dash: melesat cepat, kebal serangan, dan menembus musuh selama dash.\n• Berjalan mundur (backpedal) sambil membidik membuat gerakan sedikit lebih lambat."},
			{"head": "Bidikan & Persenjataan", "body": "• [Mouse / Crosshair] — Arahkan kursor crosshair untuk membidik target secara presisi.\n• [Klik Kiri] — Menembakkan senjata aktif (tahan untuk tembakan beruntun).\n• [Q] — Tukar cepat antara Senjata Utama (Primary) dan Senjata Cadangan (Secondary)."},
			{"head": "Interaksi & Menu", "body": "• [E] — Berinteraksi di Lobby (Lift Lab, Battle Shop, Upgrade Station) & Exit Door.\n• [I] — Buka halaman Profile & Inventory saat berada di Lobby untuk mengatur senjata dan gear.\n• [ESC] — Buka Pause / Lobby Menu atau tutup jendela aktif."},
		],
	},
	{
		"tab": "PERTEMPURAN",
		"title": "ALUR STAGE, MUSUH & BOSS",
		"sections": [
			{"head": "Struktur 5 Level Kedalaman", "body": "• Masuki Lift Laboratorium di utara Lobby untuk memilih Level (Kedalaman -200m hingga -2.000m).\n• Setiap Level terdiri dari 3 Stage: Stage 1 & 2 adalah pertempuran wave, Stage 3 adalah Boss Fight.\n• Lewati garis pemicu kuning di arena untuk memulai pertempuran. Gelombang musuh baru muncul setiap 6–8 detik."},
			{"head": "Peringatan Darah Sekarat", "body": "• Saat HP kamu kritis (1 HP atau <= 30%), tepi kamera akan menyala AURA MERAH berdenyut.\n• Segera hindari serangan menggunakan Hydro Dash [SPACE] dan jaga jarak dari musuh!"},
			{"head": "Boss Fase 2 & Status IMMUNE", "body": "• Ketika HP Boss turun mencapai 50%, Boss akan bergerak ke tengah arena untuk masuk ke FASE 2.\n• Selama transisi Fase 2, Boss berstatus IMMUNE (KEBAL) — ditandai perisai emas & banner peringatan.\n• Simpan seranganmu, jauhi zona bahaya, lalu serang kembali begitu perisai kebalnya menghilang!"},
		],
	},
	{
		"tab": "SHOP & UPGRADE",
		"title": "SISTEM BELANJA, INVENTORY & UPGRADE",
		"sections": [
			{"head": "1. Battle Shop (Reaktor Kanan Lobby)", "body": "• Kumpulkan Abyssal Pearls dari musuh dan Boss yang dikalahkan.\n• Beli berbagai senjata laut modern (Pulse Rifle, Hydro Shotgun, Harpoon Railgun, Depth Launcher).\n• Beli juga Battle Gear permanen untuk memperkuat karaktermu."},
			{"head": "2. Profile & Inventory (Tombol [I] di Lobby)", "body": "• Lihat profil penyelam, statistik tempur lengkap, dan seluruh koleksi yang kamu miliki.\n• Pasang Senjata Primary & Secondary (tukar cepat [Q]), serta aktifkan/nonaktifkan Battle Gear."},
			{"head": "3. Upgrade Station (Stasiun Kiri Lobby)", "body": "• Senjata dan Gear yang SUDAH DIBELI di Battle Shop dapat ditingkatkan hingga Lv 5 di sini!\n• Kamu juga bisa meng-upgrade status dasar karakter (Max HP, Dash, Speed, Damage, Bullet Speed)."},
		],
	},
	{
		"tab": "DIFFICULTY",
		"title": "TINGKAT KESULITAN (DIFFICULTY)",
		"sections": [
			{"head": "NORMAL — Standar Eksplorasi", "body": "Enemy HP x1.0 | Damage x1.0 | Speed x1.0 | Jumlah x1.0 | Pearls x1.0 (100%)\nPengalaman seimbang untuk menjelajahi semua lantai dan mengumpulkan Pearls secara optimal."},
			{"head": "HARD — Penyelam Berpengalaman", "body": "Enemy HP x1.5 | Damage x1.5 | Speed x1.15 | Jumlah x1.25 | Pearls x0.5 (50%)\nMusuh jauh lebih kuat, cepat, dan ramai. Membutuhkan pengaturan loadout senjata & gear yang matang."},
			{"head": "NIGHTMARE — Kedalaman Hadal Ekstrem", "body": "Enemy HP x2.0 | Damage x2.0 | Speed x1.3 | Jumlah x1.5 | Pearls x0.25 (25%)\nTantangan tertinggi dengan serangan musuh 2x lebih mematikan dan Pearls sangat langka."},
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
	if prev_btn:
		prev_btn.pressed.connect(func(): _show_page(posmod(_current_page - 1, PAGES.size())))
	if next_btn:
		next_btn.pressed.connect(func(): _show_page(posmod(_current_page + 1, PAGES.size())))

	_build_tabs()
	_show_page(0)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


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
		btn.custom_minimum_size = Vector2(0, 40)
		btn.add_theme_font_size_override("font_size", 14)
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
		sb.bg_color = Color(0.10, 0.36, 0.48, 0.96) if active else Color(0.04, 0.11, 0.19, 0.85)
		sb.border_color = Color(0.45, 0.96, 1.0, 1.0) if active else Color(0.22, 0.56, 0.72, 0.6)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", sb)
		b.add_theme_color_override("font_color", Color(0.95, 1.0, 1.0, 1.0) if active else Color(0.68, 0.86, 0.94, 0.9))

	if sections_box == null:
		return
	for child in sections_box.get_children():
		child.queue_free()

	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.03, 0.09, 0.16, 0.86)
	card_style.border_color = Color(0.26, 0.72, 0.88, 0.65)
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(8)
	card_style.content_margin_left = 16
	card_style.content_margin_right = 16
	card_style.content_margin_top = 10
	card_style.content_margin_bottom = 10

	var sections: Array = page["sections"]
	for sec in sections:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", card_style)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 6)
		card.add_child(vbox)

		var head := Label.new()
		head.text = String(sec["head"])
		head.add_theme_font_size_override("font_size", 17)
		head.add_theme_color_override("font_color", Color(0.46, 0.98, 0.92, 1.0))
		head.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.12, 1.0))
		head.add_theme_constant_override("outline_size", 3)
		vbox.add_child(head)

		var body := Label.new()
		body.text = String(sec["body"])
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_font_size_override("font_size", 14)
		body.add_theme_color_override("font_color", Color(0.86, 0.95, 1.0, 0.96))
		vbox.add_child(body)

		sections_box.add_child(card)


func _close() -> void:
	menu_closed.emit()
	queue_free()
