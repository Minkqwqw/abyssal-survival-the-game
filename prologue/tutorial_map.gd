extends Node2D

signal tutorial_completed

# ============================================================
# PROLOGUE FASE 2 & 3: LINEAR TUTORIAL MAP (STEP 6 - 9C)
# ============================================================
# Reuse 100% aset existing:
#   - Floor 1 Sunken Bio-Lab texture (floor_1_stage_2_map.jpg) dirangkai menjadi
#     lorong linear 1 arah (kiri -> kanan)
#   - Puing reruntuhan hasil crop dari lobby_map_bg.png (lab_rubble_1..3.png)
#   - Player Opus, PistolPickup (pistol_nautilus_sheet), Crab Lv.1 (crab.tscn)
#   - FinnNPC (trapped -> waving -> walk_right) & ShellyNPC (idle_left -> trading)
# ============================================================

const PLAYER_SCENE: PackedScene = preload("res://player/player.tscn")
const CRAB_SCENE: PackedScene = preload("res://enemies/crab/crab.tscn")
const FINN_SCENE: PackedScene = preload("res://hub/finn_npc.tscn")
const SHELLY_SCENE: PackedScene = preload("res://hub/shelly_npc.tscn")
const QTE_SCENE: PackedScene = preload("res://prologue/qte_prompt.tscn")
const PISTOL_PICKUP_SCENE: PackedScene = preload("res://prologue/pistol_pickup.tscn")
const TUTORIAL_MODAL_SCENE: PackedScene = preload("res://prologue/tutorial_modal.tscn")
const DIALOGUE_SCENE: PackedScene = preload("res://prologue/dialogue_box.tscn")
const HUD_SCENE: PackedScene = preload("res://ui/hud/hud.tscn")
const PAUSE_MENU_SCENE: PackedScene = preload("res://ui/pause_menu/pause_menu.tscn")

const LAB_FLOOR_TEX: Texture2D = preload("res://stages/floors/floor_1/floor_1_stage_2_map.jpg")
const RUBBLE_1_TEX: Texture2D = preload("res://assets/sprites/props/lab_rubble_1.png")
const RUBBLE_2_TEX: Texture2D = preload("res://assets/sprites/props/lab_rubble_2.png")
const RUBBLE_3_TEX: Texture2D = preload("res://assets/sprites/props/lab_rubble_3.png")
const FLOOR_1_BGM: AudioStream = preload("res://stages/floors/floor_1/bgm_floor_1.ogg")
const LOBBY_BGM: AudioStream = preload("res://hub/bgm_lobby.ogg")

enum Phase {
	STEP_6_ESCAPE_QTE,
	STEP_7A_MOVE_AND_PISTOL,
	STEP_8_APPROACH_COMBAT,
	STEP_8_COMBAT_ACTIVE,
	STEP_9A_APPROACH_FINN,
	STEP_9A_RESCUE_QTE,
	STEP_9B_DIALOGUE_FINN,
	STEP_9C_WALK_TO_SHELLY,
	STEP_9C_DIALOGUE_SHELLY,
	STEP_10_DONE,
}

# Batas koridor linear 1 arah (kiri -> kanan)
const CORRIDOR_LEFT: float = -1620.0
const CORRIDOR_RIGHT: float = 2040.0
const CORRIDOR_TOP: float = -245.0
const CORRIDOR_BOTTOM: float = 245.0

const OPUS_START_POS := Vector2(-1360.0, 0.0)
const PISTOL_POS := Vector2(-560.0, 0.0)
const PISTOL_GATE_X: float = -240.0
const COMBAT_TRIGGER_X: float = -190.0
const COMBAT_GATE_X: float = 920.0
const FINN_POS := Vector2(1300.0, -10.0)
const SHELLY_POS := Vector2(1790.0, 0.0)

var _phase: Phase = Phase.STEP_6_ESCAPE_QTE
var _player: CharacterBody2D = null
var _finn: Node2D = null
var _shelly: Node2D = null
var _hud: CanvasLayer = null
var _qte: CanvasLayer = null
var _dialogue: CanvasLayer = null
var _active_pause_menu: Node = null

var _opus_rubble_nodes: Array[Sprite2D] = []
var _finn_rubble_nodes: Array[Sprite2D] = []
var _pistol_gate: StaticBody2D = null
var _combat_gate: StaticBody2D = null
var _tutorial_crabs: Array[Node] = []
var _total_crabs: int = 0
var _finn_help_label: Label = null
var _finn_prompt_label: Label = null
var _player_near_finn: bool = false

# UI Hint WASD (Step 7A)
var _wasd_layer: CanvasLayer = null
var _wasd_keys: Dictionary = {}
var _wasd_pressed_flags: Dictionary = {"W": false, "A": false, "S": false, "D": false}
var _elapsed: float = 0.0


