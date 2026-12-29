extends Node
## godot --headless --path . res://tests/test_main.tscn

var failed := 0


func _ready() -> void:
	Engine.time_scale = 3.0
	await run()
	print("Results: %d failed" % failed)
	get_tree().quit(1 if failed > 0 else 0)


func check(ok: bool, label: String) -> void:
	print(("ok   " if ok else "FAIL ") + label)
	if not ok:
		failed += 1


func run() -> void:
	await get_tree().process_frame
	var game: Node = get_node("/root/Game")
	game.saving = false
	game.reset()
	economy(game)
	game.reset()
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	await play(main, game)
	await screens(main, game)
	save_file(game)
	main.queue_free()
	await get_tree().process_frame


func economy(game: Node) -> void:
	check(game.orders.size() == 3, "üç sipariş bekliyor")
	check(not game.buy("room", 1), "parasız mekân alınmıyor")
	game.coins = 100000
	var spent := 0
	for kind: String in game.CATALOG:
		for i in (game.CATALOG[kind] as Array).size():
			if not game.has(kind, i):
				check(game.buy(kind, i), "alındı: %s %d" % [kind, i])
				spent += int(game.CATALOG[kind][i]["price"])
	check(game.coins == 100000 - spent, "para doğru düştü (%d)" % spent)
	check(not game.buy("chip", 1), "aynı şey iki kez alınmıyor")
	game.served = 20
	for i in 300:
		var order: Dictionary = game._new_order()
		if not game.has("color", order["shell"]) or game.order_reward(order) <= 0:
			check(false, "sipariş yapılabilir olmalı")
	var order := {"shell": 1, "fan": 2, "fan_color": 3}
	check(game.judge(order, {"shell": 0, "fan": 0, "fan_color": 0})["tip"] == 0, "yanlış kart cezasız, bahşişsiz")
	check(game.judge(order, order)["met"] == 3, "üç istek de tuttu")
	check(game.robot_level() == 0 and game.robot_savings() == 0, "robot uyuyor")
	game.feed_robot()
	check(game.robot_level() >= 1, "robot uyandı")
	game.robot_time -= 1000000.0
	check(game.robot_savings() == game.robot_level() * 60, "kumbara sınırlı")
	game.robot_time = Time.get_unix_time_from_system() + 5000.0
	check(game.robot_savings() == 0, "saat geri alınırsa eksiye düşmüyor")


func play(main: Node3D, game: Node) -> void:
	var hand := Play.new(main)
	var builder: Builder = main.get("builder")
	var card: Card = main.get("card")
	main.go(1, 0.0)
	var order: Dictionary = {"name": "Selin", "reason": "Deneme", "shell": 2, "fan": 0, "fan_color": -1}
	game.orders[0] = order
	main.start_build(order)
	await hand.wait(1.0)
	check(builder.step == Builder.Step.CHIP, "çiple başlıyor")
	# Yanlış yere bırakılan parça tepsiye döner.
	var item := builder.loose[0]
	await hand.carry(item, Vector3(0.9, 0.0, -0.5))
	await hand.wait(0.6)
	check((item["node"] as Node3D).position.distance_to(item["rest"]) < 0.01 and builder.step == Builder.Step.CHIP, "ıskalayınca tepsiye döndü")
	await hand.place_next()
	check(builder.step == Builder.Step.MEMORY, "çip takıldı")
	check(card.parts["chip"].position.is_equal_approx(card.homes["chip"]), "çip tam yerinde")
	for i in 3:
		await hand.place_next()
	check(builder.step == Builder.Step.COOLER, "bellekler dizildi")
	await hand.place_next()
	check(builder.step == Builder.Step.SHROUD, "soğutucu oturdu")
	await hand.place_next()
	check(builder.step == Builder.Step.FAN, "kapak kapandı")
	await hand.place_next()
	check(builder.step == Builder.Step.PAINT and card.fans.size() == 2, "fanlar takıldı")
	var exact := true
	for id in card.part_ids():
		exact = exact and card.parts[id].position.is_equal_approx(card.homes[id]) and card.parts[id].visible
	check(exact, "her parça tam yerinde")
	await hand.wait(1.0)
	builder.choose_color(2)
	await hand.paint_strokes()
	check(card.coverage() > 0.8, "parmakla boyandı (%.2f)" % card.coverage())
	builder.paint_done()
	check(builder.step == Builder.Step.NAME, "isim soruluyor")
	main.get("ui").close_sheet()
	builder.choose_name("Çılgınşeker")
	builder.test_card()
	await hand.wait(0.6)
	var before: int = game.coins
	var due: int = game.order_reward(order)
	main.give_order()
	await hand.wait(1.0)
	check(game.coins == before + due, "müşteri tam ödedi (%d)" % due)
	check(game.served == 1 and game.orders.size() == 3, "yeni müşteri sırada")
	main.back_to_bench()
	check(card.card_name == "Fıstık" and card.visible, "kendi kartın masaya döndü")
	# Yarıda bırakma.
	main.start_build({})
	await hand.wait(0.9)
	main.cancel_build()
	await hand.wait(0.1)
	check(builder.step == Builder.Step.NONE and card.fans.size() == 2, "vazgeçince eski kart duruyor")
	exact = true
	for id in card.part_ids():
		exact = exact and card.parts[id].position.is_equal_approx(card.homes[id])
	check(exact, "vazgeçince parçalar yerinde")
	main.go(2, 0.0)
	card.finish_motion()
	check(card.parts["shroud"].position.y > card.homes["shroud"].y + 0.5, "parçalarına ayrıldı")
	main.go(1, 0.0)
	card.finish_motion()
	check(card.parts["shroud"].position.is_equal_approx(card.homes["shroud"]), "geri takıldı")


