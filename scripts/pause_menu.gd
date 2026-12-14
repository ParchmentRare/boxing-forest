extends CanvasLayer

## Pause overlay available in every scene. Toggles with Escape or the gamepad
## Start button, pauses the tree, and ignores the input while a title card,
## dialogue, or the game-over screen owns the screen.

@onready var resume_button: Button = $Root/Center/Frame/Menu/ResumeButton
@onready var restart_button: Button = $Root/Center/Frame/Menu/RestartButton
@onready var quit_button: Button = $Root/Center/Frame/Menu/QuitButton

var _open := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	resume_button.pressed.connect(_resume)
	restart_button.pressed.connect(_restart)
	quit_button.pressed.connect(_quit_game)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return

	# Other UIs take priority over the pause menu.
	if get_tree().get_first_node_in_group("start_menu") != null:
		return
	if get_tree().get_first_node_in_group("game_over_screen") != null:
		return
	if get_tree().get_first_node_in_group("win_screen") != null:
		return
	if not _open and get_tree().get_first_node_in_group("dialog_open") != null:
		# Let the NPC consume Escape to close its dialogue.
		return

	if _open:
		_resume()
	else:
		_pause()
	get_viewport().set_input_as_handled()


func _pause() -> void:
	_open = true
	visible = true
	get_tree().paused = true
	Sfx.play("ui_select", Vector2.ZERO, -10.0)
	resume_button.grab_focus()


func _resume() -> void:
	if not _open:
		return
	_open = false
	visible = false
	get_tree().paused = false
	Sfx.play("ui_cancel", Vector2.ZERO, -10.0)


func _restart() -> void:
	_open = false
	visible = false
	get_tree().paused = false
	Sfx.play("ui_select", Vector2.ZERO, -8.0)
	get_tree().reload_current_scene()


func _quit_game() -> void:
	Sfx.play("ui_cancel", Vector2.ZERO, -8.0)
	get_tree().quit()
