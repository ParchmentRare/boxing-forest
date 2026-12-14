extends Node2D

## Spawns the Blue Boxer after the Gravekeeper is defeated, placing him on the
## ground to the player's right so the fight picks up without a loading break.

@export var boss_path: NodePath
@export var final_boss_scene: PackedScene
@export var win_screen_scene: PackedScene
## How long after the Gravekeeper falls before the challenger appears.
@export var spawn_delay := 1.6
## How far to the player's right he tries to appear.
@export var spawn_distance := 90.0
## Keeps the spawn inside the room even when the player hugs the right wall.
@export var room_margin := 52.0

var _boss_death_position := Vector2.ZERO
var _spawned := false
var _victory_shown := false


func _ready() -> void:
	var boss := get_node_or_null(boss_path)
	if boss == null:
		boss = get_tree().get_first_node_in_group("boss")

	if boss != null and boss.has_signal("defeated"):
		boss.defeated.connect(_on_boss_defeated)
	else:
		push_warning("FinalBossSequence: no boss with a 'defeated' signal found.")


func _on_boss_defeated() -> void:
	if _spawned:
		return
	_spawned = true

	var boss := get_node_or_null(boss_path)
	if boss is Node2D:
		_boss_death_position = (boss as Node2D).global_position

	await get_tree().create_timer(spawn_delay).timeout

	if final_boss_scene == null:
		push_error("FinalBossSequence has no final_boss_scene assigned.")
		return

	var parent := get_parent()
	if parent == null:
		parent = get_tree().current_scene

	var spawn_point := _pick_spawn_point()
	var final_boss := final_boss_scene.instantiate()

	# Place him before he enters the tree so his _ready() records the arena he
	# was actually spawned into, rather than the world origin.
	if final_boss is Node2D and parent is Node2D:
		(final_boss as Node2D).position = (parent as Node2D).to_local(spawn_point)

	parent.add_child(final_boss)

	if final_boss is Node2D and not (parent is Node2D):
		(final_boss as Node2D).global_position = spawn_point

	if final_boss.has_signal("defeated"):
		final_boss.defeated.connect(_on_final_boss_defeated)

	Sfx.play("boss_enrage", spawn_point, -3.0, 0.9, true)
	_shake_camera()


## The Blue Boxer is the last fight, so his defeat rolls the victory screen.
func _on_final_boss_defeated() -> void:
	if _victory_shown:
		return
	_victory_shown = true

	# Let the KO animation play out before covering the arena.
	await get_tree().create_timer(1.2).timeout

	# If the player went down in the same exchange, let the game-over screen win.
	if get_tree().get_first_node_in_group("game_over_screen") != null:
		return

	if win_screen_scene == null:
		push_error("FinalBossSequence has no win_screen_scene assigned.")
		return

	var parent := get_tree().current_scene
	if parent == null:
		parent = get_tree().root
	parent.add_child(win_screen_scene.instantiate())


## Prefers a spot to the player's right, clamped to the current room, and
## matches the player's footing so the boxer is not left hovering.
func _pick_spawn_point() -> Vector2:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return _boss_death_position

	var ground_y := player.global_position.y
	var camera := get_viewport().get_camera_2d() as RoomCamera
	if camera == null or camera.screen_size.x <= 0.0:
		return Vector2(_boss_death_position.x, ground_y)

	var room := camera.screen_of(player.global_position)
	var room_origin := camera.screen_origin(room)
	var max_x := room_origin.x + camera.screen_size.x - room_margin
	var min_x := room_origin.x + room_margin
	var x := clampf(
		player.global_position.x + spawn_distance,
		min_x,
		max_x
	)
	return Vector2(x, ground_y)


func _shake_camera() -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return

	var tween := create_tween()
	tween.tween_property(camera, "offset", Vector2(3, 0), 0.05)
	tween.tween_property(camera, "offset", Vector2(-3, 0), 0.05)
	tween.tween_property(camera, "offset", Vector2(2, 0), 0.05)
	tween.tween_property(camera, "offset", Vector2.ZERO, 0.05)
