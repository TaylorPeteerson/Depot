extends Node
## Global game state (autoloaded as "GameState").
## Holds the player's money, progress and equipment so any script can read it.

signal money_changed(new_amount: int)
signal deliveries_changed(total: int)
signal parcels_unlocked
signal outskirts_unlocked
signal gear_changed  ## Bag or hand cart bought or switched.
signal player_modes_changed
signal springs_unlocked  ## The second town, Copper Springs, opens up.
signal wagon_changed  ## Wagon bought or converted.
signal bank_changed  ## Account opened, deposit, withdrawal, loan.
signal property_changed
signal territory_unlocked  ## The world map: towns beyond the first two.
signal company_changed  ## Name, colour or logo.
signal reputation_changed
signal skills_changed
signal materials_changed
signal branches_changed
signal ledger_changed
signal weather_changed  ## Milestone 7: the weather or the season turned.
signal dangers_changed  ## Guards, insurance, gangs, difficulty.
signal railroad_unlocked  ## Milestone 8: the railroad reaches the territory.
signal railroad_changed  ## Mail car bought, shipments sent or arrived, settings.
signal rivals_changed  ## Rival offices grew, shrank or were bought out.
signal paper_published  ## A new morning newspaper.
signal coast_unlocked  ## Milestone 9: the river, its steamboats and the coast.
signal river_changed  ## Telegraph lines, bridges, the headquarters, the steamboat cabin.

const STARTING_MONEY := 0
const MAIL_DELIVERIES_TO_UNLOCK_PARCELS := 12
## Parcels delivered before folks out of town start asking for you.
const PARCELS_TO_LEAVE_TOWN := 10
## Out-of-town deliveries before Copper Springs asks for a mail service.
const OUT_OF_TOWN_TO_UNLOCK_SPRINGS := 15
## Out-of-town deliveries (all told) before the territory opens up.
const OUT_OF_TOWN_TO_UNLOCK_TERRITORY := 40

## Mail bags, in the order they unlock. Each one needs the one before it.
## capacity is in letter spaces (LS).
const BAGS := [
	{"name": "Starting satchel", "capacity": 3, "price": 0, "letters_only": false, "free_after_parcels": 0},
	{"name": "Canvas mail bag", "capacity": 6, "price": 0, "letters_only": false, "free_after_parcels": 0, "with_parcels": true},
	{"name": "Leather mail bag", "capacity": 9, "price": 30, "letters_only": false, "free_after_parcels": 0},
	{"name": "Large leather bag", "capacity": 12, "price": 60, "letters_only": false, "free_after_parcels": 0},
	{"name": "Letter carrier's pouch", "capacity": 20, "price": 120, "letters_only": true, "free_after_parcels": 0},
	# Milestone 6: bags that cost something other than money. "needs" is the bag you must own first.
	{"name": "Big letter pouch", "capacity": 28, "price": 0, "letters_only": true, "free_after_parcels": 0,
		"needs": 4, "craft": {"leather": 4, "canvas": 2}},
	{"name": "Mail carrier's pack", "capacity": 24, "price": 0, "letters_only": false, "free_after_parcels": 0,
		"needs": 4, "craft": {"leather": 6, "canvas": 4, "silver": 2}},
	{"name": "Postmaster's satchel", "capacity": 16, "price": 0, "letters_only": false, "free_after_parcels": 0,
		"needs": 0, "gift": "Excellent"},
]

## Sold at the Blacksmith. Replaces the bag while in use.
const HAND_CART := {"name": "Hand cart", "capacity": 50, "price": 450}
const CART_SPEED_FACTOR := 0.85  ## Pushing a cart is a bit slower...
const CART_LOAD_PENALTY_MULT := 0.5  ## ...but heavy parcels hurt much less.

## Sold at the Stable once the outskirts open up. Each horse can be given to
## your courier or a hired one (courier menu or Stable). Saddlebags replace the
## bag while riding, and hold extra large parcels too.
const HORSE := {"name": "Horse", "capacity": 20, "price": 600}
const STABLE_STALLS := 3  ## Horses the Stable can keep for you, for now.
const HORSE_NAMES := ["Dusty", "Biscuit", "Juniper", "Sage", "Copper", "Pepper"]
const HORSE_SPEED_FACTOR := 2.2  ## Much faster than walking...
const HORSE_LOAD_PENALTY_MULT := 0.25  ## ...and heavy parcels barely slow it.

## Hiring couriers.
const HIRE_SIGNING_BONUS := 200
const HIRE_WAGE_PER_MINUTE := 6  ## Paid every in-game minute, busy or idle.
const MAX_HIRED := 3
const HIRED_BAG_CAPACITY := 6
## Unlocks automatic mode, routes and pickup areas for your own courier.
const PLAYER_MODES_PRICE := 200

## The first wagon, sold at the Blacksmith once the outskirts are open.
## Your courier or a hired one drives it (pick who in the courier menu).
## "cargo" carries mail, parcels and freight. "stage" carries passengers.
const WAGON_PRICE := 900
const WAGON_TYPES := {
	"cargo": {"name": "Cargo wagon", "capacity": 60, "unit": "LS"},
	"stage": {"name": "Stagecoach", "capacity": 6, "unit": "seats"},
}
const CARGO_TO_STAGE_PRICE := 250
const STAGE_TO_CARGO_PRICE := 400

## Wagon gear for the territory's shortcuts.
const BRAKES_PRICE := 350  ## Blacksmith. Lets the wagon down Granite Pass.
const TEAM_PRICE := 500  ## Stable. Four horses pull the wagon across the alkali flats.

## Flashy stagecoach upgrades (Blacksmith, once the territory is open).
## Each raises fares. Turning the coach back into a cargo wagon tears them all
## out, and costs more the fancier it is.
const STAGE_UPGRADES := {
	"paint": {"name": "Fresh paint and gold trim", "price": 300, "fare": 0.15},
	"seats": {"name": "Velvet seats", "price": 400, "fare": 0.15},
	"lamps": {"name": "Brass lamps", "price": 250, "fare": 0.10},
	"roof": {"name": "Roof seats (+2 seats)", "price": 500, "fare": 0.0, "seats": 2},
	"springs": {"name": "Thoroughbrace springs", "price": 600, "fare": 0.20},
}
## Share of what you spent on upgrades that's added to the cost of turning back.
const UPGRADE_TEARDOWN_SHARE := 0.6

## Timetable departures you can pick (hours of the day).
const DEPARTURE_HOURS := [6, 9, 12, 15, 18]

## Cash and the Bank. Pay comes in as cash, and you can only carry so much.
const MAX_CASH := 1000
const BANK_FEE := 35  ## One-off service fee to open an account.
## Loans: [amount, total to pay back]. Repaid in equal parts every few minutes.
const LOANS := [[250, 300], [500, 600], [1000, 1200]]
const LOAN_PAYMENT_INTERVAL := 240.0  ## Every 4 in-game minutes.
const LOAN_PAYMENTS := 10
const LOAN_LATE_FEE := 10

## The clock. A day passes in DAY_LENGTH in-game seconds (12 minutes at 1x).
const DAY_LENGTH := 720.0
const DAWN := 6.0  ## Hour the town opens up.
const DUSK := 20.0  ## Hour the town closes for the night.

## Horse feed, sold at the Stable.
const FEED_PRICE := 4
const MAX_FEED := 10
## Hunger a horse gains per second of riding. Full to starving in 6 minutes.
const HUNGER_PER_SECOND := 1.0 / 360.0

## Property for sale at the Bank. Building on it comes in a later milestone.
const PROPERTY := {
	"plot": {"name": "Plot of land", "price": 1000, "blurb": "A fenced plot south of town, off Church Street."},
	"shack": {"name": "Old shack", "price": 400, "blurb": "A run-down shack across the creek, by the west trail."},
	# Milestone 6: more old buildings to restore, out in the territory (see CompanyData.OLD_BUILDINGS).
	"relay": {"name": "Old relay station", "price": 250, "blurb": "A stage relay station at the foot of Granite Pass, empty for years.", "needs": "territory"},
	"mission": {"name": "Old mission", "price": 300, "blurb": "Adobe walls on the road from Juniper Flats to Red Mesa.", "needs": "territory"},
	"trading_post": {"name": "Burned-out trading post", "price": 300, "blurb": "What's left of a trading post on the long road to Fort Halloway.", "needs": "territory"},
}

## A room at any hotel. Sleeping skips to the next morning; your horse is
## stabled and fed for a little more.
const HOTEL_ROOM_PRICE := 3
const HOTEL_STABLING_PRICE := 2
## You can turn in from this hour on (and any time before dawn).
const BEDTIME := 18.0

## Save files (Milestone 10): three slots, each with its own autosave file.
## The single save of earlier versions becomes slot 1.
const OLD_SAVE_PATH := "user://depot_save.json"
const SLOTS := 3
const SAVE_VERSION := 2
const MAIN_SCENE := "res://scenes/main.tscn"
const TITLE_SCENE := "res://scenes/title.tscn"
const AUTOSAVE_INTERVAL := 180.0  ## In-game seconds.

