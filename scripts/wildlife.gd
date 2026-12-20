class_name Wildlife
extends Node2D
## Milestone 7: wild animals out in the country, and the danger marks on the
## map (gang country you know about, hideouts, flooded fords, a snowed-in pass).
##
## - Wolf packs roam the wild country. By day they keep their distance; at night
##   they chase anyone on foot (who climbs a tree and loses time) and spook
##   horses (which bolt and burn feed). They leave wagons alone.
## - Grizzlies live in the hills and charge walkers and riders. They sleep
##   through the winter.
## - Rattlesnakes lurk on rough ground and sand and throw riders from the saddle.
## - Buffalo herds drift across the territory's plains and slow anything that
##   tries to pass through them.
## Escorts and shotgun riders drive wolves and bears off.

var town_map: TownMap
var main: Node
const WOLF := preload("res://art/wolf.png")
const BEAR := preload("res://art/bear.png")
const BUFFALO := preload("res://art/buffalo.png")
const TENT := preload("res://art/tent.png")

var animals: Array = []  ## [{"kind", "home", "pos", "target", "cooldown", "chasing", "wander"}]
var _check := 0.0
var _redraw := 0.0
var _snake_timer := 0.0


func _ready() -> void:
	add_to_group("wildlife")
	z_index = 2
	GameState.dangers_changed.connect(queue_redraw)
	GameState.weather_changed.connect(queue_redraw)


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 5.0
		_populate()
	for a in animals:
		_move(a, delta)
	_snake_timer += delta
	if _snake_timer >= 1.0:
		_snake_timer = 0.0
		_check_snakes()
	_redraw -= delta
	if _redraw <= 0.0:
		_redraw = 0.05
		queue_redraw()


# --- Who lives where ------------------------------------------------------------------

func _wanted(kind: String) -> int:
	var data: Dictionary = DangerData.ANIMALS[kind]
	if not GameState.has_outskirts:
		return 0
	if data.get("needs", "") == "territory" and not GameState.has_territory:
		return 0
	if kind == "bear" and GameState.season() == "Winter":
		return 0  # Asleep.
	var n: int = data.count
	if kind == "wolves" and GameState.has_territory:
		n += 3
	if kind == "bear" and GameState.has_territory:
		n += 1
	return n


func _populate() -> void:
	for kind in DangerData.ANIMALS:
		var have := animals.filter(func(a: Dictionary) -> bool: return a.kind == kind)
		var want := _wanted(kind)
		if have.size() > want:
			for i in have.size() - want:
				animals.erase(have[i])
			continue
		for i in want - have.size():
			var home := _find_home(kind)
			if home != Vector2.INF:
				animals.append({"kind": kind, "home": home, "pos": home, "target": home, "cooldown": 0.0,
					"chasing": null, "wander": randf() * 5.0})


## A random spot that suits the animal, or Vector2.INF.
func _find_home(kind: String) -> Vector2:
	var area := town_map.camera_bounds()
	var data: Dictionary = DangerData.ANIMALS[kind]
	for attempt in 300:
		var tile := Vector2i(randi_range(int(area.position.x / TownMap.TILE), int(area.end.x / TownMap.TILE) - 1),
			randi_range(int(area.position.y / TownMap.TILE), int(area.end.y / TownMap.TILE) - 1))
		if not town_map.can_walk(TownMap.tile_to_world(tile)):
			continue
		var keep_away := 16
		var near_town := false
		for t in town_map.towns():
			if town_map.town_tile_rect(t).grow(keep_away).has_point(tile):
				near_town = true
				break
		if near_town:
			continue
		var t := town_map.terrain_at(tile)
		match data.homes:
			"wild":
				if t != TownMap.Terrain.GRASS and t != TownMap.Terrain.ROUGH:
					continue
			"hills":
				if t != TownMap.Terrain.ROUGH:
					continue
				var hills := Vector2(tile).distance_to(Vector2(TownMap.MINE_HILLS_CENTER)) < 16.0
				if not hills and not _near_mountains(tile):
					continue
			"plains":
				if t != TownMap.Terrain.GRASS or (tile.y < TownMap.REGION_SIZE.y and tile.x < TownMap.REGION_SIZE.x):
					continue
		return TownMap.tile_to_world(tile)
	return Vector2.INF


