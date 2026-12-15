class_name Player
extends CharacterBody3D
## A basketball player, driven by touch input (the user) or by RobotBrain (CPU).
## Move and dribble, skill moves, a timed jump shot, layups, dunks, steals and blocks.

signal shot_released(quality: String, timing: float)
signal finish_released(kind: String)        # "layup" or "dunk"
signal meter_changed(active: bool, value: float, green_lo: float, green_hi: float)
signal skill_used(name: String)
signal steal_attempt
signal block_attempt

const JOG := 4.6
const SPRINT := 7.2
const ACCEL := 14.0
const GRAVITY := 9.8
const METER_TIME := 0.85
const FINISH_RANGE := 3.3

enum State { MOVE, GATHER, JUMP, LAND, SKILL, FINISH, HANG, STUN, LUNGE, BLOCK, CELEBRATE }

const SKILL_TIME := {"crossover": 0.32, "behind_back": 0.36, "spin": 0.5, "stepback": 0.42, "euro": 0.5}

var athlete: Node3D            # Athlete (normal) or MiniAthlete (mini)
var ball: Ball
var hoop: Hoop
var body_scale := 1.0          # 1 = realistic body, ~0.75 = mini body
var allow_dunk := true
var input_move := Vector2.ZERO # touch joystick (camera relative) or world x/z when world_input
var input_sprint := false
var world_input := false
var cam_basis := Basis.IDENTITY
var face_target = null         # Vector3: face this while moving without the ball (defence)
var contest := 0.0             # 0..1, set by the match: a hand in the face shrinks the green window

var state := State.MOVE
var has_ball := true
var meter := 0.0
var green_lo := 0.78
var green_hi := 0.88
var finish_kind := ""
var skill := ""
var _shoot_held := false
var _held_by_touch := false
var _t := 0.0
var _dribble_t := 0.0
var _last_bounce_sign := 1.0
var _jump_t := 0.0
var _released := false
var _shot_quality := ""
var _hand := 1.0               # 1 = right hand, -1 = left hand
var _skill_t := 0.0
var _skill_dir := Vector3.ZERO
var _skill_side := Vector3.ZERO
var _stepback_bonus := 0.0
var _finish_target := Vector3.ZERO
var _stun_t := 0.0
var _lunge_dir := Vector3.ZERO
var _attempt_sent := false
var _celebrate_t := 0.0
var _celebrate_len := 0.0
var _celebrate_kind := ""
## Skill moves this player may use (the user unlocks them in the shop; the CPU has all).
var moves := {"crossover": true, "behind_back": true, "spin": true, "stepback": true, "euro": true}

func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.85
	cs.shape = cap
	cs.position.y = 0.925
	add_child(cs)
	collision_layer = 2
	collision_mask = 1 | 2   # players bump into each other: box out, body up
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	floor_snap_length = 0.3

func setup(look: Dictionary, mini := false) -> void:
	if athlete:
		athlete.queue_free()
	if mini:
		athlete = MiniAthlete.new()
		body_scale = 0.75 * look.get("height", 1.0)
	else:
		athlete = Athlete.new()
		body_scale = 1.0
	add_child(athlete)
	athlete.build(look)
	_attach_number(look, mini)

## Jersey number on chest and back, following the chest bone.
func _attach_number(look: Dictionary, mini: bool) -> void:
	var num: String = look.get("number", "")
	if num == "":
		return
	var sk: Skeleton3D = athlete.skeleton
	var b := sk.find_bone("Chest")
	if b < 0:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = sk.get_bone_name(b)
	sk.add_child(att)
	var rest := sk.get_bone_global_rest(b)
	var unit: float = 1.0 / (MiniAthlete.SCALE * look.get("height", 1.0)) if mini else 1.0
	var inv := rest.basis.orthonormalized().inverse()
	var font: Font = load("res://assets/fonts/BarlowCondensed-ExtraBold.ttf")
	var trim: Color = look.get("trim", Color.WHITE)
	var spots := [[Vector3(0, 0.02, 0.2) if not mini else Vector3(0, -0.02, 0.15), 0.0, 0.0011],
		[Vector3(0, 0.04, -0.185) if not mini else Vector3(0, 0.0, -0.13), PI, 0.0016]]
	for sp in spots:
		var l := Label3D.new()
		l.text = num
		l.font = font
		l.font_size = 96
		l.outline_size = 10
		l.modulate = trim
		l.outline_modulate = Color(0.05, 0.07, 0.14)
		l.pixel_size = sp[2] * unit
		l.double_sided = false
		var off: Vector3 = sp[0] * unit
		l.transform = Transform3D(inv * Basis(Vector3.UP, sp[1]), inv * off)
		att.add_child(l)

