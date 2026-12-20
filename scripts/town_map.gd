class_name TownMap
extends Node2D
## The top-down map: the town in the middle and the outskirts around it
## (farms, a ranch, a mine...). Terrain tiles, buildings and pathfinding.
## Everything is placeholder art drawn in code, so art never blocks code.
##
## Until the player is ready to leave town, the camera is kept inside the town.

enum Terrain { GRASS, ROAD, ROUGH, TRAIL, FIELD, WATER, FORD, MOUNTAIN, PASS, SAND, BRIDGE, FERRY, SHOAL }

const TILE := 16
## The whole territory. The first 300 x 120 tiles are the town, its outskirts
## and Copper Springs; the rest opens up with the territory (Milestone 5).
## Milestone 9 adds the river country and the coast to the south and east.
const MAP_SIZE := Vector2i(540, 264)
const REGION_SIZE := Vector2i(300, 120)
## The territory before the river and the coast open (Milestones 5 to 8).
const TERRITORY_SIZE := Vector2i(420, 240)
## Your home town's name. Change it here.
const HOME_NAME := "Cedar Bend"
## Ground is baked into square chunks of this many tiles.
const CHUNK := 64
## Signposts show distances in miles.
const TILES_PER_MILE := 8.0
const TOWN_ORIGIN := Vector2i(64, 40)  ## Top left tile of the town.
const TOWN_SIZE := Vector2i(64, 40)
## The outskirts end here (in tiles). Copper Springs lies further east.
const OUTSKIRTS_WIDTH := 192
## The second town, past the outskirts to the east.
const SPRINGS_NAME := "Copper Springs"
const SPRINGS_ORIGIN := Vector2i(236, 44)
const SPRINGS_SIZE := Vector2i(48, 30)
## Copper Springs buildings: name, rect (relative to SPRINGS_ORIGIN), door, colour.
const SPRINGS_BUILDINGS := [
	["Springs Hotel", Rect2i(3, 9, 6, 4), "south", "8b5a3c"],
	["Springs Store", Rect2i(11, 9, 5, 4), "south", "9c6b3f"],
	["Springs Post Office", Rect2i(17, 9, 5, 4), "south", "4f6d8a"],
	["Assay Office", Rect2i(26, 9, 5, 4), "south", "8a7a50"],
	["Springs Saloon", Rect2i(33, 9, 6, 4), "south", "7a3e2e"],
	["Courthouse", Rect2i(41, 9, 5, 4), "south", "b8ae94"],
	["Livery", Rect2i(3, 17, 6, 4), "north", "6b4a2b"],
	["Feed & Seed", Rect2i(11, 17, 5, 4), "north", "a08850"],
	["Duarte House", Rect2i(17, 17, 4, 3), "north", "a0784e"],
	["Whitlock House", Rect2i(26, 17, 4, 3), "north", "93704a"],
	["Springs Church", Rect2i(33, 17, 5, 5), "north", "d8cfb8"],
	["Springs School", Rect2i(40, 17, 5, 4), "north", "a3423a"],
]
## The stage road from the east end of town out to Copper Springs.
const STAGE_ROAD := [Vector2i(150, 59), Vector2i(150, 72), Vector2i(200, 72), Vector2i(216, 58), Vector2i(238, 58)]

## How fast a wagon moves on each terrain, compared to walking on grass.
## Wagons love roads and trails and hate rough ground and fields.
## The mountain pass and the alkali flats need gear (see wagon_factor()).
const WAGON_SPEED_FACTOR := {
	Terrain.GRASS: 0.9,
	Terrain.ROAD: 1.9,
	Terrain.ROUGH: 0.2,
	Terrain.TRAIL: 1.7,
	Terrain.FIELD: 0.45,
	Terrain.WATER: 0.0,
	Terrain.FORD: 0.35,
	Terrain.MOUNTAIN: 0.0,
	Terrain.PASS: 0.0,  ## Needs brakes.
	Terrain.SAND: 0.0,  ## Needs the extra team.
	Terrain.BRIDGE: 1.9,
	Terrain.FERRY: RiverData.FERRY_SPEED,
	Terrain.SHOAL: RiverData.FORD_WAGON,
}
## Wagon speed on the pass with brakes, and on the sand with the extra team.
const PASS_WITH_BRAKES := 0.6
const SAND_WITH_TEAM := 1.2

## How fast you move on each terrain, compared to grass.
const SPEED_FACTOR := {
	Terrain.GRASS: 1.0,
	Terrain.ROAD: 1.6,
	Terrain.ROUGH: 0.45,
	Terrain.TRAIL: 1.25,  ## Dirt wagon track out of town.
	Terrain.FIELD: 0.8,  ## Crops.
	Terrain.WATER: 0.0,  ## Can't be crossed except at a ford.
	Terrain.FORD: 0.4,  ## Wading across the creek.
	Terrain.MOUNTAIN: 0.0,  ## Too steep for anyone.
	Terrain.PASS: 0.5,  ## Granite Pass: steep, but a horse or walker gets over.
	Terrain.SAND: 0.6,  ## The alkali flats: hot, soft ground.
	Terrain.BRIDGE: 1.6,
	Terrain.FERRY: RiverData.FERRY_SPEED,  ## Waiting for the ferry, then across.
	Terrain.SHOAL: RiverData.FORD_SPEED,  ## The river's ford: slow, closed at high water.
}

## What it costs to build a road over one tile. Missing terrain can't be built on.
const ROAD_COST := {
	Terrain.GRASS: 3,
	Terrain.ROUGH: 8,
	Terrain.TRAIL: 2,
	Terrain.SAND: 6,
	Terrain.WATER: 25,  ## A bridge.
	Terrain.FORD: 25,  ## A bridge.
	Terrain.ROAD: 0,
	Terrain.BRIDGE: 0,
	Terrain.FERRY: 25,
	Terrain.SHOAL: 25,
}

const TERRAIN_COLORS := {
	Terrain.GRASS: [Color("a9a35c"), Color("9a9550"), Color("b8b06a")],
	Terrain.ROAD: [Color("d3ae77"), Color("bf9862"), Color("e0c08c")],
	Terrain.ROUGH: [Color("9c9455"), Color("8a834a"), Color("aea566")],
	Terrain.TRAIL: [Color("c6a26e"), Color("b18c5c"), Color("d4b282")],
	Terrain.FIELD: [Color("c2a64e"), Color("b39845"), Color("d1b45a")],
	Terrain.WATER: [Color("4f7d9a"), Color("47738f"), Color("6a94ad")],
	Terrain.FORD: [Color("7f9a94"), Color("74908a"), Color("90aaa2")],
	Terrain.MOUNTAIN: [Color("6e6258"), Color("5c5148"), Color("8a7d70")],
	Terrain.PASS: [Color("9a8a72"), Color("8a7b65"), Color("ab9b82")],
	Terrain.SAND: [Color("d6c28c"), Color("c9b37c"), Color("e2d19e")],
	Terrain.BRIDGE: [Color("8a6a44"), Color("6e5234"), Color("9c7a50")],
	Terrain.FERRY: [Color("4f7d9a"), Color("47738f"), Color("6a94ad")],
	Terrain.SHOAL: [Color("8aa49a"), Color("7a9890"), Color("a0b8a8")],
}

## Towns of the territory beyond the first two. Buildings sit in two rows on
## either side of Main Street: [name, x (from the town's left), width, row, colour].
## A road arrives at `road_gap` (x from the left), between buildings.
const TERRITORY_TOWNS := [
	{"name": "Juniper Flats", "origin": Vector2i(4, 156), "size": Vector2i(34, 20), "pop": 180,
		"post": "Juniper Post Office", "store": "Juniper Store", "hotel": "Juniper Hotel",
		"buildings": [
			["Juniper Post Office", 2, 5, "north", "4f6d8a"], ["Juniper Store", 9, 5, "north", "9c6b3f"],
			["Juniper Hotel", 16, 6, "north", "8b5a3c"], ["Grange Hall", 24, 6, "north", "a08850"],
			["Haskell House", 3, 4, "south", "a0784e"], ["Ortega House", 9, 4, "south", "93704a"],
			["Juniper Mill", 16, 6, "south", "8a6a3a"], ["Juniper Saloon", 24, 5, "south", "7a3e2e"]]},
	{"name": "Red Mesa", "origin": Vector2i(128, 168), "size": Vector2i(40, 22), "pop": 310,
		"post": "Mesa Post Office", "store": "Mesa Store", "hotel": "Mesa Hotel",
		"buildings": [
			["Mesa Post Office", 3, 5, "north", "4f6d8a"], ["Mesa Store", 10, 5, "north", "9c6b3f"],
			["Mesa Hotel", 17, 6, "north", "8b5a3c"], ["Mesa Saloon", 26, 5, "north", "7a3e2e"],
			["Mesa Church", 33, 5, "north", "d8cfb8"],
			["Smelter", 3, 7, "south", "5a5048"], ["Navarro House", 12, 4, "south", "a0784e"],
			["Mesa Livery", 18, 6, "south", "6b4a2b"], ["Becker House", 26, 4, "south", "93704a"],
			["Mesa School", 33, 5, "south", "a3423a"]]},
	{"name": "Fort Halloway", "origin": Vector2i(352, 40), "size": Vector2i(44, 28), "pop": 540,
		"post": "Fort Post Office", "store": "Sutler's Store", "hotel": "Fort Hotel",
		"buildings": [
			["Fort Post Office", 3, 5, "north", "4f6d8a"], ["Sutler's Store", 10, 6, "north", "9c6b3f"],
			["Fort Hotel", 18, 6, "north", "8b5a3c"], ["Fort Saloon", 26, 5, "north", "7a3e2e"],
			["Officers' Row", 33, 7, "north", "b8ae94"],
			["Barracks", 3, 8, "south", "7d6a4a"], ["Quartermaster", 13, 6, "south", "6e6e6e"],
			["Fort Chapel", 21, 5, "south", "d8cfb8"], ["Paymaster", 28, 5, "south", "8a7a50"],
			["Hale House", 35, 4, "south", "a0784e"]]},
]
## Roads of the territory. The pass road climbs over the mountains (Granite Pass);
## the long way round goes west past Juniper Flats.
const TERRITORY_ROADS := [
	[Vector2i(28, 105), Vector2i(12, 112), Vector2i(12, 166), Vector2i(8, 166)],  # Carver Farm to Juniper Flats
	[Vector2i(36, 166), Vector2i(60, 170), Vector2i(100, 179), Vector2i(131, 179)],  # Juniper Flats to Red Mesa
	[Vector2i(95, 95), Vector2i(110, 112), Vector2i(112, 145), Vector2i(151, 160), Vector2i(151, 179)],  # Granite Pass
	[Vector2i(166, 179), Vector2i(200, 196), Vector2i(300, 200), Vector2i(371, 200), Vector2i(371, 55)],  # Red Mesa to Fort Halloway
	[Vector2i(282, 58), Vector2i(290, 34), Vector2i(300, 6), Vector2i(350, 6), Vector2i(364, 22), Vector2i(360, 30), Vector2i(360, 54)],  # North road, Springs to the Fort
]
## The alkali flats between Copper Springs and Fort Halloway (an ellipse, in tiles).
const ALKALI_CENTER := Vector2i(318, 64)
const ALKALI_RADII := Vector2(30, 34)
## Signposts, by town: where they stand (tile).
const SIGNPOSTS := [
	[HOME_NAME, Vector2i(125, 57)], [HOME_NAME, Vector2i(67, 57)],
	["Copper Springs", Vector2i(284, 56)],
	["Juniper Flats", Vector2i(37, 163)], ["Red Mesa", Vector2i(168, 176)], ["Fort Halloway", Vector2i(353, 52)],
] + RiverData.SIGNPOSTS

