extends Area2D
class_name Fireball

@export var damage := 5
@export var speed := 90.0
@export var lifetime := 4.0

## World-space travel direction, set by the ghost before the fireball is added.
var direction := Vector2.RIGHT

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("fireball")
	body_entered.connect(_on_body_entered)
	rotation = direction.angle()
	get_tree().create_timer(lifetime).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	sprite.rotation += 10.0 * delta


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		var hurtbox := body.get_node_or_null("Combat/Hurtbox")
		if hurtbox:
			hurtbox.take_hit(damage, global_position)
		queue_free()
	elif not body.is_in_group("ghost"):
		# Hit a wall or prop.
		queue_free()
