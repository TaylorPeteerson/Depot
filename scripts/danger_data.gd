class_name DangerData
extends RefCounted
## Milestone 7, "Dangers and variety": the fixed data for seasons, weather,
## bandit gangs, guards, insurance, difficulty, special parcels, valuables
## and wild animals. The changing state lives in GameState.

# --- Seasons ------------------------------------------------------------------

## Each season lasts this many in-game days (a day is 12 minutes at 1x).
const DAYS_PER_SEASON := 4
const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]
const SEASON_BLURBS := {
	"Spring": "Mud season: trails, grass and fields are soft and slow out of town, wagons most of all.",
	"Summer": "Long dry days. Dust storms and heat waves out on the flats.",
	"Autumn": "Harvest time: farms and mills ship more freight.",
	"Winter": "Snow and cold: everyone is slower out of town, and horses get hungry faster.",
}
## Spring mud: speed on these grounds out of town (walkers and riders / wagons).
const MUD_GROUND := [TownMap.Terrain.TRAIL, TownMap.Terrain.GRASS, TownMap.Terrain.FIELD]
const MUD_FACTOR := 0.85
const MUD_FACTOR_WAGON := 0.7
const WINTER_FACTOR := 0.9
const WINTER_HUNGER := 1.25
const AUTUMN_FREIGHT := 1.6  ## Freight turns up this much more often.

# --- Weather -------------------------------------------------------------------

## Weather changes twice a day, at 6 AM and 6 PM.
## speed: travel speed out of town (half the effect inside towns).
## closes: terrain that's nearly impassable while it lasts ("ford" floods, "pass" snowed in).
## robbery: bandits ride out less in bad weather. hunger: horses tire faster.
## sight: how far couriers see (fog), as a share.
const WEATHER := {
	"clear": {"name": "Clear", "speed": 1.0, "robbery": 1.0},
	"cloudy": {"name": "Cloudy", "speed": 1.0, "robbery": 1.0},
	"rain": {"name": "Rain", "speed": 0.9, "robbery": 0.8,
		"blurb": "Rain: travel out of town is a little slower."},
	"storm": {"name": "Thunderstorm", "speed": 0.75, "robbery": 0.5, "closes": ["ford"],
		"blurb": "Thunderstorm: the creek is in flood, so the fords are nearly impassable. Bridges are fine."},
	"dust": {"name": "Dust storm", "speed": 0.7, "robbery": 0.5, "sight": 0.5,
		"blurb": "Dust storm: slow going, and couriers can't see far."},
	"heat": {"name": "Heat wave", "speed": 0.95, "robbery": 0.8, "hunger": 1.5,
		"blurb": "Heat wave: horses tire and get hungry faster."},
	"snow": {"name": "Snow", "speed": 0.8, "robbery": 0.7, "closes": ["pass_wagon"],
		"blurb": "Snow: slow going, and no wagon gets over Granite Pass."},
	"blizzard": {"name": "Blizzard", "speed": 0.55, "robbery": 0.3, "closes": ["pass", "pass_wagon"], "hunger": 1.3, "sight": 0.5,
		"blurb": "Blizzard: Granite Pass is snowed in, and everyone crawls."},
}
## How likely each kind of weather is in each season.
const SEASON_WEATHER := {
	"Spring": {"clear": 3, "cloudy": 2, "rain": 4, "storm": 2},
	"Summer": {"clear": 5, "cloudy": 1, "rain": 1, "storm": 1, "dust": 2, "heat": 2},
	"Autumn": {"clear": 4, "cloudy": 3, "rain": 2, "storm": 1, "dust": 1},
	"Winter": {"clear": 2, "cloudy": 3, "rain": 1, "snow": 4, "blizzard": 1},
}
## Speed on a closed stretch (a flooded ford, a snowed-in pass). Paths avoid it.
const CLOSED_FACTOR := 0.12
## Periods of weather the Telegraph Office forecasts (now plus the next ones).
const FORECAST_PERIODS := 4

