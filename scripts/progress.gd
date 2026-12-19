class_name Progress
extends Node
## Milestone 10: the tutorial panel, the challenge goal, achievements and the
## year's marks for the year-end paper. A child of Main; checks once a second.

var main: Node
var _next_check_ms := 0
var _last_ms := 0
var _step_time := 0.0  ## Seconds on the current tutorial step.
var _noted := {}  ## Things the player did this session: "building", "save", "speed".
var _first_check := true

var _panel: PanelContainer
var _tut_box: VBoxContainer
var _tut_title: Label
var _tut_text: Label
var _goal_label: Label


func _ready() -> void:
	_build_panel()
	if GameState.year_marks.is_empty():
		GameState.year_marks = marks()
	_refresh_panel()


## Something the tutorial watches for happened: "building", "save", "speed".
func note(what: String) -> void:
	_noted[what] = true


## Checks in real time, once a second, even while paused.
func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _last_ms > 0:
		_step_time += (now - _last_ms) / 1000.0
	_last_ms = now
	if now < _next_check_ms:
		return
	_next_check_ms = now + 1000
	_check_tutorial()
	_check_challenge()
	_check_achievements()
	_refresh_panel()


# --- Tutorial ----------------------------------------------------------------------

func tutorial_on() -> bool:
	return GameState.tutorial_step >= 0 and GameState.tutorial_step < ProgressData.TUTORIAL.size()


func _check_tutorial() -> void:
	while tutorial_on() and _step_done(ProgressData.TUTORIAL[GameState.tutorial_step].key):
		GameState.tutorial_step += 1
		_step_time = 0.0
		if not tutorial_on():
			GameState.tutorial_step = -1
			main.hud.show_hint("Tutorial finished. Turn it on for new games in Settings.")
		else:
			Sound.play("coin", -6.0)


func _step_done(key: String) -> bool:
	var player: Courier = main.player_courier
	match key:
		"orders": return main.hud.orders_open() or GameState.total_deliveries() > 0
		"pick": return not player.assigned.is_empty() or not player.carried.is_empty() or GameState.total_deliveries() > 0
		"deliver": return GameState.total_deliveries() > 0
		"speed": return _noted.has("speed") or GameState.total_deliveries() >= 4
		"building": return _noted.has("building")
		"letters": return GameState.has_parcels
		"parcel": return GameState.parcels_delivered > 0
		"company": return GameState.company_name != CompanyData.DEFAULT_NAME or _step_time > 40.0
		"hire": return GameState.hired_count > 0 or GameState.stat("hired") > 0
		"save": return _noted.has("save") or _step_time > 30.0
	return true


func skip_tutorial() -> void:
	GameState.tutorial_step = -1
	_refresh_panel()


func _tutorial_text() -> String:
	var step: Dictionary = ProgressData.TUTORIAL[GameState.tutorial_step]
	var text: String = step.text
	if step.key == "letters":
		text = text % mini(GameState.mail_delivered, GameState.MAIL_DELIVERIES_TO_UNLOCK_PARCELS)
	# Show the player's own keys.
	for pair in [["press O", "depot_orders"], ["press P", "depot_company"], ["Press 2 or 3", "depot_speed2"]]:
		if text.contains(pair[0]):
			var keys := Settings.key_text(pair[1])
			if pair[1] == "depot_speed2":
				text = text.replace(pair[0], "Press %s or %s" % [keys, Settings.key_text("depot_speed3")])
				text = text.replace("Space to pause", "%s to pause" % Settings.key_text("depot_pause"))
			else:
				text = text.replace(pair[0], "press " + keys)
	return text


# --- Challenge ---------------------------------------------------------------------

func challenge() -> Dictionary:
	return ProgressData.CHALLENGES.get(GameState.challenge, ProgressData.CHALLENGES.free)


