class_name Ai
extends Node
## AI modunun akışı: laboratuvar, cihaz kurma, eğitim, soru, sınav, dükkân.

const SAVE_EVERY := 15.0

var main: Node3D
var ui: Ui
var room: LabRoom
## Yakından bakılan cihaz.
var device := 0
var own_tier := -1
var _save_in := SAVE_EVERY
var _look_in := 0.0
var _talk_in := 3.0
var _quiet := 0.0
var _hall := false
var _was_training := false


func setup(owner_main: Node3D) -> void:
	main = owner_main
	ui = main.get("ui")
	room = main.get("lab_room")
	room.picked_up.connect(func() -> void: main.sound("Clip"))
	room.dropped.connect(func() -> void: main.sound("Drop"))
	room.refused.connect(_on_refused)
	room.snapped_in.connect(_on_snapped)


func lab() -> Lab:
	return Game.lab


func here() -> bool:
	return Game.ai() and main.view in main.LAB_VIEWS


func enter() -> void:
	if main.view == main.View.RIG:
		if room.opened != device:
			room.opened = device
		room.rebuild()
	else:
		_hall = main.view == main.View.HALL
		room.opened = -1
		room.rebuild()
	refresh()


func back() -> void:
	if main.view == main.View.RIG:
		main.go(main.View.HALL if LabRoom.in_hall(device) else main.View.LAB)
	else:
		main.go(main.View.LAB)


func greet() -> void:
	if lab().gen == 1 and lab().ai_name == "" and not lab().devices[0]["brain"]:
		ui.show_lab_welcome(open_device.bind(0))
	elif int(Game.away.get("coins", 0)) > 0 or int(Game.away.get("smarts", 0)) > 0:
		ui.show_away(Game.away, lab().ai_name)
	Game.away = {}


func refresh() -> void:
	if not here():
		return
	var now := lab()
	room.set_face(Lab.live(now.devices[0]), now.training)
	room.refresh_lights()
	ui.set_status("Işık %d/%d   +%d/dk" % [now.used_lights(), now.max_lights(), roundi(now.income())])
	var items: Array = []
	var corner: Array = []
	if main.view == main.View.RIG:
		items.append(["Geri", back])
		if now.heat(now.devices[device]) > 0 and int(now.devices[device]["fans"]) < Lab.MAX_FANS and now.gen >= 2:
			items.append(["Fan koy (%d)" % Lab.FAN_PRICE, add_fan])
	else:
		var task := now.task(Game.coins)
		if int(task["device"]) >= 0:
			items.append(["Başına geç", open_device.bind(int(task["device"])), now.ai_name == ""])
	if now.training:
		if now.can_exam():
			items.append(["Sınava sok", exam, now.smarts >= 97.0])
	elif now.ai_name != "":
		items.append(["Eğitime devam", resume, not now.can_exam()])
		if now.can_exam():
			items.append(["Sınava sok", exam, true])
	elif now.power() > 0.0:
		var busy: bool = main.view != main.View.RIG and int(now.task(Game.coins)["device"]) >= 0
		items.append(["Eğit", train, not busy])
	if now.hall and main.view != main.View.RIG:
		items.push_front(["Laboratuvar" if _hall else "Büyük salon", main.go.bind(main.View.LAB if _hall else main.View.HALL)])
	corner.append(["Dükkân", open_shop])
	if main.view != main.View.RIG:
		corner.append(["Ayarlar", main.open_settings])
	ui.set_actions(items)
	ui.set_corner(corner)
	ui.set_task(now, Game.coins)
	if not now.question.is_empty():
		ui.show_question(now, answer)
	else:
		ui.hide_question()


func open_device(index: int) -> void:
	device = index
	main.sound("Tap")
	main.go(main.View.RIG, 0.9)


func press(screen: Vector2) -> void:
	if main.view == main.View.RIG:
		room.press(screen)
		return
	var index := room.device_under(screen)
	if index >= 0 and LabRoom.in_hall(index) != _hall:
		return
	if index >= 0 and index < lab().devices.size():
		open_device(index)
	elif index == lab().devices.size() and lab().gen >= 3:
		open_shop("gear")


func _on_snapped(what: String) -> void:
	main.sound("Snap")
	var now := lab().devices[device]
	if what in ["power", "net"] and Lab.live(now) and device == 0:
		main.sound("Done")
		say("Bip. Uyandım.", 3.0)
	elif Lab.live(now) and lab().open_cables(now).is_empty() and not (now["cards"] as Array).is_empty():
		main.sound("Done")
	Game.save_game()
	Game.changed.emit()
	refresh()


func _on_refused() -> void:
	main.sound("Drop")
	ui.toast("Işık yetmiyor, dükkândan yeni hat al.")


func add_fan() -> void:
	if Game.coins < Lab.FAN_PRICE:
		ui.toast("Fan için %d para lazım." % Lab.FAN_PRICE)
		return
	lab().devices[device]["fans"] += 1
	room.add_fan(device)
	room.refresh_lights()
	main.sound("Snap")
	Game.earn(-Lab.FAN_PRICE)
	refresh()


# --- eğitim -----------------------------------------------------------------

func train() -> void:
	main.sound("Tap")
	ui.show_topics(func(topic: String) -> void:
		ui.show_name(func(text: String) -> void:
			lab().start(text, topic)
			main.sound("Bell")
			say("Ben %s. Öğret bana." % text, 3.5)
			Game.save_game()
			refresh(), "Yapay zekânın adı ne olsun?", LabTalk.NAMES))


func resume() -> void:
	lab().resume()
	main.sound("Tap")
	refresh()


