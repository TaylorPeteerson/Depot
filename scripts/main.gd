extends Node2D
## Wires the game together: orders, map clicks, couriers, menus and pay.

const HIRED_NAMES := CompanyData.COURIER_NAMES
const HIRED_COLORS := CompanyData.COURIER_COLORS
## How many people are looking for work at each post office.
const CANDIDATES := 3

@onready var town_map: TownMap = $TownMap
@onready var player_courier: Courier = $Courier
@onready var camera: MapCamera = $MapCamera
@onready var order_board: OrderBoard = $OrderBoard
@onready var hud: Hud = $Hud

## What a telegram pays if it arrives after its deadline.
const LATE_TELEGRAM_PAY := 2
const NIGHT_TINT := Color(0.38, 0.42, 0.68)

var couriers: Array[Courier] = []
var contract_board: ContractBoard
var bandits: Bandits
var dangers: Dangers  ## Weather, seasons, territory events, posses.
var wildlife: Wildlife
var weather_fx: WeatherFX
var railroad: Railroad  ## Milestone 8: track, trains and orders sent by rail.
var steamboats: Steamboats  ## Milestone 9: steamboats on the river, ships at the port.
var rivals: Rivals
var newspaper: Newspaper
var progress: Progress  ## Milestone 10: tutorial, challenge, achievements.
var night: CanvasModulate  ## Tints the map darker at night.
var _ui_timer := 0.0
var _autosave_timer := 0.0
var selected_courier: Courier  ## Orders you pick go to this courier.
var selected_order: Order = null
var _speed_before_pause := 1.0
var _wage_owed := 0.0
var _hired_total := 0

# Route / pickup area editing.
var _edit_courier: Courier = null
var _edit_kind := ""

# Road building: waypoints in tiles while planning.
var _road_mode := false
var _road_points: Array[Vector2i] = []
var _road_hover := Vector2i(-1, -1)
var _fog_timer := 0.0
## People looking for work: [{"name", "trait", "color"}]. A new lot each day.
var _candidates: Array = []
var _candidates_day := -1
## Way stations: when each horse was last fed at one (horse index -> play_time).
var _way_fed := {}
var _way_timer := 0.0
var _was_night := false
var _last_mouse := Vector2.INF
var _hungry_warned := {}  ## Couriers already told their horse is very hungry.


func _ready() -> void:
	add_to_group("main")
	bandits = Bandits.new()
	bandits.name = "Bandits"
	bandits.main = self
	add_child(bandits)
	night = CanvasModulate.new()
	add_child(night)
	wildlife = Wildlife.new()
	wildlife.name = "Wildlife"
	wildlife.town_map = town_map
	wildlife.main = self
	town_map.add_child(wildlife)
	dangers = Dangers.new()
	dangers.name = "Dangers"
	dangers.main = self
	add_child(dangers)
	railroad = Railroad.new()
	railroad.name = "Railroad"
	railroad.main = self
	railroad.town_map = town_map
	town_map.add_child(railroad)
	town_map.move_child(railroad, town_map.fog.get_index())  # Under the fog.
	steamboats = Steamboats.new()
	steamboats.name = "Steamboats"
	steamboats.main = self
	steamboats.town_map = town_map
	town_map.add_child(steamboats)
	town_map.move_child(steamboats, town_map.fog.get_index())
	rivals = Rivals.new()
	rivals.name = "Rivals"
	rivals.main = self
	add_child(rivals)
	newspaper = Newspaper.new()
	newspaper.name = "Newspaper"
	newspaper.main = self
	add_child(newspaper)
	var fx_layer := CanvasLayer.new()
	fx_layer.name = "WeatherLayer"
	add_child(fx_layer)
	move_child(fx_layer, hud.get_index())  # Under the menus.
	weather_fx = WeatherFX.new()
	fx_layer.add_child(weather_fx)
	contract_board = ContractBoard.new()
	contract_board.name = "ContractBoard"
	contract_board.town_map = town_map
	contract_board.order_board = order_board
	add_child(contract_board)
	camera.clicked.connect(_on_map_clicked)
	order_board.orders_changed.connect(_on_orders_changed)
	GameState.parcels_unlocked.connect(_on_parcels_unlocked)
	GameState.outskirts_unlocked.connect(_on_outskirts_unlocked)
	camera.view_changed.connect(hud.set_view)
	hud.view_toggled.connect(camera.toggle_view)
	GameState.gear_changed.connect(_refresh_orders)
	hud.order_selected.connect(_on_order_selected)
	hud.order_queued.connect(_queue_order)
	hud.speed_selected.connect(_set_speed)
	hud.courier_selected.connect(_select_courier)
	hud.courier_menu_requested.connect(open_courier_menu)
	hud.edit_finished.connect(_finish_edit)
	hud.edit_cleared.connect(_clear_edit)
	hud.contracts_requested.connect(open_contracts)
	hud.couriers_menu_requested.connect(open_couriers_menu)
	hud.game_menu_requested.connect(open_game_menu)
	GameState.springs_unlocked.connect(_on_springs_unlocked)
	GameState.territory_unlocked.connect(_on_territory_unlocked)
	hud.roads_requested.connect(toggle_road_mode)
	hud.company_requested.connect(open_company_menu)
	hud.camp_requested.connect(func() -> void: camp(selected_courier))
	order_board.order_gave_up.connect(_on_order_gave_up)
	GameState.wagon_changed.connect(_on_wagon_changed)
	GameState.railroad_unlocked.connect(_on_railroad_unlocked)
	GameState.coast_unlocked.connect(_on_coast_unlocked)
	hud.paper_requested.connect(open_newspaper)

	player_courier.order_board = order_board
	_add_courier(player_courier)
	GameState.migrate_old_save()
	var fresh := GameState.fresh_start
	GameState.fresh_start = false
	if not GameState.pending_load.is_empty():
		_apply_save(GameState.pending_load)
		GameState.pending_load = {}
		hud.show_hint("Game loaded (slot %d)." % GameState.slot)
	else:
		hud.show_hint("Welcome to Depot! Open Orders (%s) and pick a letter to get started." % Settings.key_text("depot_orders"))
	_select_courier(player_courier)
	if GameState.has_outskirts:
		hud.show_view_button()
		hud.show_contracts_button()
	hud.set_view(camera.is_outskirts_view())
	progress = Progress.new()
	progress.name = "Progress"
	progress.main = self
	add_child(progress)
	hud.show_speed(Engine.time_scale)
	Sound.music("game")
	if fresh:
		_opening_letter()
		(func() -> void: save_game()).call_deferred()  # The slot shows this company from the start.


