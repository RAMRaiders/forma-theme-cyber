# A game's box in real 3D, drawn into a view of its own and shown as a picture: front, back and
# spine from its pictures, plain sides, top and bottom. Both games views use it: the stage's box
# turning to its back, the Collector's turned face by face. The view is drawn only while the
# box moves, then kept as it is (nothing drawn while it stands still).
extends TextureRect

## The box's height on screen at rest, and how far it is seen from (CSS's perspective).
var height_px := 624.0
var perspective := 1440.0

var _view: SubViewport
var _camera: Camera3D
var _pivot: Node3D
var _faces := {}
var _size := Vector3(0.71, 1.0, 0.074)
var _drawing := 0
var _turn: Tween
var _zoom := 1.0
## Its spine along the top (a Super Nintendo's): turned to it, the box tips forward.
var lying := false
var has_back := false


func _init(view: Vector2i, height: float, seen_from: float) -> void:
	height_px = height
	perspective = seen_from
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = SubViewport.new()
	_view.size = view
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_view)
	texture = _view.get_texture()
	size = Vector2(view)
	_camera = Camera3D.new()
	_camera.fov = rad_to_deg(2.0 * atan(view.y / 2.0 / perspective))
	_camera.position = Vector3(0, 0, perspective / height_px)
	_view.add_child(_camera)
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
		mesh.material_override = material
		_pivot.add_child(mesh)
		_faces[face] = mesh
	shape(0.71, 0.074)


## The box `wide` times as wide as tall and `deep` times as deep; its pictures taken off.
func shape(wide: float, deep: float) -> void:
	_size = Vector3(wide, 1.0, deep)
	_place()
	for face: String in _faces:
		var material := (_faces[face] as MeshInstance3D).material_override as StandardMaterial3D
		material.albedo_texture = null
		material.albedo_color = Color("#1b2029") if face in ["side", "top", "bottom", "spine"] else Color("#2a3140")
	has_back = false
	lying = false
	draw(0.0)


## The same box, `wide` times as wide as tall now (its front's own shape), its pictures kept.
func reshape(wide: float, deep := -1.0) -> void:
	_size = Vector3(wide, 1.0, deep if deep > 0.0 else _size.z)
	_place()
	draw(0.0)


func _place() -> void:
	var half := _size / 2
	var place := {
		"front": [Vector3(0, 0, half.z), Vector3.ZERO, Vector2(_size.x, 1)],
		"back": [Vector3(0, 0, -half.z), Vector3(0, 180, 0), Vector2(_size.x, 1)],
		"spine": [Vector3(-half.x, 0, 0), Vector3(0, -90, 0), Vector2(_size.z, 1)],
		"side": [Vector3(half.x, 0, 0), Vector3(0, 90, 0), Vector2(_size.z, 1)],
		"top": [Vector3(0, half.y, 0), Vector3(-90, 0, 0), Vector2(_size.x, _size.z)],
		"bottom": [Vector3(0, -half.y, 0), Vector3(90, 0, 0), Vector2(_size.x, _size.z)],
	}
	for face: String in place:
		var mesh: MeshInstance3D = _faces[face]
		mesh.position = place[face][0]
		mesh.rotation_degrees = place[face][1]
		(mesh.mesh as QuadMesh).size = place[face][2]


## A face's picture: `front`, `back` or `spine` (a spine picture wider than tall lies along the
## top, and the box with it).
func dress(face: String, picture: Texture2D) -> void:
	if picture == null:
		return
	if face == "spine" and picture.get_width() > picture.get_height():
		lying = true
		face = "top"
	var material := (_faces[face] as MeshInstance3D).material_override as StandardMaterial3D
	material.albedo_texture = picture
	material.albedo_color = Color.WHITE
	if face == "back":
		has_back = true
	draw(0.0)


## Turned to `y` degrees round (0: its front square on) and tipped `x` forward, over `seconds`;
## zoomed `zoom` times (a spine shown bigger, to read).
func turn_to(y: float, x: float, seconds: float, zoom := 1.0) -> void:
	if _turn:
		_turn.kill()
	_zoom = zoom
	var distance := perspective / height_px / zoom
	if seconds <= 0.0:
		_pivot.rotation_degrees = Vector3(x, y, 0)
		_camera.position.z = distance
		draw(0.0)
		return
	_turn = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_turn.tween_property(_pivot, "rotation_degrees", Vector3(x, y, 0), seconds)
	_turn.tween_property(_camera, "position:z", distance, seconds)
	draw(seconds)


## How wide it is, for its height.
func wide() -> float:
	return _size.x


## Shown `px` tall at rest (as big as its room lets it).
func fit(px: float) -> void:
	height_px = px
	if _turn:
		_turn.kill()
	_camera.position.z = perspective / height_px / _zoom
	draw(0.0)


## Where it is turned to now, in degrees round.
func turned() -> float:
	return _pivot.rotation_degrees.y


## The view drawn for `seconds` (while it moves), then once more and left as it is.
func draw(seconds: float) -> void:
	_drawing += 1
	var turn := _drawing
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if seconds > 0.0 else SubViewport.UPDATE_ONCE
	if seconds > 0.0 and is_inside_tree():
		get_tree().create_timer(seconds + 0.1).timeout.connect(func() -> void:
			if turn == _drawing:
				_view.render_target_update_mode = SubViewport.UPDATE_ONCE)
