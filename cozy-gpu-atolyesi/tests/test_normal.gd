extends Node
## godot --headless --path . res://tests/test_normal.tscn : Normal mod kuralları ve dokunarak oynanışı.

var failed := 0
var main: Node3D
var flow: Normal
var builder: Builder
var hand: Play


func _ready() -> void:
	Engine.time_scale = 3.0
	Game.saving = false
	Game.mode = "normal"
	Game.reset()
	rules()
	Game.reset()
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	flow = main.get("normal")
	builder = main.get("builder")
	hand = Play.new(main)
	await play()
	await repair()
	await depot()
	await fit()
	saves()
	print("Results: %d failed" % failed)
	get_tree().quit(1 if failed > 0 else 0)


func check(ok: bool, label: String) -> void:
	print(("ok   " if ok else "FAIL ") + label)
	failed += 0 if ok else 1


func rules() -> void:
	var sim := Game.sim
	check(sim.missing().is_empty() and Game.coins > 0, "ilk kartın malzemesi hazır")
	check(sim.walk()["open"], "başlangıç deposunda yol açık")
	check(sim.tea_per_day() == Sim.BASE_TEA, "kötü düzen fazladan çay vermiyor (%d)" % sim.flow())
	var solved := true
	for level in Sim.STAR_STEPS:
		sim.points = level
		for i in 60:
			sim.orders.clear()
			if not _solvable(sim, sim.new_order()):
				solved = false
	check(solved, "her siparişi karşılayan bir kart var")
	sim.points = 0
	sim.orders.clear()
	sim.fill_orders()
	check(sim.orders.any(func(o: Dictionary) -> bool: return o["type"] == "repair"), "hep bir tamir işi var")
	var hot := {"chip": 3, "memory": 2, "cooler": 0, "shell": 2, "fan": 1}
	check("hot" in Sim.problems(hot, {}, "") and Sim.stats(hot)["speed"] < 82, "zayıf soğutucuda kart yavaşlıyor")
	check(Sim.problems({"chip": 0}, {}, "chip") == ["broken"], "bozuk parça yakalanıyor")
	sim.orders.clear()
	var order := {"type": "build", "name": "Selin", "speed": 80, "days": 3, "pay": 100, "shell": 1, "fan_color": 2}
	var weak := {"chip": 0, "memory": 0, "cooler": 0, "shell": 0, "fan": 0}
	check(sim.settle(order, weak, {"shell": 1, "fan_color": 2})["pay"] == 50, "isteğe uymayan kart yarı para")
	order["speed"] = 10
	check(sim.settle(order, weak, {"shell": 1, "fan_color": 2})["tip"] == 16, "iki doğru renk iki bahşiş")
	sim.fill_orders()
	var due := sim.rent() + sim.power_bill()
	var report := sim.end_day(5)
	check(report["paid"] == 5 and sim.debt == due - 5 and sim.day == 2, "para yetmeyince borç yazılıyor, oyun bitmiyor")
	sim.end_day(1000)
	check(sim.debt == 0, "borç sonra ödeniyor")
	var faulty := 0
	sim.stock.clear()
	sim.shaky.clear()
	for i in 400:
		sim.add_part("fan", 0, true)
	for i in 400:
		faulty += 1 if sim.take_part("fan", 0) else 0
	check(faulty > 60 and faulty < 140, "ikinci elin dörtte biri bozuk (%d/400)" % faulty)
	check(sim.count("fan", 0) == 0 and not sim.take_part("fan", 0), "stok eksiye düşmüyor")
	# Bütün eşyalar alınınca da güzel bir düzen kurulabilmeli.
	var best := 0
	for i in 2500:
		sim.layout.clear()
		for id in Sim.ROUTE:
			var size: Vector2i = Sim.GRID
			for attempt in 12:
				var item := {"id": id, "cell": Vector2i(sim.rng.randi() % size.x, sim.rng.randi() % size.y), "turn": sim.rng.randi() % 2}
				if sim.fits(item):
					sim.layout.append(item)
					break
		if sim.layout.size() == 5:
			best = maxi(best, sim.flow())
	check(best >= 60, "beş eşyayla da iyi düzen var (en iyi %d)" % best)
	sim.reset()
	var bench := sim.layout[1]
	bench["cell"] = Vector2i(0, 3)
	check(not sim.fits(bench), "kapının önü kapanmıyor")
	bench["cell"] = Vector2i(6, 0)
	check(not sim.fits(bench), "eşya odadan taşmıyor")


