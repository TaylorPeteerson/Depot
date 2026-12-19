extends Node
## Milestone 10: player settings (autoloaded as "Settings"), kept in
## user://settings.cfg apart from the save slots: sound volumes, the screen,
## key bindings, and achievements earned in any game.

signal changed

const PATH := "user://settings.cfg"

## Rebindable keys: [action, label, default keys]. Esc, Enter and Backspace
## stay fixed (closing menus, finishing a road or route, undoing a point).
const ACTIONS := [
	["depot_orders", "Orders list", [KEY_O]],
	["depot_couriers", "Couriers menu", [KEY_K]],
	["depot_contracts", "Contracts", [KEY_C]],
	["depot_company", "Company menu", [KEY_P]],
	["depot_ledger", "Ledger", [KEY_L]],
	["depot_paper", "Newspaper", [KEY_N]],
	["depot_stats", "Stats and achievements", [KEY_T]],
	["depot_roads", "Build roads", [KEY_R]],
	["depot_camp", "Make camp", [KEY_H]],
	["depot_view", "Town / map view", [KEY_M, KEY_TAB]],
	["depot_pause", "Pause", [KEY_SPACE]],
	["depot_speed1", "Speed 1x", [KEY_1]],
	["depot_speed2", "Speed 2x", [KEY_2]],
	["depot_speed3", "Speed 4x", [KEY_3]],
	["depot_save", "Quick save (with Ctrl)", [KEY_S]],
]

const BUSES := ["Music", "Effects"]

var master_volume := 0.8
var music_volume := 0.6
var effects_volume := 0.8
var fullscreen := false
var vsync := true
var edge_scroll := false  ## Not used yet; kept for a later camera option.
var tutorial_default := true  ## New games start with the tutorial on.
## Achievements earned in any game, shown on the title screen.
var achievements_ever: Array = []
## action -> Array of keycodes, only for actions the player changed.
var _bindings := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in BUSES:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	_load()
	_register_actions()
	apply()


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	master_volume = float(cfg.get_value("sound", "master", master_volume))
	music_volume = float(cfg.get_value("sound", "music", music_volume))
	effects_volume = float(cfg.get_value("sound", "effects", effects_volume))
	fullscreen = bool(cfg.get_value("screen", "fullscreen", fullscreen))
	vsync = bool(cfg.get_value("screen", "vsync", vsync))
	tutorial_default = bool(cfg.get_value("game", "tutorial", tutorial_default))
	achievements_ever = cfg.get_value("game", "achievements", []) as Array
	for a in ACTIONS:
		if not cfg.has_section_key("keys", a[0]):
			continue
		var keys: Variant = cfg.get_value("keys", a[0], [])
		if keys is Array and not (keys as Array).is_empty():
			_bindings[a[0]] = (keys as Array).map(func(k: Variant) -> int: return int(k))


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("sound", "master", master_volume)
	cfg.set_value("sound", "music", music_volume)
	cfg.set_value("sound", "effects", effects_volume)
	cfg.set_value("screen", "fullscreen", fullscreen)
	cfg.set_value("screen", "vsync", vsync)
	cfg.set_value("game", "tutorial", tutorial_default)
	cfg.set_value("game", "achievements", achievements_ever)
	for action in _bindings:
		cfg.set_value("keys", action, _bindings[action])
	cfg.save(PATH)


## Volumes and the screen mode.
func apply() -> void:
	_set_volume("Master", master_volume)
	_set_volume("Music", music_volume)
	_set_volume("Effects", effects_volume)
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode and not (mode == DisplayServer.WINDOW_MODE_WINDOWED and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MAXIMIZED):
			DisplayServer.window_set_mode(mode)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	changed.emit()


func set_value(key: String, value: Variant) -> void:
	set(key, value)
	apply()
	save()


func _set_volume(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return
	AudioServer.set_bus_mute(i, v <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))


# --- Key bindings ------------------------------------------------------------------

func _register_actions() -> void:
	for a in ACTIONS:
		var action: String = a[0]
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		_apply_keys(action, keys_for(action))


func default_keys(action: String) -> Array:
	for a in ACTIONS:
		if a[0] == action:
			return a[2]
	return []


func keys_for(action: String) -> Array:
	return _bindings.get(action, default_keys(action))


func _apply_keys(action: String, keys: Array) -> void:
	InputMap.action_erase_events(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = int(k)
		InputMap.action_add_event(action, ev)


## Binds an action to one key. A key already used by another action is taken
## off that one. Returns the label of the action that lost it, or "".
func rebind(action: String, keycode: int) -> String:
	var lost := ""
	for a in ACTIONS:
		var other: String = a[0]
		if other != action and keys_for(other).has(keycode):
			var left := keys_for(other).filter(func(k: int) -> bool: return k != keycode)
			_bindings[other] = left
			_apply_keys(other, left)
			lost = a[1]
	_bindings[action] = [keycode]
	_apply_keys(action, [keycode])
	save()
	return lost


func reset_keys() -> void:
	_bindings.clear()
	_register_actions()
	save()


## "O", "M / Tab": the keys for an action, for menus and tooltips.
func key_text(action: String) -> String:
	var names: Array = keys_for(action).map(func(k: int) -> String:
		return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(k) if DisplayServer.get_name() != "headless" else k))
	return " / ".join(names) if not names.is_empty() else "unbound"


## Is this key press the action? Uses the physical key, so layouts work too.
func pressed(event: InputEvent, action: String) -> bool:
	return InputMap.has_action(action) and event.is_action_pressed(action)


func earn_achievement(key: String) -> void:
	if not achievements_ever.has(key):
		achievements_ever.append(key)
		save()
