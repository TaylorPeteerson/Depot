class_name OrderBoard
extends Node
## Creates new orders over time: mail at the Post Office, and parcels at the
## General Store once they are unlocked. Once the outskirts open up, also
## orders out to farms, the ranch and the mine, and back into town. Later,
## Copper Springs, freight for the cargo wagon and passengers for the stagecoach.
## Only offers orders the company can actually carry with the gear and
## couriers it has. Contract shipments are added here too, by ContractBoard.

signal orders_changed(orders: Array[Order])
## Nobody took an order in time (a telegram, or an order that waited too long).
signal order_gave_up(order: Order)

@export var town_map: TownMap
@export var max_orders := 4
@export var max_orders_with_parcels := 6
@export var max_orders_per_hired_courier := 2
@export var seconds_between_orders := 5.0
@export var tiles_per_extra_dollar := 4
@export var extra_orders_with_outskirts := 3
@export var extra_orders_with_springs := 3
@export var extra_orders_with_wagon := 2
@export var extra_orders_with_territory := 4
@export var inbound_chance := 0.4  ## Share of out-of-town orders that start out of town.

## How often each kind of order turns up, once it's unlocked.
const KIND_WEIGHTS := {
	"mail": 1.0,
	"parcel": 0.8,
	"outskirts": 0.9,
	"springs": 0.9,
	"freight": 0.6,
	"passenger": 0.7,
	"telegram": 0.5,
	"territory": 1.3,
	"valuable": 0.35,
	"rail": RailData.RAIL_ORDER_WEIGHT,
	"river": 0.8,
	"wire": RiverData.WIRED_TELEGRAM_WEIGHT,
}

## Base pay before the distance bonus.
const BASE_PAY := {
	Order.Size.LETTER: 3,
	Order.Size.SMALL: 6,
	Order.Size.MEDIUM: 9,
	Order.Size.LARGE: 13,
	Order.Size.XLARGE: 22,
	Order.Size.FREIGHT: 30,
	Order.Size.PASSENGER: 12,
	Order.Size.TELEGRAM: 14,
	Order.Size.SACK: 10,
	Order.Size.VALUABLE: DangerData.VALUABLE_BASE_PAY,
	Order.Size.PAYMENT: 0,
}
## How often each parcel size shows up, compared to the others.
const PARCEL_WEIGHTS := {
	Order.Size.SMALL: 45,
	Order.Size.MEDIUM: 30,
	Order.Size.LARGE: 15,
	Order.Size.XLARGE: 10,
}
const PARCEL_SHOP := "General Store"
const POST_OFFICE := "Post Office"
const SPRINGS_POST_OFFICE := "Springs Post Office"
const SPRINGS_SHOP := "Springs Store"
const HOTEL := "Hotel"
const SPRINGS_HOTEL := "Springs Hotel"
## Buildings that never get parcels (the telegraph office only sends messages).
const NO_PARCELS := ["Telegraph Office"]
## Freight runs: [from, to]. Springs ones need Copper Springs open.
const FREIGHT_RUNS := [
	["Sawmill", "General Store"], ["Sawmill", "Blacksmith"], ["Silver Creek Mine", "Bank"],
	["Carver Farm", "General Store"], ["Ostrander Farm", "General Store"], ["Pruitt Farm", "General Store"],
	["General Store", "Silver Creek Mine"], ["General Store", "Hollis Ranch"], ["Blacksmith", "Silver Creek Mine"],
	["Sawmill", "Springs Store"], ["Silver Creek Mine", "Assay Office"], ["Feed & Seed", "Hollis Ranch"],
	["Pruitt Farm", "Feed & Seed"], ["Springs Store", "General Store"],
	["Silver Creek Mine", "Smelter"], ["Smelter", "Assay Office"], ["Sawmill", "Juniper Store"],
	["Juniper Mill", "General Store"], ["Grange Hall", "Quartermaster"], ["Mesa Store", "Sutler's Store"],
	["Quartermaster", "Springs Store"], ["General Store", "Mesa Store"], ["Hollis Ranch", "Quartermaster"],
]
## Where passengers come and go: town hotels and a few places they work.
const PASSENGER_PLACES := ["Silver Creek Mine", "Hollis Ranch", "Sawmill"]

