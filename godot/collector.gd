# Cyber's Collector view: a game list as a collector keeps one, as the web theme has it.
#
# - While the selection moves, the shelf: every game a box lying on its side, spine out, the
#   selected one in the middle, lit; beside it a TV of its console's day showing the game. A
#   moment after the last move it goes.
# - Then the game, over its fan art, in bays under a grading label: the case (its box in 3D,
#   turned face by face, front, spine, back, then its cartridge; left and right turn it), the
#   footage (its screenshots in turn in that TV, then its video, played there), its story
#   scrolling slowly, and the dossier: everything known about it, what it offers, what the
#   player has done with it.
#
# Still between moves: the box's view is drawn only while it turns, nothing else moves but the
# screenshots' turn, the story's slow scroll, and the box's turn every few seconds; all of it
# stops a minute after the last press.
extends Control

const Box3D := preload("res://themes/cyber/box3d.gd")

const SAFE := 60.0
const LABEL := Rect2(60, 58, 1800, 124)
const TOP := 201.0
const BOTTOM := 1000.0
const GAP := 21.0
const CASE := Rect2(60, TOP, 507, BOTTOM - TOP)
const FOOTAGE := Rect2(CASE.end.x + GAP, TOP, 820, 610)
const STORY := Rect2(FOOTAGE.position.x, FOOTAGE.end.y + 19, FOOTAGE.size.x, BOTTOM - FOOTAGE.end.y - 19)
const DOSSIER := Rect2(FOOTAGE.end.x + GAP, TOP, 1860 - FOOTAGE.end.x - GAP, BOTTOM - TOP)
## A bay's tag above its content.
const TAG := 40.0
## The shelf: where it is, its spines' length and thickness, their pitch.
const SHELF := Rect2(60, 195, 1800, 821)
const SPINE_LEN := 528.0
const SPINE_H := 68.0
const PITCH := 77.0
const POOL := 13

## A moment after the last move, the shelf goes and the game is shown.
const DROP := 2.4
## Its screenshots each this long; its video this long after it is shown.
const SHOT_EVERY := 4.0
const VIDEO_AFTER := 2.5
## The box's first turn, then each after; each turn takes TURN_TIME.
const FIRST_TURN := 3.2
const TURN_EVERY := 4.6
const TURN_TIME := 1.1
## The story scrolls this fast, resting this long at each end.
const STORY_SPEED := 16.0
const STORY_REST := 3.0
const STILL_AFTER := 60.0

const BOX_VIEW := Vector2i(507, 700)
const BOX_HEIGHT := 420.0
const BOX_MAX := 528.0
const PERSPECTIVE := 1440.0
## Turned to its spine, shown up to this much bigger, to read.
const SPINE_ZOOM := 1.5

const NEON := Color("#22e4ff")
const PANEL := Color(0.04, 0.063, 0.11, 0.88)
const GOLD := Color("#ffd75e")
const DIM := Color(0.008, 0.016, 0.04, 0.5)

const POSES := [["front", "Front", 0.0], ["spine", "Spine", 90.0], ["back", "Back", 180.0]]

const ICONS := {
	"rating": '<path d="M12 3l7 3v5c0 4.5-3 8.2-7 10-4-1.8-7-5.5-7-10V6z"/><path d="M9.5 12.5h5"/>',
	"manual": '<path d="M5 4.5A1.5 1.5 0 0 1 6.5 3H19v15H6.5A1.5 1.5 0 0 0 5 19.5z"/><path d="M5 19.5A1.5 1.5 0 0 0 6.5 21H19v-3"/><path d="M9 7h6M9 10.5h6"/>',
	"players": '<circle cx="9" cy="8" r="3.2"/><path d="M3 20c0-3.6 2.7-6 6-6s6 2.4 6 6"/><circle cx="17" cy="9" r="2.4"/><path d="M16 14.2c2.8.2 5 2.3 5 5.8"/>',
	"saves": '<path d="M5 4h11.5L19 6.5V20H5z"/><path d="M8 4v5h7V4"/><rect x="8" y="13" width="8" height="7"/>',
	"cheevos": '<path d="M7 4h10v5a5 5 0 0 1-10 0z"/><path d="M7 6H4v1.5A3.5 3.5 0 0 0 7.5 11M17 6h3v1.5a3.5 3.5 0 0 1-3.5 3.5"/><path d="M12 14v3M8.5 20.5h7M10 17h4v3.5h-4z"/>',
}
const CATALOGUES := { "no-intro": "No-Intro", "redump": "Redump", "tosec": "TOSEC" }
const ESRB_AS_PEGI := { "EC": 3, "E": 3, "E10": 7, "E10+": 7, "T": 12, "M": 16, "AO": 18 }

const Games := preload("res://themes/cyber/games.gd")
const TV := preload("res://themes/cyber/tv.gd")

## Icons drawn once each, by name and colour.
static var _icons := {}

var cyber
var games: Array = []
var index := -1

var _shown := 0
var _shown_id := -1
var _browsing := false
var _last_press := 0.0
var _still := false
var _video_on := false

var _backdrop: Control
var _dim_all: ColorRect
var _label: Control
var _case_bay: Control
var _box: Box3D
var _cart: TextureRect
var _cart_home := 0.0
var _dots: HBoxContainer
var _poses: Array = []
var _pose := 0
var _footage_bay: Control
var _tv: Control
var _story_bay: Control
var _story_text: Label
var _story_scroll: Tween
var _dossier: Control
var _shelf: Control
var _track: Control
var _rows: Array[Control] = []
var _nav_tv: Control
var _scroll := 0.0
var _scroll_tween: Tween

var _drop: Timer
var _turns: Timer
var _shots: Timer
var _shot_pictures: Array[Texture2D] = []
var _shot_at := 0


