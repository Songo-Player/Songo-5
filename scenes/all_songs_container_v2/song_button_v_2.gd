extends MarginContainer

var index
var content_component = null
var _content_container = null

# An Unknown List item (plugin lists and the like) holds one "*ButtonContainer"
# per record type. Each row only ever shows one, so a stripped copy of the
# scene per type is built once and instantiated instead of the full scene for
# every row; its script must not reference another type's container nodes.
# Other lists' items have only their own container, which is kept.
static var _variant_cache = {}  # "scene_path::container" -> PackedScene

static func _container_for(record) -> String:
	if record is TagLibMusicRecord: return "SongButtonContainer"
	if record is TagLibAlbumRecord: return "AlbumButtonContainer"
	if record is TagLibArtistRecord: return "ArtistButtonContainer"
	if record is M3uCollection: return "PlaylistButtonContainer"
	return ""  # e.g. SettingRecord, which uses none of them

static func _get_variant(scene: PackedScene, keep_container: String) -> PackedScene:
	var key = "%s::%s" % [scene.resource_path, keep_container]
	if _variant_cache.has(key): return _variant_cache[key]
	var root = scene.instantiate()
	for child in root.get_children():
		if child.name.ends_with("ButtonContainer") and child.name != keep_container:
			root.remove_child(child)
			child.free()
	var packed = PackedScene.new()
	packed.pack(root)
	root.free()
	_variant_cache[key] = packed
	return packed

func _ready():
	pass

# The list this row is in (CollectionSettings.LISTS), from the page showing it.
func _collection_list() -> String:
	var node := get_parent()
	while node:
		if "collection_list" in node:
			return node.collection_list
		node = node.get_parent()
	return CollectionSettings.list_for_type(CollectionHelper.collection_type)

func setup_last_item():
	if content_component && "setup_last_item" in content_component:
		content_component.setup_last_item()
		
func set_focus():
	%Button.grab_focus()

func setup(record, index_arg):
	var container = _container_for(record)
	# Pooled rows can be recycled for a different record type; rebuild if so.
	if content_component != null and container != _content_container:
		remove_child(content_component)
		content_component.free()
		content_component = null
	if content_component == null:
		# The list's item: the theme's, or Songo Classic's (see ThemeManager.load_component)
		var scene := ThemeManager.load_component(_collection_list() + "_item")
		content_component = _get_variant(scene, container).instantiate()
		_content_container = container
		add_child(content_component)
		#await get_tree().process_frame
	# A list's own item scene only has the setup for the records that list shows.
	if record is TagLibMusicRecord and content_component.has_method("setup_music_record"):
		content_component.setup_music_record(record)
	if record is TagLibAlbumRecord and content_component.has_method("setup_album_record"):
		content_component.setup_album_record(record)
	if record is TagLibArtistRecord and content_component.has_method("setup_artist_record"):
		content_component.setup_artist_record(record)
	if record is M3uCollection and content_component.has_method("setup_playlist_record"):
		content_component.setup_playlist_record(record)
		if record.has_method("get_list_summary"):
			_override_playlist_summary(record.get_list_summary())
	if record is SettingRecord:
		_setup_settings_button(record)
	index = index_arg
	%Button.set_meta("item_index", index)

	if !%Button.pressed.is_connected(_song_button_pressed):
		%Button.pressed.connect(_song_button_pressed)
	
# Plugin lists reuse the playlist button, but "N songs totaling..." doesn't fit
# every list (e.g. radio streams have no length), so they can supply their own.
func _override_playlist_summary(summary: String):
	var summary_label = content_component.get_node_or_null("%PlaylistSummary")
	if summary_label is Label: summary_label.text = summary

func _setup_settings_button(setting_record):
	%Button.text = setting_record.name
	%Button.icon = setting_record.icon
	
func _song_button_pressed():
	var current_page = Controller.active_container
	if current_page.list_items is TagLibTrackList or current_page.list_items is Array[TagLibMusicRecord]:
		Controller.songs_panel(current_page.list_items, index)
	elif current_page.list_items is Array[SettingRecord]:
		current_page.list_items[index].trigger()
	elif current_page.list_items[index].has_method("activate"):
		current_page.list_items[index].activate()
	else:
		Controller.collection_list(current_page.list_items[index])

func _on_button_mouse_entered() -> void:
	%Button.grab_focus()


func _on_button_focus_entered() -> void:
	CollectionHelper.target_item_index = index
	if content_component && "_on_button_focus_entered" in content_component:
		content_component._on_button_focus_entered()

func _on_button_focus_exited() -> void:
	if content_component && "_on_button_focus_exited" in content_component:
		content_component._on_button_focus_exited()