## Section headings in the orders list.
const SECTION_LETTERS := "Letters  (Post Office)"
const SECTION_PARCELS := "Parcels"
const SECTION_AWAY := "Out of town"
const SECTION_SPRINGS := "Copper Springs"
const SECTION_TERRITORY := "Across the territory"
const SECTION_WAGON := "Wagon work"
const SECTION_CONTRACT := "Contract shipments"
const SECTION_TELEGRAM := "Telegrams  (urgent!)"
const TELEGRAPH := "Telegraph Office"
## Local mail goes to the Telegraph Office this many times more often than elsewhere.
const TELEGRAPH_MAIL_WEIGHT := 4
## Telegrams pay this much per tile of distance (letters pay 1 per 4).
const TELEGRAM_PAY_PER_TILE := 0.5
const SECTION_BRANCHES := "Branch offices"
const SECTION_VALUABLES := "Strongboxes  (horse or cargo wagon)"
const SECTION_RAIL := "Off the train  (depots)"
const SECTION_RIVER := "Off the boat  (landings)"
const SECTION_GOV := "Government mail"
const SECTIONS := [SECTION_TELEGRAM, SECTION_GOV, SECTION_VALUABLES, SECTION_CONTRACT, RiverData.SECTION_IMPORTS, SECTION_RAIL, SECTION_RIVER, SECTION_LETTERS, SECTION_PARCELS, SECTION_AWAY, SECTION_SPRINGS, SECTION_TERRITORY, SECTION_WAGON, SECTION_BRANCHES]

var orders: Array[Order] = []
var _next_id := 1
var _timer := 0.0
var _branch_timer := 0.0
var _patience_timer := 0.0


func _ready() -> void:
	GameState.gear_changed.connect(prune)
	# Start with a couple of orders so the player has something to do right away.
	spawn_mail()
	spawn_mail()


func _process(delta: float) -> void:
	# Night: business stops until 6 AM. No new orders, and the ones waiting
	# don't get older (no giving up, no rivals taking them, deadlines hold).
	if GameState.is_night():
		for o in orders:
			o.created += delta
			if o.deadline > 0.0:
				o.deadline += delta
		return
	# Telegrams nobody picked up in time are sent some other way. Rush parcels
	# still waiting when time's up are just ordinary parcels now.
	var stale: Array[Order] = []
	var expired_rush := false
	for o in orders:
		if o.deadline <= 0.0 or o.time_left() > 0.0:
			continue
		if o.is_telegram():
			stale.append(o)
		elif o.special == "rush":
			o.special = ""
			o.deadline = 0.0
			expired_rush = true
	for o in stale:
		remove_order(o)
		order_gave_up.emit(o)
	if expired_rush:
		orders_changed.emit(orders)
	# Orders nobody takes for a long time are sent some other way (reputation drops).
	_patience_timer += delta
	if _patience_timer >= 5.0:
		_patience_timer = 0.0
		var old := orders.filter(func(o: Order) -> bool:
			return o.contract_id == 0 and not o.is_telegram() and GameState.play_time - o.created > patience(o))
		for o in old:
			remove_order(o)
			order_gave_up.emit(o)
	_branch_timer += delta
	if _branch_timer >= CompanyData.BRANCH_ORDER_INTERVAL:
		_branch_timer = 0.0
		for town in GameState.branches:
			if branch_count(town) < branch_limit(town):
				spawn_branch(town)
	_timer += delta
	if _timer >= seconds_between_orders:
		_timer = 0.0
		if regular_count() < order_limit():
			spawn_random()


