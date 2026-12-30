@tool
extends VBoxContainer

# "Songo Plugins" dock: lists the plugins in plugin_dev/plugins_raw, edits each
# one's plugin.json (name, version, author, description, AI usage, entry,
# settings page and exiled), sets its preview.png (shown only in this dock for
# now), packs a plugin (plugin_dev/plugin_packer.gd's pack_plugin,
# which also mirrors it to user://external_plugins for the app to pick up), and
# creates new, empty plugins. Modeled on the "Songo Themes" dock.

const ThemeJson := preload("res://addons/songo_theme_tools/theme_json.gd")
const Scaffold := preload("plugin_scaffold.gd")
# preview.png handling (fit to 640x480, save, load from disk) is the same as a
# theme's, so it's shared.
const Preview := preload("res://addons/songo_theme_tools/theme_preview.gd")
const PREVIEW_MAX_HEIGHT := 240.0  # the preview image's tallest, in unscaled editor pixels

# Top-level plugin.json values edited by the Plugin Info section, in display
# order: [key, label, kind]. "string" is a text box; "text" is a multi-line
# box; "ai_usage" is a whole number from AI_USAGE_MIN to AI_USAGE_MAX, or
# absent when not set; "bool" is a check box, written as true and removed from
# the file when unchecked.
const META_FIELDS := [
	["name", "Name", "string"],
	["version", "Version", "string"],
	["author", "Author", "string"],
	["description", "Description", "text"],
	["ai_usage", "AI Usage", "ai_usage"],
	["entry", "Entry", "string"],
	["settings_scene_path", "Settings Page", "string"],
	["exiled", "Exiled", "bool"],
]
# The fields grouped in a panel at the top of the Plugin Info section.
const META_PANEL_KEYS := ["name", "version", "author", "description"]
# String fields removed from plugin.json when emptied, rather than saved as "".
const META_OPTIONAL_KEYS := ["entry", "settings_scene_path"]
const AI_USAGE_MIN := 0
const AI_USAGE_MAX := 5
const AI_USAGE_NOT_SET := -1
# What each AI Usage value means, shown beside it in the dropdown (the dock's
# only; plugin.json stores just the number).
const AI_USAGE_DESCRIPTIONS := {
	0: "No AI Usage at all",
	1: "Minimal Usage",
	2: "around 20% done with AI",
	3: "around 45% done with AI",
	4: "Majority done with AI",
	5: "Clanker made",
}
# Where a key goes when a plugin.json doesn't have it yet: after the first of
# these keys the file has (otherwise at the top).
const META_INSERT_AFTER := {
	"version": ["rootDir", "name"],
	"author": ["version", "rootDir", "name"],
	"ai_usage": ["author", "version", "rootDir", "name"],
	"description": ["ai_usage", "author", "version", "rootDir", "name"],
	"entry": ["description", "ai_usage", "author", "version", "name"],
	"settings_scene_path": ["entry", "description", "ai_usage", "author", "version", "name"],
	"exiled": ["settings_scene_path", "entry", "description", "ai_usage", "author", "version", "name"],
}
const EXILED_TOOLTIP := "Exiled plugins are to be left off the plugin page and out of the plugin downloader, once Songo has them.\nThey can still be downloaded from the repo and installed by hand.\nUnchecked, the key is removed from plugin.json."
const DEFAULT_ENTRY := "plugin.gd"  # PluginManager.DEFAULT_ENTRY
# Seconds after the last change before the Plugin Info section saves.
const META_AUTOSAVE_DELAY := 0.6
const PACKER_SCRIPT := "res://plugin_dev/plugin_packer.gd"
const RAW_DIR := "res://plugin_dev/plugins_raw"
const PACKAGED_DIR := "res://plugin_dev/plugins_packaged"
const MIRROR_DIR := "user://external_plugins"
const TOP_LEVEL_ACCENT := Color(0.68, 0.48, 0.95)  # purple, as in the theme dock

var _plugins: Array[Dictionary] = []

var _picker: OptionButton
var _refresh_button: Button
var _info: RichTextLabel
var _new_button: Button
var _pack_button: Button
var _show_button: Button
var _open_output_button: Button
var _preview: TextureRect  # preview.png, above the picker
var _preview_width := -1.0
var _preview_choose: Button
var _preview_remove: Button
var _preview_status: Label
var _preview_dialog: EditorFileDialog
var _header_end: Control  # last node of the pinned header (see _wrap_in_scroll)
var _log: RichTextLabel

var _meta_toggle: Button
var _meta_box: VBoxContainer
var _meta_fields := {}  # key -> LineEdit (string fields)
var _meta_bools := {}   # key -> CheckBox (bool fields)
var _meta_ai_usage: OptionButton  # item id = value, AI_USAGE_NOT_SET for none
var _meta_ai_usage_note := ""      # set when the file holds an out-of-range value
var _meta_description: TextEdit
var _meta_root_dir: Label
var _meta_status: Label
var _meta_timer: Timer        # autosave, restarted on every change
var _meta_original := {}      # values when this plugin was selected (for the rename note)
var _meta_saved_once := false
var _meta_path := ""       # plugin.json being edited
var _meta_loaded := {}     # values as last loaded/saved, for change tracking
var _meta_loading := false

