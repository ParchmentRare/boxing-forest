extends Node2D

## Emitted when every ghost in the challenge has been killed.
signal completed

## Ghost scene to place in the circle.
@export var ghost_scene: PackedScene
## How many ghosts spawn.
@export var ghost_count := 4
## Distance from the centre of the circle to each ghost.
@export var radius := 40.0
## Angle of the first ghost, in degrees. -90 is straight up.
@export var start_angle_deg := -90.0
## Reward given to the player once every ghost is defeated.
@export var reward_scene: PackedScene

## Every ghost that is still alive. The green one is always in here.
var _alive: Array[Node] = []


func _ready() -> void:
	randomize()
	completed.connect(_spawn_reward)
	_spawn_ghosts()
	_pick_new_green()


func _spawn_ghosts() -> void:
	if ghost_scene == null:
		push_error("GhostChallenge has no ghost_scene assigned.")
		return

	for i in ghost_count:
		var ghost := ghost_scene.instantiate()
		var angle := deg_to_rad(start_angle_deg) + TAU * float(i) / float(ghost_count)
		ghost.position = Vector2(cos(angle), sin(angle)) * radius
		add_child(ghost)
		ghost.died.connect(_on_ghost_died.bind(ghost))
		_alive.append(ghost)


## Makes every living ghost red, then turns one random ghost green.
func _pick_new_green() -> void:
	for ghost in _alive:
		ghost.set_green(false)

	if _alive.is_empty():
		return

	_alive.pick_random().set_green(true)


func _on_ghost_died(ghost: Node) -> void:
	_alive.erase(ghost)

	if _alive.is_empty():
		completed.emit()
		return

	_pick_new_green()


func _spawn_reward() -> void:
	if reward_scene == null:
		return

	var reward := reward_scene.instantiate()
	var spawn := get_node_or_null("RewardSpawn") as Node2D
	if spawn:
		reward.position = spawn.position
	add_child(reward)
