class_name Courier
extends Node2D
## A courier on foot (or, for your own courier, on horseback). Carries orders in a bag (or hand cart) measured in
## letter spaces (LS). It plans a list of stops (pick up here, drop off there)
## and walks them in order.
##
## Modes (from the courier menu):
## - MANUAL: you assign every order.
## - AUTO: takes the nearest orders it can carry by itself.
## - ROUTE: walks a loop of buildings you drew, carrying orders along it.
## - AREA: like AUTO, but only picks up at buildings you chose.
## - SCHEDULE: a timetable. Waits at the first stop until a departure time,
##   runs the stops once and back, and boards anything going further along
##   the line. Post offices hand it mail sacks for the towns ahead, and hotels
##   send passengers to the stagecoach. Opens with the territory.

signal delivered(order: Order)
signal picked_up(order: Order)
signal visited(building: TownBuilding)
signal status_changed(courier: Courier)

enum Mode { MANUAL, AUTO, ROUTE, AREA, SCHEDULE }
const MODE_NAMES := ["Manual", "Automatic", "Drawn route", "Pickup area", "Timetable"]
## A timetabled run leaves this long (in game hours) after its departure time at the latest.
const DEPARTURE_WINDOW := 1.5

## Seconds spent at each stop handing mail over.
const DWELL_TIME := 0.6
## Seconds an automatic courier waits before looking for orders again.
const LOOK_INTERVAL := 1.0
## How much each LS of parcels slows the courier down...
const LOAD_PENALTY_PER_LS := 0.04
## ...scaled by the ground: roads soften it, rough ground makes it worse.
const LOAD_TERRAIN_MULT := {
	TownMap.Terrain.GRASS: 1.0,
	TownMap.Terrain.ROAD: 0.5,
	TownMap.Terrain.ROUGH: 2.0,
	TownMap.Terrain.TRAIL: 0.75,
	TownMap.Terrain.FIELD: 1.2,
	TownMap.Terrain.WATER: 2.0,
	TownMap.Terrain.FORD: 2.0,
	TownMap.Terrain.MOUNTAIN: 2.0,
	TownMap.Terrain.PASS: 2.5,
	TownMap.Terrain.SAND: 2.5,
	TownMap.Terrain.BRIDGE: 0.5,
	TownMap.Terrain.FERRY: 0.5,
	TownMap.Terrain.SHOAL: 2.5,
}
const MIN_SPEED_FACTOR := 0.3
## Wagons barely notice what they're hauling.
const WAGON_LOAD_PENALTY_MULT := 0.15
## Seconds spent at camp.
const CAMP_TIME := 20.0
## A horse this hungry crawls along slower than walking.
const STARVING_HORSE_FACTOR := 0.8
## Hired couriers take a hotel room for the night if one is this close (tiles),
## and make camp otherwise.
const HOTEL_REACH := 45.0
const HOTEL_ROOM := 3
const HOTEL_STABLING := 2


class Stop:
	var building: TownBuilding  ## null for a camp.
	var pickups: Array[Order] = []
	var drops: Array[Order] = []
	var visit := false  ## The player wants to go inside here.
	var camp := false  ## Make camp here to rest and feed the horse.
	var spot := false  ## Just go here (you clicked the map).
	var night := false  ## Where it sleeps tonight: a hotel (building) or a camp.
	var paid := false  ## The hotel room is paid for.
	var camp_pos := Vector2.ZERO  ## Where to go, for a camp or a spot.

	func _init(b: TownBuilding) -> void:
		building = b

	func target() -> Vector2:
		return camp_pos if camp or spot else building.door_world()

	func place_name() -> String:
		if spot:
			return "spot you picked"
		return "camp" if camp else building.name


	func is_hotel() -> bool:
		return night and not camp


@export var town_map: TownMap
@export var order_board: OrderBoard
@export var walk_speed := 32.0  ## Pixels per second on grass with an empty bag.
@export var is_player := true  ## Your own courier, as opposed to a hired one.
@export var courier_name := "You"
@export var coat_color := Color("2f5d8a")
## Driving the company wagon (cargo wagon or stagecoach). Set from the courier menu.
var is_wagon := false
## Riding one of the company's horses (index into GameState.horses), or -1.
var horse := -1
## Hired couriers have a small trait (key of CompanyData.TRAITS).
var trait_key := ""
## The town whose branch office this courier works for, or "" for the home office.
var branch := ""

var mode := Mode.MANUAL
var route: Array[TownBuilding] = []  ## Drawn route, or the timetable's stops.
var departures: Array = [6, 12]  ## Timetable departure hours.
var _last_departure := -1  ## day * 24 + hour of the last timetabled departure.
var _on_run := false  ## Out on a timetabled run right now.
var area: Array[TownBuilding] = []
## In pickup area mode: only take orders that are also delivered inside the area.
var area_deliveries := false
var selected := false:
	set(value):
		selected = value
		queue_redraw()

var stops: Array[Stop] = []
var carried: Array[Order] = []  ## In the bag right now.
var assigned: Array[Order] = []  ## Everything not yet delivered, carried or not.

var _path := PackedVector2Array()
var _dwell := -1.0  # 0 or more while handing over mail at stops[0].
var _look_timer := 0.0
var _step := 0.0  # For the walking bob animation.
var _facing := 1.0  # 1 facing right, -1 facing left (for the horse).
var _waiting_for_open := false  # Arrived at night at a closed building.
var _resting := false  ## Night: deliveries wait until morning.
var _shelter_day := -1  ## The day its shelter was planned (one plan a night).
var cash := 0  ## Hired couriers keep their takings until the end of the day.
## Milestone 7: dangers.
var injury := 0.0  ## 0 (healthy) to 1 (badly hurt). Slows the courier; heals over time or at the Doctor.
var _stun := 0.0  ## Seconds left stuck (up a tree, thrown from the saddle...).
var _stun_reason := ""
var _wildlife: Node = null


func _ready() -> void:
	add_to_group("couriers")
	GameState.company_changed.connect(queue_redraw)
	if position == Vector2.ZERO:
		position = town_map.post_office().door_world()
	_emit_status()


## Coat colour: your own courier wears the company colour.
func coat() -> Color:
	return GameState.company_paint() if is_player else coat_color


# --- Bag ----------------------------------------------------------------------

func capacity() -> int:
	return capacity_with(mount())


## What this courier is on: "wagon", "horse" or "" (on foot).
func mount() -> String:
	if is_wagon:
		return "wagon"
	return "horse" if horse >= 0 else ""


func capacity_with(gear: String) -> int:
	match gear:
		"wagon": return GameState.wagon_capacity()
		"horse": return GameState.horse_capacity()
	if is_player:
		return GameState.carry_capacity()
	var bag := GameState.hired_bag_capacity()
	if trait_key == "strong_back":
		bag += CompanyData.TRAIT_BAG_STRONG_BACK - GameState.HIRED_BAG_CAPACITY
	return bag


## Seats in a stagecoach, letter spaces for everything else.
func unit() -> String:
	return GameState.WAGON_TYPES[GameState.wagon_type].unit if is_wagon else "LS"


