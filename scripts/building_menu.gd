class_name BuildingMenu
extends ModalPanel
## The larger menu that opens when your courier walks into an important building.
## Left: a picture of the inside. Right: what you can do there.

signal hire_requested(index: int)

## Buildings that have a menu. Others just show their name.
const MENU_BUILDINGS := {
	"Post Office": "Mail sorted, stamped and sent. Your company's home base.",
	"General Store": "Dry goods, tinned food, and the finest mail bags in the territory.",
	"Stable": "Smells of hay and leather. A few good horses for sale.",
	"Bank": "Solid walls and a heavy safe. Safer than a strongbox on the trail.",
	"Blacksmith": "The ring of hammer on anvil. Hand carts and wagons built to order.",
	"Hotel": "Clean sheets, a hot supper and a stable out back.",
	"Springs Hotel": "The best beds in Copper Springs, they say.",
	"Juniper Hotel": "A quiet hotel with a creaky staircase.",
	"Mesa Hotel": "Thick adobe walls keep the rooms cool.",
	"Fort Hotel": "Officers' wives and travelling salesmen, mostly.",
	"Sheriff": "Wanted posters on every wall. Report robberies here, and hire guns.",
	"Doctor": "Carbolic and clean bandages. Doc patches up anyone who's in town.",
	"Telegraph Office": "The clatter of the key. News and weather from all over the territory.",
}

var building: TownBuilding
var courier: Courier  ## Your own courier, whose gear can be changed here.


static func has_menu(b: TownBuilding) -> bool:
	return b != null and (MENU_BUILDINGS.has(b.name) or b.station)


func _init(p_building: TownBuilding, p_courier: Courier) -> void:
	building = p_building
	courier = p_courier
	if building.name in ["Bank", "Blacksmith", "Stable", "General Store", "Post Office", "Sheriff", "Telegraph Office"] or building.station:
		scroll_size = Vector2(480, 440)


func _ready() -> void:
	super._ready()
	GameState.wagon_changed.connect(_on_state_changed)
	GameState.bank_changed.connect(_on_state_changed)
	GameState.property_changed.connect(_on_state_changed)
	GameState.materials_changed.connect(_on_state_changed)
	GameState.reputation_changed.connect(_on_state_changed)
	GameState.dangers_changed.connect(_on_state_changed)
	GameState.weather_changed.connect(_on_state_changed)
	GameState.railroad_changed.connect(_on_state_changed)
	GameState.river_changed.connect(_on_state_changed)
	var blurb: String = MENU_BUILDINGS.get(building.name, "Steam, coal smoke and the click of the telegraph. The %s's depot." % RailData.RAILROAD_NAME)
	if building.landing:
		blurb = "Cotton bales, firewood for the boilers, and the smell of the river. A landing of the %s." % RiverData.PACKET_COMPANY
	var row := build_frame(building.name, blurb)
	var frame := PanelContainer.new()
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color("3b2a1e")
	frame_style.set_content_margin_all(4)
	frame.add_theme_stylebox_override("panel", frame_style)
	frame.add_child(InteriorPortrait.new(building.name, building.color))
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(frame)
	row.move_child(frame, 0)
	refresh()


func refresh() -> void:
	super.refresh()
	match building.name:
		"Post Office": _post_office()
		"General Store": _general_store()
		"Stable": _stable()
		"Bank": _bank()
		"Blacksmith":
			_blacksmith()
			_wagon()
		"Sheriff": _sheriff()
		"Doctor": _doctor()
		"Telegraph Office": _telegraph()
		_:
			if building.station:
				_depot()
			elif building.name.contains("Hotel"):
				_hotel()


# --- Post Office --------------------------------------------------------------

func _post_office() -> void:
	add_note("Letters delivered: %d\nParcels delivered: %d" % [GameState.mail_delivered, GameState.parcels_delivered])
	if not GameState.has_parcels:
		var left := GameState.MAIL_DELIVERIES_TO_UNLOCK_PARCELS - GameState.mail_delivered
		add_note("The General Store has been asking about you. (%d more letters)" % left)
	add_heading("Hire a courier  (%d/%d in %s)" % [game().office_count(""), GameState.max_hired(), TownMap.HOME_NAME])
	add_note("$%d signing bonus, then $%d a minute, busy or idle. Hired couriers carry a %d LS bag and can work on their own. Each has a trait. New folks come looking for work each day." % [
		GameState.HIRE_SIGNING_BONUS, GameState.HIRE_WAGE_PER_MINUTE, GameState.hired_bag_capacity()]).modulate = Color(1, 1, 1, 0.7)
	var full: bool = game().office_count("") >= GameState.max_hired()
	var list: Array = game().hire_candidates()
	for i in list.size():
		var who: Dictionary = list[i]
		var t: Dictionary = CompanyData.TRAITS[who.trait]
		var ok := not full and GameState.can_afford(GameState.HIRE_SIGNING_BONUS)
		var tip := ""
		if full:
			tip = "You have all the couriers this town can keep busy. A company office on your land makes room for more."
		add_action("%s  ·  %s. %s" % [who.name, t.name, t.blurb], "Hire $%d" % GameState.HIRE_SIGNING_BONUS, ok,
			func() -> void: hire_requested.emit(i), tip)
	if not GameState.branches.is_empty():
		add_note("Branch offices hire their own couriers: Company menu (P), Branches.").modulate = Color(1, 1, 1, 0.6)


# --- Hotels ------------------------------------------------------------------

