extends CharacterBody2D
class_name TideToad

## A blue toad that hops toward the player and mixes up two attacks:
## it either spits a water pellet or lunges in a short dash.
##
## This is a regular enemy (40 HP), not a boss.

const SHEET = preload("res://assets/enemies/Tiny Enemies Vol1/Toad_16x16.png")
const WATER_PELLET_SCENE := preload("res://scenes/water_pellet.tscn")

const STATE_IDLE := 0
const STATE_TELEGRAPH := 1
const STATE_DASH := 2
const STATE_RECOVER := 3

@export_group("Movement")
## Speed while hopping toward the player.
@export var hop_speed := 34.0
## It stops closing in once it is this close.
@export var preferred_distance := 62.0
## It only starts an attack when the player is within this distance.
@export var engage_range := 220.0

@export_group("Water Pellet")
@export var pellet_damage := 1
@export var pellet_speed := 120.0
@export var pellet_spawn_offset := 14.0

@export_group("Dash")
@export var dash_speed := 185.0
@export var dash_duration := 0.28
@export var dash_recovery := 0.45

@export_group("Timing")
## How long the flash/squash warning lasts before an attack.
@export var telegraph_time := 0.45
@export var attack_cooldown_min := 1.4
@export var attack_cooldown_max := 2.4
@export var first_attack_delay_min := 0.8
@export var first_attack_delay_max := 1.4
## Chance the next attack is a pellet instead of a dash.
@export var pellet_chance := 0.5

@export_group("Feel")
@export var knockback_force := 240.0
@export var knockback_decay := 900.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var hitbox: Hitbox = $Hitbox
@onready var health: HealthComponent = $HealthComponent
@onready var body_collision: CollisionShape2D = $CollisionShape2D

var _spawn_position := Vector2.ZERO
var _home_room := Vector2i.ZERO
var _room_inactive := false

var _state := STATE_IDLE
var _state_timer := 0.0
var _attack_cooldown := 0.0
var _pending_attack := ""
var _last_attack := ""
var _dash_direction := Vector2.ZERO
var _facing := Vector2.DOWN

var _knockback := Vector2.ZERO
var _dead := false
var _sprite_base_scale := Vector2.ONE
var _flash_tween: Tween
var _squash_tween: Tween
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("enemy")
	add_to_group("tide_toad")

	_spawn_position = global_position
	_home_room = _room_of(global_position)
	_sprite_base_scale = sprite.scale

	# Each toad needs its own material so a hit flash only affects this body.
	if sprite.material:
		sprite.material = sprite.material.duplicate()

	_build_frames()
	_play_idle()

	hurtbox.hit_taken.connect(_on_hit)
	health.health_depleted.connect(die)

	_rng.randomize()
	_attack_cooldown = _rng.randf_range(first_attack_delay_min, first_attack_delay_max)


func _physics_process(delta: float) -> void:
	if _dead:
		return

	# Like the other enemies, the toad sleeps while the camera is in another
	# room and resets when the player comes back.
	if not _is_room_active():
		if not _room_inactive:
			_reset_for_room()
		return
	_room_inactive = false

	var player := _player_or_null()
	var to_player := Vector2.ZERO
	if player:
		to_player = player.global_position - global_position

	var movement := Vector2.ZERO

	match _state:
		STATE_IDLE:
			if player and to_player.length() > preferred_distance:
				movement = to_player.normalized() * hop_speed

			_attack_cooldown -= delta
			if _attack_cooldown <= 0.0 and player and to_player.length() <= engage_range:
				_begin_attack()
		STATE_TELEGRAPH:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_execute_attack(player)
		STATE_DASH:
			movement = _dash_direction * dash_speed
			_state_timer -= delta
			if _state_timer <= 0.0:
				_enter_recover(dash_recovery)
		STATE_RECOVER:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = STATE_IDLE
				_attack_cooldown = _rng.randf_range(attack_cooldown_min, attack_cooldown_max)

	# Keep facing the player while hopping or charging; freeze the facing during
	# the telegraph and dash so the lunge commits to one direction.
	if _state == STATE_DASH:
		_facing = _dash_direction
	elif to_player.length() > 0.01:
		_facing = to_player.normalized()

	velocity = movement + _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, knockback_decay * delta)

	_animate(movement)
	move_and_slide()