func _init(theme) -> void:
	cyber = theme
	size = Vector2(1920, 1080)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop = Control.new()
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.size = size
	add_child(_backdrop)

	_label = Control.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)

	_case_bay = _bay("Case", CASE)
	add_child(_case_bay)
	var display := Rect2(0, TAG, CASE.size.x, CASE.size.y - TAG - 60)
	_cart = cyber._picture(null, Rect2(display.position + Vector2(40, 60), display.size - Vector2(80, 120)))
	_cart.modulate.a = 0.0
	_cart_home = _cart.position.y
	_case_bay.add_child(_cart)
	_box = Box3D.new(BOX_VIEW, BOX_HEIGHT, PERSPECTIVE)
	_box.position = display.position + (display.size - Vector2(BOX_VIEW)) / 2
	_case_bay.add_child(_box)
	_dots = HBoxContainer.new()
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.add_theme_constant_override("separation", 34)
	_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots.position = Vector2(0, CASE.size.y - 52)
	_dots.size = Vector2(CASE.size.x, 30)
	_case_bay.add_child(_dots)

	_footage_bay = _bay("Footage", FOOTAGE)
	add_child(_footage_bay)
	_story_bay = _bay("Story", STORY)
	add_child(_story_bay)
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.position = Vector2(0, TAG)
	clip.size = Vector2(STORY.size.x, STORY.size.y - TAG)
	clip.name = "Clip"
	_story_bay.add_child(clip)
	_story_text = cyber._label(cyber._sans, 17, Color(cyber.FG, 0.88))
	_story_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story_text.custom_minimum_size = Vector2(STORY.size.x, 0)
	_story_text.size = Vector2(STORY.size.x, 0)
	_story_text.add_theme_constant_override("line_spacing", 6)
	clip.add_child(_story_text)

	_dossier = Control.new()
	_dossier.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dossier.position = DOSSIER.position
	_dossier.size = DOSSIER.size

	# Over the rest while the shelf is up (the dossier stays above it).
	_dim_all = ColorRect.new()
	_dim_all.color = DIM
	_dim_all.size = size
	_dim_all.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim_all.modulate.a = 0.0
	add_child(_dim_all)
	add_child(_dossier)
	_make_shelf()

	_drop = _timer(DROP, true, _end_browsing)
	_turns = _timer(TURN_EVERY, false, func() -> void: turn(1, true))
	_shots = _timer(SHOT_EVERY, false, _next_shot)


func _timer(seconds: float, once: bool, run: Callable) -> Timer:
	var timer := Timer.new()
	timer.wait_time = seconds
	timer.one_shot = once
	timer.timeout.connect(run)
	add_child(timer)
	return timer


## Left open where the video plays (the TV's screen), while it does.
func _holed() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = """
shader_type canvas_item;
// x, y, w, h in screen pixels; drawn by controls at the screen's top left, their own pixels are
// the screen's.
uniform vec4 hole = vec4(0.0);
varying vec2 at;
void vertex() {
	at = VERTEX;
}
void fragment() {
	vec2 p = at - hole.xy;
	if (hole.z > 0.0 && p.x >= 0.0 && p.y >= 0.0 && p.x <= hole.z && p.y <= hole.w) discard;
	COLOR = texture(TEXTURE, UV) * COLOR;
}
"""
	return material


## A bay: its tag (`▸ CASE`) over its content, at `rect`.
func _bay(name: String, rect: Rect2) -> Control:
	var bay := Control.new()
	bay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bay.position = rect.position
	bay.size = rect.size
	var tag: Label = cyber._label(cyber._mono_wide, 13, NEON)
	tag.text = "▸  " + name.to_upper()
	tag.name = "Tag"
	tag.position = Vector2(24, 4)
	bay.add_child(tag)
	return bay


# --- What the theme is told -------------------------------------------------------------------

func show_games(list: Array) -> void:
	games = list
	index = -1
	_shown_id = -1
	for row in _rows:
		row.set_meta("game", -1)


func select(at: int) -> void:
	var first := index < 0
	index = at
	pressed()
	if at < 0 or at >= games.size():
		return
	var to := _scroll_for(at)
	if _scroll_tween:
		_scroll_tween.kill()
	if first or not is_inside_tree():
		_lay_rows(to)
	else:
		_scroll_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_scroll_tween.tween_method(_lay_rows, _scroll, to, 0.18)
	_lay_rows(_scroll)
	_fill_label(games[at])
	_fill_dossier(games[at])
	# A list opening shows its game at once; a move brings the shelf up.
	if first or not is_inside_tree():
		_show_game(games[at])
		return
	_start_browsing()
	_drop.start()


func pressed() -> void:
	_last_press = Time.get_ticks_msec() / 1000.0
	if _still:
		_still = false
		_moving(true)


func rest(on: bool) -> void:
	_still = on
	_moving(not on)


## Left and right turn the box, not the list.
func turns() -> bool:
	return not _browsing and _shown_id >= 0


func turn(direction: int, by_itself := false) -> bool:
	if _poses.is_empty() or _browsing:
		return false
	if not by_itself:
		pressed()
		_turns.start(TURN_EVERY)
	elif _still:
		return true
	_pose = posmod(_pose + direction, _poses.size())
	_show_pose(true)
	return true


func video_area() -> Rect2:
	if _browsing or _tv == null:
		return Rect2()
	return _tv.screen_rect()


func video_shown(on: bool) -> void:
	_video_on = on
	if _tv:
		_tv.see_through(on)
	var hole := Vector4.ZERO
	if on and _tv:
		var area: Rect2 = _tv.screen_rect()
		hole = Vector4(area.position.x, area.position.y, area.size.x, area.size.y)
	for layer in _backdrop.get_children():
		if layer.material is ShaderMaterial:
			(layer.material as ShaderMaterial).set_shader_parameter("hole", hole)
	if on:
		_shots.stop()


func message(text: String) -> void:
	_clear()
	var words: Label = cyber._label(cyber._sans_bold, 40, cyber.FG)
	words.text = text
	words.position = Vector2(LABEL.position.x + 30, LABEL.position.y + 40)
	_label.add_child(words)