var _new_dialog: ConfirmationDialog
var _new_name: LineEdit
var _new_folder_label: Label
var _new_error: Label

func _ready() -> void:
	_build_ui()
	refresh()
	# Saves change whether a plugin needs packing (its "(Draft)" in the picker).
	EditorInterface.get_resource_filesystem().filesystem_changed.connect(_update_picker_labels)

func _exit_tree() -> void:
	_flush_meta()

func _build_ui() -> void:
	add_theme_constant_override("separation", 6)

	# Buttons to choose or remove preview.png, then the image itself, as wide
	# as the dock.
	_build_preview_controls()
	_preview = TextureRect.new()
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview.tooltip_text = "preview.png: only shown here for now."
	_preview.visible = false
	# preview.png is 4:3, so the height follows the dock's width, up to
	# PREVIEW_MAX_HEIGHT (only when the width changes, so a height change
	# can't feed back into itself).
	_preview.resized.connect(func():
		var width := _preview.size.x
		if absf(width - _preview_width) < 1.0:
			return
		_preview_width = width
		_preview.custom_minimum_size.y = minf(roundf(width * 3.0 / 4.0), PREVIEW_MAX_HEIGHT * EditorInterface.get_editor_scale()))
	add_child(_preview)

	var row := HBoxContainer.new()
	_picker = OptionButton.new()
	_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_picker.clip_text = true
	_picker.item_selected.connect(func(_i):
		_update_picker_labels()
		_update_info())
	row.add_child(_picker)
	_refresh_button = Button.new()
	_refresh_button.tooltip_text = "Rescan plugin_dev/plugins_raw and reload plugin.json."
	_refresh_button.icon = _editor_icon("Reload")
	_refresh_button.pressed.connect(func():
		_flush_meta()
		refresh()
		_load_meta(_selected(), true))
	row.add_child(_refresh_button)
	add_child(row)
	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.fit_content = true
	_info.selection_enabled = true
	add_child(_info)

	# One row of icon buttons; each one's name and what it does is its tooltip.
	var actions := HBoxContainer.new()
	add_child(actions)
	_new_button = _icon_button(actions, "New Plugin…", "Create a new, empty plugin in plugin_dev/plugins_raw.", "Add", _on_new_pressed)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(gap)
	_pack_button = _icon_button(actions, "Pack Plugin", "Save all scenes, pack this plugin into plugin_dev/plugins_packaged and mirror it to user://external_plugins.", "Save", _on_pack_pressed)
	_show_button = _icon_button(actions, "Show in FileSystem", "Select this plugin's plugin.json in the FileSystem dock.", "CenterView", _on_show_pressed)
	_open_output_button = _icon_button(actions, "Open Packed Folder", "Open user://external_plugins, where packed plugins are mirrored for the app.", "Folder", _on_open_output_pressed)
	# A heavy rule under the actions, setting the plugin's header apart from
	# its sections below.
	var rule := HSeparator.new()
	var line := StyleBoxLine.new()
	var default_line = EditorInterface.get_editor_theme().get_stylebox("separator", "HSeparator")
	line.color = default_line.color if default_line is StyleBoxLine else Color(1, 1, 1, 0.1)
	line.thickness = 3
	rule.add_theme_stylebox_override("separator", line)
	rule.add_theme_constant_override("separation", 18)
	add_child(rule)
	_header_end = rule

	_build_meta_section()
	_card_top_section(_meta_toggle, _meta_box)
	add_child(HSeparator.new())
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.selection_enabled = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.custom_minimum_size.y = 120
	add_child(_log)

	_build_new_dialog()
	_wrap_in_scroll()

# Moves everything below the header into a ScrollContainer, so an expanded
# section scrolls the dock instead of making the editor window taller than the
# screen. The header (picker, summary and actions, down to the rule under
# them, with the preview image on top) stays pinned above it. Dialogs are windows, so they stay where they are.
func _wrap_in_scroll() -> void:
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pinned := true
	for child in get_children():
		if child is Window:
			continue
		if pinned:
			pinned = child != _header_end
			continue
		remove_child(child)
		content.add_child(child)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	add_child(scroll)