func _solvable(sim: Sim, order: Dictionary) -> bool:
	for c in 4:
		for m in 3:
			for k in 3:
				for s in 3:
					for f in 3:
						var build := {"chip": c, "memory": m, "cooler": k, "shell": s, "fan": f}
						if Sim.KINDS.all(func(kind: String) -> bool: return sim.unlocked(kind, build[kind])) and Sim.problems(build, order, "").is_empty():
							return true
	return false


func _ui() -> Ui:
	return main.get("ui")


func play() -> void:
	main.go(1, 0.0)
	var sim := Game.sim
	sim.stock.clear()
	sim.shaky.clear()
	for kind in Sim.KINDS:
		sim.stock[Sim.key(kind, 0)] = 1
	sim.stock["cooler:1"] = 1
	var order := {"type": "build", "name": "Selin", "reason": "Deneme", "speed": 20, "temp": 40, "days": 3, "pay": 100, "shell": 0, "fan_color": -1, "fan": -1}
	sim.orders[0] = order
	var tea := sim.tea
	flow.start(order)
	await hand.wait(1.0)
	check(sim.tea == tea - 1 and builder.step == Builder.Step.CHIP and builder.loose.size() == 1, "çay düştü, çip tepside")
	await hand.place_next()
	check(sim.count("chip", 0) == 0 and flow.build["chip"] == 0, "takılan çip raftan düştü")
	var data := sim.to_data()
	check(data["stock"]["chip:0"] == 1 and data["tea"] == tea, "yarım kalan kart kayıtta kaybolmuyor")
	main.cancel_build()
	check(sim.count("chip", 0) == 1 and sim.tea == tea and not flow.active, "vazgeçince parça ve çay geri geldi")
	await hand.wait(0.8)
	flow.start(order)
	await hand.wait(1.0)
	for i in 4:
		await hand.place_next()
	check(builder.step == Builder.Step.COOLER, "sıra soğutucuda")
	await hand.place_next()
	await hand.place_next()
	await hand.place_next()
	await hand.wait(0.5)
	check(builder.step == Builder.Step.PAINT, "boyaya gelindi")
	builder.paint_done()
	builder.choose_name("Pamuk")
	_ui().close_sheet()
	await hand.wait(0.6)
	builder.test_card()
	await hand.wait(2.4)
	var now := Sim.stats(flow.build)
	check(Sim.problems(flow.build, order, "") == ["temp"], "ince soğutucu isteğe yetmiyor (%d°)" % now["temp"])
	flow.replace_part("cooler")
	await hand.wait(1.0)
	check(builder.step == Builder.Step.COOLER and sim.count("cooler", 0) == 1 and flow.kept.size() == 2, "soğutucuya kadar söküldü")
	flow._pick(1, "cooler")
	await hand.place_next()
	check(builder.step == Builder.Step.SHROUD and builder.loose.size() == 1, "kapak geri takılmayı bekliyor")
	await hand.place_next()
	await hand.place_next()
	await hand.wait(0.8)
	check(builder.step == Builder.Step.TEST, "boya ve isim ikinci kez sorulmuyor")
	check(sim.count("shell", 0) == 0 and sim.count("fan", 0) == 0, "geri takılan parça stoktan ikinci kez düşmüyor")
	builder.test_card()
	await hand.wait(2.4)
	check(Sim.problems(flow.build, order, "").is_empty(), "bakır soğutucuyla istek tuttu")
	var coins := Game.coins
	flow.deliver()
	await hand.wait(1.5)
	check(Game.coins == coins + 100 + 8 and sim.points == 2, "para, renk bahşişi ve yıldız puanı geldi")
	check(not order in sim.orders and sim.orders.size() == 3, "yerine yeni sipariş geldi")
	_ui().close_sheet()
	main.back_to_bench()
	await hand.wait(0.8)
	flow.start(sim.orders[0] if sim.orders[0]["type"] == "build" else sim.orders[1])
	check(not flow.active and _ui().sheet_open(), "malzeme yoksa toptancı açılıyor")
	_ui().close_sheet()
	coins = Game.coins
	flow.buy_part("chip", 0, false)
	check(sim.count("chip", 0) == 1 and Game.coins == coins - sim.price("chip", 0), "toptancıdan çip alındı")
	Game.coins = 0
	flow.buy_part("chip", 0, false)
	check(sim.count("chip", 0) == 1, "parasız parça yok")
	_ui().close_sheet()