## The first letter of a new game, with the challenge if there is one.
func _opening_letter() -> void:
	var body := "Welcome to %s. The town has letters piling up and nobody to carry them. Take them from the Post Office to whoever they're for, and you'll be paid for each one.\n\nDo well and the General Store will want parcels carried, folks out of town will write, and the territory beyond will open up." % TownMap.HOME_NAME
	var c: Dictionary = ProgressData.CHALLENGES.get(GameState.challenge, ProgressData.CHALLENGES.free)
	if GameState.challenge != "free":
		body += "\n\nYour challenge, %s: %s It's spring %d now. A year is 16 days." % [c.name, c.blurb, ProgressData.START_YEAR]
	if GameState.tutorial_step == 0:
		body += "\n\nThe tutorial at the top left will walk you through the first steps."
	hud.show_letter("A letter from the Postmaster", body + "\n\n- J. Whitlock, Postmaster")


func _process(delta: float) -> void:
	var mouse := get_global_mouse_position()
	if mouse != _last_mouse:
		_last_mouse = mouse  # Only look for the building under it when it moves.
		town_map.set_hovered(town_map.building_at(mouse))
	_pay_wages(delta)
	night.color = Color.WHITE.lerp(NIGHT_TINT, GameState.darkness())
	if GameState.is_night() != _was_night:
		_was_night = GameState.is_night()
		if _was_night:
			hud.show_hint("Night falls: deliveries stop until 6 AM. Hired couriers take a hotel room or make camp. You can still move couriers, camp, or sleep at a hotel to skip ahead." + _collect_purses())
		else:
			hud.show_hint("Morning: back to work.")
	# Telegram countdowns and horse hunger tick in the UI once a second.
	_ui_timer += delta
	if _ui_timer >= 1.0:
		_ui_timer = 0.0
		if hud.orders_open() and order_board.orders.any(func(o: Order) -> bool: return o.has_deadline()):
			_refresh_orders()
		if selected_courier and selected_courier.rides_horse():
			_on_courier_status(selected_courier)
	# Couriers clear the fog around them as they travel.
	_fog_timer += delta
	if _fog_timer >= 0.2:
		_fog_timer = 0.0
		_check_ferries()
		for c in couriers:
			var sight := 6.0 if c.mount() == "" else 8.0
			if c.trait_key == "scout":
				sight += CompanyData.TRAIT_FOG_SCOUT
			sight *= GameState.sight_mult()
			town_map.fog.reveal_circle(TownMap.world_to_tile(c.position), sight)
	_way_timer += delta
	if _way_timer >= 1.0:
		_way_timer = 0.0
		_feed_at_way_stations()
	if _road_mode:
		var tile := TownMap.world_to_tile(get_global_mouse_position())
		if get_viewport().gui_get_hovered_control() != null:
			tile = Vector2i(-1, -1)  # Over the buttons, not the map.
		if tile != _road_hover:
			_road_hover = tile
			_update_road_plan()
	_autosave_timer += delta
	if _autosave_timer >= GameState.AUTOSAVE_INTERVAL:
		_autosave_timer = 0.0
		if save_game(true):
			hud.show_hint("Autosaved.")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game(true)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.ctrl_pressed and Settings.pressed(event, "depot_save"):
		var ok := save_game()
		hud.show_hint("Game saved (slot %d)." % GameState.slot if ok else "Couldn't save the game.")
		if ok:
			progress.note("save")
		return
	var handled := true
	if Settings.pressed(event, "depot_contracts"):
		if GameState.has_outskirts:
			open_contracts()
	elif Settings.pressed(event, "depot_couriers"):
		open_couriers_menu()
	elif Settings.pressed(event, "depot_company"):
		open_company_menu()
	elif Settings.pressed(event, "depot_camp"):
		camp(selected_courier)
	elif Settings.pressed(event, "depot_ledger"):
		open_company_menu("Ledger")
	elif Settings.pressed(event, "depot_roads"):
		if GameState.has_territory:
			toggle_road_mode()
	elif Settings.pressed(event, "depot_pause"):
		_set_speed(_speed_before_pause if Engine.time_scale == 0.0 else 0.0)
	elif Settings.pressed(event, "depot_speed1"):
		_set_speed(1.0)
	elif Settings.pressed(event, "depot_speed2"):
		_set_speed(2.0)
	elif Settings.pressed(event, "depot_speed3"):
		_set_speed(4.0)
	elif Settings.pressed(event, "depot_orders"):
		hud.toggle_orders()
	elif Settings.pressed(event, "depot_paper"):
		open_newspaper()
	elif Settings.pressed(event, "depot_stats"):
		hud.add_child(StatsMenu.new())
	elif Settings.pressed(event, "depot_view"):
		camera.toggle_view()
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
		return
	match key.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			if _road_mode:
				_build_road()
			elif _edit_courier:
				_finish_edit()
		KEY_BACKSPACE:
			if _road_mode and not _road_points.is_empty():
				_road_points.pop_back()
				_update_road_plan()
		KEY_ESCAPE:
			if _road_mode:
				toggle_road_mode()
			elif _edit_courier:
				_finish_edit()
			elif hud.orders_open():
				hud.toggle_orders(false)
			else:
				_select_order(null)
		# Testing shortcuts. They only work when running from the Godot editor.
		KEY_F6:
			if OS.is_debug_build():
				GameState.unlock_parcels()
				GameState.unlock_outskirts()
				GameState.unlock_springs()
				GameState.unlock_territory()
				GameState.unlock_railroad()
				GameState.unlock_coast()
				if not GameState.has_bank_account:
					GameState.has_bank_account = true
				GameState.bank_balance += 6000
				GameState.add_money(1000, "Testing")
				GameState.bank_changed.emit()
				# Milestone 6: materials, skill points, and every bit of land to build on.
				for m in CompanyData.MATERIALS:
					GameState.add_material(m, 10)
				GameState.add_xp(CompanyData.XP_PER_POINT * 6)
				for prop in GameState.PROPERTY:
					if not GameState.owns(prop):
						GameState.owned_property.append(prop)
				GameState.finish_all_construction()
				GameState.property_changed.emit()
				hud.show_hint("Testing: everything unlocked, $7,000, 10 of each material, 6 skill points, all land. Press F6 again to finish any building work.")
		KEY_F5:
			if OS.is_debug_build():
				newspaper.publish()  # Testing: print the paper now.
				open_newspaper()
		KEY_F4:
			if OS.is_debug_build():
				var k := dangers.start_event()
				hud.show_hint("Testing: started %s." % (k if k != "" else "nothing (all running or locked)"))
		KEY_F3:
			if OS.is_debug_build():
				# Testing: next weather.
				var keys := DangerData.WEATHER.keys()
				var i := keys.find(GameState.weather())
				GameState.weather_plan[0] = keys[(i + 1) % keys.size()]
				GameState.weather_changed.emit()
				hud.show_hint("Testing: weather is now %s." % DangerData.weather_name(GameState.weather()))
		KEY_F11:
			if OS.is_debug_build():
				GameState.fog_off = not GameState.fog_off
				town_map.fog.queue_redraw()
				hud.show_hint("Fog %s (testing)." % ("off" if GameState.fog_off else "back on"))
		KEY_F7:
			if OS.is_debug_build():
				GameState.unlock_parcels()
				GameState.unlock_outskirts()
				GameState.unlock_springs()
				GameState.add_money(1000, "Testing")
		KEY_F8:
			if OS.is_debug_build():
				GameState.unlock_parcels()
				GameState.unlock_outskirts()
		KEY_F9:
			if OS.is_debug_build():
				GameState.unlock_parcels()
		KEY_F10:
			if OS.is_debug_build():
				GameState.add_money(50, "Testing")


