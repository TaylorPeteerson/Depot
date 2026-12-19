class_name InteriorPortrait
extends Control
## Placeholder pixel-art picture of a building's inside, drawn in code.
## Drawn on a 64x64 pixel grid and scaled up, so it looks chunky like pixel art.
## Swap this for real art later by showing a TextureRect instead.

const GRID := 64

var building_name := ""
var wall_color := Color("8b5a3c")


func _init(p_building_name: String, p_wall_color: Color) -> void:
	building_name = p_building_name
	wall_color = p_wall_color
	custom_minimum_size = Vector2(256, 256)


func _draw() -> void:
	var scale_px := minf(size.x, size.y) / GRID
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(scale_px, scale_px))
	_room()
	match building_name:
		"Post Office": _post_office()
		"General Store": _general_store()
		"Stable": _stable()
		"Bank": _bank()
		"Blacksmith": _blacksmith()
		"Sheriff": _sheriff()
		"Doctor": _doctor()
		"Telegraph Office": _telegraph()
		_:
			if building_name.contains("Depot"):
				_depot()
			elif building_name.contains("Landing") or building_name.contains("Wharf"):
				_landing()
			elif building_name.contains("Hotel"):
				_hotel()
	draw_set_transform(Vector2.ZERO)


## A railroad depot: the ticket window, the timetable board, a bench and mail sacks.
func _depot() -> void:
	_px(4, 10, 22, 30, Color("5a3a22"))  # ticket office wall
	_px(8, 16, 14, 10, Color("2a2018"))  # ticket window
	_px(9, 17, 12, 8, Color("d8c890"))
	_px(14, 17, 1, 8, Color("2a2018"))
	_px(4, 26, 22, 3, Color("6b4a2b"))  # counter
	_px(30, 6, 14, 18, Color("2a2a2a"))  # timetable board
	for y in range(9, 22, 3):
		_px(32, y, 10, 1, Color("e8dcb8"))
	_px(36, 2, 4, 4, Color("efe4c4"))  # clock
	_px(37, 3, 1, 2, Color("2a2018"))
	_px(30, 34, 20, 3, Color("8a6a44"))  # bench
	_px(31, 37, 2, 6, Color("5a3a22"))
	_px(47, 37, 2, 6, Color("5a3a22"))
	_px(52, 34, 8, 9, Color("c8b88a"))  # mail sacks
	_px(54, 30, 6, 6, Color("b8a87a"))
	_px(55, 31, 3, 1, Color("6b5a40"))
	_px(46, 8, 14, 12, Color("3b2a1e"))  # the window shows a train
	_px(47, 9, 12, 10, Color("9cc4d8"))
	_px(48, 14, 10, 4, Color("2e2e34"))
	_px(49, 12, 2, 2, Color("1a1a1a"))
	_px(55, 13, 3, 5, Color("8a2a22"))


## A steamboat landing: the freight shed, cotton bales, a stack of firewood for
## the boilers, and a steamboat at the wharf through the big doors.
func _landing() -> void:
	_px(4, 6, 40, 28, Color("3b2a1e"))  # big doors onto the river
	_px(5, 7, 38, 16, Color("9cc4d8"))  # sky
	_px(5, 23, 38, 10, Color("4f7d9a"))  # the river
	_px(10, 17, 26, 6, Color("efe4c4"))  # the boat's decks
	_px(12, 13, 18, 4, Color("e8dcc0"))
	_px(20, 6, 2, 7, Color("2a2a2a"))  # stacks
	_px(25, 6, 2, 7, Color("2a2a2a"))
	_px(36, 16, 5, 7, Color("8a3a2a"))  # paddle wheel
	_px(8, 23, 32, 2, Color("3a2a22"))  # hull
	_px(4, 34, 40, 3, Color("6b4a2b"))  # wharf planks
	for i in 3:
		_px(46 + (i % 2) * 7, 26 + (i / 2) * 9, 7, 8, Color("efe8d8"))  # cotton bales
		_px(46 + (i % 2) * 7, 29 + (i / 2) * 9, 7, 1, Color("8a7a5a"))
	for y in range(40, 52, 3):
		_px(6, y, 22, 2, Color("8a6a44"))  # firewood for the boilers
		_px(6, y + 2, 22, 1, Color("5a3a22"))
	_px(36, 44, 8, 8, Color("c8b88a"))  # mail sacks
	_px(38, 40, 6, 5, Color("b8a87a"))


