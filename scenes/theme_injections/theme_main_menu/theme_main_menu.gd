extends MarginContainer
class_name ThemeMainMenu

# Loaded by path when opened, so it doesn't compile before the first screen
const APP_INFO_PANEL = "res://scenes/app_info_panel/app_info_panel.tscn"
var songo_settings = SongoSettings.get_instance()
var theme_element: Control
var theme_path
var _scene_path
var _menu_visibility_snapshot: Dictionary = {}


func setup():
	pass

		
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	#_setup_from_theme()
	ThemeManager.theme_updated.connect(_tear_down_theme)
	if "setup" in theme_element:
		theme_element.setup()
		
func render_ui():
	pass
	
func handle_input(delta: float):
	# While music plays, select belongs to the song follow (back to the song view)
	if Input.is_action_just_pressed("select") && not SongoPlayer.is_playing():
		# The overlay is set up just after boot; nothing to show it in before then
		if UiHelper.overlay_container == null: return
		load(APP_INFO_PANEL).instantiate().open()
		
func _setup_from_theme():
	var new_element: Control
	if theme_element:
		theme_element.queue_free()
		await get_tree().process_frame
	new_element = ThemeManager.instantiate_component("main_menu")
	theme_path = ThemeManager.theme_path
	_scene_path = ThemeManager.get_component_path("main_menu")
	theme_element = new_element
	_menu_visibility_snapshot = songo_settings.menu_visibility.duplicate()
	add_child(new_element)

func _tear_down_theme():
	if theme_element:
		theme_element.queue_free()
		theme_element = null

func _menu_visibility_changed() -> bool:
	return songo_settings.menu_visibility != _menu_visibility_snapshot

func _on_tree_entered() -> void:
	if theme_element == null || ThemeManager.theme_path != theme_path || ThemeManager.get_component_path("main_menu") != _scene_path || _menu_visibility_changed():
		_setup_from_theme()
	await get_tree().process_frame
	$FocusFixTimer.start()
		

func focus_first_control(node: Node) -> bool:
	if node is Control:
		var c := node as Control
		if c.focus_mode != Control.FOCUS_NONE and c.visible:
			c.grab_focus()
			return true

	for child in node.get_children():
		if focus_first_control(child):
			return true

	return false


func _on_focus_fix_timer_timeout() -> void:
	var focused = get_viewport().gui_get_focus_owner() 
	if focused: return
	UiHelper.flash_message("Failed to focus menu item, manually focusing now.")
	focus_first_control(theme_element)
