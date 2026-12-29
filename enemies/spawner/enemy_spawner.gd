extends Node2D

# ============================================================
# ENEMY SPAWNER  –  Staggered Random Spawn System
# ============================================================
# Saat player masuk arena:
#   - Langsung spawn `initial_spawn_count` (6) musuh di posisi acak.
#   - Setiap `spawn_interval` (4.0) detik, spawn `batch_spawn_count` (4) musuh
#     di posisi acak sampai seluruh total musuh stage habis.
#   - Stage selesai (signal stage_cleared -> pintu terbuka) HANYA ketika
#     antrean spawn sudah habis DAN semua musuh yang hidup sudah mati.
# ============================================================

signal stage_cleared
signal enemy_count_changed(remaining: int, total: int)

# --- Sistem BARU: array paralel scene + jumlah ---
@export var enemy_scene_list: Array[PackedScene] = []
@export var enemy_count_list: Array[int] = []

# --- Sistem LAMA (fallback) ---
@export var enemy_scene: PackedScene
@export var secondary_enemy_scene: PackedScene
@export_range(0.0, 1.0) var secondary_spawn_chance: float = 0.0
@export var enemy_count: int = 0
@export var max_enemies: int = 0:
	set(value):
		max_enemies = value
		if value > 0:
			enemy_count = value

# --- Spawn area ---
@export var edge_margin: float = 40.0
@export var initial_min_distance_from_player: float = 420.0
@export var min_distance_from_player: float = 260.0
@export var min_distance_between_enemies: float = 52.0
@export var default_area_rect: Rect2 = Rect2(-520.0, -300.0, 1040.0, 600.0)
@export var use_default_area_rect: bool = true

# --- Staggered Spawn Settings ---
@export var initial_spawn_count: int = 6
@export var batch_spawn_count: int = 4
@export var spawn_interval: float = 7.0
@export var spawn_interval_min: float = 6.0
@export var spawn_interval_max: float = 8.0
## Jeda singkat (detik) sebelum musuh reinforcement bisa menyerang setelah muncul
@export var reinforce_grace_period: float = 0.8

@onready var spawn_area: ReferenceRect = get_node_or_null("SpawnArea")

# Internal state
var _spawn_queue: Array[PackedScene] = []
var _total_enemies: int = 0
var _alive_enemies: int = 0
var _spawn_timer: float = 0.0
var _current_spawn_delay: float = 7.0
var _stage_done: bool = false
var _combat_started: bool = false
var _shutting_down: bool = false


# ============================================================
# READY / EXIT / PROCESS
# ============================================================

func _ready() -> void:
	# Hubungkan ke sinyal arena_entered dari stage induk
	var stage := get_tree().current_scene
	if stage and stage.has_signal("arena_entered"):
		if not stage.arena_entered.is_connected(_on_arena_entered):
			stage.arena_entered.connect(_on_arena_entered)
	else:
		call_deferred("_on_arena_entered")


func _exit_tree() -> void:
	_shutting_down = true


func _process(delta: float) -> void:
	if not _combat_started or _stage_done or _shutting_down or _spawn_queue.is_empty():
		return

	# Jika tidak ada musuh tersisa di map, langsung spawn batch berikutnya tanpa menunggu timer
	if _alive_enemies <= 0:
		_spawn_timer = 0.0
		_roll_next_spawn_delay()
		_spawn_batch(batch_spawn_count, reinforce_grace_period, min_distance_from_player)
		return

	# Jika masih ada musuh di map, spawn sesuai durasi waktu (6-8 detik)
	_spawn_timer += delta
	if _spawn_timer >= _current_spawn_delay:
		_spawn_timer = 0.0
		_roll_next_spawn_delay()
		_spawn_batch(batch_spawn_count, reinforce_grace_period, min_distance_from_player)


func _roll_next_spawn_delay() -> void:
	if spawn_interval_max > spawn_interval_min and spawn_interval_min > 0.0:
		_current_spawn_delay = randf_range(spawn_interval_min, spawn_interval_max)
	else:
		_current_spawn_delay = maxf(6.0, spawn_interval)


func _on_arena_entered() -> void:
	if _combat_started or _stage_done or _shutting_down:
		return
	_combat_started = true
	_spawn_timer = 0.0
	_roll_next_spawn_delay()
	_build_spawn_queue()

	if _spawn_queue.is_empty():
		_emit_enemy_count()
		_finish_stage()
		return

	# Spawn awal dibuat lebih jauh dari player + grace period agar player tidak langsung terkena damage
	_spawn_batch(initial_spawn_count, reinforce_grace_period, initial_min_distance_from_player, false)
	_emit_enemy_count()


