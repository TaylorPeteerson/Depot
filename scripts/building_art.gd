class_name BuildingArt
extends RefCounted
## Draws town buildings as 3/4-view pixel art: a roof seen from above, the
## front wall with siding, windows, a door and (for shops) an awning.
## Each picture fits the building's footprint exactly, so paths and clicks
## don't change. Pictures are made once per building and cached.

const OUT := Color("4a2e25")  ## Warm dark outline (never black).
const ROOFS := [
	[Color("9a5e45"), Color("b5734f"), Color("7c4836")],
	[Color("8a4a3a"), Color("a65b45"), Color("6d382c")],
	[Color("8f6b4c"), Color("a98564"), Color("735541")],
	[Color("6e6a70"), Color("88848a"), Color("57535a")],
]
const AWNINGS := [
	[Color("b9a27e"), Color("cdb894"), Color("9d8664")],
	[Color("8e6f5a"), Color("a6846c"), Color("735645")],
	[Color("a4b0a2"), Color("bcc6b6"), Color("89958a")],
	[Color("b8584a"), Color("e8dcc0"), Color("8a3a30")],
]
const GLASS := Color("7f9fa8")
const GLASS_TOP := Color("a9c3c8")
const LIT := Color("f3c66e")
const LIT_TOP := Color("ffe6a8")
const TRIM := Color("efe3c4")

static var _cache := {}


## The picture for building `b`. `lit` lights the windows (open at night).
static func texture_for(b: TownBuilding, lit: bool, door_side: String) -> Texture2D:
	var key := "%s|%s|%s|%s" % [b.name, lit, b.rect.size, door_side]
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(make(b, lit, door_side))
	return _cache[key]


static func kind_of(b: TownBuilding) -> String:
	var n := b.name
	if "Church" in n or "Mission" in n:
		return "church"
	for k in ["Livery", "Stable", "Barn", "Mill", "Smelter", "Mine", "Warehouse", "Freight", "Cannery"]:
		if k in n:
			return "barn"
	for k in ["House", "Homestead", "Farm", "Ranch", "Shack", "Cabin"]:
		if k in n:
			return "house"
	return "shop"


static func make(b: TownBuilding, lit: bool, door_side: String) -> Image:
	var w := b.rect.size.x * TownMap.TILE
	var h := b.rect.size.y * TownMap.TILE
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(b.name)
	var door_x := int(b.door_world().x - b.world_rect().position.x)
	var kind := kind_of(b)
	match kind:
		"house":
			_house(img, w, h, b, rng, lit, door_side, door_x, false)
		"barn":
			_barn(img, w, h, b, rng, lit, door_side, door_x)
		"church":
			_house(img, w, h, b, rng, lit, door_side, door_x, true)
		_:
			_shop(img, w, h, b, rng, lit, door_side, door_x)
	return img


# --- Building types ---------------------------------------------------------------

