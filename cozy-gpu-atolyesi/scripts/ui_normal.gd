class_name Ui
extends UiAi
## Mod seçme ekranı ve Normal modun pencereleri: istekler, parça seçme, test, toptancı, depo, gün sonu.

const GOOD := Color("5d7a48")
const BAD := Color("b3402a")
const NEEDS := {"speed": ["Hız", "en az %d"], "temp": ["Isı", "en çok %d°"], "noise": ["Ses", "en çok %d"], "watt": ["Elektrik", "en çok %d W"]}
const UNITS := {"speed": "%d", "temp": "%d°", "noise": "%d", "watt": "%d W"}

var _status := PanelContainer.new()
var _status_label: Label
var _menu := Control.new()
var _picker := PanelContainer.new()
var _test := PanelContainer.new()
var _market_kind := "chip"


func _ready() -> void:
	super()
	_status.add_theme_stylebox_override("panel", _paper(PAPER, 12))
	_status.mouse_filter = MOUSE_FILTER_IGNORE
	_status_label = label("", 26)
	_status.add_child(_status_label)
	_money.add_child(_status)
	_picker.add_theme_stylebox_override("panel", _paper(PAPER, 10))
	add_child(_picker)
	_test.add_theme_stylebox_override("panel", _paper(PAPER, 18))
	_test.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_test)
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_menu)
	for node: Control in [_status, _picker, _test, _menu]:
		node.visible = false
	# Pencereler ve kararma her şeyin üstünde kalsın.
	for node: Control in [_dim, _sheet, _toast, _fade]:
		move_child(node, -1)


func set_status(text: String) -> void:
	_status.visible = text != ""
	_status_label.text = text


# --- mod seçme --------------------------------------------------------------

func show_menu(on_pick: Callable) -> void:
	_clear(_menu)
	_menu.visible = true
	_money.visible = false
	var title := PanelContainer.new()
	title.add_theme_stylebox_override("panel", _paper(PAPER, 18))
	title.rotation = -0.025
	title.position = Vector2(40, 36)
	title.add_child(label("Cozy GPU Atölyesi AI", 58))
	_menu.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	for item: Array in [
		["rahat", "Rahat", "Bas, tak, boya. Malzeme derdi yok, kira yok."],
		["normal", "Normal", "Malzeme al, ısıyı dengele, depoyu düzenle, kirayı öde."],
		["ai", "AI", "Kasayı kur, kabloları tak, kendi yapay zekânı eğit."],
	]:
		var mode: String = item[0]
		var note := PanelContainer.new()
		note.add_theme_stylebox_override("panel", _paper(Color("fffaf0"), 20))
		note.custom_minimum_size = Vector2(330, 250)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 8)
		column.add_child(label(item[1], 42))
		var text := label(item[2], 25, FADED)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size = Vector2(290, 0)
		text.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.add_child(text)
		var bottom := HBoxContainer.new()
		var state := label(Game.peek(mode) if Game.SAVES.has(mode) else "", 23, FADED)
		state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		state.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bottom.add_child(state)
		var play := button("Oyna" if Game.SAVES.has(mode) else "Yakında", func() -> void: on_pick.call(mode), Game.SAVES.has(mode))
		play.custom_minimum_size.x = 120
		if not Game.SAVES.has(mode):
			play.disabled = true
			play.add_theme_color_override("font_disabled_color", FADED)
			var off := StyleBoxFlat.new()
			off.bg_color = PAPER_DARK
			off.set_corner_radius_all(6)
			play.add_theme_stylebox_override("disabled", off)
		bottom.add_child(play)
		column.add_child(bottom)
		note.add_child(column)
		row.add_child(note)
	_anchor(row, 0.5, 1.0, Vector2(0, -36))
	_menu.add_child(row)


func hide_menu() -> void:
	_menu.visible = false
	_money.visible = true


