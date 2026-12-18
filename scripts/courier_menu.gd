class_name CourierMenu
extends ModalPanel
## Settings for one courier: how it works (mode), its route or pickup area,
## and letting a hired courier go.

signal edit_requested(courier: Courier, kind: String)  ## kind is "route" or "area".
signal fire_requested(courier: Courier)

const MODE_HELP := [
	"You pick every order for this courier.",
	"Takes the nearest orders it can carry, on its own.",
	"Walks a loop of buildings you draw, carrying orders that start and end on it.",
	"Works on its own, but only picks up at the buildings you choose.",
	"Runs a line of stops on a timetable, usually between towns. Post offices hand it mail sacks for towns further along, hotels send passengers to a stagecoach, and it boards any orders going its way.",
]

var courier: Courier


func _init(p_courier: Courier) -> void:
	courier = p_courier


func _ready() -> void:
	super._ready()
	var subtitle := "Your own courier. Skill points: %d (spend them in the Company menu, Skills)." % GameState.skill_points()
	if not courier.is_player:
		subtitle = "Hired courier%s. Paid $%d a minute." % [" at the %s branch" % courier.branch if courier.branch != "" else "", courier.wage()]
		if courier.trait_key != "":
			subtitle += "\nTrait: %s. %s" % [CompanyData.trait_name(courier.trait_key), CompanyData.TRAITS[courier.trait_key].blurb]
	build_frame(courier.courier_name, subtitle)
	courier.status_changed.connect(_on_courier_changed)
	refresh()


func _on_courier_changed(_c: Courier) -> void:
	refresh()


func refresh() -> void:
	super.refresh()
	var note := "%s\nCarrying: %s (%d/%d %s)" % [courier.status_text(), courier.gear_name(), courier.used_space(), courier.capacity(), courier.unit()]
	if not courier.is_player:
		note += "\nPurse: $%d from today's deliveries. It goes to your strongbox at 8 PM." % courier.cash
	add_note(note)

	add_heading("How this courier works")
	var locked := courier.is_player and not GameState.player_modes_unlocked
	var row := HBoxContainer.new()
	var group := ButtonGroup.new()
	for m in Courier.Mode.values():
		var b := Button.new()
		b.text = Courier.MODE_NAMES[m]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = courier.mode == m
		b.disabled = (locked and m != Courier.Mode.MANUAL) or (m == Courier.Mode.SCHEDULE and not GameState.has_territory)
		if m == Courier.Mode.SCHEDULE and not GameState.has_territory:
			b.tooltip_text = "Opens with the territory."
		b.pressed.connect(func() -> void: courier.set_mode(m))
		row.add_child(b)
	_content.add_child(row)
	add_note(MODE_HELP[courier.mode]).modulate = Color(1, 1, 1, 0.7)

	if locked:
		add_action("Let your own courier work on its own: automatic mode, drawn routes and pickup areas. It's the first skill in the skill tree: pay $%d, or spend a skill point there." % GameState.PLAYER_MODES_PRICE,
			"Unlock $%d" % GameState.PLAYER_MODES_PRICE, GameState.can_afford(GameState.PLAYER_MODES_PRICE),
			func() -> void: GameState.unlock_player_modes())
		if GameState.can_learn("modes"):
			add_action("You have a skill point to spend.", "Use a point", true, func() -> void: GameState.learn_skill("modes"))

	match courier.mode:
		Courier.Mode.ROUTE:
			var names := courier.route.map(func(b: TownBuilding) -> String: return b.name)
			var text := "Route: " + (" > ".join(names) if names.size() > 0 else "none yet")
			if names.size() == 1:
				text += "  (needs at least 2 stops)"
			add_action(text, "Draw route", true, func() -> void: _edit("route"))
		Courier.Mode.SCHEDULE:
			var names := courier.route.map(func(b: TownBuilding) -> String: return b.name)
			var text := "Stops: " + (" > ".join(names) + " > back" if names.size() > 0 else "none yet")
			if names.size() == 1:
				text += "  (needs at least 2 stops)"
			add_action(text, "Choose stops", true, func() -> void: _edit("route"))
			add_note("Departs from the first stop at:").modulate = Color(1, 1, 1, 0.7)
			var times := HBoxContainer.new()
			for h in GameState.DEPARTURE_HOURS:
				var t := Button.new()
				t.text = Courier.hour_text(h)
				t.toggle_mode = true
				t.button_pressed = courier.departures.has(h)
				t.toggled.connect(func(on: bool) -> void:
					if on and not courier.departures.has(h):
						courier.departures.append(h)
					elif not on:
						courier.departures.erase(h)
					courier.departures.sort())
				times.add_child(t)
			_content.add_child(times)
			add_note("No times picked: it leaves again as soon as it's back.").modulate = Color(1, 1, 1, 0.6)
		Courier.Mode.AREA:
			var names := courier.area.map(func(b: TownBuilding) -> String: return b.name)
			var text := ("Works in: " if courier.area_deliveries else "Picks up at: ") + (", ".join(names) if names.size() > 0 else "nowhere yet")
			add_action(text, "Choose buildings", true, func() -> void: _edit("area"))
			var deliver := CheckBox.new()
			deliver.text = "Deliver only inside this area too"
			deliver.tooltip_text = "On: only takes orders that start and end at these buildings, so this courier never leaves the area.\nOff: picks up here, delivers anywhere."
			deliver.button_pressed = courier.area_deliveries
			deliver.toggled.connect(func(on: bool) -> void:
				courier.area_deliveries = on
				refresh())
			_content.add_child(deliver)

	if courier.is_player:
		add_action("Skill tree: %d point%s to spend." % [GameState.skill_points(), "" if GameState.skill_points() == 1 else "s"], "Skills", true, func() -> void:
			close()
			game().open_company_menu("Skills"))

	_gear_section()
	_camp_section()

	if not courier.is_player:
		_content.add_child(HSeparator.new())
		var busy := not courier.assigned.is_empty()
		add_action("Let this courier go. No more wages.", "Let go", not busy, func() -> void:
			fire_requested.emit(courier)
			close(), "Wait until their deliveries are done." if busy else "")


