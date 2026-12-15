extends Node
var main: Node
var t := 0.0
var max_y := 0.0
var phase := 0
func _ready() -> void:
	main._on_start("shootaround", 1, false)
func _physics_process(d: float) -> void:
	t += d
	var p: Player = main.player
	max_y = maxf(max_y, p.global_position.y)
	var h: Vector3 = main.hoop.rim_center
	var to := Vector3(h.x - p.global_position.x, 0, h.z - p.global_position.z)
	# Drive in circles around the paint while dribbling, then shoot near the rim.
	var cb: Basis = main.cam.global_transform.basis
	var dir := to.normalized().rotated(Vector3.UP, sin(t * 2.0) * 1.2)
	var f := -cb.z; f.y = 0; f = f.normalized()
	var r := cb.x; r.y = 0; r = r.normalized()
	main.hud.move = Vector2(dir.dot(r), -dir.dot(f))
	main.hud.sprint = true
	if to.length() < 2.2 and p.has_ball and p.state == Player.State.MOVE:
		p.shoot_pressed(true)
		phase += 1
	if p.state == Player.State.GATHER and p.meter > 0.8:
		p.shoot_released()
	if t > 20.0:
		print("drive test: max_y=%.2f shots=%d pts=%d" % [max_y, main.shots, main.points])
		get_tree().quit()