var money: int = STARTING_MONEY
var mail_delivered: int = 0
var parcels_delivered: int = 0
var has_parcels: bool = false
var has_outskirts: bool = false  ## Orders to and from farms, the ranch, the mine...
var has_springs: bool = false  ## The second town is open.
var has_territory: bool = false  ## The whole territory: more towns, roads, timetables.
var has_brakes: bool = false
var has_team: bool = false
var stage_upgrades: Array = []  ## Keys of STAGE_UPGRADES.
## Roads you've built: [x, y, terrain]. TownMap lays them down at start-up.
var built_roads: Array = []
## Fog of war: one byte per fog cell, 1 = explored. See fog.gd.
var explored := PackedByteArray()
var fog_off := false  ## Testing shortcut: see everything.
## Deliveries into each town, by town name (towns grow a little).
var town_deliveries: Dictionary = {}
var freight_delivered: int = 0
var passengers_delivered: int = 0
var out_of_town_delivered: int = 0
var play_time: float = 0.0  ## In-game seconds played (paused time doesn't count).

var owned_bags: Array[int] = [0]  ## Indexes into BAGS.
var active_bag: int = 0
var bag_capacity: int = BAGS[0].capacity
var bag_letters_only: bool = false
var has_cart: bool = false
var using_cart: bool = false
## Horses you own: [{"name": ..., "hunger": 0..1}]. Couriers point at them by index.
var horses: Array = []

var hired_count: int = 0
var player_modes_unlocked: bool = false

var has_wagon: bool = false
var wagon_type: String = "cargo"

## money is cash on hand. The rest is in the bank.
var has_bank_account: bool = false
var bank_balance: int = 0
var loan_owed: int = 0  ## Still to pay back.
var loan_payment: int = 0  ## Taken every LOAN_PAYMENT_INTERVAL.
var loan_timer: float = 0.0

var clock: float = 8.0 * DAY_LENGTH / 24.0  ## Seconds into the current day. Starts at 8 AM.
var day: int = 1
var feed: int = 0
var owned_property: Array = []  ## Keys of PROPERTY.

## Robberies (see bandits.gd).
var outskirts_open_time: float = -1.0  ## play_time when the outskirts opened.
var last_robbery_time: float = -1.0
var guaranteed_robbery_at: float = -1.0  ## play_time a sure robbery is due, or -1.

## Milestone 6: growing the company (see company_data.gd for the fixed data).
var company_name: String = CompanyData.DEFAULT_NAME
var company_color: int = 0  ## Index into CompanyData.COLORS.
var company_logo: int = 0  ## Index into CompanyData.LOGOS.
## Money in and out by day: [{"day": n, "in": {category: $}, "out": {category: $}}], newest last.
var ledger: Array = []
var reputation: Dictionary = {}  ## Town name -> 0..100.
var skills: Array = []  ## Keys of CompanyData.SKILLS your own courier has learned.
var skill_xp: int = 0
## Set when the first skill was bought with money (the old $200 unlock).
var bought_modes_with_cash := false
var materials: Dictionary = {}  ## CompanyData.MATERIALS key -> count.
var crafted: Array = []  ## Keys of CompanyData.RECIPES made.
var plot_buildings: Array = []  ## Keys of CompanyData.PLOT_BUILDINGS built (or being built).
var restored: Array = []  ## Old buildings restored into way stations (or being restored).
## Building work under way: "plot:stable" / "restore:shack" -> seconds left.
var construction: Dictionary = {}
var branches: Array = []  ## Towns with a branch office.

## Milestone 7: dangers and variety (see danger_data.gd for the fixed data).
var difficulty: String = "normal"
var hardcore := false  ## No pausing.
## Weather for this half-day and the ones after it (keys of DangerData.WEATHER).
var weather_plan: Array = []
var weather_period: int = -999  ## Which half-day weather_plan[0] is for.
var known_gangs: Array = []  ## Gangs whose stretch is marked on your map.
var patrols: Dictionary = {}  ## Gang -> play_time the Sheriff's patrol ends.
## Robberies not yet reported to a Sheriff: [{"gang", "loss", "who", "day"}].
var robbery_reports: Array = []
## Gangs a posse broke up: gang -> play_time they're back (a new lot moves in).
var gangs_caught: Dictionary = {}
var hideouts_known: Array = []  ## Gangs whose hideout the Sheriff has found.
## Posses out riding: gang -> play_time they get back.
var posses: Dictionary = {}
## Territory events going on: [{"kind", "town", "until"}] (until is play_time).
var events: Array = []
var has_lanterns := false  ## Every courier carries a lantern at night.
var has_shotgun := false
## Escorts: the courier each one rides with ("" = waiting at the Sheriff's office).
var escorts: Array = []
var insured_until: float = -1.0  ## abs_hours() the insurance policy runs to.

## Filled in just before the scene reloads to load a save. Main reads it.
var pending_load: Dictionary = {}
# Milestone 8: the railroad, rivals and the newspaper.
var has_railroad := false
var rail_auto := true  ## Couriers working on their own send long trips by train.
var has_mail_car := false
## Orders riding the trains: {order: Order dict, to: depot, depart: s, arrive: s, from: depot}.
var rail_shipments: Array = []
var rail_sent := 0  ## Orders sent by rail, all told.
## Rival key -> {"offices": {town: strength}, "taken": int, "contracts": int,
## "bought": [towns], "seen": {town: deliveries counted}, "warned": [towns]}.
var rivals: Dictionary = {}
var news: Array = []  ## {day, text, weight}: things that happened, for the paper.
var papers: Array = []  ## Back issues, newest last.
var last_paper_day := 0
var day_deliveries: Dictionary = {}  ## str(day) -> deliveries made that day.

# Milestone 9: rivers and the coast (see river_data.gd for the fixed data).
var has_coast := false
var has_cabin := false  ## Your own cabin on every steamboat (fees halved).
var river_sent := 0  ## Orders sent by steamboat, all told.
## Telegraph lines: [{"town": town wired, "from": the town it runs from}].
var wires: Array = []
var bridges: Array = []  ## Crossings (RiverData.CROSSINGS keys) bridged, or being bridged.
var hq_level := 0  ## Company headquarters built (0 = none yet). Counts one being built.
var gov_done: Array = []  ## Government contracts finished.
var imports_delivered := 0
var last_ship := -1  ## abs hour of the last ship that came in to Port Ransome.

# Milestone 10: save slots, challenges, the tutorial, stats and achievements.
var slot := 1  ## The save slot this company saves to (1 to SLOTS). Not saved in the file.
var challenge := "free"  ## Key of ProgressData.CHALLENGES.
var challenge_state := ""  ## "", "won" or "failed".
var tutorial_step := 0  ## Index into ProgressData.TUTORIAL; -1 once done or skipped.
var achievements: Array = []  ## Keys of ProgressData.ACHIEVEMENTS earned in this game.
## Running totals for the stats screen: earned, spent, held_up, robbed_loss, posses,
## animals, hired, late. Distance is in `traveled`.
var stats: Dictionary = {}
var traveled := 0.0  ## Pixels walked, ridden and driven by all your couriers.
## Stats at the start of this year, for the year-end paper.
var year_marks: Dictionary = {}
## Set by new_game(): Main saves the slot once the map is up and shows the opening letter.
var fresh_start := false


func _process(delta: float) -> void:
	play_time += delta
	_tick_construction(delta)
	clock += delta
	if clock >= DAY_LENGTH:
		clock -= DAY_LENGTH
		day += 1
	if loan_owed > 0:
		loan_timer -= delta
		if loan_timer <= 0.0:
			loan_timer = LOAN_PAYMENT_INTERVAL
			_take_loan_payment()


# --- Time of day ----------------------------------------------------------------

func can_sleep_now() -> bool:
	var h := hour()
	return h >= BEDTIME or h < DAWN


## Skips the clock to 6 AM (the next day, if it's still evening).
func sleep_until_morning() -> void:
	var dawn := DAWN * DAY_LENGTH / 24.0
	if clock >= dawn:
		day += 1
	clock = dawn

func hour() -> float:
	return clock / DAY_LENGTH * 24.0


func is_night() -> bool:
	var h := hour()
	return h >= DUSK or h < DAWN


func clock_text() -> String:
	var h := hour()
	var hh := int(h)
	var mm := int((h - hh) * 60.0) / 10 * 10
	var ampm := "AM" if hh < 12 else "PM"
	var h12 := hh % 12
	if h12 == 0:
		h12 = 12
	return "Day %d, %d  ·  %d:%02d %s" % [day, year(), h12, mm, ampm]


func year(for_day := -1) -> int:
	return ProgressData.year_of(day if for_day < 0 else for_day)


func stat(key: String) -> int:
	return int(stats.get(key, 0))


func stat_add(key: String, amount := 1) -> void:
	stats[key] = int(stats.get(key, 0)) + amount


func miles_traveled() -> float:
	return traveled / TownMap.TILE / TownMap.TILES_PER_MILE


