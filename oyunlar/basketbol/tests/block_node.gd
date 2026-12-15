extends Node
## User jumpers with a hard CPU guarding: count blocks and who gets the ball next.
var main: Node
var f := 0
var shots := 0
var log := {}
var wait := 0
func _physics_process(_d: float) -> void:
	f += 1
	var p: Player = main.player
	if f == 3:
		main.hud._sel_mode = "match"
		main.hud._sel_mini = true
		main.hud._sel_diff = 1
		main.hud._on_play()
	if f == 4:
		p.world_input = true
	var d = main.director
	var fb: String = main.hud._feedback.text
	if main.hud._feedback.modulate.a > 0.9:
		log[fb + str(f / 30)] = fb
	wait -= 1
	if p.state == Player.State.GATHER and p.meter < 0.05:
		pass
	if d.phase == "live" and p.has_ball and p.state == Player.State.MOVE and wait <= 0:
		# Walk to ~5.5 m then shoot with the CPU in the face.
		if false:
			var dir := p.dir_to_hoop()
			p.world_input = true
			p.input_move = Vector2(dir.x, dir.z)
		else:
			p.input_move = Vector2.ZERO
			p.shoot_pressed(false)
			shots += 1
			wait = 30
	if p.state == Player.State.GATHER and p.meter > 0.84:
		p.shoot_released()
	if shots >= 25 or f > 60 * 200:
		var counts := {}
		for k in log:
			counts[log[k]] = counts.get(log[k], 0) + 1
		print("block test: shots=", shots, " feedback=", counts, " oreb=", d.oreb, " dreb=", d.dreb, " score=", d.score, " shots_up=", d.jumpers, " blocks=", d.blocks)
		get_tree().quit()
