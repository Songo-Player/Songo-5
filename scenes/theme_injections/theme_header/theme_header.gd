extends MarginContainer
class_name ThemeHeader

var theme_element: Control

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	#_setup_from_theme()
	ThemeManager.theme_updated.connect(_setup_from_theme)

func _setup_from_theme():
	if not ThemeManager.current_theme: return
	var new_element: Control
	if theme_element:
		theme_element.queue_free()
		await get_tree().process_frame
	new_element = ThemeManager.instantiate_component("header")
	theme_element = new_element
	add_child(new_element)