## How dark it is, 0 (day) to 1 (deep night), easing in at dusk and out at dawn.
func darkness() -> float:
	var h := hour()
	if h >= DAWN + 1.0 and h < DUSK - 1.0:
		return 0.0
	if h >= DUSK - 1.0 and h < DUSK + 1.0:
		return (h - (DUSK - 1.0)) / 2.0
	if h >= DAWN - 1.0 and h < DAWN + 1.0:
		return 1.0 - (h - (DAWN - 1.0)) / 2.0
	return 1.0


## Buildings that stay open at night: homes, farms, the hotels and saloons,
## and the Telegraph Office (the wire never sleeps).
static func open_all_night(building_name: String) -> bool:
	for word in ["Homestead", "House", "Farm", "Ranch", "Hotel", "Saloon", "Telegraph", "Mine", "Shack", "Barracks", "Row"]:
		if building_name.contains(word):
			return true
	return false


func is_open(building_name: String) -> bool:
	return not is_night() or open_all_night(building_name)

func total_deliveries() -> int:
	return mail_delivered + parcels_delivered + freight_delivered + passengers_delivered


## Cash coming in. Anything over MAX_CASH goes to the bank if you have an
## account, and is lost if you don't. Returns the amount that didn't fit.
func add_money(amount: int, category := "Deliveries", record := true) -> int:
	var lost := 0
	var received := amount
	if amount > 0 and money + amount > MAX_CASH:
		var over := money + amount - maxi(money, MAX_CASH)
		amount -= over
		if has_bank_account:
			bank_balance += over
			bank_changed.emit()
		else:
			lost = over
	money += amount
	if record and received - lost > 0:
		record_income(category, received - lost)
	money_changed.emit(money)
	return lost


## Everything you can spend: cash on hand plus the bank balance.
func total_funds() -> int:
	return money + (bank_balance if has_bank_account else 0)


func can_afford(amount: int) -> bool:
	return total_funds() >= amount


## Pays for something: cash first, then the bank (by bank draft).
func spend_money(amount: int, category := "Purchases") -> bool:
	if not can_afford(amount):
		return false
	record_expense(category, amount)
	var from_cash := mini(amount, maxi(money, 0))
	money -= from_cash
	if amount > from_cash:
		bank_balance -= amount - from_cash
		bank_changed.emit()
	money_changed.emit(money)
	return true


## Pays a bill that can't be refused (wages): cash, then bank, then debt.
func pay_bill(amount: int, category := "Wages") -> void:
	if not spend_money(amount, category):
		record_expense(category, amount)
		var from_bank := bank_balance if has_bank_account else 0
		bank_balance -= from_bank
		money -= amount - from_bank
		bank_changed.emit()
		money_changed.emit(money)


# --- The Bank ---------------------------------------------------------------------

func open_bank_account() -> bool:
	if has_bank_account or money < BANK_FEE:
		return false
	money -= BANK_FEE
	record_expense("Bank fees", BANK_FEE)
	has_bank_account = true
	money_changed.emit(money)
	bank_changed.emit()
	return true


func deposit(amount: int) -> void:
	amount = mini(amount, money)
	if not has_bank_account or amount <= 0:
		return
	money -= amount
	bank_balance += amount
	money_changed.emit(money)
	bank_changed.emit()


## Takes cash out, but never more than you can carry.
func withdraw(amount: int) -> void:
	amount = mini(mini(amount, bank_balance), MAX_CASH - money)
	if not has_bank_account or amount <= 0:
		return
	bank_balance -= amount
	money += amount
	money_changed.emit(money)
	bank_changed.emit()


## Borrows LOANS[index]. The money goes into your account.
func take_loan(index: int) -> bool:
	if not has_bank_account or loan_owed > 0:
		return false
	var loan: Array = LOANS[index]
	bank_balance += loan[0]
	record_income("Loans", loan[0])
	loan_owed = loan[1]
	loan_payment = ceili(float(loan[1]) / LOAN_PAYMENTS)
	loan_timer = LOAN_PAYMENT_INTERVAL
	bank_changed.emit()
	return true


func _take_loan_payment() -> void:
	var due := mini(loan_payment, loan_owed)
	if can_afford(due):
		spend_money(due, "Loan payments")
		loan_owed -= due
		if loan_owed == 0:
			get_tree().call_group("hud", "show_hint", "Your loan is paid off!")
		else:
			get_tree().call_group("hud", "show_hint", "Loan payment: -$%d ($%d left)" % [due, loan_owed])
	else:
		loan_owed += LOAN_LATE_FEE
		get_tree().call_group("hud", "show_hint", "Missed a loan payment! The bank adds a $%d late fee." % LOAN_LATE_FEE)
	bank_changed.emit()


# --- Property -------------------------------------------------------------------

func owns(key: String) -> bool:
	return owned_property.has(key)


func buy_property(key: String) -> bool:
	if owns(key) or not PROPERTY.has(key) or not property_available(key) or not spend_money(PROPERTY[key].price, "Property"):
		return false
	owned_property.append(key)
	property_changed.emit()
	return true


# --- Horse feed -------------------------------------------------------------------

func buy_feed(count: int) -> int:
	count = mini(count, max_feed() - feed)
	if count <= 0 or not spend_money(count * FEED_PRICE, "Horse feed"):
		return 0
	feed += count
	gear_changed.emit()
	return count


## Feeds a horse: one feed takes most of its hunger away. Without feed it
## grazes, which helps a little (only when camping).
func feed_horse(index: int, grazing_ok := false) -> bool:
	if index < 0 or index >= horses.size():
		return false
	if feed > 0:
		feed -= 1
		horses[index].hunger = maxf(0.0, horses[index].hunger - 0.7)
	elif grazing_ok:
		horses[index].hunger = maxf(0.0, horses[index].hunger - 0.3)
	else:
		return false
	gear_changed.emit()
	return true

func record_delivery(order: Order) -> void:
	if order.is_parcel():
		parcels_delivered += 1
	elif order.is_freight():
		freight_delivered += 1
	elif order.is_passenger():
		passengers_delivered += 1
	else:
		mail_delivered += 1
	if order.out_of_town:
		out_of_town_delivered += 1
	day_deliveries[str(day)] = int(day_deliveries.get(str(day), 0)) + 1
	deliveries_changed.emit(total_deliveries())
	if has_territory and not has_railroad and territory_deliveries() >= RailData.UNLOCK_DELIVERIES:
		unlock_railroad()
	if has_railroad and not has_coast and territory_deliveries() >= RiverData.UNLOCK_DELIVERIES:
		unlock_coast()
	if order.tag == "import":
		imports_delivered += 1
	if has_outskirts and not has_springs and out_of_town_delivered >= OUT_OF_TOWN_TO_UNLOCK_SPRINGS:
		unlock_springs()
	if has_springs and not has_territory and out_of_town_delivered >= OUT_OF_TOWN_TO_UNLOCK_TERRITORY:
		unlock_territory()
	if not has_parcels and mail_delivered >= MAIL_DELIVERIES_TO_UNLOCK_PARCELS:
		unlock_parcels()
	if not has_outskirts and parcels_delivered >= PARCELS_TO_LEAVE_TOWN:
		unlock_outskirts()


func unlock_parcels() -> void:
	if has_parcels:
		return
	has_parcels = true
	# The General Store owner hands you a canvas bag to carry parcels in.
	if not owns_bag(1):
		owned_bags.append(1)
		if active_bag == 0 and not using_cart:
			equip_bag(1)
		gear_changed.emit()
	parcels_unlocked.emit()


func unlock_outskirts() -> void:
	if has_outskirts:
		return
	has_outskirts = true
	outskirts_open_time = play_time
	outskirts_unlocked.emit()


func unlock_springs() -> void:
	if has_springs:
		return
	has_springs = true
	add_news("%s now carries the mail to Copper Springs." % company_name, 8)
	springs_unlocked.emit()


func unlock_territory() -> void:
	if has_territory:
		return
	has_territory = true
	add_news("%s wins the mail charter for the whole territory!" % company_name, 9)
	territory_unlocked.emit()


## Deliveries into Juniper Flats, Red Mesa and Fort Halloway, all told.
func territory_deliveries() -> int:
	var n := 0
	for t in RailData.UNLOCK_TOWNS:
		n += int(town_deliveries.get(t, 0))
	return n


func unlock_railroad() -> void:
	if has_railroad:
		return
	has_railroad = true
	if rivals.is_empty():
		for key in RailData.RIVALS:
			var offices: Dictionary = RailData.RIVALS[key].offices.duplicate()
			var seen := {}
			for t in offices:
				seen[t] = int(town_deliveries.get(t, 0))
			rivals[key] = {"offices": offices, "taken": 0, "contracts": 0, "bought": [], "seen": seen, "warned": []}
	add_news("The %s opens! Trains now run the %s from %s to Juniper Flats, and rival mail companies follow the rails into the territory." % [
		RailData.RAILROAD_NAME, RailData.LINE_NAME, TownMap.HOME_NAME], 10)
	railroad_unlocked.emit()


