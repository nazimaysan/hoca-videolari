class_name RobotBrain
extends Node
## CPU opponent: drives its Player with world-space inputs, like a thumb on a stick.
## Difficulty 0 = easy, 1 = medium, 2 = hard.

var me: Player
var foe: Player
var ball: Ball
var director: Node   # MatchDirector
var difficulty := 1

var _think_t := 0.0
var _spot := Vector3.ZERO
var _release_at := -1.0
var _block_wait := -1.0
var _steal_cd := 1.5
var _skill_cd := 0.0
var _drive := false

const GREEN_P := [0.28, 0.45, 0.62]
const SHOOT_P := [0.35, 0.5, 0.6]
const GAP := [1.45, 1.2, 1.0]
const SPEED := [0.82, 0.93, 1.0]
const STEAL_P := [0.35, 0.5, 0.65]
const BLOCK_P := [0.35, 0.6, 0.8]
const REACT := [0.38, 0.26, 0.16]
## How often the CPU crashes the glass after its own shot (otherwise it gets back on defence).
const CRASH_P := [0.25, 0.4, 0.55]
## Rebound chase speed.
const CHASE_SPEED := [0.72, 0.82, 0.92]

var _crash := true
var _loose_t := 0.0

## A shot went up: decide whether to crash the offensive glass.
func on_shot(mine: bool) -> void:
	_crash = (not mine) or randf() < CRASH_P[difficulty]
	_loose_t = 0.0

func new_possession() -> void:
	_think_t = 0.2
	_release_at = -1.0
	_drive = false
	var rim := me.hoop.rim_center
	var spots := [Vector3(-5.4, 0, 0), Vector3(-4.6, 0, 3.6), Vector3(-4.6, 0, -3.6),
		Vector3(-1.2, 0, 6.0), Vector3(-1.2, 0, -6.0), Vector3(-3.8, 0, 1.5), Vector3(-3.8, 0, -1.5)]
	var s: Vector3 = spots[randi() % spots.size()]
	_spot = Vector3(rim.x, 0, rim.z) + s

func _physics_process(delta: float) -> void:
	if me == null or director == null:
		return
	me.input_move = Vector2.ZERO
	me.input_sprint = false
	me.face_target = null
	var phase: String = director.phase
	if phase == "live" or phase == "loose" or phase == "shot":
		if me.has_ball:
			_offense(delta)
		elif foe.has_ball:
			_defense(delta)
		else:
			_chase(delta)

func _steer(target: Vector3, sprint := false, scale := 1.0) -> void:
	var d := Vector3(target.x - me.global_position.x, 0, target.z - me.global_position.z)
	if d.length() < 0.25:
		return
	var k: float = clampf(d.length() / 1.2, 0.0, 1.0) * SPEED[difficulty] * scale
	var v: Vector3 = d.normalized() * k
	me.input_move = Vector2(v.x, v.z)
	me.input_sprint = sprint