func _set_speed(speed: float, force := false) -> void:
	if speed <= 0.0 and GameState.hardcore and not force:
		hud.show_hint("Hardcore mode: no pausing. Turn it off in the Game menu.")
		hud.show_speed(Engine.time_scale)
		return
	if speed > 0.0:
		_speed_before_pause = speed
	if speed != 1.0 and progress:
		progress.note("speed")
	Engine.time_scale = speed
	hud.show_speed(speed)


# --- Couriers -------------------------------------------------------------------

func _add_courier(c: Courier) -> void:
	couriers.append(c)
	c.delivered.connect(_on_delivered.bind(c))
	c.visited.connect(_on_visited)
	c.status_changed.connect(_on_courier_status)
	hud.set_couriers(couriers, selected_courier)


func _select_courier(c: Courier) -> void:
	if selected_courier:
		selected_courier.selected = false
	selected_courier = c
	c.selected = true
	hud.set_couriers(couriers, selected_courier)
	_on_courier_status(c)
	_refresh_orders()
	_show_overlays_for(c)


func _on_courier_status(c: Courier) -> void:
	if c.rides_horse() and c.horse_hunger() >= 0.75 and not _hungry_warned.has(c):
		_hungry_warned[c] = true
		if c.mode == Courier.Mode.MANUAL:
			hud.show_hint("%s's horse %s is very hungry. Make camp (H, or the courier's ... menu) or stop at a Stable." % [c.courier_name, c.horse_name()])
	elif c.horse_hunger() < 0.5:
		_hungry_warned.erase(c)
	if c == selected_courier:
		hud.show_camp_button(c.rides_horse())
		hud.set_status(c.status_text())
		var gear := c.gear_name()
		if c.rides_horse():
			gear += " (%s)" % BuildingMenu.hunger_text(c.horse_hunger())
		if c.injury > 0.01:
			gear += "  ·  %s" % DangerData.injury_text(c.injury)
		if GameState.has_escort(c.courier_name) or (c.is_wagon and GameState.has_shotgun):
			gear += "  ·  guarded"
		hud.set_bag(gear, c.used_space(), c.capacity(), c.unit())


## People looking for work today. Each has a name and a trait.
func hire_candidates() -> Array:
	if _candidates_day != GameState.day:
		_candidates_day = GameState.day
		_candidates.clear()
	while _candidates.size() < CANDIDATES:
		_candidates.append(_new_candidate())
	return _candidates


func _new_candidate() -> Dictionary:
	var taken: Array = couriers.map(func(c: Courier) -> String: return c.courier_name)
	taken.append_array(_candidates.map(func(d: Dictionary) -> String: return d.name))
	var names := HIRED_NAMES.filter(func(n: String) -> bool: return not taken.has(n))
	var who: String = names.pick_random() if not names.is_empty() else "Courier %d" % (_hired_total + 1)
	var traits := CompanyData.TRAITS.keys()
	var used_traits: Array = _candidates.map(func(d: Dictionary) -> String: return d.trait)
	var fresh := traits.filter(func(t: String) -> bool: return not used_traits.has(t))
	return {"name": who, "trait": (fresh if not fresh.is_empty() else traits).pick_random(),
		"color": HIRED_COLORS.pick_random()}


## Hired couriers working for an office ("" = home, or a branch town).
func office_count(office: String) -> int:
	return couriers.filter(func(c: Courier) -> bool: return not c.is_player and c.branch == office).size()


func office_limit(office: String) -> int:
	return GameState.max_hired() if office == "" else CompanyData.BRANCH_MAX_COURIERS


## Hires one of today's candidates for the home office or a branch.
func hire_courier(index := 0, office := "") -> bool:
	if office_count(office) >= office_limit(office):
		return false
	if office != "" and not GameState.has_branch(office):
		return false
	var list := hire_candidates()
	if index < 0 or index >= list.size():
		return false
	if not GameState.spend_money(GameState.HIRE_SIGNING_BONUS, "Hiring"):
		return false
	var who: Dictionary = list[index]
	_candidates.remove_at(index)
	var c := _spawn_hired(office)
	c.courier_name = who.name
	c.trait_key = who.trait
	c.coat_color = who.color
	GameState.stat_add("hired")
	hud.set_couriers(couriers, selected_courier)
	var where := "" if office == "" else " at the %s branch" % office
	hud.show_hint("%s (%s) joins the company%s and starts looking for work." % [c.courier_name, CompanyData.trait_name(c.trait_key), where])
	get_tree().call_group("menus", "refresh")
	return true


func _spawn_hired(office := "") -> Courier:
	var c := Courier.new()
	c.town_map = town_map
	c.order_board = order_board
	c.is_player = false
	c.courier_name = HIRED_NAMES[_hired_total % HIRED_NAMES.size()]
	c.coat_color = HIRED_COLORS[_hired_total % HIRED_COLORS.size()]
	c.mode = Courier.Mode.AUTO
	c.branch = office
	c.z_index = 1
	c.position = town_map.post_office().door_world()
	if office != "":
		# Branch couriers work their own town: a pickup area of its buildings.
		var t := town_map.town_by_name(office)
		var post := town_map.find_building(t.post)
		c.position = post.door_world()
		c.mode = Courier.Mode.AREA
		for b in town_map.buildings_in(office):
			c.area.append(b)
	_hired_total += 1
	add_child(c)
	GameState.hired_count += 1
	_add_courier(c)
	return c


func _on_wagon_changed() -> void:
	var driver := wagon_driver()
	if driver == null:
		hud.show_hint("Your %s is ready. Pick who drives it: the Blacksmith, or a courier's ... menu." % GameState.wagon_name().to_lower())
	else:
		hud.show_hint("The wagon is now a %s." % GameState.wagon_name().to_lower())
		driver.queue_redraw()
		_on_courier_status(driver)
	_refresh_orders()


# --- Horses and the wagon --------------------------------------------------------

## Who is driving the wagon, or null.
func wagon_driver() -> Courier:
	for c in couriers:
		if c.is_wagon:
			return c
	return null


## Who is riding this horse, or null.
func horse_rider(index: int) -> Courier:
	for c in couriers:
		if c.horse == index and not c.is_wagon:
			return c
	return null


