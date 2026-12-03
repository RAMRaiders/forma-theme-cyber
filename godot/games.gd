# Cyber's games, as its web theme plays them: a list down the left (each game's logo where it
# has one), and the selected game on a stage in three acts.
#   Act 1: its title alone, large and low, its fan art behind.
#   Act 2 (1.6 s): the title steps up; who made it and when; its collection: the box in 3D,
#     turning to show its back and round again, its cartridge leaning on it, screenshots fanned
#     behind.
#   Act 3 (5.2 s): its video behind everything (else its screenshots in turn); the box to a
#     corner; its story told a sentence or two at a time, like subtitles.
# Resting on a game, the list steps aside and leaves it the screen; any move brings it back.
#
# What moves: the acts' tweens, the box turning every few seconds (its 3D drawn only while it
# turns), the fan art's slow drift and the captions. A minute after the last press the drift
# and the turning stop (the Pi draws nothing then), as they do for the screensaver.
extends Control

const SAFE := 60.0
const TOP := 70.0
const BOTTOM := 1010.0
## The list: its width, its rows, how many rows are made to show it.
const RAIL := 456.0
const ROW := 82.0
const POOL := 14
## The stage's left edge, beside the list; resting, it moves left by STAGE_SHIFT.
const STAGE_X := SAFE + RAIL + 36.0
const STAGE_SHIFT := RAIL * 0.45
const STAGE_W := 1920.0 - SAFE - STAGE_X
## Its two columns: the words, then the collection.
const COL1 := 614.0
const COL2_X := COL1 + 48.0
const COL2 := STAGE_W - COL2_X
## Where the video plays: the whole screen, behind everything.
const VIDEO := Rect2(0, 0, 1920, 1080)

const ACT_TWO := 1.6
const ACT_THREE := 5.2
## The box turns this long after act 2, then each FLIP_EVERY, taking FLIP_TIME.
const FLIP_AFTER := 1.8
const FLIP_EVERY := 4.5
const FLIP_TIME := 1.4
const CAPTION_EVERY := 6.0
const STILL_EVERY := 5.0
const CAPTION_CHARS := 170
const LIST_REST := 2.4
## After this long without a press, nothing moves by itself.
const STILL_AFTER := 60.0
## The box: as tall as this on screen, seen from this far (the web's 26rem box, 60rem
## perspective), drawn in a view this big; turned this far, its spine to see.
const BOX_HEIGHT := 624.0
const PERSPECTIVE := 1440.0
const BOX_VIEW := Vector2i(900, 800)
const BOX_TURN := 22.0
## A shot fanned behind the box.
const SHOT_SIZE := Vector2(408, 306)

const ACCENT := Color("#ff2e88")
const CARD := Color("#0d1626")

const REGIONS := { "wor": "World", "us": "USA", "eu": "Europe", "jp": "Japan",
	"uk": "United Kingdom", "fr": "France", "de": "Germany", "es": "Spain", "it": "Italy",
	"nl": "Netherlands", "se": "Sweden", "br": "Brazil", "kr": "Korea", "cn": "China",
	"tw": "Taiwan", "au": "Australia", "ca": "Canada", "asi": "Asia" }
const LANGUAGES := { "en": "English", "fr": "French", "de": "German", "es": "Spanish",
	"it": "Italian", "pt": "Portuguese", "pt-br": "Portuguese (Brazil)", "nl": "Dutch",
	"sv": "Swedish", "da": "Danish", "fi": "Finnish", "no": "Norwegian", "pl": "Polish",
	"ru": "Russian", "ja": "Japanese", "ko": "Korean", "zh": "Chinese" }
## Systems whose games' descriptions are arcade histories.
const ARCADE := ["mame", "fbneo", "neogeo", "naomi", "naomi2", "atomiswave", "cps1", "cps2",
	"cps3", "model2", "model3", "daphne", "hikaru", "triforce", "chihiro", "lindbergh", "gaelco",
	"segastv", "namco2x6", "arcade"]

## Each system's case: `{ system: [width over height, depth over height] }`, `*` for others.
static var _cases := {}
## The made-up box, for games with none: front and back.
static var _made_up := {}

## The Cyber theme: its fonts, its helpers.
var cyber
var games: Array = []
var index := -1

## Bumped each time the game changes: what was waited for by an older one is dropped.
var _shown := 0
var _act := 0
var _glow := ACCENT
var _video_on := false
var _last_press := 0.0
var _still := false
var _scroll := 0.0
var _scroll_tween: Tween

var _backdrop: Control
var _drift: Tween
var _tint: TextureRect
var _list: Control
var _rows: Array[Control] = []
var _stage: Control
var _title: VBoxContainer
var _facts: GridContainer
var _collection: Control
var _shots: Array[Control] = []
var _box_rect: TextureRect
var _cartridge: TextureRect
var _captions: VBoxContainer
var _caption_line: Label
var _caption_chunks: Array[String] = []
var _caption_at := 0

var _view: SubViewport
var _pivot: Node3D
var _faces := {}
var _flipped := false
var _turning := 0

var _rest: Timer
var _flip: Timer
var _turn_captions: Timer
var _turn_stills: Timer
var _stills: Array[Texture2D] = []
var _still_at := 0


