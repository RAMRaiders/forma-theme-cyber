# Cyber for Forma's Godot UI: neon on dark circuit boards. The kinds of system as cards, each its
# own neon picture on its own board; a system as a page of what it is (its logo, its life, its
# hardware, a photo, a fact); a system's games as a list beside the selected one's art.
#
# Everything is drawn once and kept: the cards' pictures on a worker the first time they show,
# then nothing moves but what the pad moves (tweens of position and opacity). No endless motion.
extends FormaTheme

const DIR := "res://themes/cyber/"
const BG := Color("#04060c")
const FG := Color("#dff6ff")
const MUTED := Color("#7d93a8")
const SOFT := Color("#a9b8c6")
const NEON := Color("#22e4ff")
const AMBER := Color("#ffb547")

## Batocera's hardware words: Cyber's picture for each, its colour, and what it says under it.
const KINDS := {
	"console": ["consoles", "#22e4ff", "Plugged into the living-room TV"],
	"portable": ["handhelds", "#3dffa0", "Batteries included"],
	"computer": ["computers", "#ffb547", "Keyboards, tapes and floppies"],
	"arcade": ["arcade", "#ff2e88", "Insert coin"],
	"port": ["virtual", "#b6ff3d", "Classics rebuilt to run natively"],
	"library": ["engines", "#a77bff", "Runtimes for the games made with them"],
	"system": ["educational", "#ffe347", "Settings and helpers"],
}
## Any other group (a genre, a year…).
const OTHER := ["all", "#e6f7ff", ""]

const CARD := Vector2(570, 900)
const CARD_GAP := 30.0
const CARDS_LEFT := 75.0
const CARDS_TOP := 72.0
## The picture's stage at the top of a card; the words under it.
const STAGE := Rect2(46, 60, 478, 500)

const PANEL := Rect2(70, 68, 1780, 940)
const PHOTO := Rect2(640, 250, 660, 430)

const ROW := 56.0
const ROWS := 13
const LIST := Rect2(120, 130, 880, ROW * ROWS)
const ART := Rect2(1100, 150, 700, 525)

const REGIONS := { "JP": "Japan", "NA": "North America", "EU": "Europe", "UK": "UK",
	"DE": "Germany", "KR": "Korea", "TW": "Taiwan" }

## Cyber's own pictures of the systems (from its web theme): `{ name: { logo, hues… } }`.
static var _art_info := {}
## Each kind's card pictures, made once: `{ kind: { circuit, art, glow } }`.
static var _card_art := {}

var _mono: FontVariation
var _mono_wide: FontVariation
var _sans: Font
var _sans_bold: Font

var _screen := ""
var _items: Array = []
var _group_by := ""
var _selected := 0
var _first := 0

var _backdrop: Control
var _trail: HBoxContainer
var _home: Control
var _row: Control
var _cards: Array[Control] = []
var _system: Control
var _games: Control
var _games_list: Array = []
var _game := -1
var _rows: Array[Label] = []
var _marker: ColorRect
var _art: TextureRect
var _title: Label
var _facts: Label
var _about: Label
var _video_on := false
var _baking: Array[int] = []


func _ready() -> void:
	size = Vector2(1920, 1080)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mono = _font("DejaVuSansMono-Bold.ttf", 1)
	_mono_wide = _font("DejaVuSansMono-Bold.ttf", 4)
	_sans = _font("DejaVuSans.ttf", 0)
	_sans_bold = _font("DejaVuSans-Bold.ttf", 0)
	if _art_info.is_empty():
		var info = JSON.parse_string(FileAccess.get_file_as_string(DIR + "systems/art.json"))
		_art_info = info if info is Dictionary else {}
	_backdrop = _holed_backdrop()
	add_child(_backdrop)
	_home = Control.new()
	_row = Control.new()
	_home.add_child(_row)
	_system = Control.new()
	_games = Control.new()
	_build_games()
	for screen in [_home, _system, _games]:
		screen.visible = false
		screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(screen)
	_trail = HBoxContainer.new()
	_trail.position = Vector2(60, 18)
	_trail.add_theme_constant_override("separation", -4)
	add_child(_trail)
	show_trail([])


