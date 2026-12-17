extends Node2D

@export var bullet_scene: PackedScene
@export var fire_rate: float = 0.5
@export var spread_degrees: float = 0.1

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")
@onready var muzzle: Marker2D = $Muzzle
@onready var shoot_sound: AudioStreamPlayer2D = $ShootSound

var can_shoot: bool = true
var _active_stats: Dictionary = {}
var _base_scale: Vector2 = Vector2(0.5, 0.5)
var _base_pos: Vector2 = Vector2(24, 0)


func _ready() -> void:
	_base_scale = scale
	_base_pos = position
	if is_instance_valid(GameState) and GameState.has_signal("loadout_changed"):
		if not GameState.loadout_changed.is_connected(_refresh_weapon_visuals):
			GameState.loadout_changed.connect(_refresh_weapon_visuals)
	_refresh_weapon_visuals()


func _refresh_weapon_visuals() -> void:
	if is_instance_valid(GameState) and GameState.has_method("get_active_weapon_stats"):
		_active_stats = GameState.get_active_weapon_stats()
	else:
		_active_stats = WeaponCatalog.get_weapon_effective_stats("ink_carbine", 1)

	var cat := String(_active_stats.get("category", "pulse_rifle"))
	var tint: Color = _active_stats.get("weapon_color", Color.WHITE)
	if sprite:
		sprite.modulate = tint

	# Bedakan siluet/proporsi senjata per kategori modern-ocean
	match cat:
		"hydro_shotgun":
			scale = Vector2(_base_scale.x * 1.04, _base_scale.y * 1.18)
		"harpoon_railgun":
			scale = Vector2(_base_scale.x * 1.28, _base_scale.y * 0.88)
		"depth_launcher":
			scale = Vector2(_base_scale.x * 1.14, _base_scale.y * 1.28)
		_:
			scale = _base_scale


func shoot() -> void:
	if not can_shoot or bullet_scene == null:
		return

	if _active_stats.is_empty():
		_refresh_weapon_visuals()

	can_shoot = false

	var burst_count: int = maxi(1, int(_active_stats.get("burst_count", 1)))
	var burst_delay: float = float(_active_stats.get("burst_delay", 0.06))

	for b in range(burst_count):
		if not is_instance_valid(self) or not is_inside_tree():
			return
		_fire_volley()
		if b < burst_count - 1 and burst_delay > 0.0:
			await get_tree().create_timer(burst_delay).timeout

	if not is_instance_valid(self) or not is_inside_tree():
		return

	# Cooldown menembak (dipengaruhi senjata & Rapid Trigger Mod)
	var effective_rate: float = float(_active_stats.get("fire_rate", fire_rate))
	if is_instance_valid(GameState) and GameState.has_method("get_fire_rate_multiplier"):
		effective_rate *= GameState.get_fire_rate_multiplier()

	await get_tree().create_timer(maxf(0.07, effective_rate)).timeout
	if is_instance_valid(self):
		can_shoot = true


func _fire_volley() -> void:
	var pellets: int = maxi(1, int(_active_stats.get("pellets", 1)))
	var spread_deg: float = float(_active_stats.get("spread_deg", spread_degrees))
	var base_dmg: int = int(_active_stats.get("damage", 1))

	var bullet_cfg := {
		"damage": base_dmg,
		"speed": float(_active_stats.get("bullet_speed", 850.0)),
		"lifetime": float(_active_stats.get("lifetime", 2.0)),
		"pierce": int(_active_stats.get("pierce", 0)),
		"splash_radius": float(_active_stats.get("splash_radius", 0.0)),
		"color": _active_stats.get("bullet_color", Color.WHITE),
		"scale": float(_active_stats.get("bullet_scale", 0.5)),
	}

	var scene_root := get_tree().current_scene
	if scene_root == null:
		return

	for i in range(pellets):
		var bullet := bullet_scene.instantiate()
		if bullet.has_method("configure"):
			bullet.configure(bullet_cfg)

		var angle_offset_deg := 0.0
		if pellets > 1:
			var t := float(i) / float(pellets - 1) - 0.5
			angle_offset_deg = t * spread_deg + randf_range(-2.5, 2.5)
		else:
			angle_offset_deg = randf_range(-spread_deg, spread_deg)

		scene_root.add_child(bullet)
		bullet.global_position = muzzle.global_position
		bullet.global_rotation = muzzle.global_rotation + deg_to_rad(angle_offset_deg)

	# Recoil halus pada senjata
	position = _base_pos - Vector2(6.0, 0.0)
	var recoil_tween := create_tween()
	recoil_tween.tween_property(self, "position", _base_pos, 0.09)

	# Memainkan sound efek tembakan dengan pitch variasi per kategori
	if shoot_sound and shoot_sound.stream:
		var cat := String(_active_stats.get("category", "pulse_rifle"))
		match cat:
			"hydro_shotgun":
				shoot_sound.pitch_scale = randf_range(0.76, 0.86)
			"harpoon_railgun":
				shoot_sound.pitch_scale = randf_range(1.18, 1.32)
			"depth_launcher":
				shoot_sound.pitch_scale = randf_range(0.62, 0.72)
			_:
				shoot_sound.pitch_scale = randf_range(0.95, 1.08)
		shoot_sound.play()