func _ready() -> void:
	if is_instance_valid(BgmManager) and FLOOR_1_BGM:
		BgmManager.play_bgm(FLOOR_1_BGM, -15.0, false)

	_build_corridor_environment()
	_build_corridor_walls()
	_spawn_player()
	_spawn_opus_rubble()
	_spawn_pistol_pickup()
	_spawn_tutorial_crabs()
	_spawn_npcs()
	_setup_hud_and_overlays()

	# Mulai dari Step 6: QTE Mash [SPACE] bebas dari reruntuhan
	_start_step_6_escape_qte()


# ============================================================
# ENVIRONMENT & CORRIDOR CONSTRUCTION (0 NEW ART ASSETS)
# ============================================================

func _build_corridor_environment() -> void:
	# Latar gelap kedalaman laut di luar lorong
	var deep_bg := ColorRect.new()
	deep_bg.position = Vector2(-2400, -1200)
	deep_bg.size = Vector2(5200, 2400)
	deep_bg.color = Color(0.02, 0.04, 0.07, 1.0)
	deep_bg.z_index = -10
	add_child(deep_bg)

	# Rangkai 3 segmen lantai Sunken Bio-Lab (floor_1_stage_2_map.jpg) sejajar membentuk lorong panjang
	for i in range(3):
		var seg := Sprite2D.new()
		seg.texture = LAB_FLOOR_TEX
		seg.position = Vector2(-1020.0 + float(i) * 1240.0, 0.0)
		seg.scale = Vector2(0.95, 0.72)
		seg.modulate = Color(0.76, 0.86, 0.90, 1.0)
		seg.z_index = -6
		add_child(seg)

	# Masking dinding atas & bawah agar terasa lorong 1 arah yang jelas & fokus
	for y_pos in [-1180.0, CORRIDOR_BOTTOM + 28.0]:
		var wall_mask := ColorRect.new()
		wall_mask.position = Vector2(-2300.0, y_pos)
		wall_mask.size = Vector2(5000.0, 910.0)
		wall_mask.color = Color(0.02, 0.04, 0.07, 0.94)
		wall_mask.z_index = -2
		add_child(wall_mask)

	# Strip batas logam dinding atas & bawah koridor
	for y_edge in [CORRIDOR_TOP - 16.0, CORRIDOR_BOTTOM + 16.0]:
		var rail := Line2D.new()
		rail.points = PackedVector2Array([Vector2(CORRIDOR_LEFT, y_edge), Vector2(CORRIDOR_RIGHT, y_edge)])
		rail.width = 16.0
		rail.default_color = Color(0.24, 0.42, 0.48, 0.95)
		rail.z_index = -1
		add_child(rail)

		var accent := Line2D.new()
		accent.points = PackedVector2Array([Vector2(CORRIDOR_LEFT, y_edge), Vector2(CORRIDOR_RIGHT, y_edge)])
		accent.width = 3.0
		accent.default_color = Color(0.32, 0.88, 0.96, 0.65)
		accent.z_index = 0
		add_child(accent)

	# Dekorasi puing reruntuhan lab di sepanjang tepi atas & bawah (reuse lab_rubble_1..3.png)
	var decor_list: Array[Array] = [
		[RUBBLE_1_TEX, Vector2(-1500, -240), 0.78, -12.0],
		[RUBBLE_2_TEX, Vector2(-1140, 245), 0.72, 15.0],
		[RUBBLE_3_TEX, Vector2(-840, -250), 0.75, 22.0],
		[RUBBLE_1_TEX, Vector2(-340, 250), 0.65, -24.0],
		[RUBBLE_2_TEX, Vector2(180, -248), 0.70, 8.0],
		[RUBBLE_3_TEX, Vector2(680, 248), 0.72, -16.0],
		[RUBBLE_1_TEX, Vector2(1060, -245), 0.70, 14.0],
		[RUBBLE_2_TEX, Vector2(1540, 248), 0.68, -10.0],
	]
	for d in decor_list:
		var spr := Sprite2D.new()
		spr.texture = d[0]
		spr.position = d[1]
		spr.scale = Vector2(d[2], d[2])
		spr.rotation_degrees = d[3]
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.modulate = Color(0.72, 0.80, 0.86, 0.92)
		spr.z_index = 0
		add_child(spr)

	# Zona Safe Area glow di sisi kanan (tempat Shelly berdiri)
	var safe_glow := Polygon2D.new()
	safe_glow.polygon = PackedVector2Array([
		Vector2(1580, CORRIDOR_TOP),
		Vector2(CORRIDOR_RIGHT, CORRIDOR_TOP),
		Vector2(CORRIDOR_RIGHT, CORRIDOR_BOTTOM),
		Vector2(1580, CORRIDOR_BOTTOM),
	])
	safe_glow.color = Color(0.24, 0.90, 0.76, 0.09)
	safe_glow.z_index = -3
	add_child(safe_glow)


