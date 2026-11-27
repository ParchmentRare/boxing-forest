class_name Health
extends Node

enum TYPE { DAMAGE, HEALING}

signal health_changed(current_health: int, max_health: int)
signal damaged(amount: int)
signal healed(amount: int)
signal died(overkill: int)

@export var max_health: int = 10: 
	set(value):
		var previous: int = max_health
		max_health = value
		if heal_difference:
			current_health += max_health - previous
		current_health = clamp(current_health, 0, max_health)
		health_changed.emit(current_health, max_health)
		
@export var exceed_maximum_health: bool = false 
@export var heal_difference: bool = true
@export var dead: bool = false

var current_health: int = max_health:
	set(value):
		if exceed_maximum_health:
			current_health = max(0, value)
		else:
			current_health = clamp(value, 0, max_health)
		health_changed.emit(current_health, max_health)
		



# Public Functions
func take_damage(damage: int) -> void:
	_change_health(damage, TYPE.DAMAGE)
	
func take_healing(healing: int) -> void:
	_change_health(healing, TYPE.HEALING)



# Function for health change
func _change_health(amount: int, type: TYPE) -> void:
	match type:
		TYPE.HEALING:
			current_health += amount
			healed.emit(amount)
		TYPE.DAMAGE:
			current_health -= amount
			damaged.emit(amount)
			if current_health <= 0:
				dead = true
				died.emit(amount)
