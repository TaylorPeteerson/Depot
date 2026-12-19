class_name ProgressData
extends RefCounted
## Milestone 10: the calendar, challenge modes, achievements, the tutorial
## and the stats screen. Fixed data only; progress.gd does the checking.

## The game starts in spring 1876. A year is four seasons of
## DangerData.DAYS_PER_SEASON days (16 days, about 3 hours at 1x).
const START_YEAR := 1876

## Challenge modes, picked when starting a new game. Each has a goal and a
## deadline: the end of `by` (the last day of winter that year).
## Placeholder goals and deadlines: tune after playtesting.
const CHALLENGE_ORDER := ["free", "fortune", "coast", "wires", "government"]
const CHALLENGES := {
	"free": {"name": "Free play", "by": 0,
		"blurb": "No deadline. Grow the company at your own pace."},
	"fortune": {"name": "Strike it rich", "by": 1877, "goal": 10000,
		"blurb": "Have $10,000 in cash and in the bank by the end of 1877."},
	"coast": {"name": "Coast to town", "by": 1878, "goal": 10,
		"blurb": "Open the river to the coast and bring 10 imported orders off the ships by the end of 1878."},
	"wires": {"name": "Talking wires", "by": 1879,
		"blurb": "Put every town in the territory, the coast too, on your telegraph by the end of 1879."},
	"government": {"name": "Territorial Post", "by": 1880,
		"blurb": "Finish all four government mail contracts by the end of 1880."},
}

## Achievements, in the order they're listed. progress.gd checks each one.
const ACHIEVEMENT_ORDER := ["first_delivery", "parcels", "hundred", "first_hire", "first_horse",
	"first_wagon", "outskirts", "springs", "bank", "four_figures", "territory", "road", "branch",
	"skill", "favourite", "held_up", "posse", "railroad", "by_rail", "buyout", "coast", "by_boat",
	"wire", "bridge", "hq", "government", "fortune", "five_hundred", "new_year", "challenge"]
const ACHIEVEMENTS := {
	"first_delivery": {"name": "Signed and delivered", "text": "Make your first delivery."},
	"parcels": {"name": "Parcel post", "text": "Start carrying parcels."},
	"hundred": {"name": "A hundred on the road", "text": "Make 100 deliveries."},
	"five_hundred": {"name": "Old hand", "text": "Make 500 deliveries."},
	"first_hire": {"name": "A helping hand", "text": "Hire your first courier."},
	"first_horse": {"name": "Saddle up", "text": "Buy a horse."},
	"first_wagon": {"name": "First wagon", "text": "Buy a wagon."},
	"outskirts": {"name": "Leaving town", "text": "Carry the mail out of town."},
	"springs": {"name": "Two-town outfit", "text": "Open the mail to Copper Springs."},
	"bank": {"name": "Money in the bank", "text": "Open a bank account."},
	"four_figures": {"name": "Four figures", "text": "Have $1,000 in cash and in the bank."},
	"fortune": {"name": "Frontier fortune", "text": "Have $10,000 in cash and in the bank."},
	"territory": {"name": "Into the territory", "text": "Open the territory beyond the first two towns."},
	"road": {"name": "Road builder", "text": "Build a road."},
	"branch": {"name": "Branching out", "text": "Open a branch office."},
	"skill": {"name": "Learning the trade", "text": "Learn a skill."},
	"favourite": {"name": "Town favourite", "text": "Earn an Excellent reputation in a town."},
	"held_up": {"name": "Lived to tell it", "text": "Live through a hold-up."},
	"posse": {"name": "Law and order", "text": "Break up a bandit gang with a posse."},
	"railroad": {"name": "The iron horse", "text": "See the railroad reach the territory."},
	"by_rail": {"name": "All aboard", "text": "Send an order by train."},
	"buyout": {"name": "Bought out", "text": "Buy out a rival's office."},
	"coast": {"name": "Coast to town", "text": "Open the river and the coast."},
	"by_boat": {"name": "Down the river", "text": "Send an order by steamboat."},
	"wire": {"name": "Talking wires", "text": "String your first telegraph line."},
	"bridge": {"name": "Bridging the gap", "text": "Build a bridge over the river."},
	"hq": {"name": "Head office", "text": "Finish every floor of your headquarters."},
	"government": {"name": "Territorial Post", "text": "Finish a government mail contract."},
	"new_year": {"name": "One year on", "text": "See in the new year, 1877."},
	"challenge": {"name": "Challenge met", "text": "Meet a challenge's goal before the deadline."},
}

## The tutorial: one step at a time in a small panel at the top left.
## progress.gd checks when each step is done. {key, text}.
const TUTORIAL := [
	{"key": "orders", "text": "Open the orders list: press O, or the Orders button at the bottom."},
	{"key": "pick", "text": "Click a letter in the list. The building it goes to lights up in gold: click it on the map and your courier takes the job. (Shift+click in the list gives it straight to your courier.)"},
	{"key": "deliver", "text": "Your courier walks to the pickup, then to where it goes. Follow the gold line and wait for the coins."},
	{"key": "speed", "text": "Time moves at 1x. Press 2 or 3 (or the buttons at the top) to speed it up, Space to pause."},
	{"key": "building", "text": "With no order picked, click a building on the map. Your courier walks over and its menu opens when they get there. Try the General Store."},
	{"key": "letters", "text": "Deliver 12 letters and the General Store starts sending parcels. (%d of 12)"},
	{"key": "parcel", "text": "Parcels take more room in the bag (LS). Deliver a parcel. Bigger bags are sold at the General Store."},
	{"key": "company", "text": "Name your company: press P, or the Company button."},
	{"key": "hire", "text": "Once you have $200, hire a courier at the Post Office. They work on their own or take the orders you give them."},
	{"key": "save", "text": "Save with Ctrl+S (the game also autosaves). The Game button has save slots, settings, stats and achievements. Letters will tell you when new places open up. Good luck!"},
]

## Rows on the stats screen: [label, GameState.stats key or special key].
const STAT_ROWS := [
	["Deliveries made", "deliveries"],
	["Letters", "mail"],
	["Parcels", "parcels"],
	["Freight", "freight"],
	["Passengers", "passengers"],
	["Miles traveled by your couriers", "miles"],
	["Money earned", "earned"],
	["Money spent", "spent"],
	["Best day", "best_day"],
	["Hold-ups lived through", "held_up"],
	["Lost to bandits", "robbed_loss"],
	["Gangs broken up", "posses"],
	["Run-ins with wild animals", "animals"],
	["Couriers hired", "hired"],
	["Telegrams delivered late", "late"],
	["Sent by train", "rail_sent"],
	["Sent by steamboat", "river_sent"],
	["Towns on the wire", "wired"],
	["Days in business", "days"],
	["Time played", "play_time"],
]


static func year_of(day: int) -> int:
	return START_YEAR + (day - 1) / days_per_year()


static func days_per_year() -> int:
	return DangerData.DAYS_PER_SEASON * 4


## The last day of a year.
static func last_day_of(year: int) -> int:
	return (year - START_YEAR + 1) * days_per_year()
