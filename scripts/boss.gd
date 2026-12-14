extends CharacterBody2D
class_name Gravekeeper

## The Gravekeeper: a hovering necromancer boss.
##
## Phase one alternates aimed orb bursts and radial volleys. When it drops
## below half health it turns red, attacks faster, and starts summoning
## acolytes that chase the player.

signal defeated

const SHEET = preload("res://assets/enemies/Tiny Enemies Vol1/Necromancer_16x16.png")
const HEART_PICKUP_SCENE := preload("res://scenes/heart_pickup.tscn")

@export_group("Movement")
@export var move_speed := 30.0
## How far the boss may drift from where it was placed.
@export var arena_half_size := Vector2(130.0, 65.0)
## Preferred distance the boss tries to keep from the player.
@export var preferred_distance := 105.0

@export_group("Combat")
## Health fraction that triggers the enraged phase.
@export var phase_two_fraction := 0.5
@export var attack_cooldown_phase_one := 2.1
@export var attack_cooldown_phase_two := 1.35

@export_group("Orb Volley")
@export var orb_scene: PackedScene
@export var orb_damage := 1
@export var aimed_orb_count := 3
@export var aimed_orb_count_enraged := 5
@export var aimed_spread_deg := 15.0
@export var aimed_orb_speed := 82.0
@export var aimed_orb_speed_enraged := 104.0
@export var radial_orb_count := 10
@export var radial_orb_count_enraged := 14
@export var radial_orb_speed := 62.0
@export var radial_orb_speed_enraged := 78.0

@export_group("Summoning")
@export var minion_scene: PackedScene
@export var summon_count := 2
@export var max_minions := 3
@export var summon_offset := 68.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var hitbox: Hitbox = $Hitbox
@onready var health: HealthComponent = $HealthComponent
@onready var body_collision: CollisionShape2D = $CollisionShape2D
@onready var bar_root: Control = $BossHealthBar/Root
@onready var bar: ProgressBar = $BossHealthBar/Root/Panel/Bar

var _spawn_position := Vector2.ZERO
var _home_room := Vector2i.ZERO
var _engaged := false
var _enraged := false
var _dead := false

var _telegraph := 0.0
var _cooldown := 0.0
var _pending_attack := ""
var _pattern := 0

var _minions: Array[Node] = []
var _flash_tween: Tween
var _bar_tween: Tween
var _rng := RandomNumberGenerator.new()

var _sprite_base_position := Vector2.ZERO
var _sprite_base_scale := Vector2.ONE
var _bob_time := 0.0


func _ready() -> void:
	add_to_group("boss")
	add_to_group("enemy")

	_spawn_position = global_position
	_home_room = _room_of(global_position)
	_sprite_base_position = sprite.position
	_sprite_base_scale = sprite.scale

	if sprite.material:
		sprite.material = sprite.material.duplicate()

	_build_frames()
	sprite.play("idle")
	sprite.animation_finished.connect(_on_animation_finished)

	hurtbox.hit_taken.connect(_on_hit)
	health.health_changed.connect(_on_health_changed)
	health.health_depleted.connect(die)

	bar.max_value = health.max_health
	bar.value = health.health
	_set_bar_color(Color(0.38, 0.78, 0.52))
	bar_root.visible = false

	_rng.randomize()


func _physics_process(delta: float) -> void:
	if _dead or health.health <= 0:
		return

	# The boss sleeps until the camera is framing its arena. Leaving the room
	# resets the fight, just like the smaller enemies.
	if not _is_room_active():
		if _engaged:
			_reset_for_room()
		return

	if not _engaged:
		_engage()

	_face_player()
	_bob(delta)

	if _telegraph > 0.0:
		_telegraph -= delta
		_drift(delta, 0.25)
		if _telegraph <= 0.0:
			_execute_attack()
		return

	_drift(delta, 1.0)
	_cooldown -= delta
	if _cooldown <= 0.0:
		_begin_attack()


# --------------------------------------------------
# Health and phases
# --------------------------------------------------

func _on_health_changed(_amount: int) -> void:
	bar.value = health.health

	if _dead or health.health <= 0:
		return

	if not _enraged and health.health <= health.max_health * phase_two_fraction:
		_enter_phase_two()


func _enter_phase_two() -> void:
	_enraged = true
	sprite.play("idle_enraged")
	_set_bar_color(Color(0.94, 0.27, 0.27))
	Sfx.play("boss_enrage", global_position, -4.0, 1.0, true)

	# A short, readable pause, then an immediate ring of orbs.
	_cooldown = 0.0
	_pending_attack = "radial"
	_telegraph = 0.85
	_telegraph_flash(_telegraph)


