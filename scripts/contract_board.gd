class_name ContractBoard
extends Node
## Offers contracts and runs the ones you take on. Contracts open up with the
## outskirts. A few offers are on the table at a time; they change now and then.
## Each running contract adds a shipment to the orders list when it's due.

signal changed

const MAX_OFFERS := 3
const MAX_ACTIVE := 3
const OFFER_REFRESH := 150.0  ## Seconds before the oldest offer is swapped for a new one.
const PAY_MULT := 1.3  ## Contract shipments pay more than one-off orders.
const CONSTANT_CHANCE := 0.6

var town_map: TownMap
var order_board: OrderBoard
var contracts: Array[Contract] = []  ## Offers and active contracts.
var _next_id := 1
var _refresh_timer := 0.0
var _tick := 0.0


func _ready() -> void:
	GameState.outskirts_unlocked.connect(_fill_offers)
	GameState.springs_unlocked.connect(_fill_offers)
	GameState.territory_unlocked.connect(_fill_offers)
	GameState.coast_unlocked.connect(_fill_offers)
	GameState.wagon_changed.connect(_on_wagon_changed)
	if GameState.has_outskirts:
		_fill_offers()


## Three at a time, or four with the Well connected skill.
static func max_active() -> int:
	return MAX_ACTIVE + (1 if GameState.has_skill("well_connected") else 0)


## The town a contract's customer is in, for reputation.
func client_town(c: Contract) -> String:
	var b := town_map.find_building(c.client)
	if b == null:
		b = town_map.find_building(c.destination)
	var t := town_map.town_of(b) if b else ""
	return TownMap.HOME_NAME if t == "" else t


func offers() -> Array[Contract]:
	return contracts.filter(func(c: Contract) -> bool: return not c.active)


## Running contracts (government ones included).
func active_contracts() -> Array[Contract]:
	return contracts.filter(func(c: Contract) -> bool: return c.active)


## Running contracts that count toward the limit (government ones don't).
func private_contracts() -> Array[Contract]:
	return contracts.filter(func(c: Contract) -> bool: return c.active and not c.is_government())


# --- Milestone 9: government mail contracts ----------------------------------------

func government_contract() -> Contract:
	for c in contracts:
		if c.is_government():
			return c
	return null


## What's still needed before the Territorial Post offers this contract: [] if ready.
func gov_missing(key: String) -> Array[String]:
	var g: Dictionary = RiverData.GOV_CONTRACTS[key]
	var out: Array[String] = []
	if not GameState.has_coast:
		out.append("the river and the coast opened up")
		return out
	for town: String in g.towns:
		if not GameState.is_wired(town):
			out.append("a telegraph line to %s" % town)
	for town: String in g.towns:
		if GameState.rep(town) < RiverData.GOV_REP:
			out.append("Good reputation in %s (%d now)" % [town, roundi(GameState.rep(town))])
	if str(g.get("size", "")) == "valuable" and not GameState.company_could_carry(Order.new(0, "", "", 0, Order.Size.VALUABLE)):
		out.append("a horse or a cargo wagon for strongboxes")
	return out


func accept_government(key: String) -> bool:
	if government_contract() != null or GameState.gov_done.has(key) or not gov_missing(key).is_empty():
		return false
	var g: Dictionary = RiverData.GOV_CONTRACTS[key]
	var c := Contract.new()
	c.id = _next_id
	_next_id += 1
	c.gov_key = key
	c.client = "Territorial Post"
	c.title = g.title
	c.pickup = g.pickup
	c.destination = g.destination
	c.size = Order.Size.VALUABLE if str(g.get("size", "")) == "valuable" else Order.Size.SACK
	c.pay_each = int(g.pay)
	c.interval = float(g.interval)
	c.runs_total = int(g.runs)
	c.bonus = int(g.bonus)
	contracts.append(c)
	c.active = true
	c.timer = c.interval
	_ship(c)
	GameState.add_news("The Territorial Post awards %s the %s!" % [GameState.company_name, c.title], 9)
	_hint("Government contract signed: %s. Shipments show under \"Government mail\" in your orders." % c.title)
	changed.emit()
	return true


func _process(delta: float) -> void:
	if not GameState.has_outskirts or GameState.is_night():
		return  # Contracts wait for morning like everything else.
	_refresh_timer += delta
	if _refresh_timer >= OFFER_REFRESH:
		_refresh_timer = 0.0
		var old := offers()
		if not old.is_empty():
			contracts.erase(old[0])
		_fill_offers()
	for c in active_contracts():
		if c.pending_id != 0 and not _shipment_exists(c.pending_id):
			c.pending_id = 0  # Dropped (e.g. nobody can carry it any more).
		c.timer -= delta
		if c.timer <= 0.0:
			c.timer = c.interval
			_ship(c)
	# Let open menus update their countdowns once a second.
	_tick += delta
	if _tick >= 1.0:
		_tick = 0.0
		for c in active_contracts():
			try_assign(c)
		if not active_contracts().is_empty():
			changed.emit()


