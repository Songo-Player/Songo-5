extends BoxContainer

class_name AllSongsContainerV2

var songo_data = SongoDataResource.get_instance()
var music_records
var list_items = []
var collection
var album
var artist
var playlist

var override_return_focus: bool = false

var virtualized_list
# The theme's list companions for this page's list (see ListCompanions), in
# %CompanionsHost at the start of the list.
var companions: Array[Node] = []
var bar_scrolling = false
var sort_options
var sort_index = 0
var focused_song:
	get: return get_focused_song()
	
	
# Which of the theme's collection settings this page uses (see CollectionSettings)
var collection_list := "unknown_list"

func _ready():
	ThemeManager.theme_updated.connect(_apply_collection_settings)
	ThemeManager.theme_updated.connect(_build_companions)
	_apply_collection_settings()

func _notification(what: int) -> void:
	# ListSectionOuterMargin's margins come from the Godot theme.
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready():
		_apply_collection_settings()

# Layout, fades and margins come from the theme's collection_settings for this
# page's list. The rows scroll through the margins (the list doesn't clip
# them) but the scrollbar stays inside, so a margin as wide as its side's fade
# keeps the scrollbar out of the fade. A margin the theme doesn't set is
# ListSectionOuterMargin's, widened to the fade.
func _apply_collection_settings():
	if not is_inside_tree(): return
	var settings := ThemeManager.get_collection_settings(collection_list)
	var layout: String = settings["layout"]
	vertical = CollectionSettings.is_vertical(layout)
	move_child($ThemeCollectionHeader, 0 if CollectionSettings.header_first(layout) else -1)
	%Fade.set_fades(settings["list_top_fade"], settings["list_bottom_fade"], settings["list_left_fade"], settings["list_right_fade"])
	for fade in CollectionSettings.FADES:
		var margin: String = "margin_" + CollectionSettings.FADE_SIDES[fade]
		var value: int = settings[CollectionSettings.FADE_MARGINS[fade]]
		if value < 0:
			value = maxi(get_theme_constant(margin, "ListSectionOuterMargin"), settings[fade])
		%VirtualizedListContainer.add_theme_constant_override(margin, value)

func get_focused_song():
	return virtualized_list.focused_item if virtualized_list else null

const HORIZONTAL_LIST_SCENE = "res://scenes/all_songs_container_v2/horizontal_virtualized_list.tscn"

# The scene holds a vertical list (VirtualizedList). A list whose collection
# settings say "horizontal" gets a HorizontalVirtualizedList in its place, with
# the list companions at the start of its row. Picked once, when the page is set up.
func _build_list() -> void:
	virtualized_list = %VirtualizedList
	if ThemeManager.get_collection_settings(collection_list)["list_direction"] != "horizontal":
		return
	var vertical_list: Control = %VirtualizedList
	var horizontal_list: HorizontalVirtualizedList = load(HORIZONTAL_LIST_SCENE).instantiate()
	vertical_list.add_sibling(horizontal_list)
	var host: BoxContainer = %CompanionsHost
	_move_into(host, horizontal_list.get_node("%Row"))
	horizontal_list.get_node("%Row").move_child(host, 0)
	host.vertical = false
	host.size_flags_horizontal = Control.SIZE_FILL
	# Not stretched to the row's height: companions size themselves.
	host.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_move_into(%PlaylistGuide, horizontal_list.get_node("%ListSectionInnerMargin"))
	vertical_list.get_parent().remove_child(vertical_list)
	vertical_list.queue_free()
	virtualized_list = horizontal_list

# Moves one of this scene's nodes elsewhere in it, keeping it owned by the
# scene (so its %name still works). Unowned while it moves, so Godot doesn't
# warn about the moment it's outside its owner.
func _move_into(node: Node, new_parent: Node) -> void:
	var scene_owner := node.owner
	node.owner = null
	node.get_parent().remove_child(node)
	new_parent.add_child(node)
	node.owner = scene_owner

func _is_song_list() -> bool:
	return collection_list == "song_list"

# Puts the theme's companions for this list (ThemeManager.get_list_companions)
# in %CompanionsHost, each set up with this page once it's ready.
func _build_companions() -> void:
	for node in companions:
		node.queue_free()
	companions.clear()
	for companion in ThemeManager.get_list_companions(collection_list):
		if not ResourceLoader.exists(companion["path"]):
			push_warning("List companion %s: no scene at %s" % [companion["name"], companion["path"]])
			continue
		var node: Node = load(companion["path"]).instantiate()
		%CompanionsHost.add_child(node)
		companions.append(node)
		if node.is_node_ready():
			_setup_companion(node)
		else:
			node.ready.connect(_setup_companion.bind(node), CONNECT_ONE_SHOT)
	%CompanionsHost.visible = not companions.is_empty()
	if virtualized_list:
		virtualized_list.top_wrap_button = companion_focus_target()

