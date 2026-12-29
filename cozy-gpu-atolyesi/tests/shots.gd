extends Node
## godot --path . --fixed-fps 60 res://tests/shots.tscn : oyunun her ekranının resmini build/ içine yazar.

func _ready() -> void:
	Game.saving = false
	# Resim almadığı karelerde çizim kapalı: --fixed-fps 60 ile çalıştır.
	RenderingServer.render_loop_enabled = false
	DirAccess.make_dir_recursive_absolute("res://build")
	await run()
	get_tree().quit()


func snap(id: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/%s.png" % id)
	RenderingServer.render_loop_enabled = false


func run() -> void:
	Game.reset()
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	add_child(main)
	await get_tree().process_frame
	var hand := Play.new(main)
	var builder: Builder = main.get("builder")
	var ui: Ui = main.get("ui")
	Game.reset()
	seed(4)
	Game.fill_orders()
	Game.coins = 3000
	for i in [1, 2]:
		Game.buy("fan", i)
	for i in [3, 4, 6]:
		Game.buy("color", i)
	Game.buy("chip", 1)
	Game.orders[1] = {"name": "Defne", "reason": Game.REASONS[6], "shell": 1, "fan": 1, "fan_color": 0}
	main.go(1, 0.0)
	main.open_orders()
	await snap("a_siparis")
	ui.close_sheet()
	main.start_build(Game.orders[1])
	await hand.wait(1.2)
	await hand.carry(builder.loose[0], builder.loose[0]["homes"][0] + Vector3(0.28, 0, 0.1), false)
	await snap("b_cip")
	hand.touch(Vector2.ZERO, false)
	await hand.place_next()
	await hand.wait(0.5)
	await snap("c_bellek")
	for i in 3:
		await hand.place_next()
	await hand.wait(0.5)
	await snap("d_sogutucu")
	await hand.place_next()
	await hand.wait(0.5)
	await snap("e_kapak")
	await hand.place_next()
	await hand.wait(0.7)
	await snap("f_fan")
	await hand.place_next(1)
	await hand.wait(1.0)
	builder.choose_color(1)
	await hand.paint_strokes(3)
	await snap("g_boya")
	builder.choose_color(0, true)
	builder.paint_done()
	await snap("h_isim")
	ui.close_sheet()
	builder.choose_name("Pamuk")
	builder.test_card()
	await hand.wait(0.6)
	await snap("i_bitti")
	main.give_order()
	await hand.wait(1.2)
	await snap("j_tesekkur")
	ui.close_sheet()
	main._back_to_bench()
	Game.coins = 9999
	for tab: String in ["decor", "room"]:
		ui.show_shop(main.buy, main.use_item, tab)
		await snap("k_dukkan_" + tab)
	ui.close_sheet()
	for i in Game.DECOR.size():
		Game.buy("decor", i)
	Game.robot_points = 6
	Game.robot_time -= 900.0
	main.go(5, 0.0)
	await hand.wait(0.3)
	await snap("l_robot")
	for i in Game.ROOMS.size():
		Game.room = i
		main.load_room()
		main.go(0, 0.0)
		await snap("m_oda_%d" % i)
	for item: Dictionary in Game.DECOR:
		Game.hidden[str(item["id"])] = true
	main._refresh_decor()
	ui.visible = false
	for i in Game.ROOMS.size():
		Game.room = i
		main.load_room()
		await snap("vitrin_%d" % i)
