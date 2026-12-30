class_name LabRoom
extends Node3D
## Laboratuvar: cihazlar, sürüklenen parçalar ve kablolar. Kuralları Lab bilir.

signal changed
signal picked_up
signal snapped_in(what: String)
signal dropped
signal refused

const PC_AT := Vector3(2.0, 0.78, -3.60)
const RACK_X: Array[float] = [3.75, 5.05, 6.35, 7.65]
const HALL_AT := Vector3(20.0, 0.0, 0.0)
const BAY := 0.335
const RACK_SCALE := 1.25
const COLORS := {"power": Color("d2602a"), "net": Color("4f7ea8"), "link": Color("dba63f")}
const HEAT := [Color("6fa9d8"), Color("e8b63c"), Color("dd4b33")]
const LAMP_OFF := Color("6b5d4c")
const LAMP_ON := Color(2.2, 1.15, 0.35)

@export var camera: Camera3D
var mouth := 0.0
## Açık olan cihaz (-1: hiçbiri).
var opened := -1
## Sürüklenebilenler: {what, node, rest, homes: Array[Dictionary], ...}
var loose: Array[Dictionary] = []
var held: Dictionary = {}
var _pieces: Dictionary[String, MeshInstance3D] = {}
var _tints: Dictionary[String, ShaderMaterial] = {}
var _nodes: Array[Node3D] = []
var _spin: Array[Node3D] = []
var _cart: MeshInstance3D
var _marks: Array[MeshInstance3D] = []
var _lamps: Array[MeshInstance3D] = []
var _klima: Array[Node3D] = []
var _face := ShaderMaterial.new()
var _strips: Array[StandardMaterial3D] = []
var _over := -1
var _goal := Vector3.ZERO
var _tray := Node3D.new()


