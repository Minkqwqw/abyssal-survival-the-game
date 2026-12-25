# Global SFX Manager (Pooled SFX + Automatic UI Button Click Audio)
extends Node

const POOL_SIZE: int = 16

const SFX_PATHS: Dictionary = {
	"smg": "res://assets/sfx/sfx_weapon_smg.wav",
	"shotgun": "res://assets/sfx/sfx_weapon_shotgun.wav",
	"sniper": "res://assets/sfx/sfx_weapon_sniper.wav",
	"bazooka": "res://assets/sfx/sfx_weapon_bazooka.wav",
	"laser": "res://assets/sfx/sfx_weapon_laser.wav",
	"laser_overheat": "res://assets/sfx/sfx_laser_overheat.wav",
	"explosion": "res://assets/sfx/sfx_explosion.wav",
	"reload": "res://assets/sfx/sfx_reload.wav",
	"weapon_swap": "res://assets/sfx/sfx_weapon_swap.wav",
	"empty_click": "res://assets/sfx/sfx_empty_click.wav",
	"enemy_hit": "res://assets/sfx/sfx_enemy_hit.wav",
	"enemy_death": "res://assets/sfx/sfx_enemy_death.wav",
	"boss_phase2": "res://assets/sfx/sfx_boss_phase2.wav",
	"boss_immune": "res://assets/sfx/sfx_boss_immune.wav",
	"boss_death": "res://assets/sfx/sfx_boss_death.wav",
	"stage_clear": "res://assets/sfx/sfx_stage_clear.wav",
	"supply_refill": "res://assets/sfx/sfx_supply_refill.wav",
	"ui_click": "res://assets/sfx/sfx_ui_click.wav",
	"ui_buy": "res://assets/sfx/sfx_ui_buy.wav",
}

var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _streams: Dictionary = {}
var _last_played_ms: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_sfx_bus()
	_preload_streams()
	_build_pool()

	var tree := get_tree()
	if tree:
		tree.node_added.connect(_on_node_added)
		call_deferred("_bind_existing_buttons")


func _ensure_sfx_bus() -> void:
	if AudioServer.get_bus_index("SFX") == -1:
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "SFX")
		AudioServer.set_bus_send(idx, "Master")


func _preload_streams() -> void:
	for key in SFX_PATHS.keys():
		var path: String = String(SFX_PATHS[key])
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream:
				_streams[key] = stream


func _build_pool() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		p.bus = &"SFX"
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_players.append(p)


func play(
	key: String,
	volume_db: float = -10.0,
	pitch_min: float = 0.96,
	pitch_max: float = 1.04,
	min_interval_ms: int = 0
) -> void:
	if not _streams.has(key) or _players.is_empty():
		return

	if min_interval_ms > 0:
		var now := Time.get_ticks_msec()
		var last := int(_last_played_ms.get(key, -999999))
		if now - last < min_interval_ms:
			return
		_last_played_ms[key] = now

	var player := _acquire_player()
	player.stream = _streams[key] as AudioStream
	player.volume_db = volume_db
	player.pitch_scale = randf_range(pitch_min, pitch_max) if pitch_max > pitch_min else pitch_min
	player.play()


func _acquire_player() -> AudioStreamPlayer:
	for p in _players:
		if not p.playing:
			return p
	var p := _players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % _players.size()
	p.stop()
	return p


func _bind_existing_buttons() -> void:
	var root := get_tree().root if get_tree() else null
	if root:
		_scan_and_bind(root)


func _scan_and_bind(node: Node) -> void:
	if node is BaseButton:
		_bind_button(node as BaseButton)
	for child in node.get_children():
		_scan_and_bind(child)


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		_bind_button(node as BaseButton)


func _bind_button(btn: BaseButton) -> void:
	if btn == null or btn.has_meta("_sfx_click_bound"):
		return
	btn.set_meta("_sfx_click_bound", true)
	btn.pressed.connect(_on_any_button_pressed)


func _on_any_button_pressed() -> void:
	play("ui_click", -14.0, 0.96, 1.05, 45)