# --- Bandit gangs ----------------------------------------------------------------

## Gangs that work their own stretch of country. Centre and radius in tiles.
## Out there robberies are much likelier; away from every gang, rarer.
const GANGS := {
	"creek_boys": {"hideout": Vector2i(30, 30), "name": "The Creek Boys", "center": Vector2i(40, 38), "radius": 22, "needs": "outskirts",
		"where": "the west trail and the hills by the mine", "bounty": 60},
	"rustlers": {"hideout": Vector2i(150, 22), "name": "Hollis Rustlers", "center": Vector2i(158, 28), "radius": 18, "needs": "outskirts",
		"where": "the north-east trail to Hollis Ranch", "bounty": 50},
	"stage_gang": {"hideout": Vector2i(212, 82), "name": "Stage Road Gang", "center": Vector2i(205, 70), "radius": 20, "needs": "springs",
		"where": "the stage road to Copper Springs", "bounty": 80},
	"pass_riders": {"hideout": Vector2i(124, 126), "name": "Granite Pass Riders", "center": Vector2i(115, 135), "radius": 26, "needs": "territory",
		"where": "Granite Pass and the road south", "bounty": 120},
	"alkali_gang": {"hideout": Vector2i(330, 24), "name": "Alkali Gang", "center": Vector2i(322, 36), "radius": 30, "needs": "territory",
		"where": "the north road and the alkali flats", "bounty": 140},
	"border_riders": {"hideout": Vector2i(262, 210), "name": "Border Riders", "center": Vector2i(270, 198), "radius": 32, "needs": "territory",
		"where": "the long south road to Fort Halloway", "bounty": 150},
	# Milestone 9: the coast road.
	"wreckers": {"hideout": Vector2i(452, 150), "name": "Coast Road Wreckers", "center": Vector2i(438, 150), "radius": 34, "needs": "coast",
		"where": "the coast road from the Fort down to the Long Ford", "bounty": 180},
}
const IN_GANG_AREA := 2.5  ## Robbery chance inside a gang's stretch...
const OUTSIDE_GANG_AREA := 0.4  ## ...and away from all of them.
## After you report a robbery, the Sheriff patrols that gang's stretch for a while.
const PATROL_TIME := 720.0  ## One in-game day.
const PATROL_FACTOR := 0.3
## Reward for reporting a robbery: a base plus a share of what was lost.
const REPORT_REWARD_BASE := 10
const REPORT_REWARD_SHARE := 0.1
const REPORT_REWARD_MAX := 75

## Hideouts and posses: after this many reported robberies the Sheriff finds
## a gang's hideout. A posse costs the bounty times POSSE_PRICE_MULT, rides
## out for POSSE_TIME seconds, and you collect the bounty when it's done.
## The gang's stretch is quiet for GANG_GONE_TIME (3 in-game days).
const HIDEOUT_REPORTS := 2
const POSSE_PRICE_MULT := 2
const POSSE_TIME := 90.0
const GANG_GONE_TIME := 2160.0

# --- Night travel -------------------------------------------------------------------

## Out of town at night: slower without lanterns, and bandits are bolder.
const NIGHT_FACTOR := 0.8
const NIGHT_LANTERN_FACTOR := 1.0
const NIGHT_ROBBERY := 1.6
const LANTERNS_PRICE := 40  ## General Store: lanterns for every courier.

# --- Territory events -----------------------------------------------------------------

## Something happens about this often (in-game seconds), at random.
const EVENT_INTERVAL := 420.0
const EVENT_CHANCE := 0.6
const EVENTS := {
	"flood": {"name": "Flash flood", "time": 480.0, "needs": "outskirts",
		"text": "A flash flood came down the creek. The fords are nearly impassable until the water goes down (about %s). Bridges still stand."},
	"rockslide": {"name": "Rockslide", "time": 600.0, "needs": "territory",
		"text": "A rockslide has blocked Granite Pass. Nobody gets through until the road crews clear it (about %s). Take the long way round by Juniper Flats."},
	"festival": {"name": "Town festival", "time": 480.0, "needs": "outskirts",
		"text": "%s is holding its harvest festival! Orders to and from town pay 25%% more, and there's more of them, for about %s."},
	"gold_strike": {"name": "Silver strike", "time": 480.0, "needs": "springs",
		"text": "Silver Creek Mine struck a rich vein! Strongboxes come out of the mine far more often for about %s. Bandits have heard too."},
}
const FESTIVAL_PAY := 1.25
const FESTIVAL_ORDERS := 3  ## Extra orders it posts at once.