func _build_meta_section() -> void:
	_meta_toggle = Button.new()
	_meta_toggle.text = "Plugin Info"
	_meta_toggle.flat = true
	_bold_header(_meta_toggle)
	_meta_toggle.toggle_mode = true
	_meta_toggle.button_pressed = true  # starts expanded: it's the dock's only section
	_meta_toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_meta_toggle.toggled.connect(_on_meta_toggled)
	add_child(_meta_toggle)

	_meta_box = VBoxContainer.new()
	add_child(_meta_box)

	var panel := PanelContainer.new()
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0, 0, 0, 0.25)
	panel_style.set_corner_radius_all(3)
	panel_style.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", panel_style)
	var panel_margin := MarginContainer.new()
	panel_margin.add_theme_constant_override("margin_top", 6)
	panel_margin.add_theme_constant_override("margin_bottom", 6)
	panel_margin.add_child(panel)
	_meta_box.add_child(panel_margin)
	var panel_grid := GridContainer.new()
	panel_grid.columns = 2
	panel.add_child(panel_grid)
	var rest_grid := GridContainer.new()
	rest_grid.columns = 2
	_meta_box.add_child(rest_grid)
	for field in META_FIELDS:
		var grid := panel_grid if field[0] in META_PANEL_KEYS else rest_grid
		if field[2] == "ai_usage":
			_meta_ai_usage = OptionButton.new()
			_meta_ai_usage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			# Long descriptions shouldn't widen the dock.
			_meta_ai_usage.clip_text = true
			_meta_ai_usage.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			_meta_ai_usage.tooltip_text = "How much AI was used to make this plugin, from %d to %d." % [AI_USAGE_MIN, AI_USAGE_MAX]
			_meta_ai_usage.add_item("Not set", AI_USAGE_NOT_SET)
			for value in range(AI_USAGE_MIN, AI_USAGE_MAX + 1):
				_meta_ai_usage.add_item("%d - %s" % [value, AI_USAGE_DESCRIPTIONS[value]], value)
			_meta_ai_usage.item_selected.connect(func(_i): _on_meta_changed())
			_add_meta_row(grid, field[1], _meta_ai_usage)
		elif field[2] == "bool":
			var check := CheckBox.new()
			check.text = "Hide from the plugin page and downloader"
			check.tooltip_text = EXILED_TOOLTIP if field[0] == "exiled" else ""
			check.toggled.connect(func(_on): _on_meta_changed())
			_meta_bools[field[0]] = check
			_add_meta_row(grid, field[1], check)
		elif field[2] == "text":
			_meta_description = TextEdit.new()
			_meta_description.custom_minimum_size.y = 72
			_meta_description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_meta_description.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
			_meta_description.text_changed.connect(_on_meta_changed)
			_add_meta_row(grid, field[1], _meta_description)
		else:
			var edit := LineEdit.new()
			edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			edit.text_changed.connect(func(_t): _on_meta_changed())
			_meta_fields[field[0]] = edit
			_add_meta_row(grid, field[1], edit)
	_meta_fields["name"].tooltip_text = "Songo enables plugins by name, so renaming one turns it off for players until they enable it again. Each plugin needs a name of its own."
	_meta_fields["entry"].tooltip_text = "The script Songo starts, extending SongoPlugin, relative to the plugin's folder. Empty means %s." % DEFAULT_ENTRY
	_meta_fields["entry"].placeholder_text = DEFAULT_ENTRY
	_meta_fields["settings_scene_path"].tooltip_text = "The plugin's page, opened from Settings > Plugin Management, relative to the plugin's folder. Empty for none."
	_meta_fields["settings_scene_path"].placeholder_text = "None"

	_meta_root_dir = Label.new()
	_meta_root_dir.tooltip_text = "Set from the plugin's folder name. The pck mounts at plugin_dev/plugins_raw/<folder>."
	_add_meta_row(rest_grid, "Root dir", _meta_root_dir)

	_meta_status = Label.new()
	_meta_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_meta_box.add_child(_meta_status)

	# Changes save themselves a moment after the last edit.
	_meta_timer = Timer.new()
	_meta_timer.one_shot = true
	_meta_timer.wait_time = META_AUTOSAVE_DELAY
	_meta_timer.timeout.connect(_save_meta)
	add_child(_meta_timer)
	_on_meta_toggled(true)

func _add_meta_row(grid: GridContainer, label_text: String, control: Control) -> void:
	var label := _make_label(label_text)
	label.custom_minimum_size.x = 84
	if control is TextEdit:
		# Line up with the first line rather than the middle of the box.
		label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		label.custom_minimum_size.y = 31
	grid.add_child(label)
	grid.add_child(control)

# Moves a top-level section's header and contents (adjacent children of the
# dock) into a card where they were.
func _card_top_section(toggle: Button, box: Control) -> void:
	var at := toggle.get_index()
	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.02)
	style.border_width_left = 2
	style.border_color = Color(TOP_LEVEL_ACCENT, 0.9)
	style.set_corner_radius_all(3)
	style.content_margin_left = 8
	style.content_margin_right = 4
	style.content_margin_top = 2
	style.content_margin_bottom = 4
	card.add_theme_stylebox_override("panel", style)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 2)
	card.add_child(inner)
	for node in [toggle, box]:
		node.get_parent().remove_child(node)
		inner.add_child(node)
	add_child(card)
	move_child(card, at)

func _bold_header(button: Button) -> void:
	var editor_theme := EditorInterface.get_editor_theme()
	if editor_theme and editor_theme.has_font("bold", "EditorFonts"):
		button.add_theme_font_override("font", editor_theme.get_font("bold", "EditorFonts"))

# An icon-only button; its tooltip leads with its name.
func _icon_button(parent: Control, title: String, tooltip: String, icon_name: String, callback: Callable) -> Button:
	var button := Button.new()
	button.icon = _editor_icon(icon_name)
	button.tooltip_text = _action_tooltip(title, tooltip)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _action_tooltip(title: String, tooltip: String) -> String:
	return "%s\n%s" % [title, tooltip]

func _make_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label

func _editor_icon(icon_name: String) -> Texture2D:
	var editor_theme := EditorInterface.get_editor_theme()
	if editor_theme and editor_theme.has_icon(icon_name, "EditorIcons"):
		return editor_theme.get_icon(icon_name, "EditorIcons")
	return null

