class_name SettingsMenu
extends ModalPanel
## Milestone 10: sound, screen and keys. Opens from the title screen and the
## Game menu. Saved straight away in user://settings.cfg.

var _waiting := ""  ## Action waiting for a new key, or "".
var _wait_button: Button


func _ready() -> void:
	super._ready()
	scroll_size = Vector2(520, 520)
	build_frame("Settings", "Sound, screen and keys. Changes are kept for every game.")
	refresh()


func refresh() -> void:
	super.refresh()
	_waiting = ""
	add_heading("Sound")
	_slider("Master volume", "master_volume")
	_slider("Music", "music_volume")
	_slider("Sound effects", "effects_volume")
	add_note("The music and sound effects are placeholders made in code, until the real ones are recorded.").modulate = Color(1, 1, 1, 0.6)
	add_heading("Screen")
	_check("Full screen", "fullscreen")
	_check("Vertical sync (smoother, no tearing)", "vsync")
	add_heading("Game")
	_check("Start new games with the tutorial", "tutorial_default")
	add_heading("Keys")
	add_note("Click Change, then press the new key. Esc cancels. Esc, Enter and Backspace always close menus, finish routes and roads, and undo a road point.").modulate = Color(1, 1, 1, 0.7)
	for a in Settings.ACTIONS:
		var action: String = a[0]
		var b := add_action(a[1], Settings.key_text(action), true, Callable())
		b.tooltip_text = "Change the key"
		b.pressed.connect(func() -> void: _start_rebind(action, b))
	add_action("Put every key back the way it was.", "Reset keys", true, func() -> void:
		Settings.reset_keys()
		refresh())


func _slider(label: String, key: String) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 170
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = float(Settings.get(key))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(s)
	var pct := Label.new()
	pct.custom_minimum_size.x = 48
	pct.text = "%d%%" % roundi(s.value * 100.0)
	row.add_child(pct)
	s.value_changed.connect(func(v: float) -> void:
		pct.text = "%d%%" % roundi(v * 100.0)
		Settings.set_value(key, v))
	s.drag_ended.connect(func(_changed: bool) -> void: Sound.play("coin"))
	_content.add_child(row)


func _check(label: String, key: String) -> void:
	var c := CheckBox.new()
	c.text = label
	c.button_pressed = bool(Settings.get(key))
	c.toggled.connect(func(on: bool) -> void: Settings.set_value(key, on))
	_content.add_child(c)


func _start_rebind(action: String, b: Button) -> void:
	if is_instance_valid(_wait_button):
		_wait_button.text = Settings.key_text(_waiting)
	_waiting = action
	_wait_button = b
	b.text = "Press a key..."


func _input(event: InputEvent) -> void:
	if _waiting == "" or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	get_viewport().set_input_as_handled()
	var key := event as InputEventKey
	var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	if code == KEY_ESCAPE:
		refresh()
		return
	if code in [KEY_ENTER, KEY_KP_ENTER, KEY_BACKSPACE, KEY_CTRL, KEY_SHIFT, KEY_ALT, KEY_META] or (code >= KEY_F1 and code <= KEY_F12):
		_wait_button.text = "Not that key"
		Sound.play("deny")
		return
	var lost := Settings.rebind(_waiting, code)
	refresh()
	if lost != "":
		add_note("That key was on \"%s\", which has no key now." % lost).add_theme_color_override("font_color", Color("e0a080"))
