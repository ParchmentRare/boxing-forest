extends Area2D
class_name Hitbox

@export var damage: int = 10

func _ready() -> void:
	area_entered.connect(_on_area_entered)
	
func _on_area_entered(area: Area2D) -> void:
	if area is Hurtbox:
		# Never hit the hurtbox that belongs to our own body.
		if area.get_parent() == get_parent():
			return
		# The parent of a hitbox is the body that owns it, so its position
		# gives the direction the hit came from.
		var source_position: Vector2 = global_position
		if get_parent() is Node2D:
			source_position = get_parent().global_position
		area.take_hit(damage, source_position)
		print(damage, " dealt")
	