func _init(theme) -> void:
	cyber = theme
	size = Vector2(1920, 1080)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _cases.is_empty():
		var read = JSON.parse_string(FileAccess.get_file_as_string(cyber.DIR + "cases.json"))
		_cases = read if read is Dictionary else { "*": [0.71, 0.074] }
	if _made_up.is_empty():
		for side in ["front", "back"]:
			var image := Image.new()
			if image.load_svg_from_string(FileAccess.get_file_as_string(cyber.DIR + "art/box-%s.svg" % side), 1.0) == OK:
				_made_up[side] = ImageTexture.create_from_image(image)

	_backdrop = Control.new()
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.size = size
	add_child(_backdrop)
	# The game's colour rising from the bottom right, then dark to the left and along the
	# bottom so the words read over anything (over the video too).
	_tint = cyber._gradient_rect(Rect2(1920 * 0.7 - 1344, 1080 - 594, 2688, 1188), [Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)], true)
	_tint.modulate = ACCENT
	add_child(_tint)
	add_child(_shade([Color(0.016, 0.024, 0.047, 0.92), Color(0.016, 0.024, 0.047, 0.62), Color(0.016, 0.024, 0.047, 0.12), Color(0.016, 0.024, 0.047, 0.3)], [0.0, 0.3, 0.62, 1.0], false))
	add_child(_shade([Color(0.016, 0.024, 0.047, 0.55), Color(0.016, 0.024, 0.047, 0.0), Color(0.016, 0.024, 0.047, 0.88)], [0.0, 0.62, 1.0], true))

	_list = Control.new()
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.position = Vector2(SAFE, TOP)
	_list.size = Vector2(RAIL, BOTTOM - TOP)
	_list.clip_contents = true
	add_child(_list)
	for r in POOL:
		var row := _row()
		_list.add_child(row)
		_rows.append(row)

	_make_box_world()
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.position = Vector2(STAGE_X, 0)
	_stage.size = Vector2(STAGE_W, 1080)
	add_child(_stage)

	_collection = Control.new()
	_collection.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_collection.position = Vector2(COL2_X, TOP)
	_collection.size = Vector2(COL2, BOTTOM - TOP)
	_collection.pivot_offset = _collection.size / 2
	_stage.add_child(_collection)
	var middle := Vector2(COL2 / 2, (BOTTOM - TOP - 144) / 2)
	for i in 2:
		var shot := Panel.new()
		var frame := StyleBoxFlat.new()
		frame.bg_color = Color(0, 0, 0, 0.5)
		frame.border_color = Color(1, 1, 1, 0.15)
		frame.set_border_width_all(1)
		frame.set_corner_radius_all(7)
		frame.shadow_color = Color(0, 0, 0, 0.7)
		frame.shadow_size = 24
		frame.shadow_offset = Vector2(0, 19)
		shot.add_theme_stylebox_override("panel", frame)
		shot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shot.size = SHOT_SIZE
		shot.position = middle - SHOT_SIZE / 2
		shot.pivot_offset = SHOT_SIZE / 2
		var picture: TextureRect = cyber._picture(null, Rect2(Vector2.ONE, SHOT_SIZE - Vector2(2, 2)))
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.clip_contents = true
		picture.name = "Picture"
		shot.add_child(picture)
		_collection.add_child(shot)
		_shots.append(shot)
	var shadow: TextureRect = cyber._gradient_rect(Rect2(middle.x - 260, middle.y + BOX_HEIGHT / 2 - 40, 520, 110), [Color(0, 0, 0, 0.75), Color(0, 0, 0, 0)], true)
	shadow.name = "Shadow"
	_collection.add_child(shadow)
	_box_rect = TextureRect.new()
	_box_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box_rect.texture = _view.get_texture()
	_box_rect.position = middle - Vector2(BOX_VIEW) / 2
	_box_rect.size = Vector2(BOX_VIEW)
	_collection.add_child(_box_rect)
	_cartridge = cyber._picture(null, Rect2(COL2 * 0.96 - 258, BOTTOM - TOP - 120 - 288, 258, 288))
	_cartridge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cartridge.pivot_offset = _cartridge.size / 2
	_collection.add_child(_cartridge)

	_title = VBoxContainer.new()
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_theme_constant_override("separation", 14)
	_title.position = Vector2(0, TOP + 24)
	_title.size = Vector2(COL1, 0)
	_stage.add_child(_title)
	_facts = GridContainer.new()
	_facts.columns = 2
	_facts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_facts.add_theme_constant_override("h_separation", 38)
	_facts.add_theme_constant_override("v_separation", 24)
	_stage.add_child(_facts)
	_captions = VBoxContainer.new()
	_captions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_captions.add_theme_constant_override("separation", 8)
	_captions.position = Vector2(0, BOTTOM - 230)
	_captions.size = Vector2(STAGE_W * 0.7, 180)
	_captions.alignment = BoxContainer.ALIGNMENT_END
	_stage.add_child(_captions)
	var label: Label = cyber._label(cyber._mono_wide, 18, ACCENT)
	label.name = "Label"
	_captions.add_child(label)
	_caption_line = cyber._label(cyber._sans, 37, cyber.FG)
	_caption_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption_line.custom_minimum_size = Vector2(STAGE_W * 0.7, 0)
	_caption_line.add_theme_constant_override("outline_size", 10)
	_caption_line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	_captions.add_child(_caption_line)

	_rest = _timer(LIST_REST, true, _step_aside)
	_flip = _timer(FLIP_EVERY, false, _turn_box)
	_turn_captions = _timer(CAPTION_EVERY, false, _next_caption)
	_turn_stills = _timer(STILL_EVERY, false, _next_still)


