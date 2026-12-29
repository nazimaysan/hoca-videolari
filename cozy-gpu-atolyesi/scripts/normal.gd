class_name Normal
extends Node
## Normal modun akışı: sipariş, parça seçme, test, söküp düzeltme, toptancı, depo, gün sonu.

var main: Node3D
var ui: Ui
var builder: Builder
var card: Card
var depot: Depot
var order: Dictionary = {}
## Kartta takılı parçalar ve bozuk olanlar. kept: sökülen ama yeniden takılacak parçalar.
var build: Dictionary = {}
var broken: Dictionary = {}
var kept: Dictionary = {}
var active := false


func setup(owner_main: Node3D) -> void:
	main = owner_main
	ui = main.get("ui")
	builder = main.get("builder")
	card = main.get("card")
	depot = main.get("depot")
	builder.part_done.connect(_on_part_done)
	depot.changed.connect(_on_depot_changed)


func sim() -> Sim:
	return Game.sim


func has_test() -> bool:
	return sim().has_station("test")


# --- oda ve masa düğmeleri --------------------------------------------------

func room_actions() -> Array:
	return [["Masaya otur", main.go.bind(main.View.BENCH), true], ["Depo", main.go.bind(main.View.DEPOT)], ["Günü kapat", end_day]]


func bench_actions() -> Array:
	return [["Odaya dön", main.go.bind(main.View.ROOM)], ["Siparişler", open_orders, true], ["Toptancı", open_market]]


func status() -> String:
	var stars := sim().stars()
	var text := "%d. gün   Çay %d/%d   Yıldız %d" % [sim().day, sim().tea, sim().tea_per_day(), stars]
	if sim().debt > 0:
		text += "   Borç %d" % sim().debt
	return text


# --- sipariş ----------------------------------------------------------------

func open_orders() -> void:
	main.sound("Bell")
	ui.show_normal_orders(sim(), start, start.bind({}))


func start(chosen: Dictionary) -> void:
	if sim().tea <= 0:
		ui.toast("Bugünlük çay bitti. Odaya dönüp günü kapat.")
		return
	var repair: bool = chosen.get("type", "") == "repair"
	if not repair:
		var missing := sim().missing()
		if not missing.is_empty():
			ui.toast("%s kalmamış, önce toptancıdan al." % Sim.KIND_NAMES[missing[0]])
			open_market(missing[0])
			return
	sim().tea -= 1
	order = chosen
	build = {}
	broken = {}
	kept = {}
	active = true
	main.enter_build()
	if repair:
		build = (order["build"] as Dictionary).duplicate()
		broken[order["bad"]] = true
		builder.start_finished(build, order["look"])
	else:
		builder.start(true)
	_refresh_slip()


## Takılan sağlam parçalar rafa döner, çay da geri gelir.
func cancel() -> void:
	if not order.is_empty() and order["type"] == "repair":
		pass
	else:
		var all := build.duplicate()
		all.merge(kept)
		for kind: String in all:
			sim().put_back(kind, all[kind], broken.has(kind))
	sim().tea += 1
	_leave()


func _leave() -> void:
	order = {}
	build = {}
	broken = {}
	kept = {}
	active = false
	sim().busy = false
	Game.save_game()


# --- yapım ------------------------------------------------------------------

func on_step(step: Builder.Step) -> void:
	ui.hide_picker()
	if Builder.KIND_OF.has(step):
		var kind := Builder.KIND_OF[step]
		if kept.has(kind):
			builder.offer(kept[kind])
			ui.set_hint("%s: geri tak" % Sim.PARTS[kind][kept[kind]]["name"], step)
			return
		show_picker(kind)


func show_picker(kind: String, choose := -1) -> void:
	var tier := choose
	if tier < 0:
		for i in (Sim.PARTS[kind] as Array).size():
			if sim().count(kind, i) > 0:
				tier = i
				break
	if tier >= 0:
		builder.offer(tier)
	ui.show_picker(sim(), kind, tier, _pick.bind(kind), open_market.bind(kind))
	_refresh_slip()


