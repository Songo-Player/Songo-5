extends PanelContainer

# Loaded by path rather than referenced from the scene, so none of this loads
# until the first list page opens.
const LIST_VISUALIZERS_PATH = "res://internal_themes/Ringing/background_root/list_level_visualizers.tscn"
# The same dots as rows along the top, for pages whose list runs sideways.
const TOP_VISUALIZERS_PATH = "res://internal_themes/Ringing/background_root/list_level_visualizers_top.tscn"

# Space kept above a sideways list for the top visualizer.
const TOP_ROOM := 104

# The lists the Collection Layout setting turns sideways, and their collection
# settings when it does: no room kept on the left for the visualizer (it moves
# to the top, so the room goes there), and the fades on the ends the list
# scrolls to.
const COLLECTION_LAYOUT_LISTS := ["album_list", "artist_list", "playlist_list"]
const HORIZONTAL_COLLECTION_SETTINGS := {
	"list_direction": "horizontal",
	"list_top_fade": 0, "list_bottom_fade": 0, "list_left_fade": 32, "list_right_fade": 32,
	"list_top_margin": TOP_ROOM, "list_bottom_margin": 16, "list_left_margin": 32, "list_right_margin": 32,
}

@onready var songo_settings = SongoSettings.get_instance()

var _list_visualizers: Control
var _top_visualizers: Control

func _ready() -> void:
	set_process(false)
	_update_element()
	ThemeManager.theme_settings_updated.connect(_update_element)
	Controller.page_changed.connect(_on_page_changed)

func _process(_delta: float):
	_update_visualizer_margin()

func _update_visualizer_margin():
	if _list_visualizers:
		_list_visualizers.add_theme_constant_override("margin_left", songo_settings.content_margin-20)
	if _top_visualizers:
		_top_visualizers.add_theme_constant_override("margin_left", songo_settings.content_margin)
		_top_visualizers.add_theme_constant_override("margin_right", songo_settings.content_margin)
		# Along the top of the page area, under the header.
		var page_area: Control = UiHelper.content_margin_container
		if page_area and page_area.is_inside_tree():
			var above := page_area.get_global_rect().position.y - global_position.y
			_top_visualizers.add_theme_constant_override("margin_top", int(maxf(above, 0.0)) + 8)

func _update_element():
	# Collection Layout: albums, artists and playlists as rows (theme.json's
	# collection_settings) or running sideways. Pages opened after a change
	# use it.
	var sideways: bool = ThemeManager.settings.get("collection_layout", "vertical") == "horizontal"
	for list in COLLECTION_LAYOUT_LISTS:
		ThemeManager.set_collection_settings_override(list, HORIZONTAL_COLLECTION_SETTINGS if sideways else {})

func _on_page_changed():
	var active_container = Controller.active_container
	var is_list_page = not (active_container is ThemeMainMenu || Controller.is_song_view(active_container))
	# Pages whose list runs sideways get the dots along the top instead.
	var sideways: bool = is_list_page and active_container.has_method("_is_horizontal_list") and active_container._is_horizontal_list()

	if is_list_page and not sideways and _list_visualizers == null:
		_list_visualizers = _add_visualizers(LIST_VISUALIZERS_PATH)
	if sideways and _top_visualizers == null:
		_top_visualizers = _add_visualizers(TOP_VISUALIZERS_PATH)
	_show(_list_visualizers, is_list_page and not sideways)
	_show(_top_visualizers, sideways)
	_update_visualizer_margin()
	set_process(is_list_page)

func _add_visualizers(path: String) -> Control:
	var visualizers: Control = load(path).instantiate()
	add_child(visualizers)
	return visualizers

func _show(visualizers: Control, shown: bool) -> void:
	if visualizers == null: return
	visualizers.visible = shown
	# Hidden nodes keep running _process, which would keep reading the spectrum
	visualizers.process_mode = Node.PROCESS_MODE_INHERIT if shown else Node.PROCESS_MODE_DISABLED
