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
var hitbox_offset := Vector2.ZERO
var speed := 0
var attack_range := 0
var knockback_velocity := Vector2.ZERO
var is_dead := false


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

	if Input.get_vector("punch_left","punch_right","punch_up","punch_down") and not is_attacking:
		#print("attack pressed")
		attack()
		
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
			
	
func attack() -> void:
	var attack_direction = Input.get_vector("punch_left","punch_right","punch_up","punch_down")
	is_attacking = true
	hitbox.monitoring = true
	update_hitbox_offset(attack_direction)
	animate_attack(attack_direction)
	
	await get_tree().create_timer(attack_active_time).timeout
	hitbox.monitoring = false
	
	
func animate_attack(attack_direction: Vector2) -> void:
	attack_sprite.visible = true
	fire_particles.emitting = has_fire_power
	match attack_direction:
		Vector2(1,0):
			sprite.flip_h = false
			sprite.play("punch_side")
			attack_sprite.play("attack_wind")
		Vector2(-1,0):
			sprite.flip_h = true
			attack_sprite.play("attack_wind")
			sprite.play("punch_side")
		Vector2(0,1):
			sprite.play("punch_down")
			attack_sprite.play("attack_wind")
			sprite.flip_h = false
		Vector2(0,-1):
			sprite.play("punch_up")
			attack_sprite.play("attack_wind")
		Vector2(sqrt(.5),sqrt(.5)):
			sprite.play("punch_downside")
			attack_sprite.play("attack_wind")
			sprite.flip_h = false
		Vector2(sqrt(.5),-sqrt(.5)):
			sprite.play("punch_upside")
			attack_sprite.play("attack_wind")
			sprite.flip_h = false
		Vector2(-sqrt(.5),sqrt(.5)):
			sprite.flip_h = true
			sprite.play("punch_downside")
			attack_sprite.play("attack_wind")
		Vector2(-sqrt(.5),-sqrt(.5)):
			sprite.flip_h = true
			sprite.play("punch_upside")
			attack_sprite.play("attack_wind")
			

func _on_attack_wind_animation_finished() -> void:
	attack_sprite.visible = false


func _on_player_sprite_animation_finished() -> void:
	attack_sprite.visible = false
	fire_particles.emitting = false
	await get_tree().create_timer(attack_cooldown).timeout
	sprite.flip_h = false
	is_attacking = false
	
	
# --------------------------------------------------
# HitBox Offset
# --------------------------------------------------

func update_hitbox_offset(attack_direction) -> void:
	print(attack_direction)
	var x := attack_range
	var y := attack_range
	match attack_direction:
		Vector2(1,0):
			attack_sprite.flip_h = false
			hitbox.rotation = 0
			hitbox_offset = Vector2(x,0)
		Vector2(-1,0):
			hitbox.rotation = 0
			attack_sprite.flip_h = true
			hitbox_offset = Vector2(-x,0)
		Vector2(0,1):
			attack_sprite.flip_h = false
			hitbox_offset = Vector2(0,y)
			hitbox.rotation = 1.5707
		Vector2(0,-1):
			attack_sprite.flip_h = false
			hitbox_offset = Vector2(0,-y)
			hitbox.rotation = -1.5707
		Vector2(sqrt(.5),sqrt(.5)):
			attack_sprite.flip_h = false
			hitbox_offset = Vector2(x,y)
			hitbox.rotation = .785
		Vector2(sqrt(.5),-sqrt(.5)):
			attack_sprite.flip_h = false
			hitbox_offset = Vector2(x,-y)
			hitbox.rotation = -.785
		Vector2(-sqrt(.5),sqrt(.5)):
			attack_sprite.flip_h = true
			hitbox_offset = Vector2(-x,y)
			hitbox.rotation = -.785
		Vector2(-sqrt(.5),-sqrt(.5)):
			attack_sprite.flip_h = true
			hitbox_offset = Vector2(-x,-y)
			hitbox.rotation = .785
	hitbox.position = hitbox_offset
		
		
	
	
