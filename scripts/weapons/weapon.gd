class_name Weapon
extends Node2D

signal attack_finished

@export var damage: int = 10
@export var cooldown: float = 0.35

var is_attacking := false


func can_attack() -> bool:
	return not is_attacking


## Overridden by weapon subclasses.
func attack(_direction: Vector2, _damage_bonus: int = 0) -> void:
	pass


## Hides or shows the weapon's visual nodes without touching its hitbox/collision.
func _set_visual_visible(value: bool) -> void:
	for child in get_children():
		if child is CanvasItem:
			child.visible = value
