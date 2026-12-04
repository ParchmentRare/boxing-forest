extends CharacterBody2D

@export var stats : Stats

var speed := 25
var player = null
var _knockback_velocity := Vector2.ZERO
const KNOCKBACK_DECELERATION := 900.0

func _ready() -> void:
	speed = stats.cur_speed
	

func _physics_process(_delta: float) -> void:
	velocity = Vector2.ZERO
	if player:
		velocity = position.direction_to(player.position) * speed
	velocity += _knockback_velocity
	move_and_slide()
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, KNOCKBACK_DECELERATION * _delta)


func apply_knockback(direction: Vector2, force: float) -> void:
	_knockback_velocity = direction.normalized() * force
	

func _on_detect_radius_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player = body
		
