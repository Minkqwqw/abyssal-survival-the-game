extends CanvasLayer

const HP_SEG_FULL_TEX: Texture2D = preload("res://ui/hud/assets/hp_segment_full.png")
const HP_SEG_EMPTY_TEX: Texture2D = preload("res://ui/hud/assets/hp_segment_empty.png")

@onready var root_ctrl: Control = $Root
@onready var dim_overlay: ColorRect = $Root/DimOverlay
@onready var center_root: Control = $Root/CenterContainer/CenterRoot
@onready var title_label: Label = $Root/CenterContainer/CenterRoot/PanelBg/HeaderPill/TitleLabel
@onready var subtitle_label: Label = $Root/CenterContainer/CenterRoot/PanelBg/SubtitleLabel
@onready var pearl_earned_label: Label = $Root/CenterContainer/CenterRoot/PanelBg/HudWidgetsRow/PearlWidget/PearlEarnedLabel
@onready var timer_depth_label: Label = $Root/CenterContainer/CenterRoot/PanelBg/HudWidgetsRow/DepthTimerWidget/TimerDepthLabel
@onready var hp_segments_box: HBoxContainer = $Root/CenterContainer/CenterRoot/PanelBg/HudWidgetsRow/HealthBarWidget/Segments
@onready var kills_label: Label = $Root/CenterContainer/CenterRoot/PanelBg/StatsBox/StatsVBox/RowTop/KillsPill/KillsLabel
@onready var damage_label: Label = $Root/CenterContainer/CenterRoot/PanelBg/StatsBox/StatsVBox/RowTop/DamagePill/DamageLabel
@onready var details_label: Label = $Root/CenterContainer/CenterRoot/PanelBg/StatsBox/StatsVBox/DetailsLabel
@onready var unlock_banner: Control = $Root/CenterContainer/CenterRoot/PanelBg/UnlockBannerPill
@onready var unlock_label: Label = $Root/CenterContainer/CenterRoot/PanelBg/UnlockBannerPill/UnlockLabel
@onready var next_btn: TextureButton = $Root/CenterContainer/CenterRoot/PanelBg/ButtonsRow/NextButton
@onready var next_btn_label: Label = $Root/CenterContainer/CenterRoot/PanelBg/ButtonsRow/NextButton/BtnLabel
@onready var lobby_btn: TextureButton = $Root/CenterContainer/CenterRoot/PanelBg/ButtonsRow/LobbyButton

var _level_id: int = 1
var _elapsed_seconds: float = 0.0
var _pearls_earned: int = 0
var _enemies_killed: int = 0
var _bosses_killed: int = 1
var _damage_taken: int = 0
var _cur_hp: int = 5
var _max_hp: int = 5
var _newly_unlocked_level: int = 0
var _transitioning: bool = false


func setup(data: Dictionary) -> void:
	_level_id = clampi(int(data.get("level_id", 1)), 1, 5)
	_elapsed_seconds = maxf(0.0, float(data.get("elapsed_seconds", 0.0)))
	_pearls_earned = maxi(0, int(data.get("pearls_earned", 0)))
	_enemies_killed = maxi(0, int(data.get("enemies_killed", 0)))
	_bosses_killed = maxi(1, int(data.get("bosses_killed", 1)))
	_damage_taken = maxi(0, int(data.get("damage_taken", 0)))
	_cur_hp = maxi(0, int(data.get("current_hp", 5)))
	_max_hp = maxi(1, int(data.get("max_hp", 5)))
	_newly_unlocked_level = int(data.get("newly_unlocked_level", 0))
	if is_node_ready():
		_refresh_ui()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true

	if root_ctrl:
		root_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if dim_overlay:
		dim_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	if next_btn:
		next_btn.pressed.connect(_on_next_pressed)
		next_btn.mouse_entered.connect(func(): next_btn.modulate = Color(0.80, 0.94, 0.98, 1.0))
		next_btn.mouse_exited.connect(func(): next_btn.modulate = Color.WHITE)
		next_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if lobby_btn:
		lobby_btn.pressed.connect(_on_lobby_pressed)
		lobby_btn.mouse_entered.connect(func(): lobby_btn.modulate = Color(0.80, 0.94, 0.98, 1.0))
		lobby_btn.mouse_exited.connect(func(): lobby_btn.modulate = Color.WHITE)
		lobby_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	_refresh_ui()
	call_deferred("_play_intro_animation")


