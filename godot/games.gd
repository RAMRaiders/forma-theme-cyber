# Cyber's games: a rail of names down the left, and the selected game on a stage of its own,
# as the web theme has it: its fan art behind, its logo, a screenshot (its video, once it rests
# there), its box standing in 3D with its spine and its cartridge leaning on it, who made it
# and what it is. The rail dims while the player rests on a game and is back on any move.
#
# Drawn when the selection changes, then still: the box's perspective is a shader drawn once.
extends Control

const ROW := 54.0
const ROWS := 15
const RAIL := Rect2(80, 135, 540, ROW * ROWS)
const LOGO := Rect2(720, 80, 760, 170)
## Where the screenshot shows, and the video plays.
const SHOT := Rect2(720, 300, 680, 510)
## The box's front stands in here, its spine to its left.
const BOX := Rect2(1500, 330, 330, 430)
const SPINE := 44.0
## Seconds resting on a game before the rail dims.
const REST := 2.4

const FACE := """
shader_type canvas_item;
// A face of a box turned away from the viewer: its far edge `far` as tall as its near one,
// foreshortened as a real one is. `shade` darkens a side in the shadow.
uniform float far = 0.86;
uniform bool near_left = true;
uniform float shade = 1.0;
void fragment() {
	float a = 1.0 / far - 1.0;
	float sx = near_left ? UV.x : 1.0 - UV.x;
	float u = sx / ((1.0 + a) - a * sx);
	float v = (UV.y - 0.5) * (1.0 + a * u) + 0.5;
	if (v < 0.0 || v > 1.0) discard;
	vec4 c = texture(TEXTURE, vec2(near_left ? u : 1.0 - u, v));
	COLOR = vec4(c.rgb * shade, c.a);
}
"""

const HOLE := """
shader_type canvas_item;
// Left open where the video plays (x, y, w, h, of the screen), while it does.
uniform vec4 hole = vec4(0.0);
void fragment() {
	vec2 p = SCREEN_UV - hole.xy;
	if (hole.z > 0.0 && p.x >= 0.0 && p.y >= 0.0 && p.x <= hole.z && p.y <= hole.w) discard;
	COLOR = texture(TEXTURE, UV) * COLOR;
}
"""

## The Cyber theme: its fonts, its helpers, and Forma's art.
var cyber
var games: Array = []
var index := -1

var _rail: Control
var _rows: Array[Label] = []
var _fanart: TextureRect
var _logo: TextureRect
var _name: Label
var _facts: Label
var _credits: Label
var _about: Label
var _shot: TextureRect
var _front: TextureRect
var _spine: TextureRect
var _cartridge: TextureRect
var _rest: Timer


func _init(theme) -> void:
	cyber = theme
	size = Vector2(1920, 1080)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fanart = cyber._picture(null, Rect2(0, 0, 1920, 1080))
	_fanart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_fanart.modulate = Color(1, 1, 1, 0.32)
	var hole := ShaderMaterial.new()
	hole.shader = _shader(HOLE)
	_fanart.material = hole
	add_child(_fanart)
	# Dark behind the rail and along the bottom, so the words read over any fan art.
	# Neither over the video's area: nothing may be drawn there while it plays.
	add_child(cyber._gradient_rect(Rect2(-400, 0, SHOT.position.x + 400, 1080), [Color(cyber.BG, 0.92), Color(cyber.BG, 0.0)], false))
	(get_child(-1) as TextureRect).texture.fill_from = Vector2(0.3, 0.5)
	(get_child(-1) as TextureRect).texture.fill_to = Vector2(1.0, 0.5)
	add_child(cyber._gradient_rect(Rect2(0, SHOT.end.y, 1920, 1080 - SHOT.end.y), [Color(cyber.BG, 0.3), Color(cyber.BG, 0.9)], false))

	_rail = Control.new()
	_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rail)
	var marker := ColorRect.new()
	marker.color = cyber.NEON
	marker.position = Vector2(RAIL.position.x - 20, RAIL.position.y + ROW * (ROWS / 2) + 10)
	marker.size = Vector2(4, ROW - 20)
	_rail.add_child(marker)
	for r in ROWS:
		var label: Label = cyber._label(cyber._sans, 22, cyber.SOFT)
		label.position = Vector2(RAIL.position.x, RAIL.position.y + r * ROW)
		label.size = Vector2(RAIL.size.x, ROW)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_rail.add_child(label)
		_rows.append(label)

	_logo = cyber._picture(null, LOGO)
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	add_child(_logo)
	_name = cyber._label(cyber._sans_bold, 54, cyber.FG)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name.max_lines_visible = 2
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_name.position = LOGO.position
	_name.size = LOGO.size
	add_child(_name)
	_facts = cyber._label(cyber._mono, 20, cyber.NEON)
	_facts.position = Vector2(LOGO.position.x, LOGO.end.y + 10)
	add_child(_facts)

	_shot = cyber._picture(null, SHOT)
	add_child(_shot)

	_spine = TextureRect.new()
	_spine.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_spine.stretch_mode = TextureRect.STRETCH_SCALE
	_spine.material = _face(false, 0.9, 0.7)
	add_child(_spine)
	_front = TextureRect.new()
	_front.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_front.stretch_mode = TextureRect.STRETCH_SCALE
	_front.material = _face(true, 0.86, 1.0)
	add_child(_front)
	# The cartridge leans on the box's corner, in front of it (and clear of the video).
	_cartridge = cyber._picture(null, Rect2(SHOT.end.x + 30, BOX.end.y - 150, 190, 170))
	_cartridge.rotation_degrees = -6
	_cartridge.pivot_offset = _cartridge.size / 2
	add_child(_cartridge)

	_credits = cyber._label(cyber._sans, 20, cyber.SOFT)
	_credits.position = Vector2(SHOT.position.x, SHOT.end.y + 18)
	add_child(_credits)
	_about = cyber._label(cyber._sans, 21, Color(cyber.FG, 0.85))
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_about.max_lines_visible = 4
	_about.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_about.position = Vector2(SHOT.position.x, SHOT.end.y + 56)
	_about.size = Vector2(1830 - SHOT.position.x, 130)
	add_child(_about)

	_rest = Timer.new()
	_rest.one_shot = true
	_rest.wait_time = REST
	_rest.timeout.connect(func() -> void:
		create_tween().tween_property(_rail, "modulate:a", 0.3, 0.5))
	add_child(_rest)