## [done, needed] toward the challenge goal.
func challenge_progress() -> Array:
	match GameState.challenge:
		"fortune": return [GameState.total_funds(), int(challenge().goal)]
		"coast": return [GameState.imports_delivered if GameState.has_coast else 0, int(challenge().goal)]
		"wires":
			var towns: Array = main.town_map.towns()
			var n := 0
			for t in towns:
				if t.name != TownMap.HOME_NAME and GameState.is_wired(t.name):
					n += 1
			return [n, towns.size() - 1]
		"government": return [GameState.gov_done.size(), RiverData.GOV_CONTRACTS.size()]
	return [0, 0]


func challenge_text() -> String:
	var c := challenge()
	if GameState.challenge == "free":
		return ""
	var p := challenge_progress()
	var amount := ""
	match GameState.challenge:
		"fortune": amount = "$%d of $%d" % [p[0], p[1]]
		"coast": amount = ("%d of %d imports" % [p[0], p[1]]) if GameState.has_coast else "the coast isn't open yet"
		"wires": amount = "%d of %d towns wired" % [p[0], p[1]]
		"government": amount = "%d of %d contracts" % [p[0], p[1]]
	match GameState.challenge_state:
		"won": return "%s: done!" % c.name
		"failed": return "%s: missed (%s). Free play now." % [c.name, amount]
	var days_left := ProgressData.last_day_of(int(c.by)) - GameState.day + 1
	return "Goal, %s: %s. By the end of %d (%d day%s left)." % [c.name, amount, int(c.by), days_left, "" if days_left == 1 else "s"]


func _check_challenge() -> void:
	if GameState.challenge == "free" or GameState.challenge_state != "":
		return
	var c := challenge()
	var p := challenge_progress()
	if int(p[0]) >= int(p[1]) and int(p[1]) > 0:
		GameState.challenge_state = "won"
		Sound.play("unlock")
		main.hud.show_letter("Challenge met: %s" % c.name,
			"You did it, with %d day%s to spare before the end of %d. %s\n\nThe territory will be talking about %s for years. Keep playing as long as you like." % [
				ProgressData.last_day_of(int(c.by)) - GameState.day + 1, "" if ProgressData.last_day_of(int(c.by)) - GameState.day == 0 else "s",
				int(c.by), c.blurb, GameState.company_name])
		GameState.add_news("%s meets its great goal: %s" % [GameState.company_name, str(c.blurb).to_lower()], 9)
	elif GameState.day > ProgressData.last_day_of(int(c.by)):
		GameState.challenge_state = "failed"
		main.hud.show_letter("The deadline has passed",
			"The end of %d came and went, and the goal wasn't met: %s\n\nThe company carries on. You're in free play from here." % [int(c.by), c.blurb])


# --- Achievements ------------------------------------------------------------------

func _earned(key: String) -> bool:
	var gs := GameState
	match key:
		"first_delivery": return gs.total_deliveries() > 0
		"parcels": return gs.has_parcels
		"hundred": return gs.total_deliveries() >= 100
		"five_hundred": return gs.total_deliveries() >= 500
		"first_hire": return gs.hired_count > 0 or gs.stat("hired") > 0
		"first_horse": return not gs.horses.is_empty()
		"first_wagon": return gs.has_wagon
		"outskirts": return gs.has_outskirts
		"springs": return gs.has_springs
		"bank": return gs.has_bank_account
		"four_figures": return gs.total_funds() >= 1000
		"fortune": return gs.total_funds() >= 10000
		"territory": return gs.has_territory
		"road": return not gs.built_roads.is_empty()
		"branch": return not gs.branches.is_empty()
		"skill": return gs.skills.size() > (1 if gs.bought_modes_with_cash else 0)
		"favourite":
			for t in gs.reputation:
				if gs.rep(t) >= 80.0:
					return true
			return false
		"held_up": return gs.stat("held_up") > 0
		"posse": return gs.stat("posses") > 0
		"railroad": return gs.has_railroad
		"by_rail": return gs.rail_sent > 0
		"buyout":
			for r in gs.rivals.values():
				if not (r.get("bought", []) as Array).is_empty():
					return true
			return false
		"coast": return gs.has_coast
		"by_boat": return gs.river_sent > 0
		"wire": return gs.wired_count() > 0
		"bridge":
			for k in gs.bridges:
				if gs.is_bridged(k):
					return true
			return false
		"hq": return gs.hq_built() >= RiverData.HQ_LEVELS.size()
		"government": return not gs.gov_done.is_empty()
		"new_year": return gs.year() > ProgressData.START_YEAR
		"challenge": return gs.challenge_state == "won"
	return false


