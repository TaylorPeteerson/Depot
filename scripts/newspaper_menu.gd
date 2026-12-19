class_name NewspaperMenu
extends ModalPanel
## Milestone 8: read the morning paper (N, or the Paper button). Back issues
## from the last week too.

const INK := Color("2a2018")
const NEWSPRINT := Color("e8dfc8")

var _index := -1


func _init() -> void:
	scroll_size = Vector2(560, 470)


func _ready() -> void:
	super._ready()
	GameState.paper_published.connect(func() -> void:
		_index = GameState.papers.size() - 1
		refresh())
	build_frame(RailData.PAPER_NAME, "News of your company, the rivals and the territory. A new issue every morning.")
	_index = GameState.papers.size() - 1
	refresh()


func refresh() -> void:
	super.refresh()
	if GameState.papers.is_empty():
		add_note("The first issue comes out tomorrow morning.").modulate = Color(1, 1, 1, 0.7)
		return
	_index = clampi(_index, 0, GameState.papers.size() - 1)
	var issue: Dictionary = GameState.papers[_index]
	var nav := HBoxContainer.new()
	var prev := Button.new()
	prev.text = "< Older"
	prev.disabled = _index == 0
	prev.pressed.connect(func() -> void:
		_index -= 1
		refresh())
	nav.add_child(prev)
	var which := Label.new()
	which.text = "No. %d  ·  Day %d, %d" % [int(issue.number), int(issue.day), ProgressData.year_of(int(issue.day))]
	which.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	which.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nav.add_child(which)
	var next := Button.new()
	next.text = "Newer >"
	next.disabled = _index >= GameState.papers.size() - 1
	next.pressed.connect(func() -> void:
		_index += 1
		refresh())
	nav.add_child(next)
	_content.add_child(nav)

	var sheet := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = NEWSPRINT
	style.set_content_margin_all(14)
	sheet.add_theme_stylebox_override("panel", style)
	_content.add_child(sheet)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	sheet.add_child(col)
	_text(col, RailData.PAPER_NAME.to_upper(), 26, HORIZONTAL_ALIGNMENT_CENTER)
	_text(col, "Day %d, %d  ·  Price 5 cents  ·  %s" % [int(issue.day), ProgressData.year_of(int(issue.day)), GameState.company_name], 12, HORIZONTAL_ALIGNMENT_CENTER).modulate.a = 0.75
	col.add_child(_rule())
	_text(col, str(issue.headline).to_upper(), 19, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(_rule())
	var review: Dictionary = issue.get("review", {})
	if not review.is_empty():
		for line in review.lines:
			_text(col, str(line), 14)
		col.add_child(_rule())
	for s in issue.stories:
		_text(col, "-  " + str(s), 14)
	if str(issue.get("rail", "")) != "":
		col.add_child(_rule())
		_text(col, "RAILROAD TIMETABLE", 13)
		_text(col, str(issue.rail), 13)
	if not (issue.get("rivals", []) as Array).is_empty():
		col.add_child(_rule())
		_text(col, "THE COMPETITION", 13)
		for line in issue.rivals:
			_text(col, str(line), 13)
	col.add_child(_rule())
	_text(col, "WEATHER  ·  " + str(issue.weather), 13)


func _text(parent: Control, text: String, font_size: int, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = align
	l.add_theme_color_override("font_color", INK)
	l.add_theme_font_size_override("font_size", font_size)
	l.custom_minimum_size.x = 480
	parent.add_child(l)
	return l


func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = INK
	r.custom_minimum_size = Vector2(0, 2)
	return r
