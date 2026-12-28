# Global Persistent BGM Manager
# Menjaga BGM tetap berlanjut mulus antar-stage (Stage 1 -> 2 -> 3) dalam satu Level
# dan otomatis melakukan loop ketika durasi lagu habis.
extends Node

var _player: AudioStreamPlayer = null
var _current_stream_path: String = ""
var _should_loop: bool = true
var _volume_tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_music_bus()

	_player = AudioStreamPlayer.new()
	_player.name = "PersistentBGMPlayer"
	_player.bus = &"Music"
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_player.finished.connect(_on_bgm_finished)
	add_child(_player)


func _ensure_music_bus() -> void:
	if AudioServer.get_bus_index("Music") == -1:
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "Music")
		AudioServer.set_bus_send(idx, "Master")


func play_from_node(bgm_node: AudioStreamPlayer, force_restart: bool = false) -> void:
	if bgm_node == null:
		return
	bgm_node.stop()
	if bgm_node.stream == null:
		return
	play_bgm(bgm_node.stream, bgm_node.volume_db, force_restart)


func play_bgm(stream: AudioStream, volume_db: float = -15.0, force_restart: bool = false) -> void:
	if _player == null or stream == null:
		return

	_ensure_music_bus()
	_player.bus = &"Music"
	_should_loop = true

	var new_path := stream.resource_path
	var same_track := (
		not force_restart
		and _player.playing
		and (
			_player.stream == stream
			or (not new_path.is_empty() and new_path == _current_stream_path)
		)
	)

	if same_track:
		# Lagu yang sama sedang diputar: batalkan dulu tween redup (mis. dari Death Screen)
		# agar tidak terus menimpa volume, lalu pulihkan volume jika berbeda.
		_kill_volume_tween()
		if not is_equal_approx(_player.volume_db, volume_db):
			fade_volume(volume_db, 0.35)
		return

	_kill_volume_tween()
	_current_stream_path = new_path
	_player.stream = stream
	_player.volume_db = volume_db
	_player.play()


func fade_volume(target_db: float, duration: float = 0.6) -> void:
	if _player == null or not _player.playing:
		return
	_kill_volume_tween()
	_volume_tween = create_tween()
	_volume_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_volume_tween.tween_property(_player, "volume_db", target_db, maxf(0.05, duration))


func stop_bgm() -> void:
	_should_loop = false
	_current_stream_path = ""
	_kill_volume_tween()
	if _player and _player.playing:
		_player.stop()


func _kill_volume_tween() -> void:
	if _volume_tween and _volume_tween.is_valid():
		_volume_tween.kill()
	_volume_tween = null


func _on_bgm_finished() -> void:
	if _should_loop and _player and _player.stream != null:
		_player.play()
