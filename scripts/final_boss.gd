extends CharacterBody2D

## The Blue Boxer: the final challenger that steps in after the Gravekeeper
## falls. He has no projectiles - he shuffles around the arena, works his way
## to the player's right side, and throws ordinary jabs and heavy punches.

signal defeated

const HEART_PICKUP_SCENE := preload("res://scenes/heart_pickup.tscn")

const TEX_IDLE := preload("res://assets/enemies/final_boss/Fighting Static Blue Idle.png")
const TEX_GUARD := preload("res://assets/enemies/final_boss/Fighting Static Blue Guard.png")
const TEX_JAB := preload("res://assets/enemies/final_boss/Fighting Static Blue Front P.png")
const TEX_STRONG_1 := preload("res://assets/enemies/final_boss/Fighting Static Blue Strong P1.png")
const TEX_STRONG_2 := preload("res://assets/enemies/final_boss/Fighting Static Blue Strong P2.png")
const TEX_HURT := preload("res://assets/enemies/final_boss/Fighting Static Blue Damage.png")
const TEX_KO_1 := preload("res://assets/enemies/final_boss/Fighting Static Blue KO1.png")
const TEX_KO_2 := preload("res://assets/enemies/final_boss/Fighting Static Blue KO2.png")

enum Attack {
	NONE,
	WINDUP,
	ACTIVE,
	RECOVER,
}

@export_group("Movement")
## How far to the player's right the boxer tries to stand.
@export var stand_off_distance := 38.0
## How fast he shuffles around the arena.
@export var move_speed := 62.0

@export_group("Punching")
## Horizontal distance at which he starts a punch.
@export var punch_trigger_range := 52.0
## Vertical tolerance for throwing a punch.
@export var punch_trigger_height := 20.0
@export var jab_windup := 0.22
@export var jab_active := 0.16
@export var jab_recover := 0.22
@export var jab_damage := 1
## Every Nth punch is a heavy punch.
@export var strong_every := 4
@export var strong_windup := 0.42
@export var strong_active := 0.2
@export var strong_recover := 0.38
@export var strong_damage := 2
## Rest between punches.
@export var punch_cooldown := 0.55

@export_group("Hitbox")
## How far in front of his feet the punch hitbox sits.
@export var punch_reach := 26.0
## Height of the punch hitbox relative to his feet.
@export var punch_height := -3.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var hitbox: Hitbox = $Hitbox
@onready var health: HealthComponent = $HealthComponent
@onready var body_collision: CollisionShape2D = $CollisionShape2D
@onready var bar_root: Control = $BossHealthBar/Root
@onready var bar: ProgressBar = $BossHealthBar/Root/Panel/Bar

var _spawn_position := Vector2.ZERO
var _home_room := Vector2i.ZERO
var _sprite_base_position := Vector2.ZERO
var _sprite_base_scale := Vector2.ONE

var _engaged := false
var _dead := false
var _angry := false

var _attack := Attack.NONE
var _attack_timer := 0.0
var _cooldown := 0.6
var _punch_count := 0
var _strong_punch := false
var _hurt_time := 0.0
var _bob_time := 0.0
var _facing := 1.0

var _base_move_speed := 0.0
var _base_punch_cooldown := 0.0

var _flash_tween: Tween
var _bar_tween: Tween


func _ready() -> void:
	add_to_group("boss")
	add_to_group("enemy")

	_spawn_position = global_position
	_home_room = _room_of(global_position)
	_sprite_base_position = sprite.position
	_sprite_base_scale = sprite.scale
	_base_move_speed = move_speed
	_base_punch_cooldown = punch_cooldown

	if sprite.material:
		sprite.material = sprite.material.duplicate()

	_build_frames()
	sprite.play("idle")

	hurtbox.hit_taken.connect(_on_hit)
	health.health_changed.connect(_on_health_changed)
	health.health_depleted.connect(die)

	bar.max_value = health.max_health
	bar.value = health.health
	bar_root.visible = false

	hitbox.monitoring = false
	_play_intro()


func _physics_process(delta: float) -> void:
	if _dead or health.health <= 0:
		return

	# Wait until the camera is framing his room, and reset if the player leaves.
	if not _is_room_active():
		if _engaged:
			_reset_for_room()
		return

	if not _engaged:
		_engage()

	_face_player()
	_animate(delta)

	_cooldown = maxf(_cooldown - delta, 0.0)

	if _hurt_time > 0.0:
		_hurt_time = maxf(_hurt_time - delta, 0.0)
		if _hurt_time <= 0.0 and _attack == Attack.NONE:
			sprite.play("idle")

	match _attack:
		Attack.WINDUP:
			_tick_attack(delta)
			# Step into the punch so a retreating player cannot make him whiff.
			_move(delta, 0.6)
		Attack.RECOVER:
			_tick_attack(delta)
			_move(delta, 0.2)
		Attack.ACTIVE:
			_tick_attack(delta)
			_move(delta, 0.0)
		Attack.NONE:
			_move(delta, 1.0)
			if _can_punch():
				_begin_punch()


