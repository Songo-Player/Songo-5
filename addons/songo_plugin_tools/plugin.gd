@tool
extends EditorPlugin

# Adds the "Songo Plugins" dock (plugin_dock.gd): right after the "Songo Themes"
# dock when it shares the slot, otherwise as the tab before History.

const PluginDock := preload("plugin_dock.gd")

var dock: Control

func _enter_tree() -> void:
	dock = PluginDock.new()
	dock.name = "Songo Plugins"
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, dock)
	_place_tab()

func _exit_tree() -> void:
	if dock:
		remove_control_from_docks(dock)
		dock.queue_free()
		dock = null

# Called once the editor has restored its saved dock layout, which puts the
# dock back where it was last saved; place it again.
func _set_window_layout(_configuration: ConfigFile) -> void:
	_place_tab()

func _place_tab() -> void:
	if dock == null or not dock.get_parent() is TabContainer:
		return
	var tabs: TabContainer = dock.get_parent()
	var anchor := tabs.get_node_or_null("Songo Themes")
	var target := -1
	if anchor != null:
		target = anchor.get_index() + (0 if dock.get_index() < anchor.get_index() else 1)
	else:
		var history := tabs.get_node_or_null("History")
		if history == null:
			return
		target = history.get_index() - (1 if dock.get_index() < history.get_index() else 0)
	if dock.get_index() == target:
		return
	var current := tabs.get_current_tab_control()
	tabs.move_child(dock, target)
	if current:
		tabs.current_tab = current.get_index()