## Places outside town. Rects are in tiles. Trails are laid from `trail`
## (a list of waypoints) and end next to the door.
const OUTSKIRTS := [
	{"name": "Silver Creek Mine", "rect": Rect2i(20, 10, 6, 4), "door": "south", "color": "5a5048",
		"blurb": "A silver mine up in the hills, far to the north-west.",
		"trail": [Vector2i(42, 59), Vector2i(42, 34), Vector2i(23, 15)]},
	{"name": "Sawmill", "rect": Rect2i(30, 84, 5, 3), "door": "east", "color": "8a6a3a",
		"blurb": "A sawmill west of the creek.",
		"trail": [Vector2i(42, 59), Vector2i(42, 80), Vector2i(36, 85)]},
	{"name": "Carver Farm", "rect": Rect2i(22, 104, 5, 3), "door": "east", "color": "a0784e",
		"blurb": "A wheat farm far to the south-west.",
		"trail": [Vector2i(42, 80), Vector2i(28, 105)],
		"field": Rect2i(9, 99, 12, 13)},
	{"name": "Ostrander Farm", "rect": Rect2i(108, 4, 5, 3), "door": "south", "color": "93704a",
		"blurb": "A corn farm up the north trail.",
		"trail": [Vector2i(95, 44), Vector2i(95, 20), Vector2i(110, 8)],
		"field": Rect2i(115, 2, 13, 8)},
	{"name": "Hollis Ranch", "rect": Rect2i(168, 12, 6, 4), "door": "south", "color": "7a4e2e",
		"blurb": "A cattle ranch out to the north-east.",
		"trail": [Vector2i(160, 59), Vector2i(160, 30), Vector2i(170, 17)]},
	{"name": "Pruitt Farm", "rect": Rect2i(171, 56, 5, 3), "door": "west", "color": "b08a5a",
		"blurb": "A farm at the end of the east trail.",
		"trail": [Vector2i(125, 59), Vector2i(169, 57)],
		"field": Rect2i(177, 51, 11, 13)},
	{"name": "Lone Pine Homestead", "rect": Rect2i(140, 104, 4, 3), "door": "west", "color": "8a6440",
		"blurb": "A lonely homestead to the south-east.",
		"trail": [Vector2i(95, 75), Vector2i(95, 95), Vector2i(137, 105)]},
	{"name": "Baker Homestead", "rect": Rect2i(74, 108, 4, 3), "door": "east", "color": "9a7048",
		"blurb": "The widow Baker's homestead, south of town.",
		"trail": [Vector2i(95, 95), Vector2i(79, 109)]},
]
## The trail west out of town crosses the creek here.
const WEST_TRAIL := [Vector2i(66, 59), Vector2i(42, 59)]
const MINE_HILLS_CENTER := Vector2i(23, 12)
## Property for sale (see GameState.PROPERTY), in tiles.
const PROPERTY_RECTS := {
	"plot": Rect2i(99, 82, 10, 7),
	"shack": Rect2i(36, 55, 3, 3),
	"relay": Rect2i(150, 153, 3, 3),
	"mission": Rect2i(78, 170, 3, 3),
	"trading_post": Rect2i(300, 196, 3, 3),
}

var buildings: Array[TownBuilding] = []
var hovered: TownBuilding = null
var highlighted: TownBuilding = null  ## Destination of the selected order.
var pickup_highlighted: TownBuilding = null  ## Where the selected order is collected.
var route_overlay: Array[TownBuilding] = []  ## A courier's drawn route, shown as a numbered line.
var area_overlay: Array[TownBuilding] = []  ## A courier's pickup area, shown in green.

var _terrain: Array[int] = []  # MAP_SIZE.x * MAP_SIZE.y
var _astar := AStarGrid2D.new()
var _astar_wagon := AStarGrid2D.new()  ## Same map, but weighted for wagons.
var _chunks := {}  ## Vector2i chunk -> ImageTexture of baked ground.
var _stamps := {}  ## Terrain -> Array of 16x16 tile images.
var _pulse := 0.0
var _font: Font
var _view_zoom := 2.0  ## Camera zoom, so labels stay readable when zoomed out.
var _was_night := false
var fog: MapFog
var _overlay: Node2D  ## Drawn above the fog: town names, road plans.
var _marks: Node2D  ## Hover and order highlights, redrawn on their own so the map isn't.
## A road being planned: waypoints in tiles, plus the tile under the mouse.
var road_points: Array[Vector2i] = []
var road_hover := Vector2i(-1, -1)
var _sign_cache := {}  ## "A|B" -> miles between two towns.


static func tile_to_world(tile: Vector2i) -> Vector2:
	return Vector2(tile * TILE) + Vector2(TILE, TILE) * 0.5


static func world_to_tile(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / TILE), floori(pos.y / TILE))


func _ready() -> void:
	GameState.property_changed.connect(queue_redraw)
	GameState.company_changed.connect(queue_redraw)
	GameState.reputation_changed.connect(func() -> void: if _overlay: _overlay.queue_redraw())
	GameState.branches_changed.connect(func() -> void: if _overlay: _overlay.queue_redraw())
	GameState.rivals_changed.connect(func() -> void: if _overlay: _overlay.queue_redraw())
	GameState.wagon_changed.connect(refresh_wagon_gear)
	GameState.springs_unlocked.connect(_on_area_opened)
	GameState.outskirts_unlocked.connect(_on_area_opened)
	GameState.territory_unlocked.connect(_on_area_opened)
	GameState.coast_unlocked.connect(_on_area_opened)
	GameState.river_changed.connect(func() -> void:
		_apply_bridges()
		queue_redraw())
	_font = ThemeDB.fallback_font
	_generate_terrain()
	_create_buildings()
	_apply_built_roads()
	_setup_pathfinding()
	_apply_bridges()
	_make_stamps()
	_bake_visible_chunks()
	_marks = Node2D.new()
	_marks.name = "Marks"
	add_child(_marks)
	_marks.draw.connect(_draw_marks)
	fog = MapFog.new()
	fog.name = "Fog"
	fog.town_map = self
	add_child(fog)
	_overlay = Node2D.new()
	_overlay.name = "Overlay"
	add_child(_overlay)
	_overlay.draw.connect(_draw_overlay)


func _on_area_opened() -> void:
	_bake_visible_chunks()
	_sign_cache.clear()
	queue_redraw()
	_overlay.queue_redraw()


func _process(delta: float) -> void:
	if highlighted:
		_pulse += delta
		_marks.queue_redraw()  # The pulsing outline.
	if GameState.is_night() != _was_night:
		_was_night = GameState.is_night()
		queue_redraw()  # Lights on, lights off.


## Called by the camera. Zoomed far out, town labels are swapped for one
## "Town" label and outskirts labels grow so they stay readable.
func set_view_zoom(z: float) -> void:
	if not is_equal_approx(z, _view_zoom):
		_view_zoom = z
		queue_redraw()
		if _marks:
			_marks.queue_redraw()
		if _overlay:
			_overlay.queue_redraw()


func set_overlays(route: Array[TownBuilding], area: Array[TownBuilding]) -> void:
	route_overlay = route.duplicate()
	area_overlay = area.duplicate()
	queue_redraw()


# --- Public API -------------------------------------------------------------

func world_size() -> Vector2:
	return Vector2(MAP_SIZE * TILE)


