class_name Portrait
extends Control
## Müşterinin elle çizilmiş gibi duran yüzü. Resim dosyası yok, kodla çizilir.

const INK := Color("453026")

var animal := "cat"
var tint := Color("e3b57a")
var happy := false


func setup(customer: Dictionary, smiling := false) -> void:
	animal = customer["animal"]
	tint = customer["color"]
	happy = smiling
	queue_redraw()


func _draw() -> void:
	var u := minf(size.x, size.y) / 100.0
	draw_set_transform(size * 0.5 + Vector2(0.0, 8.0 * u), -0.04, Vector2(u, u))
	var dark := tint.darkened(0.22)
	var light := tint.lerp(Color("fff6e6"), 0.6)
	match animal:
		"cat", "fox":
			var tip := 47.0 if animal == "fox" else 40.0
			for s: float in [-1.0, 1.0]:
				_shape([Vector2(s * 34, -8), Vector2(s * 31, -tip), Vector2(s * 7, -26)], tint)
				_shape([Vector2(s * 28, -14), Vector2(s * 27.5, -tip + 10.0), Vector2(s * 15, -24)], dark)
		"rabbit":
			for s: float in [-1.0, 1.0]:
				_oval(Vector2(s * 13, -38), Vector2(8.5, 22), tint)
				_oval(Vector2(s * 13, -37), Vector2(4, 15), Color("e0a49a"))
		"bear":
			for s: float in [-1.0, 1.0]:
				_oval(Vector2(s * 26, -24), Vector2(12, 12), tint)
				_oval(Vector2(s * 26, -23), Vector2(6, 6), dark)
		"frog":
			for s: float in [-1.0, 1.0]:
				_oval(Vector2(s * 19, -25), Vector2(12, 12), tint)
	_oval(Vector2.ZERO, Vector2(37, 31), tint)
	if animal == "fox":
		_shape([Vector2(-34, 4), Vector2(-12, 6), Vector2(0, 14), Vector2(12, 6), Vector2(34, 4), Vector2(22, 24), Vector2(0, 31), Vector2(-22, 24)], light)
	elif animal != "frog":
		_oval(Vector2(0, 13), Vector2(16, 11), light)
	var eye_y := -25.0 if animal == "frog" else -3.0
	var eye_x := 19.0 if animal == "frog" else 15.0
	for s: float in [-1.0, 1.0]:
		if happy:
			draw_arc(Vector2(s * eye_x, eye_y + 2.0), 5.0, PI, TAU, 10, INK, 2.6, true)
		else:
			_oval(Vector2(s * eye_x, eye_y), Vector2(3.4, 4.2), INK)
		_oval(Vector2(s * 24, 10), Vector2(5.5, 3.6), Color("d8786a", 0.55))
	if animal == "frog":
		draw_arc(Vector2(0, 0), 14.0, 0.35, PI - 0.35, 16, INK, 2.4, true)
		return
	_oval(Vector2(0, 7), Vector2(4.2, 3.0), INK)
	for s: float in [-1.0, 1.0]:
		draw_arc(Vector2(s * 4.5, 11.5), 4.5, 0.1, PI - 0.1, 10, INK, 2.2, true)


func _oval(at: Vector2, radius: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 36:
		# Hafif titrek kenar: cetvelle değil elle çizilmiş dursun.
		var wobble := 1.0 + 0.018 * sin(i * 1.9 + at.x)
		points.append(at + Vector2.from_angle(TAU * i / 36.0) * radius * wobble)
	draw_colored_polygon(points, color)
	points.append(points[0])
	draw_polyline(points, color, 1.2, true)


func _shape(points: Array[Vector2], color: Color) -> void:
	var packed := PackedVector2Array(points)
	draw_colored_polygon(packed, color)
	packed.append(packed[0])
	draw_polyline(packed, color, 3.0, true)