func screens(main: Node3D, game: Node) -> void:
	game.coins = 100000
	for i in game.DECOR.size():
		game.buy("decor", i)
	for i in range(1, game.ROOMS.size()):
		game.buy("room", i)
		main.load_room()
		await get_tree().process_frame
	check((main.get("_items") as Dictionary).size() == 11, "bütün eşyalar modelde var")
	var camera: Camera3D = main.get("camera")
	var ui: Control = main.get("ui")
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1280, 800), Vector2i(1024, 768)]:
		get_tree().root.size = size
		await get_tree().process_frame
		var area := get_viewport().get_visible_rect()
		main.go(3, 0.0)
		for point: Vector3 in [Vector3(0.12, 1.1, -0.56), Vector3(-0.6, 0.97, 0.45), Vector3(0.84, 0.97, 0.45)]:
			check(area.grow(-10).has_point(camera.unproject_position(point)), "yapım ekranda %s %s" % [size, point])
		main.go(5, 0.0)
		check(area.grow(-40).has_point(camera.unproject_position(main.get("robot").mouth_point())), "robot ekranda %s" % size)
		main.go(0, 0.0)
		for tab: String in ["color", "fan", "chip", "decor", "room"]:
			ui.show_shop(main.buy, main.use_item, tab)
			await get_tree().process_frame
			await get_tree().process_frame
			var sheet: Control = ui.get("_sheet")
			check(area.encloses(sheet.get_global_rect()), "dükkân sığıyor %s %s %s" % [size, tab, sheet.size])
		ui.close_sheet()
		ui.show_orders(Callable(), Callable())
		await get_tree().process_frame
		await get_tree().process_frame
		check(area.encloses((ui.get("_sheet") as Control).get_global_rect()), "siparişler sığıyor %s" % size)
		ui.close_sheet()


func save_file(game: Node) -> void:
	# Gerçek kaydı ezmemek için eskisi kenara alınır, sonra geri konur.
	var path: String = game.SAVES["rahat"]
	var old := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	game.saving = true
	game.coins = 321
	game.design["name"] = "Ğüşçöı"
	game.save_game()
	game.reset()
	game.load_game()
	check(game.coins == 321 and game.has_decor("kitten") and game.design["name"] == "Ğüşçöı", "kayıt geri geldi")
	for broken: String in ["", "{", "[]", "{\"owned\": 5, \"orders\": [1, {}], \"design\": 3, \"room\": 99}"]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(broken)
		file.close()
		game.load_game()
		check(game.orders.size() == 3 and game.room < 4, "bozuk kayıtla açıldı: " + broken.left(12))
	if old == "":
		DirAccess.remove_absolute(path)
	else:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(old)
	game.saving = false