## The town, in world pixels.
func town_rect() -> Rect2:
	return Rect2(TOWN_ORIGIN * TILE, TOWN_SIZE * TILE)


## Every town as a dictionary: name, origin, size, pop, post, store, hotel, unlock.
## unlock is "" (always), "springs" or "territory".
func towns() -> Array:
	if not _towns_cache.is_empty():
		return _towns_cache
	var list: Array = [
		{"name": HOME_NAME, "origin": TOWN_ORIGIN, "size": TOWN_SIZE, "pop": 420, "unlock": "",
			"post": "Post Office", "store": "General Store", "hotel": "Hotel"},
		{"name": SPRINGS_NAME, "origin": SPRINGS_ORIGIN, "size": SPRINGS_SIZE, "pop": 260, "unlock": "springs",
			"post": "Springs Post Office", "store": "Springs Store", "hotel": "Springs Hotel"},
	]
	for t in TERRITORY_TOWNS:
		var d: Dictionary = t.duplicate()
		d.unlock = "territory"
		list.append(d)
	for t in RiverData.TOWNS:
		var d: Dictionary = t.duplicate()
		d.unlock = "coast"
		list.append(d)
	_towns_cache = list
	return list


var _towns_cache: Array = []


## Towns the company knows about (their part of the map is open).
func known_towns() -> Array:
	return towns().filter(func(t: Dictionary) -> bool: return _unlocked(t.unlock))


func _unlocked(key: String) -> bool:
	match key:
		"springs": return GameState.has_springs
		"territory": return GameState.has_territory
		"coast": return GameState.has_coast
	return true


func town_by_name(town_name: String) -> Dictionary:
	for t in towns():
		if t.name == town_name:
			return t
	return {}


## People living in a town. It grows a little as you deliver there.
func population(t: Dictionary) -> int:
	return int(t.pop) + int(GameState.town_deliveries.get(t.name, 0)) / 3


func town_tile_rect(t: Dictionary) -> Rect2i:
	return Rect2i(t.origin, t.size)


## The town a building is in, or "" for places out of town.
func town_of(b: TownBuilding) -> String:
	if b.outskirts:
		return ""
	if b.springs:
		return SPRINGS_NAME
	if b.territory:
		return b.town_name
	return HOME_NAME


## Whether that part of the map is open, so orders can go there.
func is_unlocked(b: TownBuilding) -> bool:
	if b == null:
		return false
	if b.station and not station_open(b):
		return false
	if b.coast:
		return GameState.has_coast
	if b.territory:
		return GameState.has_territory
	if b.springs:
		return GameState.has_springs
	if b.outskirts:
		return GameState.has_outskirts
	return true


## Inside any town (grown by `margin` pixels).
func in_any_town(pos: Vector2, margin := 0.0) -> bool:
	for t in towns():
		if Rect2(Vector2(t.origin * TILE), Vector2(t.size * TILE)).grow(margin).has_point(pos):
			return true
	return false


## Where the camera may go: the town only until the outskirts open up,
## Copper Springs only once it's open, and the whole territory after that.
func camera_bounds() -> Rect2:
	if not GameState.has_outskirts:
		return town_rect()
	var area := Rect2(Vector2.ZERO, world_size())
	if not GameState.has_coast:
		area.size = Vector2(TERRITORY_SIZE * TILE)
	if not GameState.has_territory:
		area.size = Vector2(REGION_SIZE * TILE)
	if not GameState.has_springs:
		area.size.x = OUTSKIRTS_WIDTH * TILE
	# A margin around the edges, so places there aren't hidden under the UI.
	return area.grow_individual(8 * TILE, 6 * TILE, 8 * TILE, 16 * TILE)


func terrain_at(tile: Vector2i) -> Terrain:
	if not _in_bounds(tile):
		return Terrain.ROUGH
	return _terrain[tile.y * MAP_SIZE.x + tile.x] as Terrain


## How fast the wagon goes on this ground, with the gear the company has.
func wagon_factor(t: Terrain) -> float:
	if t == Terrain.PASS:
		return PASS_WITH_BRAKES if GameState.has_brakes else 0.0
	if t == Terrain.SAND:
		return SAND_WITH_TEAM if GameState.has_team else 0.0
	return WAGON_SPEED_FACTOR[t]


func building_at(pos: Vector2) -> TownBuilding:
	for b in buildings:
		if b.world_rect().has_point(pos):
			if b.station and not station_open(b):
				return null  # Not built yet.
			return b
	return null


## Railroad depots open with the railroad, river landings with the steamboats.
func station_open(b: TownBuilding) -> bool:
	return GameState.has_coast if b.landing else GameState.has_railroad


func post_office() -> TownBuilding:
	for b in buildings:
		if b.is_post_office:
			return b
	return null


## Buildings in town that mail can be delivered to.
func delivery_buildings() -> Array[TownBuilding]:
	return town_buildings().filter(func(b: TownBuilding) -> bool: return not b.is_post_office)


## Buildings in the starting town.
func town_buildings() -> Array[TownBuilding]:
	return buildings.filter(func(b: TownBuilding) -> bool: return not b.outskirts and not b.springs and not b.territory and not b.station)


## Buildings in one of the territory towns.
func buildings_in(town_name: String) -> Array[TownBuilding]:
	return buildings.filter(func(b: TownBuilding) -> bool: return town_of(b) == town_name and not b.station)


## Buildings in Copper Springs.
func springs_buildings() -> Array[TownBuilding]:
	return buildings.filter(func(b: TownBuilding) -> bool: return b.springs and not b.station)


## Farms, the ranch, the mine and so on, outside town.
func outskirts_places() -> Array[TownBuilding]:
	return buildings.filter(func(b: TownBuilding) -> bool: return b.outskirts)


func find_building(building_name: String) -> TownBuilding:
	for b in buildings:
		if b.name == building_name:
			return b
	return null


## Returns world-space points from one spot to another, avoiding buildings
## and preferring roads. Wagons stick to roads and trails even more.
func find_path(from: Vector2, to: Vector2, wagon := false) -> PackedVector2Array:
	var a := world_to_tile(from).clamp(Vector2i.ZERO, MAP_SIZE - Vector2i.ONE)
	var b := world_to_tile(to).clamp(Vector2i.ZERO, MAP_SIZE - Vector2i.ONE)
	return (_astar_wagon if wagon else _astar).get_point_path(a, b)


## Whether a courier (or the wagon) can stand at this point.
func can_walk(pos: Vector2, wagon := false) -> bool:
	var tile := world_to_tile(pos)
	if not _in_bounds(tile) or not camera_bounds().has_point(pos):
		return false
	return not (_astar_wagon if wagon else _astar).is_point_solid(tile)


## Whether you can make camp on this tile: open ground, off the roads and
## trails, not too close to a town, not in the water or a field.
func can_camp_at(tile: Vector2i) -> bool:
	if not _in_bounds(tile) or _astar.is_point_solid(tile):
		return false
	if terrain_at(tile) != Terrain.GRASS and terrain_at(tile) != Terrain.ROUGH:
		return false
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var t := terrain_at(tile + Vector2i(dx, dy))
			if t in [Terrain.ROAD, Terrain.TRAIL, Terrain.FORD, Terrain.WATER]:
				return false
	var keep_away := 10
	for t in towns():
		if town_tile_rect(t).grow(keep_away).has_point(tile):
			return false
	return camera_bounds().has_point(tile_to_world(tile))


## The nearest good camping spot to a point, or Vector2.INF.
func find_camp_spot(from: Vector2) -> Vector2:
	var c := world_to_tile(from)
	for r in range(0, 45):
		var best := Vector2i(-1, -1)
		var best_d := INF
		for y in range(c.y - r, c.y + r + 1):
			for x in range(c.x - r, c.x + r + 1):
				if absi(x - c.x) != r and absi(y - c.y) != r:
					continue  # Only the ring at this distance.
				var t := Vector2i(x, y)
				if can_camp_at(t):
					var d := Vector2(t - c).length()
					if d < best_d:
						best_d = d
						best = t
		if best.x >= 0:
			return tile_to_world(best)
	return Vector2.INF


func set_hovered(b: TownBuilding) -> void:
	if b != hovered:
		hovered = b
		_marks.queue_redraw()


func set_highlighted(destination: TownBuilding, pickup: TownBuilding = null) -> void:
	highlighted = destination
	pickup_highlighted = pickup
	_marks.queue_redraw()


# --- Map setup --------------------------------------------------------------

func _in_bounds(tile: Vector2i) -> bool:
	return tile.x >= 0 and tile.y >= 0 and tile.x < MAP_SIZE.x and tile.y < MAP_SIZE.y


func _set_terrain(tile: Vector2i, t: Terrain) -> void:
	if _in_bounds(tile):
		_terrain[tile.y * MAP_SIZE.x + tile.x] = t