## Seconds an order waits for a courier before the customer gives up. Towns on
## your telegraph line wire ahead, so they wait longer.
func patience(o: Order) -> float:
	var p := town_map.find_building(o.pickup)
	var d := town_map.find_building(o.destination)
	for b in [p, d]:
		if b and town_map.town_of(b) != "" and town_map.town_of(b) != TownMap.HOME_NAME and GameState.is_wired(town_map.town_of(b)):
			return CompanyData.ORDER_PATIENCE * RiverData.WIRED_PATIENCE
	return CompanyData.ORDER_PATIENCE


## Orders not tied to a contract (contract shipments don't count toward the limit).
func regular_count() -> int:
	return orders.filter(func(o: Order) -> bool: return o.contract_id == 0 and o.branch == "").size()


# --- Branch offices ----------------------------------------------------------------

func branch_count(town: String) -> int:
	return orders.filter(func(o: Order) -> bool: return o.branch == town).size()


## A branch posts a few orders of its own, more with more couriers there.
func branch_limit(town: String) -> int:
	var staff := get_tree().get_nodes_in_group("couriers").filter(func(c: Courier) -> bool: return c.branch == town).size()
	return CompanyData.BRANCH_BASE_ORDERS + staff * CompanyData.BRANCH_ORDERS_PER_COURIER


## Local mail and parcels within a branch's town.
func spawn_branch(town: String) -> void:
	var t := town_map.town_by_name(town)
	if t.is_empty():
		return
	var size := _letter_or_parcel()
	var hub := town_map.find_building(t.post if size == Order.Size.LETTER else t.store)
	var choices := town_map.buildings_in(town).filter(func(b: TownBuilding) -> bool:
		return b != hub and (size == Order.Size.LETTER or not NO_PARCELS.has(b.name)))
	if hub == null or choices.is_empty():
		return
	var from := hub
	var to: TownBuilding = choices.pick_random()
	if randf() < 0.3:
		# Now and then someone in town sends something back to the office.
		from = to
		to = hub
	var order := _add(from, to, size, SECTION_BRANCHES)
	if order:
		order.branch = town


func order_limit() -> int:
	var limit := max_orders_with_parcels if GameState.has_parcels else max_orders
	if GameState.has_outskirts:
		limit += extra_orders_with_outskirts
	if GameState.has_springs:
		limit += extra_orders_with_springs
	if GameState.has_wagon:
		limit += extra_orders_with_wagon
	if GameState.has_territory:
		limit += extra_orders_with_territory
	if GameState.is_built("office"):
		limit += CompanyData.OFFICE_EXTRA_ORDERS
	if GameState.has_coast:
		limit += 3
	limit += int(GameState.hq_perk("orders", 0.0))
	return limit + GameState.hired_count * max_orders_per_hired_courier


func available_kinds() -> Array[String]:
	var kinds: Array[String] = ["mail"]
	if GameState.has_parcels:
		kinds.append("parcel")
	if GameState.has_outskirts:
		kinds.append("outskirts")
	if GameState.has_springs:
		kinds.append("springs")
	if GameState.has_wagon:
		kinds.append("freight" if GameState.wagon_type == "cargo" else "passenger")
	if GameState.has_outskirts:
		kinds.append("telegram")
	if GameState.has_territory:
		kinds.append("territory")
	if GameState.has_outskirts and (GameState.has_horse() or (GameState.has_wagon and GameState.wagon_type == "cargo")):
		kinds.append("valuable")
	if GameState.has_railroad:
		kinds.append("rail")
	if GameState.has_coast:
		kinds.append("river")
	if GameState.wired_count() > 0:
		kinds.append("wire")
	return kinds


## How often a kind turns up right now (seasons and events change it).
func _kind_weight(k: String) -> float:
	var w: float = KIND_WEIGHTS[k]
	if k == "freight" and GameState.season() == "Autumn":
		w *= DangerData.AUTUMN_FREIGHT
	if k == "valuable" and GameState.event_on("gold_strike"):
		w *= 4.0
	if k == "wire":
		w *= GameState.wired_count()
	return w


