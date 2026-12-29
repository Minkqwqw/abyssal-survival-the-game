extends CanvasLayer

const PILL_DEFAULT_TEX: Texture2D = preload("res://ui/hud/assets/pill_default.png")
const PILL_SELECTED_TEX: Texture2D = preload("res://ui/hud/assets/pill_selected.png")
const PILL_ALERT_TEX: Texture2D = preload("res://ui/hud/assets/pill_alert.png")
const HP_SEG_FULL_TEX: Texture2D = preload("res://ui/hud/assets/hp_segment_full.png")
const HP_SEG_EMPTY_TEX: Texture2D = preload("res://ui/hud/assets/hp_segment_empty.png")
const LOW_HP_SHADER: Shader = preload("res://ui/hud/low_health_vignette.gdshader")

const BG_PIXEL_SCALE: float = 1.3
const HP_SEGMENT_SIZE := Vector2(22.0, 22.0)
const HP_FRAME_BORDER_X: float = 10.0
const HP_FRAME_HEIGHT: float = 40.0
const HP_SEGMENT_GAP: float = 4.0
const TOP_ROW_HEIGHT: float = 40.0

@onready var hp_widget: Control = get_node_or_null("TopLeftHUD/Row1/HealthBarWidget")
@onready var hp_frame: NinePatchRect = get_node_or_null("TopLeftHUD/Row1/HealthBarWidget/Frame")
@onready var hp_segments_box: HBoxContainer = get_node_or_null("TopLeftHUD/Row1/HealthBarWidget/Segments")

@onready var pearl_widget: Control = get_node_or_null("TopLeftHUD/Row1/PearlWidget")
@onready var pearl_bg: NinePatchRect = get_node_or_null("TopLeftHUD/Row1/PearlWidget/Background")
@onready var pearl_label: Label = get_node_or_null("TopLeftHUD/Row1/PearlWidget/PearlLabel")

@onready var depth_timer_widget: Control = get_node_or_null("TopLeftHUD/Row2/DepthTimerWidget")
@onready var depth_timer_bg: NinePatchRect = get_node_or_null("TopLeftHUD/Row2/DepthTimerWidget/Background")
@onready var timer_label: Label = get_node_or_null("TopLeftHUD/Row2/DepthTimerWidget/TextRow/TimerLabel")
@onready var depth_label: Label = get_node_or_null("TopLeftHUD/Row2/DepthTimerWidget/TextRow/DepthLabel")

@onready var stage_pill: Control = get_node_or_null("TopLeftHUD/Row2/StagePill")
@onready var stage_pill_bg: NinePatchRect = get_node_or_null("TopLeftHUD/Row2/StagePill/Background")
@onready var stage_title_label: Label = get_node_or_null("TopLeftHUD/Row2/StagePill/StageTitleLabel")

@onready var objective_pill: Control = get_node_or_null("TopLeftHUD/ObjectivePill")
@onready var objective_pill_bg: NinePatchRect = get_node_or_null("TopLeftHUD/ObjectivePill/Background")
@onready var objective_label: Label = get_node_or_null("TopLeftHUD/ObjectivePill/ObjectiveLabel")

var _current_hp: int = 5
var _max_hp: int = 5
var _low_hp_pulse_time: float = 0.0
var _low_hp_sfx_timer: float = 0.0
var _segment_nodes: Array[TextureRect] = []

# Low-Health Red Aura Overlay & Warning Label
var _low_hp_vignette: ColorRect = null
var _low_hp_mat: ShaderMaterial = null
var _low_hp_warning_lbl: Label = null

# Bottom-left (Weapon + Ammo/Laser) & Bottom-right (2 Gear Slots + Dash Cooldown)
var _bottom_left_bar: HBoxContainer = null
var _bottom_right_bar: HBoxContainer = null
var _weapon_icon_rect: TextureRect = null
var _weapon_card_lbl: Label = null
var _gear_slots_box: HBoxContainer = null
var _ammo_panel: PanelContainer = null
var _ammo_panel_style: StyleBoxFlat = null
var _ammo_lbl: Label = null
var _ammo_sub_lbl: Label = null
var _ammo_bar: ProgressBar = null
var _ammo_fill_ready: StyleBoxFlat = null
var _ammo_fill_warn: StyleBoxFlat = null
var _ammo_fill_danger: StyleBoxFlat = null
var _ammo_fill_laser: StyleBoxFlat = null
var _dash_panel: PanelContainer = null
var _dash_bar: ProgressBar = null
var _last_dash_state: int = -1
var _last_ammo_visual_key: String = ""
var _dash_lbl: Label = null
var _dash_fill_ready: StyleBoxFlat = null
var _dash_fill_charging: StyleBoxFlat = null
var _dash_fill_active: StyleBoxFlat = null
var _dash_panel_style: StyleBoxFlat = null
var _enemy_counter_chip: PanelContainer = null
var _enemy_counter_style: StyleBoxFlat = null
var _enemy_counter_lbl: Label = null
var _cached_player: Node = null


func _ready() -> void:
	_setup_low_hp_aura()
	_setup_enemy_counter_chip()
	_setup_loadout_bar()
	_rebuild_hp_segments(_max_hp)
	_sync_all_backgrounds()

	if is_instance_valid(GameState):
		if GameState.has_signal("shop_inventory_changed") and not GameState.shop_inventory_changed.is_connected(_refresh_loadout_bar):
			GameState.shop_inventory_changed.connect(_refresh_loadout_bar)
		if GameState.has_signal("loadout_changed") and not GameState.loadout_changed.is_connected(_refresh_loadout_bar):
			GameState.loadout_changed.connect(_refresh_loadout_bar)
		if GameState.has_signal("ammo_changed") and not GameState.ammo_changed.is_connected(_refresh_loadout_bar):
			GameState.ammo_changed.connect(_refresh_loadout_bar)
	_refresh_loadout_bar()


