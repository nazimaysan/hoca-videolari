extends Node
## Bot vs bot: a RobotBrain drives the user's player too, to play whole games fast.
var main: Node
var t := 0.0
var started := false
var ubrain: RobotBrain
var events := {}
var last_phase := ""
var max_y := 0.0
func _ready() -> void:
	Engine.time_scale = 4.0
	Engine.physics_ticks_per_second = 240
	Engine.max_physics_steps_per_frame = 16
func _physics_process(d: float) -> void:
	t += d
	if not started and t > 0.2:
		started = true
		main.hud._sel_mode = "match"
		main.hud._sel_diff = 1
		main.hud._sel_mini = "--mini_style" in OS.get_cmdline_user_args()
		main.hud._on_play()
		main.player.world_input = true
		ubrain = RobotBrain.new()
		ubrain.me = main.player
		ubrain.foe = main.cpu
		ubrain.ball = main.ball
		ubrain.director = main.director
		ubrain.difficulty = 1
		main.add_child(ubrain)
		main.hud.move = Vector2.ZERO
		main.director.finished.connect(func(w, u, c):
			print("FINISHED won=%s %d-%d t=%.1f oreb=%s dreb=%s max_y=%.2f" % [w, u, c, t, main.director.oreb, main.director.dreb, max_y])
			get_tree().quit())
		for p in [main.player, main.cpu]:
			p.skill_used.connect(func(n): events[n] = events.get(n, 0) + 1)
			p.finish_released.connect(func(k):
				events[k] = events.get(k, 0) + 1
				print("%s %s d=%.1f contest=%.2f ball=%s" % ["USER" if p == main.player else "CPU", k, p.distance_to_hoop(), p.contest, main.ball.global_position]))
			p.shot_released.connect(func(q, _m):
				events["jumper_" + q] = events.get("jumper_" + q, 0) + 1
				print("%s jumper %s d=%.1f contest=%.2f" % ["USER" if p == main.player else "CPU", q, p.distance_to_hoop(), p.contest]))
		main.hoop.scored.connect(func(b): print("  hoop scored signal, shooter=", "USER" if main._shooter == main.player else "CPU", " score=", main.director.score))
	if started:
		# The HUD would overwrite the bot's inputs; feed them back from the brain.
		main.hud.move = main.player.input_move
		main.hud.sprint = main.player.input_sprint
		max_y = maxf(max_y, maxf(main.player.global_position.y, main.cpu.global_position.y))
		var ph: String = main.director.phase
		if ph != last_phase:
			last_phase = ph
			events["phase_" + ph] = events.get("phase_" + ph, 0) + 1
		var fb: String = main.hud._feedback.text
		if main.hud._feedback.modulate.a > 0.99 and fb != "" and not events.has("fb_" + fb + str(int(t))):
			events["fb_" + fb + str(int(t))] = 1
	if t > 240.0:
		print("TIMEOUT score=%s phase=%s events=%s" % [main.director.score, main.director.phase, events])
		get_tree().quit()