func spawn_random() -> void:
	var kinds := available_kinds()
	var total := 0.0
	for k in kinds:
		total += _kind_weight(k)
	var roll := randf() * total
	for k in kinds:
		roll -= _kind_weight(k)
		if roll <= 0.0:
			match k:
				"mail": spawn_mail()
				"parcel": spawn_parcel()
				"outskirts": spawn_outskirts()
				"springs": spawn_springs()
				"freight": spawn_freight()
				"passenger": spawn_passenger()
				"telegram": spawn_telegram()
				"territory": spawn_territory()
				"valuable": spawn_valuable()
				"rail": spawn_rail()
				"river": spawn_river()
				"wire": spawn_wired_telegram()
			return


func remove_order(order: Order) -> void:
	orders.erase(order)
	orders_changed.emit(orders)


## Drops any order the company can no longer carry (e.g. after firing a courier).
func prune() -> void:
	var before := orders.size()
	orders = orders.filter(func(o: Order) -> bool: return GameState.company_could_carry(o))
	if orders.size() != before:
		orders_changed.emit(orders)


func spawn_mail() -> void:
	var choices := town_map.delivery_buildings()
	if choices.is_empty():
		return
	# Local mail goes to the Telegraph Office more than anywhere else.
	var weighted: Array = []
	for b in choices:
		for i in (TELEGRAPH_MAIL_WEIGHT if b.name == TELEGRAPH else 1):
			weighted.append(b)
	var dest: TownBuilding = weighted.pick_random()
	_add(town_map.post_office(), dest, Order.Size.LETTER)


## An urgent message that has to reach the Telegraph Office fast. Pays well,
## but the deadline is tight: only enough time to get there briskly from the
## Post Office. Late telegrams pay almost nothing.
func spawn_telegram() -> void:
	var office := town_map.find_building(TELEGRAPH)
	var places := town_map.buildings.filter(func(b: TownBuilding) -> bool:
		return b != office and GameState.is_open(b.name) and town_map.is_unlocked(b) and not b.territory \
			and not b.is_post_office and not b.station)
	if places.is_empty():
		return
	var from: TownBuilding = places.pick_random()
	var order := _add(from, office, Order.Size.TELEGRAM, SECTION_TELEGRAM)
	if order == null:
		return
	var there := town_map.find_path(town_map.post_office().door_world(), from.door_world()).size()
	var back := town_map.find_path(from.door_world(), office.door_world()).size()
	order.pay = BASE_PAY[Order.Size.TELEGRAM] + roundi(back * TELEGRAM_PAY_PER_TILE)
	# Seconds on foot along roads (about 2.5 tiles a second), with some slack.
	order.deadline = GameState.play_time + (there + back) / 2.5 * 1.4 + 25.0
	orders_changed.emit(orders)


func spawn_parcel() -> void:
	var shop := town_map.find_building(PARCEL_SHOP)
	var choices := town_map.town_buildings().filter(func(b: TownBuilding) -> bool:
		return b != shop and not NO_PARCELS.has(b.name))
	var size: int = _pick_parcel_size()
	if size >= 0:
		_add(shop, choices.pick_random(), size)


## An order out to a place outside town, or one coming back in.
## Letters come from (and go to) the Post Office; parcels the General Store.
func spawn_outskirts() -> void:
	var places := town_map.outskirts_places()
	if places.is_empty():
		return
	var place: TownBuilding = places.pick_random()
	var size := _letter_or_parcel()
	var in_town := town_map.find_building(POST_OFFICE if size == Order.Size.LETTER else PARCEL_SHOP)
	if randf() < inbound_chance:
		_add(place, in_town, size)
	else:
		_add(in_town, place, size)


## Copper Springs: local mail and parcels there, or between the two towns.
func spawn_springs() -> void:
	var size := _letter_or_parcel()
	var letter := size == Order.Size.LETTER
	var springs_hub := town_map.find_building(SPRINGS_POST_OFFICE if letter else SPRINGS_SHOP)
	if randf() < 0.5:
		var choices := town_map.springs_buildings().filter(func(b: TownBuilding) -> bool: return b != springs_hub)
		_add(springs_hub, choices.pick_random(), size, SECTION_SPRINGS)
	else:
		var home_hub := town_map.find_building(POST_OFFICE if letter else PARCEL_SHOP)
		if randf() < 0.5:
			_add(home_hub, springs_hub, size, SECTION_SPRINGS)
		else:
			_add(springs_hub, home_hub, size, SECTION_SPRINGS)


