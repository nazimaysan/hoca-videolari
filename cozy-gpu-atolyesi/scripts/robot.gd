class_name Robot
extends Node3D
## Cıvata: köşedeki robot. Kartlarla beslenince öğrenir.

var head: Node3D
var _face := ShaderMaterial.new()
var _rest := Vector3.ZERO
var _talk := 0.0
var _joy := 0.0


func setup(head_node: Node3D) -> void:
	head = head_node
	_rest = head.position
	_face.shader = load("res://shaders/robot_face.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2(0.235, 0.145)
	quad.material = _face
	var screen := MeshInstance3D.new()
	screen.mesh = quad
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	screen.position = Vector3(0.0, 0.125, 0.1495)
	head.add_child(screen)


func say_for(seconds: float) -> void:
	_talk = seconds


func cheer() -> void:
	_joy = 3.0


func mouth_point() -> Vector3:
	return head.global_position + Vector3(0.0, 0.42, 0.0)


func _process(delta: float) -> void:
	if head == null:
		return
	_talk = maxf(0.0, _talk - delta)
	_joy = maxf(0.0, _joy - delta)
	var awake := 1.0 if Game.robot_level() > 0 else 0.0
	_face.set_shader_parameter("awake", awake)
	_face.set_shader_parameter("talk", 1.0 if _talk > 0.0 else 0.0)
	_face.set_shader_parameter("happy", 1.0 if _joy > 0.0 else 0.0)
	var t := Time.get_ticks_msec() * 0.001
	head.rotation = Vector3(
		(0.22 if awake == 0.0 else 0.03 * sin(t * 0.9)),
		awake * 0.16 * sin(t * 0.6),
		awake * (0.05 * sin(t * 0.7) + 0.12 * sin(t * 9.0) * minf(_joy, 1.0)))
	head.position = _rest + Vector3(0.0, awake * (0.004 * sin(t * 2.0) + 0.03 * absf(sin(t * 7.0)) * minf(_joy, 1.0)), 0.0)
