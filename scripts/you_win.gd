extends CanvasLayer

## Victory screen shown once the Blue Boxer finally hits the canvas. Pauses the
## forest behind it so the moment can breathe, then offers a replay or a quit.

@onready var play_again_button: Button = $Root/Center/Frame/Menu/PlayAgainButton
@onready var quit_button: Button = $Root/Center/Frame/Menu/QuitButton

var _leaving := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("win_screen")

	# Close the pause menu if the final blow landed while it was open.
	var pause_menu := get_node_or_null("/root/PauseMenu")
	if pause_menu != null:
		pause_menu.call("_resume")
	get_tree().paused = true

	# Let the ambient track come back up under the victory chime.
	Sfx.set_music_volume(-20.0, 0.6)
	Sfx.play("reward_appear", Vector2.ZERO, -6.0, 1.05)

	play_again_button.pressed.connect(_play_again)
	quit_button.pressed.connect(_quit_game)
	play_again_button.grab_focus()

	var root := $Root as Control
	root.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(root, "modulate:a", 1.0, 0.45)


func _unhandled_input(event: InputEvent) -> void:
	# Swallow the pause button so the menu cannot open on top of the win screen.
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		return

	# With two buttons, only restart on a bare confirm when nothing is focused.
	var focused := get_viewport().gui_get_focus_owner()
	if focused == null and event.is_action_pressed("ui_accept"):
		_play_again()
		get_viewport().set_input_as_handled()


func _play_again() -> void:
	if _leaving:
		return
	_leaving = true

	remove_from_group("win_screen")
	get_tree().paused = false
	Sfx.play("ui_select", Vector2.ZERO, -8.0)
	Sfx.play_music()
	get_tree().reload_current_scene()


func _quit_game() -> void:
	Sfx.play("ui_cancel", Vector2.ZERO, -8.0)
	get_tree().quit()
