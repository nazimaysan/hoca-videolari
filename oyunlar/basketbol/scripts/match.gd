class_name MatchDirector
extends Node
## 1v1 half-court game against the CPU: first to 11, 3-minute clock, 24-second shot clock.
## Makes and defensive rebounds give the ball to the other side at the top of the key.

signal finished(user_won: bool, user_pts: int, cpu_pts: int)

const TARGET := 11
const GAME_TIME := 180.0
const SHOT_CLOCK := 24.0
const ANKLE_P := [0.55, 0.42, 0.3]
const CPU_STEAL := [0.12, 0.19, 0.27]
const CPU_BLOCK := [0.2, 0.3, 0.4]

var main: Node
var user: Player
var cpu: Player
var ball: Ball
var hoop: Hoop
var brain: RobotBrain
var difficulty := 1

var score := [0, 0]
var game_clock := GAME_TIME
var shot_clock := SHOT_CLOCK
var phase := "off"        # off, check, live, shot, loose, over
var possession := 0       # 0 = user, 1 = cpu
var last_shooter := -1
var sudden_death := false
var _phase_t := 0.0
var _next_team := 0
var _block_watch: Player = null
var _block_t := 0.0

func start(diff: int) -> void:
	difficulty = diff
	brain.difficulty = diff
	score = [0, 0]
	game_clock = GAME_TIME
	sudden_death = false
	_check(0, "YOUR BALL")

func team_of(p: Player) -> int:
	return 0 if p == user else 1

func player_of(team: int) -> Player:
	return user if team == 0 else cpu

func handler() -> Player:
	if user.has_ball:
		return user
	if cpu.has_ball:
		return cpu
	return null

# --- possessions ------------------------------------------------------------------

func _check(team: int, msg := "") -> void:
	phase = "check"
	_phase_t = 0.9
	possession = team
	shot_clock = SHOT_CLOCK
	var rim := hoop.rim_center
	var top := Vector3(rim.x - 7.2, 0, rim.z + randf_range(-1.0, 1.0))
	var off := player_of(team)
	var def := player_of(1 - team)
	off.global_position = top
	def.global_position = Vector3(rim.x - 5.6, 0, top.z * 0.5)
	for p in [off, def]:
		p.reset_state()
		p.has_ball = false
		p.contest = 0.0
	off.rotation.y = atan2(rim.x - top.x, rim.z - top.z)
	def.rotation.y = off.rotation.y + PI
	off.give_ball()
	ball.global_position = off.global_position + Vector3.UP * 1.0
	if team == 1:
		brain.new_possession()
	if msg != "":
		main.hud.feedback(msg, Color.WHITE, false)
	main.hud.set_match(score[0], score[1], game_clock, shot_clock)
	main.cam.snap()

func _turnover(to_team: int, msg: String, delay := 0.7) -> void:
	phase = "pause"
	_phase_t = delay
	_next_team = to_team
	main.hud.feedback(msg, Hud.ORANGE if to_team == 0 else Color(1, 0.4, 0.35), true)

# --- events from main / players -----------------------------------------------------

## Rebound counts per team [user, cpu], for balancing.
var oreb := [0, 0]
var blocks := [0, 0]
var jumpers := [0, 0]
var dreb := [0, 0]

func on_shot(shooter: Player) -> void:
	phase = "shot"
	last_shooter = team_of(shooter)
	_phase_t = 0.0
	brain.on_shot(shooter == cpu)
	jumpers[last_shooter] += 1

func on_scored(pts: int) -> void:
	score[last_shooter] += pts
	main.hud.set_match(score[0], score[1], game_clock, shot_clock)
	if score[last_shooter] >= TARGET or sudden_death:
		_end()
		return
	phase = "pause"
	_phase_t = 1.3
	_next_team = 1 - last_shooter

func on_skill(p: Player, n: String) -> void:
	if p != user or phase != "live" or n == "euro":
		return
	var d := cpu.global_position - user.global_position
	d.y = 0
	if d.length() < 1.9 and d.normalized().dot(user.dir_to_hoop()) > 0.0 and randf() < ANKLE_P[difficulty]:
		cpu.stun(1.0)
		main.hud.feedback("ANKLES!", Hud.ORANGE)
		Audio.play("ooh", -4.0, 0.0)
		main.hype("ankle_breaker")
		Audio.play("cheer", -4.0, 0.0)
		main.arena.cheer(1.0)
		main.cam.add_trauma(0.2)

func on_steal_attempt(p: Player) -> void:
	var h := handler()
	if h == null or h == p or h.is_shooting():
		return
	var reach := p.global_position + p.global_transform.basis.z * 0.5
	if Vector2(reach.x - ball.global_position.x, reach.z - ball.global_position.z).length() > 1.0:
		return
	var chance: float = 0.45 if p == user else CPU_STEAL[difficulty]
	if h.state == Player.State.SKILL:
		chance *= 0.4
	if h.flat_speed() < 1.0:
		chance += 0.12
	if randf() < chance:
		h.has_ball = false
		p.give_ball()
		Audio.play("squeak_1", -2.0)
		_turnover(team_of(p), "STEAL!")
		main.arena.cheer(0.7)

## After a block the blocked shooter cannot grab the loose ball straight away.
var _block_roll := 1.0
var _grab_lock: Player
var _grab_lock_t := 0.0

func on_block_attempt(p: Player) -> void:
	_block_watch = p
	_block_t = 0.35
	_block_roll = randf()   # one roll per jump, not one per frame