func _setup_low_hp_aura() -> void:
	if _low_hp_vignette != null:
		return
	_low_hp_vignette = ColorRect.new()
	_low_hp_vignette.name = "LowHealthRedAura"
	_low_hp_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_low_hp_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_low_hp_vignette.color = Color.WHITE
	_low_hp_mat = ShaderMaterial.new()
	_low_hp_mat.shader = LOW_HP_SHADER
	_low_hp_mat.set_shader_parameter("intensity", 0.0)
	_low_hp_mat.set_shader_parameter("pulse", 0.0)
	_low_hp_vignette.material = _low_hp_mat
	add_child(_low_hp_vignette)
	move_child(_low_hp_vignette, 0)

	_low_hp_warning_lbl = Label.new()
	_low_hp_warning_lbl.name = "LowHealthWarningLabel"
	_low_hp_warning_lbl.anchor_left = 0.5
	_low_hp_warning_lbl.anchor_right = 0.5
	_low_hp_warning_lbl.anchor_top = 1.0
	_low_hp_warning_lbl.anchor_bottom = 1.0
	_low_hp_warning_lbl.offset_left = -260.0
	_low_hp_warning_lbl.offset_top = -126.0
	_low_hp_warning_lbl.offset_right = 260.0
	_low_hp_warning_lbl.offset_bottom = -92.0
	_low_hp_warning_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_low_hp_warning_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_low_hp_warning_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_low_hp_warning_lbl.add_theme_font_size_override("font_size", 24)
	_low_hp_warning_lbl.add_theme_color_override("font_color", Color(1.0, 0.25, 0.28, 1.0))
	_low_hp_warning_lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.0, 0.02, 1.0))
	_low_hp_warning_lbl.add_theme_constant_override("outline_size", 5)
	_low_hp_warning_lbl.visible = false
	add_child(_low_hp_warning_lbl)


func _setup_enemy_counter_chip() -> void:
	if _enemy_counter_chip != null:
		return

	_enemy_counter_chip = _make_hud_chip(Color(0.12, 0.05, 0.07, 0.92), Color(1.0, 0.44, 0.40, 0.92), Vector2(156, TOP_ROW_HEIGHT))
	_enemy_counter_chip.name = "EnemyCounterChip"
	_enemy_counter_chip.anchor_left = 0.5
	_enemy_counter_chip.anchor_right = 0.5
	_enemy_counter_chip.anchor_top = 0.0
	_enemy_counter_chip.anchor_bottom = 0.0
	_enemy_counter_chip.offset_left = -78.0
	_enemy_counter_chip.offset_right = 78.0
	_enemy_counter_chip.offset_top = 16.0
	_enemy_counter_chip.offset_bottom = 16.0 + TOP_ROW_HEIGHT
	_enemy_counter_chip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_enemy_counter_chip.visible = false
	_enemy_counter_style = _enemy_counter_chip.get_theme_stylebox("panel") as StyleBoxFlat

	_enemy_counter_lbl = Label.new()
	_enemy_counter_lbl.name = "EnemyCounterLabel"
	_enemy_counter_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enemy_counter_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_enemy_counter_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_enemy_counter_lbl.add_theme_font_size_override("font_size", 17)
	_enemy_counter_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.86, 1.0))
	_enemy_counter_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.10, 1.0))
	_enemy_counter_lbl.add_theme_constant_override("outline_size", 4)
	_enemy_counter_lbl.text = "MUSUH 0/0"
	_enemy_counter_chip.add_child(_enemy_counter_lbl)
	add_child(_enemy_counter_chip)


func set_enemy_counter(remaining: int, total: int, show_counter: bool = true) -> void:
	if _enemy_counter_chip == null:
		_setup_enemy_counter_chip()
	if _enemy_counter_chip == null or _enemy_counter_lbl == null:
		return

	if not show_counter or total <= 0:
		_enemy_counter_chip.visible = false
		return

	_enemy_counter_chip.visible = true
	var rem := clampi(remaining, 0, total)
	if rem <= 0:
		_enemy_counter_lbl.text = "MUSUH 0/%d ✓" % total
		_enemy_counter_lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.78, 1.0))
		if _enemy_counter_style:
			_enemy_counter_style.bg_color = Color(0.04, 0.14, 0.12, 0.92)
			_enemy_counter_style.border_color = Color(0.32, 0.96, 0.72, 0.92)
	elif rem <= 5:
		_enemy_counter_lbl.text = "MUSUH %d/%d" % [rem, total]
		_enemy_counter_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45, 1.0))
		if _enemy_counter_style:
			_enemy_counter_style.bg_color = Color(0.14, 0.10, 0.04, 0.92)
			_enemy_counter_style.border_color = Color(1.0, 0.76, 0.28, 0.95)
	else:
		_enemy_counter_lbl.text = "MUSUH %d/%d" % [rem, total]
		_enemy_counter_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.84, 1.0))
		if _enemy_counter_style:
			_enemy_counter_style.bg_color = Color(0.12, 0.05, 0.07, 0.92)
			_enemy_counter_style.border_color = Color(1.0, 0.44, 0.40, 0.92)


