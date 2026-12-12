extends Node

signal theme_updated
signal theme_settings_updated
var current_theme
var theme_path
## Songo Classic: the last fallback when no other theme can be found, and the
## base theme whose settings every theme's are merged with (default_theme).
const BASE_THEME_PATH = "res://internal_themes/SongoClassic"
## The theme Songo uses until one is picked in UI and Customization, and when
## the saved one can't be found: songo.conf's "theme" (see resolve_theme), or
## Songo Classic when that's "default" or can't be found either.
var default_theme_path: String:
	get: return _get_default_theme_path()
## Songo Classic's parsed theme.json, whose settings every theme's are merged with
var default_theme
const THEME_CONF_KEY = "theme"
const INTERNAL_THEMES_DIR = "res://internal_themes"
const USER_THEMES_DIR = "user://external_themes"
const ADJACENT_THEMES_DIR_NAME = "songo_themes"
var _default_theme_path := ""
## Starts Songo in a theme for one run, without changing the saved theme:
## either the -- --songo-theme=<theme folder> argument, or the SONGO_RUN_THEME
## environment variable, which Songo Theme Tools' "Start Songo w/ Theme" sets.
const RUN_THEME_ARG := "--songo-theme="
const RUN_THEME_ENV := "SONGO_RUN_THEME"
const THEMABLE_COMPONENTS = ["main_menu", "background_root", "header", "main_song_view", "footer",
	"song_list_header", "song_list_item", "album_list_header", "album_list_item",
	"artist_list_header", "artist_list_item", "playlist_list_header", "playlist_list_item",
	"unknown_list_header", "unknown_list_item"]
var settings = {}
var settings_info
## The current theme's theme.json "collection_settings" (see CollectionSettings
## and get_collection_settings).
var collection_settings := {}
# Per list, collection_settings values the theme's code set while running
# (set_collection_settings_override).
var _collection_overrides := {}
var settings_path:
	get: return get_settings_path()

func get_settings_path():
	var name = current_theme["name"]
	var version = current_theme["version"]
	return ProjectSettings.globalize_path("user://theme-settings-%s-%s.json" % [name, version])

## The theme folder a run was started with (RUN_THEME_ARG or RUN_THEME_ENV), or "".
func run_theme_override() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(RUN_THEME_ARG):
			return arg.substr(RUN_THEME_ARG.length())
	return OS.get_environment(RUN_THEME_ENV)

## Whether a theme folder is there to use (it has a theme.json).
func theme_exists(theme_dir: String) -> bool:
	return theme_dir != "" and FileAccess.file_exists(theme_dir.path_join("theme.json"))

## A theme folder for a name or path, or "" if there's no such theme. A path
## (res://, user:// or an absolute one) is used as it is. A name is a theme's
## folder name, looked for in Songo's internal themes, then user://external_themes,
## then the songo_themes folder beside Songo (see find_songo_themes_dir).
func resolve_theme(name_or_path: String) -> String:
	name_or_path = name_or_path.strip_edges()
	if name_or_path == "": return ""
	if name_or_path.contains("/"):
		return name_or_path if theme_exists(name_or_path) else ""
	var dirs := [INTERNAL_THEMES_DIR, USER_THEMES_DIR]
	var adjacent := find_songo_themes_dir()
	if adjacent != "": dirs.append(adjacent)
	for dir in dirs:
		var candidate: String = dir.path_join(name_or_path)
		if theme_exists(candidate): return candidate
	return ""

## The songo_themes folder beside Songo: next to the executable or up to 3
## levels above it. "" if there isn't one.
func find_songo_themes_dir() -> String:
	var base := OS.get_executable_path().get_base_dir()
	for i in range(4):
		var candidate := base.path_join(ADJACENT_THEMES_DIR_NAME)
		if DirAccess.dir_exists_absolute(candidate):
			return candidate
		base = base.get_base_dir()
	return ""

# Worked out once: songo.conf doesn't change while Songo runs
func _get_default_theme_path() -> String:
	if _default_theme_path != "": return _default_theme_path
	_default_theme_path = BASE_THEME_PATH
	var configured := SongoConf.get_value(THEME_CONF_KEY)
	if configured != "":
		var resolved := resolve_theme(configured)
		if resolved != "":
			_default_theme_path = resolved
		else:
			push_warning("ThemeManager: songo.conf theme \"%s\" wasn't found, using Songo Classic" % configured)
	if not theme_exists(_default_theme_path):
		_default_theme_path = BASE_THEME_PATH
	return _default_theme_path