## The Sheriff's office: a desk, wanted posters and the cell.
func _sheriff() -> void:
	for i in 3:
		_px(6 + i * 9, 8, 7, 9, Color("e8dcb8"))  # wanted posters
		_px(8 + i * 9, 10, 3, 3, Color("6b5a40"))
		_px(7 + i * 9, 14, 5, 1, Color("8a2f2a"))
	_px(8, 30, 22, 4, Color("6b4a2b"))  # desk
	_px(9, 34, 2, 6, Color("5a3a22"))
	_px(27, 34, 2, 6, Color("5a3a22"))
	_px(14, 28, 4, 2, Color("d8b04a"))  # star on the desk
	_px(38, 10, 20, 30, Color("4a4038"))  # cell
	for x in range(39, 58, 3):
		_px(x, 10, 1, 30, Color("8a8a8a"))


## The Doctor's: a cot, a cabinet of bottles and a lamp.
func _doctor() -> void:
	_px(6, 30, 26, 4, Color("d8d0c0"))  # cot
	_px(6, 34, 2, 6, Color("6b5a40"))
	_px(30, 34, 2, 6, Color("6b5a40"))
	_px(7, 28, 6, 2, Color("f4f0e8"))  # pillow
	_px(40, 8, 16, 28, Color("6b4a2b"))  # cabinet
	for y in [12, 20, 28]:
		_px(41, y + 5, 14, 1, Color("4a3520"))
		for x in range(42, 54, 3):
			_px(x, y, 2, 5, [Color("6a9a6a"), Color("9a6a4a"), Color("6a7aa8")][(x + y) % 3])
	_px(22, 14, 6, 2, Color("c03030"))  # red cross sign
	_px(24, 12, 2, 6, Color("c03030"))


## The Telegraph Office: the counter, the key and wires along the wall.
func _telegraph() -> void:
	_px(4, 28, 56, 4, Color("6b4a2b"))  # counter
	_px(4, 32, 56, 8, Color("5a3a22"))
	_px(20, 25, 8, 3, Color("3a3a3a"))  # telegraph key
	_px(24, 23, 2, 2, Color("d8b04a"))
	_px(34, 22, 10, 6, Color("e8dcb8"))  # message pad
	_px(4, 8, 56, 1, Color("2a2a2a"))  # wires
	_px(4, 11, 56, 1, Color("2a2a2a"))
	_px(44, 12, 12, 10, Color("e8dcb8"))  # forecast board
	_px(46, 14, 8, 1, Color("6b5a40"))
	_px(46, 17, 6, 1, Color("6b5a40"))


## A hotel room: a bed with a quilt, a washstand and a lamp.
func _hotel() -> void:
	_px(6, 30, 30, 4, Color("5a3a22"))  # bed frame
	_px(6, 22, 4, 12, Color("5a3a22"))  # headboard
	_px(10, 26, 26, 5, Color("efe4c4"))  # sheet
	_px(18, 25, 18, 6, Color("8a2f2a"))  # quilt
	for x in range(20, 36, 4):
		_px(x, 27, 2, 2, Color("d8b04a"))
	_px(11, 24, 6, 3, Color("f4ead2"))  # pillow
	_px(44, 26, 10, 3, Color("6b4a2b"))  # washstand
	_px(45, 29, 2, 8, Color("6b4a2b"))
	_px(51, 29, 2, 8, Color("6b4a2b"))
	_px(47, 23, 5, 3, Color("d8cfb8"))  # basin
	_px(56, 18, 3, 5, Color("ffd27a"))  # lamp
	_px(57, 23, 1, 4, Color("4a3520"))


func _px(x: int, y: int, w: int, h: int, c: Color) -> void:
	draw_rect(Rect2(x, y, w, h), c)


func _room() -> void:
	var wall := wall_color.lightened(0.15)
	_px(0, 0, 64, 44, wall)
	for x in range(0, 64, 8):  # wall planks
		_px(x, 0, 1, 44, wall.darkened(0.12))
	_px(0, 44, 64, 20, Color("6b4a2b"))  # floor
	for y in range(46, 64, 4):  # floorboards
		_px(0, y, 64, 1, Color("5a3d22"))
	_px(0, 43, 64, 1, Color("3b2a1e"))  # skirting
	# Window with a bit of sky.
	_px(46, 8, 14, 12, Color("3b2a1e"))
	_px(47, 9, 12, 10, Color("9cc4d8"))
	_px(52, 9, 1, 10, Color("3b2a1e"))
	_px(47, 14, 12, 1, Color("3b2a1e"))


