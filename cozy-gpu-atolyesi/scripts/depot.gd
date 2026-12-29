class_name Depot
extends Node3D
## Arka oda: eşyaları parmakla sürükleyip yerleştirirsin, noktalar yürüme yolunu gösterir.

signal changed
signal picked_up
signal put_down(ok: bool)

const CELL := 0.8

@export var camera: Camera3D
var selected: Dictionary = {}
var _models: Dictionary[String, MeshInstance3D] = {}
var _nodes: Array[Node3D] = []
var _dragging := false
var _from := {}
var _grab := Vector3.ZERO
var _marks := MeshInstance3D.new()
var _mark_look := StandardMaterial3D.new()
var _dots := MultiMeshInstance3D.new()
var _path: PackedVector3Array = []
var _shadow_look := StandardMaterial3D.new()


func setup() -> void:
	add_child((load("res://models/depot.glb") as PackedScene).instantiate())
	var pieces := (load("res://models/furn.glb") as PackedScene).instantiate()
	for node: Node in pieces.find_children("*", "MeshInstance3D", true, false):
		_models[String(node.name)] = node.duplicate()
	pieces.free()
	_mark_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mark_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marks.material_override = _mark_look
	_marks.position.y = 0.012
	add_child(_marks)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.06
	disc.bottom_radius = 0.06
	disc.height = 0.012
	disc.radial_segments = 12
	disc.rings = 0
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = Color("e8762f")
	disc.material = look
	_dots.multimesh = MultiMesh.new()
	_dots.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_dots.multimesh.mesh = disc
	add_child(_dots)
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(0.06, 0.04, 0.03, 0.6), Color(0.06, 0.04, 0.03, 0.4), Color(0.06, 0.04, 0.03, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var blob := GradientTexture2D.new()
	blob.gradient = fade
	blob.fill = GradientTexture2D.FILL_RADIAL
	blob.fill_from = Vector2(0.5, 0.5)
	blob.fill_to = Vector2(1.0, 0.5)
	_shadow_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_look.albedo_texture = blob


func rebuild() -> void:
	for node in _nodes:
		node.queue_free()
	_nodes.clear()
	for item in Game.sim.layout:
		var node := Node3D.new()
		var model := _models[item["id"]].duplicate() as MeshInstance3D
		model.position = Vector3.ZERO
		node.add_child(model)
		var size: Vector2i = Sim.STATIONS[item["id"]]["size"]
		var plane := PlaneMesh.new()
		plane.size = Vector2(size) * CELL * 1.25
		plane.material = _shadow_look
		var shade := MeshInstance3D.new()
		shade.mesh = plane
		shade.position.y = 0.008
		node.add_child(shade)
		add_child(node)
		_nodes.append(node)
		node.position = _center(item)
		node.rotation.y = -PI * 0.5 * int(item["turn"])
	refresh_path()


func refresh_path() -> void:
	var trip := Game.sim.walk()
	_path.clear()
	var cells: Array[Vector2i] = trip["path"]
	for i in cells.size() - 1:
		for part in 3:
			var at := Vector2(cells[i]).lerp(Vector2(cells[i + 1]), part / 3.0)
			_path.append(_floor(at + Vector2(0.5, 0.5)))
	_dots.multimesh.instance_count = _path.size()


func _floor(at: Vector2) -> Vector3:
	return Vector3(at.x * CELL, 0.016, -Sim.GRID.y * CELL + at.y * CELL)


func _center(item: Dictionary) -> Vector3:
	var cells := Sim.cells_of(item)
	var sum := Vector2.ZERO
	for cell in cells:
		sum += Vector2(cell) + Vector2(0.5, 0.5)
	return _floor(sum / cells.size()) * Vector3(1, 0, 1)


func _process(_delta: float) -> void:
	if not visible:
		return
	# Noktalar yol boyunca usulca yürür.
	var t := Time.get_ticks_msec() * 0.004
	for i in _path.size():
		var size := 0.75 + 0.45 * maxf(0.0, sin(t - i * 0.55))
		_dots.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(size, 1.0, size)), _path[i]))


