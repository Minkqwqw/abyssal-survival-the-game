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
	var height: float = 520.0
	var duration: float = 0.36
	var _elapsed: float = 0.0
	var _reseed_timer: float = 0.0
	var _zig_pts: PackedVector2Array = PackedVector2Array()
	var _branches: Array[PackedVector2Array] = []
	var _sparks: Array[Dictionary] = []

	func _ready() -> void:
		z_index = 18
		_rebuild_bolt()
		for i in range(10):
			var ang := (TAU * float(i) / 10.0) + randf_range(-0.24, 0.24)
			_sparks.append({
				"dir": Vector2(cos(ang), sin(ang)),
				"spd": randf_range(120.0, 240.0),
				"len": randf_range(10.0, 22.0),
			})
		queue_redraw()

	func _rebuild_bolt() -> void:
		var segs := 10
		_zig_pts.resize(segs + 1)
		_branches.clear()
		for i in range(segs + 1):
			var frac := float(i) / float(segs)
			var y := lerpf(-height, 0.0, frac)
			var jitter := width * (0.78 if i > 0 and i < segs else 0.0)
			var x := 0.0 if (i == 0 or i == segs) else randf_range(-jitter, jitter)
			_zig_pts[i] = Vector2(x, y)

		# 3 cabang petir bercabang keluar dari batang utama
		for b_idx in [3, 5, 7]:
			var start_pt: Vector2 = _zig_pts[b_idx]
			var side := -1.0 if randf() < 0.5 else 1.0
			var b_pts := PackedVector2Array()
			b_pts.append(start_pt)
			var cur := start_pt
			for s in range(3):
				cur += Vector2(side * randf_range(14.0, 28.0), randf_range(26.0, 52.0))
				b_pts.append(cur)
			_branches.append(b_pts)

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= duration:
			queue_free()
			return
		_reseed_timer += delta
		if _reseed_timer >= 0.075:
			_reseed_timer = 0.0
			_rebuild_bolt()
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_elapsed / maxf(0.01, duration), 0.0, 1.0)
		var alpha := pow(1.0 - t, 0.85)
		var flash := clampf(1.0 - t * 3.2, 0.0, 1.0)

		# 1. Pilar cahaya plasma atmosferik dari atas ke titik hantaman
		var col_w := width * (1.55 - 0.55 * t)
		draw_rect(Rect2(-col_w * 0.65, -height, col_w * 1.3, height), Color(pillar_color.r, pillar_color.g, pillar_color.b, 0.16 * alpha))
		draw_rect(Rect2(-col_w * 0.25, -height, col_w * 0.5, height), Color(1.0, 1.0, 1.0, 0.22 * flash))

		# 2. Shockwave lantai perspektif + kilatan hantaman
		var ground_r := width * (0.95 + 2.05 * (1.0 - pow(1.0 - t, 2.2)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.56))
		draw_circle(Vector2.ZERO, ground_r * 0.72, Color(pillar_color.r, pillar_color.g, pillar_color.b, 0.26 * alpha))
		draw_arc(Vector2.ZERO, ground_r, 0.0, TAU, 28, Color(pillar_color.r, pillar_color.g, pillar_color.b, 0.92 * alpha), maxf(2.0, 7.5 * (1.0 - t * 0.6)), true)
		draw_arc(Vector2.ZERO, ground_r * 0.66, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.85 * alpha), maxf(1.5, 3.5 * alpha), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Kilatan inti putih pada titik petir menyambar
		draw_circle(Vector2.ZERO, width * (0.92 * flash + 0.35 * alpha), Color(1.0, 1.0, 1.0, 0.95 * alpha))

		# 3. Cabang petir samping
		for branch in _branches:
			draw_polyline(branch, Color(pillar_color.r, pillar_color.g, pillar_color.b, 0.72 * alpha), maxf(1.5, width * 0.20 * alpha), true)
			draw_polyline(branch, Color(1.0, 1.0, 1.0, 0.88 * alpha), maxf(1.0, width * 0.08 * alpha), true)

		# 4. Batang petir utama (outer glow + plasma + inti putih menyala)
		draw_polyline(_zig_pts, Color(pillar_color.r, pillar_color.g, pillar_color.b, 0.42 * alpha), maxf(4.0, width * 0.78 * alpha), true)
		draw_polyline(_zig_pts, Color(pillar_color.r, pillar_color.g, pillar_color.b, 0.92 * alpha), maxf(2.5, width * 0.40 * alpha), true)
		draw_polyline(_zig_pts, Color(1.0, 1.0, 1.0, 0.98 * alpha), maxf(1.5, width * 0.16 * alpha), true)

		# 5. Percikan listrik melesat keluar dari titik hantaman
		for sp in _sparks:
			var d: Vector2 = sp["dir"]
			var dist := float(sp["spd"]) * t * 0.34
			var p0 := d * dist
			var p1 := d * (dist + float(sp["len"]) * (1.0 - t * 0.4))
			p0.y *= 0.62
			p1.y *= 0.62
			draw_line(p0, p1, Color(pillar_color.r, pillar_color.g, pillar_color.b, 0.85 * alpha), 3.0 * alpha, true)
			draw_line(p0, p1, Color(1.0, 1.0, 1.0, 0.95 * alpha), 1.3 * alpha, true)