func _editor_color(color_name: String, fallback: Color) -> Color:
	var editor_theme := EditorInterface.get_editor_theme()
	if editor_theme and editor_theme.has_color(color_name, "Editor"):
		return editor_theme.get_color(color_name, "Editor")
	return fallback

# ---- Plugin list ----

func refresh() -> void:
	var selected_path := ""
	var current := _selected()
	if not current.is_empty():
		selected_path = current["path"]

	_plugins.clear()
	var dir := DirAccess.open(RAW_DIR)
	if dir != null:
		var names := Array(dir.get_directories())
		names.sort()
		for dir_name in names:
			var path: String = RAW_DIR.path_join(dir_name)
			var json_path := path.path_join("plugin.json")
			if not FileAccess.file_exists(json_path):
				continue
			var data := ThemeJson.parse(FileAccess.get_file_as_string(json_path))
			_plugins.append({
				"path": path,
				"dir_name": dir_name,
				"name": str(data.get("name", dir_name)),
				"version": str(data.get("version", "?")),
				"author": str(data.get("author", "?")),
				"valid_json": not data.is_empty(),
				"entry": str(data.get("entry", DEFAULT_ENTRY)),
				"settings_scene_path": str(data.get("settings_scene_path", "")),
			})

	_picker.clear()
	for i in _plugins.size():
		_picker.add_item(_picker_label(_plugins[i]))
		_picker.set_item_metadata(_picker.item_count - 1, i)
		_picker.get_popup().set_item_tooltip(_picker.item_count - 1, _plugins[i]["path"])
		if _plugins[i]["path"] == selected_path:
			_picker.select(_picker.item_count - 1)
	if _picker.selected < 0 and _picker.item_count > 0:
		_picker.select(0)
	_update_info()

func _selected() -> Dictionary:
	if _picker == null or _picker.selected < 0:
		return {}
	var index = _picker.get_item_metadata(_picker.selected)
	if typeof(index) != TYPE_INT or index >= _plugins.size():
		return {}
	return _plugins[index]

func _update_info() -> void:
	var plugin := _selected()
	var has_plugin := not plugin.is_empty()
	_pack_button.disabled = not has_plugin
	_show_button.disabled = not has_plugin
	_load_meta(plugin)
	_show_preview()
	if not has_plugin:
		_info.text = "[i]No plugins found in %s.[/i]" % RAW_DIR
		return

	var lines := PackedStringArray()
	var byline: String = "  by %s" % plugin["author"] if str(plugin["author"]).strip_edges() != "" else ""
	lines.append("[b]%s[/b]  v%s%s" % [plugin["name"], plugin["version"], byline])
	lines.append("[color=gray]%s[/color]" % plugin["path"])
	if not plugin["valid_json"]:
		lines.append("[color=#ff786b]plugin.json didn't parse, so Songo skips this plugin.[/color]")
	else:
		var entry: String = plugin["entry"]
		if FileAccess.file_exists(plugin["path"].path_join(entry)):
			lines.append("[color=gray]Entry: %s[/color]" % entry)
		else:
			lines.append("[color=#ff786b]Entry script %s isn't in the plugin's folder, so it won't load.[/color]" % entry)
		var page: String = plugin["settings_scene_path"]
		if page == "":
			lines.append("[color=gray]No settings page.[/color]")
		elif FileAccess.file_exists(plugin["path"].path_join(page)):
			lines.append("[color=gray]Settings page: %s[/color]" % page)
		else:
			lines.append("[color=#e0b050]Settings page %s isn't in the plugin's folder.[/color]" % page)
	lines.append(_pack_status(plugin))
	_info.text = "\n".join(lines)

# ---- Preview image ----

# preview.png in the plugin's folder. Only this dock shows it for now; it's
# packed along with the rest of the plugin's files.
func _build_preview_controls() -> void:
	var row := HBoxContainer.new()
	add_child(row)
	_preview_choose = Button.new()
	_preview_choose.text = "Choose image…"
	_preview_choose.icon = _editor_icon("Load")
	_preview_choose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_choose.clip_text = true
	_preview_choose.tooltip_text = "Use an image as this plugin's preview.png. It's scaled to fill 640x480 and cropped evenly if its shape differs."
	_preview_choose.pressed.connect(func(): _preview_dialog.popup_file_dialog())
	row.add_child(_preview_choose)
	_preview_remove = Button.new()
	_preview_remove.text = "Remove Image"
	_preview_remove.icon = _editor_icon("Remove")
	_preview_remove.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_remove.clip_text = true
	_preview_remove.tooltip_text = "Delete this plugin's preview.png."
	_preview_remove.pressed.connect(_on_remove_preview)
	row.add_child(_preview_remove)
	_preview_status = Label.new()
	_preview_status.modulate = Color(1, 1, 1, 0.6)
	_preview_status.visible = false
	add_child(_preview_status)

	_preview_dialog = EditorFileDialog.new()
	_preview_dialog.title = "Choose a preview image"
	_preview_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	_preview_dialog.access = EditorFileDialog.ACCESS_FILESYSTEM
	_preview_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp, *.bmp, *.tga ; Images"])
	_preview_dialog.file_selected.connect(_on_preview_file_selected)
	add_child(_preview_dialog)

