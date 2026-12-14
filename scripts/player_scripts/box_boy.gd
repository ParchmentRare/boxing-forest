extends CharacterBody2D

const GAME_OVER_SCENE := preload("res://scenes/game_over.tscn")

## Water and ice tiles used by the ice dash.
const WATER_TILES: Array[Vector2i] = [Vector2i(7, 30), Vector2i(7, 31)]
const ICE_TILE := Vector2i(14, 30)

@export var stats: Stats

@onready var sprite: AnimatedSprite2D =  $PlayerSprite
@onready var attack_sprite: AnimatedSprite2D = $Combat/Hitbox/AttackWind
@onready var fire_particles: CPUParticles2D = $Combat/Hitbox/FireParticles
@onready var hitbox: Hitbox = $Combat/Hitbox
@onready var hurtbox: Hurtbox = $Combat/Hurtbox
@onready var health: HealthComponent = $Combat/HealthComponent
@onready var dash_particles: CPUParticles2D = $DashParticles

## How hard the player is pushed away from a hit source.
@export var knockback_force := 260.0
## How quickly knockback fades, in pixels per second squared.
@export var knockback_decay := 900.0
## How long the player is immune after taking a hit.
@export var invulnerability_time := 0.7
## How far around the player water freezes while dashing, in pixels.
@export var freeze_radius := 48.0
## Dash speed and duration. At the defaults the dash covers ~83 pixels.
@export var dash_speed := 520.0
@export var dash_duration := 0.16
@export var dash_cooldown := 0.45
## Time between footstep sounds while walking, in seconds.
@export var footstep_interval := 0.33
@export var footstep_volume_db := -14.0
## Random pitch variation so repeated steps do not sound mechanical.
@export var footstep_pitch_jitter := 0.06


var is_attacking := false
var has_fire_power := false
var has_ice_power := false
var is_dashing := false
var dash_time_left := 0.0
var dash_cooldown_left := 0.0
var dash_direction := Vector2.ZERO
var facing_direction := Vector2.DOWN
var _freeze_tilemap: TileMapLayer
var attack_active_time := 0.15
var attack_cooldown := 0.35
var attack_animation := false
## Minimum right-stick tilt before a punch direction is read.
var punch_deadzone := 0.25
var hitbox_offset := Vector2.ZERO
var speed := 0
var attack_range := 0
var knockback_velocity := Vector2.ZERO
var is_dead := false
var _footstep_cooldown := 0.0
var _footstep_index := 0
var _footstep_rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("player")
	speed = stats.cur_speed
	attack_range = stats.cur_attack_range
	_footstep_rng.randomize()
	
	# Initialize Hitbox Offset
	hitbox_offset = hitbox.position

	hurtbox.hit_taken.connect(_on_hurtbox_hit_taken)
	health.health_depleted.connect(_on_died)


## Restores health. One heart is two half-hearts.
func heal(amount: int) -> void:
	if is_dead:
		return
	health.heal(amount)


## Grants the player a fiery punch: an orange attack wind and burning bushes.
func enable_fire_power() -> void:
	has_fire_power = true
	add_to_group("fire_powered")
	attack_sprite.self_modulate = Color(1, 0.5, 0.15)


## Grants the player an icy dash that freezes water in its path.
func enable_ice_power() -> void:
	has_ice_power = true
	add_to_group("ice_powered")


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	if dash_cooldown_left > 0.0:
		dash_cooldown_left = maxf(dash_cooldown_left - delta, 0.0)

	var direction := Input.get_vector("walk_left", "walk_right", "walk_up", "walk_down")
	if direction != Vector2.ZERO:
		facing_direction = direction.normalized()

	if is_dashing:
		_update_dash(delta)
		return

	# Space takes priority over a held punch so the dash stays responsive.
	if has_ice_power and not is_attacking and Input.is_action_just_pressed("dash") \
			and dash_cooldown_left <= 0.0:
		_start_dash(direction)
		_update_dash(delta)
		return

	var punch_direction := _snap_direction(
		Input.get_vector("punch_left", "punch_right", "punch_up", "punch_down"),
		punch_deadzone
	)
	if punch_direction != Vector2.ZERO and not is_attacking:
		attack(punch_direction)

	velocity = Vector2.ZERO
	if direction:
		velocity = direction * speed

	velocity += knockback_velocity
	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	
	animate(direction)
	move_and_slide()
	_update_footsteps(delta, direction)