func is_stagecoach() -> bool:
	return is_wagon and GameState.wagon_type == "stage"


func uses_cart() -> bool:
	return is_player and GameState.using_cart and mount() == ""


func rides_horse() -> bool:
	return mount() == "horse"


func horse_name() -> String:
	return GameState.horses[horse].name if horse >= 0 and horse < GameState.horses.size() else ""


## Gets on the wagon or a horse, or back on foot (gear ""). Check can_switch_to first.
func set_mount(gear: String, horse_index := -1) -> void:
	is_wagon = gear == "wagon"
	horse = horse_index if gear == "horse" else -1
	queue_redraw()
	_emit_status()
	if not stops.is_empty() and _dwell < 0.0:
		_walk_to_next_stop()  # Wagons take different roads.


## Why this courier can't change to that gear right now, or "" if it can.
## Everything it has been given must still fit and be allowed.
func can_switch_to(gear: String) -> String:
	if used_space() > capacity_with(gear):
		return "Deliver what %s is carrying first." % ("your courier is" if is_player else courier_name + " is")
	for o in assigned:
		if _why_with(o, gear) != "":
			return "Deliver what %s is carrying first." % ("your courier is" if is_player else courier_name + " is")
	return ""


func gear_name() -> String:
	if is_wagon:
		return GameState.wagon_name()
	if rides_horse():
		return "Horse (%s)" % horse_name()
	if not is_player:
		return "Canvas mail bag"
	return GameState.HAND_CART.name if GameState.using_cart else GameState.BAGS[GameState.active_bag].name


## Whether this courier's gear can hold this kind of order at all.
func can_carry(order: Order) -> bool:
	return why_cant_carry(order) == ""


## Why this courier can't carry an order, or "" if it can.
func why_cant_carry(order: Order) -> String:
	return _why_with(order, mount())


func _why_with(order: Order, gear: String) -> String:
	if gear == "wagon":
		var stage := GameState.wagon_type == "stage"
		if stage != order.is_passenger():
			return "a stagecoach only carries passengers" if stage else "passengers need a stagecoach"
		return "" if order.space() <= capacity_with(gear) else "too big for the wagon"
	if order.is_passenger():
		return "passengers need a stagecoach"
	if order.is_freight():
		return "freight needs a cargo wagon"
	if order.is_valuable() and gear != "horse":
		return "strongboxes need a horse or a cargo wagon"
	if gear == "horse":
		return "" if order.space() <= capacity_with(gear) else "too big for the saddlebags"
	if order.size == Order.Size.XLARGE and not (is_player and GameState.using_cart):
		return "needs the hand cart, a horse or a cargo wagon"
	if is_player:
		if GameState.player_can_carry(order):
			return ""
		if GameState.bag_letters_only and order.is_parcel():
			return "letters-only bag"
		return "too big for your bag"
	return "" if order.space() <= capacity() else "too big for %s's bag" % courier_name


## Space taken by everything assigned, including orders not picked up yet.
func used_space() -> int:
	var total := 0
	for o in assigned:
		total += o.space()
	return total


func can_take(order: Order) -> bool:
	return can_carry(order) and used_space() + order.space() <= capacity()


## Whether everything already assigned would fit in one of your bags.
func fits_in_bag(bag_index: int) -> bool:
	var bag: Dictionary = GameState.BAGS[bag_index]
	if used_space() > bag.capacity:
		return false
	for o in assigned:
		if o.size == Order.Size.XLARGE or (bag.letters_only and o.is_parcel()):
			return false
	return true


func is_busy() -> bool:
	return not stops.is_empty()


func is_at(building: TownBuilding) -> bool:
	return stops.is_empty() and position.distance_to(building.door_world()) < 1.0


## Out on the trails, away from both towns (where bandits roam).
func is_out_of_town() -> bool:
	return not town_map.in_any_town(position, 24)


# --- Orders and stops -----------------------------------------------------------

## Adds an order to this courier's route. Returns false if it doesn't fit.
func assign(order: Order, pickup: TownBuilding, destination: TownBuilding) -> bool:
	if not can_take(order):
		return false
	assigned.append(order)
	var pickup_index := _stop_for(pickup, 0)
	stops[pickup_index].pickups.append(order)
	var drop_index := _stop_for(destination, pickup_index + 1)
	stops[drop_index].drops.append(order)
	_start_if_idle()
	return true


## Walks to a building so the player can go inside. `visited` fires on arrival.
func visit(building: TownBuilding) -> void:
	if GameState.is_night() and _dwell < 0.0 and not stops.is_empty() and stops[0].building != building:
		# At night deliveries wait, so going inside (a hotel, say) comes first.
		var first := Stop.new(building)
		first.visit = true
		_waiting_for_open = false
		stops.insert(0, first)
		_walk_to_next_stop()
		_emit_status()
		return
	for s in stops:
		if s.building == building and not s.night:
			s.visit = true
			_emit_status()
			return
	var stop := Stop.new(building)
	stop.visit = true
	stops.append(stop)
	_start_if_idle()


## Finds a planned stop at this building at or after `from_index`, or adds one.
## Reusing stops lets several orders be collected in one trip.
func _stop_for(building: TownBuilding, from_index: int) -> int:
	# The stop being handed over right now can't take new drops after it.
	for i in range(from_index, stops.size()):
		if stops[i].building == building and not stops[i].night:
			return i
	stops.append(Stop.new(building))
	return stops.size() - 1


func _start_if_idle() -> void:
	if _path.is_empty() and _dwell < 0.0:
		_walk_to_next_stop()
	_emit_status()
	queue_redraw()


func set_mode(new_mode: Mode) -> void:
	mode = new_mode
	_look_timer = 0.0
	_emit_status()


func status_text() -> String:
	var bag := "%d/%d %s" % [used_space(), capacity(), unit()]
	if _stun > 0.0:
		return "%s: %s (%d s)  (%s)" % [courier_name, _stun_reason, ceili(_stun), bag]
	if _resting:
		return "%s: resting for the night, back to work at 6 AM  (%s)" % [courier_name, bag]
	if stops.is_empty():
		if mode == Mode.MANUAL:
			return "%s: waiting for orders  (%s)" % [courier_name, bag]
		if mode == Mode.SCHEDULE:
			if route.size() < 2:
				return "%s: timetable needs at least 2 stops  (%s)" % [courier_name, bag]
			return "%s: at the %s, next departure %s  (%s)" % [courier_name, route[0].name, next_departure_text(), bag]
		return "%s: looking for work (%s)  (%s)" % [courier_name, MODE_NAMES[mode].to_lower(), bag]
	var where := stops[0].place_name()
	if stops[0].night:
		if _dwell >= 0.0:
			if stops[0].camp:
				return "%s: camped for the night, back to work at 6 AM  (%s)" % [courier_name, bag]
			return "%s: sleeping at the %s, back to work at 6 AM  (%s)" % [courier_name, where, bag]
		if stops[0].camp:
			return "%s: heading out to make camp for the night  (%s)" % [courier_name, bag]
		return "%s: heading to the %s for the night  (%s)" % [courier_name, where, bag]
	if stops[0].camp:
		if _dwell >= 0.0:
			return "%s: camped, resting the horse  (%s)" % [courier_name, bag]
		return "%s: heading out to make camp  (%s)" % [courier_name, bag]
	if _waiting_for_open:
		return "%s: waiting for the %s to open in the morning  (%s)" % [courier_name, where, bag]
	if _dwell >= 0.0:
		return "%s: at the %s  (%s)" % [courier_name, where, bag]
	var verb := "walking"
	if rides_horse():
		verb = "riding"
	elif is_wagon:
		verb = "driving"
	return "%s: %s to the %s  (%s)" % [courier_name, verb, where, bag]