func _process(_delta: float) -> void:
	if not _still and visible and Time.get_ticks_msec() / 1000.0 - _last_press > STILL_AFTER:
		_still = true
		_moving(false)


## The box's turns, the shots and the story go on (`on`) or stop where they are.
func _moving(on: bool) -> void:
	if _story_scroll:
		if on and not _browsing:
			_story_scroll.play()
		else:
			_story_scroll.pause()
	if on and not _browsing and _shown_id >= 0:
		_turns.start(TURN_EVERY)
		if _shot_pictures.size() > 1 and not _video_on:
			_shots.start()
	elif not on:
		_turns.stop()
		_shots.stop()


# --- Browsing: the shelf --------------------------------------------------------------------------

func _make_shelf() -> void:
	_shelf = Control.new()
	_shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shelf.position = SHELF.position
	_shelf.size = SHELF.size
	_shelf.clip_contents = true
	_shelf.visible = false
	add_child(_shelf)
	# A darker band behind the spines, beyond it the screen dimmed.
	var middle := SHELF.size.x / 2
	var band := ColorRect.new()
	band.color = Color(0.012, 0.02, 0.043, 0.45)
	band.position = Vector2(middle - SPINE_LEN / 2 - 20, 0)
	band.size = Vector2(SPINE_LEN + 40, SHELF.size.y)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shelf.add_child(band)
	_track = Control.new()
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shelf.add_child(_track)
	for r in POOL:
		var row := _spine_row()
		_track.add_child(row)
		_rows.append(row)
	# Fading at the top and the bottom.
	for top in [true, false]:
		var fade: TextureRect = cyber._gradient_rect(Rect2(middle - SPINE_LEN / 2 - 20, 0 if top else SHELF.size.y * 0.7, SPINE_LEN + 40, SHELF.size.y * 0.3),
			[Color(0.012, 0.02, 0.043, 0.8 if top else 0.0), Color(0.012, 0.02, 0.043, 0.0 if top else 0.8)], false)
		_shelf.add_child(fade)
	# The selected game's TV, in the case's place.
	_nav_tv = TV.new(cyber)
	_nav_tv.visible = false
	add_child(_nav_tv)


func _spine_row() -> Control:
	var row := Panel.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size = Vector2(SPINE_LEN, SPINE_H)
	row.pivot_offset = row.size / 2
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#0d1626")
	plate.set_corner_radius_all(3)
	row.add_theme_stylebox_override("panel", plate)
	var band := ColorRect.new()
	band.name = "Band"
	band.size = Vector2(12, SPINE_H)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(band)
	var title: Label = cyber._label(cyber._mono_wide, 24, cyber.FG)
	title.name = "Title"
	title.position = Vector2(30, 0)
	title.size = Vector2(SPINE_LEN - 50, SPINE_H)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.clip_text = true
	row.add_child(title)
	var mark: TextureRect = cyber._picture(null, Rect2(30, 6, SPINE_LEN - 60, SPINE_H - 12))
	mark.name = "Mark"
	row.add_child(mark)
	# The spine's picture: standing pictures are turned to lie along the row.
	var picture := TextureRect.new()
	picture.name = "Picture"
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(picture)
	var lit := Panel.new()
	lit.name = "Lit"
	lit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lit.size = row.size + Vector2(12, 12)
	lit.position = Vector2(-6, -6)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = NEON
	ring.set_border_width_all(2)
	ring.set_corner_radius_all(6)
	ring.shadow_color = Color(NEON, 0.45)
	ring.shadow_size = 14
	lit.add_theme_stylebox_override("panel", ring)
	row.add_child(lit)
	row.set_meta("game", -1)
	return row


func _scroll_for(at: int) -> float:
	return at * PITCH - (SHELF.size.y - SPINE_H) / 2


func _lay_rows(scroll: float) -> void:
	_scroll = scroll
	var first := int(floor(scroll / PITCH))
	for k in POOL:
		var row := _rows[k]
		var at := first + k
		if at < 0 or at >= games.size():
			row.visible = false
			continue
		row.visible = true
		row.position = Vector2((SHELF.size.x - SPINE_LEN) / 2, at * PITCH - scroll + (SPINE_H - row.size.y) / 2)
		if int(row.get_meta("game")) != at:
			_fill_spine(row, at)
		var on := at == index
		(row.get_node("Lit") as CanvasItem).visible = on
		row.scale = Vector2.ONE * (1.08 if on else 1.0)
		row.modulate = Color.WHITE if on else Color(0.82, 0.86, 0.92)


func _fill_spine(row: Control, at: int) -> void:
	row.set_meta("game", at)
	var game: Dictionary = games[at]
	var id := int(game.get("id", -1))
	var name: String = cyber.item_name(game)
	(row.get_node("Band") as ColorRect).color = Color.from_hsv(_hue(name), 0.75, 0.85)
	var title := row.get_node("Title") as Label
	title.text = name.to_upper()
	title.visible = true
	var mark := row.get_node("Mark") as TextureRect
	mark.texture = null
	var picture := row.get_node("Picture") as TextureRect
	picture.texture = null
	_thick(row, SPINE_H)
	var still_here := func(got: int) -> bool: return int(row.get_meta("game")) == at and at < games.size() and int(games[at].get("id", -1)) == got
	if Core.art(id, "boxside", 640) != "":
		cyber.request_art(id, "boxside", 640, func(got: int, texture: Texture2D) -> void:
			if not still_here.call(got):
				return
			picture.texture = texture
			title.visible = false
			# As thick as its own shape at the shelf's length: a little give (an eighth) to fill the
			# row as the others, none for a much slimmer one (a jewel case's among longboxes).
			var shape := float(maxi(texture.get_width(), texture.get_height())) / maxf(1.0, minf(texture.get_width(), texture.get_height()))
			var exact := SPINE_LEN / shape
			var t := minf(SPINE_H, exact * 1.12) if exact * 1.125 >= SPINE_H else exact
			_thick(row, t)
			if texture.get_width() > texture.get_height():
				# Already lying (a spine along its box's top).
				picture.rotation_degrees = 0
				picture.position = Vector2.ZERO
				picture.size = Vector2(SPINE_LEN, t)
			else:
				# Standing: turned a quarter to lie, its words read left to right.
				picture.size = Vector2(t, SPINE_LEN)
				picture.rotation_degrees = -90
				picture.position = Vector2(0, t))
	elif Core.art(id, "marquee", 320) != "":
		cyber.request_art(id, "marquee", 320, func(got: int, texture: Texture2D) -> void:
			if still_here.call(got):
				mark.texture = texture
				title.visible = false)


