class_name RiverData
extends RefCounted
## Milestone 9 numbers in one place: the river and its steamboats, the coast,
## telegraph lines, government mail contracts, imported goods and the company
## headquarters. Tweak the game here. Names are placeholders.

# --- Unlock -----------------------------------------------------------------------------

## The river and the coast open once the railroad is running and your couriers
## have made this many deliveries into Juniper Flats, Red Mesa and Fort Halloway.
const UNLOCK_DELIVERIES := 60

# --- The river ----------------------------------------------------------------------------

const RIVER_NAME := "Muddy Fork"
const PACKET_COMPANY := "Muddy Fork Packet Company"
## The river's course, in tiles, from where it comes in at the south edge of
## the map to the sea. It is RIVER_WIDTH tiles wide below each point.
const RIVER := [
	Vector2i(100, 262), Vector2i(118, 236), Vector2i(160, 226), Vector2i(220, 232), Vector2i(280, 228),
	Vector2i(340, 232), Vector2i(400, 232), Vector2i(450, 222), Vector2i(500, 214), Vector2i(540, 214),
]
const RIVER_WIDTH := 4
## The coast: open sea from about this column east (it wiggles a little).
const COAST_X := 514

## The steamboats' course, in tiles: down the middle of the river from Mesa
## Landing to the sea, then down the coast to the wharf at Port Ransome.
const BOAT_PATH := [
	Vector2i(146, 229), Vector2i(160, 227), Vector2i(220, 233), Vector2i(280, 229), Vector2i(340, 233),
	Vector2i(400, 233), Vector2i(450, 223), Vector2i(500, 215), Vector2i(520, 216), Vector2i(522, 229),
	Vector2i(515, 229),
]
## Landings along the river, in boat order: name, town, rect (tiles), door side.
const LANDINGS := [
	{"name": "Mesa Landing", "town": "Red Mesa", "rect": Rect2i(144, 222, 6, 3), "door": "north"},
	{"name": "Cottonwood Landing", "town": "Cottonwood", "rect": Rect2i(287, 236, 6, 2), "door": "south"},
	{"name": "Port Wharf", "town": "Port Ransome", "rect": Rect2i(508, 227, 5, 4), "door": "west"},
]
const LANDING_COLOR := "6a5a44"

## Steamboats are slower than trains but carry more for less.
const BOAT_SPEED := 7.0  ## Tiles per second.
const DWELL := 8.0  ## Seconds a boat waits at each landing.
## Boats leave both ends of the river at these hours, by season. In late
## summer (the last LOW_WATER_DAYS days of summer) the river runs low and only
## a couple of boats go; in winter ice keeps them in port most of the day.
const DEPARTURES := {
	"Spring": [6, 9, 12, 15, 18],
	"Summer": [6, 10, 14, 18],
	"Autumn": [6, 10, 14, 18],
	"Winter": [9, 15],
}
const LOW_WATER_DEPARTURES := [8, 14]
const LOW_WATER_DAYS := 2
## A steamboat costs less than a train: a share of what the order pays.
const FEE_SHARE := 0.18
const FREIGHT_FEE_SHARE := 0.2
const MIN_FEE := 2
## Your own cabin on every steamboat: fees drop by this much.
const CABIN_PRICE := 1200
const CABIN_FEE_MULT := 0.5

# --- Crossings ------------------------------------------------------------------------------

## Where roads meet the river. A ferry takes anyone across for a fee; a ford
## is free but slow, closed at high water (spring) and quick at low water.
## Either can be replaced by a bridge you pay for.
const CROSSINGS := {
	"ferry": {"name": "Cottonwood Ferry", "kind": "ferry", "bridge": 1800, "time": 120.0,
		"blurb": "The road from the Red Mesa-Fort Halloway road south to Cottonwood."},
	"ford": {"name": "Long Ford", "kind": "ford", "bridge": 2400, "time": 150.0,
		"blurb": "The coast road from Fort Halloway down to Port Ransome."},
}
const FERRY_FEE := 2  ## On foot or on horseback.
const FERRY_FEE_WAGON := 5
const FERRY_SPEED := 0.3  ## Waiting for the ferry and poling across.
const FORD_SPEED := 0.3
const FORD_SPEED_LOW_WATER := 0.8
const FORD_WAGON := 0.25