# --------------------------------------------------
# Intro and presentation
# --------------------------------------------------

## Fades and scales the challenger into the arena.
func _play_intro() -> void:
	sprite.modulate.a = 0.0
	sprite.scale = _sprite_base_scale * 0.65

	var tween := create_tween().set_parallel(true)
	tween.tween_property(sprite, "modulate:a", 1.0, 0.35)
	tween.tween_property(sprite, "scale", _sprite_base_scale, 0.42) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(_flash_white.bind(0.12))


func _animate(delta: float) -> void:
	_bob_time += delta

	var bounce := 0.0
	if velocity.length_squared() > 4.0:
		bounce = absf(sin(_bob_time * 9.0)) * 1.4

	sprite.position = _sprite_base_position + Vector2(
		0.0,
		sin(_bob_time * 2.2) * 0.7 + bounce
	)


# --------------------------------------------------
# Movement
# --------------------------------------------------

## Walks toward the spot just to the player's right. A speed multiplier of zero
## keeps him planted while a punch is active.
func _move(_delta: float, speed_multiplier: float) -> void:
	var player := _player_or_null()
	if player == null or speed_multiplier <= 0.0:
		velocity = Vector2.ZERO
		return

	var target := player.global_position + Vector2(stand_off_distance, 0.0)

	# If the player has slipped past him, route above them rather than shoving
	# straight through their body to get back to the right side.
	if global_position.x < player.global_position.x - 2.0:
		target.y -= 28.0

	var to_target := target - global_position

	if to_target.length() > 3.0:
		velocity = to_target.normalized() * move_speed * speed_multiplier
	else:
		velocity = Vector2.ZERO

	move_and_slide()


func _face_player() -> void:
	var player := _player_or_null()
	if player == null:
		return

	# Keep the punch committed to the direction it started in.
	if _attack != Attack.NONE:
		return

	_facing = 1.0 if player.global_position.x >= global_position.x else -1.0
	sprite.flip_h = _facing < 0.0
	hitbox.position = Vector2(punch_reach * _facing, punch_height)


# --------------------------------------------------
# Punching
# --------------------------------------------------

func _can_punch() -> bool:
	var player := _player_or_null()
	if player == null or _cooldown > 0.0:
		return false

	var offset := player.global_position - global_position
	return absf(offset.x) <= punch_trigger_range \
		and absf(offset.y) <= punch_trigger_height


func _begin_punch() -> void:
	_punch_count += 1
	_strong_punch = strong_every > 0 and _punch_count % strong_every == 0

	_attack = Attack.WINDUP
	_attack_timer = strong_windup if _strong_punch else jab_windup
	sprite.play("windup")


func _tick_attack(delta: float) -> void:
	_attack_timer -= delta
	if _attack_timer > 0.0:
		return

	match _attack:
		Attack.WINDUP:
			_start_punch()
		Attack.ACTIVE:
			_end_punch()
		Attack.RECOVER:
			_finish_attack()


func _start_punch() -> void:
	_attack = Attack.ACTIVE
	_attack_timer = strong_active if _strong_punch else jab_active

	hitbox.damage = strong_damage if _strong_punch else jab_damage
	hitbox.monitoring = true
	sprite.play("strong" if _strong_punch else "jab")

	Sfx.play(
		"punch_swing",
		global_position,
		-4.0,
		0.82 if _strong_punch else 1.12,
		true
	)


func _end_punch() -> void:
	hitbox.monitoring = false
	_attack = Attack.RECOVER
	_attack_timer = strong_recover if _strong_punch else jab_recover


func _finish_attack() -> void:
	hitbox.monitoring = false
	_attack = Attack.NONE
	_attack_timer = 0.0
	_cooldown = punch_cooldown + (0.15 if _strong_punch else 0.0)
	sprite.play("idle")


# --------------------------------------------------
# Health and reactions
# --------------------------------------------------

func _on_health_changed(_amount: int) -> void:
	bar.value = health.health

	if _dead:
		return

	if not _angry and health.health <= health.max_health / 2:
		_enter_angry_phase()


func _enter_angry_phase() -> void:
	_angry = true
	move_speed = _base_move_speed * 1.25
	punch_cooldown = maxf(_base_punch_cooldown - 0.15, 0.25)
	Sfx.play("boss_enrage", global_position, -4.0, 1.0, true)
	_flash_white(0.18)
	_set_bar_color(Color(0.96, 0.45, 0.32))