func _setup_loadout_bar() -> void:
	if _bottom_left_bar != null:
		return

	# === SISI KIRI BAWAH: Senjata Aktif + Ammo / Laser Charge & Heat ===
	_bottom_left_bar = HBoxContainer.new()
	_bottom_left_bar.name = "BottomLeftHUD"
	_bottom_left_bar.anchor_left = 0.0
	_bottom_left_bar.anchor_right = 0.0
	_bottom_left_bar.anchor_top = 1.0
	_bottom_left_bar.anchor_bottom = 1.0
	_bottom_left_bar.offset_left = 20.0
	_bottom_left_bar.offset_top = -90.0
	_bottom_left_bar.offset_right = 720.0
	_bottom_left_bar.offset_bottom = -20.0
	_bottom_left_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_left_bar.add_theme_constant_override("separation", 10)
	add_child(_bottom_left_bar)

	var weapon_panel := _make_hud_chip(Color(0.03, 0.08, 0.14, 0.92), Color(0.32, 0.88, 1.0, 0.85), Vector2(300, 70))
	var weapon_hbox := HBoxContainer.new()
	weapon_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weapon_hbox.add_theme_constant_override("separation", 10)
	weapon_panel.add_child(weapon_hbox)

	_weapon_icon_rect = TextureRect.new()
	_weapon_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weapon_icon_rect.custom_minimum_size = Vector2(78, 50)
	_weapon_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_weapon_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_weapon_icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	weapon_hbox.add_child(_weapon_icon_rect)

	_weapon_card_lbl = Label.new()
	_weapon_card_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weapon_card_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_weapon_card_lbl.add_theme_font_size_override("font_size", 16)
	_weapon_card_lbl.add_theme_color_override("font_color", Color(0.92, 0.99, 1.0, 1.0))
	_weapon_card_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.12, 1.0))
	_weapon_card_lbl.add_theme_constant_override("outline_size", 4)
	weapon_hbox.add_child(_weapon_card_lbl)
	_bottom_left_bar.add_child(weapon_panel)

	# Indikator Peluru (angka & sisa peluru) / Laser Charge & Heat
	_ammo_panel = _make_hud_chip(Color(0.03, 0.08, 0.14, 0.92), Color(0.32, 0.88, 1.0, 0.85), Vector2(164, 70))
	_ammo_panel_style = _ammo_panel.get_theme_stylebox("panel") as StyleBoxFlat
	var ammo_vbox := VBoxContainer.new()
	ammo_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	ammo_vbox.add_theme_constant_override("separation", 2)
	_ammo_panel.add_child(ammo_vbox)

	_ammo_lbl = Label.new()
	_ammo_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ammo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ammo_lbl.add_theme_font_size_override("font_size", 24)
	_ammo_lbl.add_theme_color_override("font_color", Color(0.92, 0.99, 1.0, 1.0))
	_ammo_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.12, 1.0))
	_ammo_lbl.add_theme_constant_override("outline_size", 5)
	_ammo_lbl.text = "7 / ∞"
	ammo_vbox.add_child(_ammo_lbl)

	_ammo_sub_lbl = Label.new()
	_ammo_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ammo_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ammo_sub_lbl.add_theme_font_size_override("font_size", 12)
	_ammo_sub_lbl.add_theme_color_override("font_color", Color(0.68, 0.88, 0.96, 0.92))
	_ammo_sub_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.12, 1.0))
	_ammo_sub_lbl.add_theme_constant_override("outline_size", 3)
	_ammo_sub_lbl.text = "[R] Reload"
	ammo_vbox.add_child(_ammo_sub_lbl)

	_ammo_bar = ProgressBar.new()
	_ammo_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ammo_bar.custom_minimum_size = Vector2(0, 16)
	_ammo_bar.min_value = 0.0
	_ammo_bar.max_value = 100.0
	_ammo_bar.value = 100.0
	_ammo_bar.show_percentage = false
	_ammo_bar.visible = false

	var ammo_bg := StyleBoxFlat.new()
	ammo_bg.bg_color = Color(0.06, 0.10, 0.16, 0.95)
	ammo_bg.border_color = Color(0.28, 0.52, 0.65, 0.75)
	ammo_bg.set_border_width_all(1)
	ammo_bg.set_corner_radius_all(4)
	_ammo_bar.add_theme_stylebox_override("background", ammo_bg)

	_ammo_fill_ready = StyleBoxFlat.new()
	_ammo_fill_ready.bg_color = Color(0.30, 0.90, 1.0, 1.0)
	_ammo_fill_ready.set_corner_radius_all(3)

	_ammo_fill_warn = StyleBoxFlat.new()
	_ammo_fill_warn.bg_color = Color(1.0, 0.76, 0.24, 1.0)
	_ammo_fill_warn.set_corner_radius_all(3)

	_ammo_fill_danger = StyleBoxFlat.new()
	_ammo_fill_danger.bg_color = Color(1.0, 0.28, 0.26, 1.0)
	_ammo_fill_danger.set_corner_radius_all(3)

	_ammo_fill_laser = StyleBoxFlat.new()
	_ammo_fill_laser.bg_color = Color(0.45, 1.0, 0.35, 1.0)
	_ammo_fill_laser.set_corner_radius_all(3)

	_ammo_bar.add_theme_stylebox_override("fill", _ammo_fill_ready)
	ammo_vbox.add_child(_ammo_bar)
	_bottom_left_bar.add_child(_ammo_panel)

	# === SISI KANAN BAWAH: 2 Slot Battle Gear + Dash Cooldown [SPACE] ===
	_bottom_right_bar = HBoxContainer.new()
	_bottom_right_bar.name = "BottomRightHUD"
	_bottom_right_bar.anchor_left = 1.0
	_bottom_right_bar.anchor_right = 1.0
	_bottom_right_bar.anchor_top = 1.0
	_bottom_right_bar.anchor_bottom = 1.0
	_bottom_right_bar.offset_left = -420.0
	_bottom_right_bar.offset_top = -90.0
	_bottom_right_bar.offset_right = -20.0
	_bottom_right_bar.offset_bottom = -20.0
	_bottom_right_bar.alignment = BoxContainer.ALIGNMENT_END
	_bottom_right_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_right_bar.add_theme_constant_override("separation", 10)
	add_child(_bottom_right_bar)

	# 2 Slot Visual Battle Gear yang sedang dipasang
	_gear_slots_box = HBoxContainer.new()
	_gear_slots_box.name = "EquippedGearSlots"
	_gear_slots_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gear_slots_box.add_theme_constant_override("separation", 8)
	_bottom_right_bar.add_child(_gear_slots_box)

	# Indikator Cooldown Dash [SPACE]
	_dash_panel = _make_hud_chip(Color(0.03, 0.08, 0.14, 0.92), Color(0.35, 0.96, 0.90, 0.85), Vector2(176, 70))
	_dash_panel_style = _dash_panel.get_theme_stylebox("panel") as StyleBoxFlat
	var dash_vbox := VBoxContainer.new()
	dash_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dash_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	dash_vbox.add_theme_constant_override("separation", 6)
	_dash_panel.add_child(dash_vbox)

	_dash_lbl = Label.new()
	_dash_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dash_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dash_lbl.add_theme_font_size_override("font_size", 15)
	_dash_lbl.add_theme_color_override("font_color", Color(0.50, 1.0, 0.92, 1.0))
	_dash_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.12, 1.0))
	_dash_lbl.add_theme_constant_override("outline_size", 4)
	_dash_lbl.text = "DASH [SPACE]"
	dash_vbox.add_child(_dash_lbl)

	_dash_bar = ProgressBar.new()
	_dash_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dash_bar.custom_minimum_size = Vector2(0, 16)
	_dash_bar.min_value = 0.0
	_dash_bar.max_value = 100.0
	_dash_bar.value = 100.0
	_dash_bar.show_percentage = false

	var dash_bg := StyleBoxFlat.new()
	dash_bg.bg_color = Color(0.06, 0.10, 0.16, 0.95)
	dash_bg.border_color = Color(0.28, 0.52, 0.65, 0.75)
	dash_bg.set_border_width_all(1)
	dash_bg.set_corner_radius_all(4)
	_dash_bar.add_theme_stylebox_override("background", dash_bg)

	_dash_fill_ready = StyleBoxFlat.new()
	_dash_fill_ready.bg_color = Color(0.28, 0.96, 0.88, 1.0)
	_dash_fill_ready.set_corner_radius_all(3)

	_dash_fill_charging = StyleBoxFlat.new()
	_dash_fill_charging.bg_color = Color(1.0, 0.72, 0.24, 1.0)
	_dash_fill_charging.set_corner_radius_all(3)

	_dash_fill_active = StyleBoxFlat.new()
	_dash_fill_active.bg_color = Color(0.95, 1.0, 0.55, 1.0)
	_dash_fill_active.set_corner_radius_all(3)

	_dash_bar.add_theme_stylebox_override("fill", _dash_fill_ready)
	dash_vbox.add_child(_dash_bar)
	_bottom_right_bar.add_child(_dash_panel)


