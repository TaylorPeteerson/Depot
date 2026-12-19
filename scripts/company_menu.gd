class_name CompanyMenu
extends ModalPanel
## Your company on one page, in tabs: its name and colours, how each town
## thinks of you, your land and old buildings, branch offices, the ledger
## and your own courier's skill tree. Opens with the Company button or P
## (L opens the ledger).

const TABS := ["Company", "HQ", "Reputation", "Property", "Branches", "Rivals", "Ledger", "Skills"]

var tab := "Company"
var _tab_buttons := {}
var _name_edit: LineEdit
var _dirty := false
var _dirty_timer := 0.0


func _init(start_tab := "") -> void:
	if TABS.has(start_tab):
		tab = start_tab
	scroll_size = Vector2(660, 470)


func _ready() -> void:
	super._ready()
	for sig in [GameState.reputation_changed, GameState.property_changed, GameState.skills_changed,
			GameState.materials_changed, GameState.branches_changed, GameState.ledger_changed,
			GameState.company_changed, GameState.bank_changed, GameState.rivals_changed, GameState.river_changed]:
		sig.connect(_on_state_changed)
	build_frame("Company", "Your company: its name and colours, how the towns see you, your land, branch offices, the books and your own courier's skills.")
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	var group := ButtonGroup.new()
	for t in TABS:
		var b := Button.new()
		b.text = t
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = t == tab
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void:
			tab = t
			refresh())
		tabs.add_child(b)
		_tab_buttons[t] = b
	_right.add_child(tabs)
	_right.move_child(tabs, _scroll.get_index())
	refresh()


## Money and the ledger change all the time; rebuild at most twice a second,
## and never while you're typing the company name.
func _on_state_changed() -> void:
	_dirty = true


func _process(delta: float) -> void:
	_dirty_timer += delta
	if _dirty and _dirty_timer >= 0.5:
		_dirty_timer = 0.0
		if _name_edit and is_instance_valid(_name_edit) and _name_edit.has_focus():
			return
		_dirty = false
		refresh()


func refresh() -> void:
	super.refresh()
	_name_edit = null
	for t in _tab_buttons:
		_tab_buttons[t].set_pressed_no_signal(t == tab)
	match tab:
		"Company": _company()
		"HQ": _headquarters()
		"Reputation": _reputation()
		"Property": _property()
		"Branches": _branches()
		"Rivals": _rivals()
		"Ledger": _ledger()
		"Skills": _skills()


func _dim(label: Label, alpha := 0.7) -> void:
	label.modulate = Color(1, 1, 1, alpha)


# --- Company: name, colours, logo -----------------------------------------------------

func _company() -> void:
	add_heading("Name")
	var row := HBoxContainer.new()
	_name_edit = LineEdit.new()
	_name_edit.text = GameState.company_name
	_name_edit.max_length = CompanyData.MAX_NAME_LENGTH
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text_submitted.connect(func(t: String) -> void: _set_name(t))
	_name_edit.focus_exited.connect(func() -> void:
		if is_instance_valid(_name_edit):
			_set_name(_name_edit.text))
	row.add_child(_name_edit)
	var save := Button.new()
	save.text = "Rename"
	save.pressed.connect(func() -> void: _set_name(_name_edit.text))
	row.add_child(save)
	_content.add_child(row)

	add_heading("Company colour")
	_dim(add_note("Painted on your wagon, and your own courier wears it."))
	var swatches := HFlowContainer.new()
	for i in CompanyData.COLORS.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(52, 32)
		b.tooltip_text = CompanyData.COLORS[i][0]
		b.focus_mode = Control.FOCUS_NONE
		var st := StyleBoxFlat.new()
		st.bg_color = CompanyData.COLORS[i][1]
		st.set_corner_radius_all(3)
		if i == GameState.company_color:
			st.border_color = Hud.GOLD
			st.set_border_width_all(3)
		for state in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, st)
		b.pressed.connect(func() -> void: GameState.set_company(GameState.company_name, i, GameState.company_logo))
		swatches.add_child(b)
	_content.add_child(swatches)

	add_heading("Logo")
	var logos := HBoxContainer.new()
	var group := ButtonGroup.new()
	for i in CompanyData.LOGOS.size():
		var b := Button.new()
		b.text = CompanyData.LOGOS[i]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == GameState.company_logo
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void: GameState.set_company(GameState.company_name, GameState.company_color, i))
		logos.add_child(b)
	_content.add_child(logos)
	_dim(add_note("Painted small on the side of the wagon (the initial is the first letter of the company name)."), 0.6)

	add_heading("At a glance")
	var main := game()
	var hired: int = main.couriers.size() - 1
	add_note("Couriers: you and %d hired (wages $%d a minute)  ·  Horses: %d  ·  Wagon: %s" % [
		hired, main.wages_per_minute(), GameState.horses.size(), GameState.wagon_name() if GameState.has_wagon else "none"])
	add_note("Branch offices: %s" % (", ".join(GameState.branches) if not GameState.branches.is_empty() else "none yet"))
	var have: Array[String] = []
	for m in CompanyData.MATERIALS:
		have.append("%s %d" % [CompanyData.MATERIALS[m].name, GameState.material(m)])
	add_note("Materials: %s  (crafting is at the General Store)" % ",  ".join(have))