func _edit(kind: String) -> void:
	edit_requested.emit(courier, kind)
	close()


## On foot, on a horse, or driving the wagon.
func _gear_section() -> void:
	if not GameState.has_horse() and not GameState.has_wagon:
		return
	var main := game()
	add_heading("Gets around")
	var on_foot := "Walking with %s" % ("your bag or hand cart" if courier.is_player else "a %d LS bag" % courier.capacity_with(""))
	var p: String = main.mount_problem(courier, "")
	add_action(on_foot, "On foot" if courier.mount() == "" else "Walk", courier.mount() != "" and p == "",
		func() -> void: main.set_mount(courier, ""), p)
	for i in GameState.horses.size():
		var rider: Courier = main.horse_rider(i)
		var h: Dictionary = GameState.horses[i]
		var text := "Horse: %s  ·  %s" % [h.name, "free" if rider == null else ("this courier" if rider == courier else "with " + rider.courier_name)]
		var problem: String = main.mount_problem(courier, "horse", i)
		add_action(text, "Riding" if rider == courier else "Ride", rider != courier and problem == "",
			func() -> void: main.set_mount(courier, "horse", i), problem)
	if GameState.has_wagon:
		var driver: Courier = main.wagon_driver()
		var text := "%s  ·  %s" % [GameState.wagon_name(), "free" if driver == null else ("this courier" if driver == courier else "with " + driver.courier_name)]
		var problem: String = main.mount_problem(courier, "wagon")
		add_action(text, "Driving" if driver == courier else "Drive", driver != courier and problem == "",
			func() -> void: main.set_mount(courier, "wagon"), problem)
	add_note("Taking a horse or the wagon from someone puts them back on foot.").modulate = Color(1, 1, 1, 0.6)



## Camping rests and feeds a horse, so only riders camp. Shown for everyone,
## so it's easy to find.
func _camp_section() -> void:
	add_heading("Camping")
	if not courier.rides_horse():
		var how := "Buy one at the Stable, then pick it under Gets around." if GameState.horses.is_empty() else "Pick a horse under Gets around."
		add_action("Camping rests and feeds a horse, so only couriers on horseback make camp. %s" % how, "Make camp", false, Callable(), "Only riders make camp.")
		return
	add_action("%s is %s. Make camp off the trail to rest and feed it (%d sacks of feed left; without feed it grazes a little). Takes %d s. Camps must be off roads and trails, away from towns and water. Shortcut: H with this courier selected. Couriers working on their own camp by themselves when the horse gets very hungry." % [
		courier.horse_name(), BuildingMenu.hunger_text(courier.horse_hunger()), GameState.feed, roundi(Courier.CAMP_TIME)],
		"Make camp", true, func() -> void:
			game().camp(courier)
			close())
