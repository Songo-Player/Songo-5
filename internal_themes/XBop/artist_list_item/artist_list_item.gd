extends MarginContainer
var modulate_targets = []
	
func setup_artist_record(record):
	if $ArtistButtonContainer.visible == false: $ArtistButtonContainer.show()
	%RecordArtistName.text = record.name
	%ArtistSummary.text = get_song_summary(record.music_records)
	%ArtistFallbackCover.show()
	%ArtistImage.hide()
	modulate_targets = [%ArtistInfo]
	if Artwork.artist_image_path(record.asset_id):
		var loader = AsyncImageLoader.load_async(Artwork.artist_image_path(record.asset_id))
		loader.image_loaded.connect(func(texture):
			%ArtistImage.texture = texture
			%ArtistImage.show()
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

func _on_button_focus_entered():
	#modulate = Color("313131")
	for moodulate_target in modulate_targets:
		moodulate_target.modulate = Color("313131")
	
func _on_button_focus_exited():
	#modulate = Color(Color.WHITE)
	for moodulate_target in modulate_targets:
		moodulate_target.modulate = Color(Color.WHITE)
	
