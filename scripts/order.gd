class_name Order
extends RefCounted
## One delivery job: something to carry from a pickup building to a destination.

enum Cargo { MAIL, PARCEL, FREIGHT, PASSENGER, TELEGRAM, VALUABLE, PAYMENT }
enum Size { LETTER, SMALL, MEDIUM, LARGE, XLARGE, FREIGHT, PASSENGER, TELEGRAM, SACK, VALUABLE, PAYMENT }

## Letter spaces (LS) each size takes up in a bag.
const SPACE := {
	Size.LETTER: 1,
	Size.SMALL: 3,
	Size.MEDIUM: 5,
	Size.LARGE: 7,
	Size.XLARGE: 13,  # Too big to carry on foot: needs a hand cart.
	Size.FREIGHT: 20,  # Crates of lumber, ore, grain. Cargo wagon only.
	Size.PASSENGER: 1,  # One seat. Stagecoach only.
	Size.TELEGRAM: 1,  # An urgent message for the Telegraph Office.
	Size.SACK: 4,  # A sack of mail between two post offices, for a timetabled run.
	Size.VALUABLE: 2,  # A strongbox of gold, silver or payroll. Horse or cargo wagon.
	Size.PAYMENT: 1,  # Cash on delivery money, going back to the sender.
}
const SIZE_NAMES := {
	Size.LETTER: "Letter",
	Size.SMALL: "Small parcel",
	Size.MEDIUM: "Medium parcel",
	Size.LARGE: "Large parcel",
	Size.XLARGE: "Extra large parcel",
	Size.FREIGHT: "Freight",
	Size.PASSENGER: "Passenger",
	Size.TELEGRAM: "Telegram",
	Size.SACK: "Mail sack",
	Size.VALUABLE: "Strongbox",
	Size.PAYMENT: "Payment",
}

var id: int
var cargo: Cargo = Cargo.MAIL
var size: Size = Size.LETTER
var pickup: String  ## Building name where it is collected, e.g. "Post Office".
var destination: String  ## Building name, e.g. "General Store".
var pay: int
var out_of_town := false  ## Goes to or comes from a place outside town.
var section := ""  ## Which part of the orders list it shows in.
var contract_id := 0  ## Set when the order is one shipment of a contract.
var reserved_for := ""  ## A contract's own courier; others working on their own leave it.
var deadline := 0.0  ## GameState.play_time it must arrive by (telegrams), or 0.
var created := 0.0  ## GameState.play_time it was posted.
var branch := ""  ## Posted by this town's branch office, or "".
## Milestone 7: "fragile", "rush" or "cod" for special parcels, else "".
var special := ""
var damage := 0.0  ## Fragile parcels: 0 (perfect) to 1 (ruined).
var cod_amount := 0  ## Cash on delivery: what the customer pays at the door (or carries back).
## Milestone 8: sent by rail. rail_stage 1 = on its way to the depot rail_from,
## 2 = came off the train at rail_to and waits there for the last stretch.
var rail_stage := 0
var rail_from := ""
var rail_to := ""
var origin := ""  ## Where it was first picked up, once it has been on a train.
## Milestone 9: which line it rides, "rail" or "river" (steamboats).
var rail_line_key := ""
## Milestone 9: "import" for goods off the ships at the port, else "".
var tag := ""


func _init(p_id: int, p_pickup: String, p_destination: String, p_pay: int, p_size: Size = Size.LETTER) -> void:
	id = p_id
	pickup = p_pickup
	destination = p_destination
	pay = p_pay
	size = p_size
	created = GameState.play_time
	match p_size:
		Size.LETTER, Size.SACK: cargo = Cargo.MAIL
		Size.FREIGHT: cargo = Cargo.FREIGHT
		Size.PASSENGER: cargo = Cargo.PASSENGER
		Size.TELEGRAM: cargo = Cargo.TELEGRAM
		Size.VALUABLE: cargo = Cargo.VALUABLE
		Size.PAYMENT: cargo = Cargo.PAYMENT
		_: cargo = Cargo.PARCEL


## Where the courier carrying it drops it off: the depot, on its way to a train.
func drop_at() -> String:
	return rail_from if rail_stage == 1 else destination


## Where it first came from (for pay and reputation).
func first_pickup() -> String:
	return origin if origin != "" else pickup


## "rail" or "river": the line it's riding (or going to ride).
func rail_line() -> String:
	return rail_line_key if rail_line_key != "" else "rail"


