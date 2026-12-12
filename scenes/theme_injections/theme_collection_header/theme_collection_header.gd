extends MarginContainer
class_name ThemeCollectionHeader

var theme_element: Control
var image_texture = false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	#_setup_from_theme()
	ThemeManager.theme_updated.connect(_setup_from_theme)

func _setup_from_theme():
	if not ThemeManager.current_theme: return
	var new_element: Control
	if theme_element:
		theme_element.queue_free()
		theme_element = null
		#await get_tree().process_frame
	# The page's own list picks the header (see CollectionSettings.LISTS).
	var list: String = get_parent().collection_list if "collection_list" in get_parent() else "unknown_list"
	new_element = ThemeManager.instantiate_component(list + "_header")
	theme_element = new_element
	add_child(new_element)
	
func setup(sort_key):
	if not is_instance_valid(theme_element): _setup_from_theme()
	theme_element.setup(sort_key)
