extends Control
## Milestone 10: the title screen. Continue, a new game, load a slot,
## settings, achievements and quit. The backdrop is drawn in code (placeholder
## art): a desert evening with mesas, telegraph poles and a passing train.

## Placeholder until the game has its final name.
const GAME_TITLE := "Depot"
const TAGLINE := "Mail and freight on the frontier, 1876"
const VERSION := "First full build (Milestone 10)"

var _train_x := -300.0
var _buttons: VBoxContainer
var _stars: Array[Vector2] = []


func _ready() -> void:
	GameState.migrate_old_save()
	Engine.time_scale = 1.0
	get_tree().paused = false
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 70:
		_stars.append(Vector2(rng.randf(), rng.randf() * 0.4))
	_build()
	Sound.music("title")
	resized.connect(queue_redraw)


func _build() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	col.offset_left = 90
	col.offset_top = -200
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	var title := Label.new()
	title.text = GAME_TITLE
	title.add_theme_font_size_override("font_size", 84)
	title.add_theme_color_override("font_color", Hud.GOLD)
	title.add_theme_color_override("font_shadow_color", Color(0.2, 0.08, 0.02, 0.8))
	title.add_theme_constant_override("shadow_offset_x", 4)
	title.add_theme_constant_override("shadow_offset_y", 4)
	col.add_child(title)
	var tag := Label.new()
	tag.text = TAGLINE
	tag.add_theme_font_size_override("font_size", 20)
	tag.add_theme_color_override("font_color", Color("f4ead2"))
	col.add_child(tag)
	var gap := Control.new()
	gap.custom_minimum_size.y = 18
	col.add_child(gap)
	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 8)
	col.add_child(_buttons)
	_fill_buttons()
	var foot := Label.new()
	foot.text = "%s  ·  Placeholder name, art and sound" % VERSION
	foot.add_theme_font_size_override("font_size", 12)
	foot.modulate = Color(1, 1, 1, 0.5)
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_left = 16
	foot.offset_right = -16
	foot.offset_top = -30
	foot.offset_bottom = -10
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(foot)


func _fill_buttons() -> void:
	for c in _buttons.get_children():
		c.queue_free()
	var newest := GameState.newest_save()
	if not newest.is_empty():
		var data := GameState.read_save(int(newest.slot), bool(newest.auto))
		var b := _button("Continue", func() -> void: GameState.continue_game())
		b.tooltip_text = "Slot %d%s: %s" % [int(newest.slot), " (autosave)" if newest.auto else "", GameState.save_summary(data)]
		var note := Label.new()
		note.text = "   " + GameState.save_summary(data)
		note.add_theme_font_size_override("font_size", 13)
		note.modulate = Color(1, 1, 1, 0.75)
		_buttons.add_child(note)
	_button("New game", func() -> void: _open(NewGameMenu.new()))
	var load_button := _button("Load game", func() -> void: _open(SlotsMenu.new("load")))
	load_button.disabled = newest.is_empty()
	_button("Settings", func() -> void: _open(SettingsMenu.new()))
	_button("Achievements  (%d of %d)" % [Settings.achievements_ever.size(), ProgressData.ACHIEVEMENT_ORDER.size()],
		func() -> void: _open(StatsMenu.new()))
	_button("Quit", func() -> void: get_tree().quit())


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260, 42)
	b.add_theme_font_size_override("font_size", 19)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(action)
	_buttons.add_child(b)
	return b


func _open(menu: ModalPanel) -> void:
	add_child(menu)
	menu.closed.connect(_fill_buttons)


