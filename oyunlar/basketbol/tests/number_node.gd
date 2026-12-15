extends Node
var main: Node
var f := 0
func _process(_d: float) -> void:
	f += 1
	if f == 3:
		main.hud._menu.visible = false
		main.cam.set_process(false)
		main._set_cpu_active(true)
		main.brain.set_physics_process(false)
		main.cpu.set_physics_process(false)
		main.player.global_position = Vector3(0, 0, 0)
		main.player.rotation.y = 0
		main.cpu.global_position = Vector3(1.3, 0, 0)
		main.cpu.rotation.y = PI
		if "--mini_style" in OS.get_cmdline_user_args():
			main.mini = true
			main._dress_players()
			main.player.global_position = Vector3(0.3, 0, 0)
			main.cpu.global_position = Vector3(1.1, 0, 0)
	if f == 8:
		main.cam.global_position = Vector3(0.65, 1.4, 3.0)
		main.cam.look_at(Vector3(0.65, 1.0, 0))
	if f == 20:
		get_viewport().get_texture().get_image().save_png("user://shots/num.png")
		get_tree().quit()