## A shelf row `t` thick (its ring and its plate with it), kept in the middle of its place.
func _thick(row: Control, t: float) -> void:
	row.size.y = t
	row.pivot_offset = row.size / 2
	(row.get_node("Lit") as Control).size = row.size + Vector2(12, 12)
	(row.get_node("Band") as Control).size.y = t


static func _hue(name: String) -> float:
	return float(hash(name) % 360) / 360.0


func _start_browsing() -> void:
	if _browsing:
		_nav_shot()
		return
	_browsing = true
	_turns.stop()
	_shots.stop()
	if _story_scroll:
		_story_scroll.pause()
	_shelf.visible = true
	_shelf.modulate.a = 1.0
	_case_bay.visible = false
	var fade := create_tween().set_parallel()
	fade.tween_property(_dim_all, "modulate:a", 1.0, 0.12)
	for bay: Control in [_footage_bay, _story_bay]:
		fade.tween_property(bay, "modulate:a", 0.0, 0.12)
	_nav_tv.visible = true
	_nav_shot()


## The TV beside the shelf: the selected game's screenshot, in a set of its console's day.
func _nav_shot() -> void:
	var game: Dictionary = games[index]
	_nav_tv.set_era(_era(game), Rect2(CASE.position + Vector2(10, 160), Vector2(CASE.size.x - 20, 460)))
	_nav_tv.show_picture(null)
	var id := int(game.get("id", -1))
	var at := index
	for kind in ["image", "map"]:
		if Core.art(id, kind, 400) != "":
			cyber.request_art(id, kind, 400, func(_got: int, texture: Texture2D) -> void:
				if at == index and _browsing:
					_nav_tv.show_picture(texture))
			break


func _end_browsing() -> void:
	if not _browsing or index < 0 or index >= games.size():
		return
	_browsing = false
	_nav_tv.visible = false
	var fade := create_tween().set_parallel()
	fade.tween_property(_dim_all, "modulate:a", 0.0, 0.2)
	fade.tween_property(_shelf, "modulate:a", 0.0, 0.2)
	fade.chain().tween_callback(func() -> void: _shelf.visible = _browsing)
	_show_game(games[index])


# --- The game -------------------------------------------------------------------------------------

func _clear() -> void:
	_shown += 1
	_shown_id = -1
	for timer: Timer in [_turns, _shots]:
		timer.stop()
	for old in _label.get_children():
		old.queue_free()
	_poses.clear()


func _show_game(game: Dictionary) -> void:
	_shown += 1
	var shown := _shown
	_shown_id = int(game.get("id", -1))
	_video_on = false
	video_shown(false)
	var id := _shown_id
	_backdrop_for(id, shown)
	_case_for(game, shown)
	_footage_for(game, shown)
	_story_for(game)
	# The bays come in from faint.
	for bay: Control in [_case_bay, _footage_bay, _story_bay]:
		bay.modulate.a = 0.45
		create_tween().tween_property(bay, "modulate:a", 1.0, 0.36)
	_case_bay.visible = true
	_story_bay.visible = _story_text.text != ""
	_later(FIRST_TURN, shown, func() -> void:
		if not _still:
			_turns.start(TURN_EVERY)
			turn(1, true))


func _later(seconds: float, shown: int, run: Callable) -> void:
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if shown == _shown and not _browsing:
			run.call())


func _art(id: int, kind: String, width: int, shown: int, show: Callable) -> void:
	cyber.request_art(id, kind, width, func(_got: int, texture: Texture2D) -> void:
		if shown == _shown:
			show.call(texture))


## The fan art over the whole screen, dimmed, faded in over the last.
func _backdrop_for(id: int, shown: int) -> void:
	var kind := "fanart" if Core.art(id, "fanart", 960) != "" else ""
	if kind == "":
		_layer(null)
		return
	_art(id, "fanart", 960, shown, _layer)


func _layer(texture: Texture2D) -> void:
	for layer in _backdrop.get_children():
		var out := create_tween()
		out.tween_property(layer, "modulate:a", 0.0, 0.65)
		out.tween_callback(layer.queue_free)
	if texture == null:
		return
	var layer: TextureRect = cyber._picture(texture, Rect2(Vector2.ZERO, size))
	layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	layer.material = _holed()
	# Dark over it, as the web's 64% shade, drawn in the picture itself.
	layer.modulate = Color(0.36, 0.36, 0.38, 0.0)
	_backdrop.add_child(layer)
	create_tween().tween_property(layer, "modulate:a", 1.0, 0.65)


