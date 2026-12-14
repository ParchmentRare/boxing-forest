extends Area2D

## Health restored when collected. One heart is two half-hearts.
@export var heal_amount := 2

var _collected := false

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("heart_pickup")
	body_entered.connect(_on_body_entered)

	var base_scale := sprite.scale
	var tween := create_tween().set_loops()
	tween.tween_property(sprite, "scale", base_scale * 1.2, 0.45) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(sprite, "scale", base_scale, 0.45) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _on_body_entered(body: Node2D) -> void:
	if _collected or not body.is_in_group("player"):
		return

	_collected = true
	Sfx.play("heart_collect", global_position, -4.0, 1.0, true)
	if body.has_method("heal"):
		body.heal(heal_amount)
	queue_free()