## Applies a theme by folder. "" (no theme picked yet) or a theme that can't be
## found uses the default theme (default_theme_path), and Songo Classic if that
## can't be found either.
func set_current_theme(theme_path_arg):
	_collection_overrides.clear()
	default_theme = parse_theme_json(BASE_THEME_PATH)
	if not theme_exists(theme_path_arg): theme_path_arg = default_theme_path
	if not theme_exists(theme_path_arg): theme_path_arg = BASE_THEME_PATH

	# An external theme's scenes are in its theme.pck; one that won't mount
	# can't show anything, so Songo Classic is used instead. Internal themes
	# are part of Songo itself.
	if not theme_path_arg.begins_with("res://") and not ProjectSettings.load_resource_pack(theme_path_arg.path_join("theme.pck")):
		push_error("Couldn't load the theme pack at %s; using Songo Classic." % theme_path_arg)
		theme_path_arg = BASE_THEME_PATH

	for conn in theme_settings_updated.get_connections():
		theme_settings_updated.disconnect(conn.callable)
		
	if theme_path_arg == "": return
	current_theme = parse_theme_json(theme_path_arg)
	theme_path = theme_path_arg

	if current_theme.has("settings"):
		setup_theme_settings(current_theme["settings"])
	else:
		settings = {}
		settings_info = {}
		
	var gd_theme_path := get_godot_theme_path(theme_path_arg)
	if gd_theme_path != "":
		var user_theme: Theme = load(gd_theme_path)
		collection_settings = _read_collection_settings(current_theme)
		UiHelper.apply_user_theme(user_theme)
	else:
		collection_settings = _read_collection_settings(current_theme)
		var base_theme = load("res://assets/songo_base_theme.tres")
		get_tree().root.theme = base_theme
		if UiHelper.transform_container:
			UiHelper.transform_container.theme = base_theme
	theme_updated.emit()
	
# A theme's Godot Theme, if it has one, is always theme.tres in the theme's
# root folder (next to theme.json). Returns "" when there isn't one, and the
# base theme is used on its own. ResourceLoader.exists covers internal themes
# in exported builds (where the .tres is remapped); FileAccess covers external
# themes, whose theme.tres is a plain file beside the pck.
func get_godot_theme_path(theme_dir: String) -> String:
	var path := theme_dir.path_join("theme.tres")
	if ResourceLoader.exists(path) or FileAccess.file_exists(path):
		return path
	return ""

## One collection page's layout and fades (see CollectionSettings), by list:
## song_list, album_list, artist_list, playlist_list or unknown_list. Any
## override the theme's code has set (set_collection_settings_override) wins
## over theme.json.
func get_collection_settings(list: String) -> Dictionary:
	if not _collection_overrides.has(list):
		return CollectionSettings.resolve(collection_settings, list)
	var entry: Dictionary = collection_settings.get(list, {}).duplicate() if collection_settings.get(list) is Dictionary else {}
	entry.merge(_collection_overrides[list], true)
	return CollectionSettings.resolve({list: entry}, list)

## Lets a theme's code change a list's collection settings while Songo runs,
## e.g. from one of its settings: values are collection_settings keys
## ({"list_direction": "horizontal", ...}); an empty Dictionary clears them.
## Pages opened afterwards use them. Cleared when the theme changes.
func set_collection_settings_override(list: String, values: Dictionary) -> void:
	if values.is_empty():
		_collection_overrides.erase(list)
	else:
		_collection_overrides[list] = values.duplicate()

# The theme's "collection_settings" block, with Songo Classic's settings for
# any list it doesn't set.
func _read_collection_settings(theme_json) -> Dictionary:
	var block := {}
	var classic = default_theme.get(CollectionSettings.JSON_KEY) if default_theme is Dictionary else null
	if classic is Dictionary:
		block = classic.duplicate(true)
	var own = theme_json.get(CollectionSettings.JSON_KEY) if theme_json is Dictionary else null
	if own is Dictionary:
		block.merge(own, true)
	return block

## The scene theme.json names for a component, as a res:// path; "" when it
## names none. It may not be there: get_component_path checks.
func get_scene_path(scene_name: String) -> String:
	if not current_theme or not current_theme.get("components") is Dictionary:
		return ""
	var relative = current_theme["components"].get(scene_name)
	return _theme_file_path(relative) if relative is String else ""

## A component's scene (THEMABLE_COMPONENTS): the theme's when theme.json
## names one that's there, else Songo Classic's. "" if neither has it.
func get_component_path(component: String) -> String:
	var path := get_scene_path(component)
	if path != "" and ResourceLoader.exists(path):
		return path
	return default_component_path(component)

## Songo Classic's scene for a component; "" if it has none.
func default_component_path(component: String) -> String:
	if not default_theme is Dictionary or not default_theme.get("components") is Dictionary:
		return ""
	var relative = default_theme["components"].get(component)
	return BASE_THEME_PATH.path_join(relative) if relative is String else ""

## A component's scene, loaded: the theme's, or Songo Classic's when the
## theme's is missing or won't load (a theme made for an older Songo). Null
## only if Songo Classic's won't load either.
func load_component(component: String) -> PackedScene:
	var path := get_component_path(component)
	var scene = load(path) if path != "" else null
	var fallback := default_component_path(component)
	if not scene is PackedScene and fallback != "" and fallback != path:
		push_warning("Couldn't load %s; using Songo Classic's %s." % [path, component])
		scene = load(fallback)
	return scene if scene is PackedScene else null