func _timer(seconds: float, once: bool, run: Callable) -> Timer:
	var timer := Timer.new()
	timer.wait_time = seconds
	timer.one_shot = once
	timer.timeout.connect(run)
	add_child(timer)
	return timer


## A whole-screen shade: `colours` at `offsets`, left to right or top to bottom.
func _shade(colours: Array, offsets: Array, vertical: bool) -> TextureRect:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray(colours)
	gradient.offsets = PackedFloat32Array(offsets)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 4 if vertical else 256
	texture.height = 256 if vertical else 4
	texture.fill_from = Vector2.ZERO
	texture.fill_to = Vector2(0, 1) if vertical else Vector2(1, 0)
	var rect := TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.texture = texture
	rect.size = Vector2(1920, 1080)
	return rect


# --- The list ----------------------------------------------------------------------------------

func _row() -> Control:
	var row := Control.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size = Vector2(RAIL, ROW)
	var glow: TextureRect = _shade_row()
	glow.name = "Glow"
	row.add_child(glow)
	var bar := ColorRect.new()
	bar.name = "Bar"
	bar.color = ACCENT
	bar.size = Vector2(5, ROW)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bar)
	var name: Label = cyber._label(cyber._sans, 24, cyber.MUTED)
	name.name = "Name"
	name.position = Vector2(34, 0)
	name.size = Vector2(RAIL - 58, ROW)
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.clip_text = true
	row.add_child(name)
	var logo: TextureRect = cyber._picture(null, Rect2(34, (ROW - 60) / 2, RAIL - 58, 60))
	logo.name = "Logo"
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	logo.pivot_offset = Vector2(0, 30)
	row.add_child(logo)
	row.set_meta("game", -1)
	return row


## The selected row's light: Cyber's pink from the left, gone by two thirds.
func _shade_row() -> TextureRect:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(ACCENT, 0.34), Color(ACCENT, 0.06), Color(ACCENT, 0.0)])
	gradient.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 4
	texture.fill_to = Vector2(1, 0)
	var rect := TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.texture = texture
	rect.size = Vector2(RAIL, ROW)
	return rect


## Where the list is scrolled to with `at` selected: in the middle, but never past its ends.
func _scroll_for(at: int) -> float:
	var height := BOTTOM - TOP
	return clampf(at * ROW - (height - ROW) / 2, 0.0, maxf(0.0, games.size() * ROW - height))


func _lay_rows(scroll: float) -> void:
	_scroll = scroll
	var height := BOTTOM - TOP
	var first := int(floor(scroll / ROW))
	for k in POOL:
		var row := _rows[k]
		var at := first + k
		if at >= games.size():
			row.visible = false
			continue
		row.visible = true
		row.position = Vector2(0, at * ROW - scroll)
		# Faded at the list's top and bottom, as the web's mask.
		var middle := row.position.y + ROW / 2
		row.modulate.a = clampf(minf(middle / (height * 0.28), (height - middle) / (height * 0.28)), 0.0, 1.0)
		if int(row.get_meta("game")) != at:
			_fill_row(row, at)
		_light_row(row, at == index)


func _fill_row(row: Control, at: int) -> void:
	row.set_meta("game", at)
	var game: Dictionary = games[at]
	var name := row.get_node("Name") as Label
	var logo := row.get_node("Logo") as TextureRect
	name.text = cyber.item_name(game)
	name.visible = true
	logo.texture = null
	var id := int(game.get("id", -1))
	cyber.request_art(id, "wheel", 360, func(got: int, texture: Texture2D) -> void:
		if int(row.get_meta("game")) == at and at < games.size() and int(games[at].get("id", -1)) == got:
			logo.texture = texture
			name.visible = false)


func _light_row(row: Control, on: bool) -> void:
	(row.get_node("Glow") as CanvasItem).visible = on
	(row.get_node("Bar") as CanvasItem).visible = on
	var name := row.get_node("Name") as Label
	name.add_theme_font_override("font", cyber._sans_bold if on else cyber._sans)
	name.add_theme_color_override("font_color", cyber.FG if on else cyber.MUTED)
	var logo := row.get_node("Logo") as TextureRect
	logo.modulate.a = 1.0 if on else 0.5
	logo.scale = Vector2.ONE * (1.12 if on else 1.0)


## Resting on a game: the list fades away and the stage takes its place.
func _step_aside() -> void:
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_list, "modulate:a", 0.0, 0.7)
	tween.tween_property(_list, "position:x", SAFE - 48, 0.7)
	tween.tween_property(_stage, "position:x", STAGE_X - STAGE_SHIFT, 0.7)