func reset_state() -> void:
	state = State.MOVE
	_shoot_held = false
	meter = 0.0
	velocity = Vector3.ZERO
	athlete.rotation = Vector3.ZERO
	athlete.position = Vector3.ZERO
	athlete.shot_pose.influence = 0.0
	athlete.shot_pose.pose = "shot"
	meter_changed.emit(false, 0.0, green_lo, green_hi)

# --- actions ----------------------------------------------------------------------

func is_shooting() -> bool:
	return state in [State.GATHER, State.JUMP, State.FINISH, State.HANG]

func is_busy() -> bool:
	return state in [State.STUN, State.LUNGE, State.BLOCK, State.LAND] or is_shooting()

func flat_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()

func shoot_pressed(from_touch := false) -> void:
	if not has_ball:
		defend_pressed()
		return
	if not is_on_floor() or not (state == State.MOVE or state == State.SKILL):
		return
	var d := distance_to_hoop()
	var driving := input_sprint or flat_speed() > JOG * 0.85
	if d < 1.9 or (driving and d < FINISH_RANGE):
		_start_finish("dunk" if (allow_dunk and driving and d < 2.7) else "layup")
		return
	_held_by_touch = from_touch
	athlete.rotation = Vector3.ZERO
	athlete.shot_pose.pose = "shot"
	state = State.GATHER
	meter = 0.0
	_shoot_held = true
	_compute_green_window()
	Audio.play("squeak_%d" % (randi() % 2 + 1), -6.0)

func shoot_released() -> void:
	if state == State.GATHER and _shoot_held:
		_shoot_held = false
		_begin_jump()

## Defence: steal attempt, or a block jump when the ball handler is rising up.
func defend_pressed(blocking := false) -> void:
	if is_busy() or not is_on_floor():
		return
	if blocking:
		state = State.BLOCK
		_jump_t = 0.0
		_attempt_sent = false
		velocity.y = 4.6 * sqrt(body_scale)
		athlete.shot_pose.pose = "block"
		athlete.play("Jump_Start", 0.06)
		Audio.play("squeak_%d" % (randi() % 2 + 1), -4.0)
	else:
		state = State.LUNGE
		_jump_t = 0.0
		_attempt_sent = false
		_lunge_dir = global_transform.basis.z
		if ball and not ball.held:
			pass
		elif ball:
			var to_b := ball.global_position - global_position
			to_b.y = 0
			if to_b.length() > 0.2:
				_lunge_dir = to_b.normalized()
				rotation.y = atan2(_lunge_dir.x, _lunge_dir.z)
		athlete.shot_pose.pose = "reach"
		athlete.play("Jog_Fwd", 0.1, 0.6)

func skill_tap() -> void:
	if not has_ball:
		return
	if state == State.SKILL and skill == "crossover" and _skill_t < 0.3 and moves.get("behind_back", false):
		_start_skill("behind_back")
		return
	if state != State.MOVE or not is_on_floor():
		return
	var fwd := _move_dir()
	var facing := global_transform.basis.z
	if fwd.length() > 0.3 and fwd.dot(facing) < -0.4 and moves.get("stepback", false):
		_start_skill("stepback")
	elif (input_sprint or flat_speed() > JOG * 0.85) and distance_to_hoop() < 5.0 and moves.get("euro", false):
		_start_skill("euro")
	else:
		_start_skill("crossover")

func skill_hold() -> void:
	if has_ball and state == State.MOVE and is_on_floor():
		_start_skill("spin" if moves.get("spin", false) else "crossover")

## Celebration after a big shot or a win: kind is a ShotPose pose name or "dance".
func celebrate(kind: String, time := 1.4) -> void:
	if kind == "" or kind == "none":
		return
	state = State.CELEBRATE
	_celebrate_t = 0.0
	_celebrate_len = time
	_celebrate_kind = kind
	_shoot_held = false
	velocity.x = 0.0
	velocity.z = 0.0
	athlete.rotation = Vector3.ZERO
	athlete.shot_pose.influence = 0.0
	if kind == "dance":
		athlete.play("Dance", 0.2)
	else:
		athlete.shot_pose.pose = kind
		athlete.play("Idle", 0.2)