func _try_block(p: Player) -> bool:
	var shooter := player_of(1 - team_of(p))
	var hp := p.hand_point()
	var near := Vector2(hp.x - shooter.global_position.x, hp.z - shooter.global_position.z).length() < 1.2
	if not near:
		return false
	# The blocker has to be between the shooter and the rim.
	var to_blocker := p.global_position - shooter.global_position
	to_blocker.y = 0
	if to_blocker.length() > 0.2 and to_blocker.normalized().dot(shooter.dir_to_hoop()) < 0.2:
		return false
	var chance: float = 0.55 if p == user else CPU_BLOCK[difficulty]
	if shooter.state == Player.State.FINISH and shooter.finish_kind == "dunk":
		chance *= 0.5
	if shooter.has_ball and shooter.is_shooting():
		if _block_roll >= chance:
			return false
		shooter.cancel_shot()
	elif ball.in_shot and ball.global_position.distance_to(hp) < 0.9 and ball.linear_velocity.y > 0.0:
		if _block_roll >= chance:
			return false
	else:
		return false
	# Swat it hard to the side, away from the shooter's hands.
	var away := (ball.global_position - hoop.rim_center)
	away.y = 0
	away = away.normalized() if away.length() > 0.1 else Vector3(-1, 0, 0)
	var side := away.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
	ball.launch(side * randf_range(5.0, 6.5) + away * 2.5 + Vector3(0, 1.5, 0), false, hoop.rim_center)
	phase = "loose"
	last_shooter = 1 - team_of(p)
	_phase_t = 0.0
	_grab_lock = shooter
	_grab_lock_t = 1.0
	blocks[team_of(p)] += 1
	main.hud.feedback("BLOCKED!", Hud.ORANGE if p == user else Color(1, 0.4, 0.35))
	if p == user:
		main.hype("rejected" if randf() < 0.5 else "get_outta_here")
	Audio.play("cheer", -4.0, 0.0)
	main.arena.cheer(1.0)
	main.cam.add_trauma(0.3)
	return true

func _end() -> void:
	phase = "over"
	user.reset_state()
	cpu.reset_state()
	finished.emit(score[0] > score[1], score[0], score[1])

# --- per frame --------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if phase == "off" or phase == "over":
		return
	match phase:
		"check":
			_phase_t -= delta
			user.velocity = Vector3.ZERO
			cpu.velocity = Vector3.ZERO
			if _phase_t <= 0.0:
				phase = "live"
			return
		"pause":
			_phase_t -= delta
			if _phase_t <= 0.0:
				_check(_next_team, "YOUR BALL" if _next_team == 0 else "CPU BALL")
			return
	game_clock = maxf(game_clock - delta, 0.0)
	if phase == "live":
		shot_clock = maxf(shot_clock - delta, 0.0)
		if shot_clock <= 0.0 and handler() != null and not handler().is_shooting():
			Audio.play("buzzer", -4.0)
			handler().has_ball = false
			_turnover(1 - possession, "SHOT CLOCK")
			return
	if game_clock <= 0.0 and phase == "live":
		if score[0] != score[1]:
			Audio.play("buzzer", -2.0)
			_end()
			return
		elif not sudden_death:
			sudden_death = true
			main.hud.feedback("NEXT BUCKET WINS", Color.WHITE, false)
	_update_contest()
	if _block_t > 0.0 and _block_watch:
		_block_t -= delta
		if _try_block(_block_watch):
			_block_t = 0.0
	_grab_lock_t -= delta
	if phase == "shot" or phase == "loose":
		_phase_t += delta
		if phase == "shot" and _phase_t > 0.5 and not main.shot_scored() and ball.global_position.y < Hoop.RIM_H - 0.3 and ball.linear_velocity.y < 0.0:
			phase = "loose"
		if phase == "loose":
			_rebound()
			if _phase_t > 7.0:
				_turnover(1 - last_shooter, "")
	main.hud.set_match(score[0], score[1], game_clock, shot_clock)

func _update_contest() -> void:
	var h := handler()
	if h == null:
		return
	var def := player_of(1 - team_of(h))
	var d := def.global_position - h.global_position
	d.y = 0
	var front := d.normalized().dot(h.dir_to_hoop()) > 0.2
	h.contest = clampf((1.9 - d.length()) / 1.2, 0.0, 1.0) * (1.0 if front else 0.4)
	if def.state == Player.State.STUN:
		h.contest = 0.0

func _rebound() -> void:
	if ball.held:
		return
	var bp := ball.global_position
	var dist := {}
	for p in [user, cpu]:
		dist[p] = Vector2(bp.x - p.global_position.x, bp.z - p.global_position.z).length()
	for p in [user, cpu]:
		if p.is_busy() or (p == _grab_lock and _grab_lock_t > 0.0):
			continue
		var reach: float = 2.2 * p.body_scale
		var r := 1.05 if p == user else 0.75
		# The CPU never takes a board the user is closer to.
		if p == cpu and dist[user] < dist[cpu] + 0.15:
			continue
		if bp.y < reach and dist[p] < r:
			ball.in_shot = false
			p.give_ball()
			var t := team_of(p)
			if t == last_shooter:
				oreb[t] += 1
				phase = "live"
				possession = t
				shot_clock = maxf(shot_clock, 14.0)
				if _grab_lock_t < -1.0:
					main.hud.feedback("OFFENSIVE BOARD", Color.WHITE, false)
			else:
				dreb[t] += 1
				_turnover(t, "REBOUND", 0.5)
			return
