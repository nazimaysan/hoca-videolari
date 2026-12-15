extends Node
## Repro: user shoots a jumper with the CPU guarding; trace phase and ball.
var main: Node
var f := 0
var t0 := -1
func _physics_process(_d: float) -> void:
	f += 1
	var p: Player = main.player
	if f == 3:
		main.hud._sel_mode = "match"
		main.hud._sel_mini = true
		main.hud._on_play()
	if f == 80 and p.has_ball:
		p.shoot_pressed(true)
		t0 = f
	if t0 > 0 and f == t0 + int(0.84 * Player.METER_TIME * 60):
		p.shoot_released()
	if t0 > 0 and f >= t0 and f < t0 + 200 and (f - t0) % 5 == 0:
		var b: Ball = main.ball
		print("%d phase=%s held=%s in_shot=%s ball=%s v=%s user_has=%s cpu_has=%s ustate=%d fb=%s" % [f - t0, main.director.phase, b.held, b.in_shot, b.global_position.snapped(Vector3.ONE * 0.01), b.linear_velocity.snapped(Vector3.ONE * 0.1), p.has_ball, main.cpu.has_ball, p.state, main.hud._feedback.text])
	if f == t0 + 200:
		get_tree().quit()
