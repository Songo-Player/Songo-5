class_name ListCompanions
extends RefCounted

# A theme's list companions: scenes of its own choosing (a shuffle button, an
# info panel, anything) shown at the start of a collection list, scrolling
# with it. theme.json lists them per list, in order:
#
#	"list_companions": {
#		"song_list": [{"name": "Shuffle Button", "scene": "song_list_shuffle_button/song_list_shuffle_button.tscn"}]
#	}
#
# "scene" is relative to the theme folder. A list the theme doesn't name uses
# Songo Classic's companions; an empty array means none. Whether a companion
# shows is up to its own scene and script.
#
# A companion's script can have setup_companion(page), called once it's ready
# with the list page (AllSongsContainerV2) showing it. When the page opens,
# Songo focuses the first focusable control among its companions, else the
# first row.
#
# Shared by the app (ThemeManager) and the Songo Theme Tools dock.

const JSON_KEY := "list_companions"

## The entries a theme.json (parsed) gives a list, each {name, scene}
## with what's missing filled in; null when it doesn't name the list.
static func entries(data, list: String):
	var block = data.get(JSON_KEY) if data is Dictionary else null
	if not block is Dictionary or not block.get(list) is Array:
		return null
	var out := []
	for entry in block[list]:
		if entry is Dictionary and entry.get("scene") is String and entry["scene"] != "":
			out.append({
				"name": str(entry.get("name", entry["scene"].get_file().get_basename())),
				"scene": entry["scene"],
			})
	return out

## A companion's folder (and scene name) in the theme: <list>_<name in snake case>.
static func folder_name(list: String, companion_name: String) -> String:
	var slug := ""
	for c in companion_name.strip_edges().to_lower():
		slug += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") else "_"
	while "__" in slug:
		slug = slug.replace("__", "_")
	return "%s_%s" % [list, slug.trim_prefix("_").trim_suffix("_")]

static func scene_relative(list: String, companion_name: String) -> String:
	var folder := folder_name(list, companion_name)
	return "%s/%s.tscn" % [folder, folder]

## A list's entries as one line of JSON, keys in a fixed order.
static func entries_json(list_entries: Array) -> String:
	var parts := PackedStringArray()
	for entry in list_entries:
		parts.append('{"name": %s, "scene": %s}' % [JSON.stringify(str(entry["name"])), JSON.stringify(str(entry["scene"]))])
	return "[" + ", ".join(parts) + "]"
