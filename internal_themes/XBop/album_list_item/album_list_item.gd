extends MarginContainer
var modulate_targets = []
	
func setup_album_record(record):
	if $AlbumButtonContainer.visible == false: $AlbumButtonContainer.show()
	%AlbumName.text = record.name
	%ArtistName.text = record.album_artist
	%AlbumFallbackCover.show()
	%AlbumCover.hide()
	modulate_targets = [%AlbumInfo]
	if Artwork.album_image_path(record.asset_id) != "":
		var loader = AsyncImageLoader.load_async(Artwork.album_image_path(record.asset_id))
		loader.image_loaded.connect(func(texture):
			%AlbumCover.texture = texture
			%AlbumCover.show()
		)

func _on_button_focus_entered():
	#modulate = Color("313131")
	for moodulate_target in modulate_targets:
		moodulate_target.modulate = Color("313131")
	
func _on_button_focus_exited():
	#modulate = Color(Color.WHITE)
	for moodulate_target in modulate_targets:
		moodulate_target.modulate = Color(Color.WHITE)
	
