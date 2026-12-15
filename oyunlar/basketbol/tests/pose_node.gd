extends Node
var main: Node
var f := 0
func _physics_process(_d: float) -> void:
	f += 1
	var p: Player = main.player
	if f == 3:
		main.hud._menu.visible = false
		main.cam.set_process(false)
		main._playing = false
		p.set_physics_process(true)
		p.has_ball = false
		main.ball.global_position = Vector3(0.0, 0.6, 1.2)
		p.global_position = Vector3(0, 0, 0)
		p.rotation.y = 0
		main.cam.global_position = Vector3(2.6, 1.3, 1.6)
		main.cam.look_at(Vector3(0, 1.0, 0.3))
	if f == 10:
		p.defend_pressed(false)
	if f == 10 + 13:
		get_viewport().get_texture().get_image().save_png("user://shots/pose_steal.png")
	if f == 60:
		main.cam.global_position = Vector3(3.6, 1.9, 2.2)
		main.cam.look_at(Vector3(0, 1.9, 0.3))
		p.defend_pressed(true)
	if f == 60 + 16:
		get_viewport().get_texture().get_image().save_png("user://shots/pose_block.png")
		get_tree().quit()
