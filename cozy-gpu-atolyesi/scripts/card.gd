class_name Card
extends Node3D
## Tezgâhtaki ekran kartı: parçaları, rengi, ismi ve fanları.

signal painted(amount: float)

const FAN_STYLES: Array[String] = ["fan_a", "fan_b", "fan_c"]
const FAN_HOMES: Array[Vector3] = [Vector3(-0.29, 0.262, 0.0), Vector3(0.29, 0.262, 0.0)]
## Açılınca: yükselme, takılma sırası (0 = ilk takılan), geriye kayma.
const LIFT := {"chip": [0.20, 0, 0.0], "mem": [0.09, 1, 0.0], "cooler": [0.46, 2, 0.34], "shroud": [0.78, 3, 0.46], "fan": [0.99, 4, 0.46]}
const GRID := Vector2i(40, 20)

var parts: Dictionary[String, Node3D] = {}
var homes: Dictionary[String, Vector3] = {}
var fans: Array[Node3D] = []
var tray: Node3D
var spinning := true
var fan_speed := 0.0
var fan_style := 0
var shell_color := 0
var fan_color := 5
var card_name := "Fıstık"
var _paint: ShaderMaterial
var _cover: Image
var _cover_tex: ImageTexture
var _tag: Label3D
var _tween: Tween


func _ready() -> void:
	_paint = ShaderMaterial.new()
	_paint.shader = load("res://shaders/paint.gdshader")
	_paint.set_shader_parameter("albedo_tex", load("res://textures/gpu_albedo.png"))
	_paint.set_shader_parameter("orm_tex", load("res://textures/gpu_orm.png"))
	_paint.set_shader_parameter("mask_tex", load("res://textures/gpu_mask.png"))
	_cover = Image.create(GRID.x, GRID.y, false, Image.FORMAT_L8)
	_cover_tex = ImageTexture.create_from_image(_cover)
	_paint.set_shader_parameter("cover", _cover_tex)
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var id := String(mesh.name)
		if id == "tray":
			tray = mesh
			continue
		parts[id] = mesh
		homes[id] = mesh.position
		if id == "shroud" or id.begins_with("fan_"):
			mesh.material_override = _paint
			if id.begins_with("fan_"):
				mesh.visible = false
	_tag = Label3D.new()
	_tag.font = load("res://fonts/patrick-hand-400.ttf")
	_tag.font_size = 96
	_tag.pixel_size = 0.00062
	_tag.outline_size = 0
	_tag.modulate = Color("3c332b")
	_tag.shaded = false
	_tag.double_sided = false
	_tag.transform = Transform3D(Basis.from_euler(Vector3(-PI / 2.0, deg_to_rad(95.0), 0.0)), Vector3(0.0, 0.1145, 0.10))
	parts["shroud"].add_child(_tag)
	load_design()


func _process(delta: float) -> void:
	fan_speed = move_toward(fan_speed, 9.0 if spinning else 0.0, delta * 6.0)
	for fan in fans:
		fan.rotate_object_local(Vector3.UP, fan_speed * delta)


func part_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in parts:
		if not id.begins_with("fan_"):
			ids.append(id)
	return ids


func make_fan(style: int) -> Node3D:
	var fan := parts[FAN_STYLES[style]].duplicate() as MeshInstance3D
	fan.visible = true
	fan.position = Vector3.ZERO
	add_child(fan)
	return fan


func set_fans(style: int) -> void:
	for fan in fans:
		fan.queue_free()
	fans.clear()
	fan_style = style
	for home in FAN_HOMES:
		var fan := make_fan(style)
		fan.position = home
		fans.append(fan)


func set_card_name(text: String) -> void:
	card_name = text
	_tag.text = text
	# Uzun isimler etiketin dışına taşmasın.
	_tag.pixel_size = minf(0.00062, 0.0042 / maxf(text.length(), 1.0))


func set_shell(index: int) -> void:
	shell_color = index
	_paint.set_shader_parameter("shell_old", Game.COLORS[index]["color"])
	_paint.set_shader_parameter("shell_new", Game.COLORS[index]["color"])
	_cover.fill(Color.BLACK)
	_cover_tex.update(_cover)


