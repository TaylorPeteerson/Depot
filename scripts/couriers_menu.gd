class_name CouriersMenu
extends ModalPanel
## Everyone in the company on one page: how each courier gets around (on
## foot, a horse, the wagon), how they work (mode), and which contracts
## they always take. "Settings" opens a courier's own menu for routes and areas.

signal settings_requested(courier: Courier)

var board: ContractBoard


func _init(p_board: ContractBoard) -> void:
	board = p_board
	scroll_size = Vector2(640, 460)


func _ready() -> void:
	super._ready()
	build_frame("Couriers", "Your whole company. Pick how each courier gets around and works, and who takes each contract. Click the map with a courier selected to send them somewhere.")
	refresh()


## Money and gear change all the time; only rebuild after our own changes,
## so a dropdown isn't closed while you're using it.
func _on_state_changed() -> void:
	pass


func refresh() -> void:
	super.refresh()
	var main := game()
	for c: Courier in main.couriers:
		_courier_block(main, c)
		_content.add_child(HSeparator.new())
	_contracts(main)


func _courier_block(main: Node, c: Courier) -> void:
	var head := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = c.courier_name
	if c.trait_key != "":
		name_label.text += "  ·  " + CompanyData.trait_name(c.trait_key)
		name_label.tooltip_text = CompanyData.TRAITS[c.trait_key].blurb
		name_label.mouse_filter = Control.MOUSE_FILTER_PASS
	if c.branch != "":
		name_label.text += "  ·  %s branch" % c.branch
	name_label.add_theme_color_override("font_color", Hud.GOLD)
	name_label.add_theme_font_size_override("font_size", 18)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	var settings := Button.new()
	settings.text = "Routes and settings"
	settings.pressed.connect(func() -> void:
		settings_requested.emit(c)
		close())
	head.add_child(settings)
	_content.add_child(head)
	var note := c.status_text()
	if not c.is_player:
		note += "\nPurse: $%d from today's deliveries (goes to your strongbox at 8 PM)." % c.cash
	add_note(note).modulate = Color(1, 1, 1, 0.7)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_content.add_child(row)

	# Gets around: on foot, a horse or the wagon.
	var gear := OptionButton.new()
	gear.fit_to_longest_item = false
	gear.custom_minimum_size.x = 280
	var options: Array = [["", -1]]
	gear.add_item("On foot")
	for i in GameState.horses.size():
		var rider: Courier = main.horse_rider(i)
		var who := "" if rider == null or rider == c else "  (with %s)" % rider.courier_name
		gear.add_item("Horse: %s%s" % [GameState.horses[i].name, who])
		options.append(["horse", i])
	if GameState.has_wagon:
		var driver: Courier = main.wagon_driver()
		var who := "" if driver == null or driver == c else "  (with %s)" % driver.courier_name
		gear.add_item("%s%s" % [GameState.wagon_name(), who])
		options.append(["wagon", -1])
	for i in options.size():
		var o: Array = options[i]
		if o[0] == c.mount() and (o[0] != "horse" or o[1] == c.horse):
			gear.select(i)
	gear.disabled = options.size() == 1
	gear.tooltip_text = "Buy horses at the Stable and the wagon at the Blacksmith." if options.size() == 1 else "Taking a horse or the wagon from someone puts them back on foot."
	gear.item_selected.connect(func(index: int) -> void:
		var pick: Array = options[index]
		var problem: String = main.mount_problem(c, pick[0], pick[1])
		if problem != "":
			get_tree().call_group("hud", "show_hint", problem)
		else:
			main.set_mount(c, pick[0], pick[1])
		refresh())
	row.add_child(gear)

	# How they work.
	var mode := OptionButton.new()
	var locked := c.is_player and not GameState.player_modes_unlocked
	for m in Courier.Mode.values():
		mode.add_item(Courier.MODE_NAMES[m])
		mode.set_item_disabled(m, (locked and m != Courier.Mode.MANUAL) or (m == Courier.Mode.SCHEDULE and not GameState.has_territory))
	mode.select(c.mode)
	mode.tooltip_text = "Unlock modes for your own courier in Routes and settings." if locked else CourierMenu.MODE_HELP[c.mode]
	mode.item_selected.connect(func(index: int) -> void:
		c.set_mode(index as Courier.Mode)
		main._show_overlays_for(c)
		refresh())
	row.add_child(mode)


func _contracts(main: Node) -> void:
	add_heading("Contracts")
	var active := board.active_contracts()
	if active.is_empty():
		add_note("No contracts running. Sign some in the Contracts menu (C).").modulate = Color(1, 1, 1, 0.6)
		return
	add_note("Give a contract to a courier and its shipments go straight to them. Others working on their own leave those alone.").modulate = Color(1, 1, 1, 0.7)
	for k in active:
		var row := HBoxContainer.new()
		var info := Label.new()
		info.text = "%s\n%s" % [k.title, k.progress_text()]
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var pick := OptionButton.new()
		pick.custom_minimum_size.x = 160
		pick.add_item("Anyone")
		var names: Array = [""]
		for c: Courier in main.couriers:
			pick.add_item(c.courier_name)
			names.append(c.courier_name)
		pick.select(maxi(0, names.find(k.courier)))
		pick.item_selected.connect(func(index: int) -> void:
			k.courier = names[index]
			board.try_assign(k)
			refresh())
		row.add_child(pick)
		_content.add_child(row)
