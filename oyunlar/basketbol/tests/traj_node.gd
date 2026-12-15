extends Node
## Takes green / early / late releases from many spots and reports the results.
var main: Node
var frame := 0
var spots := [Vector3(10.4, 0, 0), Vector3(8.0, 0, 2.0), Vector3(7.0, 0, -3.0), Vector3(5.5, 0, 0), Vector3(6.0, 0, 4.5), Vector3(12.0, 0, 6.9), Vector3(10.0, 0, -5.0), Vector3(3.0, 0, 1.0), Vector3(1.0, 0, -1.0)]
var timings := [0.84, 0.84, 0.84, 0.84, 0.84, 0.84, 0.84, 0.84, 0.84, 0.70, 0.98, 0.3, 1.08]
var i := 0
var stage := 0
var t := 0
var pts_before := 0
var results := []
func _physics_process(_d: float) -> void:
	frame += 1
	if frame == 5:
		main.hud._on_play()
	if frame < 10 or i >= timings.size():
		return
	var p: Player = main.player
	match stage:
		0:
			if p.has_ball and p.state == Player.State.MOVE and not main._returning:
				p.global_position = spots[i % spots.size()]
				p.velocity = Vector3.ZERO
				pts_before = main.points
				p.shoot_pressed(true)
				t = 0
				stage = 1
		1:
			t += 1
			if t >= int(timings[i] * Player.METER_TIME * 60) or p.state != Player.State.GATHER:
				p.shoot_released()
				stage = 2
		2:
			if main._returning or (p.has_ball and p.state == Player.State.MOVE and t > 30):
				results.append("%s d=%.1f %s %s" % [main._shot_quality, p.distance_to_hoop(), "MAKE" if main.points > pts_before else "miss", "+%d" % (main.points - pts_before)])
				i += 1
				stage = 3
			t += 1
		3:
			if p.has_ball and not main._returning:
				stage = 0
	if i >= timings.size():
		for r in results: print(r)
		print("pts=", main.points, " coins=", main.coins)
		get_tree().quit()
