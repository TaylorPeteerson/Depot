class_name Hud
extends CanvasLayer
## Minimal UI: money, clock and speed (top left), menu buttons along the bottom,
## a movable orders window, your couriers (bottom right) and status and hints
## (bottom left, above the menu buttons).

signal order_selected(order: Order)
signal order_queued(order: Order)  ## Shift+click: give it straight to the selected courier.
signal speed_selected(speed: float)
signal courier_selected(courier: Courier)
signal courier_menu_requested(courier: Courier)
signal edit_finished
signal edit_cleared
signal view_toggled
signal contracts_requested
signal game_menu_requested
signal couriers_menu_requested
signal roads_requested
signal company_requested
signal camp_requested
signal paper_requested  ## Milestone 8: the morning newspaper.

const SPEEDS := [0.0, 1.0, 2.0, 4.0]
const SPEED_LABELS := ["Pause", "1x", "2x", "4x"]
const GOLD := Color("f2d27a")

var _money_label: Label
var _bank_label: Label
var _clock_label: Label
var _weather_label: Label
var _deliveries_label: Label
var _bag_label: Label
var _speed_buttons: Array[Button] = []
var _view_button: Button
var _roads_button: Button

var _orders_button: Button
var _contracts_button: Button
var _orders_drawer: PanelContainer
var _order_list: VBoxContainer
var _order_scroll: ScrollContainer
var _order_group := ButtonGroup.new()

var _status_label: Label
var _selected_label: Label
var _hint_label: Label
var _hint_until_ms := 0

var _courier_row: VBoxContainer
var _courier_group := ButtonGroup.new()

var _edit_bar: PanelContainer
var _edit_label: Label
var _edit_done: Button
var _edit_clear: Button

var _company_label: Label
var _camp_button: Button
var _letters: Array = []  ## Letters waiting to be read: [title, body].
var _toasts: Array = []  ## Achievement toasts waiting: [title, text].
var _toast: Control = null
var _letter: Control = null  ## The letter on screen now.


func _init() -> void:
	_order_group.allow_unpress = true


func _ready() -> void:
	add_to_group("hud")
	_build_top_bar()
	_build_orders()
	_build_bottom_bar()
	_build_menu_bar()
	_build_courier_bar()
	_build_edit_bar()
	GameState.money_changed.connect(_on_money_changed)
	GameState.bank_changed.connect(func() -> void: _on_money_changed(GameState.money))
	GameState.deliveries_changed.connect(_on_deliveries_changed)
	_on_money_changed(GameState.money)
	_on_deliveries_changed(GameState.total_deliveries())
	show_speed(1.0)


var _clock_night: Variant = null  ## Last night/day colour set on the clock.

func _process(_delta: float) -> void:
	# Hints fade out after a few real-time seconds, even when paused.
	var remaining := (_hint_until_ms - Time.get_ticks_msec()) / 1000.0
	_hint_label.modulate.a = clampf(remaining, 0.0, 1.0)
	_clock_label.text = GameState.clock_text()
	var night := GameState.is_night()
	if night != _clock_night:
		_clock_night = night
		_clock_label.add_theme_color_override("font_color", Color("9cb4e8") if night else Color("f4ead2"))


# --- Orders -------------------------------------------------------------------

func toggle_orders(open: Variant = null) -> void:
	_orders_drawer.visible = (not _orders_drawer.visible) if open == null else bool(open)


func orders_open() -> bool:
	return _orders_drawer.visible


## Rebuilds the orders list. `courier` is who the orders would go to.
func set_orders(orders: Array[Order], selected: Order, courier: Courier) -> void:
	_orders_button.text = "Orders (%d)" % orders.size()
	for child in _order_list.get_children():
		child.queue_free()
	if orders.is_empty():
		var empty := Label.new()
		empty.text = "No orders right now."
		empty.modulate = Color(1, 1, 1, 0.6)
		_order_list.add_child(empty)
		return
	var headers := 0
	for section in OrderBoard.SECTIONS:
		var in_section := orders.filter(func(o: Order) -> bool: return o.section == section)
		if not in_section.is_empty():
			headers += 1
			_add_order_section(section, in_section, selected, courier)
	# Grow with the list, up to a limit, then scroll.
	_order_scroll.custom_minimum_size.y = mini(orders.size() * 58 + headers * 28, 440)