func _font(file: String, spacing: int) -> Font:
	var base := FontFile.new()
	base.load_dynamic_font(DIR + "fonts/" + file)
	if spacing == 0:
		return base
	var variation := FontVariation.new()
	variation.base_font = base
	variation.spacing_glyph = spacing
	return variation


func _label(font: Font, font_size: int, colour: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


# --- What Forma calls ------------------------------------------------------------------------

func warm_up(groups: Array, _games_sample: Array) -> void:
	var kinds := []
	for item: Dictionary in groups:
		kinds.append(str(item.get("key", "")))
	await _make_card_art(kinds)


func show_screen(which: String) -> void:
	_screen = which
	_home.visible = which == "groups" and _group_by != "system"
	_system.visible = which == "groups" and _group_by == "system"
	_games.visible = which == "games"
	_trail.visible = which != ""
	_backdrop.visible = which != ""


func show_groups(items: Array, group_by: String) -> void:
	_items = items
	_group_by = group_by
	_selected = 0
	_first = 0
	for card in _cards:
		card.queue_free()
	_cards.clear()
	if group_by == "system":
		return
	var keys := items.map(func(item: Dictionary) -> String: return str(item.get("key", "")) if group_by == "hardware" else "")
	for i in items.size():
		var card := _card(items[i], keys[i])
		card.position = Vector2(i * (CARD.x + CARD_GAP), 0)
		_row.add_child(card)
		_cards.append(card)
	_row.position = Vector2(CARDS_LEFT, CARDS_TOP)
	await _make_card_art(keys)
	for i in mini(_cards.size(), keys.size()):
		if is_instance_valid(_cards[i]):
			_fill_card_art(_cards[i], keys[i])


func select_group(index: int, animate: bool) -> void:
	var before := _selected
	_selected = index
	if _group_by == "system":
		_show_system(_items[index] if index < _items.size() else {}, animate)
		return
	if before < _cards.size() and before != index:
		_light(_cards[before], false)
	if index < _cards.size():
		_light(_cards[index], true)
	# Three cards show; the row moves only when the selection would leave them.
	if index < _first:
		_first = index
	elif index > _first + 2:
		_first = index - 2
	var x := CARDS_LEFT - _first * (CARD.x + CARD_GAP)
	if animate:
		create_tween().tween_property(_row, "position:x", x, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_row.position.x = x


func show_games(games: Array) -> void:
	_games_list = games
	_game = -1


func select_game(index: int, _animate: bool) -> void:
	_game = index
	for r in ROWS:
		var at := index - ROWS / 2 + r
		var label := _rows[r]
		var distance := absi(at - index)
		if at < 0 or at >= _games_list.size():
			label.text = ""
			continue
		label.text = item_name(_games_list[at])
		label.add_theme_font_override("font", _sans_bold if distance == 0 else _sans)
		label.add_theme_font_size_override("font_size", 30 if distance == 0 else 24)
		label.add_theme_color_override("font_color", FG if distance == 0 else Color(SOFT, maxf(0.25, 1.0 - distance * 0.12)))
	if index < 0 or index >= _games_list.size():
		_title.text = ""
		_facts.text = ""
		_about.text = ""
		_art.texture = null
		return
	var game: Dictionary = _games_list[index]
	_title.text = item_name(game)
	_facts.text = "  ·  ".join(game_facts(game))
	_about.text = str(game.get("desc", "")) if game.get("desc") is String else ""
	_art.texture = null
	request_art(int(game.get("id", -1)), "image", int(ART.size.x), func(id: int, texture: Texture2D) -> void:
		if _game >= 0 and _game < _games_list.size() and int(_games_list[_game].get("id", -1)) == id:
			_art.texture = texture)


func page_size() -> int:
	return ROWS


func video_area() -> Rect2:
	return ART if _screen == "games" else Rect2()


func video_shown(on: bool) -> void:
	_video_on = on
	_art.visible = not on
	_backdrop.get_meta("whole").visible = not on
	_backdrop.get_meta("holed").visible = on


func show_message(text: String) -> void:
	if _screen == "games":
		_title.text = text
		_facts.text = ""
		_about.text = ""


func show_trail(labels: Array) -> void:
	for crumb in _trail.get_children():
		crumb.queue_free()
	var steps := labels if not labels.is_empty() else ["Categories"]
	for i in steps.size():
		_trail.add_child(_crumb(str(steps[i]), i == steps.size() - 1, i == 0))


func suggested_view() -> String:
	return "kind-system"


func status_corner() -> Vector2:
	return Vector2(1860, 24)


# --- The backdrop ------------------------------------------------------------------------------

## Cyber's dark, whole; and the same with the video's area left open, shown while one plays.
func _holed_backdrop() -> Control:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var whole := ColorRect.new()
	whole.color = BG
	whole.size = Vector2(1920, 1080)
	whole.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(whole)
	var holed := Control.new()
	holed.visible = false
	for rect: Rect2 in [Rect2(0, 0, 1920, ART.position.y), Rect2(0, ART.end.y, 1920, 1080 - ART.end.y),
			Rect2(0, ART.position.y, ART.position.x, ART.size.y), Rect2(ART.end.x, ART.position.y, 1920 - ART.end.x, ART.size.y)]:
		var part := ColorRect.new()
		part.color = BG
		part.position = rect.position
		part.size = rect.size
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holed.add_child(part)
	holder.add_child(holed)
	holder.set_meta("whole", whole)
	holder.set_meta("holed", holed)
	return holder


# --- Breadcrumbs -------------------------------------------------------------------------------

class Crumb extends Control:
	var fill: Color
	var first: bool

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var tip := 12.0
		var points := PackedVector2Array([Vector2(0, 0), Vector2(w - tip, 0), Vector2(w, h / 2), Vector2(w - tip, h), Vector2(0, h)])
		if not first:
			points.append(Vector2(tip, h / 2))
		draw_colored_polygon(points, fill)


func _crumb(text: String, current: bool, first: bool) -> Control:
	var crumb := Crumb.new()
	crumb.fill = Color("#0b3a48") if current else Color("#11161f")
	crumb.first = first
	var label := _label(_mono_wide, 17, NEON if current else Color("#9fb0c0"))
	label.text = text.to_upper()
	label.position = Vector2(20 if first else 30, 6)
	crumb.add_child(label)
	var width := _mono_wide.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	crumb.custom_minimum_size = Vector2(width + (46 if first else 56), 36)
	return crumb


# --- Cards: the kinds of system ----------------------------------------------------------------

func _kind(key: String) -> Array:
	return KINDS.get(key, OTHER)


func _card(item: Dictionary, key: String) -> Control:
	var kind := _kind(key)
	var colour := Color(kind[1])
	var card := Panel.new()
	card.size = CARD
	card.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#070b15")
	plate.set_corner_radius_all(16)
	card.add_theme_stylebox_override("panel", plate)
	# Dark blue falling to near black, the category's colour glowing behind its picture.
	card.add_child(_gradient_rect(Rect2(Vector2.ZERO, CARD), [Color("#0a1324"), Color("#05070d")], false))
	card.add_child(_gradient_rect(Rect2(-60, -40, CARD.x + 120, STAGE.end.y + 160), [Color(colour, 0.16), Color(colour, 0.0)], true))
	var circuit := _picture(null, Rect2(Vector2.ZERO, CARD))
	circuit.name = "Circuit"
	circuit.modulate.a = 0.35
	card.add_child(circuit)
	var halo := _gradient_rect(Rect2(STAGE.position.x + STAGE.size.x * 0.15, STAGE.end.y - 190, STAGE.size.x * 0.7, STAGE.size.x * 0.35),
		[Color(colour, 0.45), Color(colour, 0.0)], true)
	halo.modulate.a = 0.5
	card.add_child(halo)
	for part in ["Glow", "Art"]:
		var picture := _picture(null, STAGE)
		picture.name = part
		card.add_child(picture)
	var title := _label(_mono_wide, 36, FG)
	title.name = "Title"
	title.text = item_name(item).to_upper()
	title.position = Vector2(26, CARD.y - 190)
	card.add_child(title)
	var tagline := _label(_sans, 22, SOFT)
	tagline.text = kind[2]
	tagline.position = Vector2(26, CARD.y - 140)
	card.add_child(tagline)
	var chips := HBoxContainer.new()
	chips.position = Vector2(24, CARD.y - 100)
	chips.add_theme_constant_override("separation", 10)
	var systems_here := systems_of_kind(key) if key != "" else []
	if not systems_here.is_empty():
		chips.add_child(_chip("1 system" if systems_here.size() == 1 else "%d systems" % systems_here.size(), colour))
	var games := int(item.get("gameCount", 0))
	chips.add_child(_chip("1 game" if games == 1 else "%s games" % number(games), colour))
	card.add_child(chips)
	card.add_child(_logo_row(systems_here, Rect2(26, CARD.y - 52, CARD.x - 52, 30)))
	var edge := Panel.new()
	edge.name = "Edge"
	edge.size = CARD
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.set_meta("colour", colour)
	card.add_child(edge)
	card.set_meta("colour", colour)
	_light(card, false)
	return card


## A card lit (selected) or not: its edge, its glow inside the edge, its title in its colour.
func _light(card: Control, on: bool) -> void:
	var colour: Color = card.get_meta("colour")
	var edge := StyleBoxFlat.new()
	edge.draw_center = false
	edge.set_corner_radius_all(16)
	if on:
		edge.border_color = colour
		edge.set_border_width_all(3)
		var glow := StyleBoxFlat.new()
		glow.draw_center = false
		glow.set_corner_radius_all(16)
		glow.border_color = Color(colour, 0.45)
		glow.set_border_width_all(18)
		glow.border_blend = true
		var inner := card.get_node_or_null("Inner") as Panel
		if inner == null:
			inner = Panel.new()
			inner.name = "Inner"
			inner.size = CARD
			inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(inner)
			card.move_child(inner, card.get_node("Edge").get_index())
		inner.add_theme_stylebox_override("panel", glow)
		inner.visible = true
	else:
		edge.border_color = Color(colour, 0.22)
		edge.set_border_width_all(1)
		var inner := card.get_node_or_null("Inner") as Panel
		if inner != null:
			inner.visible = false
	(card.get_node("Edge") as Panel).add_theme_stylebox_override("panel", edge)
	(card.get_node("Title") as Label).add_theme_color_override("font_color", colour if on else FG)


func _chip(text: String, colour: Color) -> Control:
	var chip := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(colour, 0.06)
	box.border_color = Color(colour, 0.5)
	box.set_border_width_all(1)
	box.set_corner_radius_all(15)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 2
	box.content_margin_bottom = 3
	chip.add_theme_stylebox_override("panel", box)
	var label := _label(_mono, 19, colour.lerp(FG, 0.35))
	label.text = text
	chip.add_child(label)
	return chip


## The systems' small logos in a row, most games first, as many as fit.
func _logo_row(systems_here: Array, area: Rect2) -> Control:
	var row := HBoxContainer.new()
	row.position = area.position
	row.size = area.size
	row.clip_contents = true
	row.add_theme_constant_override("separation", 22)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sorted := systems_here.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.get("games", 0) > b.get("games", 0))
	var used := 0.0
	for s: Dictionary in sorted:
		var texture := _system_image(str(s.get("name", "")), "logo-small.webp", true)
		if texture == null:
			continue
		var width := area.size.y * texture.get_width() / float(texture.get_height())
		width = minf(width, 150)
		if used + width > area.size.x:
			break
		used += width + 22
		var logo := _picture(texture, Rect2(Vector2.ZERO, Vector2(width, area.size.y)))
		logo.custom_minimum_size = logo.size
		row.add_child(logo)
	return row


## `texture` fitted into `rect`, its shape kept. (Godot keeps a size set before the stretch.)
func _picture(texture: Texture2D, rect: Rect2) -> TextureRect:
	var out := TextureRect.new()
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.texture = texture
	out.position = rect.position
	out.size = rect.size
	return out


## A gradient, linear top to bottom or round from the middle, over `rect`.
func _gradient_rect(rect: Rect2, colours: Array, radial: bool) -> TextureRect:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray(colours)
	gradient.offsets = PackedFloat32Array([0.0, 1.0])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	if radial:
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(0.5, 0.0)
	else:
		texture.fill_from = Vector2(0.5, 0.0)
		texture.fill_to = Vector2(0.5, 1.0)
	var out := TextureRect.new()
	out.texture = texture
	out.position = rect.position
	out.size = rect.size
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.stretch_mode = TextureRect.STRETCH_SCALE
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return out


## The cards' pictures for `kinds` not made yet, made on a worker: SVG drawn is slow on a Pi.
func _make_card_art(kinds: Array) -> void:
	var wanted := []
	for kind in kinds:
		if not _card_art.has(kind) and not kind in wanted:
			wanted.append(kind)
	if wanted.is_empty():
		return
	var made := {}
	var work := func() -> void:
		for kind: String in wanted:
			made[kind] = _draw_card_art(_kind(kind))
	var task := WorkerThreadPool.add_task(work)
	_baking.append(task)
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	_baking.erase(task)
	_card_art.merge(made)


## On a worker: a kind's circuit board and neon picture, with the picture's glow.
static func _draw_card_art(kind: Array) -> Dictionary:
	var colour := Color(kind[1])
	var hex := "#" + colour.to_html(false)
	var out := {}
	var board := FileAccess.get_file_as_string(DIR + "art/circuit-%s.svg" % kind[0])
	if board != "":
		board = board.replace('class="trace"', 'fill="none" stroke="%s" stroke-opacity=".25" stroke-width="4" stroke-linejoin="round"' % hex) \
			.replace('class="via"', 'fill="#04060c" stroke="%s" stroke-opacity=".25" stroke-width="4"' % hex) \
			.replace('class="pin"', 'fill="#8a9aa6" opacity=".25"') \
			.replace('class="chip"', 'fill="#0b0f14" stroke="#26323d" stroke-width="3" opacity=".25"') \
			.replace('class="dot"', 'fill="#1b252e" opacity=".25"') \
			.replace('class="part-small"', 'fill="#2a1d12" stroke="#4c3a22" stroke-width="2" opacity=".25"')
		var image := Image.new()
		# Drawn to cover the card, as the web's `slice`: the board's height is the card's.
		if image.load_svg_from_string(board, CARD.y / 900.0) == OK:
			out.circuit = image.get_region(Rect2i(int((image.get_width() - CARD.x) / 2), 0, int(CARD.x), int(CARD.y)))
	var art := FileAccess.get_file_as_string(DIR + "art/category-%s.svg" % kind[0])
	if art != "":
		var image := Image.new()
		if image.load_svg_from_string(art.replace("currentColor", hex), STAGE.size.x / 240.0) == OK:
			out.art = image
			# Its glow: the picture's shape in its colour, softened by drawing it small.
			var glow := image.duplicate() as Image
			glow.resize(image.get_width() / 8, image.get_height() / 8, Image.INTERPOLATE_BILINEAR)
			for y in glow.get_height():
				for x in glow.get_width():
					glow.set_pixel(x, y, Color(colour, glow.get_pixel(x, y).a * 0.55))
			out.glow = glow
	return out


func _fill_card_art(card: Control, kind: String) -> void:
	var art: Dictionary = _card_art.get(kind, {})
	if art.has("circuit"):
		(card.get_node("Circuit") as TextureRect).texture = ImageTexture.create_from_image(art.circuit)
	if art.has("art"):
		(card.get_node("Art") as TextureRect).texture = ImageTexture.create_from_image(art.art)
	if art.has("glow"):
		(card.get_node("Glow") as TextureRect).texture = ImageTexture.create_from_image(art.glow)


## One of Cyber's pictures of a system (`logo.webp`, `photo.webp`…); null when it has none. A
## logo drawn dark gets a white glow behind it (`light`) to read on the dark.
func _system_image(system: String, file: String, light: bool) -> Texture2D:
	var path := DIR + "systems/%s/%s" % [system, file]
	if system == "" or not FileAccess.file_exists(path):
		return null
	var image := Image.new()
	if image.load_webp_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		return null
	if light and _art_info.get(system, {}).get("logoDark", false):
		image = _lit(image)
	return ImageTexture.create_from_image(image)


## A dark logo on a soft white glow of its own shape.
static func _lit(image: Image) -> Image:
	var glow := image.duplicate() as Image
	var w := image.get_width()
	var h := image.get_height()
	glow.resize(maxi(1, w / 6), maxi(1, h / 6), Image.INTERPOLATE_BILINEAR)
	for y in glow.get_height():
		for x in glow.get_width():
			glow.set_pixel(x, y, Color(1, 1, 1, minf(1.0, glow.get_pixel(x, y).a * 1.6) * 0.8))
	glow.resize(w, h, Image.INTERPOLATE_BILINEAR)
	glow.convert(Image.FORMAT_RGBA8)
	var out := glow
	out.blend_rect(image, Rect2i(0, 0, w, h), Vector2i.ZERO)
	return out


# --- A system's page ---------------------------------------------------------------------------

func _hue(system: String) -> Color:
	var hues = _art_info.get(system, {}).get("hues", [])
	if hues is Array and not hues.is_empty():
		return Color.from_hsv(float(hues[0]) / 360.0, 0.85, 1.0)
	return NEON


func _info(system: String) -> Dictionary:
	var info = JSON.parse_string(FileAccess.get_file_as_string(DIR + "systems/%s/info.json" % system))
	return info if info is Dictionary else {}


func _show_system(item: Dictionary, animate: bool) -> void:
	var name := str(item.get("key", ""))
	var page := _system_page(name, item)
	for old in _system.get_children():
		if animate:
			var fade := create_tween()
			fade.tween_property(old, "modulate:a", 0.0, 0.12)
			fade.tween_callback(old.queue_free)
		else:
			old.queue_free()
	_system.add_child(page)
	if animate:
		page.modulate.a = 0.0
		create_tween().tween_property(page, "modulate:a", 1.0, 0.18)


func _system_page(name: String, item: Dictionary) -> Control:
	var info := _info(name)
	var specs: Dictionary = info.get("specs", {}) if info.get("specs") is Dictionary else {}
	var hue := _hue(name)
	var system: Dictionary = systems.get(name, {})
	var page := Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := Panel.new()
	panel.position = PANEL.position
	panel.size = PANEL.size
	panel.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#080c16")
	box.set_corner_radius_all(22)
	panel.add_theme_stylebox_override("panel", box)
	page.add_child(panel)
	panel.add_child(_gradient_rect(Rect2(-200, -300, PANEL.size.x + 400, PANEL.size.y + 500), [Color(hue, 0.13), Color(hue, 0.0)], true))
	panel.add_child(_gradient_rect(Rect2(PHOTO.position.x - PANEL.position.x - 160, PHOTO.position.y - PANEL.position.y - 40, PHOTO.size.x + 320, PHOTO.size.y + 160),
		[Color(hue, 0.22), Color(hue, 0.0)], true))
	var edge := Panel.new()
	edge.size = PANEL.size
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.border_color = Color(hue, 0.35)
	line.set_border_width_all(1)
	line.set_corner_radius_all(22)
	edge.add_theme_stylebox_override("panel", line)

	# Its logo, top left; its name where it has none.
	var logo := _system_image(name, "logo.webp", true)
	if logo != null:
		var mark := _picture(logo, Rect2(120, 100, 420, 150))
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		page.add_child(mark)
	else:
		var title := _label(_sans_bold, 46, FG)
		title.text = str(system.get("fullname", info.get("name", name)))
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.position = Vector2(120, 120)
		title.size = Vector2(440, 130)
		page.add_child(title)

	_add_life(page, specs, hue)

	# Its hardware, down the left.
	var heading := _label(_mono_wide, 16, AMBER)
	heading.text = "HARDWARE"
	heading.position = Vector2(122, 300)
	page.add_child(heading)
	var rule := ColorRect.new()
	rule.color = Color(AMBER, 0.25)
	rule.position = Vector2(122, 330)
	rule.size = Vector2(430, 1)
	page.add_child(rule)
	var y := 350.0
	for key: String in ["cpu", "memory", "graphics", "sound", "media"]:
		var value = specs.get(key)
		if not value is String or value == "" or y > 720:
			continue
		var bar := ColorRect.new()
		bar.color = hue
		bar.position = Vector2(122, y + 4)
		bar.size = Vector2(3, 56)
		page.add_child(bar)
		var what := _label(_mono_wide, 13, MUTED)
		what.text = key.to_upper()
		what.position = Vector2(138, y)
		page.add_child(what)
		var said := _label(_sans, 19, FG)
		said.text = value
		said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		said.position = Vector2(138, y + 20)
		said.size = Vector2(414, 0)
		page.add_child(said)
		y += 44 + 26 * mini(2, ceili(_sans.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x / 414.0))

	# Generation, sold and games, at the bottom left.
	# Wrapping to a second line rather than into the description beside it.
	var stats := HFlowContainer.new()
	stats.position = Vector2(122, 770)
	stats.size = Vector2(470, 120)
	stats.add_theme_constant_override("h_separation", 40)
	stats.add_theme_constant_override("v_separation", 12)
	for pair: Array in [["GENERATION", specs.get("generation")], ["SOLD", str(specs.get("unitsSold", "")).replace("~", "")],
			["GAMES", number(int(item.get("gameCount", system.get("games", 0))))]]:
		if not pair[1] is String or pair[1] == "":
			continue
		var stat := VBoxContainer.new()
		var small := _label(_mono_wide, 13, MUTED)
		small.text = pair[0]
		var big := _label(_mono, 27, FG)
		big.text = pair[1]
		stat.add_child(small)
		stat.add_child(big)
		stats.add_child(stat)
	page.add_child(stats)

	# The machine itself, in the middle, and what it was under it.
	var photo := _system_image(name, "photo.webp", false)
	if photo != null:
		page.add_child(_picture(photo, PHOTO))
	var about := _label(_sans, 24, Color(FG, 0.88))
	about.text = str(info.get("description", ""))
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.position = Vector2(PHOTO.position.x - 20, 705)
	about.size = Vector2(PHOTO.size.x + 40, 190)
	about.max_lines_visible = 4
	about.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	page.add_child(about)

	_add_best_sellers(page, name, info)

	# A fact, along the bottom.
	var facts = info.get("curiosities", [])
	if facts is Array and not facts.is_empty():
		var strip := ColorRect.new()
		strip.color = Color(hue, 0.07)
		strip.position = Vector2(PANEL.position.x, 912)
		strip.size = Vector2(PANEL.size.x, PANEL.end.y - 912)
		page.add_child(strip)
		var ask := _label(_mono_wide, 17, AMBER)
		ask.text = "DID YOU KNOW?"
		ask.position = Vector2(122, 944)
		page.add_child(ask)
		var fact := _label(_sans, 21, FG)
		fact.text = str(facts[0])
		fact.position = Vector2(330, 942)
		fact.size = Vector2(1480, 30)
		fact.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		page.add_child(fact)
	page.add_child(edge)
	edge.position = PANEL.position
	return page


## Its best sellers down the right, their boxes staggered, as many as Cyber has pictures of.
func _add_best_sellers(page: Control, name: String, info: Dictionary) -> void:
	var titles = info.get("bestsellers", [])
	if not titles is Array:
		return
	var places := [Vector2(1390, 300), Vector2(1610, 450), Vector2(1390, 610)]
	var shown := 0
	for n in titles.size():
		if shown == places.size():
			break
		var box := _system_image(name, "bestsellers/%d.webp" % (n + 1), false)
		if box == null:
			continue
		if shown == 0:
			var heading := _label(_mono_wide, 16, AMBER)
			heading.text = "BEST SELLERS"
			heading.position = Vector2(1390, 258)
			page.add_child(heading)
			var rule := ColorRect.new()
			rule.color = Color(AMBER, 0.25)
			rule.position = Vector2(1390, 288)
			rule.size = Vector2(410, 1)
			page.add_child(rule)
		var at: Vector2 = places[shown]
		page.add_child(_picture(box, Rect2(at + Vector2(0, 12), Vector2(190, 200))))
		# Games sold as a pair are named `Pokémon Ruby|Pokémon Sapphire`.
		var caption := _label(_sans, 16, FG)
		caption.text = str(titles[n]).replace("|", " / ")
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caption.max_lines_visible = 2
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.position = at + Vector2(-5, 216)
		caption.size = Vector2(200, 44)
		page.add_child(caption)
		shown += 1


## Its life along the top: launched where and when, then when it was last made.
func _add_life(page: Control, specs: Dictionary, hue: Color) -> void:
	var events := []
	var found := RegEx.create_from_string("(\\d{4})\\s*(JP|NA|EU|UK|DE|KR|TW)?")
	for m in found.search_all(str(specs.get("released", ""))):
		var year := int(m.get_string(1))
		var region := m.get_string(2)
		var event = null
		for e: Dictionary in events:
			if e.year == year:
				event = e
		if event == null:
			event = { "year": year, "regions": [] }
			events.append(event)
		if region != "" and not region in event.regions:
			event.regions.append(region)
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.year < b.year)
	for n in events.size():
		var e: Dictionary = events[n]
		e.what = "Launch" if n == 0 else (REGIONS.get(e.regions[0], e.regions[0]) if e.regions.size() == 1 else ("Abroad" if e.regions.size() > 1 else "Release"))
	var end := RegEx.create_from_string("\\d{4}\\s*[–-]\\s*(\\d{4})").search(str(specs.get("lifetime", "")))
	if end != null and not events.is_empty() and int(end.get_string(1)) > events[-1].year:
		events.append({ "year": int(end.get_string(1)), "what": "Last made", "regions": [] })
	if events.size() < 2:
		return
	var left := 700.0
	var step := minf(172.0, 600.0 / (events.size() - 1))
	var line := ColorRect.new()
	line.color = Color(hue, 0.7)
	line.position = Vector2(left, 186)
	line.size = Vector2(step * (events.size() - 1), 2)
	page.add_child(line)
	for n in events.size():
		var x := left + n * step
		var dot := Panel.new()
		var disc := StyleBoxFlat.new()
		disc.bg_color = hue if n < events.size() - 1 else Color("#ffe347")
		disc.set_corner_radius_all(8)
		dot.add_theme_stylebox_override("panel", disc)
		dot.position = Vector2(x - 8, 179)
		dot.size = Vector2(16, 16)
		page.add_child(dot)
		var year := _label(_mono, 28, FG)
		year.text = str(events[n].year)
		year.position = Vector2(x - 80, 128)
		year.size = Vector2(160, 36)
		year.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		page.add_child(year)
		var what := _label(_sans, 19, SOFT)
		what.text = events[n].what
		what.position = Vector2(x - 90, 204)
		what.size = Vector2(180, 26)
		what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		page.add_child(what)


