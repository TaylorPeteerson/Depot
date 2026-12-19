class_name Steamboats
extends Railroad
## Milestone 9: steamboats on the Muddy Fork, from Mesa Landing down to the sea
## at Port Ransome. They work like the railroad (an order goes to the landing in
## its town, rides the next boat and waits at the far landing), on a timetable
## that follows the seasons: plenty of boats at high water in spring, only a
## couple at low water in late summer, few in winter.
##
## Ships also come in from the sea to Port Ransome twice a day with imported
## goods for stores all over the territory.

var _waves := 0.0
var _ship_check := 0.0


func _init() -> void:
	line = "river"


func _ready() -> void:
	super._ready()
	remove_from_group("railroad")
	add_to_group("railroad")  # Couriers ask every line in this group.
	add_to_group("steamboats")
	GameState.coast_unlocked.connect(func() -> void:
		queue_redraw()
		_track.queue_redraw())


func stations() -> Array:
	return RiverData.LANDINGS


func track() -> Array:
	return RiverData.BOAT_PATH


func line_speed() -> float:
	return RiverData.BOAT_SPEED


func dwell() -> float:
	return RiverData.DWELL


func departures_on(for_day: int) -> Array:
	if GameState.river_state(maxi(for_day, 1)) == "low":
		return RiverData.LOW_WATER_DEPARTURES
	return RiverData.DEPARTURES[DangerData.SEASONS[GameState.season_index(maxi(for_day, 1))]]


func is_open() -> bool:
	return GameState.has_coast


func fee(order: Order) -> int:
	return GameState.river_fee(order)


func vehicle() -> String:
	return "steamboat"


func arrival_section() -> String:
	return OrderBoard.SECTION_RIVER


func ledger_category() -> String:
	return "Steamboats"


func _count_sent(order: Order) -> void:
	GameState.river_sent += 1
	if GameState.river_sent == 1:
		GameState.add_news("%s ships its first order down the %s, from %s to %s." % [
			GameState.company_name, RiverData.RIVER_NAME, order.rail_from, order.rail_to], 6)


func _arrival_hint(what: String) -> String:
	return "Off the boat: %s. Waiting at the landing for a courier (Orders, \"Off the boat\")." % what


## Today's departures, as text: "6 AM, 10 AM, 2 PM, 6 PM".
func departures_text(for_day := -1) -> String:
	var d := GameState.day if for_day < 0 else for_day
	return ", ".join(departures_on(d).map(func(h: int) -> String: return Newspaper._hour_text(h)))


func _process(delta: float) -> void:
	super._process(delta)
	if not is_open():
		return
	_waves += delta
	_ship_check += delta
	if _ship_check >= 1.0:
		_ship_check = 0.0
		_check_ship()


# --- Ships from the sea and imported goods ---------------------------------------------

## The ship due in at this hour (abs hours), or -1.
func _ship_due() -> int:
	var h := floori(GameState.abs_hours())
	for sh in RiverData.SHIP_HOURS:
		var key: int = (GameState.day - 1) * 24 + int(sh)
		if h >= key and h < key + 1:
			return key
	return -1


func ship_in_port() -> bool:
	if GameState.last_ship < 0:
		return false
	return GameState.abs_hours() - GameState.last_ship < RiverData.SHIP_IN_PORT


func _check_ship() -> void:
	var due := _ship_due()
	if due < 0 or due == GameState.last_ship:
		if not ship_in_port():
			queue_redraw()
		return
	GameState.last_ship = due
	var n := randi_range(RiverData.IMPORTS_PER_SHIP.x, RiverData.IMPORTS_PER_SHIP.y)
	var made := 0
	for i in n:
		if main.order_board.spawn_import():
			made += 1
	if made > 0:
		Sound.play("horn", -4.0)
		main.hud.show_hint("A ship from back East is in at Port Ransome: %d crate%s of imported goods at the Customs House (Orders, \"Imported goods\")." % [made, "" if made == 1 else "s"])
	queue_redraw()


# --- Drawing -------------------------------------------------------------------------------