func _make_hud_chip(bg: Color, border: Color, min_sz: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = min_sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	return p


func _refresh_loadout_bar() -> void:
	if not is_instance_valid(GameState):
		return
	var stats := GameState.get_active_weapon_stats()
	if _weapon_icon_rect:
		_weapon_icon_rect.texture = WeaponCatalog.get_weapon_icon(String(stats.get("id", "ink_carbine")))
	if _weapon_card_lbl:
		var w_name := String(stats.get("name", "Abyssal Nautilus Pistol"))
		var w_lvl := int(stats.get("level", 1))
		var has_sec := not GameState.equipped_secondary_weapon.is_empty() and GameState.owns_weapon(GameState.equipped_secondary_weapon)
		var swap_hint := "  •  [Q] Ganti" if has_sec else ""
		var disp_dmg := GameState.apply_damage_upgrade(int(stats.get("damage", 20)))
		var pellets := int(stats.get("pellets", 1))
		var dmg_text: String
		if bool(stats.get("is_laser", false)):
			dmg_text = "Damage %d–%d" % [disp_dmg, roundi(float(disp_dmg) * float(stats.get("laser_max_damage_mult", 5.0)))]
		elif pellets > 1:
			dmg_text = "Damage %d x%d" % [disp_dmg, pellets]
		else:
			dmg_text = "Damage %d" % disp_dmg
		_weapon_card_lbl.text = "%s • Level %d\n%s%s" % [
			w_name,
			w_lvl,
			dmg_text,
			swap_hint
		]

	_refresh_equipped_gear_hud()


func _refresh_equipped_gear_hud() -> void:
	if _gear_slots_box == null or not is_instance_valid(GameState):
		return
	for c in _gear_slots_box.get_children():
		c.queue_free()

	var valid_gear: Array[String] = []
	for gid in GameState.equipped_gear:
		if GameState.owns_gear(gid) and valid_gear.size() < GameState.MAX_EQUIPPED_GEAR:
			valid_gear.append(gid)

	for i in range(GameState.MAX_EQUIPPED_GEAR):
		var has_gear := i < valid_gear.size()
		var accent := Color(0.28, 0.42, 0.56, 0.55)
		var gear_tex: Texture2D = null
		if has_gear:
			var gid := valid_gear[i]
			var g := WeaponCatalog.get_gear(gid)
			accent = g.get("accent", Color(1.0, 0.85, 0.40, 1.0))
			gear_tex = WeaponCatalog.get_gear_icon(gid)

		var slot_panel := PanelContainer.new()
		slot_panel.custom_minimum_size = Vector2(70, 70)
		slot_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.08, 0.14, 0.92) if has_gear else Color(0.02, 0.05, 0.09, 0.72)
		sb.border_color = Color(accent.r, accent.g, accent.b, 0.92) if has_gear else Color(0.26, 0.36, 0.48, 0.55)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		slot_panel.add_theme_stylebox_override("panel", sb)

		var inner := Control.new()
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_panel.add_child(inner)

		if has_gear and gear_tex != null:
			var icon := TextureRect.new()
			icon.set_anchors_preset(Control.PRESET_FULL_RECT)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon.texture = gear_tex
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			inner.add_child(icon)
		else:
			var empty_lbl := Label.new()
			empty_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
			empty_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			empty_lbl.text = "Gear %d" % (i + 1)
			empty_lbl.add_theme_font_size_override("font_size", 13)
			empty_lbl.add_theme_color_override("font_color", Color(0.42, 0.52, 0.62, 0.62))
			inner.add_child(empty_lbl)

		_gear_slots_box.add_child(slot_panel)