func is_celebrating() -> bool:
	return state == State.CELEBRATE

func stun(time := 1.0) -> void:
	state = State.STUN
	_stun_t = time
	_shoot_held = false
	meter_changed.emit(false, meter, green_lo, green_hi)
	athlete.play("Hit", 0.08)

func distance_to_hoop() -> float:
	var h := hoop.rim_center
	return Vector2(global_position.x - h.x, global_position.z - h.z).length()

func dir_to_hoop() -> Vector3:
	var h := hoop.rim_center
	return Vector3(h.x - global_position.x, 0, h.z - global_position.z).normalized()

func _compute_green_window() -> void:
	var d := distance_to_hoop()
	var w := clampf(0.12 - maxf(d - 3.0, 0.0) * 0.008, 0.045, 0.12)
	if input_sprint:
		w *= 0.6
	if _stepback_bonus > 0.0:
		w *= 1.3
	w *= 1.0 - 0.55 * clampf(contest, 0.0, 1.0)
	w = maxf(w, 0.03)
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

func _start_skill(n: String) -> void:
	state = State.SKILL
	skill = n
	_skill_t = 0.0
	var dir := _move_dir()
	if dir.length() < 0.2:
		dir = global_transform.basis.z
	_skill_dir = dir.normalized()
	var right := -global_transform.basis.x
	_skill_side = right * -_hand     # move toward the new hand's side
	if n == "euro":
		_skill_side = _skill_dir.cross(Vector3.UP).normalized() * (1.0 if randf() < 0.5 else -1.0)
	if n == "stepback":
		velocity.y = 2.3 * sqrt(body_scale)
		athlete.play("Jump_Start", 0.06, 1.4)
	Audio.play("squeak_%d" % (randi() % 2 + 1), -3.0, 0.1)
	skill_used.emit(n)

func _start_finish(kind: String) -> void:
	state = State.FINISH
	finish_kind = kind
	athlete.rotation = Vector3.ZERO
	athlete.shot_pose.pose = "shot"
	athlete.shot_pose.influence = 0.0
	_jump_t = 0.0
	_released = false
	_shoot_held = false
	var to := dir_to_hoop()
	var rim := hoop.rim_center
	var off := 0.55 if kind == "dunk" else 0.95
	_finish_target = Vector3(rim.x, 0, rim.z) - to * off
	var reach := 2.35 * body_scale
	var peak := maxf(3.18 - reach, 0.5) if kind == "dunk" else 0.75 * sqrt(body_scale)
	var vy := sqrt(2.0 * GRAVITY * peak)
	var t_peak := vy / GRAVITY
	var flat := _finish_target - Vector3(global_position.x, 0, global_position.z)
	var hv := flat / t_peak
	if hv.length() > 7.5:
		hv = hv.normalized() * 7.5
	velocity = Vector3(hv.x, vy, hv.z)
	athlete.play("Jump_Start", 0.06)
	Audio.play("squeak_%d" % (randi() % 2 + 1), -2.0)

# --- per frame --------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_t += delta
	_stepback_bonus = maxf(_stepback_bonus - delta, 0.0)
	match state:
		State.MOVE:
			_move(delta)
		State.GATHER:
			_gather(delta)
		State.JUMP:
			_jump(delta)
		State.LAND:
			_land(delta)
		State.SKILL:
			_skill(delta)
		State.FINISH:
			_finish(delta)
		State.HANG:
			_hang(delta)
		State.STUN:
			_stunned(delta)
		State.LUNGE:
			_lunge(delta)
		State.BLOCK:
			_block(delta)
		State.CELEBRATE:
			_celebrate(delta)
	if state != State.HANG and not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()
	# Safety net: never let the player end up stuck in the air or under the floor.
	if global_position.y > 2.6 or global_position.y < -1.0:
		global_position.y = 0.0
		velocity = Vector3.ZERO
		if state == State.HANG:
			state = State.LAND
	_update_ball(delta)

func _read_input() -> Vector2:
	var v := input_move
	if not world_input:
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.y -= 1
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.y += 1
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1
	return v.limit_length(1.0)

func _move_dir() -> Vector3:
	var inp := _read_input()
	if world_input:
		return Vector3(inp.x, 0, inp.y)
	var fwd := -cam_basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var right := cam_basis.x
	right.y = 0
	right = right.normalized()
	return right * inp.x - fwd * inp.y

