class_name Newspaper
extends Node
## Milestone 8: the morning paper. Things that happen during the day are noted
## with GameState.add_news(); each new day the Gazette prints them, with a
## report on your company, the rivals, the railroad and the weather.

var main: Node


func _ready() -> void:
	if GameState.last_paper_day == 0:
		GameState.last_paper_day = GameState.day


func _process(_delta: float) -> void:
	if GameState.day > GameState.last_paper_day:
		publish()


## Prints the paper for the day(s) since the last one.
func publish() -> void:
	var from_day := GameState.last_paper_day
	var to_day := GameState.day  # Not included: today has only just begun.
	var stories: Array = []
	for n in GameState.news:
		if int(n.day) >= from_day and int(n.day) < to_day:
			stories.append({"text": n.text, "weight": int(n.weight)})
	if from_day == to_day:
		for n in GameState.news:
			if int(n.day) == to_day:
				stories.append({"text": n.text, "weight": int(n.weight)})
	# Your company's day.
	var made := 0
	var earned := 0
	for d in range(from_day, maxi(to_day, from_day + 1)):
		made += int(GameState.day_deliveries.get(str(d), 0))
		for entry in GameState.ledger:
			if int(entry.day) == d:
				var income: Dictionary = entry["in"]
				for k in income:
					earned += int(income[k])
	if made > 0:
		stories.append({"text": "%s made %d deliver%s %s and took in $%d." % [
			GameState.company_name, made, "y" if made == 1 else "ies", "yesterday" if to_day - from_day <= 1 else "these past days", earned],
			"weight": 4 if made >= 20 else 3})
	else:
		stories.append({"text": "Not a single delivery from %s yesterday. Folks are asking whether the company has closed." % GameState.company_name, "weight": 2})
	# The rivals.
	var rival_lines: Array = []
	var rivals: Rivals = main.rivals
	for key in GameState.rivals:
		var r: Dictionary = GameState.rivals[key]
		var taken := int(r.taken) - int(r.get("reported", 0))
		r.reported = int(r.taken)
		if not rivals.is_active(key):
			rival_lines.append("%s: closed." % RailData.rival_name(key))
			continue
		var towns: Array = (r.offices as Dictionary).keys()
		rival_lines.append("%s (%s): %s." % [RailData.rival_name(key), ", ".join(towns), Rivals.strength_word(rivals.health(key))])
		if taken > 0:
			stories.append({"text": "%s beat the competition to %d order%s in %s." % [
				RailData.rival_name(key), taken, "" if taken == 1 else "s", " and ".join(towns)], "weight": 4 if taken >= 3 else 3})
	# The railroad.
	var rail := ""
	if GameState.has_railroad:
		var hours := RailData.DEPARTURES.map(func(h: int) -> String: return _hour_text(h))
		rail = "The %s: trains leave %s and Juniper Flats at %s, calling at Copper Springs, Fort Halloway and Red Mesa." % [
			RailData.LINE_NAME, TownMap.HOME_NAME, ", ".join(hours)]
		var sent := GameState.rail_sent - int(_last_issue().get("rail_sent", GameState.rail_sent))
		if sent > 0:
			stories.append({"text": "The trains carried %d shipment%s for %s." % [sent, "" if sent == 1 else "s", GameState.company_name], "weight": 3})
	# The river (Milestone 9).
	if GameState.has_coast:
		var boats: Steamboats = main.steamboats
		var water := {"high": "high water", "low": "low water, few boats", "normal": "running normally"}[GameState.river_state(to_day)] as String
		rail += ("  " if rail != "" else "") + "On the %s (%s): steamboats leave Mesa Landing and Port Ransome at %s." % [
			RiverData.RIVER_NAME, water, boats.departures_text(to_day)]
		var by_boat := GameState.river_sent - int(_last_issue().get("river_sent", GameState.river_sent))
		if by_boat > 0:
			stories.append({"text": "Steamboats carried %d shipment%s for %s." % [by_boat, "" if by_boat == 1 else "s", GameState.company_name], "weight": 3})
	# The best and worst of your reputation.
	var best_town := ""
	for t in GameState.reputation:
		if best_town == "" or GameState.rep(t) > GameState.rep(best_town):
			best_town = t
	if best_town != "" and GameState.rep(best_town) >= 80.0:
		stories.append({"text": "In %s, folks say there's no finer mail service than %s." % [best_town, GameState.company_name], "weight": 2})
	stories.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.weight > b.weight)
	var headline := "A quiet day in the territory"
	if not stories.is_empty() and int(stories[0].weight) >= 5:
		headline = str(stories.pop_front().text)
	GameState.update_weather()
	var w: Dictionary = DangerData.WEATHER[GameState.weather()]
	var weather := "%s, %s. Today: %s." % [GameState.season(), "day %d" % to_day, str(w.name).to_lower()]
	if GameState.weather_plan.size() > 1:
		weather += " Tonight: %s." % str(DangerData.WEATHER[GameState.weather_plan[1]].name).to_lower()
	for st in stories:
		st.text = str(st.text).replace("..", ".")  # "Frontier Mail Co.." and the like.
	headline = headline.replace("..", ".")
	# Milestone 10: the first paper of a new year looks back on the last one.
	var review := {}
	if ProgressData.year_of(to_day) > ProgressData.year_of(maxi(from_day, 1)):
		review = year_review(ProgressData.year_of(to_day) - 1)
		if not review.is_empty():
			headline = "%s: the year %d in review" % [GameState.company_name, int(review.year)]
	var issue := {"day": to_day, "number": int(_last_issue().get("number", 0)) + 1, "review": review,
		"headline": headline, "stories": stories.map(func(s: Dictionary) -> String: return s.text).slice(0, 7),
		"weather": weather, "rivals": rival_lines, "rail": rail, "rail_sent": GameState.rail_sent,
		"river_sent": GameState.river_sent}
	GameState.papers.append(issue)
	while GameState.papers.size() > RailData.PAPERS_KEPT:
		GameState.papers.pop_front()
	GameState.last_paper_day = to_day
	GameState.paper_published.emit()
	var short := headline if headline.length() <= 60 else headline.left(57) + "..."
	main.hud.show_hint("%s is out: \"%s\" Press N or the Paper button to read it." % [RailData.PAPER_NAME, short])