func _hotel() -> void:
	add_heading("A room for the night")
	var price := GameState.HOTEL_ROOM_PRICE
	var riding := courier.rides_horse()
	if riding:
		price += GameState.HOTEL_STABLING_PRICE
	var text := "Sleep until 6 AM. $%d a room." % GameState.HOTEL_ROOM_PRICE
	if riding:
		text += " %s is stabled and fed too (+$%d)." % [courier.horse_name(), GameState.HOTEL_STABLING_PRICE]
	text += " Night skips by for the whole company, so the shops are open again when you wake."
	var tip := ""
	if not GameState.can_sleep_now():
		tip = "Rooms are let from %d PM. It's %s." % [int(GameState.BEDTIME) - 12, GameState.clock_text()]
	elif not GameState.can_afford(price):
		tip = "You can't afford a room."
	add_action(text, "Sleep $%d" % price, tip == "", func() -> void:
		game().sleep_at_hotel(building, price)
		close(), tip)
	if not GameState.can_sleep_now():
		add_note("Come back in the evening.").modulate = Color(1, 1, 1, 0.6)


# --- General Store ------------------------------------------------------------

func _general_store() -> void:
	add_heading("Mail bags")
	for i in GameState.BAGS.size():
		if not GameState.BAGS[i].has("craft") and not GameState.BAGS[i].has("gift"):
			_bag_row(i)
	if GameState.has_outskirts:
		add_heading("Night travel")
		var text := "Lanterns for every courier. Out of town at night, couriers without one go %d%% slower." % roundi((1.0 - DangerData.NIGHT_FACTOR) * 100.0)
		if GameState.has_lanterns:
			add_action(text, "Owned", false, Callable())
		else:
			add_action(text, "Buy $%d" % DangerData.LANTERNS_PRICE, GameState.can_afford(DangerData.LANTERNS_PRICE),
				func() -> void: GameState.buy_lanterns())
	_crafting()


## The saddler's bench: bags and gear made from materials, not money.
func _crafting() -> void:
	add_heading("Saddler's bench")
	var have: Array[String] = []
	for m in CompanyData.MATERIALS:
		have.append("%s %d" % [CompanyData.MATERIALS[m].name, GameState.material(m)])
	add_note("Made from materials, not money. You have: %s." % ",  ".join(have))
	add_note("Leather comes from ranches and liveries, canvas from farms and mills, silver fittings from the mine, the assay office and the smelter. You get some with each delivery to or from those places.").modulate = Color(1, 1, 1, 0.6)
	for i in GameState.BAGS.size():
		var bag: Dictionary = GameState.BAGS[i]
		var text := "%s  ·  %d LS%s" % [bag.name, bag.capacity, "  ·  letters only" if bag.letters_only else "  ·  parcels too"]
		if bag.has("gift"):
			text += "\nA gift from %s once it thinks the world of you (%s reputation; now %s)." % [TownMap.HOME_NAME, bag.gift.to_lower(), GameState.rep_tier_name(TownMap.HOME_NAME).to_lower()]
			if GameState.owns_bag(i):
				_owned_bag_row(i, text)
			else:
				add_action(text, "Claim", GameState.can_claim_gift_bag(i), func() -> void:
					if GameState.claim_gift_bag(i) and courier.fits_in_bag(i):
						GameState.equip_bag(i), "Not yet: deliver well in %s." % TownMap.HOME_NAME)
			continue
		if not bag.has("craft"):
			continue
		text += "\nUpgrades the letter carrier's pouch. Costs %s." % CompanyData.cost_text(bag.craft)
		if GameState.owns_bag(i):
			_owned_bag_row(i, text)
		elif not GameState.bag_is_next(i):
			add_action(text, "Craft", false, Callable(), "Buy the letter carrier's pouch first.")
		else:
			add_action(text, "Craft", GameState.has_materials(bag.craft), func() -> void:
				if GameState.craft_bag(i) and courier.fits_in_bag(i):
					GameState.equip_bag(i), "Not enough materials yet.")
	for key in CompanyData.RECIPES:
		var r: Dictionary = CompanyData.RECIPES[key]
		var text := "%s  ·  %s Costs %s." % [r.name, r.blurb, CompanyData.cost_text(r.cost)]
		if GameState.crafted.has(key):
			add_action(text, "Made", false, Callable())
		else:
			add_action(text, "Craft", GameState.has_materials(r.cost), func() -> void: GameState.craft(key), "Not enough materials yet.")


func _owned_bag_row(index: int, text: String) -> void:
	if GameState.active_bag == index and not GameState.using_cart:
		add_action(text, "In use", false, Callable())
	else:
		var fits := courier.fits_in_bag(index)
		add_action(text, "Use", fits, func() -> void: GameState.equip_bag(index), "" if fits else "Deliver what your courier is carrying first.")


func _bag_row(index: int) -> void:
	var bag: Dictionary = GameState.BAGS[index]
	var text := "%s  ·  %d LS" % [bag.name, bag.capacity]
	if bag.letters_only:
		text += "  ·  letters only"
	var in_use := GameState.active_bag == index and not GameState.using_cart
	if in_use:
		add_action(text, "In use", false, Callable())
	elif GameState.owns_bag(index):
		var fits := courier.fits_in_bag(index)
		add_action(text, "Use", fits, func() -> void: GameState.equip_bag(index),
			"" if fits else "Deliver what your courier is carrying first.")
	elif bag.get("with_parcels", false):
		add_action(text, "Free", false, Callable(), "The store gives you one when parcels start.")
	elif bag.free_after_parcels > 0:
		if GameState.can_claim_free_bag(index):
			add_action(text, "Claim (free)", true, func() -> void: _get_bag(index))
		else:
			add_action(text, "%d/%d parcels" % [mini(GameState.parcels_delivered, bag.free_after_parcels), bag.free_after_parcels],
				false, Callable(), "Free once you've delivered %d parcels for the store." % bag.free_after_parcels)
	elif GameState.bag_is_next(index):
		add_action(text, "Buy $%d" % bag.price, GameState.can_afford(bag.price), func() -> void: _get_bag(index))
	else:
		add_action(text, "$%d" % bag.price, false, Callable(), "Get the bag above this one first.")


