extends Node
var main: Node
var frame := 0
var views := [
	[Vector3(0, 5.6, 12.5), Vector3(4, 1.3, 0)],
	[Vector3(-11, 4.5, 0), Vector3(12, 3, 0)],
	[Vector3(3, 1.7, -2), Vector3(-4, 4, 10)],
	[Vector3(0, 2, 6), Vector3(0, 10, 0)],
]
func _process(_d: float) -> void:
	frame += 1
	if frame == 5:
		main.hud._menu.visible = false
		main.cam.set_process(false)
	if frame == 6:
		main.arena.cheer(1.0)
	if frame >= 10 and (frame - 10) % 12 == 0:
		var i := (frame - 10) / 12
		if i > 0:
			get_viewport().get_texture().get_image().save_png("user://shots/arena_%d.png" % (i - 1))
		if i >= views.size():
			get_tree().quit()
			return
		main.cam.global_position = views[i][0]
		main.cam.look_at(views[i][1])