func _move(delta: float) -> void:
	var dir := _move_dir()
	var sprint := input_sprint or (not world_input and Input.is_key_pressed(KEY_SHIFT))
	var top := SPRINT if sprint else JOG
	if not has_ball:
		top *= 1.04
	var spd := top * minf(dir.length(), 1.0)
	var target := dir.normalized() * spd if dir.length() > 0.05 else Vector3.ZERO
	var hv := Vector3(velocity.x, 0, velocity.z).move_toward(target, ACCEL * delta)
	velocity.x = hv.x
	velocity.z = hv.z
	var facing_set := false
	if face_target != null and not has_ball:
		var ft: Vector3 = face_target
		var yaw := atan2(ft.x - global_position.x, ft.z - global_position.z)
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-10.0 * delta))
		facing_set = true
	if hv.length() > 0.3:
		if not facing_set:
			rotation.y = lerp_angle(rotation.y, atan2(hv.x, hv.z), 1.0 - exp(-12.0 * delta))
		if hv.length() > JOG + 0.5:
			athlete.play("Sprint", 0.2, 1.0)
		else:
			athlete.play("Jog_Fwd", 0.2, clampf(hv.length() / JOG, 0.6, 1.2))
	else:
		athlete.play("Idle", 0.25)
	if has_ball:
		# Dribbling stance: hand on the ball, slight forward lean.
		athlete.shot_pose.pose = "dribble"
		athlete.shot_pose.influence = move_toward(athlete.shot_pose.influence, 1.0, delta * 6.0)
		athlete.rotation.x = move_toward(athlete.rotation.x, 0.08 + minf(hv.length(), SPRINT) * 0.012, delta * 1.5)
	else:
		athlete.shot_pose.influence = move_toward(athlete.shot_pose.influence, 0.0, delta * 5.0)
		athlete.rotation.x = move_toward(athlete.rotation.x, 0.0, delta * 1.5)
	athlete.rotation.z = move_toward(athlete.rotation.z, 0.0, delta * 2.0)
	athlete.rotation.y = move_toward(athlete.rotation.y, 0.0, delta * 4.0)
	if not world_input and has_ball and Input.is_key_pressed(KEY_SPACE) and not _shoot_held:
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
	if not world_input and not Input.is_key_pressed(KEY_SPACE) and _shoot_held and not _held_by_touch:
		shoot_released()
	if meter >= 1.08:
		shoot_released()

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
		_to_land()

func _to_land() -> void:
	state = State.LAND
	athlete.rotation.x = 0.0
	_jump_t = 0.0
	athlete.play("Jump_Land", 0.05)

func _land(delta: float) -> void:
	_jump_t += delta
	velocity.x = move_toward(velocity.x, 0, 25 * delta)
	velocity.z = move_toward(velocity.z, 0, 25 * delta)
	athlete.shot_pose.influence = move_toward(athlete.shot_pose.influence, 0.0, delta * 3.0)
	if _jump_t > 0.3:
		state = State.MOVE

