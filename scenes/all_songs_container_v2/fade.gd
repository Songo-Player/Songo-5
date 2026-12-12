extends TextureRect
class_name TopBottomFadeMask

# Fades the list's edges: a mask texture, solid in the middle and fading to
# transparent over each edge's fade width. The page sets the widths from the
# theme's collection settings (see AllSongsContainerV2 and CollectionSettings).
var top_fade_height: int = 0
var bottom_fade_height: int = 16
var left_fade_width: int = 0
var right_fade_width: int = 0

@export var fill_color: Color = Color.WHITE
@export var fade_to_color: Color = Color.TRANSPARENT

var _mask_texture: ImageTexture

func _ready() -> void:
	_update_mask()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		call_deferred("_update_mask")

func set_fades(top: int, bottom: int, left: int, right: int) -> void:
	if [top, bottom, left, right] == [top_fade_height, bottom_fade_height, left_fade_width, right_fade_width]:
		return
	top_fade_height = top
	bottom_fade_height = bottom
	left_fade_width = left
	right_fade_width = right
	if is_node_ready():
		call_deferred("_update_mask")

func _update_mask() -> void:
	if size.x <= 0 or size.y <= 0:
		return

	var w := int(size.x)
	var h := int(size.y)

	# How solid each column is, from the left/right fades. Rows are built from
	# these and scaled by the row's own top/bottom fade, so corners fade both ways.
	var column_factors := PackedFloat32Array()
	column_factors.resize(w)
	for x in w:
		column_factors[x] = _edge_factor(x, w, left_fade_width, right_fade_width)

	var solid_row := _row_bytes(column_factors, 1.0)
	var data := PackedByteArray()
	for y in h:
		var row_factor := _edge_factor(y, h, top_fade_height, bottom_fade_height)
		data.append_array(solid_row if row_factor >= 1.0 else _row_bytes(column_factors, row_factor))

	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)

	# update() only takes an image of the texture's own size.
	if _mask_texture == null or Vector2i(_mask_texture.get_size()) != Vector2i(w, h):
		_mask_texture = ImageTexture.create_from_image(img)
	else:
		_mask_texture.update(img)

	texture = _mask_texture

# 0 at the very edge of a faded side, rising to 1 at the fade's inner end.
static func _edge_factor(i: int, length: int, start_fade: int, end_fade: int) -> float:
	var factor := 1.0
	if start_fade > 0 and i < start_fade:
		factor = minf(factor, float(i) / float(maxi(start_fade - 1, 1)))
	var from_end := length - 1 - i
	if end_fade > 0 and from_end < end_fade:
		factor = minf(factor, float(from_end) / float(maxi(end_fade - 1, 1)))
	return factor

func _row_bytes(column_factors: PackedFloat32Array, row_factor: float) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(column_factors.size() * 4)
	for x in column_factors.size():
		var color := fade_to_color.lerp(fill_color, column_factors[x] * row_factor)
		bytes[x * 4] = color.r8
		bytes[x * 4 + 1] = color.g8
		bytes[x * 4 + 2] = color.b8
		bytes[x * 4 + 3] = color.a8
	return bytes