func _generate_terrain() -> void:
	_terrain.resize(MAP_SIZE.x * MAP_SIZE.y)
	_terrain.fill(Terrain.GRASS)

	var noise := FastNoiseLite.new()
	noise.seed = 1870
	noise.frequency = 0.09
	var wild := FastNoiseLite.new()  # Scrub and hills out of town.
	wild.seed = 1871
	wild.frequency = 0.06
	var town := Rect2i(TOWN_ORIGIN, TOWN_SIZE)
	var town_core := Rect2i(TOWN_ORIGIN + Vector2i(4, 5), Vector2i(56, 31))
	var springs := Rect2i(SPRINGS_ORIGIN, SPRINGS_SIZE)
	var springs_core := Rect2i(SPRINGS_ORIGIN + Vector2i(2, 4), SPRINGS_SIZE - Vector2i(4, 7))
	for y in MAP_SIZE.y:
		for x in MAP_SIZE.x:
			var tile := Vector2i(x, y)
			if town.has_point(tile):
				# Rough scrubland around the edges of town.
				var local := tile - TOWN_ORIGIN
				var n := noise.get_noise_2d(local.x, local.y)
				if (not town_core.has_point(tile) and n > 0.05) or n > 0.45:
					_set_terrain(tile, Terrain.ROUGH)
			elif springs.has_point(tile):
				if not springs_core.has_point(tile) and noise.get_noise_2d(x, y) > 0.1:
					_set_terrain(tile, Terrain.ROUGH)
			elif _in_territory_town(tile):
				pass
			elif wild.get_noise_2d(x, y) > (0.12 if x >= OUTSKIRTS_WIDTH else 0.22):
				# Past the outskirts the land gets rougher: mesa country.
				_set_terrain(tile, Terrain.ROUGH)

	# The mountains south of town, with Granite Pass through them. The long
	# way round is west, past Juniper Flats.
	for x in range(24, 346):
		var center := 132.0 + 4.0 * sin(x * 0.05)
		var half := 7.0 + 2.0 * sin(x * 0.13) + (3.0 if x > 330 else 0.0)
		for y in range(floori(center - half), ceili(center + half) + 1):
			_set_terrain(Vector2i(x, y), Terrain.MOUNTAIN)
	# The alkali flats between Copper Springs and Fort Halloway.
	for y in range(ALKALI_CENTER.y - 40, ALKALI_CENTER.y + 41):
		for x in range(ALKALI_CENTER.x - 36, ALKALI_CENTER.x + 37):
			var d := Vector2(x - ALKALI_CENTER.x, y - ALKALI_CENTER.y) / ALKALI_RADII
			if d.length() + 0.08 * noise.get_noise_2d(x * 3, y * 3) < 1.0:
				_set_terrain(Vector2i(x, y), Terrain.SAND)

	# Hills around the mine.
	for y in range(-12, 13):
		for x in range(-14, 15):
			if Vector2(x, y).length() < 11.0 + 2.0 * sin(x * 0.7 + y):
				_set_terrain(MINE_HILLS_CENTER + Vector2i(x, y), Terrain.ROUGH)

	# Crop fields next to the farms.
	for place in OUTSKIRTS:
		if place.has("field"):
			var f: Rect2i = place.field
			for y in range(f.position.y, f.end.y):
				for x in range(f.position.x, f.end.x):
					_set_terrain(Vector2i(x, y), Terrain.FIELD)

	# A creek west of town, running north to south.
	for y in MAP_SIZE.y:
		var cx := 46 + roundi(2.0 * sin(y * 0.15))
		_set_terrain(Vector2i(cx, y), Terrain.WATER)
		_set_terrain(Vector2i(cx + 1, y), Terrain.WATER)

	# Main Street (east-west) and Church Street (north-south).
	for x in range(2, TOWN_SIZE.x - 2):
		_set_terrain(TOWN_ORIGIN + Vector2i(x, 19), Terrain.ROAD)
		_set_terrain(TOWN_ORIGIN + Vector2i(x, 20), Terrain.ROAD)
	for y in range(4, TOWN_SIZE.y - 4):
		_set_terrain(TOWN_ORIGIN + Vector2i(31, y), Terrain.ROAD)
		_set_terrain(TOWN_ORIGIN + Vector2i(32, y), Terrain.ROAD)

	# Copper Springs: Main Street (east-west) and one cross street.
	for x in range(2, SPRINGS_SIZE.x - 1):
		_set_terrain(SPRINGS_ORIGIN + Vector2i(x, 14), Terrain.ROAD)
		_set_terrain(SPRINGS_ORIGIN + Vector2i(x, 15), Terrain.ROAD)
	for y in range(4, SPRINGS_SIZE.y - 4):
		_set_terrain(SPRINGS_ORIGIN + Vector2i(23, y), Terrain.ROAD)
		_set_terrain(SPRINGS_ORIGIN + Vector2i(24, y), Terrain.ROAD)

	# Milestone 9: the river and the sea, before the streets and roads.
	_lay_river()

	# The territory towns' Main Streets.
	for t in TERRITORY_TOWNS + RiverData.TOWNS:
		var street: int = t.origin.y + t.size.y / 2
		for x in range(t.origin.x + 2, t.origin.x + t.size.x - 2):
			_set_terrain(Vector2i(x, street), Terrain.ROAD)
			_set_terrain(Vector2i(x, street + 1), Terrain.ROAD)

	# Trails out to the outskirts. Where one meets the creek, it's a ford.
	_lay_trail(WEST_TRAIL)
	for place in OUTSKIRTS:
		_lay_trail(place.trail)
	_lay_trail(STAGE_ROAD)
	for road in TERRITORY_ROADS:
		_lay_trail(road)
	for road in RiverData.ROADS:
		_crossing_key = road.crossing
		_lay_trail(road.points)
	_crossing_key = ""


## The Muddy Fork, from the south edge of the map to the sea, and the sea itself.
func _lay_river() -> void:
	var w := RiverData.RIVER_WIDTH
	for i in RiverData.RIVER.size() - 1:
		var a: Vector2i = RiverData.RIVER[i]
		var b: Vector2i = RiverData.RIVER[i + 1]
		var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
		for st in steps + 1:
			var t := float(st) / maxf(steps, 1)
			var p := Vector2i(roundi(lerpf(a.x, b.x, t)), roundi(lerpf(a.y, b.y, t)))
			for dy in w:
				for dx in range(-1, w - 1):
					_set_terrain(p + Vector2i(dx, dy), Terrain.WATER)
					_river_tiles[p + Vector2i(dx, dy)] = true
	for y in MAP_SIZE.y:
		var edge := RiverData.COAST_X + roundi(1.5 + 1.5 * sin(y * 0.12))
		for x in range(edge, MAP_SIZE.x):
			_set_terrain(Vector2i(x, y), Terrain.WATER)


var _river_tiles := {}  ## Tiles of the river (not the creek or the sea).
var _crossing_key := ""  ## Set while laying a road that crosses the river.
## Crossing key -> tiles of its ferry or ford.
var crossing_tiles := {}

func _in_territory_town(tile: Vector2i) -> bool:
	for t in TERRITORY_TOWNS + RiverData.TOWNS:
		if Rect2i(t.origin, t.size).has_point(tile):
			return true
	return false


## Lays a 2-tile-wide dirt trail through a list of waypoints.
func _lay_trail(points: Array) -> void:
	for i in points.size() - 1:
		var a: Vector2i = points[i]
		var b: Vector2i = points[i + 1]
		var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
		for s in steps + 1:
			var t := float(s) / maxf(steps, 1)
			var p := Vector2i(roundi(lerpf(a.x, b.x, t)), roundi(lerpf(a.y, b.y, t)))
			for dy in 2:
				for dx in 2:
					var tile := p + Vector2i(dx, dy)
					if not _in_bounds(tile):
						continue
					match terrain_at(tile):
						Terrain.ROAD:
							pass  # Town streets stay streets.
						Terrain.WATER, Terrain.FORD, Terrain.FERRY, Terrain.SHOAL:
							if _crossing_key != "" and _river_tiles.has(tile):
								var kind: String = RiverData.CROSSINGS[_crossing_key].kind
								_set_terrain(tile, Terrain.FERRY if kind == "ferry" else Terrain.SHOAL)
								if not crossing_tiles.has(_crossing_key):
									crossing_tiles[_crossing_key] = []
								crossing_tiles[_crossing_key].append(tile)
							else:
								_set_terrain(tile, Terrain.FORD)
						Terrain.MOUNTAIN, Terrain.PASS:
							_set_terrain(tile, Terrain.PASS)  # The road climbs over.
						_:
							_set_terrain(tile, Terrain.TRAIL)


## Adds a building in town. `rect` is relative to the town's top left corner.
func _add_town_building(bname: String, rect: Rect2i, door_side: String, color: String) -> TownBuilding:
	return _add_building(bname, Rect2i(rect.position + TOWN_ORIGIN, rect.size), door_side, color)


func _add_building(bname: String, rect: Rect2i, door_side: String, color: String) -> TownBuilding:
	var door: Vector2i
	match door_side:
		"south": door = Vector2i(rect.position.x + rect.size.x / 2, rect.end.y)
		"north": door = Vector2i(rect.position.x + rect.size.x / 2, rect.position.y - 1)
		"east": door = Vector2i(rect.end.x, rect.position.y + rect.size.y / 2)
		"west": door = Vector2i(rect.position.x - 1, rect.position.y + rect.size.y / 2)
	var b := TownBuilding.new(bname, rect, door, Color(color))
	buildings.append(b)
	# The ground right outside each door is a short path.
	if terrain_at(door) != Terrain.TRAIL:
		_set_terrain(door, Terrain.ROAD)
	# Clear any rough ground under the building footprint.
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			_set_terrain(Vector2i(x, y), Terrain.GRASS)
	return b