func _add_order_section(title: String, orders: Array, selected: Order, courier: Courier) -> void:
	if orders.is_empty():
		return
	var header := Label.new()
	header.text = title
	header.add_theme_color_override("font_color", GOLD)
	_order_list.add_child(header)
	for order: Order in orders:
		var b := Button.new()
		b.text = "%s\n$%d  ·  %d %s" % [order.describe(), order.pay, order.space(), order.unit()]
		b.toggle_mode = true
		b.button_group = _order_group
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.button_pressed = order == selected
		b.focus_mode = Control.FOCUS_NONE
		var why := courier.why_cant_carry(order) if courier else ""
		if why != "":
			b.modulate = Color(1, 1, 1, 0.55)
			b.text += "  ·  " + why
		b.tooltip_text = "Click, then click where it goes on the map. Shift+click gives it straight to the selected courier."
		var tag := order.special_tag()
		if order.special == "rush":
			tag = "Rush: +$%d if delivered in %d s" % [order.rush_bonus(), maxi(0, ceili(order.time_left()))]
		if tag != "":
			b.text += "  ·  " + tag
			b.add_theme_color_override("font_color", Color("e8c890"))
		if order.is_valuable():
			b.add_theme_color_override("font_color", Color("f2d27a"))
		if order.is_telegram():
			var left := order.time_left()
			b.text += "  ·  %d s left" % maxi(0, ceili(left))
			if left < 20.0:
				b.add_theme_color_override("font_color", Color("e8a05a"))
		b.pressed.connect(func() -> void:
			if Input.is_key_pressed(KEY_SHIFT):
				b.set_pressed_no_signal(false)
				order_queued.emit(order)
			else:
				order_selected.emit(order))
		_order_list.add_child(b)


func set_selected_order(order: Order) -> void:
	if order:
		_selected_label.text = "Selected: %s. Click the %s on the map (Esc to cancel)." % [order.describe(), order.destination]
		if order.out_of_town:
			_selected_label.text += "\nIt's out of town: press M to see the map."
		for line: Node in get_tree().get_nodes_in_group("railroad"):
			if line.rail_problem(order, null) == "":
				_selected_label.text += "\nOr click the %s in its town to send it by %s (fee $%d)." % [
					"depot" if line.line == "rail" else "landing", line.vehicle(), line.fee(order)]
	_selected_label.visible = order != null


# --- Status, hints, letters -----------------------------------------------------

func set_status(text: String) -> void:
	_status_label.text = text


func show_hint(text: String) -> void:
	_hint_label.text = text
	_hint_until_ms = Time.get_ticks_msec() + 3500


## The Make camp button shows while the selected courier rides a horse.
func show_camp_button(on: bool) -> void:
	_camp_button.visible = on


func set_bag(gear: String, used: int, capacity: int, unit := "LS") -> void:
	_bag_label.text = "%s: %d/%d %s" % [gear, used, capacity, unit]


## Shows a letter the player receives, like the General Store asking for help.
## Letters wait their turn: only one is on screen at a time. Long ones scroll,
## and they always fit the screen with a close button at the top (or Esc).
func show_letter(title: String, body: String) -> void:
	Sound.play("letter")
	_letters.append([title, body])
	if _letter == null:
		_show_next_letter()