func _near_mountains(tile: Vector2i) -> bool:
	for d in [Vector2i(4, 0), Vector2i(-4, 0), Vector2i(0, 4), Vector2i(0, -4), Vector2i(3, 3), Vector2i(-3, -3)]:
		if town_map.terrain_at(tile + d) == TownMap.Terrain.MOUNTAIN:
			return true
	return false


# --- Moving about ---------------------------------------------------------------------

func _notice_tiles(a: Dictionary) -> float:
	var data: Dictionary = DangerData.ANIMALS[a.kind]
	var n: float = data.notice
	if a.kind == "wolves" and not GameState.is_night():
		n /= float(data.night_boost)
	return n


func _move(a: Dictionary, delta: float) -> void:
	var data: Dictionary = DangerData.ANIMALS[a.kind]
	if a.cooldown > 0.0:
		a.cooldown -= delta
	var speed: float = data.speed
	var prey: Courier = null
	if a.kind != "buffalo" and a.cooldown <= 0.0:
		prey = _nearest_prey(a)
	if prey:
		a.target = prey.position
		var chase := 1.0
		if a.kind == "wolves":
			chase = 1.9 if GameState.is_night() else 0.0
		elif a.kind == "bear":
			chase = 2.6
		speed *= chase
		var reach := TownMap.TILE * 1.2
		if a.kind == "wolves" and prey.rides_horse():
			reach = _notice_tiles(a) * TownMap.TILE  # A horse smells them and bolts.
		if a.pos.distance_to(prey.position) <= reach:
			_encounter(a, prey)
			return
	else:
		a.wander -= delta
		if a.wander <= 0.0 or a.pos.distance_to(a.target) < 2.0:
			a.wander = randf_range(6.0, 14.0)
			_new_target(a)
	if speed <= 0.0:
		return
	var next: Vector2 = a.pos.move_toward(a.target, speed * delta)
	if town_map.can_walk(next) and not town_map.in_any_town(next, 6 * TownMap.TILE):
		a.pos = next
	else:
		_new_target(a)


func _new_target(a: Dictionary) -> void:
	var range_tiles := 14.0 if a.kind != "buffalo" else 24.0
	for attempt in 8:
		var t: Vector2 = a.home + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * range_tiles * TownMap.TILE
		if town_map.can_walk(t):
			a.target = t
			return
	a.target = a.home


## The closest courier out in the country this animal would go after, or null.
func _nearest_prey(a: Dictionary) -> Courier:
	var notice := _notice_tiles(a) * TownMap.TILE
	if notice <= 0.0:
		return null
	var best: Courier = null
	var best_d := notice
	for c: Courier in main.couriers:
		if c.is_wagon and a.kind == "wolves":
			continue
		if c.is_camping() or c.is_stunned() or not c.is_out_of_town():
			continue
		var d: float = a.pos.distance_to(c.position)
		if d <= best_d:
			best_d = d
			best = c
	return best


# --- Run-ins --------------------------------------------------------------------------

