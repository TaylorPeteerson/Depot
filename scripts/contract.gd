class_name Contract
extends RefCounted
## A standing deal with a customer: the same shipment, again and again.
## Constant contracts repeat on a schedule until you cancel them. Fixed
## contracts run a set number of shipments and pay a bonus when finished.
## While a contract is running, a new shipment shows up in the orders list
## each time it's due. If the last one still hasn't arrived, that's a strike.

const MAX_STRIKES := 3

var id: int
var client: String  ## Who it's for, e.g. "Sawmill".
var title: String
var pickup: String
var destination: String
var size: Order.Size = Order.Size.LETTER
var pay_each: int
var interval: float  ## In-game seconds between shipments.
var runs_total := 0  ## 0 = constant (no end).
var bonus := 0  ## Paid when a fixed contract is finished.

var active := false
var runs_done := 0
var strikes := 0
var timer := 0.0  ## Seconds until the next shipment is due.
var pending_id := 0  ## The shipment out right now, or 0.
var courier := ""  ## Name of the courier who always takes this contract's shipments, or "" for anyone.
## Milestone 9: a government mail contract (RiverData.GOV_CONTRACTS key), or "".
var gov_key := ""


func is_government() -> bool:
	return gov_key != ""


func is_constant() -> bool:
	return runs_total == 0


func every_text() -> String:
	return "every %d min" % maxi(1, roundi(interval / 60.0)) if interval >= 90.0 else "every %d s" % roundi(interval)


func describe() -> String:
	var what: String = Order.SIZE_NAMES[size].to_lower()
	if size == Order.Size.PASSENGER:
		what = "a passenger"
	elif size == Order.Size.LETTER:
		what = "a letter"
	elif size == Order.Size.FREIGHT:
		what = "a load of freight (%d LS)" % Order.SPACE[size]
	else:
		what = "a %s (%d LS)" % [what, Order.SPACE[size]]
	var text := "%s from the %s to the %s, %s. $%d each." % [what, pickup, destination, every_text(), pay_each]
	text = text.substr(0, 1).to_upper() + text.substr(1)
	if is_constant():
		text += " Ongoing until you cancel."
	else:
		text += " %d shipments, then a $%d bonus." % [runs_total, bonus]
	return text


func progress_text() -> String:
	var parts: Array[String] = []
	if is_constant():
		parts.append("%d delivered" % runs_done)
	else:
		parts.append("%d/%d delivered" % [runs_done, runs_total])
	parts.append("strikes %d/%d" % [strikes, MAX_STRIKES])
	if pending_id != 0:
		parts.append("shipment out now")
	else:
		parts.append("next in %d s" % ceili(maxf(timer, 0.0)))
	return "  ·  ".join(parts)


func to_dict() -> Dictionary:
	return {"id": id, "client": client, "title": title, "pickup": pickup, "destination": destination,
		"size": size, "pay_each": pay_each, "interval": interval, "runs_total": runs_total, "bonus": bonus,
		"active": active, "runs_done": runs_done, "strikes": strikes, "timer": timer, "pending_id": pending_id, "courier": courier, "gov_key": gov_key}


static func from_dict(d: Dictionary) -> Contract:
	var c := Contract.new()
	c.id = int(d.id)
	c.client = d.client
	c.title = d.title
	c.pickup = d.pickup
	c.destination = d.destination
	c.size = int(d.size) as Order.Size
	c.pay_each = int(d.pay_each)
	c.interval = float(d.interval)
	c.runs_total = int(d.runs_total)
	c.bonus = int(d.bonus)
	c.active = d.active
	c.runs_done = int(d.runs_done)
	c.strikes = int(d.strikes)
	c.timer = float(d.timer)
	c.pending_id = int(d.pending_id)
	c.courier = d.get("courier", "")
	c.gov_key = d.get("gov_key", "")
	return c