func answer(says_right: bool) -> void:
	if lab().question.is_empty():
		return
	var good := lab().answer(says_right)
	main.sound("Done" if good else "Drop")
	say("Anladım!" if good else "Peki, öyle öğrendim.", 2.2)
	refresh()


func exam() -> void:
	var result := lab().exam()
	main.sound("Bell")
	ui.say("")
	ui.hide_question()
	ui.show_exam(lab(), result, func(ok: bool) -> void:
		main.sound("Snap" if ok else "Drop"), publish.bind(result), resume)


func publish(result: Dictionary) -> void:
	var who := lab().ai_name
	var pay := lab().publish(result)
	Game.earn(pay)
	main.sound("Done")
	refresh()
	var news := _unlocked()
	ui.toast("%s yayında, kazanmaya başladı.%s" % [who, " " + news if news != "" else ""])


func _unlocked() -> String:
	var gen := lab().gen
	for tier in Lab.TIERS.size():
		if tier > 0 and Lab.TIER_GEN[tier] == gen:
			return "%s dükkâna geldi." % Lab.TIERS[tier]
	return {4: "Sunucu dolabı dükkâna geldi.", Lab.HALL_GEN: "Büyük salonu alabilirsin."}.get(gen, "")


func say(text: String, time: float) -> void:
	if main.view == main.View.HALL or (main.view == main.View.RIG and device != 0):
		return
	ui.say(text)
	room.mouth = minf(time, 1.6)
	_quiet = time
	_talk_in = time + 7.0


func _process(delta: float) -> void:
	if not Game.ai() or lab() == null or main == null:
		return
	var asking: bool = here() and not ui.sheet_open() and room.held.is_empty()
	var earned := lab().tick(delta, asking)
	if earned > 0:
		Game.coins += earned
		Game.changed.emit()
	_save_in -= delta
	if _save_in <= 0.0:
		_save_in = SAVE_EVERY
		Game.save_game()
	if not here():
		return
	if _quiet > 0.0:
		_quiet -= delta
		if _quiet <= 0.0:
			ui.say("")
	_talk_in -= delta
	if _talk_in <= 0.0 and not ui.sheet_open() and Lab.live(lab().devices[0]) and lab().question.is_empty():
		if lab().ai_name != "":
			say(LabTalk.line(lab().topic, lab().smarts, lab().rng), 3.5)
		elif not lab().models.is_empty():
			var old: Dictionary = lab().models.pick_random()
			say(LabTalk.line(old["topic"], 100.0, lab().rng), 3.5)
	# Çubuk akar, düğmeler yalnızca durum değişince yenilenir.
	ui.move_bar(lab())
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = 0.5
		var state := [lab().training, lab().can_exam(), lab().smarts >= 97.0, lab().question.is_empty(), lab().task(Game.coins)["text"]]
		if str(state) != get_meta("state", "") and room.held.is_empty():
			set_meta("state", str(state))
			if _was_training and not lab().training and lab().smarts >= 100.0 and not ui.sheet_open():
				main.sound("Bell")
			_was_training = lab().training
			refresh()


# --- dükkân -----------------------------------------------------------------

func open_shop(tab := "") -> void:
	main.sound("Tap")
	ui.show_lab_shop(lab(), Game.coins, tab, self)


func _pay(price: int) -> bool:
	if price < 0 or Game.coins < price:
		return false
	Game.earn(-price)
	main.sound("Done")
	return true


func buy_card(tier: int) -> void:
	if lab().unlocked(tier) and _pay(Lab.PRICES[tier]):
		lab().spare.append(Lab.new_card(tier))
		_after_buy("%s geldi, bir cihaza tak." % Lab.TIERS[tier])


func sell_card(index: int) -> void:
	if index < lab().spare.size():
		var card: Dictionary = lab().spare.pop_at(index)
		Game.earn(lab().sell_price(card))
		main.sound("Bell")
		_after_buy("")


func buy_gear(id: String) -> void:
	var now := lab()
	match id:
		"rack":
			if now.gen >= 4 and _pay(now.rack_price()):
				now.devices.append(Lab.new_device("rack"))
				_after_buy("Dolap yerine kondu.")
		"cap":
			if _pay(now.cap_price()):
				now.cap += 1
				_after_buy("Artık %d ışığın var." % now.max_lights())
		"klima":
			if not now.klima and _pay(Lab.KLIMA_PRICE):
				now.klima = true
				_after_buy("Klima çalışıyor, her yer serinledi.")
		"hall":
			if not now.hall and now.gen >= Lab.HALL_GEN and _pay(Lab.HALL_PRICE):
				now.hall = true
				_after_buy("Büyük salon açıldı.")


func _after_buy(text: String) -> void:
	Game.save_game()
	Game.changed.emit()
	room.rebuild()
	refresh()
	if text != "":
		ui.toast(text)
	open_shop()


# --- kendi kartını yapma ----------------------------------------------------

func make_own(tier: int) -> void:
	if not lab().unlocked(tier) or not _pay(lab().own_price(tier)):
		return
	own_tier = tier
	ui.close_sheet()
	ui.fade(func() -> void:
		Game.chip = tier
		ui.hide_lab()
		ui.say("")
		room.visible = false
		main.view = main.View.BENCH
		main._show_card()
		main._move_camera(main.View.BENCH, 0.0)
		main.start_build({}))


func cancel_own() -> void:
	if own_tier >= 0:
		Game.earn(lab().own_price(own_tier))
	own_tier = -1


func keep_own() -> void:
	if own_tier < 0:
		return
	var card: Dictionary = main.card.design()
	lab().spare.append(Lab.new_card(own_tier, true, card))
	own_tier = -1
	Game.save_game()
	ui.set_actions([])
	main.send_away(func() -> void:
		main.back_to_bench()
		ui.toast("%s hazır, bir cihaza tak." % card["name"]))
