extends MarginContainer


# Song follow: Songo's now playing bar, shown above the footer while music
# plays and the song view isn't open. ThemeHelper says when to show it, and
# its sides follow Songo's content margin so it lines up with the page.
const SONG_FOLLOW_SCENE = preload("../song_follow/song_follow.tscn")
var _song_follow: Control

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	_setup_song_follow()
	_update_nav_bar()
	Controller.page_changed.connect(_update_nav_bar)
	SongoPlayer.started_new_song.connect(_update_footer_display)
	SongoPlayer.updated_repeat.connect(_on_updated_repeat)

func _process(_delta):
	%LockIcon.visible = DeviceOS.inputs_locked
	%StayAwakeIcon.visible = DeviceOS.keep_screen_awake
	
func _update_nav_bar():
	%NavLabel.text = " > ".join(Controller.nav_label)
	# Only the footer itself hides: song follow shows above it on other pages
	%FooterBody.visible = Controller.is_song_view(Controller.active_container)
	if %FooterBody.visible:
		_update_footer_display(SongoPlayer.current_song)

func update_play_mode_icons():
	%PlaylistProgress.visible = SongoPlayer.play_mode == SongoPlayer.MODE.LINEAR && SongoPlayer.repeating == false
	%ShuffleIcon.visible = SongoPlayer.play_mode == SongoPlayer.MODE.SHUFFLE && SongoPlayer.repeating == false
	%RepeatingIcon.visible = SongoPlayer.repeating
	
func set_next_song_title():
	var next_song = SongoPlayer.get_next_mp3_record()
	var label_string = "%s ~ %s ~ %s" % [next_song.title, next_song.artist, next_song.album]
	%NextSongTitle.text = label_string
	
func _update_footer_display(music_record):
	await get_tree().process_frame
	if Controller.is_song_view(Controller.active_container):
		%FileTypeLabel.text = music_record.file_type.to_upper()
		%PlaylistProgress.text = "%d / %d" % [SongoPlayer.play_index+1, SongoPlayer.music_files.size()]
		update_play_mode_icons()
		set_next_song_title()

func _on_updated_repeat():
	update_play_mode_icons()
	set_next_song_title()

func _setup_song_follow() -> void:
	ThemeHelper.song_follow_open_request.connect(_open_song_follow)
	ThemeHelper.song_follow_close_request.connect(_close_song_follow)
	ThemeHelper.content_margin_changed.connect(_apply_song_follow_margin)
	_apply_song_follow_margin(ThemeHelper.content_margin)

func _open_song_follow(music_record: TagLibMusicRecord) -> void:
	if _song_follow == null:
		_song_follow = SONG_FOLLOW_SCENE.instantiate()
		%SongFollowSlot.add_child(_song_follow)
	%SongFollowSlot.show()
	if music_record != null && _song_follow.has_method("setup_display_for"):
		_song_follow.setup_display_for(music_record)

func _close_song_follow() -> void:
	%SongFollowSlot.hide()
	if _song_follow != null:
		_song_follow.queue_free()
		_song_follow = null

func _apply_song_follow_margin(margin: int) -> void:
	%SongFollowSlot.add_theme_constant_override("margin_left", margin)
	%SongFollowSlot.add_theme_constant_override("margin_right", margin)
