class_name Bandits
extends Node
## Robberies out on the trails. Only couriers outside of town can be robbed.
##
## Every in-game minute there's a chance someone out there gets held up:
## - 0.5% for the first 30 minutes after the outskirts open,
## - then 3%, plus more for a wagon and for valuable cargo.
## And if an hour of play goes by with no robbery, a timer of up to 30
## minutes starts, and a robbery happens for sure when it runs out.
##
## Milestone 7: gangs work their own stretches of country (DangerData.GANGS),
## guards drive them off, the difficulty setting decides how much they take,
## and robberies can be reported to the Sheriff.
##
## Bandits take 50% to all of the cash and cargo (by difficulty),
## and always at least one piece of cargo worth $10 or more. Cash is only
## taken from your own courier, who carries the company strongbox.

const ROLL_INTERVAL := 60.0  ## One in-game minute.
const EARLY_PERIOD := 1800.0  ## The first 30 minutes after the outskirts open.
const EARLY_CHANCE := 0.005
const BASE_CHANCE := 0.03
const WAGON_CHANCE := 0.015  ## Extra when the wagon is out there.
const CHANCE_PER_CARGO_DOLLAR := 0.0005  ## Extra for each $ of cargo out there.
const MAX_CHANCE := 0.12
const QUIET_TIME_FOR_SURE_ROBBERY := 3600.0  ## An hour with no robbery...
const SURE_ROBBERY_WINDOW := 1800.0  ## ...then one within 30 minutes.
## Share of cash and cargo taken: from MIN_SHARE up to all of it.
## A difficulty setting will change MIN_SHARE later.
const MIN_SHARE := 0.5
const MIN_VALUABLE := 10  ## Bandits always take at least one item worth this.

var main: Node  ## main.gd, for the list of couriers.
var _timer := 0.0


func _process(delta: float) -> void:
	if not GameState.has_outskirts or delta <= 0.0:
		return
	_arm_sure_robbery()
	var victims := _possible_victims()
	if GameState.guaranteed_robbery_at >= 0.0 and GameState.play_time >= GameState.guaranteed_robbery_at and not victims.is_empty():
		rob(_pick_victim(victims))
		return
	_timer += delta
	if _timer < ROLL_INTERVAL:
		return
	_timer = 0.0
	if not victims.is_empty() and randf() < chance(victims):
		rob(_pick_victim(victims))


## After a quiet spell with no robbery (an hour on Normal), set the sure
## robbery somewhere in the next 30 minutes.
func _arm_sure_robbery() -> void:
	if GameState.guaranteed_robbery_at >= 0.0:
		return
	var since := GameState.last_robbery_time if GameState.last_robbery_time >= 0.0 else GameState.outskirts_open_time
	var quiet: float = GameState.difficulty_info().get("sure_after", QUIET_TIME_FOR_SURE_ROBBERY)
	if since >= 0.0 and GameState.play_time - since >= quiet:
		GameState.guaranteed_robbery_at = GameState.play_time + randf() * SURE_ROBBERY_WINDOW


func _possible_victims() -> Array:
	# Nobody is held up close to one of your way stations.
	return main.couriers.filter(func(c: Courier) -> bool: return c.is_out_of_town() and not main.near_way_station(c.position))


## The gang whose stretch of country this is, or "" (just drifters).
func gang_at(pos: Vector2) -> String:
	var tile := Vector2(TownMap.world_to_tile(pos))
	for key in DangerData.GANGS:
		var g: Dictionary = DangerData.GANGS[key]
		if GameState.gang_active(key) and tile.distance_to(Vector2(g.center)) <= float(g.radius):
			return key
	return ""


## How much likelier this courier is to be held up than average: the gang
## country it's in, guards, its nerves and the dark.
func risk(c: Courier) -> float:
	var g := gang_at(c.position)
	var f := DangerData.OUTSIDE_GANG_AREA
	if g != "":
		f = DangerData.IN_GANG_AREA * (DangerData.PATROL_FACTOR if GameState.gang_patrolled(g) else 1.0)
	if is_guarded(c):
		f *= DangerData.GUARD_ROBBERY_FACTOR
	if c.trait_key == "brave":
		f *= 0.5
	if GameState.is_night():
		f *= DangerData.NIGHT_ROBBERY
	return f


func is_guarded(c: Courier) -> bool:
	return GameState.has_escort(c.courier_name) or (c.is_wagon and GameState.has_shotgun)


## Chance of a robbery this minute.
func chance(victims: Array) -> float:
	var mult: float = GameState.difficulty_info().robbery * float(GameState.weather_info().robbery)
	var area := 0.0
	for c: Courier in victims:
		area += risk(c)
	area /= victims.size()
	if GameState.play_time - GameState.outskirts_open_time < EARLY_PERIOD:
		return EARLY_CHANCE * mult * area
	var p := BASE_CHANCE
	var cargo := 0
	for c: Courier in victims:
		if c.is_wagon:
			p += WAGON_CHANCE
		cargo += _value(c)
		if c.is_player:
			cargo += maxi(GameState.money, 0) / 10  # A fat strongbox draws attention too.
	return minf((p + cargo * CHANCE_PER_CARGO_DOLLAR) * mult * area, MAX_CHANCE * DangerData.IN_GANG_AREA)


## What bandits think a courier's load is worth.
func _value(c: Courier) -> int:
	var total := 0
	for o in c.carried:
		total += o.lure()
	return total


