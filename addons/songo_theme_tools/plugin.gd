@tool
extends EditorPlugin

# Adds the "Songo Themes" dock (theme_dock.gd), as the tab before History.

const ThemeDock := preload("theme_dock.gd")

var dock: Control

func _enter_tree() -> void:
	dock = ThemeDock.new()
	dock.name = "Songo Themes"
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, dock)
	_place_before_history()

func _exit_tree() -> void:
	if dock:
		remove_control_from_docks(dock)
		dock.queue_free()
		dock = null

# Called once the editor has restored its saved dock layout, which puts the
# dock back where it was last saved; place it again.
func _set_window_layout(_configuration: ConfigFile) -> void:
	_place_before_history()

# Moves the dock's tab in front of the History dock's, if they share a slot.
func _place_before_history() -> void:
	if dock == null or not dock.get_parent() is TabContainer:
		return
	var tabs: TabContainer = dock.get_parent()
	var history := tabs.get_node_or_null("History")
	if history == null or dock.get_index() == history.get_index() - 1:
		return
	var current := tabs.get_current_tab_control()
	tabs.move_child(dock, history.get_index() if dock.get_index() > history.get_index() else history.get_index() - 1)
	if current:
		tabs.current_tab = current.get_index()
