class_name CompanyData
extends RefCounted
## Milestone 6, "Growing the company": the fixed data for company colours,
## courier traits, the skill tree, crafting, reputation, building on your
## land, old buildings to restore and branch offices. The changing state
## lives in GameState.

## Colours you can paint the company in (wagons, your courier's coat).
const COLORS := [
	["Post office blue", Color("2f5d8a")],
	["Barn red", Color("8a2f2a")],
	["Pine green", Color("2f5a3e")],
	["Saddle brown", Color("7a4e2e")],
	["Mustard", Color("b08a2a")],
	["Plum", Color("5e3a6e")],
	["Slate", Color("4a5560")],
	["Teal", Color("2f6a6a")],
]
## Little emblems painted on wagon sides.
const LOGOS := ["Initial", "Star", "Horseshoe", "Envelope"]
const DEFAULT_NAME := "Frontier Mail Co."
const MAX_NAME_LENGTH := 28

# --- Couriers -----------------------------------------------------------------

## Names for hired couriers. Nobody in the company shares a name.
const COURIER_NAMES := ["Eli", "Rosa", "Hank", "Mabel", "Wes", "Clara", "Amos", "Ines", "Jed",
	"Lottie", "Silas", "Nell", "Otis", "Pearl", "Rufus", "Tillie", "Virgil", "Ada", "Cyrus",
	"Etta", "Gus", "Hattie", "Lem", "Opal", "Abe", "Birdie", "Cal", "Dora", "Ezra", "Flora",
	"Josefa", "Tomas", "Wren", "Asa", "Bess", "Mose"]
const COURIER_COLORS := [Color("8a3a2f"), Color("3f7a4a"), Color("7a5a2f"), Color("6a4a8a"),
	Color("2f6a7a"), Color("8a6a2f"), Color("5a6a2f"), Color("7a2f5a"), Color("2f4a8a")]

## Small traits every hired courier has one of.
const TRAITS := {
	"fast_walker": {"name": "Fast walker", "blurb": "15% faster on foot."},
	"good_rider": {"name": "Good rider", "blurb": "10% faster on horseback, and the horse gets hungry a quarter slower."},
	"careful": {"name": "Careful with parcels", "blurb": "Heavy parcels slow them 40% less (and fragile parcels, when they come)."},
	"teamster": {"name": "Born teamster", "blurb": "Drives the wagon 12% faster."},
	"thrifty": {"name": "Thrifty", "blurb": "Works for $1 a minute less."},
	"brave": {"name": "Steady nerves", "blurb": "Bandits pick on them half as often."},
	"scout": {"name": "Keen-eyed scout", "blurb": "Clears the fog much further around them."},
	"strong_back": {"name": "Strong back", "blurb": "Carries an 8 LS bag instead of 6 LS."},
	"chatty": {"name": "Chatty", "blurb": "Lingers at every stop, but folks love them: deliveries earn 50% more reputation."},
}
const TRAIT_SPEED_FAST_WALKER := 1.15
const TRAIT_SPEED_GOOD_RIDER := 1.1
const TRAIT_HUNGER_GOOD_RIDER := 0.75
const TRAIT_LOAD_CAREFUL := 0.6
const TRAIT_SPEED_TEAMSTER := 1.12
const TRAIT_FOG_SCOUT := 4.0
const TRAIT_BAG_STRONG_BACK := 8
const TRAIT_DWELL_CHATTY := 3.0
const TRAIT_REP_CHATTY := 1.5

# --- Skill tree for your own courier ----------------------------------------------