## Why `c` can't switch to this gear, or "". gear is "wagon", "horse" or "" (on foot).
func mount_problem(c: Courier, gear: String, horse_index := -1) -> String:
	if gear == "wagon":
		if not GameState.has_wagon:
			return "The company has no wagon yet."
		var driver := wagon_driver()
		if driver and driver != c and driver.can_switch_to("") != "":
			return "%s is using the wagon." % driver.courier_name
	elif gear == "horse":
		if horse_index < 0:
			return "No free horse in the stable."
		var rider := horse_rider(horse_index)
		if rider and rider != c and rider.can_switch_to("") != "":
			return "%s is out on that horse." % rider.courier_name
	return c.can_switch_to(gear)


## Puts a courier on the wagon, a horse, or back on foot. Whoever had that
## wagon or horse before goes back on foot.
func set_mount(c: Courier, gear: String, horse_index := -1) -> bool:
	if mount_problem(c, gear, horse_index) != "":
		return false
	var before: Courier = null
	if gear == "wagon":
		before = wagon_driver()
	elif gear == "horse":
		before = horse_rider(horse_index)
	if before and before != c:
		before.set_mount("")
	c.set_mount(gear, horse_index)
	hud.set_couriers(couriers, selected_courier)
	_on_courier_status(c)
	_refresh_orders()
	get_tree().call_group("menus", "refresh")
	return true


func fire_courier(c: Courier) -> void:
	if c.is_player or not c.assigned.is_empty():
		return
	if c.cash > 0:
		_bank_purse(c)
	couriers.erase(c)
	GameState.hired_count -= 1
	if selected_courier == c:
		_select_courier(player_courier)
	c.queue_free()
	hud.set_couriers(couriers, selected_courier)
	order_board.prune()
	hud.show_hint("%s has moved on." % c.courier_name)


## What all the hired couriers cost a minute, together.
func wages_per_minute() -> int:
	var total := GameState.guard_wages()
	for c in couriers:
		total += c.wage()
	return roundi(total * GameState.hq_perk("wages", 1.0))


func _pay_wages(delta: float) -> void:
	if GameState.wage_earners() == 0:
		return
	# delta is game time, so wages stop while paused and speed up at 2x and 4x.
	_wage_owed += wages_per_minute() * delta / 60.0
	if _wage_owed >= 1.0:
		var whole := floori(_wage_owed)
		_wage_owed -= whole
		GameState.pay_bill(whole, "Wages")  # Wages are paid even if it puts you in debt.


func open_courier_menu(c: Courier) -> void:
	var menu := CourierMenu.new(c)
	menu.edit_requested.connect(_start_edit)
	menu.fire_requested.connect(fire_courier)
	hud.add_child(menu)


# --- Orders -------------------------------------------------------------------

func _on_order_selected(order: Order) -> void:
	_select_order(null if order == selected_order else order)
	if selected_order:
		hud.toggle_orders(false)  # Get the list out of the way of the map.


func _select_order(order: Order) -> void:
	selected_order = order
	if order:
		var pickup := town_map.find_building(order.pickup)
		town_map.set_highlighted(town_map.find_building(order.destination), pickup if not pickup.is_post_office else null)
	else:
		town_map.set_highlighted(null)
	hud.set_selected_order(order)
	_refresh_orders()


func _refresh_orders() -> void:
	hud.set_orders(order_board.orders, selected_order, selected_courier)


func _on_orders_changed(orders: Array[Order]) -> void:
	if selected_order and not orders.has(selected_order):
		_select_order(null)
	_refresh_orders()


func _on_map_clicked(world_pos: Vector2) -> void:
	if _road_mode:
		var tile := TownMap.world_to_tile(world_pos)
		if _road_points.is_empty() or _road_points[-1] != tile:
			_road_points.append(tile)
		_update_road_plan()
		return
	var building := town_map.building_at(world_pos)
	if building == null:
		var hq := Rect2(Vector2(RiverData.HQ_RECT.position * TownMap.TILE), Vector2(RiverData.HQ_RECT.size * TownMap.TILE))
		if GameState.has_territory and hq.has_point(world_pos) and _edit_courier == null and selected_order == null:
			open_company_menu("HQ")
			return
		if _edit_courier == null and selected_order == null and selected_courier:
			_move_courier(selected_courier, world_pos)
		return
	if _edit_courier:
		_edit_click(building)
		return
	if selected_order == null:
		_go_inside(building)
		return
	var order := selected_order
	var c := selected_courier
	if building.station and building.name != order.destination and building.name != order.pickup:
		# Milestone 8: click a depot to send the order by train (or, Milestone 9, a landing for the steamboat).
		var line := line_for(building)
		var why := line.rail_problem(order, building)
		if why != "":
			hud.show_hint("That can't go by %s: %s." % [line.vehicle(), why])
		elif give_order_by_rail(c, order, line) and Input.is_key_pressed(KEY_SHIFT):
			hud.toggle_orders(true)
		return
	if building.name != order.destination:
		hud.show_hint("That %s goes to the %s." % [order.cargo_name().to_lower(), order.destination])
		return
	if give_order(c, order) and Input.is_key_pressed(KEY_SHIFT):
		hud.toggle_orders(true)  # Shift: keep queuing.


## Click on open ground: the selected courier goes there, then carries on.
func _move_courier(c: Courier, pos: Vector2) -> void:
	if not town_map.can_walk(pos, c.is_wagon):
		hud.show_hint("%s can't get there." % c.courier_name)
		return
	var tile_center := TownMap.tile_to_world(TownMap.world_to_tile(pos))
	c.move_to(tile_center)
	hud.show_hint("%s is heading over there.%s" % [c.courier_name, " Then back to work." if c.is_busy() and c.stops.size() > 1 else ""])


## Shift+click in the orders list: straight to the selected courier.
func _queue_order(order: Order) -> void:
	if give_order(selected_courier, order):
		hud.toggle_orders(true)


## Gives an order to a courier, or explains why not. Returns true if given.
func give_order(c: Courier, order: Order, quiet := false) -> bool:
	var why := c.why_cant_carry(order)
	if why != "" and quiet:
		return false
	if why != "":
		var hint := "%s can't take that: %s." % [c.courier_name, why]
		if why.contains("bag"):
			hint += " Bigger bags are sold at the General Store."
		elif order.size == Order.Size.XLARGE:
			hint += " Hand carts and wagons are at the Blacksmith, horses at the Stable."
		elif order.is_freight() or order.is_passenger():
			hint += " Wagons are sold at the Blacksmith. Give a courier the wagon in their ... menu."
		hud.show_hint(hint)
		return false
	if not c.can_take(order):
		if quiet:
			return false
		hud.show_hint("Not enough room (%d/%d %s used). Deliver something first." % [c.used_space(), c.capacity(), c.unit()])
		return false
	c.assign(order, town_map.find_building(order.pickup), town_map.find_building(order.destination))
	order_board.remove_order(order)
	if selected_order == order:
		_select_order(null)
	if not quiet:
		hud.show_hint("%s will pick up at the %s and drop off at the %s." % [c.courier_name, order.pickup, order.destination])
	return true


## The railroad or the steamboat line that stops at this depot or landing.
func line_for(b: TownBuilding) -> Railroad:
	return steamboats if b != null and b.landing else railroad


