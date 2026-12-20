class_name InteriorPortrait
extends Control
## The pixel-art picture of a building's inside, shown in its menu.
## Pictures are 128x128 PNGs in art/interiors (drawn by tools/art/interiors.py),
## scaled up by whole steps so the pixels stay crisp.

const PICTURES := {
	"post_office": preload("res://art/interiors/post_office.png"),
	"general_store": preload("res://art/interiors/general_store.png"),
	"stable": preload("res://art/interiors/stable.png"),
	"bank": preload("res://art/interiors/bank.png"),
	"blacksmith": preload("res://art/interiors/blacksmith.png"),
	"sheriff": preload("res://art/interiors/sheriff.png"),
	"doctor": preload("res://art/interiors/doctor.png"),
	"telegraph": preload("res://art/interiors/telegraph.png"),
	"depot": preload("res://art/interiors/depot.png"),
	"landing": preload("res://art/interiors/landing.png"),
	"hotel": preload("res://art/interiors/hotel.png"),
	"saloon": preload("res://art/interiors/saloon.png"),
	"generic": preload("res://art/interiors/generic.png"),
}

var building_name := ""
var wall_color := Color("8b5a3c")


func _init(p_building_name: String, p_wall_color: Color) -> void:
	building_name = p_building_name
	wall_color = p_wall_color
	custom_minimum_size = Vector2(256, 256)


## Which picture fits a building, by its name.
static func picture_key(n: String) -> String:
	if n.contains("Post Office"):
		return "post_office"
	if n.contains("Depot"):
		return "depot"
	if n.contains("Landing") or n.contains("Wharf"):
		return "landing"
	for pair in [["Store", "general_store"], ["Stable", "stable"], ["Livery", "stable"], ["Bank", "bank"],
			["Blacksmith", "blacksmith"], ["Sheriff", "sheriff"], ["Doctor", "doctor"],
			["Telegraph", "telegraph"], ["Hotel", "hotel"], ["Saloon", "saloon"]]:
		if n.contains(pair[0]):
			return pair[1]
	return "generic"


func _draw() -> void:
	var tex: Texture2D = PICTURES[picture_key(building_name)]
	var side := minf(size.x, size.y)
	var step := maxf(1.0, floorf(side / tex.get_width()))
	if side / tex.get_width() < 1.0:
		step = side / tex.get_width()
	var draw_size := Vector2(tex.get_width(), tex.get_height()) * step
	draw_texture_rect(tex, Rect2((size - draw_size) / 2.0, draw_size), false)