## Experience your own courier needs for each skill point.
const XP_PER_POINT := 20
## Skills: the first one is the old courier menu unlock. Each needs the one
## named in "needs". "branch" is the column it's shown in.
const SKILLS := {
	"modes": {"name": "Work on your own", "cost": 1, "needs": "", "branch": "",
		"blurb": "Automatic mode, drawn routes, pickup areas and timetables for your own courier. Or pay $%d instead of a point."},
	"quick_step": {"name": "Quick step", "cost": 1, "needs": "modes", "branch": "On foot",
		"blurb": "10% faster on foot."},
	"trail_hardened": {"name": "Trail hardened", "cost": 2, "needs": "quick_step", "branch": "On foot",
		"blurb": "Rough ground, fords, sand and the pass slow you a third less."},
	"pack_mule": {"name": "Pack mule", "cost": 3, "needs": "trail_hardened", "branch": "On foot",
		"blurb": "+3 LS in any bag or the hand cart."},
	"horse_sense": {"name": "Horse sense", "cost": 1, "needs": "modes", "branch": "In the saddle",
		"blurb": "Your horse gets hungry 30% slower."},
	"light_rider": {"name": "Light rider", "cost": 2, "needs": "horse_sense", "branch": "In the saddle",
		"blurb": "10% faster on horseback."},
	"wagon_master": {"name": "Wagon master", "cost": 3, "needs": "light_rider", "branch": "In the saddle",
		"blurb": "The wagon goes 10% faster when you drive it."},
	"sharp_eye": {"name": "Sharp eye", "cost": 1, "needs": "modes", "branch": "Business",
		"blurb": "Deliveries your own courier makes pay 10% more."},
	"smooth_talker": {"name": "Smooth talker", "cost": 2, "needs": "sharp_eye", "branch": "Business",
		"blurb": "Every town's reputation rises 50% faster."},
	"well_connected": {"name": "Well connected", "cost": 3, "needs": "smooth_talker", "branch": "Business",
		"blurb": "One more contract can run at a time (4 instead of 3)."},
}
const SKILL_BRANCHES := ["On foot", "In the saddle", "Business"]

# --- Crafting -----------------------------------------------------------------

## Materials you collect from certain places on deliveries there or from there.
const MATERIALS := {
	"leather": {"name": "Leather", "from": "ranches and liveries"},
	"canvas": {"name": "Canvas", "from": "farms and mills"},
	"silver": {"name": "Silver fittings", "from": "the mine, the assay office and the smelter"},
}
## Which places hand over which material.
const MATERIAL_SOURCES := {
	"Hollis Ranch": "leather", "Livery": "leather", "Mesa Livery": "leather", "Stable": "leather",
	"Carver Farm": "canvas", "Ostrander Farm": "canvas", "Pruitt Farm": "canvas",
	"Juniper Mill": "canvas", "Grange Hall": "canvas", "Feed & Seed": "canvas",
	"Silver Creek Mine": "silver", "Assay Office": "silver", "Smelter": "silver",
}
## Company-wide things crafted at the General Store's bench. Bags are in GameState.BAGS.
const RECIPES := {
	"saddlebags": {"name": "Big saddlebags", "cost": {"leather": 5, "canvas": 2},
		"blurb": "Every horse carries 30 LS instead of 20 LS."},
	"hired_bags": {"name": "Sturdy bags for hired couriers", "cost": {"canvas": 6, "leather": 3},
		"blurb": "Hired couriers carry 3 LS more."},
	"wagon_tarp": {"name": "Oiled wagon tarp", "cost": {"canvas": 8, "silver": 2},
		"blurb": "The cargo wagon holds 75 LS instead of 60 LS."},
}

# --- Reputation -----------------------------------------------------------------

const REP_START := 50.0
## [from, name, pay multiplier]
const REP_TIERS := [[0.0, "Poor", 0.9], [30.0, "Fair", 1.0], [60.0, "Good", 1.1], [80.0, "Excellent", 1.2]]
const REP_DELIVERY := 1.0  ## Into the town it's delivered to (out-of-town orders).
const REP_LOCAL_DELIVERY := 0.4  ## Within one town.
const REP_PICKUP := 0.5  ## The town it came from, if different.
const REP_TELEGRAM_ON_TIME := 2.0
const REP_CONTRACT_SHIPMENT := 1.5
const REP_CONTRACT_DONE := 5.0
const REP_TELEGRAM_LATE := -3.0
const REP_TELEGRAM_MISSED := -2.0
const REP_STRIKE := -4.0
const REP_CONTRACT_LOST := -8.0
const REP_ROBBED_ITEM := -2.0
const REP_ORDER_GAVE_UP := -1.0
const REP_BRANCH_OPENED := 5.0
## Orders nobody takes for this long (in-game seconds) are sent another way.
const ORDER_PATIENCE := 600.0

