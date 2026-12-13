extends Area2D
class_name Hurtbox

## Emitted when this hurtbox is hit. `direction` points away from the attacker.
signal hit_taken(damage: int, direction: Vector2)

@export var health: HealthComponent

## While true, incoming hits are ignored. Used for the player's i-frames.
var invulnerable := false

func take_hit(damage: int, source_position := Vector2.INF) -> void:
	if invulnerable:
		return

	if health:
		health.damage(damage)

	var direction := Vector2.ZERO
	if source_position != Vector2.INF:
		direction = (global_position - source_position).normalized()
	hit_taken.emit(damage, direction)