func _set_name(t: String) -> void:
	if t.strip_edges() != GameState.company_name:
		GameState.set_company(t, GameState.company_color, GameState.company_logo)


# --- Reputation ---------------------------------------------------------------------

func _reputation() -> void:
	_dim(add_note("Every town keeps its own opinion of you. Deliveries raise it; late telegrams, late contract shipments, lost cargo and orders left waiting too long (%d minutes) lower it. Places out of town count toward %s." % [
		roundi(CompanyData.ORDER_PATIENCE / 60.0), TownMap.HOME_NAME]))
	var tiers: Array[String] = []
	for t in CompanyData.REP_TIERS:
		tiers.append("%s %d+ (pay x%.1f)" % [t[1], roundi(t[0]), t[2]])
	_dim(add_note("Better reputation means better pay, and more work from the towns out in the territory. " + ",  ".join(tiers) + "."), 0.6)
	var map: TownMap = game().town_map
	for t: Dictionary in map.known_towns():
		var town: String = t.name
		var value := GameState.rep(town)
		var tier := CompanyData.rep_tier(value)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var name_label := Label.new()
		name_label.text = town + ("  (branch)" if GameState.has_branch(town) else "")
		name_label.custom_minimum_size.x = 210
		row.add_child(name_label)
		var bar := ProgressBar.new()
		bar.max_value = 100
		bar.value = value
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(200, 18)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("e06a5a") if value < 30 else (Color("d8b04a") if value < 60 else Color("7ab05a"))
		bar.add_theme_stylebox_override("fill", fill)
		row.add_child(bar)
		var tier_label := Label.new()
		tier_label.text = "%d  ·  %s  ·  pay x%.1f" % [roundi(value), tier[1], tier[2]]
		row.add_child(tier_label)
		_content.add_child(row)
	var gift: Dictionary = GameState.BAGS[7]
	_dim(add_note("When %s's reputation is %s, the General Store has a gift for you: the %s." % [TownMap.HOME_NAME, gift.gift.to_lower(), gift.name.to_lower()]), 0.6)


# --- Property: building on the plot, restoring old buildings -----------------------------

func _property() -> void:
	add_heading("Plot of land")
	if not GameState.owns("plot"):
		_dim(add_note("You don't own the plot south of town yet. It's for sale at the Bank ($%d)." % GameState.PROPERTY.plot.price))
	else:
		_dim(add_note("Room for %d buildings (%d left). Building takes a little while." % [CompanyData.PLOT_ROOM, GameState.plot_room_left()]))
		for key in CompanyData.PLOT_BUILDINGS:
			var b: Dictionary = CompanyData.PLOT_BUILDINGS[key]
			var text := "%s  ·  %s" % [b.name, b.blurb]
			if GameState.construction.has("plot:" + key):
				add_action(text, "Building... %d s" % ceili(GameState.construction["plot:" + key]), false, Callable())
			elif GameState.is_built(key):
				add_action(text, "Built", false, Callable())
			elif GameState.plot_room_left() <= 0:
				add_action(text, "$%d" % b.price, false, Callable(), "The plot is full.")
			else:
				add_action(text, "Build $%d" % b.price, GameState.can_afford(b.price), func() -> void: GameState.build_on_plot(key),
					"" if GameState.can_afford(b.price) else "Costs more than you have, cash and bank together.")
	add_heading("Old buildings")
	_dim(add_note("Buy them at the Bank, then restore them here as way stations. Riders passing a way station get their horse fed for free, and bandits don't hold anyone up near one."))
	for key in CompanyData.OLD_BUILDINGS:
		if not GameState.property_available(key):
			continue
		var p: Dictionary = GameState.PROPERTY[key]
		var o: Dictionary = CompanyData.OLD_BUILDINGS[key]
		var text := "%s  ·  %s" % [p.name, p.blurb]
		if not GameState.owns(key):
			add_action(text, "$%d at the Bank" % p.price, false, Callable(), "Buy it at the Bank first.")
		elif GameState.construction.has("restore:" + key):
			add_action(text, "Restoring... %d s" % ceili(GameState.construction["restore:" + key]), false, Callable())
		elif GameState.is_restored(key):
			add_action(text, "Way station", false, Callable())
		else:
			add_action(text, "Restore $%d" % o.restore, GameState.can_afford(o.restore), func() -> void: GameState.restore_building(key))
	if not GameState.has_territory:
		_dim(add_note("More old buildings wait out in the territory."), 0.6)
	if GameState.has_coast:
		BuildingMenu._crossings(self)