func _show_next_letter() -> void:
	if _letters.is_empty():
		_letter = null
		return
	var next: Array = _letters.pop_front()
	var title: String = next[0]
	var body: String = next[1]
	var screen := get_viewport().get_visible_rect().size
	var dim := ColorRect.new()
	_letter = dim
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var paper := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("efe4c4")
	style.border_color = Color("8a7a5a")
	style.set_border_width_all(2)
	style.set_content_margin_all(20)
	paper.add_theme_stylebox_override("panel", style)
	center.add_child(paper)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	paper.add_child(col)
	var header := HBoxContainer.new()
	col.add_child(header)
	var title_label := Label.new()
	title_label.text = title
	title_label.add_theme_font_size_override("font_size", 20)
	title_label.add_theme_color_override("font_color", Color("4a3520"))
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(title_label)
	var x := Button.new()
	x.text = "X"
	x.tooltip_text = "Close (Esc)"
	x.focus_mode = Control.FOCUS_NONE
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	x.pressed.connect(_close_letter)
	header.add_child(x)
	# The body scrolls when it's taller than the room on screen.
	var width := minf(520.0, screen.x - 80.0)
	var font := ThemeDB.fallback_font
	var font_size := ThemeDB.fallback_font_size
	var text_h := font.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, width - 16.0, font_size).y + 8.0
	var room := screen.y - 200.0  # Title, button and margins.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(width, minf(text_h, room))
	col.add_child(scroll)
	var body_label := Label.new()
	body_label.text = body
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_label.custom_minimum_size.x = width - 16.0
	body_label.add_theme_color_override("font_color", Color("3b2a1e"))
	scroll.add_child(body_label)
	var footer := HBoxContainer.new()
	col.add_child(footer)
	var more := Label.new()
	more.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	more.add_theme_color_override("font_color", Color("7a6a50"))
	if text_h > room:
		more.text = "Scroll for more"
	if not _letters.is_empty():
		more.text += ("  ·  " if more.text != "" else "") + "%d more letter%s" % [_letters.size(), "" if _letters.size() == 1 else "s"]
	footer.add_child(more)
	var ok := Button.new()
	ok.text = "Will do" if _letters.is_empty() else "Next letter"
	ok.pressed.connect(_close_letter)
	footer.add_child(ok)


## A small note at the top of the screen that fades by itself: achievements.
func show_toast(title: String, text: String) -> void:
	_toasts.append([title, text])
	if _toast == null:
		_show_next_toast()


func _show_next_toast() -> void:
	if _toasts.is_empty():
		_toast = null
		return
	var next: Array = _toasts.pop_front()
	var panel := PanelContainer.new()
	_toast = panel
	var style := _panel_style()
	style.border_color = GOLD
	style.set_border_width_all(2)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	var t := Label.new()
	t.text = "★ " + str(next[0])
	t.add_theme_color_override("font_color", GOLD)
	t.add_theme_font_size_override("font_size", 17)
	col.add_child(t)
	var body := Label.new()
	body.text = str(next[1])
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = 300
	col.add_child(body)
	panel.reset_size()
	var screen := get_viewport().get_visible_rect().size
	panel.position = Vector2((screen.x - panel.size.x) / 2.0, 52)
	panel.modulate.a = 0.0
	var tw := panel.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(panel, "modulate:a", 1.0, 0.25)
	tw.tween_interval(4.0)
	tw.tween_property(panel, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func() -> void:
		panel.queue_free()
		_show_next_toast())


func _close_letter() -> void:
	if _letter:
		_letter.queue_free()
		_letter = null
	_show_next_letter()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if _letter and key.pressed and not key.echo and key.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		_close_letter()


func show_speed(speed: float) -> void:
	for i in SPEEDS.size():
		_speed_buttons[i].button_pressed = is_equal_approx(SPEEDS[i], speed)


# --- Couriers -------------------------------------------------------------------