func setup() -> void:
	add_child((load("res://models/lab.glb") as PackedScene).instantiate())
	var big := (load("res://models/hall.glb") as PackedScene).instantiate() as Node3D
	big.position = HALL_AT
	add_child(big)
	var pieces := (load("res://models/gear.glb") as PackedScene).instantiate()
	for node: Node in pieces.find_children("*", "MeshInstance3D", true, false):
		var piece := node.duplicate() as MeshInstance3D
		piece.position = Vector3.ZERO
		_pieces[String(node.name)] = piece
	pieces.free()
	_cart = _piece("cart")
	add_child(_cart)
	add_child(_tray)
	_face.shader = load("res://shaders/robot_face.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2(0.80, 0.48)
	quad.material = _face
	var screen := MeshInstance3D.new()
	screen.mesh = quad
	screen.position = Vector3(0.983, 1.148, -3.620)
	screen.rotation.y = deg_to_rad(4.0)
	add_child(screen)
	var ball := SphereMesh.new()
	ball.radius = 0.052
	ball.height = 0.104
	ball.radial_segments = 12
	ball.rings = 6
	for i in 10:
		var lamp := MeshInstance3D.new()
		lamp.mesh = ball
		lamp.position = Vector3(5.7 + (i - 4.5) * 0.27, 2.32, -3.895)
		lamp.material_override = _flat(LAMP_OFF)
		add_child(lamp)
		_lamps.append(lamp)
	for at: Vector3 in [Vector3(7.80, 2.42, -3.72), HALL_AT + Vector3(8.0, 2.35, -3.72)]:
		var cooler := _piece("klima")
		cooler.position = at
		cooler.scale = Vector3.ONE * 0.85
		add_child(cooler)
		_klima.append(cooler)


func _exit_tree() -> void:
	for id in _pieces:
		_pieces[id].queue_free()


func _piece(id: String) -> MeshInstance3D:
	return _pieces[id].duplicate() as MeshInstance3D


func _flat(color: Color) -> StandardMaterial3D:
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = color
	return look


func _tinted(index: int) -> ShaderMaterial:
	var key := str(index)
	if not _tints.has(key):
		var look := _pieces["card_shell"].mesh.surface_get_material(0).duplicate() as ShaderMaterial
		look.set_shader_parameter("tint", Game.COLORS[index]["color"])
		_tints[key] = look
	return _tints[key]


func _make_card(card: Dictionary, spinning: bool) -> Node3D:
	var node := Node3D.new()
	node.add_child(_piece("card_base"))
	var shell := _piece("card_shell")
	shell.material_override = _tinted(card["shell"])
	node.add_child(shell)
	for x: float in [-0.115, 0.115]:
		var fan := _piece("card_fan")
		fan.material_override = _tinted(card["fan_color"])
		fan.position = Vector3(x, 0.0, 0.004)
		fan.rotation.z = randf() * TAU
		node.add_child(fan)
		if spinning:
			_spin.append(fan)
	return node


# --- yerler -----------------------------------------------------------------

static func in_hall(index: int) -> bool:
	return index > Lab.LAB_RACKS


static func device_at(index: int) -> Vector3:
	if index == 0:
		return PC_AT
	if not in_hall(index):
		return Vector3(RACK_X[index - 1], 0.0, -3.62)
	return HALL_AT + Vector3(0.95 + 1.35 * (index - Lab.LAB_RACKS - 1), 0.0, -3.62)


static func socket_at(index: int, cable: String) -> Vector3:
	var y := 0.11 if cable == "power" else -0.10
	if index == 0:
		return Vector3(2.66, 1.24 + y, -3.945)
	return Vector3(device_at(index).x + 0.64, 1.22 + y, -3.945)


static func card_at(index: int, slot: int) -> Vector3:
	if index == 0:
		return PC_AT + Vector3(0.0, 0.345, 0.055)
	return device_at(index) + Vector3(0.0, 0.482 + slot * BAY, 0.10)


## Sarı kablonun kart üstündeki ucu.
static func link_at(index: int, slot: int) -> Vector3:
	return card_at(index, slot) + Vector3(0.245, 0.0, 0.055)


static func _port_at(index: int, cable: String) -> Vector3:
	var low := cable == "net"
	if index == 0:
		return PC_AT + Vector3(0.365, 0.22 if low else 0.34, 0.0)
	return device_at(index) + Vector3(0.365, 0.88 if low else 1.02, 0.10)


static func _rest_of(index: int, cable: String) -> Vector3:
	if index == 0:
		return Vector3(2.53, 0.845, -3.24) if cable == "net" else Vector3(2.72, 0.845, -3.38)
	if cable.begins_with("link"):
		return link_at(index, int(cable.right(1)) + 1) + Vector3(0.24, -0.17, 0.10)
	return device_at(index) + (Vector3(0.50, 0.42, 0.30) if cable == "net" else Vector3(0.72, 0.52, 0.30))


## Kamera: konum ve hedef.
func shot(index: int) -> Array[Vector3]:
	if index == 0:
		return [global_position + Vector3(2.45, 1.92, -0.02), global_position + Vector3(1.86, 0.98, -3.45)]
	var x := device_at(index).x
	return [global_position + Vector3(x + 0.45, 1.80, 1.05), global_position + Vector3(x - 0.22, 0.94, -3.45)]


func mouth_point() -> Vector3:
	return to_global(Vector3(0.98, 1.44, -3.60))


# --- kurma ------------------------------------------------------------------

func rebuild() -> void:
	for node in _nodes:
		node.queue_free()
	_nodes.clear()
	_spin.clear()
	_strips.clear()
	for i in Game.lab.devices.size():
		var group := Node3D.new()
		add_child(group)
		_nodes.append(group)
		_strips.append(null)
		_fill(i)
	for cooler in _klima:
		cooler.visible = Game.lab.klima
	refresh_lights()
	if opened >= 0:
		open(opened)
	else:
		_close_tray()


func _fill(index: int) -> void:
	var device := Game.lab.devices[index]
	var group := _nodes[index]
	for child in group.get_children():
		group.remove_child(child)
		child.queue_free()
	_spin = _spin.filter(func(node: Variant) -> bool: return is_instance_valid(node) and not (node as Node).is_queued_for_deletion() and (node as Node).is_inside_tree())
	var at := device_at(index)
	var on := Lab.live(device)
	var body := _piece("case" if index == 0 else "rack")
	body.position = at
	group.add_child(body)
	if index == 0:
		for part: Array in [["brain", Vector3(-0.18, 0.545, -0.085)], ["psu", Vector3(-0.15, 0.158, -0.02)]]:
			if device[part[0]]:
				var piece := _piece(part[0])
				piece.position = at + part[1]
				group.add_child(piece)
	var cards: Array = device["cards"]
	for slot in cards.size():
		var node := _make_card(cards[slot], on and Lab.linked(device, slot))
		node.position = card_at(index, slot)
		if index > 0:
			node.scale = Vector3.ONE * RACK_SCALE
		group.add_child(node)
	for slot in cards.size() - 1:
		for side in 2:
			var port := _piece("port")
			port.position = link_at(index, slot + side) + Vector3(0.0, -0.045 if side == 1 else 0.045, 0.0)
			group.add_child(port)
	for cable: String in ["power", "net"]:
		if device[cable]:
			_plugged(group, index, cable, _port_at(index, cable), socket_at(index, cable))
	for slot in cards.size() - 1:
		if device["links"][slot]:
			_plugged(group, index, "link", _link_from(index, slot), _link_to(index, slot))
	var strip := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(0.44, 0.022, 0.012) if index == 0 else Vector3(0.52, 0.036, 0.012)
	strip.mesh = bar
	strip.position = at + (Vector3(0.0, 0.045, 0.164) if index == 0 else Vector3(0.0, 1.715, 0.298))
	var look := _flat(LAMP_OFF)
	strip.material_override = look
	_strips[index] = look
	group.add_child(strip)
	for i in int(device["fans"]):
		_put_fan(group, index, i)


static func _link_from(index: int, slot: int) -> Vector3:
	return link_at(index, slot + 1) + Vector3(0.0, -0.045, 0.015)


static func _link_to(index: int, slot: int) -> Vector3:
	return link_at(index, slot) + Vector3(0.0, 0.045, 0.015)


func _put_fan(group: Node3D, index: int, which: int) -> Node3D:
	var node := Node3D.new()
	node.add_child(_piece("fan_base"))
	var head := _piece("fan_head")
	head.position = Vector3(0.0, 0.90, 0.045)
	node.add_child(head)
	_spin.append(head)
	if index == 0:
		node.scale = Vector3.ONE * 0.46
		node.position = Vector3([1.55, 2.83][which], 0.78, -3.32)
	else:
		node.scale = Vector3.ONE * 0.72
		node.position = device_at(index) + Vector3([-0.50, 0.52][which], 0.0, 0.52)
	node.rotation.y = [0.5, -0.5][which]
	group.add_child(node)
	return node


func add_fan(index: int) -> void:
	_fill(index)
	var node := _nodes[index].get_child(-1) as Node3D
	var goal := node.position
	node.position = goal + Vector3(0.0, 0.8, 0.0)
	create_tween().set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT).tween_property(node, "position", goal, 0.5)


