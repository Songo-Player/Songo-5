@tool
extends RefCounted

# Creates a new, empty plugin in plugin_dev/plugins_raw: a plugin.json and an
# entry script (plugin.gd) extending SongoPlugin, ready to pack and enable.

const RAW_DIR := "res://plugin_dev/plugins_raw"

var destination := ""
var error := ""

# "My Cool Plugin" -> "MyCoolPlugin": the folder, rootDir and pck mount key.
static func folder_name_for(display_name: String) -> String:
	var out := ""
	var word_re := RegEx.create_from_string("[A-Za-z0-9]+")
	for m in word_re.search_all(display_name):
		var word := m.get_string()
		out += word.substr(0, 1).to_upper() + word.substr(1)
	return out

static func folder_taken(folder_name: String) -> bool:
	return DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(RAW_DIR.path_join(folder_name)))

func create_plugin(display_name: String) -> bool:
	display_name = display_name.strip_edges()
	var folder := folder_name_for(display_name)
	destination = RAW_DIR.path_join(folder)
	error = ""
	if display_name.is_empty() or folder.is_empty():
		error = "The name needs at least one letter or number."
		return false
	if folder_taken(folder):
		error = "A plugin folder named %s already exists." % folder
		return false
	var err := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(destination))
	if err != OK:
		error = "Couldn't create %s (%s)." % [destination, error_string(err)]
		return false
	# Written by hand rather than JSON.stringify, to keep plugin.json's usual
	# key order and tab indentation.
	var json := "{\n\t\"name\": %s,\n\t\"rootDir\": %s,\n\t\"version\": \"0.1\",\n\t\"author\": \"\",\n\t\"description\": \"\",\n\t\"entry\": \"plugin.gd\"\n}\n" % [JSON.stringify(display_name), JSON.stringify(folder)]
	var script := "extends SongoPlugin\n\n## %s.\n##\n## Plugin scripts are loaded out of a mounted pck, so don't declare class_name;\n## reach the plugin's other scripts with preload() or resolve_path().\n\nfunc _plugin_ready() -> void:\n\tpass\n" % display_name
	for pair in [["plugin.json", json], ["plugin.gd", script]]:
		var file := FileAccess.open(destination.path_join(pair[0]), FileAccess.WRITE)
		if file == null:
			error = "Couldn't write %s (%s)." % [destination.path_join(pair[0]), error_string(FileAccess.get_open_error())]
			return false
		file.store_string(pair[1])
	return true