func show_welcome() -> void:
	var column := _open_sheet("Atölyen açıldı", false)
	for line: String in [
		"Her kart bir bardak çay sürer. Çay bitince günü kapatırsın.",
		"Güçlü çip çok ısınır. Yanına iyi soğutucu ve fan ister.",
		"Parçaları toptancıdan al. Fiyatlar her gün değişir.",
		"Depoda yolu kısaltırsan güne fazladan çay sığar.",
		"Paran biterse tamir işi al, onda malzeme gerekmez.",
	]:
		column.add_child(label(line, 28))
	var ok := button("Başlayalım", close_sheet, true)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(ok)
	_center_sheet()


# --- istekler ---------------------------------------------------------------

func _need_rows(order: Dictionary, column: VBoxContainer, font_size: int, now := {}) -> void:
	for id: String in NEEDS:
		if not order.has(id):
			continue
		var line := HBoxContainer.new()
		line.mouse_filter = MOUSE_FILTER_IGNORE
		line.add_theme_constant_override("separation", 10)
		var text := label("%s %s" % [NEEDS[id][0], NEEDS[id][1] % int(order[id])], font_size)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(text)
		if not now.is_empty():
			line.add_theme_constant_override("separation", 22)
			var ok: bool = now[id] >= order[id] if id == "speed" else now[id] <= order[id]
			line.add_child(label(UNITS[id] % int(now[id]), font_size, GOOD if ok else BAD))
		column.add_child(line)


func show_normal_orders(sim: Sim, on_order: Callable, on_free: Callable) -> void:
	var column := _open_sheet("Bekleyen siparişler")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	column.add_child(row)
	for order in sim.orders:
		var note := PanelContainer.new()
		note.add_theme_stylebox_override("panel", _paper(Color("fffaf0"), 16))
		note.custom_minimum_size = Vector2(312, 410)
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", 5)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		var face := Portrait.new()
		face.custom_minimum_size = Vector2(70, 70)
		face.setup(Game.customer(order["name"]))
		top.add_child(face)
		var who := VBoxContainer.new()
		who.alignment = BoxContainer.ALIGNMENT_CENTER
		who.add_theme_constant_override("separation", 0)
		who.add_child(label(order["name"], 32))
		who.add_child(label("%d gün bekler" % order["days"] if order["days"] > 1 else "Son günü", 20, FADED if order["days"] > 1 else BAD))
		top.add_child(who)
		inner.add_child(top)
		var reason := label(order["reason"], 22, FADED)
		reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reason.custom_minimum_size = Vector2(278, 56)
		inner.add_child(reason)
		if order["type"] == "repair":
			for line: String in ["Tamir işi", "Bozuk parçayı bul, değiştir.", "Yedeğini kendisi getirdi."]:
				inner.add_child(label(line, 25))
		else:
			_need_rows(order, inner, 25)
			_wishes(order, inner, 23)
		var space := Control.new()
		space.size_flags_vertical = Control.SIZE_EXPAND_FILL
		inner.add_child(space)
		var bottom := HBoxContainer.new()
		var price := _price(order["pay"], 30)
		price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		price.alignment = BoxContainer.ALIGNMENT_BEGIN
		bottom.add_child(price)
		var go := button("Tamir et" if order["type"] == "repair" else "Yap", func() -> void:
			close_sheet()
			on_order.call(order), true)
		go.custom_minimum_size.x = 130
		bottom.add_child(go)
		inner.add_child(bottom)
		note.add_child(inner)
		row.add_child(note)
	var free := button("Vitrin için kart yap", func() -> void:
		close_sheet()
		on_free.call())
	free.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(free)
	_center_sheet()


## now: o ana kadar takılanların değerleri; test masası yoksa boş gelir.
func set_normal_slip(order: Dictionary, now: Dictionary, live: bool) -> void:
	_clear(_slip)
	_slip.visible = true
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	if order.is_empty():
		column.add_child(label("Vitrin kartı", 28))
	else:
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		var face := Portrait.new()
		face.custom_minimum_size = Vector2(52, 52)
		face.setup(Game.customer(order["name"]))
		top.add_child(face)
		var who := label(order["name"], 28)
		who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(who)
		column.add_child(top)
		if order["type"] == "repair":
			column.add_child(label("Bozuk parçayı bul", 23))
		else:
			_need_rows(order, column, 23, now)
			_wishes(order, column, 21)
	if live and not now.is_empty() and (order.is_empty() or order["type"] == "repair"):
		for id: String in NEEDS:
			column.add_child(label("%s %s" % [NEEDS[id][0], UNITS[id] % int(now[id])], 22, FADED))
	elif live and not now.is_empty() and not order.has("temp"):
		column.add_child(label("Isı %d°" % now["temp"], 22, BAD if now["temp"] > Sim.HOT else FADED))
	_slip.add_child(column)
	_slip.reset_size()


