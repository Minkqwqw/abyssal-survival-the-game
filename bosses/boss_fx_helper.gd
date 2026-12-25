class_name BossFxHelper
extends RefCounted

# ============================================================
# SHARED BOSS ANIMATION, VFX & TEXTURE HELPER
# ============================================================
# Helper ringan bersama untuk seluruh Boss (Level 1 - Level 5):
# - Afterimage trail (Sprite2D snapshot, nol beban _draw per-frame)
# - Squash & stretch tween yang aman terhadap scale dasar
# - Impact shockwave ring, slash arc, jaw chomp, lightning pillar
# - Cached procedural ImageTexture untuk proyektil energi boss
# ============================================================

static var _orb_tex_cache: Dictionary = {}
static var _fin_tex_cache: Dictionary = {}


class ImpactRingVFX extends Node2D:
	var max_radius: float = 140.0
	var ring_color: Color = Color(1.0, 0.45, 0.3, 1.0)
	var thickness: float = 7.0
	var duration: float = 0.28
	var _elapsed: float = 0.0

	func _ready() -> void:
		z_index = 12

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_elapsed / maxf(0.01, duration), 0.0, 1.0)
		var ease_t := 1.0 - pow(1.0 - t, 2.2)
		var r := lerpf(16.0, max_radius, ease_t)
		var alpha := 1.0 - t
		draw_circle(Vector2.ZERO, r, Color(ring_color.r, ring_color.g, ring_color.b, 0.16 * alpha))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(ring_color.r, ring_color.g, ring_color.b, 0.92 * alpha), maxf(1.5, thickness * (1.0 - t * 0.5)), false)
		draw_arc(Vector2.ZERO, r * 0.72, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.55 * alpha), 2.0, false)


class SlashArcVFX extends Node2D:
	var slash_dir: Vector2 = Vector2.RIGHT
	var reach: float = 140.0
	var prim_color: Color = Color(1.0, 0.35, 0.25, 1.0)
	var core_color: Color = Color(1.0, 0.95, 0.75, 1.0)
	var arc_span: float = 0.90
	var duration: float = 0.22
	var _elapsed: float = 0.0

	func _ready() -> void:
		z_index = 14

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_elapsed / maxf(0.01, duration), 0.0, 1.0)
		var alpha := 1.0 - t
		var base_ang := slash_dir.angle()
		var r := lerpf(reach * 0.65, reach * 1.08, t)
		draw_arc(Vector2.ZERO, r, base_ang - arc_span, base_ang + arc_span, 20, Color(prim_color.r, prim_color.g, prim_color.b, 0.62 * alpha), 16.0 * alpha, false)
		draw_arc(Vector2.ZERO, r, base_ang - arc_span * 0.85, base_ang + arc_span * 0.85, 20, Color(core_color.r, core_color.g, core_color.b, 0.95 * alpha), 6.0 * alpha, false)


class JawChompVFX extends Node2D:
	var chomp_dir: Vector2 = Vector2.RIGHT
	var radius: float = 68.0
	var prim_color: Color = Color(1.0, 0.35, 0.28, 1.0)
	var duration: float = 0.24
	var _elapsed: float = 0.0

	func _ready() -> void:
		z_index = 15

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_elapsed / maxf(0.01, duration), 0.0, 1.0)
		var alpha := 1.0 - t
		var snap := clampf(t * 2.4, 0.0, 1.0)
		var gap := lerpf(radius * 0.72, 6.0, snap)
		var fwd := chomp_dir.normalized()
		var perp := Vector2(-fwd.y, fwd.x)
		var fang_col := Color(1.0, 0.96, 0.92, 0.95 * alpha)
		var glow_col := Color(prim_color.r, prim_color.g, prim_color.b, 0.82 * alpha)

		draw_circle(Vector2.ZERO, radius * (0.45 + 0.55 * snap), Color(prim_color.r, prim_color.g, prim_color.b, 0.24 * alpha))
		# Rahang atas & bawah (3 taring per sisi)
		for side: float in [-1.0, 1.0]:
			var jaw_base: Vector2 = perp * (gap * side)
			draw_line(jaw_base - fwd * (radius * 0.55), jaw_base + fwd * (radius * 0.55), glow_col, 6.0 * alpha)
			for f_idx: float in [-0.36, 0.0, 0.36]:
				var tooth_root: Vector2 = jaw_base + fwd * (radius * f_idx)
				var tooth_tip: Vector2 = tooth_root - perp * (radius * 0.34 * side)
				var tooth_l: Vector2 = tooth_root - fwd * 7.0
				var tooth_r: Vector2 = tooth_root + fwd * 7.0
				draw_colored_polygon(PackedVector2Array([tooth_l, tooth_r, tooth_tip]), fang_col)


