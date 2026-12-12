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
	
func setup_music_record(record):
	$SongButtonContainer.visible = true
	if %ButtonSeparator.visible == false: %ButtonSeparator.show()
	
	if Controller.nav_label.has("Albums"):
		%SongName.text = record.get_title_with_track()
	else:
		%SongName.text = record.title
		
	%Duration.text = record.get_length_string()