func _show_preview() -> void:
	var plugin := _selected()
	_preview.texture = null if plugin.is_empty() else Preview.load_texture(plugin["path"])
	_preview.visible = _preview.texture != null
	_preview_choose.disabled = plugin.is_empty()
	_preview_remove.disabled = _preview.texture == null
	_preview_status.text = "" if plugin.is_empty() or _preview.texture else "No preview.png yet."
	_preview_status.visible = _preview_status.text != ""

func _on_preview_file_selected(path: String) -> void:
	var plugin := _selected()
	if plugin.is_empty():
		return
	var image := Image.load_from_file(path)
	if image == null or image.is_empty():
		_log_line("[color=#ff786b]Couldn't read %s as an image.[/color]" % path)
		return
	var err := Preview.save(image, plugin["path"])
	if err != OK:
		_log_line("[color=#ff786b]Couldn't save preview.png (%s).[/color]" % error_string(err))
		return
	_log_line("[color=#7ad37a]Set %s's preview from %s.[/color]" % [plugin["dir_name"], path.get_file()])
	_show_preview()

func _on_remove_preview() -> void:
	var plugin := _selected()
	if plugin.is_empty():
		return
	var path := Preview.preview_path(plugin["path"])
	for file in [path, path + ".import"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	EditorInterface.get_resource_filesystem().scan()
	_log_line("Removed %s's preview.png." % plugin["dir_name"])
	_show_preview()

# A plugin's name in the picker: its display name, with "(Draft)" after one
# that has changed since it was last packed.
func _picker_label(plugin: Dictionary) -> String:
	var label: String = plugin["name"] if str(plugin["name"]).strip_edges() != "" else plugin["dir_name"]
	if _needs_pack(plugin):
		label += " (Draft)"
	return label

func _update_picker_labels() -> void:
	if _picker == null:
		return
	for idx in _picker.item_count:
		var i = _picker.get_item_metadata(idx)
		if i is int and i < _plugins.size():
			_picker.set_item_text(idx, _picker_label(_plugins[i]))

# A plugin needs packing when it has no pack, its files changed since, or the
# copy Songo loads (in user://external_plugins) is missing.
func _needs_pack(plugin: Dictionary) -> bool:
	if not FileAccess.file_exists(_pck_path(plugin)) or _changed_since_pack(plugin):
		return true
	var mirror: String = MIRROR_DIR.path_join(plugin["dir_name"])
	return not (FileAccess.file_exists(mirror.path_join("plugin.pck")) and FileAccess.file_exists(mirror.path_join("plugin.json")))

func _pck_path(plugin: Dictionary) -> String:
	return PACKAGED_DIR.path_join(plugin["dir_name"]).path_join("plugin.pck")

func _pack_status(plugin: Dictionary) -> String:
	var pck := _pck_path(plugin)
	if not FileAccess.file_exists(pck):
		return "[color=#e0b050]Not packed yet.[/color]"
	var when := Time.get_datetime_string_from_unix_time(FileAccess.get_modified_time(pck) + _utc_offset(), true)
	if _changed_since_pack(plugin):
		return "[color=#e0b050]Packed %s, but files changed since. Pack again.[/color]" % when
	return "[color=#7ad37a]Packed %s, up to date.[/color]" % when

func _utc_offset() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60

# Whether the plugin's files differ from what was last packed. A file only
# counts when its contents changed, not just its modified time (the editor
# re-saves open scenes when packing, touching files without changing them).
# Uses the record each pack leaves (_write_pack_record); a plugin packed
# without one goes by modified times alone.
func _changed_since_pack(plugin: Dictionary) -> bool:
	var packed_at := FileAccess.get_modified_time(_pck_path(plugin))
	var files := {}
	_plugin_files(plugin["path"], "", files)
	var record_path := _pack_record_path(plugin)
	var record = JSON.parse_string(FileAccess.get_file_as_string(record_path)) if FileAccess.file_exists(record_path) else null
	if not record is Dictionary:
		return files.values().any(func(mtime): return mtime > packed_at)
	if files.size() != record.size():
		return true
	for relative in files:
		if not record.has(relative):
			return true
		if files[relative] > packed_at and FileAccess.get_md5(plugin["path"].path_join(relative)) != record[relative]:
			return true
	return false

# Each file's md5 at the time of a successful pack, for _changed_since_pack.
# Kept with the editor's own per-project data (.godot/editor), not in the plugin.
func _write_pack_record(plugin: Dictionary) -> void:
	var files := {}
	_plugin_files(plugin["path"], "", files)
	var record := {}
	for relative in files:
		record[relative] = FileAccess.get_md5(plugin["path"].path_join(relative))
	var path := _pack_record_path(plugin)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(record, "\t", true))

func _pack_record_path(plugin: Dictionary) -> String:
	return EditorInterface.get_editor_paths().get_project_settings_dir().path_join("songo_plugin_tools/pack_records").path_join(plugin["dir_name"] + ".json")

