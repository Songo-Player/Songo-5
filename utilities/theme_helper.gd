extends Node
## What themes listen to for the parts of the screen Songo leaves to them.
##
## Song follow: while music plays and the song view isn't open, Songo asks the
## theme to show a small now playing display. Where it goes is up to the theme,
## usually its footer or header, which builds its song_follow scene on
## song_follow_open_request and frees it on song_follow_close_request. Either
## can be sent again while it's already showing or hidden, so handle repeats.
## See Songo Classic's footer.
##
## Songo handles the controls while it's showing (L1/R1 skip, L2/R2 seek,
## start stops, select goes back to the song view), whether or not the theme
## shows anything.

## Show the song follow display for music_record (null if there isn't one).
## Sent on each page change while music plays, and with the new record when
## the song changes.
signal song_follow_open_request(music_record: TagLibMusicRecord)
## Hide the song follow display.
signal song_follow_close_request
## Songo's content margin setting changed. Components outside the page body,
## like a footer showing song follow, use it to line up with the page.
signal content_margin_changed(margin: int)

## Songo's left/right content margin, in pixels.
var content_margin: int = 16:
	set(value):
		if value == content_margin: return
		content_margin = value
		content_margin_changed.emit(value)

var songo_settings = SongoSettings.get_instance()

func _ready() -> void:
	# The controls work under the quit prompt and so on, as the app does
	process_mode = Node.PROCESS_MODE_ALWAYS
	# After the app has passed the frame's input to the page
	process_priority = 1
	Controller.page_changed.connect(_update_song_follow)
	# Booting into music left playing shows it over whatever page is open
	SongoPlayer.resumed_leftover_playback.connect(_update_song_follow)
	# Deferred: picking a song starts it before the song view replaces the
	# list, so it's checked once the page has changed
	SongoPlayer.started_new_song.connect(func(_music_record): _update_song_follow.call_deferred())

func _process(_delta: float) -> void:
	# The app is paused under the quit prompt, so these wait too
	if UiHelper.quit_prompt && UiHelper.quit_prompt.visible: return
	# The overlay (quick menu, info panel, keyboard, panels) has the controls
	# while it's up, as it does for the page (see songo_app's _process)
	if UiHelper.overlay_window && UiHelper.overlay_window.visible: return
	if SongoPlayer.is_playing() && not Controller.is_song_view(Controller.active_container):
		_handle_song_follow_input()

func _update_song_follow() -> void:
	if Controller.is_song_view(Controller.active_container):
		song_follow_close_request.emit()
	elif SongoPlayer.is_playing():
		song_follow_open_request.emit(SongoPlayer.get_current_music_record())

func _handle_song_follow_input() -> void:
	if Input.is_action_just_pressed("L2"):
		var target_playback = SongoPlayer.get_playback_position() - float(songo_settings.seek_backward_time)
		SongoPlayer.seek(max(target_playback, 0.0))

	if Input.is_action_just_pressed("R2"):
		var target_playback = SongoPlayer.get_playback_position() + float(songo_settings.seek_forward_time)
		var song_length = SongoPlayer.current_song.raw_length
		if song_length > 0.0: target_playback = min(target_playback, song_length)
		SongoPlayer.seek(target_playback)

	if Input.is_action_just_pressed("L1"):
		var playback_position: float = SongoPlayer.get_playback_position()
		if playback_position >= 3.0:
			SongoPlayer.play_from_start()
		else:
			SongoPlayer.play_previous()

	if Input.is_action_just_pressed("R1"):
		SongoPlayer.play_next()

	if Input.is_action_just_pressed("start"):
		song_follow_close_request.emit()
		Controller.stored_state = null
		SongoPlayer.stop()
		Input.action_release("start") # In case triggered synthetically

	if Input.is_action_just_pressed("select"):
		Controller.restore_state()
		Input.action_release("select") # In case triggered synthetically