func _process(delta: float) -> void:
	_train_x += delta * 46.0
	if _train_x > size.x + 400.0:
		_train_x = -420.0
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	# Evening sky in bands.
	var bands := [Color("1d1a3a"), Color("3b2b55"), Color("6e3d5c"), Color("b5584a"), Color("e98a4a"), Color("f6c46a")]
	var sky_h := h * 0.62
	for i in bands.size():
		draw_rect(Rect2(0, sky_h * i / bands.size(), w, sky_h / bands.size() + 1), bands[i])
	for s in _stars:
		draw_rect(Rect2(s.x * w, s.y * h, 2, 2), Color(1, 1, 0.9, 0.6))
	# The sun going down.
	draw_circle(Vector2(w * 0.72, sky_h - 10), 70, Color("ffd98a"))
	draw_circle(Vector2(w * 0.72, sky_h - 10), 56, Color("ffe9b0"))
	# Far mesas.
	var far := Color("7a3f48")
	_mesa(w * 0.48, sky_h, 260, 90, far)
	_mesa(w * 0.86, sky_h, 180, 60, far)
	_mesa(w * 0.62, sky_h, 120, 140, far.darkened(0.1))
	# Ground.
	draw_rect(Rect2(0, sky_h, w, h - sky_h), Color("8a5a36"))
	draw_rect(Rect2(0, sky_h, w, 14), Color("a46b3e"))
	for i in 40:
		var x := fmod(i * 137.0, w)
		var y := sky_h + 30 + fmod(i * 59.0, h - sky_h - 40)
		draw_rect(Rect2(x, y, 10, 3), Color("6f4a2c"))
	# The railroad.
	var rail_y := sky_h + 70
	draw_rect(Rect2(0, rail_y + 6, w, 4), Color("4a3020"))
	for x in range(0, int(w), 18):
		draw_rect(Rect2(x, rail_y + 4, 8, 8), Color("5c3a22"))
	draw_line(Vector2(0, rail_y + 4), Vector2(w, rail_y + 4), Color("b8b0a0"), 2)
	# Telegraph poles and wire.
	var prev := Vector2.ZERO
	for x in range(40, int(w) + 160, 160):
		var top := Vector2(x, rail_y - 74)
		draw_rect(Rect2(x - 2, rail_y - 74, 4, 78), Color("3a2414"))
		draw_rect(Rect2(x - 12, rail_y - 70, 24, 3), Color("3a2414"))
		if prev != Vector2.ZERO:
			_sag(prev + Vector2(-10, 4), top + Vector2(-10, 4))
			_sag(prev + Vector2(10, 4), top + Vector2(10, 4))
		prev = top
	_draw_train(Vector2(_train_x, rail_y))
	# Cactus up front.
	_cactus(Vector2(w * 0.9, h - 60), 1.4)
	_cactus(Vector2(w * 0.55, h - 30), 1.0)


func _mesa(cx: float, base: float, width: float, height: float, c: Color) -> void:
	var pts := PackedVector2Array([Vector2(cx - width / 2 - 30, base), Vector2(cx - width / 2, base - height),
		Vector2(cx + width / 2, base - height), Vector2(cx + width / 2 + 30, base)])
	draw_colored_polygon(pts, c)


func _sag(a: Vector2, b: Vector2) -> void:
	var pts := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		pts.append(a.lerp(b, t) + Vector2(0, sin(t * PI) * 10))
	draw_polyline(pts, Color(0.1, 0.06, 0.04, 0.8), 1.0)


func _draw_train(at: Vector2) -> void:
	var dark := Color("231511")
	# Engine (facing right).
	var x := at.x
	var y := at.y
	draw_rect(Rect2(x + 250, y - 34, 70, 30), dark)  # Boiler.
	draw_rect(Rect2(x + 228, y - 52, 30, 48), dark)  # Cab.
	draw_rect(Rect2(x + 224, y - 56, 38, 6), dark)
	draw_rect(Rect2(x + 296, y - 58, 12, 24), dark)  # Stack.
	draw_rect(Rect2(x + 292, y - 62, 20, 6), dark)
	draw_colored_polygon(PackedVector2Array([Vector2(x + 320, y - 4), Vector2(x + 340, y), Vector2(x + 320, y)]), dark)
	draw_rect(Rect2(x + 236, y - 46, 14, 12), Color("f6c46a"))  # Lit cab window.
	for wx in [262, 282, 304]:
		draw_circle(Vector2(x + wx, y), 8, dark)
	# Tender and two cars.
	draw_rect(Rect2(x + 186, y - 30, 38, 26), dark)
	for i in 2:
		var cx := x + 20 + i * 84
		draw_rect(Rect2(cx, y - 40, 76, 36), dark)
		draw_rect(Rect2(cx - 2, y - 44, 80, 5), dark)
		for k in 3:
			draw_rect(Rect2(cx + 8 + k * 22, y - 32, 12, 10), Color("f6c46a", 0.85))
		draw_circle(Vector2(cx + 14, y), 6, dark)
		draw_circle(Vector2(cx + 62, y), 6, dark)
	# Smoke puffs drifting back.
	for i in 5:
		var p := Vector2(x + 300 - i * 34, y - 70 - i * 9)
		draw_circle(p, 9 + i * 4, Color(0.85, 0.8, 0.75, 0.35 - i * 0.05))


func _cactus(at: Vector2, s: float) -> void:
	var c := Color("2e4a2a")
	draw_rect(Rect2(at.x - 6 * s, at.y - 60 * s, 12 * s, 60 * s), c)
	draw_rect(Rect2(at.x - 22 * s, at.y - 40 * s, 8 * s, 22 * s), c)
	draw_rect(Rect2(at.x - 22 * s, at.y - 22 * s, 18 * s, 6 * s), c)
	draw_rect(Rect2(at.x + 14 * s, at.y - 48 * s, 8 * s, 20 * s), c)
	draw_rect(Rect2(at.x + 4 * s, at.y - 32 * s, 18 * s, 6 * s), c)
