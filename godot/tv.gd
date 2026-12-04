# A TV of a console's day round a game's screenshots (and its video, played in its screen), drawn
# as the web theme draws it: a wood-grain set (to '83), a beige one (to '92), a black one (to
# '99), a flat screen after; other systems their picture in a plain frame. Drawn once, still.
extends Control

const CABINET := { "wood": Color("#7a4a24"), "beige": Color("#cdc3a6"), "black": Color("#17181b") }
const PANEL := { "wood": Color("#2b2219"), "beige": Color("#b3a98c"), "black": Color("#222327") }
const KNOB := { "wood": Color("#c9c9c9"), "beige": Color("#4a4740"), "black": Color("#3a3b40") }

## Static for a screen with nothing on it, made once.
static var _noise: ImageTexture

var cyber
var era := "plain"
var _screen: Control
var _black: ColorRect
var _body: Body
## The tube's corners.
var _round := 0.0
var _picture: TextureRect
var _static: TextureRect
var _no_signal: Control


func _init(theme) -> void:
	cyber = theme
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _noise == null:
		var image := Image.create(220, 165, false, Image.FORMAT_L8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for y in image.get_height():
			for x in image.get_width():
				image.set_pixel(x, y, Color.from_hsv(0, 0, rng.randf_range(0.08, 0.6)))
		_noise = ImageTexture.create_from_image(image)
	# The screen under the set's body: the body is a frame round it, drawn over its corners, so
	# where the video plays nothing of the set is drawn.
	_screen = Control.new()
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.clip_contents = true
	add_child(_screen)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(_black)
	_static = TextureRect.new()
	_static.texture = _noise
	_static.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_static.stretch_mode = TextureRect.STRETCH_SCALE
	_static.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_static.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(_static)
	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(_picture)
	_no_signal = PanelContainer.new()
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color.BLACK
	plate.content_margin_left = 20
	plate.content_margin_right = 20
	plate.content_margin_top = 6
	plate.content_margin_bottom = 8
	_no_signal.add_theme_stylebox_override("panel", plate)
	var words: Label = cyber._label(cyber._mono_wide, 28, Color.WHITE)
	words.text = "NO SIGNAL"
	_no_signal.add_child(words)
	_no_signal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(_no_signal)
	_body = Body.new()
	_body.tv = self
	add_child(_body)


## Its kind of set, as big as fits `room` (in its parent's pixels), in the middle of it.
func set_era(kind: String, room: Rect2) -> void:
	era = kind
	var screen_aspect := 16.0 / 9.0 if kind == "flat" else 4.0 / 3.0
	# How wide the whole set is for its height, and where its screen is in it (fractions).
	# The screen as big as the set lets it: a thin cabinet round it, a narrow panel beside it.
	var aspect := 1.42
	var screen := Rect2(0.022, 0.03, 0.85, 0.94)
	match kind:
		"flat":
			aspect = 1.6
			screen = Rect2(0.012, 0.02, 0.976, 0.88)
		"plain":
			aspect = screen_aspect
			screen = Rect2(0.012, 0.016, 0.976, 0.968)
	var w := minf(room.size.x, room.size.y * aspect)
	size = Vector2(w, w / aspect)
	position = room.position + (room.size - size) / 2
	var rect := Rect2(screen.position * size, screen.size * size)
	if kind != "plain" and kind != "flat":
		# A 4:3 tube, as tall as the set lets it be.
		rect.size.y = minf(rect.size.y, rect.size.x / screen_aspect)
	_screen.position = rect.position
	_screen.size = rect.size
	_round = rect.size.x * (0.06 if kind in ["wood", "beige", "black"] else 0.004)
	_body.size = size
	for child: Control in [_black, _static, _picture]:
		child.position = Vector2.ZERO
		child.size = rect.size
	_no_signal.position = (rect.size - _no_signal.get_combined_minimum_size()) / 2
	_body.queue_redraw()


## A screenshot on its screen; null: static, NO SIGNAL.
func show_picture(texture: Texture2D) -> void:
	_picture.texture = texture
	_picture.visible = texture != null
	_static.visible = texture == null
	_no_signal.visible = texture == null


## The screen left see-through, its video playing under it (`on`).
func see_through(on: bool) -> void:
	_screen.visible = not on


## Its screen, in screen pixels: where the video plays.
func screen_rect() -> Rect2:
	return Rect2(_screen.global_position, _screen.size)


## The set round its screen, as a frame: drawn over the screen's corners, never over the screen.
class Body extends Control:
	var tv

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		tv._draw_body(self)


## Points round a rounded rectangle, the same number for any (so two make a ring), clockwise from
## its top-left corner's start.
static func _rounded(rect: Rect2, radius: float) -> PackedVector2Array:
	var r := minf(radius, minf(rect.size.x, rect.size.y) / 2)
	var out := PackedVector2Array()
	var corners := [[Vector2(rect.position.x + r, rect.position.y + r), 180.0],
		[Vector2(rect.end.x - r, rect.position.y + r), 270.0],
		[Vector2(rect.end.x - r, rect.end.y - r), 0.0],
		[Vector2(rect.position.x + r, rect.end.y - r), 90.0]]
	for corner: Array in corners:
		for i in 7:
			var angle := deg_to_rad(float(corner[1]) + i * 15.0)
			out.append(corner[0] + Vector2(cos(angle), sin(angle)) * r)
	return out


## A frame between two rounded rectangles, `outer` round `inner`, in `colour`.
static func _ring(on: CanvasItem, outer: Rect2, outer_r: float, inner: Rect2, inner_r: float, colour: Color) -> void:
	var a := _rounded(outer, outer_r)
	var b := _rounded(inner, inner_r)
	var n := a.size()
	for i in n:
		var j := (i + 1) % n
		on.draw_colored_polygon(PackedVector2Array([a[i], a[j], b[j], b[i]]), colour)


func _draw_body(on: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	var tube := Rect2(_screen.position, _screen.size)
	if era == "plain":
		_ring(on, Rect2(Vector2.ZERO, size), 6, tube, 2, Color(0, 0, 0, 0.6))
		on.draw_rect(Rect2(Vector2.ZERO, size), Color(0.13, 0.89, 1.0, 0.25), false, 1.0)
		return
	if era == "flat":
		var body := Rect2(0, 0, w, tube.position.y * 2 + tube.size.y)
		_ring(on, body, w * 0.01, tube, 0, Color("#0b0b0d"))
		var foot := body.end.y
		on.draw_colored_polygon(PackedVector2Array([Vector2(w * 0.45, foot), Vector2(w * 0.55, foot), Vector2(w * 0.58, h), Vector2(w * 0.42, h)]), Color("#1a1b1f"))
		on.draw_rect(Rect2(w * 0.32, h - 6, w * 0.36, 6), Color("#24262b"))
		return
	var body := Rect2(0, 0, w, tube.position.y * 2 + tube.size.y)
	var bezel := tube.grow(6)
	# A soft shadow under it, its feet.
	on.draw_rect(Rect2(w * 0.04, body.end.y, w * 0.92, 10), Color(0, 0, 0, 0.35))
	if era == "wood":
		for x in [0.12, 0.82]:
			on.draw_rect(Rect2(w * x, body.end.y - 2, w * 0.05, minf(h - body.end.y + 2, w * 0.03)), Color("#2b1c10"))
	_ring(on, body, w * 0.03, bezel, _round * 1.25, CABINET[era])
	if era == "wood":
		# The grain: thin lines of darker and lighter wood, round the screen.
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for i in 46:
			var y := rng.randf_range(6, body.size.y - 6)
			var shade := Color(Color("#5a3416") if i % 2 == 0 else Color("#94602f"), 0.35)
			var width := rng.randf_range(1, 2.5)
			if y < bezel.position.y or y > bezel.end.y:
				on.draw_line(Vector2(w * 0.02, y), Vector2(w * 0.98, y), shade, width)
			else:
				on.draw_line(Vector2(w * 0.02, y), Vector2(bezel.position.x, y), shade, width)
				on.draw_line(Vector2(bezel.end.x, y), Vector2(w * 0.98, y), shade, width)
	var rim := Color("#14110e") if era == "wood" else (Color("#2c2b28") if era == "beige" else Color("#0b0b0c"))
	_ring(on, bezel, _round * 1.25, tube, _round, rim)
	# The panel beside it: two knobs, a grille.
	var panel := Rect2(bezel.end.x + w * 0.015, tube.position.y - 4, w - bezel.end.x - w * 0.035, tube.size.y + 8)
	var plate := StyleBoxFlat.new()
	plate.bg_color = PANEL[era]
	plate.border_color = Color(1, 1, 1, 0.12)
	plate.set_border_width_all(1)
	plate.set_corner_radius_all(4)
	on.draw_style_box(plate, panel)
	var knob := panel.size.x * 0.32
	for i in 2:
		var at := Vector2(panel.get_center().x, panel.position.y + knob * (1.3 + i * 2.4))
		on.draw_circle(at, knob + 2, Color(0, 0, 0, 0.5))
		on.draw_circle(at, knob, KNOB[era])
		on.draw_circle(at - Vector2(knob, knob) * 0.3, knob * 0.35, Color(1, 1, 1, 0.35))
	var y := panel.position.y + knob * 6.2
	while y < panel.end.y - 10:
		on.draw_line(Vector2(panel.position.x + 8, y), Vector2(panel.end.x - 8, y), Color(0, 0, 0, 0.55), 3)
		y += 9
	if era == "black":
		on.draw_circle(Vector2(panel.get_center().x, panel.end.y - 14), 4, Color("#ff3b3b"))
