class_name Hoop
extends Node3D
## One basket: pole, backboard, rim (physical ring), net and a score sensor.
## Built facing local -X (towards court centre). Rim centre is at local (0, 3.05, 0).

signal scored(ball: Node)

const RIM_H := 3.05
const RIM_R := 0.2286
const ORANGE := Color(1.0, 0.42, 0.08)

var rim_center: Vector3:
	get: return global_transform * Vector3(0, RIM_H, 0)

var _net: MeshInstance3D
var _net_tween: Tween

func _ready() -> void:
	_build_backboard()
	_build_rim()
	_build_net()
	_build_sensor()

func _mat(c: Color, rough := 0.5, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _box(size: Vector3, pos: Vector3, mat: Material, collide := false, bounce := 0.5) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		sb.position = pos
		var pm := PhysicsMaterial.new()
		pm.bounce = bounce
		sb.physics_material_override = pm
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		add_child(sb)

func _build_backboard() -> void:
	var dark := _mat(Color(0.08, 0.09, 0.12), 0.4, 0.6)
	# Pole stands behind the baseline (baseline is at local x = +1.575).
	_box(Vector3(0.28, 3.6, 0.28), Vector3(2.6, 1.8, 0), dark)
	_box(Vector3(2.35, 0.18, 0.18), Vector3(1.55, 3.55, 0), dark)
	_box(Vector3(0.9, 0.5, 0.6), Vector3(2.6, 0.25, 0), _mat(Color(0.12, 0.25, 0.55)))
	# Glass backboard: front face 0.375 m behind rim centre.
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.85, 0.92, 1.0, 0.22)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic = 0.2
	_box(Vector3(0.03, 1.05, 1.8), Vector3(0.39, 3.425, 0), glass, true, 0.55)
	var white := _mat(Color(0.97, 0.97, 0.97), 0.6)
	# Frame and shooter's square.
	for z in [-0.9, 0.9]:
		_box(Vector3(0.04, 1.05, 0.05), Vector3(0.37, 3.425, z), white)
	for y in [2.9, 3.95]:
		_box(Vector3(0.04, 0.05, 1.85), Vector3(0.37, y, 0), white)
	for z in [-0.295, 0.295]:
		_box(Vector3(0.02, 0.45, 0.05), Vector3(0.365, 3.215, z), white)
	_box(Vector3(0.02, 0.05, 0.59), Vector3(0.365, 3.44, 0), white)
	_box(Vector3(0.02, 0.05, 0.59), Vector3(0.365, 2.99, 0), white)

func _build_rim() -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = RIM_R - 0.01
	tm.outer_radius = RIM_R + 0.01
	tm.rings = 32
	mi.mesh = tm
	mi.material_override = _mat(ORANGE, 0.35, 0.5)
	mi.position = Vector3(0, RIM_H, 0)
	add_child(mi)
	# Connector to the board.
	_box(Vector3(0.16, 0.03, 0.12), Vector3(0.3, RIM_H - 0.01, 0), _mat(ORANGE, 0.35, 0.5))
	# Physical ring: short capsules around the circle.
	var sb := StaticBody3D.new()
	sb.position = Vector3(0, RIM_H, 0)
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.45
	pm.friction = 0.3
	sb.physics_material_override = pm
	add_child(sb)
	var n := 20
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := Vector3(cos(a0), 0, sin(a0)) * RIM_R
		var p1 := Vector3(cos(a1), 0, sin(a1)) * RIM_R
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.012
		cap.height = p0.distance_to(p1) + 0.024
		cs.shape = cap
		cs.position = (p0 + p1) * 0.5
		var dir := (p1 - p0).normalized()
		cs.basis = Basis(Quaternion(Vector3.UP, dir))
		sb.add_child(cs)

func _build_net() -> void:
	_net = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = RIM_R
	cm.bottom_radius = 0.15
	cm.height = 0.42
	cm.cap_top = false
	cm.cap_bottom = false
	cm.radial_segments = 16
	cm.rings = 4
	_net.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_texture = _net_texture()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.uv1_scale = Vector3(4, 1, 1)
	_net.material_override = m
	_net.position = Vector3(0, RIM_H - 0.21, 0)
	add_child(_net)

func _net_texture() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for i in 64:
		for k in [0, 1]:
			# Diamond mesh pattern.
			var x1: int = (i + k) % 64
			var x2: int = (63 - i + k) % 64
			img.set_pixel(x1, i, Color.WHITE)
			img.set_pixel(x2, i, Color.WHITE)
	return ImageTexture.create_from_image(img)

func _build_sensor() -> void:
	var area := Area3D.new()
	area.position = Vector3(0, RIM_H - 0.22, 0)
	area.monitoring = true
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.16
	cyl.height = 0.1
	cs.shape = cyl
	area.add_child(cs)
	add_child(area)
	area.collision_mask = 1 | 4
	area.body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node) -> void:
	if body is Ball and body.linear_velocity.y < 0.0 and body.was_above_rim(self):
		scored.emit(body)
		swish_net()

func swish_net() -> void:
	if _net_tween:
		_net_tween.kill()
	_net_tween = create_tween()
	_net.scale = Vector3.ONE
	_net_tween.tween_property(_net, "scale", Vector3(0.85, 1.35, 0.85), 0.08)
	_net_tween.tween_property(_net, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
