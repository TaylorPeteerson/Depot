class_name Dangers
extends Node
## Milestone 7: moves the weather and the seasons along, starts and ends
## territory events (floods, rockslides, festivals, silver strikes), and
## brings posses back from bandit hideouts. Closed fords and passes are
## re-weighed on the map so couriers find another way.

var main: Node
var _tick := 0.0
var _event_timer := 0.0
var _last_season := ""
var _closures := ""


func _ready() -> void:
	GameState.update_weather()
	_last_season = GameState.season()
	_closures = _closure_key()
	main.town_map.apply_closures()


func _process(delta: float) -> void:
	_tick += delta
	if _tick < 1.0:
		return
	var step := _tick
	_tick = 0.0
	if GameState.update_weather():
		var info := GameState.weather_info()
		main.hud.show_hint(info.get("blurb", "The weather turned: %s." % str(info.name).to_lower()))
	if GameState.season() != _last_season:
		_last_season = GameState.season()
		main.hud.show_letter("%s has come" % _last_season, "%s\n\nThe Telegraph Office has the forecast." % DangerData.SEASON_BLURBS[_last_season])
	_update_events(step)
	_update_posses()
	var key := _closure_key()
	if key != _closures:
		_closures = key
		main.town_map.apply_closures()
		for c: Courier in main.couriers:
			if c.is_busy():
				c.set_mount(c.mount(), c.horse)  # Re-plan their paths.


func _closure_key() -> String:
	return "%s%s%s" % [GameState.is_closed("ford"), GameState.is_closed("pass"), GameState.is_closed("pass_wagon")]


# --- Territory events -------------------------------------------------------------

func _update_events(step: float) -> void:
	var ended := GameState.events.filter(func(e: Dictionary) -> bool: return GameState.play_time >= float(e.until))
	for e in ended:
		GameState.events.erase(e)
		match e.kind:
			"flood": main.hud.show_hint("The creek has gone down. The fords are passable again.")
			"rockslide": main.hud.show_hint("Road crews have cleared Granite Pass.")
			"festival": main.hud.show_hint("The festival in %s is over." % e.town)
			"gold_strike": main.hud.show_hint("The silver strike has petered out.")
		GameState.dangers_changed.emit()
	if not GameState.has_outskirts:
		return
	_event_timer += step
	if _event_timer < DangerData.EVENT_INTERVAL:
		return
	_event_timer = 0.0
	if randf() < DangerData.EVENT_CHANCE:
		start_event()


## Starts a random territory event (or the one named). Returns its kind, or "".
func start_event(kind := "") -> String:
	var options: Array = []
	for k in DangerData.EVENTS:
		if not GameState.event_on(k) and _event_open(str(DangerData.EVENTS[k].needs)):
			options.append(k)
	if kind == "":
		if options.is_empty():
			return ""
		kind = options.pick_random()
	elif not options.has(kind):
		return ""
	var data: Dictionary = DangerData.EVENTS[kind]
	var town := ""
	var hours := "%d hours" % roundi(float(data.time) / GameState.DAY_LENGTH * 24.0)
	var text := ""
	if kind == "festival":
		town = (main.town_map.known_towns().pick_random() as Dictionary).name
		text = data.text % [town, hours]
	else:
		text = data.text % hours
	GameState.events.append({"kind": kind, "town": town, "until": GameState.play_time + float(data.time)})
	GameState.dangers_changed.emit()
	GameState.add_news("%s%s." % [data.name, " in " + town if town != "" else ""], 7)
	main.hud.show_letter("News from the territory: %s" % data.name, text)
	if kind == "festival":
		main.order_board.spawn_festival(town)
	return kind


func _event_open(needs: String) -> bool:
	match needs:
		"outskirts": return GameState.has_outskirts
		"springs": return GameState.has_springs
		"territory": return GameState.has_territory
	return true


# --- Posses -------------------------------------------------------------------------

func _update_posses() -> void:
	for key in GameState.posses.keys():
		if GameState.play_time >= float(GameState.posses[key]):
			var bounty := GameState.finish_posse(key)
			main.hud.show_letter("The posse is back",
				"The posse rode out to the hideout and broke up %s. The bounty of $%d is yours.\n\n%s will be quiet for about 3 days, until some new outfit moves in." % [
					DangerData.gang_name(key), bounty, str(DangerData.GANGS[key].where).capitalize()])
