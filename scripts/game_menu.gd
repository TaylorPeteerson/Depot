class_name GameMenu
extends ModalPanel
## Save, load and new game. Also shown at start-up when there's a save,
## as a "welcome back" screen.

signal save_requested

var start := false  ## Shown at start-up: offers Continue or a fresh start.


func _init(p_start := false) -> void:
	start = p_start


func _ready() -> void:
	super._ready()
	if start:
		build_frame("Welcome back to Depot", "Pick up where you left off, or start a new company.")
	else:
		build_frame("Game", "Your company is saved in one slot. It also autosaves every %d minutes and when you quit." % roundi(GameState.AUTOSAVE_INTERVAL / 60.0))
	refresh()


func refresh() -> void:
	super.refresh()
	var save := GameState.read_save()
	var when := "No save yet."
	if not save.is_empty():
		var st: Dictionary = save.get("state", {})
		when = "Saved %s  ·  $%d  ·  %d min played" % [str(save.get("saved_at", "?")).replace("T", " "),
			int(st.get("money", 0)), roundi(float(st.get("play_time", 0.0)) / 60.0)]
	add_note(when).modulate = Color(1, 1, 1, 0.7)
	if start:
		add_action("Continue your company.", "Continue", not save.is_empty(), func() -> void: GameState.load_game())
		add_action("Start over with one courier and an empty satchel. Your save is kept until the next save.",
			"New game", true, close)
		return
	add_action("Save now (Ctrl+S).", "Save", true, func() -> void:
		save_requested.emit()
		refresh())
	add_action("Go back to your last save. Anything since then is lost.", "Load", not save.is_empty(),
		func() -> void: GameState.load_game())
	add_action("Start over from scratch. Your save is kept until the next save or autosave.", "New game", true,
		func() -> void: GameState.new_game())
	_settings()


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
	hc.text = "Hardcore: no pausing (Space and Pause do nothing)"
	hc.button_pressed = GameState.hardcore
	hc.toggled.connect(func(on: bool) -> void:
		GameState.set_hardcore(on)
		if on and Engine.time_scale == 0.0:
			game()._set_speed(1.0))
	_content.add_child(hc)
