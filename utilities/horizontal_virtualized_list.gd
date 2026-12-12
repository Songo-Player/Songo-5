extends SmoothScrollContainer
class_name HorizontalVirtualizedList

# VirtualizedList laid on its side: items sit in a row and scroll left/right,
# and only enough of them to fill the visible width (plus a few) exist at once,
# recycled as the row scrolls. The public API matches VirtualizedList's, so a
# page can use either (see AllSongsContainerV2, which picks one from the
# theme's collection settings).
#
# Directions: left/right move between items and wrap around at the ends, the
# scrollbar sits under the row (reached with down, left with up).

# Configuration
@export var left_scroll_deadzone: float = 5.0
@export var hbox: HBoxContainer
@export var focus_first_item: bool = true

# Data
var visible_item_count: int = 1
var first_visible_index: int = 0
var item_width: float = 0.0
var data_items = []
var item_scene_path = ""
var _item_scene: PackedScene
var total_items: int:
	get: return data_items.size()
# Nodes
var h_scroll_bar: HScrollBar
var spacer_left: Control
var spacer_right: Control
var item_pool: Array[Control] = []
var focused_item
var focused_index
var _right_can_wrap: bool = false
var _left_can_wrap: bool = true
## Focused when wrapping past the first item instead of the last item, and
## wrapped from when going left (like VirtualizedList.top_wrap_button).
var top_wrap_button

static var item_widths = {}

func setup(data_items_arg, item_scene_path_arg):
	if data_items_arg.size() == 0: return
	data_items = data_items_arg
	item_scene_path = item_scene_path_arg
	_item_scene = load(item_scene_path)
	# Item scenes can lay out differently per data type, so widths are cached
	# per scene and type (see VirtualizedList.setup).
	var first_item_data = data_items[0]
	var item_type_key: String
	if first_item_data is Object:
		var item_script = first_item_data.get_script()
		item_type_key = item_script.resource_path if item_script else first_item_data.get_class()
	else:
		item_type_key = type_string(typeof(first_item_data))
	var item_width_key = "%s::%s" % [item_scene_path, item_type_key]

	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	if hbox == null:
		hbox = HBoxContainer.new()
		hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_child(hbox)

	hbox.add_theme_constant_override("separation", 0)

	spacer_left = Control.new()
	spacer_left.custom_minimum_size.x = 0
	hbox.add_child(spacer_left)

	# First item, to measure the width
	var first_item = create_item()
	item_pool.append(first_item)
	hbox.add_child(first_item)
	update_item_content(first_item, 0)

	spacer_right = Control.new()
	spacer_right.custom_minimum_size.x = 0
	hbox.add_child(spacer_right)

	item_width = item_widths.get(item_width_key, 0.0)
	if item_width == 0.0:
		item_width = first_item.get_combined_minimum_size().x
		item_widths[item_width_key] = item_width
	item_width = maxf(item_width, 1.0)
	visible_item_count = int(UiHelper.content_margin_container.size.x / item_width) + 6

	for i in range(1, visible_item_count):
		var item = create_item()
		item_pool.append(item)
		hbox.add_child(item)
		hbox.move_child(item, hbox.get_child_count() - 2)  # Before the right spacer

	update_spacers()
	update_visible_items()
	get_h_scroll_bar().value_changed.connect(_on_scroll_changed)
	if focus_first_item: focus_first()
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	scroll_horizontal_custom_step = (item_width * data_items.size()) / 50.0
	_item_width_key = item_width_key
	for item in item_pool:
		_track_item(item)

# The row needs every item the same width (indexes come from scroll
# positions), but an item's minimum width can settle frames after it's set up
# as its content sizes itself, or differ for a longer title. So items are
# watched: the widest minimum becomes item_width, every item is held to it,
# and the spacers, pool and cache follow.
var _item_width_key := ""
var _width_check_queued := false

func _track_item(item: Control) -> void:
	# Rows expand to fill a vertical list's width; here that would stretch a
	# short row's items across the space left over (one playlist filling the
	# page), so they keep to item_width.
	item.size_flags_horizontal = Control.SIZE_FILL
	item.custom_minimum_size.x = item_width
	item.minimum_size_changed.connect(_queue_width_check)

func _queue_width_check() -> void:
	if not _width_check_queued:
		_width_check_queued = true
		_check_item_width.call_deferred()

