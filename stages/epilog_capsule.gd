class_name EpilogCapsule
extends Area2D

signal capsule_evacuation_ready
signal epilog_completed

const DIALOGUE_BOX_SCENE: PackedScene = preload("res://prologue/dialogue_box.tscn")
const COMIC_VIEWER_SCRIPT := preload("res://ui/comic_cutscene/comic_cutscene_viewer.gd")
const ELENA_AWAKE_PATH: String = "res://assets/sprites/npcs/elena_npc.png"
const ELENA_WEAK_PATH: String = "res://assets/sprites/npcs/elena_weak_sprite.png"
const ELENA_WEAK_IDLE_SHEET_PATH: String = "res://assets/sprites/npcs/elena_weak_idle_spritesheet.png"
const OPUS_NPC_PATH: String = "res://assets/sprites/npcs/opus_npc.png"
const OCTA_TAG_PATH: String = "res://assets/sprites/npcs/octa_tag_011b.png"

@export var optional_video_path: String = "res://assets/cutscene/epilog_capsule.ogv"
@export var defer_cutscene_to_exit_door: bool = true

@onready var prompt_label: Label = get_node_or_null("PromptLabel")

var _player_inside: bool = false
var _activated: bool = false
var _cutscene_started: bool = false
var _pulse_time: float = 0.0
var _beacon_light: PointLight2D = null
var _locked_player: Node = null
var _world_elena_tex: Texture2D = null


func _ready() -> void:
	z_index = 18
	collision_layer = 0
	collision_mask = 3
	monitoring = true
	monitorable = false

	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	if prompt_label:
		prompt_label.material = unshaded
		prompt_label.text = "[E] Lepaskan & Bawa Kapsul Elena"
		prompt_label.visible = false

	# Perluas sedikit area interaksi [E] agar nyaman di luar kolisi fisik tabung
	var interact_shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if interact_shape and interact_shape.shape is CircleShape2D:
		(interact_shape.shape as CircleShape2D).radius = 158.0

	# Tambahkan kolisi fisik padat agar player tidak bisa menembus tabung kapsul medis
	_setup_solid_collider()

	if ResourceLoader.exists(ELENA_WEAK_IDLE_SHEET_PATH):
		var sheet := load(ELENA_WEAK_IDLE_SHEET_PATH) as Texture2D
		if sheet:
			var sf := SpriteFrames.new()
			sf.add_animation(&"idle")
			sf.set_animation_speed(&"idle", 5.0)
			sf.set_animation_loop(&"idle", true)
			var frame_count := maxi(1, int(float(sheet.get_width()) / 256.0))
			for i in range(frame_count):
				var at := AtlasTexture.new()
				at.atlas = sheet
				at.region = Rect2(i * 256, 0, 256, 256)
				sf.add_frame(&"idle", at)
			var elena_anim := AnimatedSprite2D.new()
			elena_anim.name = "ElenaIdleSprite"
			elena_anim.sprite_frames = sf
			elena_anim.position = Vector2(0.0, -14.0)
			elena_anim.scale = Vector2(0.50, 0.50)
			elena_anim.modulate = Color(0.84, 0.96, 1.0, 0.95)
			elena_anim.z_index = 1
			elena_anim.play(&"idle")
			add_child(elena_anim)
			_world_elena_tex = null
	elif ResourceLoader.exists(ELENA_WEAK_PATH):
		_world_elena_tex = load(ELENA_WEAK_PATH) as Texture2D
	elif ResourceLoader.exists(ELENA_AWAKE_PATH):
		_world_elena_tex = load(ELENA_AWAKE_PATH) as Texture2D

	_setup_beacon_light()
	queue_redraw()


func _setup_solid_collider() -> void:
	if get_node_or_null("CapsuleSolidBody") != null:
		return
	var solid := StaticBody2D.new()
	solid.name = "CapsuleSolidBody"
	solid.collision_layer = 1
	solid.collision_mask = 0
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(118.0, 140.0)
	cs.shape = rect
	cs.position = Vector2(0.0, -4.0)
	solid.add_child(cs)
	add_child(solid)


func _setup_beacon_light() -> void:
	if _beacon_light and is_instance_valid(_beacon_light):
		return
	var tex := GradientTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(0.45, 0.98, 0.88, 0.62),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	tex.gradient = grad

	_beacon_light = PointLight2D.new()
	_beacon_light.name = "CapsuleBeaconLight"
	_beacon_light.texture = tex
	_beacon_light.color = Color(0.36, 0.96, 0.88, 1.0)
	_beacon_light.energy = 1.25
	_beacon_light.scale = Vector2(2.6, 2.6)
	add_child(_beacon_light)