# --------------------------------------------------
# Attacks
# --------------------------------------------------

func _begin_attack() -> void:
	_pending_attack = "pellet" if _rng.randf() < pellet_chance else "dash"

	# Nudge away from repeating the same attack too many times.
	if _pending_attack == _last_attack and _rng.randf() < 0.35:
		_pending_attack = "dash" if _pending_attack == "pellet" else "pellet"
	_last_attack = _pending_attack

	_state = STATE_TELEGRAPH
	_state_timer = telegraph_time

	if _pending_attack == "pellet":
		_telegraph_flash(Color(0.45, 0.9, 1.0))
		_squash_sprite(Vector2(1.12, 0.82))
	else:
		_telegraph_flash(Color(1.0, 1.0, 1.0))
		_squash_sprite(Vector2(1.22, 0.68))


func _execute_attack(player: Node2D) -> void:
	if _dead or not _is_room_active():
		_enter_recover(0.25)
		return

	if _pending_attack == "pellet":
		_spit_pellet(player)
		_enter_recover(0.35)
	else:
		var aim := _facing
		if player:
			aim = player.global_position - global_position
		if aim.length() < 0.001:
			aim = _facing
		_dash_direction = aim.normalized()
		_state = STATE_DASH
		_state_timer = dash_duration
		_restore_sprite_scale(0.08)


func _spit_pellet(player: Node2D) -> void:
	var aim := _facing
	if player:
		aim = (player.global_position + Vector2(0.0, -8.0)) - global_position
	if aim.is_zero_approx():
		return

	var pellet := WATER_PELLET_SCENE.instantiate()
	pellet.direction = aim.normalized()
	pellet.damage = pellet_damage
	pellet.speed = pellet_speed
	get_parent().add_child(pellet)
	pellet.global_position = global_position + Vector2(0.0, -10.0) + aim.normalized() * pellet_spawn_offset


func _enter_recover(duration: float) -> void:
	_state = STATE_RECOVER
	_state_timer = duration
	_restore_sprite_scale(0.1)


func _on_hit(_damage: int, direction: Vector2) -> void:
	if _dead:
		return

	_knockback = direction * knockback_force
	_flash_white(0.12)
	Sfx.play("hit", global_position, -7.0, 0.9, true)

	# A solid hit staggers the toad out of its wind-up or lunge.
	if _state == STATE_TELEGRAPH or _state == STATE_DASH:
		_enter_recover(0.3)
		_attack_cooldown = maxf(_attack_cooldown, _rng.randf_range(0.6, 1.0))


# --------------------------------------------------
# Animation
# --------------------------------------------------

func _animate(movement: Vector2) -> void:
	if absf(_facing.x) > 0.05:
		sprite.flip_h = _facing.x < 0.0

	var moving := movement.length() > 1.0
	var facing_away := _facing.y < -0.35 and absf(_facing.x) < 0.75

	if moving:
		sprite.play("walk_back" if facing_away else "walk_front")
	else:
		sprite.play("idle_back" if facing_away else "idle_front")

	sprite.speed_scale = 1.8 if _state == STATE_DASH else 1.0


func _play_idle() -> void:
	sprite.speed_scale = 1.0
	sprite.play("idle_front")


func _build_frames() -> void:
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")

	# Blue toad: bands 1-4 of the sheet are the front/back idle and walk cycles.
	_add_animation(frames, "idle_front", 16, 8, 6.0, true)
	_add_animation(frames, "walk_front", 32, 8, 10.0, true)
	_add_animation(frames, "idle_back", 48, 8, 6.0, true)
	_add_animation(frames, "walk_back", 64, 8, 10.0, true)

	sprite.sprite_frames = frames