func _emit_status() -> void:
	status_changed.emit(self)


# --- Working on its own -------------------------------------------------------

func _look_for_work() -> void:
	if order_board == null:
		return
	# Working on their own, riders look after their horse.
	if rides_horse() and horse_hunger() >= 0.75 and make_camp() == "":
		return
	match mode:
		Mode.AUTO:
			_claim_nearest(func(o: Order) -> bool: return _stays_in_branch(o))
		Mode.AREA:
			var names := area.map(func(b: TownBuilding) -> String: return b.name)
			_claim_nearest(func(o: Order) -> bool:
				return names.has(o.pickup) and (not area_deliveries or names.has(o.destination)) and _stays_in_branch(o))
		Mode.ROUTE:
			_run_route()
		Mode.SCHEDULE:
			_run_schedule()


## Takes the order with the nearest pickup, then any others from the same pickup
## that still fit, nearest destination first.
func _claim_nearest(allowed: Callable) -> void:
	var options := order_board.orders.filter(func(o: Order) -> bool: return allowed.call(o) and can_take(o) and _free_for_me(o))
	if options.is_empty():
		return
	options.sort_custom(func(a: Order, b: Order) -> bool:
		return _dist_to(a.pickup) < _dist_to(b.pickup))
	var pickup_name: String = options[0].pickup
	var pickup := town_map.find_building(pickup_name)
	var same := options.filter(func(o: Order) -> bool: return o.pickup == pickup_name)
	same.sort_custom(func(a: Order, b: Order) -> bool:
		return _building_dist(pickup, a.destination) < _building_dist(pickup, b.destination))
	for o in same:
		if can_take(o):
			_claim(o, true)


## Plans one lap of the drawn route, carrying any orders that start and end on it.
func _run_route() -> void:
	if route.size() < 2:
		return
	# Two laps of stops, so an order can be picked up late in one lap
	# and dropped early in the next.
	for lap in 2:
		for b in route:
			stops.append(Stop.new(b))
	var names := route.map(func(b: TownBuilding) -> String: return b.name)
	var options := order_board.orders.filter(func(o: Order) -> bool:
		return names.has(o.pickup) and names.has(o.destination) and o.pickup != o.destination and _free_for_me(o))
	for o in options:
		if can_take(o):
			_claim(o)
	# Drop the unused tail of the second lap.
	var last := route.size() - 1
	for i in stops.size():
		if not stops[i].pickups.is_empty() or not stops[i].drops.is_empty():
			last = maxi(last, i)
	stops.resize(last + 1)
	_start_if_idle()


## Branch couriers working on their own stay in their town: both ends of
## the order must be there. Home couriers take anything.
func _stays_in_branch(o: Order) -> bool:
	if branch == "":
		return true
	var p := town_map.find_building(o.pickup)
	var d := town_map.find_building(o.destination)
	return p != null and d != null and town_map.town_of(p) == branch and town_map.town_of(d) == branch


## Not set aside for another courier by a contract.
func _free_for_me(o: Order) -> bool:
	return o.reserved_for == "" or o.reserved_for == courier_name


func _claim(order: Order, allow_rail := false) -> void:
	order_board.remove_order(order)
	# Milestone 8: working on their own, couriers can send long trips by train.
	if allow_rail:
		for rail: Node in get_tree().get_nodes_in_group("railroad"):
			if rail.should_auto_rail(order, self):
				rail.route_by_rail(self, order)
				return
	assign(order, town_map.find_building(order.pickup), town_map.find_building(order.destination))


func _dist_to(building_name: String) -> float:
	return position.distance_to(town_map.find_building(building_name).door_world())


func _building_dist(from: TownBuilding, building_name: String) -> float:
	return from.door_world().distance_to(town_map.find_building(building_name).door_world())


# --- Movement -----------------------------------------------------------------

func _walk_to_next_stop() -> void:
	if stops.is_empty():
		_path.clear()
		return
	_path = town_map.find_path(position, stops[0].target(), is_wagon)
	if not _path.is_empty():
		_path.remove_at(0)  # First point is where we stand.


# --- Timetables ------------------------------------------------------------------

## "6 AM", or "any time" when no departure times are set.
func next_departure_text() -> String:
	if departures.is_empty():
		return "any time"
	var h := GameState.hour()
	var sorted := departures.duplicate()
	sorted.sort()
	for d in sorted:
		if h < float(d) + DEPARTURE_WINDOW and _last_departure != GameState.day * 24 + int(d):
			return hour_text(d)
	return hour_text(sorted[0]) + " tomorrow"


static func hour_text(h: int) -> String:
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d %s" % [h12, "AM" if h < 12 else "PM"]


## The departure due right now (day * 24 + hour), or -1.
func _due_departure() -> int:
	if departures.is_empty():
		return GameState.day * 24 + int(GameState.hour()) if _last_departure != GameState.day * 24 + int(GameState.hour()) else -1
	var h := GameState.hour()
	for d in departures:
		var key: int = GameState.day * 24 + int(d)
		if h >= float(d) and h < float(d) + DEPARTURE_WINDOW and _last_departure != key:
			return key
	return -1


## Goes to the first stop, waits for a departure time, then runs the line
## once and back to the start.
func _run_schedule() -> void:
	if route.size() < 2:
		return
	var first := route[0]
	if position.distance_to(first.door_world()) > 1.0:
		var stop := Stop.new(first)
		stops.append(stop)
		_start_if_idle()
		return
	var due := _due_departure()
	if due < 0:
		_emit_status()
		return
	_last_departure = due
	_on_run = true
	for i in range(1, route.size()):
		stops.append(Stop.new(route[i]))
	stops.append(Stop.new(first))
	# Orders already waiting further along the line.
	var names := route.map(func(b: TownBuilding) -> String: return b.name)
	for o in order_board.orders.duplicate():
		if names.has(o.pickup) and names.has(o.destination) and o.pickup != first.name and _free_for_me(o) and can_take(o):
			var pi := _line_index(o.pickup, 0)
			if pi >= 0 and _line_index(o.destination, pi + 1) >= 0:
				_claim(o)
	_board_here(first)
	_hint("%s leaves the %s on the %s run." % [courier_name, first.name, hour_text(due % 24)])
	_start_if_idle()


## Index of the first stop at this building at or after `from`, or -1.
func _line_index(building_name: String, from: int) -> int:
	for i in range(from, stops.size()):
		if stops[i].building and stops[i].building.name == building_name:
			return i
	return -1