## The grading label on top: the system's mark, the game, its grade.
func _fill_label(game: Dictionary) -> void:
	for old in _label.get_children():
		old.queue_free()
	var slab := Panel.new()
	slab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slab.position = LABEL.position
	slab.size = LABEL.size
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = Color(NEON, 0.25)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	slab.add_theme_stylebox_override("panel", style)
	_label.add_child(slab)
	var system := str(game.get("system", ""))
	var info: Dictionary = cyber.systems.get(system, {})
	var logo_file: String = cyber.DIR + "systems/%s/logo-small.webp" % system
	var mark := Rect2(22, 22, 124, 80)
	if ResourceLoader.exists(logo_file) or FileAccess.file_exists(logo_file):
		var image := Image.load_from_file(logo_file)
		if image:
			slab.add_child(cyber._picture(ImageTexture.create_from_image(image), mark))
	elif cyber.system_logo_file(system) != "":
		var image := Image.new()
		if image.load_svg_from_string(FileAccess.get_file_as_string(cyber.system_logo_file(system)), 1.0) == OK:
			slab.add_child(cyber._picture(ImageTexture.create_from_image(image), mark))
	else:
		var word: Label = cyber._label(cyber._mono_wide, 18, cyber.FG)
		word.text = system.to_upper()
		word.position = mark.position + Vector2(0, 26)
		slab.add_child(word)
	var name: Label = cyber._label(_spaced(cyber._sans_bold, 2), 24, Color("#c9d4de"))
	name.text = str(cyber.item_name(game)).to_upper()
	name.position = Vector2(166, 12)
	name.size = Vector2(1300, 40)
	name.clip_text = true
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	slab.add_child(name)
	var publisher: Label = cyber._label(cyber._sans, 17, cyber.SOFT)
	publisher.text = _text(game, "publisher")
	publisher.position = Vector2(166, 52)
	slab.add_child(publisher)
	var details: Array[String] = []
	if game.get("iconic", false):
		details.append("Iconic")
	var released := _text(game, "releaseDate")
	if released.length() >= 4:
		details.append(released.substr(0, 4))
	details.append(str(info.get("fullname", system)))
	var regions := Games._names(_text(game, "region"), Games.REGIONS)
	if regions != "":
		details.append(regions)
	var line: Label = cyber._label(cyber._sans, 15, cyber.SOFT)
	line.text = " · ".join(details)
	line.position = Vector2(166, 76)
	slab.add_child(line)
	var serial: Label = cyber._label(cyber._mono, 13, cyber.MUTED)
	serial.text = "%s-%06d" % [system.to_upper(), int(game.get("id", 0))]
	serial.position = Vector2(166, 98)
	slab.add_child(serial)
	if game.get("favorite", false):
		var star: Label = cyber._label(cyber._sans, 34, GOLD)
		star.text = "★"
		star.position = Vector2(name.position.x + minf(1300, _spaced(cyber._sans_bold, 2).get_string_size(name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x) + 18, 8)
		slab.add_child(star)
	slab.add_child(_seal(game))


func _spaced(font: Font, spacing: int) -> Font:
	var variation := FontVariation.new()
	variation.base_font = font
	variation.spacing_glyph = spacing
	return variation


## The grade's seal at the right end: its score out of 5, its stars, its word.
func _seal(game: Dictionary) -> Control:
	var seal := VBoxContainer.new()
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal.alignment = BoxContainer.ALIGNMENT_CENTER
	seal.add_theme_constant_override("separation", 2)
	seal.position = Vector2(LABEL.size.x - 260, 10)
	seal.size = Vector2(240, LABEL.size.y - 20)
	var rating = game.get("rating")
	var graded := rating is float or rating is int
	var score: Label = cyber._label(cyber._mono, 44 if graded else 30, NEON if graded else cyber.MUTED)
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score.text = ("%.1f/5" % (roundf(float(rating) * 50.0) / 10.0)) if graded else "—"
	seal.add_child(score)
	var word: Label = cyber._label(cyber._mono_wide, 14, cyber.SOFT if graded else cyber.MUTED)
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var value := float(rating) * 10.0 if graded else 0.0
	var grade := "Gem mint" if value >= 9.8 else ("Mint" if value >= 9 else ("Near mint" if value >= 8 else ("Excellent" if value >= 7 else ("Very good" if value >= 6 else ("Good" if value >= 5 else "Fair")))))
	word.text = ("★".repeat(roundi(float(rating) * 5.0)) + "  " + grade.to_upper()) if graded else "UNGRADED"
	seal.add_child(word)
	return seal


## The case: the box in 3D, and its cartridge's turn after its back.
func _case_for(game: Dictionary, shown: int) -> void:
	var id := int(game.get("id", -1))
	var system := str(game.get("system", ""))
	var shape: Array = Games._cases.get(system, Games._cases.get("*", [0.71, 0.074]))
	_box.shape(float(shape[0]), float(shape[1]))
	_fit_box(float(shape[0]))
	var tweens := get_tree().get_processed_tweens() if is_inside_tree() else []
	for tween: Tween in tweens:
		if tween.is_valid() and tween.get_meta("case", false):
			tween.kill()
	_box.position.x = (CASE.size.x - BOX_VIEW.x) / 2.0
	_box.modulate.a = 1.0
	_cart.texture = null
	_cart.modulate.a = 0.0
	_poses = POSES.duplicate()
	var front := "thumbnail" if Core.art(id, "thumbnail", 640) != "" else ("boxart" if Core.art(id, "boxart", 640) != "" else "")
	if front == "":
		_box.dress("front", Games._made_up.get("front"))
	else:
		_art(id, front, 640, shown, func(t: Texture2D) -> void:
			var wide := clampf(t.get_width() / float(t.get_height()), 0.55, 1.4)
			_box.reshape(wide)
			_fit_box(wide)
			_box.dress("front", t))
	if Core.art(id, "boxback", 640) != "":
		_art(id, "boxback", 640, shown, func(t: Texture2D) -> void: _box.dress("back", t))
	else:
		_box.dress("back", Games._made_up.get("back"))
	if Core.art(id, "boxside", 640) != "":
		_art(id, "boxside", 640, shown, func(t: Texture2D) -> void:
			_box.dress("spine", t)
			# As deep as its spine picture says.
			var w := float(mini(t.get_width(), t.get_height()))
			var h := float(maxi(t.get_width(), t.get_height()))
			_box.reshape(_box_wide(), clampf(w / h * (_box_wide() if _box.lying else 1.0), 0.035, 0.3)))
	if Core.art(id, "cartridge", 400) != "":
		_poses.append(["cartridge", "Board" if system in Games.ARCADE else "Cartridge", -1.0])
		_art(id, "cartridge", 400, shown, func(t: Texture2D) -> void: _cart.texture = t)
	_pose = 0
	_show_pose(false)


func _box_wide() -> float:
	return _box.wide()


## The box as big as the case's room lets it, by its width and by its height, never past its most.
func _fit_box(wide: float) -> void:
	var room := Vector2(BOX_VIEW.x * 0.78, BOX_VIEW.y * 0.8)
	_box.fit(minf(BOX_MAX, minf(room.y, room.x / maxf(wide, 0.3))))


func _show_pose(animate: bool) -> void:
	for dot in _dots.get_children():
		dot.queue_free()
	for i in _poses.size():
		var on := i == _pose
		var dot: Label = cyber._label(cyber._mono_wide, 18, NEON if on else cyber.MUTED)
		dot.text = ("◆  " if on else "") + str(_poses[i][1]).to_upper()
		_dots.add_child(dot)
	var pose: Array = _poses[_pose]
	var seconds := TURN_TIME if animate else 0.0
	var home := (CASE.size.x - BOX_VIEW.x) / 2.0
	if pose[0] == "cartridge":
		# The box swipes off to the left, the cartridge rises from below.
		var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tween.set_meta("case", true)
		tween.tween_property(_box, "position:x", home - 520.0, seconds)
		tween.tween_property(_box, "modulate:a", 0.0, seconds * 0.8)
		tween.tween_property(_cart, "modulate:a", 1.0, seconds * 0.6)
		tween.tween_property(_cart, "position:y", _cart_home, seconds).from(_cart_home + 260.0)
		return
	if _box.modulate.a < 1.0 or _cart.modulate.a > 0.0:
		# The cartridge sinks back down, the box comes in from the left, turned already.
		var back := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		back.set_meta("case", true)
		back.tween_property(_cart, "position:y", _cart_home + 260.0, seconds)
		back.tween_property(_cart, "modulate:a", 0.0, seconds * 0.6)
		back.tween_property(_box, "position:x", home, seconds).from(home - 520.0)
		back.tween_property(_box, "modulate:a", 1.0, seconds)
		seconds = 0.0
	var angle := float(pose[2])
	if pose[0] == "spine":
		var zoom := clampf(BOX_VIEW.y * 0.85 / _box.height_px, 1.0, SPINE_ZOOM)
		if _box.lying:
			_box.turn_to(0.0, 90.0, seconds, 1.0)
		else:
			_box.turn_to(angle, 0.0, seconds, zoom)
	else:
		# Round the same way: from its back to its front, on round to 360.
		var y := angle
		if angle == 0.0 and _box.turned() > 90.0:
			y = 360.0
		_box.turn_to(y, 0.0, seconds)
		if y == 360.0:
			get_tree().create_timer(seconds + 0.05).timeout.connect(func() -> void:
				if _poses.size() > _pose and _poses[_pose][0] == "front":
					_box.turn_to(0.0, 0.0, 0.0))


## The footage: its screenshots in a TV of its console's day; its video there after a moment.
func _footage_for(game: Dictionary, shown: int) -> void:
	if _tv == null:
		_tv = TV.new(cyber)
		_footage_bay.add_child(_tv)
	# Without a story, the footage has its room too.
	var room := Rect2(0, TAG, FOOTAGE.size.x, FOOTAGE.size.y - TAG)
	if _text(game, "description").strip_edges() == "":
		room.size.y = BOTTOM - TOP - TAG
	_tv.set_era(_era(game), room)
	_tv.see_through(false)
	_tv.show_picture(null)
	_shot_pictures.clear()
	_shot_at = 0
	var id := int(game.get("id", -1))
	for kind in ["image", "map"]:
		if Core.art(id, kind, 640) == "":
			continue
		_art(id, kind, 640, shown, func(t: Texture2D) -> void:
			_shot_pictures.append(t)
			if _shot_pictures.size() == 1:
				_tv.show_picture(t)
			elif not _video_on and not _still:
				_shots.start())


func _next_shot() -> void:
	if _shot_pictures.size() < 2 or _video_on:
		return
	_shot_at = (_shot_at + 1) % _shot_pictures.size()
	_tv.show_picture(_shot_pictures[_shot_at])


## The TV a console's games are seen on: wood-grain to '83, beige to '92, black to '99, flat
## after; other systems their picture in a plain frame.
func _era(game: Dictionary) -> String:
	var info: Dictionary = cyber.systems.get(str(game.get("system", "")), {})
	var year := int(info.get("year", 0)) if info.get("year") != null else 0
	if info.get("hardware", "") != "console" or year <= 0:
		return "plain"
	if year < 1984:
		return "wood"
	if year < 1993:
		return "beige"
	if year < 2000:
		return "black"
	return "flat"


## The story, all of it, scrolling slowly to its end and back to its start, over and over.
func _story_for(game: Dictionary) -> void:
	if _story_scroll:
		_story_scroll.kill()
		_story_scroll = null
	var text := _text(game, "description").strip_edges()
	_story_text.text = text
	_story_text.position.y = 0
	_story_text.modulate.a = 1.0
	(_story_bay.get_node("Tag") as Label).text = "▸  " + ("HISTORY" if str(game.get("system", "")) in Games.ARCADE else "STORY")
	_story_bay.visible = text != ""
	if text == "":
		return
	var shown := _shown
	# Measured once laid out.
	await get_tree().process_frame
	if shown != _shown:
		return
	var over := _story_text.get_minimum_size().y - (STORY.size.y - TAG)
	if over <= 4.0:
		return
	_story_scroll = create_tween().set_loops()
	_story_scroll.tween_interval(STORY_REST)
	_story_scroll.tween_property(_story_text, "position:y", -over, over / STORY_SPEED)
	_story_scroll.tween_interval(STORY_REST)
	_story_scroll.tween_property(_story_text, "modulate:a", 0.0, 0.3)
	_story_scroll.tween_property(_story_text, "position:y", 0.0, 0.0)
	_story_scroll.tween_property(_story_text, "modulate:a", 1.0, 0.3)
	if _still or _browsing:
		_story_scroll.pause()


# --- The dossier ----------------------------------------------------------------------------------

func _fill_dossier(game: Dictionary) -> void:
	for old in _dossier.get_children():
		old.queue_free()
	var id := int(game.get("id", -1))
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size = DOSSIER.size
	column.add_theme_constant_override("separation", 18)
	_dossier.add_child(column)
	# Its logo is its name here, where it has one.
	var head := Control.new()
	head.custom_minimum_size = Vector2(DOSSIER.size.x, 115)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(head)
	var name: Label = cyber._label(cyber._sans_bold, 30, cyber.FG)
	name.text = cyber.item_name(game)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.max_lines_visible = 2
	name.size = Vector2(DOSSIER.size.x, 115)
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(name)
	var logo_kind := "wheel" if Core.art(id, "wheel", 560) != "" else ("marquee" if Core.art(id, "marquee", 560) != "" else "")
	if logo_kind != "":
		var logo: TextureRect = cyber._picture(null, Rect2(0, 6, DOSSIER.size.x, 103))
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		head.add_child(logo)
		var at := index
		cyber.request_art(id, logo_kind, 560, func(_got: int, t: Texture2D) -> void:
			if at == index and is_instance_valid(logo):
				logo.texture = t
				name.visible = false)
	column.add_child(_marks(game))

	var tags := _rom_tags(_text(game, "path"))
	column.add_child(_section("Game", [
		["Genre", _text(game, "genre")],
		["Region", Games._names(_text(game, "region"), Games.REGIONS)],
		["Developer", _text(game, "developer")],
		["Publisher", _text(game, "publisher")],
		["Released", _released(_text(game, "releaseDate"))],
	]))
	column.add_child(_section("Dump", [
		["Type", tags.get("type", "Release")],
		["Version", tags.get("version", "")],
		["Languages", Games._names(_text(game, "lang"), Games.LANGUAGES)],
		["Integrity", _integrity(game.get("dump"))],
	]))
	var count := int(game.get("playCount", 0)) if game.get("playCount") != null else 0
	var seconds := int(game.get("gameTime", 0)) if game.get("gameTime") != null else 0
	var record := [["Played", "%d×" % count if count > 0 else "Never yet"]]
	if seconds > 0:
		var minutes := maxi(1, seconds / 60)
		record.append(["Time", "%d min" % minutes if minutes < 60 else "%d h %d min" % [minutes / 60, minutes % 60]])
	var last := _text(game, "lastPlayed")
	if last != "":
		var ago := Games._played({ "playCount": 1, "lastPlayed": last }).get_slice("last ", 1)
		record.append(["Last", ago.left(1).to_upper() + ago.substr(1)])
	column.add_child(_section("Play record", record))


## What it offers and what it is, as tiles, always all five (faded where it has none).
func _marks(game: Dictionary) -> HBoxContainer:
	var id := int(game.get("id", -1))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	var players := _text(game, "players")
	row.add_child(_tile("players", ("%s players" % players if players != "1" else "1 player") if players != "" else "Players ?", players != ""))
	var manual := Core.art(id, "manual", 0) != ""
	row.add_child(_tile("manual", "Manual" if manual else "No manual", manual))
	var saves = Core.saves(id)
	var total := 0
	if saves is Dictionary:
		total = int(saves.get("states", 0)) + (1 if saves.get("battery", false) else 0)
	row.add_child(_tile("saves", ("1 save" if total == 1 else "%d saves" % total) if total > 0 else "No saves", total > 0))
	var progress = Core.ra_progress(id) if game.get("raGameId") != null else null
	if progress is Dictionary and int(progress.get("achievements", 0)) > 0:
		row.add_child(_tile("cheevos", "%d / %d" % [int(progress.get("earned", 0)), int(progress.achievements)], true))
	else:
		row.add_child(_tile("cheevos", "– / –", false))
	var pegi := _pegi(_text(game, "ageRating"))
	if pegi > 0:
		row.add_child(_pegi_badge(pegi))
	else:
		row.add_child(_tile("rating", "No rating", false))
	return row


## The age rating as its badge: the age large in white on its colour (green to 7, orange to 16,
## red for 18), PEGI on a black band under it, a white edge round it; as big as the tiles beside it.
func _pegi_badge(age: int) -> Control:
	var colour := Color("#3f9b3a") if age <= 7 else (Color("#e88a10") if age <= 16 else Color("#d12c2c"))
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.custom_minimum_size = Vector2((DOSSIER.size.x - 32) / 5, 70)
	var edge := StyleBoxFlat.new()
	edge.bg_color = Color.WHITE
	edge.set_corner_radius_all(6)
	edge.set_content_margin_all(2)
	badge.add_theme_stylebox_override("panel", edge)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 0)
	badge.add_child(stack)
	var top := PanelContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var fill := StyleBoxFlat.new()
	fill.bg_color = colour
	fill.corner_radius_top_left = 4
	fill.corner_radius_top_right = 4
	top.add_theme_stylebox_override("panel", fill)
	var number: Label = cyber._label(cyber._sans_bold, 34, Color.WHITE)
	number.text = str(age)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(number)
	stack.add_child(top)
	var band := PanelContainer.new()
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var black := StyleBoxFlat.new()
	black.bg_color = Color("#111111")
	black.corner_radius_bottom_left = 4
	black.corner_radius_bottom_right = 4
	black.content_margin_top = 1
	black.content_margin_bottom = 2
	band.add_theme_stylebox_override("panel", black)
	var word: Label = cyber._label(_spaced(cyber._sans_bold, 2), 11, Color.WHITE)
	word.text = "PEGI"
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	band.add_child(word)
	stack.add_child(band)
	return badge


