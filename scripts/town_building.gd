class_name TownBuilding
extends RefCounted
## A building on the town map. Plain data; TownMap draws it.

var name: String
var rect: Rect2i  ## In tiles.
var door: Vector2i  ## Walkable tile in front of the door.
var color: Color
var is_post_office := false
var outskirts := false  ## Out of town: a farm, the ranch, the mine...
var springs := false  ## In the second town, Copper Springs.
var territory := false  ## In one of the towns further out (Milestone 5).
var town_name := ""  ## For territory towns: which one.
var station := false  ## A railroad depot (Milestone 8) or a steamboat landing.
var landing := false  ## A steamboat landing on the river (Milestone 9).
var coast := false  ## In the river country or the port: opens with the coast (Milestone 9).
var blurb := ""  ## A line about the place, shown when you click it.


func _init(p_name: String, p_rect: Rect2i, p_door: Vector2i, p_color: Color) -> void:
	name = p_name
	rect = p_rect
	door = p_door
	color = p_color


func world_rect() -> Rect2:
	var t := TownMap.TILE
	return Rect2(rect.position * t, rect.size * t)


func door_world() -> Vector2:
	return TownMap.tile_to_world(door)