# --- Milestone 9: the company headquarters --------------------------------------------

func _headquarters() -> void:
	_dim(add_note("Your headquarters stands on the lot north of Main Street in %s, and grows with the company. Each level needs the company to have grown enough first, and gives a lasting perk." % TownMap.HOME_NAME))
	if not GameState.has_territory:
		_dim(add_note("The lot opens once your company carries the territory's mail."), 0.6)
		return
	var built := GameState.hq_built()
	add_heading("Now: %s" % (RiverData.HQ_LEVELS[built - 1].name if built > 0 else "an empty lot"))
	for i in RiverData.HQ_LEVELS.size():
		var lv: Dictionary = RiverData.HQ_LEVELS[i]
		var level := i + 1
		var text := "%d. %s  ·  %s" % [level, lv.name, lv.perk]
		if level <= built:
			add_action(text, "Built", false, Callable())
		elif level == GameState.hq_level and GameState.construction.has("hq:%d" % level):
			add_action(text, "Building... %d s" % ceili(GameState.construction["hq:%d" % level]), false, Callable())
		elif level == GameState.hq_level + 1:
			var missing := GameState.hq_missing(level)
			if not missing.is_empty():
				text += "\nNeeds " + ", ".join(missing) + "."
			var price := int(lv.price)
			var tip := "" if missing.is_empty() else "The company hasn't grown enough yet."
			if tip == "" and not GameState.can_afford(price):
				tip = "Costs more than you have, cash and bank together."
			add_action(text, "Build $%d" % price, tip == "", func() -> void:
				if GameState.build_hq():
					game().hud.show_hint("Builders start work on your %s." % str(lv.name).to_lower()), tip)
		else:
			_dim(add_note(text), 0.55)
	add_heading("How big you've grown")
	var main := game()
	var hired: int = main.couriers.size() - 1
	_dim(add_note("Deliveries: %d  ·  couriers: %d  ·  branch offices: %d  ·  towns on the wire: %d  ·  government contracts done: %d" % [
		GameState.total_deliveries(), hired + 1, GameState.branches.size(), GameState.wired_count(), GameState.gov_done.size()]))


# --- Branch offices -----------------------------------------------------------------

func _branches() -> void:
	_dim(add_note("A branch office in another town has its own couriers (up to %d) and posts its own local orders, under \"Branch offices\" in the orders list. Branch couriers work their own town on their own." % CompanyData.BRANCH_MAX_COURIERS))
	var main := game()
	var map: TownMap = main.town_map
	var known: Array = map.known_towns().map(func(t: Dictionary) -> String: return t.name)
	for town in CompanyData.BRANCHES:
		var price: int = CompanyData.BRANCHES[town]
		add_heading(town)
		if not known.has(town):
			_dim(add_note("You haven't reached %s yet." % town), 0.6)
			continue
		if not GameState.has_branch(town):
			add_action("Open a branch office in %s's post office. Reputation there: %s." % [town, GameState.rep_tier_name(town).to_lower()],
				"Open $%d" % price, GameState.can_afford(price), func() -> void:
					if GameState.open_branch(town):
						get_tree().call_group("hud", "show_hint", "Your %s branch is open. Hire couriers for it here." % town))
			continue
		var staff: Array = main.couriers.filter(func(c: Courier) -> bool: return c.branch == town)
		var names := staff.map(func(c: Courier) -> String: return c.title_text())
		add_note("Couriers: %s  ·  Orders posted now: %d" % [", ".join(names) if not names.is_empty() else "nobody yet", main.order_board.branch_count(town)])
		if staff.size() >= CompanyData.BRANCH_MAX_COURIERS:
			continue
		var list: Array = main.hire_candidates()
		for i in list.size():
			var who: Dictionary = list[i]
			var t: Dictionary = CompanyData.TRAITS[who.trait]
			add_action("   Hire %s  ·  %s. %s" % [who.name, t.name, t.blurb], "Hire $%d" % GameState.HIRE_SIGNING_BONUS,
				GameState.can_afford(GameState.HIRE_SIGNING_BONUS), func() -> void: main.hire_courier(i, town))