func _process(delta: float) -> void:
	_update_dash_cooldown_ui()
	_update_weapon_ammo_ui()

	var hp_ratio := float(_current_hp) / float(maxi(1, _max_hp))
	var is_critical := _max_hp > 0 and _current_hp > 0 and (_current_hp <= 1 or hp_ratio <= 0.30)

	if is_critical:
		var severe := _current_hp <= 1
		var pulse_speed := 7.5 if severe else 4.8
		_low_hp_pulse_time += delta * pulse_speed
		var pulse := 0.5 + 0.5 * sin(_low_hp_pulse_time)

		if hp_frame:
			hp_frame.modulate = Color(1.0, lerpf(0.42, 1.0, pulse), lerpf(0.42, 1.0, pulse), 1.0)

		if _low_hp_mat:
			var target_intensity := 0.92 if severe else 0.55
			_low_hp_mat.set_shader_parameter("intensity", target_intensity)
			_low_hp_mat.set_shader_parameter("pulse", pulse)

		if _low_hp_warning_lbl:
			_low_hp_warning_lbl.visible = true
			_low_hp_warning_lbl.modulate = Color(1.0, 1.0, 1.0, lerpf(0.55, 1.0, pulse))
			_low_hp_warning_lbl.text = _get_low_hp_warning_text(severe)

		var in_gameplay := is_instance_valid(StageManager) and StageManager.is_in_gameplay()
		if in_gameplay and not get_tree().paused:
			_low_hp_sfx_timer -= delta
			if _low_hp_sfx_timer <= 0.0:
				_low_hp_sfx_timer = 0.92 if severe else 1.45
				if is_instance_valid(SfxManager):
					SfxManager.play("low_hp_heartbeat", -11.5 if severe else -15.5, 0.97, 1.03, 600)
	else:
		_low_hp_pulse_time = 0.0
		_low_hp_sfx_timer = 0.0
		if hp_frame and hp_frame.modulate != Color.WHITE:
			hp_frame.modulate = Color.WHITE
		if _low_hp_mat:
			_low_hp_mat.set_shader_parameter("intensity", 0.0)
			_low_hp_mat.set_shader_parameter("pulse", 0.0)
		if _low_hp_warning_lbl and _low_hp_warning_lbl.visible:
			_low_hp_warning_lbl.visible = false


func _update_dash_cooldown_ui() -> void:
	if _dash_bar == null or _dash_lbl == null:
		return

	if _cached_player == null or not is_instance_valid(_cached_player):
		_cached_player = get_tree().get_first_node_in_group("player")
	if _cached_player == null or not is_instance_valid(_cached_player):
		return

	var is_dashing_now: bool = bool(_cached_player.get("is_dashing")) if "is_dashing" in _cached_player else false
	var cd_timer := _cached_player.get_node_or_null("DashCooldown") as Timer
	var total_cd: float = maxf(0.05, cd_timer.wait_time if cd_timer else float(_cached_player.get("dash_cooldown")))
	var left: float = cd_timer.time_left if (cd_timer and not cd_timer.is_stopped()) else 0.0

	if is_dashing_now:
		_dash_bar.value = 100.0
		if _last_dash_state != 0:
			_last_dash_state = 0
			_dash_bar.add_theme_stylebox_override("fill", _dash_fill_active)
			_dash_lbl.text = "DASH!"
			_dash_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.55, 1.0))
			if _dash_panel_style:
				_dash_panel_style.border_color = Color(1.0, 0.92, 0.40, 0.95)
	elif left > 0.0:
		var pct := clampf((1.0 - (left / total_cd)) * 100.0, 0.0, 100.0)
		_dash_bar.value = pct
		_dash_lbl.text = "DASH  %.1fs" % left
		if _last_dash_state != 1:
			_last_dash_state = 1
			_dash_bar.add_theme_stylebox_override("fill", _dash_fill_charging)
			_dash_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.45, 1.0))
			if _dash_panel_style:
				_dash_panel_style.border_color = Color(0.95, 0.65, 0.25, 0.82)
	else:
		_dash_bar.value = 100.0
		if _last_dash_state != 2:
			_last_dash_state = 2
			_dash_bar.add_theme_stylebox_override("fill", _dash_fill_ready)
			_dash_lbl.text = "DASH [SPACE]"
			_dash_lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.90, 1.0))
			if _dash_panel_style:
				_dash_panel_style.border_color = Color(0.35, 0.96, 0.90, 0.88)