func unlock_coast() -> void:
	if has_coast:
		return
	has_coast = true
	add_news("Steamboats on the %s! The %s opens landings at Red Mesa and Cottonwood, and %s's couriers can now reach the sea at Port Ransome." % [
		RiverData.RIVER_NAME, RiverData.PACKET_COMPANY, company_name], 10)
	coast_unlocked.emit()


# --- Milestone 9: the river, telegraph lines, the headquarters ------------------------

## "high" in spring, "low" in late summer, else "normal".
func river_state(for_day := -1) -> String:
	var d := day if for_day < 0 else for_day
	var s: String = DangerData.SEASONS[season_index(d)]
	if s == "Spring":
		return "high"
	if s == "Summer" and (d - 1) % DangerData.DAYS_PER_SEASON >= DangerData.DAYS_PER_SEASON - RiverData.LOW_WATER_DAYS:
		return "low"
	return "normal"


func river_fee(order: Order) -> int:
	var share := RiverData.FREIGHT_FEE_SHARE if order.is_freight() else RiverData.FEE_SHARE
	if has_cabin:
		share *= RiverData.CABIN_FEE_MULT
	return maxi(RiverData.MIN_FEE, roundi(order.pay * share))


func buy_cabin() -> bool:
	if has_cabin or not spend_money(RiverData.CABIN_PRICE, "Steamboats"):
		return false
	has_cabin = true
	add_news("%s takes a cabin on every %s steamboat for its mail." % [company_name, RiverData.RIVER_NAME], 5)
	river_changed.emit()
	return true


## Whether a town is on the telegraph (your home town always is).
func is_wired(town: String) -> bool:
	if town == TownMap.HOME_NAME:
		return true
	for w in wires:
		if w.town == town:
			return not construction.has("wire:" + town)
	return false


func wire_planned(town: String) -> bool:
	for w in wires:
		if w.town == town:
			return true
	return false


func wired_count() -> int:
	var n := 0
	for w in wires:
		if is_wired(w.town):
			n += 1
	return n


## Starts stringing a telegraph line to a town from `from` (already wired).
func build_wire(town: String, from: String, price: int) -> bool:
	if wire_planned(town) or not is_wired(from) or not spend_money(price, "Telegraph"):
		return false
	wires.append({"town": town, "from": from})
	construction["wire:" + town] = RiverData.WIRE_TIME
	river_changed.emit()
	return true


func is_bridged(key: String) -> bool:
	return bridges.has(key) and not construction.has("bridge:" + key)


func build_bridge(key: String) -> bool:
	if bridges.has(key) or not RiverData.CROSSINGS.has(key):
		return false
	var c: Dictionary = RiverData.CROSSINGS[key]
	if not spend_money(int(c.bridge), "Building"):
		return false
	bridges.append(key)
	construction["bridge:" + key] = float(c.time)
	river_changed.emit()
	return true


## The headquarters level that's standing and finished (0 = none).
func hq_built() -> int:
	return hq_level - 1 if construction.has("hq:%d" % hq_level) else hq_level


## What's still missing before the next headquarters level, or [].
func hq_missing(level: int) -> Array[String]:
	var out: Array[String] = []
	var need: Dictionary = RiverData.HQ_LEVELS[level - 1]
	if total_deliveries() < int(need.deliveries):
		out.append("%d deliveries (%d so far)" % [int(need.deliveries), total_deliveries()])
	if branches.size() < int(need.branches):
		out.append("%d branch office%s" % [int(need.branches), "" if int(need.branches) == 1 else "s"])
	if wired_count() < int(need.wires):
		out.append("%d telegraph line%s" % [int(need.wires), "" if int(need.wires) == 1 else "s"])
	if gov_done.size() < int(need.gov):
		out.append("a finished government mail contract")
	return out


func build_hq() -> bool:
	var next := hq_level + 1
	if next > RiverData.HQ_LEVELS.size() or construction.has("hq:%d" % hq_level) or not hq_missing(next).is_empty():
		return false
	var info: Dictionary = RiverData.HQ_LEVELS[next - 1]
	if not spend_money(int(info.price), "Building"):
		return false
	hq_level = next
	construction["hq:%d" % next] = float(info.time)
	river_changed.emit()
	return true


## A headquarters perk: the multiplier (or extra count) it gives, or the default.
func hq_perk(key: String, default: float) -> float:
	var built := hq_built()
	var value := default
	for i in built:
		var lv: Dictionary = RiverData.HQ_LEVELS[i]
		if lv.has(key):
			value = float(lv[key]) if default == 1.0 else value + float(lv[key])
	return value


## Seconds since the game began (day 1, midnight). Trains run on this clock.
func abs_seconds() -> float:
	return (day - 1) * DAY_LENGTH + clock


## "Day 3, 2:40 PM" for a time on the abs_seconds() clock.
func abs_time_text(t: float, with_day := true) -> String:
	var d := floori(t / DAY_LENGTH) + 1
	var h := fposmod(t, DAY_LENGTH) / DAY_LENGTH * 24.0
	var hh := int(h)
	var mm := int((h - hh) * 60.0) / 10 * 10
	var h12 := hh % 12
	if h12 == 0:
		h12 = 12
	var text := "%d:%02d %s" % [h12, mm, "AM" if hh < 12 else "PM"]
	if with_day and d != day:
		text = ("tomorrow " if d == day + 1 else "day %d, " % d) + text
	return text


## Something for the morning paper. Higher weight = bigger story.
func add_news(text: String, weight := 5) -> void:
	news.append({"day": day, "text": text, "weight": weight})
	while news.size() > RailData.NEWS_KEPT:
		news.pop_front()


## The rail fee for sending an order by train.
func rail_fee(order: Order) -> int:
	var share := RailData.FREIGHT_FEE_SHARE if order.is_freight() else RailData.FEE_SHARE
	if has_mail_car:
		share *= RailData.MAIL_CAR_FEE_MULT
	return maxi(RailData.MIN_FEE, roundi(order.pay * share))


func buy_mail_car() -> bool:
	if has_mail_car or not spend_money(RailData.MAIL_CAR_PRICE, "Railroad"):
		return false
	has_mail_car = true
	add_news("%s now runs its own mail car on every train of the %s, painted in the company colours." % [company_name, RailData.LINE_NAME], 6)
	railroad_changed.emit()
	return true


func unlock_player_modes() -> bool:
	if player_modes_unlocked or not spend_money(PLAYER_MODES_PRICE, "Skills"):
		return false
	player_modes_unlocked = true
	if not skills.has("modes"):
		skills.append("modes")
		bought_modes_with_cash = true
	skills_changed.emit()
	player_modes_changed.emit()
	return true


# --- Your courier's gear --------------------------------------------------------

## Letter spaces your own courier can carry with the gear in use.
func carry_capacity() -> int:
	return (HAND_CART.capacity if using_cart else bag_capacity) + (3 if has_skill("pack_mule") else 0)


## Whether your courier's gear in use can hold this kind of order at all.
func player_can_carry(order: Order) -> bool:
	if order.is_freight() or order.is_passenger() or order.is_valuable():
		return false
	if order.size == Order.Size.XLARGE and not using_cart:
		return false
	if order.is_parcel() and bag_letters_only and not using_cart:
		return false
	return order.space() <= carry_capacity()


## Whether any gear you own, or any hired courier, could ever carry this order.
## Orders nobody can carry are never offered.
func company_could_carry(order: Order) -> bool:
	var cargo_wagon := has_wagon and wagon_type == "cargo"
	if order.is_passenger():
		return has_wagon and wagon_type == "stage"
	if order.is_freight():
		return cargo_wagon
	if order.is_valuable():
		return cargo_wagon or has_horse()
	if not order.is_parcel():
		return true
	if cargo_wagon:
		return true
	if order.size == Order.Size.XLARGE:
		return has_cart or has_horse()
	var best := 0
	for i in owned_bags:
		if not BAGS[i].letters_only:
			best = maxi(best, BAGS[i].capacity)
	if has_cart:
		best = maxi(best, HAND_CART.capacity)
	if has_horse():
		best = maxi(best, horse_capacity())
	if hired_count > 0:
		best = maxi(best, hired_bag_capacity())
	return order.space() <= best


func owns_bag(index: int) -> bool:
	return owned_bags.has(index)


## True if the bag before this one is owned, so this one can be got next.
func bag_is_next(index: int) -> bool:
	return not owns_bag(index) and owns_bag(int(BAGS[index].get("needs", index - 1)))


func can_claim_free_bag(index: int) -> bool:
	var needed: int = BAGS[index].free_after_parcels
	return bag_is_next(index) and needed > 0 and parcels_delivered >= needed


## Buys (or claims, if free) a bag. Returns false if not allowed.
func get_bag(index: int) -> bool:
	if not bag_is_next(index):
		return false
	var bag: Dictionary = BAGS[index]
	if bag.free_after_parcels > 0:
		if parcels_delivered < bag.free_after_parcels:
			return false
	elif bag.has("craft") or bag.has("gift"):
		return false
	elif not spend_money(bag.price, "Gear"):
		return false
	owned_bags.append(index)
	gear_changed.emit()
	return true