func _create_buildings() -> void:
	# North side of Main Street
	_add_town_building("Hotel", Rect2i(6, 14, 6, 4), "south", "8b5a3c")
	_add_town_building("General Store", Rect2i(14, 14, 6, 4), "south", "9c6b3f")
	var po := _add_town_building("Post Office", Rect2i(23, 14, 6, 4), "south", "4f6d8a")
	po.is_post_office = true
	_add_town_building("Saloon", Rect2i(35, 14, 6, 4), "south", "7a3e2e")
	_add_town_building("Bank", Rect2i(43, 14, 5, 4), "south", "6e6e6e")
	_add_town_building("Doctor", Rect2i(51, 14, 5, 4), "south", "a7a08a")
	# South side of Main Street
	_add_town_building("Stable", Rect2i(6, 22, 6, 4), "north", "6b4a2b")
	_add_town_building("Blacksmith", Rect2i(14, 22, 6, 4), "north", "4a4038")
	_add_town_building("Sheriff", Rect2i(23, 22, 5, 4), "north", "7d6a4a")
	_add_town_building("Church", Rect2i(35, 22, 5, 5), "north", "d8cfb8")
	_add_town_building("Schoolhouse", Rect2i(43, 22, 6, 4), "north", "a3423a")
	_add_town_building("Telegraph Office", Rect2i(51, 22, 5, 4), "north", "5c6b4a")
	# Up and down Church Street
	_add_town_building("Miller Homestead", Rect2i(26, 7, 4, 3), "east", "a0784e")
	_add_town_building("Cole Homestead", Rect2i(34, 7, 4, 3), "west", "93704a")
	_add_town_building("Ranch House", Rect2i(25, 29, 5, 3), "east", "8a6440")
	_add_town_building("Farmhouse", Rect2i(34, 29, 5, 3), "west", "b08a5a")
	# Out of town
	for place in OUTSKIRTS:
		var b := _add_building(place.name, place.rect, place.door, place.color)
		b.outskirts = true
		b.blurb = place.blurb
	# Copper Springs
	for entry in SPRINGS_BUILDINGS:
		var r: Rect2i = entry[1]
		var b := _add_building(entry[0], Rect2i(r.position + SPRINGS_ORIGIN, r.size), entry[2], entry[3])
		b.springs = true
		b.is_post_office = false
		b.blurb = "In Copper Springs."
	# The territory towns, and (Milestone 9) the river town and the port.
	for t in TERRITORY_TOWNS + RiverData.TOWNS:
		var street: int = t.origin.y + t.size.y / 2
		var coast := RiverData.TOWNS.has(t)
		for entry in t.buildings:
			var north: bool = entry[3] == "north"
			var y: int = street - 5 if north else street + 3
			var r := Rect2i(t.origin.x + entry[1], y, entry[2], 4)
			var b := _add_building(entry[0], r, "south" if north else "north", entry[4])
			b.territory = true
			b.coast = coast
			b.town_name = t.name
			b.blurb = "In %s." % t.name
	# Railroad depots (Milestone 8). They stand from the start but only open
	# (and only show) once the railroad comes.
	for st in RailData.STATIONS:
		var b := _add_building(st.name, st.rect, st.door, RailData.STATION_COLOR)
		b.station = true
		match str(st.town):
			HOME_NAME: pass
			SPRINGS_NAME: b.springs = true
			_:
				b.territory = true
				b.town_name = st.town
		b.blurb = "The %s depot of the %s." % [st.town, RailData.RAILROAD_NAME]
	# Steamboat landings on the river (Milestone 9).
	for st in RiverData.LANDINGS:
		var b := _add_building(st.name, st.rect, st.door, RiverData.LANDING_COLOR)
		b.station = true
		b.landing = true
		b.territory = true
		b.coast = true
		b.town_name = st.town
		b.blurb = "The %s steamboat landing at %s." % [RiverData.RIVER_NAME, st.town]


func _setup_pathfinding() -> void:
	_astar.region = Rect2i(Vector2i.ZERO, MAP_SIZE)
	_astar.cell_size = Vector2(TILE, TILE)
	_astar.offset = Vector2(TILE, TILE) * 0.5
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.update()
	_astar_wagon.region = _astar.region
	_astar_wagon.cell_size = _astar.cell_size
	_astar_wagon.offset = _astar.offset
	_astar_wagon.diagonal_mode = _astar.diagonal_mode
	_astar_wagon.update()
	for y in MAP_SIZE.y:
		for x in MAP_SIZE.x:
			var tile := Vector2i(x, y)
			# Slower ground costs more, so paths prefer roads.
			var speed: float = SPEED_FACTOR[terrain_at(tile)]
			if speed <= 0.0:
				_astar.set_point_solid(tile, true)
			else:
				_astar.set_point_weight_scale(tile, 1.0 / speed)
			_set_wagon_weight(tile)
	for b in buildings:
		_astar.fill_solid_region(b.rect, true)
		_astar_wagon.fill_solid_region(b.rect, true)


func _set_wagon_weight(tile: Vector2i) -> void:
	var t := terrain_at(tile)
	var wagon_speed := wagon_factor(t)
	_astar_wagon.set_point_solid(tile, wagon_speed <= 0.0)
	if wagon_speed > 0.0:
		_astar_wagon.set_point_weight_scale(tile, 1.0 / (wagon_speed * closure_factor(t, true)))


# --- Milestone 7: closed routes (floods, snow, rockslides) -------------------------

var _closable_tiles: Array[Vector2i] = []  ## Every ford and pass tile, filled on first use.


## How much a flooded ford or a snowed-in pass slows you (1.0 when open).
## Couriers already on it crawl across instead of getting stuck.
func closure_factor(t: int, wagon: bool) -> float:
	if t == Terrain.FORD and GameState.is_closed("ford"):
		return DangerData.CLOSED_FACTOR
	if t == Terrain.SHOAL:
		match GameState.river_state():
			"high": return DangerData.CLOSED_FACTOR  # Spring: the river is up.
			"low": return RiverData.FORD_SPEED_LOW_WATER / RiverData.FORD_SPEED  # Late summer: wade right over.
		if GameState.is_closed("ford"):
			return DangerData.CLOSED_FACTOR
	if t == Terrain.PASS and (GameState.is_closed("pass") or (wagon and GameState.is_closed("pass_wagon"))):
		return DangerData.CLOSED_FACTOR
	return 1.0


## Re-weighs fords and the pass so paths go round them while they're closed.
func apply_closures() -> void:
	if _closable_tiles.is_empty():
		for y in MAP_SIZE.y:
			for x in MAP_SIZE.x:
				var t := terrain_at(Vector2i(x, y))
				if t == Terrain.FORD or t == Terrain.PASS or t == Terrain.SHOAL:
					_closable_tiles.append(Vector2i(x, y))
	for tile in _closable_tiles:
		var t := terrain_at(tile)
		if t != Terrain.FORD and t != Terrain.PASS and t != Terrain.SHOAL:
			continue  # A road was built over it.
		if _astar.is_point_solid(tile):
			continue
		_astar.set_point_weight_scale(tile, 1.0 / (SPEED_FACTOR[t] * closure_factor(t, false)))
		_set_wagon_weight(tile)
	_sign_cache.clear()
	queue_redraw()


## Brakes open Granite Pass to the wagon; the extra team opens the alkali flats.
func refresh_wagon_gear() -> void:
	for y in MAP_SIZE.y:
		for x in MAP_SIZE.x:
			var t := terrain_at(Vector2i(x, y))
			if t == Terrain.PASS or t == Terrain.SAND:
				_set_wagon_weight(Vector2i(x, y))
	_sign_cache.clear()


# --- Ground art ---------------------------------------------------------------

## A few 16x16 pictures per terrain, with a little pixel noise, stamped
## into the ground chunks. Much faster than painting every pixel.
func _make_stamps() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for t in TERRAIN_COLORS:
		var colors: Array = TERRAIN_COLORS[t]
		var list: Array[Image] = []
		for v in 4:
			var img := Image.create(TILE, TILE, false, Image.FORMAT_RGB8)
			img.fill(colors[0])
			for i in 10:
				img.set_pixel(rng.randi_range(0, TILE - 1), rng.randi_range(0, TILE - 1), colors[rng.randi_range(1, 2)])
			if t == Terrain.GRASS or t == Terrain.ROUGH or t == Terrain.FIELD:
				# Little tufts: two dark blades and a sunlit tip.
				for k in 2:
					var x := rng.randi_range(1, TILE - 4)
					var y := rng.randi_range(2, TILE - 2)
					var dark: Color = colors[1].darkened(0.15)
					img.set_pixel(x, y, dark)
					img.set_pixel(x + 2, y, dark)
					img.set_pixel(x + 1, y - 1, dark)
					img.set_pixel(x + 2, y - 2, colors[2].lightened(0.15))
				if t == Terrain.GRASS and rng.randf() < 0.25:
					img.set_pixel(rng.randi_range(1, TILE - 2), rng.randi_range(1, TILE - 2), [Color("f0d070"), Color("f4efe0"), Color("e59a7a")][rng.randi_range(0, 2)])
			elif t == Terrain.ROAD or t == Terrain.TRAIL or t == Terrain.PASS:
				# Pebbles with a lit top.
				for k in 2:
					var x := rng.randi_range(1, TILE - 2)
					var y := rng.randi_range(2, TILE - 2)
					img.set_pixel(x, y, colors[1].darkened(0.2))
					img.set_pixel(x, y - 1, colors[2].lightened(0.1))
			elif t == Terrain.WATER:
				# Short ripples catching the light.
				var x := rng.randi_range(1, TILE - 6)
				var y := rng.randi_range(2, TILE - 3)
				img.fill_rect(Rect2i(x, y, 4, 1), colors[2].lightened(0.25))
				img.set_pixel(x + 1, y + 1, colors[1])
			if t == Terrain.BRIDGE:
				for y in range(3, TILE, 5):
					img.fill_rect(Rect2i(0, y, TILE, 1), colors[1])  # Planks.
			elif t == Terrain.FERRY:
				img.fill_rect(Rect2i(2, 4, TILE - 4, 8), Color("7a5a3a"))  # The ferry's deck and rope.
				img.fill_rect(Rect2i(0, 7, TILE, 1), Color("d8cfb8"))
			elif t == Terrain.SHOAL:
				for k in 3:
					img.fill_rect(Rect2i(rng.randi_range(1, 11), rng.randi_range(1, 13), 3, 2), Color("b8a888"))  # Stones.
			elif t == Terrain.MOUNTAIN:
				var peak := rng.randi_range(4, 11)
				for row in 6:
					img.fill_rect(Rect2i(peak - row, 4 + row, row * 2 + 1, 1), colors[1 + (row % 2)])
			list.append(img)
		_stamps[t] = list