## A new instance of a component's scene (see load_component).
func instantiate_component(component: String) -> Node:
	var scene := load_component(component)
	return scene.instantiate() if scene else null

# A path in theme.json (relative to the theme folder) as a res:// path.
func _theme_file_path(relative: String) -> String:
	if theme_path.begins_with("res://"):
		# Already project-relative — components live directly under theme_path.
		return "%s/%s" % [theme_path, relative]

	# theme_path is external (user://, an OS path, mounted SD path, etc).
	# The pck's internal mount root is derived from the theme's own directory
	# name, e.g. ".../external_themes/XBopRed" -> "XBopRed".
	var theme_dir_name = theme_path.get_file()
	return "res://theme_dev/themes_raw/%s/%s" % [theme_dir_name, relative]

## The list companions a list shows (see ListCompanions), in order, as
## [{name, path}]: the theme's, or Songo Classic's for a list it doesn't name.
func get_list_companions(list: String) -> Array:
	var own = ListCompanions.entries(current_theme, list) if current_theme else null
	var from_default: bool = own == null
	var entries = ListCompanions.entries(default_theme, list) if from_default and default_theme else own
	var out := []
	for entry in entries if entries != null else []:
		var path: String = BASE_THEME_PATH.path_join(entry["scene"]) if from_default else _theme_file_path(entry["scene"])
		out.append({"name": entry["name"], "path": path})
	return out

## A collection page's header or item scene path (part: "header" or "item")
## for a list (see CollectionSettings.LISTS): the "<list>_<part>" component
## (see get_component_path).
func get_list_scene_path(list: String, part: String) -> String:
	return get_component_path("%s_%s" % [list, part])

# A setting can list "visible_when": { "other_setting": [allowed values] } to only
# show while every listed setting has one of its allowed values. A listed setting
# the current theme doesn't have is ignored, since it can't rule anything out.
func is_setting_visible(key: String) -> bool:
	var visible_when: Dictionary = settings_info[key].get("visible_when", {})
	for other_key in visible_when:
		if settings.has(other_key) and not settings[other_key] in visible_when[other_key]:
			return false
	return true

# The setting that a "visible_when" setting is displayed under, or "" if it has none.
# With several listed, this is the last one defined so it's shown below all of them.
func get_setting_parent(key: String) -> String:
	var visible_when: Dictionary = settings_info[key].get("visible_when", {})
	var parent := ""
	for other_key in settings_info:
		if other_key != key and visible_when.has(other_key) and settings.has(other_key):
			parent = other_key
	return parent

func refresh_theme():
	theme_settings_updated.emit()

func parse_theme_json(theme_dir_path):
	var file := FileAccess.open(theme_dir_path+"/theme.json", FileAccess.READ)
	if file == null:
		file = FileAccess.open("res://internal_themes/SongoClassic/theme.json", FileAccess.READ)
		#return {}

	var json = JSON.parse_string(file.get_as_text())
	return json if typeof(json) == TYPE_DICTIONARY else {}

func setup_theme_settings(settings_info_map):
	var mod_settings_info_map = settings_info_map.duplicate()
	settings = load_theme_settings()	
	mod_settings_info_map.merge(default_theme["settings"], true)
	settings_info = mod_settings_info_map
	if settings == {}:
		settings = build_from_defaults(settings_info_map)
		save_theme_settings()
		print("Creating theme settings")
	else:
		print("Found theme settings")
		_add_missing_settings(settings_info_map)

# Settings added to a theme since its settings file was saved would otherwise
# never appear, as the settings page only shows keys that were saved.
func _add_missing_settings(settings_info_map) -> void:
	var added := false
	var defaults = build_from_defaults(settings_info_map)
	for key in defaults:
		if not settings.has(key):
			settings[key] = defaults[key]
			added = true
	if added:
		save_theme_settings()

func build_from_defaults(settings_info_map):
	var built_settings = {}
	for setting_key in settings_info_map.keys():
		built_settings[setting_key] = settings_info_map[setting_key]["default"]
	
	var missing_components = THEMABLE_COMPONENTS.filter(func(item): return not item in current_theme["components"].keys())
	if missing_components.size() == 0:
		return built_settings
	
	for key in default_theme["settings"].keys():
		var default_dependents = default_theme["settings"][key]["dependents"]
		if arrays_share_element(default_dependents, missing_components):
			built_settings[key] = default_theme["settings"][key]["default"]
	
	return built_settings

func arrays_share_element(a: Array, b: Array) -> bool:
	for item in a:
		if item in b:
			return true
	return false
	
func load_theme_settings() -> Dictionary:
	var file := FileAccess.open(settings_path, FileAccess.READ)
	if file == null:
		return {}

	var json = JSON.parse_string(file.get_as_text())
	return json if typeof(json) == TYPE_DICTIONARY else {}
	
func save_theme_settings() -> void:
	var file := FileAccess.open(settings_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(settings, "\t"))
	ThemeManager.refresh_theme()