func _on_hit(_damage: int, _direction: Vector2) -> void:
	if _dead:
		return

	_flash_white(0.1)
	Sfx.play("hit", global_position, -8.0, 0.9, true)

	# Recoil visually while idle, but never let hit-stun cancel a punch.
	if _attack == Attack.NONE:
		_hurt_time = 0.16
		sprite.play("hurt")


func die() -> void:
	if _dead:
		return

	_dead = true
	_engaged = false
	_attack = Attack.NONE
	_attack_timer = 0.0
	_hurt_time = 0.0
	velocity = Vector2.ZERO

	Sfx.play("boss_death", global_position, -3.0, 1.0, true)

	hitbox.set_deferred("monitoring", false)
	hurtbox.set_deferred("monitoring", false)
	hurtbox.set_deferred("monitorable", false)
	body_collision.set_deferred("disabled", true)

	sprite.modulate = Color.WHITE
	sprite.play("ko")

	var tween := create_tween()
	tween.tween_interval(0.9)
	tween.tween_property(sprite, "modulate:a", 0.0, 0.6)
	tween.tween_callback(queue_free)

	_hide_bar(0.2)
	_drop_reward()
	defeated.emit()


func _drop_reward() -> void:
	for i in 2:
		var heart := HEART_PICKUP_SCENE.instantiate()
		get_parent().add_child(heart)
		heart.global_position = global_position + Vector2(-14.0 + 28.0 * i, 6.0)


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


func _engage() -> void:
	_engaged = true
	_cooldown = 0.9
	_punch_count = 0
	_show_bar()


func _reset_for_room() -> void:
	_engaged = false
	_angry = false
	_attack = Attack.NONE
	_attack_timer = 0.0
	_hurt_time = 0.0
	_punch_count = 0
	_strong_punch = false
	_cooldown = 0.9

	move_speed = _base_move_speed
	punch_cooldown = _base_punch_cooldown

	global_position = _spawn_position
	velocity = Vector2.ZERO

	hitbox.set_deferred("monitoring", false)
	health.reset()

	sprite.modulate = Color.WHITE
	sprite.position = _sprite_base_position
	sprite.scale = _sprite_base_scale
	sprite.play("idle")

	_set_bar_color(Color(0.3, 0.56, 0.96))
	_hide_bar(0.0)


# --------------------------------------------------
# Helpers
# --------------------------------------------------

func _player_or_null() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D


func _set_bar_color(color: Color) -> void:
	var style := bar.get_theme_stylebox("fill").duplicate()
	if style is StyleBoxFlat:
		style.bg_color = color
		bar.add_theme_stylebox_override("fill", style)


func _show_bar() -> void:
	bar.value = health.health
	bar_root.visible = true
	bar_root.modulate.a = 0.0

	if _bar_tween and _bar_tween.is_valid():
		_bar_tween.kill()
	_bar_tween = create_tween()
	_bar_tween.tween_property(bar_root, "modulate:a", 1.0, 0.35)


func _hide_bar(delay: float) -> void:
	if _bar_tween and _bar_tween.is_valid():
		_bar_tween.kill()

	_bar_tween = create_tween()
	if delay > 0.0:
		_bar_tween.tween_interval(delay)
	_bar_tween.tween_property(bar_root, "modulate:a", 0.0, 0.3)
	_bar_tween.tween_callback(func() -> void: bar_root.visible = false)


# --------------------------------------------------
# Flash and animation
# --------------------------------------------------

func _flash_white(duration: float) -> void:
	var material := sprite.material as ShaderMaterial
	if material == null:
		return

	material.set_shader_parameter("flash_color", Color.WHITE)

	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	material.set_shader_parameter("flash_amount", 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_method(
		func(value: float) -> void: material.set_shader_parameter("flash_amount", value),
		1.0, 0.0, duration
	)


func _build_frames() -> void:
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")

	_add_animation(frames, &"idle", [TEX_IDLE], 1.0, true)
	_add_animation(frames, &"windup", [TEX_GUARD], 1.0, true)
	_add_animation(frames, &"jab", [TEX_JAB], 12.0, false)
	_add_animation(frames, &"strong", [TEX_STRONG_1, TEX_STRONG_2], 12.0, false)
	_add_animation(frames, &"hurt", [TEX_HURT], 12.0, false)
	_add_animation(frames, &"ko", [TEX_KO_1, TEX_KO_2], 6.0, false)

	sprite.sprite_frames = frames


func _add_animation(
	frames: SpriteFrames,
	animation_name: StringName,
	textures: Array,
	speed: float,
	loop: bool
) -> void:
	frames.add_animation(animation_name)
	frames.set_animation_speed(animation_name, speed)
	frames.set_animation_loop(animation_name, loop)

	for texture in textures:
		frames.add_frame(animation_name, texture)