func set_couriers(couriers: Array[Courier], selected: Courier) -> void:
	for child in _courier_row.get_children():
		child.queue_free()
	# Grouped by office (home first, then each branch), at most 3 to a row.
	var offices: Array[String] = [""]
	for c in couriers:
		if not offices.has(c.branch):
			offices.append(c.branch)
	for office in offices:
		var group := couriers.filter(func(c: Courier) -> bool: return c.branch == office)
		if group.is_empty():
			continue
		if offices.size() > 1:
			var label := Label.new()
			label.text = TownMap.HOME_NAME if office == "" else office + " branch"
			label.add_theme_font_size_override("font_size", 12)
			label.modulate = Color(1, 1, 1, 0.65)
			_courier_row.add_child(label)
		var row: HBoxContainer = null
		for i in group.size():
			if i % 3 == 0:
				row = HBoxContainer.new()
				_courier_row.add_child(row)
			_courier_buttons(row, group[i], selected)


func _courier_buttons(row: HBoxContainer, c: Courier, selected: Courier) -> void:
	var pick := Button.new()
	pick.text = c.courier_name
	pick.toggle_mode = true
	pick.button_group = _courier_group
	pick.button_pressed = c == selected
	pick.focus_mode = Control.FOCUS_NONE
	var t := CompanyData.trait_name(c.trait_key)
	pick.tooltip_text = "Orders you pick go to this courier." + ("\nTrait: %s. %s" % [t, CompanyData.TRAITS[c.trait_key].blurb] if t != "" else "")
	pick.add_theme_color_override("font_color", c.coat().lightened(0.5))
	pick.add_theme_color_override("font_pressed_color", c.coat().lightened(0.7))
	pick.pressed.connect(func() -> void: courier_selected.emit(c))
	row.add_child(pick)
	var menu := Button.new()
	menu.text = "..."
	menu.focus_mode = Control.FOCUS_NONE
	menu.tooltip_text = "Courier menu"
	menu.pressed.connect(func() -> void: courier_menu_requested.emit(c))
	row.add_child(menu)


# --- Town and outskirts views ---------------------------------------------------

func show_view_button() -> void:
	_view_button.visible = true


func show_contracts_button() -> void:
	_contracts_button.visible = true


func show_roads_button() -> void:
	_roads_button.visible = true


## Called when the camera moves between the town and outskirts views.
func set_view(outskirts: bool) -> void:
	var far_name := "Territory" if GameState.has_territory else "Outskirts"
	_view_button.text = "Town" if outskirts else far_name
	_view_button.tooltip_text = "Back to the town (M)" if outskirts else "See the land around town (M)"
	if GameState.has_territory and not outskirts:
		_view_button.tooltip_text = "See the whole territory (M)"


func show_edit_bar(text: String, done_text := "Done", clear_text := "Clear") -> void:
	_edit_label.text = text
	_edit_done.text = done_text
	_edit_clear.text = clear_text
	_edit_bar.visible = true


func hide_edit_bar() -> void:
	_edit_bar.visible = false


# --- Layout -----------------------------------------------------------------

func _panel_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.12, 0.09, 0.07, 0.9)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(8)
	return s


func _build_top_bar() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.position = Vector2(8, 8)
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)

	_company_label = Label.new()
	_company_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_company_label.tooltip_text = "Your company. Rename it and pick its colours in the Company menu (P)."
	_company_label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(_company_label)
	_update_company()
	GameState.company_changed.connect(_update_company)

	_money_label = Label.new()
	_money_label.add_theme_font_size_override("font_size", 22)
	_money_label.add_theme_color_override("font_color", GOLD)
	_money_label.tooltip_text = "Cash on hand. You can carry up to $%d, and bandits can steal it outside town." % GameState.MAX_CASH
	_money_label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(_money_label)

	_bank_label = Label.new()
	_bank_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bank_label.add_theme_color_override("font_color", Color("b8c8a0"))
	row.add_child(_bank_label)

	_clock_label = Label.new()
	_clock_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_clock_label)

	_weather_label = Label.new()
	_weather_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_weather_label.add_theme_color_override("font_color", Color("c8d8e8"))
	_weather_label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(_weather_label)
	GameState.weather_changed.connect(_update_weather)
	GameState.dangers_changed.connect(_update_weather)
	_update_weather()

	_deliveries_label = Label.new()
	_deliveries_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_deliveries_label)

	var speed_group := ButtonGroup.new()
	for i in SPEEDS.size():
		var b := Button.new()
		b.text = SPEED_LABELS[i]
		b.toggle_mode = true
		b.button_group = speed_group
		b.focus_mode = Control.FOCUS_NONE
		var s: float = SPEEDS[i]
		b.pressed.connect(func() -> void: speed_selected.emit(s))
		row.add_child(b)
		_speed_buttons.append(b)



