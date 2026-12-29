class_name DamageNumber
extends Node2D

# ============================================================
# FLOATING DAMAGE TEXT VFX
# ============================================================
# Dipanggil otomatis saat peluru atau laser mengenai musuh / boss.
# Style: "normal" (putih), "splash" (oranye AoE), "heavy" (emas besar), "crit" (kuning emas + !), "immune" (IMMUNE), "heal" (+HP), "shield" (SHIELD)
# ============================================================

static var _shared_unshaded_mat: CanvasItemMaterial = null

var _elapsed: float = 0.0
var _duration: float = 0.68
var _velocity: Vector2 = Vector2.ZERO
var _label: Label = null


static func spawn_damage(target: Node2D, amount: int, style: String = "normal") -> void:
	if target == null or not is_instance_valid(target) or amount <= 0:
		return
	var tree := target.get_tree()
	if tree == null or tree.current_scene == null:
		return
	var text := "%d!" % amount if style == "crit" else str(amount)
	_spawn_internal(tree.current_scene, target.global_position, text, style)


static func spawn_heal(target: Node2D, amount: int) -> void:
	if target == null or not is_instance_valid(target) or amount <= 0:
		return
	var tree := target.get_tree()
	if tree == null or tree.current_scene == null:
		return
	_spawn_internal(tree.current_scene, target.global_position, "+%d HP" % amount, "heal")


static func spawn_shield_block(target: Node2D) -> void:
	if target == null or not is_instance_valid(target):
		return
	var tree := target.get_tree()
	if tree == null or tree.current_scene == null:
		return
	_spawn_internal(tree.current_scene, target.global_position, "SHIELD!", "shield")


static func spawn_immune(target: Node2D) -> void:
	if target == null or not is_instance_valid(target):
		return
	if "hide_immune_text" in target and bool(target.get("hide_immune_text")):
		return
	var tree := target.get_tree()
	if tree == null or tree.current_scene == null:
		return
	_spawn_internal(tree.current_scene, target.global_position, "IMMUNE", "immune")


static func _spawn_internal(parent_node: Node, world_pos: Vector2, text: String, style: String) -> void:
	var popup := DamageNumber.new()
	popup.z_index = 40
	popup.global_position = world_pos + Vector2(randf_range(-20.0, 20.0), randf_range(-34.0, -22.0))
	popup._velocity = Vector2(randf_range(-26.0, 26.0), -68.0)

	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size = Vector2(120, 36)
	lbl.position = Vector2(-60, -18)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var font_size := 20
	var font_color := Color(1.0, 1.0, 1.0, 1.0)
	var outline_color := Color(0.04, 0.06, 0.12, 0.96)
	var outline_size := 5

	match style:
		"splash":
			font_size = 20
			font_color = Color(1.0, 0.64, 0.24, 1.0)
			outline_color = Color(0.18, 0.05, 0.01, 0.96)
		"heavy":
			font_size = 25
			font_color = Color(1.0, 0.92, 0.34, 1.0)
			outline_color = Color(0.14, 0.08, 0.01, 0.98)
			outline_size = 6
			popup._duration = 0.78
			popup._velocity.y = -78.0
		"immune":
			font_size = 18
			font_color = Color(1.0, 0.90, 0.52, 1.0)
			outline_color = Color(0.10, 0.08, 0.02, 0.96)
			popup._duration = 0.72
		"acid":
			font_size = 17
			font_color = Color(0.50, 1.0, 0.36, 1.0)
			outline_color = Color(0.03, 0.14, 0.03, 0.96)
			outline_size = 4
			popup._duration = 0.62
			popup._velocity.y = -52.0
		"crit":
			font_size = 24
			font_color = Color(1.0, 0.92, 0.24, 1.0)
			outline_color = Color(0.22, 0.06, 0.01, 0.98)
			outline_size = 6
			popup._duration = 0.78
			popup._velocity.y = -82.0
		"heal":
			font_size = 19
			font_color = Color(0.45, 1.0, 0.68, 1.0)
			outline_color = Color(0.02, 0.14, 0.08, 0.96)
			outline_size = 5
			popup._duration = 0.80
			popup._velocity.y = -62.0
		"shield":
			font_size = 18
			font_color = Color(0.45, 0.96, 1.0, 1.0)
			outline_color = Color(0.02, 0.10, 0.18, 0.96)
			outline_size = 5
			popup._duration = 0.72
			popup._velocity.y = -64.0

	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", font_color)
	lbl.add_theme_color_override("font_outline_color", outline_color)
	lbl.add_theme_constant_override("outline_size", outline_size)

	popup.add_child(lbl)
	popup._label = lbl
	popup.scale = Vector2(0.55, 0.55)
	parent_node.add_child(popup)


func _ready() -> void:
	if _shared_unshaded_mat == null:
		_shared_unshaded_mat = CanvasItemMaterial.new()
		_shared_unshaded_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = _shared_unshaded_mat
	if _label != null:
		_label.material = _shared_unshaded_mat


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return

	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	# Gerak melayang naik lalu melambat halus
	position += _velocity * delta
	_velocity.y = lerpf(_velocity.y, -10.0, 4.5 * delta)
	_velocity.x = lerpf(_velocity.x, 0.0, 3.0 * delta)

	# Pop-in cepat lalu menetap di 1.0
	if t < 0.18:
		var pop := lerpf(0.55, 1.22, t / 0.18)
		scale = Vector2(pop, pop)
	elif t < 0.34:
		var settle := lerpf(1.22, 1.0, (t - 0.18) / 0.16)
		scale = Vector2(settle, settle)
	else:
		scale = Vector2.ONE

	# Fade-out di 38% akhir durasi
	if t > 0.62:
		modulate.a = clampf(1.0 - (t - 0.62) / 0.38, 0.0, 1.0)