func _offense(delta: float) -> void:
	if me.state == Player.State.GATHER:
		if _release_at < 0.0:
			var c := (me.green_lo + me.green_hi) * 0.5
			if randf() < GREEN_P[difficulty]:
				_release_at = c + randf_range(-0.3, 0.3) * (me.green_hi - me.green_lo)
			else:
				_release_at = c + randf_range(0.07, 0.22) * (1.0 if randf() < 0.5 else -1.0)
		if me.meter >= _release_at:
			me.shoot_released()
			_release_at = -1.0
		return
	if me.is_busy() or me.state == Player.State.SKILL:
		return
	var rim := me.hoop.rim_center
	var d := me.distance_to_hoop()
	var to_foe := foe.global_position - me.global_position
	to_foe.y = 0
	var foe_d := to_foe.length()
	var to_rim := me.dir_to_hoop()
	var guarded := foe_d < 1.8 and to_foe.normalized().dot(to_rim) > 0.3 and foe.state != Player.State.STUN
	_skill_cd -= delta
	_think_t -= delta
	if _think_t <= 0.0:
		_think_t = randf_range(0.25, 0.45)
		var clock: float = director.shot_clock
		if d < Player.FINISH_RANGE and _drive:
			me.input_sprint = true
			me.shoot_pressed()
			return
		if (not guarded or clock < 3.5) and d < 7.8 and (randf() < SHOOT_P[difficulty] or clock < 3.5):
			if d > 2.2:
				me.shoot_pressed()
				return
		if guarded and foe_d < 1.5 and _skill_cd <= 0.0 and randf() < 0.45 + difficulty * 0.1:
			_skill_cd = 1.4
			if randf() < 0.3:
				me.skill_hold()
			else:
				me.skill_tap()
			_drive = true
			return
		if not guarded and d < 6.5 and randf() < 0.5:
			_drive = true
	if _drive:
		var lane := Vector3(rim.x, 0, rim.z)
		if guarded:
			# Go around the defender.
			var side := to_rim.cross(Vector3.UP) * (1.0 if to_foe.cross(to_rim).y > 0 else -1.0)
			lane = me.global_position + to_rim * 2.0 + side * 1.5
		_steer(lane, true)
	else:
		_steer(_spot, false, 0.8)
		if Vector2(me.global_position.x - _spot.x, me.global_position.z - _spot.z).length() < 0.6 and randf() < 0.02:
			new_possession()

func _defense(delta: float) -> void:
	var rim := me.hoop.rim_center
	var fp := foe.global_position
	var to_rim := Vector3(rim.x - fp.x, 0, rim.z - fp.z)
	var gap: float = GAP[difficulty]
	if foe.distance_to_hoop() < 3.0:
		gap *= 0.7
	var guard := fp + to_rim.normalized() * minf(gap, to_rim.length() * 0.6)
	var far := me.global_position.distance_to(guard) > 2.5
	_steer(guard, far)
	me.face_target = fp
	# Contest / block a shot.
	if foe.is_shooting():
		var dist := Vector2(me.global_position.x - fp.x, me.global_position.z - fp.z).length()
		if _block_wait < 0.0 and dist < 1.8:
			_block_wait = REACT[difficulty] + randf_range(0.0, 0.08)
		if _block_wait >= 0.0:
			_block_wait -= delta
			if _block_wait <= 0.0:
				_block_wait = -2.0
				if randf() < BLOCK_P[difficulty]:
					me.defend_pressed(true)
		_steer(fp, true)
		return
	elif _block_wait < -1.0:
		_block_wait = -1.0
	# Reach for steals now and then.
	_steal_cd -= delta
	if _steal_cd <= 0.0:
		_steal_cd = randf_range(1.0, 1.8) - difficulty * 0.2
		var dist2 := me.global_position.distance_to(fp)
		if dist2 < 1.5 and randf() < STEAL_P[difficulty]:
			me.defend_pressed(false)

func _chase(delta: float) -> void:
	var bp := ball.global_position
	var rim := me.hoop.rim_center
	var rim_flat := Vector3(rim.x, 0, rim.z)
	var to_ball := Vector2(bp.x - me.global_position.x, bp.z - me.global_position.z).length()
	if director.phase == "shot":
		if _crash:
			# Drift toward the rim while the shot is in the air (no sprint).
			_steer(rim_flat + (me.global_position - rim_flat).normalized() * 2.6, false, 0.7)
		return
	_loose_t += delta
	# Reaction time before going after the rebound.
	if _loose_t < REACT[difficulty] + 0.2:
		return
	if not _crash and to_ball > 2.5:
		# Get back: stand between the ball and the top of the key.
		var back := rim_flat + (Vector3(bp.x, 0, bp.z) - rim_flat).normalized() * 5.5
		_steer(back, false, 0.8)
		return
	_steer(Vector3(bp.x, 0, bp.z), to_ball > 3.0, CHASE_SPEED[difficulty])