## The territory towns: local mail and parcels in one of them, or mail and
## parcels between any two towns (at least one of them out in the territory).
func spawn_territory() -> void:
	var size := _letter_or_parcel()
	var key := "post" if size == Order.Size.LETTER else "store"
	var towns := town_map.known_towns()
	var far := towns.filter(func(t: Dictionary) -> bool: return t.unlock == "territory" or t.unlock == "coast")
	if far.is_empty():
		return
	var here: Dictionary = _pick_by_rep(far)
	var hub := town_map.find_building(here[key])
	if randf() < 0.35:
		var choices := town_map.buildings_in(here.name).filter(func(b: TownBuilding) -> bool: return b != hub)
		_add(hub, choices.pick_random(), size, SECTION_TERRITORY)
		return
	var others := towns.filter(func(t: Dictionary) -> bool: return t.name != here.name)
	var there: Dictionary = others.pick_random()
	var other_hub := town_map.find_building(there[key])
	if randf() < 0.5:
		_add(hub, other_hub, size, SECTION_TERRITORY)
	else:
		_add(other_hub, hub, size, SECTION_TERRITORY)


## Towns that think well of you send more work your way, and towns on your
## telegraph line more still.
func _pick_by_rep(towns: Array) -> Dictionary:
	var total := 0.0
	for t: Dictionary in towns:
		total += _town_weight(t.name)
	var roll := randf() * total
	for t: Dictionary in towns:
		roll -= _town_weight(t.name)
		if roll <= 0.0:
			return t
	return towns[-1]


func _town_weight(town: String) -> float:
	var w := 20.0 + GameState.rep(town)
	if GameState.is_wired(town) and town != TownMap.HOME_NAME:
		w *= RiverData.WIRED_ORDER_WEIGHT
	return w


## A sack of mail for a timetabled run between two post offices. Goes
## straight to the courier on the run, so it never shows in the list.
func make_line_order(pickup: TownBuilding, dest: TownBuilding, size: Order.Size) -> Order:
	if pickup == null or dest == null or pickup == dest:
		return null
	var order := Order.new(_next_id, pickup.name, dest.name, pay_for(pickup, dest, size), size)
	order.out_of_town = true
	order.section = SECTION_TERRITORY
	_next_id += 1
	return order


## Crates of lumber, ore, grain and supplies, for the cargo wagon.
func spawn_freight() -> void:
	var runs := FREIGHT_RUNS.filter(func(r: Array) -> bool:
		return _open(r[0]) and _open(r[1]))
	if runs.is_empty():
		return
	var run: Array = runs.pick_random()
	_add(town_map.find_building(run[0]), town_map.find_building(run[1]), Order.Size.FREIGHT, SECTION_WAGON)


## A strongbox of gold, silver or payroll. Pays very well, and bandits know it.
func spawn_valuable() -> void:
	var runs := DangerData.VALUABLE_RUNS.filter(func(r: Array) -> bool:
		return _open(r[0]) and _open(r[1]) and _area_open(r[2]))
	if GameState.event_on("gold_strike"):
		var mine := runs.filter(func(r: Array) -> bool: return r[0] == "Silver Creek Mine")
		if not mine.is_empty() and randf() < 0.7:
			runs = mine
	if runs.is_empty():
		return
	var run: Array = runs.pick_random()
	var from := town_map.find_building(run[0])
	var to := town_map.find_building(run[1])
	var order := _add(from, to, Order.Size.VALUABLE, SECTION_VALUABLES)
	if order:
		var tiles := town_map.find_path(from.door_world(), to.door_world()).size()
		order.pay = roundi((DangerData.VALUABLE_BASE_PAY + tiles / DangerData.VALUABLE_TILES_PER_DOLLAR) * rep_multiplier(from, to) * _festival_mult(from, to))
		orders_changed.emit(orders)