## Richer targets, in gang country, are likelier.
func _pick_victim(victims: Array) -> Courier:
	var total := 0.0
	var weights: Array[float] = []
	for c: Courier in victims:
		var w := (10.0 + _value(c) + (50.0 if c.is_wagon else 0.0) + (GameState.money if c.is_player else c.cash) / 10.0) * risk(c)
		weights.append(w)
		total += w
	var roll := randf() * total
	for i in victims.size():
		roll -= weights[i]
		if roll <= 0.0:
			return victims[i]
	return victims[-1]


func rob(victim: Courier) -> void:
	GameState.last_robbery_time = GameState.play_time
	GameState.guaranteed_robbery_at = -1.0
	_timer = 0.0
	var gang := gang_at(victim.position)
	var gang_label := DangerData.gang_name(gang) if gang != "" else "Bandits"
	var who := "you" if victim.is_player else victim.courier_name
	Sound.play("bang")
	GameState.stat_add("held_up")
	# A guard may see them off.
	if is_guarded(victim) and randf() < DangerData.GUARD_DRIVE_OFF:
		var guard := "shotgun rider" if victim.is_wagon and GameState.has_shotgun else "escort"
		get_tree().call_group("hud", "show_letter", "Hold-up foiled!",
			"%s tried to hold %s up out on the trail, but your %s fired a few shots and they scattered. Nothing was taken." % [gang_label, who, guard])
		GameState.add_news("%s try to rob a %s courier, but a %s drives them off." % [gang_label, GameState.company_name, guard], 6)
		return
	var diff := GameState.difficulty_info()
	var share := randf_range(float(diff.min_share), float(diff.max_share))
	var lines: Array[String] = []
	var loss := 0
	var cash_lost := 0
	var cargo_lost := 0
	var owed := 0  ## Cash on delivery money that has to be paid back to senders.
	# Cash: your own courier carries the strongbox, a hired one only its own
	# purse of the day's takings.
	if victim.is_player and GameState.money > 0:
		var cash := ceili(GameState.money * share)
		GameState.money -= cash
		GameState.record_expense("Robbed", cash)
		GameState.money_changed.emit(GameState.money)
		lines.append("$%d in cash" % cash)
		cash_lost = cash
	elif not victim.is_player and victim.cash > 0:
		var cash := ceili(victim.cash * share)
		victim.cash -= cash
		GameState.record_expense("Robbed", cash)
		lines.append("$%d from %s's purse" % [cash, victim.courier_name])
		cash_lost = cash
	# Cargo: each piece is taken with that share, and always one worth $10+.
	var taken: Array[Order] = []
	for o in victim.carried:
		if randf() < share:
			taken.append(o)
	var valuable := victim.carried.filter(func(o: Order) -> bool: return o.lure() >= MIN_VALUABLE)
	if not valuable.is_empty() and not taken.any(func(o: Order) -> bool: return o.lure() >= MIN_VALUABLE):
		taken.append(valuable.pick_random())
	for o in taken:
		victim.lose_order(o)
		var rep_hit := CompanyData.REP_ROBBED_ITEM * (3.0 if o.is_valuable() else 1.0)
		GameState.change_rep(main.rep_town(main.town_map.find_building(o.destination)), rep_hit)
		if o.is_payment():
			owed += o.cod_amount
			lines.append("$%d of cash-on-delivery money for the %s" % [o.cod_amount, o.destination])
		else:
			lines.append("%s for the %s ($%d)" % [o.cargo_name().to_lower(), o.destination, o.pay])
			cargo_lost += o.pay
	loss = cash_lost + cargo_lost + owed
	GameState.stat_add("robbed_loss", loss)
	var body := "%s held %s up out on the trail" % [gang_label, who]
	if victim.is_wagon:
		body += " and went through the %s" % GameState.wagon_name().to_lower()
	if lines.is_empty():
		body += ", but rode off empty-handed. Lucky this time."
	else:
		body += ". They took:\n\n- " + "\n- ".join(lines)
	if owed > 0:
		GameState.pay_bill(owed, "Robbed")
		body += "\n\nThe senders still have to be paid their $%d, so the company pays it." % owed
	if loss > 0 and GameState.is_insured():
		var payout := roundi(cargo_lost * DangerData.INSURANCE_CARGO_SHARE + owed * DangerData.INSURANCE_CARGO_SHARE + cash_lost * DangerData.INSURANCE_CASH_SHARE)
		if payout > 0:
			GameState.add_money(payout, "Insurance")
			body += "\n\nYour insurance pays out $%d." % payout
	if randf() < DangerData.ROBBERY_INJURY_CHANCE:
		victim.hurt(randf_range(0.3, 0.6))
		body += "\n\n%s got roughed up and will be slow until healed. The Doctor in %s can patch them up." % [
			"You" if victim.is_player else victim.courier_name, TownMap.HOME_NAME]
	GameState.add_news("Hold-up on the trail! %s rob %s of %s%s." % [gang_label, "a " + GameState.company_name + " courier" if not victim.is_player else GameState.company_name + "'s own boss",
		"$%d in cash and goods" % loss if loss > 0 else "nothing at all", ", and the courier is hurt" if victim.injury > 0.25 else ""], 8 if loss >= 50 else 6)
	GameState.robbery_reports.append({"gang": gang, "loss": loss, "who": victim.courier_name, "day": GameState.day})
	GameState.dangers_changed.emit()
	if gang != "" and not GameState.known_gangs.has(gang):
		body += "\n\nFolks say %s work %s." % [gang_label, DangerData.GANGS[gang].where]
	body += "\n\nReport it at the Sheriff's office in %s for a reward. Guards, lanterns and the Bank's insurance help too." % TownMap.HOME_NAME
	get_tree().call_group("hud", "show_letter", "Robbed!", body)