## At a timetabled stop: post offices hand over mail sacks for towns further
## along the line, hotels send passengers, and anything waiting here for a
## later stop comes aboard.
func _board_here(here: TownBuilding) -> void:
	var here_town := town_map.town_of(here)
	var seen := {}
	for st in stops:
		var b := st.building
		if b == null or b == here or seen.has(b.name):
			continue
		seen[b.name] = true
		var there_town := town_map.town_of(b)
		if there_town == here_town or there_town == "":
			continue
		var size := -1
		if is_stagecoach():
			if here.name.contains("Hotel") and b.name.contains("Hotel"):
				size = Order.Size.PASSENGER
		elif here.name.contains("Post Office") and b.name.contains("Post Office"):
			size = Order.Size.SACK
		if size < 0:
			continue
		for n in (randi_range(1, 2) if size == Order.Size.SACK else randi_range(1, 3)):
			var o := order_board.make_line_order(here, b, size)
			if o and can_take(o):
				_take_here(o, b)
	for o in order_board.orders.duplicate():
		if o.pickup == here.name and _free_for_me(o) and can_take(o):
			var j := _line_index(o.destination, 0)
			if j >= 0:
				order_board.remove_order(o)
				_take_here(o, stops[j].building)


## Puts an order straight in the bag, to be dropped at `dest` further along.
func _take_here(o: Order, dest: TownBuilding) -> void:
	var j := _line_index(dest.name, 0)
	if j < 0:
		return
	assigned.append(o)
	carried.append(o)
	stops[j].drops.append(o)
	picked_up.emit(o)


func _process(delta: float) -> void:
	if injury > 0.0:
		injury = maxf(0.0, injury - DangerData.INJURY_HEAL_PER_SECOND * delta)
	if _stun > 0.0:
		_stun -= delta
		if _stun <= 0.0:
			_stun = 0.0
			_emit_status()
		queue_redraw()
		return
	# Night: couriers stop working orders until 6 AM. Hired couriers find a
	# hotel or make camp. Walking somewhere you clicked, going inside, and
	# making camp still happen.
	if GameState.is_night():
		for o in assigned:
			if o.deadline > 0.0:
				o.deadline += delta  # The clock on rush parcels stops too.
		if not is_player and _shelter_day != GameState.day and (stops.is_empty() and _dwell < 0.0 or _rests_now()):
			_plan_shelter()
	elif _shelter_day >= 0:
		_end_night()
	if GameState.is_night() and _rests_now():
		if not _resting:
			_resting = true
			_emit_status()
		return
	if _resting:
		_resting = false
		_emit_status()
	if _waiting_for_open:
		if GameState.is_open(stops[0].building.name):
			_waiting_for_open = false
			_dwell = 0.0
			_emit_status()
		return
	if _dwell >= 0.0:
		_dwell += delta
		var dwell := DWELL_TIME * (CompanyData.TRAIT_DWELL_CHATTY if trait_key == "chatty" else 1.0)
		if stops[0].night:
			if not GameState.is_night():
				_finish_stop()
		elif _dwell >= (CAMP_TIME if stops[0].camp else dwell):
			_finish_stop()
		return
	if stops.is_empty():
		if mode != Mode.MANUAL and delta > 0.0:
			_look_timer -= delta
			if _look_timer <= 0.0:
				_look_timer = LOOK_INTERVAL
				_look_for_work()
		return
	if _path.is_empty():
		# Arrived. At night most places are shut until morning.
		if stops[0].spot:
			_finish_stop()
			return
		if stops[0].night:
			_arrive_for_night()
		elif not stops[0].camp and not GameState.is_open(stops[0].building.name):
			_waiting_for_open = true
		else:
			_dwell = 0.0
		_emit_status()
		queue_redraw()
		return
	if rides_horse():
		var h: Dictionary = GameState.horses[horse]
		h.hunger = minf(1.0, h.hunger + GameState.HUNGER_PER_SECOND * delta * hunger_rate() * GameState.hunger_mult())
	_jostle_fragile(delta)
	var target := _path[0]
	if absf(target.x - position.x) > 0.5:
		_facing = signf(target.x - position.x)
	var was := position
	position = position.move_toward(target, current_speed() * delta)
	GameState.traveled += was.distance_to(position)
	_step += delta * 10.0
	if position.distance_to(target) < 0.01:
		_path.remove_at(0)
	queue_redraw()


## True if this courier should stand still for the night right now.
func _rests_now() -> bool:
	if _dwell >= 0.0:
		return false  # Finish what's being handed over (or the camp).
	if stops.is_empty():
		return mode != Mode.MANUAL  # Don't go looking for work.
	var s := stops[0]
	if s.spot or s.camp or s.night:
		return false
	return not s.visit  # Going inside somewhere you clicked still happens.


func current_speed() -> float:
	return _base_speed() * danger_factor()


## Weather, season, night, closed routes, injuries and buffalo in the way.
func danger_factor() -> float:
	var terrain := town_map.terrain_at(TownMap.world_to_tile(position))
	var in_town := town_map.in_any_town(position, 8)
	var f := GameState.travel_factor(terrain, is_wagon, in_town)
	f *= town_map.closure_factor(terrain, is_wagon)
	if not in_town:
		f *= GameState.night_travel_factor()
	f *= 1.0 - DangerData.INJURY_SLOW * injury
	if _wildlife == null:
		_wildlife = get_tree().get_first_node_in_group("wildlife")
	if _wildlife:
		f *= _wildlife.herd_factor(position)
	return f


func _base_speed() -> float:
	var terrain := town_map.terrain_at(TownMap.world_to_tile(position))
	var parcel_space := 0
	for o in carried:
		if o.is_heavy():
			parcel_space += o.space()
	var penalty: float = parcel_space * LOAD_PENALTY_PER_LS * LOAD_TERRAIN_MULT[terrain]
	if trait_key == "careful":
		penalty *= CompanyData.TRAIT_LOAD_CAREFUL
	if is_wagon:
		penalty *= WAGON_LOAD_PENALTY_MULT
		var fancy := 1.1 if is_stagecoach() and GameState.stage_upgrades.has("springs") else 1.0
		return walk_speed * town_map.wagon_factor(terrain) * fancy * skill_factor() * maxf(1.0 - penalty, MIN_SPEED_FACTOR)
	var gear := 1.0
	if uses_cart():
		penalty *= GameState.CART_LOAD_PENALTY_MULT
		gear = GameState.CART_SPEED_FACTOR
	elif rides_horse():
		penalty *= GameState.HORSE_LOAD_PENALTY_MULT
		var starving := clampf((float(GameState.horses[horse].hunger) - 0.7) / 0.3, 0.0, 1.0)
		gear = lerpf(GameState.HORSE_SPEED_FACTOR, STARVING_HORSE_FACTOR, starving)
	var ground: float = TownMap.SPEED_FACTOR[terrain]
	if is_player and GameState.has_skill("trail_hardened") and ground < 1.0 and ground > 0.0:
		ground = lerpf(ground, 1.0, 0.33)
	return walk_speed * ground * gear * skill_factor() * maxf(1.0 - penalty, MIN_SPEED_FACTOR)