func line_named(key: String) -> Railroad:
	return steamboats if key == "river" else railroad


## Gives an order to a courier to take to the depot, for the next train (or boat).
func give_order_by_rail(c: Courier, order: Order, line: Railroad = null) -> bool:
	if line == null:
		line = railroad
	var why := c.why_cant_carry(order)
	if why != "":
		hud.show_hint("%s can't take that: %s." % [c.courier_name, why])
		return false
	if not c.can_take(order):
		hud.show_hint("Not enough room (%d/%d %s used). Deliver something first." % [c.used_space(), c.capacity(), c.unit()])
		return false
	order_board.remove_order(order)
	line.route_by_rail(c, order)
	if selected_order == order:
		_select_order(null)
	hud.show_hint("%s will take it to the %s for the %s to the %s (fee about $%d)." % [
		c.courier_name, order.rail_from, line.vehicle(), order.rail_to, line.fee(order)])
	return true


func find_courier(courier_name: String) -> Courier:
	for c in couriers:
		if c.courier_name == courier_name:
			return c
	return null


func open_couriers_menu() -> void:
	var menu := CouriersMenu.new(contract_board)
	menu.settings_requested.connect(open_courier_menu)
	hud.add_child(menu)


# --- Going inside buildings ---------------------------------------------------

## Interiors only open once your own courier has walked to the building.
func _go_inside(building: TownBuilding) -> void:
	if building.outskirts:
		hud.show_hint("%s. %s" % [building.name, building.blurb])
		return
	if not BuildingMenu.has_menu(building):
		hud.show_hint(building.name)
		return
	if not GameState.is_open(building.name):
		hud.show_hint("The %s is closed for the night. It opens at %d AM." % [building.name, int(GameState.DAWN)])
		return
	if player_courier.is_at(building):
		open_building_menu(building)
		return
	player_courier.visit(building)
	hud.show_hint("You head over to the %s. Its menu opens when you arrive." % building.name)


func _on_visited(building: TownBuilding) -> void:
	if GameState.is_open(building.name):
		open_building_menu(building)


func open_building_menu(building: TownBuilding) -> void:
	var menu := BuildingMenu.new(building, player_courier)
	menu.hire_requested.connect(hire_courier)
	if progress:
		progress.note("building")
	hud.add_child(menu)


# --- Route and pickup area editing ----------------------------------------------

func _start_edit(c: Courier, kind: String) -> void:
	_select_order(null)
	_edit_courier = c
	_edit_kind = kind
	_select_courier(c)
	_update_edit_bar()


func _edit_click(building: TownBuilding) -> void:
	var c := _edit_courier
	if _edit_kind == "route":
		if c.route.is_empty() or c.route[-1] != building:
			c.route.append(building)
	else:
		if c.area.has(building):
			c.area.erase(building)
		else:
			c.area.append(building)
	_show_overlays_for(c)
	_update_edit_bar()


func _clear_edit() -> void:
	if _road_mode:
		_road_points.clear()
		_update_road_plan()
		return
	if _edit_kind == "route":
		_edit_courier.route.clear()
	else:
		_edit_courier.area.clear()
	_show_overlays_for(_edit_courier)
	_update_edit_bar()


func _finish_edit() -> void:
	if _road_mode:
		_build_road()
		return
	var c := _edit_courier
	_edit_courier = null
	hud.hide_edit_bar()
	_show_overlays_for(c)
	open_courier_menu(c)


func _update_edit_bar() -> void:
	if _edit_kind == "route" and _edit_courier.mode == Courier.Mode.SCHEDULE:
		hud.show_edit_bar("%s's timetable: click the stops in order, first stop is where runs start (%d stops)." % [_edit_courier.courier_name, _edit_courier.route.size()])
	elif _edit_kind == "route":
		hud.show_edit_bar("%s's route: click buildings in order (%d stops)." % [_edit_courier.courier_name, _edit_courier.route.size()])
	else:
		hud.show_edit_bar("%s's pickup area: click buildings to add or remove (%d chosen)." % [_edit_courier.courier_name, _edit_courier.area.size()])


func _show_overlays_for(c: Courier) -> void:
	var empty: Array[TownBuilding] = []
	var editing := _edit_courier == c
	var show_route := c.mode in [Courier.Mode.ROUTE, Courier.Mode.SCHEDULE] or (editing and _edit_kind == "route")
	var show_area := c.mode == Courier.Mode.AREA or (editing and _edit_kind == "area")
	town_map.set_overlays(c.route if show_route else empty, c.area if show_area else empty)


# --- Payouts and letters --------------------------------------------------------

func _on_delivered(order: Order, courier: Courier = null) -> void:
	if order.rail_stage == 1:
		# Milestone 8: handed over at the depot, not delivered yet.
		hud.show_hint(line_named(order.rail_line()).consign(order))
		return
	if order.is_payment():
		var fee := DangerData.COD_FEE_BASE + roundi(order.cod_amount * DangerData.COD_FEE_SHARE)
		var where := _take_pay(fee, "Cash on delivery", courier)
		hud.show_hint("Handed $%d back to the %s. Collection fee: +$%d%s." % [order.cod_amount, order.destination, fee, where])
		return
	var pay := order.pay
	var note := ""
	match order.special:
		"fragile":
			if order.damage >= 0.01:
				var kept := roundi(pay * (1.0 - order.damage * DangerData.FRAGILE_MAX_LOSS))
				note += " Fragile: %d%% damaged on the way, -$%d." % [roundi(order.damage * 100.0), pay - kept]
				pay = kept
			else:
				note += " Fragile, and not a scratch on it."
		"rush":
			if order.time_left() >= 0.0:
				pay += order.rush_bonus()
				note += " Rush: on time, +$%d." % order.rush_bonus()
			else:
				note += " Rush parcel arrived late: no bonus."
		"cod":
			if courier:
				var payment := Order.new(order_board.new_id(), order.destination, order.pickup, 0, Order.Size.PAYMENT)
				payment.cod_amount = order.cod_amount
				payment.out_of_town = order.out_of_town
				payment.section = order.section
				courier.carry_back(payment, town_map.find_building(order.pickup))
				note += " Collected $%d at the door: %s carrying it back to the %s for a fee." % [
					order.cod_amount, "you're" if courier.is_player else courier.courier_name + " is", order.pickup]
	if order.is_passenger() and GameState.fare_multiplier() > 1.0:
		var fancy := roundi(pay * GameState.fare_multiplier())
		note = " The fancy coach earned $%d extra." % (fancy - pay)
		pay = fancy
	var dest := town_map.find_building(order.destination)
	var from := town_map.find_building(order.first_pickup())
	var town := town_map.town_of(dest) if dest else ""
	if town != "":
		GameState.town_deliveries[town] = int(GameState.town_deliveries.get(town, 0)) + 1
	var late := order.is_telegram() and order.time_left() < 0.0
	if late:
		GameState.stat_add("late")
		pay = LATE_TELEGRAM_PAY
		note = " The telegram was late, so it hardly paid."
	elif courier and courier.is_player and GameState.has_skill("sharp_eye"):
		var extra := roundi(pay * 0.1)
		if extra > 0:
			pay += extra
			note += " Sharp eye: +$%d." % extra
	var lost := 0
	if courier and not courier.is_player:
		note += _take_pay(pay, _income_category(order), courier)
	else:
		lost = GameState.add_money(pay, _income_category(order))
	if lost > 0:
		note += " Your strongbox is full ($%d cash): $%d was turned away. A bank account would take it." % [GameState.MAX_CASH, lost]
	GameState.record_delivery(order)
	_delivery_reputation(order, from, dest, late, courier)
	if courier and courier.is_player:
		GameState.add_xp(_xp_for(order, from, dest))
	note += _collect_materials(order, from, dest)
	hud.show_hint("Delivered to the %s. +$%d.%s" % [order.destination, pay, note])
	Sound.play("coin", 0.0 if courier == null or courier.is_player else -9.0)
	contract_board.on_delivered(order)