func _plugged(group: Node3D, index: int, kind: String, a: Vector3, b: Vector3) -> void:
	var plug := _piece("plug_" + kind)
	plug.position = b
	plug.scale = Vector3.ONE * (1.15 if kind != "link" else 0.75)
	group.add_child(plug)
	var rope := Rope.new(COLORS[kind], a, _tail(plug), 1.35 if kind != "link" else 1.7)
	rope.floor_y = 0.79 if index == 0 else 0.0
	group.add_child(rope)
	rope.settle()


func _tail(plug: Node3D) -> Vector3:
	return plug.transform * Vector3(0.0, 0.0, 0.12)


func refresh_lights() -> void:
	var lab := Game.lab
	var each := lab.max_lights() / 10.0
	for i in 10:
		var on := lab.used_lights() > i * each
		(_lamps[i].material_override as StandardMaterial3D).albedo_color = LAMP_ON if on else LAMP_OFF
	for i in lab.devices.size():
		if i < _strips.size() and _strips[i]:
			_strips[i].albedo_color = HEAT[lab.heat(lab.devices[i])] if Lab.live(lab.devices[i]) and lab.device_power(lab.devices[i]) > 0.0 else LAMP_OFF


# --- cihazı açma ------------------------------------------------------------

func close() -> void:
	opened = -1
	_close_tray()


func _close_tray() -> void:
	held = {}
	loose.clear()
	for child in _tray.get_children():
		_tray.remove_child(child)
		child.queue_free()
	_clear_marks()
	_cart.visible = false
	# Takılmamış kablolar uzaktan da sarkarken görünsün.
	for i in Game.lab.devices.size():
		if i != opened:
			for cable in Game.lab.open_cables(Game.lab.devices[i]):
				_hang(i, cable)