## False-front shop: roof behind a tall front wall, sign board, awning, boardwalk.
static func _shop(img: Image, w: int, h: int, b: TownBuilding, rng: RandomNumberGenerator, lit: bool, door_side: String, door_x: int) -> void:
	var roof: Array = ROOFS[rng.randi_range(0, ROOFS.size() - 1)]
	var front_top := clampi(int(h * 0.3), 12, 26)
	_gable_roof(img, 3, 0, w - 6, front_top + 4, roof)
	var wall := b.color.lightened(0.12)
	_box(img, 0, front_top, w, h - front_top, wall)
	_siding(img, 1, front_top + 3, w - 2, h - front_top - 4, wall, rng)
	_box(img, 0, front_top - 1, w, 4, TRIM)  # Cornice.
	_r(img, 1, front_top + 3, w - 2, 1, wall.darkened(0.35))
	# Sign board, with an envelope for post offices.
	var sign_w := mini(w - 12, 40)
	var sx := (w - sign_w) / 2
	var sign_col := Color("f0e2bf")
	if b.is_post_office or "Post Office" in b.name:
		sign_col = Color("3f4f58")
	_box(img, sx, front_top + 5, sign_w, 8, sign_col)
	_r(img, sx + 1, front_top + 6, sign_w - 2, 1, sign_col.lightened(0.15))
	if b.is_post_office or "Post Office" in b.name:
		var ex := w / 2 - 4
		_box(img, ex, front_top + 6, 9, 6, Color("f6eedb"))
		for i in 4:
			img.set_pixel(ex + 1 + i, front_top + 7 + i / 2, Color("a89878"))
			img.set_pixel(ex + 7 - i, front_top + 7 + i / 2, Color("a89878"))
		img.set_pixel(ex + 4, front_top + 9, Color("c0473a"))
	else:
		# Squiggles that read as lettering from a distance.
		var ink := Color("6b2f27")
		var x := sx + 3
		while x < sx + sign_w - 4:
			_r(img, x, front_top + 8, rng.randi_range(2, 3), 2, ink)
			x += 5
	var awning: Array = AWNINGS[rng.randi_range(0, AWNINGS.size() - 1)]
	var aw_y := h - 20
	var upper := aw_y - (front_top + 14)
	if upper >= 9:
		# Upper-storey windows with shutters.
		var n := maxi(1, w / 34)
		for i in n:
			var cx := int((i + 0.5) * w / float(n))
			_window(img, cx - 5, front_top + 15, 10, mini(10, upper), lit, rng.randf() < 0.5)
	# Ground floor: door and shop windows under the awning.
	var floor_y := aw_y + 7
	if door_side == "south":
		_door(img, door_x - 4, h - 15, 9, 13)
	elif door_side == "east":
		_door(img, w - 10, h - 15, 8, 13)
	elif door_side == "west":
		_door(img, 2, h - 15, 8, 13)
	for wx in _window_spots(w, door_x if door_side == "south" else -99, 14):
		_window(img, wx, floor_y + 1, 12, 8, lit, false)
	_awning(img, -0, aw_y, w, awning)
	_shade(img, 1, aw_y + 6, w - 2, h - aw_y - 9, 0.22)
	for px in [1, w - 4]:
		_box(img, px, aw_y + 5, 3, h - aw_y - 6, Color("9a6a43"))
	_boardwalk(img, 0, h - 3, w)


## A house or church: a pitched roof seen from the front, a porch-height wall.
static func _house(img: Image, w: int, h: int, b: TownBuilding, rng: RandomNumberGenerator, lit: bool, door_side: String, door_x: int, church: bool) -> void:
	var roof: Array = ROOFS[rng.randi_range(0, ROOFS.size() - 1)]
	if church:
		roof = ROOFS[3]
	var wall_top := clampi(int(h * 0.5), 14, h - 18)
	var wall := b.color.lightened(0.1)
	# Front wall.
	_box(img, 1, wall_top, w - 2, h - wall_top, wall)
	_siding(img, 2, wall_top + 1, w - 4, h - wall_top - 2, wall, rng)
	# Roof: one slope facing us, shingle rows, ridge cap and eave.
	_box(img, 0, 2, w, wall_top, roof[0])
	_r(img, 1, 3, w - 2, wall_top - 2, roof[0])
	var row := 0
	for y in range(5, wall_top, 4):
		_r(img, 1, y, w - 2, 1, roof[2])
		_r(img, 1, y - 3, w - 2, 1, roof[1])
		var off := 0 if row % 2 == 0 else 3
		for x in range(1 + off, w - 1, 6):
			_r(img, x, y - 2, 1, 2, roof[2])
		row += 1
	_box(img, -1, 0, w + 2, 4, roof[2])  # Ridge cap.
	_r(img, 0, 1, w, 1, roof[1])
	_r(img, 0, wall_top, w, 1, roof[1].lightened(0.2))  # Eave.
	_r(img, 1, wall_top + 1, w - 2, 2, wall.darkened(0.3))
	if not church and w >= 48:
		var cx := w - 14 if rng.randf() < 0.5 else 8
		_box(img, cx, 0, 6, 9, Color("8a5a46"))  # Chimney.
		_r(img, cx + 1, 1, 4, 1, Color("a36c54"))
	if church:
		# Steeple in the middle with a bell opening.
		var tx := w / 2 - 6
		_box(img, tx, 0, 12, wall_top + 2, wall)
		_r(img, tx + 1, 1, 10, 2, Color("6e6a70"))
		_box(img, tx + 3, 5, 6, 7, Color("3a2c28"))
		_r(img, tx + 5, 8, 2, 3, Color("c9a24b"))
		_r(img, tx + 5, 0, 2, 1, Color("c9a24b"))
	var top := wall_top + 5
	var win_h := mini(10, h - top - 4)
	if door_side == "south":
		if church:
			_door(img, door_x - 5, h - 16, 11, 15, Color("7a3d31"))
		else:
			_door(img, door_x - 4, h - 15, 9, 14)
	elif door_side == "east":
		_door(img, w - 11, h - 15, 8, 14)
	elif door_side == "west":
		_door(img, 3, h - 15, 8, 14)
	if win_h >= 6:
		for wx in _window_spots(w, door_x if door_side == "south" else -99, 14):
			_window(img, wx, top, 10, win_h, lit, not church)
	_r(img, 1, h - 2, w - 2, 2, Color("8a6a50"))  # Step / porch edge.