func _encounter(a: Dictionary, c: Courier) -> void:
	a.cooldown = float(DangerData.ANIMALS[a.kind].get("cooldown", 90.0))
	# Run off, away from the courier.
	a.target = a.pos + (a.pos - c.position).normalized() * 12.0 * TownMap.TILE
	a.wander = 10.0
	var who := c.courier_name
	var whose := _poss(c)
	var what := "wolves" if a.kind == "wolves" else "a grizzly"
	if main.bandits.is_guarded(c):
		_hint("%s %s fired a shot and %s ran off." % [whose, "shotgun rider" if c.is_wagon else "escort", what])
		return
	var mult: float = GameState.difficulty_info().get("animals", 1.0)
	if randf() > mult:
		_hint("%s spotted %s in time and gave them a wide berth." % [who, what])
		return
	var hard := maxf(1.0, mult)
	GameState.stat_add("animals")
	if a.kind == "wolves":
		Sound.play("howl", -4.0)
		if c.rides_horse():
			var h: Dictionary = GameState.horses[c.horse]
			h.hunger = minf(1.0, float(h.hunger) + DangerData.WOLVES_HORSE_HUNGER)
			GameState.gear_changed.emit()
			_hint("Wolves! %s horse %s bolted and outran them, but it's worn out and hungrier." % [whose, c.horse_name()])
		else:
			c.stun(DangerData.SCARE_WOLVES_FOOT * hard, "up a tree, waiting for the wolves to leave")
			if randf() < 0.3:
				c.hurt(0.25)
			_hint("Wolves! %s climbed a tree to wait them out." % who)
		return
	# A bear.
	if c.is_wagon:
		c.stun(6.0 * hard, "calming the team after a bear")
		_hint("A grizzly spooked %s team. They'll be moving again soon." % whose.to_lower())
	elif c.rides_horse():
		c.stun(10.0 * hard, "thrown from the saddle by a spooked horse")
		if randf() < 0.3:
			c.hurt(0.3)
		_hint("A grizzly charged! %s horse threw its rider and ran off a way." % whose)
	else:
		c.stun(DangerData.SCARE_BEAR * hard, "hiding from a grizzly")
		var lost := ""
		var food := c.carried.filter(func(o: Order) -> bool: return o.is_parcel())
		if not food.is_empty() and randf() < DangerData.BEAR_DROP_CHANCE:
			var o: Order = food.pick_random()
			c.lose_order(o)
			GameState.change_rep(main.rep_town(town_map.find_building(o.destination)), CompanyData.REP_ROBBED_ITEM)
			lost = " It tore open the %s for the %s." % [o.cargo_name().to_lower(), o.destination]
		if randf() < 0.5:
			c.hurt(0.5)
			lost += " %s got clawed and needs the Doctor." % who
		_hint("A grizzly charged %s!%s" % [who, lost])


## Riders on rough ground and sand can startle a rattlesnake.
func _check_snakes() -> void:
	if not GameState.has_outskirts or GameState.season() == "Winter":
		return
	var chance := DangerData.SNAKE_CHANCE * float(GameState.difficulty_info().get("animals", 1.0))
	if GameState.season() == "Summer":
		chance *= 2.0
	for c: Courier in main.couriers:
		if not c.rides_horse() or c.is_stunned() or c.is_camping() or not c.is_out_of_town():
			continue
		if not DangerData.SNAKE_GROUND.has(town_map.terrain_at(TownMap.world_to_tile(c.position))):
			continue
		if randf() < chance:
			GameState.stat_add("animals")
			c.stun(DangerData.SCARE_SNAKE, "thrown when the horse shied at a rattlesnake")
			var broke := false
			for o in c.carried:
				if o.special == "fragile":
					o.damage = minf(1.0, o.damage + DangerData.SNAKE_FRAGILE_DAMAGE)
					broke = true
			if randf() < 0.25:
				c.hurt(0.2)
			_hint("Rattlesnake! %s horse shied and threw its rider.%s" % [_poss(c), " Something fragile cracked." if broke else ""])


## Buffalo in the way: anything passing through a herd crawls.
func herd_factor(pos: Vector2) -> float:
	for a in animals:
		if a.kind == "buffalo" and a.pos.distance_to(pos) <= float(DangerData.ANIMALS.buffalo.herd_radius) * TownMap.TILE:
			return DangerData.HERD_SLOW
	return 1.0


## "Your" or "Rosa's".
static func _poss(c: Courier) -> String:
	return "Your" if c.is_player else c.courier_name + "'s"


func _hint(text: String) -> void:
	get_tree().call_group("hud", "show_hint", text)


# --- Drawing ----------------------------------------------------------------------------

func _seen(pos: Vector2) -> bool:
	return town_map.fog == null or town_map.fog.is_explored(TownMap.world_to_tile(pos))


func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	var zoom := cam.zoom.x if cam else 1.0
	var far := zoom < 0.9
	var s := 1.0 / zoom if far else 1.0
	_draw_closures(far)
	_draw_gangs(s * (1.6 if far else 1.0))
	for a in animals:
		if _seen(a.pos):
			_draw_animal(a, s, far)


