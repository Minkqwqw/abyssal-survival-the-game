
extends Node2D

@export var bullet_scene: PackedScene
@export var fire_rate: float = 0.5
@export var spread_degrees: float = 0.1

@onready var muzzle: Marker2D = $Muzzle
@onready var shoot_sound: AudioStreamPlayer2D = $ShootSound

var can_shoot: bool = true


func shoot() -> void:
	if not can_shoot or bullet_scene == null:
		return

	can_shoot = false

	# Membuat peluru.
	var bullet = bullet_scene.instantiate()

	get_tree().current_scene.add_child(bullet)

	bullet.global_position = muzzle.global_position

	bullet.global_rotation = (
		muzzle.global_rotation
		+ deg_to_rad(randf_range(-spread_degrees, spread_degrees))
	)

	# Memainkan sound efek tembakan.
	if shoot_sound and shoot_sound.stream:
		shoot_sound.play()

	# Cooldown menembak (dipengaruhi Rapid Trigger Mod & Turbo Fin Stim).
	var effective_rate := fire_rate
	if is_instance_valid(GameState) and GameState.has_method("get_fire_rate_multiplier"):
		effective_rate *= GameState.get_fire_rate_multiplier()
	var owner_player := get_parent().get_parent() if get_parent() else null
	if owner_player and owner_player.has_method("get_fire_rate_stim_multiplier"):
		effective_rate *= owner_player.get_fire_rate_stim_multiplier()

	await get_tree().create_timer(maxf(0.08, effective_rate)).timeout

	can_shoot = true