func _on_floor(screen: Vector2, height := 0.0) -> Vector3:
	var hit: Variant = Plane(Vector3.UP, global_position.y + height).intersects_ray(camera.project_ray_origin(screen), camera.project_ray_normal(screen))
	return to_local(hit) if hit is Vector3 else Vector3.INF


func press(screen: Vector2) -> void:
	selected = {}
	var best := INF
	for i in _nodes.size():
		var model := _nodes[i].get_child(0) as MeshInstance3D
		var box := model.get_aabb()
		# Kutuya ışın: hangi eşyaya dokunuldu?
		var turned := model.global_transform.affine_inverse()
		var hit: Variant = box.intersects_ray(turned * camera.project_ray_origin(screen), turned.basis * camera.project_ray_normal(screen))
		if hit is Vector3:
			var far := camera.global_position.distance_to(model.global_transform * (hit as Vector3))
			if far < best:
				best = far
				selected = Game.sim.layout[i]
	if not selected.is_empty():
		_dragging = true
		_from = selected.duplicate()
		_grab = _center(selected) - _on_floor(screen)
		picked_up.emit()
	_show_marks()
	changed.emit()


func drag(screen: Vector2) -> void:
	if not _dragging:
		return
	var at := _on_floor(screen) + _grab
	var cells := Sim.cells_of(selected)
	var size := Vector2(cells[-1] - cells[0] + Vector2i.ONE)
	var corner := Vector2(at.x / CELL, at.z / CELL + Sim.GRID.y) - size * 0.5
	selected["cell"] = Vector2i(clampi(roundi(corner.x), 0, Sim.GRID.x - int(size.x)), clampi(roundi(corner.y), 0, Sim.GRID.y - int(size.y)))
	var node := _nodes[Game.sim.layout.find(selected)]
	node.position = Vector3(at.x, 0.10, at.z).clamp(Vector3(0.2, 0.0, -Sim.GRID.y * CELL + 0.2), Vector3(Sim.GRID.x * CELL - 0.2, 1.0, -0.2))
	_show_marks()


func release() -> void:
	if not _dragging:
		return
	_dragging = false
	_settle()


func turn() -> void:
	if selected.is_empty():
		return
	_from = selected.duplicate()
	selected["turn"] = (int(selected["turn"]) + 1) % 4
	var size: Vector2i = Sim.STATIONS[selected["id"]]["size"]
	if int(selected["turn"]) % 2 == 1:
		size = Vector2i(size.y, size.x)
	selected["cell"] = (selected["cell"] as Vector2i).clamp(Vector2i.ZERO, Sim.GRID - size)
	_settle()


func _settle() -> void:
	var ok := Game.sim.fits(selected)
	if not ok:
		selected["cell"] = _from["cell"]
		selected["turn"] = _from["turn"]
	var node := _nodes[Game.sim.layout.find(selected)]
	var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "position", _center(selected), 0.18)
	tween.tween_property(node, "rotation:y", lerp_angle(node.rotation.y, -PI * 0.5 * int(selected["turn"]), 1.0), 0.18)
	refresh_path()
	_show_marks()
	put_down.emit(ok)
	changed.emit()


func _show_marks() -> void:
	_marks.visible = not selected.is_empty()
	if selected.is_empty():
		return
	var cells := Sim.cells_of(selected)
	var size := Vector2(cells[-1] - cells[0] + Vector2i.ONE) * CELL
	var plane := PlaneMesh.new()
	plane.size = size - Vector2(0.05, 0.05)
	_marks.mesh = plane
	_marks.position = _center(selected) + Vector3(0.0, 0.011, 0.0)
	_mark_look.albedo_color = Color(0.72, 0.85, 0.55, 0.42) if Game.sim.fits(selected) else Color(0.85, 0.35, 0.25, 0.5)
