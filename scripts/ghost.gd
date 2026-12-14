extends CharacterBody2D
class_name Ghost

## Emitted once when this ghost is killed by a hit while it is the green target.
signal died

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var body_collision: CollisionShape2D = $CollisionShape2D

@export_group("Target")
## Whether this ghost is the current green target. Only green ghosts can die.
var is_green := false
var is_dead := false

@export_group("Fireball Attack")
## Projectile fired by red ghosts. Leave empty to disable attacking.
@export var fireball_scene: PackedScene
@export var fireball_damage := 1
@export var fireball_speed := 90.0
@export var fireball_spawn_offset := 12.0
## How long the white flash telegraph lasts before the fireball is fired.
@export var telegraph_time := 0.45
@export var attack_interval_min := 2.5
@export var attack_interval_max := 4.5
@export var first_attack_delay_min := 1.0
@export var first_attack_delay_max := 2.5

var flash_tween: Tween

var _rng := RandomNumberGenerator.new()
var _attack_cooldown := 0.0
var _telegraph_remaining := 0.0

## Where this ghost started and which room it belongs to.
var spawn_position := Vector2.ZERO
var home_room := Vector2i.ZERO
## True while the player is away and this ghost has been reset.
var _room_inactive := false


func _ready() -> void:
	add_to_group("ghost")
	add_to_group("enemy")

	spawn_position = global_position
	home_room = _room_of(global_position)

	# Each ghost needs its own material so a hit flash only affects the ghost
	# that was actually hit.
	if sprite.material:
		sprite.material = sprite.material.duplicate()

	hurtbox.hit_taken.connect(_on_hurtbox_hit_taken)
	_play_idle()

	_rng.randomize()
	_attack_cooldown = _rng.randf_range(first_attack_delay_min, first_attack_delay_max)


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	# Ghosts only act while the camera is framing their room. When the player
	# leaves, cancel any in-progress attack and wait for them to come back.
	if not _is_room_active():
		if not _room_inactive:
			_reset_for_room()
		return
	_room_inactive = false

	# Only red ghosts attack, and they stop as soon as they become the target
	# or die.
	if is_green or fireball_scene == null:
		return

	if _telegraph_remaining > 0.0:
		_telegraph_remaining -= delta
		if _telegraph_remaining <= 0.0:
			_shoot_fireball()
		return

	_attack_cooldown -= delta
	if _attack_cooldown <= 0.0:
		_begin_telegraph()


## Turns this ghost into the green target (or back into a red decoy).
func set_green(value: bool) -> void:
	if is_dead or is_green == value:
		return
	is_green = value

	if is_green:
		_cancel_attack()

	_play_idle()

	# Small pop so the new target is easy to spot.
	sprite.scale = Vector2(1.35, 1.35)
	create_tween().tween_property(sprite, "scale", Vector2.ONE, 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _play_idle() -> void:
	sprite.play("idle_green" if is_green else "idle_red")


func _on_hurtbox_hit_taken(_damage: int, direction: Vector2) -> void:
	if is_dead:
		return

	if is_green:
		die(direction)
	else:
		# Red ghosts are decoys: they react, but cannot be killed.
		bump(direction)


## Shakes and flashes a red ghost that was hit by mistake.
func bump(_direction: Vector2) -> void:
	flash_white()
	Sfx.play("hit", global_position, -8.0, 1.25, true)
	var tween := create_tween()
	tween.tween_property(sprite, "position:x", 2.0, 0.03)
	tween.tween_property(sprite, "position:x", -2.0, 0.03)
	tween.tween_property(sprite, "position:x", 0.0, 0.03)


# --------------------------------------------------
# Fireball attack
# --------------------------------------------------

func _begin_telegraph() -> void:
	_telegraph_remaining = telegraph_time
	telegraph_flash(telegraph_time)


func _shoot_fireball() -> void:
	_schedule_next_attack()

	if not _is_room_active():
		return

	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return

	var aim := player.global_position - global_position
	if aim.is_zero_approx():
		return
	aim = aim.normalized()

	var fireball := fireball_scene.instantiate()
	fireball.position = position + aim * fireball_spawn_offset
	fireball.direction = aim
	fireball.damage = fireball_damage
	fireball.speed = fireball_speed
	get_parent().add_child(fireball)


func _schedule_next_attack() -> void:
	_attack_cooldown = _rng.randf_range(attack_interval_min, attack_interval_max)


func _cancel_attack() -> void:
	_telegraph_remaining = 0.0
	_attack_cooldown = _rng.randf_range(first_attack_delay_min, first_attack_delay_max)

	if flash_tween and flash_tween.is_valid():
		flash_tween.kill()
	var material := sprite.material as ShaderMaterial
	if material:
		material.set_shader_parameter("flash_amount", 0.0)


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


## Resets a still-living ghost when the player leaves its room.
func _reset_for_room() -> void:
	_room_inactive = true
	global_position = spawn_position
	_cancel_attack()


# --------------------------------------------------
# Death
# --------------------------------------------------

## Kills the green ghost: burst, fade out, then free it.
func die(_direction := Vector2.ZERO) -> void:
	if is_dead:
		return

	is_dead = true
	Sfx.play("enemy_death", global_position, -6.0, 0.75, true)
	hurtbox.set_deferred("monitorable", false)
	hurtbox.set_deferred("monitoring", false)
	body_collision.set_deferred("disabled", true)

	sprite.play("death")
	flash_white()

	var tween := create_tween().set_parallel(true)
	tween.tween_property(sprite, "scale", Vector2(1.8, 1.8), 0.25)
	tween.tween_property(sprite, "modulate:a", 0.0, 0.25)
	tween.chain().tween_callback(queue_free)

	died.emit()


# --------------------------------------------------
# Flash
# --------------------------------------------------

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


## Holds the sprite white for `duration`, then fades it back. Used as the
## fireball telegraph so the player can see the attack coming.
func telegraph_flash(duration: float) -> void:
	var material := sprite.material as ShaderMaterial
	if material == null:
		return

	if flash_tween and flash_tween.is_valid():
		flash_tween.kill()
	material.set_shader_parameter("flash_amount", 1.0)
	flash_tween = create_tween()
	flash_tween.tween_interval(maxf(duration - 0.12, 0.0))
	flash_tween.tween_method(
		func(value: float) -> void: material.set_shader_parameter("flash_amount", value),
		1.0, 0.0, 0.12
	)
