extends MarginContainer

#@onready var virtualized_list = Controller.active_container.virtualized_list
var top_threshold = 100.0
var virtualized_list = null

func _ready() -> void:
	if "virtualized_list" in Controller.active_container:
		virtualized_list = Controller.active_container.virtualized_list

func _process(_delta: float) -> void:
	pass
	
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