func open(index: int) -> void:
	opened = index
	_close_tray()
	var lab := Game.lab
	var device := lab.devices[index]
	var parts: Array[Dictionary] = []
	var at := device_at(index)
	if not device["brain"]:
		parts.append({"what": "brain", "node": _piece("brain"), "wide": 0.17, "high": 0.10, "homes": [{"at": at + Vector3(-0.18, 0.545, -0.085), "size": Vector2(0.20, 0.20)}]})
	if not device["psu"]:
		parts.append({"what": "psu", "node": _piece("psu"), "wide": 0.29, "high": 0.09, "homes": [{"at": at + Vector3(-0.15, 0.158, -0.02), "size": Vector2(0.32, 0.19)}]})
	var order: Array[int] = []
	for i in lab.spare.size():
		if not lab.card_homes(device, lab.spare[i]).is_empty():
			order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return Lab.card_power(lab.spare[a]) > Lab.card_power(lab.spare[b]))
	for i in order.slice(0, 2 if parts.is_empty() else 1):
		var homes: Array[Dictionary] = []
		for slot in lab.card_homes(device, lab.spare[i]):
			homes.append({"at": card_at(index, slot), "size": Vector2(0.50, 0.21) * (1.0 if index == 0 else RACK_SCALE), "slot": slot})
		parts.append({"what": "card", "card": lab.spare[i], "node": _make_card(lab.spare[i], false), "wide": 0.47, "high": 0.10, "homes": homes})
	_cart.visible = not parts.is_empty()
	_cart.position = Vector3(2.0, 0.0, -2.62) if index == 0 else at * Vector3(1, 0, 1) + Vector3(-0.95, 0.0, 0.95)
	var total := 0.0
	for part in parts:
		total += float(part["wide"]) + 0.05
	var x := _cart.position.x - total * 0.5 + 0.025
	for part in parts:
		var node: Node3D = part["node"]
		part["rest"] = Vector3(x + float(part["wide"]) * 0.5, 0.62 + float(part["high"]), _cart.position.z)
		x += float(part["wide"]) + 0.05
		node.position = part["rest"]
		node.rotation.x = -0.25
		_tray.add_child(node)
		loose.append(part)
	for cable in lab.open_cables(device):
		loose.append(_hang(index, cable))


func _hang(index: int, cable: String) -> Dictionary:
	var kind := "link" if cable.begins_with("link") else cable
	var plug := _piece("plug_" + kind)
	plug.position = _rest_of(index, cable)
	plug.scale = Vector3.ONE * (1.25 if kind != "link" else 0.95)
	plug.rotation.x = 0.0 if index == 0 else -1.2
	_tray.add_child(plug)
	var slot := int(cable.right(1)) if kind == "link" else 0
	var start := _link_from(index, slot) if kind == "link" else _port_at(index, cable)
	var rope := Rope.new(COLORS[kind], start, _tail(plug), 1.12)
	rope.floor_y = 0.79 if index == 0 else 0.0
	_tray.add_child(rope)
	rope.settle()
	var goal := _link_to(index, slot) if kind == "link" else socket_at(index, cable)
	return {"what": cable, "node": plug, "rope": rope, "rest": plug.position, "tilt": plug.rotation.x, "homes": [{"at": goal, "size": Vector2(0.15, 0.15) if kind != "link" else Vector2(0.11, 0.09)}]}


# --- dokunma ----------------------------------------------------------------

## Dokunulan cihaz ya da boş dolap yeri: cihaz numarası, yoksa -1.
func device_under(screen: Vector2) -> int:
	var best := -1
	var near := INF
	for i in (Lab.RACK_PRICES.size() if Game.lab.hall else Lab.LAB_RACKS) + 1:
		var at := device_at(i)
		var tall := 0.70 if i == 0 else 1.85
		var area := Rect2(camera.unproject_position(to_global(at)), Vector2.ZERO)
		var hidden := false
		for corner: Vector3 in [Vector3(-0.4, 0, 0.3), Vector3(0.4, 0, 0.3), Vector3(-0.4, tall, 0.3), Vector3(0.4, tall, 0.3)]:
			var point := to_global(at + corner)
			hidden = hidden or camera.is_position_behind(point)
			area = area.expand(camera.unproject_position(point))
		if i == 0:
			area = area.expand(camera.unproject_position(to_global(Vector3(0.55, 1.45, -3.6))))
		var far := area.get_center().distance_to(screen)
		if not hidden and area.grow(8.0).has_point(screen) and far < near:
			near = far
			best = i
	return best