func _pick(tier: int, kind: String) -> void:
	if builder.offer(tier):
		main.sound("Clip")
		ui.show_picker(sim(), kind, tier, _pick.bind(kind), open_market.bind(kind))


func _on_part_done(kind: String, tier: int) -> void:
	if not active:
		return
	if kept.has(kind):
		kept.erase(kind)
	elif not order.is_empty() and order["type"] == "repair":
		broken.erase(kind)
	else:
		broken.erase(kind)
		if sim().take_part(kind, tier):
			broken[kind] = true
	build[kind] = tier
	_refresh_slip()


func _refresh_slip() -> void:
	if not active:
		return
	var known := build.duplicate()
	known.merge(kept)
	sim().busy = true
	sim().on_bench = known if order.get("type", "") != "repair" else {}
	sim().bench_broken = broken.keys()
	ui.set_normal_slip(order, Sim.stats(known) if has_test() or builder.step == Builder.Step.TEST else {}, has_test())


# --- test -------------------------------------------------------------------

func on_tested() -> void:
	var bad: String = broken.keys()[0] if not broken.is_empty() else ""
	var now := Sim.stats(build)
	var list := Sim.problems(build, order if order.get("type", "") != "repair" else {}, bad)
	ui.set_actions([])
	ui.show_test(now, order, list)
	await get_tree().create_timer(1.7).timeout
	if not active or main.get("view") != main.View.FINISH:
		return
	card.spinning = bad == ""
	_refresh_slip()
	var items: Array = []
	if bad != "":
		main.sound("Drop")
		ui.set_hint("%s bozuk çıktı" % Sim.KIND_NAMES[bad], 8)
		items.append(["%s değiştir" % Sim.KIND_NAMES[bad], replace_part.bind(bad), true])
	else:
		main.sound("Done")
		ui.set_hint("%s çalışıyor!" % card.card_name if list.is_empty() else _complaint(list[0]), 8)
		if order.is_empty():
			items.append(["Vitrinde sat (+%d)" % sim().shelf_price(build), sell, list.is_empty()])
		else:
			items.append(["%s için paketle" % order["name"] if list.is_empty() else "Yine de ver (yarı para)", deliver, list.is_empty()])
		if order.get("type", "") != "repair":
			items.append(["Parça değiştir", choose_rework, not list.is_empty()])
	ui.set_actions(items)


func _complaint(id: String) -> String:
	return {"hot": "Çok ısınıyor, yavaşladı", "speed": "İstenenden yavaş", "temp": "İstenenden sıcak", "noise": "İstenenden gürültülü", "watt": "Fazla elektrik yakıyor"}.get(id, "")


func choose_rework() -> void:
	ui.show_rework(build, replace_part)


func replace_part(kind: String) -> void:
	ui.hide_test()
	main.sound("Drill")
	var repair: bool = order.get("type", "") == "repair"
	var from := Sim.KINDS.find(kind)
	for i in range(from + 1, Sim.KINDS.size()):
		if build.has(Sim.KINDS[i]):
			kept[Sim.KINDS[i]] = build[Sim.KINDS[i]]
			build.erase(Sim.KINDS[i])
	var tier: int = build[kind]
	build.erase(kind)
	if repair:
		# Yedeği müşteri getirdi; bozuk olan atılır.
		kept[kind] = tier
		broken.erase(kind)
	elif broken.has(kind):
		broken.erase(kind)
		ui.toast("Bozuk parça hurdaya gitti")
	else:
		sim().put_back(kind, tier, false)
	main.enter_build()
	builder.rework(kind)
	_refresh_slip()


func deliver() -> void:
	var done := order
	var result := sim().settle(done, build, card.design())
	_close_card()
	var before := sim().stars()
	sim().finish_order(done, result)
	Game.served += 1
	Game.earn(int(result["pay"]) + int(result["tip"]))
	_leave()
	main.send_away(func() -> void:
		main.sound("Bell")
		ui.show_normal_thanks(done, result, func() -> void:
			main.back_to_bench()
			if sim().stars() > before:
				ui.toast("%d. yıldız! Toptancıya yeni parçalar geldi." % sim().stars())))


