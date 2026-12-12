extends MarginContainer

#@onready var virtualized_list = Controller.active_container.virtualized_list
var top_threshold = 100.0
var virtualized_list = null

func _ready() -> void:
	if "virtualized_list" in Controller.active_container:
		virtualized_list = Controller.active_container.virtualized_list

func _process(_delta: float) -> void:
	if virtualized_list == null: return
	var visible_rect = virtualized_list.get_global_rect()
	var control_rect = get_global_rect()
	var control_top = control_rect.position.y
	var visible_top = visible_rect.position.y
	var is_in = control_top >= visible_top
	
	# Check if near the top AND inside
	var distance_from_top = control_top - visible_top
	var is_near_top = distance_from_top <= top_threshold
	
	if is_in and is_near_top:
		%TheTail.z_index = 1
	else:
		%TheTail.z_index = 0
	
func setup_last_item():
	%ButtonSeparator.hide()
	
func setup_album_record(record):
	$AlbumButtonContainer.visible = true
	if %ButtonSeparator.visible == false: %ButtonSeparator.show()

	%AlbumName.text = record.name
	%AlbumArtistName.text = record.album_artist #format_artists(record.artists)
	%AlbumFallbackCover.show()
	%AlbumCover.hide()
	
	if Artwork.album_image_path(record.asset_id) != "":
		var loader = AsyncImageLoader.load_async(Artwork.album_image_path(record.asset_id))
		loader.image_loaded.connect(func(texture):
			%AlbumCover.texture = texture
			%AlbumCover.show()
		)