func _get_bag(index: int) -> void:
	if not GameState.get_bag(index):
		return
	if courier.fits_in_bag(index):
		GameState.equip_bag(index)
	else:
		get_tree().call_group("hud", "show_hint", "Bag bought. Switch to it once your courier's current load is delivered.")


# --- Stable -------------------------------------------------------------------

func _stable() -> void:
	var horse: Dictionary = GameState.HORSE
	add_heading("Horses  (%d/%d stalls)" % [GameState.horses.size(), GameState.stable_stalls()])
	add_note("Each horse has %d LS saddlebags and carries extra large parcels. More than twice as fast as walking, and heavy loads barely slow it down. Give one to your courier here, or to anyone from their ... menu." % GameState.horse_capacity()).modulate = Color(1, 1, 1, 0.7)
	if not GameState.has_outskirts:
		add_action("Horse", "$%d" % horse.price, false, Callable(), "Not for sale yet.")
		add_note("\"Folks out on the farms will want their mail one of these days. Come see me then.\"")
		return
	var main := game()
	for i in GameState.horses.size():
		var h: Dictionary = GameState.horses[i]
		var rider: Courier = main.horse_rider(i)
		var who := "in the stable" if rider == null else ("you're riding" if rider == courier else "ridden by " + rider.courier_name)
		var text := "%s  ·  %s  ·  %s" % [h.name, who, hunger_text(h.hunger)]
		if rider == courier:
			var problem: String = main.mount_problem(courier, "")
			add_action(text, "Get off", problem == "", func() -> void: main.set_mount(courier, ""), problem)
		else:
			var problem: String = main.mount_problem(courier, "horse", i)
			add_action(text, "Ride", problem == "", func() -> void: main.set_mount(courier, "horse", i), problem)
		add_action("   Feed %s" % h.name, "Feed (%d left)" % GameState.feed, GameState.feed > 0 and h.hunger > 0.05,
			func() -> void: GameState.feed_horse(i), "Buy feed below." if GameState.feed == 0 else "")
	if GameState.horses.size() < GameState.stable_stalls():
		add_action("Buy a horse", "Buy $%d" % horse.price, GameState.can_afford(horse.price), func() -> void:
			var i := GameState.buy_horse()
			if i >= 0 and courier.mount() == "" and main.mount_problem(courier, "horse", i) == "":
				main.set_mount(courier, "horse", i))
	else:
		add_note("The stable is full." + ("" if GameState.is_built("stable") else " A company stable on your land has room for 3 more.")).modulate = Color(1, 1, 1, 0.6)
	if GameState.has_territory:
		add_heading("Wagon team")
		var team_text := "Two more horses for the wagon. Four horses pull it across the soft ground of the alkali flats, the short way from Copper Springs to Fort Halloway."
		if GameState.has_team:
			add_action(team_text, "Yours", false, Callable())
		elif not GameState.has_wagon:
			add_action(team_text, "$%d" % GameState.TEAM_PRICE, false, Callable(), "Buy a wagon at the Blacksmith first.")
		else:
			add_action(team_text, "Buy $%d" % GameState.TEAM_PRICE, GameState.can_afford(GameState.TEAM_PRICE), func() -> void: GameState.buy_team())
	add_heading("Feed  (%d/%d sacks)" % [GameState.feed, GameState.max_feed()])
	add_note("Riding makes a horse hungry. A hungry horse is slower than walking. Feed it here, or make camp out on the trail (courier menu). A sack takes most of its hunger away.").modulate = Color(1, 1, 1, 0.7)
	var room := GameState.max_feed() - GameState.feed
	add_action("1 sack of feed", "Buy $%d" % GameState.FEED_PRICE, room > 0 and GameState.can_afford(GameState.FEED_PRICE),
		func() -> void: GameState.buy_feed(1))
	add_action("Fill up (%d sacks)" % room, "Buy $%d" % (room * GameState.FEED_PRICE), room > 0 and GameState.can_afford(room * GameState.FEED_PRICE),
		func() -> void: GameState.buy_feed(room))


# --- Blacksmith ---------------------------------------------------------------

func _blacksmith() -> void:
	add_heading("Hand cart")
	var cart: Dictionary = GameState.HAND_CART
	var text := "%s  ·  %d LS  ·  carries extra large parcels. A little slower to push, but heavy loads barely slow you down." % [cart.name, cart.capacity]
	if not GameState.has_cart:
		add_action(text, "Buy $%d" % cart.price, GameState.can_afford(cart.price), func() -> void:
			if GameState.buy_cart():
				GameState.use_cart())
	elif GameState.using_cart:
		add_action(text, "In use", false, Callable())
		add_note("To go back to a bag, choose one at the General Store.")
	elif courier.used_space() > cart.capacity:
		add_action(text, "Use", false, Callable(), "Deliver what your courier is carrying first.")
	else:
		add_action(text, "Use", true, func() -> void: GameState.use_cart())