## Barn, livery, mill or works: plank walls, big double doors, a hay loft.
static func _barn(img: Image, w: int, h: int, b: TownBuilding, rng: RandomNumberGenerator, lit: bool, door_side: String, door_x: int) -> void:
	var roof: Array = ROOFS[2] if rng.randf() < 0.5 else ROOFS[3]
	var wall_top := clampi(int(h * 0.42), 12, h - 20)
	var wall := b.color
	_box(img, 0, wall_top, w, h - wall_top, wall)
	for x in range(1, w - 1):
		var c := wall.lightened(0.1) if x % 5 == 1 else (wall.darkened(0.2) if x % 5 == 0 else wall)
		_r(img, x, wall_top + 1, 1, h - wall_top - 2, c)
	# Gambrel roof: steep lower band, flatter upper band.
	_box(img, 0, 1, w, wall_top + 1, roof[0])
	_r(img, 1, 2, w - 2, wall_top / 2 - 1, roof[1])
	for y in range(4, wall_top, 3):
		_r(img, 1, y, w - 2, 1, roof[2])
	_r(img, 0, wall_top / 2, w, 1, OUT)
	_r(img, 0, wall_top, w, 1, roof[1].lightened(0.2))
	_r(img, 1, wall_top + 1, w - 2, 2, wall.darkened(0.35))
	# Hay loft door under the peak.
	_box(img, w / 2 - 5, wall_top + 3, 10, 7, Color("5a3a26"))
	_r(img, w / 2 - 4, wall_top + 4, 8, 5, Color("d8b968") if not lit else LIT)
	# Big double doors.
	var dx := door_x if door_side == "south" else w / 2
	var dw := mini(22, w - 8)
	var dh := mini(18, h - wall_top - 12)
	if door_side == "south" or door_side == "north":
		var x0 := clampi(dx - dw / 2, 2, w - dw - 2)
		_box(img, x0, h - dh - 1, dw, dh + 1, wall.darkened(0.3))
		for i in dh:
			img.set_pixel(x0 + 1 + i * (dw - 2) / dh, h - dh + i, Color("e6dcc0"))
			img.set_pixel(x0 + dw - 2 - i * (dw - 2) / dh, h - dh + i, Color("e6dcc0"))
		_r(img, x0 + dw / 2, h - dh, 1, dh, OUT)
		_box(img, x0 - 1, h - dh - 3, dw + 2, 3, Color("e6dcc0"))
	else:
		_door(img, w - 11 if door_side == "east" else 3, h - 15, 8, 14)
	_r(img, 0, h - 1, w, 1, OUT)


# --- Pieces -------------------------------------------------------------------

## A roof whose ridge runs front to back: sunny left slope, shaded right slope.
static func _gable_roof(img: Image, x: int, y: int, w: int, h: int, roof: Array) -> void:
	_box(img, x, y, w, h, roof[0])
	var mid := x + w / 2
	_r(img, x + 1, y + 1, mid - x - 1, h - 2, roof[1])
	var i := 0
	for yy in range(y + 1, y + h - 1, 4):
		_r(img, x + 1, mini(yy + 3, y + h - 2), w - 2, 1, roof[2])
		var off := 0 if i % 2 == 0 else 3
		for xx in range(x + 1 + off, x + w - 1, 6):
			_r(img, xx, yy + 1, 1, 2, roof[2])
		i += 1
	_r(img, mid - 1, y + 1, 1, h - 2, Color("f0c9a0"))
	_r(img, mid, y + 1, 1, h - 2, roof[0])
	_r(img, mid + 1, y + 1, 1, h - 2, roof[2])