## Bakes the ground chunks the camera can reach (more open up later).
func _bake_visible_chunks() -> void:
	var area := Rect2i(Vector2i.ZERO, REGION_SIZE)
	if GameState.has_territory:
		area.size = TERRITORY_SIZE
	if GameState.has_coast:
		area.size = MAP_SIZE
	for cy in ceili(float(area.end.y) / CHUNK):
		for cx in ceili(float(area.end.x) / CHUNK):
			if not _chunks.has(Vector2i(cx, cy)):
				_bake_chunk(Vector2i(cx, cy))


func _bake_chunk(c: Vector2i) -> void:
	# Chunks at the far edges are cut to the map, so they take less memory.
	var tiles := (MAP_SIZE - c * CHUNK).min(Vector2i(CHUNK, CHUNK))
	var img := Image.create(tiles.x * TILE, tiles.y * TILE, false, Image.FORMAT_RGB8)
	img.fill(Color("2a2118"))
	var stamp_rect := Rect2i(0, 0, TILE, TILE)
	for y in range(c.y * CHUNK, mini((c.y + 1) * CHUNK, MAP_SIZE.y)):
		for x in range(c.x * CHUNK, mini((c.x + 1) * CHUNK, MAP_SIZE.x)):
			var variants: Array = _stamps[terrain_at(Vector2i(x, y))]
			var v: int = (x * 7 + y * 13 + (x * y) % 5) % 4
			img.blit_rect(variants[v], stamp_rect, Vector2i(x - c.x * CHUNK, y - c.y * CHUNK) * TILE)
	_chunks[c] = ImageTexture.create_from_image(img)


# --- Building roads ---------------------------------------------------------------

## Built roads from the save go down before pathfinding is set up.
func _apply_built_roads() -> void:
	for e in GameState.built_roads:
		_set_terrain(Vector2i(int(e[0]), int(e[1])), int(e[2]) as Terrain)


## The tiles a road through these waypoints would cover (2 wide), and the
## centre line in order (for travel times).
func road_tiles(points: Array[Vector2i]) -> Dictionary:
	var all := {}
	var line: Array[Vector2i] = []
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
		for st in steps + 1:
			var t := float(st) / maxf(steps, 1)
			var p := Vector2i(roundi(lerpf(a.x, b.x, t)), roundi(lerpf(a.y, b.y, t)))
			if line.is_empty() or line[-1] != p:
				line.append(p)
			for dy in 2:
				for dx in 2:
					all[p + Vector2i(dx, dy)] = true
	return {"tiles": all.keys(), "line": line}


## Why a road can't go over this tile, or "".
func road_problem(tile: Vector2i) -> String:
	if not _in_bounds(tile) or not camera_bounds().has_point(tile_to_world(tile)):
		return "off the map"
	if fog and not fog.is_explored(tile):
		return "unexplored land"
	var t := terrain_at(tile)
	if not ROAD_COST.has(t):
		match t:
			Terrain.MOUNTAIN, Terrain.PASS: return "mountains"
			Terrain.FIELD: return "a farmer's field"
		return "ground you can't build on"
	if not _is_wet(t) and _astar.is_point_solid(tile):
		return "a building"
	for key in PROPERTY_RECTS:
		if (PROPERTY_RECTS[key] as Rect2i).has_point(tile):
			return "property"
	return ""


## Seconds to travel along a line of tiles, on foot and by wagon (INF if the
## wagon can't). `as_road` pretends it's all road already.
func _line_seconds(line: Array[Vector2i], as_road: bool) -> Vector2:
	var foot := 0.0
	var wagon := 0.0
	for i in range(1, line.size()):
		var step := Vector2(line[i] - line[i - 1]).length() * TILE
		var t := terrain_at(line[i])
		if as_road and ROAD_COST.has(t) and t != Terrain.ROAD and t != Terrain.BRIDGE:
			t = Terrain.BRIDGE if _is_wet(t) else Terrain.ROAD
		var f: float = SPEED_FACTOR[t]
		var w := wagon_factor(t)
		foot += step / (32.0 * f) if f > 0.0 else INF
		wagon += step / (32.0 * w) if w > 0.0 else INF
	return Vector2(foot, wagon)


## Plans a road: cost, problems and time saved. Keys: tiles, line, cost,
## new_tiles, problem, foot_before, foot_after, wagon_before, wagon_after.
func plan_road(points: Array[Vector2i]) -> Dictionary:
	var r := road_tiles(points)
	var cost := 0
	var new_tiles := 0
	var problem := ""
	var blocked: Array[Vector2i] = []
	for tile: Vector2i in r.tiles:
		var why := road_problem(tile)
		if why != "":
			blocked.append(tile)
			if problem == "":
				problem = why
			continue
		var c: int = ROAD_COST[terrain_at(tile)]
		cost += c
		if c > 0:
			new_tiles += 1
	var before := _line_seconds(r.line, false)
	var after := _line_seconds(r.line, true)
	r.merge({"cost": cost, "new_tiles": new_tiles, "problem": problem, "blocked": blocked,
		"foot_before": before.x, "foot_after": after.x, "wagon_before": before.y, "wagon_after": after.y})
	return r


## Lays a planned road down for real. GameState pays for it first.
func build_road(plan: Dictionary) -> void:
	var dirty := {}
	for tile: Vector2i in plan.tiles:
		var t := terrain_at(tile)
		if road_problem(tile) != "" or t == Terrain.ROAD or t == Terrain.BRIDGE:
			continue
		var new_t := Terrain.BRIDGE if _is_wet(t) else Terrain.ROAD
		_set_terrain(tile, new_t)
		GameState.built_roads.append([tile.x, tile.y, new_t])
		_astar.set_point_solid(tile, false)
		_astar.set_point_weight_scale(tile, 1.0 / SPEED_FACTOR[new_t])
		_set_wagon_weight(tile)
		dirty[tile / CHUNK] = true
	for c in dirty:
		_bake_chunk(c)
	_sign_cache.clear()
	queue_redraw()


static func _is_wet(t: int) -> bool:
	return t in [Terrain.WATER, Terrain.FORD, Terrain.FERRY, Terrain.SHOAL]


## Milestone 9: a finished bridge replaces a ferry or the river's ford.
func _apply_bridges() -> void:
	var dirty := {}
	for key in crossing_tiles:
		if not GameState.is_bridged(key):
			continue
		for tile: Vector2i in crossing_tiles[key]:
			if terrain_at(tile) == Terrain.BRIDGE:
				continue
			_set_terrain(tile, Terrain.BRIDGE)
			GameState.built_roads.append([tile.x, tile.y, Terrain.BRIDGE])
			_astar.set_point_solid(tile, false)
			_astar.set_point_weight_scale(tile, 1.0 / SPEED_FACTOR[Terrain.BRIDGE])
			_set_wagon_weight(tile)
			dirty[tile / CHUNK] = true
	for c in dirty:
		if _chunks.has(c):
			_bake_chunk(c)
	if not dirty.is_empty():
		_sign_cache.clear()
		queue_redraw()


## Where a crossing is, in world pixels (the middle of its tiles), or Vector2.INF.
func crossing_position(key: String) -> Vector2:
	var tiles: Array = crossing_tiles.get(key, [])
	if tiles.is_empty():
		return Vector2.INF
	var sum := Vector2.ZERO
	for t: Vector2i in tiles:
		sum += tile_to_world(t)
	return sum / tiles.size()


# --- Signposts --------------------------------------------------------------------

## Miles by road between two places (by their post offices or doors).
func miles_between(a: TownBuilding, b: TownBuilding) -> float:
	var key := a.name + "|" + b.name
	if not _sign_cache.has(key):
		var path := find_path(a.door_world(), b.door_world())
		var tiles := 0.0
		for i in range(1, path.size()):
			tiles += path[i].distance_to(path[i - 1]) / TILE
		_sign_cache[key] = tiles / TILES_PER_MILE
	return _sign_cache[key]


## Lines on a town's signpost: the nearest known towns (or places out of town
## early on), with an arrow and the distance.
func signpost_lines(town_name: String) -> Array[String]:
	var t := town_by_name(town_name)
	var here := find_building(t.post)
	var targets: Array[TownBuilding] = []
	for other in known_towns():
		if other.name != town_name:
			targets.append(find_building(other.post))
	if town_name == HOME_NAME and GameState.has_outskirts:
		for place in ["Hollis Ranch", "Silver Creek Mine"]:
			targets.append(find_building(place))
	targets.sort_custom(func(a: TownBuilding, b: TownBuilding) -> bool: return miles_between(here, a) < miles_between(here, b))
	var lines: Array[String] = []
	for b in targets.slice(0, 4):
		var d := Vector2(b.door - here.door)
		var arrow := (">" if d.x > 0 else "<") if absf(d.x) >= absf(d.y) else ("v" if d.y > 0 else "^")
		var label: String = town_of(b) if town_of(b) != "" else b.name
		lines.append("%s %s  %d mi" % [arrow, label, maxi(1, roundi(miles_between(here, b)))])
	return lines