func _on_plane(screen: Vector2, z: float) -> Vector3:
	var hit: Variant = Plane(Vector3.BACK, global_position.z + z).intersects_ray(camera.project_ray_origin(screen), camera.project_ray_normal(screen))
	return to_local(hit) if hit is Vector3 else Vector3.INF


func press(screen: Vector2) -> void:
	if not held.is_empty():
		return
	var best := {}
	var near := 78.0
	for item in loose:
		var node: Node3D = item["node"]
		var wide := float(item.get("wide", 0.1)) * 0.5
		var a := camera.unproject_position(to_global(node.position - Vector3(wide, 0, 0)))
		var b := camera.unproject_position(to_global(node.position + Vector3(wide, 0, 0)))
		var far := screen.distance_to(Geometry2D.get_closest_point_to_segment(screen, a, b))
		if far < near:
			near = far
			best = item
	if best.is_empty():
		return
	held = best
	_over = -1
	_goal = (held["node"] as Node3D).position
	picked_up.emit()
	for home: Dictionary in held["homes"]:
		_mark(home)
	drag(screen)


func drag(screen: Vector2) -> void:
	if held.is_empty():
		return
	var plug := held.has("rope")
	var homes: Array = held["homes"]
	# Parmak parçayı kapatmasın diye parça biraz yukarıda durur.
	var at := _on_plane(screen - Vector2(0.0, 46.0), device_at(opened).z + (0.42 if not plug else 0.24))
	if not at.is_finite():
		return
	_over = -1
	var reach := 95.0 if plug else 120.0
	for i in homes.size():
		var far := camera.unproject_position(to_global(homes[i]["at"])).distance_to(screen - Vector2(0.0, 46.0))
		if far < reach:
			reach = far
			_over = i
	_goal = at if _over < 0 else (homes[_over]["at"] as Vector3) + Vector3(0.0, 0.0, 0.09)
	_goal.y = maxf(_goal.y, 0.12)


func release() -> void:
	if held.is_empty():
		return
	var item := held
	var over := _over
	held = {}
	_clear_marks()
	if over >= 0 and _apply(item, over):
		return
	(refused if over >= 0 else dropped).emit()
	_send_home(item)


func _send_home(item: Dictionary) -> void:
	var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(item["node"], "position", item["rest"], 0.3)
	tween.tween_property(item["node"], "rotation:x", item.get("tilt", -0.25), 0.3)


func _apply(item: Dictionary, over: int) -> bool:
	var lab := Game.lab
	var device := lab.devices[opened]
	var what: String = item["what"]
	match what:
		"brain", "psu":
			device[what] = true
		"card":
			if not lab.insert_card(device, lab.spare.find(item["card"]), item["homes"][over]["slot"]):
				return false
		_:
			if not lab.plug(device, what):
				return false
	_fill(opened)
	refresh_lights()
	open(opened)
	snapped_in.emit(what)
	changed.emit()
	return true


func _mark(home: Dictionary) -> void:
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/target.gdshader")
	look.set_shader_parameter("size", home["size"])
	look.render_priority = 5
	var quad := QuadMesh.new()
	quad.size = (home["size"] as Vector2) + Vector2(0.08, 0.08)
	quad.material = look
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.position = (home["at"] as Vector3) + Vector3(0.0, 0.0, 0.03)
	add_child(node)
	_marks.append(node)


func _clear_marks() -> void:
	for mark in _marks:
		mark.queue_free()
	_marks.clear()


func _process(delta: float) -> void:
	if not visible:
		return
	for node in _spin:
		if is_instance_valid(node):
			node.rotate_object_local(Vector3.BACK, 9.0 * delta)
	mouth = maxf(0.0, mouth - delta)
	_face.set_shader_parameter("talk", 1.0 if mouth > 0.0 else 0.0)
	if not held.is_empty():
		var node: Node3D = held["node"]
		node.position = node.position.lerp(_goal, minf(1.0, delta * 20.0))
		node.rotation.x = lerpf(node.rotation.x, 0.0, minf(1.0, delta * 12.0))
	for item in loose:
		if item.has("rope"):
			(item["rope"] as Rope).pull(_tail(item["node"]))


func set_face(awake: bool, happy: bool) -> void:
	_face.set_shader_parameter("awake", 1.0 if awake else 0.0)
	_face.set_shader_parameter("happy", 1.0 if happy else 0.0)
