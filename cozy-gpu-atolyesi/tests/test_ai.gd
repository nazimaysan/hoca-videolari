extends Node
## godot --headless --path . res://tests/test_ai.tscn : AI modunun kuralları ve parmakla oynanışı.

var failed := 0
var main: Node3D
var room: LabRoom
var flow: Ai
var ui: Ui
var hand: Play


func _ready() -> void:
	Engine.time_scale = 3.0
	Game.saving = false
	Game.mode = "ai"
	Game.reset()
	rules()
	saves()
	Game.reset()
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	room = main.get("lab_room")
	flow = main.get("ai")
	ui = main.get("ui")
	hand = Play.new(main)
	await first_model()
	await rack()
	await own_card()
	await fit()
	modes()
	print("Results: %d failed" % failed)
	get_tree().quit(1 if failed > 0 else 0)


func check(ok: bool, label: String) -> void:
	print(("ok   " if ok else "FAIL ") + label)
	failed += 0 if ok else 1


func rules() -> void:
	var lab := Game.lab
	check(lab.task(0)["text"] == "Beyni kasaya tak" and Game.coins == 0, "ilk görev beyin, para gerekmiyor")
	var pc := lab.devices[0]
	pc["brain"] = true
	pc["psu"] = true
	check(lab.insert_card(pc, 0, 0) and lab.spare.is_empty(), "ilk kart kasaya giriyor")
	check(lab.power() == 0.0, "kablosuz güç yok")
	lab.plug(pc, "power")
	lab.plug(pc, "net")
	check(lab.power() == 1.0 and lab.used_lights() == 1, "iki kabloyla çalışıyor")
	lab.start("Bıdık", "resim")
	lab.tick(10.0, false)
	check(lab.smarts > 10.0 and lab.smarts < 30.0, "eğitim ilerliyor")
	lab._new_question()
	var right: bool = lab.question["right"]
	check(lab.answer(right) and lab.wrong.is_empty(), "iyi cevap işe yarıyor")
	lab._new_question()
	lab.answer(not lab.question["right"])
	check(lab.wrong.size() == 1, "yanlış öğretince aklında kalıyor")
	lab.smarts = 100.0
	var result := lab.exam()
	check(result["score"] == 4 and result["grade"] == "A", "yanlış öğretilen sınavda çıkıyor")
	lab.wrong.clear()
	check(lab.exam()["grade"] == "S", "tam eğitim S alıyor")
	lab.smarts = 61.0
	check(lab.exam()["score"] == 3 and lab.exam()["prize"] > 0, "az eğitim de para veriyor")
	lab.publish(result)
	check(lab.gen == 2 and lab.income() > 0.0, "yayınlanan model kazandırıyor")
	var box := Lab.new_device("rack")
	lab.devices.append(box)
	for i in 4:
		lab.spare.append(Lab.new_card(3))
		lab.insert_card(box, lab.spare.size() - 1, i)
	check(not lab.plug(box, "power") and lab.task(0)["text"].begins_with("Işık yetmiyor"), "ışık bitince fiş girmiyor")
	lab.cap = 1
	check(lab.plug(box, "power") and lab.plug(box, "net"), "yeni hatla giriyor")
	var one := lab.device_power(box)
	for i in 3:
		lab.plug(box, "link%d" % i)
	check(lab.device_power(box) == one * 4.0 and lab.heat(box) == 2, "sarı kablolar bütün kartları katıyor, dolap kızarıyor")
	box["fans"] = 2
	lab.klima = true
	check(lab.heat(box) == 1 and lab.device_power(box) > one * 4.0, "fan ve klima serinletiyor")
	for topic: String in LabTalk.BANK:
		var asked := {}
		for item: Array in LabTalk.BANK[topic]:
			asked[item[0]] = true
			if item.size() != 3 or item[1] == item[2]:
				check(false, "soru bozuk: %s" % item[0])
		check(asked.size() == 16, "%s soruları tek tek farklı" % topic)


func saves() -> void:
	var lab := Game.lab
	lab.start("Nokta", "sohbet")
	lab.smarts = 40.0
	var copy := Lab.new()
	copy.from_data(JSON.parse_string(JSON.stringify(lab.to_data())))
	check(copy.power() == lab.power() and copy.gen == lab.gen and copy.ai_name == "Nokta" and copy.training, "kayıt aynen dönüyor")
	var data: Dictionary = JSON.parse_string(JSON.stringify(lab.to_data()))
	data["time"] = Time.get_unix_time_from_system() - 3600.0
	var gone := copy.from_data(data)
	check(int(gone["smarts"]) > 0 and int(gone["coins"]) > 0, "yokken yavaşça öğreniyor (%s)" % gone)
	for bad: Variant in [{}, {"devices": 5, "spare": "x", "models": [3], "wrong": ["a"]}, {"devices": [{"cards": [{"tier": 99}, 4], "links": 3, "power": 7}, 6], "gen": "z", "topic": "yok", "smarts": 900, "training": true}, {"topic": [], "name": {}, "time": "dün"}]:
		copy.from_data(bad)
		copy.tick(1.0)
		copy.task(0)
	check(copy.devices.size() >= 1, "bozuk kayıtta oyun açılıyor")