# --- Drawing ----------------------------------------------------------------

func _draw() -> void:
	# Beyond the edge of the map: unexplored land, drawn dark.
	draw_rect(Rect2(Vector2.ZERO, world_size()).grow(4000), Color("2a2118"))
	for c: Vector2i in _chunks:
		draw_texture(_chunks[c], Vector2(c * CHUNK * TILE))
	var far := _view_zoom < 0.9  # Zoomed out to see the outskirts.
	var line := maxf(2.0, 1.5 / _view_zoom)  # Keep outlines visible when zoomed out.
	_draw_property(far)
	_draw_headquarters(far)
	_draw_wires(far)
	for b in buildings:
		_draw_building(b, far)
	if not far:
		_draw_signposts()
	for b in area_overlay:
		draw_rect(b.world_rect().grow(2), Color(0.4, 0.9, 0.4, 0.25))
		draw_rect(b.world_rect().grow(2), Color(0.4, 0.9, 0.4, 0.9), false, line)
	if route_overlay.size() >= 2:
		var points := PackedVector2Array()
		for b in route_overlay:
			points.append(b.door_world())
		points.append(route_overlay[0].door_world())  # It's a loop.
		draw_polyline(points, Color(1, 0.6, 0.2, 0.8), line)
	for i in route_overlay.size():
		var p := route_overlay[i].door_world()
		var radius := 6.0 / minf(_view_zoom, 1.0)
		draw_circle(p, radius, Color("e0702a"))
		var label := str(i + 1)
		var fs := roundi(8.0 / minf(_view_zoom, 1.0))
		var w := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(_font, p + Vector2(-w / 2.0, fs * 0.375), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


## The building under the mouse and the selected order's pickup and drop-off.
func _draw_marks() -> void:
	var far := _view_zoom < 0.9
	var line := maxf(2.0, 1.5 / _view_zoom)
	if pickup_highlighted:
		_marks.draw_rect(pickup_highlighted.world_rect().grow(2), Color(0.55, 0.8, 1.0, 0.9), false, line)
	if highlighted:
		var a := 0.5 + 0.5 * sin(_pulse * 6.0)
		var grow := 2.0 if not far else 6.0
		_marks.draw_rect(highlighted.world_rect().grow(grow), Color(1, 0.85, 0.2, 0.6 + 0.4 * a), false, line)
	if hovered:
		_marks.draw_rect(hovered.world_rect().grow(1), Color.WHITE, false, 1.0 if not far else line)


func _draw_building(b: TownBuilding, far: bool) -> void:
	if b.station and not station_open(b):
		return
	var r := b.world_rect()
	# Soft shadow, then the building's pixel-art picture (see BuildingArt).
	draw_rect(Rect2(r.position + Vector2(3, 3), r.size), Color(0.16, 0.09, 0.05, 0.25))
	var lit := _was_night and GameState.open_all_night(b.name)
	draw_texture(BuildingArt.texture_for(b, lit, _door_side(b)), r.position)
	if _was_night and not lit and not far and not b.outskirts:
		_draw_label("Closed", Vector2(r.get_center().x, r.end.y - 9), 6)
	if b.landing:
		# A plank wharf with mooring posts and a stack of cotton bales.
		draw_rect(Rect2(r.position + Vector2(0, r.size.y - 4), Vector2(r.size.x, 4)), Color("4a3222"))
		for x in range(int(r.position.x) + 4, int(r.end.x), 16):
			draw_rect(Rect2(Vector2(x, r.position.y - 3), Vector2(3, 5)), Color("3a2a1a"))
		draw_rect(Rect2(r.get_center() + Vector2(-6, -3), Vector2(12, 6)), Color("efe4c4"))
	elif b.station:
		# A platform roof along the front, and a station clock.
		draw_rect(Rect2(r.position + Vector2(-3, 0), Vector2(r.size.x + 6, 4)), Color("4a3222"))
		var c := r.get_center() + Vector2(0, -1)
		draw_circle(c, 3.5, Color("efe4c4"))
		draw_line(c, c + Vector2(0, -2.5), Color("3a2a1a"), 1.0)
		draw_line(c, c + Vector2(2, 0), Color("3a2a1a"), 1.0)
	# Name label above the building. Zoomed out, only places out of town are named.
	if not far:
		_draw_label(b.name, Vector2(r.get_center().x, r.position.y - 3), 8)
	elif b.outskirts or b.station:
		_draw_label(b.name, Vector2(r.get_center().x, r.position.y - 4), roundi(13.0 / _view_zoom))


## Draws a label with a shadow, centred on `pos` (bottom of the text).
func _draw_label(text: String, pos: Vector2, font_size: int) -> void:
	var text_w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var p := Vector2(pos.x - text_w / 2.0, pos.y)
	var shadow := maxf(1.0, font_size / 8.0)
	draw_string(_font, p + Vector2(shadow, shadow), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, 0.6))
	draw_string(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("fff6df"))


func _door_side(b: TownBuilding) -> String:
	if b.door.y >= b.rect.end.y:
		return "south"
	if b.door.y < b.rect.position.y:
		return "north"
	if b.door.x >= b.rect.end.x:
		return "east"
	return "west"


## The plot of land and the old shack: a "For sale" sign until you buy them.
func _draw_property(far: bool) -> void:
	for key in PROPERTY_RECTS:
		if not GameState.property_available(key):
			continue
		var t: Rect2i = PROPERTY_RECTS[key]
		var r := Rect2(t.position * TILE, t.size * TILE)
		var owned := GameState.owns(key)
		var post := Color("6b4a2b")
		var label: String = GameState.PROPERTY[key].name + ("  (yours)" if owned else "  ·  For sale at the Bank")
		if key == "plot":
			# A rail fence around the plot.
			draw_rect(r, Color(1, 1, 1, 0.06))
			draw_rect(r, post, false, 2.0)
			for x in range(int(r.position.x), int(r.end.x) + 1, TILE * 2):
				draw_rect(Rect2(Vector2(x - 1, r.position.y - 2), Vector2(3, 4)), post)
				draw_rect(Rect2(Vector2(x - 1, r.end.y - 2), Vector2(3, 4)), post)
			_draw_plot_buildings(r, far)
		elif GameState.is_restored(key):
			# A tidy way station: fresh roof, lamp and a flag in the company colour.
			draw_rect(Rect2(r.position + Vector2(2, 2), r.size), Color(0, 0, 0, 0.25))
			draw_rect(r, Color("a08060"))
			draw_rect(Rect2(r.position, Vector2(r.size.x, 7)), Color("6b3a2a"))
			draw_rect(Rect2(r.position + Vector2(r.size.x / 2 - 3, r.size.y - 9), Vector2(6, 9)), Color("4a3020"))
			draw_rect(Rect2(r.position + Vector2(5, 12), Vector2(5, 5)), Color("ffd27a"))
			draw_rect(Rect2(r.end + Vector2(2, -26), Vector2(1, 26)), Color("4a3520"))
			draw_rect(Rect2(r.end + Vector2(3, -26), Vector2(8, 5)), GameState.company_paint())
			label = "%s  ·  way station" % GameState.PROPERTY[key].name
		else:
			# A leaning old building.
			draw_rect(Rect2(r.position + Vector2(2, 2), r.size), Color(0, 0, 0, 0.25))
			draw_rect(r, Color("7a6a55"))
			draw_rect(Rect2(r.position, Vector2(r.size.x, 6)), Color("4e4234"))
			draw_rect(Rect2(r.position + Vector2(r.size.x / 2 - 3, r.size.y - 8), Vector2(6, 8)), Color("3a3026"))
			draw_line(r.position + Vector2(4, 10), r.position + Vector2(14, 18), Color("4e4234"), 1.0)
			if GameState.construction.has("restore:" + key):
				_draw_scaffold(r)
				label = "%s  ·  being restored" % GameState.PROPERTY[key].name
		if not far:
			_draw_label(label, Vector2(r.get_center().x, r.position.y - 4), 7)
		elif owned:
			_draw_label(GameState.PROPERTY[key].name, Vector2(r.get_center().x, r.position.y - 4), roundi(11.0 / _view_zoom))


## Company buildings on the plot, side by side.
func _draw_plot_buildings(plot: Rect2, far: bool) -> void:
	for i in GameState.plot_buildings.size():
		var key: String = GameState.plot_buildings[i]
		var w := plot.size.x / 2.0
		var r := Rect2(plot.position + Vector2(i * w + 10, 14), Vector2(w - 20, plot.size.y - 30))
		var info: Dictionary = CompanyData.PLOT_BUILDINGS[key]
		var walls := {"stable": Color("6b4a2b"), "office": Color("4f6d8a"), "bunkhouse": Color("8a6440")}[key] as Color
		draw_rect(Rect2(r.position + Vector2(2, 2), r.size), Color(0, 0, 0, 0.25))
		draw_rect(r, walls)
		draw_rect(Rect2(r.position, Vector2(r.size.x, 7)), GameState.company_paint().darkened(0.2))
		draw_rect(Rect2(Vector2(r.get_center().x - 4, r.end.y - 10), Vector2(8, 10)), walls.darkened(0.55))
		if GameState.construction.has("plot:" + key):
			_draw_scaffold(r)
		if not far:
			var text: String = info.name + ("  (building)" if GameState.construction.has("plot:" + key) else "")
			_draw_label(text, Vector2(r.get_center().x, r.position.y - 3), 7)