# --- New towns ------------------------------------------------------------------------------

## Built like TownMap.TERRITORY_TOWNS. They open with the river and the coast.
const TOWNS := [
	{"name": "Cottonwood", "origin": Vector2i(296, 238), "size": Vector2i(36, 20), "pop": 150,
		"post": "Cottonwood Post Office", "store": "Cottonwood Store", "hotel": "Cottonwood Hotel",
		"buildings": [
			["Cottonwood Post Office", 2, 5, "north", "4f6d8a"], ["Cottonwood Store", 8, 5, "north", "9c6b3f"],
			["Cottonwood Hotel", 14, 6, "north", "8b5a3c"], ["Cotton Gin", 26, 7, "north", "8a7a5a"],
			["Boatyard", 2, 6, "south", "6a5034"], ["Pike House", 10, 4, "south", "a0784e"],
			["Lomax House", 16, 4, "south", "93704a"], ["River Saloon", 26, 6, "south", "7a3e2e"]]},
	{"name": "Port Ransome", "origin": Vector2i(462, 226), "size": Vector2i(44, 22), "pop": 820,
		"post": "Port Post Office", "store": "Ship Chandler", "hotel": "Seaview Hotel",
		"buildings": [
			["Port Post Office", 2, 5, "north", "4f6d8a"], ["Ship Chandler", 8, 6, "north", "9c6b3f"],
			["Seaview Hotel", 15, 6, "north", "8b5a3c"], ["Customs House", 26, 6, "north", "b8ae94"],
			["Harbor Saloon", 33, 6, "north", "7a3e2e"],
			["Warehouse Row", 2, 8, "south", "7a5a3a"], ["Shipping Office", 12, 6, "south", "5a6a7a"],
			["Port Bank", 19, 5, "south", "6e6e6e"], ["Merriweather House", 26, 4, "south", "a0784e"],
			["Lighthouse Keeper", 33, 5, "south", "d8cfb8"]]},
]
## Roads of the river country. Where they meet the river they become the
## crossing named.
const ROADS := [
	{"points": [Vector2i(318, 200), Vector2i(318, 248)], "crossing": "ferry"},
	{"points": [Vector2i(393, 54), Vector2i(428, 60), Vector2i(436, 150), Vector2i(440, 210), Vector2i(444, 236), Vector2i(462, 237)], "crossing": "ford"},
	{"points": [Vector2i(330, 248), Vector2i(400, 250), Vector2i(444, 237)], "crossing": ""},
]
const SIGNPOSTS := [["Cottonwood", Vector2i(320, 236)], ["Port Ransome", Vector2i(460, 234)]]

# --- Imported goods ------------------------------------------------------------------------

## Ships come in to Port Ransome at these hours. Each brings a few crates of
## imported goods for stores around the territory.
const SHIP_HOURS := [7, 15]
const SHIP_IN_PORT := 2.0  ## Hours a ship stays at the wharf.
const IMPORTS_PER_SHIP := Vector2i(2, 3)
const IMPORT_FROM := "Customs House"
const IMPORT_TO := ["General Store", "Springs Store", "Juniper Store", "Mesa Store", "Sutler's Store", "Cottonwood Store", "Quartermaster", "Assay Office"]
const IMPORT_PAY_MULT := 2.2  ## Imported goods are worth a lot more.
const SECTION_IMPORTS := "Imported goods  (Port Ransome)"

# --- Telegraph lines ------------------------------------------------------------------------