## Speed bonus from this courier's trait, or your skills for your own courier.
func skill_factor() -> float:
	var f := 1.0
	match mount():
		"wagon":
			if trait_key == "teamster":
				f *= CompanyData.TRAIT_SPEED_TEAMSTER
			if is_player and GameState.has_skill("wagon_master"):
				f *= 1.1
		"horse":
			if trait_key == "good_rider":
				f *= CompanyData.TRAIT_SPEED_GOOD_RIDER
			if is_player and GameState.has_skill("light_rider"):
				f *= 1.1
		_:
			if trait_key == "fast_walker":
				f *= CompanyData.TRAIT_SPEED_FAST_WALKER
			if is_player and GameState.has_skill("quick_step"):
				f *= 1.1
	return f


## How fast this courier's horse gets hungry, compared to normal.
func hunger_rate() -> float:
	var r := 1.0
	if trait_key == "good_rider":
		r *= CompanyData.TRAIT_HUNGER_GOOD_RIDER
	if is_player and GameState.has_skill("horse_sense"):
		r *= 0.7
	return r


## What this courier costs a minute (hired couriers only).
func wage() -> int:
	if is_player:
		return 0
	var w := GameState.HIRE_WAGE_PER_MINUTE
	if trait_key == "thrifty":
		w -= 1
	if GameState.is_built("bunkhouse"):
		w -= CompanyData.BUNKHOUSE_WAGE_CUT
	return w


## "Rosa (Fast walker)".
func title_text() -> String:
	var t := CompanyData.trait_name(trait_key)
	return courier_name if t == "" else "%s (%s)" % [courier_name, t]


## Fragile parcels get knocked about on rough ground.
func _jostle_fragile(delta: float) -> void:
	var rate: float = DangerData.FRAGILE_DAMAGE[town_map.terrain_at(TownMap.world_to_tile(position))]
	if rate <= 0.0:
		return
	for o in carried:
		if o.special != "fragile":
			continue
		var r := rate
		if is_wagon:
			r *= DangerData.FRAGILE_WAGON
		elif rides_horse():
			r *= DangerData.FRAGILE_HORSE
		if trait_key == "careful":
			r *= DangerData.FRAGILE_CAREFUL
		o.damage = minf(1.0, o.damage + r * delta)


## Stops the courier where it stands for a while (a scare, a fall).
func stun(seconds: float, reason: String) -> void:
	if seconds <= 0.0:
		return
	_stun = maxf(_stun, seconds)
	_stun_reason = reason
	_emit_status()


func is_stunned() -> bool:
	return _stun > 0.0


func hurt(amount: float) -> void:
	injury = clampf(injury + amount, 0.0, 1.0)
	_emit_status()


## Cash on delivery: the money goes in the bag, to be handed to the sender.
func carry_back(payment: Order, to: TownBuilding) -> void:
	assigned.append(payment)
	carried.append(payment)
	stops[_stop_for(to, 0)].drops.append(payment)
	_start_if_idle()


func _finish_stop() -> void:
	_dwell = -1.0
	var stop: Stop = stops.pop_front()
	if stop.spot:
		pass
	elif stop.night:
		if rides_horse() and stop.camp:
			GameState.feed_horse(horse, true)
	elif stop.camp:
		if rides_horse():
			var had_feed := GameState.feed > 0
			GameState.feed_horse(horse, true)
			_hint("%s's camp: %s %s." % [courier_name, horse_name(), "ate a sack of feed" if had_feed else "grazed a little (no feed)"])
	elif rides_horse() and stop.building.name == "Stable" and GameState.feed > 0 and GameState.horses[horse].hunger > 0.3:
		GameState.feed_horse(horse)  # The stable hand feeds it while you're there.
	for o in stop.drops:
		carried.erase(o)
		assigned.erase(o)
		delivered.emit(o)
	for o in stop.pickups:
		carried.append(o)
		picked_up.emit(o)
	if _on_run and stop.building and not stop.camp and not stop.spot and not stop.night:
		if stops.is_empty():
			_on_run = false  # Back where the line starts.
		elif mode == Mode.SCHEDULE:
			_board_here(stop.building)
	_walk_to_next_stop()
	_emit_status()
	queue_redraw()
	if stop.visit:
		visited.emit(stop.building)


# --- Drawing ------------------------------------------------------------------

func _draw() -> void:
	_draw_body()
	var cam := get_viewport().get_camera_2d()
	if cam and cam.zoom.x < 0.9:
		return
	if is_camping():
		return
	if GameState.has_escort(courier_name) or (is_wagon and GameState.has_shotgun):
		_draw_guard(Vector2(-12, 0) if not is_wagon else Vector2(-3, -12))
	if _stun > 0.0:
		# Little stars over the head.
		var t := fmod(_step + Time.get_ticks_msec() / 150.0, TAU)
		for i in 3:
			var a := t + i * TAU / 3.0
			draw_rect(Rect2(Vector2(cos(a) * 6.0, -22 + sin(a) * 2.0), Vector2(2, 2)), Color("ffe08a"))
	if injury >= 0.3:
		draw_rect(Rect2(Vector2(5, -18), Vector2(5, 2)), Color("f4f0e8"))  # Bandage cross.
		draw_rect(Rect2(Vector2(6.5, -19.5), Vector2(2, 5)), Color("c03030"))


## A small guard with a rifle: an escort beside the courier, or a shotgun rider on the wagon.
func _draw_guard(at: Vector2) -> void:
	draw_rect(Rect2(at + Vector2(-2, -4), Vector2(4, 4)), Color("2e2a26"))
	draw_rect(Rect2(at + Vector2(-3, -10), Vector2(6, 6)), Color("5a5a52"))
	draw_rect(Rect2(at + Vector2(-2, -14), Vector2(4, 4)), Color("d8a880"))
	draw_rect(Rect2(at + Vector2(-4, -15), Vector2(8, 1)), Color("1e1a16"))
	draw_line(at + Vector2(3, -12), at + Vector2(8, -17), Color("3a2a1a"), 1.0)