# --- parça seçme ------------------------------------------------------------

func part_note(part: Dictionary) -> String:
	var words: Array[String] = []
	if part.has("speed"):
		words.append("Hız %d" % part["speed"])
	if part.has("heat"):
		words.append("Isı +%d" % part["heat"])
	if part.has("cool"):
		words.append("Isı %s%d" % ["-" if part["cool"] > 0 else "+", absi(part["cool"])])
	if part.has("noise"):
		words.append("Ses %+d" % part["noise"])
	if part.has("watt"):
		words.append("%d W" % part["watt"])
	return "Etkisi yok" if words.is_empty() else "  ".join(words)


func _part_picture(kind: String, tier: int, side: float) -> TextureRect:
	var id: String = "fan_%d" % tier if kind == "fan" else ("chip" if kind == "chip" else "part_" + kind)
	var picture := _picture(id, side)
	if (Sim.PARTS[kind][tier] as Dictionary).has("tint"):
		picture.modulate = Sim.PARTS[kind][tier]["tint"]
	return picture


func show_picker(sim: Sim, kind: String, chosen: int, on_pick: Callable, on_market: Callable) -> void:
	_clear(_picker)
	_picker.visible = true
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	for tier in (Sim.PARTS[kind] as Array).size():
		if not sim.unlocked(kind, tier):
			continue
		var part: Dictionary = Sim.PARTS[kind][tier]
		var left := sim.count(kind, tier)
		var pick := Button.new()
		pick.focus_mode = Control.FOCUS_NONE
		pick.custom_minimum_size = Vector2(252, 84)
		pick.disabled = left == 0
		for look: String in ["normal", "hover", "pressed", "disabled"]:
			var box := _paper(Color("fffaf0") if look != "disabled" else PAPER_DARK, 8)
			box.shadow_size = 0
			if tier == chosen:
				box.set_border_width_all(3)
				box.border_color = ORANGE
			pick.add_theme_stylebox_override(look, box)
		pick.pressed.connect(func() -> void: on_pick.call(tier))
		var row := HBoxContainer.new()
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		row.add_child(_part_picture(kind, tier, 58))
		var words := VBoxContainer.new()
		words.mouse_filter = MOUSE_FILTER_IGNORE
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override("separation", -2)
		words.add_child(label("%s (%d)" % [part["name"], left], 22))
		words.add_child(label(part_note(part), 18, FADED))
		row.add_child(words)
		pick.add_child(row)
		column.add_child(pick)
	column.add_child(button("Toptancı", on_market))
	_picker.add_child(column)
	_picker.reset_size()
	_anchor(_picker, 1.0, 0.0, Vector2(-28, 104))


func hide_picker() -> void:
	_picker.visible = false


# --- test -------------------------------------------------------------------

func show_test(now: Dictionary, order: Dictionary, problems: Array[String]) -> void:
	_clear(_test)
	_test.visible = true
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	var tops := {"speed": 110.0, "temp": 120.0, "noise": 60.0, "watt": 220.0}
	for id: String in NEEDS:
		var column := VBoxContainer.new()
		column.custom_minimum_size = Vector2(150, 0)
		column.add_theme_constant_override("separation", 2)
		column.add_child(label(NEEDS[id][0], 23, FADED))
		var number := label("", 36)
		column.add_child(number)
		var track := Panel.new()
		track.custom_minimum_size = Vector2(150, 10)
		track.add_theme_stylebox_override("panel", _bar(Color("dcc9a5")))
		var fill := Panel.new()
		var wrong: bool = id in problems or (id == "temp" and "hot" in problems)
		var color := BAD if wrong else GOOD
		fill.add_theme_stylebox_override("panel", _bar(Color("c08a3e")))
		track.add_child(fill)
		column.add_child(track)
		var goal: String = NEEDS[id][1] % int(order[id]) if order.has(id) else " "
		column.add_child(label(goal, 20, FADED))
		row.add_child(column)
		var value: float = now[id]
		var start := 32.0 if id == "temp" else 0.0
		var tween := create_tween()
		tween.tween_method(func(t: float) -> void:
			var shown := lerpf(start, value, t)
			number.text = UNITS[id] % roundi(shown)
			fill.size = Vector2(150.0 * clampf(shown / tops[id], 0.03, 1.0), 10), 0.0, 1.0, 1.4) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_callback(func() -> void:
			number.add_theme_color_override("font_color", color)
			fill.add_theme_stylebox_override("panel", _bar(color)))
	_test.add_child(row)
	_test.reset_size()
	_anchor(_test, 0.5, 1.0, Vector2(0, -112))