func repair() -> void:
	var sim := Game.sim
	sim.tea = 3
	for bad: String in ["chip", "fan"]:
		main.go(1, 0.0)
		var order: Dictionary = sim._repair_order()
		order["bad"] = bad
		sim.orders[0] = order
		var stock := sim.stock_total()
		flow.start(order)
		await hand.wait(1.0)
		check(builder.step == Builder.Step.TEST, "tamir teste hazır: " + bad)
		builder.test_card()
		await hand.wait(2.4)
		flow.replace_part(bad)
		await hand.wait(1.0)
		var guard := 0
		while builder.step != Builder.Step.TEST and guard < 9:
			await hand.place_next()
			guard += 1
		await hand.wait(0.8)
		check(flow.broken.is_empty() and flow.build == order["build"] and sim.stock_total() == stock, "yedek takıldı, stoğa dokunulmadı")
		builder.test_card()
		await hand.wait(2.4)
		var coins := Game.coins
		flow.deliver()
		await hand.wait(1.5)
		check(Game.coins == coins + int(order["pay"]), "tamir parası alındı")
		_ui().close_sheet()
		main.back_to_bench()
		await hand.wait(0.8)


func depot() -> void:
	var sim := Game.sim
	var room: Depot = main.get("depot")
	main.go(6, 0.0)
	await hand.wait(0.2)
	Game.coins = 1000
	flow.buy_station("test")
	flow.buy_station("test")
	check(sim.station_count("test") == 1 and Game.coins == 880, "test masası bir kez alınıyor")
	await get_tree().process_frame
	# Tezgâhı gerçek parmakla taşı.
	var node := room._nodes[1]
	var from := room.camera.unproject_position(node.global_position + Vector3(0, 0.84, 0))
	var step := room.camera.unproject_position(node.global_position + Vector3(0.8, 0.0, 0.8)) - room.camera.unproject_position(node.global_position)
	hand.touch(from, true)
	check(room.selected.get("id", "") == "tezgah", "dokununca tezgâh seçildi")
	for i in 6:
		hand.move(from + step * (i + 1) / 6.0)
	hand.touch(from + step, false)
	check(sim.layout[1]["cell"] == Vector2i(1, 1), "tezgâh bir kare taşındı %s" % sim.layout[1]["cell"])
	var before: Vector2i = sim.layout[1]["cell"]
	from = room.camera.unproject_position(node.global_position + Vector3(0, 0.84, 0))
	await hand.wait(0.4)
	hand.touch(from, true)
	hand.move(room.camera.unproject_position(room.to_global(Vector3(3.0, 0.84, -2.0))))
	hand.touch(from, false)
	check(sim.layout[1]["cell"] == before or sim.fits(sim.layout[1]), "varilin üstüne konmuyor")
	room.turn()
	check(sim.fits(sim.layout[1]), "döndürme odadan taşırmıyor")
	sim.layout[0]["cell"] = Vector2i(0, 2)
	sim.layout[1]["cell"] = Vector2i(1, 4)
	sim.layout[1]["turn"] = 0
	room.rebuild()
	check(sim.flow() >= 60 and sim.tea_per_day() > Sim.BASE_TEA, "iyi düzen fazladan çay veriyor (%d)" % sim.flow())
	var tea := sim.tea
	main.go(0, 0.0)
	flow.leave_depot()
	check(sim.tea >= tea, "düzelen depo çayı aynı gün getiriyor")
	var day := sim.day
	flow.end_day()
	check(_ui().sheet_open(), "gün sonu hesabı açıldı")
	_ui().close_sheet()
	sim.end_day(Game.coins)
	check(sim.day == day + 1 and sim.tea == sim.tea_per_day(), "yeni gün, taze çay")