func _process(delta: float) -> void:
	if _activated:
		return
	_pulse_time += delta
	if _beacon_light and is_instance_valid(_beacon_light):
		_beacon_light.energy = 1.25 + sin(_pulse_time * 2.8) * 0.16
	if prompt_label and prompt_label.visible:
		prompt_label.position.y = -142.0 + sin(_pulse_time * 4.4) * 3.5
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _activated or not _player_inside:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		activate_capsule()


func _on_body_entered(body: Node2D) -> void:
	if _activated or not body.is_in_group("player"):
		return
	_player_inside = true
	if prompt_label:
		prompt_label.visible = true


func _on_body_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = false
	if prompt_label:
		prompt_label.visible = false


func activate_capsule() -> void:
	if _activated:
		return
	_activated = true
	_player_inside = false
	monitoring = false
	if prompt_label:
		prompt_label.visible = false

	if is_instance_valid(SfxManager):
		SfxManager.play("terminal_beep", -9.0, 0.98, 1.02)

	if defer_cutscene_to_exit_door:
		# Lepaskan kapsul medis agar dibawa Opus ke Pintu Keluar Evakuasi di utara ruangan
		var solid := get_node_or_null("CapsuleSolidBody") as StaticBody2D
		if solid:
			for c in solid.get_children():
				if c is CollisionShape2D:
					(c as CollisionShape2D).set_deferred("disabled", true)
		if is_instance_valid(SfxManager):
			SfxManager.play("heal", -10.0, 0.98, 1.04)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(self, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
		if _beacon_light and is_instance_valid(_beacon_light):
			tw.tween_property(_beacon_light, "energy", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
			tw.chain().tween_callback(func():
				if _beacon_light and is_instance_valid(_beacon_light):
					_beacon_light.enabled = false
			)
		capsule_evacuation_ready.emit()
		return

	start_epilog_sequence()


func start_epilog_sequence() -> void:
	if _cutscene_started:
		return
	_cutscene_started = true
	_lock_player(true)
	_run_epilog_cutscene()


func _run_epilog_cutscene() -> void:
	var host := get_tree().current_scene if get_tree() and get_tree().current_scene else self

	# 1) Dialog Evakuasi & Pengorbanan Dr. Nereus (PDF hal. 29-30)
	var evac_lines: Array[Dictionary] = LoreDatabase.get_event_dialogue("floor5_evacuation") if is_instance_valid(LoreDatabase) else []
	if not evac_lines.is_empty() and DIALOGUE_BOX_SCENE:
		var evac_dlg := DIALOGUE_BOX_SCENE.instantiate()
		host.add_child(evac_dlg)
		if evac_dlg is CanvasLayer:
			(evac_dlg as CanvasLayer).layer = 70
		if evac_dlg.has_method("start_dialogue"):
			evac_dlg.call("start_dialogue", evac_lines)
			if evac_dlg.has_signal("dialogue_finished"):
				await evac_dlg.dialogue_finished
		if is_instance_valid(evac_dlg):
			evac_dlg.queue_free()

	if not is_inside_tree():
		return

	var overlay := CanvasLayer.new()
	overlay.name = "EpilogCutsceneLayer"
	overlay.layer = 65
	host.add_child(overlay)

	if not optional_video_path.is_empty() and ResourceLoader.exists(optional_video_path):
		var video_stream := load(optional_video_path) as VideoStream
		if video_stream:
			var vp_player := VideoStreamPlayer.new()
			vp_player.set_anchors_preset(Control.PRESET_FULL_RECT)
			vp_player.expand = true
			vp_player.stream = video_stream
			overlay.add_child(vp_player)
			vp_player.play()
			await vp_player.finished
			await _play_epilog_monologue(host)
			await _execute_cut_to_black(overlay)
			return

	# 2) ZZZ-Style Multi-Panel Comic Cutscene (Halaman 1: Kapsul Medis 3 Panel, Halaman 2: Terumbu Karang 3 Panel)
	var comic := COMIC_VIEWER_SCRIPT.new() as Control
	comic.setup(_build_epilog_comic_pages(), {
		"allow_skip": false,
		"final_button_text": "AKHIRI CERITA  ▶",
	})
	overlay.add_child(comic)
	await comic.cutscene_completed
	if not is_instance_valid(overlay):
		return
	if is_instance_valid(comic):
		comic.queue_free()

	await _execute_cut_to_black(overlay)


func _build_epilog_comic_pages() -> Array[Dictionary]:
	var cap_beats: Array[Dictionary] = []
	var mono_lines: Array[Dictionary] = []
	if is_instance_valid(LoreDatabase):
		cap_beats = LoreDatabase.get_event_dialogue("epilog_cutscene")
		mono_lines = LoreDatabase.get_event_dialogue("epilog_monologue")

	var beat_0: Dictionary = cap_beats[0] if cap_beats.size() > 0 else {
		"speaker": "SISTEM",
		"text": "Opus menyalakan sistem penunjang kehidupan portabel dan memasukkan formula pemulihan ke dalam kapsul medis.",
	}
	var beat_1: Dictionary = cap_beats[1] if cap_beats.size() > 1 else {
		"speaker": "SISTEM",
		"text": "Cahaya kapsul menyala, formula mengalir masuk menstabilkan kondisi anak Dr. Nereus di dalamnya.",
	}
	var beat_2: Dictionary = cap_beats[2] if cap_beats.size() > 2 else {
		"speaker": "SISTEM",
		"text": "Indikator vital kembali stabil; sosok gurita kecil di dalam kapsul medis perlahan membuka mata.",
	}

	# Bagi monolog terumbu karang ke 3 panel (kedatangan, kenangan tag Octa, janji baru)
	var reef_lines_1: Array[Dictionary] = []
	var reef_lines_2: Array[Dictionary] = []
	var reef_lines_3: Array[Dictionary] = []
	for i in range(mono_lines.size()):
		if i <= 2:
			reef_lines_1.append(mono_lines[i])
		elif i <= 5:
			reef_lines_2.append(mono_lines[i])
		else:
			reef_lines_3.append(mono_lines[i])

	if reef_lines_1.is_empty():
		reef_lines_1.append({
			"speaker": "NARASI",
			"text": "Setelah meninggalkan fasilitas penelitian, Opus membawa kapsul medis menuju kawasan terumbu karang yang damai.",
		})
	if reef_lines_2.is_empty():
		reef_lines_2.append({
			"speaker": "Opus",
			"portrait": "opus_hurt",
			"text": "Maafkan aku karena tidak bisa menepati janjiku, Octa... Tapi aku sudah melakukan apa yang kamu minta.",
		})
	if reef_lines_3.is_empty():
		reef_lines_3.append({
			"speaker": "NARASI",
			"text": "Perjalanannya untuk menemukan sang adik telah berakhir. Kini ia memiliki satu tanggung jawab terakhir: menjaga kehidupan yang dipercayakan Octa kepadanya.",
		})

	return [
		{
			"page_tag": "EPILOG  •  KAPSUL MEDIS",
			"bg_art_path": "res://ui/main_menu/assets/main_menu_bg_1.png",
			"bg_color": Color(0.020, 0.056, 0.082, 1.0),
			"accent": Color(0.34, 0.96, 0.86, 1.0),
			"panels": [
				{
					"art_path": "res://assets/cutscene/epilog_01_formula.jpg",
					"rect": Rect2(0.00, 0.00, 0.54, 0.48),
					"enter_offset": Vector2(-32.0, -20.0),
					"badge": "PANEL 01  •  FORMULA PEMULIHAN",
					"title": "MENGAKTIFKAN KAPSUL MEDIS",
					"accent": Color(0.36, 0.96, 0.84, 1.0),
					"sfx": "terminal_beep",
					"sfx_volume": -9.0,
					"lines": [beat_0],
				},
				{
					"art_path": "res://assets/cutscene/epilog_02_stabilize.jpg",
					"rect": Rect2(0.56, 0.00, 0.44, 1.00),
					"enter_offset": Vector2(36.0, 0.0),
					"badge": "PANEL 02  •  STABILISASI VITAL",
					"title": "CAHAYA PEMULIHAN",
					"accent": Color(0.32, 0.98, 0.92, 1.0),
					"flash": "cyan",
					"lines": [beat_1],
				},
				{
					"art_path": "res://assets/cutscene/epilog_03_awake.jpg",
					"rect": Rect2(0.00, 0.52, 0.54, 0.48),
					"enter_offset": Vector2(-32.0, 22.0),
					"badge": "PANEL 03  •  ELENA TERBANGUN",
					"title": "HARAPAN YANG KEMBALI",
					"accent": Color(0.52, 1.0, 0.84, 1.0),
					"sfx": "heal",
					"sfx_volume": -8.0,
					"lines": [beat_2],
				},
			],
		},
		{
			"page_tag": "EPILOG  •  TERUMBU KARANG & JANJI TERAKHIR",
			"bg_art_path": "res://ui/main_menu/assets/main_menu_bg_2.png",
			"bg_color": Color(0.024, 0.072, 0.118, 1.0),
			"accent": Color(0.45, 0.94, 1.0, 1.0),
			"panels": [
				{
					"art_path": "res://assets/cutscene/epilog_04_reef_arrival.jpg",
					"rect": Rect2(0.00, 0.00, 1.00, 0.48),
					"enter_offset": Vector2(0.0, -28.0),
					"badge": "PANEL 04  •  LAUT YANG TENANG",
					"title": "TERUMBU KARANG YANG DAMAI",
					"accent": Color(0.42, 0.96, 1.0, 1.0),
					"lines": reef_lines_1,
				},
				{
					"art_path": "res://assets/cutscene/epilog_05_octa_tag.jpg",
					"rect": Rect2(0.00, 0.51, 0.49, 0.49),
					"enter_offset": Vector2(-32.0, 20.0),
					"badge": "PANEL 05  •  TAG 011-B",
					"title": "KENANGAN OCTA",
					"accent": Color(1.0, 0.86, 0.46, 1.0),
					"lines": reef_lines_2,
				},
				{
					"art_path": "res://assets/cutscene/epilog_06_promise.jpg",
					"rect": Rect2(0.51, 0.51, 0.49, 0.49),
					"enter_offset": Vector2(32.0, 20.0),
					"badge": "PANEL 06  •  AWAL BARU",
					"title": "JANJI YANG DIJAGA",
					"accent": Color(0.54, 1.0, 0.88, 1.0),
					"lines": reef_lines_3,
				},
			],
		},
	]


func _play_epilog_monologue(host: Node) -> void:
	var mono_lines: Array[Dictionary] = LoreDatabase.get_event_dialogue("epilog_monologue") if is_instance_valid(LoreDatabase) else []
	if mono_lines.is_empty() or DIALOGUE_BOX_SCENE == null:
		return
	var dlg := DIALOGUE_BOX_SCENE.instantiate()
	host.add_child(dlg)
	if dlg is CanvasLayer:
		(dlg as CanvasLayer).layer = 70
	if dlg.has_method("start_dialogue"):
		dlg.call("start_dialogue", mono_lines)
		if dlg.has_signal("dialogue_finished"):
			await dlg.dialogue_finished
	if is_instance_valid(dlg):
		dlg.queue_free()


func _wait_beat_or_skip(duration: float) -> void:
	var elapsed := 0.0
	var min_lock := 0.6
	while elapsed < duration and is_inside_tree():
		await get_tree().process_frame
		if not is_inside_tree():
			return
		elapsed += get_process_delta_time()
		if elapsed >= min_lock and (Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("dash") or Input.is_action_just_pressed("ui_accept")):
			break


func _execute_cut_to_black(overlay: CanvasLayer) -> void:
	# EPI_END: Fade to Black -> Layar "TAMAT" -> Credit Developer -> Victory Screen
	if is_instance_valid(BgmManager):
		BgmManager.stop_bgm()
		if BgmManager.has_method("set_ambience_enabled"):
			BgmManager.set_ambience_enabled(false)

	var black := ColorRect.new()
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.color = Color(0.0, 0.0, 0.0, 0.0)
	overlay.add_child(black)
	var tw_fade := create_tween()
	tw_fade.tween_property(black, "color:a", 1.0, 1.0)
	await tw_fade.finished
	if not is_inside_tree() or not is_instance_valid(overlay):
		return

	# 1) Layar "TAMAT"
	var tamat_box := VBoxContainer.new()
	tamat_box.set_anchors_preset(Control.PRESET_CENTER)
	tamat_box.offset_left = -460.0
	tamat_box.offset_right = 460.0
	tamat_box.offset_top = -90.0
	tamat_box.offset_bottom = 90.0
	tamat_box.alignment = BoxContainer.ALIGNMENT_CENTER
	tamat_box.add_theme_constant_override("separation", 16)
	tamat_box.modulate.a = 0.0
	overlay.add_child(tamat_box)

	var tamat_lbl := Label.new()
	tamat_lbl.text = "— TAMAT —"
	tamat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tamat_lbl.add_theme_font_size_override("font_size", 68)
	tamat_lbl.add_theme_color_override("font_color", Color(0.76, 0.96, 1.0, 1.0))
	tamat_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.18, 0.28, 1.0))
	tamat_lbl.add_theme_constant_override("outline_size", 8)
	tamat_box.add_child(tamat_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "Abyssal Survival  •  Akhir Perjalanan Opus"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 22)
	sub_lbl.add_theme_color_override("font_color", Color(0.70, 0.86, 0.94, 0.90))
	tamat_box.add_child(sub_lbl)

	var tw_tamat_in := create_tween()
	tw_tamat_in.tween_property(tamat_box, "modulate:a", 1.0, 1.0)
	await tw_tamat_in.finished
	await _wait_beat_or_skip(2.6)
	if not is_inside_tree() or not is_instance_valid(overlay):
		return
	var tw_tamat_out := create_tween()
	tw_tamat_out.tween_property(tamat_box, "modulate:a", 0.0, 0.7)
	await tw_tamat_out.finished
	if is_instance_valid(tamat_box):
		tamat_box.queue_free()

	# 2) Credit Developer (scroll halus ke atas, bisa dilewati dengan SPACE / E / ESC)
	await _play_developer_credits(overlay)

	if is_instance_valid(overlay):
		overlay.queue_free()
	_lock_player(false)
	epilog_completed.emit()


