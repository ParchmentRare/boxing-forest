extends StaticBody2D

## What the NPC says when the player talks to them.
@export_multiline var message := "Hey kid, if you wanna be a better boxer you gotta find the elemental boxing drugs around here."
## Name shown above the dialogue.
@export var speaker_name := "OLD COACH"

@onready var prompt: Control = $Prompt
@onready var dialog_panel: PanelContainer = $DialogUI/Root/Panel
@onready var speaker_label: Label = $DialogUI/Root/Panel/Text/Speaker
@onready var message_label: Label = $DialogUI/Root/Panel/Text/Message

var _player_near := false
var _dialog_open := false


func _ready() -> void:
	speaker_label.text = speaker_name
	message_label.text = message
	dialog_panel.visible = false
	prompt.visible = false

	$InteractionArea.body_entered.connect(_on_body_entered)
	$InteractionArea.body_exited.connect(_on_body_exited)


func _unhandled_input(event: InputEvent) -> void:
	if not _player_near:
		return

	# Space is the ice dash. The built-in ui_accept action also listens to
	# Space, so ignore it here and keep Space free for movement abilities.
	if event.is_action_pressed("dash"):
		return

	if event.is_action_pressed("ui_accept"):
		_toggle_dialog()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and _dialog_open:
		_close_dialog()
		get_viewport().set_input_as_handled()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_near = true
		_update_prompt()


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_near = false
		_close_dialog()
		# _close_dialog() returns early when no dialogue is open, so always
		# refresh the prompt here or it can stay on screen after walking away.
		_update_prompt()


func _toggle_dialog() -> void:
	_set_dialog_open(not _dialog_open)
	Sfx.play("ui_select" if _dialog_open else "ui_cancel", Vector2.ZERO, -10.0)


func _close_dialog() -> void:
	if not _dialog_open:
		return
	_set_dialog_open(false)
	Sfx.play("ui_cancel", Vector2.ZERO, -10.0)


## Keeps the pause menu from opening while the player is reading dialogue.
func _set_dialog_open(value: bool) -> void:
	_dialog_open = value
	dialog_panel.visible = value
	if value:
		add_to_group("dialog_open")
	else:
		remove_from_group("dialog_open")
	_update_prompt()


func _update_prompt() -> void:
	prompt.visible = _player_near and not _dialog_open
