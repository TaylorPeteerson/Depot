class_name MapCamera
extends Camera2D
## Drag to pan, mouse wheel to zoom. Stays inside the map.
## Emits `clicked` for a press-and-release that was not a drag.
##
## Two views: the town (close up) and, once unlocked, the outskirts
## (zoomed out to see the whole area). The wheel moves smoothly between them.

signal clicked(world_pos: Vector2)
signal view_changed(outskirts: bool)

@export var town_map: TownMap
@export var town_min_zoom := 1.25  ## Furthest out you can zoom in the town only.
@export var max_zoom := 4.0
@export var town_zoom := 2.0  ## Zoom used by the Town view button.
@export var drag_threshold := 6.0  ## Pixels the mouse must move before it counts as a drag.

## Below this zoom the map counts as the outskirts view.
const OUTSKIRTS_ZOOM_THRESHOLD := 0.9

var _pressed := false
var _dragging := false
var _press_pos := Vector2.ZERO
var _was_outskirts := false


func _ready() -> void:
	add_to_group("map_camera")
	zoom = Vector2(town_zoom, town_zoom)
	position = town_map.post_office().world_rect().get_center()
	get_viewport().size_changed.connect(_clamp_to_map)
	_clamp_to_map()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if mb.pressed:
				_pressed = true
				_dragging = false
				_press_pos = mb.position
			else:
				if _pressed and not _dragging and mb.button_index == MOUSE_BUTTON_LEFT:
					clicked.emit(get_global_mouse_position())
				_pressed = false
				_dragging = false
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_by(1.25)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_by(1.0 / 1.25)
	elif event is InputEventMouseMotion and _pressed:
		var mm := event as InputEventMouseMotion
		if not _dragging and mm.position.distance_to(_press_pos) > drag_threshold:
			_dragging = true
		if _dragging:
			position -= mm.relative / zoom
			_clamp_to_map()


func is_outskirts_view() -> bool:
	return zoom.x < OUTSKIRTS_ZOOM_THRESHOLD


## Close up on the town, centred on the Post Office.
func show_town() -> void:
	zoom = Vector2(town_zoom, town_zoom)
	position = town_map.post_office().world_rect().get_center()
	_clamp_to_map()


## Zoomed out to see the whole area.
func show_outskirts() -> void:
	var z := min_zoom()
	zoom = Vector2(z, z)
	position = town_map.camera_bounds().get_center()
	_clamp_to_map()


## Call when the area the camera may see changes (e.g. a new town opens up).
func refresh_bounds() -> void:
	_clamp_to_map()


func toggle_view() -> void:
	if is_outskirts_view():
		show_town()
	elif GameState.has_outskirts:
		show_outskirts()


## Zoom that fits everything the camera may see.
func min_zoom() -> float:
	if not GameState.has_outskirts:
		return town_min_zoom
	var view := get_viewport_rect().size
	var bounds := town_map.camera_bounds().size
	return minf(town_min_zoom, minf(view.x / bounds.x, view.y / bounds.y))


func _zoom_by(factor: float) -> void:
	# Zoom toward the mouse so you can dive into a spot on the map.
	var from_center := get_viewport().get_mouse_position() - get_viewport_rect().size / 2.0
	var under_mouse := position + from_center / zoom
	var z := clampf(zoom.x * factor, min_zoom(), max_zoom)
	zoom = Vector2(z, z)
	position = under_mouse - from_center / zoom
	_clamp_to_map()


func _clamp_to_map() -> void:
	var z := maxf(zoom.x, min_zoom())
	zoom = Vector2(z, z)
	var half_view := get_viewport_rect().size / zoom / 2.0
	var bounds := town_map.camera_bounds()
	# Stay inside the bounds. If the view is bigger than them, centre on them.
	for axis in 2:
		var lo := bounds.position[axis] + half_view[axis]
		var hi := bounds.end[axis] - half_view[axis]
		position[axis] = clampf(position[axis], lo, hi) if lo <= hi else bounds.get_center()[axis]
	town_map.set_view_zoom(zoom.x)
	get_tree().call_group("couriers", "queue_redraw")
	var outskirts := is_outskirts_view()
	if outskirts != _was_outskirts:
		_was_outskirts = outskirts
		view_changed.emit(outskirts)
