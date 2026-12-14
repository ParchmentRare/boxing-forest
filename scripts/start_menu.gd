extends CanvasLayer

## Title screen shown once when the game boots. Pauses the tree so nothing in
## the level moves until the player presses Start.

@onready var start_button: Button = $Root/Center/Frame/Menu/StartButton
@onready var quit_button: Button = $Root/Center/Frame/Menu/QuitButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("start_menu")
	get_tree().paused = true

	start_button.pressed.connect(_start_game)
	quit_button.pressed.connect(_quit_game)
	start_button.grab_focus()


func _start_game() -> void:
	Sfx.play("ui_select", Vector2.ZERO, -8.0)
	remove_from_group("start_menu")
	visible = false
	get_tree().paused = false
	# The menu is a one-time autoload; keep it out of the way afterwards.
	process_mode = Node.PROCESS_MODE_DISABLED


func _quit_game() -> void:
	Sfx.play("ui_cancel", Vector2.ZERO, -8.0)
	get_tree().quit()
