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
		# Enemies should not damage each other, and the player should not
		# damage their own hurtbox through a stray hitbox.
		var owner_body := get_parent()
		var target_body := area.get_parent()
		if owner_body is Node and target_body is Node:
			var owner_is_enemy: bool = owner_body.is_in_group("enemy")
			var target_is_enemy: bool = target_body.is_in_group("enemy")
			var owner_is_player: bool = owner_body.is_in_group("player")
			var target_is_player: bool = target_body.is_in_group("player")
			if owner_is_enemy and target_is_enemy:
				return
			if owner_is_player and target_is_player:
				return
		# The parent of a hitbox is the body that owns it, so its position
		# gives the direction the hit came from.
		var source_position: Vector2 = global_position
		if get_parent() is Node2D:
			source_position = get_parent().global_position
		area.take_hit(damage, source_position)
		print(damage, " dealt")
	
