class_name ModalPanel
extends ColorRect
## Base for menus that dim the map and show a panel in the middle.
## Closes with the Close button, Esc, or a click outside the panel.

signal closed

var _content: VBoxContainer
## Set before _ready for long menus: the content scrolls inside a box this size.
## Every menu scrolls when it's taller than the screen, whatever this is.
var scroll_size := Vector2.ZERO
var _scroll: ScrollContainer
var _right: VBoxContainer
var _panel: PanelContainer
var _title := ""
## Where each menu was last dragged to, by title, so it opens there again.
static var _positions := {}


func _ready() -> void:
	add_to_group("menus")
	color = Color(0, 0, 0, 0.45)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_on_backdrop_input)
	GameState.money_changed.connect(_on_state_changed.unbind(1))
	GameState.gear_changed.connect(_on_state_changed)
	GameState.player_modes_changed.connect(_on_state_changed)


## Builds the dark panel with a title and Close button. Returns the row that
## holds everything, so subclasses can add a picture on the left.
func build_frame(title_text: String, subtitle: String) -> HBoxContainer:
	var panel := PanelContainer.new()
	_panel = panel
	_title = title_text
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.10, 0.08, 1.0)
	style.border_color = Color("8a7a5a")
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	panel.modulate.a = 0.0  # Shown once it's placed (next frame).
	add_child(panel)
	_place_panel.call_deferred()

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(400, 256)
	right.add_theme_constant_override("separation", 8)
	row.add_child(right)

	var header := HBoxContainer.new()
	right.add_child(header)
	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Hud.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.tooltip_text = "Drag to move"
	header.add_child(title)
	make_draggable(title, panel, func(pos: Vector2) -> void: _positions[_title] = pos)
	var close_button := Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(close)
	header.add_child(close_button)

	if subtitle != "":
		var flavor := Label.new()
		flavor.text = subtitle
		flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		flavor.modulate = Color(1, 1, 1, 0.7)
		right.add_child(flavor)
	right.add_child(HSeparator.new())

	_right = right
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 6)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size.x = scroll_size.x
	_scroll.add_child(_content)
	right.add_child(_scroll)
	_content.minimum_size_changed.connect(_fit_to_screen)
	panel.resized.connect(_keep_on_screen)
	get_viewport().size_changed.connect(_fit_to_screen)
	return row


## Grows the scroll box with the content, up to what fits on screen
## (or scroll_size, if set). The title and Close button stay in view.
func _fit_to_screen() -> void:
	if not is_instance_valid(_scroll) or not is_inside_tree():
		return
	var screen := get_viewport_rect().size
	var chrome := _right.get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	var room := screen.y - 36.0 - 48.0 - chrome  # Panel margins and border, and space around it.
	var want := _content.get_combined_minimum_size().y
	if scroll_size.y > 0.0:
		want = minf(want, scroll_size.y)
	_scroll.custom_minimum_size.y = clampf(want, 40.0, maxf(room, 120.0))
	_panel.reset_size()
	_keep_on_screen.call_deferred()


func _keep_on_screen() -> void:
	if not is_instance_valid(_panel) or _panel.modulate.a == 0.0:
		return
	var screen := get_viewport_rect().size
	_panel.position = _panel.position.clamp(Vector2(0, 8), (screen - _panel.size - Vector2(0, 8)).max(Vector2(0, 8)))


## Drag `handle` to move `target` around the screen. `moved` gets the new position.
static func make_draggable(handle: Control, target: Control, moved := Callable()) -> void:
	handle.mouse_filter = Control.MOUSE_FILTER_STOP
	handle.mouse_default_cursor_shape = Control.CURSOR_MOVE
	handle.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			var screen := target.get_viewport_rect().size
			target.position = (target.position + event.relative).clamp(Vector2(-target.size.x + 60, 0), screen - Vector2(60, 30))
			if moved.is_valid():
				moved.call(target.position))


func _place_panel() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_instance_valid(_panel):
		return
	_fit_to_screen()
	var screen := get_viewport_rect().size
	if _positions.has(_title):
		_panel.position = (_positions[_title] as Vector2).clamp(Vector2.ZERO, (screen - _panel.size).max(Vector2.ZERO))
	else:
		_panel.position = ((screen - _panel.size) / 2.0).max(Vector2.ZERO)
	_panel.modulate.a = 1.0


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.pressed and key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	closed.emit()
	queue_free()


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close()


## The main game node (couriers, horses, the wagon).
func game() -> Node:
	return get_tree().get_first_node_in_group("main")


func _on_state_changed() -> void:
	refresh()


## Rebuilds the content area. Override to fill it.
func refresh() -> void:
	for child in _content.get_children():
		child.queue_free()


# --- Helpers for subclasses -----------------------------------------------------

func add_note(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(l)
	return l


func add_heading(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", Hud.GOLD)
	_content.add_child(l)


## A row with a description on the left and a button on the right.
func add_action(text: String, button_text: String, enabled: bool, action: Callable, tooltip := "") -> Button:
	var row := HBoxContainer.new()
	var info := Label.new()
	info.text = text
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var button := Button.new()
	button.text = button_text
	button.custom_minimum_size = Vector2(130, 0)
	button.disabled = not enabled
	button.tooltip_text = tooltip
	if action.is_valid():
		button.pressed.connect(action)
	row.add_child(button)
	_content.add_child(row)
	return button
