extends Node
class_name HealthComponent

## Signal emitted when health changes. Sends the amount of change.
signal health_changed(amount: int)

## Signal emitted specifically when health decreases. Sends the amount of damage taken.
signal health_decreased(amount: int)

## Signal emitted when health reaches zero.
signal health_depleted

## The maximum health value for this component.
@export var max_health: int  

## The current health value of the entity.
var health: int


# Initializes the health to the maximum value when the node is ready.
func _ready() -> void:
	health = max_health


## Reduces health by a given amount and emits relevant signals.
## If health reaches zero, it triggers the `died()` function.
func damage(amount: int) -> void:
	health = max(health - amount, 0)
	print(health)
	health_decreased.emit(amount)
	health_changed.emit(amount)

	if health <= 0:
		died.call_deferred()


## Returns the current health as a percentage of the max health.
func get_percentage_health() -> int:
	return min(health / max_health, 1)


## Handles the death event by emitting the `health_depleted` signal.
func died() -> void:
	health_depleted.emit()


## Restores health up to the maximum without triggering death.
func heal(amount: int) -> void:
	if health <= 0:
		return

	health = min(health + amount, max_health)
	health_changed.emit(-amount)


## Restores the entity to full health without triggering death.
## Used when an enemy is reset because the player left its room.
func reset() -> void:
	health = max_health
	health_changed.emit(0)
