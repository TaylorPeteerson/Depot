class_name Railroad
extends Node2D
## Milestone 8: the railroad. Draws the track and the trains, keeps the
## timetable, and carries orders between depots. Trains run on a fixed
## timetable worked out from the clock, so nothing about them needs saving
## except the orders riding them (GameState.rail_shipments).
##
## Sending an order by rail: a courier takes it to the depot in its town
## (rail_stage 1), it rides the next train to the depot in the town it's going
## to, and waits there (rail_stage 2) for any courier to take it the last stretch.

var main: Node
var town_map: TownMap

var _points := PackedVector2Array()  ## Track points in world pixels.
var _dist: Array[float] = []  ## Distance (tiles) along the track to each point.
var _station_at: Array[float] = []  ## Distance (tiles) to each depot, in RailData.STATIONS order.
## Per direction (0 = from Cedar Bend, 1 = towards it): the depots in order,
## with arrive/leave times (seconds after the train sets off).
var _runs: Array = [[], []]
var _trip_time := 0.0
var _smoke := 0.0
var _check := 0.0
var _track: Node2D  ## The track, drawn behind the trains and only redrawn on zoom.
var _track_scale := -1.0


## Which line this is ("rail" or "river"). Shipments on it carry this key.
var line := "rail"


# --- What kind of line: overridden by the steamboats (Milestone 9) ------------

func stations() -> Array:
	return RailData.STATIONS


func track() -> Array:
	return RailData.TRACK


func line_speed() -> float:
	return RailData.TRAIN_SPEED


func dwell() -> float:
	return RailData.DWELL


## Hours of the day boats or trains leave each end of the line, on `for_day`.
func departures_on(_for_day: int) -> Array:
	return RailData.DEPARTURES


func is_open() -> bool:
	return GameState.has_railroad


func fee(order: Order) -> int:
	return GameState.rail_fee(order)


func vehicle() -> String:
	return "train"


func auto_enabled() -> bool:
	return GameState.rail_auto


func arrival_section() -> String:
	return OrderBoard.SECTION_RAIL


func ledger_category() -> String:
	return "Railroad"


func _ready() -> void:
	add_to_group("railroad")
	_build_track()
	_track = Node2D.new()
	_track.name = "Track"
	_track.show_behind_parent = true
	add_child(_track)
	_track.draw.connect(_draw_track)
	GameState.railroad_unlocked.connect(queue_redraw)
	GameState.company_changed.connect(queue_redraw)
	_track.queue_redraw()


func _build_track() -> void:
	var total := 0.0
	var points := track()
	for i in points.size():
		var p := TownMap.tile_to_world(points[i])
		if i > 0:
			total += p.distance_to(_points[i - 1]) / TownMap.TILE
		_points.append(p)
		_dist.append(total)
	for st in stations():
		var r: Rect2i = st.rect
		_station_at.append(_project(Vector2(r.get_center() * TownMap.TILE)))
	for dir in 2:
		var order: Array = range(stations().size())
		if dir == 1:
			order.reverse()
		var start: float = _station_at[order[0]]
		var t := 0.0
		var last := start
		for k in order.size():
			var i: int = order[k]
			t += absf(_station_at[i] - last) / line_speed()
			last = _station_at[i]
			var leave := t + (dwell() if k > 0 and k < order.size() - 1 else 0.0)
			_runs[dir].append({"station": i, "arrive": t, "leave": leave})
			t = leave
		_trip_time = t


## Distance along the track (tiles) of the point nearest `pos`.
func _project(pos: Vector2) -> float:
	var best := INF
	var best_d := 0.0
	for i in range(1, _points.size()):
		var q := Geometry2D.get_closest_point_to_segment(pos, _points[i - 1], _points[i])
		var d := q.distance_to(pos)
		if d < best:
			best = d
			best_d = _dist[i - 1] + q.distance_to(_points[i - 1]) / TownMap.TILE
	return best_d