func _add_animation(
	frames: SpriteFrames,
	animation_name: StringName,
	y: int,
	count: int,
	speed: float,
	loop: bool
) -> void:
	frames.add_animation(animation_name)
	frames.set_animation_speed(animation_name, speed)
	frames.set_animation_loop(animation_name, loop)

	for i in count:
		var texture := AtlasTexture.new()
		texture.atlas = SHEET
		texture.region = Rect2(i * 16, y, 16, 16)
		frames.add_frame(animation_name, texture)


func _squash_sprite(target: Vector2) -> void:
	if _squash_tween and _squash_tween.is_valid():
		_squash_tween.kill()
	_squash_tween = create_tween()
	_squash_tween.tween_property(
		sprite, "scale", _sprite_base_scale * target, 0.12
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _restore_sprite_scale(duration: float) -> void:
	if _squash_tween and _squash_tween.is_valid():
		_squash_tween.kill()

	if duration <= 0.0:
		sprite.scale = _sprite_base_scale
		return

	_squash_tween = create_tween()
	_squash_tween.tween_property(sprite, "scale", _sprite_base_scale, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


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
	return camera.current_screen == _home_room


func _reset_for_room() -> void:
	_room_inactive = true
	global_position = _spawn_position
	velocity = Vector2.ZERO
	_knockback = Vector2.ZERO

	_state = STATE_IDLE
	_state_timer = 0.0
	_pending_attack = ""
	_dash_direction = Vector2.ZERO
	_attack_cooldown = _rng.randf_range(first_attack_delay_min, first_attack_delay_max)

	health.reset()
	_clear_flash()
	_clear_pellets()

	sprite.modulate = Color.WHITE
	sprite.flip_h = false
	_restore_sprite_scale(0.0)
	_play_idle()


func _clear_pellets() -> void:
	for pellet in get_tree().get_nodes_in_group("water_pellet"):
		if is_instance_valid(pellet):
			pellet.queue_free()


# --------------------------------------------------
# Death
# --------------------------------------------------

func die() -> void:
	if _dead:
		return

	_dead = true
	_state = STATE_IDLE
	velocity = Vector2.ZERO
	_knockback = Vector2.ZERO
	Sfx.play("squelch", global_position, -6.0, 0.95, true)

	hitbox.set_deferred("monitoring", false)
	hurtbox.set_deferred("monitoring", false)
	hurtbox.set_deferred("monitorable", false)
	body_collision.set_deferred("disabled", true)

	if _squash_tween and _squash_tween.is_valid():
		_squash_tween.kill()
	_clear_flash()
	sprite.stop()

	var tween := create_tween().set_parallel(true)
	tween.tween_property(sprite, "scale", _sprite_base_scale * Vector2(1.3, 0.12), 0.18)
	tween.tween_property(sprite, "modulate:a", 0.0, 0.35)
	tween.chain().tween_callback(queue_free)


# --------------------------------------------------
# Flash
# --------------------------------------------------

func _player_or_null() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D


func _flash_white(duration: float) -> void:
	var material := sprite.material as ShaderMaterial
	if material == null:
		return

	material.set_shader_parameter("flash_color", Color.WHITE)
	_flash(material, duration)


func _telegraph_flash(color: Color) -> void:
	var material := sprite.material as ShaderMaterial
	if material == null:
		return

	material.set_shader_parameter("flash_color", color)
	_flash(material, telegraph_time)


func _flash(material: ShaderMaterial, duration: float) -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()

	material.set_shader_parameter("flash_amount", 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_interval(maxf(duration - 0.12, 0.0))
	_flash_tween.tween_method(
		func(value: float) -> void: material.set_shader_parameter("flash_amount", value),
		1.0, 0.0, 0.12
	)


func _clear_flash() -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	var material := sprite.material as ShaderMaterial
	if material:
		material.set_shader_parameter("flash_amount", 0.0)