## Clapboard siding: a light top edge and a dark bottom edge every 4 rows.
static func _siding(img: Image, x: int, y: int, w: int, h: int, wall: Color, rng: RandomNumberGenerator) -> void:
	_r(img, x, y, w, h, wall)
	for yy in range(y, y + h, 4):
		_r(img, x, yy, w, 1, wall.lightened(0.12))
		_r(img, x, mini(yy + 3, y + h - 1), w, 1, wall.darkened(0.15))
	for i in w * h / 120:
		img.set_pixel(rng.randi_range(x, x + w - 1), rng.randi_range(y, y + h - 1), wall.darkened(0.15))


static func _window(img: Image, x: int, y: int, w: int, h: int, lit: bool, shutters: bool) -> void:
	if shutters:
		for sx in [x - 3, x + w]:
			_box(img, sx, y, 3, h, Color("4e6a74"))
	_box(img, x, y, w, h, TRIM)
	_r(img, x + 2, y + 2, w - 4, h - 4, LIT if lit else GLASS)
	_r(img, x + 2, y + 2, w - 4, maxi(1, (h - 4) / 3), LIT_TOP if lit else GLASS_TOP)
	img.set_pixel(x + 3, y + 3, Color("e8f2f0"))
	_r(img, x + w / 2, y + 2, 1, h - 4, TRIM)
	_r(img, x + 2, y + h / 2, w - 4, 1, TRIM)


static func _door(img: Image, x: int, y: int, w: int, h: int, col := Color("6e4429")) -> void:
	_box(img, x, y, w, h, col)
	_r(img, x + 1, y + 1, 1, h - 1, col.lightened(0.15))
	_r(img, x + 2, y + 2, w - 4, h / 3, GLASS)
	_r(img, x + 2, y + 2, w - 4, 1, GLASS_TOP)
	_r(img, x + 2, y + h / 2 + 1, w - 4, h / 2 - 3, col.darkened(0.15))
	img.set_pixel(x + w - 3, y + h / 2, Color("e6c27a"))


static func _awning(img: Image, x: int, y: int, w: int, col: Array) -> void:
	_box(img, x, y, w, 7, col[0])
	for xx in range(x + 1, x + w - 1, 4):
		_r(img, xx, y + 1, 2, 5, col[1])
		_r(img, xx + 2, y + 1, 1, 5, col[2])
	_r(img, x + 1, y + 5, w - 2, 1, col[2])


static func _boardwalk(img: Image, x: int, y: int, w: int) -> void:
	_r(img, x, y, w, 3, Color("b48256"))
	for xx in range(x, x + w, 5):
		_r(img, xx, y, 1, 3, Color("916340"))
	_r(img, x, y + 2, w, 1, Color("7d5232"))


## Window positions along a wall, avoiding the door.
static func _window_spots(w: int, door_x: int, ww: int) -> Array:
	var spots := []
	var n := maxi(1, w / 28)
	for i in n:
		var cx := int((i + 0.5) * w / float(n))
		if absi(cx - door_x) < ww:
			cx += ww if cx > door_x or cx + ww + ww / 2 < w else -ww
			if absi(cx - door_x) < ww or cx < ww / 2 + 3 or cx > w - ww / 2 - 3:
				continue
		spots.append(cx - ww / 2 + 1)
	return spots


# --- Pixel helpers ------------------------------------------------------------------

static func _r(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	var rect := Rect2i(x, y, w, h).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if rect.size.x > 0 and rect.size.y > 0:
		img.fill_rect(rect, c)


static func _box(img: Image, x: int, y: int, w: int, h: int, fill: Color) -> void:
	_r(img, x, y, w, h, OUT)
	_r(img, x + 1, y + 1, w - 2, h - 2, fill)


## Darkens what's already drawn in a rectangle (shade under an awning).
static func _shade(img: Image, x: int, y: int, w: int, h: int, amount: float) -> void:
	var rect := Rect2i(x, y, w, h).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	for yy in range(rect.position.y, rect.end.y):
		for xx in range(rect.position.x, rect.end.x):
			var c := img.get_pixel(xx, yy)
			if c.a > 0.0:
				img.set_pixel(xx, yy, c.darkened(amount))