## Switches to a bag you own (and puts the hand cart away).
func equip_bag(index: int) -> void:
	if not owns_bag(index):
		return
	active_bag = index
	bag_capacity = BAGS[index].capacity
	bag_letters_only = BAGS[index].letters_only
	using_cart = false
	gear_changed.emit()


func buy_cart() -> bool:
	if has_cart or not spend_money(HAND_CART.price, "Gear"):
		return false
	has_cart = true
	gear_changed.emit()
	return true


func use_cart() -> void:
	if has_cart:
		using_cart = true
		gear_changed.emit()


func has_horse() -> bool:
	return not horses.is_empty()


## Buys a horse into a free stall. Returns its index, or -1.
func buy_horse() -> int:
	if horses.size() >= stable_stalls() or not has_outskirts or not spend_money(HORSE.price, "Horses"):
		return -1
	horses.append({"name": HORSE_NAMES[horses.size() % HORSE_NAMES.size()], "hunger": 0.0})
	gear_changed.emit()
	return horses.size() - 1


# --- The wagon ----------------------------------------------------------------

func wagon_name() -> String:
	return WAGON_TYPES[wagon_type].name


func buy_wagon(kind: String) -> bool:
	if has_wagon or not has_outskirts or not WAGON_TYPES.has(kind) or not spend_money(WAGON_PRICE, "Wagon"):
		return false
	has_wagon = true
	wagon_type = kind
	wagon_changed.emit()
	gear_changed.emit()
	return true


func convert_price() -> int:
	if wagon_type == "cargo":
		return CARGO_TO_STAGE_PRICE
	return STAGE_TO_CARGO_PRICE + roundi(upgrades_value() * UPGRADE_TEARDOWN_SHARE)


## Turns the cargo wagon into a stagecoach, or back. The wagon must be empty.
## Going back to cargo tears out the stagecoach upgrades.
func convert_wagon() -> bool:
	if not has_wagon or not spend_money(convert_price(), "Wagon"):
		return false
	wagon_type = "stage" if wagon_type == "cargo" else "cargo"
	if wagon_type == "cargo":
		stage_upgrades.clear()
	wagon_changed.emit()
	gear_changed.emit()
	return true


## Seats or letter spaces in the wagon, with upgrades.
func wagon_capacity() -> int:
	var cap: int = WAGON_TYPES[wagon_type].capacity
	if wagon_type == "cargo" and crafted.has("wagon_tarp"):
		cap = 75
	if wagon_type == "stage":
		for key in stage_upgrades:
			cap += int(STAGE_UPGRADES[key].get("seats", 0))
	return cap


func upgrades_value() -> int:
	var total := 0
	for key in stage_upgrades:
		total += int(STAGE_UPGRADES[key].price)
	return total


## Passengers pay this much more for a fancy coach.
func fare_multiplier() -> float:
	var m := 1.0
	for key in stage_upgrades:
		m += float(STAGE_UPGRADES[key].fare)
	return m


func buy_stage_upgrade(key: String) -> bool:
	if not has_wagon or wagon_type != "stage" or stage_upgrades.has(key) or not has_territory:
		return false
	if not spend_money(STAGE_UPGRADES[key].price, "Wagon"):
		return false
	stage_upgrades.append(key)
	wagon_changed.emit()
	gear_changed.emit()
	return true


func buy_brakes() -> bool:
	if has_brakes or not has_wagon or not spend_money(BRAKES_PRICE, "Wagon"):
		return false
	has_brakes = true
	wagon_changed.emit()
	return true


func buy_team() -> bool:
	if has_team or not has_wagon or not spend_money(TEAM_PRICE, "Wagon"):
		return false
	has_team = true
	wagon_changed.emit()
	return true


## Hired couriers and guards, who are paid by the minute.
func wage_earners() -> int:
	return hired_count + escorts.size() + (1 if has_shotgun else 0)



# --- Milestone 6: growing the company ---------------------------------------------

## The company colour, painted on wagons and your courier's coat.
func company_paint() -> Color:
	return CompanyData.color(company_color)


func set_company(new_name: String, color_index: int, logo_index: int) -> void:
	new_name = new_name.strip_edges().left(CompanyData.MAX_NAME_LENGTH)
	company_name = new_name if new_name != "" else CompanyData.DEFAULT_NAME
	company_color = clampi(color_index, 0, CompanyData.COLORS.size() - 1)
	company_logo = clampi(logo_index, 0, CompanyData.LOGOS.size() - 1)
	company_changed.emit()


# Ledger.

func _ledger_today() -> Dictionary:
	if ledger.is_empty() or int(ledger[-1].day) != day:
		ledger.append({"day": day, "in": {}, "out": {}})
		while ledger.size() > 7:
			ledger.pop_front()
	return ledger[-1]


func record_income(category: String, amount: int) -> void:
	if amount <= 0:
		return
	var today := _ledger_today()
	if category != "Testing":
		stat_add("earned", amount)
	today["in"][category] = int(today["in"].get(category, 0)) + amount
	ledger_changed.emit()


func record_expense(category: String, amount: int) -> void:
	if amount <= 0:
		return
	var today := _ledger_today()
	if category != "Robbed":
		stat_add("spent", amount)
	today["out"][category] = int(today["out"].get(category, 0)) + amount
	ledger_changed.emit()


# Reputation with each town.

func rep(town: String) -> float:
	return float(reputation.get(town, CompanyData.REP_START))


func rep_tier_name(town: String) -> String:
	return CompanyData.rep_tier(rep(town))[1]


func rep_pay_mult(town: String) -> float:
	return CompanyData.rep_tier(rep(town))[2]


## Changes a town's reputation. Gains are bigger with the Smooth talker skill.
func change_rep(town: String, amount: float) -> void:
	if town == "" or amount == 0.0:
		return
	if amount > 0.0:
		if has_skill("smooth_talker"):
			amount *= 1.5
		amount *= hq_perk("rep", 1.0)
		# The better they already think of you, the harder it is to impress them.
		amount *= clampf((100.0 - rep(town)) / 60.0, 0.1, 1.0)
	var before := rep_tier_name(town)
	reputation[town] = clampf(rep(town) + amount, 0.0, 100.0)
	var after := rep_tier_name(town)
	if after != before:
		var better := rep(town) > CompanyData.REP_START and amount > 0.0
		get_tree().call_group("hud", "show_hint", "%s now thinks %s of your company (%s reputation)%s" % [
			town, "better" if amount > 0.0 else "worse", after.to_lower(),
			". Orders there pay more." if better else "."])
	reputation_changed.emit()


# Skills for your own courier.

func has_skill(key: String) -> bool:
	return skills.has(key)


func skill_points() -> int:
	var spent := 0
	for k in skills:
		if CompanyData.SKILLS.has(k) and not (k == "modes" and bought_modes_with_cash):
			spent += int(CompanyData.SKILLS[k].cost)
	return skill_xp / CompanyData.XP_PER_POINT - spent



func can_learn(key: String) -> bool:
	if has_skill(key) or not CompanyData.SKILLS.has(key):
		return false
	var s: Dictionary = CompanyData.SKILLS[key]
	return (s.needs == "" or has_skill(s.needs)) and skill_points() >= int(s.cost)


func learn_skill(key: String) -> bool:
	if not can_learn(key):
		return false
	skills.append(key)
	if key == "modes":
		player_modes_unlocked = true
		player_modes_changed.emit()
	skills_changed.emit()
	gear_changed.emit()
	return true


func add_xp(amount: int) -> void:
	var before := skill_points()
	skill_xp += amount
	if skill_points() > before:
		get_tree().call_group("hud", "show_hint", "Your courier earned a skill point! Spend it in the Company menu (Skills).")
	skills_changed.emit()


# Materials and crafting.

func material(key: String) -> int:
	return int(materials.get(key, 0))


func add_material(key: String, count: int) -> void:
	materials[key] = material(key) + count
	materials_changed.emit()


func has_materials(cost: Dictionary) -> bool:
	for m in cost:
		if material(m) < int(cost[m]):
			return false
	return true


func _use_materials(cost: Dictionary) -> void:
	for m in cost:
		materials[m] = material(m) - int(cost[m])
	materials_changed.emit()


## Crafts a bag at the General Store's bench, from materials.
func craft_bag(index: int) -> bool:
	var bag: Dictionary = BAGS[index]
	if not bag.has("craft") or not bag_is_next(index) or not has_materials(bag.craft):
		return false
	_use_materials(bag.craft)
	owned_bags.append(index)
	gear_changed.emit()
	return true


## A gift from your home town once it thinks the world of you.
func can_claim_gift_bag(index: int) -> bool:
	var bag: Dictionary = BAGS[index]
	return bag.has("gift") and not owns_bag(index) and rep(TownMap.HOME_NAME) >= _tier_start(bag.gift)


func claim_gift_bag(index: int) -> bool:
	if not can_claim_gift_bag(index):
		return false
	owned_bags.append(index)
	gear_changed.emit()
	return true


