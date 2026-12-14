extends Node2D

## The bridge planks that drop away once the player reaches the far island.
## These are cells in the top tile layer, from the island edge southwards.
const BRIDGE_CELLS: Array[Vector2i] = [
	Vector2i(-31, -45), Vector2i(-30, -45), Vector2i(-29, -45),
	Vector2i(-31, -44), Vector2i(-30, -44), Vector2i(-29, -44),
	Vector2i(-31, -43), Vector2i(-30, -43), Vector2i(-29, -43),
	Vector2i(-31, -42), Vector2i(-30, -42), Vector2i(-29, -42),
	Vector2i(-31, -41), Vector2i(-30, -41), Vector2i(-29, -41),
	Vector2i(-31, -40), Vector2i(-30, -40), Vector2i(-29, -40),
	Vector2i(-31, -39), Vector2i(-30, -39), Vector2i(-29, -39),
]

## Beige island bounds, in top-layer cell coordinates. The player has crossed
## the bridge once they are standing on one of these cells.
const ISLAND_MIN := Vector2i(-41, -54)
const ISLAND_MAX := Vector2i(-20, -46)

const BEIGE_TILE := Vector2i(8, 29)
const WATER_TILE := Vector2i(7, 30)

## The reward is dropped near the last defeated enemy when that spot is on the
## island, otherwise at this offset from the node (the middle of the island).
@export var reward_offset := Vector2(0, 8)

## Enemy positions relative to this node, which sits in the middle of the
## island. They are spread across the beige so the fight fills the room.
@export var enemy_offsets: Array[Vector2] = [
	Vector2(-80, 0),
	Vector2(70, 6),
	Vector2(0, -58),
]

@export var enemy_scene: PackedScene
@export var ice_pickup_scene: PackedScene
## Delay between each row of planks dropping away.
@export var collapse_row_delay := 0.06
## Pause after the bridge falls before the enemies appear.
@export var enemy_spawn_delay := 0.35

enum State {
	WAITING,
	FIGHTING,
	FINISHED,
}

var _state := State.WAITING
var _player: Node2D
var _top: TileMapLayer
var _alive_enemies: Dictionary = {}
var _last_enemy_position := Vector2.ZERO


func _ready() -> void:
	_top = _find_tilemap()
	if _top == null:
		push_error("IceRoomSequence could not find Map/TileMapTop.")
		return

	# The player's dash looks this group up to know which layer to freeze.
	_top.add_to_group("freeze_tilemap")
	_player = get_tree().get_first_node_in_group("player") as Node2D


func _find_tilemap() -> TileMapLayer:
	var direct := get_node_or_null("../../Map/TileMapTop") as TileMapLayer
	if direct != null:
		return direct

	var scene := get_tree().current_scene
	if scene == null:
		return null

	var map := scene.get_node_or_null("Map")
	if map == null:
		return null
	return map.get_node_or_null("TileMapTop") as TileMapLayer


func _physics_process(_delta: float) -> void:
	if _state != State.WAITING:
		return

	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return

	if _player_is_on_island():
		_begin_sequence()


## True when the player is standing on the beige island north of the bridge.
func _player_is_on_island() -> bool:
	var cell := _top.local_to_map(_top.to_local(_player.global_position))
	if not _is_island_cell(cell):
		return false
	return _top.get_cell_atlas_coords(cell) == BEIGE_TILE


func _is_island_cell(cell: Vector2i) -> bool:
	return cell.x >= ISLAND_MIN.x and cell.x <= ISLAND_MAX.x \
		and cell.y >= ISLAND_MIN.y and cell.y <= ISLAND_MAX.y


func _begin_sequence() -> void:
	# Switch state before awaiting so the trigger cannot fire twice.
	_state = State.FIGHTING
	await _collapse_bridge()

	await get_tree().create_timer(enemy_spawn_delay).timeout
	_spawn_enemies()


## Replaces each row of planks with water, working away from the island so the
## bridge appears to fall out from under the player.
func _collapse_bridge() -> void:
	_shake_camera()

	var row := -45
	while row <= -39:
		for cell in BRIDGE_CELLS:
			if cell.y != row:
				continue
			if _top.get_cell_source_id(cell) == -1:
				continue
			var source_id := _top.get_cell_source_id(cell)
			_top.set_cell(cell, source_id, WATER_TILE)

		var row_center := _top.to_global(_top.map_to_local(Vector2i(-30, row)))
		Sfx.play("bridge_plank", row_center, -8.0, 1.0, true)

		await get_tree().create_timer(collapse_row_delay).timeout
		row += 1

	Sfx.play("bridge_splash", _top.to_global(_top.map_to_local(Vector2i(-30, -42))),
		-6.0, 1.0, true)


func _shake_camera() -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return

	var tween := create_tween()
	tween.tween_property(camera, "offset", Vector2(3, 0), 0.04)
	tween.tween_property(camera, "offset", Vector2(-3, 0), 0.04)
	tween.tween_property(camera, "offset", Vector2(2, 0), 0.04)
	tween.tween_property(camera, "offset", Vector2.ZERO, 0.04)


func _spawn_enemies() -> void:
	if enemy_scene == null:
		push_error("IceRoomSequence has no enemy_scene assigned.")
		return

	var parent := get_parent()
	if parent == null:
		parent = get_tree().current_scene

	for offset in enemy_offsets:
		var enemy := enemy_scene.instantiate()
		if enemy is CharacterBody2D:
			(enemy as CharacterBody2D).motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
		var target := global_position + offset
		enemy.position = parent.to_local(target)
		parent.add_child(enemy)
		enemy.health.health_depleted.connect(_on_enemy_defeated.bind(enemy))
		_alive_enemies[enemy.get_instance_id()] = true


func _on_enemy_defeated(enemy: Node) -> void:
	# HealthComponent can emit depletion more than once if the killing blow
	# lands in the same frame as another hit. Count each enemy only once.
	var id: int = enemy.get_instance_id()
	if not _alive_enemies.has(id):
		return
	_alive_enemies.erase(id)

	if enemy is Node2D:
		_last_enemy_position = (enemy as Node2D).global_position

	if _alive_enemies.is_empty():
		_state = State.FINISHED
		_spawn_reward()


func _spawn_reward() -> void:
	if ice_pickup_scene == null:
		push_error("IceRoomSequence has no ice_pickup_scene assigned.")
		return

	var parent := get_parent()
	if parent == null:
		parent = get_tree().current_scene

	var drop_position := _last_enemy_position
	var drop_cell := _top.local_to_map(_top.to_local(drop_position))
	if not _is_island_cell(drop_cell) or _top.get_cell_atlas_coords(drop_cell) != BEIGE_TILE:
		drop_position = global_position + reward_offset

	var pickup := ice_pickup_scene.instantiate()
	pickup.position = parent.to_local(drop_position)
	parent.add_child(pickup)
	Sfx.play("reward_appear", drop_position, -6.0, 1.0, true)
