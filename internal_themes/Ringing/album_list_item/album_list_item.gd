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
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
	
func setup_album_record(record):
	_set_layout()
	$AlbumButtonContainer.visible = true
	if not _horizontal and %ButtonSeparator.visible == false: %ButtonSeparator.show()

	var name_label: Label = %CardName if _horizontal else %AlbumName
	var artist_label: Label = %CardSubtitle if _horizontal else %AlbumArtistName
	var fallback_cover: TextureRect = %CardFallbackCover if _horizontal else %AlbumFallbackCover
	var cover: TextureRect = %CardCover if _horizontal else %AlbumCover
	name_label.text = record.name
	artist_label.text = record.album_artist #format_artists(record.artists)
	fallback_cover.show()
	cover.hide()
	
	if Artwork.album_image_path(record.asset_id) != "":
		var loader = AsyncImageLoader.load_async(Artwork.album_image_path(record.asset_id))
		loader.image_loaded.connect(func(texture):
			cover.texture = texture
			cover.show()
		)