func _tier_start(tier_name: String) -> float:
	for t in CompanyData.REP_TIERS:
		if t[1] == tier_name:
			return t[0]
	return 101.0


func craft(key: String) -> bool:
	if crafted.has(key) or not CompanyData.RECIPES.has(key):
		return false
	var cost: Dictionary = CompanyData.RECIPES[key].cost
	if not has_materials(cost):
		return false
	_use_materials(cost)
	crafted.append(key)
	gear_changed.emit()
	wagon_changed.emit()
	return true


func horse_capacity() -> int:
	return 30 if crafted.has("saddlebags") else HORSE.capacity


func hired_bag_capacity() -> int:
	return HIRED_BAG_CAPACITY + (3 if crafted.has("hired_bags") else 0)


# Land, buildings and way stations.

func property_available(key: String) -> bool:
	match str(PROPERTY[key].get("needs", "")):
		"territory": return has_territory
	return true


func is_built(key: String) -> bool:
	return plot_buildings.has(key) and not construction.has("plot:" + key)


func is_restored(key: String) -> bool:
	return restored.has(key) and not construction.has("restore:" + key)


func plot_room_left() -> int:
	return CompanyData.PLOT_ROOM - plot_buildings.size()


func build_on_plot(key: String) -> bool:
	if not owns("plot") or plot_buildings.has(key) or plot_room_left() <= 0:
		return false
	var b: Dictionary = CompanyData.PLOT_BUILDINGS[key]
	if not spend_money(b.price, "Building"):
		return false
	plot_buildings.append(key)
	construction["plot:" + key] = b.time
	property_changed.emit()
	return true


func restore_building(key: String) -> bool:
	if not owns(key) or restored.has(key) or not CompanyData.OLD_BUILDINGS.has(key):
		return false
	var b: Dictionary = CompanyData.OLD_BUILDINGS[key]
	if not spend_money(b.restore, "Building"):
		return false
	restored.append(key)
	construction["restore:" + key] = b.time
	property_changed.emit()
	return true


func _tick_construction(delta: float) -> void:
	if construction.is_empty():
		return
	for job in construction.keys():
		construction[job] = float(construction[job]) - delta
		if construction[job] <= 0.0:
			construction.erase(job)
			_finish_job(job)


func finish_all_construction() -> void:
	for job in construction.keys():
		construction.erase(job)
		_finish_job(job)


func _finish_job(job: String) -> void:
	var parts := job.split(":")
	var label := ""
	if parts[0] == "plot":
		label = "Your %s is built." % CompanyData.PLOT_BUILDINGS[parts[1]].name.to_lower()
	elif parts[0] == "wire":
		label = "The telegraph line to %s is up. Folks there can wire you now: more orders, and telegrams of their own." % parts[1]
		add_news("%s's telegraph line reaches %s." % [company_name, parts[1]], 7)
		river_changed.emit()
	elif parts[0] == "bridge":
		label = "The bridge at the %s is finished. Everyone crosses free and fast." % RiverData.CROSSINGS[parts[1]].name
		add_news("A new bridge opens at the %s, paid for by %s." % [RiverData.CROSSINGS[parts[1]].name, company_name], 7)
		river_changed.emit()
	elif parts[0] == "hq":
		var info: Dictionary = RiverData.HQ_LEVELS[int(parts[1]) - 1]
		label = "Your %s is finished! %s" % [str(info.name).to_lower(), info.perk]
		add_news("%s opens its new %s in %s." % [company_name, str(info.name).to_lower(), TownMap.HOME_NAME], 8)
		river_changed.emit()
	else:
		label = "The %s is restored as a way station. Passing horses get fed there, and bandits keep away." % PROPERTY[parts[1]].name.to_lower()
	get_tree().call_group("hud", "show_hint", label)
	property_changed.emit()
	gear_changed.emit()


func stable_stalls() -> int:
	return STABLE_STALLS + (CompanyData.STABLE_EXTRA_STALLS if is_built("stable") else 0)


func max_feed() -> int:
	return MAX_FEED + (CompanyData.STABLE_EXTRA_FEED if is_built("stable") else 0)


func max_hired() -> int:
	return MAX_HIRED + (CompanyData.OFFICE_EXTRA_HIRES if is_built("office") else 0) + int(hq_perk("hires", 0.0))


## Way stations that are open (restored), as tile rects.
func way_station_rects() -> Array[Rect2i]:
	var list: Array[Rect2i] = []
	for key in restored:
		if is_restored(key):
			list.append(TownMap.PROPERTY_RECTS[key])
	return list


# Branch offices.

func has_branch(town: String) -> bool:
	return branches.has(town)


func open_branch(town: String) -> bool:
	if has_branch(town) or not CompanyData.BRANCHES.has(town):
		return false
	if not spend_money(CompanyData.BRANCHES[town], "Branches"):
		return false
	branches.append(town)
	change_rep(town, CompanyData.REP_BRANCH_OPENED)
	add_news("%s opens a branch office in %s." % [company_name, town], 6)
	branches_changed.emit()
	return true


# --- Milestone 7: dangers and variety ----------------------------------------------

## Hours since the game began (day 1, midnight). Sleeping moves it on too.
func abs_hours() -> float:
	return (day - 1) * 24.0 + hour()


func season_index(for_day := -1) -> int:
	var d := day if for_day < 0 else for_day
	return ((d - 1) / DangerData.DAYS_PER_SEASON) % 4


func season() -> String:
	return DangerData.SEASONS[season_index()]


## Days left in this season, counting today.
func season_days_left() -> int:
	return DangerData.DAYS_PER_SEASON - (day - 1) % DangerData.DAYS_PER_SEASON


## The half-day (6 AM to 6 PM, 6 PM to 6 AM) we're in.
func current_period() -> int:
	return floori((abs_hours() - 6.0) / 12.0)


## "Day 3, morning" style label for a half-day period.
static func period_text(p: int) -> String:
	var start_hours := p * 12 + 6
	var d := start_hours / 24 + 1
	return "Day %d, %s" % [d, "daytime" if start_hours % 24 == 6 else "night"]


func _roll_weather(p: int) -> String:
	var d := (p * 12 + 6) / 24 + 1
	var table: Dictionary = DangerData.SEASON_WEATHER[DangerData.SEASONS[season_index(d)]]
	var total := 0
	for k in table:
		total += int(table[k])
	var roll := randi_range(1, total)
	for k in table:
		roll -= int(table[k])
		if roll <= 0:
			return k
	return "clear"


## Moves the weather on to the current half-day. Returns true if it changed.
func update_weather() -> bool:
	var p := current_period()
	if p == weather_period and weather_plan.size() >= DangerData.FORECAST_PERIODS:
		return false
	var before := weather()
	if weather_period < -900 or p - weather_period > DangerData.FORECAST_PERIODS or p < weather_period:
		weather_plan.clear()
	else:
		for i in mini(p - weather_period, weather_plan.size()):
			weather_plan.pop_front()
	weather_period = p
	while weather_plan.size() < DangerData.FORECAST_PERIODS:
		weather_plan.append(_roll_weather(p + weather_plan.size()))
	weather_changed.emit()
	return weather() != before


func weather() -> String:
	return weather_plan[0] if not weather_plan.is_empty() else "clear"


func weather_info() -> Dictionary:
	return DangerData.WEATHER.get(weather(), DangerData.WEATHER.clear)


## Whether bad weather or an event closes this: "ford", "pass" (everyone)
## or "pass_wagon" (wagons only).
func is_closed(kind: String) -> bool:
	if weather_info().get("closes", []).has(kind):
		return true
	for e in events:
		if (e.kind == "flood" and kind == "ford") or (e.kind == "rockslide" and kind.begins_with("pass")):
			return true
	return false


## Travel speed from the season and the weather. Half the effect in town.
func travel_factor(terrain: int, wagon: bool, in_town: bool) -> float:
	var f: float = weather_info().speed
	match season():
		"Spring":
			if DangerData.MUD_GROUND.has(terrain):
				f *= DangerData.MUD_FACTOR_WAGON if wagon else DangerData.MUD_FACTOR
		"Winter":
			f *= DangerData.WINTER_FACTOR
	if in_town:
		f = lerpf(1.0, f, 0.5)
	return f


## Horses get hungry faster in the cold and the heat.
func hunger_mult() -> float:
	var m: float = weather_info().get("hunger", 1.0)
	if season() == "Winter":
		m *= DangerData.WINTER_HUNGER
	return m


func sight_mult() -> float:
	return weather_info().get("sight", 1.0)


func difficulty_info() -> Dictionary:
	return DangerData.difficulty(difficulty)


func set_difficulty(key: String) -> void:
	if DangerData.DIFFICULTIES.has(key):
		difficulty = key
		dangers_changed.emit()


func set_hardcore(on: bool) -> void:
	hardcore = on
	dangers_changed.emit()


# Bandit gangs and the Sheriff.

func gang_open(key: String) -> bool:
	match str(DangerData.GANGS[key].needs):
		"outskirts": return has_outskirts
		"springs": return has_springs
		"territory": return has_territory
		"coast": return has_coast
	return true


