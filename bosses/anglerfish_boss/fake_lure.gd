class_name FakeLure
extends Node2D

# ============================================================
# DECOY LIGHT (AREA CAHAYA PENGECOH - THE LIGHT DECEIVER)
# ============================================================
# Area cahaya pengecoh yang menyerupai aura lentera boss di kegelapan abisal.
# - Tidak menggunakan sprite ikan/lentera agar tidak ketahuan sebagai umpan.
# - Berbentuk area cahaya besar (PointLight2D) yang identik dengan lentera boss.
# - Bergerak aktif mendekati pemain dengan kecepatan yang sama dengan boss.
# - Menghilang secara halus saat mendekati pemain atau setelah durasi tertentu.
# ============================================================

@export var move_speed: float = 115.0
@export var lifetime: float = 7.5
@export var vanish_distance_to_player: float = 90.0

@onready var light: PointLight2D = get_node_or_null("PointLight2D")

var player: Node2D = null
var _time: float = 0.0
var _is_vanishing: bool = false
var _base_energy: float = 1.3


func _ready() -> void:
	z_index = 2
	player = get_tree().get_first_node_in_group("player")

	if light:
		_base_energy = light.energy
		light.energy = 0.0

	# Fade in cahaya halus saat pertama kali muncul di kegelapan
	var tween := create_tween()
	if light:
		tween.tween_property(light, "energy", _base_energy, 0.6).set_trans(Tween.TRANS_SINE)

	# Batas waktu maksimal decoy bertahan sebelum memudar
	get_tree().create_timer(lifetime).timeout.connect(_start_vanish)


func _process(delta: float) -> void:
	if _is_vanishing:
		return

	_time += delta

	# Denyut cahaya lentera halus (efek breathing natural seperti boss)
	if light and is_instance_valid(light):
		light.energy = _base_energy + sin(_time * 4.0) * 0.12


func _physics_process(delta: float) -> void:
	if _is_vanishing:
		return

	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		if player == null or not is_instance_valid(player):
			return

	var dist := global_position.distance_to(player.global_position)

	# Jika sudah mendekati player (posisi decoy terbongkar), menghilang secara halus
	if dist <= vanish_distance_to_player:
		_start_vanish()
		return

	# Bergerak aktif mendekati player dengan kecepatan yang sama persis seperti boss
	var dir := global_position.direction_to(player.global_position)
	global_position += dir * move_speed * delta


func _start_vanish() -> void:
	if _is_vanishing:
		return
	_is_vanishing = true

	var tween := create_tween()
	if light:
		tween.tween_property(light, "energy", 0.0, 0.55).set_trans(Tween.TRANS_SINE)
	else:
		tween.tween_property(self, "modulate:a", 0.0, 0.55)
	tween.tween_callback(queue_free)
