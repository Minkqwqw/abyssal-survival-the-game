class_name BossHudHelper
extends RefCounted

# ============================================================
# BOSS HUD & PHASE 2 IMMUNE VISUAL HELPER
# ============================================================
# Menyeragamkan bar HP boss agar solid/tidak transparan,
# menampilkan angka HP, serta memberi notifikasi visual jelas
# (banner, bar emas, shield ring, dan popup deflect) saat
# boss memasuki Fase 2 dan sedang IMMUNE (kebal).
# ============================================================

class ImmuneShieldAura extends Node2D:
	var shield_radius: float = 110.0
	var _t: float = 0.0
	var _label: Label = null

	func _ready() -> void:
		z_index = 20
		_label = Label.new()
		_label.text = "IMMUNE!"
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.position = Vector2(-90.0, -shield_radius - 38.0)
		_label.size = Vector2(180.0, 34.0)
		_label.add_theme_font_size_override("font_size", 22)
		_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35, 1.0))
		_label.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.0, 1.0))
		_label.add_theme_constant_override("outline_size", 5)
		add_child(_label)

	func _process(delta: float) -> void:
		_t += delta
		if _label:
			var pulse := 0.78 + 0.22 * sin(_t * 9.0)
			_label.modulate = Color(1.0, 1.0, 1.0, pulse)
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.5 + 0.5 * sin(_t * 8.0)
		var r := shield_radius + pulse * 6.0
		draw_circle(Vector2.ZERO, r, Color(1.0, 0.85, 0.20, 0.14 + 0.06 * pulse))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, Color(1.0, 0.88, 0.30, 0.95), 4.5, true)
		draw_arc(Vector2.ZERO, r - 10.0, _t * 2.5, _t * 2.5 + PI * 1.35, 36, Color(0.55, 0.96, 1.0, 0.85), 3.0, true)
		draw_arc(Vector2.ZERO, r - 10.0, _t * 2.5 + PI, _t * 2.5 + PI * 2.35, 36, Color(1.0, 0.96, 0.65, 0.85), 3.0, true)


static func style_boss_hud(
	boss: Node2D,
	health_bar: ProgressBar,
	title_label: Label,
	fill_color: Color = Color(0.92, 0.16, 0.24, 1.0)
) -> void:
	if health_bar == null:
		return

	var canvas := health_bar.get_parent() as CanvasLayer
	if canvas:
		canvas.layer = 6

	# Background bar yang solid & kontras (tidak transparan)
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.05, 0.07, 0.11, 0.97)
	bg_style.border_color = Color(0.86, 0.94, 1.0, 0.95)
	bg_style.set_border_width_all(3)
	bg_style.set_corner_radius_all(6)
	bg_style.shadow_color = Color(0.0, 0.0, 0.0, 0.72)
	bg_style.shadow_size = 6

	# Fill bar 100% opaque + highlight border
	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = Color(fill_color.r, fill_color.g, fill_color.b, 1.0)
	fill_style.border_color = Color(1.0, 1.0, 1.0, 0.35)
	fill_style.border_width_top = 2
	fill_style.set_corner_radius_all(4)

	health_bar.modulate = Color.WHITE
	health_bar.self_modulate = Color.WHITE
	health_bar.add_theme_stylebox_override("background", bg_style)
	health_bar.add_theme_stylebox_override("fill", fill_style)
	health_bar.set_meta("normal_fill_style", fill_style)

	# Pastikan teks HP tampil jelas di dalam bar
	var hp_lbl := health_bar.get_node_or_null("HpValueLabel") as Label
	if hp_lbl == null:
		hp_lbl = Label.new()
		hp_lbl.name = "HpValueLabel"
		hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_lbl.add_theme_font_size_override("font_size", 18)
		hp_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
		hp_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 1.0))
		hp_lbl.add_theme_constant_override("outline_size", 4)
		health_bar.add_child(hp_lbl)

	if title_label:
		title_label.add_theme_font_size_override("font_size", 22)
		title_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 1.0))
		title_label.add_theme_constant_override("outline_size", 5)

	# Buat banner peringatan Phase 2 Immune tepat di bawah HealthBar
	if canvas and canvas.get_node_or_null("ImmuneBanner") == null:
		var banner := PanelContainer.new()
		banner.name = "ImmuneBanner"
		banner.visible = false
		banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		banner.anchor_left = 0.5
		banner.anchor_right = 0.5
		banner.offset_left = -350.0
		banner.offset_top = health_bar.offset_bottom + 8.0
		banner.offset_right = 350.0
		banner.offset_bottom = health_bar.offset_bottom + 52.0

		var banner_style := StyleBoxFlat.new()
		banner_style.bg_color = Color(0.14, 0.09, 0.02, 0.95)
		banner_style.border_color = Color(1.0, 0.85, 0.25, 1.0)
		banner_style.set_border_width_all(2)
		banner_style.set_corner_radius_all(8)
		banner_style.content_margin_left = 14
		banner_style.content_margin_right = 14
		banner_style.content_margin_top = 4
		banner_style.content_margin_bottom = 4
		banner.add_theme_stylebox_override("panel", banner_style)

		var lbl := Label.new()
		lbl.name = "BannerLabel"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 19)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.45, 1.0))
		lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.0, 1.0))
		lbl.add_theme_constant_override("outline_size", 4)
		lbl.text = "FASE 2 TRANSISI — BOSS SEDANG IMMUNE (KEBAL)!"
		banner.add_child(lbl)
		canvas.add_child(banner)

	update_health(health_bar, int(health_bar.value), int(health_bar.max_value), false)
	if boss:
		boss.set_meta("boss_hud_styled", true)


