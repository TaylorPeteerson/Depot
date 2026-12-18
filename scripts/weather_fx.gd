class_name WeatherFX
extends Control
## Milestone 7: rain, snow and dust drawn over the map (under the menus).
## Placeholder art drawn in code.

var _flash := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	var w := GameState.weather()
	if w == "storm":
		_flash = maxf(0.0, _flash - delta * 3.0)
		if randf() < delta * 0.08:
			_flash = 1.0
	else:
		_flash = 0.0
	if w in ["rain", "storm", "snow", "blizzard", "dust", "heat"] or visible:
		queue_redraw()


func _draw() -> void:
	var w := GameState.weather()
	var t := Time.get_ticks_msec() / 1000.0
	var sz := size
	match w:
		"rain", "storm":
			var n := 140 if w == "rain" else 260
			draw_rect(Rect2(Vector2.ZERO, sz), Color(0.2, 0.25, 0.35, 0.12 if w == "rain" else 0.22))
			for i in n:
				var x := fposmod(_hash(i) * sz.x + t * 120.0, sz.x)
				var y := fposmod(_hash(i + 999) * sz.y + t * 700.0 * (0.8 + _hash(i + 7) * 0.4), sz.y)
				draw_line(Vector2(x, y), Vector2(x - 3, y + 12), Color(0.75, 0.82, 0.95, 0.45), 1.0)
			if _flash > 0.0:
				draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 1, 1, _flash * 0.35))
		"snow", "blizzard":
			var n := 160 if w == "snow" else 360
			var wind := 30.0 if w == "snow" else 220.0
			draw_rect(Rect2(Vector2.ZERO, sz), Color(0.9, 0.92, 1.0, 0.08 if w == "snow" else 0.28))
			for i in n:
				var x := fposmod(_hash(i) * sz.x + t * wind + sin(t + i) * 8.0, sz.x)
				var y := fposmod(_hash(i + 999) * sz.y + t * (40.0 + _hash(i + 3) * 40.0), sz.y)
				var r := 1.0 + _hash(i + 5) * 1.5
				draw_rect(Rect2(Vector2(x, y), Vector2(r, r)), Color(1, 1, 1, 0.8))
		"dust":
			draw_rect(Rect2(Vector2.ZERO, sz), Color(0.65, 0.5, 0.3, 0.3))
			for i in 120:
				var x := fposmod(_hash(i) * sz.x + t * 400.0 * (0.6 + _hash(i + 2)), sz.x)
				var y := fposmod(_hash(i + 999) * sz.y + sin(t * 2.0 + i) * 6.0, sz.y)
				draw_line(Vector2(x, y), Vector2(x - 14, y + 1), Color(0.8, 0.65, 0.4, 0.4), 1.0)
		"heat":
			draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.75, 0.35, 0.08))


## A steady pseudo-random number in 0..1 for each particle.
static func _hash(i: int) -> float:
	return fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