## World position and heading at a distance (tiles) along the track.
func _at(d: float) -> Array:
	d = clampf(d, 0.0, _dist[-1])
	for i in range(1, _points.size()):
		if d <= _dist[i] or i == _points.size() - 1:
			var seg := _dist[i] - _dist[i - 1]
			var f := 0.0 if seg <= 0.0 else (d - _dist[i - 1]) / seg
			return [_points[i - 1].lerp(_points[i], clampf(f, 0.0, 1.0)), (_points[i] - _points[i - 1]).angle()]
	return [_points[-1], 0.0]


# --- Depots and the timetable -------------------------------------------------------

func station_index(station_name: String) -> int:
	var list := stations()
	for i in list.size():
		if list[i].name == station_name:
			return i
	return -1


## True if this line stops at that building.
func serves(b: TownBuilding) -> bool:
	return b != null and station_index(b.name) >= 0


## The depot (or landing) in a town, or null.
func depot_in(town: String) -> TownBuilding:
	for st in stations():
		if st.town == town:
			return town_map.find_building(st.name)
	return null


func trip_hours() -> float:
	return _trip_time / GameState.DAY_LENGTH * 24.0


func _offsets(dir: int, station: int) -> Dictionary:
	for s in _runs[dir]:
		if s.station == station:
			return s
	return {}


## The next train from one depot to another after time `after` (abs seconds):
## {"depart": s, "arrive": s, "dir": 0/1, "set_off": s (when it left the end of the line)}.
func next_train(from_station: int, to_station: int, after: float) -> Dictionary:
	if from_station < 0 or to_station < 0 or from_station == to_station:
		return {}
	var dir := 0 if to_station > from_station else 1
	var a := _offsets(dir, from_station)
	var b := _offsets(dir, to_station)
	var first_day := floori(after / GameState.DAY_LENGTH) - 1
	for dd in 4:
		for h in departures_on(first_day + dd + 1):
			var set_off: float = (first_day + dd) * GameState.DAY_LENGTH + h * GameState.DAY_LENGTH / 24.0
			var leave: float = set_off + float(a.leave)
			if leave >= after:
				return {"depart": leave, "arrive": set_off + float(b.arrive), "dir": dir, "set_off": set_off}
	return {}


## The next few trains leaving a depot in one direction: [{depart, set_off}].
func departures_from(station: int, dir: int, count: int) -> Array:
	var out: Array = []
	var a := _offsets(dir, station)
	if a.is_empty():
		return out
	var now := GameState.abs_seconds()
	var first_day := floori(now / GameState.DAY_LENGTH) - 1
	for dd in 4:
		for h in departures_on(first_day + dd + 1):
			var set_off: float = (first_day + dd) * GameState.DAY_LENGTH + h * GameState.DAY_LENGTH / 24.0
			var leave: float = set_off + float(a.leave)
			if leave >= now:
				out.append({"depart": leave, "set_off": set_off})
				if out.size() >= count:
					return out
	return out


## Whether this depot is the end of the line for trains going `dir`.
func is_last_stop(station: int, dir: int) -> bool:
	return _runs[dir][-1].station == station


## "Eastbound to Juniper Flats"-style name of a direction.
func direction_name(dir: int) -> String:
	var last: Dictionary = stations()[_runs[dir][-1].station]
	return "towards %s" % last.town


## The timetable for one direction: [[depot name, minutes after setting off]].
func timetable(dir: int) -> Array:
	var out: Array = []
	for s in _runs[dir]:
		out.append([stations()[s.station].name, float(s.leave) / GameState.DAY_LENGTH * 24.0 * 60.0])
	return out


# --- Sending orders by rail ------------------------------------------------------

