class_name Player
extends CharacterBody3D
## The user's player: move, dribble, sprint and a timed jump shot.

signal shot_released(quality: String, timing: float)
signal meter_changed(active: bool, value: float, green_lo: float, green_hi: float)

const JOG := 4.6
const SPRINT := 7.2
const ACCEL := 14.0
const GRAVITY := 9.8
const METER_TIME := 0.85

enum State { MOVE, GATHER, JUMP, LAND }

var athlete: Athlete
var ball: Ball
var hoop: Hoop
var input_move := Vector2.ZERO     # set by HUD (screen joystick)
var input_sprint := false
var cam_basis := Basis.IDENTITY    # for camera-relative movement

var state := State.MOVE
var has_ball := true
var meter := 0.0
var green_lo := 0.78
var green_hi := 0.88
var _shoot_held := false
var _t := 0.0
var _dribble_t := 0.0
var _last_bounce_sign := 1.0
var _jump_t := 0.0
var _released := false
var _shot_quality := ""

func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.85
	cs.shape = cap
	cs.position.y = 0.925
	add_child(cs)
	collision_layer = 2
	collision_mask = 1
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	floor_snap_length = 0.3

func setup(look: Dictionary) -> void:
	athlete = Athlete.new()
	add_child(athlete)
	athlete.build(look)

func shoot_pressed(from_touch := false) -> void:
	if state == State.MOVE and has_ball and is_on_floor():
		_held_by_touch = from_touch
		state = State.GATHER
		meter = 0.0
		_shoot_held = true
		_compute_green_window()
		Audio.play("squeak_%d" % (randi() % 2 + 1), -6.0)

func shoot_released() -> void:
	if state == State.GATHER and _shoot_held:
		_shoot_held = false
		_begin_jump()

func distance_to_hoop() -> float:
	var h := hoop.rim_center
	return Vector2(global_position.x - h.x, global_position.z - h.z).length()

func _compute_green_window() -> void:
	var d := distance_to_hoop()
	var w := clampf(0.12 - maxf(d - 3.0, 0.0) * 0.008, 0.045, 0.12)
	if input_sprint:
		w *= 0.6
	var c := 0.84
	green_lo = c - w * 0.5
	green_hi = c + w * 0.5

func _begin_jump() -> void:
	state = State.JUMP
	_jump_t = 0.0
	_released = false
	velocity.y = 3.4
	athlete.play("Jump_Start", 0.08)
	var t := meter
	if t >= green_lo and t <= green_hi:
		_shot_quality = "green"
	elif absf(t - (green_lo + green_hi) * 0.5) < 0.16:
		_shot_quality = "early" if t < green_lo else "late"
	else:
		_shot_quality = "very_early" if t < green_lo else "very_late"
	meter_changed.emit(false, meter, green_lo, green_hi)

func _physics_process(delta: float) -> void:
	_t += delta
	match state:
		State.MOVE:
			_move(delta)
		State.GATHER:
			_gather(delta)
		State.JUMP:
			_jump(delta)
		State.LAND:
			_land(delta)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()
	# Safety net: never let the player end up in the air or off the court.
	if global_position.y > 2.5 or global_position.y < -1.0:
		global_position.y = 0.0
		velocity = Vector3.ZERO
	_update_ball(delta)

func _read_input() -> Vector2:
	var v := input_move
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.y += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1
	return v.limit_length(1.0)

func _move(delta: float) -> void:
	var inp := _read_input()
	var sprint := input_sprint or Input.is_key_pressed(KEY_SHIFT)
	var fwd := -cam_basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var right := cam_basis.x
	right.y = 0
	right = right.normalized()
	var dir := (right * inp.x - fwd * inp.y)
	var spd := (SPRINT if sprint else JOG) * inp.length()
	var target := dir.normalized() * spd if dir.length() > 0.05 else Vector3.ZERO
	var hv := Vector3(velocity.x, 0, velocity.z).move_toward(target, ACCEL * delta)
	velocity.x = hv.x
	velocity.z = hv.z
	if hv.length() > 0.3:
		var yaw := atan2(hv.x, hv.z)
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-12.0 * delta))
		if hv.length() > JOG + 0.5:
			athlete.play("Sprint", 0.2, 1.0)
		else:
			athlete.play("Jog_Fwd", 0.2, clampf(hv.length() / JOG, 0.6, 1.2))
	else:
		athlete.play("Idle", 0.25)
	athlete.shot_pose.influence = move_toward(athlete.shot_pose.influence, 0.0, delta * 5.0)
	if Input.is_key_pressed(KEY_SPACE) and not _shoot_held:
		shoot_pressed()