func _check_achievements() -> void:
	var new: Array = []
	for key in ProgressData.ACHIEVEMENT_ORDER:
		if not GameState.achievements.has(key) and _earned(key):
			GameState.achievements.append(key)
			Settings.earn_achievement(key)
			new.append(key)
	if new.is_empty():
		_first_check = false
		return
	if _first_check and new.size() > 2:
		# A game from before achievements: one toast for the lot.
		main.hud.show_toast("%d achievements" % new.size(), "Earned for what your company has already done. See them all under Game > Stats (%s)." % Settings.key_text("depot_stats"))
	else:
		for key in new:
			var a: Dictionary = ProgressData.ACHIEVEMENTS[key]
			main.hud.show_toast("Achievement: " + str(a.name), str(a.text))
	_first_check = false
	Sound.play("chime")


# --- The year's marks ----------------------------------------------------------------

## Running totals, saved at each new year so the paper can tell the year's story.
func marks() -> Dictionary:
	return {"year": GameState.year(), "deliveries": GameState.total_deliveries(),
		"earned": GameState.stat("earned"), "spent": GameState.stat("spent"),
		"held_up": GameState.stat("held_up"), "robbed_loss": GameState.stat("robbed_loss"),
		"miles": roundi(GameState.miles_traveled()), "rail_sent": GameState.rail_sent,
		"river_sent": GameState.river_sent, "towns": main.town_map.known_towns().size(),
		"achievements": GameState.achievements.size(), "posses": GameState.stat("posses"),
		"hired": GameState.stat("hired")}


# --- The panel at the top left ---------------------------------------------------------

func _build_panel() -> void:
	_panel = PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.12, 0.09, 0.07, 0.9)
	s.border_color = Color("8a7a5a")
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(8)
	_panel.add_theme_stylebox_override("panel", s)
	_panel.position = Vector2(8, 58)
	_panel.custom_minimum_size.x = 360
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	main.hud.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	_panel.add_child(col)
	_goal_label = Label.new()
	_goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal_label.custom_minimum_size.x = 344
	_goal_label.add_theme_color_override("font_color", Color("b8e0a0"))
	_goal_label.add_theme_font_size_override("font_size", 13)
	col.add_child(_goal_label)
	_tut_box = VBoxContainer.new()
	col.add_child(_tut_box)
	var head := HBoxContainer.new()
	_tut_box.add_child(head)
	_tut_title = Label.new()
	_tut_title.add_theme_color_override("font_color", Hud.GOLD)
	_tut_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_tut_title)
	var skip := Button.new()
	skip.text = "Skip tutorial"
	skip.focus_mode = Control.FOCUS_NONE
	skip.add_theme_font_size_override("font_size", 12)
	skip.pressed.connect(skip_tutorial)
	head.add_child(skip)
	_tut_text = Label.new()
	_tut_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tut_text.custom_minimum_size.x = 344
	_tut_box.add_child(_tut_text)
	ModalPanel.make_draggable(_tut_title, _panel)


func _refresh_panel() -> void:
	var goal := challenge_text()
	_goal_label.text = goal
	_goal_label.visible = goal != ""
	var on := tutorial_on()
	_tut_box.visible = on
	if on:
		_tut_title.text = "Tutorial  ·  step %d of %d" % [GameState.tutorial_step + 1, ProgressData.TUTORIAL.size()]
		_tut_text.text = _tutorial_text()
	_panel.visible = on or goal != ""
	_panel.reset_size()
