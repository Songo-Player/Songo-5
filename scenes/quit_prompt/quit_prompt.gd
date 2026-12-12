extends PanelContainer
class_name QuitPrompt
## Asks whether to leave the music playing in the background when quitting,
## see Controller.quit_songo. Pauses the app while it's up, like AppMessage.

enum Choice {CANCEL, KEEP_MUSIC, STOP_MUSIC}

## `dont_ask_again` is only ever true with a Yes or No answer
signal answered(choice: Choice, dont_ask_again: bool)

var _focus_before: Control

func ask():
	get_parent().move_child(self, -1)
	_focus_before = get_viewport().gui_get_focus_owner()
	%DontAskAgain.button_pressed = false
	show()
	if UiHelper.darkout: UiHelper.darkout.show()
	%YesButton.grab_focus()
	get_tree().paused = true

## Closes without quitting, e.g. on back
func cancel():
	_close(Choice.CANCEL)

func _close(choice: Choice):
	hide()
	if UiHelper.darkout: UiHelper.darkout.hide()
	get_tree().paused = false
	if choice == Choice.CANCEL and is_instance_valid(_focus_before):
		_focus_before.grab_focus()
	answered.emit(choice, choice != Choice.CANCEL and %DontAskAgain.button_pressed)

func _on_yes_button_pressed() -> void:
	_close(Choice.KEEP_MUSIC)

func _on_no_button_pressed() -> void:
	_close(Choice.STOP_MUSIC)