## Why an order can't go by train from this depot, or "" if it can.
func rail_problem(order: Order, depot: TownBuilding) -> String:
	if not is_open():
		return "the %s hasn't come yet" % ("railroad" if line == "rail" else "steamboat line")
	if order.rail_stage != 0:
		return "it has already been on a %s" % ("train" if order.rail_line() == "rail" else "boat")
	if order.is_telegram() or order.is_passenger() or order.is_payment():
		return "%ss only carry mail, parcels, freight and strongboxes for you" % vehicle()
	if order.special == "cod":
		return "cash on delivery has to be handed over by your own courier"
	var pickup := town_map.find_building(order.pickup)
	var dest := town_map.find_building(order.destination)
	if pickup == null or dest == null:
		return "it's going nowhere"
	var from_town := town_map.town_of(pickup)
	var to_town := town_map.town_of(dest)
	if from_town == "" or to_town == "":
		return "it isn't going between two towns"
	if from_town == to_town:
		return "it stays in %s" % from_town
	if depot and town_map.town_of(depot) != from_town:
		return "it's picked up in %s, so it boards the %s in %s" % [from_town, vehicle(), from_town]
	if depot_in(from_town) == null or depot_in(to_town) == null:
		return "the %s doesn't reach %s" % ["railroad" if line == "rail" else "river", to_town if depot_in(to_town) == null else from_town]
	return ""


## True if a courier working on their own should send this order by train:
## when the train (with the walk to the depot, the wait, and the last stretch
## from the far depot) beats carrying it all the way by a good margin.
func should_auto_rail(order: Order, c: Courier) -> bool:
	if not auto_enabled() or order.is_freight() or rail_problem(order, null) != "":
		return false
	var p := town_map.find_building(order.pickup)
	var d := town_map.find_building(order.destination)
	var direct := town_map.find_path(p.door_world(), d.door_world()).size()
	if direct < RailData.AUTO_MIN_TILES:
		return false
	var from_depot := depot_in(town_map.town_of(p))
	var to_depot := depot_in(town_map.town_of(d))
	var speed := c.walk_speed / TownMap.TILE * c.skill_factor()  # Tiles a second, roughly.
	if c.rides_horse():
		speed *= GameState.HORSE_SPEED_FACTOR
	var to_depot_time := town_map.find_path(p.door_world(), from_depot.door_world(), c.is_wagon).size() / speed
	var last_stretch := town_map.find_path(to_depot.door_world(), d.door_world()).size() / (c.walk_speed / TownMap.TILE)
	var now := GameState.abs_seconds()
	var train := next_train(station_index(from_depot.name), station_index(to_depot.name), now + to_depot_time)
	if train.is_empty():
		return false
	var by_rail := float(train.arrive) - now + last_stretch
	return by_rail < direct / speed * RailData.AUTO_RAIL_MARGIN


## Marks the order as going by rail and gives it to the courier, to drop at the depot.
func route_by_rail(c: Courier, order: Order) -> void:
	var from_depot := depot_in(town_map.town_of(town_map.find_building(order.pickup)))
	var to_depot := depot_in(town_map.town_of(town_map.find_building(order.destination)))
	order.rail_stage = 1
	order.rail_line_key = line
	order.rail_from = from_depot.name
	order.rail_to = to_depot.name
	c.assign(order, town_map.find_building(order.pickup), from_depot)


## A courier handed the order over at the depot: pay the fee, put it on the next train.
func consign(order: Order) -> String:
	var cost := fee(order)
	GameState.pay_bill(cost, ledger_category())
	var train := next_train(station_index(order.rail_from), station_index(order.rail_to), GameState.abs_seconds())
	if train.is_empty():
		return ""
	order.rail_stage = 2
	order.origin = order.pickup
	GameState.rail_shipments.append({"order": order.to_dict(), "to": order.rail_to, "from": order.rail_from,
		"depart": train.depart, "arrive": train.arrive, "line": line})
	_count_sent(order)
	GameState.railroad_changed.emit()
	return "Handed to the %s: the %s %s takes the %s to the %s (arrives %s). Fee $%d." % [
		order.rail_from, GameState.abs_time_text(train.depart, false), vehicle(), order.cargo_name().to_lower(), order.rail_to,
		GameState.abs_time_text(train.arrive), cost]