# --- Injuries and the Doctor ----------------------------------------------------------

## Injured couriers go slower (up to INJURY_SLOW at full injury) and heal on
## their own in about 2 in-game days, or at once at the Doctor's.
const INJURY_SLOW := 0.45
const INJURY_HEAL_PER_SECOND := 1.0 / 1440.0
const DOCTOR_BASE := 6
const DOCTOR_PER_TENTH := 2  ## Plus this per 10% of injury.
const ROBBERY_INJURY_CHANCE := 0.3

# --- Guards ------------------------------------------------------------------------

## Hired at the Sheriff's office. A shotgun rider sits up on the wagon; an
## escort rides along with one courier. Both drive off wild animals too.
const SHOTGUN_RIDER := {"name": "Shotgun rider", "hire": 120, "wage": 3}
const ESCORT := {"name": "Escort", "hire": 100, "wage": 3}
const MAX_ESCORTS := 2
const GUARD_ROBBERY_FACTOR := 0.35  ## A guarded courier is picked on far less...
const GUARD_DRIVE_OFF := 0.5  ## ...and half the time the guard drives the bandits off.

# --- Insurance -----------------------------------------------------------------------

## A day policy from the Bank: covers until 6 AM the next morning.
const INSURANCE_BASE := 20
const INSURANCE_PER_COURIER := 5
const INSURANCE_WAGON := 10
const INSURANCE_CARGO_SHARE := 0.75  ## Paid out for stolen cargo (its pay).
const INSURANCE_CASH_SHARE := 0.5  ## Paid out for stolen cash.

# --- Difficulty ----------------------------------------------------------------------

const DIFFICULTIES := {
	"easy": {"name": "Easy", "robbery": 0.5, "min_share": 0.25, "max_share": 0.6, "sure_after": 7200.0, "animals": 0.6,
		"blurb": "Fewer robberies, and bandits take a quarter to just over half."},
	"normal": {"name": "Normal", "robbery": 1.0, "min_share": 0.5, "max_share": 1.0, "sure_after": 3600.0, "animals": 1.0,
		"blurb": "As planned: bandits take half to everything."},
	"hard": {"name": "Hard", "robbery": 1.5, "min_share": 0.75, "max_share": 1.0, "sure_after": 2700.0, "animals": 1.4,
		"blurb": "More robberies, and bandits take three quarters to everything."},
}
const DIFFICULTY_ORDER := ["easy", "normal", "hard"]

# --- Special parcels and valuables -------------------------------------------------------

## Parcels can be special once the outskirts are open. Chances are per parcel.
const SPECIAL_CHANCE := {"fragile": 0.15, "rush": 0.12, "cod": 0.12}
const SPECIAL_NAMES := {"fragile": "Fragile", "rush": "Rush", "cod": "Cash on delivery"}
const FRAGILE_PAY := 1.4  ## Fragile parcels pay more...
const FRAGILE_MAX_LOSS := 0.75  ## ...but lose up to this share when fully damaged.
## Damage per second carried over each kind of ground (1.0 = ruined).
const FRAGILE_DAMAGE := {
	TownMap.Terrain.GRASS: 0.006, TownMap.Terrain.ROAD: 0.0, TownMap.Terrain.ROUGH: 0.02,
	TownMap.Terrain.TRAIL: 0.003, TownMap.Terrain.FIELD: 0.008, TownMap.Terrain.WATER: 0.02,
	TownMap.Terrain.FORD: 0.02, TownMap.Terrain.MOUNTAIN: 0.02, TownMap.Terrain.PASS: 0.025,
	TownMap.Terrain.SAND: 0.015, TownMap.Terrain.BRIDGE: 0.0,
	TownMap.Terrain.FERRY: 0.005, TownMap.Terrain.SHOAL: 0.03,
}
const FRAGILE_WAGON := 0.5  ## A wagon bed is gentler...
const FRAGILE_HORSE := 1.3  ## ...a trotting horse rougher.
const FRAGILE_CAREFUL := 0.5  ## Careful couriers.
const RUSH_BONUS := 0.6  ## Extra pay if a rush parcel arrives in time.
## Cash on delivery: the customer pays the courier at the door, and the money
## goes back to the sender for a fee. Only out-of-town parcels.
const COD_MIN := 20
const COD_MAX := 90
const COD_FEE_BASE := 5
const COD_FEE_SHARE := 0.15

