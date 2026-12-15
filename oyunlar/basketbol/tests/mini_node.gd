extends Node
var main: Node
var frame := 0
var a: MiniAthlete
var b: MiniAthlete
func _process(_d: float) -> void:
	frame += 1
	if frame == 3:
		main.hud._menu.visible = false
		main.cam.set_process(false)
		main.player.visible = false
		a = MiniAthlete.new()
		main.add_child(a)
		a.position = Vector3(-0.5, 0, 0)
		a.build({"jersey": Color(0.9, 0.2, 0.2)})
		b = MiniAthlete.new()
		main.add_child(b)
		b.position = Vector3(0.5, 0, 0)
		b.build({"jersey": Color(0.12, 0.31, 0.62), "mini_skin_tone": Color(0.45, 0.28, 0.18), "hair_color": Color(0.05,0.04,0.03)})
		b.play("Jog_Fwd")
	if frame == 6:
		main.cam.global_position = Vector3(0.0, 0.8, 2.2)
		main.cam.look_at(Vector3(0.0, 0.6, 0))
	if frame == 20:
		get_viewport().get_texture().get_image().save_png("user://shots/mini_front.png")
		main.cam.global_position = Vector3(0.0, 0.8, -2.2)
		main.cam.look_at(Vector3(0.0, 0.6, 0))
	if frame == 34:
		get_viewport().get_texture().get_image().save_png("user://shots/mini_back.png")
		get_tree().quit()
