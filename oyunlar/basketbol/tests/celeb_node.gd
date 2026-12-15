extends Node
## Shop items in play: huss huss green call, Hype Man, goggles celebration after a green three.
var main: Node
var frame := 0
var celebrated := false
func _physics_process(_d: float) -> void:
	frame += 1
	var s: Store = main.store
	if frame == 3:
		for id in ["gc_huss", "an_hype", "cel_goggles"]:
			s.owned[id] = true
			s.equip(id)
		main.hud._on_play()
	if main.player.state == Player.State.CELEBRATE:
		celebrated = true
	if frame == 20:
		main.player.global_position = Vector3(5.0, 0, 5.0)
	if frame == 40: main.player.shoot_pressed(true)
	if frame == 40 + int(0.84 * Player.METER_TIME * 60): main.player.shoot_released()
	if frame == 400:
		print("celeb test: pts=", main.points, " celebrated=", celebrated, " sounds=", Audio.history.filter(func(k): return k in ["huss_huss", "green", "v_cooking"]))
		get_tree().quit()
