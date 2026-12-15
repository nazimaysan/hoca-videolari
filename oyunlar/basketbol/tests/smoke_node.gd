extends Node
## Headless smoke test, started with:  godot --headless --fixed-fps 60 -- --smoke
var main: Node
var frame := 0
func _physics_process(_d: float) -> void:
	frame += 1
	if frame == 5: main.hud._on_play()
	if frame == 10: main.hud.move = Vector2(-0.7, -0.4)
	if frame == 80:
		main.hud.move = Vector2.ZERO
		print("pos after run: ", main.player.global_position.snapped(Vector3.ONE * 0.01), " anim=", main.player.athlete._current)
	if frame == 100: main.player.shoot_pressed(true)
	if frame == 100 + int(0.84 * Player.METER_TIME * 60): main.player.shoot_released()
	if frame == 420:
		print("after shot1 (green): pts=", main.points, " makes=", main.makes, " shots=", main.shots, " coins=", main.coins, " has_ball=", main.player.has_ball)
		main.player.global_position = Vector3(5.0, 0, 5.0)
	if frame == 440: main.player.shoot_pressed(true)
	if frame == 440 + int(0.84 * Player.METER_TIME * 60): main.player.shoot_released()
	if frame == 760:
		print("after shot2 (3pt green): pts=", main.points, " makes=", main.makes, " coins=", main.coins)
	if frame == 780: main.player.shoot_pressed(true)
	if frame == 780 + int(0.3 * Player.METER_TIME * 60): main.player.shoot_released()
	if frame == 1100:
		print("after shot3 (very early): pts=", main.points, " makes=", main.makes, " shots=", main.shots)
		for i in 4: main._on_camera()
		print("camera ok: ", main.cam.mode_name())
		get_tree().quit()