func _on_hit(_damage: int, _direction: Vector2) -> void:
	if _dead:
		return

	_flash_white(0.12)
	Sfx.play("heavy_hit", global_position, -6.0, 0.85, true)


func die() -> void:
	if _dead:
		return

	_dead = true
	_engaged = false
	_telegraph = 0.0
	_pending_attack = ""
	velocity = Vector2.ZERO
	Sfx.play("boss_death", global_position, -3.0, 1.0, true)

	hurtbox.set_deferred("monitoring", false)
	hurtbox.set_deferred("monitorable", false)
	hitbox.set_deferred("monitoring", false)
	body_collision.set_deferred("disabled", true)

	_clear_minions()
	_clear_orbs()
	sprite.play("death")

	var tween := create_tween()
	tween.tween_interval(0.45)
	tween.tween_property(sprite, "modulate:a", 0.0, 0.5)
	tween.tween_callback(_finish_death)

	_hide_bar(0.9)
	_drop_reward()
	defeated.emit()


func _finish_death() -> void:
	bar_root.visible = false
	queue_free()


func _drop_reward() -> void:
	# Drop two hearts so the player can recover after the fight.
	for i in 2:
		var heart := HEART_PICKUP_SCENE.instantiate()
		get_parent().add_child(heart)
		heart.global_position = global_position + Vector2(-14.0 + 28.0 * i, 12.0)


# --------------------------------------------------
# Attacks
# --------------------------------------------------

func _begin_attack() -> void:
	_pattern += 1

	var can_summon := _enraged and minion_scene != null and _living_minion_count() < max_minions
	if can_summon and _pattern % 4 == 0:
		_pending_attack = "summon"
		_telegraph = 0.85
	elif _pattern % 3 == 0:
		_pending_attack = "radial"
		_telegraph = 0.8
	else:
		_pending_attack = "aimed"
		_telegraph = 0.55

	_telegraph_flash(_telegraph)


func _execute_attack() -> void:
	_telegraph = 0.0

	if _dead or not _is_room_active():
		return

	match _pending_attack:
		"aimed":
			_fire_aimed_volley()
		"radial":
			_fire_radial_volley()
		"summon":
			_summon_acolytes()

	_pending_attack = ""
	_cooldown = attack_cooldown_phase_two if _enraged else attack_cooldown_phase_one


func _fire_aimed_volley() -> void:
	var player := _player_or_null()
	if player == null:
		return

	var aim := (player.global_position - _muzzle_position()).normalized()
	if aim.is_zero_approx():
		return

	var count := aimed_orb_count_enraged if _enraged else aimed_orb_count
	var spread := deg_to_rad(aimed_spread_deg)
	var speed := aimed_orb_speed_enraged if _enraged else aimed_orb_speed

	for i in count:
		var offset := 0.0
		if count > 1:
			offset = (float(i) / float(count - 1) - 0.5) * 2.0 * spread
		_spawn_orb(aim.rotated(offset), speed)


func _fire_radial_volley() -> void:
	var count := radial_orb_count_enraged if _enraged else radial_orb_count
	var speed := radial_orb_speed_enraged if _enraged else radial_orb_speed
	var start_angle := _rng.randf_range(0.0, TAU)

	for i in count:
		var direction := Vector2.RIGHT.rotated(start_angle + TAU * float(i) / float(count))
		_spawn_orb(direction, speed)