static func _shader(code: String) -> Shader:
	var shader := Shader.new()
	shader.code = code
	return shader


static func _face(near_left: bool, far: float, shade: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = _shader(FACE)
	material.set_shader_parameter("near_left", near_left)
	material.set_shader_parameter("far", far)
	material.set_shader_parameter("shade", shade)
	return material


func show_games(list: Array) -> void:
	games = list
	index = -1


func select(at: int) -> void:
	index = at
	_rail.modulate.a = 1.0
	if is_inside_tree():
		_rest.start()
	for r in ROWS:
		var shown := at - ROWS / 2 + r
		var label := _rows[r]
		var distance := absi(shown - at)
		if shown < 0 or shown >= games.size():
			label.text = ""
			continue
		label.text = cyber.item_name(games[shown])
		label.add_theme_font_override("font", cyber._sans_bold if distance == 0 else cyber._sans)
		label.add_theme_font_size_override("font_size", 28 if distance == 0 else 22)
		label.add_theme_color_override("font_color", cyber.FG if distance == 0 else Color(cyber.SOFT, maxf(0.2, 1.0 - distance * 0.11)))
	for picture: TextureRect in [_fanart, _logo, _shot, _front, _spine, _cartridge]:
		picture.texture = null
	if at < 0 or at >= games.size():
		for words: Label in [_name, _facts, _credits, _about]:
			words.text = ""
		return
	var game: Dictionary = games[at]
	_name.text = cyber.item_name(game)
	_name.visible = true
	_facts.text = "  ·  ".join(cyber.game_facts(game))
	var made := []
	for key in ["developer", "publisher"]:
		if game.get(key) is String and game[key] != "" and not game[key] in made:
			made.append(game[key])
	_credits.text = " / ".join(made)
	_about.text = game.description if game.get("description") is String else ""
	var id := int(game.get("id", -1))
	_art(id, "fanart", 1280, func(t: Texture2D) -> void: _fanart.texture = t)
	_art(id, "wheel", 760, func(t: Texture2D) -> void:
		_logo.texture = t
		_name.visible = false)
	_art(id, "image", int(SHOT.size.x), func(t: Texture2D) -> void: _shot.texture = t)
	_art(id, "cartridge", 220, func(t: Texture2D) -> void: _cartridge.texture = t)
	_art(id, "thumbnail", int(BOX.size.x), _stand_box)
	_art(id, "boxside", 120, func(t: Texture2D) -> void:
		_spine.texture = t
		_place_spine())


## `kind` of the game `id`, handed to `show` if it is still the one selected when it comes.
func _art(id: int, kind: String, width: int, show: Callable) -> void:
	cyber.request_art(id, kind, width, func(got: int, texture: Texture2D) -> void:
		if index >= 0 and index < games.size() and int(games[index].get("id", -1)) == got:
			show.call(texture))


## The front, as tall as fits and as wide as its picture is, standing on the box's floor.
func _stand_box(texture: Texture2D) -> void:
	var aspect := texture.get_width() / float(texture.get_height())
	var height := minf(BOX.size.y, BOX.size.x / (aspect * 0.92))
	_front.texture = texture
	_front.position = Vector2(BOX.position.x, BOX.end.y - height)
	_front.size = Vector2(height * aspect * 0.92, height)
	_place_spine()


func _place_spine() -> void:
	if _front.texture == null:
		return
	_spine.position = Vector2(_front.position.x - SPINE, _front.position.y)
	_spine.size = Vector2(SPINE, _front.size.y)


func video_shown(on: bool) -> void:
	_shot.visible = not on
	var hole := Vector4.ZERO
	if on:
		hole = Vector4(SHOT.position.x / 1920.0, SHOT.position.y / 1080.0, SHOT.size.x / 1920.0, SHOT.size.y / 1080.0)
	(_fanart.material as ShaderMaterial).set_shader_parameter("hole", hole)


func message(text: String) -> void:
	_name.text = text
	_name.visible = true
	_logo.texture = null
	for words: Label in [_facts, _credits, _about]:
		words.text = ""