func _update_weapon_ammo_ui() -> void:
	if _ammo_bar == null or _ammo_lbl == null:
		return

	if _cached_player == null or not is_instance_valid(_cached_player):
		_cached_player = get_tree().get_first_node_in_group("player")
	if _cached_player == null or not is_instance_valid(_cached_player):
		return

	var w: Node = _cached_player.get("weapon") if "weapon" in _cached_player else null
	if w == null or not is_instance_valid(w) or not w.has_method("get_hud_status"):
		return

	var st: Dictionary = w.get_hud_status()
	var mode := String(st.get("mode", "ammo"))
	if mode == "laser":
		var overheated: bool = bool(st.get("overheated", false))
		var is_charging: bool = bool(st.get("is_charging", false))
		var heat: float = float(st.get("heat", 0.0))
		var visual_key := "laser_oh" if overheated else ("laser_chg" if is_charging else ("laser_h3" if heat >= 75.0 else ("laser_h2" if heat >= 60.0 else ("laser_h1" if heat >= 50.0 else ("laser_h0w" if heat >= 45.0 else "laser_h0")))))
		var state_changed := (visual_key != _last_ammo_visual_key)
		if state_changed:
			_last_ammo_visual_key = visual_key
			if _ammo_panel:
				_ammo_panel.custom_minimum_size = Vector2(220, 70)
			_ammo_bar.visible = true
			if _ammo_sub_lbl:
				_ammo_sub_lbl.visible = false
			_ammo_lbl.add_theme_font_size_override("font_size", 15)

		if overheated:
			var oh_left: float = float(st.get("overheat_left", 0.0))
			var oh_dur: float = maxf(0.1, float(st.get("overheat_duration", 12.0)))
			_ammo_bar.value = clampf((oh_left / oh_dur) * 100.0, 0.0, 100.0)
			_ammo_lbl.text = "OVERHEAT %.1fs" % oh_left
			if state_changed:
				_ammo_bar.add_theme_stylebox_override("fill", _ammo_fill_danger)
				_ammo_lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.38, 1.0))
				if _ammo_panel_style:
					_ammo_panel_style.border_color = Color(1.0, 0.30, 0.28, 0.95)
		elif is_charging:
			var c_time: float = float(st.get("charge_time", 0.0))
			var c_max: float = maxf(0.1, float(st.get("max_charge_time", 3.0)))
			var dmg_mult: float = float(st.get("damage_mult", 1.0))
			_ammo_bar.value = clampf((c_time / c_max) * 100.0, 0.0, 100.0)
			_ammo_lbl.text = "CHARGE %.1fs (x%.1f)" % [c_time, dmg_mult]
			if state_changed:
				_ammo_bar.add_theme_stylebox_override("fill", _ammo_fill_laser)
				_ammo_lbl.add_theme_color_override("font_color", Color(0.55, 1.0, 0.48, 1.0))
				if _ammo_panel_style:
					_ammo_panel_style.border_color = Color(0.48, 1.0, 0.38, 0.95)
		else:
			_ammo_bar.value = clampf(heat, 0.0, 100.0)
			_ammo_lbl.text = "PANAS %.0f%%" % heat
			if state_changed:
				var bar_style := _ammo_fill_danger if heat >= 75.0 else (_ammo_fill_warn if heat >= 45.0 else _ammo_fill_laser)
				_ammo_bar.add_theme_stylebox_override("fill", bar_style)
				_ammo_lbl.add_theme_color_override("font_color", Color(1.0, 0.80, 0.40, 1.0) if heat >= 50.0 else Color(0.65, 1.0, 0.60, 1.0))
				if _ammo_panel_style:
					_ammo_panel_style.border_color = Color(0.45, 0.98, 0.45, 0.85) if heat < 60.0 else Color(1.0, 0.65, 0.25, 0.90)
	else:
		var ammo: int = int(st.get("ammo", 0))
		var mag: int = maxi(1, int(st.get("mag_size", 1)))
		var unlimited: bool = bool(st.get("unlimited_reserve", true))
		var reserve: int = int(st.get("reserve_ammo", -1))
		var out_of_ammo: bool = bool(st.get("out_of_ammo", false))
		var reloading: bool = bool(st.get("is_reloading", false))
		var reserve_str := "∞" if unlimited else str(maxi(0, reserve))
		var ratio := float(ammo) / float(mag)
		var is_low := ammo <= 0 or (mag > 1 and ratio <= 0.25) or ((not unlimited) and reserve <= 0)
		var visual_key := "ammo_out" if out_of_ammo else ("ammo_rel" if reloading else ("ammo_low" if is_low else "ammo_ok"))
		var state_changed := (visual_key != _last_ammo_visual_key)
		if state_changed:
			_last_ammo_visual_key = visual_key
			if _ammo_panel:
				_ammo_panel.custom_minimum_size = Vector2(164, 70)
			_ammo_bar.visible = false
			if _ammo_sub_lbl:
				_ammo_sub_lbl.visible = true

		if out_of_ammo:
			_ammo_lbl.text = "0 / 0"
			if state_changed:
				_ammo_lbl.add_theme_font_size_override("font_size", 24)
				_ammo_lbl.add_theme_color_override("font_color", Color(1.0, 0.36, 0.34, 1.0))
				if _ammo_sub_lbl:
					var in_game := is_instance_valid(StageManager) and StageManager.is_in_gameplay()
					_ammo_sub_lbl.text = "Peluru Habis" if in_game else "Beli di Shop"
					_ammo_sub_lbl.add_theme_color_override("font_color", Color(1.0, 0.48, 0.45, 1.0))
				if _ammo_panel_style:
					_ammo_panel_style.border_color = Color(1.0, 0.28, 0.26, 0.95)
		elif reloading:
			var r_left: float = float(st.get("reload_left", 0.0))
			_ammo_lbl.text = "RELOAD %.1fs" % r_left
			if _ammo_sub_lbl:
				_ammo_sub_lbl.text = "SISA %s" % reserve_str
			if state_changed:
				_ammo_lbl.add_theme_font_size_override("font_size", 20)
				_ammo_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.42, 1.0))
				if _ammo_sub_lbl:
					_ammo_sub_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.62, 0.95))
				if _ammo_panel_style:
					_ammo_panel_style.border_color = Color(1.0, 0.72, 0.25, 0.90)
		else:
			_ammo_lbl.text = "%d / %s" % [ammo, reserve_str]
			if state_changed:
				_ammo_lbl.add_theme_font_size_override("font_size", 24)
				_ammo_lbl.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45, 1.0) if is_low else Color(0.92, 0.99, 1.0, 1.0))
				if _ammo_sub_lbl:
					_ammo_sub_lbl.text = "[R] Reload"
					_ammo_sub_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.55, 0.95) if is_low else Color(0.68, 0.88, 0.96, 0.92))
				if _ammo_panel_style:
					_ammo_panel_style.border_color = Color(1.0, 0.55, 0.30, 0.88) if is_low else Color(0.32, 0.88, 1.0, 0.85)