# --- Land and buildings -------------------------------------------------------------

## What you can build on the plot of land. It has room for PLOT_ROOM of them.
const PLOT_ROOM := 2
const PLOT_BUILDINGS := {
	"stable": {"name": "Company stable", "price": 800, "time": 60.0,
		"blurb": "Three more horse stalls, and a hay loft that holds 10 more sacks of feed."},
	"office": {"name": "Company office", "price": 1200, "time": 90.0,
		"blurb": "Room for 2 more hired couriers in town, and 2 more orders on the board."},
	"bunkhouse": {"name": "Bunkhouse", "price": 900, "time": 60.0,
		"blurb": "Hired couriers sleep here, so their wages drop by $1 a minute."},
}
const STABLE_EXTRA_STALLS := 3
const STABLE_EXTRA_FEED := 10
const OFFICE_EXTRA_HIRES := 2
const OFFICE_EXTRA_ORDERS := 2
const BUNKHOUSE_WAGE_CUT := 1

## Old buildings around the territory. Buy them at the Bank, then restore them
## into way stations. "needs" is the part of the map that must be open.
## The shack was already for sale (GameState.PROPERTY).
const OLD_BUILDINGS := {
	"shack": {"restore": 350, "time": 45.0},
	"relay": {"name": "Old relay station", "price": 250, "restore": 500, "time": 60.0, "needs": "territory",
		"rect": Rect2i(150, 153, 3, 3), "blurb": "A stage relay station at the foot of Granite Pass, empty for years."},
	"mission": {"name": "Old mission", "price": 300, "restore": 650, "time": 75.0, "needs": "territory",
		"rect": Rect2i(78, 170, 3, 3), "blurb": "Adobe walls on the road from Juniper Flats to Red Mesa."},
	"trading_post": {"name": "Burned-out trading post", "price": 300, "restore": 700, "time": 75.0, "needs": "territory",
		"rect": Rect2i(300, 196, 3, 3), "blurb": "What's left of a trading post on the long road to Fort Halloway."},
}
## A restored way station feeds passing horses and keeps bandits away.
const WAY_STATION_FEED_RADIUS := 5.0  ## Tiles.
const WAY_STATION_SAFE_RADIUS := 14.0  ## Tiles. No robberies this close.
const WAY_STATION_FEED_COOLDOWN := 60.0

# --- Branch offices ---------------------------------------------------------------

## Price to open a branch in each town (not your home town).
const BRANCHES := {
	"Copper Springs": 1200,
	"Juniper Flats": 1400,
	"Red Mesa": 1600,
	"Fort Halloway": 1800,
	"Cottonwood": 1500,
	"Port Ransome": 2200,
}
const BRANCH_MAX_COURIERS := 2
const BRANCH_ORDER_INTERVAL := 6.0
const BRANCH_BASE_ORDERS := 3
const BRANCH_ORDERS_PER_COURIER := 2


static func color(index: int) -> Color:
	return COLORS[clampi(index, 0, COLORS.size() - 1)][1]


static func rep_tier(rep: float) -> Array:
	var tier: Array = REP_TIERS[0]
	for t in REP_TIERS:
		if rep >= t[0]:
			tier = t
	return tier


static func trait_name(key: String) -> String:
	return TRAITS[key].name if TRAITS.has(key) else ""


static func cost_text(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for m in cost:
		parts.append("%d %s" % [cost[m], MATERIALS[m].name.to_lower()])
	return ", ".join(parts)
