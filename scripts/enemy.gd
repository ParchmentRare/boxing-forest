extends CharacterBody2D

@onready var sprite = $MushroomSprite
@export var stats : Stats

var speed := 25
var player = null


# Public

func animate() -> void:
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
	

func _physics_process(_delta: float) -> void:
	velocity = Vector2.ZERO
	if player:
		velocity = position.direction_to(player.position) * speed
	animate()
	move_and_slide()
	

func _on_detect_radius_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player = body
		