func _skill(delta: float) -> void:
	_skill_t += delta
	var dur: float = SKILL_TIME[skill]
	var p := clampf(_skill_t / dur, 0.0, 1.0)
	var fwd_speed := maxf(flat_speed(), 2.5)
	var hv := Vector3.ZERO
	var bell := sin(p * PI)
	athlete.shot_pose.pose = "dribble"
	athlete.shot_pose.influence = move_toward(athlete.shot_pose.influence, 1.0, delta * 12.0)
	var lean_side := _skill_side.dot(-global_transform.basis.x)
	match skill:
		"crossover", "behind_back":
			var burst := 4.6 * (1.0 - p)
			hv = _skill_dir * minf(fwd_speed, 4.0) * 0.6 + _skill_side * burst
			# Low, wide stance; sell the fake one way, then push off the other.
			athlete.play("Jog_Fwd", 0.1, 1.5)
			athlete.rotation.z = sin(p * PI * 1.6 - 0.6) * 0.3 * lean_side
			athlete.rotation.x = 0.16 + 0.1 * bell
			if skill == "behind_back":
				athlete.rotation.y = -bell * 0.45 * lean_side
		"spin":
			var spin_dir := -_hand
			rotation.y += TAU / dur * delta * spin_dir
			hv = _skill_dir * 4.2
			athlete.play("Jog_Fwd", 0.1, 1.7)
			athlete.rotation.x = 0.1 + 0.12 * bell
			athlete.rotation.z = -0.15 * bell * spin_dir
		"stepback":
			var back := -dir_to_hoop()
			hv = back * 5.6 * (1.0 - p)
			_face_hoop(delta, 18.0)
			if p > 0.55:
				athlete.play("Jump_Land", 0.08)
			athlete.rotation.x = -0.22 * bell
		"euro":
			var side := _skill_side * (1.0 if p < 0.5 else -1.0)
			hv = _skill_dir * 3.4 + side * 3.6
			athlete.rotation.z = sin(p * TAU) * 0.32 * lean_side
			athlete.rotation.x = 0.18
			athlete.play("Sprint", 0.12, 0.9)
	velocity.x = hv.x
	velocity.z = hv.z
	if skill != "spin" and skill != "stepback" and hv.length() > 0.5:
		rotation.y = lerp_angle(rotation.y, atan2(_skill_dir.x, _skill_dir.z), 1.0 - exp(-10.0 * delta))
	if p >= 1.0:
		athlete.rotation.z = 0.0
		athlete.rotation.y = 0.0
		if skill in ["crossover", "behind_back", "spin"]:
			_hand = -_hand
		if skill == "stepback":
			_stepback_bonus = 1.0
		state = State.MOVE
		if skill == "euro" and distance_to_hoop() < FINISH_RANGE + 0.5:
			_start_finish("layup")

func _finish(delta: float) -> void:
	_jump_t += delta
	_face_hoop(delta, 16.0)
	if _jump_t > 0.12:
		athlete.play("Jump", 0.1)
	athlete.shot_pose.influence = move_toward(athlete.shot_pose.influence, 1.0, delta * 8.0)
	athlete.shot_pose.phase = clampf(_jump_t / 0.35, 0.0, 1.0) if finish_kind == "dunk" else clampf((_jump_t - 0.15) / 0.2, 0.0, 1.0)
	if finish_kind == "dunk":
		if velocity.y <= 0.25 and not _released:
			_released = true
			state = State.HANG
			_jump_t = 0.0
			velocity = Vector3.ZERO
			has_ball = false
			finish_released.emit("dunk")
	elif not _released and _jump_t >= 0.28:
		_released = true
		has_ball = false
		finish_released.emit("layup")
	if _jump_t > 0.3 and is_on_floor():
		_to_land()

func _hang(delta: float) -> void:
	_jump_t += delta
	velocity = Vector3.ZERO
	athlete.shot_pose.influence = 1.0
	athlete.shot_pose.phase = 1.0
	if _jump_t > 0.42:
		state = State.FINISH
		finish_kind = "drop"
		_jump_t = 0.35
		velocity = -dir_to_hoop() * 1.2

func _celebrate(delta: float) -> void:
	_celebrate_t += delta
	velocity.x = move_toward(velocity.x, 0, 20 * delta)
	velocity.z = move_toward(velocity.z, 0, 20 * delta)
	if _celebrate_kind != "dance":
		athlete.shot_pose.influence = clampf(minf(_celebrate_t / 0.2, (_celebrate_len - _celebrate_t) / 0.25), 0.0, 1.0)
		athlete.shot_pose.phase = fmod(_celebrate_t, 1.0)
	if _celebrate_t >= _celebrate_len:
		state = State.MOVE
		athlete.shot_pose.influence = 0.0
		athlete.shot_pose.pose = "shot"

func _stunned(delta: float) -> void:
	_stun_t -= delta
	velocity.x = move_toward(velocity.x, 0, 12 * delta)
	velocity.z = move_toward(velocity.z, 0, 12 * delta)
	athlete.rotation.z = move_toward(athlete.rotation.z, 0.0, delta)
	if _stun_t <= 0.0:
		state = State.MOVE

func _lunge(delta: float) -> void:
	_jump_t += delta
	var k := 1.0 - clampf(_jump_t / 0.35, 0.0, 1.0)
	velocity.x = _lunge_dir.x * 4.0 * k
	velocity.z = _lunge_dir.z * 4.0 * k
	# Reach in and pull back.
	var r := sin(clampf(_jump_t / 0.45, 0.0, 1.0) * PI)
	athlete.shot_pose.influence = r
	athlete.rotation.x = 0.18 * r
	if not _attempt_sent and _jump_t > 0.12:
		_attempt_sent = true
		steal_attempt.emit()
	if _jump_t > 0.45:
		state = State.MOVE
		athlete.rotation.x = 0.0
		athlete.shot_pose.influence = 0.0
		athlete.shot_pose.pose = "shot"

