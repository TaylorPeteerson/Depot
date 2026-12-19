class_name SlotsMenu
extends ModalPanel
## Milestone 10: the three save slots. "load" lists each slot's save and
## autosave to load or delete; "save" saves this game into a slot.

signal save_to(slot: int)

var mode := "load"
var _confirm := ""  ## "delete:2" or "save:3": clicked once, waiting for a second click.


func _init(p_mode := "load") -> void:
	mode = p_mode


func _ready() -> void:
	super._ready()
	if mode == "save":
		build_frame("Save to a slot", "Your company saves to slot %d. Save it into another slot to keep a copy: from then on it saves there." % GameState.slot)
	else:
		build_frame("Load a game", "Each slot holds one company: its last save, and an autosave every %d minutes of play." % roundi(GameState.AUTOSAVE_INTERVAL / 60.0))
	refresh()


func refresh() -> void:
	super.refresh()
	for n in range(1, GameState.SLOTS + 1):
		var save := GameState.read_save(n)
		var auto := GameState.read_save(n, true)
		var here := n == GameState.slot and game() != null
		add_heading("Slot %d%s" % [n, "  (this game)" if here else ""])
		if mode == "save":
			var used := not save.is_empty() or not auto.is_empty()
			var key := "save:%d" % n
			var text := GameState.save_summary(save if not save.is_empty() else auto)
			if _confirm == key:
				text = "This replaces the company in slot %d. Click again to save over it." % n
			add_action(text, "Save here" if _confirm != key else "Yes, save", true, func() -> void:
				if used and not here and _confirm != key:
					_confirm = key
					refresh()
					return
				save_to.emit(n)
				close())
			continue
		if save.is_empty() and auto.is_empty():
			add_note("Empty").modulate = Color(1, 1, 1, 0.5)
			continue
		if not save.is_empty():
			add_action("Saved %s\n%s" % [_when(save), GameState.save_summary(save)], "Load", true,
				func() -> void: GameState.load_game(n, false))
		if not auto.is_empty():
			add_action("Autosave %s\n%s" % [_when(auto), GameState.save_summary(auto)], "Load autosave", true,
				func() -> void: GameState.load_game(n, true))
		if here:
			continue
		var del := "delete:%d" % n
		add_action("Delete this slot's save and autosave for good." if _confirm != del else "Really delete slot %d? This can't be undone." % n,
			"Delete" if _confirm != del else "Yes, delete", true, func() -> void:
				if _confirm != del:
					_confirm = del
				else:
					_confirm = ""
					GameState.delete_slot(n)
				refresh())


static func _when(data: Dictionary) -> String:
	var at := str(data.get("saved_at", "?")).replace("T", " ")
	return at.left(16)