## Milestone 9: the company headquarters in your home town, bigger at each level.
func _draw_headquarters(far: bool) -> void:
	if not GameState.has_territory:
		return
	var lot := Rect2(Vector2(RiverData.HQ_RECT.position * TILE), Vector2(RiverData.HQ_RECT.size * TILE))
	var level := GameState.hq_level
	var building := GameState.construction.has("hq:%d" % level)
	if level == 0:
		draw_rect(lot, Color(1, 1, 1, 0.05))
		draw_rect(lot, Color("6b4a2b"), false, 1.0)
		if not far:
			_draw_label("Headquarters lot  ·  Company menu (P)", Vector2(lot.get_center().x, lot.position.y - 3), 7)
		return
	var paint := GameState.company_paint()
	# Each level is wider and taller: a clapboard office, brick, a grand hall, then a clock tower.
	var widths := [0.45, 0.65, 0.85, 1.0]
	var heights := [0.55, 0.7, 0.85, 0.85]
	var w: float = lot.size.x * widths[level - 1]
	var h: float = lot.size.y * heights[level - 1]
	var r := Rect2(Vector2(lot.get_center().x - w / 2.0, lot.end.y - h), Vector2(w, h))
	var walls := [Color("a08060"), Color("9a4a34"), Color("b8ae94"), Color("c8bfa8")][level - 1] as Color
	draw_rect(Rect2(r.position + Vector2(3, 3), r.size), Color(0, 0, 0, 0.25))
	draw_rect(r, walls)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 8)), paint.darkened(0.25))
	# Windows in rows.
	var lit := _was_night
	for row in range(1, level + 1):
		var y := r.position.y + 10 + (row - 1) * 14
		if y + 8 > r.end.y - 12:
			break
		for x in range(int(r.position.x) + 8, int(r.end.x) - 8, 14):
			draw_rect(Rect2(Vector2(x, y), Vector2(6, 8)), Color("ffd27a") if lit else Color("8aa0b0"))
	draw_rect(Rect2(Vector2(r.get_center().x - 6, r.end.y - 14), Vector2(12, 14)), walls.darkened(0.55))
	if level >= 3:
		# Columns either side of the door.
		for dx in [-12, 9]:
			draw_rect(Rect2(Vector2(r.get_center().x + dx, r.end.y - 20), Vector2(3, 20)), Color("efe4c4"))
	if level >= 4:
		# A clock tower with the company flag.
		var tower := Rect2(Vector2(r.get_center().x - 9, r.position.y - 26), Vector2(18, 26))
		draw_rect(tower, walls.darkened(0.1))
		draw_circle(tower.get_center() + Vector2(0, -3), 5.0, Color("efe4c4"))
		draw_line(tower.get_center() + Vector2(0, -3), tower.get_center() + Vector2(0, -7), Color("3a2a1a"), 1.0)
		draw_rect(Rect2(Vector2(tower.get_center().x - 1, tower.position.y - 16), Vector2(2, 16)), Color("4a3520"))
		draw_rect(Rect2(Vector2(tower.get_center().x + 1, tower.position.y - 16), Vector2(12, 7)), paint)
	if building:
		_draw_scaffold(r)
	var info: Dictionary = RiverData.HQ_LEVELS[level - 1]
	var text: String = GameState.company_name + "  ·  " + str(info.name).to_lower() + ("  (building)" if building else "")
	if not far:
		_draw_label(text, Vector2(lot.get_center().x, r.position.y - (30 if level >= 4 else 4)), 8)


## Milestone 9: telegraph lines between towns, poles and wire.
func _draw_wires(far: bool) -> void:
	if GameState.wires.is_empty():
		return
	var pole := Color("4a3520")
	var wire := Color(0.15, 0.12, 0.1, 0.8)
	var lw := maxf(1.0, 1.2 / _view_zoom)
	for w in GameState.wires:
		var a := find_building(town_by_name(w.from).get("post", ""))
		var b := find_building(town_by_name(w.town).get("post", ""))
		if a == null or b == null:
			continue
		var p0 := a.world_rect().get_center() + Vector2(0, -a.world_rect().size.y)
		var p1 := b.world_rect().get_center() + Vector2(0, -b.world_rect().size.y)
		var done := GameState.is_wired(w.town)
		var length := p0.distance_to(p1)
		var step := 48.0 if not far else 96.0
		var n := maxi(1, floori(length / step))
		var built_to := 1.0
		if not done:
			var left := float(GameState.construction.get("wire:" + str(w.town), 0.0))
			built_to = clampf(1.0 - left / RiverData.WIRE_TIME, 0.0, 1.0)
		var prev := p0
		for i in range(1, n + 1):
			var f := float(i) / n
			if f > built_to + 0.001:
				break
			var p := p0.lerp(p1, f)
			draw_line(prev + Vector2(0, -6), p + Vector2(0, -6), wire, lw)
			draw_rect(Rect2(p + Vector2(-1, -8), Vector2(2, 10)), pole)
			draw_rect(Rect2(p + Vector2(-3, -8), Vector2(6, 1)), pole)
			prev = p


func _draw_scaffold(r: Rect2) -> void:
	var wood := Color("c49a62")
	for x in [r.position.x - 2, r.end.x + 1]:
		draw_rect(Rect2(Vector2(x, r.position.y - 4), Vector2(2, r.size.y + 4)), wood)
	draw_rect(Rect2(Vector2(r.position.x - 2, r.position.y + r.size.y / 2), Vector2(r.size.x + 5, 2)), wood)


## A wooden signpost at the edge of town with the nearest towns and miles.
func _draw_signposts() -> void:
	for sp in SIGNPOSTS:
		var t := town_by_name(sp[0])
		if not _unlocked(t.unlock) or not GameState.has_outskirts:
			continue
		var lines := signpost_lines(sp[0])
		if lines.is_empty():
			continue
		var base := Vector2((sp[1] as Vector2i) * TILE) + Vector2(TILE / 2.0, TILE)
		var fs := 7
		var row_h := 9.0
		var top := base.y - 6.0 - row_h * lines.size()
		draw_rect(Rect2(Vector2(base.x - 1, top), Vector2(2, base.y - top)), Color("4a3520"))  # post
		draw_rect(Rect2(Vector2(base.x - 2, base.y - 1), Vector2(4, 2)), Color(0, 0, 0, 0.3))
		for i in lines.size():
			var w := _font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 6.0
			var y := top + i * row_h
			var x := base.x - w / 2.0
			draw_rect(Rect2(Vector2(x, y), Vector2(w, row_h - 1)), Color("c49a62"))
			draw_rect(Rect2(Vector2(x, y + row_h - 2), Vector2(w, 1)), Color("6b4a2b"))
			draw_string(_font, Vector2(x + 3, y + 6.5), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("2e2014"))


## Drawn above the fog: town names with population on the zoomed-out map,
## and the road you're planning.
func _draw_overlay() -> void:
	var far := _view_zoom < 0.9
	if far:
		for t in known_towns():
			var r := Rect2(Vector2(t.origin * TILE), Vector2(t.size * TILE))
			var name_size := roundi(16.0 / _view_zoom)
			var pop_size := roundi(11.0 / _view_zoom)
			var at := Vector2(r.get_center().x, r.position.y - pop_size * 1.4)
			_draw_label_on(_overlay, t.name, at, name_size)
			var info := "pop. %d  ·  %s reputation" % [population(t), GameState.rep_tier_name(t.name).to_lower()]
			if GameState.has_branch(t.name):
				info += "  ·  branch"
			var rivals: Array[String] = []
			for key in GameState.rivals:
				if (GameState.rivals[key].offices as Dictionary).has(t.name):
					rivals.append(RailData.rival_name(key))
			if not rivals.is_empty():
				_draw_label_on(_overlay, "rival: " + ", ".join(rivals), at + Vector2(0, pop_size * 2.3), pop_size, Color("e8a890"))
			_draw_label_on(_overlay, info, at + Vector2(0, pop_size * 1.2), pop_size, Color("e8d8b0"))
	if road_points.is_empty():
		return
	var pts := road_points.duplicate()
	if road_hover.x >= 0 and (pts.is_empty() or pts[-1] != road_hover):
		pts.append(road_hover)
	var plan := plan_road(pts)
	var blocked := {}
	for tile in plan.blocked:
		blocked[tile] = true
	for tile: Vector2i in plan.tiles:
		var c := Color(1.0, 0.3, 0.25, 0.55) if blocked.has(tile) else Color(1.0, 0.85, 0.35, 0.45)
		_overlay.draw_rect(Rect2(Vector2(tile * TILE), Vector2(TILE, TILE)), c)
	var radius := 4.0 / minf(_view_zoom, 1.0)
	for p in road_points:
		_overlay.draw_circle(tile_to_world(p) + Vector2(TILE, TILE) * 0.5, radius, Color("e0702a"))


func _draw_label_on(item: CanvasItem, text: String, pos: Vector2, font_size: int, color := Color("fff6df")) -> void:
	var text_w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var p := Vector2(pos.x - text_w / 2.0, pos.y)
	var shadow := maxf(1.0, font_size / 8.0)
	item.draw_string(_font, p + Vector2(shadow, shadow), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, 0.7))
	item.draw_string(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func set_road_plan(points: Array[Vector2i], hover: Vector2i) -> void:
	road_points = points.duplicate()
	road_hover = hover
	_overlay.queue_redraw()