func _play_developer_credits(overlay: CanvasLayer) -> void:
	if not is_inside_tree() or not is_instance_valid(overlay):
		return
	var vp := get_viewport().get_visible_rect().size
	var credit_root := Control.new()
	credit_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	credit_root.clip_contents = true
	overlay.add_child(credit_root)

	var scroll_box := VBoxContainer.new()
	scroll_box.position = Vector2(vp.x * 0.5 - 420.0, vp.y + 30.0)
	scroll_box.size = Vector2(840.0, 1100.0)
	scroll_box.add_theme_constant_override("separation", 18)
	credit_root.add_child(scroll_box)

	var entries: Array[Array] = [
		["ABYSSAL SURVIVAL", 42, Color(0.45, 0.96, 1.0, 1.0)],
		["CREDITS  —  TIM \"SESUAI DESKRIPSI\"", 22, Color(0.78, 0.90, 0.98, 0.90)],
		["", 16, Color.WHITE],
		["PROJECT MANAGER & GAME DESIGNER", 18, Color(0.45, 0.94, 0.88, 1.0)],
		["Nizar Kurnia Alfaizi", 24, Color(0.95, 0.98, 1.0, 1.0)],
		["", 10, Color.WHITE],
		["PROGRAMMER (GAMEPLAY & SYSTEMS)", 18, Color(0.45, 0.94, 0.88, 1.0)],
		["Muhammad Amir Al-Aqwa", 24, Color(0.95, 0.98, 1.0, 1.0)],
		["", 10, Color.WHITE],
		["ARTIST 2D (PIXEL ART & ENVIRONMENT)", 18, Color(0.45, 0.94, 0.88, 1.0)],
		["Muhammad Faisal Rosyid", 24, Color(0.95, 0.98, 1.0, 1.0)],
		["", 10, Color.WHITE],
		["AUDIO, BGM & SFX", 18, Color(0.45, 0.94, 0.88, 1.0)],
		["Muhammad Syahril Rizky Fauzan", 24, Color(0.95, 0.98, 1.0, 1.0)],
		["SFX Assets: Freesound & Pixabay", 20, Color(0.84, 0.94, 1.0, 0.92)],
		["", 10, Color.WHITE],
		["GAME WRITER & QA-TESTER", 18, Color(0.45, 0.94, 0.88, 1.0)],
		["Indri Rachma", 24, Color(0.95, 0.98, 1.0, 1.0)],
		["", 10, Color.WHITE],
		["ENGINE & TOOLS", 18, Color(0.45, 0.94, 0.88, 1.0)],
		["Godot Engine 4.7", 24, Color(0.95, 0.98, 1.0, 1.0)],
		["", 24, Color.WHITE],
		["TERIMA KASIH TELAH BERMAIN!", 30, Color(1.0, 0.88, 0.56, 1.0)],
		["\"Menjaga kehidupan yang telah dipercayakan Octa.\"", 20, Color(0.84, 0.74, 1.0, 0.92)],
	]
	for e in entries:
		var lbl := Label.new()
		lbl.text = String(e[0])
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", int(e[1]))
		lbl.add_theme_color_override("font_color", e[2])
		scroll_box.add_child(lbl)

	var skip_hint := Label.new()
	skip_hint.anchor_left = 1.0
	skip_hint.anchor_right = 1.0
	skip_hint.anchor_top = 1.0
	skip_hint.anchor_bottom = 1.0
	skip_hint.offset_left = -360.0
	skip_hint.offset_right = -28.0
	skip_hint.offset_top = -48.0
	skip_hint.offset_bottom = -18.0
	skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	skip_hint.text = "[SPACE / E / ESC] Lanjut ke Ringkasan  ▶"
	skip_hint.add_theme_font_size_override("font_size", 16)
	skip_hint.add_theme_color_override("font_color", Color(0.68, 0.86, 0.94, 0.78))
	credit_root.add_child(skip_hint)

	var scroll_speed := 72.0
	var min_lock := 0.8
	var elapsed := 0.0
	var total_h := maxf(1100.0, scroll_box.get_combined_minimum_size().y)
	var end_y := -(total_h + 60.0)
	while is_inside_tree() and is_instance_valid(credit_root) and scroll_box.position.y > end_y:
		await get_tree().process_frame
		if not is_inside_tree() or not is_instance_valid(credit_root):
			return
		var dt := get_process_delta_time()
		elapsed += dt
		scroll_box.position.y -= scroll_speed * dt
		if elapsed >= min_lock and (
			Input.is_action_just_pressed("interact")
			or Input.is_action_just_pressed("dash")
			or Input.is_action_just_pressed("ui_accept")
			or Input.is_action_just_pressed("ui_cancel")
		):
			break

	if is_instance_valid(credit_root):
		var tw_end := create_tween()
		tw_end.tween_property(credit_root, "modulate:a", 0.0, 0.45)
		await tw_end.finished
		if is_instance_valid(credit_root):
			credit_root.queue_free()