func _counter(c: Color) -> void:
	_px(4, 36, 40, 12, c)
	_px(4, 36, 40, 2, c.lightened(0.2))
	_px(4, 47, 40, 1, c.darkened(0.4))


func _post_office() -> void:
	# Pigeonholes full of letters.
	_px(4, 6, 36, 26, Color("4a3520"))
	for row in 4:
		for col in 6:
			var x := 6 + col * 6
			var y := 8 + row * 6
			_px(x, y, 4, 4, Color("2a1d14"))
			if (row * 7 + col * 3) % 4 != 0:
				_px(x, y + 1, 4, 3, Color("efe4c4"))
	_counter(Color("4f6d8a"))
	_px(18, 33, 8, 3, Color("b0834f"))  # parcel on counter
	_px(30, 32, 6, 4, Color("efe4c4"))  # letter


func _general_store() -> void:
	# Shelves with jars and boxes.
	for shelf in 3:
		var y := 10 + shelf * 9
		_px(2, y + 6, 40, 2, Color("4a3520"))
		for i in 6:
			var x := 4 + i * 6
			var colors := [Color("a33a2a"), Color("d8b04a"), Color("5c6b4a"), Color("9cc4d8")]
			var c: Color = colors[(i + shelf) % colors.size()]
			if (i + shelf) % 3 == 0:
				_px(x, y + 1, 4, 5, Color("b0834f"))  # box
			else:
				_px(x, y + 2, 3, 4, c)  # jar
				_px(x, y + 1, 3, 1, Color("6e6e6e"))
	_counter(Color("9c6b3f"))
	# Barrel and a mail bag hanging on a hook.
	_px(48, 34, 10, 14, Color("7a5230"))
	_px(48, 37, 10, 1, Color("3d3a4a"))
	_px(48, 44, 10, 1, Color("3d3a4a"))
	_px(50, 24, 1, 3, Color("3d3a4a"))
	_px(47, 27, 8, 7, Color("c9b08a"))
	_px(47, 27, 8, 2, Color("8a6440"))


func _stable() -> void:
	# Stall dividers and hay.
	for x in [2, 22, 42]:
		_px(x, 20, 2, 28, Color("4a3520"))
	_px(2, 24, 42, 2, Color("4a3520"))
	_px(6, 40, 14, 8, Color("d8b04a"))
	_px(26, 42, 12, 6, Color("d8b04a"))
	# A horse head peeking out.
	_px(28, 14, 8, 10, Color("6b4a2b"))
	_px(26, 20, 4, 6, Color("6b4a2b"))
	_px(31, 16, 1, 1, Color("1a120c"))
	_px(28, 12, 2, 3, Color("4a3520"))


func _bank() -> void:
	# Teller cage and a big safe.
	_counter(Color("6e6e6e"))
	for x in range(6, 44, 4):
		_px(x, 16, 1, 20, Color("c9a74a"))
	_px(4, 15, 40, 2, Color("c9a74a"))
	_px(48, 26, 14, 22, Color("3d3a4a"))
	_px(50, 28, 10, 18, Color("55526a"))
	_px(54, 34, 3, 3, Color("c9a74a"))


func _blacksmith() -> void:
	# Forge glow and an anvil.
	_px(4, 14, 22, 30, Color("4a4038"))
	_px(8, 26, 14, 10, Color("1a120c"))
	_px(10, 30, 10, 6, Color("e0702a"))
	_px(12, 32, 6, 3, Color("f2d27a"))
	_px(32, 36, 16, 4, Color("3d3a4a"))
	_px(36, 40, 8, 6, Color("3d3a4a"))
	_px(30, 36, 4, 2, Color("3d3a4a"))
	# Hand cart wheel leaning on the wall: a hint of things to come.
	_px(50, 30, 10, 10, Color("6b4a2b"))
	_px(52, 32, 6, 6, wall_color.lightened(0.15))
	_px(54, 30, 2, 10, Color("6b4a2b"))
	_px(50, 34, 10, 2, Color("6b4a2b"))
