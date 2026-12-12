class_name CollectionSettings
extends RefCounted

# How a theme lays out each kind of collection page (the song, album, artist
# and playlist lists), from theme.json's "collection_settings" block:
#
#	"collection_settings": {
#		"song_list": {"layout": "vertical_header_list", "list_direction": "vertical", "list_top_fade": 0, "list_bottom_fade": 16, "list_left_fade": 0, "list_right_fade": 0,
#			"list_top_margin": 8, "list_bottom_margin": 16, "list_left_margin": 0, "list_right_margin": 3},
#		...
#	}
#
# Lists or keys a theme leaves out use DEFAULTS. Fades and margins are in
# pixels. Each side's margin is the space between the list and the page edge
# there: the list's rows still scroll through it (the list doesn't clip them)
# but its scrollbar stays inside, so a margin as wide as that side's fade keeps
# the scrollbar out of the fade. A margin a theme leaves out (-1) is the
# Godot theme's ListSectionOuterMargin, widened to the fade (see
# AllSongsContainerV2).
#
# Shared by the app and the Songo Theme Tools dock, which edits the block.

const JSON_KEY := "collection_settings"

const LISTS: Array[String] = ["song_list", "album_list", "artist_list", "playlist_list", "unknown_list"]
const LIST_NAMES := {
	"song_list": "Song List",
	"album_list": "Album List",
	"artist_list": "Artist List",
	"playlist_list": "Playlist List",
	"unknown_list": "Unknown List",
}

# Orientation, then which comes first: the collection header or the list.
const LAYOUTS: Array[String] = ["horizontal_header_list", "horizontal_list_header", "vertical_header_list", "vertical_list_header"]
const LAYOUT_NAMES := {
	"horizontal_header_list": "Horizontal Header List",
	"horizontal_list_header": "Horizontal List Header",
	"vertical_header_list": "Vertical Header List",
	"vertical_list_header": "Vertical List Header",
}

# Which way the list's items run and scroll: a column (VirtualizedList) or a
# row (HorizontalVirtualizedList).
const LIST_DIRECTIONS: Array[String] = ["vertical", "horizontal"]
const LIST_DIRECTION_NAMES := {
	"vertical": "Vertical",
	"horizontal": "Horizontal",
}

const FADES: Array[String] = ["list_top_fade", "list_bottom_fade", "list_left_fade", "list_right_fade"]
const FADE_NAMES := {
	"list_top_fade": "Top Fade",
	"list_bottom_fade": "Bottom Fade",
	"list_left_fade": "Left Fade",
	"list_right_fade": "Right Fade",
}
# Each fade's margin, on the same side.
const FADE_MARGINS := {
	"list_top_fade": "list_top_margin",
	"list_bottom_fade": "list_bottom_margin",
	"list_left_fade": "list_left_margin",
	"list_right_fade": "list_right_margin",
}
# The margin side each fade is on.
const FADE_SIDES := {
	"list_top_fade": "top",
	"list_bottom_fade": "bottom",
	"list_left_fade": "left",
	"list_right_fade": "right",
}

const DEFAULTS := {
	"layout": "horizontal_header_list",
	"list_direction": "vertical",
	"list_top_fade": 0,
	"list_bottom_fade": 16,
	"list_left_fade": 0,
	"list_right_fade": 0,
	"list_top_margin": -1,
	"list_bottom_margin": -1,
	"list_left_margin": -1,
	"list_right_margin": -1,
}

## The list a collection page shows, from CollectionHelper.collection_type.
static func list_for_type(type_name: String) -> String:
	match type_name:
		"ALL_SONGS", "ALBUM_SONGS", "ARTIST_SONGS", "PLAYLIST_SONGS": return "song_list"
		"ALBUMS": return "album_list"
		"ARTISTS": return "artist_list"
		"PLAYLISTS": return "playlist_list"
	return "unknown_list"

## One list's settings from a "collection_settings" block, with DEFAULTS for
## whatever is missing or not usable.
static func resolve(block, list: String) -> Dictionary:
	var result := DEFAULTS.duplicate()
	var entry = block.get(list) if block is Dictionary else null
	if not entry is Dictionary:
		return result
	if str(entry.get("layout", "")) in LAYOUTS:
		result["layout"] = str(entry["layout"])
	if str(entry.get("list_direction", "")) in LIST_DIRECTIONS:
		result["list_direction"] = str(entry["list_direction"])
	for fade in FADES:
		var value = entry.get(fade)
		if value is float or value is int:
			result[fade] = maxi(int(value), 0)
		var margin = entry.get(FADE_MARGINS[fade])
		if margin is float or margin is int:
			result[FADE_MARGINS[fade]] = maxi(int(margin), 0)
	return result

static func is_vertical(layout: String) -> bool:
	return layout.begins_with("vertical")

static func header_first(layout: String) -> bool:
	return layout.ends_with("header_list")

## One list's entry as a line of JSON, keys in a fixed order.
static func entry_json(settings: Dictionary) -> String:
	var parts := PackedStringArray([
		'"layout": %s' % JSON.stringify(settings.get("layout", DEFAULTS["layout"])),
		'"list_direction": %s' % JSON.stringify(settings.get("list_direction", DEFAULTS["list_direction"])),
	])
	for fade in FADES:
		parts.append('"%s": %d' % [fade, int(settings.get(fade, DEFAULTS[fade]))])
	for fade in FADES:
		var margin: String = FADE_MARGINS[fade]
		var value := int(settings.get(margin, DEFAULTS[margin]))
		if value >= 0:
			parts.append('"%s": %d' % [margin, value])
	return "{" + ", ".join(parts) + "}"