func _check_item_width() -> void:
	_width_check_queued = false
	if not is_inside_tree():
		return
	var widest := item_width
	for item in item_pool:
		widest = maxf(widest, item.get_combined_minimum_size().x)
	if widest - item_width < 0.5:
		return
	item_width = widest
	item_widths[_item_width_key] = widest
	for item in item_pool:
		item.custom_minimum_size.x = item_width
	var needed := int(UiHelper.content_margin_container.size.x / item_width) + 6
	while item_pool.size() < needed:
		var item = create_item()
		item_pool.append(item)
		hbox.add_child(item)
		hbox.move_child(item, hbox.get_child_count() - 2)
		_track_item(item)
	visible_item_count = item_pool.size()
	first_visible_index = clamp(first_visible_index, 0, max(0, total_items - visible_item_count))
	update_spacers()
	update_visible_items()
	scroll_horizontal_custom_step = (item_width * data_items.size()) / 50.0

# Where the items start in the scrolled content: past anything ahead of them
# in the row (a page's shuffle button) and the list's margins. Scroll
# positions are turned into item indexes from here.
# Measured against the scrolled content (this list's child that holds the
# items), which moves with them, so it holds even while a new scroll position
# hasn't been laid out yet.
func _items_offset() -> float:
	if not is_instance_valid(hbox) or not hbox.is_inside_tree():
		return 0.0
	var content: Node = hbox
	while content.get_parent() != self:
		content = content.get_parent()
		if content == null:
			return 0.0
	return hbox.global_position.x - (content as Control).global_position.x

## Same as VirtualizedList's, so a page can treat either list alike.
func get_list_scroll_bar() -> ScrollBar:
	return get_h_scroll_bar()

func scroll_to_start() -> void:
	scroll_horizontal = 0

# ---- Scrollbar: under the row, styled like the theme's vertical one ----

func _setup_scrollbar_focus() -> void:
	h_scroll_bar = get_h_scroll_bar()
	h_scroll_bar.focus_mode = Control.FOCUS_ALL
	h_scroll_bar.focus_neighbor_left = h_scroll_bar.get_path()
	h_scroll_bar.focus_neighbor_right = h_scroll_bar.get_path()
	h_scroll_bar.gui_input.connect(_on_h_scroll_bar_gui_input)
	_style_scrollbar()
	scroll_horizontal_custom_step = 20

func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and h_scroll_bar:
		_style_scrollbar()

# Themes style VScrollBar only, so the horizontal bar takes those styles turned
# on their side (content margins swapped), unless the theme styles HScrollBar.
func _style_scrollbar() -> void:
	var styles := ["grabber", "grabber_highlight", "grabber_pressed", "scroll", "scroll_focus"]
	for style in styles:
		h_scroll_bar.remove_theme_stylebox_override(style)
	if _theme_styles_h_scroll_bar():
		_connect_grabber_focus(h_scroll_bar.get_theme_stylebox("grabber"), h_scroll_bar.get_theme_stylebox("grabber_pressed"))
		return
	for style in styles:
		var turned := _turned(get_theme_stylebox(style, "VScrollBar"))
		if turned:
			h_scroll_bar.add_theme_stylebox_override(style, turned)
	_connect_grabber_focus(h_scroll_bar.get_theme_stylebox("grabber"), h_scroll_bar.get_theme_stylebox("grabber_pressed"))

var _grabber_normal: StyleBox
var _grabber_focused: StyleBox

func _connect_grabber_focus(normal: StyleBox, focused: StyleBox) -> void:
	_grabber_normal = normal
	_grabber_focused = focused
	if not h_scroll_bar.focus_entered.is_connected(_on_bar_focus_entered):
		h_scroll_bar.focus_entered.connect(_on_bar_focus_entered)
		h_scroll_bar.focus_exited.connect(_on_bar_focus_exited)

func _on_bar_focus_entered() -> void:
	h_scroll_bar.add_theme_stylebox_override("grabber", _grabber_focused)

func _on_bar_focus_exited() -> void:
	h_scroll_bar.add_theme_stylebox_override("grabber", _grabber_normal)

func _theme_styles_h_scroll_bar() -> bool:
	var node: Node = self
	while node:
		if node is Control and node.theme and node.theme.has_stylebox("grabber", "HScrollBar"):
			return true
		if node is Window and node.theme and node.theme.has_stylebox("grabber", "HScrollBar"):
			return true
		node = node.get_parent()
	return false

static func _turned(style: StyleBox) -> StyleBox:
	if style == null:
		return null
	var turned: StyleBox = style.duplicate()
	turned.content_margin_left = style.content_margin_top
	turned.content_margin_top = style.content_margin_left
	turned.content_margin_right = style.content_margin_bottom
	turned.content_margin_bottom = style.content_margin_right
	if style is StyleBoxFlat:
		turned.expand_margin_left = style.expand_margin_top
		turned.expand_margin_top = style.expand_margin_left
		turned.expand_margin_right = style.expand_margin_bottom
		turned.expand_margin_bottom = style.expand_margin_right
		turned.border_width_left = style.border_width_top
		turned.border_width_top = style.border_width_left
		turned.border_width_right = style.border_width_bottom
		turned.border_width_bottom = style.border_width_right
	return turned