func _block(delta: float) -> void:
	_jump_t += delta
	velocity.x = move_toward(velocity.x, 0, 10 * delta)
	velocity.z = move_toward(velocity.z, 0, 10 * delta)
	athlete.shot_pose.influence = 1.0
	athlete.shot_pose.phase = 1.0
	if _jump_t > 0.12:
		athlete.play("Jump", 0.1)
	if not _attempt_sent and _jump_t > 0.1:
		_attempt_sent = true
		block_attempt.emit()
	if _jump_t > 0.3 and is_on_floor():
		_to_land()
		athlete.shot_pose.pose = "shot"

func hand_point() -> Vector3:
	## Highest hand position (arms up), used for blocks and dunks.
	return global_position + Vector3.UP * 2.35 * body_scale + global_transform.basis.z * 0.25

func release_point() -> Vector3:
	var fwd := global_transform.basis.z
	return global_position + Vector3.UP * 2.45 * body_scale + fwd * 0.2

func _update_ball(delta: float) -> void:
	if ball == null or not has_ball or not ball.held:
		return
	var s := body_scale
	var fwd := global_transform.basis.z
	var right := -global_transform.basis.x
	athlete.shot_pose.ball_world = ball.global_position
	match state:
		State.MOVE, State.STUN, State.LAND, State.CELEBRATE:
			var speed := flat_speed()
			var rate := 7.5 + speed * 0.9
			_dribble_t += delta * rate
			var sn := sin(_dribble_t)
			var h := absf(sn)
			var lead := (0.35 + speed * 0.04) * s
			var hand_h := 0.95 * s
			ball.global_position = global_position + right * 0.32 * s * _hand + fwd * lead + Vector3.UP * (Ball.RADIUS + h * (hand_h - Ball.RADIUS))
			if signf(sn) != _last_bounce_sign:
				_last_bounce_sign = signf(sn)
				Audio.play("bounce_%d" % (randi() % 3 + 1), -4.0 - randf() * 3.0, 0.08)
		State.SKILL:
			var dur: float = SKILL_TIME[skill]
			var p := clampf(_skill_t / dur, 0.0, 1.0)
			var e := p * p * (3.0 - 2.0 * p)
			match skill:
				"crossover", "behind_back":
					var x := lerpf(_hand, -_hand, e) * 0.32 * s
					var y := Ball.RADIUS + absf(cos(p * PI)) * (0.8 * s - Ball.RADIUS)
					var z := (0.35 if skill == "crossover" else -0.32) * s * sin(p * PI) + 0.2 * s * (1.0 - sin(p * PI))
					ball.global_position = global_position + right * x + fwd * z + Vector3.UP * y
					if p > 0.45 and p < 0.55 and absf(_last_bounce_sign) > 0.0:
						_last_bounce_sign = 0.0
						Audio.play("bounce_%d" % (randi() % 3 + 1), -2.0, 0.08)
				"spin":
					ball.global_position = global_position + right * 0.3 * s * _hand + fwd * 0.15 * s + Vector3.UP * 0.9 * s
				_:
					ball.global_position = ball.global_position.lerp(global_position + fwd * 0.3 * s + Vector3.UP * 1.1 * s, 1.0 - exp(-14.0 * delta))
			if p > 0.6:
				_last_bounce_sign = 1.0
		State.GATHER, State.JUMP:
			var set_point := global_position + Vector3.UP * 2.05 * s + fwd * 0.22 * s + right * 0.06 * s
			var target := release_point() if state == State.JUMP else set_point
			ball.global_position = ball.global_position.lerp(target, 1.0 - exp(-18.0 * delta))
		State.FINISH, State.HANG:
			var target := hand_point() if finish_kind == "dunk" else release_point()
			ball.global_position = ball.global_position.lerp(target, 1.0 - exp(-20.0 * delta))
		_:
			pass

## A block took the ball away before the release.
func cancel_shot() -> void:
	has_ball = false
	_released = true
	_shoot_held = false
	meter_changed.emit(false, meter, green_lo, green_hi)
	if state == State.GATHER:
		state = State.MOVE

func give_ball() -> void:
	has_ball = true
	ball.hold()
	if state in [State.LUNGE, State.BLOCK]:
		state = State.MOVE
