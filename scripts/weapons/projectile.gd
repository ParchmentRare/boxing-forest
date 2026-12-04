class_name Projectile
extends Area2D

@export var speed: float = 260.0
@export var lifetime: float = 1.5
@export var orb_color := Color(1.0, 0.82, 0.35)
@export var orb_radius: float = 4.0

var direction: Vector2 = Vector2.RIGHT
var damage: int = 10
var knockback_force: float = 180.0
var source: Node
var burns_targets := false


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	get_tree().create_timer(lifetime).timeout.connect(queue_free)


func _process(delta: float) -> void:
	position += direction * speed * delta


func _draw() -> void:
	# Layered circles give the shots a bright tear-like core and soft glow.
	draw_circle(Vector2.ZERO, orb_radius + 2.0, Color(orb_color, 0.28))
	draw_circle(Vector2.ZERO, orb_radius, orb_color)
	draw_circle(Vector2(-1.0, -1.0), orb_radius * 0.45, Color(1.0, 0.95, 0.78))


func _on_area_entered(area: Area2D) -> void:
	if not (area is Hurtbox):
		return

	# Never hit the entity that fired the projectile.
	if _find_actor(area) == source:
		return

	area.take_hit(damage)
	if burns_targets:
		var burn_target: Node = area
		while burn_target != null and not burn_target.has_method("burn"):
			burn_target = burn_target.get_parent()
		if burn_target != null:
			burn_target.burn()
	var target := _find_actor(area) as CharacterBody2D
	if target != null and target.has_method("apply_knockback"):
		var direction_from_source := direction
		if source is Node2D:
			direction_from_source = (source as Node2D).global_position.direction_to(target.global_position)
		target.apply_knockback(direction_from_source, knockback_force)
	queue_free()


static func _find_actor(node: Node) -> Node:
	var n := node
	while n != null:
		if n is CharacterBody2D:
			return n
		n = n.get_parent()
	return null