## Hired couriers keep the pay in their own purse until the end of the day.
## Your own courier's pay goes straight to the strongbox. Returns a note.
func _take_pay(amount: int, category: String, courier: Courier) -> String:
	if courier == null or courier.is_player:
		GameState.add_money(amount, category)
		return ""
	courier.cash += amount
	GameState.record_income(category, amount)
	return " (in %s's purse)" % courier.courier_name


## End of the day: every hired courier's takings go into the strongbox.
func _collect_purses() -> String:
	var total := 0
	var lost := 0
	for c in couriers:
		if c.cash > 0:
			total += c.cash
			lost += _bank_purse(c)
	if total == 0:
		return ""
	var text := " Your couriers brought $%d of today's takings to the strongbox." % total
	if lost > 0:
		text += " It was full, so $%d was turned away. A bank account would take it." % lost
	return text


func _bank_purse(c: Courier) -> int:
	var amount := c.cash
	c.cash = 0
	c.status_changed.emit(c)
	return GameState.add_money(amount, "Deliveries", false)


func _income_category(order: Order) -> String:
	if order.contract_id != 0:
		return "Contracts"
	if order.is_telegram():
		return "Telegrams"
	if order.is_passenger():
		return "Passengers"
	if order.is_freight():
		return "Freight"
	if order.is_valuable():
		return "Strongboxes"
	return "Parcels" if order.is_parcel() else "Mail"


## The town a building counts toward for reputation: places out of town
## count toward your home town.
func rep_town(b: TownBuilding) -> String:
	if b == null:
		return ""
	var t := town_map.town_of(b)
	return TownMap.HOME_NAME if t == "" else t


func _delivery_reputation(order: Order, from: TownBuilding, dest: TownBuilding, late: bool, courier: Courier) -> void:
	var mult := CompanyData.TRAIT_REP_CHATTY if courier and courier.trait_key == "chatty" else 1.0
	var to_town := rep_town(dest)
	var from_town := rep_town(from)
	if late:
		GameState.change_rep(from_town, CompanyData.REP_TELEGRAM_LATE)
		return
	var gain := CompanyData.REP_DELIVERY if order.out_of_town else CompanyData.REP_LOCAL_DELIVERY
	if order.is_telegram():
		gain = CompanyData.REP_TELEGRAM_ON_TIME
	elif order.contract_id != 0:
		gain = CompanyData.REP_CONTRACT_SHIPMENT
	GameState.change_rep(to_town, gain * mult)
	if from_town != to_town:
		GameState.change_rep(from_town, CompanyData.REP_PICKUP * mult)


## Experience for your own courier: more for longer trips.
func _xp_for(order: Order, from: TownBuilding, dest: TownBuilding) -> int:
	if (from and from.territory) or (dest and dest.territory):
		return 3
	return 2 if order.out_of_town else 1


## Some places hand over leather, canvas or silver fittings with a delivery.
func _collect_materials(order: Order, from: TownBuilding, dest: TownBuilding) -> String:
	var got: Array[String] = []
	for b in [from, dest]:
		if b and CompanyData.MATERIAL_SOURCES.has(b.name):
			var m: String = CompanyData.MATERIAL_SOURCES[b.name]
			var count := 2 if order.is_freight() else 1
			GameState.add_material(m, count)
			got.append("+%d %s" % [count, CompanyData.MATERIALS[m].name.to_lower()])
	return "" if got.is_empty() else " (" + ", ".join(got) + ")"


func _on_order_gave_up(order: Order) -> void:
	var from := town_map.find_building(order.pickup)
	var town := rep_town(from)
	if order.is_telegram():
		GameState.change_rep(town, CompanyData.REP_TELEGRAM_MISSED)
	else:
		GameState.change_rep(town, CompanyData.REP_ORDER_GAVE_UP)
		hud.show_hint("Nobody picked up the %s for the %s, so the customer sent it another way. %s thinks a little less of you." % [
			order.cargo_name().to_lower(), order.destination, town])


func open_company_menu(tab := "") -> void:
	for m in get_tree().get_nodes_in_group("menus"):
		if m is CompanyMenu:
			m.close()
	var menu := CompanyMenu.new(tab)
	hud.add_child(menu)


## Sends a courier off to make camp, or says why not.
func camp(c: Courier) -> void:
	if c == null:
		return
	if not c.rides_horse():
		hud.show_hint("Only couriers on horseback make camp: camping rests and feeds the horse. Buy a horse at the Stable.")
		return
	var why := c.make_camp()
	hud.show_hint(why if why != "" else "%s heads off the trail to make camp." % c.courier_name)


## Your courier sleeps at a hotel: the night skips by until 6 AM.
func sleep_at_hotel(hotel: TownBuilding, price: int) -> void:
	if not GameState.can_sleep_now() or not GameState.spend_money(price, "Lodging"):
		return
	if player_courier.rides_horse():
		GameState.horses[player_courier.horse].hunger = 0.0
		GameState.gear_changed.emit()
	player_courier.injury = maxf(0.0, player_courier.injury - 0.5)  # A good night's rest.
	GameState.sleep_until_morning()
	hud.show_hint("You slept at the %s. Good morning! It's %s." % [hotel.name, GameState.clock_text()])


## Restored way stations feed horses that ride past.
func _feed_at_way_stations() -> void:
	var stations := GameState.way_station_rects()
	if stations.is_empty():
		return
	for c in couriers:
		if not c.rides_horse() or c.horse_hunger() < 0.15:
			continue
		var tile := TownMap.world_to_tile(c.position)
		for r in stations:
			if Vector2(tile).distance_to(Vector2(r.get_center())) <= CompanyData.WAY_STATION_FEED_RADIUS:
				var last := float(_way_fed.get(c.horse, -999.0))
				if GameState.play_time - last >= CompanyData.WAY_STATION_FEED_COOLDOWN:
					_way_fed[c.horse] = GameState.play_time
					GameState.horses[c.horse].hunger = 0.0
					GameState.gear_changed.emit()
					hud.show_hint("%s's horse %s was fed at your way station." % [c.courier_name, c.horse_name()])
				break