func _count_sent(order: Order) -> void:
	GameState.rail_sent += 1
	if GameState.rail_sent == 1:
		GameState.add_news("%s sends its first shipment by rail, from the %s to the %s." % [GameState.company_name, order.rail_from, order.rail_to], 6)


func _process(delta: float) -> void:
	if not is_open():
		return
	if _scale() != _track_scale:
		_track_scale = _scale()
		_track.queue_redraw()
	_smoke += delta
	queue_redraw()
	_check += delta
	if _check < 0.5:
		return
	_check = 0.0
	var now := GameState.abs_seconds()
	var arrived := GameState.rail_shipments.filter(func(s: Dictionary) -> bool:
		return float(s.arrive) <= now and str(s.get("line", "rail")) == line)
	if arrived.is_empty():
		return
	var lines: Array[String] = []
	for s in arrived:
		GameState.rail_shipments.erase(s)
		var o := Order.from_dict(s.order)
		o.pickup = s.to
		o.rail_stage = 2
		o.created = GameState.play_time  # It's just come in: a fresh wait starts.
		o.section = arrival_section()
		main.order_board.reserve_id(o.id)
		main.order_board.orders.append(o)
		lines.append("%s for the %s" % [o.cargo_name().to_lower(), o.destination])
	main.order_board.orders_changed.emit(main.order_board.orders)
	GameState.railroad_changed.emit()
	Sound.play("whistle" if line == "rail" else "horn", -6.0)
	main.hud.show_hint(_arrival_hint(", ".join(lines)))


func _arrival_hint(what: String) -> String:
	return "Off the train: %s. Waiting at the depot for a courier (Orders, \"Off the train\")." % what


# --- Drawing -------------------------------------------------------------------------

func _draw() -> void:
	if not is_open():
		return
	var view := _view_rect()
	var now := GameState.abs_seconds()
	var first_day := floori(now / GameState.DAY_LENGTH) - 1
	for dd in 3:
		for h in departures_on(first_day + dd + 1):
			var set_off: float = (first_day + dd) * GameState.DAY_LENGTH + h * GameState.DAY_LENGTH / 24.0
			var e := now - set_off
			if e < 0.0 or e > _trip_time:
				continue
			for dir in 2:
				_draw_train(dir, e, view)


func _view_rect() -> Rect2:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return Rect2(Vector2.ZERO, town_map.world_size())
	var size := get_viewport_rect().size / cam.zoom
	return Rect2(cam.get_screen_center_position() - size / 2.0, size).grow(64)


## Where a train is, `e` seconds after setting off: distance along the track (tiles).
func _train_dist(dir: int, e: float) -> float:
	var stops: Array = _runs[dir]
	for k in stops.size():
		var s: Dictionary = stops[k]
		if e <= float(s.arrive):
			if k == 0:
				return _station_at[s.station]
			var prev: Dictionary = stops[k - 1]
			var f := (e - float(prev.leave)) / maxf(float(s.arrive) - float(prev.leave), 0.001)
			return lerpf(_station_at[prev.station], _station_at[s.station], clampf(f, 0.0, 1.0))
		if e <= float(s.leave):
			return _station_at[s.station]
	return _station_at[stops[-1].station]


## Zoomed out, the track and trains are drawn bigger so they stay easy to see.
func _scale() -> float:
	return 1.0 / minf(town_map._view_zoom, 1.0)