func _tile(icon: String, words: String, lit: bool, colour := NEON) -> PanelContainer:
	var tile := PanelContainer.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.custom_minimum_size = Vector2((DOSSIER.size.x - 32) / 5, 70)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(colour, 0.08) if lit else Color(1, 1, 1, 0.02)
	style.border_color = Color(colour, 0.9) if lit else Color(1, 1, 1, 0.08)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_top = 8
	style.content_margin_bottom = 6
	tile.add_theme_stylebox_override("panel", style)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 4)
	var shade := colour if lit else Color(1, 1, 1, 0.25)
	var picture := TextureRect.new()
	picture.texture = _icon(icon, shade)
	picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(picture)
	var label: Label = cyber._label(cyber._mono, 11, shade)
	label.text = words.to_upper()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.clip_text = true
	stack.add_child(label)
	tile.add_child(stack)
	return tile


static func _icon(name: String, colour: Color) -> Texture2D:
	var key := "%s/%s" % [name, colour.to_html()]
	if not _icons.has(key):
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="#%s" stroke-opacity="%.2f" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round">%s</svg>' % [colour.to_html(false), colour.a, ICONS.get(name, "")]
		var image := Image.new()
		image.load_svg_from_string(svg, 1.15)
		_icons[key] = ImageTexture.create_from_image(image)
	return _icons[key]