func _get_low_hp_warning_text(severe: bool) -> String:
	if severe:
		return "⚠ Darah Kritis!"
	return "⚠ Darah Rendah"


func set_health(current_hp: int, max_hp: int) -> void:
	var clamped_max := maxi(1, max_hp)
	var clamped_hp := clampi(current_hp, 0, clamped_max)
	var max_changed := clamped_max != _max_hp or _segment_nodes.size() != clamped_max
	_current_hp = clamped_hp
	_max_hp = clamped_max

	if max_changed:
		_rebuild_hp_segments(clamped_max)

	for i in _segment_nodes.size():
		var seg := _segment_nodes[i]
		if is_instance_valid(seg):
			seg.texture = HP_SEG_FULL_TEX if i < _current_hp else HP_SEG_EMPTY_TEX


func set_pearls(amount: int) -> void:
	if pearl_label:
		pearl_label.text = str(maxi(0, amount))
		pearl_label.add_theme_font_size_override("font_size", 18)
	_resize_pill_to_label(pearl_widget, pearl_bg, pearl_label, 44.0, 14.0, 96.0, TOP_ROW_HEIGHT)


func set_depth_timer(elapsed_seconds: float, depth_meters: int) -> void:
	var total_sec: int = maxi(0, floori(elapsed_seconds))
	var mins: int = floori(float(total_sec) / 60.0)
	var secs: int = total_sec % 60

	if timer_label:
		timer_label.text = "%02d:%02d" % [mins, secs]
		timer_label.add_theme_font_size_override("font_size", 17)

	if depth_label:
		depth_label.text = "%dm" % maxi(0, depth_meters)
		depth_label.add_theme_font_size_override("font_size", 17)

	if depth_timer_widget and depth_timer_bg:
		var text_row := depth_timer_widget.get_node_or_null("TextRow") as Control
		var content_w := 112.0

		if text_row:
			var div_lbl := text_row.get_node_or_null("DividerLabel") as Label
			if div_lbl:
				div_lbl.add_theme_font_size_override("font_size", 17)
			content_w = text_row.get_combined_minimum_size().x

		var target_w := maxf(168.0, 50.0 + content_w + 14.0)
		depth_timer_widget.custom_minimum_size = Vector2(target_w, TOP_ROW_HEIGHT)
		depth_timer_widget.size = depth_timer_widget.custom_minimum_size
		if text_row:
			text_row.offset_left = 48.0
			text_row.offset_right = target_w - 10.0
			text_row.offset_top = 0.0
			text_row.offset_bottom = TOP_ROW_HEIGHT
		_sync_ninepatch(depth_timer_bg, depth_timer_widget.size)


func set_stage_info(text: String) -> void:
	if stage_title_label:
		stage_title_label.text = text
		stage_title_label.add_theme_font_size_override("font_size", 16)
	_resize_pill_to_label(stage_pill, stage_pill_bg, stage_title_label, 16.0, 16.0, 116.0, TOP_ROW_HEIGHT)