func accept(c: Contract) -> bool:
	if c.active or private_contracts().size() >= max_active():
		return false
	c.active = true
	c.timer = c.interval
	_ship(c)
	_fill_offers()
	_hint("Contract signed: %s." % c.title)
	return true


func cancel(c: Contract) -> void:
	contracts.erase(c)
	var o := order_board.find_order(c.pending_id)
	if o:
		order_board.remove_order(o)
	changed.emit()


## Sends out the next shipment, or adds a strike if the last one hasn't arrived.
func _ship(c: Contract) -> void:
	if c.pending_id != 0:
		c.strikes += 1
		if c.strikes >= Contract.MAX_STRIKES:
			_hint("The %s has cancelled your contract: too many late shipments." % c.client)
			GameState.change_rep(client_town(c), CompanyData.REP_CONTRACT_LOST)
			cancel(c)
		else:
			_hint("A %s shipment is late. Strike %d of %d." % [c.client, c.strikes, Contract.MAX_STRIKES])
			GameState.change_rep(client_town(c), CompanyData.REP_STRIKE)
		changed.emit()
		return
	var section := OrderBoard.SECTION_GOV if c.is_government() else OrderBoard.SECTION_CONTRACT
	var o := order_board.add_contract_order(c.id, c.pickup, c.destination, c.size, c.pay_each, section)
	if o:
		c.pending_id = o.id
		try_assign(c)
	changed.emit()


## Hands the waiting shipment to the contract's courier, if it has one and they have room.
func try_assign(c: Contract) -> void:
	if c.pending_id == 0:
		return
	if c.courier == "":
		var waiting := order_board.find_order(c.pending_id)
		if waiting:
			waiting.reserved_for = ""
		return
	var o := order_board.find_order(c.pending_id)
	if o == null:
		return
	o.reserved_for = c.courier
	var main := get_tree().get_first_node_in_group("main")
	var courier: Courier = main.find_courier(c.courier)
	if courier == null:
		c.courier = ""  # They've left the company.
	elif courier.can_take(o):
		main.give_order(courier, o, true)


## Called when any order is delivered.
func on_delivered(order: Order) -> void:
	if order.contract_id == 0:
		return
	for c in contracts:
		if c.id == order.contract_id and c.active:
			if c.pending_id == order.id:
				c.pending_id = 0
			c.runs_done += 1
			if c.is_government():
				for town: String in RiverData.GOV_CONTRACTS[c.gov_key].towns:
					GameState.change_rep(town, RiverData.REP_GOV_SHIPMENT)
			if not c.is_constant() and c.runs_done >= c.runs_total:
				GameState.add_money(c.bonus, "Contracts")
				GameState.change_rep(client_town(c), CompanyData.REP_CONTRACT_DONE)
				_hint("Contract finished for the %s! Bonus +$%d" % [c.client, c.bonus])
				if c.is_government():
					GameState.gov_done.append(c.gov_key)
					for town: String in RiverData.GOV_CONTRACTS[c.gov_key].towns:
						GameState.change_rep(town, RiverData.REP_GOV_DONE)
					GameState.add_news("%s completes the %s for the Territorial Post. A $%d bonus is paid." % [GameState.company_name, c.title, c.bonus], 10)
					GameState.river_changed.emit()
				contracts.erase(c)
			changed.emit()
			return


func _shipment_exists(id: int) -> bool:
	if order_board.find_order(id):
		return true
	for courier in get_tree().get_nodes_in_group("couriers"):
		for o in courier.assigned:
			if o.id == id:
				return true
	for sh in GameState.rail_shipments:  # Riding a train (Milestone 8).
		if int(sh.order.id) == id:
			return true
	return false


func _on_wagon_changed() -> void:
	# Offers the company can no longer carry are taken off the table.
	contracts = contracts.filter(func(c: Contract) -> bool:
		return c.active or GameState.company_could_carry(Order.new(0, "", "", 0, c.size)))
	_fill_offers()


func _fill_offers() -> void:
	if not GameState.has_outskirts:
		return
	var tries := 0
	while offers().size() < MAX_OFFERS and tries < 20:
		tries += 1
		var c := _make_offer()
		if c:
			contracts.append(c)
	changed.emit()


# --- Making offers ----------------------------------------------------------------

