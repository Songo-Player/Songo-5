extends MarginContainer


# Song follow: Songo's now playing bar, shown above the footer while music
# plays and the song view isn't open. ThemeHelper says when to show it, and
# its sides follow Songo's content margin so it lines up with the page.
const SONG_FOLLOW_SCENE = preload("../song_follow/song_follow.tscn")
var _song_follow: Control

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	_setup_song_follow()
	Controller.page_changed.connect(_on_page_change)
	SongoPlayer.started_new_song.connect(_on_started_new_song)
	SongoPlayer.updated_repeat.connect(_on_updated_repeat)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass

func _update_playlist_info():
	var music_record = SongoPlayer.current_song
	var song_title = "%s ~ %s" % [music_record.title, music_record.artist]
	%CurrentSongTitle.set_carousel_text(song_title)
	_set_next_song()

func _on_updated_repeat():
	await get_tree().process_frame
	_set_next_song()

func _set_next_song():
	var next_song = SongoPlayer.get_next_mp3_record()
	%NextSongTitle.set_carousel_text(next_song.title)

func _on_started_new_song(music_record):
	await get_tree().process_frame
	_update_playlist_info()

func _on_page_change():
	%MainSongViewFooter.visible = Controller.is_song_view(Controller.active_container)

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
