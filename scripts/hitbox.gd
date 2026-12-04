class_name Hitbox
extends Area2D

@export var damage: int = 10
@export var knockback_force: float = 180.0
## If set, this hitbox only damages actors in this group (e.g. "player").
@export var target_group: StringName = &""

var _already_hit: Array[Hurtbox] = []


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)


## Starts a new swing: sets the damage and clears the per-swing hit list.
func begin_swing(dmg: int) -> void:
	damage = dmg
	_already_hit.clear()


## Clears hit tracking, e.g. after an enemy resets.
func reset_hits() -> void:
	_already_hit.clear()


func _on_area_entered(area: Area2D) -> void:
	if not _can_hit(area):
		return

	_already_hit.append(area)
	area.take_hit(damage)
	_apply_knockback(area)


func _on_area_exited(area: Area2D) -> void:
	# Allow contact damage to trigger again after the target separates.
	if area is Hurtbox:
		_already_hit.erase(area)


func _can_hit(area: Area2D) -> bool:
	if not (area is Hurtbox) or _already_hit.has(area):
		return false

	var target := _find_actor(area)

	# Do not let an entity hit its own hurtbox.
	if target == _find_actor(self):
		return false

	# Contact hitboxes can be limited to a specific group, so enemies do not
	# damage each other (or props) just by bumping into them.
	if target_group != &"" and (target == null or not target.is_in_group(target_group)):
		return false

	return true


func _apply_knockback(area: Area2D) -> void:
	var attacker := _find_actor(self) as CharacterBody2D
	var target := _find_actor(area) as CharacterBody2D
	if attacker == null or target == null or not target.has_method("apply_knockback"):
		return
	target.apply_knockback(attacker.global_position.direction_to(target.global_position), knockback_force)


static func _find_actor(node: Node) -> Node:
	var n := node
	while n != null:
		if n is CharacterBody2D:
			return n
		n = n.get_parent()
	return null