## Plays a soft step on a timer while the player is walking.
func _update_footsteps(delta: float, direction: Vector2) -> void:
	if direction == Vector2.ZERO:
		# Make the next step sound immediate when walking resumes.
		_footstep_cooldown = 0.0
		return

	_footstep_cooldown -= delta
	if _footstep_cooldown > 0.0:
		return

	_footstep_cooldown = footstep_interval
	_footstep_index = (_footstep_index % 4) + 1
	var pitch := 1.0 + _footstep_rng.randf_range(
		-footstep_pitch_jitter, footstep_pitch_jitter)
	Sfx.play("footstep_%d" % _footstep_index, global_position,
		footstep_volume_db, pitch, true)


## Starts a short burst of movement in the given direction, or in the
## direction the player last faced when standing still.
func _start_dash(direction: Vector2) -> void:
	is_dashing = true
	dash_direction = direction.normalized() if direction != Vector2.ZERO else facing_direction
	dash_time_left = dash_duration
	knockback_velocity = Vector2.ZERO
	velocity = dash_direction * dash_speed
	Sfx.play("dash", global_position, -4.0, 1.0, true)
	dash_particles.emitting = true
	_freeze_water_around()


func _update_dash(delta: float) -> void:
	velocity = dash_direction * dash_speed
	_freeze_water_around()
	animate(dash_direction)
	move_and_slide()

	dash_time_left -= delta
	if dash_time_left <= 0.0:
		is_dashing = false
		dash_cooldown_left = dash_cooldown
		dash_particles.emitting = false


## Replaces water tiles within the dash radius with ice, removing their
## collision so the player can travel over them.
func _freeze_water_around() -> void:
	if _freeze_tilemap == null:
		_freeze_tilemap = get_tree().get_first_node_in_group("freeze_tilemap") as TileMapLayer
		if _freeze_tilemap == null:
			return

	var origin := _freeze_tilemap.to_local(global_position)
	var origin_cell := _freeze_tilemap.local_to_map(origin)
	var tile_size := float(_freeze_tilemap.tile_set.tile_size.x)
	var cell_radius := int(ceil(freeze_radius / tile_size))
	var froze_any := false

	for y in range(origin_cell.y - cell_radius, origin_cell.y + cell_radius + 1):
		for x in range(origin_cell.x - cell_radius, origin_cell.x + cell_radius + 1):
			var cell := Vector2i(x, y)
			var atlas := _freeze_tilemap.get_cell_atlas_coords(cell)
			if not WATER_TILES.has(atlas):
				continue

			var cell_center := _freeze_tilemap.to_global(_freeze_tilemap.map_to_local(cell))
			if cell_center.distance_to(global_position) > freeze_radius:
				continue

			var source_id := _freeze_tilemap.get_cell_source_id(cell)
			_freeze_tilemap.set_cell(cell, source_id, ICE_TILE)
			froze_any = true

	if froze_any:
		Sfx.play("freeze", global_position, -8.0, 1.0, true)


## Pushes the player away from the hit and gives a brief window of immunity.
func _on_hurtbox_hit_taken(_damage: int, direction: Vector2) -> void:
	if direction != Vector2.ZERO:
		knockback_velocity = direction * knockback_force

	Sfx.play("hit", global_position, -5.0, 1.0, true)
	hurtbox.invulnerable = true
	sprite.modulate = Color(1.0, 0.4, 0.4)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.2)

	await get_tree().create_timer(invulnerability_time).timeout
	if not is_dead:
		hurtbox.invulnerable = false


## Stops the player and shows the game over screen.
func _on_died() -> void:
	if is_dead:
		return
	is_dead = true
	knockback_velocity = Vector2.ZERO
	dash_particles.emitting = false
	hurtbox.invulnerable = true
	hurtbox.set_deferred("monitoring", false)
	hurtbox.set_deferred("monitorable", false)

	var parent := get_tree().current_scene
	if parent == null:
		parent = get_tree().root
	parent.add_child(GAME_OVER_SCENE.instantiate())


func animate(direction: Vector2) -> void:
	if is_attacking:
		speed = int(float(stats.cur_speed) / 4)
		return
	else: 
		speed = stats.cur_speed
	# Directional movement based animation
	if direction.x < 0:
		sprite.flip_h = true
	if direction.x > 0:
		sprite.flip_h = false
	if direction.x != 0:
		if direction.y < 0:
			sprite.play("up_side_walk")
		elif direction.y > 0:
			sprite.play("down_side_walk")
		else:
			sprite.play("side_walk")
	elif direction.y > 0:
		sprite.play("down_walk")
	elif direction.y < 0:
		sprite.play("up_walk")
	else:
		sprite.play("down_walk")
		sprite.frame = 0
		sprite.pause()
			
	
