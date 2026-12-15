class_name GameCamera
extends Camera3D
## Four camera modes plus trauma-based shake.

const MODES := ["BROADCAST", "2K", "CLOSE", "TOP"]

var mode := 0
var target: Node3D
var hoop: Hoop
var ball: Ball
var _trauma := 0.0
var _look := Vector3.ZERO
var _noise := FastNoiseLite.new()
var _time := 0.0

func _ready() -> void:
	fov = 48.0
	near = 0.1
	far = 200.0
	_noise.frequency = 2.0
	current = true

func next_mode() -> String:
	mode = (mode + 1) % MODES.size()
	return MODES[mode]

func mode_name() -> String:
	return MODES[mode]

func add_trauma(a: float) -> void:
	_trauma = minf(_trauma + a, 1.0)

func snap() -> void:
	var w := _wanted()
	global_position = w[0]
	_look = w[1]
	look_at(_look)

func _wanted() -> Array:
	var p := target.global_position
	var h := hoop.rim_center
	var away := Vector3(p.x - h.x, 0, p.z - h.z)
	if away.length() < 0.5:
		away = Vector3(-1, 0, 0)
	away = away.normalized()
	var side := away.cross(Vector3.UP)
	var bpos := ball.global_position if ball else p
	match mode:
		0:  # Broadcast: high sideline view, follows along the court.
			var cx := lerpf(p.x, h.x, 0.25)
			return [Vector3(cx * 0.9, 5.6, p.z * 0.35 + 11.5), Vector3(cx, 1.3, p.z * 0.6)]
		1:  # 2K style: behind the player looking at the basket.
			return [p + away * 7.5 + Vector3.UP * 3.6, p.lerp(h, 0.55) + Vector3.UP * -0.6]
		2:  # Close: over the shoulder.
			return [p + away * 3.4 + side * 0.9 + Vector3.UP * 2.3, p.lerp(h, 0.45) + Vector3.UP * 0.2]
		_:  # Top-down tactical.
			return [Vector3(p.x, 17.0, p.z + 6.0), Vector3(p.x, 0, p.z)]

func _process(delta: float) -> void:
	if target == null or hoop == null:
		return
	_time += delta
	var w := _wanted()
	var k := 1.0 - exp(-4.0 * delta)
	global_position = global_position.lerp(w[0], k)
	_look = _look.lerp(w[1], 1.0 - exp(-6.0 * delta))
	look_at(_look)
	if _trauma > 0.0:
		var s := _trauma * _trauma
		rotate_object_local(Vector3.RIGHT, deg_to_rad(2.5) * s * _noise.get_noise_2d(_time * 40.0, 0.0))
		rotate_object_local(Vector3.UP, deg_to_rad(2.5) * s * _noise.get_noise_2d(0.0, _time * 40.0))
		_trauma = maxf(_trauma - delta * 1.6, 0.0)