func _face_hoop(delta: float, rate := 14.0) -> void:
	var h := hoop.rim_center
	var yaw := atan2(h.x - global_position.x, h.z - global_position.z)
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-rate * delta))

func _gather(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0, 20 * delta)
	velocity.z = move_toward(velocity.z, 0, 20 * delta)
	_face_hoop(delta)
	athlete.play("Idle", 0.15)
	meter = minf(meter + delta / METER_TIME, 1.08)
	athlete.shot_pose.influence = move_toward(athlete.shot_pose.influence, 1.0, delta * 6.0)
	athlete.shot_pose.phase = 0.0
	meter_changed.emit(true, meter, green_lo, green_hi)
	if not Input.is_key_pressed(KEY_SPACE) and _shoot_held and not _held_by_touch:
		shoot_released()
	if meter >= 1.08:
		shoot_released()

var _held_by_touch := false

func _jump(delta: float) -> void:
	_jump_t += delta
	_face_hoop(delta, 20.0)
	velocity.x = move_toward(velocity.x, 0, 20 * delta)
	velocity.z = move_toward(velocity.z, 0, 20 * delta)
	if _jump_t > 0.18:
		athlete.play("Jump", 0.12)
	athlete.shot_pose.influence = 1.0
	athlete.shot_pose.phase = clampf((_jump_t - 0.16) / 0.14, 0.0, 1.0)
	if not _released and _jump_t >= 0.3:
		_released = true
		has_ball = false
		shot_released.emit(_shot_quality, meter)
	if _jump_t > 0.35 and is_on_floor():
		state = State.LAND
		_jump_t = 0.0
		athlete.play("Jump_Land", 0.05)

func _land(delta: float) -> void:
	_jump_t += delta
	velocity.x = 0
	velocity.z = 0
	athlete.shot_pose.influence = move_toward(athlete.shot_pose.influence, 0.0, delta * 3.0)
	if _jump_t > 0.35:
		state = State.MOVE

func release_point() -> Vector3:
	var fwd := global_transform.basis.z
	return global_position + Vector3.UP * 2.45 + fwd * 0.2

func _update_ball(delta: float) -> void:
	if ball == null or not has_ball or not ball.held:
		return
	var fwd := global_transform.basis.z
	var right := -global_transform.basis.x
	match state:
		State.MOVE:
			var speed := Vector3(velocity.x, 0, velocity.z).length()
			var rate := 7.5 + speed * 0.9
			_dribble_t += delta * rate
			var s := sin(_dribble_t)
			var h := absf(s)
			var lead := 0.35 + speed * 0.04
			var hand_h := 0.95
			ball.global_position = global_position + right * 0.32 + fwd * lead + Vector3.UP * (Ball.RADIUS + h * (hand_h - Ball.RADIUS))
			if signf(s) != _last_bounce_sign:
				_last_bounce_sign = signf(s)
				Audio.play("bounce_%d" % (randi() % 3 + 1), -4.0 - randf() * 3.0, 0.08)
		State.GATHER, State.JUMP:
			var set_point := global_position + Vector3.UP * (2.05 if state == State.GATHER else 2.05 + maxf(global_position.y, 0.0)) + fwd * 0.22 + right * 0.06
			var target := release_point() if state == State.JUMP else set_point
			ball.global_position = ball.global_position.lerp(target, 1.0 - exp(-18.0 * delta))
		State.LAND:
			pass

func give_ball() -> void:
	has_ball = true
	ball.hold()