func _build_corridor_walls() -> void:
	var bounds := StaticBody2D.new()
	bounds.name = "CorridorBounds"
	bounds.collision_layer = 1
	bounds.collision_mask = 0
	add_child(bounds)

	var total_w := CORRIDOR_RIGHT - CORRIDOR_LEFT + 200.0
	var total_h := CORRIDOR_BOTTOM - CORRIDOR_TOP + 200.0
	var mid_x := (CORRIDOR_LEFT + CORRIDOR_RIGHT) * 0.5

	_add_wall_rect(bounds, Vector2(mid_x, CORRIDOR_TOP - 32.0), Vector2(total_w, 64.0))
	_add_wall_rect(bounds, Vector2(mid_x, CORRIDOR_BOTTOM + 32.0), Vector2(total_w, 64.0))
	_add_wall_rect(bounds, Vector2(CORRIDOR_LEFT - 32.0, 0.0), Vector2(64.0, total_h))
	_add_wall_rect(bounds, Vector2(CORRIDOR_RIGHT + 32.0, 0.0), Vector2(64.0, total_h))

	# Barikade sementara sebelum ambil pistol (Step 7B)
	_pistol_gate = _create_laser_gate(PISTOL_GATE_X, Color(0.35, 0.92, 1.0, 0.85), "AMBIL PISTOL DULU")
	add_child(_pistol_gate)

	# Barikade sementara sebelum semua kepiting mati (Step 8 -> 9A)
	_combat_gate = _create_laser_gate(COMBAT_GATE_X, Color(1.0, 0.42, 0.36, 0.88), "KALAHKAN SEMUA KEPITING")
	add_child(_combat_gate)


func _add_wall_rect(parent: StaticBody2D, pos: Vector2, sz: Vector2) -> void:
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = sz
	cs.shape = rect
	cs.position = pos
	parent.add_child(cs)


func _create_laser_gate(x_pos: float, col: Color, tag_text: String) -> StaticBody2D:
	var gate := StaticBody2D.new()
	gate.position = Vector2(x_pos, 0.0)
	gate.collision_layer = 1
	gate.collision_mask = 0

	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(28.0, CORRIDOR_BOTTOM - CORRIDOR_TOP + 20.0)
	cs.shape = rect
	gate.add_child(cs)

	var line := Line2D.new()
	line.points = PackedVector2Array([Vector2(0.0, CORRIDOR_TOP), Vector2(0.0, CORRIDOR_BOTTOM)])
	line.width = 8.0
	line.default_color = col
	line.z_index = 4
	gate.add_child(line)

	var glow := Line2D.new()
	glow.points = line.points
	glow.width = 26.0
	glow.default_color = Color(col.r, col.g, col.b, 0.22)
	glow.z_index = 3
	gate.add_child(glow)

	var lbl := Label.new()
	lbl.text = tag_text
	lbl.position = Vector2(-140.0, -18.0)
	lbl.size = Vector2(280.0, 36.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", col.lightened(0.25))
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 1.0))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.z_index = 5
	gate.add_child(lbl)

	return gate


func _dissolve_gate(gate: StaticBody2D) -> void:
	if gate == null or not is_instance_valid(gate):
		return
	for child in gate.get_children():
		if child is CollisionShape2D:
			child.set_deferred("disabled", true)
	var tw := gate.create_tween()
	tw.tween_property(gate, "modulate:a", 0.0, 0.40)
	tw.tween_callback(gate.queue_free)


# ============================================================
# ACTORS: OPUS, RUBBLE, PISTOL, CRABS, FINN, SHELLY
# ============================================================

func _spawn_player() -> void:
	_player = PLAYER_SCENE.instantiate() as CharacterBody2D
	_player.position = OPUS_START_POS
	_player.z_index = 2
	_player.can_move = false
	_player.can_dash = false
	_player.can_shoot = false
	add_child(_player)

	_player.set_weapon_equipped_visible(false)
	_player.set_buried_pose(true)

	var cam := _player.get_node_or_null("Camera2D") as Camera2D
	if cam:
		cam.limit_left = int(CORRIDOR_LEFT) - 120
		cam.limit_right = int(CORRIDOR_RIGHT) + 120
		cam.limit_top = -540
		cam.limit_bottom = 540
		cam.limit_smoothed = true
		cam.position_smoothing_enabled = true

	if _player.has_signal("health_changed"):
		_player.health_changed.connect(_on_player_health_changed)


func _spawn_opus_rubble() -> void:
	var specs: Array[Array] = [
		[RUBBLE_1_TEX, OPUS_START_POS + Vector2(-28, -14), 0.62, -16.0],
		[RUBBLE_2_TEX, OPUS_START_POS + Vector2(36, -6), 0.56, 12.0],
		[RUBBLE_3_TEX, OPUS_START_POS + Vector2(6, 26), 0.54, 8.0],
	]
	for sp in specs:
		var s := Sprite2D.new()
		s.texture = sp[0]
		s.position = sp[1]
		s.scale = Vector2(sp[2], sp[2])
		s.rotation_degrees = sp[3]
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.z_index = 5
		s.set_meta("base_pos", sp[1])
		add_child(s)
		_opus_rubble_nodes.append(s)


