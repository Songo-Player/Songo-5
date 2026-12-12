extends MarginContainer

# Shuffle Button: a list companion for the Song List, the row at the start of
# the list that starts shuffle play. Songo focuses it first when a song list
# opens (it's the companions' first focusable control). Its look is local
# theme overrides on its own nodes.

var _page

# Called by Songo once this is ready, with the list page showing it.
func setup_companion(page) -> void:
	_page = page

func _ready() -> void:
	%ShuffleButton.pressed.connect(_on_pressed)
	%ShuffleButton.mouse_entered.connect(%ShuffleButton.grab_focus)
	%ShuffleButton.focus_entered.connect(_tint.bind("font_focus_color"))
	%ShuffleButton.focus_exited.connect(_tint.bind("font_color"))

func _on_pressed() -> void:
	if _page:
		_page.kick_off_shuffle()

# The icon and text follow the button's font color, as list rows do.
func _tint(color_name: String) -> void:
	var color: Color = %ShuffleButton.get_theme_color(color_name)
	for node in [%ShuffleIcon, %ShuffleText1, %ShuffleText2]:
		node.modulate = color