func _draw_body() -> void:
	# Zoomed far out, draw a big marker so couriers are easy to spot.
	var cam := get_viewport().get_camera_2d()
	if cam and cam.zoom.x < 0.9:
		var r := 6.0 / cam.zoom.x
		draw_circle(Vector2(0, -r), r, Color(0, 0, 0, 0.5))
		draw_circle(Vector2(0, -r), r * 0.8, coat().lightened(0.15))
		if selected:
			draw_arc(Vector2(0, -r), r * 1.2, 0, TAU, 24, Color(1, 0.85, 0.2, 0.9), r * 0.25)
		return
	if is_camping():
		_draw_camp()
		return
	if is_wagon:
		_draw_wagon()
		return
	if rides_horse():
		_draw_on_horse()
		return
	# Placeholder pixel courier, standing on its feet at (0, 0).
	var bob := 0.0
	if not _path.is_empty():
		bob = -1.0 if fmod(_step, 2.0) < 1.0 else 0.0
	var o := Vector2(0, bob)
	if selected:
		draw_arc(Vector2.ZERO, 7.0, 0, TAU, 16, Color(1, 0.85, 0.2, 0.9), 1.0)
	draw_rect(Rect2(Vector2(-4, -1), Vector2(8, 2)), Color(0, 0, 0, 0.3))  # shadow
	if uses_cart():
		# Hand cart in front of the courier.
		draw_rect(Rect2(Vector2(4, -7), Vector2(9, 5)), Color("8a6440"))
		draw_rect(Rect2(Vector2(4, -7), Vector2(9, 1)), Color("6b4a2b"))
		draw_rect(Rect2(Vector2(7, -3), Vector2(3, 3)), Color("3d3a4a"))
		if not carried.is_empty():
			draw_rect(Rect2(Vector2(5, -10), Vector2(7, 3)), Color("b0834f"))
	draw_rect(Rect2(o + Vector2(-2, -4), Vector2(4, 4)), Color("3d3a4a"))  # legs
	draw_rect(Rect2(o + Vector2(-3, -10), Vector2(6, 6)), coat())  # coat
	draw_rect(Rect2(o + Vector2(-2, -14), Vector2(4, 4)), Color("e0b48a"))  # face
	draw_rect(Rect2(o + Vector2(-4, -15), Vector2(8, 1)), Color("4a3520"))  # hat brim
	draw_rect(Rect2(o + Vector2(-2, -17), Vector2(4, 2)), Color("4a3520"))  # hat top
	if uses_cart():
		return
	var has_letter := carried.any(func(c: Order) -> bool: return not c.is_parcel())
	var has_parcel := carried.any(func(c: Order) -> bool: return c.is_heavy())
	if has_letter:
		draw_rect(Rect2(o + Vector2(2, -9), Vector2(5, 4)), Color("efe4c4"))  # letter
		draw_rect(Rect2(o + Vector2(2, -9), Vector2(5, 1)), Color("a33a2a"))
	if has_parcel:
		draw_rect(Rect2(o + Vector2(-8, -11), Vector2(6, 6)), Color("b0834f"))  # box on back
		draw_rect(Rect2(o + Vector2(-8, -9), Vector2(6, 1)), Color("6b4a2b"))


## Placeholder pixel horse with your courier riding it, hooves at (0, 0).
func _draw_on_horse() -> void:
	var moving := not _path.is_empty()
	var gait := fmod(_step * 0.8, 2.0) < 1.0 if moving else true
	var bob := -1.0 if moving and not gait else 0.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_facing, 1.0))  # Mirror when heading left.
	if selected:
		draw_arc(Vector2(0, -4), 11.0, 0, TAU, 20, Color(1, 0.85, 0.2, 0.9), 1.0)
	draw_rect(Rect2(Vector2(-9, -1), Vector2(18, 2)), Color(0, 0, 0, 0.3))  # shadow
	var coat := Color("7a4e2e")
	var dark := Color("4a2e1a")
	# Legs, alternating as it trots.
	var front := 0.0 if gait else 1.0
	draw_rect(Rect2(Vector2(-7 + front, -5), Vector2(2, 5)), dark)
	draw_rect(Rect2(Vector2(-4 - front, -5), Vector2(2, 5)), coat)
	draw_rect(Rect2(Vector2(3 + front, -5), Vector2(2, 5)), dark)
	draw_rect(Rect2(Vector2(6 - front, -5), Vector2(2, 5)), coat)
	var o := Vector2(0, bob)
	draw_rect(Rect2(o + Vector2(-8, -10), Vector2(16, 6)), coat)  # body
	draw_rect(Rect2(o + Vector2(6, -15), Vector2(3, 7)), coat)  # neck
	draw_rect(Rect2(o + Vector2(7, -16), Vector2(5, 3)), coat)  # head
	draw_rect(Rect2(o + Vector2(11, -15), Vector2(1, 2)), dark)  # muzzle
	draw_rect(Rect2(o + Vector2(6, -16), Vector2(2, 6)), dark)  # mane
	draw_rect(Rect2(o + Vector2(-10, -10), Vector2(2, 5)), dark)  # tail
	# Saddlebags with whatever is being carried.
	var has_parcel := carried.any(func(c: Order) -> bool: return c.is_heavy())
	draw_rect(Rect2(o + Vector2(-7, -9), Vector2(4, 4)), Color("8a6440"))
	if has_parcel:
		draw_rect(Rect2(o + Vector2(-8, -14), Vector2(6, 4)), Color("b0834f"))
		draw_rect(Rect2(o + Vector2(-8, -13), Vector2(6, 1)), Color("6b4a2b"))
	# Rider.
	draw_rect(Rect2(o + Vector2(-1, -12), Vector2(3, 4)), Color("3d3a4a"))  # leg
	draw_rect(Rect2(o + Vector2(-2, -17), Vector2(5, 6)), coat())  # coat
	draw_rect(Rect2(o + Vector2(-1, -21), Vector2(4, 4)), Color("e0b48a"))  # face
	draw_rect(Rect2(o + Vector2(-3, -22), Vector2(8, 1)), Color("4a3520"))  # hat brim
	draw_rect(Rect2(o + Vector2(-1, -24), Vector2(4, 2)), Color("4a3520"))  # hat top
	if carried.any(func(c: Order) -> bool: return not c.is_parcel()):
		draw_rect(Rect2(o + Vector2(3, -16), Vector2(4, 3)), Color("efe4c4"))  # letter
		draw_rect(Rect2(o + Vector2(3, -16), Vector2(4, 1)), Color("a33a2a"))
	draw_set_transform(Vector2.ZERO)