## Possible deals: [client, pickup, destination, size, title].
func _candidates() -> Array:
	var list: Array = []
	for b in town_map.delivery_buildings():
		list.append([b.name, "Post Office", b.name, Order.Size.LETTER, "%s mail" % b.name])
	for b in town_map.outskirts_places():
		list.append([b.name, "Post Office", b.name, Order.Size.LETTER, "%s mail" % b.name])
		list.append([b.name, b.name, "Post Office", Order.Size.LETTER, "Letters from %s" % b.name])
		if GameState.has_parcels:
			list.append([b.name, "General Store", b.name, Order.Size.SMALL, "Supplies for %s" % b.name])
			list.append([b.name, "General Store", b.name, Order.Size.MEDIUM, "Goods for %s" % b.name])
	if GameState.has_springs:
		list.append(["Springs Post Office", "Post Office", "Springs Post Office", Order.Size.LETTER, "Copper Springs mail run"])
		list.append(["Springs Post Office", "Springs Post Office", "Post Office", Order.Size.LETTER, "Mail from Copper Springs"])
		if GameState.has_parcels:
			list.append(["Springs Store", "General Store", "Springs Store", Order.Size.LARGE, "Springs Store restock"])
			list.append(["Springs Store", "Springs Store", "General Store", Order.Size.MEDIUM, "Copper Springs goods"])
	for run in OrderBoard.FREIGHT_RUNS:
		list.append([run[0], run[0], run[1], Order.Size.FREIGHT, "Freight: %s to %s" % [run[0], run[1]]])
	for place in OrderBoard.PASSENGER_PLACES:
		list.append([place, "Hotel", place, Order.Size.PASSENGER, "Workers out to the %s" % place])
	if GameState.has_territory:
		for t in TownMap.TERRITORY_TOWNS:
			list.append([t.post, "Post Office", t.post, Order.Size.LETTER, "%s mail run" % t.name])
			list.append([t.post, t.post, "Post Office", Order.Size.LETTER, "Mail from %s" % t.name])
			list.append([t.hotel, "Hotel", t.hotel, Order.Size.PASSENGER, "Stage line to %s" % t.name])
			if GameState.has_parcels:
				list.append([t.store, "General Store", t.store, Order.Size.MEDIUM, "%s restock" % t.store])
	if GameState.has_coast:
		for t in RiverData.TOWNS:
			list.append([t.post, "Post Office", t.post, Order.Size.LETTER, "%s mail run" % t.name])
			list.append([t.post, t.post, "Post Office", Order.Size.LETTER, "Mail from %s" % t.name])
			list.append([t.hotel, "Hotel", t.hotel, Order.Size.PASSENGER, "Stage line to %s" % t.name])
			if GameState.has_parcels:
				list.append([t.store, "General Store", t.store, Order.Size.LARGE, "%s restock" % t.store])
		list.append(["Customs House", "Customs House", "Sutler's Store", Order.Size.FREIGHT, "Imported goods for the Fort"])
	if GameState.has_springs:
		list.append(["Springs Hotel", "Hotel", "Springs Hotel", Order.Size.PASSENGER, "Stage line to Copper Springs"])
		list.append(["Springs Hotel", "Springs Hotel", "Hotel", Order.Size.PASSENGER, "Stage line from Copper Springs"])
	# Only deals the company can carry, to places that are open, not already on the table.
	return list.filter(func(e: Array) -> bool:
		var p := town_map.find_building(e[1])
		var d := town_map.find_building(e[2])
		if p == null or d == null or p == d:
			return false
		if not town_map.is_unlocked(p) or not town_map.is_unlocked(d):
			return false
		if e[3] != Order.Size.LETTER and OrderBoard.NO_PARCELS.has(e[2]):
			return false
		if not GameState.company_could_carry(Order.new(0, "", "", 0, e[3])):
			return false
		for c in contracts:
			if c.pickup == e[1] and c.destination == e[2] and c.size == e[3]:
				return false
		return true)


func _make_offer() -> Contract:
	var options := _candidates()
	if options.is_empty():
		return null
	var e: Array = options.pick_random()
	var p := town_map.find_building(e[1])
	var d := town_map.find_building(e[2])
	var c := Contract.new()
	c.id = _next_id
	_next_id += 1
	c.client = e[0]
	c.pickup = e[1]
	c.destination = e[2]
	c.size = e[3]
	c.title = e[4]
	c.pay_each = roundi(order_board.pay_for(p, d, c.size) * PAY_MULT)
	# Enough time to make the trip on foot and back, with room to spare.
	var tiles := town_map.find_path(p.door_world(), d.door_world()).size()
	var trip := tiles * TownMap.TILE / 32.0
	if randf() < CONSTANT_CHANCE:
		c.runs_total = 0
		c.interval = clampf(snappedf(trip * 2.5 + 40.0, 10.0), 90.0, 360.0)
	else:
		c.runs_total = randi_range(4, 6)
		c.interval = clampf(snappedf(trip * 2.2 + 30.0, 10.0), 60.0, 300.0)
		c.bonus = c.pay_each * 2
	return c


func _hint(text: String) -> void:
	get_tree().call_group("hud", "show_hint", text)


# --- Saving and loading -----------------------------------------------------------

func to_dict() -> Dictionary:
	return {"next_id": _next_id, "refresh": _refresh_timer,
		"contracts": contracts.map(func(c: Contract) -> Dictionary: return c.to_dict())}


func apply_dict(d: Dictionary) -> void:
	contracts.clear()
	for cd in d.get("contracts", []):
		var c := Contract.from_dict(cd)
		if town_map.find_building(c.pickup) and town_map.find_building(c.destination):
			contracts.append(c)
	_next_id = int(d.get("next_id", 1))
	for c in contracts:
		_next_id = maxi(_next_id, c.id + 1)
	_refresh_timer = float(d.get("refresh", 0.0))
	_fill_offers()
