class_name Rope
extends MeshInstance3D
## İki ucu tutulan, sallanan kablo. Durulunca hesap yapmayı bırakır.

const POINTS := 14
const SIDES := 6

var from := Vector3.ZERO
var to := Vector3.ZERO
var length := 1.0
var floor_y := -INF
var radius := 0.014
var _now: PackedVector3Array = []
var _old: PackedVector3Array = []
var _calm := 0
var _mesh := ArrayMesh.new()
var _indices: PackedInt32Array = []


func _init(color: Color, a: Vector3, b: Vector3, slack := 1.15) -> void:
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/rope.gdshader")
	look.set_shader_parameter("tint", color)
	material_override = look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _mesh
	from = a
	to = b
	length = maxf(a.distance_to(b) * slack, 0.25)
	for i in POINTS:
		var t := i / float(POINTS - 1)
		_now.append(a.lerp(b, t) - Vector3(0.0, sin(t * PI) * 0.12, 0.0))
	_old = _now.duplicate()
	for i in POINTS - 1:
		for k in SIDES:
			var n := (k + 1) % SIDES
			var c := i * SIDES
			_indices.append_array([c + k, c + SIDES + k, c + n, c + n, c + SIDES + k, c + SIDES + n])


func pull(b: Vector3) -> void:
	if not b.is_equal_approx(to):
		to = b
		_calm = 0


func shake(amount := 0.03) -> void:
	for i in range(1, POINTS - 1):
		_old[i] += Vector3(randf_range(-amount, amount), 0.0, randf_range(-amount, amount))
	_calm = 0


func settle() -> void:
	for i in 90:
		_step(1.0 / 60.0)
	_draw_tube()
	_calm = 100


func _process(delta: float) -> void:
	if _calm > 40 or not is_visible_in_tree():
		return
	var moved := _step(minf(delta, 1.0 / 30.0))
	_calm = _calm + 1 if moved < 0.0006 else 0
	_draw_tube()


func _step(delta: float) -> float:
	var moved := 0.0
	# Çok uzağa çekilince kablo uzar, kopmaz.
	var part := maxf(length, from.distance_to(to) * 1.02) / (POINTS - 1)
	for i in range(1, POINTS - 1):
		var was := _now[i]
		_now[i] += (_now[i] - _old[i]) * 0.94 + Vector3(0.0, -5.0 * delta * delta, 0.0)
		_old[i] = was
	_now[0] = from
	_now[POINTS - 1] = to
	for turn in 10:
		for i in POINTS - 1:
			var gap := _now[i + 1] - _now[i]
			var far := gap.length()
			if far < 0.0001:
				continue
			var fix := gap * (0.5 * (far - part) / far)
			if i > 0:
				_now[i] += fix if i < POINTS - 2 else fix * 2.0
			if i < POINTS - 2:
				_now[i + 1] -= fix if i > 0 else fix * 2.0
	for i in range(1, POINTS - 1):
		_now[i].y = maxf(_now[i].y, floor_y + radius)
		moved = maxf(moved, _now[i].distance_to(_old[i]))
	return moved


func _draw_tube() -> void:
	var spots := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in POINTS:
		var along := (_now[mini(i + 1, POINTS - 1)] - _now[maxi(i - 1, 0)]).normalized()
		var side := along.cross(Vector3.FORWARD if absf(along.z) < 0.9 else Vector3.UP).normalized()
		var up := side.cross(along)
		for k in SIDES:
			var a := TAU * k / SIDES
			var out := side * cos(a) + up * sin(a)
			spots.append(_now[i] + out * radius)
			normals.append(out)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = _indices
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