func _step_back() -> void:
	if _list.modulate.a < 1.0 or _stage.position.x != STAGE_X:
		var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(_list, "modulate:a", 1.0, 0.3)
		tween.tween_property(_list, "position:x", SAFE, 0.3)
		tween.tween_property(_stage, "position:x", STAGE_X, 0.4)


# --- What the theme is told ---------------------------------------------------------------------

func show_games(list: Array) -> void:
	games = list
	index = -1
	for row in _rows:
		row.set_meta("game", -1)


func select(at: int) -> void:
	var before := index
	index = at
	pressed()
	_step_back()
	if is_inside_tree():
		_rest.start()
	var to := _scroll_for(at)
	if _scroll_tween:
		_scroll_tween.kill()
	if before < 0 or not is_inside_tree():
		_lay_rows(to)
	else:
		_scroll_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_scroll_tween.tween_method(_lay_rows, _scroll, to, 0.14)
	_lay_rows(_scroll)
	_show_game(games[at] if at >= 0 and at < games.size() else {})


func pressed() -> void:
	_last_press = Time.get_ticks_msec() / 1000.0
	if _still:
		_still = false
		_move(true)


## The screensaver: nothing moves by itself meanwhile.
func rest(on: bool) -> void:
	_still = on
	_move(not on)


func video_shown(on: bool) -> void:
	_video_on = on
	_turn_stills.stop()
	var tween := create_tween()
	tween.tween_property(_backdrop, "modulate:a", 0.0 if on else 1.0, 0.9)


func message(text: String) -> void:
	_show_game({})
	var name: Label = cyber._label(cyber._sans_bold, 77, cyber.FG)
	name.text = text
	_title.add_child(name)


func _process(_delta: float) -> void:
	if not _still and visible and Time.get_ticks_msec() / 1000.0 - _last_press > STILL_AFTER:
		_still = true
		_move(false)


## The drift and the turning go on (`on`) or stop where they are.
func _move(on: bool) -> void:
	if _drift:
		if on:
			_drift.play()
		else:
			_drift.pause()
	if not on:
		_flip.stop()
	elif _act >= 2 and _faces.has("back_shown") and not _video_on:
		_flip.start()


# --- The stage ----------------------------------------------------------------------------------

func _show_game(game: Dictionary) -> void:
	_shown += 1
	var shown := _shown
	for timer: Timer in [_flip, _turn_captions, _turn_stills]:
		timer.stop()
	for old in _title.get_children() + _facts.get_children():
		old.queue_free()
	_stills.clear()
	_glow = ACCENT
	_tint.modulate = ACCENT
	_video_on = false
	_backdrop.modulate.a = 1.0
	_act = 0
	_set_act(1, false)
	_cartridge.texture = null
	for shot in _shots:
		shot.visible = false
		(shot.get_node("Picture") as TextureRect).texture = null
	_box_rect.visible = false
	_caption_chunks.clear()
	if game.is_empty():
		_layer(null, "fanart")
		_captions.visible = false
		return
	var id := int(game.get("id", -1))
	_title_block(game, shown)
	_facts_block(game)
	_collect(game, shown)
	_story(game)
	# The fan art behind; without it, a screenshot, soft.
	if Core.art(id, "fanart", 1280) != "":
		_art(id, "fanart", 1280, shown, func(t: Texture2D) -> void: _layer(t, "fanart"))
	else:
		_layer(null, "fanart")
		_art(id, "image", 320, shown, func(t: Texture2D) -> void: _layer(t, "soft"))
	for kind in ["image", "map"]:
		_art(id, kind, 960, shown, func(t: Texture2D) -> void: _stills.append(t))
	_later(ACT_TWO, shown, func() -> void: _set_act(2, true))
	_later(ACT_TWO + FLIP_AFTER, shown, func() -> void:
		if not _still and not _video_on:
			_turn_box()
			_flip.start())
	_later(ACT_THREE, shown, func() -> void:
		_set_act(3, true)
		if _caption_chunks.size() > 1:
			_turn_captions.start())
	# No video by then: the screenshots take over, in turn.
	_later(ACT_THREE + 1.5, shown, func() -> void:
		if not _video_on and not _stills.is_empty():
			_still_at = -1
			_next_still()
			if _stills.size() > 1:
				_turn_stills.start())


func _later(seconds: float, shown: int, run: Callable) -> void:
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if shown == _shown:
			run.call())


## `kind` of the game `id`, handed to `show` if the game is still the one shown when it comes.
func _art(id: int, kind: String, width: int, shown: int, show: Callable) -> void:
	cyber.request_art(id, kind, width, func(_got: int, texture: Texture2D) -> void:
		if shown == _shown:
			show.call(texture))


