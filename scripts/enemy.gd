extends CharacterBody2D

@onready var sprite: AnimatedSprite2D = $MushroomSprite
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var health: HealthComponent = $HealthComponent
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
	speed = stats.cur_speed
	hurtbox.hit_taken.connect(_on_hurtbox_hit_taken)
	sprite.animation_finished.connect(_on_sprite_animation_finished)
	health.health_depleted.connect(die)
	

func _physics_process(delta: float) -> void:
	if is_dead:
		velocity = Vector2.ZERO
		knockback_velocity = Vector2.ZERO
		return

	velocity = Vector2.ZERO
	if player:
		velocity = position.direction_to(player.position) * speed
	velocity += knockback_velocity
	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	animate()
	move_and_slide()
	

func _on_hurtbox_hit_taken(_damage: int, direction: Vector2) -> void:
	if is_dead:
		return

	knockback_velocity = direction * knockback_force

	is_hurting = true
	sprite.play("hit")
	flash_white()


## Plays the death animation, freezes it on the last frame and darkens the sprite.
func die() -> void:
	if is_dead:
		return

	is_dead = true
	is_hurting = false
	velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO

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
	if body.is_in_group("player"):
		player = body
		