func _lock_player(locked: bool) -> void:
	if locked:
		_locked_player = get_tree().get_first_node_in_group("player") if get_tree() else null
	if _locked_player == null or not is_instance_valid(_locked_player):
		return
	if _locked_player.has_method("set_cutscene_lock"):
		_locked_player.set_cutscene_lock(locked)
	elif "can_move" in _locked_player:
		_locked_player.can_move = not locked
	if not locked:
		_locked_player = null


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_pulse_time * 3.0)
	var warn_blink := 0.4 + 0.6 * (0.5 + 0.5 * sin(_pulse_time * 6.5))

	# Bayangan alas pedestal kapsul
	draw_set_transform(Vector2(0.0, 74.0), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 82.0, Color(0.01, 0.03, 0.06, 0.62))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Pendar cahaya bioluminesen di lantai
	draw_circle(Vector2(0.0, -8.0), 96.0 + pulse * 8.0, Color(0.26, 0.94, 0.88, 0.14))
	draw_arc(Vector2(0.0, -8.0), 84.0 + pulse * 5.0, 0.0, TAU, 44, Color(0.36, 0.96, 0.88, 0.42), 2.0, true)

	# Pipa penghubung kiri & kanan ke konsol medis
	draw_line(Vector2(-60.0, -54.0), Vector2(-60.0, 44.0), Color(0.18, 0.30, 0.38, 1.0), 8.0)
	draw_line(Vector2(-60.0, 26.0), Vector2(-50.0, 26.0), Color(0.24, 0.42, 0.50, 1.0), 7.0)
	draw_line(Vector2(50.0, 30.0), Vector2(66.0, 30.0), Color(0.20, 0.46, 0.52, 1.0), 7.0)
	draw_line(Vector2(50.0, 30.0), Vector2(66.0, 30.0), Color(0.36, 1.0, 0.86, 0.55 + 0.35 * pulse), 2.8)

	# Tutup atas & pedestal bawah metalik bertingkat (diperbesar setara skala Opus/Elena)
	var body_rect := Rect2(-52.0, -86.0, 104.0, 144.0)
	draw_rect(Rect2(-62.0, -100.0, 124.0, 16.0), Color(0.11, 0.18, 0.25, 1.0), true)
	draw_rect(Rect2(-62.0, -100.0, 124.0, 16.0), Color(0.32, 0.62, 0.72, 0.85), false, 2.2)
	draw_rect(Rect2(-34.0, -110.0, 68.0, 12.0), Color(0.16, 0.25, 0.34, 1.0), true)

	draw_rect(Rect2(-66.0, 56.0, 132.0, 22.0), Color(0.10, 0.16, 0.23, 1.0), true)
	draw_rect(Rect2(-66.0, 56.0, 132.0, 22.0), Color(0.32, 0.62, 0.72, 0.85), false, 2.2)
	draw_rect(Rect2(-56.0, 48.0, 112.0, 10.0), Color(0.16, 0.26, 0.36, 1.0), true)
	# Lampu indikator LED status di pedestal bawah
	draw_circle(Vector2(-38.0, 67.0), 4.2, Color(1.0, 0.28, 0.32, warn_blink))
	draw_circle(Vector2(-20.0, 67.0), 4.2, Color(0.32, 0.98, 0.86, 0.85))
	draw_rect(Rect2(6.0, 62.0, 42.0, 10.0), Color(0.04, 0.14, 0.20, 1.0), true)
	draw_line(Vector2(10.0, 67.0), Vector2(44.0, 67.0), Color(0.38, 1.0, 0.82, 0.85), 2.2)

	# Badan tabung kaca + cairan penunjang kehidupan
	draw_rect(body_rect, Color(0.05, 0.22, 0.32, 0.92), true)
	draw_rect(Rect2(-44.0, -78.0, 88.0, 126.0), Color(0.20, 0.78, 0.82, 0.32 + 0.12 * pulse), true)

	# Gelembung halus naik di dalam cairan tabung
	for bi in range(5):
		var by := 40.0 - fmod(_pulse_time * (20.0 + float(bi) * 4.0) + float(bi) * 24.0, 110.0)
		var bx := -32.0 + float(bi) * 16.0 + sin(_pulse_time * 2.5 + float(bi)) * 3.0
		draw_arc(Vector2(bx, by), 2.8 + float(bi % 2), 0.0, TAU, 10, Color(0.70, 1.0, 0.98, 0.55), 1.3, true)

	# Elena (anak Dr. Nereus) mengambang lemah di dalam kapsul (fallback jika AnimatedSprite2D tidak ada)
	if get_node_or_null("ElenaIdleSprite") == null:
		if _world_elena_tex:
			var eh := 112.0
			var ew := eh * (float(_world_elena_tex.get_width()) / maxf(1.0, float(_world_elena_tex.get_height())))
			var bob := sin(_pulse_time * 2.0) * 2.5
			draw_texture_rect(_world_elena_tex, Rect2(-ew * 0.5, -66.0 + bob, ew, eh), false, Color(0.76, 0.92, 0.98, 0.92))
		else:
			draw_circle(Vector2(0.0, -14.0), 9.0, Color(0.04, 0.10, 0.16, 0.85))
			draw_rect(Rect2(-8.0, -4.0, 16.0, 22.0), Color(0.04, 0.10, 0.16, 0.85), true)

	# Bingkai kaca luar & kilau refleksi kaca
	draw_rect(body_rect, Color(0.45, 0.96, 0.96, 0.92), false, 3.2)
	draw_line(Vector2(-38.0, -74.0), Vector2(-38.0, 44.0), Color(0.88, 1.0, 1.0, 0.28), 4.5)
	draw_line(Vector2(38.0, -70.0), Vector2(38.0, 38.0), Color(0.88, 1.0, 1.0, 0.14), 2.2)

	# Konsol vial Recovery Formula di sisi kanan kapsul
	draw_rect(Rect2(64.0, 10.0, 26.0, 44.0), Color(0.10, 0.18, 0.26, 1.0), true)
	draw_rect(Rect2(64.0, 10.0, 26.0, 44.0), Color(0.34, 0.88, 0.92, 0.80), false, 2.0)
	draw_rect(Rect2(70.0, 17.0, 14.0, 28.0), Color(0.35, 1.0, 0.84, 0.95), true)
	draw_circle(Vector2(77.0, 31.0), 17.0 + pulse * 3.0, Color(0.35, 1.0, 0.84, 0.18))
