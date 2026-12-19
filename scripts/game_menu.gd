class_name GameMenu
extends ModalPanel
## The Game menu: save slots, load, a new game, settings, stats and
## achievements, difficulty, and back to the title screen.

signal save_requested
signal save_to_slot(slot: int)


func _ready() -> void:
	super._ready()
	build_frame("Game", "Your company saves to slot %d (Ctrl+S). It also autosaves every %d minutes of play, and when you quit." % [
		GameState.slot, roundi(GameState.AUTOSAVE_INTERVAL / 60.0)])
	refresh()


func refresh() -> void:
	super.refresh()
	var save := GameState.read_save()
	var when := "Not saved yet."
	if not save.is_empty():
		when = "Last saved %s  ·  %s" % [SlotsMenu._when(save), GameState.save_summary(save)]
	add_note(when).modulate = Color(1, 1, 1, 0.7)
	add_action("Save now (Ctrl+S).", "Save", true, func() -> void:
		save_requested.emit()
		refresh())
	add_action("Save a copy into another slot. This game saves there from then on.", "Save to slot...", true, func() -> void:
		var m := SlotsMenu.new("save")
		m.save_to.connect(func(n: int) -> void: save_to_slot.emit(n))
		add_sibling(m)
		close())
	add_action("Load a save or an autosave from any slot. Anything since your last save is lost.", "Load...", true,
		func() -> void:
			add_sibling(SlotsMenu.new("load"))
			close())
	add_action("Start a new company in a slot of your choice.", "New game...", true, func() -> void:
		add_sibling(NewGameMenu.new())
		close())
	add_heading("More")
	add_action("Deliveries, miles, money, hold-ups, and your achievements (%s)." % Settings.key_text("depot_stats"), "Stats", true, func() -> void:
		add_sibling(StatsMenu.new())
		close())
	add_action("Sound, screen and keys.", "Settings", true, func() -> void:
		add_sibling(SettingsMenu.new())
		close())
	if GameState.tutorial_step < 0:
		add_action("Go through the tutorial again, from the first step.", "Tutorial", true, func() -> void:
			GameState.tutorial_step = 0
			close())
	_settings()
	add_heading("Leave")
	add_action("Save and go back to the title screen.", "Main menu", true, func() -> void:
		save_requested.emit()
		GameState.quit_to_title())
	add_action("Save and quit to the desktop.", "Quit", true, func() -> void:
		save_requested.emit()
		get_tree().quit())


## Difficulty and hardcore mode. Saved with the game.
func _settings() -> void:
	add_heading("Difficulty")
	for key in DangerData.DIFFICULTY_ORDER:
		var d: Dictionary = DangerData.DIFFICULTIES[key]
		var current: bool = GameState.difficulty == key
		add_action("%s: %s" % [d.name, d.blurb], "Playing" if current else "Choose", not current, func() -> void:
			GameState.set_difficulty(key)
			refresh())
	var hc := CheckBox.new()
	hc.text = "Hardcore: no pausing (%s and Pause do nothing)" % Settings.key_text("depot_pause")
	hc.button_pressed = GameState.hardcore
	hc.toggled.connect(func(on: bool) -> void:
		GameState.set_hardcore(on)
		if on and Engine.time_scale == 0.0:
			game()._set_speed(1.0))
	_content.add_child(hc)