## Milestone 8: express goods and mail off the train, from a depot to someone
## in its town, or now and then something going out on the train.
func spawn_rail() -> void:
	var depots := town_map.buildings.filter(func(b: TownBuilding) -> bool: return b.station and town_map.is_unlocked(b))
	if depots.is_empty():
		return
	var depot: TownBuilding = depots.pick_random()
	var town := town_map.town_of(depot)
	var size := _letter_or_parcel()
	if randf() < RailData.RAIL_FREIGHT_CHANCE and GameState.company_could_carry(Order.new(0, "", "", 0, Order.Size.FREIGHT)):
		size = Order.Size.FREIGHT
	var choices := town_map.buildings_in(town).filter(func(b: TownBuilding) -> bool:
		return size == Order.Size.LETTER or not NO_PARCELS.has(b.name))
	if choices.is_empty():
		return
	var other: TownBuilding = choices.pick_random()
	var order: Order
	if randf() < RailData.RAIL_OUTBOUND_CHANCE:
		order = _add(other, depot, size, SECTION_RAIL)
	else:
		order = _add(depot, other, size, SECTION_RAIL)
	if order:
		order.pay += RailData.RAIL_ORDER_BONUS
		orders_changed.emit(orders)


## Milestone 9: goods and mail off the steamboats, from a landing to someone in
## its town, or something going out on the boat.
func spawn_river() -> void:
	var landings := town_map.buildings.filter(func(b: TownBuilding) -> bool: return b.landing and town_map.is_unlocked(b))
	if landings.is_empty():
		return
	var landing: TownBuilding = landings.pick_random()
	var town := town_map.town_of(landing)
	var size := _letter_or_parcel()
	if randf() < 0.3 and GameState.company_could_carry(Order.new(0, "", "", 0, Order.Size.FREIGHT)):
		size = Order.Size.FREIGHT
	var choices := town_map.buildings_in(town).filter(func(b: TownBuilding) -> bool:
		return size == Order.Size.LETTER or not NO_PARCELS.has(b.name))
	if choices.is_empty():
		return
	var other: TownBuilding = choices.pick_random()
	var order: Order
	if randf() < 0.3:
		order = _add(other, landing, size, SECTION_RIVER)
	else:
		order = _add(landing, other, size, SECTION_RIVER)
	if order:
		order.pay += 3
		orders_changed.emit(orders)


## Milestone 9: crates off a ship at Port Ransome, for a store somewhere in the
## territory. Freight for a cargo wagon if the company has one, else big parcels.
func spawn_import() -> bool:
	var from := town_map.find_building(RiverData.IMPORT_FROM)
	var stores := RiverData.IMPORT_TO.filter(func(n: String) -> bool: return _open(n))
	if from == null or stores.is_empty() or not town_map.is_unlocked(from):
		return false
	# The biggest crate the company can carry: freight, else big parcels.
	var size := Order.Size.MEDIUM
	for big in [Order.Size.FREIGHT, Order.Size.XLARGE, Order.Size.LARGE]:
		if GameState.company_could_carry(Order.new(0, "", "", 0, big)):
			size = big
			break
	var order := _add(from, town_map.find_building(stores.pick_random()), size, RiverData.SECTION_IMPORTS)
	if order == null:
		return false
	order.tag = "import"
	order.pay = roundi(order.pay * RiverData.IMPORT_PAY_MULT)
	orders_changed.emit(orders)
	return true