# --- Rivals (Milestone 8) -------------------------------------------------------------

func _rivals() -> void:
	if not GameState.has_railroad:
		_dim(add_note("No one else carries the mail out here. Yet. Competition will follow the railroad into the territory."))
		return
	_dim(add_note("Rival mail companies keep offices in a few towns. Orders left waiting too long there may go to them, and they bid on contract offers. Deliver a lot in their towns and keep your reputation up there, and their offices weaken. A struggling office can be bought out: the town warms to you, and if you have no branch there, theirs becomes yours."))
	var rivals: Rivals = game().rivals
	for key in RailData.RIVALS:
		if not GameState.rivals.has(key):
			continue
		var r: Dictionary = GameState.rivals[key]
		add_heading(RailData.rival_name(key))
		if not rivals.is_active(key):
			_dim(add_note("Out of business. You bought every office they had (%s)." % ", ".join(r.bought)), 0.6)
			continue
		_dim(add_note("%s  Orders taken from under your nose: %d. Contracts won: %d." % [RailData.RIVALS[key].blurb, int(r.taken), int(r.contracts)]), 0.75)
		var offices: Dictionary = r.offices
		for town in offices:
			var strength := float(offices[town])
			var text := "   %s office: strength %d (%s)." % [town, roundi(strength), Rivals.strength_word(strength)]
			if rivals.can_buy(key, town):
				var price := rivals.buyout_price(key, town)
				add_action(text, "Buy out $%d" % price, GameState.can_afford(price), func() -> void:
					var msg := rivals.buy_out(key, town)
					if msg != "":
						get_tree().call_group("hud", "show_letter", "Bought out!", msg))
			else:
				add_action(text, "Not for sale", false, Callable(), "Only struggling offices (strength under %d) can be bought. Deliver more in %s and keep your reputation up." % [roundi(RailData.RIVAL_STRUGGLING), town])


# --- Ledger -----------------------------------------------------------------------

func _ledger() -> void:
	var days: Array = GameState.ledger.slice(maxi(0, GameState.ledger.size() - 4))
	if days.is_empty():
		_dim(add_note("Nothing in the books yet."))
		return
	_dim(add_note("Money in and out over the last few days. Moving cash to and from the bank doesn't count. Hired couriers cost $%d a minute right now." % game().wages_per_minute()))
	var incomes := {}
	var expenses := {}
	for d: Dictionary in days:
		for k in d["in"]:
			incomes[k] = true
		for k in d["out"]:
			expenses[k] = true
	var grid := GridContainer.new()
	grid.columns = days.size() + 1
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 2)
	_cell(grid, "", true)
	for d: Dictionary in days:
		_cell(grid, "Today" if int(d.day) == GameState.day else "Day %d" % int(d.day), true, true)
	_section(grid, "Money in", days.size())
	for k in incomes.keys():
		_cell(grid, "   " + k)
		for d: Dictionary in days:
			_money_cell(grid, int(d["in"].get(k, 0)), Color("b8d8a0"))
	_cell(grid, "Total in", true)
	for d: Dictionary in days:
		_money_cell(grid, _sum(d["in"]), Color("b8d8a0"), true)
	_section(grid, "Money out", days.size())
	for k in expenses.keys():
		_cell(grid, "   " + k)
		for d: Dictionary in days:
			_money_cell(grid, -int(d["out"].get(k, 0)), Color("e8a08a"))
	_cell(grid, "Total out", true)
	for d: Dictionary in days:
		_money_cell(grid, -_sum(d["out"]), Color("e8a08a"), true)
	_section(grid, "", days.size())
	_cell(grid, "Profit", true)
	for d: Dictionary in days:
		var net := _sum(d["in"]) - _sum(d["out"])
		_money_cell(grid, net, Hud.GOLD if net >= 0 else Color("e06a5a"), true)
	_content.add_child(grid)


