extends Node
var main: Node
var frame := 0
func _process(_d: float) -> void:
	frame += 1
	if frame == 3:
		main.player.athlete.anim.play("A_TPose")
		main.player.athlete.anim.pause()
		var sk: Skeleton3D = main.player.athlete.skeleton
		print("skel xf=", sk.transform, " parent=", sk.get_parent().name, " ", sk.get_parent().transform)
		var h := sk.find_bone("Head")
		print("head rest global=", sk.get_bone_global_rest(h).origin, " pose=", sk.get_bone_global_pose(h).origin)
		for c in sk.get_children():
			if c is BoneAttachment3D:
				for m in c.get_children():
					print(m.name, " global=", m.global_transform.origin, " att=", c.global_transform.origin)
	if frame == 10:
		main.hud._menu.visible = false
		var p: Vector3 = main.player.global_position
		main.cam.set_process(false)
		main.cam.global_position = p + Vector3(0, 1.6, 1.4)
		main.cam.look_at(p + Vector3(0, 1.55, 0))
	if frame == 20:
		get_viewport().get_texture().get_image().save_png("user://shots/hair_front.png")
		main.cam.global_position = main.player.global_position + Vector3(1.4, 1.6, 0)
		main.cam.look_at(main.player.global_position + Vector3(0, 1.55, 0))
	if frame == 30:
		get_viewport().get_texture().get_image().save_png("user://shots/hair_side.png")
		get_tree().quit()