## True if this spot is close enough to a way station that bandits stay away.
func near_way_station(pos: Vector2) -> bool:
	var tile := Vector2(TownMap.world_to_tile(pos))
	for r in GameState.way_station_rects():
		if tile.distance_to(Vector2(r.get_center())) <= CompanyData.WAY_STATION_SAFE_RADIUS:
			return true
	return false


func open_newspaper() -> void:
	for m in get_tree().get_nodes_in_group("menus"):
		if m is NewspaperMenu:
			m.close()
			return
	hud.add_child(NewspaperMenu.new())


func _on_railroad_unlocked() -> void:
	town_map.queue_redraw()
	hud.show_letter(
		"A letter from the %s" % RailData.RAILROAD_NAME,
		"Dear Sir or Madam,\n\nThe rails have reached the territory. The %s now runs from %s past Copper Springs, "
		% [RailData.LINE_NAME, TownMap.HOME_NAME]
		+ "straight across the alkali flats to Fort Halloway, then south and west through Red Mesa to Juniper Flats. "
		+ "Trains leave each end of the line every two hours from 6 AM to 8 PM.\n\n"
		+ "Your company may send mail, parcels, freight and strongboxes by train. Select an order, then click the depot "
		+ "in its town instead of where it's going: your courier drops it at the depot, it rides the next train, and it "
		+ "waits at the far depot for one of your couriers to take it the last stretch. The fee is a quarter of what the "
		+ "order pays. Couriers working on their own will use the train for long trips (you can turn that off at any depot).\n\n"
		+ "Fair warning: the railroad brings competition. Rival mail companies are opening offices along the line. "
		+ "Orders left waiting too long in their towns may go to them. Beat them, and their offices may come up for sale "
		+ "(Company menu, Rivals).\n\n"
		+ "Respectfully,\nThe Superintendent, %s" % RailData.RAILROAD_NAME)


## Milestone 9: couriers pay the ferryman as they roll onto a ferry.
var _on_ferry := {}


func _check_ferries() -> void:
	if not GameState.has_coast:
		return
	for c in couriers:
		var t := town_map.terrain_at(TownMap.world_to_tile(c.position))
		var aboard := t == TownMap.Terrain.FERRY
		if aboard and not _on_ferry.get(c, false):
			var fare := RiverData.FERRY_FEE_WAGON if c.is_wagon else RiverData.FERRY_FEE
			GameState.pay_bill(fare, "Ferries")
			if c == selected_courier:
				hud.show_hint("%s pays the ferryman $%d to cross the %s." % [c.courier_name, fare, RiverData.RIVER_NAME])
		_on_ferry[c] = aboard


func _on_coast_unlocked() -> void:
	camera.refresh_bounds()
	town_map.queue_redraw()
	hud.show_letter(
		"A letter from the %s" % RiverData.PACKET_COMPANY,
		"Dear Sir or Madam,\n\nYour company's name is known from Juniper Flats to the Fort. We write to say that our "
		+ "steamboats now run the %s, from Mesa Landing below Red Mesa, past the new river town of Cottonwood, " % RiverData.RIVER_NAME
		+ "all the way down to the sea at Port Ransome.\n\n"
		+ "Send your mail, parcels, freight and strongboxes by boat just as you would by train: select an order and click "
		+ "the landing in its town. Our fees are lower than the railroad's, but boats are slower, and the river keeps its "
		+ "own timetable: plenty of boats at high water in spring, only a couple at low water in late summer, and few in winter.\n\n"
		+ "To reach Cottonwood by road, take the ferry south from the Red Mesa road. The coast road from Fort Halloway "
		+ "wades the Long Ford, which is impassable at spring high water. A bridge would fix both, for a price.\n\n"
		+ "Ships from back East put in at Port Ransome twice a day with imported goods for every store in the territory. "
		+ "And your home Telegraph Office can now string telegraph lines to other towns. Towns on the wire send more work, "
		+ "and the Territorial Post only gives its government mail contracts to companies wired into the towns on the route.\n\n"
		+ "Respectfully,\nThe Agent, %s" % RiverData.PACKET_COMPANY)
	for i in 2:
		order_board.spawn_river()
	order_board.spawn_territory()


func open_contracts() -> void:
	hud.add_child(ContractsMenu.new(contract_board))


func open_game_menu() -> void:
	var menu := GameMenu.new()
	menu.save_requested.connect(func() -> void:
		var ok := save_game()
		hud.show_hint("Game saved (slot %d)." % GameState.slot if ok else "Couldn't save the game.")
		if ok:
			progress.note("save"))
	menu.save_to_slot.connect(save_to_slot)
	hud.add_child(menu)


func _on_springs_unlocked() -> void:
	camera.refresh_bounds()
	hud.show_letter(
		"A letter from Copper Springs",
		"Dear Courier,\n\nWe hear your company runs the best mail service this side of the creek. "
		+ "Copper Springs is a growing town out east, past Pruitt Farm, and our post office "
		+ "can't keep up.\n\nWe'd be glad of your service: mail and goods within our town, and "
		+ "between our two towns. The stage road runs east from the end of your Main Street. "
		+ "It's a long way on foot. A wagon would do it nicely.\n\n"
		+ "Respectfully,\nThe Postmaster, Copper Springs")
	for i in 3:
		order_board.spawn_springs()


func _on_territory_unlocked() -> void:
	camera.refresh_bounds()
	hud.show_view_button()
	hud.show_roads_button()
	hud.set_view(camera.is_outskirts_view())
	hud.show_letter(
		"A letter from the Territorial Postmaster",
		"Dear Courier,\n\nYour company now carries the mail of two towns, and carries it well. "
		+ "By order of the Territorial Post, you are granted a mail charter for the whole territory.\n\n"
		+ "Enclosed is a map with the towns marked: Juniper Flats out west past Carver Farm, "
		+ "Red Mesa beyond the mountains to the south, and Fort Halloway far to the east. "
		+ "The land between them has never been surveyed. Your couriers will learn it as they ride.\n\n"
		+ "A word of advice. Granite Pass is the quick way south, but no wagon goes down it without good "
		+ "brakes. The alkali flats east of Copper Springs swallow wagon wheels unless four horses pull. "
		+ "The Blacksmith and the Stable can help.\n\n"
		+ "You may also build roads where the land allows (Roads button, R), and run couriers to a "
		+ "timetable between towns (Timetable mode in a courier's menu).\n\n"
		+ "Respectfully,\nThe Territorial Postmaster")
	for i in 3:
		order_board.spawn_territory()


# --- Building roads ----------------------------------------------------------------