func _spawn_pistol_pickup() -> void:
	var pickup := PISTOL_PICKUP_SCENE.instantiate()
	pickup.position = PISTOL_POS
	pickup.picked_up.connect(_on_pistol_picked_up)
	add_child(pickup)


func _spawn_tutorial_crabs() -> void:
	var positions: Array[Vector2] = [
		Vector2(340.0, -105.0),
		Vector2(520.0, 95.0),
		Vector2(690.0, -20.0),
	]
	_total_crabs = positions.size()
	for pos in positions:
		var crab := CRAB_SCENE.instantiate()
		crab.position = pos
		crab.max_health = 40
		crab.speed = 112.0
		crab.contact_damage = 1
		crab.detection_range = 10.0  # Tidak aggro sebelum modal tutorial ditutup!
		add_child(crab)
		crab.current_health = crab.max_health
		crab.collision_layer = 0
		crab.set_physics_process(false)
		crab.tree_exited.connect(_on_tutorial_crab_defeated.bind(crab))
		_tutorial_crabs.append(crab)


func _spawn_npcs() -> void:
	# Finn tertimbun reruntuhan di Step 9A
	_finn = FINN_SCENE.instantiate() as Node2D
	_finn.position = FINN_POS
	_finn.set("auto_face_player", false)
	_finn.set("show_nameplate", false)
	add_child(_finn)
	if _finn.has_method("play_story_anim"):
		_finn.play_story_anim("trapped")

	# Puing reruntuhan menimbun Finn
	var finn_rubble_specs: Array[Array] = [
		[RUBBLE_1_TEX, FINN_POS + Vector2(-24, 14), 0.56, -18.0],
		[RUBBLE_2_TEX, FINN_POS + Vector2(28, 10), 0.52, 16.0],
	]
	for sp in finn_rubble_specs:
		var s := Sprite2D.new()
		s.texture = sp[0]
		s.position = sp[1]
		s.scale = Vector2(sp[2], sp[2])
		s.rotation_degrees = sp[3]
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.z_index = 5
		s.set_meta("base_pos", sp[1])
		add_child(s)
		_finn_rubble_nodes.append(s)

	# Bubble teriakan minta tolong Finn
	_finn_help_label = Label.new()
	_finn_help_label.text = "Tolong...!! Aku terjebak!"
	_finn_help_label.position = FINN_POS + Vector2(-140.0, -108.0)
	_finn_help_label.size = Vector2(280.0, 34.0)
	_finn_help_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finn_help_label.add_theme_font_size_override("font_size", 18)
	_finn_help_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.42, 1.0))
	_finn_help_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 1.0))
	_finn_help_label.add_theme_constant_override("outline_size", 4)
	_finn_help_label.z_index = 8
	add_child(_finn_help_label)

	# Area2D interaksi penyelamatan Finn
	var finn_area := Area2D.new()
	finn_area.position = FINN_POS
	finn_area.collision_layer = 0
	finn_area.collision_mask = 2
	var fcs := CollisionShape2D.new()
	var fc := CircleShape2D.new()
	fc.radius = 155.0
	fcs.shape = fc
	finn_area.add_child(fcs)
	finn_area.body_entered.connect(_on_finn_area_entered)
	finn_area.body_exited.connect(_on_finn_area_exited)
	add_child(finn_area)

	_finn_prompt_label = Label.new()
	_finn_prompt_label.text = "[E] Angkat Reruntuhan & Tolong Finn!"
	_finn_prompt_label.position = FINN_POS + Vector2(-210.0, 68.0)
	_finn_prompt_label.size = Vector2(420.0, 34.0)
	_finn_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finn_prompt_label.add_theme_font_size_override("font_size", 20)
	_finn_prompt_label.add_theme_color_override("font_color", Color(0.55, 0.98, 1.0, 1.0))
	_finn_prompt_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 1.0))
	_finn_prompt_label.add_theme_constant_override("outline_size", 4)
	_finn_prompt_label.z_index = 9
	_finn_prompt_label.visible = false
	add_child(_finn_prompt_label)

	# Shelly menunggu di pintu Zona Aman ujung lorong (Step 9C)
	_shelly = SHELLY_SCENE.instantiate() as Node2D
	_shelly.position = SHELLY_POS
	_shelly.set("auto_face_player", false)
	_shelly.set("show_nameplate", true)
	add_child(_shelly)
	if _shelly.has_method("set_facing_dir"):
		_shelly.set_facing_dir(Vector2.LEFT)


func _setup_hud_and_overlays() -> void:
	_hud = HUD_SCENE.instantiate()
	add_child(_hud)
	if _hud.has_method("set_stage_info"):
		_hud.set_stage_info("PROLOGUE  —  RERUNTUHAN LAB (-200m)")
	if _hud.has_method("set_depth_timer"):
		_hud.set_depth_timer(0.0, 200)
	if _hud.has_method("set_pearls"):
		_hud.set_pearls(GameState.currency if is_instance_valid(GameState) else 0)
	if _player and _hud.has_method("set_health"):
		_hud.set_health(_player.health, _player.max_health)

	_qte = QTE_SCENE.instantiate()
	add_child(_qte)

	_dialogue = DIALOGUE_SCENE.instantiate()
	add_child(_dialogue)

	_build_wasd_hint_ui()


