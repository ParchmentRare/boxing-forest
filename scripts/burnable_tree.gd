class_name BurnableTree
extends Node2D

@export var texture: Texture2D

@onready var sprite: Sprite2D = $Sprite2D
@onready var trunk_collision: CollisionShape2D = $StaticBody2D/CollisionShape2D
@onready var hurtbox: Area2D = $Hurtbox

var _burning := false


func _ready() -> void:
	sprite.texture = texture
	sprite.offset = Vector2(0.0, -texture.get_height() * 0.5)


func burn() -> void:
	if _burning:
		return
	_burning = true
	trunk_collision.set_deferred("disabled", true)
	hurtbox.set_deferred("monitoring", false)
	sprite.modulate = Color(1.0, 0.62, 0.28, 1.0)
	var fade := create_tween()
	fade.tween_property(sprite, "modulate:a", 0.0, 0.45)
	fade.tween_callback(queue_free)