func _bar(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(5)
	return box


func hide_test() -> void:
	_test.visible = false


func show_rework(build: Dictionary, on_pick: Callable) -> void:
	var column := _open_sheet("Hangisi değişsin?")
	column.add_child(label("Üstündeki parçalar sökülür, sonra geri takarsın.", 24, FADED))
	for kind in Sim.KINDS:
		var part: Dictionary = Sim.PARTS[kind][build[kind]]
		var pick := button("%s   %s" % [part["name"], part_note(part)], func() -> void:
			close_sheet()
			on_pick.call(kind))
		pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick.custom_minimum_size = Vector2(560, 62)
		column.add_child(pick)
	_center_sheet()


func show_normal_thanks(order: Dictionary, result: Dictionary, on_close: Callable) -> void:
	var good: bool = (result["missed"] as Array).is_empty()
	var column := _open_sheet("", false)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 24)
	var face := Portrait.new()
	face.custom_minimum_size = Vector2(150, 150)
	face.setup(Game.customer(order["name"]), good)
	top.add_child(face)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_child(label(order["name"], 28, FADED))
	var text: String = Game.THANKS.pick_random()
	if order["type"] == "repair":
		text = "Çalışıyor! Çok sağ ol."
	elif not good:
		text = "İstediğim bu değildi, yarısını verebilirim."
	var quote := label(text, 34)
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quote.custom_minimum_size = Vector2(400, 0)
	words.add_child(quote)
	top.add_child(words)
	column.add_child(top)
	_money_row(column, "Tamir" if order["type"] == "repair" else "Kart", result["pay"])
	if int(result["tip"]) > 0:
		_money_row(column, "Renk bahşişi", result["tip"])
	column.add_child(label("Yıldız puanı %+d" % result["points"], 26, GOOD if int(result["points"]) > 0 else BAD))
	var ok := button("Güle güle kullan" if good else "Tamam", func() -> void:
		close_sheet()
		on_close.call(), true)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(ok)
	_center_sheet()


func _money_row(column: VBoxContainer, text: String, amount: int) -> void:
	var line := HBoxContainer.new()
	var what := label(text, 28)
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(what)
	line.add_child(_price(amount, 28))
	column.add_child(line)


# --- toptancı ---------------------------------------------------------------