func _calculate_configured_total() -> int:
	if not enemy_scene_list.is_empty():
		var sum := 0
		for i: int in range(enemy_scene_list.size()):
			var sc: PackedScene = enemy_scene_list[i]
			var cnt: int = enemy_count_list[i] if i < enemy_count_list.size() else 0
			if sc != null and cnt > 0:
				sum += cnt
		return sum
	var total: int = maxi(enemy_count, max_enemies)
	return total if (total > 0 and enemy_scene != null) else 0


func get_total_enemies() -> int:
	if _total_enemies > 0:
		return _total_enemies
	return _calculate_configured_total()


func get_remaining_enemies() -> int:
	if _stage_done:
		return 0
	if not _combat_started:
		return get_total_enemies()
	return maxi(0, _alive_enemies + _spawn_queue.size())


func _emit_enemy_count() -> void:
	enemy_count_changed.emit(get_remaining_enemies(), get_total_enemies())


# ============================================================
# BUILD SPAWN QUEUE
# ============================================================

func _build_spawn_queue() -> void:
	_spawn_queue.clear()

	# Prioritas: enemy_scene_list (sistem baru)
	if not enemy_scene_list.is_empty():
		for i: int in range(enemy_scene_list.size()):
			var sc: PackedScene = enemy_scene_list[i]
			var cnt: int = 0
			if i < enemy_count_list.size():
				cnt = enemy_count_list[i]
			if sc != null and cnt > 0:
				for _k in range(cnt):
					_spawn_queue.append(sc)
	else:
		# Fallback sistem lama
		var total: int = maxi(enemy_count, max_enemies)
		if total > 0 and enemy_scene != null:
			if secondary_enemy_scene != null and secondary_spawn_chance > 0.0:
				var sec: int = roundi(float(total) * secondary_spawn_chance)
				var pri: int = total - sec
				for _k in range(pri):
					_spawn_queue.append(enemy_scene)
				for _k in range(sec):
					_spawn_queue.append(secondary_enemy_scene)
			else:
				for _k in range(total):
					_spawn_queue.append(enemy_scene)

	# Acak urutan spawn agar campuran musuh tiap batch bervariasi
	_spawn_queue.shuffle()
	_total_enemies = _spawn_queue.size()


# ============================================================
# SPAWN HELPERS
# ============================================================

func _spawn_batch(batch_size: int, grace: float = 0.0, min_player_dist: float = -1.0, play_sfx: bool = true) -> int:
	if not is_inside_tree() or _spawn_queue.is_empty():
		return 0

	if play_sfx and is_instance_valid(SfxManager):
		SfxManager.play("wave_spawn", -13.0, 0.95, 1.06, 500)

	var required_player_dist := min_player_dist if min_player_dist >= 0.0 else min_distance_from_player
	var to_spawn: int = mini(batch_size, _spawn_queue.size())
	var scenes_to_spawn: Array[PackedScene] = []
	for _i in range(to_spawn):
		scenes_to_spawn.append(_spawn_queue.pop_front())

	var player := get_tree().get_first_node_in_group("player") as Node2D
	var taken: Array[Vector2] = _get_existing_enemy_positions()
	var positions := _find_positions(to_spawn, taken, player, required_player_dist)

	var spawned_total := 0
	for i in range(scenes_to_spawn.size()):
		var pos := positions[i] if i < positions.size() else _farthest_point_from_player(player)
		_spawn_one(scenes_to_spawn[i], pos, grace)
		spawned_total += 1

	return spawned_total


func _get_existing_enemy_positions() -> Array[Vector2]:
	var taken: Array[Vector2] = []
	if not is_inside_tree():
		return taken
	for node in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(node) and node is Node2D:
			taken.append((node as Node2D).global_position)
	return taken


func _find_positions(count: int, taken: Array[Vector2], player: Node2D, min_player_dist: float) -> Array[Vector2]:
	var result: Array[Vector2] = []
	var max_attempts := count * 80
	var attempts := 0

	# Prioritas 1: Penuhi jarak penuh dari player dan jarak antar musuh
	while result.size() < count and attempts < max_attempts:
		attempts += 1
		var pos := _random_point_in_area()
		var combined: Array[Vector2] = []
		combined.append_array(taken)
		combined.append_array(result)
		if _is_valid_position(pos, combined, player, min_player_dist):
			result.append(pos)

	# Prioritas 2: Longgarkan jarak antar musuh lebih dulu, tetap jaga jarak jauh dari player (80%) dan bebas tembok
	if result.size() < count:
		var fallback_attempts := (count - result.size()) * 60
		var fa := 0
		while result.size() < count and fa < fallback_attempts:
			fa += 1
			var pos := _random_point_in_area()
			if _is_inside_world_wall(pos):
				continue
			if player == null or not is_instance_valid(player) or pos.distance_to(player.global_position) >= min_player_dist * 0.8:
				result.append(pos)

	# Prioritas 3 (terakhir): Pilih titik terjauh dari player yang bebas tembok agar tidak pernah spawn menempel di player atau dinding
	while result.size() < count:
		result.append(_farthest_point_from_player(player))

	return result