## A picture over the whole screen behind the stage, faded in over the last.
func _layer(texture: Texture2D, kind: String) -> void:
	var old := _backdrop.get_children()
	for layer in old:
		var out := create_tween()
		out.tween_property(layer, "modulate:a", 0.0, 0.9)
		out.tween_callback(layer.queue_free)
	if _drift and kind != "still":
		_drift.kill()
		_drift = null
	if texture == null:
		return
	var layer: TextureRect = cyber._picture(texture, Rect2(Vector2.ZERO, size))
	layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	layer.pivot_offset = size / 2
	layer.modulate.a = 0.0
	_backdrop.add_child(layer)
	var opacity: float = { "fanart": 0.7, "soft": 0.3, "still": 0.6 }[kind]
	create_tween().tween_property(layer, "modulate:a", opacity, 0.9)
	match kind:
		"soft":
			layer.scale = Vector2.ONE * 1.15
		"still":
			layer.scale = Vector2.ONE * 1.12
			create_tween().tween_property(layer, "scale", Vector2.ONE * 1.02, 6.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		"fanart":
			# A slow drift, there and back.
			layer.scale = Vector2.ONE * 1.04
			_drift = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_drift.tween_property(layer, "scale", Vector2.ONE * 1.12, 30.0)
			_drift.parallel().tween_property(layer, "position", Vector2(-28.8, -10.8), 30.0)
			_drift.tween_property(layer, "scale", Vector2.ONE * 1.04, 30.0)
			_drift.parallel().tween_property(layer, "position", Vector2.ZERO, 30.0)
			if _still:
				_drift.pause()


func _next_still() -> void:
	if _stills.is_empty() or _video_on:
		return
	_still_at = (_still_at + 1) % _stills.size()
	_layer(_stills[_still_at], "still")


## Act 1's heart: the logo (or the name, large), then its score, marks and what kind of game.
func _title_block(game: Dictionary, shown: int) -> void:
	var id := int(game.get("id", -1))
	var name: Label = cyber._label(cyber._sans_bold, 77, cyber.FG)
	name.text = cyber.item_name(game)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.max_lines_visible = 3
	name.custom_minimum_size = Vector2(COL1, 0)
	name.add_theme_constant_override("line_spacing", -8)
	name.add_theme_constant_override("outline_size", 14)
	name.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.35))
	if Core.art(id, "wheel", 720) != "" or Core.art(id, "marquee", 720) != "":
		var logo: TextureRect = cyber._picture(null, Rect2(0, 0, COL1, 288))
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		logo.custom_minimum_size = Vector2(COL1, 288)
		_title.add_child(logo)
		var kind := "wheel" if Core.art(id, "wheel", 720) != "" else "marquee"
		_art(id, kind, 720, shown, func(t: Texture2D) -> void:
			logo.texture = t
			# As tall as the logo is, no taller.
			var tall := minf(288.0, COL1 * t.get_height() / float(t.get_width()))
			logo.custom_minimum_size.y = tall)
		name.add_theme_font_override("font", cyber._sans)
		name.add_theme_font_size_override("font_size", 28)
		name.add_theme_color_override("font_color", cyber.MUTED)
		name.max_lines_visible = 1
		name.autowrap_mode = TextServer.AUTOWRAP_OFF
		name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name.clip_text = true
	_title.add_child(name)
	var line := HFlowContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("h_separation", 17)
	line.add_theme_constant_override("v_separation", 12)
	line.custom_minimum_size = Vector2(COL1, 0)
	if game.get("favorite", false):
		line.add_child(_tag("★ Favourite", Color("#ffd75e")))
	if game.get("iconic", false):
		line.add_child(_tag("Iconic", cyber.NEON))
	var rating = game.get("rating")
	if rating is float or rating is int:
		var score: Label = cyber._label(cyber._mono, 62, _glow)
		score.name = "Score"
		score.text = "%.1f" % (roundf(float(rating) * 100.0) / 10.0)
		line.add_child(score)
		line.add_child(_stars(float(rating)))
	for word in cyber.game_facts(game):
		line.add_child(_tag(word, Color()))
	_title.add_child(line)


## A word in a pill; `colour` for a mark (a favourite), else plain.
func _tag(text: String, colour: Color) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.016, 0.024, 0.047, 0.55)
	style.border_color = Color(colour, 0.45) if colour != Color() else Color(1, 1, 1, 0.16)
	style.set_border_width_all(1)
	style.set_corner_radius_all(24)
	style.content_margin_left = 17
	style.content_margin_right = 17
	style.content_margin_top = 4
	style.content_margin_bottom = 5
	pill.add_theme_stylebox_override("panel", style)
	pill.add_child(cyber._label(cyber._sans, 23, colour if colour != Color() else cyber.FG))
	(pill.get_child(0) as Label).text = text
	return pill


func _stars(rating: float) -> Control:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var empty: Label = cyber._label(cyber._sans, 26, Color(1, 1, 1, 0.18))
	empty.text = "★★★★★"
	holder.add_child(empty)
	var width := empty.get_minimum_size()
	holder.custom_minimum_size = width + Vector2(14, 0)
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.size = Vector2(width.x * clampf(rating, 0, 1), width.y)
	var full: Label = cyber._label(cyber._sans, 26, _glow)
	full.name = "Lit"
	full.text = "★★★★★"
	clip.add_child(full)
	holder.add_child(clip)
	return holder