class ElectricBurstNovaVFX extends Node2D:
	var max_radius: float = 240.0
	var prim_color: Color = Color(1.0, 0.24, 0.28, 1.0)
	var core_color: Color = Color(1.0, 0.92, 0.96, 1.0)
	var bolt_count: int = 14
	var duration: float = 0.44
	var _elapsed: float = 0.0
	var _reseed_timer: float = 0.0
	var _bolts: Array[PackedVector2Array] = []
	var _forks: Array[PackedVector2Array] = []
	var _sparks: Array[Dictionary] = []

	func _ready() -> void:
		z_index = 17
		_rebuild_bolts()
		for i in range(16):
			var ang := (TAU * float(i) / 16.0) + randf_range(-0.18, 0.18)
			_sparks.append({
				"dir": Vector2(cos(ang), sin(ang)),
				"spd": randf_range(0.85, 1.25),
				"len": randf_range(16.0, 30.0),
			})
		queue_redraw()

	func _rebuild_bolts() -> void:
		_bolts.clear()
		_forks.clear()
		for i in range(bolt_count):
			var base_ang := (TAU * float(i) / float(bolt_count)) + randf_range(-0.12, 0.12)
			var dir := Vector2(cos(base_ang), sin(base_ang))
			var perp := Vector2(-dir.y, dir.x)
			var segs := 6
			var pts := PackedVector2Array()
			var bolt_reach := max_radius * randf_range(0.84, 1.06)
			for s in range(segs + 1):
				var frac := float(s) / float(segs)
				var jitter := 0.0 if (s == 0 or s == segs) else randf_range(-20.0, 20.0) * sin(frac * PI)
				pts.append(dir * (bolt_reach * frac) + perp * jitter)
			_bolts.append(pts)
			if i % 2 == 0:
				var root_pt: Vector2 = pts[3]
				var fork_dir := dir.rotated(randf_range(-0.55, 0.55))
				var fork_pts := PackedVector2Array([
					root_pt,
					root_pt + fork_dir * (max_radius * 0.16) + perp * randf_range(-10.0, 10.0),
					root_pt + fork_dir * (max_radius * 0.30),
				])
				_forks.append(fork_pts)

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= duration:
			queue_free()
			return
		_reseed_timer += delta
		if _reseed_timer >= 0.07:
			_reseed_timer = 0.0
			_rebuild_bolts()
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_elapsed / maxf(0.01, duration), 0.0, 1.0)
		var ease_t := 1.0 - pow(1.0 - t, 2.6)
		var alpha := pow(1.0 - t, 0.9)
		var flash := clampf(1.0 - t * 3.4, 0.0, 1.0)
		var cur_r := lerpf(24.0, max_radius, ease_t)

		# 1. Gelombang plasma & flash pusat
		draw_circle(Vector2.ZERO, cur_r, Color(prim_color.r, prim_color.g, prim_color.b, 0.24 * alpha))
		draw_circle(Vector2.ZERO, cur_r * 0.52, Color(core_color.r, core_color.g, core_color.b, 0.45 * flash))

		# 2. Cincin kejut ganda (luar tebal + dalam tajam)
		draw_arc(Vector2.ZERO, cur_r, 0.0, TAU, 40, Color(prim_color.r, prim_color.g, prim_color.b, 0.95 * alpha), maxf(2.5, 14.0 * (1.0 - t * 0.65)), true)
		draw_arc(Vector2.ZERO, cur_r * 0.86, 0.0, TAU, 36, Color(core_color.r, core_color.g, core_color.b, 0.92 * alpha), maxf(1.5, 5.0 * alpha), true)
		draw_arc(Vector2.ZERO, cur_r * 0.58, 0.0, TAU, 28, Color(prim_color.r, prim_color.g, prim_color.b, 0.55 * alpha), maxf(1.2, 3.0 * alpha), true)

		# 3. 14 sambaran petir radial + cabang
		var bolt_scale := clampf(ease_t * 1.15, 0.2, 1.0)
		for fork in _forks:
			var scaled_fork := PackedVector2Array()
			for pt in fork:
				scaled_fork.append(pt * bolt_scale)
			draw_polyline(scaled_fork, Color(prim_color.r, prim_color.g, prim_color.b, 0.72 * alpha), 4.0 * alpha, true)
			draw_polyline(scaled_fork, Color(core_color.r, core_color.g, core_color.b, 0.90 * alpha), 1.6 * alpha, true)

		for bolt in _bolts:
			var scaled := PackedVector2Array()
			for pt in bolt:
				scaled.append(pt * bolt_scale)
			draw_polyline(scaled, Color(prim_color.r, prim_color.g, prim_color.b, 0.45 * alpha), 9.5 * alpha, true)
			draw_polyline(scaled, Color(prim_color.r, prim_color.g, prim_color.b, 0.94 * alpha), 4.6 * alpha, true)
			draw_polyline(scaled, Color(core_color.r, core_color.g, core_color.b, 0.98 * alpha), 2.0 * alpha, true)

		# 4. Percikan energi melesat keluar
		for sp in _sparks:
			var d: Vector2 = sp["dir"]
			var dist := cur_r * (0.65 + 0.45 * t) * float(sp["spd"])
			var p0 := d * dist
			var p1 := d * (dist + float(sp["len"]) * (1.0 - t * 0.5))
			draw_line(p0, p1, Color(prim_color.r, prim_color.g, prim_color.b, 0.85 * alpha), 3.4 * alpha, true)
			draw_line(p0, p1, Color(1.0, 1.0, 1.0, 0.96 * alpha), 1.4 * alpha, true)