# --- Wagon (also at the Blacksmith) ---------------------------------------------

func _wagon() -> void:
	add_heading("Wagon")
	var cargo: Dictionary = GameState.WAGON_TYPES.cargo
	var stage: Dictionary = GameState.WAGON_TYPES.stage
	var cargo_text := "%s  ·  %d LS  ·  mail, parcels and freight. Fast on roads and trails, slow on rough ground." % [cargo.name, cargo.capacity]
	var stage_text := "%s  ·  %d seats  ·  carries passengers between towns and out to the mine, ranch and sawmill." % [stage.name, stage.capacity]
	if not GameState.has_outskirts:
		add_action(cargo_text, "$%d" % GameState.WAGON_PRICE, false, Callable(), "Not for sale yet.")
		add_note("\"Wagons are for hauling out of town. Once folks out there need you, come see me.\"")
		return
	if not GameState.has_wagon:
		add_note("Drive it yourself or give it to a hired courier. You can switch between the two kinds later: cargo to stagecoach $%d, back $%d." % [
			GameState.CARGO_TO_STAGE_PRICE, GameState.STAGE_TO_CARGO_PRICE])
		var ok := GameState.can_afford(GameState.WAGON_PRICE)
		add_action(cargo_text, "Buy $%d" % GameState.WAGON_PRICE, ok, func() -> void: GameState.buy_wagon("cargo"))
		add_action(stage_text, "Buy $%d" % GameState.WAGON_PRICE, ok, func() -> void: GameState.buy_wagon("stage"))
		return
	var is_cargo := GameState.wagon_type == "cargo"
	var main := game()
	var driver: Courier = main.wagon_driver()
	add_action(cargo_text if is_cargo else stage_text, "Yours", false, Callable())
	var who := "Nobody is driving it." if driver == null else ("You're driving it." if driver == courier else "%s is driving it." % driver.courier_name)
	if driver == courier:
		var problem: String = main.mount_problem(courier, "")
		add_action(who, "Get down", problem == "", func() -> void: main.set_mount(courier, ""), problem)
	else:
		var problem: String = main.mount_problem(courier, "wagon")
		add_action(who + " Anyone can drive it: pick them in their ... menu.", "Drive it", problem == "",
			func() -> void: main.set_mount(courier, "wagon"), problem)
	var empty := driver == null or driver.assigned.is_empty()
	var price := GameState.convert_price()
	var label := "Make it a stagecoach" if is_cargo else "Make it a cargo wagon"
	var why_price := "Fitting seats is cheap." if is_cargo else "Tearing the seats out costs more."
	if not is_cargo and not GameState.stage_upgrades.is_empty():
		why_price = "Tearing out the seats and all the fancy fittings costs a lot more."
	add_action("%s. %s" % [label, why_price],
		"$%d" % price, empty and GameState.can_afford(price), func() -> void: GameState.convert_wagon(),
		"" if empty else "The wagon has to be empty first.")
	if not GameState.has_territory:
		return
	add_heading("Brakes")
	var brakes_text := "Iron brake shoes. Lets the wagon down Granite Pass, the quick way south to Red Mesa."
	if GameState.has_brakes:
		add_action(brakes_text, "Fitted", false, Callable())
	else:
		add_action(brakes_text, "Buy $%d" % GameState.BRAKES_PRICE, GameState.can_afford(GameState.BRAKES_PRICE), func() -> void: GameState.buy_brakes())
	if is_cargo:
		add_note("Fancy stagecoach fittings are built here once the wagon is a stagecoach.").modulate = Color(1, 1, 1, 0.6)
		return
	add_heading("Make the stagecoach fancy  (fares x%.2f)" % GameState.fare_multiplier())
	add_note("Each fitting raises fares. Turning the coach back into a cargo wagon tears them all out, and costs more the fancier it is.").modulate = Color(1, 1, 1, 0.7)
	for key in GameState.STAGE_UPGRADES:
		var u: Dictionary = GameState.STAGE_UPGRADES[key]
		var text: String = u.name
		if u.fare > 0.0:
			text += "  ·  +%d%% fares" % roundi(u.fare * 100.0)
		if key == "springs":
			text += ", a little faster"
		if GameState.stage_upgrades.has(key):
			add_action(text, "Fitted", false, Callable())
		else:
			add_action(text, "Buy $%d" % u.price, GameState.can_afford(u.price), func() -> void: GameState.buy_stage_upgrade(key))


# --- Bank -----------------------------------------------------------------------

