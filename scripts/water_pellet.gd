extends Area2D
class_name WaterPellet

## A small water droplet spat by the Tide Toad.
##
## The droplet is drawn procedurally so it does not need a texture asset.

@export var damage := 1
@export var speed := 120.0
@export var lifetime := 4.0

## Travel direction, set by the toad before the pellet is added to the scene.
var direction := Vector2.RIGHT


func _ready() -> void:
	add_to_group("water_pellet")
	body_entered.connect(_on_body_entered)
	rotation = direction.angle()
	Sfx.play("pellet_launch", global_position, -10.0, 1.0, true)
	queue_redraw()
	get_tree().create_timer(lifetime).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta


## A droplet pointing along +X; the Area2D is rotated toward its travel direction.
func _draw() -> void:
	var deep := Color(0.12, 0.55, 0.95, 1.0)
	var mid := Color(0.28, 0.72, 1.0, 1.0)
	var shine := Color(0.83, 0.96, 1.0, 1.0)

	draw_circle(Vector2(-1.0, 0.0), 4.2, deep)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-3.0, -3.0),
		Vector2(6.5, 0.0),
		Vector2(-3.0, 3.0),
	]), deep)
	draw_circle(Vector2(-1.6, 0.0), 3.0, mid)
	draw_circle(Vector2(-2.2, -1.4), 1.2, shine)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		var hurtbox := body.get_node_or_null("Combat/Hurtbox")
		if hurtbox:
			hurtbox.take_hit(damage, global_position)
		Sfx.play("pellet_hit", global_position, -8.0, 1.0, true)
		queue_free()
	elif body.is_in_group("enemy"):
		# Pass through the toad and its allies instead of splashing on them.
		return
	else:
		# Hit a wall or prop.
		Sfx.play("pellet_hit", global_position, -10.0, 1.0, true)
		queue_free()
