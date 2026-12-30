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
	if "normal" in OS.get_cmdline_user_args():
		await normal(main, hand)
		return
	if "ai" in OS.get_cmdline_user_args():
		await ai(main, hand)
		return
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
	main.back_to_bench()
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


func normal(main: Node3D, hand: Play) -> void:
	var builder: Builder = main.get("builder")
	var ui: Ui = main.get("ui")
	var depot: Depot = main.get("depot")
	var flow: Normal = main.get("normal")
	await hand.wait(0.3)
	await snap("n_menu")
	Game.select("normal")
	seed(4)
	var sim := Game.sim
	sim.rng.seed = 11
	sim.points = 11
	sim.orders.clear()
	sim.fill_orders()
	Game.coins = 640
	main.go(0, 0.0)
	await snap("n_oda")
	ui.show_welcome()
	await snap("n_hosgeldin")
	ui.close_sheet()
	main.go(1, 0.0)
	flow.open_orders()
	await snap("n_siparis")
	ui.close_sheet()
	flow.open_market("cooler")
	await snap("n_toptanci")
	ui.close_sheet()
	flow.open_market("chip")
	await snap("n_toptanci_cip")
	ui.close_sheet()
	sim.layout.append({"id": "test", "cell": Vector2i(5, 3), "turn": 0})
	sim.add_part("chip", 2)
	sim.add_part("shell", 1)
	var order: Dictionary = sim.orders[0]
	flow.start(order)
	await hand.wait(1.2)
	await snap("n_cip")
	flow._pick(2, "chip")
	await hand.place_next()
	for i in 3:
		await hand.place_next()
	await hand.wait(0.4)
	await snap("n_sogutucu")
	await hand.place_next()
	await hand.wait(0.4)
	flow._pick(1, "shell")
	await hand.place_next()
	await hand.wait(0.4)
	await snap("n_fan")
	await hand.place_next()
	await hand.wait(0.8)
	builder.choose_color(int(order["shell"]))
	builder.paint_done()
	ui.close_sheet()
	builder.choose_name("Zeytin")
	await hand.wait(0.8)
	builder.test_card()
	await hand.wait(2.2)
	await snap("n_test")
	flow.choose_rework()
	await snap("n_degistir")
	ui.close_sheet()
	flow.deliver()
	await hand.wait(1.2)
	await snap("n_tesekkur")
	ui.close_sheet()
	main.back_to_bench()
	Game.coins = 700
	sim.layout.append({"id": "boya", "cell": Vector2i(6, 2), "turn": 0})
	sim.layout.append({"id": "paket", "cell": Vector2i(2, 4), "turn": 2})
	main.go(6, 0.0)
	await hand.wait(0.3)
	await snap("n_depo")
	hand.touch(depot.camera.unproject_position(depot._nodes[1].global_position + Vector3(0, 0.5, 0)), true)
	hand.move(depot.camera.unproject_position(depot.to_global(Vector3(3.2, 0.5, -2.0))))
	await hand.wait(0.1)
	await snap("n_depo_surukle")
	hand.touch(Vector2.ZERO, false)
	await hand.wait(0.3)
	flow.open_stations()
	await snap("n_esya")
	ui.close_sheet()
	main.go(0, 0.0)
	flow.end_day()
	await snap("n_gunsonu")


func ai(main: Node3D, hand: Play) -> void:
	var ui: Ui = main.get("ui")
	var room: LabRoom = main.get("lab_room")
	var flow: Ai = main.get("ai")
	await hand.wait(0.3)
	await snap("y_menu")
	Game.select("ai")
	seed(4)
	var lab := Game.lab
	lab.rng.seed = 2
	main.go(main.View.LAB, 0.0)
	await hand.wait(0.3)
	await snap("y_lab_bos")
	flow.greet()
	await snap("y_karsilama")
	ui.close_sheet()
	flow.device = 0
	main.go(main.View.RIG, 0.0)
	await hand.wait(0.4)
	await snap("y_kasa")
	for what in ["brain", "psu", "card"]:
		for item in room.loose:
			if item["what"] == what:
				if what == "card":
					hand.touch(_at(room, (item["node"] as Node3D).position), true)
					hand.move(_at(room, item["homes"][0]["at"]) + Vector2(-110, 150))
					await hand.wait(0.4)
					await snap("y_kart_surukle")
					hand.touch(Vector2.ZERO, false)
				room._apply(item, 0)
				break
	for item in room.loose:
		if item["what"] == "power":
			hand.touch(_at(room, (item["node"] as Node3D).position), true)
			hand.move(_at(room, item["homes"][0]["at"]) + Vector2(-90, 130))
			await hand.wait(0.6)
			await snap("y_kablo")
			hand.touch(Vector2.ZERO, false)
			room._apply(item, 0)
			break
	room._apply(room.loose[0], 0)
	await hand.wait(0.6)
	lab.start("Bıdık", "resim")
	lab.smarts = 38.0
	flow.say(LabTalk.line("resim", 38.0, lab.rng), 9.0)
	flow.refresh()
	await hand.wait(0.3)
	await snap("y_egitim")
	lab._new_question()
	main.go(main.View.LAB, 0.0)
	await hand.wait(0.3)
	await snap("y_soru")
	ui.show_topics(func(_id: String) -> void: pass)
	await snap("y_konu")
	lab.smarts = 82.0
	lab.wrong.append(3)
	ui.show_exam(lab, lab.exam(), func(_ok: bool) -> void: pass, func() -> void: pass, func() -> void: pass)
	await hand.wait(5.8)
	await snap("y_sinav")
	ui.close_sheet()
	lab.gen = 7
	Game.coins = 5200
	for tab: String in ["card", "gear"]:
		ui.show_lab_shop(lab, Game.coins, tab, flow)
		await snap("y_dukkan_" + tab)
	Game.coins = 90000
	flow.buy_gear("hall")
	for i in 4:
		flow.buy_gear("cap")
	for i in 7:
		flow.buy_gear("rack")
	flow.buy_gear("klima")
	ui.close_sheet()
	for i in [1, 2, 5, 6, 7]:
		var device := lab.devices[i]
		for k in 4 if i != 2 else 2:
			lab.spare.append(Lab.new_card([3, 2, 1, 0][(k + i) % 4], false, {"shell": (k * 3 + i) % 10, "fan_color": (k + i * 2) % 10}))
			lab.insert_card(device, lab.spare.size() - 1, k)
		if i != 2:
			for cable in lab.open_cables(device):
				lab.plug(device, cable)
			device["fans"] = i % 3
	lab.spare.append(Lab.new_card(3))
	lab.spare.append(Lab.new_card(2))
	flow.device = 2
	main.go(main.View.RIG, 0.0)
	await hand.wait(0.4)
	await snap("y_dolap")
	flow.device = 1
	main.go(main.View.RIG, 0.0)
	await hand.wait(0.4)
	await snap("y_dolap_tamam")
	main.go(main.View.LAB, 0.0)
	await hand.wait(0.4)
	await snap("y_lab")
	main.go(main.View.HALL, 0.0)
	await hand.wait(0.4)
	await snap("y_salon")


func _at(room: LabRoom, point: Vector3) -> Vector2:
	return room.camera.unproject_position(room.to_global(point))