func _farthest_point_from_player(player: Node2D, samples: int = 24) -> Vector2:
	var best_pos := _random_point_in_area()
	var found_clear := not _is_inside_world_wall(best_pos)
	var best_dist := best_pos.distance_to(player.global_position) if (player and is_instance_valid(player)) else 0.0
	for _i in range(samples - 1):
		var candidate := _random_point_in_area()
		var clear := not _is_inside_world_wall(candidate)
		if found_clear and not clear:
			continue
		var d := candidate.distance_to(player.global_position) if (player and is_instance_valid(player)) else 0.0
		if (clear and not found_clear) or d > best_dist:
			found_clear = clear
			best_dist = d
			best_pos = candidate
	return best_pos


func _spawn_one(sc: PackedScene, pos: Vector2, grace: float = 0.0) -> void:
	var enemy := sc.instantiate()
	# Set posisi SEBELUM add_child agar _ready() (seperti cek cahaya Anglerfish) memakai posisi spawn asli, bukan (0, 0)
	if enemy is Node2D:
		(enemy as Node2D).position = pos
	get_tree().current_scene.add_child(enemy)
	if enemy is Node2D:
		(enemy as Node2D).global_position = pos

	if grace > 0.0 and enemy.has_method("apply_grace_period"):
		enemy.apply_grace_period(grace)

	if _combat_started and enemy.has_method("aggro"):
		enemy.call_deferred("aggro")

	_alive_enemies += 1
	enemy.tree_exited.connect(_on_enemy_removed.bind(enemy))


func _random_point_in_area() -> Vector2:
	var origin: Vector2
	var size: Vector2

	if spawn_area and not use_default_area_rect:
		origin = spawn_area.global_position
		size = spawn_area.size
	else:
		origin = global_position + default_area_rect.position
		size = default_area_rect.size

	return Vector2(
		randf_range(origin.x + edge_margin, origin.x + size.x - edge_margin),
		randf_range(origin.y + edge_margin, origin.y + size.y - edge_margin)
	)


func _is_valid_position(pos: Vector2, taken: Array[Vector2], player: Node2D, min_player_dist: float) -> bool:
	if _is_inside_world_wall(pos):
		return false
	if player and is_instance_valid(player) and pos.distance_to(player.global_position) < min_player_dist:
		return false
	for other in taken:
		if pos.distance_to(other) < min_distance_between_enemies:
			return false
	return true


func _is_inside_world_wall(pos: Vector2) -> bool:
	var world := get_world_2d()
	if world == null or world.direct_space_state == null:
		return false
	var q := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 34.0
	q.shape = circle
	q.transform = Transform2D(0.0, pos)
	q.collision_mask = 1
	q.collide_with_bodies = true
	q.collide_with_areas = false
	return not world.direct_space_state.intersect_shape(q, 1).is_empty()


# ============================================================
# ENEMY REMOVED
# ============================================================

func _on_enemy_removed(enemy: Node) -> void:
	if _shutting_down or _stage_done or not is_inside_tree():
		return

	if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
		return

	_alive_enemies = maxi(0, _alive_enemies - 1)
	_emit_enemy_count()

	if _alive_enemies <= 0:
		if _spawn_queue.is_empty():
			_finish_stage()
		else:
			# Langsung spawn gelombang berikutnya ketika map kosong dari musuh
			call_deferred("_spawn_immediately_if_empty")


func _spawn_immediately_if_empty() -> void:
	if not _combat_started or _stage_done or _shutting_down:
		return
	if _alive_enemies <= 0 and not _spawn_queue.is_empty():
		_spawn_timer = 0.0
		_roll_next_spawn_delay()
		_spawn_batch(batch_spawn_count, reinforce_grace_period, min_distance_from_player)


# ============================================================
# FINISH
# ============================================================

func _finish_stage() -> void:
	if _stage_done or _shutting_down:
		return
	_stage_done = true
	_emit_enemy_count()
	stage_cleared.emit()