func sell() -> void:
	var pay := sim().shelf_price(build)
	_close_card()
	sim().ledger["cards"] += 1
	sim().ledger["income"] += pay
	Game.earn(pay)
	_leave()
	main.send_away(func() -> void:
		main.sound("Bell")
		main.back_to_bench())


func _close_card() -> void:
	ui.hide_test()
	ui.set_actions([])
	ui.set_corner([])
	ui.set_hint("")
	ui.set_slip({})


# --- toptancı ---------------------------------------------------------------

func open_market(kind := "") -> void:
	main.sound("Tap")
	ui.show_market(sim(), kind, buy_part)


func buy_part(kind: String, tier: int, used: bool) -> void:
	var price := sim().price(kind, tier, used)
	if Game.coins < price:
		ui.toast("Paran yetmiyor")
		return
	if sim().stock_total() >= sim().capacity():
		ui.toast("Raflar dolu. Depoya yeni raf koyabilirsin.")
		return
	sim().add_part(kind, tier, used)
	sim().ledger["parts"] += price
	Game.earn(-price)
	main.sound("Clip")
	ui.show_market(sim(), kind, buy_part)
	# Yapımın ortasında alındıysa seçim çubuğu tazelenir.
	if active and Builder.KIND_OF.has(builder.step) and not kept.has(Builder.KIND_OF[builder.step]):
		var now := Builder.KIND_OF[builder.step]
		if builder.loose.is_empty() and builder.held.is_empty():
			show_picker(now)
		else:
			ui.show_picker(sim(), now, builder.get("_tier"), _pick.bind(now), open_market.bind(now))


# --- depo -------------------------------------------------------------------

func depot_actions() -> void:
	var items: Array = [["Odaya dön", main.go.bind(main.View.ROOM)], ["Eşya al", open_stations, true]]
	if not depot.selected.is_empty():
		items.append(["Döndür", depot.turn])
	ui.set_actions(items)
	var score := sim().flow()
	var text := "Düzen %d/100, günde %d çay" % [score, sim().tea_per_day()]
	if not sim().walk()["open"]:
		text = "Yol kapalı! Bir eşyaya ulaşılamıyor."
	ui.set_hint(text, roundi(score * 0.08))


func _on_depot_changed() -> void:
	if main.get("view") == main.View.DEPOT:
		depot_actions()


var _tea_before := 0


func enter_depot() -> void:
	_tea_before = sim().tea_per_day()
	depot.selected = {}
	depot.rebuild()
	depot_actions()


## Düzen değişince günün çayı da o kadar artar ya da azalır.
func leave_depot() -> void:
	var now := sim().tea_per_day()
	sim().tea = clampi(sim().tea + now - _tea_before, 0, now)
	Game.save_game()


func open_stations() -> void:
	main.sound("Tap")
	ui.show_stations(sim(), buy_station)


func buy_station(id: String) -> void:
	var price: int = Sim.STATIONS[id]["price"]
	if Game.coins < price or sim().station_count(id) >= int(Sim.STATIONS[id]["max"]):
		return
	var spot := sim().free_spot(id)
	if spot.is_empty():
		ui.toast("Sığacak yer yok, önce yer aç.")
		return
	sim().layout.append(spot)
	Game.earn(-price)
	main.sound("Done")
	ui.close_sheet()
	depot.rebuild()
	depot.selected = spot
	depot_actions()


# --- gün sonu ---------------------------------------------------------------

func end_day() -> void:
	main.sound("Tap")
	ui.show_end_day(sim(), Game.coins, func() -> void:
		var report := sim().end_day(Game.coins)
		Game.earn(-int(report["paid"]))
		ui.fade(func() -> void:
			main.go(main.View.ROOM, 0.0)
			main.sound("Bell")
			var text := "%d. gün. Toptancıda fiyatlar değişti." % sim().day
			if int(report["debt"]) > 0:
				text = "%d para borç kaldı. Tamir işleri malzeme istemez." % report["debt"]
			elif not (report["left"] as Array).is_empty():
				text = "%s beklemekten vazgeçti." % ", ".join(report["left"])
			ui.toast(text)))
