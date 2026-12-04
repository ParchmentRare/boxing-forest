extends Camera2D

@export var player: CharacterBody2D
@export var transition_duration := 0.3

var screen_size: Vector2
var current_screen := Vector2i.ZERO
var transitioning := false


func _ready() -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	screen_size = get_viewport_rect().size / zoom
	current_screen = screen_of(player.global_position)
	global_position = screen_origin(current_screen)
	
func _physics_process(_delta: float) -> void:
	if transitioning or player == null:
		return
	var s := screen_of(player.global_position)
	if s != current_screen:
		current_screen = s
		_move_to_screen(s)

func screen_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / screen_size.x), floori(p.y / screen_size.y))

func screen_origin(s: Vector2i) -> Vector2:
	return Vector2(s.x * screen_size.x, s.y * screen_size.y)

func _move_to_screen(s: Vector2i) -> void:
	transitioning = true
	var tween := create_tween()
	tween.tween_property(self, "global_position", screen_origin(s), transition_duration)
	tween.finished.connect(func() -> void: transitioning = false)
