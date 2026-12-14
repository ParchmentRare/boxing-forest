extends CharacterBody2D

@onready var sprite: AnimatedSprite2D = $MushroomSprite
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var hitbox: Area2D = $Hitbox
@onready var health: HealthComponent = $HealthComponent
@onready var detect_shape: CollisionShape2D = $DetectRadius/DetectRadius
@export var stats : Stats

## How fast the enemy is pushed back when hit, in pixels per second.
@export var knockback_force := 260.0
## How quickly the knockback fades, in pixels per second squared.
@export var knockback_decay := 1000.0

var speed := 25
var player = null
var knockback_velocity := Vector2.ZERO
var is_hurting := false
var is_dead := false
var flash_tween: Tween

## Where this enemy started and which room it belongs to.
var spawn_position := Vector2.ZERO
var home_room := Vector2i.ZERO
## How close the player must be (inside the DetectRadius area) to be noticed.
var detect_radius := 140.0
## True while the player is away and this enemy is parked back at its spawn.
var _room_inactive := false


# Public

func animate() -> void:
	if is_hurting or is_dead:
		return
	if velocity.x < 0:
		sprite.flip_h = false
		sprite.play("walk_side")
	elif velocity.x > 0:
		sprite.flip_h = true
		sprite.play("walk_side")
	elif velocity.y > 0:
		sprite.play("walk_down")
	elif velocity.y < 0:
		sprite.play("walk_up")
	else: 
		sprite.play("idle")
		
		

# Private
func _ready() -> void:
	add_to_group("enemy")
	speed = stats.cur_speed
	spawn_position = global_position
	home_room = _room_of(global_position)

	# Every enemy needs its own shader material, otherwise a hit flash on one
	# mushroom lights up every other enemy using the same scene resource.
	if sprite.material:
		sprite.material = sprite.material.duplicate()

	if detect_shape and detect_shape.shape is CircleShape2D:
		detect_radius = (detect_shape.shape as CircleShape2D).radius * detect_shape.scale.x

	hurtbox.hit_taken.connect(_on_hurtbox_hit_taken)
	sprite.animation_finished.connect(_on_sprite_animation_finished)
	health.health_depleted.connect(die)
	

func _physics_process(delta: float) -> void:
	if is_dead:
		velocity = Vector2.ZERO
		knockback_velocity = Vector2.ZERO
		return

	# Enemies only wake up while the camera is framing their room. When the
	# player leaves, park the enemy back at its spawn until they return.
	if not _is_room_active():
		if not _room_inactive:
			_reset_for_room()
		return
	_room_inactive = false

	_update_player_target()

	velocity = Vector2.ZERO
	if player:
		velocity = global_position.direction_to(player.global_position) * speed
	velocity += knockback_velocity
	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	animate()
	move_and_slide()
	

func _on_hurtbox_hit_taken(_damage: int, direction: Vector2) -> void:
	if is_dead:
		return

	knockback_velocity = direction * knockback_force

	Sfx.play("hit", global_position, -6.0, 1.0, true)
	is_hurting = true
	sprite.play("hit")
	flash_white()


# --------------------------------------------------
# Room awareness
# --------------------------------------------------

func _room_camera() -> RoomCamera:
	return get_viewport().get_camera_2d() as RoomCamera


func _room_of(world_position: Vector2) -> Vector2i:
	var camera := _room_camera()
	if camera == null:
		return Vector2i.ZERO
	return camera.screen_of(world_position)


func _is_room_active() -> bool:
	var camera := _room_camera()
	if camera == null:
		return true
	return camera.current_screen == home_room


func _update_player_target() -> void:
	var player_node := get_tree().get_first_node_in_group("player") as Node2D
	if player_node == null:
		player = null
		return

	if global_position.distance_to(player_node.global_position) <= detect_radius:
		player = player_node
	else:
		player = null


## Sends a still-living enemy back to its spawn and clears its combat state.
func _reset_for_room() -> void:
	_room_inactive = true
	player = null
	global_position = spawn_position
	velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	is_hurting = false

	if flash_tween and flash_tween.is_valid():
		flash_tween.kill()
	var material := sprite.material as ShaderMaterial
	if material:
		material.set_shader_parameter("flash_amount", 0.0)

	sprite.modulate = Color.WHITE
	sprite.flip_h = false
	sprite.play("idle")

	health.reset()


## Plays the death animation, freezes it on the last frame and darkens the sprite.
func die() -> void:
	if is_dead:
		return

	is_dead = true
	is_hurting = false
	velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	Sfx.play("enemy_death", global_position, -5.0, 1.0, true)

	# A corpse should not keep dealing contact damage or be hittable.
	hitbox.set_deferred("monitoring", false)
	hurtbox.set_deferred("monitoring", false)
	hurtbox.set_deferred("monitorable", false)

	# Clear any remaining hit flash so it doesn't glow while dying.
	if flash_tween and flash_tween.is_valid():
		flash_tween.kill()
	var material := sprite.material as ShaderMaterial
	if material:
		material.set_shader_parameter("flash_amount", 0.0)

	sprite.play("death")


func flash_white() -> void:
	var material := sprite.material as ShaderMaterial
	if material == null:
		return

	if flash_tween and flash_tween.is_valid():
		flash_tween.kill()
	material.set_shader_parameter("flash_amount", 1.0)
	flash_tween = create_tween()
	flash_tween.tween_method(
		func(value: float) -> void: material.set_shader_parameter("flash_amount", value),
		1.0, 0.0, 0.12
	)


func _on_sprite_animation_finished() -> void:
	if sprite.animation == "hit":
		is_hurting = false
	elif sprite.animation == "death":
		# Keep the final frame on screen and tint the sprite to show it's dead.
		sprite.frame = sprite.sprite_frames.get_frame_count("death") - 1
		sprite.pause()
		sprite.modulate = Color(0.5, 0.5, 0.5, 1.0)
	

func _on_detect_radius_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and _is_room_active():
		player = body
		
