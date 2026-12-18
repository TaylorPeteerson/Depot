class_name Rivals
extends Node
## Milestone 8: rival mail companies. They come with the railroad and keep
## offices in a few towns. In a rival's town, orders left waiting may be taken
## by the rival, and contract offers can go to them instead. Deliver a lot in
## their towns and keep your reputation up, and their offices weaken. A
## struggling office can be bought out (Company menu, Rivals tab).

var main: Node
var _tick := 0.0
var _snatch_timer := 0.0


func _process(delta: float) -> void:
	if not GameState.has_railroad or GameState.rivals.is_empty() or GameState.is_night():
		return  # Rivals close up for the night like everyone else.
	_snatch_timer += delta
	if _snatch_timer >= 5.0:
		_snatch_timer = 0.0
		_snatch_orders()
	_tick += delta
	if _tick >= RailData.RIVAL_TICK:
		_tick = 0.0
		update_offices()
		_bid_for_contracts()


## Rival offices in a town: [[rival key, strength]].
func offices_in(town: String) -> Array:
	var out: Array = []
	for key in GameState.rivals:
		var offices: Dictionary = GameState.rivals[key].offices
		if offices.has(town):
			out.append([key, float(offices[town])])
	return out


## The strongest rival in a town, or [] if there's none.
func strongest_in(town: String) -> Array:
	var best: Array = []
	for o in offices_in(town):
		if best.is_empty() or o[1] > best[1]:
			best = o
	return best


func is_active(key: String) -> bool:
	return GameState.rivals.has(key) and not (GameState.rivals[key].offices as Dictionary).is_empty()


## How strong a rival is overall: the average of its offices (0 if it's gone).
func health(key: String) -> float:
	var offices: Dictionary = GameState.rivals[key].offices
	if offices.is_empty():
		return 0.0
	var total := 0.0
	for t in offices:
		total += float(offices[t])
	return total / offices.size()


static func strength_word(s: float) -> String:
	if s >= 75.0:
		return "thriving"
	if s >= 55.0:
		return "busy"
	if s >= RailData.RIVAL_STRUGGLING:
		return "holding on"
	return "struggling"


## Offices lose ground to you and win a little back on their own.
func update_offices() -> void:
	for key in GameState.rivals:
		var r: Dictionary = GameState.rivals[key]
		var offices: Dictionary = r.offices
		for town in offices.keys():
			var count := int(GameState.town_deliveries.get(town, 0))
			var since := count - int(r.seen.get(town, count))
			r.seen[town] = count
			var change := RailData.RIVAL_RECOVERY - since * RailData.RIVAL_LOSS_PER_DELIVERY
			change -= maxf(0.0, GameState.rep(town) - 50.0) * RailData.RIVAL_LOSS_PER_REP
			if GameState.has_branch(town):
				change -= RailData.RIVAL_LOSS_BRANCH
			change = clampf(change, -RailData.RIVAL_MAX_CHANGE, RailData.RIVAL_MAX_CHANGE)
			var s := clampf(float(offices[town]) + change, RailData.RIVAL_MIN, RailData.RIVAL_MAX)
			offices[town] = s
			if s < RailData.RIVAL_STRUGGLING and not r.warned.has(town):
				r.warned.append(town)
				GameState.add_news("%s's %s office is struggling. Folks say it could be bought for the right price." % [RailData.rival_name(key), town], 7)
				main.hud.show_hint("%s's %s office is struggling: you could buy it out (Company menu, Rivals)." % [RailData.rival_name(key), town])
			elif s >= RailData.RIVAL_STRUGGLING + 10.0 and r.warned.has(town):
				r.warned.erase(town)  # Back on its feet.
	GameState.rivals_changed.emit()


## Orders that wait too long in a rival's town may go to the rival.
func _snatch_orders() -> void:
	var board: OrderBoard = main.order_board
	var taken: Array = []
	for o in board.orders:
		if o.contract_id != 0 or o.rail_stage == 2 or o.reserved_for != "":
			continue
		if GameState.play_time - o.created < RailData.SNATCH_AFTER:
			continue
		var town: String = main.rep_town(main.town_map.find_building(o.pickup))
		var best := strongest_in(town)
		if best.is_empty():
			continue
		if randf() < float(best[1]) / 100.0 * RailData.SNATCH_CHANCE:
			taken.append([o, best[0], town])
	for t in taken:
		var o: Order = t[0]
		board.remove_order(o)
		GameState.rivals[t[1]].taken = int(GameState.rivals[t[1]].taken) + 1
		GameState.change_rep(t[2], RailData.SNATCH_REP)
		main.hud.show_hint("%s got to the %s for the %s before you did." % [RailData.rival_name(t[1]), o.cargo_name().to_lower(), o.destination])
	if not taken.is_empty():
		GameState.rivals_changed.emit()


## Rivals bid on open contract offers in their towns.
func _bid_for_contracts() -> void:
	var cb: ContractBoard = main.contract_board
	for c in cb.offers():
		var best := strongest_in(cb.client_town(c))
		if best.is_empty():
			continue
		if randf() < float(best[1]) / 100.0 * RailData.CONTRACT_STEAL_CHANCE:
			cb.contracts.erase(c)
			cb.changed.emit()
			GameState.rivals[best[0]].contracts = int(GameState.rivals[best[0]].contracts) + 1
			GameState.add_news("%s signs a deal with the %s, a contract %s had been offered." % [RailData.rival_name(best[0]), c.client, GameState.company_name], 5)
			main.hud.show_hint("%s won the %s contract before you took it." % [RailData.rival_name(best[0]), c.client])
			return  # One a time is plenty.


func can_buy(key: String, town: String) -> bool:
	var offices: Dictionary = GameState.rivals[key].offices
	return offices.has(town) and float(offices[town]) < RailData.RIVAL_STRUGGLING


func buyout_price(key: String, town: String) -> int:
	return RailData.buyout_price(float(GameState.rivals[key].offices.get(town, 0.0)))


## Buys a struggling rival office: the town warms to you, and if you have no
## branch there yet, their office becomes yours.
func buy_out(key: String, town: String) -> String:
	if not can_buy(key, town):
		return ""
	var price := buyout_price(key, town)
	if not GameState.spend_money(price, "Rivals"):
		return ""
	var r: Dictionary = GameState.rivals[key]
	(r.offices as Dictionary).erase(town)
	r.bought.append(town)
	GameState.change_rep(town, RailData.BUYOUT_REP)
	var text := "You bought %s's %s office for $%d. Their customers are yours now." % [RailData.rival_name(key), town, price]
	if CompanyData.BRANCHES.has(town) and not GameState.has_branch(town):
		GameState.branches.append(town)
		GameState.branches_changed.emit()
		text += " The office becomes your %s branch: hire couriers for it in the Company menu, Branches." % town
	GameState.add_news("%s buys out %s in %s!" % [GameState.company_name, RailData.rival_name(key), town], 9)
	if (r.offices as Dictionary).is_empty():
		GameState.add_news("%s closes its doors for good. The last of its offices is gone." % RailData.rival_name(key), 10)
		text += " That was their last office: %s is finished." % RailData.rival_name(key)
	GameState.rivals_changed.emit()
	return text

