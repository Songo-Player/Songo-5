@tool
extends MarginContainer

# Songo Classic's main menu: shows the layout the main_menu_layout setting
# picks, and swaps it when the setting has changed since the menu was last
# shown (the app keeps this scene and re-adds it to the tree).

const LAYOUTS := {
	"b": "res://internal_themes/SongoClassic/main_menu_2/main_menu_2.tscn",
	"c": "res://internal_themes/SongoClassic/main_menu_3/main_menu_3.tscn",
	"d": "res://internal_themes/SongoClassic/main_menu_4/main_menu_4.tscn",
}
const DEFAULT_LAYOUT := "c"

var _layout := ""
var _menu: Control

func _ready() -> void:
	tree_entered.connect(_on_tree_entered)
	_show_layout(_selected_layout())

func _on_tree_entered() -> void:
	var layout := _selected_layout()
	if layout == _layout:
		return
	# Off the tree now; the new one goes in once this node has finished entering.
	if _menu:
		remove_child(_menu)
		_menu.queue_free()
		_menu = null
	_show_layout.call_deferred(layout)

func _show_layout(layout: String) -> void:
	_layout = layout
	_menu = load(LAYOUTS[layout]).instantiate()
	add_child(_menu)

func _selected_layout() -> String:
	if Engine.is_editor_hint():
		return DEFAULT_LAYOUT
	var layout = ThemeManager.settings.get("main_menu_layout", DEFAULT_LAYOUT)
	return layout if LAYOUTS.has(layout) else DEFAULT_LAYOUT