func _on_h_scroll_bar_gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_up"):
		var target := _find_closest_above_control()
		if target:
			target.grab_focus()
			h_scroll_bar.accept_event()

func _find_closest_above_control() -> Control:
	var grabber_center_x := _get_grabber_center_x()
	var bar_top := h_scroll_bar.global_position.y
	var search_root: Node = get_node_or_null(focus_search_root)
	if search_root == null:
		search_root = get_tree().root
	var best_control: Control = null
	var best_distance := INF
	for control in _collect_focusable(search_root):
		if control == h_scroll_bar:
			continue
		if control.global_position.y + control.size.y * 0.5 >= bar_top:
			continue
		var distance = abs(control.global_position.x + control.size.x * 0.5 - grabber_center_x)
		if distance < best_distance:
			best_distance = distance
			best_control = control
	return best_control

func _get_grabber_center_x() -> float:
	var track_left := h_scroll_bar.global_position.x
	var track_width := h_scroll_bar.size.x
	var range_span: float = h_scroll_bar.max_value - h_scroll_bar.min_value
	var scrollable_range: float = range_span - h_scroll_bar.page
	var grabber_width := track_width * (clampf(h_scroll_bar.page / range_span, 0.0, 1.0) if range_span > 0.0 else 1.0)
	var grabber_offset := 0.0
	if scrollable_range > 0.0:
		grabber_offset = (h_scroll_bar.value - h_scroll_bar.min_value) / scrollable_range * (track_width - grabber_width)
	return track_left + grabber_offset + grabber_width * 0.5

# ---- Wrapping at the ends ----

func _unhandled_input(event: InputEvent) -> void:
	# Only real hardware events arm or trigger a wrap (see VirtualizedList).
	if event is InputEventAction:
		return

	if event.is_action_released("ui_right"):
		_right_can_wrap = (focused_index != null and focused_index == total_items - 1)

	elif event.is_action_pressed("ui_right"):
		if _right_can_wrap and focused_index != null and focused_index == total_items - 1:
			_right_can_wrap = false
			wrap_to_start()
			get_viewport().set_input_as_handled()

	elif event.is_action_released("ui_left"):
		_left_can_wrap = _is_focus_at_start()

	elif event.is_action_pressed("ui_left"):
		if _left_can_wrap and _is_focus_at_start():
			_left_can_wrap = false
			wrap_to_end()
			get_viewport().set_input_as_handled()

func _is_focus_at_start() -> bool:
	if top_wrap_button:
		return get_viewport().gui_get_focus_owner() == top_wrap_button
	return focused_index != null and focused_index == 0

func wrap_to_end() -> void:
	if total_items == 0: return
	first_visible_index = max(0, total_items - visible_item_count)
	update_spacers()
	update_visible_items()
	scroll_horizontal = int(_items_offset() + item_width * total_items)
	_right_can_wrap = true
	focus_last()

func wrap_to_start() -> void:
	if total_items == 0: return
	first_visible_index = 0
	update_spacers()
	update_visible_items()
	scroll_horizontal = 0
	_left_can_wrap = true
	if top_wrap_button:
		top_wrap_button.grab_focus()
	else:
		focus_first()

# ---- Focus ----

## Scrolls so data_items[index] is realised in the pool, then focuses it.
func focus_index(index: int) -> void:
	if index < 0 or index >= total_items or item_pool.is_empty(): return
	_scroll_to_index(index)
	_focus_pool_item_for(index)
	# Redo once layout has caught up with the spacers (see VirtualizedList).
	await get_tree().process_frame
	if not is_inside_tree() or index >= total_items: return
	var focus_owner = get_viewport().gui_get_focus_owner()
	if focus_owner != null and not is_ancestor_of(focus_owner): return
	_scroll_to_index(index)
	_focus_pool_item_for(index)

func _scroll_to_index(index: int) -> void:
	first_visible_index = clamp(index - 2, 0, max(0, total_items - visible_item_count))
	update_spacers()
	update_visible_items()
	scroll_horizontal = int(_items_offset() + item_width * index)

# The scroll is already exact here. follow_focus would scroll again from the
# item's position before the new scroll is laid out, and overshoot.
func _focus_pool_item_for(index: int) -> void:
	var pool_index = index - first_visible_index
	if pool_index < 0 or pool_index >= item_pool.size(): return
	var follow := follow_focus
	follow_focus = false
	_focus_item(item_pool[pool_index])
	follow_focus = follow