## {year, lines}: how the company did over the year, from the marks kept at
## its start. Starts the marks over for the new year.
func year_review(year: int) -> Dictionary:
	if main.progress == null:
		return {}
	var start: Dictionary = GameState.year_marks
	var now: Dictionary = main.progress.marks()
	var d := func(key: String) -> int: return int(now.get(key, 0)) - int(start.get(key, 0))
	var co := GameState.company_name
	var lines: Array = []
	lines.append("%s made %d deliver%s in %d, covering %d miles of the territory." % [co, d.call("deliveries"), "y" if d.call("deliveries") == 1 else "ies", year, d.call("miles")])
	lines.append("The company took in $%d and spent $%d, %s." % [d.call("earned"), d.call("spent"),
		"a profit of $%d" % (d.call("earned") - d.call("spent")) if d.call("earned") >= d.call("spent") else "a loss of $%d" % (d.call("spent") - d.call("earned"))])
	if d.call("held_up") > 0:
		lines.append("Bandits held its couriers up %d time%s and got away with $%d.%s" % [d.call("held_up"), "" if d.call("held_up") == 1 else "s",
			d.call("robbed_loss"), " Posses broke up %d gang%s." % [d.call("posses"), "" if d.call("posses") == 1 else "s"] if d.call("posses") > 0 else ""])
	else:
		lines.append("Not one hold-up all year. The bandits must be scared of %s." % co)
	if d.call("towns") > 0:
		lines.append("The mail now reaches %d town%s, %d more than a year ago." % [int(now.towns), "" if int(now.towns) == 1 else "s", d.call("towns")])
	if d.call("rail_sent") + d.call("river_sent") > 0:
		lines.append("Trains and steamboats carried %d of its shipments." % (d.call("rail_sent") + d.call("river_sent")))
	if d.call("hired") > 0:
		lines.append("%d new courier%s joined the company." % [d.call("hired"), "" if d.call("hired") == 1 else "s"])
	if d.call("achievements") > 0:
		lines.append("%d new achievement%s for the company." % [d.call("achievements"), "" if d.call("achievements") == 1 else "s"])
	if GameState.challenge != "free" and GameState.challenge_state == "":
		lines.append(str(main.progress.challenge_text()))
	lines.append("Here's to %d!" % (year + 1))
	GameState.year_marks = now
	return {"year": year, "lines": lines}


func _last_issue() -> Dictionary:
	return GameState.papers[-1] if not GameState.papers.is_empty() else {}


static func _hour_text(h: int) -> String:
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d %s" % [h12, "AM" if h < 12 else "PM"]
