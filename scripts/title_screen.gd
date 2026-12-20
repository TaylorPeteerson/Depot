extends Control
## Milestone 10: the title screen. Continue, a new game, load a slot,
## settings, achievements and quit. The backdrop is pixel art (art/title_bg.png):
## a desert evening with mesas, telegraph poles and a passing train.

## Placeholder until the game has its final name.
const GAME_TITLE := "Depot"
const TAGLINE := "Mail and freight on the frontier, 1876"
const VERSION := "First full build (Milestone 10)"

const BG := preload("res://art/title_bg.png")
const TRAIN := preload("res://art/title_train.png")
const RAIL_Y := 142  ## The rail's row in the backdrop art.

var _train_x := -300.0
var _buttons: VBoxContainer


func _ready() -> void:
	GameState.migrate_old_save()
	Engine.time_scale = 1.0
	get_tree().paused = false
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
	foot.text = "%s  ·  Placeholder name and sound" % VERSION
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
	if _train_x > size.x + 40.0:
		_train_x = -TRAIN.get_width() * 5.0
	queue_redraw()


func _draw() -> void:
	# The pixel-art backdrop (art/title_bg.png, 320x180), scaled up by whole
	# steps to cover the window, with the evening train rolling across.
	var step := ceilf(maxf(size.x / BG.get_width(), size.y / BG.get_height()))
	var bg_size := Vector2(BG.get_width(), BG.get_height()) * step
	var origin := ((size - bg_size) / 2.0).floor()
	draw_texture_rect(BG, Rect2(origin, bg_size), false)
	# _train_x runs across the window in screen pixels; snap it to the art's pixels.
	var tx := floorf((_train_x - origin.x) / step)
	var train_at := origin + Vector2(tx, RAIL_Y - TRAIN.get_height() + 3) * step
	draw_texture_rect(TRAIN, Rect2(train_at, Vector2(TRAIN.get_width(), TRAIN.get_height()) * step), false)
	# Smoke puffs from the stack, drifting back as squares of pixels.
	for i in 5:
		var age := fmod(_train_x / 60.0 + i / 5.0, 1.0)
		var puff := Vector2(tx + 152 - age * 40.0, -6.0 - age * 22.0).floor()
		var r := floorf(2.0 + age * 5.0)
		draw_rect(Rect2(train_at + (puff - Vector2(r, r)) * step - Vector2(0, 0), Vector2(r * 2, r * 2) * step),
			Color(0.95, 0.9, 0.85, 0.55 * (1.0 - age)))


