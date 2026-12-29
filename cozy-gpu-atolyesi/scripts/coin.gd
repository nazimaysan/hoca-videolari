class_name Coin
extends Control
## Küçük pirinç para.

func _init(side := 26.0) -> void:
	custom_minimum_size = Vector2(side, side)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var r := minf(size.x, size.y) * 0.5
	var c := size * 0.5
	draw_circle(c + Vector2(0, r * 0.12), r * 0.92, Color("9a6a2c"), true, -1.0, true)
	draw_circle(c, r * 0.9, Color("d9a548"), true, -1.0, true)
	draw_arc(c, r * 0.62, 0.0, TAU, 28, Color("a97831"), r * 0.13, true)
	draw_line(c - Vector2(0, r * 0.28), c + Vector2(0, r * 0.28), Color("a97831"), r * 0.16, true)