## Milestone 9: a telegram wired in to a town on your telegraph line, from its
## post office (the wire desk) to someone in town. Same deadline rules as at home.
func spawn_wired_telegram() -> void:
	var towns := town_map.known_towns().filter(func(t: Dictionary) -> bool:
		return t.name != TownMap.HOME_NAME and GameState.is_wired(t.name))
	if towns.is_empty():
		return
	var t: Dictionary = towns.pick_random()
	var desk := town_map.find_building(t.post)
	var places := town_map.buildings_in(t.name).filter(func(b: TownBuilding) -> bool: return b != desk and GameState.is_open(b.name))
	if desk == null or places.is_empty():
		return
	var to: TownBuilding = places.pick_random()
	var order := _add(desk, to, Order.Size.TELEGRAM, SECTION_TELEGRAM)
	if order == null:
		return
	var across := town_map.find_path(desk.door_world(), to.door_world()).size()
	order.pay = BASE_PAY[Order.Size.TELEGRAM] + 6 + roundi(across * TELEGRAM_PAY_PER_TILE)
	# Someone has to be in town to run it: a generous deadline, as from the edge of town.
	order.deadline = GameState.play_time + across / 2.5 * 1.4 + 60.0
	orders_changed.emit(orders)


func _area_open(key: String) -> bool:
	match key:
		"outskirts": return GameState.has_outskirts
		"springs": return GameState.has_springs
		"territory": return GameState.has_territory
	return true


## A town's festival: a burst of orders to and from it.
func spawn_festival(town: String) -> void:
	var t := town_map.town_by_name(town)
	if t.is_empty():
		return
	for i in DangerData.FESTIVAL_ORDERS:
		var size := _letter_or_parcel()
		var hub := town_map.find_building(t.post if size == Order.Size.LETTER else t.store)
		var choices := town_map.buildings_in(town).filter(func(b: TownBuilding) -> bool:
			return b != hub and (size == Order.Size.LETTER or not NO_PARCELS.has(b.name)))
		if hub and not choices.is_empty():
			_add(hub, choices.pick_random(), size)


func _festival_mult(pickup: TownBuilding, dest: TownBuilding) -> float:
	var f := GameState.festival_town()
	if f != "" and (town_map.town_of(pickup) == f or town_map.town_of(dest) == f):
		return DangerData.FESTIVAL_PAY
	return 1.0


## Travellers for the stagecoach, from a hotel to another town or a place out of town.
func spawn_passenger() -> void:
	var places: Array = PASSENGER_PLACES.duplicate()
	if GameState.has_springs:
		places.append(SPRINGS_HOTEL)
		places.append(SPRINGS_HOTEL)  # The busiest run.
	if GameState.has_territory:
		for t in TownMap.TERRITORY_TOWNS:
			places.append(t.hotel)
	if GameState.has_coast:
		for t in RiverData.TOWNS:
			places.append(t.hotel)
	var other: String = places.pick_random()
	if randf() < 0.5:
		_add(town_map.find_building(HOTEL), town_map.find_building(other), Order.Size.PASSENGER, SECTION_WAGON)
	else:
		_add(town_map.find_building(other), town_map.find_building(HOTEL), Order.Size.PASSENGER, SECTION_WAGON)


func _open(building_name: String) -> bool:
	var b := town_map.find_building(building_name)
	return town_map.is_unlocked(b)


func _letter_or_parcel() -> Order.Size:
	if GameState.has_parcels and randf() < 0.45:
		var size := _pick_parcel_size()
		if size >= 0:
			return size as Order.Size
	return Order.Size.LETTER


## A random parcel size that someone in the company can carry, or -1.
func _pick_parcel_size() -> int:
	var sizes: Array = []
	var total := 0
	for size in PARCEL_WEIGHTS:
		if GameState.company_could_carry(Order.new(0, "", "", 0, size)):
			sizes.append(size)
			total += PARCEL_WEIGHTS[size]
	if sizes.is_empty():
		return -1
	var roll := randi_range(1, total)
	for size in sizes:
		roll -= PARCEL_WEIGHTS[size]
		if roll <= 0:
			return size
	return -1


## What an order between two buildings pays: a base by size, plus distance.
func pay_for(pickup: TownBuilding, dest: TownBuilding, size: Order.Size) -> int:
	var tiles := town_map.find_path(pickup.door_world(), dest.door_world()).size()
	var base: int = BASE_PAY[size] + tiles / tiles_per_extra_dollar
	return roundi(base * rep_multiplier(pickup, dest) * _festival_mult(pickup, dest) * GameState.hq_perk("pay", 1.0))