## A part of the dossier: its title over a line, then its rows (those with a value).
func _section(title: String, rows: Array) -> VBoxContainer:
	var part := VBoxContainer.new()
	part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	part.add_theme_constant_override("separation", 5)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 14)
	var name: Label = cyber._label(cyber._mono_wide, 13, NEON)
	name.text = title.to_upper()
	head.add_child(name)
	var rule := ColorRect.new()
	rule.color = Color(NEON, 0.25)
	rule.custom_minimum_size = Vector2(0, 1)
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(rule)
	part.add_child(head)
	for row: Array in rows:
		if str(row[1]) == "":
			continue
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dt: Label = cyber._label(cyber._mono, 12, cyber.MUTED)
		dt.text = str(row[0]).to_upper()
		dt.custom_minimum_size = Vector2(116, 0)
		line.add_child(dt)
		var dd: Label = cyber._label(cyber._sans, 17, cyber.FG)
		dd.text = str(row[1])
		dd.custom_minimum_size = Vector2(DOSSIER.size.x - 122, 0)
		dd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dd.max_lines_visible = 2
		line.add_child(dd)
		part.add_child(line)
	return part


static func _text(game: Dictionary, key: String) -> String:
	var value = game.get(key)
	return value if value is String else ""


static func _released(iso: String) -> String:
	if iso == "":
		return ""
	var years := int(Time.get_datetime_dict_from_system().year) - int(iso.substr(0, 4))
	return "%s · %s" % [Games._date(iso), "this year" if years <= 0 else ("%d year ago" % years if years == 1 else "%d years ago" % years)]


