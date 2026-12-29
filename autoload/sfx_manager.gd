# Global SFX Manager (Pooled SFX + Automatic UI Button Click Audio)
extends Node

const POOL_SIZE: int = 24

const SFX_PATHS: Dictionary = {
	"smg": "res://assets/sfx/sfx_weapon_smg_v2.ogg",
	"shotgun": "res://assets/sfx/sfx_weapon_shotgun_v2.ogg",
	"sniper": "res://assets/sfx/sfx_weapon_sniper_v2.ogg",
	"bazooka": "res://assets/sfx/sfx_weapon_bazooka_v2.ogg",
	"laser": "res://assets/sfx/sfx_weapon_laser_v2.ogg",
	"laser_normal": "res://assets/sfx/sfx_weapon_laser_normal.ogg",
	"laser_charged": "res://assets/sfx/sfx_weapon_laser_v2.ogg",
	"laser_charge": "res://assets/sfx/sfx_laser_charge.ogg",
	"laser_overheat": "res://assets/sfx/sfx_laser_overheat.ogg",
	"explosion": "res://assets/sfx/sfx_explosion.ogg",
	"reload": "res://assets/sfx/sfx_reload.ogg",
	"reload_complete": "res://assets/sfx/sfx_reload_complete.ogg",
	"weapon_swap": "res://assets/sfx/sfx_weapon_swap.ogg",
	"empty_click": "res://assets/sfx/sfx_empty_click.ogg",
	"player_death": "res://assets/sfx/sfx_player_death.ogg",
	"low_hp_heartbeat": "res://assets/sfx/sfx_low_hp_heartbeat.ogg",
	"enemy_hit": "res://assets/sfx/sfx_enemy_hit.ogg",
	"enemy_death": "res://assets/sfx/sfx_enemy_death_v2.ogg",
	"enemy_claw_slash": "res://assets/sfx/sfx_enemy_claw_slash.ogg",
	"enemy_electric_zap": "res://assets/sfx/sfx_enemy_electric_zap_v2.ogg",
	"jellyfish_red_shock": "res://assets/sfx/sfx_jellyfish_red_shock.ogg",
	"enemy_lunge": "res://assets/sfx/sfx_enemy_lunge.ogg",
	"boss_spawn": "res://assets/sfx/sfx_boss_spawn.ogg",
	"boss_spawn_mini": "res://assets/sfx/sfx_boss_spawn_mini.ogg",
	"boss_spawn_predator": "res://assets/sfx/sfx_boss_spawn_predator.ogg",
	"boss_spawn_final": "res://assets/sfx/sfx_boss_spawn_final.ogg",
	"boss_phase2": "res://assets/sfx/sfx_boss_phase2.ogg",
	"boss_immune": "res://assets/sfx/sfx_boss_immune.ogg",
	"boss_death": "res://assets/sfx/sfx_boss_death_v2.ogg",
	"boss_bite": "res://assets/sfx/sfx_boss_bite.ogg",
	"boss_bubble": "res://assets/sfx/sfx_boss_bubble.ogg",
	"boss_teleport": "res://assets/sfx/sfx_boss_teleport.ogg",
	"boss_lamp_off": "res://assets/sfx/sfx_boss_lamp_off.ogg",
	"boss_tentacle_lash": "res://assets/sfx/sfx_boss_tentacle_lash.ogg",
	"boss_leap_slam": "res://assets/sfx/sfx_boss_leap_slam.ogg",
	"combat_start": "res://assets/sfx/sfx_combat_start.ogg",
	"wave_spawn": "res://assets/sfx/sfx_wave_spawn.ogg",
	"stage_clear": "res://assets/sfx/sfx_stage_clear.ogg",
	"supply_refill": "res://assets/sfx/sfx_supply_refill.ogg",
	"portal_open": "res://assets/sfx/sfx_portal_open.ogg",
	"portal_enter": "res://assets/sfx/sfx_portal_enter.ogg",
	"elevator_descent": "res://assets/sfx/sfx_elevator_descent.ogg",
	"level_win": "res://assets/sfx/sfx_level_win.ogg",
	"level_win_final": "res://assets/sfx/sfx_level_win_final.ogg",
	"victory_fanfare": "res://assets/sfx/sfx_victory_fanfare.ogg",
	"hazard_whirlpool": "res://assets/sfx/sfx_hazard_whirlpool.ogg",
	"hazard_acid_sizzle": "res://assets/sfx/sfx_hazard_acid_burn.ogg",
	"hazard_vent_warning": "res://assets/sfx/sfx_hazard_vent_warning.ogg",
	"hazard_vent_eruption": "res://assets/sfx/sfx_hazard_vent_eruption.ogg",
	"ui_click": "res://assets/sfx/sfx_ui_click_v2.ogg",
	"ui_buy": "res://assets/sfx/sfx_ui_buy.ogg",
	"ui_open": "res://assets/sfx/sfx_ui_open_v2.ogg",
	"ui_close": "res://assets/sfx/sfx_ui_close_v2.ogg",
	"ui_equip": "res://assets/sfx/sfx_ui_equip_v2.ogg",
	"ui_error": "res://assets/sfx/sfx_ui_error_v2.ogg",
	# --- Hover, konfirmasi, dialog, toggle, slider ---
	"ui_hover": "res://assets/sfx/sfx_ui_hover_small.ogg",
	"ui_hover_menu": "res://assets/sfx/sfx_ui_hover_menu.ogg",
	"ui_confirm": "res://assets/sfx/sfx_ui_confirm.ogg",
	"ui_cancel": "res://assets/sfx/sfx_ui_cancel.ogg",
	"ui_dialog": "res://assets/sfx/sfx_ui_dialog_popup.ogg",
	"ui_toggle": "res://assets/sfx/sfx_ui_toggle.ogg",
	"ui_slider": "res://assets/sfx/sfx_ui_slider.ogg",
	# --- Shop & Upgrade ---
	"buy_weapon": "res://assets/sfx/sfx_ui_buy_weapon.ogg",
	"buy_gear": "res://assets/sfx/sfx_ui_buy_gear.ogg",
	"upgrade_weapon": "res://assets/sfx/sfx_ui_upgrade_weapon.ogg",
	"upgrade_gear": "res://assets/sfx/sfx_ui_upgrade_gear.ogg",
	"upgrade_char": "res://assets/sfx/sfx_ui_upgrade_char.ogg",
	"upgrade_max": "res://assets/sfx/sfx_ui_upgrade_max.ogg",
	"pearl_collect": "res://assets/sfx/sfx_pearl_collect.ogg",
	# --- Reload per senjata & ledakan bazooka ---
	"reload_pistol": "res://assets/sfx/sfx_reload_pistol.ogg",
	"reload_smg": "res://assets/sfx/sfx_reload_smg.ogg",
	"reload_shotgun": "res://assets/sfx/sfx_reload_shotgun.ogg",
	"reload_sniper": "res://assets/sfx/sfx_reload_sniper.ogg",
	"reload_bazooka": "res://assets/sfx/sfx_reload_bazooka.ogg",
	"bazooka_explosion": "res://assets/sfx/sfx_bazooka_explosion_v2.ogg",
	# --- Langkah kaki Opus & gerak musuh ---
	"opus_walk": "res://assets/sfx/sfx_opus_walk_loop.ogg",
	"move_crab": "res://assets/sfx/sfx_move_crab.ogg",
	"move_jellyfish": "res://assets/sfx/sfx_move_jellyfish.ogg",
	"move_anglerfish": "res://assets/sfx/sfx_move_anglerfish.ogg",
	"move_walking_shark": "res://assets/sfx/sfx_move_walking_shark.ogg",
	# --- Layar Game Over & Story/Cutscene ---
	"death_screen": "res://assets/sfx/sfx_death_screen.ogg",
	"heal": "res://assets/sfx/sfx_supply_refill.ogg",
	"terminal_beep": "res://assets/sfx/sfx_terminal_beep.ogg",
	"cctv_static": "res://assets/sfx/sfx_cctv_static.ogg",
	"achievement_unlock": "res://assets/sfx/sfx_achievement_unlock.mp3",
}

