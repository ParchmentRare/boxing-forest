extends CharacterBody2D

@export var stats: Stats

@onready var sprite: AnimatedSprite2D =  $AnimatedSprite2D
@onready var hitbox: Hitbox = $Combat/Hitbox

var is_attacking := false
var attack_active_time := 0.15
var attack_cooldown := 0.35
var speed := 0


func _ready() -> void:
	add_to_group("player")
	speed = stats.cur_speed

func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("attack"):
		print("attack pressed")
		attack()
		
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if direction:
		velocity = direction * speed
	else:
		velocity = Vector2.ZERO
	
	animate(direction)
	move_and_slide()
	
func animate(direction: Vector2) -> void:
	if direction.x != 0:
		sprite.flip_h = false
		if direction.x > 0:
			sprite.flip_h = true
		sprite.play("side_walk")
	if direction.y > 0:
		sprite.play("down_walk")
	if direction.y < 0:
		sprite.play("up_walk")
	if direction == Vector2.ZERO:
		sprite.pause()
	
func attack() -> void:
	is_attacking = true
	hitbox.monitoring = true
	
	await get_tree().create_timer(attack_active_time).timeout
	hitbox.monitoring = false
	
	await get_tree().create_timer(attack_cooldown).timeout
	is_attacking = false
	