## The river line has no track: just little buoys marking the channel.
func _draw_track() -> void:
	if not is_open():
		return
	var w := _scale()
	for i in range(1, _points.size()):
		var a := _points[i - 1]
		var b := _points[i]
		var length := a.distance_to(b)
		var s := 0.0
		while s < length:
			var p := a.lerp(b, s / length)
			_track.draw_circle(p, 1.6 * w, Color(0.85, 0.25, 0.2, 0.7))
			s += 120.0


func _draw() -> void:
	super._draw()
	if is_open() and ship_in_port():
		_draw_ship()


## Called by the railroad's drawing for each boat on the river.
func _draw_train(dir: int, e: float, view: Rect2) -> void:
	var at: Array = _at(_train_dist(dir, e))
	if not view.has_point(at[0]):
		return
	var sc := _scale() * (0.8 if _scale() > 1.0 else 1.0)
	var heading: float = at[1] + (0.0 if dir == 0 else PI)
	var facing := 1.0 if cos(heading) >= 0.0 else -1.0
	var p: Vector2 = at[0]
	draw_set_transform(p, 0.0, Vector2(sc * facing, sc))
	_draw_boat()
	draw_set_transform(Vector2.ZERO)
	# Smoke from the twin stacks, and a wake.
	for i in 3:
		var age := fmod(_waves * 1.2 + i / 3.0, 1.0)
		draw_circle(p + Vector2(4.0 * facing - 8.0 * age * facing, -20.0 - 14.0 * age) * sc, (2.5 + 3.5 * age) * sc,
			Color(0.3, 0.3, 0.3, 0.5 * (1.0 - age)))
	for k in 3:
		var off := fmod(_waves * 20.0 + k * 6.0, 18.0)
		draw_line(p + Vector2(-16.0 * facing - off * facing, 5) * sc, p + Vector2(-20.0 * facing - off * facing, 5) * sc,
			Color(1, 1, 1, 0.5 - off / 40.0), 1.0)


## A stern-wheeler, facing right: hull, two decks, twin stacks, the paddle wheel.
func _draw_boat() -> void:
	var paint := GameState.company_paint() if GameState.has_cabin else Color("8a2a22")
	draw_colored_polygon(PackedVector2Array([Vector2(-16, 2), Vector2(18, 2), Vector2(14, 7), Vector2(-16, 7)]), Color("efe4c4"))
	draw_rect(Rect2(-14, -4, 24, 6), Color("f4ead2"))  # Main deck
	draw_rect(Rect2(-10, -9, 16, 5), Color("e8dcc0"))  # Texas deck
	draw_rect(Rect2(-12, -4, 4, 2), paint)
	draw_rect(Rect2(2, -18, 2, 9), Color("2a2a2a"))  # Stacks
	draw_rect(Rect2(6, -18, 2, 9), Color("2a2a2a"))
	draw_rect(Rect2(-20, -3, 5, 9), Color("8a3a2a"))  # Paddle wheel
	for k in 3:
		var y := -2 + fmod(_waves * 8.0 + k * 3.0, 9.0)
		draw_line(Vector2(-20, y), Vector2(-15, y), Color("3a1a12"), 1.0)
	if GameState.is_night():
		for x in [-10, -4, 2]:
			draw_rect(Rect2(x, -2, 2, 2), Color("ffd27a"))


## An ocean ship tied up off the wharf while it's in port.
func _draw_ship() -> void:
	var p := TownMap.tile_to_world(Vector2i(522, 232))
	var sc := _scale() * (0.8 if _scale() > 1.0 else 1.0)
	draw_set_transform(p, 0.0, Vector2(sc, sc))
	draw_colored_polygon(PackedVector2Array([Vector2(-26, 0), Vector2(28, 0), Vector2(20, 9), Vector2(-22, 9)]), Color("3a2a22"))
	draw_rect(Rect2(-18, -4, 30, 4), Color("e8dcc0"))
	for mx in [-12, 4, 18]:
		draw_rect(Rect2(mx, -30, 2, 26), Color("5a4030"))
		draw_rect(Rect2(mx - 7, -26, 16, 9), Color(0.95, 0.93, 0.85, 0.9))
	draw_rect(Rect2(-4, -12, 3, 8), Color("2a2a2a"))  # A funnel: half sail, half steam.
	draw_set_transform(Vector2.ZERO)