# --- A system's games --------------------------------------------------------------------------

func _build_games() -> void:
	_games.add_child(_gradient_rect(Rect2(900, -200, 1300, 1200), [Color(NEON, 0.08), Color(NEON, 0.0)], true))
	_marker = ColorRect.new()
	_marker.color = NEON
	_marker.position = Vector2(LIST.position.x - 22, LIST.position.y + ROW * (ROWS / 2) + 10)
	_marker.size = Vector2(4, ROW - 20)
	_games.add_child(_marker)
	for r in ROWS:
		var label := _label(_sans, 24, SOFT)
		label.position = Vector2(LIST.position.x, LIST.position.y + r * ROW)
		label.size = Vector2(LIST.size.x, ROW)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_games.add_child(label)
		_rows.append(label)
	_art = _picture(null, ART)
	_games.add_child(_art)
	_title = _label(_sans_bold, 34, FG)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.position = Vector2(ART.position.x, ART.end.y + 30)
	_title.size = Vector2(ART.size.x, 0)
	_title.max_lines_visible = 2
	_games.add_child(_title)
	_facts = _label(_mono, 19, NEON)
	_facts.position = Vector2(ART.position.x, ART.end.y + 130)
	_games.add_child(_facts)
	_about = _label(_sans, 19, SOFT)
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_about.position = Vector2(ART.position.x, ART.end.y + 172)
	_about.size = Vector2(ART.size.x, 190)
	_about.max_lines_visible = 6
	_about.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_games.add_child(_about)


func _exit_tree() -> void:
	for task in _baking:
		WorkerThreadPool.wait_for_task_completion(task)
	_baking.clear()
	super._exit_tree()
