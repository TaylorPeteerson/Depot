class_name NewGameMenu
extends ModalPanel
## Milestone 10: starting a new company. Pick a slot, a name, the difficulty,
## a challenge (or free play) and whether to have the tutorial.

var _slot := 1
var _difficulty := "normal"
var _challenge := "free"
var _hardcore := false
var _tutorial := true
var _name_edit: LineEdit
var _company := ""


func _ready() -> void:
	super._ready()
	scroll_size = Vector2(560, 560)
	_tutorial = Settings.tutorial_default
	_company = CompanyData.DEFAULT_NAME
	# The first empty slot, or slot 1.
	for n in range(GameState.SLOTS, 0, -1):
		if not GameState.has_save(n) and not GameState.has_save(n, true):
			_slot = n
	build_frame("New game", "One courier, a starting satchel and a town that needs its mail.")
	refresh()


func refresh() -> void:
	super.refresh()
	add_heading("Company name")
	_name_edit = LineEdit.new()
	_name_edit.text = _company
	_name_edit.max_length = 28
	_name_edit.placeholder_text = CompanyData.DEFAULT_NAME
	_name_edit.text_changed.connect(func(t: String) -> void: _company = t)
	_content.add_child(_name_edit)

	add_heading("Save slot")
	var slots := HBoxContainer.new()
	var group := ButtonGroup.new()
	for n in range(1, GameState.SLOTS + 1):
		var b := Button.new()
		var used := GameState.has_save(n) or GameState.has_save(n, true)
		b.text = "Slot %d%s" % [n, " (in use)" if used else " (empty)"]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = n == _slot
		b.tooltip_text = GameState.save_summary(GameState.read_save(n)) if used else "Empty"
		b.pressed.connect(func() -> void:
			_slot = n
			refresh())
		slots.add_child(b)
	_content.add_child(slots)
	if GameState.has_save(_slot) or GameState.has_save(_slot, true):
		add_note("Slot %d holds %s. Starting here replaces it." % [_slot, GameState.save_summary(GameState.read_save(_slot) if GameState.has_save(_slot) else GameState.read_save(_slot, true))]).add_theme_color_override("font_color", Color("e0a080"))

	add_heading("Challenge")
	var cgroup := ButtonGroup.new()
	for key in ProgressData.CHALLENGE_ORDER:
		var c: Dictionary = ProgressData.CHALLENGES[key]
		var cb := CheckBox.new()
		cb.button_group = cgroup
		cb.text = "%s: %s" % [c.name, c.blurb]
		cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cb.custom_minimum_size.x = 500
		cb.button_pressed = key == _challenge
		cb.pressed.connect(func() -> void: _challenge = key)
		_content.add_child(cb)
	add_note("A year is 16 days (four seasons of four). The game starts in spring %d." % ProgressData.START_YEAR).modulate = Color(1, 1, 1, 0.6)

	add_heading("Difficulty")
	var dgroup := ButtonGroup.new()
	for key in DangerData.DIFFICULTY_ORDER:
		var d: Dictionary = DangerData.DIFFICULTIES[key]
		var db := CheckBox.new()
		db.button_group = dgroup
		db.text = "%s: %s" % [d.name, d.blurb]
		db.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		db.custom_minimum_size.x = 500
		db.button_pressed = key == _difficulty
		db.pressed.connect(func() -> void: _difficulty = key)
		_content.add_child(db)
	var hc := CheckBox.new()
	hc.text = "Hardcore: no pausing"
	hc.button_pressed = _hardcore
	hc.toggled.connect(func(on: bool) -> void: _hardcore = on)
	_content.add_child(hc)

	add_heading("Tutorial")
	var tut := CheckBox.new()
	tut.text = "Show the tutorial: one step at a time, at the top left. You can skip it any time."
	tut.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tut.custom_minimum_size.x = 500
	tut.button_pressed = _tutorial
	tut.toggled.connect(func(on: bool) -> void: _tutorial = on)
	_content.add_child(tut)

	_content.add_child(HSeparator.new())
	var start := add_action("Difficulty and hardcore can be changed later in the Game menu. The challenge can't.", "Start", true, _start)
	start.add_theme_font_size_override("font_size", 18)


func _start() -> void:
	Settings.set_value("tutorial_default", _tutorial)
	GameState.new_game({"slot": _slot, "company": _company, "difficulty": _difficulty,
		"hardcore": _hardcore, "challenge": _challenge, "tutorial": _tutorial})
