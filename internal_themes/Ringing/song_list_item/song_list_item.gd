extends MarginContainer

#@onready var virtualized_list = Controller.active_container.virtualized_list
var top_threshold = 100.0
var virtualized_list = null

func _ready() -> void:
	if "virtualized_list" in Controller.active_container:
		virtualized_list = Controller.active_container.virtualized_list

func _process(_delta: float) -> void:
	if virtualized_list == null: return

	
func setup_last_item():
	%ButtonSeparator.hide()
	
func setup_music_record(record):
	$SongButtonContainer.visible = true
	if %ButtonSeparator.visible == false: %ButtonSeparator.show()
	
	if Controller.nav_label.has("Albums"):
		%SongName.text = record.get_title_with_track()
	else:
		%SongName.text = record.title
		
	%Duration.text = record.get_length_string()