# The plugin's files, relative to it, with their modified times.
func _plugin_files(root: String, relative: String, out: Dictionary) -> void:
	var dir := DirAccess.open(root.path_join(relative))
	if dir == null:
		return
	for file_name in dir.get_files():
		out[relative.path_join(file_name)] = FileAccess.get_modified_time(root.path_join(relative).path_join(file_name))
	for sub in dir.get_directories():
		if sub != ".godot":
			_plugin_files(root, relative.path_join(sub), out)

# ---- Plugin Info section ----

func _on_meta_toggled(expanded: bool) -> void:
	_meta_box.visible = expanded
	_meta_toggle.icon = _editor_icon("GuiTreeArrowDown" if expanded else "GuiTreeArrowRight")

# Fills the fields from the plugin's plugin.json. Any change still waiting to
# autosave is saved first; force reloads the same plugin (the refresh button).
func _load_meta(plugin: Dictionary, force := false) -> void:
	var path: String = "" if plugin.is_empty() else plugin["path"].path_join("plugin.json")
	if path == _meta_path and not force:
		return
	_flush_meta()
	_meta_path = path

	var data := {}
	if path != "" and FileAccess.file_exists(path):
		data = ThemeJson.parse(FileAccess.get_file_as_string(path))

	_meta_loading = true
	for key in _meta_fields:
		_meta_fields[key].text = str(data.get(key, ""))
	_meta_description.text = str(data.get("description", ""))
	_meta_ai_usage_note = ""
	var ai_usage := AI_USAGE_NOT_SET
	if data.has("ai_usage"):
		var raw = data["ai_usage"]
		if (raw is float or raw is int) and raw == floorf(raw) and raw >= AI_USAGE_MIN and raw <= AI_USAGE_MAX:
			ai_usage = int(raw)
		else:
			_meta_ai_usage_note = "plugin.json has ai_usage = %s, which isn't a whole number from %d to %d. Pick a value to replace it." % [JSON.stringify(raw), AI_USAGE_MIN, AI_USAGE_MAX]
	_meta_ai_usage.select(_meta_ai_usage.get_item_index(ai_usage))
	for key in _meta_bools:
		_meta_bools[key].set_pressed_no_signal(data.get(key, false) == true)
	_meta_root_dir.text = str(data.get("rootDir", "(none)"))
	_meta_loading = false

	var editable := not data.is_empty()
	for key in _meta_fields:
		_meta_fields[key].editable = editable
	_meta_description.editable = editable
	_meta_ai_usage.disabled = not editable
	for key in _meta_bools:
		_meta_bools[key].disabled = not editable
	_meta_loaded = _meta_values() if editable else {}
	_meta_original = _meta_loaded.duplicate()
	_meta_saved_once = false
	_on_meta_changed()
	if path != "" and not editable:
		_set_meta_status("plugin.json didn't parse, so it can't be edited here. Fix it by hand first.", true)

func _meta_values() -> Dictionary:
	var values := {}
	for key in _meta_fields:
		values[key] = _meta_fields[key].text.strip_edges()
	values["description"] = _meta_description.text.strip_edges()
	values["ai_usage"] = _meta_ai_usage.get_selected_id()
	for key in _meta_bools:
		values[key] = _meta_bools[key].button_pressed
	return values

func _meta_changed_keys() -> Array:
	if _meta_loaded.is_empty():
		return []
	var values := _meta_values()
	return values.keys().filter(func(k): return var_to_str(values[k]) != var_to_str(_meta_loaded[k]))

func _meta_is_dirty() -> bool:
	return not _meta_changed_keys().is_empty()

func _on_meta_changed() -> void:
	if _meta_loading:
		return
	var changed := _meta_changed_keys()
	var error := _meta_error()
	if error != "":
		_meta_timer.stop()
		_set_meta_status(error + " Changes are saved once it's fixed.", true)
		return
	var warnings := _meta_warnings(changed)
	if not changed.is_empty():
		_meta_timer.start()
		_set_meta_status(" ".join(warnings + PackedStringArray(["Saving…"])), false, warnings.is_empty())
	elif _meta_saved_once:
		_set_meta_status(" ".join(warnings + PackedStringArray(["Saved."])), false, warnings.is_empty())
	else:
		_set_meta_status(" ".join(warnings), false)

func _meta_warnings(changed: Array) -> PackedStringArray:
	var warnings := PackedStringArray()
	if _meta_loaded.is_empty():
		return warnings
	if _meta_ai_usage_note != "" and not "ai_usage" in changed:
		warnings.append(_meta_ai_usage_note)
	var values := _meta_values()
	if not _meta_original.is_empty() and values["name"] != _meta_original["name"]:
		warnings.append("Songo enables plugins by name, so renaming this one turns it off for players until they enable it again.")
	for other in _plugins:
		if other["path"].path_join("plugin.json") != _meta_path and other["name"] == values["name"]:
			warnings.append("%s is also named \"%s\"; Songo only loads one plugin per name." % [other["dir_name"], values["name"]])
	var plugin_dir := _meta_path.get_base_dir()
	var entry: String = values["entry"] if values["entry"] != "" else DEFAULT_ENTRY
	if not FileAccess.file_exists(plugin_dir.path_join(entry)):
		warnings.append("The entry script %s isn't in the plugin's folder." % entry)
	if values["settings_scene_path"] != "" and not FileAccess.file_exists(plugin_dir.path_join(values["settings_scene_path"])):
		warnings.append("The settings page %s isn't in the plugin's folder." % values["settings_scene_path"])
	return warnings

