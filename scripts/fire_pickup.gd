extends Area2D

## Colour the world tint shifts to while the fire reward is around.
## Kept fairly close to the base ambient so the red shift reads as a gentle
## warm flush instead of a harsh red wash.
@export var ambient_tint := Color(0.72, 0.54, 0.58, 1.0)
@export var tint_duration := 1.2
@export var pulse_scale := 1.6

var _collected := false

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("fire_pickup")
	body_entered.connect(_on_body_entered)
	tint_ambient()
	_start_pulse()


## Turns the world's CanvasModulate slightly red when the reward appears.
func tint_ambient() -> void:
	var canvas := _find_canvas_modulate()
	if canvas == null:
		return
	canvas.create_tween().tween_property(canvas, "color", ambient_tint, tint_duration)


func _find_canvas_modulate() -> CanvasModulate:
	var found: Array[Node] = get_tree().root.find_children("*", "CanvasModulate", true, false)
	if found.is_empty():
		return null
	return found[0] as CanvasModulate


func _start_pulse() -> void:
	sprite.scale = Vector2(1.3, 1.3)
	var tween := create_tween().set_loops()
	tween.tween_property(sprite, "scale", Vector2(pulse_scale, pulse_scale), 0.6) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(sprite, "scale", Vector2(1.3, 1.3), 0.6) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _on_body_entered(body: Node2D) -> void:
	if _collected or not body.is_in_group("player"):
		return

	_collected = true
	Sfx.play("fire_pickup", global_position, -4.0, 1.0, true)
	if body.has_method("enable_fire_power"):
		body.enable_fire_power()
	queue_free()