class LightningPillarVFX extends Node2D:
	var pillar_color: Color = Color(0.35, 0.92, 1.0, 1.0)
	var width: float = 34.0
	var height: float = 420.0
	var duration: float = 0.28
	var _elapsed: float = 0.0
	var _zig_pts: PackedVector2Array = PackedVector2Array()

	func _ready() -> void:
		z_index = 18
		var segs := 8
		_zig_pts.resize(segs + 1)
		for i in range(segs + 1):
			var frac := float(i) / float(segs)
			var y := lerpf(-height, 0.0, frac)
			var x := 0.0 if (i == 0 or i == segs) else randf_range(-width * 0.65, width * 0.65)
			_zig_pts[i] = Vector2(x, y)

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_elapsed / maxf(0.01, duration), 0.0, 1.0)
		var alpha := 1.0 - t
		draw_circle(Vector2.ZERO, width * (0.9 + 0.8 * t), Color(pillar_color.r, pillar_color.g, pillar_color.b, 0.28 * alpha))
		draw_polyline(_zig_pts, Color(pillar_color.r, pillar_color.g, pillar_color.b, 0.85 * alpha), width * 0.55 * alpha)
		draw_polyline(_zig_pts, Color(1.0, 1.0, 1.0, 0.95 * alpha), width * 0.22 * alpha)
		draw_arc(Vector2.ZERO, width * (0.7 + 1.2 * t), 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.8 * alpha), 3.0 * alpha, false)


static func spawn_afterimage(anim: AnimatedSprite2D, tint: Color = Color(1.0, 0.5, 0.4, 0.55), lifetime: float = 0.22) -> void:
	if anim == null or not is_instance_valid(anim) or not anim.is_inside_tree():
		return
	var frames := anim.sprite_frames
	if frames == null or not frames.has_animation(anim.animation):
		return
	var tex := frames.get_frame_texture(anim.animation, anim.frame)
	if tex == null:
		return
	var scene_root := anim.get_tree().current_scene
	if scene_root == null:
		return

	var ghost := Sprite2D.new()
	ghost.texture = tex
	ghost.global_position = anim.global_position
	ghost.global_rotation = anim.global_rotation
	ghost.global_scale = anim.global_scale
	ghost.flip_h = anim.flip_h
	ghost.flip_v = anim.flip_v
	ghost.offset = anim.offset
	ghost.centered = anim.centered
	ghost.z_index = anim.z_index - 1
	ghost.modulate = tint
	scene_root.add_child(ghost)

	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, lifetime).set_ease(Tween.EASE_OUT)
	tw.tween_callback(ghost.queue_free)