## Season and weather, with what they do in the tooltip.
func _update_weather() -> void:
	var info := GameState.weather_info()
	var text := "%s  ·  %s" % [GameState.season(), info.name]
	if GameState.hardcore:
		text += "  ·  Hardcore"
	_weather_label.text = text
	var tip: String = DangerData.SEASON_BLURBS[GameState.season()] + "\n" + str(info.get("blurb", "Good travelling weather."))
	for e in GameState.events:
		tip += "\n" + str(DangerData.EVENTS[e.kind].name) + (" in " + str(e.town) if e.town != "" else "")
	tip += "\nForecast at the Telegraph Office."
	_weather_label.tooltip_text = tip


## Menu buttons along the bottom of the screen.
func _update_company() -> void:
	_company_label.text = GameState.company_name
	_company_label.add_theme_color_override("font_color", GameState.company_paint().lightened(0.55))


func _build_menu_bar() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.offset_left = 8
	panel.offset_bottom = -8
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)

	_orders_button = _menu_button(row, "Orders", "The orders list (%s)" % Settings.key_text("depot_orders"), toggle_orders)
	_menu_button(row, "Couriers", "Everyone in the company: horses, the wagon, modes and contracts (%s)" % Settings.key_text("depot_couriers"), func() -> void: couriers_menu_requested.emit())
	_contracts_button = _menu_button(row, "Contracts", "Standing deals that repeat (%s)" % Settings.key_text("depot_contracts"), func() -> void: contracts_requested.emit())
	_contracts_button.visible = GameState.has_outskirts
	_view_button = _menu_button(row, "Outskirts", "", func() -> void: view_toggled.emit())
	_view_button.visible = GameState.has_outskirts
	set_view(false)
	_roads_button = _menu_button(row, "Roads", "Build roads across the territory (%s)" % Settings.key_text("depot_roads"), func() -> void: roads_requested.emit())
	_roads_button.visible = GameState.has_territory
	_menu_button(row, "Company", "Your company: name and colours, reputation, land, branches, the ledger and your skills (%s)" % Settings.key_text("depot_company"), func() -> void: company_requested.emit())
	_menu_button(row, "Paper", "%s: news of your company, the rivals and the territory (%s)" % [RailData.PAPER_NAME, Settings.key_text("depot_paper")], func() -> void: paper_requested.emit())
	_menu_button(row, "Game", "Save slots, settings, stats and achievements, the main menu (Ctrl+S saves)", func() -> void: game_menu_requested.emit())


