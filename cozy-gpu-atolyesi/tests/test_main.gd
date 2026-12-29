extends SceneTree
## godot --headless --path . --script res://tests/test_main.gd

var failed := 0


func _initialize() -> void:
	await run()
	print("Results: %d failed" % failed)
	quit(1 if failed > 0 else 0)


func check(ok: bool, label: String) -> void:
	print(("ok   " if ok else "FAIL ") + label)
	if not ok:
		failed += 1


func run() -> void:
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var parts: Dictionary = main.get("_home")
	check(parts.size() >= 12, "GPU parçaları ayrı (%d)" % parts.size())
	check((main.get("_fans") as Array).size() == 2, "iki fan var")
	var home: Dictionary = parts.duplicate()
	main.call("_go", 2, 0.0)
	(main.get("_parts") as Tween).custom_step(5.0)
	var moved := 0
	for part: Node3D in home:
		if part.position.distance_to(home[part]) > 0.05:
			moved += 1
	check(moved == parts.size() - 1, "kart dışındaki her parça kalktı (%d)" % moved)
	main.call("_go", 1, 0.0)
	(main.get("_parts") as Tween).custom_step(5.0)
	var back := true
	for part: Node3D in home:
		back = back and part.position.is_equal_approx(home[part])
	check(back, "bütün parçalar yerine oturdu")
	var camera: Camera3D = main.get("camera")
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1024, 768)]:
		root.size = size
		await process_frame
		main.call("_fit_camera")
		for view in 2:
			main.call("_go", view, 0.0)
			var at := camera.unproject_position(Vector3(0.12, 1.1, -0.56))
			var area := root.get_visible_rect()
			check(area.grow(-60).has_point(at), "GPU ekranda: %s görünüm %d" % [size, view])
	main.queue_free()
	await process_frame