func show_market(sim: Sim, kind: String, on_buy: Callable) -> void:
	if kind != "":
		_market_kind = kind
	var column := _open_sheet("Toptancı")
	column.add_theme_constant_override("separation", 12)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	for id in Sim.KINDS:
		var pick := button(Sim.KIND_NAMES[id], func() -> void: show_market(sim, id, on_buy), id == _market_kind)
		pick.custom_minimum_size = Vector2(160, 58)
		tabs.add_child(pick)
	column.add_child(tabs)
	for tier in (Sim.PARTS[_market_kind] as Array).size():
		var part: Dictionary = Sim.PARTS[_market_kind][tier]
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", _paper(Color("fffaf0"), 8))
		box.custom_minimum_size = Vector2(900, 80)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.add_child(_part_picture(_market_kind, tier, 64))
		var words := VBoxContainer.new()
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override("separation", -2)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_child(label(part["name"], 27))
		words.add_child(label(part_note(part), 21, FADED))
		row.add_child(words)
		if not sim.unlocked(_market_kind, tier):
			var later := label("%d. yıldızda gelir" % part["star"], 25, FADED)
			later.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(later)
			box.modulate.a = 0.65
		else:
			var today: float = sim.prices[Sim.key(_market_kind, tier)]
			var mood := label("bugün ucuz" if today < 0.92 else ("bugün pahalı" if today > 1.12 else ""), 21, GOOD if today < 0.92 else BAD)
			mood.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(mood)
			var have := label("Sende %d" % sim.count(_market_kind, tier), 24)
			have.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(have)
			for used: bool in [false, true]:
				var price := sim.price(_market_kind, tier, used)
				var buy := button("%s %d" % ["İkinci el" if used else "Yeni", price], func() -> void: on_buy.call(_market_kind, tier, used), not used and Game.coins >= price)
				buy.custom_minimum_size = Vector2(160 if used else 130, 58)
				buy.add_theme_font_size_override("font_size", 25)
				if Game.coins < price:
					buy.modulate.a = 0.55
				row.add_child(buy)
		box.add_child(row)
		column.add_child(box)
	var foot := HBoxContainer.new()
	var room := label("Raflar %d/%d. İkinci elin dörtte biri bozuk çıkar." % [sim.stock_total(), sim.capacity()], 23, FADED)
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(room)
	foot.add_child(_price(Game.coins, 28))
	column.add_child(foot)
	_center_sheet()


# --- depo eşyaları ----------------------------------------------------------

func show_stations(sim: Sim, on_buy: Callable) -> void:
	var column := _open_sheet("Depo eşyaları")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	for id: String in ["raf", "test", "boya", "paket"]:
		var station: Dictionary = Sim.STATIONS[id]
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", _paper(Color("fffaf0"), 14))
		box.custom_minimum_size = Vector2(236, 0)
		var inner := VBoxContainer.new()
		inner.add_child(_picture("st_" + id, 170))
		var title := label(station["name"], 28)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inner.add_child(title)
		var note := label(station["note"], 21, FADED)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.custom_minimum_size = Vector2(200, 54)
		inner.add_child(note)
		if sim.station_count(id) >= int(station["max"]):
			var mine := label("Sende var", 24, FADED)
			mine.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			mine.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			mine.custom_minimum_size = Vector2(0, 56)
			inner.add_child(mine)
		else:
			var enough := Game.coins >= int(station["price"])
			var buy := button(str(station["price"]), func() -> void: on_buy.call(id), enough)
			buy.disabled = not enough
			buy.add_theme_color_override("font_disabled_color", FADED)
			_small(buy)
			var coin := Coin.new(24)
			coin.position = Vector2(22, 13)
			buy.add_child(coin)
			inner.add_child(buy)
		box.add_child(inner)
		row.add_child(box)
	column.add_child(row)
	_center_sheet()


# --- gün sonu ---------------------------------------------------------------

func show_end_day(sim: Sim, coins: int, on_end: Callable) -> void:
	var column := _open_sheet("%d. gün bitiyor" % sim.day)
	column.custom_minimum_size = Vector2(560, 0)
	_money_row(column, "Satışlar (%d kart)" % sim.ledger["cards"], sim.ledger["income"])
	_money_row(column, "Toptancı", -int(sim.ledger["parts"]))
	_money_row(column, "Kira", -sim.rent())
	_money_row(column, "Elektrik", -sim.power_bill())
	if sim.debt > 0:
		_money_row(column, "Eski borç", -sim.debt)
	var left := coins - sim.rent() - sim.power_bill() - sim.debt
	_money_row(column, "Kasada kalacak" if left >= 0 else "Borca yazılacak", left)
	if sim.tea > 0:
		column.add_child(label("Daha %d bardak çayın var." % sim.tea, 24, BAD))
	if sim.points_to_next() > 0:
		column.add_child(label("Sonraki yıldıza %d puan kaldı." % sim.points_to_next(), 24, FADED))
	var ok := button("Günü kapat", func() -> void:
		close_sheet()
		on_end.call(), true)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(ok)
	_center_sheet()