func _refresh_ui() -> void:
	var lvl_title := StageManager.get_level_title(_level_id) if is_instance_valid(StageManager) else ("Level %d" % _level_id)
	var depth := StageManager.get_level_depth(_level_id) if is_instance_valid(StageManager) else 200
	var total_levels := StageManager.TOTAL_LEVELS if is_instance_valid(StageManager) else 5
	var diff_name := GameState.get_difficulty_name() if is_instance_valid(GameState) else "NORMAL"
	var total_pearls := GameState.currency if is_instance_valid(GameState) else 0

	var total_sec := maxi(0, floori(_elapsed_seconds))
	var mins := floori(float(total_sec) / 60.0)
	var secs := total_sec % 60

	if title_label:
		title_label.text = "EKSPEDISI SELESAI!" if _level_id >= total_levels else ("LEVEL %d SELESAI!" % _level_id)
	if subtitle_label:
		subtitle_label.text = "%s  •  Kedalaman -%dm  •  [%s]" % [lvl_title, depth, diff_name]
	if pearl_earned_label:
		pearl_earned_label.text = "+%d P" % _pearls_earned
	if timer_depth_label:
		timer_depth_label.text = "%02d:%02d  |  %dm" % [mins, secs, depth]

	_rebuild_hp_segments()

	if kills_label:
		kills_label.text = "Musuh: %d  •  Boss: %d" % [_enemies_killed, _bosses_killed]
	if damage_label:
		if _damage_taken <= 0:
			damage_label.text = "Damage Diterima: 0 HP (SEMPURNA! ★)"
			damage_label.add_theme_color_override("font_color", Color(0.50, 1.0, 0.78, 1.0))
		else:
			damage_label.text = "Damage Diterima: %d HP" % _damage_taken
			damage_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 1.0))

	var weapon_name := "-"
	var gear_names: Array[String] = []
	if is_instance_valid(GameState):
		var w_stats := GameState.get_active_weapon_stats()
		weapon_name = "%s (Lv.%d)" % [String(w_stats.get("name", "-")), int(w_stats.get("level", 1))]
		for gid in GameState.equipped_gear:
			if GameState.owns_gear(gid):
				gear_names.append(String(WeaponCatalog.get_gear(gid).get("name", gid)))
	var gear_str := ", ".join(gear_names) if not gear_names.is_empty() else "Tidak Ada"

	if details_label:
		details_label.text = (
			"Abyssal Pearls Run Ini: +%d P    |    Total Pearls Tersimpan: %d P\n"
			+ "Senjata: %s    |    Item Pasif: %s"
		) % [_pearls_earned, total_pearls, weapon_name, gear_str]

	if unlock_banner and unlock_label:
		if _level_id >= total_levels:
			unlock_banner.visible = true
			unlock_label.text = "★ SELURUH 5 SEKTOR ABISAL BERHASIL DITAKLUKKAN! ★"
		elif _newly_unlocked_level > 0:
			unlock_banner.visible = true
			var next_title := StageManager.get_level_title(_newly_unlocked_level) if is_instance_valid(StageManager) else ("Level %d" % _newly_unlocked_level)
			unlock_label.text = "★ SEKTOR BARU TERBUKA: %s ★" % next_title.to_upper()
		else:
			unlock_banner.visible = true
			unlock_label.text = "Level %d Selesai! Kembali ke Lobby untuk Upgrade atau Lanjut Menyelam." % _level_id

	if next_btn_label:
		if _level_id >= total_levels:
			next_btn_label.text = "LIHAT ENDING"
		else:
			next_btn_label.text = "LANJUT LEVEL %d" % (_level_id + 1)


func _rebuild_hp_segments() -> void:
	if hp_segments_box == null:
		return
	for child in hp_segments_box.get_children():
		hp_segments_box.remove_child(child)
		child.queue_free()

	var count := maxi(1, _max_hp)
	var sep_total := float(maxi(0, count - 1)) * 4.0
	var seg_w := 22.0 if count <= 8 else maxf(8.0, (188.0 - sep_total) / float(maxi(1, count)))
	for i in range(count):
		var seg := TextureRect.new()
		seg.custom_minimum_size = Vector2(seg_w, 22.0)
		seg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		seg.stretch_mode = TextureRect.STRETCH_SCALE
		seg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		seg.texture = HP_SEG_FULL_TEX if i < _cur_hp else HP_SEG_EMPTY_TEX
		hp_segments_box.add_child(seg)


func _play_intro_animation() -> void:
	if dim_overlay:
		dim_overlay.modulate.a = 0.0
	if center_root:
		center_root.modulate.a = 0.0
		center_root.scale = Vector2(0.92, 0.92)
		center_root.pivot_offset = center_root.size * 0.5

	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_parallel(true)
	if dim_overlay:
		tween.tween_property(dim_overlay, "modulate:a", 1.0, 0.35)
	if center_root:
		tween.tween_property(center_root, "modulate:a", 1.0, 0.38).set_delay(0.08)
		tween.tween_property(center_root, "scale", Vector2.ONE, 0.38).set_delay(0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_next_pressed() -> void:
	if _transitioning:
		return
	_transitioning = true
	get_tree().paused = false
	var total_levels := StageManager.TOTAL_LEVELS if is_instance_valid(StageManager) else 5
	if _level_id >= total_levels:
		if is_instance_valid(StageManager):
			StageManager.open_victory_screen()
		else:
			get_tree().change_scene_to_file("res://hub/hub.tscn")
	else:
		if is_instance_valid(StageManager):
			StageManager.start_level(_level_id + 1)
		else:
			get_tree().change_scene_to_file("res://hub/hub.tscn")


func _on_lobby_pressed() -> void:
	if _transitioning:
		return
	_transitioning = true
	get_tree().paused = false
	if is_instance_valid(StageManager):
		StageManager.return_to_lobby()
	else:
		get_tree().change_scene_to_file("res://hub/hub.tscn")