## Act 2: who made it, where from, what the player has done with it.
func _facts_block(game: Dictionary) -> void:
	var add := func(label: String, value: String) -> void:
		if value == "":
			return
		var pair := VBoxContainer.new()
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_theme_constant_override("separation", 2)
		pair.custom_minimum_size = Vector2((COL1 - 38) / 2, 0)
		var dt: Label = cyber._label(cyber._mono_wide, 18, _glow)
		dt.text = label.to_upper()
		dt.name = "Glow"
		pair.add_child(dt)
		var dd: Label = cyber._label(cyber._sans, 28, cyber.FG)
		dd.text = value
		dd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dd.max_lines_visible = 2
		dd.custom_minimum_size = Vector2((COL1 - 38) / 2, 0)
		pair.add_child(dd)
		_facts.add_child(pair)
	var released := str(game.get("releaseDate", "")) if game.get("releaseDate") is String else ""
	add.call("Released", _date(released) if released != "" else "")
	var developer := _text(game, "developer")
	var publisher := _text(game, "publisher")
	add.call("Developer", developer)
	add.call("Publisher", publisher if publisher != developer else "")
	add.call("Region", _names(_text(game, "region"), REGIONS))
	add.call("Languages", _names(_text(game, "lang"), LANGUAGES))
	add.call("Played", _played(game))
	if Core.art(int(game.get("id", -1)), "manual", 0) != "":
		add.call("Manual", "In the box")


## Act 2's other half: the box, its cartridge, screenshots fanned behind.
func _collect(game: Dictionary, shown: int) -> void:
	var id := int(game.get("id", -1))
	var system := str(game.get("system", ""))
	var shape: Array = _cases.get(system, _cases.get("*", [0.71, 0.074]))
	var scanned := Core.art(id, "thumbnail", 520) != ""
	var kind := "thumbnail" if scanned else ("boxart" if Core.art(id, "boxart", 520) != "" else "")
	_build_box(float(shape[0]), float(shape[1]))
	_box_rect.visible = true
	if kind == "":
		_dress_box(_made_up.get("front"), _made_up.get("back"), null)
	else:
		_dress_box(null, null, null)
		_art(id, kind, 520, shown, func(t: Texture2D) -> void:
			# The box as its front is shaped.
			_build_box(t.get_width() / float(t.get_height()), float(shape[1]))
			_dress_box(t, null, null)
			_tint_from(t))
		if scanned:
			_art(id, "boxback", 520, shown, func(t: Texture2D) -> void: _dress_box(null, t, null))
		_art(id, "boxside", 160, shown, func(t: Texture2D) -> void: _dress_box(null, null, t))
	_art(id, "cartridge", 360, shown, func(t: Texture2D) -> void: _cartridge.texture = t)
	var at := 0
	for still in ["image", "map"]:
		var shot := _shots[at]
		if Core.art(id, still, 480) == "":
			continue
		at += 1
		_art(id, still, 480, shown, func(t: Texture2D) -> void:
			(shot.get_node("Picture") as TextureRect).texture = t
			shot.visible = true)


## Act 3: the story, a sentence or two at a time.
func _story(game: Dictionary) -> void:
	_caption_chunks = captions(_text(game, "description"))
	_caption_at = 0
	_captions.visible = not _caption_chunks.is_empty()
	(_captions.get_node("Label") as Label).text = "HISTORY" if str(game.get("system", "")) in ARCADE else "STORY"
	(_captions.get_node("Label") as Label).add_theme_color_override("font_color", _glow)
	_caption_line.text = _caption_chunks[0] if not _caption_chunks.is_empty() else ""


func _next_caption() -> void:
	if _caption_chunks.size() < 2:
		return
	_caption_at = (_caption_at + 1) % _caption_chunks.size()
	var tween := create_tween()
	tween.tween_property(_caption_line, "modulate:a", 0.0, 0.35)
	tween.tween_callback(func() -> void: _caption_line.text = _caption_chunks[_caption_at])
	tween.tween_property(_caption_line, "modulate:a", 1.0, 0.35)


## The game's colour, from its box: the brightest strong colour in a small copy of it.
func _tint_from(texture: Texture2D) -> void:
	var image := texture.get_image()
	if image == null:
		return
	image = image.duplicate() as Image
	if image.is_compressed():
		image.decompress()
	image.resize(16, 16, Image.INTERPOLATE_BILINEAR)
	var best := Color()
	var best_score := 0.0
	for y in 16:
		for x in 16:
			var c := image.get_pixel(x, y)
			var score := c.s * c.v
			if c.v > 0.35 and c.s > 0.35 and score > best_score:
				best_score = score
				best = c
	if best_score <= 0.0:
		return
	_glow = Color.from_hsv(best.h, minf(best.s, 0.8), maxf(best.v, 0.92))
	create_tween().tween_property(_tint, "modulate", _glow, 1.2)
	for label: Label in _glowing():
		label.add_theme_color_override("font_color", _glow)


## The words drawn in the game's colour: the score, the lit stars, the facts' names.
func _glowing() -> Array[Label]:
	var out: Array[Label] = []
	for node in _title.find_children("Score", "Label", true, false) + _title.find_children("Lit", "Label", true, false) + _facts.find_children("Glow", "Label", true, false):
		out.append(node as Label)
	out.append(_captions.get_node("Label") as Label)
	return out


# --- The acts -----------------------------------------------------------------------------------