func _menu_button(row: HBoxContainer, text: String, tooltip: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tooltip
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(84, 34)
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(action)
	row.add_child(b)
	return b


## The orders list: a window you can drag around by its title.
func _build_orders() -> void:
	_orders_drawer = PanelContainer.new()
	_orders_drawer.add_theme_stylebox_override("panel", _panel_style())
	_orders_drawer.visible = false
	_orders_drawer.position = Vector2(1280 - 438, 64)  # Below the top bar.
	add_child(_orders_drawer)
	var col := VBoxContainer.new()
	_orders_drawer.add_child(col)
	var header := HBoxContainer.new()
	col.add_child(header)
	var title := Label.new()
	title.text = "Orders"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.tooltip_text = "Drag to move"
	header.add_child(title)
	ModalPanel.make_draggable(title, _orders_drawer)
	var close := Button.new()
	close.text = "x"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func() -> void: toggle_orders(false))
	header.add_child(close)
	var help := Label.new()
	help.text = "Pick an order, then click where it goes on the map.\nShift+click an order to give it straight to the selected courier."
	help.add_theme_font_size_override("font_size", 12)
	help.modulate = Color(1, 1, 1, 0.7)
	col.add_child(help)
	var scroll := ScrollContainer.new()
	_order_scroll = scroll
	scroll.custom_minimum_size = Vector2(410, 40)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_order_list = VBoxContainer.new()
	_order_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_order_list)
	# Start at the top right of whatever size the window is.
	(func() -> void: _orders_drawer.position.x = get_viewport().get_visible_rect().size.x - 438).call_deferred()


func _build_bottom_bar() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.offset_left = 8
	panel.offset_bottom = -58  # Above the menu buttons.
	panel.offset_top = -114
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	var bag_row := HBoxContainer.new()
	col.add_child(bag_row)
	_bag_label = Label.new()
	_bag_label.add_theme_color_override("font_color", Color("d8c8a8"))
	bag_row.add_child(_bag_label)
	_camp_button = Button.new()
	_camp_button.text = "Make camp (%s)" % Settings.key_text("depot_camp")
	_camp_button.tooltip_text = "Ride off the trail and make camp to rest and feed the horse."
	_camp_button.focus_mode = Control.FOCUS_NONE
	_camp_button.add_theme_font_size_override("font_size", 13)
	_camp_button.visible = false
	_camp_button.pressed.connect(func() -> void: camp_requested.emit())
	bag_row.add_child(_camp_button)
	_status_label = Label.new()
	col.add_child(_status_label)
	_selected_label = Label.new()
	_selected_label.add_theme_color_override("font_color", Color("9cc4d8"))
	_selected_label.visible = false
	col.add_child(_selected_label)
	_hint_label = Label.new()
	_hint_label.add_theme_color_override("font_color", GOLD)
	col.add_child(_hint_label)


func _build_courier_bar() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	panel.offset_right = -8
	panel.offset_bottom = -8
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	var title := Label.new()
	title.text = "Couriers"
	title.add_theme_color_override("font_color", GOLD)
	col.add_child(title)
	_courier_row = VBoxContainer.new()
	_courier_row.add_theme_constant_override("separation", 2)
	col.add_child(_courier_row)


func _build_edit_bar() -> void:
	_edit_bar = PanelContainer.new()
	_edit_bar.add_theme_stylebox_override("panel", _panel_style())
	_edit_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_edit_bar.offset_top = 64
	_edit_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_edit_bar.visible = false
	add_child(_edit_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_edit_bar.add_child(row)
	_edit_label = Label.new()
	row.add_child(_edit_label)
	var clear := Button.new()
	_edit_clear = clear
	clear.text = "Clear"
	clear.pressed.connect(func() -> void: edit_cleared.emit())
	row.add_child(clear)
	var done := Button.new()
	_edit_done = done
	done.text = "Done"
	done.pressed.connect(func() -> void: edit_finished.emit())
	row.add_child(done)


func _on_money_changed(amount: int) -> void:
	_money_label.text = "$%d" % amount
	var full := amount >= GameState.MAX_CASH
	_money_label.add_theme_color_override("font_color", Color("e06a5a") if amount < 0 else (Color("e8a05a") if full else GOLD))
	var bank := ""
	if GameState.has_bank_account:
		bank = "Bank $%d" % GameState.bank_balance
	if GameState.loan_owed > 0:
		bank += "%sLoan $%d" % ["  ·  " if bank != "" else "", GameState.loan_owed]
	_bank_label.text = bank
	_bank_label.visible = bank != ""


func _on_deliveries_changed(total: int) -> void:
	_deliveries_label.text = "Delivered: %d" % total