func _meta_error() -> String:
	if _meta_loaded.is_empty():
		return ""
	if _meta_fields["name"].text.strip_edges() == "":
		return "Name can't be empty."
	if _meta_fields["version"].text.strip_edges() == "":
		return "Version can't be empty."
	return ""

func _set_meta_status(text: String, is_error: bool, muted := false) -> void:
	_meta_status.text = text
	_meta_status.visible = text != ""
	if is_error:
		_meta_status.add_theme_color_override("font_color", _editor_color("error_color", Color(1, 0.47, 0.42)))
	elif muted:
		_meta_status.add_theme_color_override("font_color", _editor_color("font_readonly_color", Color(0.65, 0.65, 0.65)))
	else:
		_meta_status.add_theme_color_override("font_color", _editor_color("warning_color", Color(0.88, 0.69, 0.31)))

# Saves a change that's still waiting for the autosave timer, e.g. before
# switching plugins. One that can't be saved (an empty name) is dropped, and
# the log says so.
func _flush_meta() -> void:
	if _meta_timer == null or _meta_path == "" or not _meta_is_dirty():
		return
	_meta_timer.stop()
	if _meta_error() == "":
		_save_meta(false)
	else:
		_log_line("[color=#e0b050]plugin.json edits for %s weren't saved: %s[/color]" % [_meta_path.get_base_dir().get_file(), _meta_error()])

# Only rewrites the values that changed, in place, so the rest of the file
# (formatting, key order, anything else the plugin keeps there) stays exactly
# as it was. Successful saves show in the section's status line, not the log.
func _save_meta(refresh_after := true) -> void:
	var changed := _meta_changed_keys()
	if changed.is_empty() or _meta_error() != "" or _meta_path == "":
		return
	var text := FileAccess.get_file_as_string(_meta_path)
	if ThemeJson.parse(text).is_empty():
		_log_line("[color=#ff786b]%s no longer parses, so changes here weren't saved. Fix it by hand, then press the refresh button.[/color]" % _meta_path)
		return
	var original := text
	var values := _meta_values()
	for key in changed:
		var after := ""
		var existing := ThemeJson.parse(text)
		for candidate in META_INSERT_AFTER.get(key, []):
			if existing.has(candidate):
				after = candidate
				break
		if key == "ai_usage":
			if values[key] == AI_USAGE_NOT_SET:
				text = ThemeJson.remove_key(text, key)
			else:
				text = ThemeJson.set_int(text, key, values[key], after)
		elif key in _meta_bools:
			if values[key]:
				text = ThemeJson.set_bool(text, key, true, after)
			else:
				text = ThemeJson.remove_key(text, key)
		elif key in META_OPTIONAL_KEYS and values[key] == "":
			text = ThemeJson.remove_key(text, key)
		else:
			text = ThemeJson.set_string(text, key, values[key], after)
	if ThemeJson.parse(text).is_empty():
		_log_line("[color=#ff786b]Saving would have broken %s; nothing was written.[/color]" % _meta_path)
		return
	var err := _write_json_in_editor(_meta_path, original, text)
	if err != OK:
		_log_line("[color=#ff786b]Couldn't write %s (%s).[/color]" % [_meta_path, error_string(err)])
		return
	_meta_loaded = values
	_meta_saved_once = true
	_on_meta_changed()
	# The picker and summary show the name, entry, page and pack status.
	if refresh_after:
		refresh()

# ---- Actions ----

func _on_pack_pressed() -> void:
	var plugin := _selected()
	if not plugin.is_empty():
		_pack(plugin)

# Packs a plugin into plugins_packaged and user://external_plugins.
func _pack(plugin: Dictionary) -> bool:
	var fs := EditorInterface.get_resource_filesystem()
	if fs.is_scanning():
		_log_line("[color=#e0b050]The editor is still scanning/importing. Try again when it's done.[/color]")
		return false
	if not FileAccess.file_exists(PACKER_SCRIPT):
		_log_line("[color=#ff786b]Packer script not found at %s.[/color]" % PACKER_SCRIPT)
		return false
	_flush_meta()
	# Unsaved edits wouldn't be in the pck otherwise.
	EditorInterface.save_all_scenes()
	_log_line("Packing [b]%s[/b]…" % plugin["dir_name"])
	var packer = load(PACKER_SCRIPT).new()
	var ok: bool = packer.pack_plugin(plugin["dir_name"])
	if ok:
		_write_pack_record(plugin)
		_log_line("[color=#7ad37a]Packed %s → %s and %s[/color]" % [plugin["dir_name"], PACKAGED_DIR.path_join(plugin["dir_name"]), MIRROR_DIR.path_join(plugin["dir_name"])])
	else:
		_log_line("[color=#ff786b]Packing %s failed. See the Output panel for details.[/color]" % plugin["dir_name"])
	EditorInterface.get_resource_filesystem().scan()
	_update_info()
	_update_picker_labels()
	return ok