func _set_act(act: int, animate: bool) -> void:
	_act = act
	# The facts sit under the title as it stands in act 2.
	var title_base := Vector2(0, TOP + 24)
	var facts_base := Vector2(0, title_base.y + _title.get_combined_minimum_size().y + 48)
	var states := {
		1: { "title": [title_base + Vector2(0, 144), 1.12, 1.0], "facts": [facts_base + Vector2(0, 60), 1.0, 0.0],
			"collection": [Vector2(COL2_X + 116, TOP), 0.92, 0.0], "captions": [Vector2(0, BOTTOM - 206), 1.0, 0.0] },
		2: { "title": [title_base, 1.0, 1.0], "facts": [facts_base, 1.0, 1.0],
			"collection": [Vector2(COL2_X, TOP), 1.0, 1.0], "captions": [Vector2(0, BOTTOM - 206), 1.0, 0.0] },
		3: { "title": [title_base, 0.72, 1.0], "facts": [facts_base + Vector2(0, -24), 1.0, 0.0],
			"collection": [Vector2(COL2_X + COL2 * 0.32, TOP + (BOTTOM - TOP) * 0.3), 0.5, 1.0],
			"captions": [Vector2(0, BOTTOM - 230), 1.0, 1.0] },
	}
	var state: Dictionary = states[act]
	var parts := { "title": _title, "facts": _facts, "collection": _collection, "captions": _captions }
	var tween: Tween = null
	if animate:
		tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	for part: String in parts:
		var node: Control = parts[part]
		var to: Array = state[part]
		if tween:
			tween.tween_property(node, "position", to[0], 1.1)
			tween.tween_property(node, "scale", Vector2.ONE * float(to[1]), 1.1)
			tween.tween_property(node, "modulate:a", float(to[2]), 0.9)
		else:
			node.position = to[0]
			node.scale = Vector2.ONE * float(to[1])
			node.modulate.a = float(to[2])
	# The shots fan out from behind the box in act 2, one after another; gone in act 3.
	var middle := Vector2(COL2 / 2, (BOTTOM - TOP - 144) / 2) - SHOT_SIZE / 2
	for i in _shots.size():
		var shot := _shots[i]
		var fanned := act == 2
		var to := middle + (Vector2((i - 0.5) * 240.0, -96.0 + i * 36.0) if fanned else Vector2.ZERO)
		var turn := (i - 0.5) * 7.0 * 2.0 if fanned else 0.0
		var alpha := 1.0 if fanned else 0.0
		if tween:
			tween.tween_property(shot, "position", to, 1.1).set_delay(i * 0.12)
			tween.tween_property(shot, "rotation_degrees", turn, 1.1).set_delay(i * 0.12)
			tween.tween_property(shot, "modulate:a", alpha, 0.9).set_delay(i * 0.12)
		else:
			shot.position = to
			shot.rotation_degrees = turn
			shot.modulate.a = alpha
	# The cartridge leans in a moment after the box.
	var cart_x := COL2 * 0.96 - 258.0
	var leaning := act >= 2
	if tween:
		tween.tween_property(_cartridge, "position:x", cart_x if leaning else cart_x + 144.0, 1.1).set_delay(0.5)
		tween.tween_property(_cartridge, "rotation_degrees", 8.0 if leaning else 20.0, 1.1).set_delay(0.5)
		tween.tween_property(_cartridge, "modulate:a", 1.0 if leaning else 0.0, 0.9).set_delay(0.5)
	else:
		_cartridge.position.x = cart_x if leaning else cart_x + 144.0
		_cartridge.rotation_degrees = 8.0 if leaning else 20.0
		_cartridge.modulate.a = 1.0 if leaning else 0.0


# --- The box, in 3D -----------------------------------------------------------------------------

func _make_box_world() -> void:
	_view = SubViewport.new()
	_view.size = BOX_VIEW
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_view)
	var camera := Camera3D.new()
	camera.fov = rad_to_deg(2.0 * atan(BOX_VIEW.y / 2.0 / PERSPECTIVE))
	camera.position = Vector3(0, 0, PERSPECTIVE / BOX_HEIGHT)
	_view.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-20, 35, 0)
	light.light_energy = 0.75
	_view.add_child(light)
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.6
	world.environment = environment
	_view.add_child(world)
	_pivot = Node3D.new()
	_view.add_child(_pivot)
	for face in ["front", "back", "spine", "side", "top", "bottom"]:
		var mesh := MeshInstance3D.new()
		mesh.mesh = QuadMesh.new()
		var material := StandardMaterial3D.new()
		material.roughness = 0.5
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		material.albedo_color = Color("#1b2029") if face in ["side", "top", "bottom", "spine"] else Color.WHITE
		mesh.material_override = material
		_pivot.add_child(mesh)
		_faces[face] = mesh


## The box `wide` times as wide as tall and `deep` times as deep, standing turned to show its spine.
func _build_box(wide: float, deep: float) -> void:
	var half := Vector3(wide, 1.0, deep) / 2
	var place := {
		"front": [Vector3(0, 0, half.z), Vector3.ZERO, Vector2(wide, 1)],
		"back": [Vector3(0, 0, -half.z), Vector3(0, 180, 0), Vector2(wide, 1)],
		"spine": [Vector3(-half.x, 0, 0), Vector3(0, -90, 0), Vector2(deep, 1)],
		"side": [Vector3(half.x, 0, 0), Vector3(0, 90, 0), Vector2(deep, 1)],
		"top": [Vector3(0, half.y, 0), Vector3(-90, 0, 0), Vector2(wide, deep)],
		"bottom": [Vector3(0, -half.y, 0), Vector3(90, 0, 0), Vector2(wide, deep)],
	}
	for face: String in place:
		var mesh: MeshInstance3D = _faces[face]
		mesh.position = place[face][0]
		mesh.rotation_degrees = place[face][1]
		(mesh.mesh as QuadMesh).size = place[face][2]
	_flipped = false
	_pivot.rotation_degrees = Vector3(0, BOX_TURN, 0)
	_faces.erase("back_shown")
	_draw_box(0.0)


