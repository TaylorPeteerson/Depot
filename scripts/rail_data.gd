class_name RailData
extends RefCounted
## Milestone 8 numbers in one place: the railroad, rival companies and the
## morning newspaper. Tweak the game here.

# --- The railroad -------------------------------------------------------------------

## The railroad comes once your couriers have made this many deliveries into
## the territory towns (Juniper Flats, Red Mesa and Fort Halloway).
const UNLOCK_DELIVERIES := 25
const UNLOCK_TOWNS := ["Juniper Flats", "Red Mesa", "Fort Halloway"]
const LINE_NAME := "Territorial Line"
const RAILROAD_NAME := "Territorial Railroad"

## The track, in tiles, from the Cedar Bend end to the Juniper Flats end. It runs
## east past Copper Springs, straight over the alkali flats to Fort Halloway,
## south past the mountains, then west through Red Mesa to Juniper Flats.
const TRACK := [
	Vector2i(120, 47), Vector2i(222, 47), Vector2i(232, 37), Vector2i(344, 37), Vector2i(350, 43),
	Vector2i(350, 205), Vector2i(172, 205), Vector2i(164, 197), Vector2i(64, 197), Vector2i(40, 185),
	Vector2i(6, 185),
]
## Depots along the line, in track order: name, town, rect (tiles), door side.
const STATIONS := [
	{"name": "Cedar Bend Depot", "town": "Cedar Bend", "rect": Rect2i(128, 49, 7, 3), "door": "south"},
	{"name": "Springs Depot", "town": "Copper Springs", "rect": Rect2i(256, 39, 7, 3), "door": "south"},
	{"name": "Fort Depot", "town": "Fort Halloway", "rect": Rect2i(342, 48, 6, 4), "door": "east"},
	{"name": "Mesa Depot", "town": "Red Mesa", "rect": Rect2i(146, 192, 7, 3), "door": "north"},
	{"name": "Juniper Depot", "town": "Juniper Flats", "rect": Rect2i(16, 179, 7, 3), "door": "north"},
]
const STATION_COLOR := "7a5236"

## Trains leave each end of the line at these hours, every day.
const DEPARTURES := [6, 8, 10, 12, 14, 16, 18, 20]
const TRAIN_SPEED := 12.0  ## Tiles per second: about three times a good horse.
const DWELL := 5.0  ## Seconds a train waits at each depot along the way.
const CARS := 4  ## Behind the engine and tender: mail car, two freight cars, a coach.

## Sending an order by rail costs a share of what it pays (freight a bit more).
const FEE_SHARE := 0.25
const FREIGHT_FEE_SHARE := 0.3
const MIN_FEE := 2
## Your own mail car on every train: fees are halved.
const MAIL_CAR_PRICE := 1500
const MAIL_CAR_FEE_MULT := 0.5
## Couriers working on their own only send orders by rail when the trip is at
## least this long (in tiles along the trails), and the train gets it there in
## this share of the time it would take them to carry it all the way.
const AUTO_MIN_TILES := 80
const AUTO_RAIL_MARGIN := 0.75

## Orders that come off the trains at the depots (or go out on them).
const RAIL_ORDER_WEIGHT := 1.1  ## How often, compared to other kinds of order.
const RAIL_ORDER_BONUS := 4  ## Express goods: extra pay on top of the distance.
const RAIL_OUTBOUND_CHANCE := 0.3  ## Share that go from a building to the depot.
const RAIL_FREIGHT_CHANCE := 0.25

# --- Rival companies ----------------------------------------------------------------

## Rivals set up shop when the railroad comes. Each has offices in a few towns;
## the number is how strong the office starts (0-100).
const RIVALS := {
	"halloway": {"name": "Halloway Express", "color": "a83a32",
		"offices": {"Fort Halloway": 70.0, "Copper Springs": 55.0},
		"blurb": "Army contracts and fast riders out of the Fort."},
	"mesa": {"name": "Mesa Freight & Mail", "color": "4a7a3a",
		"offices": {"Red Mesa": 65.0, "Juniper Flats": 55.0},
		"blurb": "Mule trains and cheap rates in the south."},
	"pioneer": {"name": "Pioneer Post Co.", "color": "3a5a8a",
		"offices": {"Cedar Bend": 45.0, "Red Mesa": 50.0},
		"blurb": "Old hands from back East, looking for a foothold."},
}
const RIVAL_TICK := 60.0  ## Seconds between rival updates (2 in-game hours).
## Each update, an office loses strength for every delivery you made into its
## town and for your reputation there over 50, and gains a little back on its own.
const RIVAL_LOSS_PER_DELIVERY := 0.7
const RIVAL_LOSS_PER_REP := 0.1
const RIVAL_LOSS_BRANCH := 1.5  ## You have a branch office in that town.
const RIVAL_RECOVERY := 2.0
const RIVAL_MAX_CHANGE := 10.0
const RIVAL_MIN := 5.0
const RIVAL_MAX := 100.0
## Under this strength an office is struggling and can be bought out.
const RIVAL_STRUGGLING := 35.0
const BUYOUT_BASE := 400
const BUYOUT_PER_STRENGTH := 20
const BUYOUT_REP := 10.0
## Orders waiting longer than this in a rival's town may be taken by the rival.
const SNATCH_AFTER := 120.0
const SNATCH_CHANCE := 0.06  ## Per 5 s check, times the office strength / 100.
const SNATCH_REP := -0.5
const CONTRACT_STEAL_CHANCE := 0.25  ## Per update, times strength / 100, per open offer.

# --- The newspaper ------------------------------------------------------------------

const PAPER_NAME := "The Frontier Gazette"
const PAPERS_KEPT := 7
const NEWS_KEPT := 60


static func rival_name(key: String) -> String:
	return str(RIVALS[key].name) if RIVALS.has(key) else key


static func station_named(station_name: String) -> Dictionary:
	for s in STATIONS:
		if s.name == station_name:
			return s
	return {}


static func station_in(town: String) -> Dictionary:
	for s in STATIONS:
		if s.town == town:
			return s
	return {}


static func buyout_price(strength: float) -> int:
	return BUYOUT_BASE + roundi(strength) * BUYOUT_PER_STRENGTH