func set_fan_color(index: int) -> void:
	fan_color = index
	_paint.set_shader_parameter("fan_color", Game.COLORS[index]["color"])


## Yeni renge geçerken o ana kadar sürülen boya altta kalır.
func start_paint(index: int) -> void:
	if coverage() > 0.0:
		set_shell(shell_color)
	_paint.set_shader_parameter("shell_new", Game.COLORS[index]["color"])
	shell_color = index


## Karta göre yerel konuma boya sıkar.
func spray(at: Vector3, radius := 0.13) -> void:
	var center := Vector2((at.x / 1.24 + 0.5) * GRID.x, (at.z / 0.60 + 0.5) * GRID.y)
	var reach := radius / 1.24 * GRID.x
	for y in GRID.y:
		for x in GRID.x:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(center) / reach
			if d < 1.0:
				var v := maxf(_cover.get_pixel(x, y).r, minf(1.0, (1.0 - d) * 1.9))
				_cover.set_pixel(x, y, Color(v, v, v))
	_cover_tex.update(_cover)
	painted.emit(coverage())


func coverage() -> float:
	var sum := 0
	for value in _cover.get_data():
		sum += 1 if value > 110 else 0
	return float(sum) / (GRID.x * GRID.y)


func finish_paint() -> void:
	_cover.fill(Color.WHITE)
	_cover_tex.update(_cover)


func set_open(open: bool, on_snap := Callable()) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	var moving: Dictionary[Node3D, Vector3] = {}
	for id in part_ids():
		moving[parts[id]] = homes[id]
	for i in fans.size():
		moving[fans[i]] = FAN_HOMES[i]
	for part: Node3D in moving:
		var lift := _lift_of(part)
		var order: int = lift[1]
		var goal := moving[part] + (Vector3(0.0, lift[0], -float(lift[2])) if open else Vector3.ZERO)
		if open:
			_tween.tween_property(part, "position", goal, 0.65).set_delay((4 - order) * 0.11) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			_tween.tween_property(part, "position", goal, 0.38).set_delay(order * 0.24) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if not open and on_snap.is_valid():
		for i in 5:
			_tween.tween_callback(on_snap).set_delay(i * 0.24 + 0.33)


func finish_motion() -> void:
	if _tween and _tween.is_valid():
		_tween.custom_step(10.0)


func reset_parts() -> void:
	if _tween:
		_tween.kill()
	for id in part_ids():
		parts[id].position = homes[id]
		parts[id].visible = true
		parts[id].scale = Vector3.ONE
		parts[id].rotation = Vector3.ZERO


func _lift_of(part: Node3D) -> Array:
	if part in fans:
		return LIFT["fan"]
	for key: String in LIFT:
		if String(part.name).begins_with(key):
			return LIFT[key]
	return [0.0, 0, 0.0]


func design() -> Dictionary:
	return {"fan": fan_style, "shell": shell_color, "fan_color": fan_color, "name": card_name}


func load_design() -> void:
	set_fans(clampi(int(Game.design["fan"]), 0, FAN_STYLES.size() - 1))
	set_shell(int(Game.design["shell"]))
	set_fan_color(clampi(int(Game.design["fan_color"]), 0, Game.COLORS.size() - 1))
	set_card_name(str(Game.design["name"]))
	for kind: String in ["memory", "cooler", "shell"]:
		set_part(kind, 0)
	set_chip(Game.chip)


func set_chip(tier: int) -> void:
	_tint("chip", Game.CHIPS[tier]["tint"])


## Normal modda her parçanın türü dışarıdan da belli olur.
func set_part(kind: String, tier: int) -> void:
	match kind:
		"chip", "memory", "cooler":
			_tint({"chip": "chip", "memory": "mem", "cooler": "cooler"}[kind], Sim.PARTS[kind][tier]["tint"])
		"shell":
			_paint.set_shader_parameter("pattern", tier)


func _tint(prefix: String, color: Color) -> void:
	for id: String in parts:
		if id.begins_with(prefix):
			var mesh := parts[id] as MeshInstance3D
			var material := mesh.mesh.surface_get_material(0).duplicate() as BaseMaterial3D
			material.albedo_color = color
			mesh.material_override = material
