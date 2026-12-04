class_name Slime
extends CharacterBody2D

const FIRE_SPIRIT_TEXTURE: Texture2D = preload("res://assets/enemies/fire-spirit.png")
const PROJECTILE_SCENE: PackedScene = preload("res://scenes/weapons/projectile.tscn")

@export var stats: Stats

@onready var sprite: Sprite2D = $Sprite2D
@onready var health: HealthComponent = $HealthComponent
@onready var hitbox: Hitbox = $Hitbox

## The screen this slime belongs to. It only chases while the player is on
## this screen, and it returns to its spawn point when the player leaves.
var _spawn_position: Vector2
var _was_on_home_screen := false
var _alive := true
var _speed := 35.0
var _collision_ignored_player: CharacterBody2D
var _knockback_velocity := Vector2.ZERO
const KNOCKBACK_DECELERATION := 900.0
var _is_fire_spirit := false
var _shot_cooldown := 0.0
const SHOT_INTERVAL := 1.2


func _ready() -> void:
	add_to_group("enemy")
	_spawn_position = global_position
	if stats:
		_speed = stats.cur_speed
	if health:
		health.health_depleted.connect(_on_health_depleted)


func _physics_process(_delta: float) -> void:
	if not _alive:
		return

	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if player == null:
		return
	if player != _collision_ignored_player:
		# Keep contact damage from the Hitbox, but don't let the two bodies
		# physically block each other and make the slime cling to the player.
		add_collision_exception_with(player)
		player.add_collision_exception_with(self)
		_collision_ignored_player = player

	var player_on_screen := _is_on_home_screen(player.global_position)

	# The player walked to another screen: reset any slimes that are still
	# alive so the room is fresh next time. Killed slimes stay dead.
	if _was_on_home_screen and not player_on_screen:
		_reset()
	_was_on_home_screen = player_on_screen

	if player_on_screen:
		velocity = global_position.direction_to(player.global_position) * _speed
		if _is_fire_spirit:
			_shot_cooldown -= _delta
			if _shot_cooldown <= 0.0:
				_shoot_at(player)
				_shot_cooldown = SHOT_INTERVAL
	else:
		velocity = Vector2.ZERO
	velocity += _knockback_velocity

	move_and_slide()
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, KNOCKBACK_DECELERATION * _delta)


func _is_on_home_screen(world_position: Vector2) -> bool:
	return _screen_of(world_position) == _screen_of(_spawn_position)


func _screen_of(world_position: Vector2) -> Vector2i:
	var screen_size := get_viewport().get_visible_rect().size
	var cam := get_viewport().get_camera_2d()
	if cam != null:
		screen_size /= cam.zoom
	if screen_size.x == 0.0 or screen_size.y == 0.0:
		return Vector2i.ZERO
	return Vector2i(
		floori(world_position.x / screen_size.x),
		floori(world_position.y / screen_size.y)
	)


func _reset() -> void:
	global_position = _spawn_position
	velocity = Vector2.ZERO
	_knockback_velocity = Vector2.ZERO
	if health:
		health.health = health.max_health
	if hitbox:
		hitbox.reset_hits()


func _on_health_depleted() -> void:
	_alive = false
	set_physics_process(false)
	queue_free()


func apply_knockback(direction: Vector2, force: float) -> void:
	_knockback_velocity = direction.normalized() * force


func become_fire_spirit() -> void:
	if _is_fire_spirit:
		return
	_is_fire_spirit = true
	name = "FireSpirit"
	sprite.texture = FIRE_SPIRIT_TEXTURE
	_shot_cooldown = 0.4


func _shoot_at(target: CharacterBody2D) -> void:
	var projectile: Projectile = PROJECTILE_SCENE.instantiate()
	projectile.direction = global_position.direction_to(target.global_position)
	projectile.damage = 1
	projectile.speed = 145.0
	projectile.lifetime = 3.0
	projectile.orb_color = Color(0.2, 0.75, 1.0)
	projectile.source = self

	var world: Node = get_tree().current_scene
	if world == null:
		world = get_tree().root
	world.add_child(projectile)
	projectile.global_position = global_position + Vector2(0, -8)
