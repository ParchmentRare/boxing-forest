extends CanvasLayer

## Small delay so the death moment is visible before a restart can happen.
@export var restart_delay := 0.4

var _can_restart := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("game_over_screen")
	get_tree().paused = true
	Sfx.set_music_volume(-30.0, 0.2)
	Sfx.play("game_over", Vector2.ZERO, -6.0)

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
	remove_from_group("game_over_screen")
	get_tree().paused = false
	Sfx.play_music()
	get_tree().reload_current_scene()