## A line runs from the nearest town already on the wire (your home town's
## Telegraph Office to begin with). Priced by the mile.
const WIRE_BASE := 150
const WIRE_PER_MILE := 45
const WIRE_TIME := 120.0  ## Seconds to string the line.
## Towns on the wire send more work your way, wait longer for a courier, and
## send telegrams of their own.
const WIRED_ORDER_WEIGHT := 2.0
const WIRED_PATIENCE := 1.5
const WIRED_TELEGRAM_WEIGHT := 0.8  ## Extra telegram chance, per wired town.

# --- Government mail contracts ------------------------------------------------------------

## The biggest prize in the game. Each needs a telegraph line to every town on
## the route and Good reputation (60+) in each.
const GOV_REP := 60.0
const GOV_CONTRACTS := {
	"territorial": {"title": "Territorial Mail Route", "pickup": "Post Office", "destination": "Fort Post Office",
		"towns": ["Cedar Bend", "Fort Halloway"], "runs": 10, "pay": 150, "bonus": 2500, "interval": 360.0,
		"blurb": "Sacks of territorial mail from Cedar Bend to the Fort, twice a day."},
	"southern": {"title": "Southern Mail Route", "pickup": "Juniper Post Office", "destination": "Mesa Post Office",
		"towns": ["Juniper Flats", "Red Mesa"], "runs": 10, "pay": 120, "bonus": 2000, "interval": 300.0,
		"blurb": "The southern towns' mail, Juniper Flats to Red Mesa."},
	"army": {"title": "Army Dispatches", "pickup": "Paymaster", "destination": "Customs House",
		"towns": ["Fort Halloway", "Port Ransome"], "runs": 8, "pay": 220, "bonus": 3500, "interval": 360.0, "size": "valuable",
		"blurb": "Sealed army strongboxes from the Fort's Paymaster to the Customs House on the coast. Horse or cargo wagon."},
	"coast": {"title": "Coast Mail Contract", "pickup": "Post Office", "destination": "Port Post Office",
		"towns": ["Cedar Bend", "Port Ransome"], "runs": 8, "pay": 300, "bonus": 5000, "interval": 420.0,
		"blurb": "The territory's mail to the sea and the ships back East."},
}
const GOV_ORDER := ["territorial", "southern", "army", "coast"]
const GOV_MAX_STRIKES := 3
const REP_GOV_SHIPMENT := 1.5
const REP_GOV_DONE := 10.0

# --- Company headquarters ----------------------------------------------------------------

## A building in your home town that grows with the company.
const HQ_RECT := Rect2i(105, 45, 9, 6)
const HQ_LEVELS := [
	{"name": "Company headquarters", "price": 2000, "time": 90.0, "deliveries": 200, "branches": 0, "wires": 0, "gov": 0,
		"perk": "2 more orders on the board, and room for 1 more courier at home.", "orders": 2, "hires": 1},
	{"name": "Brick headquarters", "price": 4000, "time": 120.0, "deliveries": 400, "branches": 1, "wires": 1, "gov": 0,
		"perk": "Hired couriers and guards cost 10% less.", "wages": 0.9},
	{"name": "Grand headquarters", "price": 7500, "time": 150.0, "deliveries": 700, "branches": 2, "wires": 3, "gov": 0,
		"perk": "Reputation grows 25% faster in every town.", "rep": 1.25},
	{"name": "Territorial headquarters", "price": 12000, "time": 180.0, "deliveries": 1000, "branches": 3, "wires": 5, "gov": 1,
		"perk": "Every delivery pays 10% more.", "pay": 1.1},
]


static func landing_in(town: String) -> Dictionary:
	for l in LANDINGS:
		if l.town == town:
			return l
	return {}


static func town_data(town: String) -> Dictionary:
	for t in TOWNS:
		if t.name == town:
			return t
	return {}


## Tile y of the river's top bank at column x (or -1 off its course).
static func river_y(x: float) -> float:
	for i in range(1, RIVER.size()):
		var a: Vector2i = RIVER[i - 1]
		var b: Vector2i = RIVER[i]
		if x >= minf(a.x, b.x) and x <= maxf(a.x, b.x) and a.x != b.x:
			return lerpf(a.y, b.y, (x - a.x) / float(b.x - a.x))
	return -1.0