func _setup_companion(node: Node) -> void:
	if is_instance_valid(node) and node.has_method("setup_companion"):
		node.setup_companion(self)

## The first focusable control among the list companions (what the page
## focuses first, and where the list wraps to), or null.
func companion_focus_target() -> Control:
	if not %CompanionsHost.visible:
		return null
	for node in companions:
		var target := _first_focusable(node)
		if target:
			return target
	return null

func _first_focusable(node: Node) -> Control:
	if node is CanvasItem and not node.visible:
		return null
	if node is Control and node.focus_mode != Control.FOCUS_NONE:
		return node
	for child in node.get_children():
		var found := _first_focusable(child)
		if found:
			return found
	return null

func _is_horizontal_list() -> bool:
	return virtualized_list is HorizontalVirtualizedList

func setup_collection(collection_arg):
	collection = collection_arg
	collection_list = CollectionSettings.list_for_type(CollectionHelper.collection_type)
	_build_list()
	_build_companions()
	_apply_collection_settings()
	if collection is Object and "music_records" in collection:
		list_items = collection.music_records
	else:
		list_items = collection
	sort_options = CollectionHelper.sort_options
	# Sorting reorders list_items in place, so a sortable page works on a copy
	# rather than the collection's own list (All Songs, a playlist's tracks).
	if sort_options:
		list_items = list_items.duplicate()
	CollectionHelper.set_list_items(list_items)
	if sort_options:
		#Callable(SongoSort, sort_options[sort_index]).call(list_items)
		$ThemeCollectionHeader.setup(sort_options[sort_index])
	else:
		$ThemeCollectionHeader.setup(false)

	await virtualized_list.ready
	virtualized_list.setup(list_items, "res://scenes/all_songs_container_v2/song_button_v2.tscn")
	default_focus()
	virtualized_list.scroll_to_start()
	var scroll_bar = virtualized_list.get_list_scroll_bar()
	scroll_bar.focus_entered.connect(func(): bar_scrolling = true )
	virtualized_list.top_wrap_button = companion_focus_target()

	if collection is M3uCollection:
		collection.item_removed.connect(_on_item_removed)

func _on_item_removed(music_record):
	# list_items is a copy of the playlist's tracks, so drop the removed one
	# here too before the list redraws from it.
	var index = list_items.find(music_record)
	if index != -1:
		list_items.remove_at(index)
	virtualized_list.remove_focused_item()
	#if Controller.active_container is ThemeMainSongView:
		#Controller.skip_refocus = true

	
func render_ui():
	if playlist:
		%PlaylistGuide.visible = music_records.size() == 0


func handle_input(delta: float):	
	if Input.is_action_just_pressed("back"):
		Controller.nav_back()
	if Input.is_action_just_pressed("x"):
		if _is_song_list():
			kick_off_shuffle()
	# Sorting is on the direction the list doesn't use: left beside a vertical
	# list, up above a horizontal one (whose scrollbar is below it).
	if Input.is_action_just_pressed("ui_up" if _is_horizontal_list() else "ui_left"):
		if bar_scrolling:
			bar_scrolling = false;
		else:
			if sort_options.size() == 0: 
				UiHelper.flash_message("Sorting not available for this list")
				return
				
			if list_items.size() == 0:
				UiHelper.flash_message("... what exactly are you trying to sort?")
				return
				
			if list_items.size() == 1:
				UiHelper.flash_message("... there's only one here. Sorting anyways")
	
			sort_index = (sort_index+1) % sort_options.size()
			var sort_key = sort_options[sort_index]
			Callable(SongoSort, sort_key).call(list_items)
			virtualized_list.scroll_to_start()
			virtualized_list.data_items = list_items
			virtualized_list.update_visible_items()
			default_focus()
			$ThemeCollectionHeader.setup(sort_options[sort_index])
	
func kick_off_shuffle():
	if list_items.size() == 0: return
	Controller.songs_panel(list_items, 0, SongoPlayer.MODE.SHUFFLE)

func truncate_with_ellipsis(text: String, limit: int) -> String:
	if text.length() <= limit:
		return text
	return text.substr(0, limit) + "…"
	
func default_focus():
	var target := companion_focus_target()
	if target:
		target.grab_focus()
	else:
		virtualized_list.focus_first()

	
func _on_tree_entered() -> void:
	_apply_collection_settings()
	if Controller.skip_refocus:
		await get_tree().process_frame
		call_deferred("default_focus")