func _sum(entries: Dictionary) -> int:
	var total := 0
	for k in entries:
		total += int(entries[k])
	return total


func _cell(grid: GridContainer, text: String, bold := false, right := false) -> void:
	var l := Label.new()
	l.text = text
	if bold:
		l.add_theme_color_override("font_color", Hud.GOLD)
	if right:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	grid.add_child(l)


func _money_cell(grid: GridContainer, amount: int, color: Color, bold := false) -> void:
	var l := Label.new()
	l.text = "-" if amount == 0 else ("$%d" % amount if amount > 0 else "-$%d" % -amount)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.custom_minimum_size.x = 80
	l.add_theme_color_override("font_color", color if amount != 0 else Color(1, 1, 1, 0.35))
	if bold:
		l.add_theme_font_size_override("font_size", 17)
	grid.add_child(l)


func _section(grid: GridContainer, title: String, columns: int) -> void:
	var l := Label.new()
	l.text = title
	l.add_theme_color_override("font_color", Color("d8c8a8"))
	grid.add_child(l)
	for i in columns:
		grid.add_child(Control.new())


# --- Skill tree ----------------------------------------------------------------------

func _skills() -> void:
	var points := GameState.skill_points()
	var into := GameState.skill_xp % CompanyData.XP_PER_POINT
	add_note("Skill points to spend: %d   ·   Experience %d (next point in %d)" % [points, GameState.skill_xp, CompanyData.XP_PER_POINT - into])
	_dim(add_note("Your own courier earns experience with every delivery: 1 in town, 2 out of town, 3 to or from the far towns."), 0.6)
	_content.add_child(_skill_card("modes"))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 10)
	for branch in CompanyData.SKILL_BRANCHES:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 4)
		var head := Label.new()
		head.text = branch
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.add_theme_color_override("font_color", Hud.GOLD)
		col.add_child(head)
		var first := true
		for key in CompanyData.SKILLS:
			if CompanyData.SKILLS[key].branch != branch:
				continue
			if not first:
				var arrow := Label.new()
				arrow.text = "v"
				arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				arrow.modulate = Color(1, 1, 1, 0.5)
				col.add_child(arrow)
			first = false
			col.add_child(_skill_card(key))
		cols.add_child(col)
	_content.add_child(cols)


func _skill_card(key: String) -> PanelContainer:
	var s: Dictionary = CompanyData.SKILLS[key]
	var card := PanelContainer.new()
	var st := StyleBoxFlat.new()
	var learned := GameState.has_skill(key)
	st.bg_color = Color(0.25, 0.32, 0.2, 0.9) if learned else Color(0.2, 0.16, 0.12, 0.9)
	st.border_color = Hud.GOLD if GameState.can_learn(key) else Color("5a4a3a")
	st.set_border_width_all(1)
	st.set_corner_radius_all(3)
	st.set_content_margin_all(6)
	card.add_theme_stylebox_override("panel", st)
	var col := VBoxContainer.new()
	card.add_child(col)
	var title := Label.new()
	title.text = "%s  ·  %d pt%s" % [s.name, s.cost, "" if int(s.cost) == 1 else "s"]
	title.add_theme_color_override("font_color", Hud.GOLD if not learned else Color("c8e8a8"))
	col.add_child(title)
	var blurb := Label.new()
	blurb.text = s.blurb % GameState.PLAYER_MODES_PRICE if key == "modes" else s.blurb
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.custom_minimum_size.x = 180
	blurb.modulate = Color(1, 1, 1, 0.8)
	col.add_child(blurb)
	var row := HBoxContainer.new()
	col.add_child(row)
	var b := Button.new()
	if learned:
		b.text = "Learned"
		b.disabled = true
	else:
		b.text = "Learn"
		b.disabled = not GameState.can_learn(key)
		var needs: String = s.needs
		if needs != "" and not GameState.has_skill(needs):
			b.tooltip_text = "Learn %s first." % CompanyData.SKILLS[needs].name
		elif GameState.skill_points() < int(s.cost):
			b.tooltip_text = "Not enough skill points."
		b.pressed.connect(func() -> void: GameState.learn_skill(key))
	row.add_child(b)
	if key == "modes" and not learned:
		var pay := Button.new()
		pay.text = "Pay $%d" % GameState.PLAYER_MODES_PRICE
		pay.disabled = not GameState.can_afford(GameState.PLAYER_MODES_PRICE)
		pay.pressed.connect(func() -> void: GameState.unlock_player_modes())
		row.add_child(pay)
	return card
