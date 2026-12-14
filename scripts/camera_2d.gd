class_name RoomCamera
extends Camera2D

## Emitted whenever the player crosses into a different room (screen cell).
signal room_changed(screen: Vector2i)

@export var player: CharacterBody2D
@export var transition_duration := 0.3

var screen_size: Vector2
var current_screen := Vector2i.ZERO
var transitioning := false

## Room boundaries come from the project's base resolution, not the live
## viewport, so a browser resize can never shift the level layout.
@export var reference_viewport_size := Vector2(1152, 648)


func _ready() -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	var width := float(ProjectSettings.get_setting(
		"display/window/size/viewport_width", reference_viewport_size.x
	))
	var height := float(ProjectSettings.get_setting(
		"display/window/size/viewport_height", reference_viewport_size.y
	))
	screen_size = Vector2(width, height) / zoom
	current_screen = screen_of(player.global_position)
	global_position = screen_origin(current_screen)
	
func _physics_process(_delta: float) -> void:
	if transitioning or player == null:
		return
	var s := screen_of(player.global_position)
	if s != current_screen:
		current_screen = s
		room_changed.emit(s)
		_move_to_screen(s)


## Returns the room (screen cell) that contains a world position.
func screen_of(p: Vector2) -> Vector2i:
	if screen_size.x <= 0.0 or screen_size.y <= 0.0:
		return current_screen
	return Vector2i(floori(p.x / screen_size.x), floori(p.y / screen_size.y))


## True when the camera is currently framing the room that contains `p`.
func is_room_visible(p: Vector2) -> bool:
	return screen_of(p) == current_screen

func screen_origin(s: Vector2i) -> Vector2:
	return Vector2(s.x * screen_size.x, s.y * screen_size.y)

func _move_to_screen(s: Vector2i) -> void:
	transitioning = true
	var tween := create_tween()
	tween.tween_property(self, "global_position", screen_origin(s), transition_duration)
	tween.finished.connect(func() -> void: transitioning = false)