## Placeholder pixel wagon pulled by a horse, wheels on (0, 0).
## The cargo wagon has a canvas cover; the stagecoach is a closed red coach.
func _draw_wagon() -> void:
	var moving := not _path.is_empty()
	var gait := fmod(_step * 0.8, 2.0) < 1.0 if moving else true
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_facing, 1.0))
	if selected:
		draw_arc(Vector2(0, -6), 16.0, 0, TAU, 24, Color(1, 0.85, 0.2, 0.9), 1.0)
	draw_rect(Rect2(Vector2(-13, -1), Vector2(28, 2)), Color(0, 0, 0, 0.3))  # shadow
	# Horse in front.
	var coat := Color("6b4a2b")
	var dark := Color("3e2a18")
	var front := 0.0 if gait else 1.0
	draw_rect(Rect2(Vector2(7 + front, -4), Vector2(2, 4)), dark)
	draw_rect(Rect2(Vector2(11 - front, -4), Vector2(2, 4)), coat)
	draw_rect(Rect2(Vector2(6, -8), Vector2(8, 4)), coat)
	draw_rect(Rect2(Vector2(12, -11), Vector2(2, 4)), coat)
	draw_rect(Rect2(Vector2(13, -12), Vector2(3, 2)), coat)
	draw_rect(Rect2(Vector2(4, -6), Vector2(3, 1)), dark)  # shaft
	if GameState.has_team:
		# The lead pair, out in front.
		var lead := Color("7a5a3a")
		draw_rect(Rect2(Vector2(16 + front, -4), Vector2(2, 4)), dark)
		draw_rect(Rect2(Vector2(20 - front, -4), Vector2(2, 4)), lead)
		draw_rect(Rect2(Vector2(15, -8), Vector2(8, 4)), lead)
		draw_rect(Rect2(Vector2(21, -11), Vector2(2, 4)), lead)
		draw_rect(Rect2(Vector2(22, -12), Vector2(3, 2)), lead)
		draw_rect(Rect2(Vector2(13, -7), Vector2(3, 1)), dark)
	if is_stagecoach():
		var ups: Array = GameState.stage_upgrades
		var paint := GameState.company_paint()
		var body := paint.lightened(0.12) if ups.has("paint") else paint.darkened(0.1)
		var gold := Color("f0c850") if ups.has("paint") else Color("d8b04a")
		draw_rect(Rect2(Vector2(-12, -14), Vector2(16, 11)), body)
		draw_rect(Rect2(Vector2(-12, -15), Vector2(16, 2)), body.darkened(0.4))
		var glass := Color("f4e2b0") if ups.has("seats") else Color("e8d9a8")
		draw_rect(Rect2(Vector2(-10, -12), Vector2(4, 4)), glass)  # windows
		draw_rect(Rect2(Vector2(-4, -12), Vector2(4, 4)), glass)
		if ups.has("seats"):
			draw_rect(Rect2(Vector2(-10, -10), Vector2(4, 2)), Color("8a2a4a"))  # velvet
			draw_rect(Rect2(Vector2(-4, -10), Vector2(4, 2)), Color("8a2a4a"))
		draw_rect(Rect2(Vector2(-12, -5), Vector2(16, 1)), gold)  # trim
		if ups.has("paint"):
			draw_rect(Rect2(Vector2(-12, -14), Vector2(16, 1)), gold)
			draw_rect(Rect2(Vector2(-12, -14), Vector2(1, 10)), gold)
			draw_rect(Rect2(Vector2(3, -14), Vector2(1, 10)), gold)
		if ups.has("lamps"):
			draw_rect(Rect2(Vector2(4, -13), Vector2(2, 3)), Color("ffd27a"))
			draw_rect(Rect2(Vector2(-14, -13), Vector2(2, 3)), Color("ffd27a"))
		if ups.has("roof"):
			for x in [-10, -6]:
				draw_rect(Rect2(Vector2(x, -19), Vector2(3, 4)), Color("6a4a8a"))
				draw_rect(Rect2(Vector2(x, -21), Vector2(3, 2)), Color("e0b48a"))
		if ups.has("springs"):
			draw_line(Vector2(-11, -3), Vector2(3, -3), Color("2e2a24"), 1.0)
		_draw_logo(Vector2(-5, -8), gold)
	else:
		var bed := Color("8a6440")
		draw_rect(Rect2(Vector2(-12, -7), Vector2(16, 4)), bed)
		draw_rect(Rect2(Vector2(-12, -14), Vector2(16, 7)), Color("e6dcc0"))  # canvas cover
		for x in [-9, -4, 1]:
			draw_rect(Rect2(Vector2(x, -14), Vector2(1, 7)), Color("c4b896"))
		# A band in the company colour with the logo on it.
		draw_rect(Rect2(Vector2(-12, -12), Vector2(16, 4)), GameState.company_paint())
		_draw_logo(Vector2(-4, -10), Color("f4ead2"))
		if not carried.is_empty():
			draw_rect(Rect2(Vector2(-14, -9), Vector2(3, 3)), Color("b0834f"))  # crate on the tail
	# Wheels.
	draw_circle(Vector2(-9, -2), 2.5, Color("3d3a4a"))
	draw_circle(Vector2(1, -2), 2.5, Color("3d3a4a"))
	draw_circle(Vector2(-9, -2), 1.0, Color("8a7a5a"))
	draw_circle(Vector2(1, -2), 1.0, Color("8a7a5a"))
	# Teamster up front.
	draw_rect(Rect2(Vector2(2, -17), Vector2(4, 5)), coat())
	draw_rect(Rect2(Vector2(3, -20), Vector2(3, 3)), Color("e0b48a"))
	draw_rect(Rect2(Vector2(1, -21), Vector2(6, 1)), Color("4a3520"))
	draw_set_transform(Vector2.ZERO)


## The company logo, about 4 pixels across, centred on `c`.
func _draw_logo(c: Vector2, col: Color) -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_facing, 1.0))
	# Undo the mirror for the logo itself so letters read the right way.
	var x := c.x
	match CompanyData.LOGOS[GameState.company_logo]:
		"Initial":
			var letter := GameState.company_name.substr(0, 1).to_upper()
			var font := ThemeDB.fallback_font
			draw_set_transform(Vector2(x * _facing, 0), 0.0, Vector2.ONE)
			draw_string(font, Vector2(-2, c.y + 2.5), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, col)
		"Star":
			draw_rect(Rect2(Vector2(x - 0.5, c.y - 2), Vector2(1, 4)), col)
			draw_rect(Rect2(Vector2(x - 2, c.y - 0.5), Vector2(4, 1)), col)
			draw_rect(Rect2(Vector2(x - 1, c.y - 1), Vector2(2, 2)), col)
		"Horseshoe":
			draw_rect(Rect2(Vector2(x - 2, c.y - 2), Vector2(1, 4)), col)
			draw_rect(Rect2(Vector2(x + 1, c.y - 2), Vector2(1, 4)), col)
			draw_rect(Rect2(Vector2(x - 2, c.y + 1), Vector2(4, 1)), col)
		"Envelope":
			draw_rect(Rect2(Vector2(x - 2, c.y - 1.5), Vector2(4, 3)), col)
			draw_line(Vector2(x - 2, c.y - 1.5), Vector2(x, c.y), col.darkened(0.5), 0.5)
			draw_line(Vector2(x + 2, c.y - 1.5), Vector2(x, c.y), col.darkened(0.5), 0.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_facing, 1.0))


# --- Saving and loading -----------------------------------------------------------

func to_dict() -> Dictionary:
	var carried_ids := carried.map(func(o: Order) -> int: return o.id)
	return {
		"name": courier_name,
		"color": coat_color.to_html(),
		"is_player": is_player,
		"trait": trait_key,
		"branch": branch,
		"is_wagon": is_wagon,
		"horse": horse,
		"x": position.x,
		"y": position.y,
		"mode": mode,
		"departures": departures.duplicate(),
		"last_departure": _last_departure,
		"route": route.map(func(b: TownBuilding) -> String: return b.name),
		"area": area.map(func(b: TownBuilding) -> String: return b.name),
		"area_deliveries": area_deliveries,
		"orders": assigned.map(func(o: Order) -> Dictionary: return o.to_dict()),
		"carried": carried_ids,
		"injury": injury,
		"cash": cash,
	}