const EXPLICIT_UI_SFX_KEYS: Array[String] = [
	"ui_click", "ui_buy", "ui_open", "ui_close", "ui_equip", "ui_error",
	"ui_confirm", "ui_cancel", "ui_dialog", "ui_toggle",
	"buy_weapon", "buy_gear", "upgrade_weapon", "upgrade_gear", "upgrade_char", "upgrade_max",
	"supply_refill",
]

var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _streams: Dictionary = {}
var _last_played_ms: Dictionary = {}
var _last_explicit_ui_sfx_ms: int = -999999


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
	_ensure_procedural_fallbacks()


func _ensure_procedural_fallbacks() -> void:
	if not _streams.has("terminal_beep"):
		_streams["terminal_beep"] = _build_terminal_beep_wav()
	if not _streams.has("cctv_static"):
		_streams["cctv_static"] = _build_cctv_static_wav()


func _build_terminal_beep_wav() -> AudioStreamWAV:
	const SAMPLE_RATE: int = 22050
	const DURATION: float = 0.085
	var count := int(SAMPLE_RATE * DURATION)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var prog := float(i) / float(count)
		var env := minf(1.0, prog / 0.08) * clampf(1.0 - maxf(0.0, (prog - 0.55) / 0.45), 0.0, 1.0)
		var freq := 1046.5 if prog < 0.48 else 1318.5
		var sample := (sin(TAU * freq * t) * 0.72 + sin(TAU * freq * 2.0 * t) * 0.18) * env * 0.42
		data.encode_s16(i * 2, clampi(int(sample * 32767.0), -32768, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _build_cctv_static_wav() -> AudioStreamWAV:
	const SAMPLE_RATE: int = 22050
	const DURATION: float = 0.28
	var count := int(SAMPLE_RATE * DURATION)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 40491
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var prog := float(i) / float(count)
		var env := minf(1.0, prog / 0.06) * clampf(1.0 - maxf(0.0, (prog - 0.65) / 0.35), 0.0, 1.0)
		var noise := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.38)
		var hp := noise - lp
		var squelch := sin(TAU * 1650.0 * t) * (0.28 if prog < 0.16 else 0.0)
		var sample := (hp * 0.46 + squelch) * env * 0.48
		data.encode_s16(i * 2, clampi(int(sample * 32767.0), -32768, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _build_pool() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		p.bus = &"SFX"
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_players.append(p)


func get_stream(key: String) -> AudioStream:
	return _streams.get(key, null) as AudioStream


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

	if EXPLICIT_UI_SFX_KEYS.has(key):
		_last_explicit_ui_sfx_ms = Time.get_ticks_msec()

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
	btn.mouse_entered.connect(_on_any_button_hover.bind(btn))


func _on_any_button_hover(btn: BaseButton) -> void:
	if btn == null or not is_instance_valid(btn) or btn.disabled:
		return
	# Tombol besar bertekstur (menu utama, pause, dll.) pakai suara hover yang lebih halus & menyatu
	if btn is TextureButton:
		play("ui_hover_menu", -14.5, 0.97, 1.04, 60)
	else:
		play("ui_hover", -15.5, 0.96, 1.05, 45)


func _on_any_button_pressed() -> void:
	call_deferred("_play_fallback_button_click", Time.get_ticks_msec())


func _play_fallback_button_click(trigger_ms: int) -> void:
	# Lewati click generik jika handler tombol sudah memutar SFX UI spesifik (buy, error, close, confirm, dll.)
	if _last_explicit_ui_sfx_ms >= trigger_ms - 10:
		return
	play("ui_click", -14.0, 0.96, 1.05, 45)
