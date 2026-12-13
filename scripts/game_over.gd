extends CanvasLayer

## Small delay so the death moment is visible before a restart can happen.
@export var restart_delay := 0.4

var _can_restart := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true

	await get_tree().create_timer(restart_delay).timeout
	_can_restart = true


func _unhandled_input(event: InputEvent) -> void:
	if not _can_restart:
		return

	if event.is_action_pressed("ui_accept"):
		_restart()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		_restart()
	elif event is InputEventMouseButton and event.pressed:
		_restart()


func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()