func _draw_closures(far: bool) -> void:
	var flood := GameState.is_closed("ford")
	var pass_closed := GameState.is_closed("pass") or GameState.is_closed("pass_wagon")
	if not flood and not pass_closed:
		return
	for tile in town_map._closable_tiles:
		var t := town_map.terrain_at(tile)
		var col := Color(0, 0, 0, 0)
		if t == TownMap.Terrain.FORD and flood:
			col = Color(0.25, 0.4, 0.75, 0.55)
		elif t == TownMap.Terrain.PASS and pass_closed:
			col = Color(0.95, 0.95, 1.0, 0.5) if GameState.weather_info().get("closes", []).size() > 0 else Color(0.45, 0.35, 0.25, 0.6)
		if col.a > 0.0:
			draw_rect(Rect2(Vector2(tile * TownMap.TILE), Vector2(TownMap.TILE, TownMap.TILE)), col)


func _draw_gangs(s: float) -> void:
	var font := ThemeDB.fallback_font
	for key in DangerData.GANGS:
		var g: Dictionary = DangerData.GANGS[key]
		var center := TownMap.tile_to_world(g.center)
		if GameState.known_gangs.has(key) and GameState.gang_active(key):
			var col := Color(0.85, 0.2, 0.15, 0.55) if not GameState.gang_patrolled(key) else Color(0.9, 0.7, 0.2, 0.5)
			draw_arc(center, float(g.radius) * TownMap.TILE, 0, TAU, 64, col, 2.0 * s)
			var label: String = g.name + ("  (Sheriff patrolling)" if GameState.gang_patrolled(key) else "")
			if GameState.posses.has(key):
				label += "  (posse riding)"
			var fs := roundi(12 * s)
			var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, center + Vector2(-w / 2.0, -float(g.radius) * TownMap.TILE - 4 * s), label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.8, 0.7, 0.9))
		if GameState.hideouts_known.has(key) and GameState.gang_active(key):
			var h := TownMap.tile_to_world(g.hideout)
			s *= 1.5
			# A dark tent with a red flag.
			draw_set_transform(h, 0.0, Vector2(s, s))
			draw_texture_rect_region(TENT, Rect2(-12, -14, 24, 18), Rect2(24, 0, 24, 18))
			draw_set_transform(Vector2.ZERO)
			draw_line(h + Vector2(0, -13) * s, h + Vector2(0, -22) * s, Color("2a1a10"), 1.5 * s)
			draw_rect(Rect2(h + Vector2(0, -22) * s, Vector2(6, 4) * s), Color("c03030"))
			var fs2 := roundi(8 * s)
			draw_string(font, h + Vector2(-16, 13) * s, "Hideout", HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color("ffb0a0"))
			s /= 1.5


func _draw_animal(a: Dictionary, s: float, far: bool) -> void:
	var p: Vector2 = a.pos
	var moving := (a.target as Vector2).distance_to(p) > 2.0
	var facing := -1.0 if (a.target as Vector2).x < p.x - 0.5 else 1.0
	var t := Time.get_ticks_msec() / 220.0
	match a.kind:
		"wolves":
			for i in 3:
				var o := Vector2(i * 7 - 7, (i % 2) * 4) * s
				_sprite(WOLF, Vector2(16, 11), p + o, s, facing, int(t + i) % 2 if moving else 0)
		"bear":
			_sprite(BEAR, Vector2(22, 15), p, s, facing, int(t) % 2 if moving else 0)
		"buffalo":
			var r: float = float(DangerData.ANIMALS.buffalo.herd_radius) * TownMap.TILE
			if far:
				draw_circle(p, r, Color(0.3, 0.2, 0.12, 0.35))
			for i in 9:
				var ang := i * 2.4
				var o := Vector2(cos(ang), sin(ang)) * (r * 0.25 + (i % 3) * r * 0.22)
				_sprite(BUFFALO, Vector2(20, 14), p + o, s, facing, int(t * 0.7 + i) % 2 if moving else 0)


## One animal sprite standing on `at`, mirrored to face left when `facing` is -1.
func _sprite(tex: Texture2D, cell: Vector2, at: Vector2, s: float, facing: float, frame: int) -> void:
	draw_set_transform(at, 0.0, Vector2(s * facing, s))
	draw_texture_rect_region(tex, Rect2(Vector2(-cell.x / 2.0, -cell.y), cell), Rect2(Vector2(frame * cell.x, 0), cell))
	draw_set_transform(Vector2.ZERO)