class ElectricArcChainVFX extends Node2D:
	var start_pos: Vector2 = Vector2.ZERO
	var end_pos: Vector2 = Vector2(100.0, 0.0)
	var arc_color: Color = Color(0.32, 0.92, 1.0, 1.0)
	var thickness: float = 4.5
	var duration: float = 0.24
	var _elapsed: float = 0.0
	var _reseed_timer: float = 0.0
	var _pts: PackedVector2Array = PackedVector2Array()
	var _sub_pts: PackedVector2Array = PackedVector2Array()

	func _ready() -> void:
		z_index = 16
		_rebuild()
		queue_redraw()

	func _rebuild() -> void:
		var delta_vec := end_pos - start_pos
		var dist := maxf(1.0, delta_vec.length())
		var dir := delta_vec / dist
		var perp := Vector2(-dir.y, dir.x)
		var segs := clampi(int(dist / 32.0), 4, 12)
		var jitter_max := clampf(dist * 0.09, 10.0, 26.0)
		_pts.resize(segs + 1)
		_sub_pts.resize(segs + 1)
		for i in range(segs + 1):
			var frac := float(i) / float(segs)
			var base := start_pos.lerp(end_pos, frac)
			var env := sin(frac * PI)
			_pts[i] = base + perp * (randf_range(-jitter_max, jitter_max) * env)
			_sub_pts[i] = base + perp * (randf_range(-jitter_max * 0.7, jitter_max * 0.7) * env)

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= duration:
			queue_free()
			return
		_reseed_timer += delta
		if _reseed_timer >= 0.06:
			_reseed_timer = 0.0
			_rebuild()
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_elapsed / maxf(0.01, duration), 0.0, 1.0)
		var alpha := 1.0 - t
		draw_polyline(_sub_pts, Color(arc_color.r, arc_color.g, arc_color.b, 0.50 * alpha), thickness * 0.85 * alpha, true)
		draw_polyline(_pts, Color(arc_color.r, arc_color.g, arc_color.b, 0.42 * alpha), thickness * 2.4 * alpha, true)
		draw_polyline(_pts, Color(arc_color.r, arc_color.g, arc_color.b, 0.96 * alpha), thickness * alpha, true)
		draw_polyline(_pts, Color(1.0, 1.0, 1.0, 0.98 * alpha), maxf(1.2, thickness * 0.42 * alpha), true)
		draw_circle(start_pos, thickness * 1.4 * alpha, Color(1.0, 1.0, 1.0, 0.85 * alpha))
		draw_circle(end_pos, thickness * 1.6 * alpha, Color(1.0, 1.0, 1.0, 0.90 * alpha))