func fit() -> void:
	var ui := _ui()
	var sim := Game.sim
	sim.points = 60
	sim.orders.clear()
	for i in 3:
		sim.orders.append(sim.new_order())
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1280, 800), Vector2i(1024, 768)]:
		get_window().size = size
		get_window().content_scale_size = Vector2i(1280, 720)
		await get_tree().process_frame
		await get_tree().process_frame
		for id: String in ["siparis", "toptanci", "esya", "gun", "degistir", "hosgeldin"]:
			match id:
				"siparis": flow.open_orders()
				"toptanci": flow.open_market("chip")
				"esya": flow.open_stations()
				"gun": flow.end_day()
				"degistir": ui.show_rework({"chip": 3, "memory": 2, "cooler": 2, "shell": 1, "fan": 2}, func(_k: String) -> void: pass)
				"hosgeldin": ui.show_welcome()
			await get_tree().process_frame
			await get_tree().process_frame
			await hand.wait(0.5)
			var sheet: Control = ui.get("_sheet")
			check(ui.get_rect().grow(1.0).encloses(sheet.get_rect()), "%s ekrana sığıyor %s" % [id, size])
			ui.close_sheet()
		ui.show_menu(func(_m: String) -> void: pass)
		await get_tree().process_frame
		await get_tree().process_frame
		var menu: Control = ui.get("_menu")
		check(menu.get_children().all(func(c: Control) -> bool: return ui.get_rect().grow(1.0).encloses(c.get_rect())), "mod ekranı sığıyor %s" % size)
		ui.hide_menu()


func saves() -> void:
	# Oyuncunun gerçek kaydına dokunma.
	var kept := {}
	for mode: String in Game.SAVES:
		kept[mode] = FileAccess.get_file_as_string(Game.SAVES[mode]) if FileAccess.file_exists(Game.SAVES[mode]) else ""
	Game.saving = true
	Game.mode = "rahat"
	Game.reset()
	Game.coins = 777
	Game.save_game()
	Game.select("normal")
	Game.reset()
	Game.coins = 55
	Game.sim.day = 9
	Game.sim.points = 31
	Game.sim.add_part("chip", 2)
	Game.sim.layout[1]["cell"] = Vector2i(4, 4)
	Game.save_game()
	Game.select("rahat")
	check(Game.coins == 777 and Game.sim == null, "rahat kaydı ayrı")
	Game.select("normal")
	var sim := Game.sim
	check(Game.coins == 55 and sim.day == 9 and sim.stars() == 3 and sim.count("chip", 2) == 1, "normal kaydı geri geldi")
	check(sim.layout[1]["cell"] == Vector2i(4, 4) and sim.orders.size() == 3, "depo ve siparişler geri geldi")
	for text: String in ["{", "[]", '{"coins":5,"sim":3}', '{"sim":{"layout":[["raf",99,99,0],["x"],5],"orders":[{"type":"repair"},7,{}],"stock":{"chip:0":"a"},"day":"x"}}']:
		var file := FileAccess.open(Game.SAVES["normal"], FileAccess.WRITE)
		file.store_string(text)
		file.close()
		Game.load_game()
		check(Game.sim.orders.size() == 3 and Game.sim.has_station("raf") and Game.sim.has_station("tezgah"), "bozuk kayıt oyunu durdurmuyor: " + text.left(24))
	Game.saving = false
	for mode: String in kept:
		if kept[mode] == "":
			DirAccess.remove_absolute(Game.SAVES[mode])
		else:
			FileAccess.open(Game.SAVES[mode], FileAccess.WRITE).store_string(kept[mode])