static func update_health(health_bar: ProgressBar, current_hp: int, max_hp: int, is_immune: bool = false) -> void:
	if health_bar == null:
		return
	health_bar.max_value = maxi(1, max_hp)
	health_bar.value = clampi(current_hp, 0, maxi(1, max_hp))
	var hp_lbl := health_bar.get_node_or_null("HpValueLabel") as Label
	if hp_lbl:
		if is_immune:
			hp_lbl.text = "IMMUNE (KEBAL)  —  %d / %d" % [maxi(0, current_hp), maxi(1, max_hp)]
		else:
			hp_lbl.text = "%d / %d" % [maxi(0, current_hp), maxi(1, max_hp)]


static func set_phase2_immune(
	boss: Node2D,
	health_bar: ProgressBar,
	active: bool,
	shield_radius: float = 110.0,
	current_hp: int = 0,
	max_hp: int = 1
) -> void:
	if health_bar:
		var canvas := health_bar.get_parent() as CanvasLayer
		var banner := canvas.get_node_or_null("ImmuneBanner") as PanelContainer if canvas else null
		if active:
			var immune_fill := StyleBoxFlat.new()
			immune_fill.bg_color = Color(0.98, 0.78, 0.16, 1.0)
			immune_fill.border_color = Color(1.0, 1.0, 0.85, 0.9)
			immune_fill.set_border_width_all(2)
			immune_fill.set_corner_radius_all(4)
			health_bar.add_theme_stylebox_override("fill", immune_fill)

			if banner:
				var banner_y: float = float(boss.get_meta("immune_banner_y", health_bar.offset_bottom + 8.0)) if (boss and is_instance_valid(boss)) else (health_bar.offset_bottom + 8.0)
				banner.offset_top = banner_y
				banner.offset_bottom = banner_y + 44.0
				banner.visible = true
				banner.modulate = Color.WHITE
				var lbl := banner.get_node_or_null("BannerLabel") as Label
				if lbl:
					lbl.text = "⚡ FASE 2 — BOSS SEDANG IMMUNE (KEBAL SEMENTARA)!"
					lbl.add_theme_color_override("font_color", Color(1.0, 0.93, 0.38, 1.0))
		else:
			if health_bar.has_meta("normal_fill_style"):
				health_bar.add_theme_stylebox_override("fill", health_bar.get_meta("normal_fill_style"))
			if banner:
				var lbl := banner.get_node_or_null("BannerLabel") as Label
				if lbl:
					lbl.text = "⚔ FASE 2 DIMULAI — PERISAI HILANG, SERANG SEKARANG!"
					lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.78, 1.0))
				banner.visible = true
				banner.modulate = Color.WHITE
				var tw := banner.create_tween()
				tw.tween_interval(1.3)
				tw.tween_property(banner, "modulate:a", 0.0, 0.45)
				tw.tween_callback(func():
					if is_instance_valid(banner):
						banner.visible = false
						banner.modulate = Color.WHITE
				)

		update_health(health_bar, current_hp, max_hp, active)

	if boss == null or not is_instance_valid(boss):
		return

	if active:
		if is_instance_valid(SfxManager):
			SfxManager.play("boss_phase2", -7.0, 0.96, 1.04, 400)
		if is_instance_valid(GameState) and GameState.has_method("shake_camera"):
			GameState.shake_camera(10.5, 0.42)

	var existing := boss.get_node_or_null("Phase2ImmuneAura")
	if active:
		if existing == null:
			var aura := ImmuneShieldAura.new()
			aura.name = "Phase2ImmuneAura"
			aura.shield_radius = shield_radius
			boss.add_child(aura)
	else:
		if existing and is_instance_valid(existing):
			existing.queue_free()


static func spawn_immune_popup(boss: Node2D, custom_text: String = "IMMUNE!") -> void:
	if boss == null or not is_instance_valid(boss) or not boss.is_inside_tree():
		return
	var now := Time.get_ticks_msec()
	var last_ms := int(boss.get_meta("last_immune_popup_ms", 0))
	if now - last_ms < 220:
		return
	boss.set_meta("last_immune_popup_ms", now)
	if is_instance_valid(SfxManager):
		SfxManager.play("boss_immune", -12.0, 0.95, 1.08, 180)

	var scene_root := boss.get_tree().current_scene
	if scene_root == null:
		return

	var holder := Node2D.new()
	holder.z_index = 40
	holder.global_position = boss.global_position + Vector2(randf_range(-42.0, 42.0), -82.0)

	var lbl := Label.new()
	lbl.text = custom_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(-80.0, -16.0)
	lbl.size = Vector2(160.0, 34.0)
	lbl.add_theme_font_size_override("font_size", 21)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.30, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.0, 1.0))
	lbl.add_theme_constant_override("outline_size", 4)
	holder.add_child(lbl)
	scene_root.add_child(holder)

	var tw := holder.create_tween()
	tw.set_parallel(true)
	tw.tween_property(holder, "global_position:y", holder.global_position.y - 44.0, 0.55).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "modulate:a", 0.0, 0.55)
	tw.chain().tween_callback(holder.queue_free)