## What kind of copy the file is, from the tags in its name (No-Intro's and GoodTools').
static func _rom_tags(path: String) -> Dictionary:
	var name := path.get_file()
	var out := {}
	var kinds := [["(Proto", "Prototype"], ["(Beta", "Beta"], ["(Demo", "Demo"], ["(Sample", "Sample"],
		["(Hack", "Hack"], ["(Homebrew", "Homebrew"], ["(Unl", "Unlicensed"], ["(Pirate", "Pirate"], ["(Aftermarket", "Aftermarket"]]
	var found: Array[String] = []
	for kind: Array in kinds:
		if name.containsn(kind[0]):
			found.append(kind[1])
	if RegEx.create_from_string("\\[T[+-]?[A-Za-z]").search(name):
		found.append("Fan translation")
	if RegEx.create_from_string("\\[h[0-9 ]").search(name):
		found.append("Hack")
	if not found.is_empty():
		out.type = " · ".join(found)
	var version := RegEx.create_from_string("\\((Rev [0-9A-Z.]+|v[0-9][0-9.]*[a-z]?)\\)").search(name)
	if version:
		out.version = version.get_string(1)
	return out


static func _integrity(dump) -> String:
	var all: Array = dump if dump is Array else ([dump] if dump is Dictionary else [])
	if all.is_empty():
		return ""
	var said: Array[String] = []
	for one: Dictionary in all:
		var catalogue := str(one.get("catalogue", "")) if one.get("catalogue") != null else ""
		var status := str(one.get("status", ""))
		if catalogue == "" or status == "notCatalogued":
			continue
		var verdict: String = { "verified": "Verified", "crcOnly": "CRC matches", "badDump": "Bad dump" }.get(status, status)
		said.append("%s · %s" % [verdict, CATALOGUES.get(catalogue, catalogue)])
	return ", ".join(said) if not said.is_empty() else "Not catalogued"


## The game's PEGI age, or the nearest from another board's (`ESRB:M,PEGI:18`); 0 for none.
static func _pegi(ratings: String) -> int:
	var others := 0
	for one in ratings.split(",", false):
		var parts := one.strip_edges().split(":")
		if parts.size() < 2:
			continue
		var board := parts[0].to_upper()
		var value := parts[1].strip_edges().to_upper().replace("-", "")
		if board == "PEGI" and value.is_valid_int():
			return int(value)
		if others == 0 and board == "ESRB" and ESRB_AS_PEGI.has(value):
			others = ESRB_AS_PEGI[value]
		elif others == 0 and value.is_valid_int():
			var age := int(value)
			for step in [3, 7, 12, 16, 18]:
				if step >= age:
					others = step
					break
			if others == 0:
				others = 18
	return others