## A gang is out of business for a while after a posse breaks it up.
func gang_active(key: String) -> bool:
	return gang_open(key) and play_time >= float(gangs_caught.get(key, -1.0))


func gang_patrolled(key: String) -> bool:
	return play_time < float(patrols.get(key, -1.0))


## Robberies reported against this gang, ever (posses need two).
func reports_against(key: String) -> int:
	return int(_report_counts.get(key, 0))


var _report_counts: Dictionary = {}  ## Gang -> robberies reported (saved).


func report_reward(r: Dictionary) -> int:
	return mini(DangerData.REPORT_REWARD_BASE + roundi(int(r.loss) * DangerData.REPORT_REWARD_SHARE), DangerData.REPORT_REWARD_MAX)


## Reports every robbery waiting to be told to the Sheriff. Returns the reward.
func report_robberies() -> int:
	var total := 0
	for r in robbery_reports:
		total += report_reward(r)
		var g: String = r.gang
		if g != "":
			_report_counts[g] = reports_against(g) + 1
			patrols[g] = play_time + DangerData.PATROL_TIME
			if not known_gangs.has(g):
				known_gangs.append(g)
			if reports_against(g) >= DangerData.HIDEOUT_REPORTS and not hideouts_known.has(g) and gang_active(g):
				hideouts_known.append(g)
	robbery_reports.clear()
	if total > 0:
		add_money(total, "Rewards")
	dangers_changed.emit()
	return total


func posse_price(key: String) -> int:
	return int(DangerData.GANGS[key].bounty) * DangerData.POSSE_PRICE_MULT


## Sends a posse after a gang whose hideout is known.
func send_posse(key: String) -> bool:
	if not hideouts_known.has(key) or posses.has(key) or not gang_active(key):
		return false
	if not spend_money(posse_price(key), "Posses"):
		return false
	posses[key] = play_time + DangerData.POSSE_TIME
	dangers_changed.emit()
	return true


## Called by the bandits node when a posse rides back. Returns the bounty.
func finish_posse(key: String) -> int:
	posses.erase(key)
	hideouts_known.erase(key)
	_report_counts[key] = 0
	gangs_caught[key] = play_time + DangerData.GANG_GONE_TIME
	var bounty := int(DangerData.GANGS[key].bounty)
	stat_add("posses")
	add_money(bounty, "Rewards")
	add_news("Posse breaks up %s! The Sheriff pays a $%d bounty to %s." % [DangerData.gang_name(key), bounty, company_name], 9)
	dangers_changed.emit()
	return bounty


# Guards.

func guard_wages() -> int:
	var w := escorts.size() * int(DangerData.ESCORT.wage)
	if has_shotgun:
		w += int(DangerData.SHOTGUN_RIDER.wage)
	return w


func hire_shotgun() -> bool:
	if has_shotgun or not has_wagon or not spend_money(DangerData.SHOTGUN_RIDER.hire, "Guards"):
		return false
	has_shotgun = true
	dangers_changed.emit()
	return true


func dismiss_shotgun() -> void:
	has_shotgun = false
	dangers_changed.emit()


func hire_escort() -> bool:
	if escorts.size() >= DangerData.MAX_ESCORTS or not spend_money(DangerData.ESCORT.hire, "Guards"):
		return false
	escorts.append("")
	dangers_changed.emit()
	return true


func assign_escort(index: int, courier_name: String) -> void:
	if index < 0 or index >= escorts.size():
		return
	for i in escorts.size():
		if escorts[i] == courier_name:
			escorts[i] = ""  # One escort per courier.
	escorts[index] = courier_name
	dangers_changed.emit()


func dismiss_escort(index: int) -> void:
	if index >= 0 and index < escorts.size():
		escorts.remove_at(index)
		dangers_changed.emit()


func has_escort(courier_name: String) -> bool:
	return courier_name != "" and escorts.has(courier_name)


# Insurance.

func insurance_price() -> int:
	return DangerData.INSURANCE_BASE + hired_count * DangerData.INSURANCE_PER_COURIER + (DangerData.INSURANCE_WAGON if has_wagon else 0)


func is_insured() -> bool:
	return abs_hours() < insured_until


## A policy that runs until 6 AM the next morning.
func buy_insurance() -> bool:
	if is_insured() or not spend_money(insurance_price(), "Insurance"):
		return false
	var h := abs_hours()
	insured_until = (day - 1) * 24.0 + 30.0 if hour() >= DAWN else (day - 1) * 24.0 + 6.0
	if insured_until <= h:
		insured_until += 24.0
	dangers_changed.emit()
	return true


func insurance_hours_left() -> float:
	return maxf(0.0, insured_until - abs_hours())


# Territory events.

func event_on(kind: String, town := "") -> bool:
	for e in events:
		if e.kind == kind and (town == "" or e.town == town):
			return true
	return false


func festival_town() -> String:
	for e in events:
		if e.kind == "festival":
			return e.town
	return ""


func buy_lanterns() -> bool:
	if has_lanterns or not spend_money(DangerData.LANTERNS_PRICE, "Gear"):
		return false
	has_lanterns = true
	gear_changed.emit()
	return true


## Out of town at night, couriers without lanterns go slower.
func night_travel_factor() -> float:
	if not is_night():
		return 1.0
	return DangerData.NIGHT_LANTERN_FACTOR if has_lanterns else DangerData.NIGHT_FACTOR


# --- Saving and loading -----------------------------------------------------------

const _SAVED_VARS := ["money", "mail_delivered", "parcels_delivered", "freight_delivered",
	"passengers_delivered", "out_of_town_delivered", "has_parcels", "has_outskirts", "has_springs",
	"active_bag", "has_cart", "using_cart", "player_modes_unlocked",
	"has_wagon", "wagon_type", "play_time", "has_bank_account", "bank_balance", "loan_owed",
	"loan_payment", "loan_timer", "clock", "day", "feed", "outskirts_open_time", "last_robbery_time",
	"guaranteed_robbery_at", "has_territory", "has_brakes", "has_team",
	"company_name", "company_color", "company_logo", "skill_xp", "bought_modes_with_cash",
	"difficulty", "hardcore", "weather_period", "has_shotgun", "insured_until", "has_lanterns",
	"has_railroad", "rail_auto", "has_mail_car", "rail_sent", "last_paper_day",
	"has_coast", "has_cabin", "river_sent", "hq_level", "imports_delivered", "last_ship",
	"challenge", "challenge_state", "tutorial_step", "traveled"]


func to_dict() -> Dictionary:
	var d := {"owned_bags": owned_bags.duplicate(), "horses": horses.duplicate(true),
		"owned_property": owned_property.duplicate(), "stage_upgrades": stage_upgrades.duplicate(),
		"built_roads": built_roads.duplicate(true), "explored": Marshalls.raw_to_base64(explored),
		"town_deliveries": town_deliveries.duplicate(), "ledger": ledger.duplicate(true),
		"reputation": reputation.duplicate(), "skills": skills.duplicate(), "materials": materials.duplicate(),
		"crafted": crafted.duplicate(), "plot_buildings": plot_buildings.duplicate(),
		"restored": restored.duplicate(), "construction": construction.duplicate(), "branches": branches.duplicate(),
		"weather_plan": weather_plan.duplicate(), "known_gangs": known_gangs.duplicate(), "patrols": patrols.duplicate(),
		"robbery_reports": robbery_reports.duplicate(true), "gangs_caught": gangs_caught.duplicate(),
		"hideouts_known": hideouts_known.duplicate(), "posses": posses.duplicate(), "events": events.duplicate(true),
		"escorts": escorts.duplicate(), "report_counts": _report_counts.duplicate(),
		"rail_shipments": rail_shipments.duplicate(true), "rivals": rivals.duplicate(true), "news": news.duplicate(true),
		"papers": papers.duplicate(true), "day_deliveries": day_deliveries.duplicate(),
		"wires": wires.duplicate(true), "bridges": bridges.duplicate(), "gov_done": gov_done.duplicate(),
		"achievements": achievements.duplicate(), "stats": stats.duplicate(), "year_marks": year_marks.duplicate()}
	for v in _SAVED_VARS:
		d[v] = get(v)
	return d