func _build_wasd_hint_ui() -> void:
	_wasd_layer = CanvasLayer.new()
	_wasd_layer.layer = 35
	_wasd_layer.visible = false
	add_child(_wasd_layer)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -245.0
	panel.offset_right = 245.0
	panel.offset_top = -215.0
	panel.offset_bottom = -38.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.08, 0.14, 0.90)
	sb.border_color = Color(0.36, 0.90, 1.0, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", sb)
	_wasd_layer.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var top_row := HBoxContainer.new()
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(top_row)
	top_row.add_child(_make_keycap("W"))

	var bot_row := HBoxContainer.new()
	bot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_row.add_theme_constant_override("separation", 8)
	vbox.add_child(bot_row)
	for k in ["A", "S", "D"]:
		bot_row.add_child(_make_keycap(k))

	var lbl := Label.new()
	lbl.text = "Tekan [W A S D] untuk bergerak ke depan →"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", Color(0.88, 0.96, 1.0, 1.0))
	vbox.add_child(lbl)


func _make_keycap(letter: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(48, 44)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.16, 0.24, 0.96)
	sb.border_color = Color(0.45, 0.88, 0.98, 0.85)
	sb.set_border_width_all(2)
	sb.border_width_bottom = 5
	sb.set_corner_radius_all(7)
	p.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.text = letter
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	p.add_child(lbl)

	_wasd_keys[letter] = p
	return p


# ============================================================
# PROLOGUE STATE FLOW (STEP 6 -> 7A -> 7B -> 8A/8B -> 9A/9B/9C)
# ============================================================

func _start_step_6_escape_qte() -> void:
	_phase = Phase.STEP_6_ESCAPE_QTE
	if _hud and _hud.has_method("set_objective"):
		_hud.set_objective("Opus tertimbun reruntuhan! Tekan [SPACE] berkali-kali untuk bebas!", "alert")
	if not _qte.mash_tick.is_connected(_on_opus_escape_tick):
		_qte.mash_tick.connect(_on_opus_escape_tick)
	if not _qte.qte_completed.is_connected(_on_opus_escape_completed):
		_qte.qte_completed.connect(_on_opus_escape_completed)

	_qte.start_qte(
		"dash",
		"SPACE",
		"TERTIMBUN RERUNTUHAN!",
		"Tekan [SPACEBAR] berkali-kali untuk menggeser puing!",
		Color(0.38, 0.94, 1.0, 1.0),
		13.0,
		8.0
	)


func _on_opus_escape_tick(ratio: float) -> void:
	if _phase != Phase.STEP_6_ESCAPE_QTE:
		return
	if _player and _player.has_method("shake_camera"):
		_player.shake_camera(7.5 + ratio * 6.0, 0.14)
	for i in range(_opus_rubble_nodes.size()):
		var s := _opus_rubble_nodes[i]
		if is_instance_valid(s):
			var base_p: Vector2 = s.get_meta("base_pos")
			var push_dir := Vector2(-1.0 if i == 0 else (1.0 if i == 1 else 0.0), -0.4 if i < 2 else 1.0)
			s.position = base_p + push_dir * (ratio * 34.0) + Vector2(randf_range(-5.0, 5.0), randf_range(-5.0, 5.0))


func _on_opus_escape_completed() -> void:
	if _phase != Phase.STEP_6_ESCAPE_QTE:
		return
	_qte.mash_tick.disconnect(_on_opus_escape_tick)
	_qte.qte_completed.disconnect(_on_opus_escape_completed)

	if is_instance_valid(SfxManager):
		SfxManager.play("explosion", -10.0, 0.72, 0.84)
	if _player and _player.has_method("shake_camera"):
		_player.shake_camera(13.0, 0.30)

	# Lemparkan puing reruntuhan menjauh
	for i in range(_opus_rubble_nodes.size()):
		var s := _opus_rubble_nodes[i]
		if is_instance_valid(s):
			var fly := Vector2(-180.0 if i == 0 else (180.0 if i == 1 else 20.0), -110.0 if i < 2 else 140.0)
			var tw := s.create_tween().set_parallel(true)
			tw.tween_property(s, "position", s.position + fly, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(s, "rotation_degrees", s.rotation_degrees + randf_range(-70.0, 70.0), 0.45)
			tw.tween_property(s, "modulate:a", 0.0, 0.45)
			tw.chain().tween_callback(s.queue_free)
	_opus_rubble_nodes.clear()

	# Opus bangkit -> masuk Step 7A (Mini Map Tutorial + WASD Hint)
	_phase = Phase.STEP_7A_MOVE_AND_PISTOL
	if _player:
		_player.set_buried_pose(false)
		_player.can_move = true
		_player.can_dash = false
		_player.can_shoot = false
	if _wasd_layer:
		_wasd_layer.visible = true
	if _hud and _hud.has_method("set_objective"):
		_hud.set_objective("Tekan [W A S D] untuk bergerak ke depan dan ambil Pistol [E]!", "default")


func _on_pistol_picked_up() -> void:
	if _phase != Phase.STEP_7A_MOVE_AND_PISTOL:
		return
	_phase = Phase.STEP_8_APPROACH_COMBAT
	if _wasd_layer:
		_wasd_layer.visible = false
	if _player:
		_player.can_shoot = true
		_player.set_weapon_equipped_visible(true)
	_dissolve_gate(_pistol_gate)
	if _hud and _hud.has_method("set_objective"):
		_hud.set_objective("Pistol diambil! Maju ke kanan — waspadai Kepiting Mutan di depan!", "selected")


func _trigger_combat_tutorial_modal() -> void:
	_phase = Phase.STEP_8_COMBAT_ACTIVE
	var modal := TUTORIAL_MODAL_SCENE.instantiate()
	modal.modal_closed.connect(_on_tutorial_modal_closed)
	add_child(modal)


func _on_tutorial_modal_closed() -> void:
	if _player:
		_player.can_dash = true
		_player.can_shoot = true
	for c in _tutorial_crabs:
		if is_instance_valid(c):
			c.collision_layer = 4
			c.set_physics_process(true)
			c.detection_range = 1200.0
			if c.has_method("aggro"):
				c.aggro()
	_refresh_crab_counter()
	if _hud and _hud.has_method("set_objective"):
		_hud.set_objective("Kalahkan semua Kepiting Tutorial! [Klik Kiri] Tembak  •  [SPACE] Dash", "alert")


func _on_tutorial_crab_defeated(crab: Node) -> void:
	_tutorial_crabs.erase(crab)
	if _phase != Phase.STEP_8_COMBAT_ACTIVE:
		return
	_refresh_crab_counter()
	if _tutorial_crabs.is_empty():
		_phase = Phase.STEP_9A_APPROACH_FINN
		if is_instance_valid(SfxManager):
			SfxManager.play("stage_clear", -8.0, 0.98, 1.04)
		_dissolve_gate(_combat_gate)
		if _hud and _hud.has_method("set_enemy_counter"):
			_hud.set_enemy_counter(0, _total_crabs, false)
		if _hud and _hud.has_method("set_objective"):
			_hud.set_objective("Semua kepiting kalah! Maju ke kanan & tolong Finn yang tertimbun [E]!", "selected")


func _refresh_crab_counter() -> void:
	if _hud and _hud.has_method("set_enemy_counter"):
		_hud.set_enemy_counter(_tutorial_crabs.size(), _total_crabs, true)


func _on_finn_area_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_near_finn = true
		if _phase == Phase.STEP_9A_APPROACH_FINN and _finn_prompt_label:
			_finn_prompt_label.visible = true


func _on_finn_area_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_near_finn = false
		if _finn_prompt_label:
			_finn_prompt_label.visible = false


func _start_step_9a_rescue_finn_qte() -> void:
	_phase = Phase.STEP_9A_RESCUE_QTE
	if _finn_prompt_label:
		_finn_prompt_label.visible = false
	if _player:
		_player.can_move = false
		_player.can_shoot = false
		_player.can_dash = false

	if not _qte.mash_tick.is_connected(_on_finn_rescue_tick):
		_qte.mash_tick.connect(_on_finn_rescue_tick)
	if not _qte.qte_completed.is_connected(_on_finn_rescue_completed):
		_qte.qte_completed.connect(_on_finn_rescue_completed)

	_qte.start_qte(
		"interact",
		"E",
		"SELAMATKAN FINN!",
		"Tekan [E] berkali-kali untuk mengangkat reruntuhan!",
		Color(1.0, 0.78, 0.34, 1.0),
		14.0,
		7.5
	)


func _on_finn_rescue_tick(ratio: float) -> void:
	if _phase != Phase.STEP_9A_RESCUE_QTE:
		return
	if _player and _player.has_method("shake_camera"):
		_player.shake_camera(6.5 + ratio * 5.0, 0.12)
	for i in range(_finn_rubble_nodes.size()):
		var s := _finn_rubble_nodes[i]
		if is_instance_valid(s):
			var base_p: Vector2 = s.get_meta("base_pos")
			s.position = base_p + Vector2((-1.0 if i == 0 else 1.0) * ratio * 28.0, -ratio * 24.0) + Vector2(randf_range(-4.0, 4.0), randf_range(-4.0, 4.0))


func _on_finn_rescue_completed() -> void:
	if _phase != Phase.STEP_9A_RESCUE_QTE:
		return
	_qte.mash_tick.disconnect(_on_finn_rescue_tick)
	_qte.qte_completed.disconnect(_on_finn_rescue_completed)

	if _finn_help_label:
		_finn_help_label.visible = false
	if is_instance_valid(BgmManager) and LOBBY_BGM:
		BgmManager.play_bgm(LOBBY_BGM, -15.0, false)

	for i in range(_finn_rubble_nodes.size()):
		var s := _finn_rubble_nodes[i]
		if is_instance_valid(s):
			var fly := Vector2(-150.0 if i == 0 else 150.0, -110.0)
			var tw := s.create_tween().set_parallel(true)
			tw.tween_property(s, "position", s.position + fly, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(s, "modulate:a", 0.0, 0.42)
			tw.chain().tween_callback(s.queue_free)
	_finn_rubble_nodes.clear()

	if _finn:
		_finn.set("show_nameplate", true)
		if _finn.has_method("_refresh_nameplate"):
			_finn._refresh_nameplate()
		if _finn.has_method("play_story_anim"):
			_finn.play_story_anim("waving")

	_start_step_9b_dialogue_finn()


func _start_step_9b_dialogue_finn() -> void:
	_phase = Phase.STEP_9B_DIALOGUE_FINN
	if _hud and _hud.has_method("set_objective"):
		_hud.set_objective("Berbicara dengan Finn...", "selected")

	var lines: Array[Dictionary] = [
		{
			"speaker": "Finn",
			"portrait": "finn_relieved",
			"text": "Huff... terima kasih banyak! Aku kira aku bakal tertimbun di sini selamanya! Namaku Finn — aku penyintas dari terumbu karang yang ikut terjebak di lab ini.",
		},
		{
			"speaker": "Finn",
			"portrait": "finn_surprised",
			"text": "Ledakan laboratorium tadi bikin semua sektor hancur dan makhluk-makhluk eksperimen berubah jadi monster agresif... untung kamu berhasil mengalahkan kepiting-kepiting itu!",
		},
		{
			"speaker": "Opus",
			"portrait": "opus",
			"text": "Namaku Opus. Aku dan saudaraku, Octa, diculik ke fasilitas ini. Saat lab meledak kami terpisah — penjahat itu membawa Octa ke fasilitas rahasia di bawah tanah. Aku harus menemukannya!",
		},
		{
			"speaker": "Finn",
			"portrait": "finn_cheerful",
			"text": "Octa?! Kalau kamu mau turun ke fasilitas bawah tanah, kamu tidak boleh pergi tanpa persiapan! Ayo ikut aku — ada teman lamaku, Shelly, di ujung lorong aman ini!",
		},
	]
	if not _dialogue.dialogue_finished.is_connected(_on_finn_dialogue_finished):
		_dialogue.dialogue_finished.connect(_on_finn_dialogue_finished, CONNECT_ONE_SHOT)
	_dialogue.start_dialogue(lines)


func _on_finn_dialogue_finished() -> void:
	_phase = Phase.STEP_9C_WALK_TO_SHELLY
	if _hud and _hud.has_method("set_objective"):
		_hud.set_objective("Finn mengantarmu bertemu Shelly di Zona Aman...", "selected")

	# Finn berenang mendahului ke dekat Shelly (memakai animasi walk_right 4-way!)
	if _finn and _finn.has_method("swim_to"):
		_finn.swim_to(SHELLY_POS + Vector2(-175.0, -55.0), 210.0)

	# Opus ikut meluncur mendekati Shelly dengan mulus
	if _player:
		var target_p := SHELLY_POS + Vector2(-200.0, 28.0)
		var tw := create_tween()
		tw.tween_property(_player, "global_position", target_p, 1.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await tw.finished

	if _finn and _finn.has_method("play_story_anim"):
		_finn.play_story_anim("waving")
	if _shelly and _shelly.has_method("play_story_anim"):
		_shelly.play_story_anim("trading")

	_start_step_9c_dialogue_shelly()


func _start_step_9c_dialogue_shelly() -> void:
	_phase = Phase.STEP_9C_DIALOGUE_SHELLY
	if _hud and _hud.has_method("set_objective"):
		_hud.set_objective("Berbicara dengan Shelly (Penyu Penjelajah)...", "selected")

	var lines: Array[Dictionary] = [
		{
			"speaker": "Finn",
			"portrait": "finn_cheerful",
			"text": "Shelly! Ini Opus — dia yang barusan menyelamatkanku dari reruntuhan dan kepiting mutan! Dia sedang mencari saudaranya, Octa, yang diculik ke dasar lab.",
		},
		{
			"speaker": "Shelly",
			"portrait": "shelly_happy",
			"text": "Salam kenal, Opus. Aku Shelly, penjelajah sekaligus pedagang di palung abisal ini. Terima kasih banyak sudah menolong Finn.",
		},
		{
			"speaker": "Shelly",
			"portrait": "shelly_worried",
			"text": "Fasilitas penelitian di bawah sini terdiri dari 5 tingkat kedalaman — dari Sunken Bio-Lab hingga Breached Abyssal Core di -2.000m. Tiap lantai dijaga ancaman lingkungan dan Boss mutan yang berbahaya.",
		},
		{
			"speaker": "Shelly",
			"portrait": "shelly_determined",
			"text": "Sebelum turun menyelamatkan Octa, bersiaplah di Zona Aman kami. Finn akan membantumu di Upgrade Station, dan aku menyediakan senjata serta Battle Gear di Battle Shop. Ayo masuk ke Lobby Utama!",
		},
	]
	if not _dialogue.dialogue_finished.is_connected(_on_shelly_dialogue_finished):
		_dialogue.dialogue_finished.connect(_on_shelly_dialogue_finished, CONNECT_ONE_SHOT)
	_dialogue.start_dialogue(lines)


func _on_shelly_dialogue_finished() -> void:
	_phase = Phase.STEP_10_DONE
	tutorial_completed.emit()


# ============================================================
# PROCESS & INPUT
# ============================================================

func _process(delta: float) -> void:
	_elapsed += delta
	_update_wasd_key_highlights()

	if _finn_help_label and _finn_help_label.visible:
		_finn_help_label.position.y = FINN_POS.y - 108.0 + sin(_elapsed * 5.0) * 4.0

	if _phase == Phase.STEP_8_APPROACH_COMBAT and _player and _player.global_position.x >= COMBAT_TRIGGER_X:
		_trigger_combat_tutorial_modal()

	queue_redraw()


func _update_wasd_key_highlights() -> void:
	if _wasd_layer == null or not _wasd_layer.visible:
		return
	var map := {
		"W": "move_up",
		"A": "move_left",
		"S": "move_down",
		"D": "move_right",
	}
	for letter in map.keys():
		var pressed := Input.is_action_pressed(String(map[letter]))
		if pressed:
			_wasd_pressed_flags[letter] = true
		var p: PanelContainer = _wasd_keys.get(letter)
		if p:
			var sb := p.get_theme_stylebox("panel") as StyleBoxFlat
			if sb:
				if pressed:
					sb.bg_color = Color(0.24, 0.78, 0.92, 1.0)
					sb.border_color = Color(0.85, 1.0, 1.0, 1.0)
				elif bool(_wasd_pressed_flags[letter]):
					sb.bg_color = Color(0.10, 0.34, 0.42, 0.96)
					sb.border_color = Color(0.45, 0.96, 0.84, 0.92)
				else:
					sb.bg_color = Color(0.08, 0.16, 0.24, 0.96)
					sb.border_color = Color(0.45, 0.88, 0.98, 0.85)


func _unhandled_input(event: InputEvent) -> void:
	if _phase == Phase.STEP_9A_APPROACH_FINN and _player_near_finn and event.is_action_pressed("interact"):
		_start_step_9a_rescue_finn_qte()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_cancel"):
		if _active_pause_menu and is_instance_valid(_active_pause_menu):
			return
		if _phase != Phase.STEP_6_ESCAPE_QTE and _phase != Phase.STEP_9A_RESCUE_QTE and _phase != Phase.STEP_9B_DIALOGUE_FINN and _phase != Phase.STEP_9C_DIALOGUE_SHELLY:
			_active_pause_menu = PAUSE_MENU_SCENE.instantiate()
			add_child(_active_pause_menu)
			get_viewport().set_input_as_handled()


func _on_player_health_changed(new_hp: int) -> void:
	# Proteksi ramah tutorial: jika HP turun ke <= 1 selama combat tutorial, pulihkan otomatis!
	if _player and new_hp <= 1 and _phase == Phase.STEP_8_COMBAT_ACTIVE:
		_player.heal(2)
		if is_instance_valid(SfxManager):
			SfxManager.play("supply_refill", -10.0, 1.0, 1.05)
	if _hud and _hud.has_method("set_health") and _player:
		_hud.set_health(_player.health, _player.max_health)


func _draw() -> void:
	# Panah pemandu lantai lorong 1 arah (kiri -> kanan) berdenyut halus
	var show_arrows := _phase in [Phase.STEP_7A_MOVE_AND_PISTOL, Phase.STEP_8_APPROACH_COMBAT, Phase.STEP_9A_APPROACH_FINN]
	if not show_arrows:
		return
	var arrow_xs: Array[float] = [-1100.0, -860.0, -340.0, -140.0, 1020.0, 1140.0]
	for i in range(arrow_xs.size()):
		var ax: float = arrow_xs[i]
		# Sembunyikan panah di zona yang belum terbuka
		if _phase == Phase.STEP_7A_MOVE_AND_PISTOL and ax > PISTOL_GATE_X - 40.0:
			continue
		if _phase == Phase.STEP_8_APPROACH_COMBAT and ax > COMBAT_GATE_X - 40.0:
			continue
		var pulse := 0.35 + 0.55 * (0.5 + 0.5 * sin(_elapsed * 4.5 - float(i) * 0.7))
		var col := Color(0.38, 0.96, 1.0, pulse)
		var pts := PackedVector2Array([
			Vector2(ax - 18.0, -28.0),
			Vector2(ax + 12.0, 0.0),
			Vector2(ax - 18.0, 28.0),
		])
		draw_polyline(pts, col, 6.0, true)
