extends MarginContainer
var modulate_targets = []
	
func setup_music_record(record):
	if $SongButtonContainer.visible == false: $SongButtonContainer.show()
	if Controller.nav_label.has("Albums"):
		%SongName.text = record.get_title_with_track()
	else:
		%SongName.text = record.title
	%Duration.text = record.get_length_string()
	modulate_targets = [$SongButtonContainer]

func _on_button_focus_entered():
	#modulate = Color("313131")
	for moodulate_target in modulate_targets:
		moodulate_target.modulate = Color("313131")
	
func _on_button_focus_exited():
	#modulate = Color(Color.WHITE)
	for moodulate_target in modulate_targets:
		moodulate_target.modulate = Color(Color.WHITE)
	