## Letter spaces this order takes up.
func space() -> int:
	return SPACE[size]


func is_parcel() -> bool:
	return cargo == Cargo.PARCEL


func is_freight() -> bool:
	return cargo == Cargo.FREIGHT


func is_telegram() -> bool:
	return cargo == Cargo.TELEGRAM


## Seconds left before it's too late, or INF if there's no rush.
func time_left() -> float:
	return deadline - GameState.play_time if deadline > 0.0 else INF


func is_valuable() -> bool:
	return cargo == Cargo.VALUABLE


func is_payment() -> bool:
	return cargo == Cargo.PAYMENT


## Has a deadline: telegrams and rush parcels.
func has_deadline() -> bool:
	return deadline > 0.0


## What bandits think it's worth.
func lure() -> int:
	if is_valuable():
		return pay * DangerData.VALUABLE_LURE
	if is_payment():
		return cod_amount
	return pay


## "Fragile, 20% damaged" style tag, or "".
func special_tag() -> String:
	match special:
		"fragile":
			return "Fragile" + (", %d%% damaged" % roundi(damage * 100.0) if damage >= 0.01 else "")
		"rush":
			return "Rush, +$%d if on time" % rush_bonus()
		"cod":
			return "Cash on delivery: collect $%d" % cod_amount
	return ""


func rush_bonus() -> int:
	return roundi(pay * DangerData.RUSH_BONUS)


func is_passenger() -> bool:
	return cargo == Cargo.PASSENGER


## Heavy things that slow you down: parcels and freight.
func is_heavy() -> bool:
	return cargo == Cargo.PARCEL or cargo == Cargo.FREIGHT


## Seats for passengers, letter spaces for everything else.
func unit() -> String:
	return "seat" if is_passenger() else "LS"


func cargo_name() -> String:
	return SIZE_NAMES[size]


func describe() -> String:
	if is_passenger():
		return "Passenger: %s to %s" % [pickup, destination]
	if is_telegram():
		return "Telegram: %s to %s" % [pickup, destination]
	if is_payment():
		return "Payment ($%d): back to the %s" % [cod_amount, destination]
	if is_valuable():
		return "Strongbox: %s to %s" % [pickup, destination]
	if special != "" and is_parcel():
		return "%s %s: %s to %s" % [DangerData.SPECIAL_NAMES[special], cargo_name().to_lower(), pickup, destination]
	if tag == "import":
		return "Imported %s: %s to %s" % [cargo_name().to_lower(), pickup, destination]
	if rail_stage == 2:
		return "%s off the %s: %s to %s" % [cargo_name(), "train" if rail_line() == "rail" else "boat", pickup, destination]
	if is_parcel() or is_freight() or size == Size.SACK:
		return "%s: %s to %s" % [cargo_name(), pickup, destination]
	if pickup != "Post Office":
		return "Letter: %s to %s" % [pickup, destination]
	return "Letter to %s" % destination


func to_dict() -> Dictionary:
	return {"id": id, "size": size, "pickup": pickup, "destination": destination, "pay": pay,
		"out_of_town": out_of_town, "section": section, "contract_id": contract_id, "deadline": deadline,
		"created": created, "branch": branch,
		"special": special, "damage": damage, "cod_amount": cod_amount,
		"rail_stage": rail_stage, "rail_from": rail_from, "rail_to": rail_to, "origin": origin,
		"rail_line": rail_line_key, "tag": tag}


static func from_dict(d: Dictionary) -> Order:
	var o := Order.new(int(d.id), d.pickup, d.destination, int(d.pay), int(d.size) as Size)
	o.out_of_town = d.get("out_of_town", false)
	o.section = d.get("section", "")
	o.contract_id = int(d.get("contract_id", 0))
	o.deadline = float(d.get("deadline", 0.0))
	o.created = float(d.get("created", GameState.play_time))
	o.branch = d.get("branch", "")
	o.special = d.get("special", "")
	o.damage = float(d.get("damage", 0.0))
	o.cod_amount = int(d.get("cod_amount", 0))
	o.rail_stage = int(d.get("rail_stage", 0))
	o.rail_from = d.get("rail_from", "")
	o.rail_to = d.get("rail_to", "")
	o.origin = d.get("origin", "")
	o.rail_line_key = d.get("rail_line", "")
	o.tag = d.get("tag", "")
	return o