class ElectricChargeAuraVFX extends Node2D:
	var aura_color: Color = Color(0.32, 0.92, 1.0, 1.0)
	var radius: float = 115.0
	var duration: float = 0.65
	var _elapsed: float = 0.0
	var _reseed_timer: float = 0.0
	var _tendrils: Array[PackedVector2Array] = []

	func _ready() -> void:
		z_index = 14
		_rebuild_tendrils()
		queue_redraw()

	func _rebuild_tendrils() -> void:
		_tendrils.clear()
		for i in range(6):
			var ang := (TAU * float(i) / 6.0) + randf_range(-0.35, 0.35)
			var dir := Vector2(cos(ang), sin(ang))
			var perp := Vector2(-dir.y, dir.x)
			var pts := PackedVector2Array([
				dir * (radius * randf_range(1.05, 1.35)),
				dir * (radius * 0.72) + perp * randf_range(-16.0, 16.0),
				dir * (radius * 0.40) + perp * randf_range(-12.0, 12.0),
				dir * (radius * 0.14),
			])
			_tendrils.append(pts)

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= duration:
			queue_free()
			return
		_reseed_timer += delta
		if _reseed_timer >= 0.065:
			_reseed_timer = 0.0
			_rebuild_tendrils()
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_elapsed / maxf(0.01, duration), 0.0, 1.0)
		var env := sin(t * PI)
		var spin := _elapsed * 5.2
		var contract_r := lerpf(radius * 1.25, radius * 0.55, t)

		draw_circle(Vector2.ZERO, contract_r * 0.85, Color(aura_color.r, aura_color.g, aura_color.b, 0.14 * env))
		# 3 busur berputar cepat yang menyusut ke pusat boss
		for i in range(3):
			var a0 := spin + (TAU * float(i) / 3.0)
			draw_arc(Vector2.ZERO, contract_r, a0, a0 + 1.15, 16, Color(aura_color.r, aura_color.g, aura_color.b, 0.88 * env), 4.5, true)
			draw_arc(Vector2.ZERO, contract_r * 0.72, -a0, -a0 + 0.95, 14, Color(1.0, 1.0, 1.0, 0.82 * env), 2.4, true)

		# Sulur petir yang ditarik masuk ke tubuh boss
		for tendril in _tendrils:
			draw_polyline(tendril, Color(aura_color.r, aura_color.g, aura_color.b, 0.76 * env), 3.4, true)
			draw_polyline(tendril, Color(1.0, 1.0, 1.0, 0.92 * env), 1.4, true)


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
	duration: float = 0.36
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var vfx := LightningPillarVFX.new()
	vfx.global_position = pos
	vfx.pillar_color = pillar_color
	vfx.width = width
	vfx.duration = duration
	parent.add_child(vfx)