func set_objective(text: String, state: String = "default") -> void:
	if text.strip_edges().is_empty():
		if objective_label:
			objective_label.text = ""
		if objective_pill:
			objective_pill.visible = false
		return

	if objective_pill:
		objective_pill.visible = true
	if objective_label:
		objective_label.text = text
		objective_label.add_theme_font_size_override("font_size", 15)
		match state:
			"alert":
				objective_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.92, 1.0))
			"selected":
				objective_label.add_theme_color_override("font_color", Color(0.88, 0.99, 1.0, 1.0))
			_:
				objective_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 1.0))

	if objective_pill_bg:
		match state:
			"alert":
				objective_pill_bg.texture = PILL_ALERT_TEX
				objective_pill_bg.patch_margin_left = 10
				objective_pill_bg.patch_margin_top = 8
				objective_pill_bg.patch_margin_right = 10
				objective_pill_bg.patch_margin_bottom = 8
			"selected":
				objective_pill_bg.texture = PILL_SELECTED_TEX
				objective_pill_bg.patch_margin_left = 14
				objective_pill_bg.patch_margin_top = 11
				objective_pill_bg.patch_margin_right = 14
				objective_pill_bg.patch_margin_bottom = 11
			_:
				objective_pill_bg.texture = PILL_DEFAULT_TEX
				objective_pill_bg.patch_margin_left = 10
				objective_pill_bg.patch_margin_top = 8
				objective_pill_bg.patch_margin_right = 10
				objective_pill_bg.patch_margin_bottom = 8

	var pad_x := 16.0 if state == "selected" else 14.0
	var pill_h := 36.0 if state == "selected" else 34.0
	_resize_pill_to_label(objective_pill, objective_pill_bg, objective_label, pad_x, pad_x, 120.0, pill_h)


func _rebuild_hp_segments(count: int) -> void:
	if hp_segments_box == null or hp_widget == null:
		return

	for child in hp_segments_box.get_children():
		hp_segments_box.remove_child(child)
		child.queue_free()
	_segment_nodes.clear()

	# Jika max_health sangat besar (>10), perkecil lebar segmen agar tetap ringkas
	var seg_w := HP_SEGMENT_SIZE.x if count <= 10 else maxf(14.0, 220.0 / float(count))
	var seg_size := Vector2(seg_w, HP_SEGMENT_SIZE.y)

	for i in count:
		var seg := TextureRect.new()
		seg.name = "Segment_%d" % i
		seg.custom_minimum_size = seg_size
		seg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		seg.stretch_mode = TextureRect.STRETCH_SCALE
		seg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		seg.texture = HP_SEG_FULL_TEX if i < _current_hp else HP_SEG_EMPTY_TEX
		hp_segments_box.add_child(seg)
		_segment_nodes.append(seg)

	var total_seg_w := float(count) * seg_w + float(maxi(0, count - 1)) * HP_SEGMENT_GAP
	var total_w := HP_FRAME_BORDER_X * 2.0 + total_seg_w
	hp_widget.custom_minimum_size = Vector2(total_w, HP_FRAME_HEIGHT)
	hp_widget.size = hp_widget.custom_minimum_size
	hp_segments_box.add_theme_constant_override("separation", int(HP_SEGMENT_GAP))
	var pad_y := (HP_FRAME_HEIGHT - HP_SEGMENT_SIZE.y) * 0.5
	hp_segments_box.offset_left = HP_FRAME_BORDER_X
	hp_segments_box.offset_top = pad_y
	hp_segments_box.offset_right = total_w - HP_FRAME_BORDER_X
	hp_segments_box.offset_bottom = HP_FRAME_HEIGHT - pad_y
	_sync_ninepatch(hp_frame, hp_widget.size)


func _resize_pill_to_label(
	container: Control,
	bg: NinePatchRect,
	lbl: Label,
	pad_left: float,
	pad_right: float,
	min_w: float,
	height_px: float
) -> void:
	if container == null or bg == null or lbl == null:
		return
	var text_w := lbl.get_minimum_size().x
	var target_w := maxf(min_w, pad_left + text_w + pad_right)
	container.custom_minimum_size = Vector2(target_w, height_px)
	container.size = container.custom_minimum_size
	lbl.offset_left = pad_left
	lbl.offset_right = target_w - pad_right
	lbl.offset_top = 0.0
	lbl.offset_bottom = height_px
	_sync_ninepatch(bg, container.size)


func _sync_ninepatch(bg: NinePatchRect, target_size: Vector2) -> void:
	if bg == null:
		return
	bg.scale = Vector2(BG_PIXEL_SCALE, BG_PIXEL_SCALE)
	bg.size = target_size / BG_PIXEL_SCALE


func _sync_all_backgrounds() -> void:
	var top_left := get_node_or_null("TopLeftHUD") as VBoxContainer
	if top_left:
		top_left.offset_left = 18.0
		top_left.offset_top = 16.0
		top_left.add_theme_constant_override("separation", 7)
		var r1 := top_left.get_node_or_null("Row1") as HBoxContainer
		if r1:
			r1.add_theme_constant_override("separation", 10)
		var r2 := top_left.get_node_or_null("Row2") as HBoxContainer
		if r2:
			r2.add_theme_constant_override("separation", 10)
	_sync_ninepatch(hp_frame, hp_widget.size if hp_widget else Vector2(142, HP_FRAME_HEIGHT))
	set_pearls(0)
	set_depth_timer(0.0, 200)
	if stage_title_label:
		set_stage_info(stage_title_label.text)
	if objective_label:
		set_objective(objective_label.text, "default")