## Restores settings and loads its orders back in (they keep their order).
func apply_dict(d: Dictionary) -> void:
	position = Vector2(d.get("x", position.x), d.get("y", position.y))
	trait_key = d.get("trait", trait_key)
	branch = d.get("branch", "")
	injury = float(d.get("injury", 0.0))
	cash = int(d.get("cash", 0))
	is_wagon = d.get("is_wagon", false) and GameState.has_wagon
	horse = int(d.get("horse", -1))
	if horse >= GameState.horses.size() or is_wagon:
		horse = -1
	mode = int(d.get("mode", Mode.MANUAL)) as Mode
	departures = d.get("departures", [6, 12]).map(func(h: Variant) -> int: return int(h))
	_last_departure = int(d.get("last_departure", -1))
	route.clear()
	for n in d.get("route", []):
		var b := town_map.find_building(n)
		if b:
			route.append(b)
	area_deliveries = d.get("area_deliveries", false)
	area.clear()
	for n in d.get("area", []):
		var b := town_map.find_building(n)
		if b:
			area.append(b)
	var carried_ids: Array = d.get("carried", [])
	for od in d.get("orders", []):
		var o := Order.from_dict(od)
		var dest := town_map.find_building(o.drop_at())
		if dest == null:
			continue
		if carried_ids.has(float(o.id)) or carried_ids.has(o.id):
			# Already in the bag: only the drop-off is left.
			assigned.append(o)
			carried.append(o)
			stops[_stop_for(dest, 0)].drops.append(o)
		else:
			var pickup := town_map.find_building(o.pickup)
			if pickup:
				assigned.append(o)
				var pi := _stop_for(pickup, 0)
				stops[pi].pickups.append(o)
				stops[_stop_for(dest, pi + 1)].drops.append(o)
	_start_if_idle()


func _hint(text: String) -> void:
	get_tree().call_group("hud", "show_hint", text)


# --- Camping and robberies -----------------------------------------------------------

func horse_hunger() -> float:
	return float(GameState.horses[horse].hunger) if rides_horse() else 0.0


## Rides out to a good spot nearby and makes camp, before carrying on.
## Returns "" or why it can't.
func make_camp() -> String:
	if not rides_horse():
		return "Only riders make camp."
	for s in stops:
		if s.camp:
			return "Already heading to camp."
	var spot := town_map.find_camp_spot(position)
	if spot == Vector2.INF:
		return "No good camping spot nearby."
	var stop := Stop.new(null)
	stop.camp = true
	stop.camp_pos = spot
	var at := 1 if (_dwell >= 0.0 or _waiting_for_open) and not stops.is_empty() else 0
	stops.insert(at, stop)
	if at == 0:
		_walk_to_next_stop()
	_start_if_idle()
	return ""


## Goes straight to a point on the map, then carries on with its route.
func move_to(pos: Vector2) -> void:
	stops = stops.filter(func(st: Stop) -> bool: return not st.spot)  # Only one at a time.
	var stop := Stop.new(null)
	stop.spot = true
	stop.camp_pos = pos
	# Your click comes first: stop handing over (or waiting for a door to
	# open) and go now. The interrupted stop is picked up again afterwards.
	_dwell = -1.0
	_waiting_for_open = false
	stops.insert(0, stop)
	_walk_to_next_stop()
	_start_if_idle()


func is_camping() -> bool:
	return not stops.is_empty() and stops[0].camp and _dwell >= 0.0


## Bedded down at a hotel or camp for the night.
func is_sheltered() -> bool:
	return not stops.is_empty() and stops[0].night and _dwell >= 0.0


# --- Night shelter (hired couriers) -------------------------------------------

## Picks tonight's bed: the nearest hotel within reach if the company can pay
## for the room, otherwise a camp nearby. Orders carry on in the morning.
func _plan_shelter() -> void:
	_shelter_day = GameState.day
	var stop: Stop = null
	var hotel := _nearest_hotel()
	if hotel and GameState.can_afford(lodging_price()):
		stop = Stop.new(hotel)
	else:
		var spot := town_map.find_camp_spot(position)
		if spot == Vector2.INF:
			return  # Nowhere good: it rests where it stands.
		stop = Stop.new(null)
		stop.camp = true
		stop.camp_pos = spot
	stop.night = true
	_waiting_for_open = false
	stops.insert(0, stop)
	_walk_to_next_stop()
	_emit_status()


## Room for the courier, plus stabling and feed for its horse or team.
func lodging_price() -> int:
	return HOTEL_ROOM + (HOTEL_STABLING if rides_horse() or is_wagon else 0)


func _nearest_hotel() -> TownBuilding:
	var best: TownBuilding = null
	var best_d := HOTEL_REACH * TownMap.TILE
	for t in town_map.known_towns():
		var b := town_map.find_building(t.hotel)
		if b == null or not town_map.is_unlocked(b):
			continue
		var d := position.distance_to(b.door_world())
		if d <= best_d:
			best_d = d
			best = b
	return best


func _arrive_for_night() -> void:
	var stop := stops[0]
	if stop.is_hotel() and not stop.paid:
		stop.paid = GameState.spend_money(lodging_price(), "Lodging")
		if stop.paid:
			if rides_horse():
				GameState.horses[horse].hunger = 0.0
				GameState.gear_changed.emit()
			injury = maxf(0.0, injury - 0.5)
		else:
			# Couldn't pay after all: out to camp instead.
			var spot := town_map.find_camp_spot(position)
			if spot != Vector2.INF:
				stop.building = null
				stop.camp = true
				stop.camp_pos = spot
				_walk_to_next_stop()
				_emit_status()
				return
	_dwell = 0.0
	_emit_status()
	queue_redraw()


## Morning: drop any bed it never reached (you slept through to dawn, say).
func _end_night() -> void:
	_shelter_day = -1
	if is_sheltered():
		return  # _process finishes it as a normal stop.
	var before := stops.size()
	stops = stops.filter(func(st: Stop) -> bool: return not st.night)
	if stops.size() != before:
		_dwell = -1.0
		_walk_to_next_stop()
		_emit_status()


## Takes an order out of the bag for good (bandits!).
func lose_order(order: Order) -> void:
	carried.erase(order)
	assigned.erase(order)
	for st in stops:
		st.pickups.erase(order)
		st.drops.erase(order)
	_emit_status()
	queue_redraw()


## Tent, campfire and the horse resting beside it.
func _draw_camp() -> void:
	draw_rect(Rect2(Vector2(-12, -1), Vector2(24, 2)), Color(0, 0, 0, 0.3))
	var tent := Color("d8cba4")
	draw_colored_polygon(PackedVector2Array([Vector2(-12, 0), Vector2(-5, -10), Vector2(2, 0)]), tent)
	draw_line(Vector2(-5, -10), Vector2(-5, 0), tent.darkened(0.4), 1.0)
	var flicker := 1.0 if fmod(_dwell * 6.0, 2.0) < 1.0 else 0.0
	draw_rect(Rect2(Vector2(5, -2), Vector2(5, 2)), Color("5a3a22"))
	draw_rect(Rect2(Vector2(6, -5 - flicker), Vector2(3, 3 + flicker)), Color("f0a030"))
	draw_rect(Rect2(Vector2(7, -6 - flicker), Vector2(1, 1)), Color("ffe08a"))
	if selected:
		draw_arc(Vector2(0, -4), 14.0, 0, TAU, 20, Color(1, 0.85, 0.2, 0.9), 1.0)
