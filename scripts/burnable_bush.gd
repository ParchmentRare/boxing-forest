extends StaticBody2D

var _burning := false

@onready var sprite: Sprite2D = $Sprite2D
@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var hurtbox: Hurtbox = $BurnHurtbox
@onready var fire_burst: CPUParticles2D = $FireBurst


func _ready() -> void:
	hurtbox.hit_taken.connect(_on_hit_taken)


func _on_hit_taken(_damage: int, _direction: Vector2) -> void:
	if _burning:
		return

	# Only a fire-powered player can burn the bush.
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not player.is_in_group("fire_powered"):
		return

	burn()


func burn() -> void:
	if _burning:
		return
	_burning = true

	collision.set_deferred("disabled", true)
	hurtbox.set_deferred("monitorable", false)
	fire_burst.emitting = true

	var tween := create_tween().set_parallel(true)
	tween.tween_property(sprite, "modulate", Color(1.0, 0.4, 0.1, 0.0), 0.5)
	tween.tween_property(sprite, "scale", Vector2(1.2, 0.35), 0.5)
	tween.chain().tween_callback(queue_free)