static func squash_stretch(
	target: Node2D,
	base_scale: Vector2,
	stretch_mult: Vector2,
	in_time: float = 0.07,
	out_time: float = 0.16
) -> void:
	if target == null or not is_instance_valid(target) or not target.is_inside_tree():
		return
	var tw := target.create_tween()
	tw.tween_property(target, "scale", Vector2(base_scale.x * stretch_mult.x, base_scale.y * stretch_mult.y), in_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(target, "scale", base_scale, out_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func spawn_impact_ring(
	parent: Node,
	pos: Vector2,
	max_radius: float,
	ring_color: Color,
	thickness: float = 7.0,
	duration: float = 0.28
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var vfx := ImpactRingVFX.new()
	vfx.global_position = pos
	vfx.max_radius = max_radius
	vfx.ring_color = ring_color
	vfx.thickness = thickness
	vfx.duration = duration
	parent.add_child(vfx)


static func spawn_slash_arc(
	parent: Node,
	pos: Vector2,
	dir: Vector2,
	reach: float,
	prim_color: Color,
	core_color: Color = Color(1.0, 0.96, 0.82, 1.0),
	arc_span: float = 0.90,
	duration: float = 0.22
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var vfx := SlashArcVFX.new()
	vfx.global_position = pos
	vfx.slash_dir = dir
	vfx.reach = reach
	vfx.prim_color = prim_color
	vfx.core_color = core_color
	vfx.arc_span = arc_span
	vfx.duration = duration
	parent.add_child(vfx)


static func spawn_jaw_chomp(
	parent: Node,
	pos: Vector2,
	dir: Vector2,
	radius: float = 68.0,
	prim_color: Color = Color(1.0, 0.32, 0.25, 1.0)
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var vfx := JawChompVFX.new()
	vfx.global_position = pos
	vfx.chomp_dir = dir
	vfx.radius = radius
	vfx.prim_color = prim_color
	parent.add_child(vfx)


static func spawn_lightning_pillar(
	parent: Node,
	pos: Vector2,
	pillar_color: Color = Color(0.35, 0.92, 1.0, 1.0),
	width: float = 34.0,
	duration: float = 0.28
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var vfx := LightningPillarVFX.new()
	vfx.global_position = pos
	vfx.pillar_color = pillar_color
	vfx.width = width
	vfx.duration = duration
	parent.add_child(vfx)


static func spawn_callout(boss: Node2D, text: String, color: Color = Color(1.0, 0.85, 0.35, 1.0)) -> void:
	if boss == null or not is_instance_valid(boss) or not boss.is_inside_tree():
		return
	var scene_root := boss.get_tree().current_scene
	if scene_root == null:
		return

	var holder := Node2D.new()
	holder.z_index = 42
	holder.global_position = boss.global_position + Vector2(0.0, -96.0)

	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(-170.0, -18.0)
	lbl.size = Vector2(340.0, 36.0)
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.03, 0.08, 1.0))
	lbl.add_theme_constant_override("outline_size", 5)
	holder.add_child(lbl)
	scene_root.add_child(holder)

	var tw := holder.create_tween()
	tw.set_parallel(true)
	tw.tween_property(holder, "global_position:y", holder.global_position.y - 48.0, 1.05).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "modulate:a", 0.0, 0.45).set_delay(0.60)
	tw.chain().tween_callback(holder.queue_free)


static func tune_animation_speeds(anim: AnimatedSprite2D, speeds: Dictionary) -> void:
	if anim == null or anim.sprite_frames == null:
		return
	var frames := anim.sprite_frames
	for anim_name in speeds.keys():
		var sname: StringName = StringName(anim_name)
		if frames.has_animation(sname):
			frames.set_animation_speed(sname, float(speeds[anim_name]))


static func get_glow_orb_texture(prim_col: Color, core_col: Color, sz: int = 36) -> Texture2D:
	var key: String = "%s_%s_%d" % [prim_col.to_html(false), core_col.to_html(false), sz]
	if _orb_tex_cache.has(key):
		return _orb_tex_cache[key] as Texture2D

	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center := Vector2(sz * 0.5, sz * 0.5)
	var max_r := sz * 0.46
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(center) / max_r
			if d > 1.0:
				continue
			var col: Color
			if d <= 0.36:
				var k := clampf(1.0 - (d / 0.36), 0.0, 1.0)
				col = core_col.lerp(Color.WHITE, k * 0.48)
				col.a = 1.0
			elif d <= 0.72:
				var rim := 1.0 if d > 0.64 else 0.0
				col = prim_col.lerp(Color(1.0, 0.94, 0.98, 1.0), rim * 0.45)
				col.a = 0.96
			else:
				var falloff := clampf(1.0 - ((d - 0.72) / 0.28), 0.0, 1.0)
				col = Color(prim_col.r, prim_col.g, prim_col.b, falloff * 0.44)
			img.set_pixel(x, y, col)

	var tex := ImageTexture.create_from_image(img)
	_orb_tex_cache[key] = tex
	return tex


static func get_fin_wave_texture(prim_col: Color, core_col: Color, sz: int = 44) -> Texture2D:
	var key: String = "%s_%s_%d" % [prim_col.to_html(false), core_col.to_html(false), sz]
	if _fin_tex_cache.has(key):
		return _fin_tex_cache[key] as Texture2D

	# Bentuk gelombang sabit / sirip menghadap ke kanan (+X)
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := sz * 0.5
	for y in range(sz):
		for x in range(sz):
			var nx := (float(x) + 0.5 - half) / half
			var ny := (float(y) + 0.5 - half) / half
			var r_outer := Vector2(nx + 0.12, ny).length()
			var r_inner := Vector2(nx + 0.52, ny).length()
			if r_outer <= 0.88 and r_inner >= 0.62 and nx > -0.35:
				var edge := clampf((0.88 - r_outer) * 4.0, 0.0, 1.0)
				var inner := clampf((r_inner - 0.62) * 4.0, 0.0, 1.0)
				var intensity := minf(edge, inner)
				var col := prim_col.lerp(core_col, clampf((nx + 0.35) * 0.9, 0.0, 1.0))
				col.a = clampf(intensity * 1.15, 0.0, 0.98)
				img.set_pixel(x, y, col)

	var tex := ImageTexture.create_from_image(img)
	_fin_tex_cache[key] = tex
	return tex