func _focus_item(item: Control) -> void:
	if "set_focus" in item:
		item.set_focus()
	else:
		var focus_target = _find_first_focusable(item)
		if focus_target:
			focus_target.grab_focus()

func focus_last() -> void:
	for i in range(item_pool.size() - 1, -1, -1):
		if item_pool[i].visible:
			var focus_target = _find_first_focusable(item_pool[i])
			if focus_target:
				focus_target.grab_focus()
			return

func focus_first():
	if item_pool.is_empty():
		return
	var focus_target = _find_first_focusable(item_pool[0])
	if focus_target:
		focus_target.grab_focus()

func _find_first_focusable(node: Node) -> Control:
	if node is Control and node.focus_mode != Control.FOCUS_NONE:
		return node
	for child in node.get_children():
		var found = _find_first_focusable(child)
		if found:
			return found
	return null

# ---- Pool ----

func create_item() -> Control:
	return _item_scene.instantiate()

func update_item_content(item: Control, index: int):
	item.setup(data_items[index], index)
	if (index == data_items.size() - 1) && "setup_last_item" in item:
		item.setup_last_item()

func update_spacers():
	var left_width = first_visible_index * item_width
	var visible_width = visible_item_count * item_width
	var total_width = total_items * item_width
	var right_width = max(0, total_width - left_width - visible_width)
	if is_instance_valid(spacer_left):
		spacer_left.custom_minimum_size.x = left_width
	if is_instance_valid(spacer_right):
		spacer_right.custom_minimum_size.x = right_width

func update_visible_items():
	for i in range(visible_item_count):
		var data_index = first_visible_index + i
		if data_index < total_items:
			item_pool[i].visible = true
			update_item_content(item_pool[i], data_index)
		else:
			item_pool[i].visible = false

func _on_scroll_changed(value: float):
	if item_width <= 0:
		return
	var new_first_index = int((value - _items_offset()) / item_width) - 2
	new_first_index = clamp(new_first_index, 0, max(0, total_items - visible_item_count))
	if new_first_index == first_visible_index:
		return
	var diff = new_first_index - first_visible_index

	# Large jumps (fast scroll)
	if abs(diff) >= visible_item_count:
		first_visible_index = new_first_index
		update_spacers()
		update_visible_items()
		return

	# Scrolling right
	if diff > 0:
		for i in range(diff):
			var moved_item = item_pool.pop_front()
			item_pool.append(moved_item)
			hbox.move_child(moved_item, hbox.get_child_count() - 2)
			update_item_content(moved_item, first_visible_index + visible_item_count + i)
	# Scrolling left
	elif diff < 0:
		for i in range(abs(diff)):
			var moved_item = item_pool.pop_back()
			item_pool.insert(0, moved_item)
			hbox.move_child(moved_item, 1)
			update_item_content(moved_item, first_visible_index - 1 - i)

	first_visible_index = new_first_index
	update_spacers()

func _on_focus_changed(item: Control):
	if is_inside_tree():
		if item.has_meta("item_index") && data_items.size() > item.get_meta("item_index"):
			focused_index = item.get_meta("item_index")
			focused_item = data_items[focused_index]
		else:
			focused_index = null
			focused_item = null
	if scroll_horizontal < left_scroll_deadzone:
		scroll_horizontal = 0

func refresh():
	UiHelper.fire_focus_next()
	update_spacers()
	update_visible_items()
	_on_scroll_changed(scroll_horizontal)

func remove_focused_item():
	if focused_item == null:
		return
	if data_items.is_empty():
		focused_item = null
		for item in item_pool:
			item.visible = false
		update_spacers()
		return

	var new_focus_index = min(focused_index, data_items.size() - 1)
	if first_visible_index >= data_items.size():
		first_visible_index = max(0, data_items.size() - visible_item_count)
	update_spacers()
	for i in range(item_pool.size()):
		var data_index = first_visible_index + i
		if data_index < total_items:
			item_pool[i].visible = true
			update_item_content(item_pool[i], data_index)
		else:
			item_pool[i].visible = false

	_on_scroll_changed(scroll_horizontal)
	if Controller.active_container is ThemeMainSongView: return

	var target_pool_index = new_focus_index - first_visible_index
	if target_pool_index >= 0 and target_pool_index < item_pool.size():
		var item = item_pool[target_pool_index]
		if item.visible:
			_focus_item(item)
	focused_item = data_items[new_focus_index]
	focused_index = new_focus_index
