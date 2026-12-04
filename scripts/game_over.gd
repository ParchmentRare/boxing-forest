extends CanvasLayer

@onready var overlay: ColorRect = $Overlay
@onready var restart_button: Button = $Overlay/CenterContainer/Content/RestartButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("game_over")
	restart_button.pressed.connect(_restart)


func show_game_over() -> void:
	overlay.visible = true
	restart_button.grab_focus()
	get_tree().paused = true


func _unhandled_input(event: InputEvent) -> void:
	if overlay.visible and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_restart()


func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()