## Towns that think well of you pay more: the average of both ends.
func rep_multiplier(pickup: TownBuilding, dest: TownBuilding) -> float:
	var a := town_map.town_of(pickup)
	var b := town_map.town_of(dest)
	a = TownMap.HOME_NAME if a == "" else a
	b = TownMap.HOME_NAME if b == "" else b
	return (GameState.rep_pay_mult(a) + GameState.rep_pay_mult(b)) / 2.0


func _add(pickup: TownBuilding, dest: TownBuilding, size: Order.Size, section := "") -> Order:
	if pickup == null or dest == null or pickup == dest:
		return null
	var order := Order.new(_next_id, pickup.name, dest.name, pay_for(pickup, dest, size), size)
	order.out_of_town = town_map.town_of(pickup) != TownMap.HOME_NAME or town_map.town_of(dest) != TownMap.HOME_NAME
	order.section = section if section != "" else _default_section(order)
	if not GameState.company_could_carry(order):
		return null
	if order.is_parcel() and GameState.has_outskirts and section != SECTION_CONTRACT and section != RiverData.SECTION_IMPORTS:
		_make_special(order, pickup, dest)
	orders.append(order)
	_next_id += 1
	orders_changed.emit(orders)
	return order


## Some parcels are fragile, in a rush, or cash on delivery.
func _make_special(order: Order, pickup: TownBuilding, dest: TownBuilding) -> void:
	var roll := randf()
	for kind in DangerData.SPECIAL_CHANCE:
		roll -= DangerData.SPECIAL_CHANCE[kind]
		if roll < 0.0:
			if kind == "cod" and not order.out_of_town:
				return
			order.special = kind
			break
	match order.special:
		"fragile":
			order.pay = roundi(order.pay * DangerData.FRAGILE_PAY)
		"rush":
			# Time to get there from the Post Office and across, on foot, with some slack.
			var there := town_map.find_path(town_map.post_office().door_world(), pickup.door_world()).size()
			var across := town_map.find_path(pickup.door_world(), dest.door_world()).size()
			order.deadline = GameState.play_time + (there + across) / 2.5 * 1.6 + 45.0
		"cod":
			order.cod_amount = randi_range(DangerData.COD_MIN / 5, DangerData.COD_MAX / 5) * 5


func _default_section(order: Order) -> String:
	if order.out_of_town:
		return SECTION_AWAY
	return SECTION_PARCELS if order.is_parcel() else SECTION_LETTERS


## Adds one shipment for a contract. Returns it, or null.
func add_contract_order(contract_id: int, pickup: String, destination: String, size: Order.Size, pay: int, section := SECTION_CONTRACT) -> Order:
	var order := _add(town_map.find_building(pickup), town_map.find_building(destination), size, section)
	if order:
		order.pay = pay
		order.contract_id = contract_id
		orders_changed.emit(orders)
	return order


## A fresh id, for orders made outside the board (cash on delivery payments).
func new_id() -> int:
	_next_id += 1
	return _next_id - 1


func find_order(id: int) -> Order:
	for o in orders:
		if o.id == id:
			return o
	return null


# --- Saving and loading -----------------------------------------------------------

func to_dict() -> Dictionary:
	return {"next_id": _next_id, "orders": orders.map(func(o: Order) -> Dictionary: return o.to_dict())}


func apply_dict(d: Dictionary) -> void:
	orders.clear()
	for od in d.get("orders", []):
		var o := Order.from_dict(od)
		if town_map.find_building(o.pickup) and town_map.find_building(o.destination):
			orders.append(o)
	_next_id = int(d.get("next_id", 1))
	for o in orders:
		reserve_id(o.id)
	orders_changed.emit(orders)


## Order ids must stay unique across the board and the couriers' bags.
func reserve_id(id: int) -> void:
	_next_id = maxi(_next_id, id + 1)
