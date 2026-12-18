class_name ContractsMenu
extends ModalPanel
## Contracts: standing deals that send the same shipment again and again.
## Separate from the orders list. Shipments still show up there when due.

var board: ContractBoard


func _init(p_board: ContractBoard) -> void:
	board = p_board
	scroll_size = Vector2(620, 460)


func _ready() -> void:
	super._ready()
	build_frame("Contracts", "Standing deals with folks around the territory. Each shipment shows up in your orders list when it's due. Drawn routes are great for the ongoing ones.")
	board.changed.connect(refresh)
	refresh()


func refresh() -> void:
	super.refresh()
	var active := board.active_contracts()
	add_heading("Your contracts  (%d/%d)" % [active.size(), ContractBoard.max_active()])
	if active.is_empty():
		add_note("None yet. Sign one below.").modulate = Color(1, 1, 1, 0.6)
	for c in active:
		var info := "%s\n%s\n%s" % [c.title, c.describe(), c.progress_text()]
		add_action(info, "Cancel", true, func() -> void: board.cancel(c),
			"Stop this contract. A shipment that's already been picked up still pays.")
	_content.add_child(HSeparator.new())
	add_heading("On offer")
	var offers := board.offers()
	if offers.is_empty():
		add_note("No offers right now. Check back later.").modulate = Color(1, 1, 1, 0.6)
	var full := active.size() >= ContractBoard.max_active()
	for c in offers:
		var info := "%s\n%s" % [c.title, c.describe()]
		add_action(info, "Sign", not full, func() -> void: board.accept(c),
			"You can run %d contracts at a time." % ContractBoard.max_active() if full else "")
	add_note("Late shipments earn a strike. After %d strikes the customer cancels." % Contract.MAX_STRIKES).modulate = Color(1, 1, 1, 0.6)