func _on_show_pressed() -> void:
	var plugin := _selected()
	if not plugin.is_empty():
		EditorInterface.get_file_system_dock().navigate_to_path(plugin["path"].path_join("plugin.json"))

func _on_open_output_pressed() -> void:
	var path := ProjectSettings.globalize_path(MIRROR_DIR)
	DirAccess.make_dir_recursive_absolute(path)
	OS.shell_open(path)

# ---- New plugin ----

func _build_new_dialog() -> void:
	_new_dialog = ConfirmationDialog.new()
	_new_dialog.title = "New Songo Plugin"
	_new_dialog.ok_button_text = "Create"
	_new_dialog.confirmed.connect(_on_new_confirmed)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(360, 0)
	box.add_child(_make_label("Plugin name:"))
	_new_name = LineEdit.new()
	_new_name.placeholder_text = "My Plugin"
	_new_name.text_changed.connect(func(_t): _validate_new())
	box.add_child(_new_name)
	_new_folder_label = Label.new()
	_new_folder_label.add_theme_color_override("font_color", _editor_color("font_readonly_color", Color(0.6, 0.6, 0.6)))
	box.add_child(_new_folder_label)
	_new_error = Label.new()
	_new_error.add_theme_color_override("font_color", _editor_color("error_color", Color(1, 0.47, 0.42)))
	_new_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_new_error)

	_new_dialog.add_child(box)
	_new_dialog.register_text_enter(_new_name)
	add_child(_new_dialog)

func _on_new_pressed() -> void:
	_new_name.text = ""
	_validate_new()
	_new_dialog.popup_centered()
	_new_name.grab_focus()

func _validate_new() -> void:
	var display_name := _new_name.text.strip_edges()
	var folder := Scaffold.folder_name_for(display_name)
	_new_folder_label.text = "Folder and rootDir: %s" % (folder if folder != "" else "—")
	var error := ""
	if display_name.is_empty():
		error = "Enter a name."
	elif folder.is_empty():
		error = "The name needs at least one letter or number."
	elif Scaffold.folder_taken(folder):
		error = "A plugin folder named %s already exists." % folder
	elif _plugins.any(func(p): return p["name"] == display_name):
		error = "A plugin named %s already exists." % display_name
	_new_error.text = error
	_new_error.visible = error != "" and not display_name.is_empty()
	_new_dialog.get_ok_button().disabled = error != ""

func _on_new_confirmed() -> void:
	if _new_dialog.get_ok_button().disabled:
		return
	var scaffold := Scaffold.new()
	if not scaffold.create_plugin(_new_name.text):
		_log_line("[color=#ff786b]New plugin failed: %s[/color]" % scaffold.error)
		return
	_log_line("[color=#7ad37a]Created %s at %s.[/color]" % [_new_name.text.strip_edges(), scaffold.destination])
	_log_line("  Enable it from Settings > Plugin Management when you run Songo.")
	# Rescans so the editor imports the new files, then selects the plugin in
	# the dock and the FileSystem dock.
	EditorInterface.get_resource_filesystem().scan()
	refresh()
	for idx in _picker.item_count:
		var i = _picker.get_item_metadata(idx)
		if i is int and _plugins[i]["path"] == scaffold.destination:
			_picker.select(idx)
			_update_info()
			break
	EditorInterface.get_file_system_dock().navigate_to_path(scaffold.destination.path_join("plugin.json"))

# ---- Writing plugin.json ----

# When plugin.json has been loaded by the editor (e.g. it's open in the script
# editor), saves it through that resource, the way the editor saves it, which
# updates the resource's modified time so the editor doesn't ask to reload a
# file it already has. The JSON saver writes the text as given, so formatting
# is kept. An open tab showing the old text is refreshed to the new text; one
# with unsaved edits of its own is left alone.
func _write_json_in_editor(path: String, old_text: String, new_text: String) -> Error:
	var err := OK
	var cached = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REUSE) if ResourceLoader.has_cached(path) else null
	if cached is JSON:
		cached.parse(new_text, true)
		err = ResourceSaver.save(cached, path)
		if err == OK:
			_refresh_open_text_tabs(old_text, new_text)
	else:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			return FileAccess.get_open_error()
		file.store_string(new_text)
		file.close()
	if err == OK:
		EditorInterface.get_resource_filesystem().update_file(path)
	return err

# Mirrors TextEditor::reload_text: swap the text, keep caret and scroll, and
# mark it saved so the tab isn't flagged as modified.
func _refresh_open_text_tabs(old_text: String, new_text: String) -> void:
	for editor in EditorInterface.get_script_editor().get_open_script_editors():
		var code := editor.get_base_editor() as TextEdit
		if code == null or code.text != old_text:
			continue
		var line := code.get_caret_line()
		var column := code.get_caret_column()
		var h_scroll := code.scroll_horizontal
		var v_scroll := code.scroll_vertical
		code.text = new_text
		code.set_caret_line(mini(line, code.get_line_count() - 1))
		code.set_caret_column(column)
		code.scroll_horizontal = h_scroll
		code.scroll_vertical = v_scroll
		code.tag_saved_version()

func _log_line(text: String) -> void:
	_log.append_text(text + "\n")
	print_rich(text)