## Strongboxes of gold, silver and payroll. Horse or cargo wagon only.
## [from, to, needs]
const VALUABLE_RUNS := [
	["Silver Creek Mine", "Bank", "outskirts"], ["Silver Creek Mine", "Assay Office", "springs"],
	["Assay Office", "Bank", "springs"], ["Bank", "Courthouse", "springs"],
	["Smelter", "Bank", "territory"], ["Bank", "Paymaster", "territory"], ["Paymaster", "Bank", "territory"],
	["Assay Office", "Smelter", "territory"], ["Bank", "Juniper Store", "territory"],
]
const VALUABLE_BASE_PAY := 45
const VALUABLE_TILES_PER_DOLLAR := 2
## Bandits value a strongbox at this many times its pay.
const VALUABLE_LURE := 3

# --- Wild animals ----------------------------------------------------------------------

## kind: how many roam, where, how close they notice a courier (tiles), and
## what they do. Packs and herds are drawn as several animals.
const ANIMALS := {
	"wolves": {"name": "Wolf pack", "count": 4, "notice": 5.0, "speed": 30.0, "night_only": false, "night_boost": 2.5,
		"homes": "wild", "cooldown": 90.0},
	"bear": {"name": "Grizzly bear", "count": 2, "notice": 4.0, "speed": 18.0, "homes": "hills", "cooldown": 120.0},
	"buffalo": {"name": "Buffalo herd", "count": 2, "notice": 0.0, "speed": 7.0, "homes": "plains", "herd_radius": 4.0,
		"needs": "territory"},
}
## Buffalo herds slow anything passing through them to this.
const HERD_SLOW := 0.25
## Rattlesnakes: a chance each second for a rider on rough ground or sand.
const SNAKE_CHANCE := 0.004
const SNAKE_GROUND := [TownMap.Terrain.ROUGH, TownMap.Terrain.SAND, TownMap.Terrain.PASS]
## Seconds lost to each scare.
const SCARE_WOLVES_FOOT := 12.0  ## Climbs a tree until they lose interest.
const WOLVES_HORSE_HUNGER := 0.15
const SCARE_BEAR := 15.0
const SCARE_SNAKE := 8.0  ## Thrown from the saddle.
const BEAR_DROP_CHANCE := 0.5  ## On foot, a bear may tear open a parcel.
const SNAKE_FRAGILE_DAMAGE := 0.3


static func gang_name(key: String) -> String:
	return GANGS[key].name if GANGS.has(key) else "bandits"


static func weather_name(key: String) -> String:
	return WEATHER[key].name if WEATHER.has(key) else "Clear"


static func doctor_price(injury: float) -> int:
	return DOCTOR_BASE + ceili(injury * 10.0) * DOCTOR_PER_TENTH


static func injury_text(injury: float) -> String:
	if injury <= 0.01:
		return "healthy"
	if injury < 0.3:
		return "bruised"
	if injury < 0.6:
		return "hurt"
	return "badly hurt"


static func difficulty(key: String) -> Dictionary:
	return DIFFICULTIES.get(key, DIFFICULTIES.normal)