func _bank() -> void:
	add_note("Cash on hand: $%d of $%d you can carry. Cash can be stolen out on the trails." % [GameState.money, GameState.MAX_CASH])
	if not GameState.has_bank_account:
		add_action("Open an account. Pay that doesn't fit in your strongbox goes straight into it, and purchases can be paid from it.",
			"Open $%d" % GameState.BANK_FEE, GameState.money >= GameState.BANK_FEE, func() -> void: GameState.open_bank_account(),
			"The service fee is paid in cash." if GameState.money < GameState.BANK_FEE else "")
		_property()
		return
	add_heading("Your account: $%d" % GameState.bank_balance)
	var row := HBoxContainer.new()
	var dep := Label.new()
	dep.text = "Deposit"
	dep.custom_minimum_size.x = 80
	row.add_child(dep)
	for amount in [50, 100, 250]:
		_money_button(row, "$%d" % amount, GameState.money >= amount, func() -> void: GameState.deposit(amount))
	_money_button(row, "All", GameState.money > 0, func() -> void: GameState.deposit(GameState.money))
	_content.add_child(row)
	var row2 := HBoxContainer.new()
	var wd := Label.new()
	wd.text = "Withdraw"
	wd.custom_minimum_size.x = 80
	row2.add_child(wd)
	var room := GameState.MAX_CASH - GameState.money
	for amount in [50, 100, 250]:
		_money_button(row2, "$%d" % amount, GameState.bank_balance >= amount and room >= amount, func() -> void: GameState.withdraw(amount))
	_money_button(row2, "Max", GameState.bank_balance > 0 and room > 0, func() -> void: GameState.withdraw(GameState.MAX_CASH))
	_content.add_child(row2)

	_insurance()
	add_heading("Loans")
	if GameState.loan_owed > 0:
		var payments_left := ceili(float(GameState.loan_owed) / maxi(GameState.loan_payment, 1))
		add_note("You owe $%d. $%d is taken every %d minutes (%d payments left), from cash first, then your account. Next payment in %d s." % [
			GameState.loan_owed, GameState.loan_payment, roundi(GameState.LOAN_PAYMENT_INTERVAL / 60.0), payments_left, ceili(GameState.loan_timer)])
		add_action("Pay it all off now.", "Pay $%d" % GameState.loan_owed, GameState.can_afford(GameState.loan_owed), func() -> void:
			if GameState.spend_money(GameState.loan_owed):
				GameState.loan_owed = 0
				GameState.bank_changed.emit())
	else:
		for i in GameState.LOANS.size():
			var loan: Array = GameState.LOANS[i]
			add_action("Borrow $%d. Pay back $%d in %d payments, one every %d minutes. Missed payments cost $%d." % [
				loan[0], loan[1], GameState.LOAN_PAYMENTS, roundi(GameState.LOAN_PAYMENT_INTERVAL / 60.0), GameState.LOAN_LATE_FEE],
				"Borrow $%d" % loan[0], true, func() -> void: GameState.take_loan(i))
	_property()


func _insurance() -> void:
	if not GameState.has_outskirts:
		return
	add_heading("Insurance")
	var cover := "If bandits rob you, the Bank pays back %d%% of the stolen cargo and cash-on-delivery money, and %d%% of stolen cash." % [
		roundi(DangerData.INSURANCE_CARGO_SHARE * 100.0), roundi(DangerData.INSURANCE_CASH_SHARE * 100.0)]
	if GameState.is_insured():
		add_note("You're insured for about %d more hours (until 6 AM). %s" % [ceili(GameState.insurance_hours_left()), cover])
	else:
		add_action("A policy for the whole company until 6 AM tomorrow. %s Price goes up with couriers and the wagon." % cover,
			"Insure $%d" % GameState.insurance_price(), GameState.can_afford(GameState.insurance_price()),
			func() -> void: GameState.buy_insurance())