func _draw_track() -> void:
	if not is_open():
		return
	var tie := Color("5a4030")
	var rail := Color("9a9a9a")
	var w := _scale()
	var step := 10.0 * w
	for i in range(1, _points.size()):
		var a := _points[i - 1]
		var b := _points[i]
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		var length := a.distance_to(b)
		var s := 0.0
		while s <= length:
			var p := a + dir * s
			var tile := TownMap.world_to_tile(p)
			var t := town_map.terrain_at(tile)
			if t == TownMap.Terrain.WATER or t == TownMap.Terrain.FORD:
				# A trestle bridge over the creek.
				_track.draw_line(p - side * 9.0 * w, p + side * 9.0 * w, Color("6e5234"), 5.0 * w)
			_track.draw_line(p - side * 6.0 * w, p + side * 6.0 * w, tie, 3.0 * w)
			s += step
		_track.draw_line(a - side * 3.5 * w, b - side * 3.5 * w, rail, 1.5 * w)
		_track.draw_line(a + side * 3.5 * w, b + side * 3.5 * w, rail, 1.5 * w)


func _draw_train(dir: int, e: float, view: Rect2) -> void:
	var head := _train_dist(dir, e)
	var forward := 1.0 if dir == 0 else -1.0
	var sc := _scale() * (0.8 if _scale() > 1.0 else 1.0)
	var car_len := 1.75 * sc  # Tiles between car centres.
	var at: Array = _at(head)
	if not view.has_point(at[0]):
		var tail: Array = _at(head - forward * car_len * (RailData.CARS + 2))
		if not view.has_point(tail[0]):
			return
	var paint := GameState.company_paint() if GameState.has_mail_car else Color("6a2a22")
	var cars := ["engine", "tender", "mail", "freight", "freight", "coach"]
	for k in range(cars.size() - 1, -1, -1):
		var d := head - forward * car_len * k
		var p: Array = _at(d)
		var angle: float = p[1] + (0.0 if dir == 0 else PI)
		draw_set_transform(p[0], angle, Vector2(sc, sc))
		match cars[k]:
			"engine": _draw_engine()
			"tender":
				draw_rect(Rect2(-11, -6, 20, 12), Color("2a2a2a"))
				draw_rect(Rect2(-9, -4, 16, 8), Color("1a1a1a"))
			"mail":
				draw_rect(Rect2(-12, -6, 24, 12), paint)
				draw_rect(Rect2(-12, -6, 24, 2), paint.darkened(0.4))
				draw_rect(Rect2(-4, -2, 8, 4), Color("efe4c4"))  # "U.S. Mail" plate
			"freight":
				draw_rect(Rect2(-12, -6, 24, 12), Color("7a5a3a"))
				draw_line(Vector2(-12, -6), Vector2(12, 6), Color("5a4028"), 1.0)
				draw_line(Vector2(-12, 6), Vector2(12, -6), Color("5a4028"), 1.0)
			"coach":
				draw_rect(Rect2(-12, -6, 24, 12), Color("3a5a4a"))
				for wx in [-8, -2, 4]:
					var lit := Color("ffd27a") if GameState.is_night() else Color("c8d8d0")
					draw_rect(Rect2(wx, -2, 4, 4), lit)
	draw_set_transform(Vector2.ZERO)
	# Smoke puffs drifting from the stack.
	var front: Array = _at(head + forward * 0.4 * sc)
	for i in 3:
		var age := fmod(_smoke * 1.5 + i / 3.0, 1.0)
		draw_circle(front[0] + Vector2(-6.0 * age, -10.0 - 16.0 * age) * sc, (3.0 + 4.0 * age) * sc, Color(0.85, 0.85, 0.85, 0.55 * (1.0 - age)))


func _draw_engine() -> void:
	draw_rect(Rect2(-12, -6, 16, 12), Color("2e2e34"))  # cab and boiler
	draw_rect(Rect2(-12, -7, 8, 14), Color("8a2a22"))  # cab
	draw_rect(Rect2(4, -4, 8, 8), Color("3a3a42"))  # smokebox
	draw_circle(Vector2(8, 0), 2.5, Color("1a1a1a"))  # stack
	draw_colored_polygon(PackedVector2Array([Vector2(12, -6), Vector2(16, 0), Vector2(12, 6)]), Color("b8402a"))  # cowcatcher
	if GameState.is_night():
		draw_circle(Vector2(13, 0), 2.0, Color("ffe08a"))  # headlamp