func _summon_acolytes() -> void:
	if minion_scene == null:
		return

	var open_slots := max_minions - _living_minion_count()
	var count := mini(summon_count, open_slots)
	if count <= 0:
		return

	for i in count:
		var minion := minion_scene.instantiate()
		get_parent().add_child(minion)

		var offset := 0.0
		if count > 1:
			offset = -summon_offset + (summon_offset * 2.0) * float(i) / float(count - 1)
		minion.global_position = _spawn_position + Vector2(offset, 12.0)
		minion.scale = Vector2(0.25, 0.25)
		minion.modulate.a = 0.0

		var tween := create_tween().set_parallel(true)
		tween.tween_property(minion, "scale", Vector2.ONE, 0.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(minion, "modulate:a", 1.0, 0.2)

		_minions.append(minion)


func _spawn_orb(direction: Vector2, speed: float) -> void:
	if orb_scene == null:
		return

	var orb := orb_scene.instantiate()
	orb.direction = direction.normalized()
	orb.speed = speed
	orb.damage = orb_damage
	get_parent().add_child(orb)
	orb.global_position = _muzzle_position() + direction.normalized() * 18.0


func _muzzle_position() -> Vector2:
	return global_position + Vector2(0.0, -28.0)


# --------------------------------------------------
# Movement
# --------------------------------------------------

func _drift(delta: float, speed_multiplier: float) -> void:
	var target := _spawn_position
	var player := _player_or_null()

	if player:
		var to_player := player.global_position - global_position
		var distance := to_player.length()
		var direction := to_player.normalized()

		if distance > preferred_distance + 20.0:
			target = global_position + direction * 60.0
		elif distance < preferred_distance - 20.0:
			target = global_position - direction * 60.0
		else:
			target = global_position + direction.orthogonal() * sin(_bob_time * 0.9) * 24.0

	target.x = clampf(
		target.x,
		_spawn_position.x - arena_half_size.x,
		_spawn_position.x + arena_half_size.x
	)
	target.y = clampf(
		target.y,
		_spawn_position.y - arena_half_size.y,
		_spawn_position.y + arena_half_size.y
	)

	var to_target := target - global_position
	if to_target.length() > 2.0:
		velocity = to_target.normalized() * move_speed * speed_multiplier
	else:
		velocity = Vector2.ZERO

	move_and_slide()

	# move_and_slide() can push the boss onto a wall; keep it in the arena.
	global_position.x = clampf(
		global_position.x,
		_spawn_position.x - arena_half_size.x,
		_spawn_position.x + arena_half_size.x
	)
	global_position.y = clampf(
		global_position.y,
		_spawn_position.y - arena_half_size.y,
		_spawn_position.y + arena_half_size.y
	)


func _bob(delta: float) -> void:
	_bob_time += delta
	sprite.position = _sprite_base_position + Vector2(0.0, sin(_bob_time * 2.2) * 1.5)


func _face_player() -> void:
	var player := _player_or_null()
	if player:
		sprite.flip_h = player.global_position.x < global_position.x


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
	_cooldown = 1.6
	_pattern = 0
	sprite.play("spawn")
	_show_bar()


func _reset_for_room() -> void:
	_engaged = false
	_enraged = false
	_telegraph = 0.0
	_pending_attack = ""
	_pattern = 0
	_cooldown = 1.6

	global_position = _spawn_position
	velocity = Vector2.ZERO

	_clear_minions()
	_clear_orbs()
	health.reset()

	sprite.modulate = Color.WHITE
	sprite.scale = _sprite_base_scale
	sprite.position = _sprite_base_position
	sprite.play("idle")

	_set_bar_color(Color(0.38, 0.78, 0.52))
	_hide_bar(0.0)


# --------------------------------------------------
# Helpers
# --------------------------------------------------

func _player_or_null() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D


func _living_minion_count() -> int:
	var count := 0
	for minion in _minions:
		if is_instance_valid(minion):
			count += 1
	return count


func _clear_minions() -> void:
	for minion in _minions:
		if is_instance_valid(minion):
			minion.queue_free()
	_minions.clear()


func _clear_orbs() -> void:
	for orb in get_tree().get_nodes_in_group("necro_orb"):
		if is_instance_valid(orb):
			orb.queue_free()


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
# Flash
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


func _telegraph_flash(duration: float) -> void:
	var material := sprite.material as ShaderMaterial
	if material == null:
		return

	material.set_shader_parameter(
		"flash_color",
		Color(1.0, 0.32, 0.32) if _enraged else Color(0.55, 1.0, 0.68)
	)

	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	material.set_shader_parameter("flash_amount", 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_interval(maxf(duration - 0.1, 0.0))
	_flash_tween.tween_method(
		func(value: float) -> void: material.set_shader_parameter("flash_amount", value),
		1.0, 0.0, 0.1
	)


# --------------------------------------------------
# Animation
# --------------------------------------------------

func _on_animation_finished() -> void:
	if sprite.animation == "spawn":
		sprite.play("idle_enraged" if _enraged else "idle")


func _build_frames() -> void:
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")

	# Purple idle loop.
	_add_animation(frames, "idle", 16, 0, 8, 6.0, true)
	# Red idle loop used once the boss is enraged.
	_add_animation(frames, "idle_enraged", 80, 0, 8, 8.0, true)
	# Rising out of the ground when the fight starts.
	_add_animation(frames, "spawn", 16, 192, 4, 8.0, false, true)
	# Sinking back into the ground on death.
	_add_animation(frames, "death", 16, 192, 4, 7.0, false)

	sprite.sprite_frames = frames


func _add_animation(
	frames: SpriteFrames,
	animation_name: StringName,
	y: int,
	start_x: int,
	count: int,
	speed: float,
	loop: bool,
	reverse := false
) -> void:
	frames.add_animation(animation_name)
	frames.set_animation_speed(animation_name, speed)
	frames.set_animation_loop(animation_name, loop)

	for i in count:
		var frame_index := count - 1 - i if reverse else i
		var texture := AtlasTexture.new()
		texture.atlas = SHEET
		texture.region = Rect2(start_x + frame_index * 16, y, 16, 16)
		frames.add_frame(animation_name, texture)