func attack(attack_direction: Vector2 = Vector2.ZERO) -> void:
	if is_attacking or is_dead:
		return

	var direction := _snap_direction(attack_direction, punch_deadzone)
	if direction == Vector2.ZERO:
		direction = _snap_direction(
			Input.get_vector("punch_left", "punch_right", "punch_up", "punch_down"),
			punch_deadzone
		)
	if direction == Vector2.ZERO:
		return

	is_attacking = true
	hitbox.monitoring = true
	update_hitbox_offset(direction)
	animate_attack(direction)
	Sfx.play("punch_swing", global_position, -7.0, 1.0, true)

	await get_tree().create_timer(attack_active_time).timeout
	hitbox.monitoring = false

	await get_tree().create_timer(attack_cooldown).timeout
	if is_dead:
		return

	# Always release the attack state, even if the punch animation was
	# interrupted, so the player can never get stuck mid-punch.
	is_attacking = false
	sprite.flip_h = false


func animate_attack(attack_direction: Vector2) -> void:
	attack_sprite.visible = true
	fire_particles.emitting = has_fire_power

	match _direction_index(attack_direction):
		0: # right
			sprite.flip_h = false
			attack_sprite.flip_h = false
			sprite.play("punch_side")
		1: # down-right
			sprite.flip_h = false
			attack_sprite.flip_h = false
			sprite.play("punch_downside")
		2: # down
			sprite.flip_h = false
			attack_sprite.flip_h = false
			sprite.play("punch_down")
		3: # down-left
			sprite.flip_h = true
			attack_sprite.flip_h = true
			sprite.play("punch_downside")
		4: # left
			sprite.flip_h = true
			attack_sprite.flip_h = true
			sprite.play("punch_side")
		5: # up-left
			sprite.flip_h = true
			attack_sprite.flip_h = true
			sprite.play("punch_upside")
		6: # up
			sprite.flip_h = false
			attack_sprite.flip_h = false
			sprite.play("punch_up")
		7: # up-right
			sprite.flip_h = false
			attack_sprite.flip_h = false
			sprite.play("punch_upside")

	attack_sprite.play("attack_wind")


func _on_attack_wind_animation_finished() -> void:
	attack_sprite.visible = false


func _on_player_sprite_animation_finished():
	# Only clean up the visuals here; attack() releases the attack state itself.
	attack_sprite.visible = false
	fire_particles.emitting = false


# --------------------------------------------------
# Aiming
# --------------------------------------------------

## Snaps analog stick input to one of eight punch directions.
func _snap_direction(input_vector: Vector2, deadzone: float = 0.25) -> Vector2:
	if input_vector.length() < deadzone:
		return Vector2.ZERO
	return Vector2.RIGHT.rotated(_direction_index(input_vector) * TAU / 8.0)


## Returns 0-7 for right, down-right, down, down-left, left, up-left, up, up-right.
func _direction_index(direction: Vector2) -> int:
	return posmod(roundi(direction.angle() / (TAU / 8.0)), 8)


# --------------------------------------------------
# HitBox Offset
# --------------------------------------------------

func update_hitbox_offset(attack_direction: Vector2) -> void:
	var x := attack_range
	var y := attack_range

	match _direction_index(attack_direction):
		0: # right
			hitbox.rotation = 0
			hitbox_offset = Vector2(x, 0)
		1: # down-right
			hitbox.rotation = 0.785
			hitbox_offset = Vector2(x, y)
		2: # down
			hitbox.rotation = 1.5707
			hitbox_offset = Vector2(0, y)
		3: # down-left
			hitbox.rotation = -0.785
			hitbox_offset = Vector2(-x, y)
		4: # left
			hitbox.rotation = 0
			hitbox_offset = Vector2(-x, 0)
		5: # up-left
			hitbox.rotation = 0.785
			hitbox_offset = Vector2(-x, -y)
		6: # up
			hitbox.rotation = -1.5707
			hitbox_offset = Vector2(0, -y)
		7: # up-right
			hitbox.rotation = -0.785
			hitbox_offset = Vector2(x, -y)

	hitbox.position = hitbox_offset
		
		
	
	
