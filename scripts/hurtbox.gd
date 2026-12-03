extends Area2D
class_name Hurtbox

@export var health: HealthComponent

func take_hit(damage: int) -> void:
	if health:
		health.damage(damage)
