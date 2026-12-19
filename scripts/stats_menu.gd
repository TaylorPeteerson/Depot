class_name StatsMenu
extends ModalPanel
## Milestone 10: the stats screen and achievements. In a game it shows this
## company's numbers, its challenge and its achievements; on the title screen,
## the achievements earned in any game.


func _ready() -> void:
	super._ready()
	scroll_size = Vector2(540, 540)
	if game() != null:
		build_frame("Stats", "%s, since spring %d." % [GameState.company_name, ProgressData.START_YEAR])
	else:
		build_frame("Achievements", "Earned in any of your games.")
	refresh()


func refresh() -> void:
	super.refresh()
	var main := game()
	if main == null:
		_achievements(Settings.achievements_ever)
		return
	var c: Dictionary = ProgressData.CHALLENGES.get(GameState.challenge, ProgressData.CHALLENGES.free)
	add_heading("Challenge: %s" % c.name)
	var goal: String = main.progress.challenge_text()
	add_note(c.blurb if goal == "" else goal)
	add_heading("Your company")
	for row in ProgressData.STAT_ROWS:
		_row(row[0], value(row[1]))
	_achievements(GameState.achievements)


func _row(label: String, value_text: String) -> void:
	var r := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(l)
	var v := Label.new()
	v.text = value_text
	v.add_theme_color_override("font_color", Hud.GOLD)
	r.add_child(v)
	_content.add_child(r)


## The value shown for a STAT_ROWS key.
static func value(key: String) -> String:
	var gs := GameState
	match key:
		"deliveries": return str(gs.total_deliveries())
		"mail": return str(gs.mail_delivered)
		"parcels": return str(gs.parcels_delivered)
		"freight": return str(gs.freight_delivered)
		"passengers": return str(gs.passengers_delivered)
		"miles": return "%d" % roundi(gs.miles_traveled())
		"earned", "spent", "robbed_loss": return "$%d" % gs.stat(key)
		"best_day":
			var best := 0
			var best_day := ""
			for d in gs.day_deliveries:
				if int(gs.day_deliveries[d]) > best:
					best = int(gs.day_deliveries[d])
					best_day = d
			return "%d deliveries (day %s)" % [best, best_day] if best > 0 else "-"
		"rail_sent": return str(gs.rail_sent)
		"river_sent": return str(gs.river_sent)
		"wired": return str(gs.wired_count())
		"days": return str(gs.day)
		"play_time":
			var m := roundi(gs.play_time / 60.0)
			return "%d h %02d min" % [m / 60, m % 60] if m >= 60 else "%d min" % m
	return str(gs.stat(key))


func _achievements(have: Array) -> void:
	add_heading("Achievements  (%d of %d)" % [have.size(), ProgressData.ACHIEVEMENT_ORDER.size()])
	for key in ProgressData.ACHIEVEMENT_ORDER:
		var a: Dictionary = ProgressData.ACHIEVEMENTS[key]
		var got := have.has(key)
		var l := add_note("%s  %s: %s" % ["★" if got else "·", a.name, a.text])
		if got:
			l.add_theme_color_override("font_color", Hud.GOLD)
		else:
			l.modulate = Color(1, 1, 1, 0.45)
