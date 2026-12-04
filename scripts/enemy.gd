extends CharacterBody2D

@export var stats : Stats

var speed := 25
var player = null

func _ready() -> void:
	speed = stats.cur_speed
	

func _physics_process(_delta: float) -> void:
	velocity = Vector2.ZERO
	if player:
		velocity = position.direction_to(player.position) * speed
	move_and_slide()
	

func _on_detect_radius_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player = body
		
