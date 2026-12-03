extends CharacterBody2D

@export var stats: Stats

@onready var hitbox: Hitbox = $Combat/Hitbox

const SPEED = 300.0

var is_attacking := false
var attack_active_time := 0.15
var attack_cooldown := 0.35

func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("attack"):
		print("attack pressed")
		attack()
		
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if direction:
		velocity = direction * SPEED
	else:
		velocity = Vector2.ZERO

	move_and_slide()
	
func attack() -> void:
	is_attacking = true
	hitbox.monitoring = true
	
	await get_tree().create_timer(attack_active_time).timeout
	hitbox.monitoring = false
	
	await get_tree().create_timer(attack_cooldown).timeout
	is_attacking = false
	