func _money_button(row: HBoxContainer, text: String, enabled: bool, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.x = 70
	b.disabled = not enabled
	b.pressed.connect(action)
	row.add_child(b)


func _property() -> void:
	add_heading("Property for sale")
	for key in GameState.PROPERTY:
		if not GameState.property_available(key):
			continue
		var p: Dictionary = GameState.PROPERTY[key]
		var text := "%s  ·  %s" % [p.name, p.blurb]
		if GameState.owns(key):
			add_action(text, "Yours", false, Callable())
		else:
			add_action(text, "Buy $%d" % p.price, GameState.can_afford(p.price), func() -> void: GameState.buy_property(key),
				"Costs more than you have, cash and bank together." if not GameState.can_afford(p.price) else "")
	add_note("Build on your land and restore old buildings in the Company menu (P), under Property.").modulate = Color(1, 1, 1, 0.6)


# --- Sheriff ------------------------------------------------------------------------

func _sheriff() -> void:
	# Reading the wanted posters marks each gang's country on your map.
	var learned := false
	for key in DangerData.GANGS:
		if GameState.gang_open(key) and not GameState.known_gangs.has(key):
			GameState.known_gangs.append(key)
			learned = true
	if learned:
		GameState.dangers_changed.emit.call_deferred()
	if not GameState.has_outskirts:
		add_note("\"Quiet in town. It's out on the trails you want to watch yourself.\"")
		return
	add_heading("Report a robbery")
	if GameState.robbery_reports.is_empty():
		add_note("Nothing to report. Robberies you haven't reported yet show up here.").modulate = Color(1, 1, 1, 0.7)
	else:
		var total := 0
		for r in GameState.robbery_reports:
			total += GameState.report_reward(r)
			add_note("Day %d: %s robbed by %s, $%d lost." % [int(r.day), "you" if r.who == "You" else r.who,
				DangerData.gang_name(r.gang) if r.gang != "" else "drifters", int(r.loss)])
		add_action("Tell the Sheriff where it happened. He pays a reward, patrols that gang's country for a day (robberies there drop a lot), and after %d reports against a gang he finds its hideout." % DangerData.HIDEOUT_REPORTS,
			"Report (+$%d)" % total, true, func() -> void:
				var got := GameState.report_robberies()
				game().hud.show_hint("The Sheriff thanks you and pays a $%d reward." % got))
	add_heading("Wanted")
	for key in DangerData.GANGS:
		if not GameState.gang_open(key):
			continue
		var g: Dictionary = DangerData.GANGS[key]
		var text := "%s  ·  $%d bounty\nWork %s." % [g.name, int(g.bounty), g.where]
		if not GameState.gang_active(key):
			var hours := ceili((float(GameState.gangs_caught[key]) - GameState.play_time) / GameState.DAY_LENGTH * 24.0)
			add_note(text + "\nBroken up. Quiet for about %d more hours." % hours).modulate = Color(0.8, 1, 0.8)
			continue
		if GameState.gang_patrolled(key):
			text += "\nThe Sheriff's men are patrolling there."
		if GameState.posses.has(key):
			add_note(text + "\nA posse is riding out to their hideout.")
		elif GameState.hideouts_known.has(key):
			var price := GameState.posse_price(key)
			add_action(text + "\nHideout found (marked on your map). A posse breaks them up for 3 days, and you collect the bounty.",
				"Posse $%d" % price, GameState.can_afford(price), func() -> void:
					if GameState.send_posse(key):
						game().hud.show_hint("The posse rides out. They'll be back in about %d minutes." % roundi(DangerData.POSSE_TIME / 60.0)))
		else:
			add_note(text + "\nReports against them: %d of %d to find their hideout." % [GameState.reports_against(key), DangerData.HIDEOUT_REPORTS])
	_guards()


func _guards() -> void:
	add_heading("Hire guards  ($%d a minute each)" % int(DangerData.ESCORT.wage))
	add_note("Bandits pick on a guarded courier about a third as often, and half the time a guard drives them off. Guards scare off wolves and bears too.").modulate = Color(1, 1, 1, 0.75)
	var sr := DangerData.SHOTGUN_RIDER
	if GameState.has_shotgun:
		add_action("Shotgun rider: rides up on the wagon with whoever drives it.", "Dismiss", true, func() -> void: GameState.dismiss_shotgun())
	else:
		add_action("Shotgun rider for the wagon. $%d to sign on, then $%d a minute." % [int(sr.hire), int(sr.wage)],
			"Hire $%d" % int(sr.hire), GameState.has_wagon and GameState.can_afford(int(sr.hire)), func() -> void: GameState.hire_shotgun(),
			"The company has no wagon yet." if not GameState.has_wagon else "")
	var names: Array = game().couriers.map(func(c: Courier) -> String: return c.courier_name)
	for i in GameState.escorts.size():
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = "Escort %d rides with" % (i + 1)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var pick := OptionButton.new()
		pick.add_item("nobody (waiting here)")
		for n in names:
			pick.add_item("you" if n == "You" else n)
		var current: String = GameState.escorts[i]
		pick.selected = names.find(current) + 1
		pick.item_selected.connect(func(idx: int) -> void:
			GameState.assign_escort(i, "" if idx == 0 else names[idx - 1]))
		row.add_child(pick)
		var dismiss := Button.new()
		dismiss.text = "Dismiss"
		dismiss.pressed.connect(func() -> void: GameState.dismiss_escort(i))
		row.add_child(dismiss)
		_content.add_child(row)
	var es := DangerData.ESCORT
	if GameState.escorts.size() < DangerData.MAX_ESCORTS:
		add_action("An escort who rides along with one courier. $%d to sign on, then $%d a minute. (Up to %d.)" % [int(es.hire), int(es.wage), DangerData.MAX_ESCORTS],
			"Hire $%d" % int(es.hire), GameState.can_afford(int(es.hire)), func() -> void: GameState.hire_escort())


# --- Doctor ---------------------------------------------------------------------------

func _doctor() -> void:
	var hurt: Array = game().couriers.filter(func(c: Courier) -> bool: return c.injury > 0.01)
	if hurt.is_empty():
		add_note("Everyone in the company is fit and well.")
		add_note("Couriers get hurt in robberies and run-ins with wild animals. Hurt couriers go slower, and heal on their own in about two days, or here at once.").modulate = Color(1, 1, 1, 0.7)
		return
	add_heading("Patients")
	for c: Courier in hurt:
		var price := DangerData.doctor_price(c.injury)
		var who := "You" if c.is_player else c.courier_name
		var in_town: bool = game().town_map.in_any_town(c.position, 8)
		add_action("%s: %s (%d%% slower)." % [who, DangerData.injury_text(c.injury), roundi(c.injury * DangerData.INJURY_SLOW * 100.0)],
			"Treat $%d" % price, in_town and GameState.can_afford(price), func() -> void:
				if GameState.spend_money(price, "Doctor"):
					c.injury = 0.0
					c._emit_status()
					refresh(),
			"" if in_town else "Doc only sees patients who are in a town. %s is out on the trail." % who)


# --- Telegraph Office ------------------------------------------------------------------

func _telegraph() -> void:
	if GameState.has_coast:
		_wires()
	add_heading("Season")
	add_note("%s (%d more day%s). %s" % [GameState.season(), GameState.season_days_left(), "" if GameState.season_days_left() == 1 else "s",
		DangerData.SEASON_BLURBS[GameState.season()]])
	add_heading("Weather forecast")
	GameState.update_weather()
	for i in GameState.weather_plan.size():
		var key: String = GameState.weather_plan[i]
		var info: Dictionary = DangerData.WEATHER[key]
		var when := "Now" if i == 0 else GameState.period_text(GameState.weather_period + i)
		var what := "Good travelling weather."
		if info.has("blurb"):
			what = str(info.blurb).get_slice(": ", 1)
			what = what.left(1).to_upper() + what.substr(1)
		var l := add_note("%s:  %s.  %s" % [when, info.name, what])
		if i == 0:
			l.add_theme_color_override("font_color", Hud.GOLD)
	add_heading("News from the territory")
	if GameState.events.is_empty():
		add_note("All quiet on the wire.").modulate = Color(1, 1, 1, 0.7)
	for e in GameState.events:
		var data: Dictionary = DangerData.EVENTS[e.kind]
		var hours := ceili((float(e.until) - GameState.play_time) / GameState.DAY_LENGTH * 24.0)
		add_note("%s%s: about %d more hours." % [data.name, " in " + e.town if e.town != "" else "", hours])


## Milestone 9: string telegraph lines out to other towns.
func _wires() -> void:
	var map: TownMap = game().town_map
	add_heading("Telegraph lines  (%d towns on the wire)" % GameState.wired_count())
	_dim_note("A line runs from the nearest town already on the wire. Towns on the wire send you more orders, wait longer for a courier, and wire telegrams of their own to run across town. The Territorial Post's government mail contracts need the towns on the route wired.")
	for t in map.known_towns():
		var town: String = t.name
		if town == TownMap.HOME_NAME:
			continue
		if GameState.is_wired(town):
			add_note("%s: on the wire." % town).add_theme_color_override("font_color", Color("b8e0a0"))
			continue
		if GameState.wire_planned(town):
			var left := ceili(float(GameState.construction.get("wire:" + town, 0.0)))
			add_action("%s: the crew is stringing the line." % town, "%d s left" % left, false, Callable())
			continue
		var plan := wire_plan(map, town)
		var price: int = plan.price
		add_action("%s: %d miles of line from %s." % [town, roundi(plan.miles), plan.from], "Build $%d" % price,
			GameState.can_afford(price), func() -> void:
				if GameState.build_wire(town, plan.from, price):
					get_tree().call_group("hud", "show_hint", "A crew sets off to string the line to %s." % town),
			"Costs more than you have, cash and bank together." if not GameState.can_afford(price) else "")


## The cheapest way to wire a town: from the nearest town on the wire.
## {"from": town, "miles": float, "price": int}.
static func wire_plan(map: TownMap, town: String) -> Dictionary:
	var target := map.town_by_name(town)
	var best := {"from": TownMap.HOME_NAME, "miles": INF, "price": 0}
	for t in map.known_towns():
		if t.name == town or not GameState.is_wired(t.name):
			continue
		var a := Vector2(Rect2i(t.origin, t.size).get_center())
		var b := Vector2(Rect2i(target.origin, target.size).get_center())
		var miles := a.distance_to(b) / TownMap.TILES_PER_MILE
		if miles < float(best.miles):
			best = {"from": t.name, "miles": miles, "price": RiverData.WIRE_BASE + roundi(miles * RiverData.WIRE_PER_MILE)}
	return best


static func hunger_text(hunger: float) -> String:
	if hunger < 0.25:
		return "well fed"
	if hunger < 0.5:
		return "peckish"
	if hunger < 0.75:
		return "hungry"
	return "starving, slow" if hunger >= 0.95 else "very hungry"


# --- Railroad depots (Milestone 8) ---------------------------------------------------

func _depot() -> void:
	var main := game()
	var rail: Railroad = main.line_for(building)
	var river := building.landing
	var boat := rail.vehicle()
	var here := rail.station_index(building.name)
	add_heading("Next %ss from here" % boat)
	for dir in 2:
		if rail.is_last_stop(here, dir):
			continue
		var list := rail.departures_from(here, dir, 3)
		var times: Array = list.map(func(t: Dictionary) -> String: return GameState.abs_time_text(float(t.depart)))
		var l := add_note("%s:  %s" % [rail.direction_name(dir).capitalize(), ",  ".join(times)])
		l.add_theme_color_override("font_color", Color("e8d8b0"))
		if not list.is_empty():
			var calls: Array[String] = []
			var after := false
			for row: Array in rail.timetable(dir):
				if after:
					var t := rail.next_train(here, rail.station_index(row[0]), GameState.abs_seconds())
					calls.append("%s %s" % [str(row[0]).replace(" Depot", ""), GameState.abs_time_text(float(t.arrive), false)])
				if row[0] == building.name:
					after = true
			_dim_note("   The next one reaches " + ", ".join(calls) + ".")
	var today: String = ", ".join(rail.departures_on(GameState.day).map(func(h: int) -> String: return Newspaper._hour_text(h)))
	if river:
		var state := GameState.river_state()
		var water := {"high": "High water (spring): boats run often.", "low": "Low water (late summer): only a couple of boats a day.", "normal": "The river is running normally."}[state] as String
		add_note("%s Boats leave both ends of the river at %s today. The whole run takes about %d hours." % [water, today, ceili(rail.trip_hours())]).modulate = Color(1, 1, 1, 0.7)
	else:
		add_note("Trains leave both ends of the line at %s. The whole run takes about %d hours." % [today, ceili(rail.trip_hours())]).modulate = Color(1, 1, 1, 0.7)

	add_heading("Sending by %s" % ("steamboat" if river else "rail"))
	if river:
		_dim_note("Select an order, then click the landing in its town instead of where it's going. Your courier drops it here, it rides the next boat, and it waits at the far landing for one of your couriers. Fee: %d%% of what the order pays (freight a little more), paid when it's handed over. Telegrams, passengers and cash on delivery don't go by boat." % [
			roundi(RiverData.FEE_SHARE * (RiverData.CABIN_FEE_MULT if GameState.has_cabin else 1.0) * 100.0)])
	else:
		_dim_note("Select an order, then click the depot in its town instead of where it's going. Your courier drops it here, it rides the next train, and it waits at the far depot for one of your couriers. Fee: %d%% of what the order pays%s, paid when it's handed over. Telegrams, passengers and cash on delivery don't go by train." % [
			roundi(RailData.FEE_SHARE * (RailData.MAIL_CAR_FEE_MULT if GameState.has_mail_car else 1.0) * 100.0), " (freight a little more)"])
	var auto_text := "Couriers working on their own (Automatic and Pickup area modes) send letters, parcels and strongboxes by train or boat when the trip is long."
	add_action(auto_text + (" On." if GameState.rail_auto else " Off."), "Turn off" if GameState.rail_auto else "Turn on", true, func() -> void:
		GameState.rail_auto = not GameState.rail_auto
		GameState.railroad_changed.emit())

	var waiting := (main.order_board.orders as Array).filter(func(o: Order) -> bool: return o.pickup == building.name)
	add_heading("Waiting here  (%d)" % waiting.size())
	if waiting.is_empty():
		_dim_note("Nothing waiting at this depot.")
	for o: Order in waiting:
		add_note("%s for the %s  ·  $%d" % [o.cargo_name(), o.destination, o.pay])

	var riding := GameState.rail_shipments.filter(func(sh: Dictionary) -> bool: return str(sh.get("line", "rail")) == rail.line)
	add_heading("Your orders on the %ss  (%d)" % [boat, riding.size()])
	if riding.is_empty():
		_dim_note("Nothing on the %ss right now." % boat)
	for sh: Dictionary in riding:
		var od: Dictionary = sh.order
		var what: String = Order.SIZE_NAMES[int(od.size)]
		var state := "leaves the %s %s" % [sh.from, GameState.abs_time_text(float(sh.depart))] if float(sh.depart) > GameState.abs_seconds() else "on its way"
		add_note("%s for the %s: %s, at the %s %s." % [what, od.destination, state, sh.to, GameState.abs_time_text(float(sh.arrive))])

	if river:
		_river_extras()
		return
	add_heading("Company mail car")
	var car_text := "Your own mail car on every train, painted in the company colours. Rail fees are halved."
	if GameState.has_mail_car:
		add_action(car_text, "Owned", false, Callable())
	else:
		add_action(car_text, "Buy $%d" % RailData.MAIL_CAR_PRICE, GameState.can_afford(RailData.MAIL_CAR_PRICE), func() -> void:
			if GameState.buy_mail_car():
				get_tree().call_group("hud", "show_hint", "Your mail car is coupled to every train on the line."))
	var rivals: Rivals = main.rivals
	var town := main.town_map.town_of(building) as String
	if town == "":
		town = TownMap.HOME_NAME
	var here_rivals := rivals.offices_in(town)
	if not here_rivals.is_empty():
		add_heading("The competition in %s" % town)
		for r: Array in here_rivals:
			_dim_note("%s has an office here (%s)." % [RailData.rival_name(r[0]), Rivals.strength_word(r[1])])


## Milestone 9: the steamboat cabin and the river crossings, at any landing.
func _river_extras() -> void:
	add_heading("Company cabin")
	var text := "Your own cabin for the mail on every steamboat, with the company colours on the boats. Boat fees are halved."
	if GameState.has_cabin:
		add_action(text, "Owned", false, Callable())
	else:
		add_action(text, "Buy $%d" % RiverData.CABIN_PRICE, GameState.can_afford(RiverData.CABIN_PRICE), func() -> void:
			if GameState.buy_cabin():
				get_tree().call_group("hud", "show_hint", "Your company has a cabin on every boat on the %s." % RiverData.RIVER_NAME))
	_crossings(self)
	var ship: Steamboats = game().steamboats
	if building.town_name == "Port Ransome":
		add_heading("Ships from back East")
		_dim_note("Ships put in at Port Ransome at %s every day, with imported goods for stores all over the territory. They pay well, and they're heavy: a cargo wagon takes them best.%s" % [
			" and ".join(RiverData.SHIP_HOURS.map(func(h: int) -> String: return Newspaper._hour_text(h))),
			"  A ship is in port now." if ship.ship_in_port() else ""])


## River crossings with a "build a bridge" button. Also used by the Company menu.
static func _crossings(menu: ModalPanel) -> void:
	menu.add_heading("River crossings")
	for key in RiverData.CROSSINGS:
		var c: Dictionary = RiverData.CROSSINGS[key]
		var what := "%s: %s " % [c.name, c.blurb]
		if c.kind == "ferry":
			what += "The ferry costs $%d a crossing ($%d for a wagon) and takes a while." % [RiverData.FERRY_FEE, RiverData.FERRY_FEE_WAGON]
		else:
			what += "Free but slow; impassable at spring high water, quick at late-summer low water."
		if GameState.is_bridged(key):
			menu.add_action(c.name + ": bridged. Everyone crosses free and fast.", "Built", false, Callable())
		elif GameState.bridges.has(key):
			var left := ceili(float(GameState.construction.get("bridge:" + key, 0.0)))
			menu.add_action(what, "Building (%d s)" % left, false, Callable())
		else:
			var price := int(c.bridge)
			menu.add_action(what, "Bridge $%d" % price, GameState.can_afford(price), func() -> void:
				if GameState.build_bridge(key):
					menu.get_tree().call_group("hud", "show_hint", "Work starts on a bridge at the %s." % c.name),
				"Costs more than you have, cash and bank together." if not GameState.can_afford(price) else "")


func _dim_note(text: String) -> void:
	add_note(text).modulate = Color(1, 1, 1, 0.7)