func at(point: Vector3) -> Vector2:
	return room.camera.unproject_position(room.to_global(point))


## Parçayı parmakla yerine sürükler.
func carry(what: String, home := 0) -> bool:
	await hand.wait(0.4)
	var item := {}
	for part in room.loose:
		if part["what"] == what:
			item = part
	if item.is_empty():
		return false
	var from := at((item["node"] as Node3D).position)
	var goal := at(item["homes"][home]["at"]) + Vector2(0, 46)
	var screen := get_viewport().get_visible_rect().size
	if not Rect2(Vector2.ZERO, screen - Vector2(0, 92)).has_point(from):
		check(false, "%s ekranda tutulabiliyor (%s)" % [what, from])
	hand.touch(from, true)
	for i in 8:
		hand.move(from.lerp(goal, (i + 1) / 8.0))
		await get_tree().process_frame
	hand.touch(goal, false)
	await hand.wait(0.3)
	for part in room.loose:
		if part["what"] == what and part["node"] == item["node"]:
			return false
	return true


func press_button(text: String) -> bool:
	for node: Node in ui.find_children("*", "Button", true, false):
		var button := node as Button
		if button.text.begins_with(text) and button.is_visible_in_tree() and not button.disabled:
			var spot := button.get_global_rect().get_center()
			if not get_viewport().get_visible_rect().has_point(spot):
				return false
			hand.touch(spot, true)
			await get_tree().process_frame
			hand.touch(spot, false)
			await get_tree().process_frame
			await get_tree().process_frame
			return true
	return false


func first_model() -> void:
	main.choose_mode("ai")
	Game.lab.rng.seed = 3
	await hand.wait(1.2)
	check(main.view == main.View.LAB and ui.sheet_open(), "laboratuvar açılıyor, karşılama var")
	check(await press_button("Başlayalım"), "Başlayalım'a basılıyor")
	await hand.wait(1.6)
	check(main.view == main.View.RIG, "kasanın başına geçiyor")
	var from := at((room.loose[0]["node"] as Node3D).position)
	hand.touch(from, true)
	hand.move(from + Vector2(-60, 40))
	hand.touch(from + Vector2(-60, 40), false)
	check(not Game.lab.devices[0]["brain"] and room.held.is_empty(), "yanlış yere bırakınca geri dönüyor")
	for what: String in ["brain", "psu", "card", "power", "net"]:
		check(await carry(what), "%s sürüklenip takılıyor" % what)
	check(Game.lab.complete(Game.lab.devices[0]) and room.loose.is_empty(), "bilgisayar tamam")
	check(await press_button("Eğit"), "Eğit'e basılıyor")
	check(await press_button("Bunu öğret"), "konu seçiliyor")
	check(await press_button(_first_name()), "isim seçiliyor")
	check(Game.lab.training, "eğitim başlıyor")
	var asked := 0
	for i in 400:
		await hand.wait(0.4)
		if not Game.lab.question.is_empty() and ui._ask.visible:
			asked += 1
			if not await press_button("Doğru" if Game.lab.question["right"] else "Yanlış"):
				check(false, "cevap düğmesi basılıyor")
		if not Game.lab.training:
			break
	check(asked >= 2 and Game.lab.smarts >= 100.0, "soru sora sora öğreniyor (%d soru)" % asked)
	await hand.wait(1.0)
	check(await press_button("Sınava sok"), "sınava giriyor")
	await hand.wait(5.5)
	check(await press_button("Yayınla"), "yayınlanıyor")
	check(Game.lab.gen == 2 and Game.coins >= 150, "ödül geldi (%d para)" % Game.coins)


func _first_name() -> String:
	for node: Node in ui._sheet.find_children("*", "Button", true, false):
		if (node as Button).text in LabTalk.NAMES:
			return (node as Button).text
	return "?"


