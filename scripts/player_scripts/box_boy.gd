extends CharacterBody2D

const GAME_OVER_SCENE := preload("res://scenes/game_over.tscn")

@export var stats: Stats

@onready var sprite: AnimatedSprite2D =  $PlayerSprite
@onready var attack_sprite: AnimatedSprite2D = $Combat/Hitbox/AttackWind
@onready var fire_particles: CPUParticles2D = $Combat/Hitbox/FireParticles
@onready var hitbox: Hitbox = $Combat/Hitbox
@onready var hurtbox: Hurtbox = $Combat/Hurtbox
@onready var health: HealthComponent = $Combat/HealthComponent

## How hard the player is pushed away from a hit source.
@export var knockback_force := 260.0
## How quickly knockback fades, in pixels per second squared.
@export var knockback_decay := 900.0
## How long the player is immune after taking a hit.
@export var invulnerability_time := 0.7


var is_attacking := false
var has_fire_power := false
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
var dialog_message := ""


func _ready() -> void:
	add_to_group("player")
	speed = stats.cur_speed
	attack_range = stats.cur_attack_range
	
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


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	var punch_direction := _snap_direction(
		Input.get_vector("punch_left", "punch_right", "punch_up", "punch_down"),
		punch_deadzone
	)
	if punch_direction != Vector2.ZERO and not is_attacking:
		attack(punch_direction)
		
	var direction := Input.get_vector("walk_left", "walk_right", "walk_up", "walk_down")
	velocity = Vector2.ZERO
	if direction:
		velocity = direction * speed

	velocity += knockback_velocity
	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	
	animate(direction)
	move_and_slide()


## Pushes the player away from the hit and gives a brief window of immunity.
func _on_hurtbox_hit_taken(_damage: int, direction: Vector2) -> void:
	if direction != Vector2.ZERO:
		knockback_velocity = direction * knockback_force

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


func _input(event):
	if event.is_action_pressed("ui_accept"):
		# Check if player is in the starting area (~x: -60 to -40, y: -30 to -10)
		var starting_area := Rect2(-60, -30, 20, 20)
		if starting_area.has_point(global_position):
			show_npc_dialog()


func show_npc_dialog():
	dialog_message = "Hey kid, you wanna get better at boxing yeah, then you better search this forest for the 3 magical boxing drugs"
	print("NPC DIALOG: ", dialog_message)


func _clear_dialog():
	pass
	
	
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
		
		
	
	
