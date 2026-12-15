class_name Ball
extends RigidBody3D
## The basketball. Kinematic while a player holds it, physical in flight.

signal bounced(strength: float, on_rim: bool)

const RADIUS := 0.12

var held := true
var in_shot := false
var shot_will_score := false
var shot_target := Vector3.ZERO
var _above_rim_time := -10.0

func _ready() -> void:
	mass = 0.62
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	angular_damp = 0.4
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.78
	pm.friction = 0.7
	physics_material_override = pm
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = RADIUS
	cs.shape = sh
	add_child(cs)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = RADIUS
	sm.height = RADIUS * 2
	sm.radial_segments = 32
	sm.rings = 16
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/court/ball.png")
	m.roughness = 0.75
	mi.material_override = m
	add_child(mi)
	# Layer 3 (value 4): the player never collides with the ball, so he can't ride it.
	collision_layer = 4
	collision_mask = 1
	body_entered.connect(_on_body_entered)
	hold()

func hold() -> void:
	held = true
	in_shot = false
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO

func launch(vel: Vector3, will_score: bool, target: Vector3) -> void:
	held = false
	in_shot = true
	shot_will_score = will_score
	shot_target = target
	freeze = false
	linear_velocity = vel
	# Backspin around the axis perpendicular to travel.
	var flat := Vector3(vel.x, 0, vel.z).normalized()
	angular_velocity = flat.cross(Vector3.UP) * 12.0

func mark_above_rim() -> void:
	_above_rim_time = Time.get_ticks_msec() / 1000.0

func was_above_rim(hoop: Node3D) -> bool:
	return Time.get_ticks_msec() / 1000.0 - _above_rim_time < 0.6

func _physics_process(_delta: float) -> void:
	if held or not in_shot:
		return
	var p := global_position
	var flat_d := Vector2(p.x - shot_target.x, p.z - shot_target.z).length()
	if p.y > Hoop.RIM_H + 0.02 and flat_d < Hoop.RIM_R:
		_above_rim_time = Time.get_ticks_msec() / 1000.0
	# Gentle assist so a good release is not robbed by the physics ring:
	# only right above the rim, nudging the ball towards the centre.
	if shot_will_score and linear_velocity.y < 0.0 and p.y > Hoop.RIM_H - 0.05 and p.y < Hoop.RIM_H + 0.7 and flat_d < 0.5:
		var to_c := Vector3(shot_target.x - p.x, 0, shot_target.z - p.z)
		var hv := Vector3(linear_velocity.x, 0, linear_velocity.z)
		var t_left := maxf((p.y - Hoop.RIM_H) / maxf(-linear_velocity.y, 0.5), 0.04)
		var want := to_c / t_left
		hv = hv.lerp(want, 0.35)
		linear_velocity = Vector3(hv.x, linear_velocity.y, hv.z)
	elif not shot_will_score and linear_velocity.y < 0.0 and p.y > Hoop.RIM_H - 0.1 and p.y < Hoop.RIM_H + 0.35 and flat_d < 0.2:
		# A planned miss that is about to drop in: rattle it out over the rim.
		var out := Vector3(p.x - shot_target.x, 0, p.z - shot_target.z)
		if out.length() < 0.02:
			out = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		out = out.normalized()
		linear_velocity = Vector3(out.x * 1.8, maxf(linear_velocity.y, 1.2), out.z * 1.8)

func _on_body_entered(body: Node) -> void:
	var s := linear_velocity.length()
	if s < 0.6:
		return
	var on_rim: bool = body is StaticBody3D and body.global_position.y > 2.5
	bounced.emit(s, on_rim)