func rack() -> void:
	Game.lab.gen = 7
	Game.coins = 90000
	flow.buy_gear("hall")
	ui.close_sheet()
	for i in 3:
		flow.buy_gear("cap")
	for i in 5:
		flow.buy_gear("rack")
	ui.close_sheet()
	check(Game.lab.racks() == 5 and Game.lab.hall, "beş dolap ve salon alındı")
	for index: int in [1, 5]:
		for tier in 4:
			flow.buy_card(3 if index == 1 else tier)
			ui.close_sheet()
		flow.open_device(index)
		await hand.wait(1.8)
		for i in 4:
			check(await carry("card"), "dolap %d: kart %d takılıyor" % [index, i + 1])
		for what: String in ["power", "net", "link0", "link1", "link2"]:
			check(await carry(what), "dolap %d: %s kablosu takılıyor" % [index, what])
		check(Game.lab.device_power(Game.lab.devices[index]) > 0.0, "dolap %d çalışıyor" % index)
		check(Game.lab.heat(Game.lab.devices[index]) == 2 and await press_button("Fan koy"), "dolap %d ısındı, fan kondu" % index)
	main.go_back()
	await hand.wait(1.5)
	check(main.view == main.View.HALL, "geri tuşu salona dönüyor")
	main.go_back()
	await hand.wait(1.5)
	check(main.view == main.View.LAB, "salondan laboratuvara dönüyor")
	hand.touch(at(LabRoom.device_at(2) + Vector3(0, 1.0, 0.3)), true)
	hand.touch(Vector2.ZERO, false)
	await hand.wait(1.5)
	check(main.view == main.View.RIG and flow.device == 2, "dolaba dokununca açılıyor")
	flow.back()
	await hand.wait(1.5)
	for index in [3, 4]:
		var device := Game.lab.devices[index]
		check(not Lab.live(device), "boş dolap %d çalışmıyor" % index)
	var spare := Game.lab.spare.size()
	flow.buy_card(0)
	flow.sell_card(Game.lab.spare.size() - 1)
	check(Game.lab.spare.size() == spare, "kart satılıyor")
	ui.close_sheet()


func own_card() -> void:
	var before := Game.coins
	flow.make_own(1)
	await hand.wait(1.6)
	var builder: Builder = main.get("builder")
	check(main.view == main.View.BUILD, "kart yapma tezgâhı açılıyor")
	main.cancel_build()
	await hand.wait(1.6)
	check(main.view == main.View.LAB and Game.coins >= before, "vazgeçince para geri geliyor")
	flow.make_own(1)
	await hand.wait(1.6)
	for i in 7:
		if builder.step in [Builder.Step.CHIP, Builder.Step.MEMORY, Builder.Step.COOLER, Builder.Step.SHROUD, Builder.Step.FAN]:
			await hand.place_next()
	check(builder.step == Builder.Step.PAINT, "kart takılıyor")
	builder.paint_done()
	await hand.wait(0.3)
	ui.close_sheet()
	builder.choose_name("Pamuk")
	await hand.wait(0.4)
	builder.test_card()
	await hand.wait(3.0)
	check(await press_button("Kartlarıma ekle"), "Kartlarıma ekle'a basılıyor")
	await hand.wait(3.0)
	var last: Dictionary = Game.lab.spare[-1]
	check(main.view == main.View.LAB and last["own"] and last["name"] == "Pamuk" and Lab.card_power(last) > 3.0, "kendi kartım dolapta, daha güçlü")


func fit() -> void:
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1280, 800), Vector2i(1024, 768)]:
		get_window().content_scale_size = size
		await get_tree().process_frame
		await get_tree().process_frame
		var area := get_viewport().get_visible_rect()
		var bad: Array[String] = []
		for tab: String in ["card", "gear", "mine"]:
			ui.show_lab_shop(Game.lab, 0, tab, flow)
			await get_tree().process_frame
			await get_tree().process_frame
			if not area.encloses(ui._sheet.get_global_rect()):
				bad.append(tab)
		ui.show_topics(func(_id: String) -> void: pass)
		await get_tree().process_frame
		if not area.encloses(ui._sheet.get_global_rect()):
			bad.append("konu")
		Game.lab.start("Mercimekler", "oyun")
		ui.show_exam(Game.lab, Game.lab.exam(), func(_ok: bool) -> void: pass, func() -> void: pass, func() -> void: pass)
		await get_tree().process_frame
		if not area.encloses(ui._sheet.get_global_rect()):
			bad.append("sınav")
		ui.close_sheet()
		check(bad.is_empty(), "pencereler sığıyor %s %s" % [size, bad])
		for index: int in [0, 1, 4]:
			flow.device = index
			main.go(main.View.RIG, 0.0)
			main._fit_camera()
			var rest := Rect2(Vector2(20, 150), area.size - Vector2(40, 250))
			for cable: String in ["power", "net"]:
				if not rest.has_point(at(LabRoom._rest_of(index, cable))) or not rest.has_point(at(LabRoom.socket_at(index, cable))):
					check(false, "cihaz %d %s kablosu ekranda %s" % [index, cable, size])
		main.go(main.View.LAB, 0.0)
		for index in 5:
			if room.device_under(at(LabRoom.device_at(index) + Vector3(0, 0.5, 0.3))) != index:
				check(false, "laboratuvarda cihaz %d dokunulabiliyor %s" % [index, size])


func modes() -> void:
	Game.select("rahat")
	check(Game.lab == null and not Game.ai(), "başka modda laboratuvar yok")
	main.go(main.View.ROOM, 0.0)
	check(main.view == main.View.ROOM and not room.visible and not ui._task.visible, "rahat modda eski oda geliyor")