## Puts everything back to a new game. Doesn't emit signals: the scene reloads after.
func reset() -> void:
	money = STARTING_MONEY
	mail_delivered = 0
	parcels_delivered = 0
	freight_delivered = 0
	passengers_delivered = 0
	out_of_town_delivered = 0
	has_parcels = false
	has_outskirts = false
	has_springs = false
	has_territory = false
	has_brakes = false
	has_team = false
	stage_upgrades = []
	built_roads = []
	explored = PackedByteArray()
	fog_off = false
	town_deliveries = {}
	owned_bags = [0]
	active_bag = 0
	has_cart = false
	using_cart = false
	horses = []
	has_bank_account = false
	bank_balance = 0
	loan_owed = 0
	loan_payment = 0
	loan_timer = 0.0
	clock = 8.0 * DAY_LENGTH / 24.0
	day = 1
	feed = 0
	owned_property = []
	outskirts_open_time = -1.0
	last_robbery_time = -1.0
	guaranteed_robbery_at = -1.0
	hired_count = 0
	player_modes_unlocked = false
	has_wagon = false
	wagon_type = "cargo"
	play_time = 0.0
	company_name = CompanyData.DEFAULT_NAME
	company_color = 0
	company_logo = 0
	ledger = []
	reputation = {}
	skills = []
	skill_xp = 0
	bought_modes_with_cash = false
	materials = {}
	crafted = []
	plot_buildings = []
	restored = []
	construction = {}
	branches = []
	difficulty = "normal"
	hardcore = false
	weather_plan = []
	weather_period = -999
	known_gangs = []
	patrols = {}
	robbery_reports = []
	gangs_caught = {}
	hideouts_known = []
	posses = {}
	events = []
	has_lanterns = false
	has_shotgun = false
	escorts = []
	insured_until = -1.0
	_report_counts = {}
	has_railroad = false
	rail_auto = true
	has_mail_car = false
	rail_shipments = []
	rail_sent = 0
	rivals = {}
	news = []
	papers = []
	last_paper_day = 0
	day_deliveries = {}
	has_coast = false
	has_cabin = false
	river_sent = 0
	wires = []
	bridges = []
	hq_level = 0
	gov_done = []
	imports_delivered = 0
	last_ship = -1
	challenge = "free"
	challenge_state = ""
	tutorial_step = 0
	achievements = []
	stats = {}
	traveled = 0.0
	year_marks = {}
	fresh_start = false
	_apply_bag()


func apply_dict(d: Dictionary) -> void:
	reset()
	for v in _SAVED_VARS:
		if d.has(v):
			var value: Variant = d[v]
			if typeof(get(v)) == TYPE_INT:
				value = int(value)
			set(v, value)
	owned_bags.clear()
	for i in d.get("owned_bags", [0]):
		owned_bags.append(int(i))
	if has_parcels and not owns_bag(1):
		owned_bags.append(1)  # Older saves: the canvas bag now comes with parcels.
	horses = d.get("horses", []).duplicate(true)
	owned_property = d.get("owned_property", []).duplicate()
	stage_upgrades = d.get("stage_upgrades", []).duplicate()
	built_roads = d.get("built_roads", []).duplicate(true)
	explored = Marshalls.base64_to_raw(d.get("explored", ""))
	town_deliveries = d.get("town_deliveries", {}).duplicate()
	ledger = d.get("ledger", []).duplicate(true)
	for entry in ledger:
		entry.day = int(entry.day)
	reputation = d.get("reputation", {}).duplicate()
	skills = d.get("skills", []).duplicate()
	if player_modes_unlocked and not skills.has("modes"):
		skills.append("modes")  # Saves from before the skill tree: it was bought with cash.
		bought_modes_with_cash = true
	materials = d.get("materials", {}).duplicate()
	for m in materials:
		materials[m] = int(materials[m])
	crafted = d.get("crafted", []).duplicate()
	plot_buildings = d.get("plot_buildings", []).duplicate()
	restored = d.get("restored", []).duplicate()
	construction = d.get("construction", {}).duplicate()
	branches = d.get("branches", []).duplicate()
	weather_plan = d.get("weather_plan", []).duplicate()
	known_gangs = d.get("known_gangs", []).duplicate()
	patrols = d.get("patrols", {}).duplicate()
	robbery_reports = d.get("robbery_reports", []).duplicate(true)
	gangs_caught = d.get("gangs_caught", {}).duplicate()
	hideouts_known = d.get("hideouts_known", []).duplicate()
	posses = d.get("posses", {}).duplicate()
	events = d.get("events", []).duplicate(true)
	escorts = d.get("escorts", []).duplicate()
	_report_counts = d.get("report_counts", {}).duplicate()
	for k in _report_counts:
		_report_counts[k] = int(_report_counts[k])
	rail_shipments = d.get("rail_shipments", []).duplicate(true)
	rivals = d.get("rivals", {}).duplicate(true)
	for key in rivals:
		var r: Dictionary = rivals[key]
		r.taken = int(r.get("taken", 0))
		r.contracts = int(r.get("contracts", 0))
		for k in ["bought", "warned"]:
			if not r.has(k):
				r[k] = []
		if not r.has("seen"):
			r.seen = {}
	news = d.get("news", []).duplicate(true)
	for n in news:
		n.day = int(n.day)
		n.weight = int(n.weight)
	papers = d.get("papers", []).duplicate(true)
	day_deliveries = d.get("day_deliveries", {}).duplicate()
	wires = d.get("wires", []).duplicate(true)
	bridges = d.get("bridges", []).duplicate()
	gov_done = d.get("gov_done", []).duplicate()
	achievements = d.get("achievements", []).duplicate()
	stats = d.get("stats", {}).duplicate()
	for k in stats:
		stats[k] = int(stats[k])
	year_marks = d.get("year_marks", {}).duplicate()
	if not d.has("tutorial_step"):
		tutorial_step = -1  # Saves from before the tutorial: they know the ropes.
	if not ProgressData.CHALLENGES.has(challenge):
		challenge = "free"
	if not has_wagon:
		has_shotgun = false
	if has_outskirts and outskirts_open_time < 0.0:
		outskirts_open_time = play_time
	if horses.is_empty() and d.get("has_horse", false):  # Saves from before the stable kept several.
		horses.append({"name": HORSE_NAMES[0], "hunger": 0.0})
	_apply_bag()


func _apply_bag() -> void:
	bag_capacity = BAGS[active_bag].capacity
	bag_letters_only = BAGS[active_bag].letters_only


func slot_path(n: int, auto := false) -> String:
	return "user://depot_slot_%d%s.json" % [n, "_auto" if auto else ""]


## Older versions kept one save: it becomes slot 1 (if slot 1 is empty).
func migrate_old_save() -> void:
	if FileAccess.file_exists(OLD_SAVE_PATH) and not FileAccess.file_exists(slot_path(1)):
		DirAccess.rename_absolute(OLD_SAVE_PATH, slot_path(1))


func has_save(n := -1, auto := false) -> bool:
	return FileAccess.file_exists(slot_path(slot if n < 0 else n, auto))


## Any save at all, in any slot.
func has_any_save() -> bool:
	return not newest_save().is_empty()


## Writes this game to its slot (or the slot's autosave file).
func write_save(data: Dictionary, auto := false) -> bool:
	var f := FileAccess.open(slot_path(slot, auto), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	return true


func read_save(n := -1, auto := false) -> Dictionary:
	if not has_save(n, auto):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(slot_path(slot if n < 0 else n, auto)))
	return parsed if parsed is Dictionary else {}


func delete_slot(n: int) -> void:
	for auto in [false, true]:
		if FileAccess.file_exists(slot_path(n, auto)):
			DirAccess.remove_absolute(slot_path(n, auto))


## {"slot": n, "auto": bool, "time": unix seconds} of the latest save, or {}.
func newest_save() -> Dictionary:
	var best := {}
	for n in range(1, SLOTS + 1):
		for auto in [false, true]:
			var path := slot_path(n, auto)
			if FileAccess.file_exists(path):
				var t := FileAccess.get_modified_time(path)
				if best.is_empty() or t > int(best.time):
					best = {"slot": n, "auto": auto, "time": t}
	return best


## One line about a save, for the slot lists.
func save_summary(data: Dictionary) -> String:
	if data.is_empty():
		return "Empty"
	var st: Dictionary = data.get("state", {})
	var ch: String = st.get("challenge", "free")
	var d := int(st.get("day", 1))
	return "%s  ·  Day %d, %d  ·  $%d  ·  %s" % [str(st.get("company_name", CompanyData.DEFAULT_NAME)), d,
		ProgressData.year_of(d), int(st.get("money", 0)) + int(st.get("bank_balance", 0)),
		ProgressData.CHALLENGES.get(ch, ProgressData.CHALLENGES.free).name]


## Loads a slot (its own save, or its autosave): restores this state now and
## the map once the game scene starts.
func load_game(n := -1, auto := false) -> bool:
	if n < 0:
		n = slot
	var data := read_save(n, auto)
	if data.is_empty() or not data.has("state"):
		return false
	apply_dict(data.state)
	slot = n
	pending_load = data
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(MAIN_SCENE)
	return true


## The newest save of all, from the title screen.
func continue_game() -> bool:
	var best := newest_save()
	return not best.is_empty() and load_game(int(best.slot), bool(best.auto))


## A fresh company in a slot. options: company, difficulty, hardcore, challenge, tutorial.
func new_game(options := {}) -> void:
	reset()
	slot = int(options.get("slot", slot))
	if str(options.get("company", "")).strip_edges() != "":
		company_name = str(options.company).strip_edges().left(28)
	difficulty = str(options.get("difficulty", "normal"))
	hardcore = bool(options.get("hardcore", false))
	challenge = str(options.get("challenge", "free"))
	tutorial_step = 0 if options.get("tutorial", true) else -1
	fresh_start = true
	pending_load = {}
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(MAIN_SCENE)


func quit_to_title() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(TITLE_SCENE)
