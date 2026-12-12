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
	
func setup_artist_record(record):
	$ArtistButtonContainer.visible = true
	if %ButtonSeparator.visible == false: %ButtonSeparator.show()

	%ArtistName.text = record.name
	%ArtistSummary.text = get_song_summary(record.music_records)
	%ArtistFallbackCover.show()
	%ArtistImage.hide()
	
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
