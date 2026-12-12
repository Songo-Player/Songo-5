extends MarginContainer

#@onready var virtualized_list = Controller.active_container.virtualized_list
var top_threshold = 100.0
var virtualized_list = null

func _ready() -> void:
	if "virtualized_list" in Controller.active_container:
		virtualized_list = Controller.active_container.virtualized_list

func _process(_delta: float) -> void:
	if virtualized_list == null: return

	
# Two views in one scene: RowView (cover beside the text) when the list runs
# down the page, CardView (cover above the text) when it runs sideways, as it
# does with Collection Layout set to Horizontal.
# Extra room under the button in the sideways list, above the scrollbar.
const HORIZONTAL_BOTTOM_MARGIN := 12

var _horizontal := false
var _layout_set := false

func _in_horizontal_list() -> bool:
	var node := get_parent()
	while node:
		if node is HorizontalVirtualizedList: return true
		node = node.get_parent()
	return false

# Once, when first set up (the row is in its list by then).
func _set_layout() -> void:
	if _layout_set or not is_inside_tree(): return
	_layout_set = true
	_horizontal = _in_horizontal_list()
	%RowView.visible = not _horizontal
	%CardView.visible = _horizontal
	if _horizontal:
		%ButtonSeparator.hide()
		# The parent is Songo's row (a MarginContainer around the button), so
		# its bottom margin puts the space below the button.
		var row := get_parent() as MarginContainer
		if row:
			# The row would otherwise stretch to the list's full height, and
			# the button with it.
			row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_theme_constant_override("margin_bottom",
				row.get_theme_constant("margin_bottom", "ListButtonOuterMargin") + HORIZONTAL_BOTTOM_MARGIN)

func setup_last_item():
	%ButtonSeparator.hide()
	
func setup_artist_record(record):
	_set_layout()
	$ArtistButtonContainer.visible = true
	if not _horizontal and %ButtonSeparator.visible == false: %ButtonSeparator.show()

	var name_label: Label = %CardName if _horizontal else %ArtistName
	var summary_label: Label = %CardSubtitle if _horizontal else %ArtistSummary
	var fallback_cover: TextureRect = %CardFallbackCover if _horizontal else %ArtistFallbackCover
	var image: TextureRect = %CardCover if _horizontal else %ArtistImage
	name_label.text = record.name
	summary_label.text = get_song_summary(record.music_records)
	fallback_cover.show()
	image.hide()
	
	if Artwork.artist_image_path(record.asset_id):
		var loader = AsyncImageLoader.load_async(Artwork.artist_image_path(record.asset_id))
		loader.image_loaded.connect(func(texture):
			image.texture = texture
			image.show()
		)

func get_song_summary(songs: Array) -> String:
	if songs.is_empty():
		return "No songs"

	var total_songs := songs.size()
	var total_seconds := 0.0

	for song in songs:
		total_seconds += song.raw_length

	var hours := int(total_seconds / 3600)
	var minutes := int((int(total_seconds) % 3600) / 60)

	var hour_str := ""
	if hours > 0:
		hour_str = "%d hour%s" % [hours, "s" if hours != 1 else ""]

	var minute_str := "%d minute%s" % [minutes, "s" if minutes != 1 else ""]

	var time_str := hour_str
	if hour_str != "" and minute_str != "":
		time_str += " and " + minute_str
	elif hour_str == "":
		time_str = minute_str

	return "%d song%s totaling %s" % [total_songs, "s" if total_songs != 1 else "", time_str]
