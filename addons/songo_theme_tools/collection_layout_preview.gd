@tool
extends Control

# A small sketch of one list's collection settings in the Songo Theme Tools
# dock: the page split into "Header" and "List" boxes in the chosen layout,
# with the list's fades drawn as gradients at its edges, and a "List
# Companions" box at the start of the list when it has any.

const CollectionSettings := preload("res://utilities/collection_settings.gd")

const HEADER_SHARE := 0.3     # of the page the header takes; the list gets the rest
const FADE_SCALE := 0.25      # preview pixels per fade pixel
const ASPECT := 9.0 / 16.0    # height / width of the page sketch
const PAD := 4.0              # above and below the sketch

var layout := "horizontal_header_list"
var list_direction := "vertical"
var fades := {}               # fade key -> pixels
var companions := 0           # how many list companions the list starts with

func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE

var _sized_for_width := -1.0

# The sketch spans the dock's width, so its height follows the width; only
# when the width changes, so a height change can't feed back into itself.
func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and absf(size.x - _sized_for_width) >= 1.0:
		_sized_for_width = size.x
		custom_minimum_size.y = roundf(size.x * ASPECT) + PAD * 2

func set_values(values: Dictionary) -> void:
	layout = values.get("layout", layout)
	list_direction = values.get("list_direction", list_direction)
	for fade in CollectionSettings.FADES:
		fades[fade] = int(values.get(fade, 0))
	queue_redraw()

func set_companions(count: int) -> void:
	companions = count
	queue_redraw()

func _draw() -> void:
	var font_color := get_theme_color("font_color", "Label")
	var line := Color(font_color, 0.45)
	var back := get_theme_color("dark_color_2", "Editor") if has_theme_color("dark_color_2", "Editor") else Color(0.12, 0.13, 0.16)
	var list_fill := get_theme_color("accent_color", "Editor") if has_theme_color("accent_color", "Editor") else Color(0.44, 0.73, 0.98)
	list_fill.a = 0.35
	var header_fill := Color(font_color, 0.12)

	# A 16:9 page as wide as the dock.
	var page := Rect2(Vector2(0, PAD), Vector2(size.x, size.x * ASPECT))
	draw_rect(page, back)

	var vertical := CollectionSettings.is_vertical(layout)
	var header_first := CollectionSettings.header_first(layout)
	var header_rect: Rect2
	var list_rect: Rect2
	if vertical:
		var h := page.size.y * HEADER_SHARE
		header_rect = Rect2(page.position, Vector2(page.size.x, h))
		list_rect = Rect2(page.position + Vector2(0, h), Vector2(page.size.x, page.size.y - h))
		if not header_first:
			list_rect.position.y = page.position.y
			header_rect.position.y = page.end.y - h
	else:
		var w := page.size.x * HEADER_SHARE
		header_rect = Rect2(page.position, Vector2(w, page.size.y))
		list_rect = Rect2(page.position + Vector2(w, 0), Vector2(page.size.x - w, page.size.y))
		if not header_first:
			list_rect.position.x = page.position.x
			header_rect.position.x = page.end.x - w

	# Companions come first in the list, scrolling with it: a strip across
	# the top of a vertical list, a column at the left of a horizontal one.
	var items_rect := list_rect
	var companions_rect := Rect2()
	if companions > 0:
		if list_direction == "horizontal":
			var w := list_rect.size.x * 0.22
			companions_rect = Rect2(list_rect.position, Vector2(w, list_rect.size.y)).grow(-3)
			items_rect = Rect2(list_rect.position + Vector2(w, 0), Vector2(list_rect.size.x - w, list_rect.size.y))
		else:
			var h := list_rect.size.y * 0.2
			companions_rect = Rect2(list_rect.position, Vector2(list_rect.size.x, h)).grow(-3)
			items_rect = Rect2(list_rect.position + Vector2(0, h), Vector2(list_rect.size.x, list_rect.size.y - h))

	draw_rect(header_rect, header_fill)
	draw_rect(list_rect, list_fill)
	_draw_items(items_rect, Color(font_color, 0.25))
	if companions > 0:
		draw_rect(companions_rect, Color(font_color, 0.18))
		draw_rect(companions_rect, Color(font_color, 0.6), false, 1.0)
	_draw_fades(list_rect, back)
	draw_rect(header_rect, line, false, 1.0)
	draw_rect(list_rect, line, false, 1.0)

	var font := get_theme_font("font", "Label")
	var font_size := get_theme_font_size("font_size", "Label")
	if not _draw_centered(font, font_size, header_rect, "Header", font_color):
		_draw_centered(font, font_size, header_rect, "H", font_color)
	_draw_centered(font, font_size, items_rect, "List", font_color)
	if companions > 0:
		var small := maxi(font_size - 4, 8)
		if not _draw_centered(font, small, companions_rect, "List Companions", font_color):
			_draw_centered(font, small, companions_rect, "LC", font_color)

# Lines between the list's items: rows for a vertical list, columns for a
# horizontal one.
func _draw_items(rect: Rect2, color: Color) -> void:
	var horizontal := list_direction == "horizontal"
	var length := rect.size.x if horizontal else rect.size.y
	var step := maxf(length / 5.0, 6.0) if horizontal else maxf(length / 6.0, 6.0)
	var at := step
	while at < length - 1.0:
		if horizontal:
			draw_line(Vector2(rect.position.x + at, rect.position.y + 3), Vector2(rect.position.x + at, rect.end.y - 3), color, 1.0)
		else:
			draw_line(Vector2(rect.position.x + 3, rect.position.y + at), Vector2(rect.end.x - 3, rect.position.y + at), color, 1.0)
		at += step

# Each fade blends from the page background at the list's edge into the list,
# scaled down to the preview and capped at half the list.
func _draw_fades(rect: Rect2, back: Color) -> void:
	var clear := Color(back, 0.0)
	var top := minf(fades.get("list_top_fade", 0) * FADE_SCALE, rect.size.y / 2)
	var bottom := minf(fades.get("list_bottom_fade", 0) * FADE_SCALE, rect.size.y / 2)
	var left := minf(fades.get("list_left_fade", 0) * FADE_SCALE, rect.size.x / 2)
	var right := minf(fades.get("list_right_fade", 0) * FADE_SCALE, rect.size.x / 2)
	var p := rect.position
	var e := rect.end
	if top > 0:
		_gradient_quad(p, Vector2(e.x, p.y), Vector2(e.x, p.y + top), Vector2(p.x, p.y + top), back, back, clear, clear)
	if bottom > 0:
		_gradient_quad(Vector2(p.x, e.y - bottom), Vector2(e.x, e.y - bottom), e, Vector2(p.x, e.y), clear, clear, back, back)
	if left > 0:
		_gradient_quad(p, Vector2(p.x + left, p.y), Vector2(p.x + left, e.y), Vector2(p.x, e.y), back, clear, clear, back)
	if right > 0:
		_gradient_quad(Vector2(e.x - right, p.y), Vector2(e.x, p.y), e, Vector2(e.x - right, e.y), clear, back, back, clear)

func _gradient_quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	draw_polygon(PackedVector2Array([a, b, c, d]), PackedColorArray([ca, cb, cc, cd]))

# False, drawing nothing, when the text doesn't fit the rect.
func _draw_centered(font: Font, font_size: int, rect: Rect2, text: String, color: Color) -> bool:
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	if text_size.x > rect.size.x - 4 or text_size.y > rect.size.y:
		return false
	var pos := rect.get_center() + Vector2(-text_size.x / 2, font.get_ascent(font_size) - text_size.y / 2)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
	return true
