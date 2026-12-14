extends Area2D

## Colour the world tint shifts to while the ice reward is around. A cool
## blue flush signals that the reward is nearby without washing the scene out.
@export var ambient_tint := Color(0.62, 0.82, 1.0, 1.0)
@export var tint_duration := 1.2
@export var pulse_scale := 1.6

var _collected := false

@onready var sprite: Sprite2D = $Sprite2D
@onready var hint: Control = $Hint


func _ready() -> void:
	add_to_group("ice_pickup")
	body_entered.connect(_on_body_entered)
	hint.visible = false
	tint_ambient()
	_start_pulse()


## Turns the world's CanvasModulate slightly blue when the reward appears.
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

	var spin := create_tween().set_loops()
	spin.tween_property(sprite, "rotation", TAU, 4.0).from(0.0) \
		.set_trans(Tween.TRANS_LINEAR)


func _on_body_entered(body: Node2D) -> void:
	if _collected or not body.is_in_group("player"):
		return

	_collected = true
	Sfx.play("ice_pickup", global_position, -3.0, 1.0, true)
	if body.has_method("enable_ice_power"):
		body.enable_ice_power()

	_show_unlock_hint()
	await get_tree().create_timer(1.4).timeout
	queue_free()


## Briefly floats the control hint above the pickup's resting place so the
## player knows the new ability is bound to Space.
func _show_unlock_hint() -> void:
	set_deferred("monitoring", false)
	sprite.visible = false
	hint.visible = true
	hint.modulate.a = 1.0
	hint.position.y += 4.0

	var tween := create_tween().set_parallel(true)
	tween.tween_property(hint, "position:y", hint.position.y - 14.0, 1.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(hint, "modulate:a", 0.0, 0.6).set_delay(0.7)