## Its front, back and spine pictures; null keeps what it has (made new by _build_box: none).
func _dress_box(front: Texture2D, back: Texture2D, spine: Texture2D) -> void:
	for pair in [["front", front], ["back", back], ["spine", spine]]:
		if pair[1] == null:
			continue
		var material := (_faces[pair[0]] as MeshInstance3D).material_override as StandardMaterial3D
		material.albedo_texture = pair[1]
		material.albedo_color = Color.WHITE
	if back != null:
		_faces["back_shown"] = true
	_draw_box(0.0)


## Half a turn, to its back or round to its front again (while the video plays, it rests).
func _turn_box() -> void:
	if not _faces.has("back_shown") or _video_on or _still:
		return
	_flipped = not _flipped
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_pivot, "rotation_degrees:y", BOX_TURN + (180.0 if _flipped else 360.0), FLIP_TIME)
	if not _flipped:
		tween.tween_callback(func() -> void: _pivot.rotation_degrees.y = BOX_TURN)
	_draw_box(FLIP_TIME)


## The box's view is drawn for `seconds` (while it turns), then once more and left as it is.
func _draw_box(seconds: float) -> void:
	_turning += 1
	var turn := _turning
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if seconds > 0.0 else SubViewport.UPDATE_ONCE
	if seconds > 0.0 and is_inside_tree():
		get_tree().create_timer(seconds + 0.1).timeout.connect(func() -> void:
			if turn == _turning:
				_view.render_target_update_mode = SubViewport.UPDATE_ONCE)


# --- Words ---------------------------------------------------------------------------------------

static func _text(game: Dictionary, key: String) -> String:
	var value = game.get(key)
	return value if value is String else ""


## A description as captions: whole sentences, joined up to about CAPTION_CHARS.
static func captions(text: String) -> Array[String]:
	var flat := RegEx.create_from_string("\\s+").sub(text, " ", true).strip_edges()
	var out: Array[String] = []
	if flat == "":
		return out
	var split := RegEx.create_from_string("(?<=[.!?…])\\s+(?=[A-Z0-9\"“‘(])")
	var sentences: Array[String] = []
	var from := 0
	for found in split.search_all(flat):
		sentences.append(flat.substr(from, found.get_start() - from))
		from = found.get_end()
	sentences.append(flat.substr(from))
	for sentence in sentences:
		if sentence == "":
			continue
		if not out.is_empty() and out[-1].length() + sentence.length() + 1 <= CAPTION_CHARS:
			out[-1] = out[-1] + " " + sentence
		else:
			out.append(sentence)
	return out


## `1985-09-13` → `13 Sep 1985`; `01-01` stands for the year only.
static func _date(iso: String) -> String:
	var parts := iso.substr(0, 10).split("-")
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	if parts.size() < 2 or (parts[1] == "01" and (parts.size() < 3 or parts[2] == "01")):
		return parts[0]
	var month: String = months[clampi(int(parts[1]) - 1, 0, 11)]
	if parts.size() >= 3 and parts[2] != "01":
		return "%d %s %s" % [int(parts[2]), month, parts[0]]
	return "%s %s" % [month, parts[0]]


## `us,eu` → `USA, Europe`; unknown codes as they are, upper-case.
static func _names(codes: String, table: Dictionary) -> String:
	var out: Array[String] = []
	for code in RegEx.create_from_string("[,;/ ]+").sub(codes, ",", true).split(",", false):
		out.append(table.get(code.to_lower(), code.to_upper()))
	return ", ".join(out)


## How much it has been played: `3× · 2 h 5 min · last 4 days ago`.
static func _played(game: Dictionary) -> String:
	var count := int(game.get("playCount", 0)) if game.get("playCount") != null else 0
	if count <= 0:
		return "Never yet"
	var parts: Array[String] = ["%d×" % count]
	var seconds := int(game.get("gameTime", 0)) if game.get("gameTime") != null else 0
	if seconds > 0:
		var minutes := maxi(1, seconds / 60)
		parts.append("%d min" % minutes if minutes < 60 else ("%d h %d min" % [minutes / 60, minutes % 60] if minutes % 60 else "%d h" % (minutes / 60)))
	var last := _text(game, "lastPlayed")
	if last != "":
		var days := int((Time.get_unix_time_from_system() - Time.get_unix_time_from_datetime_string(last)) / 86400.0)
		var ago := "today" if days <= 0 else ("yesterday" if days == 1 else ("%d days ago" % days if days < 30 else ("%d months ago" % (days / 30) if days < 365 else "%d years ago" % (days / 365))))
		parts.append("last " + ago)
	return " · ".join(parts)