func toggle_road_mode() -> void:
	if not GameState.has_territory:
		return
	_road_mode = not _road_mode
	_road_points.clear()
	if _road_mode:
		if _edit_courier:
			_finish_edit()
		_select_order(null)
		hud.toggle_orders(false)
	else:
		hud.hide_edit_bar()
	_update_road_plan()


func _road_plan() -> Dictionary:
	var pts := _road_points.duplicate()
	if _road_hover.x >= 0 and (pts.is_empty() or pts[-1] != _road_hover):
		pts.append(_road_hover)
	return town_map.plan_road(pts)


func _update_road_plan() -> void:
	town_map.set_road_plan(_road_points if _road_mode else ([] as Array[Vector2i]), _road_hover)
	if not _road_mode:
		return
	if _road_points.is_empty():
		hud.show_edit_bar("Building a road: click where it starts, then each bend, then Build. Backspace undoes a point, Esc stops.", "Build", "Clear")
		return
	var plan := _road_plan()
	var text := "Road: %d new tiles, $%d." % [plan.new_tiles, plan.cost]
	if plan.problem != "":
		text = "Can't build across %s (shown in red)." % plan.problem
	else:
		text += "  " + _time_saved_text(plan)
		if not GameState.can_afford(plan.cost):
			text += "  You can't afford it yet."
	hud.show_edit_bar(text, "Build" if plan.problem != "" else "Build $%d" % plan.cost, "Clear")


## "On foot 40 s -> 25 s. By wagon 90 s -> 20 s (opens it to wagons)."
func _time_saved_text(plan: Dictionary) -> String:
	var parts: Array[String] = []
	parts.append("Along it on foot: %s -> %s" % [_secs(plan.foot_before), _secs(plan.foot_after)])
	if plan.wagon_before == INF and plan.wagon_after < INF:
		parts.append("by wagon: opens it to wagons (%s)" % _secs(plan.wagon_after))
	elif plan.wagon_after < INF:
		parts.append("by wagon: %s -> %s" % [_secs(plan.wagon_before), _secs(plan.wagon_after)])
	return ", ".join(parts) + "."


func _secs(s: float) -> String:
	return "?" if s == INF else "%d s" % roundi(s)


func _build_road() -> void:
	var plan := town_map.plan_road(_road_points)
	if _road_points.size() < 2:
		hud.show_hint("Click at least two points for the road.")
		return
	if plan.problem != "":
		hud.show_hint("Can't build across %s." % plan.problem)
		return
	if plan.new_tiles == 0:
		hud.show_hint("There's a road there already.")
		return
	if not GameState.spend_money(plan.cost, "Roads"):
		hud.show_hint("That road costs $%d. You don't have enough." % plan.cost)
		return
	town_map.build_road(plan)
	GameState.add_news("%s builds %d tiles of new road across the territory." % [GameState.company_name, plan.new_tiles], 3)
	for c in couriers:
		if c.is_busy():
			c.set_mount(c.mount(), c.horse)  # Re-plan their paths over the new road.
	hud.show_hint("Road built: %d tiles for $%d. %s" % [plan.new_tiles, plan.cost, _time_saved_text(plan)])
	_road_points.clear()
	_update_road_plan()


func _on_parcels_unlocked() -> void:
	hud.show_letter(
		"A letter from the General Store",
		"Dear Courier,\n\nFolks around town keep ordering goods they can't carry home themselves. "
		+ "You've proven reliable with the mail, so I'd like you to deliver parcels for my customers.\n\n"
		+ "Parcels are collected at my store. They're heavier than letters and will slow you down, "
		+ "so stick to the roads where you can.\n\nI've put a canvas mail bag (6 LS) in with this letter, "
		+ "on the house. It's yours already.\n\nYours truly,\nThe General Store")
	order_board.spawn_parcel()


func _on_outskirts_unlocked() -> void:
	hud.show_view_button()
	hud.show_letter(
		"A letter from Hollis Ranch",
		"Dear Courier,\n\nWord of your parcel service has reached us out here. The ranch, the farms "
		+ "and even the mine up in the hills could use someone to fetch our mail and goods to and "
		+ "from town.\n\nIt's a long walk on foot, mind you, and the trail fords the creek on the "
		+ "west side. We pay well for the trouble.\n\nRespectfully,\nJ. Hollis, Hollis Ranch\n\n"
		+ "(Press M or the Outskirts button to see the land around town.)\n\n"
		+ "P.S. Folks out here like regular deals. See the Contracts button (C). "
		+ "And the Blacksmith builds wagons now.")
	hud.show_contracts_button()
	order_board.spawn_outskirts()
	order_board.spawn_outskirts()


# --- Saving and loading -----------------------------------------------------------

## Saves to this game's slot, or its autosave file.
func save_game(auto := false) -> bool:
	var data := {
		"version": GameState.SAVE_VERSION,
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"state": GameState.to_dict(),
		"couriers": couriers.map(func(c: Courier) -> Dictionary: return c.to_dict()),
		"orders": order_board.to_dict(),
		"contracts": contract_board.to_dict(),
		"wage_owed": _wage_owed,
		"hired_total": _hired_total,
		"camera": {"x": camera.position.x, "y": camera.position.y, "zoom": camera.zoom.x},
	}
	return GameState.write_save(data, auto)


## Saves a copy into another slot; the game saves there from then on.
func save_to_slot(n: int) -> void:
	GameState.slot = n
	hud.show_hint("Saved to slot %d. This game saves there from now on." % n if save_game() else "Couldn't save the game.")


## Puts the map back the way it was saved. GameState was restored before the reload.
func _apply_save(data: Dictionary) -> void:
	GameState.hired_count = 0
	_hired_total = 0
	for cd: Dictionary in data.get("couriers", []):
		var c: Courier
		if cd.get("is_player", false):
			c = player_courier
		elif cd.get("name", "") == "Wagon":
			continue  # The wagon used to be its own unit with a teamster.
		else:
			c = _spawn_hired(str(cd.get("branch", "")))
			c.area.clear()
			c.courier_name = cd.get("name", c.courier_name)
			c.coat_color = Color.html(cd.get("color", c.coat_color.to_html()))
		c.apply_dict(cd)
		if not c.is_player and c.trait_key == "":
			c.trait_key = CompanyData.TRAITS.keys().pick_random()  # Hired before couriers had traits.
		if c.is_player and data.state.get("riding", false) and GameState.has_horse():
			c.horse = 0  # Saves from before horses could be given to anyone.
	_hired_total = maxi(_hired_total, int(data.get("hired_total", 0)))
	_wage_owed = float(data.get("wage_owed", 0.0))
	order_board.apply_dict(data.get("orders", {}))
	for c in couriers:
		for o in c.assigned:
			order_board.reserve_id(o.id)
	contract_board.apply_dict(data.get("contracts", {}))
	var cam: Dictionary = data.get("camera", {})
	if not cam.is_empty():
		camera.zoom = Vector2(cam.zoom, cam.zoom)
		camera.position = Vector2(cam.x, cam.y)
		camera.refresh_bounds()
	hud.set_couriers(couriers, selected_courier)
