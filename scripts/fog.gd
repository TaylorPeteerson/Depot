class_name MapFog
extends Node2D
## Fog over land nobody from the company has seen yet. It clears as couriers
## travel, and around places you learn about (towns on a letter's map, the
## trails out to the farms). Stored in GameState.explored, one byte per cell.

const CELL := 4  ## Tiles per fog cell.
const FOG_COLOR := Color("2a2118")
const FOG_ALPHA := 0.88

var town_map: TownMap
var cells := Vector2i.ZERO
var _img: Image
var _tex: ImageTexture
var _dirty := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # Soft edges.
	cells = Vector2i(ceili(float(TownMap.MAP_SIZE.x) / CELL), ceili(float(TownMap.MAP_SIZE.y) / CELL))
	_migrate_old_map()
	var fresh := GameState.explored.size() != cells.x * cells.y
	if fresh:
		GameState.explored = PackedByteArray()
		GameState.explored.resize(cells.x * cells.y)
	_img = Image.create(cells.x, cells.y, false, Image.FORMAT_RGBA8)
	for y in cells.y:
		for x in cells.x:
			_paint(Vector2i(x, y))
	_tex = ImageTexture.create_from_image(_img)
	if fresh:
		reveal_known()
	GameState.outskirts_unlocked.connect(reveal_known)
	GameState.springs_unlocked.connect(reveal_known)
	GameState.territory_unlocked.connect(reveal_known)
	GameState.coast_unlocked.connect(reveal_known)


## Saves from before Milestone 9 have fog for the smaller 420 x 240 map: copy it
## over, row by row, so explored land stays explored.
func _migrate_old_map() -> void:
	var old := Vector2i(ceili(420.0 / CELL), ceili(240.0 / CELL))
	if GameState.explored.size() != old.x * old.y or old == cells:
		return
	var grown := PackedByteArray()
	grown.resize(cells.x * cells.y)
	for y in old.y:
		for x in old.x:
			grown[y * cells.x + x] = GameState.explored[y * old.x + x]
	GameState.explored = grown


func _process(_delta: float) -> void:
	if _dirty:
		_dirty = false
		_tex.update(_img)
		queue_redraw()


func _draw() -> void:
	if GameState.fog_off:
		return
	draw_texture_rect(_tex, Rect2(Vector2.ZERO, Vector2(cells * CELL * TownMap.TILE)), false)


func is_explored(tile: Vector2i) -> bool:
	if GameState.fog_off:
		return true
	var c := tile / CELL
	if c.x < 0 or c.y < 0 or c.x >= cells.x or c.y >= cells.y:
		return false
	return GameState.explored[c.y * cells.x + c.x] != 0


func _paint(c: Vector2i) -> void:
	var seen := GameState.explored[c.y * cells.x + c.x] != 0
	_img.set_pixel(c.x, c.y, Color(FOG_COLOR, 0.0 if seen else FOG_ALPHA))


func _reveal_cell(c: Vector2i) -> void:
	if c.x < 0 or c.y < 0 or c.x >= cells.x or c.y >= cells.y:
		return
	var i := c.y * cells.x + c.x
	if GameState.explored[i] != 0:
		return
	GameState.explored[i] = 1
	_paint(c)
	_dirty = true


## Clears the fog in a circle around a tile.
func reveal_circle(tile: Vector2i, radius_tiles: float) -> void:
	var center := Vector2(tile) / CELL
	var r := radius_tiles / CELL
	for y in range(floori(center.y - r), ceili(center.y + r) + 1):
		for x in range(floori(center.x - r), ceili(center.x + r) + 1):
			if Vector2(x + 0.5, y + 0.5).distance_to(center) <= r + 0.5:
				_reveal_cell(Vector2i(x, y))


func reveal_rect(rect: Rect2i, margin := 0) -> void:
	var r := rect.grow(margin)
	for y in range(floori(float(r.position.y) / CELL), ceili(float(r.end.y) / CELL)):
		for x in range(floori(float(r.position.x) / CELL), ceili(float(r.end.x) / CELL)):
			_reveal_cell(Vector2i(x, y))


## Clears a strip along a list of waypoints (a trail you've been told about).
func reveal_line(points: Array, radius_tiles: float) -> void:
	for i in points.size() - 1:
		var a: Vector2i = points[i]
		var b: Vector2i = points[i + 1]
		var steps := maxi(1, ceili(Vector2(b - a).length() / 2.0))
		for s in steps + 1:
			reveal_circle(Vector2i(Vector2(a).lerp(Vector2(b), float(s) / steps)), radius_tiles)


## What the company knows from the start and from each letter: the home town;
## the trails and places of the outskirts; Copper Springs and the stage road;
## and where the territory towns are (but not the land between them).
func reveal_known() -> void:
	reveal_rect(Rect2i(TownMap.TOWN_ORIGIN, TownMap.TOWN_SIZE), 4)
	if GameState.has_outskirts:
		reveal_line(TownMap.WEST_TRAIL, 7)
		for place in TownMap.OUTSKIRTS:
			reveal_line(place.trail, 7)
			reveal_rect(place.rect, 6)
			if place.has("field"):
				reveal_rect(place.field, 2)
		for key in TownMap.PROPERTY_RECTS:
			reveal_rect(TownMap.PROPERTY_RECTS[key], 4)
	if GameState.has_springs:
		reveal_line(TownMap.STAGE_ROAD, 7)
		reveal_rect(Rect2i(TownMap.SPRINGS_ORIGIN, TownMap.SPRINGS_SIZE), 4)
	if GameState.has_territory:
		for t in TownMap.TERRITORY_TOWNS:
			reveal_rect(Rect2i(t.origin, t.size), 3)
	if GameState.has_coast:
		# The packet company's chart: the river, its landings, the new towns and roads.
		reveal_line(RiverData.BOAT_PATH, 5)
		for t in RiverData.TOWNS:
			reveal_rect(Rect2i(t.origin, t.size), 3)
		for l in RiverData.LANDINGS:
			reveal_rect(l.rect, 4)
		for road in RiverData.ROADS:
			reveal_line(road.points, 4)
