extends StaticBody2D

## Heart pickup dropped from broken barrels.
@export var heart_scene: PackedScene
## Chance that a broken barrel drops a heart, from 0 to 1.
@export_range(0.0, 1.0) var heart_drop_chance := 0.25
## Colour of the small square debris left behind.
@export var debris_color := Color(0.42, 0.26, 0.14, 1.0)
## How many pieces of debris are left on the ground.
@export var debris_amount := 14
## How far debris scatters from the base of the barrel.
@export var debris_spread := Vector2(9, 4)

@onready var sprite: Sprite2D = $Sprite2D
@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var health: HealthComponent = $HealthComponent

var _broken := false


func _ready() -> void:
	health.health_depleted.connect(_break)


func _break() -> void:
	if _broken:
		return
	_broken = true
	Sfx.play("barrel_break", global_position, -5.0, 1.0, true)

	# Stop blocking and taking hits immediately.
	collision.set_deferred("disabled", true)
	hurtbox.set_deferred("monitoring", false)
	hurtbox.set_deferred("monitorable", false)

	_spawn_debris()

	if heart_scene and randf() < heart_drop_chance:
		var heart := heart_scene.instantiate()
		get_parent().add_child(heart)
		heart.global_position = global_position

	# Quick squash/fade before removing the barrel.
	var tween := create_tween().set_parallel(true)
	tween.tween_property(sprite, "modulate:a", 0.0, 0.15)
	tween.tween_property(sprite, "scale", Vector2(1.2, 0.6), 0.15)
	tween.chain().tween_callback(queue_free)


## Scatters small brown squares around the base of the barrel. They drop to the
## ground and stay there after the barrel is gone.
func _spawn_debris() -> void:
	var parent := get_parent()
	if parent == null:
		return

	var debris := Node2D.new()
	debris.name = "BarrelDebris"
	parent.add_child(debris)
	# Draw where the barrel was, behind the player and other world objects.
	parent.move_child(debris, get_index())
	debris.global_position = global_position + Vector2(0, 6)

	var tween := debris.create_tween().set_parallel(true)
	for i in debris_amount:
		var piece := Polygon2D.new()
		piece.polygon = PackedVector2Array([
			Vector2(-1, -1),
			Vector2(1, -1),
			Vector2(1, 1),
			Vector2(-1, 1),
		])
		piece.color = debris_color
		piece.scale = Vector2(randf_range(1.0, 2.5), randf_range(1.0, 2.5))
		piece.rotation = randf_range(-PI, PI)

		var rest := Vector2(
			randf_range(-debris_spread.x, debris_spread.x),
			randf_range(0.0, debris_spread.y)
		)
		piece.position = rest + Vector2(randf_range(-2.0, 2.0), -randf_range(6.0, 14.0))
		debris.add_child(piece)

		tween.tween_property(piece, "position", rest, randf_range(0.22, 0.42)) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