static func spawn_electric_burst_nova(
	parent: Node,
	pos: Vector2,
	max_radius: float = 240.0,
	prim_color: Color = Color(1.0, 0.24, 0.28, 1.0),
	core_color: Color = Color(1.0, 0.92, 0.96, 1.0),
	bolt_count: int = 14,
	duration: float = 0.44
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var vfx := ElectricBurstNovaVFX.new()
	vfx.global_position = pos
	vfx.max_radius = max_radius
	vfx.prim_color = prim_color
	vfx.core_color = core_color
	vfx.bolt_count = bolt_count
	vfx.duration = duration
	parent.add_child(vfx)


static func spawn_electric_arc_chain(
	parent: Node,
	from_pos: Vector2,
	to_pos: Vector2,
	arc_color: Color = Color(0.32, 0.92, 1.0, 1.0),
	thickness: float = 4.5,
	duration: float = 0.24
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var vfx := ElectricArcChainVFX.new()
	vfx.global_position = from_pos
	vfx.start_pos = Vector2.ZERO
	vfx.end_pos = to_pos - from_pos
	vfx.arc_color = arc_color
	vfx.thickness = thickness
	vfx.duration = duration
	parent.add_child(vfx)


static func spawn_electric_charge_aura(
	target: Node2D,
	aura_color: Color = Color(0.32, 0.92, 1.0, 1.0),
	radius: float = 115.0,
	duration: float = 0.65
) -> void:
	if target == null or not is_instance_valid(target):
		return
	var vfx := ElectricChargeAuraVFX.new()
	vfx.aura_color = aura_color
	vfx.radius = radius
	vfx.duration = duration
	target.add_child(vfx)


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


class BossLivingMotion extends Node2D:
	var owner_boss: CharacterBody2D = null
	var anim: AnimatedSprite2D = null
	var motion_style: String = "kraken_glide"
	var shadow_offset: Vector2 = Vector2(0.0, 88.0)
	var shadow_radius: float = 110.0
	var shadow_ratio_y: float = 0.30
	var aura_color: Color = Color(0.45, 0.85, 1.0, 1.0)
	var aura_radius: float = 115.0
	var _time: float = 0.0
	var _motes: Array[Dictionary] = []

	func _ready() -> void:
		z_index = -1
		_time = randf_range(0.0, TAU)
		for i in range(10):
			_motes.append({
				"ang": (TAU * float(i) / 10.0) + randf_range(-0.25, 0.25),
				"t": float(i) / 10.0,
				"spd": randf_range(0.35, 0.65),
				"r": randf_range(3.5, 6.8),
			})

	func _is_boss_dying() -> bool:
		if owner_boss == null or not is_instance_valid(owner_boss):
			return true
		if "_is_dying" in owner_boss and bool(owner_boss.get("_is_dying")):
			return true
		return false

	func _is_boss_enraged() -> bool:
		if owner_boss == null or not is_instance_valid(owner_boss):
			return false
		if "current_phase" in owner_boss and int(owner_boss.get("current_phase")) >= 2:
			return true
		if "phase" in owner_boss and int(owner_boss.get("phase")) >= 2:
			return true
		if "is_enraged" in owner_boss and bool(owner_boss.get("is_enraged")):
			return true
		return false

	func _process(delta: float) -> void:
		if owner_boss == null or not is_instance_valid(owner_boss):
			queue_free()
			return

		if _is_boss_dying():
			if anim and is_instance_valid(anim):
				anim.offset = anim.offset.lerp(Vector2.ZERO, clampf(delta * 14.0, 0.0, 1.0))
				anim.rotation = lerpf(anim.rotation, 0.0, clampf(delta * 14.0, 0.0, 1.0))
			queue_redraw()
			return

		var enraged := _is_boss_enraged()
		var tempo := 1.22 if enraged else 1.0
		_time += delta * tempo

		for m in _motes:
			m["t"] = fmod(float(m["t"]) + delta * float(m["spd"]) * tempo, 1.0)

		if anim and is_instance_valid(anim):
			var vel := owner_boss.velocity
			var spd := vel.length()
			var moving := spd > 20.0
			var target_off := Vector2.ZERO
			var target_rot := 0.0

			match motion_style:
				"crab_march":
					if moving:
						# Kepiting raksasa berjalan datar menapak lantai: tidak melompat naik-turun, hanya sedikit ayunan bobot kiri-kanan
						var s := sin(_time * 4.2)
						target_off.x = s * 3.0
						target_off.y = 0.0
						target_rot = s * 0.018
					else:
						target_off = Vector2.ZERO
						target_rot = 0.0
				"jelly_float":
					var f := sin(_time * (2.6 if moving else 1.8))
					target_off.y = f * (8.5 if moving else 5.5)
					target_rot = clampf(vel.x / 280.0, -0.18, 0.18)
				"angler_swim":
					var w := sin(_time * (5.5 if moving else 3.2))
					target_off.y = w * (12.0 if moving else 7.5)
					if moving:
						var pitch := clampf(vel.y / 280.0, -0.20, 0.20)
						target_rot = (pitch if anim.flip_h else -pitch) + cos(_time * 5.5) * 0.04
				"shark_prowl":
					if moving:
						var gallop := sin(_time * 10.8)
						var dash_boost := clampf(spd / 360.0, 0.5, 1.6)
						target_off.y = -absf(gallop) * 10.5 * minf(1.25, dash_boost)
						var pitch := clampf(vel.y / 380.0, -0.20, 0.20)
						target_rot = (pitch if anim.flip_h else -pitch) + cos(_time * 10.8) * 0.035
					else:
						target_off.y = sin(_time * 3.8) * 3.0
				_:
					# kraken_glide
					var k := sin(_time * (3.2 if moving else 2.2))
					target_off.y = k * (8.5 if moving else 5.5)
					target_rot = clampf(vel.x / 300.0, -0.12, 0.12) + sin(_time * 1.8) * 0.025

			anim.offset = anim.offset.lerp(target_off, clampf(delta * 9.5, 0.0, 1.0))
			anim.rotation = lerpf(anim.rotation, target_rot, clampf(delta * 8.0, 0.0, 1.0))

		queue_redraw()

	func _draw() -> void:
		if _is_boss_dying():
			return

		var enraged := _is_boss_enraged()
		var pulse := 0.5 + 0.5 * sin(_time * 4.2)
		var hover_lift := clampf(-(anim.offset.y if (anim and is_instance_valid(anim)) else 0.0) / 14.0, -0.5, 1.0)
		var sh_scale := 1.0 - hover_lift * 0.10

		# 1. Bayangan lantai kolosal yang ikut bernapas mengikuti loncatan/melayang boss
		draw_set_transform(shadow_offset, 0.0, Vector2(sh_scale, shadow_ratio_y * sh_scale))
		draw_circle(Vector2.ZERO, shadow_radius, Color(0.02, 0.03, 0.08, 0.42))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 2. Aura energi boss (lebih kuat & berdenyut pada Fase 2 / Rage)
		var aura_alpha := (0.28 + pulse * 0.16) if enraged else (0.11 + pulse * 0.07)
		var ring_r := aura_radius * (1.0 + pulse * (0.09 if enraged else 0.05))
		draw_set_transform(shadow_offset * 0.72, 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, ring_r * 0.85, Color(aura_color.r, aura_color.g, aura_color.b, aura_alpha * 0.45))
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 36, Color(aura_color.r, aura_color.g, aura_color.b, aura_alpha * 1.45), 4.5 if enraged else 2.5, true)
		if enraged:
			draw_arc(Vector2.ZERO, ring_r * 1.18, 0.0, TAU, 36, Color(1.0, 0.92, 0.78, aura_alpha * 0.95), 2.2, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 3. Partikel energi naik halus di sekitar boss
		var mote_alpha_base := 0.78 if enraged else 0.36
		for m in _motes:
			var t := float(m["t"])
			var ang := float(m["ang"]) + _time * (0.65 if enraged else 0.32)
			var dist := aura_radius * (0.65 + 0.35 * sin(t * PI))
			var mp := Vector2(cos(ang) * dist, shadow_offset.y * 0.65 - t * 145.0)
			var ma := sin(t * PI) * mote_alpha_base
			var mr := float(m["r"]) * (1.0 - t * 0.45)
			draw_circle(mp, mr, Color(aura_color.r, aura_color.g, aura_color.b, ma))
			draw_circle(mp, mr * 0.45, Color(1.0, 1.0, 1.0, ma * 0.85))


static func attach_living_motion(boss: CharacterBody2D, anim: AnimatedSprite2D, cfg: Dictionary = {}) -> Node2D:
	if boss == null or not is_instance_valid(boss) or anim == null:
		return null
	var existing := boss.get_node_or_null("BossLivingMotion")
	if existing != null:
		return existing as Node2D
	var m := BossLivingMotion.new()
	m.name = "BossLivingMotion"
	m.owner_boss = boss
	m.anim = anim
	m.motion_style = String(cfg.get("style", "kraken_glide"))
	m.shadow_offset = cfg.get("shadow_offset", Vector2(0.0, 88.0))
	m.shadow_radius = float(cfg.get("shadow_radius", 110.0))
	m.shadow_ratio_y = float(cfg.get("shadow_ratio_y", 0.30))
	m.aura_color = cfg.get("aura_color", Color(0.45, 0.85, 1.0, 1.0))
	m.aura_radius = float(cfg.get("aura_radius", 115.0))
	boss.add_child(m)
	return m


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
