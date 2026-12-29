class_name Play
extends RefCounted
## Oyunu parmakla oynar: gerçek dokunma olayları gönderir.

var main: Node3D
var tree: SceneTree
var builder: Builder
var card: Card


func _init(main_node: Node3D) -> void:
	main = main_node
	tree = main.get_tree()
	builder = main.get("builder")
	card = main.get("card")


func wait(seconds: float) -> void:
	await tree.create_timer(seconds).timeout


func touch(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = at
	event.global_position = at
	tree.root.push_input(event, true)


func move(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = at
	event.global_position = at
	tree.root.push_input(event, true)


func on_screen(local: Vector3) -> Vector2:
	return builder.camera.unproject_position(card.to_global(local))


## Tutulan parçayı verilen yere getirecek parmak noktası.
func finger_for(home: Vector3) -> Vector2:
	return on_screen(Vector3(home.x, Builder.HOLD_HEIGHT, home.z + 0.07))


func carry(item: Dictionary, to: Vector3, let_go := true) -> void:
	var from := on_screen((item["node"] as Node3D).position)
	var goal := finger_for(to)
	touch(from, true)
	for i in 8:
		move(from.lerp(goal, (i + 1) / 8.0))
		await tree.process_frame
	await wait(0.12)
	if let_go:
		touch(goal, false)


func place_next(index := 0) -> void:
	await wait(0.7)
	var item := builder.loose[index]
	await carry(item, item["homes"][0])
	await wait(1.4)


func paint_strokes(rows := 5) -> void:
	for row in rows:
		var z := lerpf(-0.24, 0.24, row / float(maxi(rows - 1, 1)))
		touch(on_screen(Vector3(-0.6, 0.345, z)), true)
		for i in 9:
			move(on_screen(Vector3(lerpf(-0.6, 0.6, i / 8.0), 0.345, z)))
			await tree.process_frame
		touch(on_screen(Vector3(0.6, 0.345, z)), false)
