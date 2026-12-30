extends Node
## godot --headless --path . res://tests/bot_ai.tscn : AI modunu kendi kendine oynar, ne kadar sürdüğünü yazar.

func _ready() -> void:
	Game.saving = false
	for style: String in ["iyi", "savruk"]:
		play(style)
	get_tree().quit()


func play(style: String) -> void:
	var lab := Lab.new()
	lab.rng.seed = 5
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var coins := 0
	var time := 0.0
	print("== ", style)
	while time < 3.0 * 3600.0 and lab.gen <= 12:
		coins = shop(lab, coins)
		time += 25.0
		lab.start("Bot", ["sohbet", "resim", "muzik", "oyun"][lab.gen % 4])
		var from := time
		while lab.training:
			coins += lab.tick(0.5)
			time += 0.5
			if not lab.question.is_empty() and rng.randf() < 0.2:
				lab.answer(bool(lab.question["right"]) if style == "iyi" or rng.randf() < 0.6 else not lab.question["right"])
			if fmod(time, 30.0) == 0.0:
				coins = shop(lab, coins)
			if style == "savruk" and lab.smarts > 65.0:
				break
		var gen := lab.gen
		var result := lab.exam()
		var got := lab.publish(result)
		coins += got
		time += 15.0
		print("model %d: %4.0f sn, güç %6.1f, dolap %d, ışık %d/%d, not %s, ödül %d, gelir %d/dk, para %d, toplam %d dk" % [
			gen, time - from, lab.power(), lab.racks(), lab.used_lights(), lab.max_lights(), result["grade"], got, lab.income(), coins, time / 60.0])


func shop(lab: Lab, coins: int) -> int:
	setup(lab)
	for turn in 60:
		var best := lab.best_tier()
		var open := false
		for device in lab.devices:
			if (device["cards"] as Array).size() < Lab.slots(device):
				open = true
			for card: Dictionary in device["cards"]:
				open = open or card["tier"] < best
		var spent := 0
		if lab.gen >= 6 and not lab.hall and coins >= Lab.HALL_PRICE:
			lab.hall = true
			spent = Lab.HALL_PRICE
		elif lab.used_lights() + 3 > lab.max_lights() and lab.cap_price() > 0:
			if coins >= lab.cap_price():
				spent = lab.cap_price()
				lab.cap += 1
		elif open and coins >= Lab.PRICES[best]:
			spent = Lab.PRICES[best]
			lab.spare.append(Lab.new_card(best))
		elif not open and lab.gen >= 4 and lab.rack_price() > 0 and coins >= lab.rack_price():
			spent = lab.rack_price()
			lab.devices.append(Lab.new_device("rack"))
		if spent == 0:
			for device in lab.devices:
				if lab.heat(device) > 0 and device["fans"] < 2 and coins >= Lab.FAN_PRICE:
					device["fans"] += 1
					coins -= Lab.FAN_PRICE
			break
		coins -= spent
		setup(lab)
		for card in lab.spare:
			coins += lab.sell_price(card)
		lab.spare.clear()
	return coins


func setup(lab: Lab) -> void:
	for device in lab.devices:
		device["brain"] = true
		device["psu"] = true
		for turn in 4:
			for i in lab.spare.size():
				var homes := lab.card_homes(device, lab.spare[i])
				if not homes.is_empty() and lab.insert_card(device, i, homes[0]):
					break
		for cable in lab.open_cables(device):
			lab.plug(device, cable)
